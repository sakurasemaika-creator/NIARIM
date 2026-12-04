import { ConditionalCheckFailedException, TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import {
  BatchGetCommand, GetCommand, PutCommand, TransactWriteCommand,
  type BatchGetCommandInput, type BatchGetCommandOutput,
} from "@aws-sdk/lib-dynamodb";
import { periodRankingEntries, TOP_LIMIT } from "../lib/rankingReads";
import { missionClaimed } from "../lib/missionCatalog";
import { ddb, Keys, tableName } from "../lib/dynamo";
import { currentWindowId } from "../lib/ranking";
import {
  BOOKMARK_PERIODS, PERIOD_CLOCK_SKEW_MS, PERIOD_SCORE_TTL_DAYS,
  bookmarkWindowEndMs, bookmarkWindowStartMs, nextBookmarkWindowId,
  previousBookmarkWindowId, type BookmarkPeriod,
} from "../lib/periodBookmarkRanking";
import {
  betterPlacement, parseRankAchievedMask, parseRankAchievements,
  parseRankingPlacement, rankingMissionsReached, sidePlaces,
  type RankingPlacement,
} from "../lib/rankingMissions";
import { storeRankingNotice } from "../lib/rankingNotices";
import { TABLE_ITEM_TYPE } from "../lib/types";

/**
 * Settlement of the ranking missions (`bookmark_rank_*`), one step per minute
 * tick of the scheduled-release function (minuteJobs.ts).
 *
 * Each calendar window of the daily, weekly, monthly and yearly bookmark
 * rankings is settled once, after it has ended and a grace period has
 * passed: the job reads the window's public Top 50 with the ranking pages'
 * own helper (`periodRankingEntries`), places each work among the works of
 * its side (rankingMissions.ts) and records the tiers it reached in the
 * owner's mission record for that work (USER#owner / MISSION_WORK#workId).
 * The owner claims them from there, so when they claim does not matter.
 *
 * - The grace (`RANKING_SETTLEMENT_GRACE_MS`) is longer than the clock skew
 *   a bookmark may be counted in a window with (`PERIOD_CLOCK_SKEW_MS`), so a
 *   bookmark made in the last moment of the window is counted and none made
 *   after it is.
 * - Progress lives in one item (`Keys.rankingSettlement`), replaced with a
 *   revision check; a window is marked settled only after all its records
 *   were written. Every write only adds a tier or a better placement, so a
 *   window settled twice (overlapping ticks, a retry after a failure) records
 *   the same result once.
 * - Missed ticks catch up one window per tick, oldest first. A window whose
 *   period scores may already have expired (`PERIOD_SCORE_TTL_DAYS`) is
 *   skipped rather than settled on partial data.
 * - The first run starts from the windows that close after it: windows that
 *   ended before the job existed are not settled.
 * - An account being erased (or erased) gets no new record.
 * - Each placed work's author also gets one notice for the window (in the
 *   app, and a push when the window closed within a day; rankingNotices.ts),
 *   written after the record, so a retried window adds none twice.
 */
export const RANKING_SETTLEMENT_GRACE_MS = 10 * 60_000;
/** Margin before the first period score of a window could expire. */
export const RANKING_SETTLEMENT_SAFETY_MS = 6 * 3_600_000;
const DAY_MS = 86_400_000;
const MAX_RECORD_ATTEMPTS = 4;

if (RANKING_SETTLEMENT_GRACE_MS <= PERIOD_CLOCK_SKEW_MS) {
  throw new Error("The settlement grace must exceed the period clock skew");
}

export interface RankingSettlementState {
  itemType: typeof TABLE_ITEM_TYPE.BatchState;
  pk: string;
  sk: string;
  revision: number;
  /** The last settled (or skipped) window of each period. */
  settled: Partial<Record<BookmarkPeriod, string>>;
  lastWindow?: {
    period: BookmarkPeriod; windowId: string; settledAt: string;
    rankedWorks: number; placedWorks: number; recordedWorks: number;
    skippedAccounts: number; notifiedWorks?: number;
  };
  /** Windows that could not be settled before their scores could expire. */
  skipped?: Array<{ period: BookmarkPeriod; windowId: string; at: string }>;
}

export type RankingSettlementOutcome =
  | "idle" | "started" | "settled" | "expired" | "conflict";

/** The most recent window that ended at least the grace period ago. */
export function latestSettleableWindowId(period: BookmarkPeriod, now: Date): string {
  const open = currentWindowId(period, new Date(now.getTime() - RANKING_SETTLEMENT_GRACE_MS));
  return previousBookmarkWindowId(period, open);
}

/** After this instant a window's scores may be gone (DynamoDB TTL). */
export function settlementDeadlineMs(period: BookmarkPeriod, windowId: string): number {
  return bookmarkWindowStartMs(period, windowId) +
    PERIOD_SCORE_TTL_DAYS[period] * DAY_MS - RANKING_SETTLEMENT_SAFETY_MS;
}

function windowStartOrNull(period: BookmarkPeriod, windowId: unknown): number | null {
  if (typeof windowId !== "string") return null;
  try {
    return bookmarkWindowStartMs(period, windowId);
  } catch {
    return null;
  }
}

export async function runRankingSettlementStep(
  now = new Date(),
): Promise<RankingSettlementOutcome> {
  const loaded = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.rankingSettlement(), ConsistentRead: true,
  }));
  const saved = loaded.Item as RankingSettlementState | undefined;
  const state: RankingSettlementState = {
    ...Keys.rankingSettlement(),
    itemType: TABLE_ITEM_TYPE.BatchState,
    ...saved,
    revision: Number.isSafeInteger(saved?.revision) ? saved!.revision : 0,
    settled: { ...saved?.settled },
  };
  let started = false;
  for (const period of BOOKMARK_PERIODS) {
    const latest = latestSettleableWindowId(period, now);
    const settledStart = windowStartOrNull(period, state.settled[period]);
    if (settledStart === null) {
      state.settled[period] = latest;
      started = true;
      continue;
    }
    if (settledStart >= bookmarkWindowStartMs(period, latest)) continue;
    const next = nextBookmarkWindowId(period, state.settled[period]!);
    if (now.getTime() > settlementDeadlineMs(period, next)) {
      console.warn("Ranking settlement skipped an expired window", period, next);
      state.settled[period] = next;
      state.skipped = [...(state.skipped ?? []), { period, windowId: next, at: now.toISOString() }]
        .slice(-20);
      return await save(state) ? "expired" : "conflict";
    }
    const result = await settleRankingWindow(period, next);
    state.settled[period] = next;
    state.lastWindow = { period, windowId: next, settledAt: now.toISOString(), ...result };
    const stored = await save(state);
    if (stored) console.log("Ranking window settled", JSON.stringify(state.lastWindow));
    return stored ? "settled" : "conflict";
  }
  if (started) return await save(state) ? "started" : "conflict";
  return "idle";
}

