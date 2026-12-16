import type { TransactWriteCommandInput } from "@aws-sdk/lib-dynamodb";
import { currentWindowId } from "./ranking";
import { Keys, tableName } from "./dynamo";

/**
 * Calendar-period leaderboards count new bookmarks and new recommendations
 * (reposts) in the named JST window. Reuses existing GSI2 (no new
 * provisioned indexes). Each score changes in the SAME Dynamo transaction
 * as the bookmark/repost creation/deletion and its all-time count.
 */
export type PeriodMetric = "bookmarks" | "reposts";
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
  return periodPartitionOf("bookmarks", period, windowId);
}
export function periodPartitionOf(
  metric: PeriodMetric, period: BookmarkPeriod, windowId: string,
): string {
  return (metric === "reposts" ? "REPOST_PERIOD#" : "BOOKMARK_PERIOD#") +
    period.toUpperCase() + "#" + windowId;
}
export function periodScoreKey(
  workId: string, period: BookmarkPeriod, now: Date,
  metric: PeriodMetric = "bookmarks",
) {
  const windowId = currentWindowId(period, now);
  return metric === "reposts"
    ? Keys.periodRepostScore(workId, period, windowId)
    : Keys.periodBookmarkScore(workId, period, windowId);
}
/** Days a period score item lives after its last write (DynamoDB TTL). */
export const PERIOD_SCORE_TTL_DAYS: Readonly<Record<BookmarkPeriod, number>> =
  Object.freeze({daily: 3, weekly: 14, monthly: 62, yearly: 400});
export function periodScoreTtl(period: BookmarkPeriod, now: Date): number {
  return Math.floor(now.getTime()/1000) + PERIOD_SCORE_TTL_DAYS[period]*86400;
}

const DAY_MS = 86_400_000;
const JST_OFFSET_MS = 9 * 3_600_000;
const WINDOW_ID: Record<BookmarkPeriod, RegExp> = {
  daily: /^(\d{4})(\d{2})(\d{2})$/, weekly: /^(\d{4})W(\d{2})$/,
  monthly: /^(\d{4})(\d{2})$/, yearly: /^(\d{4})$/,
};
/** 00:00 JST of a calendar day, as an epoch instant. Months may overflow. */
const jstMidnight = (year: number, month0: number, day: number) =>
  Date.UTC(year, month0, day) - JST_OFFSET_MS;

/**
 * The instant (epoch ms) a JST calendar window starts: 00:00 JST of the day,
 * of the ISO week's Monday, of the 1st of the month, of January 1st.
 * Inverse of `currentWindowId`.
 */
export function bookmarkWindowStartMs(period: BookmarkPeriod, windowId: string): number {
  const match = WINDOW_ID[period].exec(windowId);
  if (!match) throw new Error(`Invalid ${period} window id: ${windowId}`);
  const year = Number(match[1]);
  const second = Number(match[2]);
  const start = period === "daily" ? jstMidnight(year, second - 1, Number(match[3]))
    : period === "monthly" ? jstMidnight(year, second - 1, 1)
    : period === "yearly" ? jstMidnight(year, 0, 1)
    : (() => {
      // ISO week 1 is the week with January 4th; weeks start on Monday.
      const jan4 = Date.UTC(year, 0, 4);
      const weekday = new Date(jan4).getUTCDay() || 7;
      return jan4 - (weekday - 1) * DAY_MS + (second - 1) * 7 * DAY_MS - JST_OFFSET_MS;
    })();
  if (currentWindowId(period, new Date(start)) !== windowId) {
    throw new Error(`Invalid ${period} window id: ${windowId}`);
  }
  return start;
}

/** The instant the window ends, which is when the next window starts. */
export function bookmarkWindowEndMs(period: BookmarkPeriod, windowId: string): number {
  const start = bookmarkWindowStartMs(period, windowId);
  const jst = new Date(start + JST_OFFSET_MS);
  switch (period) {
    case "daily": return start + DAY_MS;
    case "weekly": return start + 7 * DAY_MS;
    case "monthly": return jstMidnight(jst.getUTCFullYear(), jst.getUTCMonth() + 1, 1);
    case "yearly": return jstMidnight(jst.getUTCFullYear() + 1, 0, 1);
  }
}

export function nextBookmarkWindowId(period: BookmarkPeriod, windowId: string): string {
  return currentWindowId(period, new Date(bookmarkWindowEndMs(period, windowId)));
}

export function previousBookmarkWindowId(period: BookmarkPeriod, windowId: string): string {
  return currentWindowId(period, new Date(bookmarkWindowStartMs(period, windowId) - 1));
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

/** Unmarked bookmarks/reposts from before rollout must NOT decrement a
 * missing counter on removal; they were never added to period leaderboards.
 * [countedAt] picks the window: for a removal, the time the record was
 * counted (its window is the one that holds the count). */
export function periodBookmarkWrites(
  workId: string, periods: readonly BookmarkPeriod[],
  delta: 1|-1, now: Date, countedAt: Date = now,
  metric: PeriodMetric = "bookmarks",
): TxItems {
  const expiresFrom = countedAt.getTime() > now.getTime() ? countedAt : now;
  return periods.map(period => ({
    Update: {
      TableName: tableName(),
      Key: periodScoreKey(workId,period,countedAt,metric),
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
        ":kind":metric === "reposts" ? "REPOST_PERIOD_SCORE" : "BOOKMARK_PERIOD_SCORE",
        ":work":workId,
        ":period":period,":window":currentWindowId(period,countedAt),
        ":partition":periodPartitionOf(metric,period,currentWindowId(period,countedAt)),
        ":expiry":periodScoreTtl(period,expiresFrom),
        ":delta":delta,...(delta<0?{":one":1}:{}),
      },
    },
  }));
}

/** Period writes for the recommendation (repost) ranking. */
export function periodRepostWrites(
  workId: string, periods: readonly BookmarkPeriod[],
  delta: 1|-1, now: Date, countedAt: Date = now,
): TxItems {
  return periodBookmarkWrites(workId, periods, delta, now, countedAt, "reposts");
}
