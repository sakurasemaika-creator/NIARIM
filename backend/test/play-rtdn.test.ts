import { createHash } from "node:crypto";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

/**
 * RTDN (POST /play/rtdn): Pub/Sub push deliveries are trusted only with
 * the configured service account's OIDC token, the notification body is
 * only a hint that is re-queried at Google, and a voided notice is
 * cross-checked against the voided-purchases list before Premium ends.
 */

const fake = vi.hoisted(() => ({
  current: null as unknown,
  googleLookup: vi.fn(),
  voidedLookup: vi.fn(),
  oidcPayload: null as Record<string, unknown> | null,
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send: (command: unknown) =>
    (fake.current as FakeDynamo).send(command) },
}));
vi.mock("google-auth-library", () => ({
  OAuth2Client: class {
    async verifyIdToken({ audience }: { audience: string }) {
      if (!fake.oidcPayload || fake.oidcPayload.aud !== audience) {
        throw new Error("bad audience");
      }
      return { getPayload: () => fake.oidcPayload };
    }
  },
  GoogleAuth: class {},
}));
vi.mock("../src/lib/playVerification", async (original) => ({
  ...(await original<typeof import("../src/lib/playVerification")>()),
  queryGooglePlaySubscription: fake.googleLookup,
  queryGooglePlayVoidedPurchaseTokens: fake.voidedLookup,
}));
import { receivePlayRtdn } from "../src/api/routes/playRtdn";
import { playObfuscatedAccountId } from "../src/lib/playVerification";

const OWNER = `N${"c".repeat(32)}`;
const TOKEN = "rtdn-purchase-token-1234567890";
const AUDIENCE = "https://example.test/play/rtdn";
const SA = "niarim-rtdn@niarim-513201.iam.gserviceaccount.com";
const EXPIRY = Date.parse("2028-01-01T00:00:00Z");

let db: FakeDynamo;

function seed(bound = true) {
  db = new FakeDynamo();
  fake.current = db;
  db.put({
    pk: `USER#${OWNER}`, sk: "META", itemType: "USER",
    niarimUserId: OWNER, googleSub: "sub-c", membershipTier: "free",
    playPremiumTokenHash:
      createHash("sha256").update(TOKEN).digest("hex"),
    playPremiumProductId: "niarim_premium_monthly",
    playPremiumExpiresAtEpochMs: EXPIRY - 30 * 86_400_000,
    playPremiumVerifiedUntilEpochMs: 0, playPremiumCheckedAtMs: 0,
  });
  if (bound) {
    db.put({
      pk: `PLAY_PURCHASE#${createHash("sha256").update(TOKEN).digest("hex")}`,
      sk: "META", itemType: "PLAY_PURCHASE_TOKEN", niarimUserId: OWNER,
      verifiedAtMs: 0,
    });
  }
}

function delivery(notification: unknown, authorization?: string) {
  return {
    headers: authorization ? { authorization } : {},
    body: JSON.stringify({
      message: {
        data: Buffer.from(JSON.stringify(notification)).toString("base64"),
        messageId: "1",
      },
      subscription: "projects/niarim-513201/subscriptions/rtdn",
    }),
  } as unknown as APIGatewayProxyEventV2;
}

const subscriptionNotice = {
  version: "1.0", packageName: "com.niarim.niarim",
  eventTimeMillis: String(Date.now()),
  subscriptionNotification: {
    version: "1.0", notificationType: 2, // SUBSCRIPTION_RENEWED
    purchaseToken: TOKEN, subscriptionId: "niarim_premium_monthly",
  },
};
const voidedNotice = {
  version: "1.0", packageName: "com.niarim.niarim",
  eventTimeMillis: String(Date.now()),
  voidedPurchaseNotification: {
    purchaseToken: TOKEN, orderId: "GPA.1234", productType: 1,
    refundType: 1,
  },
};

beforeEach(() => {
  process.env.TABLE_NAME = "rtdn-test-table";
  process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
  process.env.PLAY_ANDROID_PACKAGE_NAME = "com.niarim.niarim";
  process.env.PLAY_WIF_AUDIENCE =
    "//iam.googleapis.com/projects/123456789/locations/global/workloadIdentityPools/play-tests/providers/aws-lambda";
  process.env.PLAY_VERIFIER_SERVICE_ACCOUNT =
    "niarim-play-test@play-ci.iam.gserviceaccount.com";
  process.env.PLAY_RTDN_AUDIENCE = AUDIENCE;
  process.env.PLAY_RTDN_SERVICE_ACCOUNT_EMAIL = SA;
  fake.oidcPayload = { aud: AUDIENCE, email: SA, email_verified: true };
  fake.googleLookup.mockReset();
  fake.googleLookup.mockResolvedValue({
    subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
    lineItems: [{
      productId: "niarim_premium_monthly",
      expiryTime: new Date(EXPIRY).toISOString(),
      autoRenewingPlan: { autoRenewEnabled: true },
    }],
    externalAccountIdentifiers: {
      obfuscatedExternalAccountId: playObfuscatedAccountId(OWNER),
    },
  });
  fake.voidedLookup.mockReset();
  fake.voidedLookup.mockResolvedValue([]);
  seed();
});

