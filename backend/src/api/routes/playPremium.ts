import { createHash } from "node:crypto";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  ConditionalCheckFailedException, TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import {
  GetCommand, QueryCommand, TransactWriteCommand, UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import { authenticate } from "../../lib/auth";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import { ApiError, badRequest, conflict, forbidden, ok } from "../../lib/response";
import { parseJsonObject } from "../../lib/request";
import {
  PLAY_PACKAGE_NAME, PLAY_SUBSCRIPTION_PRODUCTS, cancelGooglePlaySubscription,
  evaluatePlaySubscription, playObfuscatedAccountId,
  playPurchaseBelongsToAccount, playSubscriptionState,
  queryGooglePlaySubscription, playWorkloadIdentityConfig,
  type PlayProductId,
} from "../../lib/playVerification";
import { coveredBy, movedPast } from "../../lib/entitlementSchedule";

const VALIDATION_LEASE_MS = 15 * 60_000;
/** The production purchase-verification path is disabled by default. */
export function playVerificationEnabled(): boolean {
  return process.env.PLAY_PURCHASE_VERIFICATION_ENABLED === "true" &&
    process.env.PLAY_ANDROID_PACKAGE_NAME === PLAY_PACKAGE_NAME &&
    // Never open an actual Play purchase UI while the AWS runtime lacks
    // an authenticated, keyless Google Android Publisher API identity.
    playWorkloadIdentityConfig() !== null;
}

/** A purchase must never open Billing when backend verification is off. */
export async function getPlayPurchaseAvailability(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const enabled = playVerificationEnabled();
  return ok({
    enabled,
    products: enabled ? PLAY_SUBSCRIPTION_PRODUCTS : [],
    // The app passes this to Billing as applicationUserName
    // (obfuscatedAccountId) so the purchase is bound to this account
    // before money moves; verify/cancel refuse a purchase carrying
    // another account's value. Only the signed-in account's own value
    // is ever returned, and only while checkout may open.
    ...(enabled
      ? { obfuscatedAccountId: playObfuscatedAccountId(auth.niarimUserId) }
      : {}),
  });
}

/** Body validation shared by the verify and cancel routes. */
function parsePlayPurchase(event: APIGatewayProxyEventV2):
    { productId: PlayProductId; token: string } {
  const body = parseJsonObject(event.body);
  if (typeof body.productId !== "string" ||
      !PLAY_SUBSCRIPTION_PRODUCTS.includes(body.productId as PlayProductId)) {
    badRequest("購入商品IDが不正です", "PLAY_INVALID_PRODUCT");
  }
  const productId = body.productId as PlayProductId;
  const token = body.purchaseToken;
  if (typeof token !== "string" || token.length < 16 || token.length > 2048 ||
      !/^[A-Za-z0-9._:=-]+$/.test(token)) {
    badRequest("購入トークンが不正です", "PLAY_INVALID_TOKEN");
  }
  return { productId, token };
}

export async function verifyMyPlayPremium(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  if (!playVerificationEnabled()) {
    forbidden("Google Playでの購入確認は一時的に停止しています", "PLAY_VERIFICATION_DISABLED");
  }
  const { productId, token } = parsePlayPurchase(event);
  let purchase: unknown;
  try {
    purchase = await queryGooglePlaySubscription(PLAY_PACKAGE_NAME, token);
  } catch {
    throw new ApiError(503, "Google Playで購入状態を確認できません",
      "PLAY_VERIFICATION_UNAVAILABLE");
  }
  if (!playPurchaseBelongsToAccount(purchase, auth.niarimUserId)) {
    // Bought while signed in as another NIARIM account: never record it
    // here, however valid the token is at Google.
    forbidden("この購入はご本人のものとして確認できません",
      "PLAY_PURCHASE_NOT_OWNED");
  }
  const hash = createHash("sha256").update(token, "utf8").digest("hex");
  // Two tries: an Opal exchange committing at the same moment changes the
  // entitlement rows read here, and the second try reads them again.
  for (let attempt = 0; ; attempt++) {
    try {
      return await recordVerification(
        auth.niarimUserId, productId, purchase, hash);
    } catch (error) {
      if (attempt === 0 && error instanceof TransactionCanceledException) {
        continue;
      }
      if (error instanceof TransactionCanceledException) {
        conflict("購入トークンの所有者または購入状態を確認できません",
          "PLAY_PURCHASE_CONFLICT");
      }
      throw error;
    }
  }
}

/**
 * In-app cancellation (the owner's decision, 2026-12-05: a cancel button
 * inside the app, carried out by this server). The presented token must
 * hash to the caller's own recorded purchase before Google is asked
 * anything; the raw token is never stored. Cancelling stops renewal only —
 * the paid period runs to its end — and the record is re-synced from
 * Google's fresh answer, in the same shape a verify returns.
 */
export async function cancelMyPlayPremium(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  if (!playVerificationEnabled()) {
    forbidden("Google Playでの購入確認は一時的に停止しています", "PLAY_VERIFICATION_DISABLED");
  }
  const { productId, token } = parsePlayPurchase(event);
  const hash = createHash("sha256").update(token, "utf8").digest("hex");
  const user = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.user(auth.niarimUserId),
    ConsistentRead: true,
  }));
  if (user.Item?.itemType !== "USER" ||
      user.Item.playPremiumTokenHash !== hash ||
      user.Item.playPremiumProductId !== productId) {
    forbidden("この購入はご本人のものとして確認できません", "PLAY_PURCHASE_NOT_OWNED");
  }
  let cancelRejected = false;
  try {
    await cancelGooglePlaySubscription(PLAY_PACKAGE_NAME, productId, token);
  } catch {
    // Google rejects cancelling an already-cancelled subscription; the
    // re-read below decides whether this was really a failure.
    cancelRejected = true;
  }
  let purchase: unknown;
  try {
    purchase = await queryGooglePlaySubscription(PLAY_PACKAGE_NAME, token);
  } catch {
    throw new ApiError(503, "Google Playで購入状態を確認できません",
      "PLAY_VERIFICATION_UNAVAILABLE");
  }
  if (!playPurchaseBelongsToAccount(purchase, auth.niarimUserId)) {
    forbidden("この購入はご本人のものとして確認できません",
      "PLAY_PURCHASE_NOT_OWNED");
  }
  if (cancelRejected &&
      playSubscriptionState(purchase) !== "SUBSCRIPTION_STATE_CANCELED") {
    throw new ApiError(503, "Google Playで解約できませんでした",
      "PLAY_VERIFICATION_UNAVAILABLE");
  }
  return recordCancellation(auth.niarimUserId, productId, purchase, hash);
}

