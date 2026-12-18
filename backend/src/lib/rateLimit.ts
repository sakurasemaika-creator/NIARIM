import { AsyncLocalStorage } from "node:async_hooks";
import { createHash } from "node:crypto";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { ApiError } from "./response";

/**
 * Per-account rate limits, counted in this Lambda instance's memory.
 *
 * Nothing is read from or written to DynamoDB to count: the counters cost
 * nothing, and a request turned away here never reaches the table. Each
 * warm instance keeps its own counters, so the limits are approximate: with
 * N instances running at once an account can get up to N times the limit
 * through (the account's Lambda concurrency limit is 10 today), and a cold
 * start begins with full buckets.
 *
 * The account is the verified Google `sub` of the ID token. The charge is
 * made by `verifyGoogleIdentity` right after the token's signature checks
 * out and before any table read (`chargeRateLimit`), so a flood from one
 * account is refused without using read or write capacity. The bucket comes
 * from the route the dispatcher matched (`rateLimitBucketFor`), which runs
 * the route inside `withRateLimit`. Routes without an account bucket (the
 * triage bot, the inquiry ingest, AdMob SSV, Play RTDN) are still bounded
 * per source address by `chargeIpRateLimit`, like every non-public route:
 * an invalid-token or machine-callback flood must not be able to occupy
 * the Lambda's concurrency or guess a shared secret at full speed.
 * Admin routes use their
 * own account bucket so invalid tokens are rejected before SSM reads
 * and authenticated admin traffic cannot flood the moderation store.
 *
 * The public reads (the plaza lists and author pages anyone may open
 * signed out) have no account to charge, so they are counted per source
 * address instead (`chargePublicReadRateLimit`, called by the dispatcher
 * before the route runs, signed in or not — an account must not be a way
 * around it, and the signed-in search bucket still applies on top).
 * Carrier-grade NAT and the website's server-side plaza feed put many
 * people behind one address, so the limit is deliberately far above any
 * shared-address crowd and only bounds a single-address flood, which
 * would otherwise spend the table's provisioned read capacity and the
 * YouTube quota unchecked. Only a hash of the address is kept, in memory.
 *
 * Each bucket is a token bucket: `capacity` actions at once, refilled at
 * `refillPerMinute`. The capacities let a person act as fast as they can tap
 * for a while (bookmarking down a list, "claim all" on many missions); the
 * refill rates are far above what a person keeps up for minutes.
 */

export const RATE_LIMITED_MESSAGE =
  "操作が多すぎます。少し待ってからもう一度お試しください。";

export type RateLimitBucket =
  | "social"
  | "workEdit"
  | "posting"
  | "report"
  | "claims"
  | "purchases"
  | "background"
  | "account"
  | "search"
  | "admin"
  | "read"
  | "publicRead"
  | "ip";

export interface RateLimitRule {
  /** Actions allowed at once (the bucket's size). */
  capacity: number;
  /** Actions given back per minute. */
  refillPerMinute: number;
}

