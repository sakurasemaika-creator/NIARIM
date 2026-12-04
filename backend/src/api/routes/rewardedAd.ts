import { randomUUID } from "node:crypto";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  ConditionalCheckFailedException, TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import {
  GetCommand, PutCommand, TransactWriteCommand,
} from "@aws-sdk/lib-dynamodb";
import { authenticate } from "../../lib/auth";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import { ApiError, badRequest, conflict, forbidden, json, ok } from "../../lib/response";
import {
  admobPublicKeys, SsvVerificationError,
  signedRewardSession, validateAdmobOffer, verifyAdmobSsv,
} from "../../lib/admobSsv";
import { INITIAL_REWARDED_COINS_PER_COMPLETION,
  INITIAL_REWARD_OFFER_VERSION } from "../../lib/coinEconomyScale";
import {
  dailyRewardLimit, remainingRewardedGrants, rewardAdUtcDay,
} from "../../lib/rewardAdQuota";
import { parseJsonObject } from "../../lib/request";
import { regionalRewardAdOffer, rewardAdTiers, rewardCountryPattern, rewardReportDay } from "../../lib/rewardAdRates";
import { loginBonusRewardEnabled } from "../../lib/loginBonusCatalog";
import {
  isLoginAdTicket, LOGIN_AD_DOUBLE_DAILY_LIMIT, LOGIN_AD_DOUBLE_HISTORY_SOURCE,
  LOGIN_AD_DOUBLE_ITEM_TYPE, LOGIN_AD_DOUBLE_MULTIPLIER,
  loginAdDoubleStep, readLoginAdDoubleRow,
} from "../../lib/loginAdDouble";

/**
 * Explicit kill switch. No ad grants, sessions or SSV key downloads until the
 * owner enters a production rewarded-ad unit and deliberately enables it.
 * This endpoint is NOT a general coin deposit API.
 */
export function rewardedAdConfiguration() {
  const adUnit = process.env.ADMOB_REWARDED_AD_UNIT_ID ?? "";
  const rawCap = process.env.REWARDED_AD_DAILY_LIMIT ?? "";
  const capIsValid = rawCap === "unlimited" || dailyRewardLimit() !== null;
  const enabled = capIsValid &&
    process.env.REWARDED_AD_SSV_ENABLED === "true" &&
    /^ca-app-pub-[0-9]{16}\/[0-9]{10}$/.test(adUnit) &&
    !adUnit.startsWith("ca-app-pub-3940256099942544/") &&
    process.env.REWARDED_AD_REVIEW_APPROVED === "true";
  return {
    enabled, adUnitId: adUnit,
    amount: INITIAL_REWARDED_COINS_PER_COMPLETION,
    version: INITIAL_REWARD_OFFER_VERSION,
  };
}
const SESSION_LIFETIME_MS = 30 * 60_000;
/** A double-reward receipt records twice the AdMob-reported amount. */
function receiptMultiplier(receipt: Record<string, unknown>): number {
  return receipt.bonusMultiplier === LOGIN_AD_DOUBLE_MULTIPLIER
    ? LOGIN_AD_DOUBLE_MULTIPLIER : 1;
}
const RECEIPT_LIFETIME_SECONDS = 30 * 24 * 3600;

async function findRewardedAdSession(userId: string, nonce: string) {
  const table = tableName();
  const key = Keys.rewardedAdSession(userId, nonce);
  const { Item } = await ddb.send(new GetCommand({ TableName: table, Key: key, ConsistentRead: true }));
  if (Item) return { key, item: Item };
  // Earlier app requests used one record per account. In-flight watches can
  // still settle against that record after new requests start using nonce keys.
  const legacyKey = Keys.rewardedAdSession(userId);
  const { Item: legacy } = await ddb.send(new GetCommand({
    TableName: table, Key: legacyKey, ConsistentRead: true,
  }));
  return { key: legacyKey, item: legacy };
}

