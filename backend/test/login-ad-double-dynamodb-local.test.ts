// The login bonus double-reward ad chain against DynamoDB Local, with real
// ECDSA-signed AdMob callbacks and real transaction conditions: the daily
// claim's ticket, fifteen double rewards (the sixteenth refused), an ad that
// was started but never completed using none of the fifteen, replayed
// callbacks crediting once, and a fresh count on the next Japan day.
// Run with NIARIM_DYNAMODB_LOCAL_TESTS=1 and DynamoDB Local on port 8000.
import { createSign, generateKeyPairSync, randomBytes } from "node:crypto";
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from "vitest";
import {
  CreateTableCommand, DeleteTableCommand, DynamoDBClient, waitUntilTableExists,
} from "@aws-sdk/client-dynamodb";
import { DynamoDBDocumentClient, GetCommand, PutCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";

const { publicKeys } = vi.hoisted(() => ({ publicKeys: vi.fn() }));
const owner = "N" + "d".repeat(32);
const options = {
  endpoint: "http://127.0.0.1:8000",
  region: "ap-northeast-1",
  credentials: { accessKeyId: "localonly", secretAccessKey: "localonly" },
};
const rawClient = new DynamoDBClient(options);
const db = DynamoDBDocumentClient.from(rawClient, {
  marshallOptions: { removeUndefinedValues: true },
});
const table = "niarim-login-ad-double-local-" + Date.now();
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({
    niarimUserId: "N" + "d".repeat(32), googleSub: "test-only", membershipTier: "free",
  })),
}));
vi.mock("../src/lib/dynamo", async (original) => {
  const source = await original<typeof import("../src/lib/dynamo")>();
  const { DynamoDBClient: Client } = await import("@aws-sdk/client-dynamodb");
  const { DynamoDBDocumentClient: Doc } = await import("@aws-sdk/lib-dynamodb");
  return {
    ...source,
    ddb: Doc.from(new Client({
      endpoint: "http://127.0.0.1:8000",
      region: "ap-northeast-1",
      credentials: { accessKeyId: "localonly", secretAccessKey: "localonly" },
    }), { marshallOptions: { removeUndefinedValues: true } }),
  };
});
vi.mock("../src/lib/admobSsv", async (original) => ({
  ...(await original<typeof import("../src/lib/admobSsv")>()),
  admobPublicKeys: publicKeys,
}));
import { Keys } from "../src/lib/dynamo";
import {
  getRewardedAdStatus, receiveRewardedAdSsv, startLoginAdDoubleSession,
} from "../src/api/routes/rewardedAd";
import { claimMyLoginBonus } from "../src/api/routes/loginBonus";
import { jstLoginDay } from "../src/lib/loginBonusCatalog";
import { jstDayEndMs } from "../src/lib/loginAdDouble";

const pair = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const keyId = 913777;
const unit = "ca-app-pub-1111111111111111/2222222222";
const request = (body?: unknown) => ({
  headers: { authorization: "Bearer owner" },
  requestContext: { http: { sourceIp: "203.0.113.20" } },
  ...(body === undefined ? {} : { body: JSON.stringify(body) }),
}) as unknown as APIGatewayProxyEventV2;
const parse = (value: { body?: string | null }) => JSON.parse(value.body ?? "{}");
function callback(customData: string, transactionId: string, timestamp = Date.now()) {
  const original = [
    "ad_network=12345",
    "ad_unit=2222222222",
    "custom_data=" + encodeURIComponent(customData),
    "reward_amount=10",
    "reward_item=coins",
    "timestamp=" + timestamp,
    "transaction_id=" + transactionId,
  ].join("&");
  const sign = createSign("SHA256");
  sign.update(original, "utf8");
  sign.end();
  return {
    ...request(),
    rawQueryString: original + "&signature=" +
      sign.sign(pair.privateKey).toString("base64url") + "&key_id=" + keyId,
  } as APIGatewayProxyEventV2;
}
async function read(key: { pk: string; sk: string }) {
  return (await db.send(new GetCommand({ TableName: table, Key: key, ConsistentRead: true }))).Item;
}
async function visitToday() {
  await db.send(new PutCommand({
    TableName: table,
    Item: {
      ...Keys.loginBonusState(owner), itemType: "LOGIN_BONUS_STATE_V1",
      totalDays: 3, lastVisitedDay: jstLoginDay(),
    },
  }));
}
type Offer = { ticket: string; rewardCoins: number; offerVersion: string; remaining: number };
const start = async (offer: Offer) => parse(await startLoginAdDoubleSession(request({
  ticket: offer.ticket, rewardCoins: offer.rewardCoins, offerVersion: offer.offerVersion,
})));
const status = async (customData: string) => parse(await getRewardedAdStatus({
  ...request(), queryStringParameters: { nonce: customData.split(".").at(-1)! },
} as unknown as APIGatewayProxyEventV2));
const txId = () => randomBytes(16).toString("hex");

