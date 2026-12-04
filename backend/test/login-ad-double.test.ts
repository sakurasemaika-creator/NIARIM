// The double-reward ad chain after the daily login bonus: the daily claim
// issues a single-use ticket, a double ad session binds it, and the verified
// AdMob callback consumes it, credits twice the normal rewarded-ad amount and
// issues the next ticket while fewer than 15 double rewards were granted on
// that Japan day. DynamoDB is replaced by a small keyed store here; the real
// condition semantics are checked in login-ad-double-dynamodb-local.test.ts.
import { createSign, generateKeyPairSync } from "node:crypto";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { GetCommand, PutCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import { TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";

const { send, loadGoogleKeys } = vi.hoisted(() => ({
  send: vi.fn(),
  loadGoogleKeys: vi.fn(),
}));
vi.mock("../src/lib/dynamo", async (importOriginal) => ({
  ...(await importOriginal<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({
    niarimUserId: `N${"a".repeat(32)}`,
    googleSub: "mock-authenticated-sub",
    membershipTier: "free",
  })),
}));
vi.mock("../src/lib/admobSsv", async (importOriginal) => ({
  ...(await importOriginal<typeof import("../src/lib/admobSsv")>()),
  admobPublicKeys: loadGoogleKeys,
}));
import { Keys } from "../src/lib/dynamo";
import {
  getRewardedAdStatus, receiveRewardedAdSsv, startLoginAdDoubleSession,
  startRewardedAdSession,
} from "../src/api/routes/rewardedAd";
import { claimMyLoginBonus } from "../src/api/routes/loginBonus";
import { jstLoginDay } from "../src/lib/loginBonusCatalog";
import {
  jstDayEndMs, LOGIN_AD_DOUBLE_DAILY_LIMIT, loginAdDoubleStep, readLoginAdDoubleRow,
} from "../src/lib/loginAdDouble";

const keys = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const keyId = 712345;
const adUnit = "ca-app-pub-1111111111111111/2222222222";
const user = `N${"a".repeat(32)}`;
const ticket = "0f8fad5b-d9cb-469f-a165-70867728950e";
const nonce = "7c9e6679-7425-40de-944b-e07fc1f90ae7";

type Row = Record<string, unknown>;
let store: Map<string, Row>;
let transactions: TransactWriteCommand[];
let puts: PutCommand[];
let failTransactions: number;
const keyOf = (key: Record<string, unknown>) => `${key.pk}|${key.sk}`;
const put = (key: { pk: string; sk: string }, row: Row) => store.set(keyOf(key), { ...key, ...row });

function cancelled() {
  return new TransactionCanceledException({
    message: "Transaction cancelled", $metadata: {}, CancellationReasons: [],
  });
}
beforeEach(() => {
  store = new Map();
  transactions = [];
  puts = [];
  failTransactions = 0;
  send.mockReset().mockImplementation(async (command: unknown) => {
    if (command instanceof GetCommand) {
      return { Item: store.get(keyOf(command.input.Key as Row)) };
    }
    if (command instanceof PutCommand) {
      puts.push(command);
      return {};
    }
    if (command instanceof TransactWriteCommand) {
      transactions.push(command);
      if (failTransactions > 0) {
        failTransactions--;
        throw cancelled();
      }
      return {};
    }
    return {};
  });
  loadGoogleKeys.mockReset().mockResolvedValue(new Map([[
    keyId, keys.publicKey.export({ type: "spki", format: "pem" }).toString(),
  ]]));
  process.env.TABLE_NAME = "login-ad-double-test-only";
  for (const key of [
    "ADMOB_REWARDED_AD_UNIT_ID", "REWARDED_AD_SSV_ENABLED", "REWARDED_AD_REVIEW_APPROVED",
    "REWARDED_AD_DAILY_LIMIT", "REWARDED_AD_COUNTRY_DB", "REWARDED_AD_AUTO_RATES_ENABLED",
    "REWARDED_AD_UNIT_TIERS", "LOGIN_BONUS_CLAIMS_ENABLED", "LOGIN_BONUS_REWARDS_REVIEW_APPROVED",
  ]) delete process.env[key];
});
function enableAds(dailyLimit = "unlimited") {
  process.env.ADMOB_REWARDED_AD_UNIT_ID = adUnit;
  process.env.REWARDED_AD_SSV_ENABLED = "true";
  process.env.REWARDED_AD_REVIEW_APPROVED = "true";
  process.env.REWARDED_AD_DAILY_LIMIT = dailyLimit;
}
function enableLoginBonus() {
  process.env.LOGIN_BONUS_CLAIMS_ENABLED = "true";
  process.env.LOGIN_BONUS_REWARDS_REVIEW_APPROVED = "true";
}
const request = (body?: unknown) => ({
  headers: { authorization: "Bearer fixture-authentication" },
  requestContext: { http: { sourceIp: "203.0.113.20" } },
  ...(body === undefined ? {} : { body: JSON.stringify(body) }),
}) as unknown as APIGatewayProxyEventV2;
const statusRequest = (sessionNonce: string) => ({
  ...request(), queryStringParameters: { nonce: sessionNonce },
}) as unknown as APIGatewayProxyEventV2;
const parse = (reply: { body?: string | null }) => JSON.parse(reply.body ?? "{}");

function signCallback(customData: string, { amount = 10, transactionId = "1".repeat(32) } = {}) {
  const raw = [
    "ad_network=12345",
    "ad_unit=2222222222",
    "custom_data=" + encodeURIComponent(customData),
    "reward_amount=" + amount,
    "reward_item=coins",
    "timestamp=" + Date.now(),
    "transaction_id=" + transactionId,
  ].join("&");
  const signer = createSign("SHA256");
  signer.update(raw, "utf8");
  signer.end();
  return raw + "&signature=" + signer.sign(keys.privateKey).toString("base64url") +
    "&key_id=" + keyId;
}
const callback = (customData: string, options?: { amount?: number; transactionId?: string }) =>
  ({ ...request(), rawQueryString: signCallback(customData, options) }) as APIGatewayProxyEventV2;

function chainRow(row: Partial<Row> = {}) {
  const day = jstLoginDay();
  put(Keys.loginAdDouble(user), {
    itemType: "LOGIN_AD_DOUBLE_V1", ticketId: ticket, chainDay: day, granted: 0,
    expiresAtMs: jstDayEndMs(day), ...row,
  });
}
function boundSession(row: Partial<Row> = {}) {
  const now = Date.now();
  put(Keys.rewardedAdSession(user, nonce), {
    itemType: "REWARDED_AD_SESSION", nonce, issuedAtMs: now - 60_000,
    expiresAtMs: now + 30 * 60_000, offerVersion: "launch-v1-10-coins",
    rewardCoins: 10, adUnitId: adUnit, rewardCountry: null,
    loginAdTicket: ticket, loginAdDay: jstLoginDay(), ...row,
  });
}
const itemsOf = (command: TransactWriteCommand) => command.input.TransactItems ?? [];
const updateOn = (command: TransactWriteCommand, sk: string | RegExp) =>
  itemsOf(command).find((item) => {
    const key = item.Update?.Key?.sk;
    return typeof key === "string" && (typeof sk === "string" ? key === sk : sk.test(key));
  })?.Update;
const putOf = (command: TransactWriteCommand, itemType: string) =>
  itemsOf(command).find((item) => item.Put?.Item?.itemType === itemType)?.Put;

describe("chain row helpers", () => {
  it("ends a ticket at the first millisecond of the next Japan day", () => {
    expect(jstDayEndMs("2026-12-04")).toBe(Date.parse("2026-12-04T15:00:00.000Z"));
    expect(jstLoginDay(jstDayEndMs("2026-12-04") - 1)).toBe("2026-12-04");
    expect(jstLoginDay(jstDayEndMs("2026-12-04"))).toBe("2026-12-05");
    expect(() => jstDayEndMs("20261204")).toThrow();
  });

  it("settles only the ticket bound to this session, on its day, under the limit", () => {
    const row = readLoginAdDoubleRow({
      itemType: "LOGIN_AD_DOUBLE_V1", ticketId: ticket, chainDay: "2026-12-04",
      granted: 3, expiresAtMs: jstDayEndMs("2026-12-04"), sessionNonce: nonce,
    });
    const session = { ticket, day: "2026-12-04", nonce };
    expect(loginAdDoubleStep(row, session)).toEqual({ granted: 3 });
    expect(loginAdDoubleStep(row, { ...session, nonce: "other" })).toBeNull();
    expect(loginAdDoubleStep(row, { ...session, day: "2026-12-05" })).toBeNull();
    expect(loginAdDoubleStep(row, { ...session, ticket: "0f8fad5b-d9cb-469f-a165-70867728950f" }))
      .toBeNull();
    expect(loginAdDoubleStep({ ...row!, granted: LOGIN_AD_DOUBLE_DAILY_LIMIT }, session)).toBeNull();
    for (const broken of [
      undefined, { itemType: "OTHER" },
      { itemType: "LOGIN_AD_DOUBLE_V1", chainDay: "2026-12-04", granted: -1, expiresAtMs: 1 },
      { itemType: "LOGIN_AD_DOUBLE_V1", chainDay: "2026-12-04", granted: 16, expiresAtMs: 1 },
      { itemType: "LOGIN_AD_DOUBLE_V1", chainDay: "bad", granted: 0, expiresAtMs: 1 },
    ]) expect(readLoginAdDoubleRow(broken as Row | undefined)).toBeNull();
  });
});

describe("the daily claim starts the day's chain", () => {
  it("issues a single-use ticket in the claim transaction and quotes twice the ad reward", async () => {
    enableAds();
    enableLoginBonus();
    const day = jstLoginDay();
    const reply = parse(await claimMyLoginBonus(request({ kind: "daily" })));
    expect(reply).toMatchObject({ claimed: true, awardedCoins: 10, kind: "daily" });
    expect(reply.adDouble).toEqual({
      ticket: expect.stringMatching(/^[0-9a-f-]{36}$/), rewardCoins: 20,
      offerVersion: "launch-v1-10-coins", remaining: 15, limit: 15,
      expiresAtEpochMs: jstDayEndMs(day),
    });
    expect(transactions).toHaveLength(1);
    const items = itemsOf(transactions[0]);
    // The claim's own three writes keep their places; the chain row is last.
    expect(items).toHaveLength(4);
    expect(items[3].Put?.Item).toEqual({
      ...Keys.loginAdDouble(user), itemType: "LOGIN_AD_DOUBLE_V1",
      ticketId: reply.adDouble.ticket, chainDay: day, granted: 0,
      expiresAtMs: jstDayEndMs(day), ttl: Math.floor(jstDayEndMs(day) / 1000) + 2 * 86_400,
    });
  });

  it("issues no ticket while rewarded ads are off or the normal daily cap is used up", async () => {
    enableLoginBonus();
    expect(parse(await claimMyLoginBonus(request({ kind: "daily" }))).adDouble).toBeNull();
    expect(itemsOf(transactions[0])).toHaveLength(3);
    enableAds("2");
    const utcDay = new Date().toISOString().slice(0, 10).replaceAll("-", "");
    put(Keys.rewardAdDailyCount(user, utcDay), { consumed: 2 });
    expect(parse(await claimMyLoginBonus(request({ kind: "daily" }))).adDouble).toBeNull();
    expect(itemsOf(transactions[1])).toHaveLength(3);
  });

  it("never issues a ticket for a milestone claim", async () => {
    enableAds();
    enableLoginBonus();
    const reply = parse(await claimMyLoginBonus(request({ kind: "milestone", days: 5 })));
    expect(reply.adDouble).toBeUndefined();
    expect(itemsOf(transactions[0]).some((item) => item.Put?.Item?.itemType === "LOGIN_AD_DOUBLE_V1"))
      .toBe(false);
  });
});

describe("starting a double-reward ad", () => {
  const quote = { ticket, rewardCoins: 20, offerVersion: "launch-v1-10-coins" };

  it("binds the ticket to a new session that stores the base offer", async () => {
    enableAds();
    enableLoginBonus();
    chainRow({ granted: 4 });
    const reply = parse(await startLoginAdDoubleSession(request(quote)));
    expect(reply).toMatchObject({
      adUnitId: adUnit, rewardCoins: 20, offerVersion: "launch-v1-10-coins",
      loginAdDoubleRemaining: 11,
    });
    const sessionNonce = reply.customData.split(".").at(-1);
    expect(reply.customData).toMatch(/^v1\.N[a-f0-9]{32}\.[0-9a-f-]{36}$/);
    const [bind, session] = itemsOf(transactions[0]);
    expect(bind.Update).toMatchObject({
      Key: Keys.loginAdDouble(user),
      UpdateExpression: "SET sessionNonce = :nonce",
      ExpressionAttributeValues: expect.objectContaining({
        ":nonce": sessionNonce, ":ticket": ticket, ":granted": 4,
      }),
    });
    expect(bind.Update?.ConditionExpression).toContain("expiresAtMs > :now");
    expect(session.Put?.Item).toMatchObject({
      ...Keys.rewardedAdSession(user, sessionNonce), itemType: "REWARDED_AD_SESSION",
      // AdMob reports the unit's base amount; the session keeps it so the
      // callback is checked exactly like an ordinary rewarded ad.
      rewardCoins: 10, offerVersion: "launch-v1-10-coins", adUnitId: adUnit,
      loginAdTicket: ticket, loginAdDay: jstLoginDay(),
    });
    expect(puts).toHaveLength(0);
  });

  it("refuses a used, replaced, expired or exhausted ticket without writing", async () => {
    enableAds();
    enableLoginBonus();
    for (const row of [
      { ticketId: undefined },
      { ticketId: "0f8fad5b-d9cb-469f-a165-70867728950f" },
      { expiresAtMs: Date.now() - 1 },
      { granted: LOGIN_AD_DOUBLE_DAILY_LIMIT },
    ]) {
      chainRow(row);
      await expect(startLoginAdDoubleSession(request(quote)))
        .rejects.toMatchObject({ statusCode: 409, code: "LOGIN_AD_DOUBLE_ENDED" });
    }
    store.clear();
    await expect(startLoginAdDoubleSession(request(quote)))
      .rejects.toMatchObject({ code: "LOGIN_AD_DOUBLE_ENDED" });
    expect(transactions).toHaveLength(0);
  });

  it("quotes the current doubled offer back when the app's amount is stale", async () => {
    enableAds();
    enableLoginBonus();
    chainRow();
    await expect(startLoginAdDoubleSession(request({ ...quote, rewardCoins: 10 })))
      .rejects.toMatchObject({
        statusCode: 409, code: "REWARDED_AD_OFFER_CHANGED",
        details: { rewardCoins: 20, offerVersion: "launch-v1-10-coins" },
      });
    expect(transactions).toHaveLength(0);
  });

  it("is off while either payout is off, and rejects a malformed ticket", async () => {
    enableAds();
    chainRow();
    await expect(startLoginAdDoubleSession(request(quote)))
      .rejects.toMatchObject({ statusCode: 403, code: "LOGIN_BONUS_PAYOUTS_DISABLED" });
    enableLoginBonus();
    delete process.env.REWARDED_AD_SSV_ENABLED;
    await expect(startLoginAdDoubleSession(request(quote)))
      .rejects.toMatchObject({ statusCode: 403, code: "REWARDED_AD_DISABLED" });
    enableAds();
    await expect(startLoginAdDoubleSession(request({ ...quote, ticket: "nope" })))
      .rejects.toMatchObject({ statusCode: 400, code: "LOGIN_AD_DOUBLE_INVALID_TICKET" });
  });

  it("counts toward the normal rewarded-ad daily cap when one is configured", async () => {
    enableAds("3");
    enableLoginBonus();
    chainRow();
    const utcDay = new Date().toISOString().slice(0, 10).replaceAll("-", "");
    put(Keys.rewardAdDailyCount(user, utcDay), { consumed: 3 });
    await expect(startLoginAdDoubleSession(request(quote)))
      .rejects.toMatchObject({ code: "REWARDED_AD_DAILY_LIMIT" });
  });

  it("refuses when the ticket moves on between the read and the write", async () => {
    enableAds();
    enableLoginBonus();
    chainRow();
    failTransactions = 1;
    await expect(startLoginAdDoubleSession(request(quote)))
      .rejects.toMatchObject({ code: "LOGIN_AD_DOUBLE_ENDED" });
  });
});

describe("the verified callback of a double-reward ad", () => {
  const customData = `v1.${user}.${nonce}`;

  it("credits twice the reported amount and issues the next ticket in one transaction", async () => {
    enableAds();
    chainRow({ granted: 3, sessionNonce: nonce });
    boundSession();
    expect(parse(await receiveRewardedAdSsv(callback(customData)))).toEqual({ credited: true });
    expect(transactions).toHaveLength(1);
    const write = transactions[0];
    expect(putOf(write, "REWARDED_AD_RECEIPT")?.Item).toMatchObject({
      niarimUserId: user, earnedCoins: 20, bonusMultiplier: 2, sessionNonce: nonce,
    });
    const session = updateOn(write, `REWARDED_AD_SESSION#${nonce}`);
    expect(session?.UpdateExpression).toBe(
      "SET consumedAtMs = :now, creditedCoins = :credit, loginAdGranted = :grantedAfter, " +
      "nextLoginAdTicket = :next");
    // The signed amount is still checked against the unit's base offer.
    expect(session?.ExpressionAttributeValues).toMatchObject({
      ":amount": 10, ":credit": 20, ":grantedAfter": 4,
    });
    expect(putOf(write, "COIN_HISTORY")?.Item).toMatchObject({
      source: "rewarded-ad-double", deltaCoins: 20,
    });
    expect(updateOn(write, "COIN_WALLET")?.ExpressionAttributeValues).toMatchObject({ ":reward": 20 });
    const items = itemsOf(write);
    const chain = items[items.length - 1].Update;
    expect(chain?.Key).toEqual(Keys.loginAdDouble(user));
    expect(chain?.UpdateExpression).toBe("SET granted = :after, ticketId = :next REMOVE sessionNonce");
    expect(chain?.ConditionExpression).toContain("ticketId = :ticket AND sessionNonce = :nonce");
    expect(chain?.ConditionExpression).toContain("granted < :limit");
    expect(chain?.ExpressionAttributeValues).toMatchObject({
      ":ticket": ticket, ":nonce": nonce, ":before": 3, ":after": 4, ":limit": 15,
      ":next": session?.ExpressionAttributeValues?.[":next"],
    });
    expect(chain?.ExpressionAttributeValues?.[":next"]).toMatch(/^[0-9a-f-]{36}$/);
    expect(chain?.ExpressionAttributeValues?.[":next"]).not.toBe(ticket);
  });

  it("issues no next ticket with the fifteenth double reward of the day", async () => {
    enableAds();
    chainRow({ granted: 14, sessionNonce: nonce });
    boundSession();
    await receiveRewardedAdSsv(callback(customData));
    const items = itemsOf(transactions[0]);
    const chain = items[items.length - 1].Update;
    expect(chain?.UpdateExpression).toBe("SET granted = :after REMOVE ticketId, sessionNonce");
    expect(chain?.ExpressionAttributeValues).toMatchObject({ ":before": 14, ":after": 15 });
    expect(chain?.ExpressionAttributeValues).not.toHaveProperty(":next");
    expect(updateOn(transactions[0], `REWARDED_AD_SESSION#${nonce}`)?.UpdateExpression)
      .toBe("SET consumedAtMs = :now, creditedCoins = :credit, loginAdGranted = :grantedAfter");
  });

  it("rejects a callback that reports the doubled amount (the unit pays the base amount)", async () => {
    enableAds();
    chainRow({ sessionNonce: nonce });
    boundSession();
    await expect(receiveRewardedAdSsv(callback(customData, { amount: 20 })))
      .rejects.toMatchObject({ code: "INVALID_SSV" });
    expect(transactions).toHaveLength(0);
  });

  it("settles as an ordinary rewarded ad when the ticket was rebound or replaced", async () => {
    enableAds();
    for (const row of [
      { sessionNonce: "a9c1ee6a-2f6d-4a7c-9d36-111111111111" },
      { ticketId: "0f8fad5b-d9cb-469f-a165-70867728950f", sessionNonce: nonce },
      { chainDay: "2020-01-01", sessionNonce: nonce },
    ]) {
      transactions = [];
      chainRow(row);
      boundSession();
      expect(parse(await receiveRewardedAdSsv(callback(customData)))).toEqual({ credited: true });
      const write = transactions[0];
      expect(itemsOf(write)).toHaveLength(5);
      expect(putOf(write, "REWARDED_AD_RECEIPT")?.Item).toMatchObject({ earnedCoins: 10 });
      expect(putOf(write, "REWARDED_AD_RECEIPT")?.Item).not.toHaveProperty("bonusMultiplier");
      expect(putOf(write, "COIN_HISTORY")?.Item).toMatchObject({ source: "rewarded-ad", deltaCoins: 10 });
      expect(updateOn(write, `REWARDED_AD_SESSION#${nonce}`)?.UpdateExpression)
        .toBe("SET consumedAtMs = :now, creditedCoins = :credit");
      expect(updateOn(write, "LOGIN_AD_DOUBLE")).toBeUndefined();
    }
  });

  it("returns a replayed callback as already settled, never crediting twice", async () => {
    enableAds();
    chainRow({ granted: 3, sessionNonce: nonce });
    boundSession();
    const transactionId = "2".repeat(32);
    put(Keys.admobReceipt(transactionId), {
      itemType: "REWARDED_AD_RECEIPT", niarimUserId: user, sessionNonce: nonce,
      adUnitSuffix: "2222222222", earnedCoins: 20, bonusMultiplier: 2,
    });
    failTransactions = 1;
    expect(parse(await receiveRewardedAdSsv(callback(customData, { transactionId }))))
      .toEqual({ credited: true, duplicate: true });
    expect(transactions).toHaveLength(1);
    // A consumed session also recognises its doubled receipt.
    store.delete(keyOf(Keys.rewardedAdSession(user, nonce)));
    expect(parse(await receiveRewardedAdSsv(callback(customData, { transactionId }))))
      .toEqual({ credited: true, duplicate: true });
    expect(transactions).toHaveLength(1);
  });

  it("does not take a receipt of a different amount for a replay", async () => {
    enableAds();
    chainRow({ granted: 3, sessionNonce: nonce });
    boundSession();
    const transactionId = "3".repeat(32);
    put(Keys.admobReceipt(transactionId), {
      itemType: "REWARDED_AD_RECEIPT", niarimUserId: user, sessionNonce: nonce,
      adUnitSuffix: "2222222222", earnedCoins: 20,
    });
    failTransactions = 1;
    await expect(receiveRewardedAdSsv(callback(customData, { transactionId })))
      .rejects.toMatchObject({ code: "SSV_SESSION_CONFLICT" });
  });

  it("settles once as an ordinary ad when the chain moves on during the write", async () => {
    enableAds();
    chainRow({ granted: 3, sessionNonce: nonce });
    boundSession();
    failTransactions = 1;
    const original = send.getMockImplementation()!;
    let chainReads = 0;
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof GetCommand && (command.input.Key as Row).sk === "LOGIN_AD_DOUBLE" &&
          ++chainReads === 2) {
        chainRow({ ticketId: "0f8fad5b-d9cb-469f-a165-70867728950f", granted: 0 });
      }
      return original(command);
    });
    expect(parse(await receiveRewardedAdSsv(callback(customData)))).toEqual({ credited: true });
    expect(transactions).toHaveLength(2);
    expect(putOf(transactions[1], "COIN_HISTORY")?.Item).toMatchObject({
      source: "rewarded-ad", deltaCoins: 10,
    });
    expect(updateOn(transactions[1], "LOGIN_AD_DOUBLE")).toBeUndefined();
  });

  it("counts toward the normal daily cap and the regional settlement exactly like an ordinary ad", async () => {
    enableAds("10");
    chainRow({ sessionNonce: nonce });
    boundSession();
    await receiveRewardedAdSsv(callback(customData));
    const cap = updateOn(transactions[0], /^REWARDED_AD_DAY#/);
    expect(cap?.ConditionExpression).toBe("attribute_not_exists(#consumed) OR #consumed < :limit");
    expect(cap?.ExpressionAttributeValues).toMatchObject({ ":one": 1, ":limit": 10 });
  });

  it("leaves an ordinary rewarded ad's settlement exactly as before", async () => {
    enableAds();
    const started = parse(await startRewardedAdSession(request()));
    const sessionNonce = started.customData.split(".").at(-1);
    put(Keys.rewardedAdSession(user, sessionNonce), {
      ...(puts[0].input.Item as Row),
    });
    const reads = () => send.mock.calls.filter(([command]) => command instanceof GetCommand).length;
    const before = reads();
    await receiveRewardedAdSsv(callback(started.customData));
    // One session read and no chain read.
    expect(reads() - before).toBe(1);
    const items = itemsOf(transactions[0]);
    expect(items).toHaveLength(5);
    expect(updateOn(transactions[0], `REWARDED_AD_SESSION#${sessionNonce}`)?.UpdateExpression)
      .toBe("SET consumedAtMs = :now");
    expect(putOf(transactions[0], "REWARDED_AD_RECEIPT")?.Item).not.toHaveProperty("bonusMultiplier");
    expect(putOf(transactions[0], "COIN_HISTORY")?.Item).toMatchObject({ source: "rewarded-ad", deltaCoins: 10 });
  });
});