export async function startRewardedAdSession(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const now = Date.now();
  const config = await regionalRewardAdOffer(
    rewardedAdConfiguration(), event.requestContext?.http?.sourceIp, now,
  );
  if (!config.enabled) forbidden("リワード広告は一時的に停止しています", "REWARDED_AD_DISABLED");
  const quote = event.body ? parseJsonObject(event.body) : {};
  if ((quote.offerVersion !== undefined || config.version !== INITIAL_REWARD_OFFER_VERSION) &&
      (quote.offerVersion !== config.version || quote.rewardCoins !== config.amount)) {
    conflict("広告報酬が変わりました。もう一度確認してください", "REWARDED_AD_OFFER_CHANGED");
  }
  const limit = dailyRewardLimit();
  let remainingToday: number | null = null;
  if (limit !== null) {
    const day = rewardAdUtcDay(now);
    const counter = await ddb.send(new GetCommand({
      TableName: tableName(),
      Key: Keys.rewardAdDailyCount(auth.niarimUserId, day),
      ConsistentRead: true,
    }));
    remainingToday = remainingRewardedGrants(limit, counter.Item?.consumed);
    if (remainingToday === 0) {
      forbidden("本日の広告コイン獲得上限に達しました",
        "REWARDED_AD_DAILY_LIMIT");
    }
  }
  const nonce = randomUUID();
  const expiresAtMs = now + SESSION_LIFETIME_MS;
  await ddb.send(new PutCommand({
    TableName: tableName(),
    Item: {
      ...Keys.rewardedAdSession(auth.niarimUserId, nonce),
      itemType: "REWARDED_AD_SESSION", nonce, issuedAtMs: now, expiresAtMs,
      offerVersion: config.version, rewardCoins: config.amount, adUnitId: config.adUnitId,
      rewardCountry: config.country ?? null,
      ttl: Math.floor(expiresAtMs / 1000) + 8 * 24 * 3600,
    },
    ConditionExpression: "attribute_not_exists(pk)",
  }));
  return ok({
    adUnitId: config.adUnitId,
    rewardCoins: config.amount,
    offerVersion: config.version,
    customData: `${config.country ? "v2" : "v1"}.${auth.niarimUserId}.${nonce}`,
    dailyRewardLimit: limit,
    dailyRewardRemaining: remainingToday,
    expiresAtEpochMs: expiresAtMs,
  });
}

/**
 * Read-only, owner-bound receipt status. Session consumption and wallet credit
 * occur in the SAME DynamoDB transaction, so consumedAtMs is a server-side
 * proof. A Flutter callback alone cannot mark an ad as paid.
 */
export async function getRewardedAdStatus(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const nonce = event.queryStringParameters?.nonce;
  if (!nonce || !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/.test(nonce)) {
    badRequest("広告セッションIDが不正です", "REWARDED_AD_INVALID_NONCE");
  }
  const { item: session } = await findRewardedAdSession(auth.niarimUserId, nonce);
  if (session?.itemType !== "REWARDED_AD_SESSION" ||
      session.nonce !== nonce) {
    return ok({credited: false, status: "not_found"});
  }
  if (typeof session.consumedAtMs === "number" &&
      Number.isSafeInteger(session.consumedAtMs) &&
      session.consumedAtMs > 0) {
    if (session.loginAdTicket === undefined) {
      return ok({credited: true, status: "credited"});
    }
    return ok({
      credited: true, status: "credited",
      ...await loginAdDoubleStatus(auth.niarimUserId, session,
        event.requestContext?.http?.sourceIp),
    });
  }
  if (typeof session.expiresAtMs === "number" &&
      Number.isSafeInteger(session.expiresAtMs) &&
      session.expiresAtMs < Date.now()) {
    return ok({credited: false, status: "expired"});
  }
  return ok({credited: false, status: "pending"});
}

export interface LoginAdDoubleQuote {
  rewardCoins: number;
  offerVersion: string;
  remaining: number;
  limit: number;
}

/**
 * What the next double-reward ad would pay this account right now: twice the
 * normal rewarded-ad amount for the same region and offer. Null when the
 * day's double rewards are used up, either payout is switched off, or the
 * normal rewarded-ad daily cap (when one is configured) is reached.
 */