export const RATE_LIMIT_RULES: Readonly<Record<RateLimitBucket, RateLimitRule>> = {
  // Bookmark, repost and follow toggles, blocks.
  social: { capacity: 60, refillPerMinute: 30 },
  // Visibility, AI disclosure, orientation, title metadata, tags, delete.
  workEdit: { capacity: 60, refillPerMinute: 30 },
  // Reserving and registering posts, refreshing the channel name, changing a
  // posted video's YouTube settings (each spends YouTube quota). The
  // daily post quota (DynamoDB) still decides how many posts there are.
  posting: { capacity: 30, refillPerMinute: 10 },
  // The DynamoDB report quota (5 per 10 minutes, 20 a day) still applies;
  // this stops a flood of attempts before it spends write capacity.
  report: { capacity: 10, refillPerMinute: 6 },
  // Mission, login-bonus and present claims. "Claim all" sends one claim per
  // ready mission (28 per work, plus the rest), one after another.
  claims: { capacity: 300, refillPerMinute: 30 },
  // Opal redemptions, coupon codes, rewarded-ad sessions (including the
  // login bonus double-reward ads), Play purchase checks.
  purchases: { capacity: 60, refillPerMinute: 20 },
  // Calls the app makes by itself: login visit, plaza time pulse (every two
  // minutes), mission activity sync and scans (paged), edit-session
  // checkpoints, push token.
  background: { capacity: 120, refillPerMinute: 30 },
  // Account deletion: verify, submit and the status the page polls every 10s.
  account: { capacity: 30, refillPerMinute: 10 },
  // Signed-in searches (`GET /works/latest?q=`), each reading up to 10 pages.
  search: { capacity: 60, refillPerMinute: 30 },
  // Moderation dashboard: enough burst for parallel panels, while bounding
  // report, inquiry and account actions per verified administrator.
  admin: { capacity: 30, refillPerMinute: 10 },
  // Public reads per source address: a whole carrier-NAT crowd or the
  // website feed's shared egress stays far under 20 reads a second
  // sustained; a flood script does not.
  publicRead: { capacity: 1200, refillPerMinute: 1200 },
  // Signed-in reads (`/me/*` GETs and the follow lists): several of them
  // scan or return whole lists (missions, social state), so one account
  // must not be able to re-read them in a tight loop. A person opening
  // screens and paging stays far under one read a second sustained.
  read: { capacity: 120, refillPerMinute: 60 },
  // Every non-public route, per source address, charged before sign-in:
  // bounds invalid-token floods and the machine callbacks (AdMob SSV,
  // Play RTDN, inquiry ingest, triage bot, account-deletion status),
  // which have no account to charge. Same shared-address reasoning as
  // publicRead: far above a carrier-NAT crowd, far below a flood script.
  ip: { capacity: 1200, refillPerMinute: 1200 },
};

/**
 * The reads anyone may make signed out (handler.ts lists them first).
 * Counted per source address; every other route needs an account (or a
 * machine secret) and is counted, or deliberately exempt, elsewhere.
 */
export const PUBLIC_READ_ROUTES: ReadonlySet<string> = new Set([
  "GET /ranking/visibility",
  "GET /ranking/{period}",
  "GET /works/latest",
  "GET /works/{id}/playback-status",
  "GET /works/{id}/metadata",
  "GET /works/{id}/youtube-comments",
  "GET /users/{id}/works",
  "GET /users/{id}/social-counts",
  "GET /users/{id}/following",
  "GET /users/{id}/followers",
  "GET /users/{id}/reposts",
]);

/**
 * The bucket of each limited route, keyed by `METHOD /route/{pattern}` as the
 * dispatcher's route table writes it. `test/rate-limit-routes.test.ts`
 * checks that every route of the API is either here or deliberately exempt.
 */
