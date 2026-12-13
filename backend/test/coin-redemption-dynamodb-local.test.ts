import { randomUUID } from "node:crypto";
import { beforeAll, afterAll, describe, expect, it, vi } from "vitest";
import {
  CreateTableCommand, DeleteTableCommand, DynamoDBClient,
  waitUntilTableExists,
} from "@aws-sdk/client-dynamodb";
import {
  DynamoDBDocumentClient, GetCommand, PutCommand, QueryCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";

// Real conditional transactions, but ONLY against a disposable localhost table.
// No AWS production identity, real tokens, or real spendable coins are used.
const owner = "N" + "a".repeat(32);
const other = "N" + "b".repeat(32);
const localOptions = {
  endpoint: "http://127.0.0.1:8000",
  region: "ap-northeast-1",
  credentials: { accessKeyId: "localonly", secretAccessKey: "localonly" },
};
const client = new DynamoDBClient(localOptions);
const localDdb = DynamoDBDocumentClient.from(client, {
  marshallOptions: { removeUndefinedValues: true },
});
const table = "niarim-coin-local-" + Date.now();
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async (authorization?: string) => ({
    niarimUserId: authorization === "Bearer other"
      ? "N" + "b".repeat(32) : "N" + "a".repeat(32),
    googleSub: "synthetic-test-only",
    membershipTier: "free",
  })),
  getUser: vi.fn(async () => ({
    itemType: "USER",
    membershipTier: "free",
  })),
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
    ddb: Doc.from(local, {
      marshallOptions: { removeUndefinedValues: true },
    }),
  };
});
import { Keys } from "../src/lib/dynamo";
import {
  AD_PLACEMENT_BENEFITS, COIN_BENEFIT_PRICE_VERSION, INDIVIDUAL_BENEFITS,
  finalBenefitCostCoins,
} from "../src/lib/coinBenefitProposal";
import { redeemIndividualCoins } from "../src/lib/individualCoinRedemption";
import { redeemCoins } from "../src/api/routes/coinRedemption";
import { getMyRewardState } from "../src/api/routes/rewardState";

function event(account: "owner" | "other", body?: object) {
  return {
    headers: { authorization: account === "owner" ? "Bearer owner" : "Bearer other" },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  } as unknown as APIGatewayProxyEventV2;
}
async function get(key: { pk: string; sk: string }) {
  const response = await localDdb.send(new GetCommand({
    TableName: table, Key: key, ConsistentRead: true,
  }));
  return response.Item;
}
function individualInput(requestId: string, targets = ["toneCurve", "levelAdjustment"]) {
  return {
    targets, duration: "week", quantity: 1,
    priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId,
  };
}
async function seedWallet(id: string, balanceCoins: number) {
  await localDdb.send(new PutCommand({
    TableName: table,
    Item: { ...Keys.user(id), itemType: "USER", membershipTier: "free" },
  }));
  await localDdb.send(new PutCommand({
    TableName: table,
    Item: {
      ...Keys.coinWallet(id), itemType: "COIN_WALLET",
      balanceCoins, redeemedCoins: 0,
    },
  }));
}