export async function loginAdDoubleQuote(
  userId: string, granted: number, sourceIp: string | undefined, now: number,
): Promise<LoginAdDoubleQuote | null> {
  if (granted >= LOGIN_AD_DOUBLE_DAILY_LIMIT || !loginBonusRewardEnabled()) {
    return null;
  }
  const base = rewardedAdConfiguration();
  if (!base.enabled) return null;
  const offer = await regionalRewardAdOffer(base, sourceIp, now);
  if (!offer.enabled) return null;
  const cap = dailyRewardLimit();
  if (cap !== null) {
    const counter = await ddb.send(new GetCommand({
      TableName: tableName(),
      Key: Keys.rewardAdDailyCount(userId, rewardAdUtcDay(now)),
      ConsistentRead: true,
    }));
    if (remainingRewardedGrants(cap, counter.Item?.consumed) === 0) return null;
  }
  return {
    rewardCoins: offer.amount * LOGIN_AD_DOUBLE_MULTIPLIER,
    offerVersion: offer.version,
    remaining: LOGIN_AD_DOUBLE_DAILY_LIMIT - granted,
    limit: LOGIN_AD_DOUBLE_DAILY_LIMIT,
  };
}

/** The settled amount of a double-ad session and the offer that follows it. */
async function loginAdDoubleStatus(
  userId: string, session: Record<string, unknown>, sourceIp: string | undefined,
) {
  const base = Number.isSafeInteger(session.rewardCoins)
    ? session.rewardCoins as number : 0;
  const creditedCoins = Number.isSafeInteger(session.creditedCoins)
    ? session.creditedCoins as number : base;
  const doubled = Number.isSafeInteger(session.loginAdGranted);
  let adDouble = null;
  const next = session.nextLoginAdTicket;
  if (doubled && isLoginAdTicket(next)) {
    const now = Date.now();
    const { Item } = await ddb.send(new GetCommand({
      TableName: tableName(), Key: Keys.loginAdDouble(userId), ConsistentRead: true,
    }));
    const row = readLoginAdDoubleRow(Item);
    if (row !== null && row.ticketId === next && row.expiresAtMs > now) {
      const quote = await loginAdDoubleQuote(userId, row.granted, sourceIp, now);
      if (quote !== null) {
        adDouble = { ticket: next, ...quote, expiresAtEpochMs: row.expiresAtMs };
      }
    }
  }
  return { creditedCoins, doubled, adDouble };
}

/**
 * Starts a double-reward ad from the login bonus chain. The ticket issued by
 * the daily claim (or by the previous double reward) is bound to the new ad
 * session; a later start with the same ticket rebinds it, so an ad that did
 * not load or was closed early never uses up one of the day's rewards.
 */
