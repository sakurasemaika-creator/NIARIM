import { Keys } from "./dynamo";
import type { WorkItem } from "./types";
import { TABLE_ITEM_TYPE } from "./types";
import { isOffPlazaForYoutube, YOUTUBE_GONE_CONFIRM_MS } from "./youtubeStatus";

/**
 * When the hourly statistics sweep (batch/statsSweep.ts) must look at a work
 * again, kept as one small marker per work (`STATS_DUE` / `{time}#{workId}`,
 * no GSI attributes) so the sweep reads only the works that are due instead
 * of the whole table every hour.
 *
 * YouTube API Developer Policy III.E.4: counts fetched with an API key must be
 * refreshed or deleted within 30 days. A work's stored counts were all seen
 * at its `lastFetchedAt` (every write that sets the time sets the counts
 * YouTube returned and removes the ones it did not), so the time alone says
 * when they run out.
 *
 * A work off the plaza whose video the sweep found gone from YouTube
 * (`youtubeGoneAt`, lib/youtubeStatus.ts) is looked at again a little more
 * than a day later, when a second "gone" answer removes it.
 */

const HOUR_MS = 60 * 60 * 1000;
const DAY_MS = 24 * HOUR_MS;
const WEEK_MS = 7 * DAY_MS;
const JST_OFFSET_MS = 9 * HOUR_MS;

/** Counts are refreshed 29 days after they were fetched. */
export const STALE_AFTER_MS = 29 * DAY_MS;

/**
 * The refresh comes at least this long before the deletion deadline, so a
 * work fetched late in a Japanese day (whose 29 days end after the 23:00
 * deadline) still gets hourly tries before its counts must go.
 */
export const REFRESH_BEFORE_DEADLINE_MS = 6 * HOUR_MS;

/**
 * How often the sweep asks again for a work YouTube returns no counts for
 * (nothing stored, so nothing can run out). Before, such a work was fetched
 * again every hour for ever.
 */
export const COUNTLESS_RETRY_MS = WEEK_MS;

/**
 * The deletion deadline: 23:00 Japan time on the 29th calendar day after the
 * fetch (fetched 1 Nov 10:00 → 30 Nov 23:00; the 30 days end 1 Dec 10:00).
 * A fetch at exactly 0:00 still leaves an hour (30 days end 1 Dec 0:00), so a
 * sweep running a little late does not pass the 30 days. No time or an
 * invalid one counts as already past (0).
 */
export function forceDeleteDeadlineMs(lastFetchedAt: string | undefined): number {
  if (!lastFetchedAt) return 0;
  const fetched = Date.parse(lastFetchedAt);
  if (Number.isNaN(fetched)) return 0;
  const jst = new Date(fetched + JST_OFFSET_MS);
  const deadlineUtcMs = Date.UTC(
    jst.getUTCFullYear(),
    jst.getUTCMonth(),
    jst.getUTCDate() + 29,
    23, 0, 0, 0,
  );
  return deadlineUtcMs - JST_OFFSET_MS;
}

type Counts = Pick<WorkItem, "viewCount" | "likeCount" | "commentCount">;

export function hasStoredCounts(work: Counts): boolean {
  return work.viewCount !== undefined || work.likeCount !== undefined ||
    work.commentCount !== undefined;
}

/**
 * When the sweep refreshes [work]'s counts: 29 days after `lastFetchedAt`,
 * and at least {@link REFRESH_BEFORE_DEADLINE_MS} before the deadline. 0
 * (already due) without a valid time.
 */
export function refreshDueMs(work: Pick<WorkItem, "lastFetchedAt">): number {
  const fetched = work.lastFetchedAt ? Date.parse(work.lastFetchedAt) : NaN;
  if (Number.isNaN(fetched)) return 0;
  return Math.min(
    fetched + STALE_AFTER_MS,
    forceDeleteDeadlineMs(work.lastFetchedAt) - REFRESH_BEFORE_DEADLINE_MS,
  );
}

