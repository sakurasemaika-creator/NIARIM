import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import {
  CreateTableCommand, DeleteTableCommand, DynamoDBClient,
  waitUntilTableExists,
} from "@aws-sdk/client-dynamodb";
import {
  DynamoDBDocumentClient, GetCommand, PutCommand,
} from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";

// While a Google Play subscription runs, Opal Premium and single benefits do
// not run down: their time left moves past each verified period (the
// owner's decision, 2026-12-01). Real conditional transactions on a
// disposable localhost table only; Google Play is not contacted.
const owner = "N" + "p".repeat(32);
const localOptions = {
  endpoint: "http://127.0.0.1:8000",
  region: "ap-northeast-1",
  credentials: { accessKeyId: "localonly", secretAccessKey: "localonly" },
};
const client = new DynamoDBClient(localOptions);
const localDdb = DynamoDBDocumentClient.from(client, {
  marshallOptions: { removeUndefinedValues: true },
});
const table = "niarim-play-shift-local-" + Date.now();
const { googleLookup } = vi.hoisted(() => ({ googleLookup: vi.fn() }));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({
    niarimUserId: "N" + "p".repeat(32), googleSub: "synthetic-test-only",
    membershipTier: "free",
  })),
}));
vi.mock("../src/lib/playVerification", async original => ({
  ...(await original<typeof import("../src/lib/playVerification")>()),
  queryGooglePlaySubscription: googleLookup,
}));
vi.mock("../src/lib/dynamo", async (original) => {
  const source = await original<typeof import("../src/lib/dynamo")>();
  const { DynamoDBClient: Client } = await import("@aws-sdk/client-dynamodb");
  const { DynamoDBDocumentClient: Doc } = await import("@aws-sdk/lib-dynamodb");
  const local = new Client({
    endpoint: "http://127.0.0.1:8000",
    region: "ap-northeast-1",
    credentials: { accessKeyId: "localonly", secretAccessKey: "localonly" },
  });
  return {
    ...source,
    ddb: Doc.from(local, { marshallOptions: { removeUndefinedValues: true } }),
  };
});
import { Keys } from "../src/lib/dynamo";
import { verifyMyPlayPremium } from "../src/api/routes/playPremium";

const productId = "niarim_premium_monthly";
const DAY = 86_400_000;
const request = () => ({
  headers: { authorization: "Bearer owner" },
  body: JSON.stringify({ productId, purchaseToken: "local-play-token-1234567890" }),
}) as unknown as APIGatewayProxyEventV2;
async function get(key: { pk: string; sk: string }) {
  return (await localDdb.send(new GetCommand({
    TableName: table, Key: key, ConsistentRead: true,
  }))).Item;
}
function playUntil(iso: string) {
  googleLookup.mockResolvedValue({
    subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
    lineItems: [{ productId, expiryTime: iso,
      autoRenewingPlan: { autoRenewEnabled: true } }],
  });
}

