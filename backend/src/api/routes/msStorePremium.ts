import { createHash } from "node:crypto";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import {
  GetCommand, QueryCommand, TransactWriteCommand,
} from "@aws-sdk/lib-dynamodb";
import { authenticate } from "../../lib/auth";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import { ApiError, badRequest, conflict, forbidden, ok } from "../../lib/response";
import { parseJsonObject } from "../../lib/request";
import { coveredBy, movedPast } from "../../lib/entitlementSchedule";
import { premiumRecordLeaseUntil } from "../../lib/premiumLease";
import {
  MSSTORE_COLLECTIONS_TICKET_AUDIENCE, evaluateMsStoreCollections,
  fetchEntraAccessToken, msStoreConfig, queryMsStoreCollections,
  storeIdKeyPublisherUserId, type MsStoreConfig,
} from "../../lib/msStoreVerification";

const VALIDATION_LEASE_MS = 15 * 60_000;

/**
 * Microsoft Store premium (Windows版) and the unified premium read.
 *
 * The entitlement lives on the NIARIM account (the Google account), not
 * on the store: a Play subscription recorded by playPremium.ts and a
 * Microsoft Store subscription recorded here both surface through
 * GET /me/premium, so buying on Android premiums Windows and buying on
 * Windows premiums Android, with no double payment. The Play path is
 * untouched; this file only adds the Microsoft record beside it and
 * the shared read. With the MSSTORE_* environment unset every route
 * here reports disabled and writes nothing, so production behaviour is
 * unchanged until the owner completes the Partner Center setup.
 */

export function msStoreVerificationEnabled(): boolean {
  return msStoreConfig() !== null;
}

function requireConfig(): MsStoreConfig {
  const config = msStoreConfig();
  if (!config) {
    forbidden(
      "Microsoft Storeでの購入確認は一時的に停止しています",
      "MSSTORE_VERIFICATION_DISABLED",
    );
  }
  return config!;
}

/**
 * Preflight before the app opens the Microsoft Store purchase UI, the
 * counterpart of the Play availability check. The add-on Store IDs are
 * not secrets; returning them keeps the app and the backend pointed at
 * the same products without a rebuild (a --dart-define in the app can
 * still override them for testing).
 */
export async function getMsStorePurchaseAvailability(
  event: APIGatewayProxyEventV2,
) {
  await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const config = msStoreConfig();
  return ok({
    enabled: config !== null,
    products: config
      ? [
          {
            productId: "niarim_premium_monthly",
            storeId: config.storeIds.niarim_premium_monthly,
          },
          {
            productId: "niarim_premium_yearly",
            storeId: config.storeIds.niarim_premium_yearly,
          },
        ]
      : [],
  });
}

/**
 * The collections ID key ticket the app passes to
 * StoreContext.GetCustomerCollectionsIdAsync. It is an Entra token for
 * the b2b/keys/create/collections audience only; it cannot query the
 * collection API itself (that needs the separate service audience,
 * which never leaves this backend).
 */
export async function postMsStoreCollectionsTicket(
  event: APIGatewayProxyEventV2,
) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const config = requireConfig();
  let ticket: string;
  try {
    ticket = await fetchEntraAccessToken(
      config, MSSTORE_COLLECTIONS_TICKET_AUDIENCE,
    );
  } catch {
    throw new ApiError(503, "Microsoft Storeで購入状態を確認できません",
      "MSSTORE_VERIFICATION_UNAVAILABLE");
  }
  return ok({
    serviceTicket: ticket,
    // The app embeds this as publisherUserId in the Store ID key; the
    // verify route refuses a key minted for another account.
    publisherUserId: auth.niarimUserId,
    serverTimeEpochMs: Date.now(),
  });
}

/**
 * Verifies the caller's Microsoft Store subscription from the Store ID
 * key their Windows app obtained, and records it on the account in the
 * same response shape the Play verify returns (plus `source`), so the
 * app applies both through one path. autoRenewing is null: the
 * collection API reports the paid-through date, not the renewal state.
 */