export async function startLoginAdDoubleSession(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const userId = auth.niarimUserId;
  const now = Date.now();
  if (!loginBonusRewardEnabled()) {
    forbidden("ログインボーナスの受け取りは一時的に停止しています", "LOGIN_BONUS_PAYOUTS_DISABLED");
  }
  const config = await regionalRewardAdOffer(
    rewardedAdConfiguration(), event.requestContext?.http?.sourceIp, now,
  );
  if (!config.enabled) forbidden("リワード広告は一時的に停止しています", "REWARDED_AD_DISABLED");
  const body = parseJsonObject(event.body);
  const ticket = body.ticket;
  if (!isLoginAdTicket(ticket)) {
    badRequest("広告の受け取り番号が不正です", "LOGIN_AD_DOUBLE_INVALID_TICKET");
  }
  const chainKey = Keys.loginAdDouble(userId);
  const { Item: chain } = await ddb.send(new GetCommand({
    TableName: tableName(), Key: chainKey, ConsistentRead: true,
  }));
  const row = readLoginAdDoubleRow(chain);
  if (row === null || row.ticketId !== ticket || row.expiresAtMs <= now ||
      row.granted >= LOGIN_AD_DOUBLE_DAILY_LIMIT) {
    conflict("この2倍報酬の広告は終了しました", "LOGIN_AD_DOUBLE_ENDED");
  }
  const doubled = config.amount * LOGIN_AD_DOUBLE_MULTIPLIER;
  if (body.rewardCoins !== doubled || body.offerVersion !== config.version) {
    conflict("広告報酬が変わりました。もう一度確認してください", "REWARDED_AD_OFFER_CHANGED", {
      rewardCoins: doubled, offerVersion: config.version,
    });
  }
  const limit = dailyRewardLimit();
  let remainingToday: number | null = null;
  if (limit !== null) {
    const counter = await ddb.send(new GetCommand({
      TableName: tableName(),
      Key: Keys.rewardAdDailyCount(userId, rewardAdUtcDay(now)),
      ConsistentRead: true,
    }));
    remainingToday = remainingRewardedGrants(limit, counter.Item?.consumed);
    if (remainingToday === 0) {
      forbidden("本日の広告コイン獲得上限に達しました",
        "REWARDED_AD_DAILY_LIMIT");
    }
  }
  const nonce = randomUUID();
  const expiresAtMs = now + SESSION_LIFETIME_MS;
  try {
    await ddb.send(new TransactWriteCommand({
      TransactItems: [
        {
          Update: {
            TableName: tableName(),
            Key: chainKey,
            UpdateExpression: "SET sessionNonce = :nonce",
            ConditionExpression:
              "itemType = :type AND ticketId = :ticket AND chainDay = :day " +
              "AND granted = :granted AND expiresAtMs > :now",
            ExpressionAttributeValues: {
              ":nonce": nonce,
              ":type": LOGIN_AD_DOUBLE_ITEM_TYPE,
              ":ticket": ticket,
              ":day": row.chainDay,
              ":granted": row.granted,
              ":now": now,
            },
          },
        },
        {
          Put: {
            TableName: tableName(),
            Item: {
              ...Keys.rewardedAdSession(userId, nonce),
              itemType: "REWARDED_AD_SESSION", nonce, issuedAtMs: now, expiresAtMs,
              offerVersion: config.version, rewardCoins: config.amount, adUnitId: config.adUnitId,
              rewardCountry: config.country ?? null,
              loginAdTicket: ticket, loginAdDay: row.chainDay,
              ttl: Math.floor(expiresAtMs / 1000) + 8 * 24 * 3600,
            },
            ConditionExpression: "attribute_not_exists(pk)",
          },
        },
      ],
    }));
  } catch (error) {
    if (error instanceof TransactionCanceledException ||
        error instanceof ConditionalCheckFailedException) {
      conflict("この2倍報酬の広告は終了しました", "LOGIN_AD_DOUBLE_ENDED");
    }
    throw error;
  }
  return ok({
    adUnitId: config.adUnitId,
    rewardCoins: doubled,
    offerVersion: config.version,
    customData: `${config.country ? "v2" : "v1"}.${userId}.${nonce}`,
    dailyRewardLimit: limit,
    dailyRewardRemaining: remainingToday,
    loginAdDoubleRemaining: LOGIN_AD_DOUBLE_DAILY_LIMIT - row.granted,
    expiresAtEpochMs: expiresAtMs,
  });
}

/**
 * Google calls GET /admob/ssv without a user bearer token. Every supplied
 * field is cryptographically signed with a rotating AdMob ECDSA key.
 * The signed customData MUST match a server-issued, unconsumed session.
 */