describe("the status the app polls after a double-reward ad", () => {
  it("reports the doubled amount and the next ticket while more remain", async () => {
    enableAds();
    enableLoginBonus();
    const next = "6ba7b810-9dad-41d1-80b4-00c04fd430c8";
    boundSession({ consumedAtMs: Date.now(), creditedCoins: 20, loginAdGranted: 4, nextLoginAdTicket: next });
    chainRow({ ticketId: next, granted: 4 });
    const day = jstLoginDay();
    expect(parse(await getRewardedAdStatus(statusRequest(nonce)))).toEqual({
      credited: true, status: "credited", creditedCoins: 20, doubled: true,
      adDouble: {
        ticket: next, rewardCoins: 20, offerVersion: "launch-v1-10-coins",
        remaining: 11, limit: 15, expiresAtEpochMs: jstDayEndMs(day),
      },
    });
  });

  it("offers no more double ads after the fifteenth, after the day ends or once payouts stop", async () => {
    enableAds();
    enableLoginBonus();
    boundSession({ consumedAtMs: Date.now(), creditedCoins: 20, loginAdGranted: 15 });
    chainRow({ ticketId: undefined, granted: 15 });
    expect(parse(await getRewardedAdStatus(statusRequest(nonce))))
      .toMatchObject({ credited: true, creditedCoins: 20, doubled: true, adDouble: null });
    const next = "6ba7b810-9dad-41d1-80b4-00c04fd430c8";
    boundSession({ consumedAtMs: Date.now(), creditedCoins: 20, loginAdGranted: 4, nextLoginAdTicket: next });
    chainRow({ ticketId: next, granted: 4, expiresAtMs: Date.now() - 1 });
    expect(parse(await getRewardedAdStatus(statusRequest(nonce))).adDouble).toBeNull();
    chainRow({ ticketId: next, granted: 4 });
    delete process.env.LOGIN_BONUS_CLAIMS_ENABLED;
    expect(parse(await getRewardedAdStatus(statusRequest(nonce))).adDouble).toBeNull();
  });

  it("reports a fallback settlement as not doubled", async () => {
    enableAds();
    enableLoginBonus();
    boundSession({ consumedAtMs: Date.now(), creditedCoins: 10 });
    expect(parse(await getRewardedAdStatus(statusRequest(nonce)))).toEqual({
      credited: true, status: "credited", creditedCoins: 10, doubled: false, adDouble: null,
    });
  });

  it("answers an ordinary session exactly as before", async () => {
    enableAds();
    boundSession({ consumedAtMs: Date.now(), loginAdTicket: undefined, loginAdDay: undefined });
    expect(parse(await getRewardedAdStatus(statusRequest(nonce))))
      .toEqual({ credited: true, status: "credited" });
  });
});