describe.skipIf(process.env.NIARIM_DYNAMODB_LOCAL_TESTS !== "1")(
  "real coin redemption transactions on disposable DynamoDB Local", () => {
    beforeAll(async () => {
      process.env.TABLE_NAME = table;
      process.env.COIN_PRICE_VERSION = COIN_BENEFIT_PRICE_VERSION;
      process.env.COIN_INDIVIDUAL_REDEMPTION_ENABLED = "true";
      process.env.COIN_INDIVIDUAL_REDEMPTION_REVIEW_APPROVED = "true";
      process.env.COIN_INDIVIDUAL_RIGHTS_CONSUMERS_APPROVED = "true";
      process.env.COIN_REDEMPTION_ENABLED = "true";
      process.env.COIN_REDEMPTION_REVIEW_APPROVED = "true";
      process.env.COIN_FULL_PREMIUM_MONTH_COINS = "55000";
      process.env.COIN_FULL_PREMIUM_YEAR_COINS = "550000";
      process.env.COIN_PREMIUM_ANNUAL_REDEMPTION_ENABLED = "true";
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
      for (const [id, coins] of [[owner, 19690], [other, 200000]] as const) {
        await localDdb.send(new PutCommand({
          TableName: table,
          Item: { ...Keys.user(id), itemType: "USER", membershipTier: "free" },
        }));
        await localDdb.send(new PutCommand({
          TableName: table,
          Item: {
            ...Keys.coinWallet(id), itemType: "COIN_WALLET",
            balanceCoins: coins, redeemedCoins: 0,
          },
        }));
      }
    }, 45_000);

    afterAll(async () => {
      try {
        await client.send(new DeleteTableCommand({ TableName: table }));
      } finally {
        client.destroy();
        localDdb.destroy();
      }
    });

    it("atomically debits the exact server price, grants two owned rights, and deduplicates retries", async () => {
      const requestId = randomUUID();
      const reply = await redeemIndividualCoins(owner, {
        ...individualInput(requestId),
        ...({ costCoins: 1, accountId: other } as Record<string, unknown>),
      });
      expect(JSON.parse(reply.body ?? "{}")).toMatchObject({
        redeemed: true, duplicate: false, costCoins: 17800,
      });
      expect((await get(Keys.coinWallet(owner)))?.balanceCoins).toBe(1890);
      expect((await get(Keys.coinWallet(other)))?.balanceCoins).toBe(200000);
      for (const feature of ["toneCurve", "levelAdjustment"]) {
        const right = await get(Keys.rewardEntitlement(owner, feature));
        expect(right?.status).toBe("active");
        expect(right?.entitlement).toBe(feature);
        expect(right?.expiresAtEpochMs).toBeGreaterThan(Date.now());
        expect(await get(Keys.rewardEntitlement(other, feature))).toBeUndefined();
      }
      const retry = await redeemIndividualCoins(owner, individualInput(requestId));
      expect(JSON.parse(retry.body ?? "{}")).toMatchObject({
        redeemed: true, duplicate: true, costCoins: 17800,
      });
      expect((await get(Keys.coinWallet(owner)))?.balanceCoins).toBe(1890);
      const history = await localDdb.send(new QueryCommand({
        TableName: table,
        KeyConditionExpression: "pk = :owner AND begins_with(sk, :prefix)",
        ExpressionAttributeValues: {
          ":owner": "USER#" + owner, ":prefix": "COIN_HISTORY#",
        },
        ConsistentRead: true,
      }));
      expect(history.Count).toBe(1);
      expect(history.Items?.[0]?.deltaCoins).toBe(-17800);
    }, 30_000);

    it("insufficient funds leaves no receipt, debit, or partial entitlement", async () => {
      const requestId = randomUUID();
      await expect(redeemIndividualCoins(
        owner, individualInput(requestId, ["watermark"]),
      )).rejects.toMatchObject({ code: "REDEMPTION_STATE_CHANGED" });
      expect(await get(Keys.coinTransaction(owner, "redeem-" + requestId)))
        .toBeUndefined();
      expect(await get(Keys.rewardEntitlement(owner, "watermark")))
        .toBeUndefined();
      expect((await get(Keys.coinWallet(owner)))?.balanceCoins).toBe(1890);
    }, 30_000);

    it("expired or paused rights are not returned as active rights", async () => {
      await localDdb.send(new UpdateCommand({
        TableName: table, Key: Keys.rewardEntitlement(owner, "toneCurve"),
        UpdateExpression: "SET expiresAtEpochMs = :expired",
        ExpressionAttributeValues: { ":expired": Date.now() - 1000 },
      }));
      await localDdb.send(new UpdateCommand({
        TableName: table, Key: Keys.rewardEntitlement(owner, "levelAdjustment"),
        UpdateExpression: "SET #s = :paused, pausedRemainingSeconds = :remaining",
        ExpressionAttributeNames: { "#s": "status" },
        ExpressionAttributeValues: { ":paused": "paused", ":remaining": 7200 },
      }));
      const reply = await getMyRewardState(event("owner"));
      const state = JSON.parse(reply.body ?? "{}");
      expect(state.entitlements.some((x: { feature: string }) =>
        x.feature === "toneCurve")).toBe(false);
      expect(state.entitlements).toEqual(expect.arrayContaining([
        expect.objectContaining({
          feature: "levelAdjustment", status: "paused",
          pausedRemainingSeconds: 7200,
        }),
      ]));
      expect((await get(Keys.coinWallet(other)))?.balanceCoins).toBe(200000);
    }, 30_000);

    it("full Premium monthly debits only the other user and cannot double debit", async () => {
      const requestId = randomUUID();
      const body = {
        target: "fullPremium", duration: "month", quantity: 1,
        priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId,
      };
      const reply = await redeemCoins(event("other", body));
      const result = JSON.parse(reply.body ?? "{}");
      expect(result).toMatchObject({
        redeemed: true, duplicate: false, costCoins: 55000,
      });
      expect(result.expiresAtEpochMs).toBeGreaterThan(Date.now());
      expect((await get(Keys.coinWallet(other)))?.balanceCoins).toBe(145000);
      expect((await get(Keys.coinWallet(owner)))?.balanceCoins).toBe(1890);
      expect((await get(Keys.rewardEntitlement(other, "fullPremium")))?.expiresAtEpochMs)
        .toBe(result.expiresAtEpochMs);
      expect((await get(Keys.user(other)))?.coinPremiumExpiresAtEpochMs)
        .toBe(result.expiresAtEpochMs);
      const retry = await redeemCoins(event("other", body));
      expect(JSON.parse(retry.body ?? "{}")).toMatchObject({
        redeemed: true, duplicate: true, costCoins: 55000,
      });
      expect((await get(Keys.coinWallet(other)))?.balanceCoins).toBe(145000);
      const reward = await getMyRewardState(event("other"));
      expect(JSON.parse(reward.body ?? "{}").entitlements).toEqual(
        expect.arrayContaining([
          expect.objectContaining({
            feature: "fullPremium", status: "active",
            expiresAtEpochMs: result.expiresAtEpochMs,
          }),
        ]),
      );
    }, 30_000);
    it("discounted annual Premium extends the existing expiry once at 550,000 Opals", async () => {
      const before = await get(Keys.rewardEntitlement(other, "fullPremium"));
      const previousExpiry = before?.expiresAtEpochMs as number;
      expect(previousExpiry).toBeGreaterThan(Date.now());
      // This top-up exists only in the disposable local test table.
      await localDdb.send(new UpdateCommand({
        TableName: table, Key: Keys.coinWallet(other),
        UpdateExpression: "SET balanceCoins = :balance",
        ExpressionAttributeValues: { ":balance": 650000 },
      }));
      const requestId = randomUUID();
      const body = {
        target: "fullPremium", duration: "month", quantity: 12,
        priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId,
      };
      const response = await redeemCoins(event("other", body));
      const result = JSON.parse(response.body ?? "{}");
      expect(result).toMatchObject({
        redeemed: true, duplicate: false, costCoins: 550000,
      });
      expect(result.expiresAtEpochMs)
        .toBeGreaterThan(previousExpiry + 360 * 86400_000);
      expect((await get(Keys.coinWallet(other)))?.balanceCoins).toBe(100000);
      expect((await get(Keys.rewardEntitlement(other, "fullPremium")))?.expiresAtEpochMs)
        .toBe(result.expiresAtEpochMs);
      const retry = await redeemCoins(event("other", body));
      expect(JSON.parse(retry.body ?? "{}")).toMatchObject({
        redeemed: true, duplicate: true, costCoins: 550000,
      });
      expect((await get(Keys.coinWallet(other)))?.balanceCoins).toBe(100000);
      expect((await get(Keys.coinWallet(owner)))?.balanceCoins).toBe(1890);
    }, 30_000);

    it("redeems every single benefit and debits overlapping ad coverage only once", async () => {
      const individualOwner = "N" + "c".repeat(32);
      const initialBalance = 100_000;
      await localDdb.send(new PutCommand({
        TableName: table,
        Item: {
          ...Keys.user(individualOwner), itemType: "USER", membershipTier: "free",
        },
      }));
      await localDdb.send(new PutCommand({
        TableName: table,
        Item: {
          ...Keys.coinWallet(individualOwner), itemType: "COIN_WALLET",
          balanceCoins: initialBalance, redeemedCoins: 0,
        },
      }));
      let total = 0;
      for (const target of INDIVIDUAL_BENEFITS) {
        const input = {
          ...individualInput(randomUUID(), [target]), duration: "hour",
        };
        const expected = finalBenefitCostCoins(target, "hour", 1);
        const reply = await redeemIndividualCoins(individualOwner, input);
        expect(JSON.parse(reply.body ?? "{}")).toMatchObject({
          redeemed: true, costCoins: expected, targets: [target],
        });
        expect((await get(Keys.rewardEntitlement(individualOwner, target)))?.status)
          .toBe("active");
        expect(await get(Keys.rewardEntitlement(other, target))).toBeUndefined();
        total += expected;
      }

      // All Ads over the running placement benefits: each keeps the time it
      // had left, moved past All Ads (the owner's decision, 2026-12-01).
      const week = 7 * 86_400_000;
      const before = new Map<string, number>();
      for (const target of AD_PLACEMENT_BENEFITS) {
        before.set(target, (await get(
          Keys.rewardEntitlement(individualOwner, target)))?.expiresAtEpochMs as number);
      }
      const allAds = individualInput(randomUUID(), ["allAds"]);
      const reply = await redeemIndividualCoins(individualOwner, allAds);
      const allAdsPrice = finalBenefitCostCoins("allAds", "week", 1);
      const result = JSON.parse(reply.body ?? "{}");
      expect(result).toMatchObject({
        redeemed: true, costCoins: allAdsPrice, targets: ["allAds"],
      });
      expect(result.expiresAtByTarget.allAds - result.activeSinceByTarget.allAds)
        .toBe(week);
      for (const target of AD_PLACEMENT_BENEFITS) {
        const row = await get(Keys.rewardEntitlement(individualOwner, target));
        expect(row?.expiresAtEpochMs).toBe(before.get(target)! + week);
        expect(result.movedByTarget[target]).toBe(before.get(target)! + week);
      }

      // More Canvas Ads adds to its (moved) end.
      const canvasBefore = (await get(
        Keys.rewardEntitlement(individualOwner, "canvasAds")))?.expiresAtEpochMs as number;
      const canvas = individualInput(randomUUID(), ["canvasAds"]);
      const canvasReply = JSON.parse((await redeemIndividualCoins(
        individualOwner, canvas)).body ?? "{}");
      const canvasPrice = finalBenefitCostCoins("canvasAds", "week", 1);
      expect(canvasReply.expiresAtByTarget.canvasAds).toBe(canvasBefore + week);
      expect((await get(Keys.coinWallet(individualOwner)))?.balanceCoins)
        .toBe(initialBalance - total - allAdsPrice - canvasPrice);
    }, 30_000);

    it("Opal Premium moves the single benefits still running past its time", async () => {
      // The owner's decision (2026-12-01): the time they had left is kept.
      await localDdb.send(new UpdateCommand({
        TableName: table, Key: Keys.coinWallet(owner),
        UpdateExpression: "SET balanceCoins = :balance",
        ExpressionAttributeValues: { ":balance": 500000 },
      }));
      const before = new Map<string, number>();
      // All Ads (a bundle, not a single benefit) moves past Premium too.
      for (const [target, days] of [
        ["toneCurve", 3], ["levelAdjustment", 5], ["allAds", 4],
      ] as const) {
        const end = Date.now() + days * 86_400_000;
        await localDdb.send(new PutCommand({ TableName: table, Item: {
          ...Keys.rewardEntitlement(owner, target),
          itemType: "REWARD_ENTITLEMENT", entitlement: target, status: "active",
          expiresAtEpochMs: end,
        } }));
        before.set(target, end);
      }
      const reply = await redeemCoins(event("owner", {
        target: "fullPremium", duration: "week", quantity: 1,
        priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId: randomUUID(),
        utcOffsetMinutes: 540,
      }));
      const result = JSON.parse(reply.body ?? "{}");
      expect(result.redeemed).toBe(true);
      const week = 7 * 86_400_000;
      expect(result.expiresAtEpochMs - result.activeSinceEpochMs).toBe(week);
      for (const [target, end] of before) {
        expect((await get(Keys.rewardEntitlement(owner, target)))?.expiresAtEpochMs)
          .toBe(end + week);
        expect(result.movedByTarget[target]).toBe(end + week);
      }
      const premium = await get(Keys.rewardEntitlement(owner, "fullPremium"));
      expect(premium?.activeSinceEpochMs).toBe(result.activeSinceEpochMs);
      expect((await get(Keys.user(owner)))?.coinPremiumExpiresAtEpochMs)
        .toBe(result.expiresAtEpochMs);
    }, 30_000);

    it("a balance of exactly the price redeems and leaves zero", async () => {
      const id = "N" + "d".repeat(32);
      const price = finalBenefitCostCoins("toneCurve", "week", 1);
      await seedWallet(id, price);
      const reply = await redeemIndividualCoins(
        id, individualInput(randomUUID(), ["toneCurve"]));
      expect(JSON.parse(reply.body ?? "{}")).toMatchObject({
        redeemed: true, duplicate: false, costCoins: price,
      });
      const wallet = await get(Keys.coinWallet(id));
      expect(wallet?.balanceCoins).toBe(0);
      expect(wallet?.redeemedCoins).toBe(price);
      expect((await get(Keys.rewardEntitlement(id, "toneCurve")))?.status)
        .toBe("active");
    }, 30_000);

    it("one Opal short of the price charges and grants nothing", async () => {
      const id = "N" + "e".repeat(32);
      const price = finalBenefitCostCoins("toneCurve", "week", 1);
      await seedWallet(id, price - 1);
      const requestId = randomUUID();
      await expect(redeemIndividualCoins(
        id, individualInput(requestId, ["toneCurve"]),
      )).rejects.toMatchObject({ code: "REDEMPTION_STATE_CHANGED" });
      expect((await get(Keys.coinWallet(id)))?.balanceCoins).toBe(price - 1);
      expect(await get(Keys.rewardEntitlement(id, "toneCurve")))
        .toBeUndefined();
      expect(await get(Keys.coinTransaction(id, "redeem-" + requestId)))
        .toBeUndefined();
    }, 30_000);

    it("the same requestId at the same moment debits exactly once", async () => {
      const id = "N" + "f".repeat(32);
      const price = finalBenefitCostCoins("toneCurve", "week", 1);
      await seedWallet(id, price * 2);
      const requestId = randomUUID();
      const input = individualInput(requestId, ["toneCurve"]);
      const results = await Promise.allSettled([
        redeemIndividualCoins(id, input),
        redeemIndividualCoins(id, input),
      ]);
      // One commits; the other either sees the receipt (duplicate) or is
      // told the state changed. It must never debit a second time.
      const bodies = results
        .filter((r): r is PromiseFulfilledResult<Awaited<
          ReturnType<typeof redeemIndividualCoins>>> =>
          r.status === "fulfilled")
        .map(r => JSON.parse(r.value.body ?? "{}"));
      expect(bodies.length).toBeGreaterThanOrEqual(1);
      expect(bodies.filter(b => b.duplicate === false)).toHaveLength(1);
      for (const body of bodies) {
        expect(body).toMatchObject({ redeemed: true, costCoins: price });
      }
      for (const r of results) {
        if (r.status === "rejected") {
          expect(r.reason).toMatchObject({ code: "REDEMPTION_STATE_CHANGED" });
        }
      }
      expect((await get(Keys.coinWallet(id)))?.balanceCoins).toBe(price);
      // A later retry of the same requestId is the duplicate receipt.
      const retry = await redeemIndividualCoins(id, input);
      expect(JSON.parse(retry.body ?? "{}")).toMatchObject({
        redeemed: true, duplicate: true, costCoins: price,
      });
      expect((await get(Keys.coinWallet(id)))?.balanceCoins).toBe(price);
    }, 30_000);

    it("different requestIds at the same moment cannot overspend", async () => {
      const id = "N" + "g".repeat(32);
      const price = finalBenefitCostCoins("toneCurve", "week", 1);
      // Exactly one of the two exchanges is affordable.
      await seedWallet(id, price);
      const ids = [randomUUID(), randomUUID()];
      const results = await Promise.allSettled(ids.map(requestId =>
        redeemIndividualCoins(id, individualInput(requestId, ["toneCurve"]))));
      const fulfilled = results.filter(r => r.status === "fulfilled");
      const rejected = results.filter(r => r.status === "rejected");
      expect(fulfilled).toHaveLength(1);
      expect(rejected).toHaveLength(1);
      expect((rejected[0] as PromiseRejectedResult).reason)
        .toMatchObject({ code: "REDEMPTION_STATE_CHANGED" });
      expect((await get(Keys.coinWallet(id)))?.balanceCoins).toBe(0);
      // Exactly one receipt exists: the losing request left nothing behind.
      const receipts = await Promise.all(ids.map(requestId =>
        get(Keys.coinTransaction(id, "redeem-" + requestId))));
      expect(receipts.filter(Boolean)).toHaveLength(1);
      expect((await get(Keys.rewardEntitlement(id, "toneCurve")))?.status)
        .toBe("active");
    }, 30_000);

  },
);
