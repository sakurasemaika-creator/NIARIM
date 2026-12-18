// Limits counted in the Lambda instance's memory: a flood from one
// signed-in account is turned away with 429 before it reads or writes the
// table, and the public reads anyone may make signed out are bounded per
// source address, far above a shared-address crowd.
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

const { send, tokenPayload, readParameter } = vi.hoisted(() => ({
  send: vi.fn(),
  tokenPayload: { sub: "google-sub-a", iat: 1500 } as Record<string, unknown>,
  readParameter: vi.fn(async () => "admin@example.com"),
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("google-auth-library", () => ({
  OAuth2Client: class {
    async verifyIdToken({ idToken }: { idToken: string }) {
      return { getPayload: () => ({ ...tokenPayload, sub: idToken }) };
    }
  },
}));
vi.mock("../src/lib/ssmParameters", () => ({
  readSecureParameter: readParameter,
}));

import { handler, routeSignatures } from "../src/api/handler";
import { tryAuthenticate, verifyGoogleIdentity } from "../src/lib/auth";
import {
  PUBLIC_READ_ROUTES,
  RATE_LIMIT_RULES,
  RATE_LIMITED_MESSAGE,
  RATE_LIMITED_ROUTES,
  chargeIpRateLimit,
  chargePublicReadRateLimit,
  rateLimitBucketFor,
  resetRateLimitsForTest,
  takeRateLimitToken,
  withRateLimit,
} from "../src/lib/rateLimit";
import { ApiError, errorToResponse } from "../src/lib/response";

function event(method: string, path: string, init: { token?: string; query?: Record<string, string>; body?: unknown; sourceIp?: string } = {}) {
  return {
    version: "2.0",
    rawPath: path,
    rawQueryString: "",
    headers: init.token ? { authorization: `Bearer ${init.token}` } : {},
    queryStringParameters: init.query,
    body: init.body === undefined ? undefined : JSON.stringify(init.body),
    isBase64Encoded: false,
    requestContext: { http: { method, path, sourceIp: init.sourceIp } },
  } as unknown as APIGatewayProxyEventV2;
}

beforeEach(() => {
  resetRateLimitsForTest();
  send.mockReset();
  readParameter.mockReset().mockResolvedValue("admin@example.com");
  delete tokenPayload.email;
  delete tokenPayload.email_verified;
  // Every table call fails loudly, so a request that reaches the table shows.
  send.mockRejectedValue(new Error("table reached"));
  process.env.GOOGLE_CLIENT_ID = "test-client";
  process.env.TABLE_NAME = "test-table";
});

afterEach(() => {
  vi.restoreAllMocks();
});

describe("token buckets", () => {
  it("allows the capacity at once, then refills at the per-minute rate", () => {
    const rule = RATE_LIMIT_RULES.report;
    const t0 = 1_000_000;
    for (let i = 0; i < rule.capacity; i++) expect(takeRateLimitToken("report", "a", t0)).toBe(0);
    const wait = takeRateLimitToken("report", "a", t0);
    expect(wait).toBe(Math.ceil(60 / rule.refillPerMinute));
    // Waiting that long gives one action back.
    expect(takeRateLimitToken("report", "a", t0 + wait * 1000)).toBe(0);
    expect(takeRateLimitToken("report", "a", t0 + wait * 1000)).toBeGreaterThan(0);
  });

  it("counts each account and each bucket apart", () => {
    const t0 = 5_000_000;
    for (let i = 0; i < RATE_LIMIT_RULES.report.capacity; i++) takeRateLimitToken("report", "a", t0);
    expect(takeRateLimitToken("report", "a", t0)).toBeGreaterThan(0);
    expect(takeRateLimitToken("report", "b", t0)).toBe(0);
    expect(takeRateLimitToken("social", "a", t0)).toBe(0);
  });

  it("a clock that steps back gives nothing back", () => {
    const t0 = 9_000_000;
    for (let i = 0; i < RATE_LIMIT_RULES.report.capacity; i++) takeRateLimitToken("report", "a", t0);
    expect(takeRateLimitToken("report", "a", t0 - 3_600_000)).toBeGreaterThan(0);
  });

  it("logs the bucket once per run of refusals, never the account", () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    const t0 = 2_000_000;
    for (let i = 0; i < RATE_LIMIT_RULES.report.capacity + 5; i++) takeRateLimitToken("report", "secret-sub", t0);
    expect(warn).toHaveBeenCalledTimes(1);
    expect(String(warn.mock.calls[0][0])).toBe("rate-limited: report");
    expect(JSON.stringify(warn.mock.calls)).not.toContain("secret-sub");
  });
});

describe("charging through sign-in", () => {
  it("charges once per request, only on a route with a bucket", async () => {
    const capacity = RATE_LIMIT_RULES.report.capacity;
    for (let i = 0; i < capacity; i++) {
      await withRateLimit("report", async () => {
        await verifyGoogleIdentity("Bearer a");
        await verifyGoogleIdentity("Bearer a"); // a second check in the same request
      });
    }
    const refused = await withRateLimit("report", () => verifyGoogleIdentity("Bearer a"))
      .then(() => null, (error: unknown) => error);
    expect(refused).toBeInstanceOf(ApiError);
    expect((refused as ApiError).statusCode).toBe(429);
    // A direct token check outside an HTTP route scope has no bucket.
    for (let i = 0; i < 50; i++) await verifyGoogleIdentity("Bearer a");
  });

  it("a limited account is told so on an optional sign-in, not read as signed out", async () => {
    for (let i = 0; i < RATE_LIMIT_RULES.search.capacity; i++) {
      await withRateLimit("search", () => verifyGoogleIdentity("Bearer a"));
    }
    const error = await withRateLimit("search", () => tryAuthenticate("Bearer a"))
      .then(() => null, (e: unknown) => e);
    expect((error as ApiError).code).toBe("RATE_LIMITED");
    // Any other sign-in failure is still read as signed out.
    expect(await tryAuthenticate("Basic nope")).toBeNull();
  });
});

describe("the API", () => {
  it("answers 429 with Retry-After before touching the table", async () => {
    const capacity = RATE_LIMIT_RULES.report.capacity;
    for (let i = 0; i < capacity; i++) {
      const res = await handler(event("POST", "/reports", { token: "flooder", body: {} }));
      expect(res.statusCode).not.toBe(429);
    }
    const callsBefore = send.mock.calls.length;
    const res = await handler(event("POST", "/reports", { token: "flooder", body: {} }));
    expect(res.statusCode).toBe(429);
    expect(Number(res.headers?.["retry-after"])).toBeGreaterThanOrEqual(1);
    expect(JSON.parse(res.body ?? "{}")).toMatchObject({
      code: "RATE_LIMITED",
      error: RATE_LIMITED_MESSAGE,
      retryAfterSeconds: Number(res.headers?.["retry-after"]),
    });
    expect(send.mock.calls.length).toBe(callsBefore);
    // Another account is not affected.
    const other = await handler(event("POST", "/reports", { token: "someone-else", body: {} }));
    expect(other.statusCode).not.toBe(429);
  });

  it("rejects missing admin authentication before SSM and rate-limits verified admin requests", async () => {
    const unauthenticated = await handler(event("GET", "/admin/me"));
    expect(unauthenticated.statusCode).toBe(401);
    expect(readParameter).not.toHaveBeenCalled();

    tokenPayload.email = "admin@example.com";
    tokenPayload.email_verified = true;
    const capacity = RATE_LIMIT_RULES.admin.capacity;
    for (let i = 0; i < capacity; i++) {
      await handler(event("GET", "/admin/me", { token: "admin-user" }));
    }
    const parameterReadsBeforeRefusal = readParameter.mock.calls.length;
    const refused = await handler(event("GET", "/admin/me", { token: "admin-user" }));
    expect(refused.statusCode).toBe(429);
    expect(readParameter).toHaveBeenCalledTimes(parameterReadsBeforeRefusal);
  });

  it("limits signed-in searches but not anonymous reads or plain listings", async () => {
    for (let i = 0; i < RATE_LIMIT_RULES.search.capacity; i++) {
      await handler(event("GET", "/works/latest", { token: "searcher", query: { q: "cat" } }));
    }
    const limited = await handler(event("GET", "/works/latest", { token: "searcher", query: { q: "cat" } }));
    expect(limited.statusCode).toBe(429);
    // The latest list without a query is not counted against the account,
    // and ordinary anonymous reading stays far under the address limit.
    expect((await handler(event("GET", "/works/latest", { token: "searcher" }))).statusCode).not.toBe(429);
    for (let i = 0; i < 100; i++) {
      const res = await handler(event("GET", "/works/latest", { query: { q: "cat" } }));
      expect(res.statusCode).not.toBe(429);
    }
  });

  it("bounds a public-read flood from one address before the table", async () => {
    const capacity = RATE_LIMIT_RULES.publicRead.capacity;
    for (let i = 0; i < capacity; i++) {
      chargePublicReadRateLimit(
        "GET /works/latest",
        event("GET", "/works/latest", { sourceIp: "203.0.113.9" }),
      );
    }
    const callsBefore = send.mock.calls.length;
    const refused = await handler(
      event("GET", "/works/latest", { sourceIp: "203.0.113.9" }));
    expect(refused.statusCode).toBe(429);
    expect(Number(refused.headers?.["retry-after"])).toBeGreaterThanOrEqual(1);
    expect(JSON.parse(refused.body ?? "{}")).toMatchObject({
      code: "RATE_LIMITED",
    });
    expect(send.mock.calls.length).toBe(callsBefore);
    // Another address, and a signed-in caller at another address, go on.
    expect((await handler(
      event("GET", "/works/latest", { sourceIp: "203.0.113.10" }),
    )).statusCode).not.toBe(429);
    // Non-public routes are not charged to the public-read bucket;
    // they have their own per-address bucket (next test).
    expect(() => chargePublicReadRateLimit(
      "POST /reports",
      event("POST", "/reports", { sourceIp: "203.0.113.9" }),
    )).not.toThrow();
  });

  it("bounds a signed-in read flood per account before the table", async () => {
    const capacity = RATE_LIMIT_RULES.read.capacity;
    for (let i = 0; i < capacity; i++) {
      const res = await handler(event("GET", "/me/missions", { token: "reader" }));
      expect(res.statusCode).not.toBe(429);
    }
    const callsBefore = send.mock.calls.length;
    const refused = await handler(event("GET", "/me/social", { token: "reader" }));
    expect(refused.statusCode).toBe(429);
    expect(JSON.parse(refused.body ?? "{}")).toMatchObject({ code: "RATE_LIMITED" });
    expect(send.mock.calls.length).toBe(callsBefore);
    // Another account still reads.
    expect((await handler(event("GET", "/me/missions", { token: "other" })))
      .statusCode).not.toBe(429);
  });

  it("bounds machine callbacks, the status poll and invalid tokens per address", async () => {
    const ip = "203.0.113.20";
    // Charge until refused: refill during the charging loop itself can
    // hand tokens back under load, so a fixed capacity count may leave
    // the bucket non-empty when the handler calls start.
    for (let i = 0; ; i++) {
      try {
        chargeIpRateLimit("POST /inquiries", event("POST", "/inquiries", { sourceIp: ip }));
      } catch {
        expect(i).toBeGreaterThanOrEqual(RATE_LIMIT_RULES.ip.capacity);
        break;
      }
    }
    const callsBefore = send.mock.calls.length;
    for (const [method, path] of [
      ["POST", "/inquiries"],
      ["POST", "/account-deletion/status"],
      ["POST", "/play/rtdn"],
      ["GET", "/admob/ssv"],
      ["GET", "/triage-bot/reports"],
      ["GET", "/me/missions"], // an invalid-token flood is bounded too
      ["GET", "/no-such-route"],
    ] as const) {
      const res = await handler(event(method, path, { sourceIp: ip, body: {} }));
      expect(res.statusCode, path).toBe(429);
    }
    expect(send.mock.calls.length).toBe(callsBefore);
    // Another address is unaffected.
    expect((await handler(event("POST", "/account-deletion/status",
      { sourceIp: "203.0.113.21", body: {} }))).statusCode).not.toBe(429);
  });

  it("the 429 response carries the header and the usual JSON body", () => {
    const res = errorToResponse(new ApiError(429, RATE_LIMITED_MESSAGE, "RATE_LIMITED", { retryAfterSeconds: 7 }, { "retry-after": "7" }));
    expect(res.headers).toMatchObject({ "retry-after": "7", "content-type": "application/json; charset=utf-8" });
  });
});

describe("which routes are limited", () => {
  // No account bucket: the machine-auth routes (bounded per address by
  // the ip bucket instead) and the public reads anyone may make signed
  // out (bounded per address; a signed-in search and the own follow
  // lists are counted per account on top). Every other route, reads
  // included, must name an account bucket.
  const exempt = (signature: string) => {
    const [, path] = signature.split(" ");
    if (path.startsWith("/admin/")) return false;
    if (path.startsWith("/triage-bot/")) return true;
    if (signature === "POST /inquiries") return true; // server-to-server, shared secret
    if (signature === "GET /admob/ssv") return true; // Google's signed callback
    if (signature === "POST /play/rtdn") return true; // Pub/Sub push, OIDC-authenticated
    if (signature === "GET /works/latest") return true; // plain listing; search is counted
    if (signature === "GET /users/{id}/following") return false;
    if (signature === "GET /users/{id}/followers") return false;
    return PUBLIC_READ_ROUTES.has(signature);
  };

  it("every route has an account bucket or a stated exemption, and every bucket names a real route", () => {
    const signatures = new Set(routeSignatures);
    for (const signature of routeSignatures) {
      const [method, path] = signature.split(" ");
      const bucket = rateLimitBucketFor(signature, event(method, path));
      if (exempt(signature)) {
        expect(bucket, signature).toBeUndefined();
      } else {
        expect(bucket, signature).toBeDefined();
      }
    }
    for (const signature of Object.keys(RATE_LIMITED_ROUTES)) {
      expect(signatures.has(signature), signature).toBe(true);
    }
  });

  it("the public reads counted per address are real routes", () => {
    const signatures = new Set(routeSignatures);
    for (const signature of PUBLIC_READ_ROUTES) {
      expect(signatures.has(signature), signature).toBe(true);
    }
    expect(PUBLIC_READ_ROUTES.has("GET /works/latest")).toBe(true);
    expect(PUBLIC_READ_ROUTES.has("GET /me/works")).toBe(false);
    expect(PUBLIC_READ_ROUTES.has("GET /admin/reports")).toBe(false);
  });

  it("signed-in reads are counted, public reads only per address", () => {
    expect(rateLimitBucketFor("GET /me/missions", event("GET", "/me/missions"))).toBe("read");
    expect(rateLimitBucketFor("GET /me/social", event("GET", "/me/social"))).toBe("read");
    expect(rateLimitBucketFor("GET /users/{id}/following", event("GET", "/users/x/following"))).toBe("read");
    expect(rateLimitBucketFor("POST /auth/session/revoke-all",
      event("POST", "/auth/session/revoke-all"))).toBe("account");
  });

  it("only a search with a query is counted among the public reads", () => {
    expect(rateLimitBucketFor("GET /admin/me", event("GET", "/admin/me"))).toBe("admin");
    expect(rateLimitBucketFor("POST /admin/reports/{id}/hide", event("POST", "/admin/reports/x/hide"))).toBe("admin");
    expect(rateLimitBucketFor("GET /works/latest", event("GET", "/works/latest", { query: { q: " cat " } }))).toBe("search");
    expect(rateLimitBucketFor("GET /works/latest", event("GET", "/works/latest", { query: { q: "  " } }))).toBeUndefined();
    expect(rateLimitBucketFor("GET /works/{id}/playback-status", event("GET", "/works/x/playback-status"))).toBeUndefined();
  });
});