export const RATE_LIMITED_ROUTES: Readonly<Record<string, RateLimitBucket>> = {
  "POST /works/{id}/bookmark": "social",
  "POST /works/{id}/repost": "social",
  "POST /users/{id}/follow": "social",
  "POST /blocks": "social",
  "DELETE /blocks/{id}": "social",

  "PATCH /works/{id}": "workEdit",
  "DELETE /works/{id}": "workEdit",
  "PATCH /works/{id}/tags": "workEdit",
  "PATCH /works/{id}/metadata": "workEdit",

  "POST /works": "posting",
  "POST /me/post-reservations": "posting",
  "DELETE /me/post-reservations/{id}": "posting",
  "POST /me/youtube-channel/refresh": "posting",
  "POST /me/works/{id}/youtube-edit": "posting",
  "POST /me/works/{id}/youtube-sync": "posting",

  "POST /reports": "report",

  "POST /me/missions/claim": "claims",
  "POST /me/missions/plaza/claim": "claims",
  "POST /me/missions/recurring/claim": "claims",
  "POST /me/missions/cross-platform/claim": "claims",
  "POST /me/login-bonus/claim": "claims",
  "POST /me/gifts/presents/{id}/claim": "claims",

  "POST /me/rewards/redeem": "purchases",
  "POST /me/rewards/ad-session": "purchases",
  "POST /me/login-bonus/ad-session": "purchases",
  "POST /me/gifts/coupons/redeem": "purchases",
  "POST /me/premium/play/verify": "purchases",
  "POST /me/premium/play/cancel": "purchases",
  "POST /me/premium/msstore/ticket": "purchases",
  "POST /me/premium/msstore/verify": "purchases",

  "POST /me/login-bonus/visit": "background",
  "POST /me/missions/plaza/pulse": "background",
  "POST /me/missions/activity/sync": "background",
  "POST /me/missions/qualified-works/scan": "background",
  "POST /me/missions/edit-session": "background",
  "PUT /users/{id}/push-token": "background",

  "POST /auth/session": "account",
  "DELETE /auth/session": "account",
  "POST /auth/session/revoke-all": "account",
  "POST /account-deletion/verify": "account",
  "POST /account-deletion/submit": "account",
  "POST /account-deletion/status": "account",

  "GET /me/works": "read",
  "GET /me/social": "read",
  "GET /me/bookmarks": "read",
  "GET /me/feed-changes": "read",
  "GET /me/works/{id}": "read",
  "GET /me/post-quota": "read",
  "GET /me/rewards": "read",
  "GET /me/premium/play/availability": "read",
  "GET /me/premium": "read",
  "GET /me/premium/msstore/availability": "read",
  "GET /me/rewards/history": "read",
  "GET /me/rewards/ad-status": "read",
  "GET /me/rewards/quote": "read",
  "GET /me/gifts": "read",
  "GET /me/login-bonus": "read",
  "GET /me/missions/recurring": "read",
  "GET /me/missions/cross-platform": "read",
  "GET /me/missions/plaza": "read",
  "GET /me/missions": "read",
  "GET /me/missions/grid": "read",
  "GET /me/missions/attention": "read",
  "GET /me/missions/activity": "read",
  "GET /me/missions/work-achievements": "read",
  "GET /me/blocks": "read",
  // Also public reads (charged per address); a signed-in caller is
  // counted per account on top, so one account cannot page the lists
  // of many users in a loop either.
  "GET /users/{id}/following": "read",
  "GET /users/{id}/followers": "read",
};

/** Only a search (a non-empty `q`) of the latest works is counted. */
const SEARCH_ROUTE = "GET /works/latest";

/** The bucket a request to [route] (`METHOD /pattern`) is counted in, if any. */
export function rateLimitBucketFor(
  route: string,
  event: APIGatewayProxyEventV2,
): RateLimitBucket | undefined {
  if (route.startsWith("GET /admin/") || route.startsWith("POST /admin/")) {
    return "admin";
  }
  if (route === SEARCH_ROUTE) {
    return (event.queryStringParameters?.q ?? "").trim() ? "search" : undefined;
  }
  return RATE_LIMITED_ROUTES[route];
}

interface Scope {
  bucket: RateLimitBucket;
  charged: boolean;
}

const scope = new AsyncLocalStorage<Scope>();

/** Runs a route with its bucket, so the account is charged once it is known. */
export function withRateLimit<T>(
  bucket: RateLimitBucket | undefined,
  run: () => Promise<T>,
): Promise<T> {
  return bucket ? scope.run({ bucket, charged: false }, run) : run();
}

interface Counter {
  tokens: number;
  atMs: number;
  /** Whether the last refusal in this run of refusals was logged. */
  warned: boolean;
}

/** Least recently used first (a Map keeps insertion order). */
const counters = new Map<string, Counter>();
/** About 100 bytes each; far more accounts than one instance serves. */
export const MAX_RATE_LIMIT_COUNTERS = 20_000;

/**
 * Takes one action from [account]'s [bucket]. Returns 0 when allowed, or the
 * whole seconds to wait until the next action is allowed.
 */