export async function verifyMyMsStorePremium(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const config = requireConfig();
  const body = parseJsonObject(event.body);
  const storeIdKey = body.storeIdKey;
  if (typeof storeIdKey !== "string" || storeIdKey.length < 32 ||
      storeIdKey.length > 8192) {
    badRequest("Microsoft Storeの購入キーが不正です", "MSSTORE_INVALID_KEY");
  }
  if (storeIdKeyPublisherUserId(storeIdKey as string) !== auth.niarimUserId) {
    forbidden("この購入はご本人のものとして確認できません",
      "MSSTORE_PURCHASE_NOT_OWNED");
  }
  let collections: unknown;
  try {
    collections = await queryMsStoreCollections(config, {
      storeIdKey: storeIdKey as string,
      localTicketReference: auth.niarimUserId,
    });
  } catch {
    throw new ApiError(503, "Microsoft Storeで購入状態を確認できません",
      "MSSTORE_VERIFICATION_UNAVAILABLE");
  }
  const now = Date.now();
  const inspected = evaluateMsStoreCollections(
    collections, config.storeIds, now,
  );
  if (inspected.active && !inspected.itemIdentity) {
    // An active item without a stable identity cannot be bound to one
    // account; refuse rather than premium-enable an unbindable claim.
    throw new ApiError(503, "Microsoft Storeで購入状態を確認できません",
      "MSSTORE_VERIFICATION_UNAVAILABLE");
  }
  for (let attempt = 0; ; attempt++) {
    try {
      return await recordVerification(auth.niarimUserId, inspected, now);
    } catch (error) {
      if (attempt === 0 && error instanceof TransactionCanceledException) {
        continue;
      }
      if (error instanceof TransactionCanceledException) {
        conflict("購入の所有者または購入状態を確認できません",
          "MSSTORE_PURCHASE_CONFLICT");
      }
      throw error;
    }
  }
}

type Inspected = ReturnType<typeof evaluateMsStoreCollections>;

/**
 * Records one Microsoft Store verification beside the Play record.
 * While the subscription runs, covered Opal entitlements do not run
 * down, exactly as for Play: the shared playShiftedUntilEpochMs marker
 * (plus this source's own) makes the two sources shift each covered
 * period only once between them, whichever verifies first.
 *
 * An inactive answer clears the record only when the expired/revoked
 * item is the same purchase that was recorded; an answer from a
 * different Microsoft account (no matching item) leaves the record to
 * expire on its own date instead of cancelling someone else's term.
 */
async function recordVerification(
  niarimUserId: string, inspected: Inspected, now: number,
) {
  const user = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.user(niarimUserId),
    ConsistentRead: true,
  }));
  const storedHash = user.Item?.msStorePremiumItemHash;
  const activeHash = inspected.itemIdentity
    ? createHash("sha256").update(inspected.itemIdentity, "utf8")
        .digest("hex")
    : null;
  const inactiveHash = inspected.inactiveItemIdentity
    ? createHash("sha256").update(inspected.inactiveItemIdentity, "utf8")
        .digest("hex")
    : null;
  const clearsRecord = !inspected.active &&
    typeof storedHash === "string" && storedHash === inactiveHash;
  if (!inspected.active && !clearsRecord) {
    return ok({
      verified: false, source: "microsoftStore", productId: null,
      expiresAtEpochMs: null, verifiedUntilEpochMs: null,
      serverTimeEpochMs: now, autoRenewing: null, recordCleared: false,
    });
  }
  const expiry = inspected.active ? inspected.expiresAtEpochMs! : 0;
  const validatedUntil = inspected.active
    ? Math.min(expiry, now + VALIDATION_LEASE_MS) : 0;
  const playShiftedUntil = user.Item?.playShiftedUntilEpochMs;
  const msShiftedUntil = user.Item?.msStoreShiftedUntilEpochMs;
  const coveredFrom = Math.max(
    now,
    Number.isSafeInteger(playShiftedUntil) ? playShiftedUntil as number : 0,
    Number.isSafeInteger(msShiftedUntil) ? msShiftedUntil as number : 0,
  );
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
  const hash = inspected.active ? activeHash! : (storedHash as string);
  await ddb.send(new TransactWriteCommand({
    TransactItems: [
      {
        Update: {
          TableName: tableName(),
          Key: Keys.msStorePurchaseItem(hash),
          UpdateExpression:
            "SET itemType = if_not_exists(itemType,:type), " +
            "niarimUserId = if_not_exists(niarimUserId,:owner), " +
            "verifiedAtMs = :now",
          ConditionExpression:
            "(attribute_not_exists(itemType) OR itemType = :type) AND " +
            "(attribute_not_exists(niarimUserId) OR niarimUserId = :owner)",
          ExpressionAttributeValues: {
            ":type": "MSSTORE_PURCHASE_ITEM",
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
            "SET msStorePremiumItemHash = :hash, " +
            "msStorePremiumProductId = :product, " +
            "msStorePremiumExpiresAtEpochMs = :expires, " +
            "msStorePremiumVerifiedUntilEpochMs = :until, " +
            "msStorePremiumCheckedAtMs = :now" +
            (gained > 0
              ? ", playShiftedUntilEpochMs = :expires, " +
                "msStoreShiftedUntilEpochMs = :expires"
              : "") +
            (coinPremiumExpiry !== null
              ? ", coinPremiumExpiresAtEpochMs = :coinExpiry" : ""),
          ConditionExpression:
            "itemType = :user AND " +
            "(attribute_not_exists(msStorePremiumCheckedAtMs) OR " +
            "msStorePremiumCheckedAtMs <= :now) AND " +
            (Number.isSafeInteger(playShiftedUntil)
              ? "playShiftedUntilEpochMs = :playShiftedUntil"
              : "attribute_not_exists(playShiftedUntilEpochMs)") +
            " AND " +
            (Number.isSafeInteger(msShiftedUntil)
              ? "msStoreShiftedUntilEpochMs = :msShiftedUntil"
              : "attribute_not_exists(msStoreShiftedUntilEpochMs)"),
          ExpressionAttributeValues: {
            ":user": "USER", ":hash": hash,
            ":product": inspected.productId ?? "",
            ":expires": expiry, ":until": validatedUntil, ":now": now,
            ...(Number.isSafeInteger(playShiftedUntil)
              ? { ":playShiftedUntil": playShiftedUntil } : {}),
            ...(Number.isSafeInteger(msShiftedUntil)
              ? { ":msShiftedUntil": msShiftedUntil } : {}),
            ...(coinPremiumExpiry !== null
              ? { ":coinExpiry": coinPremiumExpiry } : {}),
          },
        },
      },
      ...moves,
    ],
  }));
  return ok({
    verified: inspected.active, source: "microsoftStore",
    productId: inspected.productId,
    expiresAtEpochMs: inspected.active ? expiry : null,
    verifiedUntilEpochMs: inspected.active ? validatedUntil : null,
    serverTimeEpochMs: now,
    autoRenewing: null,
    recordCleared: clearsRecord,
  });
}

