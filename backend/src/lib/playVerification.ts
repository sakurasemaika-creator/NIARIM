import { createHash, timingSafeEqual } from "node:crypto";
import { GoogleAuth, OAuth2Client } from "google-auth-library";

export const PLAY_PACKAGE_NAME = "com.niarim.niarim" as const;
export const PLAY_SUBSCRIPTION_PRODUCTS = [
  "niarim_premium_monthly", "niarim_premium_yearly",
] as const;
export type PlayProductId = (typeof PLAY_SUBSCRIPTION_PRODUCTS)[number];

/**
 * Derive access exclusively from Google's subscription state, matching product
 * ID and the actual expiry. Canceled-but-not-expired is still active; pending,
 * paused, on hold, refunded or expired must not grant Premium.
 */
export function evaluatePlaySubscription(
  raw: unknown, productId: PlayProductId, nowMs: number,
): { active: boolean; expiresAtEpochMs: number | null; autoRenewing: boolean } {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
    throw new Error("Invalid Play response");
  }
  const data = raw as {subscriptionState?: unknown; lineItems?: unknown};
  if (!Array.isArray(data.lineItems) || data.lineItems.length > 20) {
    throw new Error("Invalid Play subscription items");
  }
  let expiry = 0;
  let autoRenewing = false;
  for (const value of data.lineItems) {
    if (value === null || typeof value !== "object") continue;
    const item = value as {
      productId?: unknown; expiryTime?: unknown; autoRenewingPlan?: unknown;
    };
    if (item.productId !== productId || typeof item.expiryTime !== "string") continue;
    const ms = Date.parse(item.expiryTime);
    if (Number.isSafeInteger(ms) && ms > expiry) {
      expiry = ms;
      const plan = item.autoRenewingPlan as { autoRenewEnabled?: unknown } | undefined;
      autoRenewing = plan !== null && typeof plan === "object" &&
        plan.autoRenewEnabled === true;
    }
  }
  const active = (data.subscriptionState === "SUBSCRIPTION_STATE_ACTIVE" ||
    data.subscriptionState === "SUBSCRIPTION_STATE_CANCELED" ||
    data.subscriptionState === "SUBSCRIPTION_STATE_IN_GRACE_PERIOD") &&
    expiry > nowMs;
  // A cancelled subscription runs to its end but does not renew.
  return {
    active, expiresAtEpochMs: expiry > 0 ? expiry : null,
    autoRenewing: active && autoRenewing &&
      data.subscriptionState === "SUBSCRIPTION_STATE_ACTIVE",
  };
}

/**
 * The obfuscated account id the app passes to Google Play Billing as
 * `applicationUserName` (Billing's obfuscatedAccountId) when it opens
 * checkout for this NIARIM account. It is a one-way hash of the account
 * id, never the id itself or any personal data, and exactly Google's
 * 64-character limit. The server hands it to the signed-in account only
 * (availability answer); a purchase made while signed in as account A
 * therefore carries A's value, and presenting that purchase token while
 * signed in as B is refused at verify/cancel time even before the
 * token-owner row is consulted.
 */
export function playObfuscatedAccountId(niarimUserId: string): string {
  return createHash("sha256")
    .update(`niarim-play-account:${niarimUserId}`, "utf8")
    .digest("hex");
}

/** The obfuscatedExternalAccountId of a subscriptionsv2 answer, if any. */
export function playExternalAccountId(raw: unknown): string | null {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null;
  const identifiers = (raw as { externalAccountIdentifiers?: unknown })
    .externalAccountIdentifiers;
  if (!identifiers || typeof identifiers !== "object" ||
      Array.isArray(identifiers)) return null;
  const value = (identifiers as { obfuscatedExternalAccountId?: unknown })
    .obfuscatedExternalAccountId;
  return typeof value === "string" && value.length > 0 ? value : null;
}

/**
 * Whether a subscriptionsv2 answer may be recorded for this account.
 * A purchase carrying another account's obfuscated id never may. A
 * purchase carrying none is a legacy purchase made before the app set
 * the id (or by an older app); it stays acceptable so existing
 * subscribers are not cut off, and the hashed-token owner row still
 * binds it to the first account that verified it.
 */
export function playPurchaseBelongsToAccount(
  raw: unknown, niarimUserId: string,
): boolean {
  const external = playExternalAccountId(raw);
  if (external === null) return true;
  const expected = Buffer.from(playObfuscatedAccountId(niarimUserId), "utf8");
  const presented = Buffer.from(external, "utf8");
  return presented.length === expected.length &&
    timingSafeEqual(presented, expected);
}

