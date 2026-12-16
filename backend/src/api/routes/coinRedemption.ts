import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  ConditionalCheckFailedException, TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import { GetCommand, QueryCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import { authenticate, getUser } from "../../lib/auth";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import { badRequest, conflict, forbidden, ok } from "../../lib/response";
import { parseJsonObject } from "../../lib/request";
import { premiumFlexibleOffer } from "../../lib/coinRedemption";
import {
  coveredBy, movedPast, parseUtcOffsetMinutes, plannedSpan,
  type EntitlementSpan,
} from "../../lib/entitlementSchedule";
import { catalogRedemptionQuote, catalogSelectionQuote } from "../../lib/coinRedemptionCatalog";
import { redeemIndividualCoins, individualCoinRedemptionEnabled } from "../../lib/individualCoinRedemption";

/** Read quote from the same server configuration used for spending. */
export async function getCoinRedemptionQuote(event: APIGatewayProxyEventV2) {
  await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  // The catalog is read-only, authenticated and entirely server-priced.
  // A visible catalog price must NEVER imply spending is enabled.
  const request = event.queryStringParameters ?? {};
  if (request.targets !== undefined) {
    const catalog = catalogSelectionQuote(request);
    const enabled = individualCoinRedemptionEnabled() &&
      !catalog.targets.includes("fullPremium");
    return ok({
      ...catalog, enabled, priceCoins:enabled?catalog.catalogPriceCoins:null,
      reason:enabled?null:catalog.reason,
    });
  }
  const quote = catalogRedemptionQuote(request);
  if (quote.target === "fullPremium") {
    return ok(premiumFlexibleOffer(quote.duration,quote.quantity));
  }
  return ok(quote);
}

/**
 * NO CLIENT-SUPPLIED AMOUNTS. One confirmed, atomic transaction:
 * 1) immutable per-user receipt, 2) conditional wallet debit,
 * 3) conditional entitlement extension. Retried requestId returns only
 * the receipt, never charges a second time.
 */
export async function redeemCoins(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const body = parseJsonObject(event.body);
  if (body.targets !== undefined) {
    return redeemIndividualCoins(auth.niarimUserId,body);
  }
  if (body.target !== "fullPremium") {
    badRequest("この内容とは交換できません", "REDEMPTION_NOT_AVAILABLE");
  }
  const duration = body.duration === undefined ? "month" : body.duration;
  const quantity = body.quantity ?? body.months ?? 1;
  if (typeof duration !== "string" ||
      typeof quantity !== "number" ||
      !Number.isSafeInteger(quantity) ||
      (body.months !== undefined && duration !== "month") ||
      (body.months !== undefined && body.quantity !== undefined &&
       body.months !== body.quantity)) {
    badRequest("交換期間が不正です","REDEMPTION_INVALID_DURATION");
  }
  const catalog = catalogRedemptionQuote({
    target:"fullPremium",duration,quantity:String(quantity),
  });
  const offer = premiumFlexibleOffer(catalog.duration,catalog.quantity);
  const months = catalog.duration === "month" ? catalog.quantity : 0;
  const requestId = body.requestId;
  if (typeof requestId !== "string" ||
      !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/.test(requestId)) {
    badRequest("リクエストIDが不正です", "REDEMPTION_REQUEST_ID_INVALID");
  }
  const receiptKey = Keys.coinTransaction(
    auth.niarimUserId, `redeem-${requestId}`);
  // A lost response may arrive after a price change, or after the
  // exchange was switched off. Retry the old, authenticated receipt
  // first; NEVER charge the same request again. (Answering DISABLED
  // here would make the app drop its saved request, and the next tap
  // after re-enabling would debit a second time for one exchange.)
  const already = await ddb.send(new GetCommand({
    TableName: tableName(), Key: receiptKey, ConsistentRead: true,
  }));
  if (already.Item) {
    if (already.Item.itemType !== "COIN_REDEMPTION" ||
        already.Item.target !== "fullPremium" ||
        (already.Item.duration !== undefined
          ? already.Item.duration !== catalog.duration ||
            already.Item.quantity !== catalog.quantity
          : catalog.duration !== "month" || already.Item.months !== months) ||
        already.Item.priceVersion !== body.priceVersion ||
        !Number.isSafeInteger(already.Item.costCoins) ||
        !Number.isSafeInteger(already.Item.expiresAtEpochMs)) {
      conflict("交換履歴が一致しません", "REDEMPTION_REQUEST_REUSED");
    }
    return ok({
      redeemed: true, duplicate: true,
      target: "fullPremium", costCoins: already.Item.costCoins,
      expiresAtEpochMs: already.Item.expiresAtEpochMs,
      activeSinceEpochMs: already.Item.activeSinceEpochMs ?? null,
      movedByTarget: already.Item.movedByTarget ?? {},
    });
  }
  if (!offer.enabled || offer.priceCoins === null ||
      offer.priceVersion === null) {
    forbidden("オパールの交換は一時的に停止しています", "REDEMPTION_DISABLED");
  }
  if (body.priceVersion !== offer.priceVersion) {
    conflict("交換価格が変更されました。再確認してください",
      "REDEMPTION_PRICE_CHANGED");
  }
  const user = await getUser(auth.niarimUserId);
  const preflightNow = Date.now();
  // A stale 15-minute verification lease must NOT imply that the Play
  // subscription's paid term has ended. Fail closed until its known expiry
  // or an authoritative cancellation/revocation re-check clears it.
  const playTermNotExpired =
    typeof user?.playPremiumExpiresAtEpochMs === "number" &&
    Number.isSafeInteger(user.playPremiumExpiresAtEpochMs) &&
    user.playPremiumExpiresAtEpochMs > preflightNow;
  // The Microsoft Store term is the same account premium: exchanging
  // coins during it would double-pay for time already covered.
  const msStoreTermNotExpired =
    typeof user?.msStorePremiumExpiresAtEpochMs === "number" &&
    Number.isSafeInteger(user.msStorePremiumExpiresAtEpochMs) &&
    user.msStorePremiumExpiresAtEpochMs > preflightNow;
  if (!user || user.itemType !== "USER" ||
      user.membershipTier !== "free" || playTermNotExpired ||
      msStoreTermNotExpired) {
    // A coin-funded Premium membership is allowed to add another month.
    // An active store subscription still requires separate pause/resume logic.
    forbidden("プレミアムに加入している間は、オパールで延長できません",
      "REDEMPTION_SUBSCRIPTION_CONFLICT");
  }

  const entitlementKey = Keys.rewardEntitlement(
    auth.niarimUserId, "fullPremium");
  const offsetMinutes = parseUtcOffsetMinutes(body.utcOffsetMinutes);
  if (offsetMinutes === null) {
    badRequest("時間帯が不正です", "REDEMPTION_INVALID_OFFSET");
  }
  // Every entitlement row of this account: Full Premium and the single
  // benefits it covers (their time left is moved past the bought time).
  const page = await ddb.send(new QueryCommand({
    TableName: tableName(),
    KeyConditionExpression: "pk = :owner AND begins_with(sk, :prefix)",
    ExpressionAttributeValues: {
      ":owner": `USER#${auth.niarimUserId}`, ":prefix": "ENTITLEMENT#",
    },
    ConsistentRead: true,
  }));
  const rows = new Map<string, Record<string, unknown>>();
  for (const item of page.Items ?? []) {
    if (typeof item.sk === "string") {
      rows.set(item.sk.slice("ENTITLEMENT#".length), item);
    }
  }
  const spanOf = (target: string): EntitlementSpan | undefined => {
    const row = rows.get(target);
    if (!row) return undefined;
    if (row.itemType !== "REWARD_ENTITLEMENT") {
      forbidden("特典データに不整合があります", "ENTITLEMENT_TYPE_CONFLICT");
    }
    if (row.status === "paused") {
      conflict("一時停止している特典は延長できません",
        "REDEMPTION_PAUSED_ENTITLEMENT");
    }
    if (row.status !== undefined && row.status !== "active") {
      // A status this server never writes cannot be extended: say so
      // before any debit, instead of failing the transaction forever
      // with a state-changed answer the app must keep retrying.
      forbidden("特典期限の再検証が必要です", "ENTITLEMENT_INVALID");
    }
    const expiry = row.expiresAtEpochMs;
    if (typeof expiry !== "number" || !Number.isSafeInteger(expiry) ||
        expiry < 0) {
      forbidden("特典期限の再検証が必要です", "ENTITLEMENT_INVALID");
    }
    const since = row.activeSinceEpochMs;
    const anchor = row.monthAnchorDay;
    return {
      expiresAtEpochMs: expiry as number,
      ...(Number.isSafeInteger(since)
        ? { activeSinceEpochMs: since as number } : {}),
      ...(Number.isSafeInteger(anchor)
        ? { monthAnchorDay: anchor as number } : {}),
    };
  };
  const previousSpan = spanOf("fullPremium");
  const oldExpiry = previousSpan?.expiresAtEpochMs;
  const now = Date.now();
  const planned = plannedSpan({
    now, current: previousSpan, coveringEnds: [],
    duration: catalog.duration, quantity: catalog.quantity,
    offsetMinutes: offsetMinutes as number,
  });
  const expiresAtEpochMs = planned.expiresAtEpochMs;
  const oldExpiryCondition = oldExpiry === undefined
    ? "attribute_not_exists(expiresAtEpochMs)"
    : "expiresAtEpochMs = :oldExpiry";
  const amount = offer.priceCoins;
  // The single benefits still running after the bought time starts keep
  // what they had left past it (the owner's decision, 2026-12-01).
  const movedByTarget: Record<string, number> = {};
  const moves: object[] = [];
  const coveredGuards: object[] = [];
  for (const covered of coveredBy("fullPremium")) {
    const span = spanOf(covered);
    const moved = span === undefined ||
        (rows.get(covered)?.status !== "active" &&
         rows.get(covered)?.status !== undefined)
      ? null
      : movedPast(span, planned.start,
          planned.expiresAtEpochMs - planned.start);
    if (moved === null) {
      // Not moved as read: it must still be as read when the debit
      // commits. A single benefit bought after this read (its exchange
      // committing first) would otherwise run under Full Premium and be
      // consumed without ever being moved past it.
      coveredGuards.push({ ConditionCheck: {
        TableName: tableName(),
        Key: Keys.rewardEntitlement(auth.niarimUserId, covered),
        ConditionExpression: span === undefined
          ? "attribute_not_exists(itemType)"
          : "expiresAtEpochMs = :expiry",
        ...(span === undefined ? {} : { ExpressionAttributeValues: {
          ":expiry": span.expiresAtEpochMs,
        } }),
      } });
      continue;
    }
    movedByTarget[covered] = moved.expiresAtEpochMs;
    moves.push({
      Update: {
        TableName: tableName(),
        Key: Keys.rewardEntitlement(auth.niarimUserId, covered),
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
          ":oldExpiry": span!.expiresAtEpochMs,
          ...(moved.activeSinceEpochMs === undefined
            ? {} : { ":since": moved.activeSinceEpochMs }),
        },
      },
    });
  }

  try {
    await ddb.send(new TransactWriteCommand({
      TransactItems: [
        {
          Put: {
            TableName: tableName(),
            Item: {
              ...receiptKey,
              itemType: "COIN_REDEMPTION",
              requestId,
              target: "fullPremium",
              months,
              duration:catalog.duration,
              quantity:catalog.quantity,
              priceVersion: offer.priceVersion,
              costCoins: amount,
              redeemedAtMs: now,
              expiresAtEpochMs,
              ...(planned.activeSinceEpochMs === undefined
                ? {} : { activeSinceEpochMs: planned.activeSinceEpochMs }),
              movedByTarget,
            },
            ConditionExpression: "attribute_not_exists(pk)",
          },
        },
        {
          Update: {
            TableName: tableName(),
            Key: Keys.coinWallet(auth.niarimUserId),
            UpdateExpression:
              "SET updatedAtEpochMs = :now ADD balanceCoins :minus, " +
              "redeemedCoins :price",
            ConditionExpression:
              "itemType = :wallet AND balanceCoins >= :price",
            ExpressionAttributeValues: {
              ":wallet": "COIN_WALLET",
              ":now": now,
              ":minus": -amount,
              ":price": amount,
            },
          },
        },
        {
          Update: {
            TableName: tableName(),
            Key: entitlementKey,
            UpdateExpression:
              "SET itemType = :type, entitlement = :entitlement, " +
              "#status = :active, expiresAtEpochMs = :expiry, " +
              "#source = :source, lastRedemptionId = :requestId" +
              (planned.activeSinceEpochMs === undefined
                ? "" : ", activeSinceEpochMs = :since") +
              (planned.monthAnchorDay === undefined
                ? "" : ", monthAnchorDay = :anchor"),
            ConditionExpression:
              "(attribute_not_exists(itemType) OR itemType = :type) " +
              "AND (attribute_not_exists(#status) OR #status = :active) " +
              `AND ${oldExpiryCondition}`,
            ExpressionAttributeNames: { "#status": "status", "#source": "source" },
            ExpressionAttributeValues: {
              ":type": "REWARD_ENTITLEMENT",
              ":entitlement": "fullPremium",
              ":active": "active",
              ":expiry": expiresAtEpochMs,
              ":source": "coin-redemption",
              ":requestId": requestId,
              ...(oldExpiry === undefined ? {} : { ":oldExpiry": oldExpiry }),
              ...(planned.activeSinceEpochMs === undefined
                ? {} : { ":since": planned.activeSinceEpochMs }),
              ...(planned.monthAnchorDay === undefined
                ? {} : { ":anchor": planned.monthAnchorDay }),
            },
          },
        },
        {
          Update: {
            TableName: tableName(),
            Key: Keys.user(auth.niarimUserId),
            UpdateExpression: "SET coinPremiumExpiresAtEpochMs = :expires",
            ConditionExpression:
              "itemType = :user AND membershipTier = :free AND " +
              "(attribute_not_exists(playPremiumExpiresAtEpochMs) OR " +
              "playPremiumExpiresAtEpochMs <= :now) AND " +
              "(attribute_not_exists(msStorePremiumExpiresAtEpochMs) OR " +
              "msStorePremiumExpiresAtEpochMs <= :now) AND " +
              "(attribute_not_exists(coinPremiumExpiresAtEpochMs) OR " +
              "coinPremiumExpiresAtEpochMs <= :expires)",
            ExpressionAttributeValues: {
              ":user": "USER", ":free": "free",
              ":now": now, ":expires": expiresAtEpochMs,
            },
          },
        },
        ...moves,
        ...coveredGuards,
        {
          Put: {
            TableName: tableName(),
            Item: {
              ...Keys.coinHistory(auth.niarimUserId, now, `redeem-${requestId}`),
              itemType: "COIN_HISTORY", source: "coin-redemption",
              deltaCoins: -amount, occurredAtEpochMs: now,
              target: "fullPremium", requestId,
            },
            ConditionExpression: "attribute_not_exists(pk)",
          },
        },
      ],
    }));
  } catch (error) {
    if (error instanceof TransactionCanceledException ||
        error instanceof ConditionalCheckFailedException) {
      // A response can be lost after commit. The same UUID MUST NOT debit
      // again; return the original receipt's expiry and cost.
      const receipt = await ddb.send(new GetCommand({
        TableName: tableName(),
        Key: receiptKey, ConsistentRead: true,
      }));
      const old = receipt.Item;
      if (old?.itemType === "COIN_REDEMPTION" &&
          old.target === "fullPremium" &&
          (old.duration !== undefined
            ? old.duration === catalog.duration &&
              old.quantity === catalog.quantity
            : catalog.duration === "month" && old.months === months) &&
          old.priceVersion === offer.priceVersion &&
          old.costCoins === amount &&
          Number.isSafeInteger(old.expiresAtEpochMs)) {
        return ok({
          redeemed: true, duplicate: true, costCoins: amount,
          target: "fullPremium", expiresAtEpochMs: old.expiresAtEpochMs,
          activeSinceEpochMs: old.activeSinceEpochMs ?? null,
          movedByTarget: old.movedByTarget ?? {},
        });
      }
      conflict("残高または特典状態が更新されました。再読み込みしてください",
        "REDEMPTION_STATE_CHANGED");
    }
    throw error;
  }
  return ok({
    redeemed: true, duplicate: false, costCoins: amount,
    target: "fullPremium", expiresAtEpochMs,
    activeSinceEpochMs: planned.activeSinceEpochMs ?? null, movedByTarget,
  });
}