/**
 * The account's unified subscription premium: the later-ending of the
 * recorded Play and Microsoft Store terms, whichever store sold it.
 * This is what makes an Android purchase premium on Windows (which has
 * no Play to restore from) and a Windows purchase premium on Android.
 * Each record is refreshed by its own store's verify whenever that
 * platform's app runs. The grant is bounded by the record lease
 * (premiumLease.ts), not just the paid-through date: this platform
 * cannot ask the other store whether the term was refunded or revoked,
 * so a record nobody has re-verified within the lease no longer
 * premiums the account here. `verifiedUntilEpochMs` carries that lease
 * end.
 */
export async function getMyPremium(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const now = Date.now();
  const user = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.user(auth.niarimUserId),
    ConsistentRead: true,
  }));
  const item = user.Item;
  const candidate = (
    source: string,
    productId: unknown,
    expiresAt: unknown,
    verifiedUntil: unknown,
    checkedAt: unknown,
  ) => {
    const leaseUntil = premiumRecordLeaseUntil({
      expiresAtEpochMs: expiresAt,
      verifiedUntilEpochMs: verifiedUntil,
      checkedAtMs: checkedAt,
    });
    return typeof productId === "string" && productId &&
        Number.isSafeInteger(expiresAt) && (expiresAt as number) > now &&
        leaseUntil !== null && leaseUntil > now
      ? {
          source,
          productId,
          expiresAtEpochMs: expiresAt as number,
          verifiedUntilEpochMs: leaseUntil,
          autoRenewing: null,
        }
      : null;
  };
  const candidates = [
    candidate(
      "googlePlay", item?.playPremiumProductId,
      item?.playPremiumExpiresAtEpochMs,
      item?.playPremiumVerifiedUntilEpochMs,
      item?.playPremiumCheckedAtMs,
    ),
    candidate(
      "microsoftStore", item?.msStorePremiumProductId,
      item?.msStorePremiumExpiresAtEpochMs,
      item?.msStorePremiumVerifiedUntilEpochMs,
      item?.msStorePremiumCheckedAtMs,
    ),
  ].filter((value) => value !== null);
  candidates.sort((a, b) => b!.expiresAtEpochMs - a!.expiresAtEpochMs);
  return ok({
    premium: candidates[0] ?? null,
    serverTimeEpochMs: now,
  });
}
