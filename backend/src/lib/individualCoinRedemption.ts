import { GetCommand, QueryCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import {
  ConditionalCheckFailedException,TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import { ddb,Keys,tableName } from "./dynamo";
import { getUser } from "./auth";
import { badRequest,conflict,forbidden,ok } from "./response";
import { catalogSelectionQuote } from "./coinRedemptionCatalog";
import { COIN_BENEFIT_PRICE_VERSION } from "./coinBenefitProposal";
import {
  coveredBy, coveringOf, movedPast, parseUtcOffsetMinutes, plannedSpan,
  type EntitlementSpan, type ScheduledEntitlement,
} from "./entitlementSchedule";

/**
 * Atomic redemption pipeline for selected individual benefits.
 *
 * OFF by default, including when fullPremium monthly is approved.
 * Feature-consumer audit MUST verify that every paid feature refuses access
 * without this account's active server-issued entitlement before operators
 * explicitly enable the independent release switches.
 */
export function individualCoinRedemptionEnabled(): boolean {
  // A development switch is not financial approval. Both independent
  // checks must be explicitly passed before any wallet debit can occur.
  return process.env.COIN_INDIVIDUAL_REDEMPTION_ENABLED === "true" &&
    process.env.COIN_INDIVIDUAL_REDEMPTION_REVIEW_APPROVED === "true" &&
    process.env.COIN_INDIVIDUAL_RIGHTS_CONSUMERS_APPROVED === "true" &&
    process.env.COIN_PRICE_VERSION === COIN_BENEFIT_PRICE_VERSION;
}

const requestIdPattern =
  /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;

export interface IndividualCoinRedemptionBody {
  targets?: unknown;
  duration?: unknown;
  quantity?: unknown;
  priceVersion?: unknown;
  requestId?: unknown;
  /** The buyer's UTC offset in minutes (months are counted on their clock). */
  utcOffsetMinutes?: unknown;
}

export async function redeemIndividualCoins(
  niarimUserId: string,body: IndividualCoinRedemptionBody,
) {
  if (!Array.isArray(body.targets) || body.targets.length < 1 ||
      body.targets.length > 11 ||
      body.targets.some(target=>typeof target !== "string")) {
    badRequest("特典の選択が不正です","REDEMPTION_INVALID_SELECTION");
  }
  if (typeof body.duration !== "string" ||
      typeof body.quantity !== "number" ||
      !Number.isSafeInteger(body.quantity)) {
    badRequest("交換期間が不正です","REDEMPTION_INVALID_DURATION");
  }
  if (typeof body.requestId !== "string" ||
      !requestIdPattern.test(body.requestId)) {
    badRequest("リクエストIDが不正です","REDEMPTION_REQUEST_ID_INVALID");
  }
  const requestId = body.requestId as string;
  const quote = catalogSelectionQuote({
    targets: (body.targets as string[]).join(","),
    duration: body.duration as string,
    quantity: String(body.quantity),
  });
  // A full bundle is handled exclusively by the verified Premium route.
  if (quote.targets.includes("fullPremium")) {
    badRequest("この内容とは交換できません","REDEMPTION_NOT_AVAILABLE");
  }
  const receiptKey=Keys.coinTransaction(niarimUserId,`redeem-${requestId}`);
  const existing=await ddb.send(new GetCommand({
    TableName:tableName(),Key:receiptKey,ConsistentRead:true,
  }));
  const signature=quote.targets.join(",");
  const matches=(item:Record<string,unknown>|undefined):boolean=>
    item?.itemType === "COIN_REDEMPTION" &&
    item.target === "individualBenefits" &&
    item.requestId === requestId &&
    item.selectionKey === signature &&
    item.duration === quote.duration &&
    item.quantity === quote.quantity &&
    typeof body.priceVersion === "string" &&
    item.priceVersion === body.priceVersion &&
    Number.isSafeInteger(item.costCoins) &&
    typeof item.expiresAtByTarget === "object" &&
    item.expiresAtByTarget !== null;

  // A committed receipt answers even while the exchange is switched
  // off: answering DISABLED would make the app drop its saved
  // request, and the next tap after re-enabling would debit again.
  if (existing.Item) {
    if (!matches(existing.Item)) {
      conflict("交換履歴が一致しません","REDEMPTION_REQUEST_REUSED");
    }
    return ok({
      redeemed:true,duplicate:true,targets:quote.targets,
      costCoins:existing.Item.costCoins,
      expiresAtByTarget:existing.Item.expiresAtByTarget,
      activeSinceByTarget:existing.Item.activeSinceByTarget ?? {},
      movedByTarget:existing.Item.movedByTarget ?? {},
    });
  }
  if (!individualCoinRedemptionEnabled()) {
    forbidden("特典の交換は一時的に停止しています","REDEMPTION_DISABLED");
  }
  if (body.priceVersion !== COIN_BENEFIT_PRICE_VERSION) {
    conflict("交換価格が変更されました","REDEMPTION_PRICE_CHANGED");
  }
  const now=Date.now();
  const user=await getUser(niarimUserId);
  const playActive=typeof user?.playPremiumExpiresAtEpochMs === "number" &&
    Number.isSafeInteger(user.playPremiumExpiresAtEpochMs) &&
    user.playPremiumExpiresAtEpochMs > now;
  // The Microsoft Store term is the same account premium as Play's.
  const msStoreActive=typeof user?.msStorePremiumExpiresAtEpochMs === "number" &&
    Number.isSafeInteger(user.msStorePremiumExpiresAtEpochMs) &&
    user.msStorePremiumExpiresAtEpochMs > now;
  if (!user || user.itemType !== "USER" ||
      user.membershipTier !== "free" || playActive || msStoreActive) {
    forbidden("プレミアムに加入している間は、特典と交換できません",
      "REDEMPTION_SUBSCRIPTION_CONFLICT");
  }

  // Every entitlement row of this account (at most a dozen), read once: the
  // bought ones, the ones covering them and the ones they cover.
  const page=await ddb.send(new QueryCommand({
    TableName:tableName(),
    KeyConditionExpression:"pk = :owner AND begins_with(sk, :prefix)",
    ExpressionAttributeValues:{
      ":owner":`USER#${niarimUserId}`,":prefix":"ENTITLEMENT#",
    },
    ConsistentRead:true,
  }));
  const rows=new Map<string,Record<string,unknown>>();
  for (const item of page.Items ?? []) {
    if (typeof item.sk==="string") {
      rows.set(item.sk.slice("ENTITLEMENT#".length),item);
    }
  }
  const spanOf=(target:string):EntitlementSpan|undefined=>{
    const row=rows.get(target);
    if (!row) return undefined;
    if (row.itemType!=="REWARD_ENTITLEMENT") {
      forbidden("特典データに不整合があります","ENTITLEMENT_TYPE_CONFLICT");
    }
    if (row.status==="paused") {
      conflict("停止中の特典を確認してください",
        "REDEMPTION_PAUSED_ENTITLEMENT");
    }
    if (row.status!==undefined && row.status!=="active") {
      // A status this server never writes cannot be extended: say so
      // before any debit, instead of failing the transaction forever
      // with a state-changed answer the app must keep retrying.
      forbidden("特典期限の再検証が必要です","ENTITLEMENT_INVALID");
    }
    const expiry=row.expiresAtEpochMs;
    if (typeof expiry!=="number"||!Number.isSafeInteger(expiry)||expiry<0) {
      forbidden("特典期限の再検証が必要です","ENTITLEMENT_INVALID");
    }
    const since=row.activeSinceEpochMs;
    const anchor=row.monthAnchorDay;
    return {
      expiresAtEpochMs:expiry as number,
      ...(Number.isSafeInteger(since)?{activeSinceEpochMs:since as number}:{}),
      ...(Number.isSafeInteger(anchor)?{monthAnchorDay:anchor as number}:{}),
    };
  };
  const offsetMinutes=parseUtcOffsetMinutes(body.utcOffsetMinutes);
  if (offsetMinutes===null) {
    badRequest("時間帯が不正です","REDEMPTION_INVALID_OFFSET");
  }

  const expiresAtByTarget:Record<string,number>={};
  const activeSinceByTarget:Record<string,number>={};
  const movedByTarget:Record<string,number>={};
  const entitlementWrites:object[]=[];
  // What covers a bought benefit must be as read when the debit commits.
  const coverChecks:object[]=[];
  const guardedKeys=new Set<string>();
  const guard=(target:string)=>{
    if (guardedKeys.has(target)) return;
    guardedKeys.add(target);
    const row=rows.get(target);
    coverChecks.push({ConditionCheck:{
      TableName:tableName(),
      Key:Keys.rewardEntitlement(niarimUserId,target),
      ConditionExpression:row===undefined
        ?"attribute_not_exists(itemType)"
        :"expiresAtEpochMs = :expiry",
      ...(row===undefined?{}:{ExpressionAttributeValues:{
        ":expiry":row.expiresAtEpochMs,
      }}),
    }});
  };
  const update=(target:string,next:EntitlementSpan,previous:EntitlementSpan|undefined,
    bought:boolean)=>{
    guardedKeys.add(target);
    // DynamoDB refuses a name the expression does not use.
    const names:Record<string,string>={"#status":"status",
      ...(bought?{"#source":"source"}:{})};
    const values:Record<string,unknown>={
      ":type":"REWARD_ENTITLEMENT",":entitlement":target,":active":"active",
      ":expiry":next.expiresAtEpochMs,
      ...(previous===undefined?{}:{":oldExpiry":previous.expiresAtEpochMs}),
    };
    let set="SET itemType = :type, entitlement = :entitlement, " +
      "#status = :active, expiresAtEpochMs = :expiry";
    if (bought) {
      set+=", #source = :source, lastRedemptionId = :requestId";
      values[":source"]="coin-redemption";
      values[":requestId"]=requestId;
    }
    if (next.activeSinceEpochMs!==undefined) {
      set+=", activeSinceEpochMs = :since";
      values[":since"]=next.activeSinceEpochMs;
    }
    if (next.monthAnchorDay!==undefined) {
      set+=", monthAnchorDay = :anchor";
      values[":anchor"]=next.monthAnchorDay;
    }
    entitlementWrites.push({Update:{
      TableName:tableName(),
      Key:Keys.rewardEntitlement(niarimUserId,target),
      UpdateExpression:set,
      ConditionExpression:
        "(attribute_not_exists(itemType) OR itemType = :type) AND " +
        "(attribute_not_exists(#status) OR #status = :active) AND " +
        (previous===undefined
          ? "attribute_not_exists(expiresAtEpochMs)"
          : "expiresAtEpochMs = :oldExpiry"),
      ExpressionAttributeNames:names,
      ExpressionAttributeValues:values,
    }});
  };
  for (const target of quote.targets) {
    const current=spanOf(target);
    // What covers this benefit and is still running: the bought time starts
    // when it ends (the owner's decision, 2026-12-01).
    const coveringEnds:number[]=[];
    for (const covering of coveringOf(target as ScheduledEntitlement)) {
      const span=spanOf(covering);
      if (span!==undefined &&
          (rows.get(covering)?.status==="active" ||
           rows.get(covering)?.status===undefined)) {
        coveringEnds.push(span.expiresAtEpochMs);
      }
      guard(covering);
    }
    const planned=plannedSpan({
      now,current,coveringEnds,duration:quote.duration,
      quantity:quote.quantity,offsetMinutes:offsetMinutes as number,
    });
    expiresAtByTarget[target]=planned.expiresAtEpochMs;
    if (planned.activeSinceEpochMs!==undefined) {
      activeSinceByTarget[target]=planned.activeSinceEpochMs;
    }
    update(target,planned,current,true);
    // What this benefit covers keeps the time it had left after this one.
    for (const covered of coveredBy(target as ScheduledEntitlement)) {
      const span=spanOf(covered);
      const moved=span===undefined||
          (rows.get(covered)?.status!=="active" &&
           rows.get(covered)?.status!==undefined)
        ? null
        : movedPast(span,planned.start,
            planned.expiresAtEpochMs-planned.start);
      if (moved===null) {
        // Not moved as read: it must still be as read when the debit
        // commits. A placement bought after this read (its own exchange
        // committing first) would otherwise run under All Ads and be
        // consumed without ever being moved past it.
        guard(covered);
        continue;
      }
      movedByTarget[covered]=moved.expiresAtEpochMs;
      update(covered,moved,span,false);
    }
  }

  try {
    await ddb.send(new TransactWriteCommand({
      TransactItems:[
        {Put:{
          TableName:tableName(),
          Item:{...receiptKey,itemType:"COIN_REDEMPTION",
            requestId,target:"individualBenefits",selectionKey:signature,
            duration:quote.duration,quantity:quote.quantity,
            priceVersion:quote.priceVersion,costCoins:quote.catalogPriceCoins,
            redeemedAtMs:now,expiresAtByTarget,activeSinceByTarget,
            movedByTarget},
          ConditionExpression:"attribute_not_exists(pk)",
        }},
        {Update:{
          TableName:tableName(),Key:Keys.coinWallet(niarimUserId),
          UpdateExpression:"SET updatedAtEpochMs = :now ADD " +
            "balanceCoins :minus, redeemedCoins :price",
          ConditionExpression:"itemType = :wallet AND balanceCoins >= :price",
          ExpressionAttributeValues:{
            ":now":now,":minus":-quote.catalogPriceCoins,
            ":price":quote.catalogPriceCoins,":wallet":"COIN_WALLET",
          },
        }},
        ...entitlementWrites,
        // A store verification or membership change can commit between the
        // preflight getUser read and this transaction. Verify the user state
        // atomically with the debit, rather than trusting the stale read.
        {ConditionCheck:{
          TableName:tableName(),
          Key:Keys.user(niarimUserId),
          ConditionExpression:
            "itemType = :user AND membershipTier = :free AND " +
            "(attribute_not_exists(playPremiumExpiresAtEpochMs) OR " +
            "playPremiumExpiresAtEpochMs <= :now) AND " +
            "(attribute_not_exists(msStorePremiumExpiresAtEpochMs) OR " +
            "msStorePremiumExpiresAtEpochMs <= :now)",
          ExpressionAttributeValues:{
            ":user":"USER",":free":"free",":now":now,
          },
        }},
        // Check covering rights in the same transaction as the debit.
        ...coverChecks,
        {Put:{
          TableName:tableName(),
          Item:{
            ...Keys.coinHistory(niarimUserId,now,`redeem-${requestId}`),
            itemType:"COIN_HISTORY",source:"coin-redemption",
            deltaCoins:-quote.catalogPriceCoins,occurredAtEpochMs:now,
            target:"individualBenefits",selectionKey:signature,requestId,
          },
          ConditionExpression:"attribute_not_exists(pk)",
        }},
      ],
    }));
  } catch(error) {
    if (error instanceof TransactionCanceledException ||
        error instanceof ConditionalCheckFailedException) {
      const after=await ddb.send(new GetCommand({
        TableName:tableName(),Key:receiptKey,ConsistentRead:true,
      }));
      if (matches(after.Item)) {
        return ok({redeemed:true,duplicate:true,targets:quote.targets,
          costCoins:after.Item?.costCoins,
          expiresAtByTarget:after.Item?.expiresAtByTarget,
          activeSinceByTarget:after.Item?.activeSinceByTarget ?? {},
          movedByTarget:after.Item?.movedByTarget ?? {}});
      }
      conflict("残高または特典状態が更新されました",
        "REDEMPTION_STATE_CHANGED");
    }
    throw error;
  }
  return ok({
    redeemed:true,duplicate:false,targets:quote.targets,
    costCoins:quote.catalogPriceCoins,expiresAtByTarget,
    activeSinceByTarget,movedByTarget,
  });
}