describe.skipIf(process.env.NIARIM_DYNAMODB_LOCAL_TESTS !== "1")(
  "Opal time left moves past a Google Play subscription on DynamoDB Local", () => {
    beforeAll(async () => {
      process.env.TABLE_NAME = table;
      process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
      process.env.PLAY_ANDROID_PACKAGE_NAME = "com.niarim.niarim";
      process.env.PLAY_WIF_AUDIENCE =
        "//iam.googleapis.com/projects/123456789/locations/global/workloadIdentityPools/play-tests/providers/aws-lambda";
      process.env.PLAY_VERIFIER_SERVICE_ACCOUNT =
        "niarim-play-test@play-ci.iam.gserviceaccount.com";
      await client.send(new CreateTableCommand({
        TableName: table, BillingMode: "PAY_PER_REQUEST",
        AttributeDefinitions: [
          { AttributeName: "pk", AttributeType: "S" },
          { AttributeName: "sk", AttributeType: "S" },
        ],
        KeySchema: [
          { AttributeName: "pk", KeyType: "HASH" },
          { AttributeName: "sk", KeyType: "RANGE" },
        ],
      }));
      await waitUntilTableExists({ client, maxWaitTime: 30 }, { TableName: table });
    }, 45_000);

    afterAll(async () => {
      try {
        await client.send(new DeleteTableCommand({ TableName: table }));
      } finally {
        client.destroy();
        localDdb.destroy();
      }
    });

    it("moves each running Opal entitlement past each new period, once", async () => {
      const now = Date.now();
      const premiumEnd = now + 10 * DAY;
      const toneEnd = now + 3 * DAY;
      const allAdsEnd = now + 4 * DAY;
      await localDdb.send(new PutCommand({ TableName: table, Item: {
        ...Keys.user(owner), itemType: "USER", membershipTier: "free",
        coinPremiumExpiresAtEpochMs: premiumEnd,
      } }));
      for (const [target, end, since] of [
        ["fullPremium", premiumEnd, now - DAY],
        ["toneCurve", toneEnd, now - 2 * DAY],
        // All Ads is a bundle, not a single benefit: it moves too.
        ["allAds", allAdsEnd, now - DAY],
        ["canvasAds", now - DAY, now - 8 * DAY],
      ] as const) {
        await localDdb.send(new PutCommand({ TableName: table, Item: {
          ...Keys.rewardEntitlement(owner, target),
          itemType: "REWARD_ENTITLEMENT", entitlement: target, status: "active",
          expiresAtEpochMs: end, activeSinceEpochMs: since,
        } }));
      }
      const firstEnd = Date.parse("2030-01-01T00:00:00Z");
      playUntil("2030-01-01T00:00:00Z");
      const first = JSON.parse((await verifyMyPlayPremium(request())).body ?? "{}");
      expect(first.verified).toBe(true);
      expect(first.autoRenewing).toBe(true);
      expect(typeof first.serverTimeEpochMs).toBe("number");

      const premium = await get(Keys.rewardEntitlement(owner, "fullPremium"));
      const tone = await get(Keys.rewardEntitlement(owner, "toneCurve"));
      const canvas = await get(Keys.rewardEntitlement(owner, "canvasAds"));
      const covered = firstEnd - first.serverTimeEpochMs;
      expect(premium?.expiresAtEpochMs).toBe(premiumEnd + covered);
      expect(premium?.activeSinceEpochMs).toBe(now - DAY);
      expect(tone?.expiresAtEpochMs).toBe(toneEnd + covered);
      expect((await get(Keys.rewardEntitlement(owner, "allAds")))?.expiresAtEpochMs)
        .toBe(allAdsEnd + covered);
      // Already ended: not moved.
      expect(canvas?.expiresAtEpochMs).toBe(now - DAY);
      const user = await get(Keys.user(owner));
      expect(user?.playShiftedUntilEpochMs).toBe(firstEnd);
      expect(user?.coinPremiumExpiresAtEpochMs).toBe(premiumEnd + covered);

      // The same period checked again moves nothing.
      await verifyMyPlayPremium(request());
      expect((await get(Keys.rewardEntitlement(owner, "fullPremium")))?.expiresAtEpochMs)
        .toBe(premiumEnd + covered);

      // A renewal by a month moves them by that month.
      const renewed = Date.parse("2030-02-01T00:00:00Z");
      playUntil("2030-02-01T00:00:00Z");
      await verifyMyPlayPremium(request());
      expect((await get(Keys.rewardEntitlement(owner, "fullPremium")))?.expiresAtEpochMs)
        .toBe(premiumEnd + covered + (renewed - firstEnd));
      expect((await get(Keys.rewardEntitlement(owner, "toneCurve")))?.expiresAtEpochMs)
        .toBe(toneEnd + covered + (renewed - firstEnd));
      expect((await get(Keys.rewardEntitlement(owner, "allAds")))?.expiresAtEpochMs)
        .toBe(allAdsEnd + covered + (renewed - firstEnd));
      expect((await get(Keys.user(owner)))?.playShiftedUntilEpochMs).toBe(renewed);
    }, 30_000);
  },
);