describe("RTDN delivery authentication", () => {
  it("refuses everything while RTDN is unconfigured", async () => {
    delete process.env.PLAY_RTDN_AUDIENCE;
    await expect(receivePlayRtdn(
      delivery(subscriptionNotice, "Bearer oidc")))
      .rejects.toMatchObject({ code: "PLAY_RTDN_DISABLED" });
    expect(fake.googleLookup).not.toHaveBeenCalled();
  });

  it("refuses a delivery without the service account's OIDC token", async () => {
    await expect(receivePlayRtdn(delivery(subscriptionNotice)))
      .rejects.toMatchObject({ code: "PLAY_RTDN_UNAUTHENTICATED" });
    fake.oidcPayload = {
      aud: AUDIENCE, email: "attacker@example.com", email_verified: true,
    };
    await expect(receivePlayRtdn(
      delivery(subscriptionNotice, "Bearer oidc")))
      .rejects.toMatchObject({ code: "PLAY_RTDN_UNAUTHENTICATED" });
    expect(fake.googleLookup).not.toHaveBeenCalled();
    expect(db.get(`USER#${OWNER}`, "META")?.playPremiumExpiresAtEpochMs)
      .toBe(EXPIRY - 30 * 86_400_000);
  });

  it("acknowledges test notifications and other packages", async () => {
    const test = await receivePlayRtdn(delivery({
      packageName: "com.niarim.niarim", testNotification: { version: "1.0" },
    }, "Bearer oidc"));
    expect(JSON.parse(test.body ?? "{}")).toMatchObject({ test: true });
    const other = await receivePlayRtdn(delivery({
      ...subscriptionNotice, packageName: "com.example.other",
    }, "Bearer oidc"));
    expect(JSON.parse(other.body ?? "{}")).toMatchObject({ ignored: true });
    expect(fake.googleLookup).not.toHaveBeenCalled();
  });
});

describe("RTDN subscription re-query", () => {
  it("re-queries Google and records the renewed term on the bound account", async () => {
    const result = await receivePlayRtdn(
      delivery(subscriptionNotice, "Bearer oidc"));
    expect(JSON.parse(result.body ?? "{}"))
      .toMatchObject({ received: true, bound: true, recorded: true });
    expect(fake.googleLookup).toHaveBeenCalledWith(
      "com.niarim.niarim", TOKEN);
    const user = db.get(`USER#${OWNER}`, "META");
    expect(user?.playPremiumExpiresAtEpochMs).toBe(EXPIRY);
    expect(user?.playPremiumVerifiedUntilEpochMs as number)
      .toBeGreaterThan(Date.now());
  });

  it("acknowledges a purchase this server never bound, without querying", async () => {
    seed(false);
    const result = await receivePlayRtdn(
      delivery(subscriptionNotice, "Bearer oidc"));
    expect(JSON.parse(result.body ?? "{}"))
      .toMatchObject({ received: true, bound: false });
    expect(fake.googleLookup).not.toHaveBeenCalled();
  });

  it("does not record a purchase bound to another account at Google", async () => {
    fake.googleLookup.mockResolvedValue({
      subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
      lineItems: [{
        productId: "niarim_premium_monthly",
        expiryTime: new Date(EXPIRY).toISOString(),
      }],
      externalAccountIdentifiers: {
        obfuscatedExternalAccountId: playObfuscatedAccountId("Nsomeone-else"),
      },
    });
    const result = await receivePlayRtdn(
      delivery(subscriptionNotice, "Bearer oidc"));
    expect(JSON.parse(result.body ?? "{}"))
      .toMatchObject({ bound: true, recorded: false });
    expect(db.get(`USER#${OWNER}`, "META")?.playPremiumExpiresAtEpochMs)
      .toBe(EXPIRY - 30 * 86_400_000);
  });

  it("answers 503 when Google cannot be re-queried, so Pub/Sub redelivers", async () => {
    fake.googleLookup.mockRejectedValue(new Error("unavailable"));
    await expect(receivePlayRtdn(
      delivery(subscriptionNotice, "Bearer oidc")))
      .rejects.toMatchObject({
        statusCode: 503, code: "PLAY_RTDN_REQUERY_UNAVAILABLE",
      });
  });
});

describe("RTDN voided-purchase reconciliation", () => {
  it("ends Premium at once when Google lists the token as voided", async () => {
    fake.voidedLookup.mockResolvedValue([TOKEN]);
    const result = await receivePlayRtdn(
      delivery(voidedNotice, "Bearer oidc"));
    expect(JSON.parse(result.body ?? "{}"))
      .toMatchObject({ bound: true, voided: true, cleared: true });
    const user = db.get(`USER#${OWNER}`, "META");
    expect(user?.playPremiumExpiresAtEpochMs).toBe(0);
    expect(user?.playPremiumVerifiedUntilEpochMs).toBe(0);
  });

  it("keeps the record when Google does not list the token as voided", async () => {
    fake.voidedLookup.mockResolvedValue(["some-other-token"]);
    const result = await receivePlayRtdn(
      delivery(voidedNotice, "Bearer oidc"));
    expect(JSON.parse(result.body ?? "{}"))
      .toMatchObject({ bound: true, voided: false });
    expect(db.get(`USER#${OWNER}`, "META")?.playPremiumExpiresAtEpochMs)
      .toBe(EXPIRY - 30 * 86_400_000);
  });

  it("answers 503 when the voided list cannot be read", async () => {
    fake.voidedLookup.mockRejectedValue(new Error("unavailable"));
    await expect(receivePlayRtdn(delivery(voidedNotice, "Bearer oidc")))
      .rejects.toMatchObject({
        statusCode: 503, code: "PLAY_RTDN_REQUERY_UNAVAILABLE",
      });
    expect(db.get(`USER#${OWNER}`, "META")?.playPremiumExpiresAtEpochMs)
      .toBe(EXPIRY - 30 * 86_400_000);
  });
});