export async function receiveRewardedAdSsv(event: APIGatewayProxyEventV2) {
  const config = rewardedAdConfiguration();
  const now = Date.now();
  let settledOffer: { adUnitId: string; amount: number; version: string; country?: string } = config;
  let regional = false;
  let reward;
  let identity;
  let sessionKey: ReturnType<typeof Keys.rewardedAdSession>;
  let sessionItem: Record<string, unknown>;
  try {
    // Always verify Google's ECDSA signature BEFORE acknowledging a
    // callback, even if issuance is disabled. AdMob's URL verification
    // sends a real signed callback without an app-issued custom_data value.
    reward = await verifyAdmobSsv(event.rawQueryString ?? "", admobPublicKeys);
    if (!reward.customData) {
      let configuredAmount = reward.rewardAmount === config.amount;
      if (!configuredAmount && process.env.REWARDED_AD_UNIT_TIERS) {
        const unit = rewardAdTiers(process.env.REWARDED_AD_UNIT_TIERS, config.adUnitId)
          .get(reward.rewardAmount);
        configuredAmount = unit?.split("/")[1] === reward.adUnit;
      }
      // Google's AdMob "Verify URL" tool signs a test callback using
      // an ad_unit that may differ from the production unit. Accept only
      // signed, unbound connectivity checks, which NEVER reach DynamoDB.
      // User-bound rewards still require the exact production ad unit in
      // validateAdmobOffer and the server-issued session transaction.
      if (!reward.adUnit || reward.adUnit.length > 128 ||
          reward.rewardItem !== "coins" ||
          !configuredAmount ||
          reward.timestampMs > now + 5 * 60_000 ||
          now - reward.timestampMs > 60 * 60_000) {
        throw new SsvVerificationError("Unbound AdMob verification mismatch");
      }
      // Nothing is written to DynamoDB and no coins can be granted.
      // This is a signed connectivity acknowledgment, NOT a reward.
      return ok({ verified: true, credited: false });
    }
    if (!config.enabled) forbidden("広告報酬は無効です", "REWARDED_AD_DISABLED");
    regional = reward.customData.startsWith("v2.");
    identity = regional
      ? signedRewardSession(reward.customData)
      : validateAdmobOffer(reward, { adUnitId: config.adUnitId, amount: config.amount, nowMs: now });
    if (reward.rewardItem !== "coins" || reward.timestampMs > now + 5 * 60_000 ||
        now - reward.timestampMs > 7 * 86_400_000) {
      throw new SsvVerificationError("Reward or timestamp mismatch");
    }
    const found = await findRewardedAdSession(identity.userId, identity.nonce);
    sessionKey = found.key;
    const { item: Item } = found;
    if (Item?.itemType !== "REWARDED_AD_SESSION" || Item.nonce !== identity.nonce) {
      const { Item: receipt } = await ddb.send(new GetCommand({
        TableName: tableName(),
        Key: Keys.admobReceipt(reward.transactionId.toLowerCase()),
        ConsistentRead: true,
      }));
      if (receipt?.itemType === "REWARDED_AD_RECEIPT" &&
          receipt.niarimUserId === identity.userId && receipt.sessionNonce === identity.nonce &&
          receipt.adUnitSuffix === reward.adUnit &&
          receipt.earnedCoins === reward.rewardAmount * receiptMultiplier(receipt)) {
        return ok({ credited: true, duplicate: true });
      }
      conflict("報酬セッションを確認できません", "SSV_SESSION_CONFLICT");
    }
    sessionItem = Item;
    if (regional) {
      if (typeof Item.adUnitId !== "string" || typeof Item.offerVersion !== "string" ||
          !Number.isSafeInteger(Item.rewardCoins) || Item.rewardCoins < 1 || Item.rewardCoins > 100 ||
          typeof Item.rewardCountry !== "string" || !rewardCountryPattern.test(Item.rewardCountry)) {
        throw new SsvVerificationError("Invalid stored regional reward offer");
      }
      settledOffer = {
        adUnitId: Item.adUnitId, amount: Item.rewardCoins,
        version: Item.offerVersion, country: Item.rewardCountry,
      };
      validateAdmobOffer(reward, {
        adUnitId: settledOffer.adUnitId, amount: settledOffer.amount, nowMs: now,
      });
    }
  } catch (error) {
    if (error instanceof SsvVerificationError) {
      throw new ApiError(
        error.temporary ? 503 : 403,
        error.temporary ? "検証鍵を取得できません" : "不正な広告報酬通知",
        error.temporary ? "SSV_KEY_TEMPORARY" : "INVALID_SSV",
      );
    }
    throw error;
  }
  const { userId, nonce } = identity;
  const transactionId = reward.transactionId.toLowerCase();
  const receiptKey = Keys.admobReceipt(transactionId);
  const dailyCap = dailyRewardLimit();
  const watchedDayUtc = rewardAdUtcDay(reward.timestampMs);
  // A session started from the login bonus chain settles as a double reward
  // only while its ticket is still the chain's current ticket, bound to this
  // session. Otherwise it settles as an ordinary rewarded ad.
  const loginAdTicket = sessionItem.loginAdTicket;
  const fromChain = loginAdTicket !== undefined;
  const chainKey = Keys.loginAdDouble(userId);
  const readStep = async () => {
    const { Item: chain } = await ddb.send(new GetCommand({
      TableName: tableName(), Key: chainKey, ConsistentRead: true,
    }));
    return loginAdDoubleStep(readLoginAdDoubleRow(chain), {
      ticket: loginAdTicket, day: sessionItem.loginAdDay, nonce,
    });
  };
  const settle = async (step: { granted: number } | null) => {
    const credit = step === null
      ? settledOffer.amount : settledOffer.amount * LOGIN_AD_DOUBLE_MULTIPLIER;
    const grantedAfter = step === null ? 0 : step.granted + 1;
    const nextTicket = step !== null && grantedAfter < LOGIN_AD_DOUBLE_DAILY_LIMIT
      ? randomUUID() : null;
    // The receipt and session prevent duplicate payments in the same write
    // as the balance. A cap counter is included only if a cap is configured.
    await ddb.send(new TransactWriteCommand({
      TransactItems: [
        {
          Put: {
            TableName: tableName(),
            Item: {
              ...receiptKey,
              itemType: "REWARDED_AD_RECEIPT",
              niarimUserId: userId,
              transactionId,
              offerVersion: settledOffer.version,
              earnedCoins: credit,
              ...(step === null ? {} : { bonusMultiplier: LOGIN_AD_DOUBLE_MULTIPLIER }),
              sessionNonce: nonce,
              adUnitSuffix: reward.adUnit,
              receivedAtMs: now,
              // TTL is a storage optimisation; a 7-day signed timestamp
              // boundary prevents old callbacks from becoming valid again.
              ttl: Math.floor(now / 1000) + RECEIPT_LIFETIME_SECONDS,
            },
            ConditionExpression: "attribute_not_exists(pk)",
          },
        },
        {
          Update: {
            TableName: tableName(),
            Key: sessionKey,
            UpdateExpression: "SET consumedAtMs = :now" +
              (fromChain ? ", creditedCoins = :credit" : "") +
              (step === null ? "" : ", loginAdGranted = :grantedAfter") +
              (nextTicket === null ? "" : ", nextLoginAdTicket = :next"),
            ConditionExpression:
              "itemType = :type AND nonce = :nonce AND " +
              "issuedAtMs <= :adTimestamp AND expiresAtMs >= :adTimestamp " +
              "AND offerVersion = :version AND rewardCoins = :amount " +
              "AND attribute_not_exists(consumedAtMs)" +
              (regional ? " AND adUnitId = :unit AND rewardCountry = :country" : ""),
            ExpressionAttributeValues: {
              ":type": "REWARDED_AD_SESSION",
              ":nonce": nonce,
              ":now": now,
              ":adTimestamp": reward.timestampMs,
              ":version": settledOffer.version,
              ":amount": settledOffer.amount,
              ...(regional ? { ":unit": settledOffer.adUnitId, ":country": settledOffer.country } : {}),
              ...(fromChain ? { ":credit": credit } : {}),
              ...(step === null ? {} : { ":grantedAfter": grantedAfter }),
              ...(nextTicket === null ? {} : { ":next": nextTicket }),
            },
          },
        },
        ...(dailyCap === null ? [] : [{
          Update: {
            TableName: tableName(),
            Key: Keys.rewardAdDailyCount(userId, watchedDayUtc),
            UpdateExpression:
              "SET itemType = :type, #ttl = :ttl ADD #consumed :one",
            ExpressionAttributeNames: {
              "#ttl": "ttl",
              "#consumed": "consumed",
            },
            ConditionExpression:
              "attribute_not_exists(#consumed) OR #consumed < :limit",
            ExpressionAttributeValues: {
              ":type": "REWARDED_AD_DAY",
              ":ttl": Math.floor(now / 1000) + RECEIPT_LIFETIME_SECONDS,
              ":one": 1,
              ":limit": dailyCap,
            },
          },
        }]),
        ...(settledOffer.country ? [{
          Update: {
            TableName: tableName(),
            Key: Keys.rewardAdCountryDay(rewardReportDay(reward.timestampMs), settledOffer.country),
            UpdateExpression: "SET #ttl = :ttl ADD completions :one",
            ExpressionAttributeNames: { "#ttl": "ttl" },
            ExpressionAttributeValues: {
              ":ttl": Math.floor(now / 1000) + 40 * 24 * 3600,
              ":one": 1,
            },
          },
        }] : []),
        {
          Put: {
            TableName: tableName(),
            Item: {
              ...Keys.coinHistory(userId, reward.timestampMs, `admob-${transactionId}`),
              itemType: "COIN_HISTORY",
              source: step === null ? "rewarded-ad" : LOGIN_AD_DOUBLE_HISTORY_SOURCE,
              deltaCoins: credit, occurredAtEpochMs: reward.timestampMs,
              transactionId,
            },
            ConditionExpression: "attribute_not_exists(pk)",
          },
        },
        {
          Update: {
            TableName: tableName(),
            Key: Keys.coinWallet(userId),
            UpdateExpression:
              "SET itemType = :type, updatedAtEpochMs = :now " +
              "ADD balanceCoins :reward, rewardedEarnedCoins :reward",
            ConditionExpression:
              "(attribute_not_exists(itemType) OR itemType = :type) " +
              "AND (attribute_not_exists(balanceCoins) OR " +
              "balanceCoins BETWEEN :zero AND :limit)",
            ExpressionAttributeValues: {
              ":type": "COIN_WALLET",
              ":now": now,
              ":reward": credit,
              ":zero": 0,
              ":limit": Number.MAX_SAFE_INTEGER - credit,
            },
          },
        },
          {
            ConditionCheck: {
              TableName: tableName(), Key: Keys.user(userId),
              ConditionExpression: "attribute_not_exists(erasureReceipt)",
            },
          },
        ...(step === null ? [] : [{
          // The chain moves on only with this exact grant: the ticket is
          // spent, the day's count goes up by one (never past the limit)
          // and the next ticket is written only while more remain.
          Update: {
            TableName: tableName(),
            Key: chainKey,
            UpdateExpression: nextTicket === null
              ? "SET granted = :after REMOVE ticketId, sessionNonce"
              : "SET granted = :after, ticketId = :next REMOVE sessionNonce",
            ConditionExpression:
              "itemType = :type AND ticketId = :ticket AND sessionNonce = :nonce " +
              "AND chainDay = :day AND granted = :before AND granted < :limit",
            ExpressionAttributeValues: {
              ":type": LOGIN_AD_DOUBLE_ITEM_TYPE,
              ":ticket": loginAdTicket,
              ":nonce": nonce,
              ":day": sessionItem.loginAdDay,
              ":before": step.granted,
              ":after": grantedAfter,
              ":limit": LOGIN_AD_DOUBLE_DAILY_LIMIT,
              ...(nextTicket === null ? {} : { ":next": nextTicket }),
            },
          },
        }]),
      ],
    }));
  };
  const settledEarlier = async () => {
    // Google retries lost acknowledgments. A duplicate receipt for the
    // SAME account/event is already settled; return 200, never credit twice.
    const existing = await ddb.send(new GetCommand({
      TableName: tableName(), Key: receiptKey, ConsistentRead: true,
    }));
    return existing.Item?.itemType === "REWARDED_AD_RECEIPT" &&
      existing.Item.niarimUserId === userId &&
      existing.Item.earnedCoins === settledOffer.amount * receiptMultiplier(existing.Item) &&
      (!regional || (existing.Item.sessionNonce === nonce &&
        existing.Item.adUnitSuffix === reward.adUnit));
  };
  const cancelled = (error: unknown) =>
    error instanceof TransactionCanceledException ||
    error instanceof ConditionalCheckFailedException;
  const step = fromChain ? await readStep() : null;
  try {
    await settle(step);
  } catch (error) {
    if (!cancelled(error)) throw error;
    if (await settledEarlier()) return ok({ credited: true, duplicate: true });
    // The chain moved on between the read and the write (the next day's
    // claim replaced the ticket, or another start rebound it): the ad was
    // still watched, so it settles once as an ordinary rewarded ad.
    if (step === null || await readStep() !== null) {
      conflict("報酬セッションを確認できません", "SSV_SESSION_CONFLICT");
    }
    try {
      await settle(null);
    } catch (retryError) {
      if (!cancelled(retryError)) throw retryError;
      if (await settledEarlier()) return ok({ credited: true, duplicate: true });
      conflict("報酬セッションを確認できません", "SSV_SESSION_CONFLICT");
    }
  }
  return ok({ credited: true });
}