export function takeRateLimitToken(
  bucket: RateLimitBucket,
  account: string,
  nowMs: number = Date.now(),
): number {
  const rule = RATE_LIMIT_RULES[bucket];
  const perMs = rule.refillPerMinute / 60_000;
  const key = `${bucket}\u0000${account}`;
  const previous = counters.get(key);
  // A clock that steps back gives nothing back and takes nothing away.
  const elapsed = previous ? Math.max(0, nowMs - previous.atMs) : 0;
  const tokens = previous
    ? Math.min(rule.capacity, previous.tokens + elapsed * perMs)
    : rule.capacity;
  const allowed = tokens >= 1;
  const warn = !allowed && !previous?.warned;
  const counter: Counter = {
    tokens: allowed ? tokens - 1 : tokens,
    atMs: nowMs,
    warned: !allowed,
  };
  counters.delete(key);
  counters.set(key, counter);
  if (counters.size > MAX_RATE_LIMIT_COUNTERS) {
    // Forgetting an account only gives it a full bucket again.
    const oldest = counters.keys().next().value;
    if (oldest !== undefined) counters.delete(oldest);
  }
  if (warn) {
    // Logged once each time an account runs out in a bucket (not for every
    // refused request): the bucket only, never the account.
    console.warn(`rate-limited: ${bucket}`);
  }
  return allowed ? 0 : Math.max(1, Math.ceil((1 - tokens) / perMs / 1000));
}

/**
 * Charges the request's bucket (if its route has one) to [account], the
 * verified Google `sub`. Throws 429 `RATE_LIMITED` with `Retry-After` when
 * the bucket is empty. Charged at most once per request.
 */
export function chargeRateLimit(account: string): void {
  const current = scope.getStore();
  if (!current || current.charged) return;
  current.charged = true;
  const retryAfterSeconds = takeRateLimitToken(current.bucket, account);
  if (retryAfterSeconds > 0) {
    throw new ApiError(
      429,
      RATE_LIMITED_MESSAGE,
      "RATE_LIMITED",
      { retryAfterSeconds },
      { "retry-after": String(retryAfterSeconds) },
    );
  }
}

/**
 * Charges one request to its source address, before the route runs.
 * Public reads use the `publicRead` bucket; every other route uses the
 * `ip` bucket, so routes with no account to charge yet (invalid tokens,
 * machine callbacks, the account-deletion status poll) are bounded too.
 * Throws 429 `RATE_LIMITED` with `Retry-After` when the address is
 * flooding. A request with no source address (never in production: the
 * Function URL always sets it) shares one bucket rather than escaping
 * the limit. `x-forwarded-for` is not consulted: a direct caller could
 * forge it. Only a hash of the address is kept, in memory.
 */
export function chargeIpRateLimit(
  route: string,
  event: APIGatewayProxyEventV2,
): void {
  const bucket = PUBLIC_READ_ROUTES.has(route) ? "publicRead" : "ip";
  const sourceIp = event.requestContext?.http?.sourceIp;
  const key = typeof sourceIp === "string" && sourceIp
    ? createHash("sha256").update(sourceIp).digest("hex").slice(0, 32)
    : "unknown";
  const retryAfterSeconds = takeRateLimitToken(bucket, key);
  if (retryAfterSeconds > 0) {
    throw new ApiError(
      429,
      RATE_LIMITED_MESSAGE,
      "RATE_LIMITED",
      { retryAfterSeconds },
      { "retry-after": String(retryAfterSeconds) },
    );
  }
}

/** Backwards-compatible name: public reads are charged per address. */
export function chargePublicReadRateLimit(
  route: string,
  event: APIGatewayProxyEventV2,
): void {
  if (!PUBLIC_READ_ROUTES.has(route)) return;
  chargeIpRateLimit(route, event);
}

/** Test support: forgets every counter. */
export function resetRateLimitsForTest(): void {
  counters.clear();
}
