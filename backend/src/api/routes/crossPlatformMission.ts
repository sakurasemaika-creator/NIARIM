import { randomUUID } from "node:crypto";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  ConditionalCheckFailedException,
  TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import { GetCommand, TransactWriteCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { authenticate, type AuthPlatform } from "../../lib/auth";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import { conflict, forbidden, ok } from "../../lib/response";
import { recurringMissionPayoutEnabled } from "../../lib/recurringMissionCatalog";

/**
 * One-time スマホ版×Windows版 linkage mission: sign in with the same
 * account on both app families and claim opals once.
 *
 * The platform of each visit is derived server-side from the verified
 * Google ID token audience / the NIARIM session issued from it
 * (auth.ts platformOfAudience) — the client never reports its platform,
 * so the mission cannot be completed from one app by claiming to be
 * the other. Visits are recorded from the authenticated login-bonus
 * visit (entering the Works Plaza), like the recurring missions.
 * Payouts share the recurring-mission gate, and the claim is a single
 * conditional transaction (state + wallet + history), so repeat or
 * multi-device claims cannot pay twice.
 */
export const CROSS_PLATFORM_MISSION_ID = "cross_platform_link";
export const CROSS_PLATFORM_MISSION_COINS = 50;
const STATE_TYPE = "CROSS_PLATFORM_MISSION_V1";

interface CrossPlatformState {
  mobileVisited: boolean;
  windowsVisited: boolean;
  claimed: boolean;
}

function normalize(raw: Record<string, unknown> | undefined): CrossPlatformState {
  if (raw?.itemType !== STATE_TYPE) {
    return { mobileVisited: false, windowsVisited: false, claimed: false };
  }
  return {
    mobileVisited: raw.mobileVisited === true,
    windowsVisited: raw.windowsVisited === true,
    claimed: raw.claimed === true,
  };
}

async function loadState(userId: string): Promise<CrossPlatformState> {
  const row = await ddb.send(new GetCommand({
    TableName: tableName(),
    Key: Keys.crossPlatformMissionState(userId),
    ConsistentRead: true,
  }));
  if (row.Item?.itemType && row.Item.itemType !== STATE_TYPE) {
    forbidden("連携ミッションの記録を確認できません", "CROSS_PLATFORM_STATE_INVALID");
  }
  return normalize(row.Item);
}

/**
 * Record that this account entered from [platform]. Idempotent: the
 * conditional update writes only the first time per platform, and a
 * platform the server could not determine (a session issued before
 * platforms were recorded) records nothing.
 */
export async function recordCrossPlatformVisit(
  userId: string, platform: AuthPlatform | undefined,
): Promise<void> {
  if (!platform) return;
  const attr = platform === "windows" ? "windowsVisited" : "mobileVisited";
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.crossPlatformMissionState(userId),
      UpdateExpression: `SET itemType = :type, ${attr} = :true`,
      ConditionExpression:
        "(attribute_not_exists(itemType) OR itemType = :type) AND " +
        `attribute_not_exists(${attr})`,
      ExpressionAttributeValues: { ":type": STATE_TYPE, ":true": true },
    }));
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return;
    throw error;
  }
}

function view(state: CrossPlatformState) {
  const enabled = recurringMissionPayoutEnabled();
  const eligible = state.mobileVisited && state.windowsVisited;
  return {
    enabled,
    missionId: CROSS_PLATFORM_MISSION_ID,
    coins: CROSS_PLATFORM_MISSION_COINS,
    mobileVisited: state.mobileVisited,
    windowsVisited: state.windowsVisited,
    eligible,
    claimed: state.claimed,
    ready: enabled && eligible && !state.claimed,
  };
}

/** Read-only linkage state. A GET never pays and never records a visit. */
export async function getMyCrossPlatformMission(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  return ok(view(await loadState(auth.niarimUserId)));
}

/** Claim the one-time reward; the request supplies nothing at all. */
export async function claimMyCrossPlatformMission(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  if (!recurringMissionPayoutEnabled()) {
    forbidden("連携ミッションの報酬の受け取りは一時的に停止しています",
      "CROSS_PLATFORM_PAYOUT_DISABLED");
  }
  const state = await loadState(auth.niarimUserId);
  if (state.claimed) {
    return ok({ claimed: true, duplicate: true, awardedCoins: 0,
      missionId: CROSS_PLATFORM_MISSION_ID });
  }
  if (!state.mobileVisited || !state.windowsVisited) {
    conflict("スマホ版とWindows版の両方でのログインが必要です",
      "CROSS_PLATFORM_NOT_ELIGIBLE");
  }
  const now = Date.now();
  try {
    await ddb.send(new TransactWriteCommand({
      TransactItems: [
        {
          Update: {
            TableName: tableName(),
            Key: Keys.crossPlatformMissionState(auth.niarimUserId),
            UpdateExpression: "SET claimed = :true",
            ConditionExpression:
              "itemType = :type AND mobileVisited = :true AND " +
              "windowsVisited = :true AND attribute_not_exists(claimed)",
            ExpressionAttributeValues: { ":type": STATE_TYPE, ":true": true },
          },
        },
        {
          Update: {
            TableName: tableName(),
            Key: Keys.coinWallet(auth.niarimUserId),
            UpdateExpression:
              "SET itemType = :type ADD balanceCoins :coins, " +
              "missionEarnedCoins :coins",
            ConditionExpression:
              "(attribute_not_exists(itemType) OR itemType = :type) AND " +
              "(attribute_not_exists(balanceCoins) OR " +
              "balanceCoins BETWEEN :zero AND :max)",
            ExpressionAttributeValues: {
              ":type": "COIN_WALLET",
              ":coins": CROSS_PLATFORM_MISSION_COINS,
              ":zero": 0,
              ":max": Number.MAX_SAFE_INTEGER - CROSS_PLATFORM_MISSION_COINS,
            },
          },
        },
        {
          Put: {
            TableName: tableName(),
            Item: {
              ...Keys.coinHistory(auth.niarimUserId, now,
                `cross-platform-${randomUUID()}`),
              itemType: "COIN_HISTORY", source: "cross-platform-mission",
              missionId: CROSS_PLATFORM_MISSION_ID,
              deltaCoins: CROSS_PLATFORM_MISSION_COINS,
              occurredAtEpochMs: now,
            },
            ConditionExpression: "attribute_not_exists(pk)",
          },
        },
      ],
    }));
  } catch (error) {
    if (error instanceof TransactionCanceledException ||
        error instanceof ConditionalCheckFailedException) {
      const updated = await loadState(auth.niarimUserId);
      if (updated.claimed) {
        return ok({ claimed: true, duplicate: true, awardedCoins: 0,
          missionId: CROSS_PLATFORM_MISSION_ID });
      }
      conflict("連携ミッションの状態が更新されました", "CROSS_PLATFORM_STATE_CHANGED");
    }
    throw error;
  }
  return ok({
    claimed: true, duplicate: false,
    awardedCoins: CROSS_PLATFORM_MISSION_COINS,
    missionId: CROSS_PLATFORM_MISSION_ID,
  });
}
