import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import { ApiError } from "./response";
import { TABLE_ITEM_TYPE } from "./types";
import { nextYoutubeQuotaReset, youtubeQuotaDay } from "./youtubeQuotaDay";

/**
 * One budget for the day's normal YouTube Data API quota (10,000 units a day,
 * reset at Pacific midnight like the posting limit), shared by every server
 * caller of it, and the share each kind of caller may use. `videos.insert` and
 * `videos.batchGetStats` have buckets of their own and are not counted here.
 *
 * - `viewer`: reads anyone can cause by looking at the plaza (the YouTube
 *   check when a work is opened, its comments). They stop once the day's total
 *   reaches {@link VIEWER_STOP_UNITS} and fall back to what they already do
 *   when YouTube cannot answer (the work's status is "unknown", comments come
 *   from the short cache or are unavailable), so viewers can never use up the
 *   quota the rest needs.
 * - `account`: checks a signed-in person starts for their own channel (the
 *   ownership check when a work is posted, refreshing the channel name). They
 *   stop at {@link ACCOUNT_SHARE_UNITS} of their own, so one account sending
 *   failing requests cannot take the reserve either, and at
 *   {@link ACCOUNT_STOP_UNITS} in total.
 * - `system`: the daily YouTube status sync and the scheduled release. They
 *   use the rest, up to {@link SYSTEM_STOP_UNITS}; the gap to 10,000 absorbs
 *   the counting's lag between instances.
 * - `app`: what the app spends itself with the poster's own sign-in when it
 *   sets a custom thumbnail (`thumbnails.set` 50 units and up to 12 processing
 *   checks). The server cannot stop those calls, so it counts them when the
 *   post is reserved, and the others make room for them.
 * - `edit`: an owner changing a posted video's YouTube settings in the app
 *   (`videos.list` and `videos.update`, 51 units, plus `thumbnails.set` for a
 *   new thumbnail). The app reserves them before calling YouTube; they stop
 *   at {@link EDIT_SHARE_UNITS} of their own, so edits cannot take the
 *   posting checks' room, and at {@link ACCOUNT_STOP_UNITS} in total.
 *
 * Counting costs almost nothing: each Lambda instance counts in memory and
 * adds its count to one item per day (`YOUTUBE_QUOTA#{day}`, deleted by TTL
 * three days later) with an atomic ADD (1 WCU) when it has 25 units or more,
 * or a minute after its last addition, and learns the day's total from the
 * same write. An instance that has nothing to add reads the item (0.5 RCU) at
 * most once a minute. Within 300 units of a stop these are 5 units and 10
 * seconds; once a stop is reached the instance stops reading for that kind of
 * caller (the total only grows). The item belongs to no GSI and no stream
 * filter. The total is therefore approximate: another instance's last few
 * units and up to a minute of its use (10 seconds near a stop) can be
 * missing, which the stops leave room for. A failing read or write never
 * fails the caller: it decides on what this instance knows, waits 5 seconds
 * before trying the table again and adds its count then.
 */
export type YoutubeQuotaUse = "viewer" | "account" | "system" | "app" | "edit";

/** The normal YouTube Data API quota of a day. */
export const YOUTUBE_DAILY_QUOTA_UNITS = 10_000;
/** Viewer reads stop once the day's total reaches this (80%). */
export const VIEWER_STOP_UNITS = 8_000;
/**
 * Posting checks and channel refreshes stop at this total, which leaves the
 * sync and the scheduled release at least 500 units (a status sweep of
 * 10,000 works is about 205)…
 */
export const ACCOUNT_STOP_UNITS = 9_300;
/** …and once they have used this much of the day themselves. */
export const ACCOUNT_SHARE_UNITS = 3_000;
/** The status sync and the scheduled release stop at this total. */
export const SYSTEM_STOP_UNITS = 9_800;
/**
 * The app's own calls for a post with a custom thumbnail: `thumbnails.set`
 * (50 units) and up to 12 `videos.list` processing checks.
 */
export const APP_THUMBNAIL_UNITS = 62;
/** Owners' edits of their posted videos stop once they have used this much. */
export const EDIT_SHARE_UNITS = 1_500;
/** One edit of a video's settings: `videos.list` (1) and `videos.update` (50). */
export const YOUTUBE_EDIT_UNITS = 51;
/** A new custom thumbnail in the same edit: `thumbnails.set` (50). */
export const YOUTUBE_EDIT_THUMBNAIL_UNITS = 50;

/** Add this instance's count to the shared item once it reaches this… */
const FLUSH_UNITS = 25;
/** …or this long after the last addition. */
const FLUSH_MS = 60_000;
/** Read the shared total again after this long. */
const REFRESH_MS = 60_000;
/**
 * Within this many units of a stop, the three above are 5 units and 10
 * seconds, so instances learn of each other sooner where it matters.
 */
const NEAR_UNITS = 300;
const NEAR_FLUSH_UNITS = 5;
const NEAR_MS = 10_000;
/** After a failed read or write, wait this long before trying again. */
const RETRY_MS = 5_000;
/** The day's item is deleted this long after the day ends. */
const KEEP_AFTER_DAY_S = 3 * 86_400;