/** The subscription state string of a subscriptionsv2 answer, if present. */
export function playSubscriptionState(raw: unknown): string | null {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null;
  const state = (raw as { subscriptionState?: unknown }).subscriptionState;
  return typeof state === "string" ? state : null;
}

/** Separate, keyless Google Play credentials. FCM's sender account must
 * not silently become a payment-verification identity.
 * The service account needs Google Play Console API access and this AWS
 * Lambda execution role must be permitted to impersonate it via Google WIF.
 */
export function playWorkloadIdentityConfig():
    { audience: string; serviceAccount: string } | null {
  const audience = process.env.PLAY_WIF_AUDIENCE ?? "";
  const serviceAccount = process.env.PLAY_VERIFIER_SERVICE_ACCOUNT ?? "";
  if (!/^\/\/iam\.googleapis\.com\/projects\/[0-9]+\/locations\/global\/workloadIdentityPools\/[A-Za-z0-9_-]+\/providers\/[A-Za-z0-9_-]+$/.test(audience) ||
      !/^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+\.iam\.gserviceaccount\.com$/.test(serviceAccount)) {
    return null;
  }
  return { audience, serviceAccount };
}

/** ADC/workload identity only; never embed keys or raw purchase tokens in app. */
function createPlayApiClient() {
  const credential = playWorkloadIdentityConfig();
  if (!credential) {
    throw new Error("Google Play workload identity is not configured");
  }
  // AWS4-signed subject tokens are exchanged for short-lived Google tokens;
  // no long-lived Google private keys are stored in Lambda, CDK or Flutter.
  // gaxios has no timeout by default. The token exchange (STS, then
  // impersonation) and the Play API call run serially on the API Lambda
  // (10 second limit), so each request gets 3 seconds.
  return new GoogleAuth({
    scopes: ["https://www.googleapis.com/auth/androidpublisher"],
  }).fromJSON({
    type: "external_account",
    universe_domain: "googleapis.com",
    audience: credential.audience,
    subject_token_type: "urn:ietf:params:aws:token-type:aws4_request",
    token_url: "https://sts.googleapis.com/v1/token",
    credential_source: {
      environment_id: "aws1",
      region_url: "http://169.254.169.254/latest/meta-data/placement/availability-zone",
      url: "http://169.254.169.254/latest/meta-data/iam/security-credentials",
      regional_cred_verification_url:
        "https://sts.{region}.amazonaws.com?Action=GetCallerIdentity&Version=2011-06-15",
    },
    service_account_impersonation_url:
      `https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/${credential.serviceAccount}:generateAccessToken`,
  } as any, { transporterOptions: { timeout: 3_000 } } as any);
}

export async function queryGooglePlaySubscription(
  packageName: typeof PLAY_PACKAGE_NAME, purchaseToken: string,
): Promise<unknown> {
  const client = createPlayApiClient();
  const url = "https://androidpublisher.googleapis.com/androidpublisher/v3/" +
    "applications/" + encodeURIComponent(packageName) +
    "/purchases/subscriptionsv2/tokens/" + encodeURIComponent(purchaseToken);
  const response = await client.request({ url, method: "GET" });
  return response.data;
}

/**
 * Cancels auto-renewal through the same keyless identity as verification.
 * Cancellation lives only on the v1 subscriptions resource (subscriptionsv2
 * has no cancel); the purchase stays valid until its paid period ends.
 * Google rejects cancelling an already-cancelled subscription, so callers
 * re-read the state afterwards and treat CANCELED as success.
 */
export async function cancelGooglePlaySubscription(
  packageName: typeof PLAY_PACKAGE_NAME, productId: PlayProductId,
  purchaseToken: string,
): Promise<void> {
  const client = createPlayApiClient();
  const url = "https://androidpublisher.googleapis.com/androidpublisher/v3/" +
    "applications/" + encodeURIComponent(packageName) +
    "/purchases/subscriptions/" + encodeURIComponent(productId) +
    "/tokens/" + encodeURIComponent(purchaseToken) + ":cancel";
  await client.request({ url, method: "POST", data: {} });
}

/**
 * The purchase tokens Google lists as voided (refunded / charged back)
 * since `startTimeMs`, from purchases.voidedpurchases.list. This is the
 * reconciliation source when a voided-purchase RTDN is missed or when a
 * subscription answer still looks active after a refund: the caller
 * compares hashes, so raw tokens never leave this module's caller
 * except as the one token it already holds. Pages are followed with a
 * hard cap; an answer that cannot be read throws instead of silently
 * reporting "not voided".
 */
