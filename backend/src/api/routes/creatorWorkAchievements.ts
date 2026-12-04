import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { BatchGetCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import { authenticate } from "../../lib/auth";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import { badRequest, ok } from "../../lib/response";
import { PER_WORK_MISSIONS, REPOST_MISSIONS, missionClaimed } from "../../lib/missionCatalog";
import {
  RANKING_MISSIONS, parseRankAchievedMask, parseRankAchievements,
  parseRankingPlacement, rankingRewardsEnabled,
} from "../../lib/rankingMissions";
import { isRankingVisible } from "../../lib/rankingReads";
import { countsForCreatorMissions, isOwnPostedWork } from "../../lib/missionWorks";
import type { WorkItem } from "../../lib/types";

/**
 * Read-only, paginated list of *achieved* per-work bookmark and repost
 * milestones, and of the ranking tiers the settlement of the closed period
 * rankings recorded for a work (rankingSettlement.ts).
 * Claimed bits remain in USER#<id>/MISSION_WORK#<workId> forever, and
 * POST /me/missions/claim does the atomic claim + balance update.
 *
 * Never award coins here. GSI3 is eventually consistent: each candidate is
 * rechecked against the strongly consistent work item by the claim handler.
 * A single call reads <=25 public works and <=50 claim bitmask records.
 */
const PAGE_SIZE = 25;
const engagementMissions = PER_WORK_MISSIONS.filter(m =>
  m.kind === "workBookmarks" || m.kind === "workReposts",
);
const MAX_CURSOR_CHARS = 1024;
function decodeCursor(value: string | undefined, userId: string) {
  if (value === undefined) return undefined;
  if (value.length < 1 || value.length > MAX_CURSOR_CHARS ||
      !/^[a-zA-Z0-9_-]+$/.test(value)) {
    badRequest("カーソルが不正です", "WORK_MISSION_CURSOR_INVALID");
  }
  let parsed: unknown;
  try {
    parsed = JSON.parse(Buffer.from(value, "base64url").toString("utf8"));
  } catch {
    badRequest("カーソルが不正です", "WORK_MISSION_CURSOR_INVALID");
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
    badRequest("カーソルが不正です", "WORK_MISSION_CURSOR_INVALID");
  }
  const row = parsed as Record<string, unknown>;
  if (typeof row.pk !== "string" ||
      !/^WORK#[A-Za-z0-9_-]{11}$/.test(row.pk) ||
      row.sk !== "META" || row.gsi3pk !== `AUTHOR#${userId}` ||
      typeof row.gsi3sk !== "string" ||
      row.gsi3sk.length < 10 || row.gsi3sk.length > 60) {
    badRequest("カーソルが不正です", "WORK_MISSION_CURSOR_INVALID");
  }
  return {pk: row.pk, sk: row.sk, gsi3pk: row.gsi3pk, gsi3sk: row.gsi3sk};
}
export async function getMyWorkMissionAchievements(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const table = tableName();
  const cursor = decodeCursor(event.queryStringParameters?.cursor, auth.niarimUserId);
  const page = await ddb.send(new QueryCommand({
    TableName: table, IndexName: "GSI3",
    KeyConditionExpression: "gsi3pk = :author",
    ExpressionAttributeValues: {":author": `AUTHOR#${auth.niarimUserId}`},
    ScanIndexForward: false, Limit: PAGE_SIZE, ExclusiveStartKey: cursor,
  }));
  const qualifying = (page.Items ?? []).filter((raw) => {
    const work = raw as WorkItem;
    return isOwnPostedWork(work, auth.niarimUserId) &&
      typeof work.workId === "string" &&
      /^[A-Za-z0-9_-]{11}$/.test(work.workId) &&
      Number.isSafeInteger(work.bookmarkCount) &&
      work.bookmarkCount >= 0;
  }) as WorkItem[];
  // Only one BatchGet on the primary table (GSI reads aren't strongly
  // consistent). Missing state is treated as unclaimed, not as proof.
  // A work hidden by moderation earns no bookmark or repost milestone while
  // it is hidden; its settled ranking places stay listed as not claimable.
  const earning = (w: WorkItem) => countsForCreatorMissions(w, auth.niarimUserId);
  const stateKeys = qualifying.flatMap(w => [
    Keys.creatorWorkMissionState(auth.niarimUserId, w.workId),
    ...(earning(w) && (w.repostCount ?? 0) >= REPOST_MISSIONS[0].required
      ? [Keys.creatorWorkMissionState(auth.niarimUserId, w.workId, true)] : []),
  ]);
  const stateResult = stateKeys.length
    ? await ddb.send(new BatchGetCommand({
      RequestItems: {[table]: {Keys: stateKeys, ConsistentRead: true}},
    })) : undefined;
  if ((stateResult?.UnprocessedKeys?.[table]?.Keys?.length ?? 0) > 0) {
    // Never show an incorrect claimed flag when a DynamoDB read was throttled.
    throw new Error("Unprocessed mission claim records");
  }
  const states = new Map<string, Record<string, unknown>>();
  for (const raw of stateResult?.Responses?.[table] ?? []) {
    if (raw.itemType === "CREATOR_WORK_MISSIONS_V1" &&
        typeof raw.pk === "string" && raw.pk === `USER#${auth.niarimUserId}` &&
        typeof raw.sk === "string" && /^MISSION_WORK#(?:REPOST#)?[A-Za-z0-9_-]{11}$/.test(raw.sk)) {
      states.set(raw.sk, raw);
    }
  }
  const quotedCoins = (state: Record<string, unknown> | undefined, bit: number, base: number) => {
    const quotes = state?.pendingCoins && typeof state.pendingCoins === "object" &&
      !Array.isArray(state.pendingCoins)
        ? state.pendingCoins as Record<string, unknown> : {};
    const quoted = quotes[String(bit)];
    return Number.isSafeInteger(quoted) && (quoted as number) > 0 ? quoted as number : base;
  };
  // Settled placements live in the same record as the bookmark milestones,
  // so they come from the BatchGet above at no extra read.
  const rankingItemsOf = (work: WorkItem) => {
    const state = states.get(Keys.creatorWorkMissionState(auth.niarimUserId, work.workId).sk);
    if (state?.itemType !== "CREATOR_WORK_MISSIONS_V1") return [];
    const achieved = parseRankAchievedMask(state.rankAchievedMask);
    if (achieved === 0) return [];
    const achievements = parseRankAchievements(state.rankAchievements);
    const mask = Number.isSafeInteger(state.claimedMask) && (state.claimedMask as number) >= 0
      ? state.claimedMask as number : 0;
    // GSI3 may lag; the claim rechecks the work item itself.
    const visible = isRankingVisible(work);
    const rewardEnabled = rankingRewardsEnabled();
    return RANKING_MISSIONS
      .filter(m => missionClaimed(achieved, m.bit))
      .map(m => {
        const key = String(m.bit);
        const claimed = missionClaimed(mask, m.bit);
        return {
          missionId: m.id,
          workId: work.workId,
          workTitle: work.title,
          workPostedAt: work.postedAt,
          kind: m.kind,
          required: m.required,
          bookmarkCount: work.bookmarkCount,
          repostCount: work.repostCount ?? 0,
          coins: quotedCoins(state, m.bit, m.coins),
          claimed,
          claimedAt: (state.claimedAt as Record<string, unknown> | undefined)?.[key] ?? null,
          readyForClaim: !claimed && visible,
          rankingAchievement: achievements[key] ?? null,
          rankingBest: parseRankingPlacement(state.rankBest) ?? null,
          rankingWorkVisible: visible,
          // Ranking rewards have their own release switch.
          rewardEnabled,
        };
      });
  };
  const engagementItemsOf = (work: WorkItem) => !earning(work) ? [] : engagementMissions
    .filter(m => (m.kind === "workReposts" ? work.repostCount ?? 0 : work.bookmarkCount) >= m.required)
    .map(m => {
      const state = states.get(Keys.creatorWorkMissionState(
        auth.niarimUserId, work.workId, m.kind === "workReposts",
      ).sk);
      const mask = Number.isSafeInteger(state?.claimedMask) &&
        (state?.claimedMask as number) >= 0 ? state!.claimedMask as number : 0;
      const coinQuotes = state?.pendingCoins && typeof state.pendingCoins === "object" &&
        !Array.isArray(state.pendingCoins)
          ? state.pendingCoins as Record<string, unknown> : {};
      const key = String(m.bit);
      const claimed = missionClaimed(mask, m.bit);
      const quoted = coinQuotes[key];
      return {
        missionId: m.id,
        workId: work.workId,
        workTitle: work.title,
        workPostedAt: work.postedAt,
        kind: m.kind,
        required: m.required,
        bookmarkCount: work.bookmarkCount,
        repostCount: work.repostCount ?? 0,
        coins: Number.isSafeInteger(quoted) && (quoted as number) > 0
          ? quoted : m.coins,
        claimed,
        claimedAt: (state?.claimedAt as Record<string, unknown> | undefined)?.[key] ?? null,
        readyForClaim: !claimed,
      };
    });
  const items: Array<Record<string, unknown>> = qualifying.flatMap(work => [
    ...engagementItemsOf(work), ...rankingItemsOf(work),
  ]);
  const nextCursor = page.LastEvaluatedKey
    ? Buffer.from(JSON.stringify(page.LastEvaluatedKey)).toString("base64url")
    : null;
  return ok({
    items,
    nextCursor,
    rewardEnabled: process.env.CREATOR_MISSION_CLAIMS_ENABLED === "true" &&
      process.env.CREATOR_MISSION_CLAIMS_REVIEW_APPROVED === "true",
    includedKinds: ["workBookmarks", "workReposts", "niarimBookmarkRanking"],
  });
}