const USES: readonly YoutubeQuotaUse[] = ["viewer", "account", "system", "app", "edit"];

/** Units of a day: in total and by kind of caller. */
export interface YoutubeQuotaCounts {
  units: number;
  viewer: number;
  account: number;
  system: number;
  app: number;
  edit: number;
}

const zero = (): YoutubeQuotaCounts =>
  ({ units: 0, viewer: 0, account: 0, system: 0, app: 0, edit: 0 });

interface Ledger {
  day: string;
  /** The day's counts in the table when this instance last wrote or read them. */
  shared: YoutubeQuotaCounts;
  /** When [shared] was learnt (epoch ms; 0 = not yet). */
  sharedAt: number;
  /** What this instance used and has not added to the table yet. */
  pending: YoutubeQuotaCounts;
  /** When this instance last added its count, or started counting the day. */
  flushedAt: number;
  /** A read or write failed at this time (epoch ms; 0 = none). */
  failedAt: number;
}

let ledger: Ledger | undefined;
/** Reads and writes of the shared item, one at a time. */
let syncing: Promise<void> = Promise.resolve();

/** Tests only: forget what this instance counted. */
export function resetYoutubeQuotaBudgetForTest(): void {
  ledger = undefined;
  syncing = Promise.resolve();
}

/**
 * Takes [units] of today's quota for [use] before calling YouTube, if [use]
 * may still spend them. A call YouTube refuses or fails still costs its
 * units, so take them before calling, whatever the answer turns out to be.
 * `app` is never refused (it counts calls the server cannot stop).
 */
export async function takeYoutubeQuota(
  use: YoutubeQuotaUse,
  units = 1,
  now: Date = new Date(),
): Promise<boolean> {
  if (!(units > 0)) return true;
  const day = await currentLedger(now);
  const at = now.getTime();
  if (isStale(day, at, use)) await synchronise(day, at);
  if (!allows(day, use, units)) return false;
  day.pending.units += units;
  day.pending[use] += units;
  const close = near(day, use);
  if (mayTry(day, at) && (day.pending.units >= (close ? NEAR_FLUSH_UNITS : FLUSH_UNITS) ||
      at - day.flushedAt >= (close ? NEAR_MS : FLUSH_MS))) {
    await synchronise(day, at);
  }
  return true;
}

/**
 * Whether [use] may still spend [units] today, without taking them (for a
 * caller that would otherwise read the table for nothing).
 */
export async function youtubeQuotaAllows(
  use: YoutubeQuotaUse,
  units = 1,
  now: Date = new Date(),
): Promise<boolean> {
  const day = await currentLedger(now);
  const at = now.getTime();
  if (isStale(day, at, use)) await synchronise(day, at);
  return allows(day, use, units);
}

/** Thrown where a viewer read is refused, to fail like an unreachable YouTube. */
export class YoutubeQuotaUsedUp extends Error {
  constructor() {
    super("The viewers' share of today's YouTube quota is used up");
    this.name = "YoutubeQuotaUsedUp";
  }
}

/**
 * {@link takeYoutubeQuota} for a request a signed-in person is waiting on:
 * refused, it answers 429 `YOUTUBE_CHECK_PAUSED` (the app says to wait and
 * try again; nothing was changed, so a registration can be sent again).
 */
export async function takeYoutubeQuotaOrPause(
  use: YoutubeQuotaUse,
  units = 1,
  now: Date = new Date(),
): Promise<void> {
  if (await takeYoutubeQuota(use, units, now)) return;
  throw new ApiError(
    429,
    "YouTubeでの確認を一時的に停止しています。時間をおいて、もう一度お試しください",
    "YOUTUBE_CHECK_PAUSED",
  );
}

/** Counts [units] the app spent or will spend itself (never refused). */
export async function chargeYoutubeQuota(
  use: YoutubeQuotaUse,
  units: number,
  now: Date = new Date(),
): Promise<void> {
  await takeYoutubeQuota(use, units, now);
}

/** What this instance believes the day's counts are (shared plus its own). */
export async function youtubeQuotaEstimate(
  now: Date = new Date(),
): Promise<YoutubeQuotaCounts> {
  const day = await currentLedger(now);
  return estimate(day);
}

async function currentLedger(now: Date): Promise<Ledger> {
  const today = youtubeQuotaDay(now);
  const previous = ledger;
  if (previous?.day === today) return previous;
  // A new Pacific day: whatever was not added yet belongs to the day before.
  if (previous && previous.pending.units > 0) {
    await synchronise(previous, now.getTime(), /* readBack */ false);
  }
  if (ledger?.day !== today) {
    ledger = {
      day: today,
      shared: zero(),
      sharedAt: 0,
      pending: zero(),
      flushedAt: now.getTime(),
      failedAt: 0,
    };
  }
  return ledger;
}

function estimate(day: Ledger): YoutubeQuotaCounts {
  const counts = zero();
  counts.units = day.shared.units + day.pending.units;
  for (const use of USES) counts[use] = day.shared[use] + day.pending[use];
  return counts;
}