/**
 * Records the placements of one closed window. Safe to run again for the
 * same window: a record changes only when a tier or a better place is new.
 */
export async function settleRankingWindow(period: BookmarkPeriod, windowId: string) {
  if (bookmarkWindowEndMs(period, windowId) > Date.now()) {
    throw new Error(`The ${period} window ${windowId} has not ended`);
  }
  const ranked = await periodRankingEntries(period, windowId, TOP_LIMIT);
  const placed = sidePlaces(ranked.map(({ work, score }) => ({
    workId: work.workId, authorId: work.authorId,
    isShort: work.isShort === true, score, title: work.title,
  }))).map((entry) => ({
    ...entry,
    placement: {
      period, windowId, place: entry.place, periodBookmarks: entry.score,
    } satisfies RankingPlacement,
    reached: rankingMissionsReached(entry.place, entry.score),
  })).filter((entry) => entry.reached.length > 0);

  const records = await readRecords(placed.map((entry) =>
    Keys.creatorWorkMissionState(entry.authorId, entry.workId)));
  let recordedWorks = 0;
  let skippedAccounts = 0;
  let notifiedWorks = 0;
  for (const entry of placed) {
    const key = Keys.creatorWorkMissionState(entry.authorId, entry.workId);
    const outcome = await recordPlacement(
      key, entry.authorId, entry.placement,
      entry.reached.map((m) => m.bit), records.get(key.sk + "|" + key.pk),
    );
    if (outcome === "recorded") recordedWorks++;
    if (outcome === "accountGone") {
      skippedAccounts++;
      continue;
    }
    const notice = await storeRankingNotice({
      owner: entry.authorId, workId: entry.workId,
      workTitle: typeof entry.title === "string" ? entry.title : undefined,
      period, windowId, place: entry.place,
      side: entry.isShort ? "portrait" : "landscape",
      periodBookmarks: entry.score,
    });
    if (notice === "stored") notifiedWorks++;
  }
  return {
    rankedWorks: ranked.length, placedWorks: placed.length,
    recordedWorks, skippedAccounts, notifiedWorks,
  };
}