export function voidedPurchaseTokens(raw: unknown): {
  tokens: string[]; nextPageToken: string | null;
} {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
    throw new Error("Invalid Play voided-purchases response");
  }
  const data = raw as {
    voidedPurchases?: unknown;
    tokenPagination?: { nextPageToken?: unknown };
  };
  if (data.voidedPurchases !== undefined &&
      !Array.isArray(data.voidedPurchases)) {
    throw new Error("Invalid Play voided-purchases response");
  }
  const tokens: string[] = [];
  for (const entry of data.voidedPurchases ?? []) {
    if (entry && typeof entry === "object" &&
        typeof (entry as { purchaseToken?: unknown }).purchaseToken ===
          "string") {
      tokens.push((entry as { purchaseToken: string }).purchaseToken);
    }
  }
  const next = data.tokenPagination?.nextPageToken;
  return {
    tokens,
    nextPageToken: typeof next === "string" && next.length > 0 ? next : null,
  };
}

export async function queryGooglePlayVoidedPurchaseTokens(
  packageName: typeof PLAY_PACKAGE_NAME, startTimeMs: number,
): Promise<string[]> {
  const client = createPlayApiClient();
  const tokens: string[] = [];
  let pageToken: string | null = null;
  // At most 10 pages of 100: a voided list larger than that inside the
  // reconciliation window is an operator problem, not a reason to loop
  // (and spend API quota) forever inside one notification.
  for (let page = 0; page < 10; page++) {
    const url = "https://androidpublisher.googleapis.com/androidpublisher/v3/" +
      "applications/" + encodeURIComponent(packageName) +
      "/purchases/voidedpurchases?startTime=" +
      encodeURIComponent(String(Math.max(0, Math.floor(startTimeMs)))) +
      "&maxResults=100" +
      (pageToken ? "&token=" + encodeURIComponent(pageToken) : "");
    const response = await client.request({ url, method: "GET" });
    const parsed = voidedPurchaseTokens(response.data);
    tokens.push(...parsed.tokens);
    pageToken = parsed.nextPageToken;
    if (pageToken === null) return tokens;
  }
  throw new Error("Play voided-purchases list is too large to reconcile");
}

/**
 * Real-time Developer Notifications arrive as Pub/Sub push deliveries.
 * The endpoint is public (Function URL, no IAM), so the delivery is
 * trusted only when it carries the OIDC token Pub/Sub mints for the
 * push subscription's service account: audience is this endpoint's URL
 * and the verified email is that service account. Both are configured
 * by the owner (PLAY_RTDN_AUDIENCE / PLAY_RTDN_SERVICE_ACCOUNT_EMAIL);
 * unset means RTDN is off and every delivery is refused, never
 * processed unauthenticated.
 */
export function playRtdnConfig():
    { audience: string; serviceAccountEmail: string } | null {
  const audience = (process.env.PLAY_RTDN_AUDIENCE ?? "").trim();
  const serviceAccountEmail =
    (process.env.PLAY_RTDN_SERVICE_ACCOUNT_EMAIL ?? "").trim().toLowerCase();
  if (!/^https:\/\/[^\s]+$/.test(audience) ||
      !/^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+\.iam\.gserviceaccount\.com$/
        .test(serviceAccountEmail)) {
    return null;
  }
  return { audience, serviceAccountEmail };
}

// Same gaxios default as auth.ts: no timeout unless one is set.
const rtdnOauthClient = new OAuth2Client({
  transporterOptions: { timeout: 5_000 },
});

export async function verifyPlayRtdnDelivery(
  authorizationHeader: string | undefined,
): Promise<boolean> {
  const config = playRtdnConfig();
  if (!config) return false;
  if (!authorizationHeader?.startsWith("Bearer ")) return false;
  const idToken = authorizationHeader.slice("Bearer ".length);
  if (!idToken || idToken.length > 8192 || /[\r\n]/.test(idToken)) {
    return false;
  }
  try {
    const ticket = await rtdnOauthClient.verifyIdToken({
      idToken, audience: config.audience,
    });
    const payload = ticket.getPayload();
    return payload?.email_verified === true &&
      typeof payload.email === "string" &&
      payload.email.trim().toLowerCase() === config.serviceAccountEmail;
  } catch {
    return false;
  }
}
