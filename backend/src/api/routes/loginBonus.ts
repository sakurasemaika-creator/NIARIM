import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { randomUUID } from "node:crypto";
import {
  ConditionalCheckFailedException, TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import { BatchGetCommand, GetCommand, TransactWriteCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { authenticate } from "../../lib/auth";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import { parseJsonObject } from "../../lib/request";
import { recordMissionAchievement } from "../../lib/missionNotifications";
import { recordRecurringLoginVisit } from "./recurringMissions";
import { recordCrossPlatformVisit } from "./crossPlatformMission";
import { badRequest, conflict, forbidden, ok } from "../../lib/response";
import {
  DAILY_LOGIN_COINS, LOGIN_BONUS_CATALOG_VERSION, LOGIN_BONUS_MILESTONES,
  loginBonusRewardEnabled, milestoneCoins, jstLoginDay,
} from "../../lib/loginBonusCatalog";
import { loginAdDoubleChainStart } from "../../lib/loginAdDouble";
import { loginAdDoubleQuote } from "./rewardedAd";

const ITEM_TYPE = "LOGIN_BONUS_STATE_V1";
const MILESTONE_TYPE = "LOGIN_BONUS_MILESTONE_V1";

async function owner(event: APIGatewayProxyEventV2): Promise<string> {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  return auth.niarimUserId;
}
async function ownerAuth(event: APIGatewayProxyEventV2) {
  return authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
}
function validDays(value: unknown): number {
  return typeof value === "number" && Number.isSafeInteger(value) && value >= 0
    ? value : 0;
}
function snapshot(raw: Record<string, unknown> | undefined) {
  if (raw !== undefined && raw.itemType !== ITEM_TYPE) {
    forbidden("ログイン履歴を確認できません", "LOGIN_BONUS_STATE_INVALID");
  }
  return {
    totalDays: validDays(raw?.totalDays),
    lastVisitedDay: typeof raw?.lastVisitedDay === "string"
      ? raw.lastVisitedDay : null,
    lastClaimedDay: typeof raw?.lastClaimedDay === "string"
      ? raw.lastClaimedDay : null,
  };
}
async function getState(userId: string) {
  const result = await ddb.send(new GetCommand({
    TableName: tableName(),Key: Keys.loginBonusState(userId),
    ConsistentRead: true,
  }));
  return snapshot(result.Item);
}

/** Called from the authenticated app entry: records a day even if rewards
 * are currently disabled or the user chooses not to press Claim.
 * No streaks, no coin writes, no client-supplied clock.
 */
export async function visitMyLoginBonus(event: APIGatewayProxyEventV2) {
  const auth = await ownerAuth(event);
  const userId = auth.niarimUserId;
  // スマホ版×Windows版連携ミッション: record which app family this
  // visit came from (server-derived from the credential, never the
  // client). Best effort like the recurring visit below.
  try {
    await recordCrossPlatformVisit(userId, auth.platform);
  } catch (error) {
    console.warn("Cross-platform mission visit update failed", error);
  }
  const day = jstLoginDay();
  try {
    const result = await ddb.send(new UpdateCommand({
      TableName: tableName(),Key: Keys.loginBonusState(userId),
      UpdateExpression:
        "SET itemType = :type, lastVisitedDay = :day, updatedAt = :at " +
        "ADD totalDays :one",
      // "<>" rather than "<": a stored day after today is a damaged row
      // (the server clock never goes back), and recording today repairs
      // it instead of conflicting on every later visit. Same-day repeats
      // still fail the condition, so a day is never counted twice.
      ConditionExpression: "attribute_not_exists(pk) OR " +
        "(itemType = :type AND (attribute_not_exists(lastVisitedDay) OR lastVisitedDay <> :day))",
      ExpressionAttributeValues: {
        ":type": ITEM_TYPE,":day":day,":at":new Date().toISOString(),":one":1,
      },
      ReturnValues: "ALL_NEW",
    }));
    const state = snapshot(result.Attributes);
    let recurringAchieved: {id:string;period:string;requiredDays:number;coins:number}[] = [];
    try {
      recurringAchieved = await recordRecurringLoginVisit(userId);
    } catch (error) {
      // Login history is authoritative and already committed. A transient
      // recurring-progress failure can be retried on the next visit request.
      console.warn("Recurring mission visit update failed", error);
    }
    if (milestoneCoins(state.totalDays) !== undefined) {
      try {
        await recordMissionAchievement(userId, {
          kind: "loginMilestone",
          missionId: `login_total_${state.totalDays}`,
          required: state.totalDays,
          occurredAt: new Date().toISOString(),
        });
      } catch (error) {
        // A notification failure never loses an already recorded login day.
        console.warn("Login milestone notice could not be saved", error);
      }
    }
    return ok({
      ...state,day,visitedToday:true,newlyVisited:true,
      dailyClaimed:state.lastClaimedDay===day,
      dailyCoins:DAILY_LOGIN_COINS,
      rewardEnabled:loginBonusRewardEnabled(),
      newlyAchieved:[
        ...(milestoneCoins(state.totalDays) !== undefined
          ? [{id:"login_total_"+state.totalDays,kind:"login",
              requiredDays:state.totalDays}] : []),
        ...recurringAchieved,
      ],
    });
  } catch (error) {
    if (!(error instanceof ConditionalCheckFailedException)) throw error;
    const state = await getState(userId);
    if (state.lastVisitedDay !== day) {
      conflict("ログイン記録が更新されました", "LOGIN_BONUS_RETRY");
    }
    try {
      await recordRecurringLoginVisit(userId);
    } catch (error) {
      console.warn("Recurring mission duplicate visit update failed", error);
    }
    return ok({...state,day,visitedToday:true,newlyVisited:false,
      dailyClaimed:state.lastClaimedDay===day,
      dailyCoins:DAILY_LOGIN_COINS,
      rewardEnabled:loginBonusRewardEnabled()});
  }
}

export async function getMyLoginBonus(event: APIGatewayProxyEventV2) {
  const userId = await owner(event),day = jstLoginDay();
  const table = tableName();
  const [state,marks] = await Promise.all([
    getState(userId),
    ddb.send(new BatchGetCommand({
      RequestItems: {
        [table]: {
          Keys: LOGIN_BONUS_MILESTONES.map(m=>
            Keys.loginBonusMilestone(userId,m.days)),
          ConsistentRead:true,
        },
      },
    })),
  ]);
  if ((marks.UnprocessedKeys?.[table]?.Keys?.length??0)>0) {
    throw new Error("Unprocessed login bonus milestone reads");
  }
  const claimed = new Set<number>();
  for (const row of marks.Responses?.[table]??[]) {
    if (row.pk === `USER#${userId}` && row.itemType === MILESTONE_TYPE &&
        typeof row.days === "number" && Number.isSafeInteger(row.days)) {
      claimed.add(row.days);
    }
  }
  return ok({
    ...state, day,
    visitedToday:state.lastVisitedDay===day,
    dailyClaimed:state.lastClaimedDay===day,
    dailyCoins:DAILY_LOGIN_COINS,
    rewardEnabled:loginBonusRewardEnabled(),
    catalogVersion:LOGIN_BONUS_CATALOG_VERSION,
    resetTimeZone:"Asia/Tokyo",
    milestones:LOGIN_BONUS_MILESTONES.map(m=>({
      ...m,eligible:state.totalDays>=m.days,claimed:claimed.has(m.days),
    })),
  });
}
function walletTransaction(userId:string,amount:number) {
  return {Update:{
    TableName:tableName(),Key:Keys.coinWallet(userId),
    UpdateExpression:"SET itemType = :walletType " +
      "ADD balanceCoins :award, missionEarnedCoins :award",
    ConditionExpression:
      "(attribute_not_exists(itemType) OR itemType = :walletType) AND " +
      "(attribute_not_exists(balanceCoins) OR balanceCoins BETWEEN :zero AND :limit)",
    ExpressionAttributeValues:{
      ":walletType":"COIN_WALLET",":award":amount,":zero":0,
      ":limit":Number.MAX_SAFE_INTEGER-amount,
    },
  }};
}
function historyTransaction(userId:string,amount:number,missionId:string) {
  const now=Date.now();
  return {Put:{
    TableName:tableName(),
    Item:{
      ...Keys.coinHistory(userId,now,`login-${randomUUID()}`),
      itemType:"COIN_HISTORY",source:"login-bonus",deltaCoins:amount,
      missionId,occurredAtEpochMs:now,
    },
    ConditionExpression:"attribute_not_exists(pk)",
  }};
}
/** Manual, once-per-date or once-per-goal claim. Zero payout by default. */
export async function claimMyLoginBonus(event: APIGatewayProxyEventV2) {
  const userId=await owner(event);
  const body=parseJsonObject(event.body);
  const kind=body.kind;
  if (kind!=="daily" && kind!=="milestone") {
    badRequest("受取種別が不正です", "LOGIN_BONUS_INVALID_KIND");
  }
  if (!loginBonusRewardEnabled()) {
    forbidden("ログインボーナスの受け取りは一時的に停止しています", "LOGIN_BONUS_PAYOUTS_DISABLED");
  }
  const today=jstLoginDay();
  const table=tableName();
  let amount:number,missionId:string;
  const stateKey=Keys.loginBonusState(userId);
  const items:any[]=[];
  let adDouble:Record<string,unknown>|null=null;
  let chainStart:unknown=null;
  if (kind==="daily") {
    if (body.days!==undefined)badRequest("日数を指定できません");
    amount=DAILY_LOGIN_COINS;
    missionId=`login_daily_${today.replaceAll("-","")}`;
    items.push({Update:{
      TableName:table,Key:stateKey,
      UpdateExpression:"SET lastClaimedDay = :day",
      ConditionExpression:
        "itemType = :type AND lastVisitedDay = :day AND " +
        "(attribute_not_exists(lastClaimedDay) OR lastClaimedDay <> :day)",
      ExpressionAttributeValues:{":type":ITEM_TYPE,":day":today},
    }});
    // The day's double-reward ad chain starts with this claim, in the same
    // transaction, so a ticket exists only for a claim that was paid.
    const quote=await loginAdDoubleQuote(userId,0,
      event.requestContext?.http?.sourceIp,Date.now());
    if (quote!==null) {
      const chain=loginAdDoubleChainStart(userId,today);
      chainStart=chain.transactItem;
      adDouble={ticket:chain.ticketId,...quote,
        expiresAtEpochMs:chain.expiresAtMs};
    }
  } else {
    const days=body.days;
    if (typeof days!=="number"||!Number.isSafeInteger(days)) {
      badRequest("達成日数が不正です","LOGIN_BONUS_INVALID_GOAL");
    }
    const offer=milestoneCoins(days);
    if (offer===undefined)badRequest("未定義の節目です","LOGIN_BONUS_INVALID_GOAL");
    amount=offer;
    missionId=`login_total_${days}`;
    items.push({ConditionCheck:{
      TableName:table,Key:stateKey,
      ConditionExpression:"itemType = :type AND totalDays >= :days",
      ExpressionAttributeValues:{":type":ITEM_TYPE,":days":days},
    }});
    items.push({Put:{
      TableName:table,
      Item:{
        ...Keys.loginBonusMilestone(userId,days),
        itemType:MILESTONE_TYPE,days,claimedAt:new Date().toISOString(),
      },
      ConditionExpression:"attribute_not_exists(pk)",
    }});
  }
  items.push(walletTransaction(userId,amount),
    historyTransaction(userId,amount,missionId));
  if (chainStart!==null)items.push(chainStart);
  try {
    await ddb.send(new TransactWriteCommand({TransactItems:items}));
  } catch (error) {
    if (error instanceof TransactionCanceledException ||
        error instanceof ConditionalCheckFailedException) {
      conflict("受取済み、または達成状況が更新されました",
        "LOGIN_BONUS_ALREADY_CLAIMED_OR_NOT_ELIGIBLE");
    }
    throw error;
  }
  return ok({claimed:true,awardedCoins:amount,missionId,
    kind,day:today,...(kind==="milestone"?{days:body.days}:{adDouble})});
}