function stopFor(use: YoutubeQuotaUse): number {
  switch (use) {
    case "viewer": return VIEWER_STOP_UNITS;
    case "account":
    case "edit": return ACCOUNT_STOP_UNITS;
    case "system": return SYSTEM_STOP_UNITS;
    default: return Number.POSITIVE_INFINITY;
  }
}

function allows(day: Ledger, use: YoutubeQuotaUse, units: number): boolean {
  if (use === "app") return true;
  const counts = estimate(day);
  if (counts.units + units > stopFor(use)) return false;
  if (use === "account" && counts.account + units > ACCOUNT_SHARE_UNITS) return false;
  if (use === "edit" && counts.edit + units > EDIT_SHARE_UNITS) return false;
  return true;
}

function near(day: Ledger, use: YoutubeQuotaUse): boolean {
  if (use === "app") return false;
  const counts = estimate(day);
  if (stopFor(use) - counts.units <= NEAR_UNITS) return true;
  if (use === "edit") return EDIT_SHARE_UNITS - counts.edit <= NEAR_UNITS;
  return use === "account" && ACCOUNT_SHARE_UNITS - counts.account <= NEAR_UNITS;
}

function mayTry(day: Ledger, at: number): boolean {
  return !day.failedAt || at - day.failedAt >= RETRY_MS;
}

function isStale(day: Ledger, at: number, use: YoutubeQuotaUse): boolean {
  if (use === "app" || !mayTry(day, at)) return false;
  // The day's total only grows: a stop already reached stays reached.
  if (!allows(day, use, 1)) return false;
  if (!day.sharedAt) return true;
  return at - day.sharedAt >= (near(day, use) ? NEAR_MS : REFRESH_MS);
}

/**
 * Adds this instance's count to the day's item and learns the day's total
 * from the same write, or only reads the item when there is nothing to add.
 */
function synchronise(day: Ledger, at: number, readBack = true): Promise<void> {
  const run = syncing.then(() => synchroniseNow(day, at, readBack));
  syncing = run.catch(() => undefined);
  return run;
}

async function synchroniseNow(day: Ledger, at: number, readBack: boolean): Promise<void> {
  // Callers that waited together for the same read learn from it once.
  if (!day.pending.units && (!readBack || (day.sharedAt && at - day.sharedAt < 1_000))) return;
  const adding = day.pending;
  day.pending = zero();
  try {
    if (adding.units > 0) {
      const result = await ddb.send(new UpdateCommand({
        TableName: tableName(),
        Key: Keys.youtubeQuotaDay(day.day),
        UpdateExpression:
          "SET itemType = :type, quotaDay = :day, #ttl = if_not_exists(#ttl, :ttl) " +
          "ADD units :units, viewerUnits :viewer, accountUnits :account, " +
          "systemUnits :system, appUnits :app, editUnits :edit",
        ExpressionAttributeNames: { "#ttl": "ttl" },
        ExpressionAttributeValues: {
          ":type": TABLE_ITEM_TYPE.YoutubeQuotaDay,
          ":day": day.day,
          ":ttl": expiresAt(day.day, at),
          ":units": adding.units,
          ":viewer": adding.viewer,
          ":account": adding.account,
          ":system": adding.system,
          ":app": adding.app,
          ":edit": adding.edit,
        },
        ReturnValues: readBack ? "ALL_NEW" : "NONE",
      }));
      day.flushedAt = at;
      if (readBack) learn(day, result.Attributes, at);
    } else if (readBack) {
      const result = await ddb.send(new GetCommand({
        TableName: tableName(),
        Key: Keys.youtubeQuotaDay(day.day),
      }));
      learn(day, result.Item, at);
    }
    day.failedAt = 0;
  } catch (error) {
    // Keep the count to add it next time; decide on what is known meanwhile.
    for (const key of ["units", ...USES] as const) day.pending[key] += adding[key];
    day.failedAt = at;
    console.warn("YouTube quota budget: shared count unavailable",
      error instanceof Error ? error.name : "unknown");
  }
}

function learn(day: Ledger, item: Record<string, unknown> | undefined, at: number) {
  const count = (value: unknown) =>
    typeof value === "number" && Number.isFinite(value) && value > 0 ? value : 0;
  day.shared = {
    units: count(item?.units),
    viewer: count(item?.viewerUnits),
    account: count(item?.accountUnits),
    system: count(item?.systemUnits),
    app: count(item?.appUnits),
    edit: count(item?.editUnits),
  };
  day.sharedAt = at;
}

/** Epoch seconds three days after the Pacific day [day] (yyyymmdd) ends. */
function expiresAt(day: string, at: number): number {
  const reset = nextYoutubeQuotaReset(new Date(at));
  // [at] is within [day] except for a late addition of the day before.
  const end = youtubeQuotaDay(new Date(at)) === day
    ? reset.getTime() : reset.getTime() - 86_400_000;
  return Math.floor(end / 1000) + KEEP_AFTER_DAY_S;
}