async function readRecords(keys: Array<{ pk: string; sk: string }>) {
  const found = new Map<string, Record<string, unknown>>();
  const table = tableName();
  for (let i = 0; i < keys.length; i += 100) {
    let requests: BatchGetCommandInput["RequestItems"] = {
      [table]: { Keys: keys.slice(i, i + 100), ConsistentRead: true },
    };
    for (let retry = 0; retry < 5 && requests && Object.keys(requests).length; retry++) {
      const result: BatchGetCommandOutput = await ddb.send(new BatchGetCommand({ RequestItems: requests }));
      for (const item of result.Responses?.[table] ?? []) {
        found.set(`${item.sk}|${item.pk}`, item);
      }
      requests = result.UnprocessedKeys;
    }
    if (requests && Object.keys(requests).length) {
      throw new Error("Ranking settlement could not read the mission records");
    }
  }
  return found;
}

type RecordOutcome = "recorded" | "unchanged" | "accountGone";

async function recordPlacement(
  key: { pk: string; sk: string }, authorId: string, placement: RankingPlacement,
  bits: number[], prefetched: Record<string, unknown> | undefined,
): Promise<RecordOutcome> {
  let raw = prefetched;
  for (let attempt = 0; attempt < MAX_RECORD_ATTEMPTS; attempt++) {
    if (attempt > 0) {
      raw = (await ddb.send(new GetCommand({
        TableName: tableName(), Key: key, ConsistentRead: true,
      }))).Item;
    }
    if (raw && raw.itemType !== "CREATOR_WORK_MISSIONS_V1") {
      console.warn("Ranking settlement found an unexpected mission record", key.sk);
      return "unchanged";
    }
    const known = parseRankAchievedMask(raw?.rankAchievedMask);
    const achievements = parseRankAchievements(raw?.rankAchievements);
    let mask = known;
    for (const bit of bits) {
      if (missionClaimed(mask, bit)) continue;
      mask += 2 ** bit;
      achievements[String(bit)] = placement;
    }
    const oldBest = parseRankingPlacement(raw?.rankBest);
    const best = betterPlacement(oldBest, placement);
    if (mask === known && best === oldBest) return "unchanged";

    const revision = raw?.revision;
    const condition = !raw ? "attribute_not_exists(pk)"
      : typeof revision === "number" ? "itemType = :type AND revision = :rev"
      : "itemType = :type AND attribute_not_exists(revision)";
    try {
      await ddb.send(new TransactWriteCommand({
        TransactItems: [
          {
            Update: {
              TableName: tableName(), Key: key,
              UpdateExpression:
                "SET itemType = :type, claimedMask = if_not_exists(claimedMask, :zero), " +
                "totalMissionCoins = if_not_exists(totalMissionCoins, :zero), " +
                "rankAchievedMask = :mask, rankAchievements = :achievements, " +
                "rankBest = :best ADD revision :one",
              ConditionExpression: condition,
              ExpressionAttributeValues: {
                ":type": "CREATOR_WORK_MISSIONS_V1", ":zero": 0, ":one": 1,
                ":mask": mask, ":achievements": achievements, ":best": best,
                ...(raw && typeof revision === "number" ? { ":rev": revision } : {}),
              },
            },
          },
          {
            // No record for an account that is gone or being erased.
            ConditionCheck: {
              TableName: tableName(), Key: Keys.user(authorId),
              ConditionExpression: "itemType = :user AND attribute_not_exists(erasureReceipt)",
              ExpressionAttributeValues: { ":user": TABLE_ITEM_TYPE.User },
            },
          },
        ],
      }));
      return "recorded";
    } catch (error) {
      if (!(error instanceof TransactionCanceledException)) throw error;
      const reasons = error.CancellationReasons ?? [];
      if (reasons[1]?.Code === "ConditionalCheckFailed") return "accountGone";
      if (reasons[0]?.Code !== "ConditionalCheckFailed") throw error;
      // A claim or another settlement changed the record: read it again.
    }
  }
  throw new Error("Ranking settlement kept losing the mission record race");
}

async function save(state: RankingSettlementState): Promise<boolean> {
  const previous = state.revision;
  try {
    await ddb.send(new PutCommand({
      TableName: tableName(),
      Item: { ...state, revision: previous + 1 },
      ConditionExpression: "attribute_not_exists(pk) OR revision = :revision",
      ExpressionAttributeValues: { ":revision": previous },
    }));
    state.revision = previous + 1;
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}
