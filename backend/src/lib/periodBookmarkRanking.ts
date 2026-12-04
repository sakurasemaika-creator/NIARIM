import type { TransactWriteCommandInput } from "@aws-sdk/lib-dynamodb";
import { currentWindowId } from "./ranking";
import { Keys, tableName } from "./dynamo";

/**
 * Calendar-period leaderboards count new bookmarks in the named JST window.
 * Reuses existing GSI2 (no new provisioned indexes). Each score changes in
 * the SAME Dynamo transaction as bookmark creation/deletion and all-time count.
 */
export const BOOKMARK_PERIODS = ["daily","weekly","monthly","yearly"] as const;
export type BookmarkPeriod = (typeof BOOKMARK_PERIODS)[number];
export const PERIOD_SCORE_VERSION = 1;

export function isBookmarkPeriod(s: string): s is BookmarkPeriod {
  return (BOOKMARK_PERIODS as readonly string[]).includes(s);
}
export function bookmarkPeriodPartition(period: BookmarkPeriod, now: Date): string {
  return bookmarkPeriodPartitionOf(period, currentWindowId(period, now));
}
export function bookmarkPeriodPartitionOf(period: BookmarkPeriod, windowId: string): string {
  return "BOOKMARK_PERIOD#" + period.toUpperCase() + "#" + windowId;
}
export function periodScoreKey(workId: string, period: BookmarkPeriod, now: Date) {
  return Keys.periodBookmarkScore(workId, period, currentWindowId(period, now));
}
export function periodScoreTtl(period: BookmarkPeriod, now: Date): number {
  const days = {daily: 3, weekly: 14, monthly: 62, yearly: 400}[period];
  return Math.floor(now.getTime()/1000) + days*86400;
}
/**
 * How far another server's clock may run ahead. The Lambda instances that add
 * and remove one bookmark can disagree by a few milliseconds; a bookmark that
 * looks recorded "in the future" was still counted, in its own window.
 */
export const PERIOD_CLOCK_SKEW_MS = 5 * 60_000;

/** Periods whose window the bookmark was counted in is still open at [now].
 * Remove the count from that window: `periodBookmarkWrites(…, -1, now, at)`. */
export function periodsStillInWindow(recordedAt: string|undefined, now: Date): BookmarkPeriod[] {
  if (typeof recordedAt !== "string") return [];
  const at=new Date(recordedAt);
  if (!Number.isFinite(at.getTime()) ||
      at.getTime() > now.getTime() + PERIOD_CLOCK_SKEW_MS) return [];
  // Recorded a moment "later" on a clock ahead of this one: its windows are
  // the current ones or the next ones, and none of them is over yet.
  if (at.getTime() > now.getTime()) return [...BOOKMARK_PERIODS];
  return BOOKMARK_PERIODS.filter(
    period => currentWindowId(period, at) === currentWindowId(period, now),
  );
}
type TxItems = NonNullable<TransactWriteCommandInput["TransactItems"]>;

/** Unmarked bookmarks from before rollout must NOT decrement a missing
 * counter on removal; they were never added to period leaderboards.
 * [countedAt] picks the window: for a removal, the time the bookmark was
 * counted (its window is the one that holds the count). */
export function periodBookmarkWrites(
  workId: string, periods: readonly BookmarkPeriod[],
  delta: 1|-1, now: Date, countedAt: Date = now,
): TxItems {
  const expiresFrom = countedAt.getTime() > now.getTime() ? countedAt : now;
  return periods.map(period => ({
    Update: {
      TableName: tableName(),
      Key: periodScoreKey(workId,period,countedAt),
      UpdateExpression:
        "SET #kind = :kind, #work = :work, #period = :period, " +
        "#window = :window, #partition = :partition, #expiry = :expiry " +
        "ADD #score :delta, #sort :delta",
      ...(delta < 0
        ? {ConditionExpression:"attribute_exists(pk) AND #score >= :one"}
        : {}),
      ExpressionAttributeNames: {
        "#kind":"itemType","#work":"workId","#period":"period",
        "#window":"windowId","#partition":"gsi2pk","#expiry":"ttl",
        "#score":"score","#sort":"gsi2sk",
      },
      ExpressionAttributeValues: {
        ":kind":"BOOKMARK_PERIOD_SCORE",":work":workId,
        ":period":period,":window":currentWindowId(period,countedAt),
        ":partition":bookmarkPeriodPartition(period,countedAt),
        ":expiry":periodScoreTtl(period,expiresFrom),
        ":delta":delta,...(delta<0?{":one":1}:{}),
      },
    },
  }));
}