/**
 * Re-syncs the premium record after a cancellation. Unlike a verify, the
 * period's end never moves here, so no Opal entitlement is shifted and the
 * token row needs no write: only the caller's own checked state refreshes,
 * still bound to the same purchase by its hash.
 */
async function recordCancellation(
  niarimUserId: string, productId: PlayProductId, purchase: unknown,
  hash: string,
) {
  const now = Date.now();
  const inspected = evaluatePlaySubscription(purchase, productId, now);
  const expiry = inspected.active ? inspected.expiresAtEpochMs! : 0;
  const validatedUntil = inspected.active
    ? Math.min(expiry, now + VALIDATION_LEASE_MS) : 0;
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.user(niarimUserId),
      UpdateExpression:
        "SET playPremiumExpiresAtEpochMs = :expires, " +
        "playPremiumVerifiedUntilEpochMs = :until, " +
        "playPremiumCheckedAtMs = :now",
      ConditionExpression:
        "itemType = :user AND playPremiumTokenHash = :hash AND " +
        "playPremiumProductId = :product AND " +
        "(attribute_not_exists(playPremiumCheckedAtMs) OR " +
        "playPremiumCheckedAtMs <= :now)",
      ExpressionAttributeValues: {
        ":user": "USER", ":hash": hash, ":product": productId,
        ":expires": expiry, ":until": validatedUntil, ":now": now,
      },
    }));
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) {
      conflict("購入状態が変わったため、解約を確認できません",
        "PLAY_PURCHASE_CONFLICT");
    }
    throw error;
  }
  return ok({
    verified: inspected.active, productId,
    expiresAtEpochMs: inspected.active ? expiry : null,
    verifiedUntilEpochMs: inspected.active ? validatedUntil : null,
    // Same lease anchor as a verify: the app measures from the server clock.
    serverTimeEpochMs: now,
    autoRenewing: inspected.active ? inspected.autoRenewing : null,
  });
}

/**
 * Records one verification. While the subscription runs, the Opal
 * entitlements it covers do not run down: each time its known end moves
 * later, the time they had left past the part not yet covered is moved past
 * the new end (the owner's decision, 2026-12-01).
 */
