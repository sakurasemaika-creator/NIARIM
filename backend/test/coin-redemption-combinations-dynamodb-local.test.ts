import { randomUUID } from "node:crypto";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import {
  CreateTableCommand, DeleteTableCommand, DynamoDBClient,
  waitUntilTableExists,
} from "@aws-sdk/client-dynamodb";
import {
  DynamoDBDocumentClient, GetCommand, PutCommand, UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";

// Combination audit of Opal benefit exchange (2026-12-14): overlapping Full
// Premium / single benefits / All Ads, Play subscription overlap, balance
// boundaries, retries, concurrent requests and account separation, checked
// against real conditional transactions on a disposable localhost table.
// Expected balances and expiry shifts are stated per scenario; Google Play
// is not contacted.
const localOptions = {
  endpoint: "http://127.0.0.1:8000",
  region: "ap-northeast-1",
  credentials: { accessKeyId: "localonly", secretAccessKey: "localonly" },
};
const client = new DynamoDBClient(localOptions);
const localDdb = DynamoDBDocumentClient.from(client, {
  marshallOptions: { removeUndefinedValues: true },
});
const table = "niarim-coin-combo-local-" + Date.now();
const { playAnswer, playCancel, playExpiryByUser } = vi.hoisted(() => ({
  playAnswer: { current: null as unknown },
  playCancel: vi.fn(async () => {}),
  playExpiryByUser: new Map<string, number>(),
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async (authorization?: string) => ({
    niarimUserId: (authorization ?? "").replace("Bearer ", ""),
    googleSub: "synthetic-test-only",
    membershipTier: "free",
  })),
  getUser: vi.fn(async (id: string) => ({
    itemType: "USER",
    membershipTier: "free",
    ...(playExpiryByUser.has(id)
      ? { playPremiumExpiresAtEpochMs: playExpiryByUser.get(id) } : {}),
  })),
}));
vi.mock("../src/lib/playVerification", async original => ({
  ...(await original<typeof import("../src/lib/playVerification")>()),
  queryGooglePlaySubscription: vi.fn(async () => playAnswer.current),
  cancelGooglePlaySubscription: playCancel,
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
  COIN_BENEFIT_PRICE_VERSION, finalBenefitCostCoins,
} from "../src/lib/coinBenefitProposal";
import { redeemIndividualCoins } from "../src/lib/individualCoinRedemption";
import { redeemCoins } from "../src/api/routes/coinRedemption";
import { getMyRewardState } from "../src/api/routes/rewardState";
import {
  cancelMyPlayPremium, verifyMyPlayPremium,
} from "../src/api/routes/playPremium";

const DAY = 86_400_000;
const HOUR = 3_600_000;
let seq = 0;
const freshUser = () => "N" + String(++seq).padStart(32, "0");
const sleep = (ms: number) => new Promise(r => setTimeout(r, ms));

function event(user: string, body?: object) {
  return {
    headers: { authorization: "Bearer " + user },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  } as unknown as APIGatewayProxyEventV2;
}
async function get(key: { pk: string; sk: string }) {
  return (await localDdb.send(new GetCommand({
    TableName: table, Key: key, ConsistentRead: true,
  }))).Item;
}
async function seed(
  user: string, balanceCoins: number,
  rows: [string, number, number?][] = [],
  userExtra: Record<string, unknown> = {},
) {
  await localDdb.send(new PutCommand({
    TableName: table,
    Item: {
      ...Keys.user(user), itemType: "USER", membershipTier: "free",
      ...userExtra,
    },
  }));
  await localDdb.send(new PutCommand({
    TableName: table,
    Item: {
      ...Keys.coinWallet(user), itemType: "COIN_WALLET",
      balanceCoins, redeemedCoins: 0,
    },
  }));
  for (const [target, end, since] of rows) {
    await localDdb.send(new PutCommand({
      TableName: table,
      Item: {
        ...Keys.rewardEntitlement(user, target),
        itemType: "REWARD_ENTITLEMENT", entitlement: target,
        status: "active", expiresAtEpochMs: end,
        ...(since === undefined ? {} : { activeSinceEpochMs: since }),
      },
    }));
  }
}
const balance = async (user: string) =>
  (await get(Keys.coinWallet(user)))?.balanceCoins as number;
const row = (user: string, target: string) =>
  get(Keys.rewardEntitlement(user, target));
const fullBody = (duration: string, quantity: number, requestId = randomUUID()) => ({
  target: "fullPremium", duration, quantity,
  priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId, utcOffsetMinutes: 540,
});
const indBody = (
  targets: string[], duration: string, quantity: number,
  requestId = randomUUID(),
) => ({
  targets, duration, quantity,
  priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId, utcOffsetMinutes: 540,
});
const bodyOf = (reply: { body?: string }) => JSON.parse(reply.body ?? "{}");
const playEvent = (user: string) => event(user, {
  productId: "niarim_premium_monthly",
  purchaseToken: "combo-play-token-" + user,
});
function playState(state: string, expiryMs: number) {
  playAnswer.current = {
    subscriptionState: state,
    lineItems: [{
      productId: "niarim_premium_monthly",
      expiryTime: new Date(expiryMs).toISOString(),
      autoRenewingPlan: { autoRenewEnabled: state.endsWith("ACTIVE") },
    }],
  };
}

describe.skipIf(process.env.NIARIM_DYNAMODB_LOCAL_TESTS !== "1")(
  "Opal exchange combinations on disposable DynamoDB Local", () => {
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

    it("Full over running singles, All Ads and a waiting placement keeps every remainder", async () => {
      const user = freshUser();
      const now = Date.now();
      const toneEnd = now + 3 * DAY;
      const allAdsEnd = now + 4 * DAY;
      const canvasStart = allAdsEnd; // waiting behind All Ads
      const canvasEnd = now + 6 * DAY;
      const expiredEnd = now - DAY;
      await seed(user, 100_000, [
        ["toneCurve", toneEnd, now - DAY],
        ["allAds", allAdsEnd, now - DAY],
        ["canvasAds", canvasEnd, canvasStart],
        ["watermark", expiredEnd, now - 8 * DAY],
      ]);
      const price = finalBenefitCostCoins("fullPremium", "week", 1);
      const result = bodyOf(await redeemCoins(event(user, fullBody("week", 1))));
      expect(result).toMatchObject({ redeemed: true, duplicate: false, costCoins: price });
      expect(result.expiresAtEpochMs - result.activeSinceEpochMs).toBe(7 * DAY);
      expect(await balance(user)).toBe(100_000 - price);
      // Each covered remainder moves past the bought week, exactly.
      expect((await row(user, "toneCurve"))?.expiresAtEpochMs).toBe(toneEnd + 7 * DAY);
      expect((await row(user, "allAds"))?.expiresAtEpochMs).toBe(allAdsEnd + 7 * DAY);
      const canvas = await row(user, "canvasAds");
      expect(canvas?.expiresAtEpochMs).toBe(canvasEnd + 7 * DAY);
      expect(canvas?.activeSinceEpochMs).toBe(canvasStart + 7 * DAY);
      expect(result.movedByTarget).toEqual({
        toneCurve: toneEnd + 7 * DAY,
        allAds: allAdsEnd + 7 * DAY,
        canvasAds: canvasEnd + 7 * DAY,
      });
      // Already ended: untouched and not listed as moved.
      expect((await row(user, "watermark"))?.expiresAtEpochMs).toBe(expiredEnd);
      const state = bodyOf(await getMyRewardState(event(user)));
      const byFeature = Object.fromEntries(
        state.entitlements.map((e: { feature: string }) => [e.feature, e]));
      expect(byFeature.fullPremium.expiresAtEpochMs).toBe(result.expiresAtEpochMs);
      expect(byFeature.canvasAds.activeSinceEpochMs).toBe(canvasStart + 7 * DAY);
      expect(byFeature.watermark).toBeUndefined();
      expect(state.balanceCoins).toBe(100_000 - price);
    }, 30_000);

    it("single, then Full, then single again: starts queue behind what covers them", async () => {
      const user = freshUser();
      await seed(user, 500_000);
      // Tone for a week from now.
      const tone1 = bodyOf(await redeemIndividualCoins(
        user, indBody(["toneCurve"], "week", 1)));
      const toneStart = tone1.activeSinceByTarget.toneCurve;
      expect(tone1.expiresAtByTarget.toneCurve - toneStart).toBe(7 * DAY);
      // Full for a day: tone's remainder moves one day later.
      const full1 = bodyOf(await redeemCoins(event(user, fullBody("day", 1))));
      expect(full1.movedByTarget.toneCurve)
        .toBe(tone1.expiresAtByTarget.toneCurve + DAY);
      // Watermark bought during Full starts when Full ends.
      const wm = bodyOf(await redeemIndividualCoins(
        user, indBody(["watermark"], "day", 2)));
      expect(wm.activeSinceByTarget.watermark).toBe(full1.expiresAtEpochMs);
      expect(wm.expiresAtByTarget.watermark)
        .toBe(full1.expiresAtEpochMs + 2 * DAY);
      // More Full (an hour) extends Full's end and pushes both singles.
      const full2 = bodyOf(await redeemCoins(event(user, fullBody("hour", 1))));
      expect(full2.activeSinceEpochMs).toBe(full1.activeSinceEpochMs);
      expect(full2.expiresAtEpochMs).toBe(full1.expiresAtEpochMs + HOUR);
      expect((await row(user, "toneCurve"))?.expiresAtEpochMs)
        .toBe(tone1.expiresAtByTarget.toneCurve + DAY + HOUR);
      const wmRow = await row(user, "watermark");
      expect(wmRow?.activeSinceEpochMs).toBe(full1.expiresAtEpochMs + HOUR);
      expect(wmRow?.expiresAtEpochMs).toBe(full1.expiresAtEpochMs + 2 * DAY + HOUR);
      // More tone adds to tone's (moved) end, keeping its original start.
      const tone2 = bodyOf(await redeemIndividualCoins(
        user, indBody(["toneCurve"], "day", 1)));
      expect(tone2.expiresAtByTarget.toneCurve)
        .toBe(tone1.expiresAtByTarget.toneCurve + 2 * DAY + HOUR);
      expect(tone2.activeSinceByTarget.toneCurve).toBe(toneStart);
      const spent = finalBenefitCostCoins("toneCurve", "week", 1) +
        finalBenefitCostCoins("fullPremium", "day", 1) +
        finalBenefitCostCoins("watermark", "day", 2) +
        finalBenefitCostCoins("fullPremium", "hour", 1) +
        finalBenefitCostCoins("toneCurve", "day", 1);
      expect(await balance(user)).toBe(500_000 - spent);
    }, 30_000);

    it("placement, All Ads, placement again, and All Ads with a single in one exchange", async () => {
      const user = freshUser();
      await seed(user, 500_000);
      const canvas1 = bodyOf(await redeemIndividualCoins(
        user, indBody(["canvasAds"], "week", 1)));
      // All Ads for a day moves canvas's remainder one day later.
      const all1 = bodyOf(await redeemIndividualCoins(
        user, indBody(["allAds"], "day", 1)));
      expect(all1.movedByTarget.canvasAds)
        .toBe(canvas1.expiresAtByTarget.canvasAds + DAY);
      // More canvas adds behind its moved end, not behind All Ads.
      const canvas2 = bodyOf(await redeemIndividualCoins(
        user, indBody(["canvasAds"], "hour", 3)));
      expect(canvas2.expiresAtByTarget.canvasAds)
        .toBe(canvas1.expiresAtByTarget.canvasAds + DAY + 3 * HOUR);
      // All Ads + tone in one exchange: placements move, tone starts now.
      const both = bodyOf(await redeemIndividualCoins(
        user, indBody(["allAds", "toneCurve"], "day", 1)));
      expect(both.costCoins).toBe(
        finalBenefitCostCoins("allAds", "day", 1) +
        finalBenefitCostCoins("toneCurve", "day", 1));
      // All Ads was still running, so its new day queues at its old end and
      // canvas moves by that day.
      // Continuing All Ads keeps its original start; the new day queues
      // at its old end.
      expect(both.activeSinceByTarget.allAds)
        .toBe(all1.activeSinceByTarget.allAds);
      expect(both.expiresAtByTarget.allAds)
        .toBe(all1.expiresAtByTarget.allAds + DAY);
      expect(both.movedByTarget.canvasAds)
        .toBe(canvas2.expiresAtByTarget.canvasAds + DAY);
      expect(both.expiresAtByTarget.toneCurve -
        both.activeSinceByTarget.toneCurve).toBe(DAY);
      expect(both.movedByTarget.toneCurve).toBeUndefined();
    }, 30_000);

    it("Play overlap: exchange refused, remainders shift once per period, cancel keeps the term", async () => {
      const user = freshUser();
      const now = Date.now();
      const toneEnd = now + 3 * DAY;
      const fullEnd = now + 10 * DAY;
      await seed(user, 500_000, [
        ["toneCurve", toneEnd, now - DAY],
        ["fullPremium", fullEnd, now - DAY],
        ["allAds", now + 4 * DAY, now - DAY],
      ], { coinPremiumExpiresAtEpochMs: fullEnd });
      const playEnd = now + 30 * DAY;
      playState("SUBSCRIPTION_STATE_ACTIVE", playEnd);
      const verified = bodyOf(await verifyMyPlayPremium(playEvent(user)));
      expect(verified.verified).toBe(true);
      const covered = playEnd - verified.serverTimeEpochMs;
      expect((await row(user, "toneCurve"))?.expiresAtEpochMs).toBe(toneEnd + covered);
      expect((await row(user, "fullPremium"))?.expiresAtEpochMs).toBe(fullEnd + covered);
      expect((await get(Keys.user(user)))?.coinPremiumExpiresAtEpochMs)
        .toBe(fullEnd + covered);
      // No exchange of either kind while the Play term runs; no debit.
      playExpiryByUser.set(user, playEnd);
      await expect(redeemCoins(event(user, fullBody("day", 1))))
        .rejects.toMatchObject({ code: "REDEMPTION_SUBSCRIPTION_CONFLICT" });
      await expect(redeemIndividualCoins(user, indBody(["watermark"], "day", 1)))
        .rejects.toMatchObject({ code: "REDEMPTION_SUBSCRIPTION_CONFLICT" });
      expect(await balance(user)).toBe(500_000);
      // Checking the same period again shifts nothing.
      await sleep(3);
      await verifyMyPlayPremium(playEvent(user));
      expect((await row(user, "toneCurve"))?.expiresAtEpochMs).toBe(toneEnd + covered);
      // Cancelling stops renewal only: term and shifted remainders stay,
      // and exchange is still refused until the term ends.
      playState("SUBSCRIPTION_STATE_CANCELED", playEnd);
      await sleep(3);
      const cancelled = bodyOf(await cancelMyPlayPremium(playEvent(user)));
      expect(cancelled.verified).toBe(true);
      expect(cancelled.autoRenewing).toBe(false);
      expect((await row(user, "toneCurve"))?.expiresAtEpochMs).toBe(toneEnd + covered);
      await expect(redeemIndividualCoins(user, indBody(["watermark"], "day", 1)))
        .rejects.toMatchObject({ code: "REDEMPTION_SUBSCRIPTION_CONFLICT" });
      playExpiryByUser.delete(user);
    }, 30_000);

    it("Play pause/refund does not pull shifted time forward; resubscribing does not double-shift", async () => {
      const user = freshUser();
      const now = Date.now();
      const toneEnd = now + 3 * DAY;
      await seed(user, 500_000, [["toneCurve", toneEnd, now - DAY]]);
      const playEnd = now + 30 * DAY;
      playState("SUBSCRIPTION_STATE_ACTIVE", playEnd);
      const verified = bodyOf(await verifyMyPlayPremium(playEvent(user)));
      const covered = playEnd - verified.serverTimeEpochMs;
      const shiftedTone = toneEnd + covered;
      expect((await row(user, "toneCurve"))?.expiresAtEpochMs).toBe(shiftedTone);
      // Paused: Play access ends now, shifted Opal time stays where it was
      // moved to (known spec decision: no bringing forward).
      playState("SUBSCRIPTION_STATE_PAUSED", playEnd);
      await sleep(3);
      const paused = bodyOf(await verifyMyPlayPremium(playEvent(user)));
      expect(paused.verified).toBe(false);
      expect((await get(Keys.user(user)))?.playPremiumExpiresAtEpochMs).toBe(0);
      expect((await row(user, "toneCurve"))?.expiresAtEpochMs).toBe(shiftedTone);
      // Exchange is allowed again and queues behind the shifted end.
      const more = bodyOf(await redeemIndividualCoins(
        user, indBody(["toneCurve"], "day", 1)));
      expect(more.expiresAtByTarget.toneCurve).toBe(shiftedTone + DAY);
      // Resubscribing with an end before the already-shifted-until point
      // shifts nothing again.
      playState("SUBSCRIPTION_STATE_ACTIVE", now + 20 * DAY);
      await sleep(3);
      await verifyMyPlayPremium(playEvent(user));
      expect((await row(user, "toneCurve"))?.expiresAtEpochMs)
        .toBe(shiftedTone + DAY);
      expect((await get(Keys.user(user)))?.playShiftedUntilEpochMs).toBe(playEnd);
      // Renewing past that point shifts only the part beyond it.
      const renewedEnd = playEnd + 31 * DAY;
      playState("SUBSCRIPTION_STATE_ACTIVE", renewedEnd);
      await sleep(3);
      await verifyMyPlayPremium(playEvent(user));
      expect((await row(user, "toneCurve"))?.expiresAtEpochMs)
        .toBe(shiftedTone + DAY + 31 * DAY);
      expect((await get(Keys.user(user)))?.playShiftedUntilEpochMs)
        .toBe(renewedEnd);
    }, 30_000);

    it("balance boundaries with a credit landing at the same moment", async () => {
      const price = finalBenefitCostCoins("toneCurve", "week", 1);
      // Exactly the price, and one short, are covered elsewhere; here a
      // credit (ad reward / login bonus shape: ADD on the wallet) races the
      // debit. Either order must end with one debit and no negative balance.
      const user = freshUser();
      await seed(user, price - 100);
      const requestId = randomUUID();
      const credit = localDdb.send(new UpdateCommand({
        TableName: table, Key: Keys.coinWallet(user),
        UpdateExpression: "ADD balanceCoins :reward",
        ExpressionAttributeValues: { ":reward": 100 },
      }));
      const [redeemResult] = await Promise.allSettled([
        redeemIndividualCoins(user, indBody(["toneCurve"], "week", 1, requestId)),
        credit,
      ]);
      if (redeemResult.status === "rejected") {
        expect(redeemResult.reason)
          .toMatchObject({ code: "REDEMPTION_STATE_CHANGED" });
        expect(await balance(user)).toBe(price);
        // The same request then succeeds exactly once.
        const retry = bodyOf(await redeemIndividualCoins(
          user, indBody(["toneCurve"], "week", 1, requestId)));
        expect(retry).toMatchObject({ redeemed: true, duplicate: false });
      }
      expect(await balance(user)).toBe(0);
      const again = bodyOf(await redeemIndividualCoins(
        user, indBody(["toneCurve"], "week", 1, requestId)));
      expect(again.duplicate).toBe(true);
      expect(await balance(user)).toBe(0);
    }, 30_000);

    it("concurrent Full and single with different requestIds: one may wait, neither remainder is wasted", async () => {
      const user = freshUser();
      await seed(user, 500_000);
      const fullReq = fullBody("week", 1);
      const indReq = indBody(["toneCurve"], "week", 1);
      const results = await Promise.allSettled([
        redeemCoins(event(user, fullReq)),
        redeemIndividualCoins(user, indReq),
      ]);
      // A loser is told the state changed and retries with the same ID.
      if (results[0].status === "rejected") {
        expect(results[0].reason).toMatchObject({ code: "REDEMPTION_STATE_CHANGED" });
        await redeemCoins(event(user, fullReq));
      }
      if (results[1].status === "rejected") {
        expect(results[1].reason).toMatchObject({ code: "REDEMPTION_STATE_CHANGED" });
        await redeemIndividualCoins(user, indReq);
      }
      const full = await row(user, "fullPremium");
      const tone = await row(user, "toneCurve");
      // Whichever committed first, tone's week runs after Full's week:
      // bought first it was moved past Full (keeping the remainder it had
      // at that moment, a few ms under a week); bought second it queued
      // for exactly a week after Full.
      const toneAfterFull = (tone?.expiresAtEpochMs as number) -
        (full?.expiresAtEpochMs as number);
      expect(toneAfterFull).toBeLessThanOrEqual(7 * DAY);
      expect(toneAfterFull).toBeGreaterThan(7 * DAY - 5_000);
      expect(await balance(user)).toBe(500_000 -
        finalBenefitCostCoins("fullPremium", "week", 1) -
        finalBenefitCostCoins("toneCurve", "week", 1));
    }, 30_000);

    it("concurrent All Ads and placement: the placement week is not consumed under All Ads", async () => {
      const user = freshUser();
      await seed(user, 500_000);
      const allReq = indBody(["allAds"], "week", 1);
      const canvasReq = indBody(["canvasAds"], "week", 1);
      const results = await Promise.allSettled([
        redeemIndividualCoins(user, allReq),
        redeemIndividualCoins(user, canvasReq),
      ]);
      if (results[0].status === "rejected") {
        await redeemIndividualCoins(user, allReq);
      }
      if (results[1].status === "rejected") {
        await redeemIndividualCoins(user, canvasReq);
      }
      const allAds = await row(user, "allAds");
      const canvas = await row(user, "canvasAds");
      const canvasAfterAllAds = (canvas?.expiresAtEpochMs as number) -
        (allAds?.expiresAtEpochMs as number);
      expect(canvasAfterAllAds).toBeLessThanOrEqual(7 * DAY);
      expect(canvasAfterAllAds).toBeGreaterThan(7 * DAY - 5_000);
      expect(await balance(user)).toBe(500_000 -
        finalBenefitCostCoins("allAds", "week", 1) -
        finalBenefitCostCoins("canvasAds", "week", 1));
    }, 30_000);

    it("lost response, exchange switched off, then back on: the same request never debits twice", async () => {
      const user = freshUser();
      await seed(user, 500_000);
      const req = indBody(["toneCurve"], "week", 1);
      const first = bodyOf(await redeemIndividualCoins(user, req));
      const price = finalBenefitCostCoins("toneCurve", "week", 1);
      expect(await balance(user)).toBe(500_000 - price);
      process.env.COIN_INDIVIDUAL_REDEMPTION_ENABLED = "false";
      try {
        // The committed receipt still answers while switched off.
        const replay = bodyOf(await redeemIndividualCoins(user, req));
        expect(replay).toMatchObject({ redeemed: true, duplicate: true });
        expect(replay.expiresAtByTarget).toEqual(first.expiresAtByTarget);
        // A new exchange is refused before any debit.
        await expect(redeemIndividualCoins(
          user, indBody(["watermark"], "week", 1)))
          .rejects.toMatchObject({ code: "REDEMPTION_DISABLED" });
        expect(await row(user, "watermark")).toBeUndefined();
      } finally {
        process.env.COIN_INDIVIDUAL_REDEMPTION_ENABLED = "true";
      }
      expect(await balance(user)).toBe(500_000 - price);
      const after = bodyOf(await redeemIndividualCoins(
        user, indBody(["watermark"], "week", 1)));
      expect(after.redeemed).toBe(true);
    }, 30_000);

    it("the same requestId on another account, and reused for other content, stays separate or refused", async () => {
      const a = freshUser();
      const b = freshUser();
      await seed(a, 500_000);
      await seed(b, 500_000);
      const requestId = randomUUID();
      await redeemIndividualCoins(a, indBody(["toneCurve"], "week", 1, requestId));
      // Same ID, different account: B's own exchange, B's wallet only.
      const forB = bodyOf(await redeemIndividualCoins(
        b, indBody(["toneCurve"], "week", 1, requestId)));
      expect(forB.duplicate).toBe(false);
      const price = finalBenefitCostCoins("toneCurve", "week", 1);
      expect(await balance(a)).toBe(500_000 - price);
      expect(await balance(b)).toBe(500_000 - price);
      // Same ID reused for different content on A: refused, no debit.
      await expect(redeemIndividualCoins(
        a, indBody(["watermark"], "week", 1, requestId)))
        .rejects.toMatchObject({ code: "REDEMPTION_REQUEST_REUSED" });
      await expect(redeemIndividualCoins(
        a, indBody(["toneCurve"], "day", 1, requestId)))
        .rejects.toMatchObject({ code: "REDEMPTION_REQUEST_REUSED" });
      // The same ID across the Full route: refused there too.
      await expect(redeemCoins(event(a, fullBody("week", 1, requestId))))
        .rejects.toMatchObject({ code: "REDEMPTION_REQUEST_REUSED" });
      expect(await balance(a)).toBe(500_000 - price);
      expect(await row(a, "watermark")).toBeUndefined();
    }, 30_000);

    it("month quantities price each complete year at ten months, including stacked re-exchange", async () => {
      const user = freshUser();
      await seed(user, 5_000_000);
      const monthly = finalBenefitCostCoins("toneCurve", "month", 1);
      const year = bodyOf(await redeemIndividualCoins(
        user, indBody(["toneCurve"], "month", 12)));
      expect(year.costCoins).toBe(10 * monthly);
      const thirteen = bodyOf(await redeemIndividualCoins(
        user, indBody(["watermark"], "month", 13)));
      expect(thirteen.costCoins)
        .toBe(11 * finalBenefitCostCoins("watermark", "month", 1));
      const twoYears = bodyOf(await redeemIndividualCoins(
        user, indBody(["levelAdjustment"], "month", 24)));
      expect(twoYears.costCoins)
        .toBe(20 * finalBenefitCostCoins("levelAdjustment", "month", 1));
      expect(await balance(user)).toBe(5_000_000 - year.costCoins -
        thirteen.costCoins - twoYears.costCoins);
    }, 30_000);

    it("a paused or unknown-status covered row refuses before debit, for both routes", async () => {
      for (const status of ["paused", "mystery"]) {
        const user = freshUser();
        const now = Date.now();
        await seed(user, 500_000, [["toneCurve", now + 3 * DAY, now - DAY]]);
        await localDdb.send(new UpdateCommand({
          TableName: table, Key: Keys.rewardEntitlement(user, "toneCurve"),
          UpdateExpression: "SET #s = :status",
          ExpressionAttributeNames: { "#s": "status" },
          ExpressionAttributeValues: { ":status": status },
        }));
        await expect(redeemCoins(event(user, fullBody("day", 1))))
          .rejects.toMatchObject({
            code: status === "paused"
              ? "REDEMPTION_PAUSED_ENTITLEMENT" : "ENTITLEMENT_INVALID",
          });
        await expect(redeemIndividualCoins(
          user, indBody(["toneCurve"], "day", 1)))
          .rejects.toMatchObject({
            code: status === "paused"
              ? "REDEMPTION_PAUSED_ENTITLEMENT" : "ENTITLEMENT_INVALID",
          });
        expect(await balance(user)).toBe(500_000);
      }
    }, 30_000);

it("Play verification and an exchange at the same moment: the bought week is shifted, not consumed", async () => {
      const user = freshUser();
      await seed(user, 500_000);
      const playEnd = Date.now() + 30 * DAY;
      playState("SUBSCRIPTION_STATE_ACTIVE", playEnd);
      const req = indBody(["toneCurve"], "week", 1);
      const results = await Promise.allSettled([
        verifyMyPlayPremium(playEvent(user)),
        redeemIndividualCoins(user, req),
      ]);
      // Whichever lost the race is retried the way the app retries it:
      // verification again, or the same exchange request again (refused
      // outright once the Play term is recorded).
      if (results[0].status === "rejected") {
        await sleep(3);
        await verifyMyPlayPremium(playEvent(user));
      }
      let exchanged = results[1].status === "fulfilled";
      if (!exchanged) {
        try {
          await redeemIndividualCoins(user, req);
          exchanged = true;
        } catch (error) {
          expect(error).toMatchObject({
            code: expect.stringMatching(
              /REDEMPTION_(STATE_CHANGED|SUBSCRIPTION_CONFLICT)/),
          });
        }
      }
      const tone = await row(user, "toneCurve");
      if (exchanged) {
        // Bought before the term was recorded, then shifted past it:
        // its week ends after the Play term, not inside it.
        expect(tone?.expiresAtEpochMs).toBeGreaterThan(playEnd);
        expect(await balance(user)).toBe(500_000 -
          finalBenefitCostCoins("toneCurve", "week", 1));
      } else {
        expect(tone).toBeUndefined();
        expect(await balance(user)).toBe(500_000);
      }
      expect((await get(Keys.user(user)))?.playPremiumExpiresAtEpochMs)
        .toBe(playEnd);
    }, 30_000);

    it("two Full exchanges at the same moment extend by both periods, debiting twice", async () => {
      const user = freshUser();
      await seed(user, 500_000);
      const dayReq = fullBody("day", 1);
      const weekReq = fullBody("week", 1);
      const results = await Promise.allSettled([
        redeemCoins(event(user, dayReq)),
        redeemCoins(event(user, weekReq)),
      ]);
      if (results[0].status === "rejected") {
        await redeemCoins(event(user, dayReq));
      }
      if (results[1].status === "rejected") {
        await redeemCoins(event(user, weekReq));
      }
      const full = await row(user, "fullPremium");
      const span = (full?.expiresAtEpochMs as number) -
        (full?.activeSinceEpochMs as number);
      expect(span).toBe(8 * DAY);
      expect(await balance(user)).toBe(500_000 -
        finalBenefitCostCoins("fullPremium", "day", 1) -
        finalBenefitCostCoins("fullPremium", "week", 1));
    }, 30_000);

    it("a multi-benefit exchange one Opal short grants none of them", async () => {
      const user = freshUser();
      const price = finalBenefitCostCoins("toneCurve", "week", 1) +
        finalBenefitCostCoins("watermark", "week", 1);
      await seed(user, price - 1);
      await expect(redeemIndividualCoins(
        user, indBody(["toneCurve", "watermark"], "week", 1)))
        .rejects.toMatchObject({ code: "REDEMPTION_STATE_CHANGED" });
      expect(await row(user, "toneCurve")).toBeUndefined();
      expect(await row(user, "watermark")).toBeUndefined();
      expect(await balance(user)).toBe(price - 1);
    }, 30_000);

    it("exchange at the covering end: a just-expired Full no longer queues the single", async () => {
      const user = freshUser();
      const now = Date.now();
      await seed(user, 500_000, [
        ["fullPremium", now - 1, now - 8 * DAY],
        ["toneCurve", now - 1, now - 8 * DAY],
      ]);
      const result = bodyOf(await redeemIndividualCoins(
        user, indBody(["toneCurve"], "day", 1)));
      // Starts at the exchange moment, not at the expired ends.
      expect(result.activeSinceByTarget.toneCurve).toBeGreaterThan(now - 1);
      expect(result.expiresAtByTarget.toneCurve -
        result.activeSinceByTarget.toneCurve).toBe(DAY);
    }, 30_000);
  },
);