/**
 * The next weekly try for a work without counts, after [nowMs]. Each work
 * has its own time of the week (from its id), so the tries spread over the
 * week instead of all coming in one run.
 */
export function countlessRetryMs(workId: string, nowMs: number): number {
  let hash = 2166136261;
  for (let i = 0; i < workId.length; i++) {
    hash = Math.imul(hash ^ workId.charCodeAt(i), 16777619) >>> 0;
  }
  const offset = (hash % (WEEK_MS / 60_000)) * 60_000;
  const previous = Math.floor((nowMs - offset) / WEEK_MS) * WEEK_MS + offset;
  return previous + WEEK_MS;
}

/**
 * How long after the first "gone" answer for a work off the plaza the sweep
 * asks again: the second answer must come at least
 * {@link YOUTUBE_GONE_CONFIRM_MS} later, and the hour keeps an hourly run a
 * little late from missing it.
 */
export const GONE_RECHECK_MS = YOUTUBE_GONE_CONFIRM_MS + HOUR_MS;

/**
 * The next time after [nowMs] the sweep asks again about a work off the
 * plaza stamped gone: {@link GONE_RECHECK_MS} after the stamp, then every
 * {@link GONE_RECHECK_MS} while the answers settle nothing. Undefined for
 * any other work.
 */
export function goneRecheckMs(
  work: Pick<WorkItem, "youtubeGoneAt" | "gsi4pk" | "gsi6pk">,
  nowMs: number,
): number | undefined {
  if (!isOffPlazaForYoutube(work)) return undefined;
  const gone = Date.parse(work.youtubeGoneAt ?? "");
  if (!Number.isFinite(gone)) return undefined;
  if (gone + GONE_RECHECK_MS > nowMs) return gone + GONE_RECHECK_MS;
  return gone + (Math.floor((nowMs - gone) / GONE_RECHECK_MS) + 1) * GONE_RECHECK_MS;
}

/**
 * Where [work]'s marker belongs at [nowMs]: its refresh time while that is
 * ahead; once it has passed, the same (past, so due) time while counts are
 * stored, or the next weekly try when there are none. A work off the plaza
 * stamped gone comes no later than its next {@link goneRecheckMs}.
 */
export function markerTimeMs(work: WorkItem, nowMs: number): number {
  const recheck = goneRecheckMs(work, nowMs);
  const due = refreshDueMs(work);
  const time = due > nowMs ? due
    : hasStoredCounts(work) ? Math.max(due, 0)
    : countlessRetryMs(work.workId, nowMs);
  return recheck === undefined ? time : Math.min(time, recheck);
}

/**
 * Counts fetched at any time are kept at least this long (the deadline of a
 * fetch just before midnight in Japan is 28 days 23 hours later).
 */
const KEPT_AT_LEAST_MS = 28 * DAY_MS;

export interface StatsDueMarker {
  pk: string;
  sk: string;
  itemType: typeof TABLE_ITEM_TYPE.StatsDue;
  workId: string;
  /**
   * No counts the work can hold run out before this time (epoch ms): the
   * deletion deadline of the counts stored when the marker was made, or,
   * when none were stored, {@link KEPT_AT_LEAST_MS} after it was made.
   * Counts written later only ever have a later deadline, so while fetching
   * is stopped the sweep leaves a marker whose deadline is ahead without
   * reading the work.
   */
  deadline: number;
}

export function statsDueMarker(workId: string, atMs: number, deadline: number): StatsDueMarker {
  return {
    ...Keys.statsDue(new Date(atMs).toISOString(), workId),
    itemType: TABLE_ITEM_TYPE.StatsDue,
    workId,
    deadline,
  };
}

/** The marker [work] should have at [nowMs]. */
export function statsDueMarkerFor(work: WorkItem, nowMs: number): StatsDueMarker {
  return statsDueMarker(
    work.workId,
    markerTimeMs(work, nowMs),
    hasStoredCounts(work)
      ? forceDeleteDeadlineMs(work.lastFetchedAt)
      : nowMs + KEPT_AT_LEAST_MS,
  );
}