async function recordVerification(
  niarimUserId: string, productId: PlayProductId, purchase: unknown,
  hash: string,
) {
  const now = Date.now();
  const inspected = evaluatePlaySubscription(purchase, productId, now);
  const expiry = inspected.active ? inspected.expiresAtEpochMs! : 0;
  const validatedUntil = inspected.active
    ? Math.min(expiry, now + VALIDATION_LEASE_MS) : 0;
  const user = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.user(niarimUserId), ConsistentRead: true,
  }));
  const shiftedUntil = user.Item?.playShiftedUntilEpochMs;
  const coveredFrom = Math.max(now,
    Number.isSafeInteger(shiftedUntil) ? shiftedUntil as number : 0);
  const gained = inspected.active ? expiry - coveredFrom : 0;
  const moves: object[] = [];
  let coinPremiumExpiry: number | null = null;
  if (gained > 0) {
    const page = await ddb.send(new QueryCommand({
      TableName: tableName(),
      KeyConditionExpression: "pk = :owner AND begins_with(sk, :prefix)",
      ExpressionAttributeValues: {
        ":owner": `USER#${niarimUserId}`, ":prefix": "ENTITLEMENT#",
      },
      ConsistentRead: true,
    }));
    const rows = new Map<string, Record<string, unknown>>();
    for (const row of page.Items ?? []) {
      if (typeof row.sk === "string") {
        rows.set(row.sk.slice("ENTITLEMENT#".length), row);
      }
    }
    // Every Opal entitlement the subscription covers: Full Premium, the
    // single benefits and All Ads (coveredBy lists the latter two).
    for (const target of ["fullPremium", ...coveredBy("fullPremium")]) {
      const row = rows.get(target);
      const movable = row?.itemType === "REWARD_ENTITLEMENT" &&
        (row.status === "active" || row.status === undefined) &&
        Number.isSafeInteger(row.expiresAtEpochMs);
      const since = row?.activeSinceEpochMs;
      const moved = movable ? movedPast({
        expiresAtEpochMs: row!.expiresAtEpochMs as number,
        ...(Number.isSafeInteger(since)
          ? { activeSinceEpochMs: since as number } : {}),
      }, coveredFrom, gained) : null;
      if (moved === null) {
        // Not moved as read: it must still be as read when this commits.
        // An exchange committing after the read above (the Play term not
        // yet recorded, so it was allowed) would otherwise create a
        // benefit that runs down under the subscription unshifted; the
        // cancelled transaction is retried and shifts it then.
        moves.push({ ConditionCheck: {
          TableName: tableName(),
          Key: Keys.rewardEntitlement(niarimUserId, target),
          ConditionExpression: row === undefined
            ? "attribute_not_exists(itemType)"
            : Number.isSafeInteger(row.expiresAtEpochMs)
              ? "expiresAtEpochMs = :expiry"
              : "attribute_exists(itemType)",
          ...(row !== undefined &&
              Number.isSafeInteger(row.expiresAtEpochMs)
            ? { ExpressionAttributeValues: {
                ":expiry": row.expiresAtEpochMs,
              } } : {}),
        } });
        continue;
      }
      if (target === "fullPremium") coinPremiumExpiry = moved.expiresAtEpochMs;
      moves.push({
        Update: {
          TableName: tableName(),
          Key: Keys.rewardEntitlement(niarimUserId, target),
          UpdateExpression: "SET expiresAtEpochMs = :expiry, #status = :active" +
            (moved.activeSinceEpochMs === undefined
              ? "" : ", activeSinceEpochMs = :since"),
          ConditionExpression:
            "itemType = :type AND " +
            "(attribute_not_exists(#status) OR #status = :active) AND " +
            "expiresAtEpochMs = :oldExpiry",
          ExpressionAttributeNames: { "#status": "status" },
          ExpressionAttributeValues: {
            ":type": "REWARD_ENTITLEMENT", ":active": "active",
            ":expiry": moved.expiresAtEpochMs,
            ":oldExpiry": row!.expiresAtEpochMs,
            ...(moved.activeSinceEpochMs === undefined
              ? {} : { ":since": moved.activeSinceEpochMs }),
          },
        },
      });
    }
  }
  {
    await ddb.send(new TransactWriteCommand({
      TransactItems: [
        {
          Update: {
            TableName: tableName(),
            Key: Keys.playPurchaseToken(hash),
            UpdateExpression:
              "SET itemType = if_not_exists(itemType,:type), " +
              "niarimUserId = if_not_exists(niarimUserId,:owner), " +
              "verifiedAtMs = :now",
            ConditionExpression:
              "(attribute_not_exists(itemType) OR itemType = :type) AND " +
              "(attribute_not_exists(niarimUserId) OR niarimUserId = :owner)",
            ExpressionAttributeValues: {
              ":type": "PLAY_PURCHASE_TOKEN",
              ":owner": niarimUserId,
              ":now": now,
            },
          },
        },
        {
          Update: {
            TableName: tableName(),
            Key: Keys.user(niarimUserId),
            UpdateExpression:
              "SET playPremiumTokenHash = :hash, " +
              "playPremiumProductId = :product, " +
              "playPremiumExpiresAtEpochMs = :expires, " +
              "playPremiumVerifiedUntilEpochMs = :until, " +
              "playPremiumCheckedAtMs = :now" +
              (gained > 0 ? ", playShiftedUntilEpochMs = :expires" : "") +
              (coinPremiumExpiry !== null
                ? ", coinPremiumExpiresAtEpochMs = :coinExpiry" : ""),
            ConditionExpression:
              "itemType = :user AND " +
              "(attribute_not_exists(playPremiumCheckedAtMs) OR " +
              "playPremiumCheckedAtMs <= :now) AND " +
              (Number.isSafeInteger(shiftedUntil)
                ? "playShiftedUntilEpochMs = :shiftedUntil"
                : "attribute_not_exists(playShiftedUntilEpochMs)") +
              (inspected.active ? "" :
                " AND (attribute_not_exists(playPremiumTokenHash) OR " +
                "playPremiumTokenHash = :hash)"),
            ExpressionAttributeValues: {
              ":user": "USER", ":hash": hash, ":product": productId,
              ":expires": expiry, ":until": validatedUntil, ":now": now,
              ...(Number.isSafeInteger(shiftedUntil)
                ? { ":shiftedUntil": shiftedUntil } : {}),
              ...(coinPremiumExpiry !== null
                ? { ":coinExpiry": coinPremiumExpiry } : {}),
            },
          },
        },
        ...moves,
      ],
    }));
  }
  return ok({
    verified: inspected.active, productId,
    expiresAtEpochMs: inspected.active ? expiry : null,
    verifiedUntilEpochMs: inspected.active ? validatedUntil : null,
    // The app measures the lease from this time, so a phone clock a few
    // minutes off does not refuse a paid subscription.
    serverTimeEpochMs: now,
    autoRenewing: inspected.active ? inspected.autoRenewing : null,
  });
}