describe.skipIf(process.env.NIARIM_DYNAMODB_LOCAL_TESTS !== "1")(
  "login bonus double-reward ads against disposable DynamoDB Local", () => {
    beforeAll(async () => {
      process.env.TABLE_NAME = table;
      process.env.ADMOB_REWARDED_AD_UNIT_ID = unit;
      process.env.REWARDED_AD_SSV_ENABLED = "true";
      process.env.REWARDED_AD_REVIEW_APPROVED = "true";
      process.env.REWARDED_AD_DAILY_LIMIT = "unlimited";
      process.env.LOGIN_BONUS_CLAIMS_ENABLED = "true";
      process.env.LOGIN_BONUS_REWARDS_REVIEW_APPROVED = "true";
      publicKeys.mockResolvedValue(new Map([[
        keyId, pair.publicKey.export({ type: "spki", format: "pem" }).toString(),
      ]]));
      await rawClient.send(new CreateTableCommand({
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
      await waitUntilTableExists({ client: rawClient, maxWaitTime: 30 }, { TableName: table });
    }, 45000);
    afterEach(() => { vi.useRealTimers(); });
    afterAll(async () => {
      try {
        await rawClient.send(new DeleteTableCommand({ TableName: table }));
      } finally {
        rawClient.destroy();
        db.destroy();
      }
    });

    it("pays fifteen double rewards a day, each once, and refuses the sixteenth", async () => {
      await visitToday();
      const claim = parse(await claimMyLoginBonus(request({ kind: "daily" })));
      expect(claim).toMatchObject({ claimed: true, awardedCoins: 10 });
      let offer: Offer = claim.adDouble;
      expect(offer).toMatchObject({ rewardCoins: 20, remaining: 15, limit: 15 });
      const first = offer;

      // An ad that was started but never completed (no fill, closed early):
      // starting again with the same ticket rebinds it and uses nothing up.
      const abandoned = await start(offer);
      let balance = 10;
      for (let step = 1; step <= 15; step++) {
        const session = await start(offer);
        expect(session.rewardCoins, `step ${step}`).toBe(20);
        expect(session.loginAdDoubleRemaining).toBe(16 - step);
        const transaction = txId();
        expect(parse(await receiveRewardedAdSsv(callback(session.customData, transaction))))
          .toEqual({ credited: true });
        balance += 20;
        // Google retries lost acknowledgments: the replay is settled, not paid.
        expect(parse(await receiveRewardedAdSsv(callback(session.customData, transaction))))
          .toEqual({ credited: true, duplicate: true });
        const settled = await status(session.customData);
        expect(settled).toMatchObject({ credited: true, creditedCoins: 20, doubled: true });
        if (step < 15) {
          expect(settled.adDouble).toMatchObject({ rewardCoins: 20, remaining: 15 - step });
          expect(settled.adDouble.ticket).not.toBe(offer.ticket);
          // A spent ticket cannot start another double ad.
          await expect(start(offer)).rejects.toMatchObject({ code: "LOGIN_AD_DOUBLE_ENDED" });
          offer = settled.adDouble;
        } else {
          expect(settled.adDouble).toBeNull();
        }
      }
      // The sixteenth is refused with any ticket the app ever saw.
      await expect(start(offer)).rejects.toMatchObject({ code: "LOGIN_AD_DOUBLE_ENDED" });
      await expect(start(first)).rejects.toMatchObject({ code: "LOGIN_AD_DOUBLE_ENDED" });
      const chain = await read(Keys.loginAdDouble(owner));
      expect(chain).toMatchObject({ granted: 15, chainDay: jstLoginDay() });
      expect(chain).not.toHaveProperty("ticketId");
      expect(chain?.ttl).toBe(Math.floor(jstDayEndMs(jstLoginDay()) / 1000) + 2 * 86_400);

      // The abandoned session's ad turns up after all: an ordinary reward,
      // and still not one of the fifteen.
      expect(parse(await receiveRewardedAdSsv(callback(abandoned.customData, txId()))))
        .toEqual({ credited: true });
      balance += 10;
      expect(await status(abandoned.customData))
        .toMatchObject({ creditedCoins: 10, doubled: false, adDouble: null });
      expect((await read(Keys.loginAdDouble(owner)))?.granted).toBe(15);

      const wallet = await read(Keys.coinWallet(owner));
      expect(wallet?.balanceCoins).toBe(balance);
      expect(wallet?.rewardedEarnedCoins).toBe(15 * 20 + 10);
      const history = (await db.send(new QueryCommand({
        TableName: table,
        KeyConditionExpression: "pk = :owner AND begins_with(sk, :history)",
        ExpressionAttributeValues: { ":owner": "USER#" + owner, ":history": "COIN_HISTORY#" },
        ConsistentRead: true,
      }))).Items ?? [];
      expect(history.filter((row) => row.source === "rewarded-ad-double")).toHaveLength(15);
      expect(history.filter((row) => row.source === "rewarded-ad-double")
        .every((row) => row.deltaCoins === 20)).toBe(true);
      expect(history.filter((row) => row.source === "rewarded-ad")).toHaveLength(1);
      expect(history.filter((row) => row.source === "login-bonus")).toHaveLength(1);
    }, 120000);

    it("ends the ticket with the Japan day and counts afresh after the next day's claim", async () => {
      const today = jstLoginDay();
      const chain = await read(Keys.loginAdDouble(owner));
      expect(chain?.chainDay).toBe(today);
      // A ticket is only valid on its own day.
      const tomorrow = jstDayEndMs(today);
      await db.send(new PutCommand({
        TableName: table,
        Item: { ...chain, ticketId: "0f8fad5b-d9cb-469f-a165-70867728950e", granted: 3 },
      }));
      const lateOffer = {
        ticket: "0f8fad5b-d9cb-469f-a165-70867728950e", rewardCoins: 20,
        offerVersion: "launch-v1-10-coins", remaining: 12,
      };
      const lateSession = await start(lateOffer);
      const watchedAt = Date.now();
      vi.useFakeTimers({ toFake: ["Date"] });
      vi.setSystemTime(tomorrow);
      await expect(start(lateOffer)).rejects.toMatchObject({ code: "LOGIN_AD_DOUBLE_ENDED" });

      await visitToday();
      const claim = parse(await claimMyLoginBonus(request({ kind: "daily" })));
      expect(claim.day).toBe(jstLoginDay(tomorrow));
      expect(claim.adDouble).toMatchObject({ remaining: 15, expiresAtEpochMs: jstDayEndMs(jstLoginDay(tomorrow)) });
      expect(await read(Keys.loginAdDouble(owner)))
        .toMatchObject({ granted: 0, chainDay: jstLoginDay(tomorrow), ticketId: claim.adDouble.ticket });

      // Yesterday's session is still paid, as an ordinary ad, without
      // touching the new day's count.
      expect(parse(await receiveRewardedAdSsv(callback(lateSession.customData, txId(), watchedAt))))
        .toEqual({ credited: true });
      expect(await status(lateSession.customData)).toMatchObject({ creditedCoins: 10, doubled: false });
      const session = await start(claim.adDouble);
      expect(parse(await receiveRewardedAdSsv(callback(session.customData, txId()))))
        .toEqual({ credited: true });
      expect(await status(session.customData))
        .toMatchObject({ creditedCoins: 20, doubled: true, adDouble: { remaining: 14 } });
      expect((await read(Keys.loginAdDouble(owner)))?.granted).toBe(1);
    }, 60000);
  });