/**
 * RTDN re-sync (playRtdn.ts): the notification is only a hint. The
 * subscription is re-queried at Google and recorded through exactly the
 * same path a verify uses — same token-owner row, same entitlement
 * shifting, same lease — so a renewal, hold, grace period, revocation
 * or expiry reaches the account even while no app is running, instead
 * of waiting for the next verify or the lease to lapse. The purchase
 * must still belong to the account the token row names.
 */
export async function resyncPlayPremiumFromNotification(
  niarimUserId: string, productId: PlayProductId, purchaseToken: string,
): Promise<boolean> {
  const purchase = await queryGooglePlaySubscription(
    PLAY_PACKAGE_NAME, purchaseToken);
  if (!playPurchaseBelongsToAccount(purchase, niarimUserId)) return false;
  const hash = createHash("sha256").update(purchaseToken, "utf8")
    .digest("hex");
  for (let attempt = 0; ; attempt++) {
    try {
      await recordVerification(niarimUserId, productId, purchase, hash);
      return true;
    } catch (error) {
      if (attempt === 0 && error instanceof TransactionCanceledException) {
        continue;
      }
      throw error;
    }
  }
}

/**
 * A voided (refunded / charged-back) purchase ends Premium at once,
 * even if the subscriptionsv2 answer still shows time left. Only the
 * account whose recorded purchase hashes to this token is touched; a
 * token recorded for another account, or not recorded, changes nothing.
 * Returns whether a record was cleared.
 */
export async function expireVoidedPlayPremium(
  niarimUserId: string, purchaseToken: string,
): Promise<boolean> {
  const hash = createHash("sha256").update(purchaseToken, "utf8")
    .digest("hex");
  const now = Date.now();
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.user(niarimUserId),
      UpdateExpression:
        "SET playPremiumExpiresAtEpochMs = :zero, " +
        "playPremiumVerifiedUntilEpochMs = :zero, " +
        "playPremiumCheckedAtMs = :now",
      ConditionExpression:
        "itemType = :user AND playPremiumTokenHash = :hash",
      ExpressionAttributeValues: {
        ":user": "USER", ":hash": hash, ":zero": 0, ":now": now,
      },
    }));
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}
