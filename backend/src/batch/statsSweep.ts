import { randomUUID } from "node:crypto";
import { performance } from "node:perf_hooks";
import {
  ConditionalCheckFailedException,
  type ConsumedCapacity,
} from "@aws-sdk/client-dynamodb";
import { LambdaClient, InvokeCommand } from "@aws-sdk/client-lambda";
import {
  BatchGetCommand,
  DeleteCommand,
  GetCommand,
  PutCommand,
  QueryCommand,
  ScanCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "../lib/dynamo";
import {
  forceDeleteDeadlineMs,
  hasStoredCounts,
  refreshDueMs,
  statsDueMarkerFor,
  type StatsDueMarker,
} from "../lib/statsDue";
import { markRecentlyHidden } from "../lib/recentHides";
import {
  batchGetVideoStats,
  MAX_VIDEOS_PER_STATS_REQUEST,
  type YoutubeVideoStats,
} from "../lib/youtube";
import {
  clearYoutubeGone,
  goneLongEnough,
  isOffPlazaForYoutube,
  isYoutubeVideoId,
  markYoutubeGone,
  pastYoutubeHideGrace,
  removeGoneWork,
  youtubeVideoExistence,
  type YoutubeExistence,
  type YoutubeGoneWriteOptions,
} from "../lib/youtubeStatus";
import { takeYoutubeQuota } from "../lib/youtubeQuotaBudget";
import { youtubeApiKey } from "../lib/youtubeApiKey";
import type { BatchStateItem, WorkItem } from "../lib/types";
import { TABLE_ITEM_TYPE } from "../lib/types";

export { forceDeleteDeadlineMs, STALE_AFTER_MS } from "../lib/statsDue";

/**
 * The like, comment and view counts of the Work Plaza, kept within 30 days
 * (YouTube API Developer Policy III.E.4: counts fetched with an API key are
 * refreshed or deleted within 30 days). Works are refreshed when someone
 * opens them (worksPlaybackStatus) and by this sweep, which runs every hour:
 *
 * - Every work has a `STATS_DUE` marker (lib/statsDue.ts) saying when the
 *   sweep must look at it again: 29 days after its counts were fetched (and
 *   at least 6 hours before the deletion deadline), or the next weekly try
 *   for a work YouTube gives no counts for. worksCreate writes the first
 *   one. Each run reads only the markers that are due, so a run costs what
 *   is due, not the size of the table (before, every run read the whole
 *   table 25 items at a time).
 * - A due work is fetched again (49 to a call) and gets the counts YouTube
 *   returned with a new `lastFetchedAt`; stored counts YouTube did not
 *   return are removed, so every stored count was seen at `lastFetchedAt`.
 *   When fetching fails, `lastFetchedAt` stays, and the next run tries
 *   again.
 * - Past the deletion deadline (23:00 Japan time on the 29th day after the
 *   fetch, lib/statsDue.ts) counts that could not be refreshed are deleted.
 *   When the day's YouTube budget is used up or YouTube keeps failing, the
 *   run stops fetching but still deletes counts whose deadline has passed
 *   (each marker carries the deadline, so once fetching has stopped the
 *   others are not even read).
 * - Works pending a scheduled release (`gsi6pk` SCHEDULED) are not
 *   fetched or changed; only counts past their deadline would be deleted.
 *   The privacy status is changed only between public and unlisted (both
 *   stay on the plaza), never from or to private: hiding and restoring are
 *   the daily status check's and the scheduled release's. A change to
 *   unlisted is marked in lib/recentHides.ts before it is written, so
 *   list reads re-check the work strongly instead of serving the stale
 *   public status.
 * - A work off the plaza and on no GSI6 list (no latest-index key and no
 *   `gsi6pk`: made private in the app before the daily check's
 *   `YOUTUBE_UNPUBLISHED` list existed) is not read by the daily YouTube
 *   status check, so this sweep applies its rule for a video deleted on
 *   YouTube:
 *   a video missing from the `videos.list` answer (which also returned the
 *   reference video) is asked about at oEmbed (no quota); the first "gone"
 *   stamps `youtubeGoneAt` and brings the work's next look forward to 25
 *   hours later, a second "gone" at least 24 hours after the first replaces
 *   the work with its ID-only tombstone, and a video that exists clears the
 *   stamp (lib/youtubeStatus.ts). "Unknown" changes nothing.
 * - Every 28 days the run also walks the whole table, paced: it rewrites
 *   every work's marker (so a work without one gets it; this is also how
 *   works from before the markers get theirs) and restores the public index
 *   keys (GSI2/3/4) of a visible work that lacks them.
 * - Reads and writes are paced (by default 2 RCU and 2 WCU a second on the
 *   table and 0.5 WCU a second on each index), runs never overlap (a lease
 *   in `BATCHSTATE#STATS_SWEEP`), and a run with more left starts the next
 *   one at once (at most 12 in a row; the hourly run picks up the rest).
 *
 * Ranking by views (RANKINGSNAPSHOT) is not computed here; the counts are
 * only shown.
 */

const SECOND = 1000;
const DAY_MS = 24 * 60 * 60 * SECOND;

/** How long one run works at most (the function's timeout is 5 minutes). */
const MAX_BUDGET_MS = 240 * SECOND;
/** Time kept back from the Lambda's remaining time. */
const CONTEXT_RESERVE_MS = 45 * SECOND;
/** How long a run holds the lease; longer than the function's timeout. */
const LEASE_MS = 330 * SECOND;
/** Runs started one after another before the hourly run takes over. */
const MAX_CHAIN_LINKS = 12;
/**
 * Markers read at a time (one statistics call takes 49 videos; its
 * `videos.list` call also asks about the reference video).
 */
const DUE_PAGE = MAX_VIDEOS_PER_STATS_REQUEST;
/** Items a page of the table walk reads (before keeping only works). */
const PASS_PAGE = 100;
/** How often the table walk starts. */
const PASS_EVERY_MS = 28 * DAY_MS;
/** How often an unfinished walk saves where it is. */
const CURSOR_SAVE_MS = 30 * SECOND;
const MAX_CONFLICT_RETRIES = 2;
const BATCH_GET_ATTEMPTS = 4;
const COUNT_FIELDS = ["viewCount", "likeCount", "commentCount"] as const;

/** Tries for one call of 49 videos (the first and the retries). */
export const FETCH_ATTEMPTS = 3;
/** The wait between tries. Tests set STATS_SWEEP_RETRY_DELAY_MS=0. */
export function retryDelayMs(): number {
  const raw = Number(process.env.STATS_SWEEP_RETRY_DELAY_MS ?? "60000");
  return Number.isSafeInteger(raw) && raw >= 0 ? raw : 60_000;
}

/** Capacity units a second the sweep keeps to on average. */
export interface SweepPace {
  tableReadPerSecond: number;
  tableWritePerSecond: number;
  indexWritePerSecond: number;
}

export const DEFAULT_SWEEP_PACE: SweepPace = {
  tableReadPerSecond: 2,
  tableWritePerSecond: 2,
  indexWritePerSecond: 0.5,
};

/**
 * Seconds of the pace a run may use at once before it waits, so a run with
 * little to do is not slowed down (DynamoDB keeps up to 5 minutes of unused
 * capacity for short bursts).
 */
const PACE_BURST_SECONDS = 10;

export interface StatsSweepOptions {
  /** The time the run decides by (the Lambda's start). */
  now?: Date;
  /** How long the run may work. */
  budgetMs?: number;
  /** How many runs started this one in a row. */
  chainLink?: number;
  /** Whether a run with more left starts the next one (the Lambda does). */
  chain?: boolean;
  pace?: Partial<SweepPace>;
}

export interface SweepCapacity {
  tableRead: number;
  tableWrite: number;
  indexWrite: Record<string, number>;
}

export interface StatsSweepSummary {
  chainLink: number;
  leaseBusy: boolean;
  /** Due markers read. */
  dueMarkers: number;
  refreshed: number;
  expired: number;
  /** Fetched without counts before the deadline: tried again next run. */
  waiting: number;
  /** No counts stored or returned: tried again next week. */
  countless: number;
  /** Not due after all (refreshed when opened): marker moved on. */
  rescheduled: number;
  /** Markers of a work that no longer exists, deleted. */
  orphanMarkers: number;
  /** Videos of works off the plaza asked about at oEmbed. */
  goneAsked: number;
  /** Works off the plaza stamped with a first "gone" answer. */
  goneMarked: number;
  /** Stamps dropped: the video exists after all. */
  goneCleared: number;
  /** Works off the plaza replaced with their tombstone (gone twice, a day apart). */
  removedWorks: number;
  /** Markers left while fetching was stopped. */
  skippedWhileStopped: number;
  conflicts: number;
  fetchFailed: boolean;
  quotaStopped: boolean;
  youtubeCalls: number;
  passWorks: number;
  passMarkers: number;
  indexesAdded: number;
  passCompleted: boolean;
  /** A table walk was due and has not finished: the next run goes on with it. */
  passPending: boolean;
  /** Due work left for the next run. */
  backlog: boolean;
  chained: boolean;
  capacity: SweepCapacity;
}

interface SweepEvent {
  chainLink?: number;
}

interface LambdaContextLike {
  getRemainingTimeInMillis?: () => number;
}

const sleep = (ms: number) =>
  new Promise((resolve) => setTimeout(resolve, ms));

export async function handler(
  event?: SweepEvent | null,
  context?: LambdaContextLike,
): Promise<StatsSweepSummary> {
  const remaining = context?.getRemainingTimeInMillis?.();
  const budgetMs = typeof remaining === "number" && Number.isFinite(remaining)
    ? Math.min(MAX_BUDGET_MS, remaining - CONTEXT_RESERVE_MS)
    : MAX_BUDGET_MS;
  const link = event?.chainLink;
  const chainLink = typeof link === "number" && Number.isSafeInteger(link) && link > 0
    ? link
    : 0;
  const summary = await runStatsSweep({ budgetMs, chainLink });
  console.log(JSON.stringify({ statsSweep: summary }));
  return summary;
}

/** One run of the sweep; the Lambda handler and the tests call this. */
export async function runStatsSweep(
  options: StatsSweepOptions = {},
): Promise<StatsSweepSummary> {
  const apiKey = await youtubeApiKey();
  if (!apiKey) {
    throw new Error(
      "YouTube APIキーが設定されていません" +
      "（SSMパラメータ YOUTUBE_API_KEY_PARAMETER）");
  }
  const run = new SweepRun(options, apiKey);
  await run.run();
  return run.summary;
}

class Pacer {
  private readonly started = performance.now();

  constructor(
    private readonly pace: SweepPace,
    private readonly timeLeft: () => number,
    private readonly tally: SweepCapacity,
  ) {}

  record(
    consumed: ConsumedCapacity | ConsumedCapacity[] | undefined,
    kind: "read" | "write",
  ): void {
    for (const item of [consumed ?? []].flat()) {
      const table = item.Table?.CapacityUnits ??
        (item.GlobalSecondaryIndexes ? 0 : item.CapacityUnits ?? 0);
      if (kind === "read") this.tally.tableRead += table;
      else this.tally.tableWrite += table;
      for (const [index, used] of Object.entries(item.GlobalSecondaryIndexes ?? {})) {
        if (kind === "write") {
          this.tally.indexWrite[index] =
            (this.tally.indexWrite[index] ?? 0) + (used.CapacityUnits ?? 0);
        }
      }
    }
  }

  /** A write refused by its condition still uses a unit. */
  recordRefusedWrite(): void {
    this.recordWrite(1);
  }

  /** Units a write that reports no consumed capacity used on the table. */
  recordWrite(units: number): void {
    this.tally.tableWrite += units;
  }

  /** Waits until the units used so far fit the pace (not past the budget). */
  async wait(): Promise<void> {
    const after = (used: number, perSecond: number) =>
      used / perSecond - PACE_BURST_SECONDS;
    const seconds = Math.max(
      0,
      after(this.tally.tableRead, this.pace.tableReadPerSecond),
      after(this.tally.tableWrite, this.pace.tableWritePerSecond),
      ...Object.values(this.tally.indexWrite)
        .map((used) => after(used, this.pace.indexWritePerSecond)),
    );
    const ahead = seconds * SECOND - (performance.now() - this.started);
    const ms = Math.min(ahead, this.timeLeft());
    if (ms > 0) await sleep(ms);
  }
}

interface PassToRun {
  cursor?: Record<string, unknown>;
  startedAt: string;
}

type Outcome =
  | { kind: "written"; work: WorkItem }
  | { kind: "unchanged" }
  | { kind: "conflict" };

class SweepRun {
  readonly summary: StatsSweepSummary;
  private readonly now: Date;
  private readonly nowMs: number;
  private readonly nowIso: string;
  private readonly started = performance.now();
  private readonly budgetMs: number;
  private readonly pacer: Pacer;
  private readonly owner = randomUUID();
  private readonly duePartition = Keys.statsDue("", "").pk;
  /** Works settled in this run and the marker key each was left with. */
  private readonly settled = new Map<string, string>();
  private fetchStopped = false;
  /** The table walk wrote markers that are already due. */
  private madeDue = false;
  private pass: PassToRun | undefined;

  constructor(private readonly options: StatsSweepOptions, private readonly apiKey: string) {
    this.now = options.now ?? new Date();
    this.nowMs = this.now.getTime();
    this.nowIso = this.now.toISOString();
    this.budgetMs = Math.max(0, options.budgetMs ?? MAX_BUDGET_MS);
    this.summary = {
      chainLink: options.chainLink ?? 0,
      leaseBusy: false,
      dueMarkers: 0,
      refreshed: 0,
      expired: 0,
      waiting: 0,
      countless: 0,
      rescheduled: 0,
      orphanMarkers: 0,
      goneAsked: 0,
      goneMarked: 0,
      goneCleared: 0,
      removedWorks: 0,
      skippedWhileStopped: 0,
      conflicts: 0,
      fetchFailed: false,
      quotaStopped: false,
      youtubeCalls: 0,
      passWorks: 0,
      passMarkers: 0,
      indexesAdded: 0,
      passCompleted: false,
      passPending: false,
      backlog: false,
      chained: false,
      capacity: { tableRead: 0, tableWrite: 0, indexWrite: {} },
    };
    this.pacer = new Pacer(
      { ...DEFAULT_SWEEP_PACE, ...options.pace },
      () => this.timeLeft(),
      this.summary.capacity,
    );
  }

  private timeLeft(): number {
    return this.budgetMs - (performance.now() - this.started);
  }

  async run(): Promise<void> {
    const state = await this.takeLease();
    if (!state) {
      this.summary.leaseBusy = true;
      return;
    }
    this.pass = passToRun(state, this.nowMs, this.nowIso);
    try {
      let dueLeft = await this.settleDue();
      if (this.pass && !dueLeft) {
        await this.walkTable(this.pass);
        if (this.madeDue) dueLeft = await this.settleDue();
      }
      this.summary.backlog = dueLeft;
    } finally {
      await this.releaseLease();
    }
    this.summary.passPending = this.pass !== undefined && !this.summary.passCompleted;
    const more = this.summary.backlog || this.summary.passPending;
    if (more && this.options.chain !== false && this.summary.chainLink < MAX_CHAIN_LINKS) {
      try {
        await invokeSelfAsync({ chainLink: this.summary.chainLink + 1 });
        this.summary.chained = true;
      } catch (error) {
        // The next hourly run goes on.
        console.warn("統計の掃引の続きを始められませんでした:", error);
      }
    }
  }

  // ------------------------------------------------------------ DynamoDB

  private async call<R extends { ConsumedCapacity?: ConsumedCapacity | ConsumedCapacity[] }>(
    kind: "read" | "write",
    send: () => Promise<R>,
  ): Promise<R> {
    try {
      const result = await send();
      this.pacer.record(result.ConsumedCapacity, kind);
      return result;
    } catch (error) {
      if (error instanceof ConditionalCheckFailedException) this.pacer.recordRefusedWrite();
      throw error;
    } finally {
      await this.pacer.wait();
    }
  }

  private async takeLease(): Promise<BatchStateItem | undefined> {
    try {
      const result = await this.call("write", () => ddb.send(new UpdateCommand({
        TableName: tableName(),
        Key: Keys.statsSweepState(),
        UpdateExpression:
          "SET itemType = :type, leaseUntil = :until, leaseOwner = :owner",
        ConditionExpression: "attribute_not_exists(leaseUntil) OR leaseUntil < :now",
        ExpressionAttributeValues: {
          ":type": TABLE_ITEM_TYPE.BatchState,
          ":until": this.nowMs + LEASE_MS,
          ":owner": this.owner,
          ":now": this.nowMs,
        },
        ReturnValues: "ALL_NEW",
        ReturnConsumedCapacity: "INDEXES",
      })));
      return result.Attributes as BatchStateItem;
    } catch (error) {
      if (error instanceof ConditionalCheckFailedException) return undefined;
      throw error;
    }
  }

  /** Saves where the walk is (or that it finished) and gives up the lease. */
  private async releaseLease(): Promise<void> {
    const sets: string[] = [];
    const removes = ["leaseUntil", "leaseOwner"];
    const values: Record<string, unknown> = { ":owner": this.owner };
    if (this.pass && this.summary.passCompleted) {
      sets.push("lastPassCompletedAt = :passStartedAt");
      values[":passStartedAt"] = this.pass.startedAt;
      removes.push("passCursor", "passStartedAt");
    } else if (this.pass) {
      sets.push("passStartedAt = :passStartedAt");
      values[":passStartedAt"] = this.pass.startedAt;
      if (this.pass.cursor) {
        sets.push("passCursor = :cursor");
        values[":cursor"] = this.pass.cursor;
      }
    }
    try {
      await this.call("write", () => ddb.send(new UpdateCommand({
        TableName: tableName(),
        Key: Keys.statsSweepState(),
        UpdateExpression:
          (sets.length ? `SET ${sets.join(", ")} ` : "") + `REMOVE ${removes.join(", ")}`,
        ConditionExpression: "leaseOwner = :owner",
        ExpressionAttributeValues: values,
        ReturnConsumedCapacity: "INDEXES",
      })));
    } catch (error) {
      // Taken over after the lease ran out: that run goes on.
      if (!(error instanceof ConditionalCheckFailedException)) throw error;
    }
  }

  private async saveCursor(pass: PassToRun): Promise<void> {
    if (!pass.cursor) return;
    try {
      await this.call("write", () => ddb.send(new UpdateCommand({
        TableName: tableName(),
        Key: Keys.statsSweepState(),
        UpdateExpression: "SET passCursor = :cursor, passStartedAt = :passStartedAt",
        ConditionExpression: "leaseOwner = :owner",
        ExpressionAttributeValues: {
          ":cursor": pass.cursor,
          ":passStartedAt": pass.startedAt,
          ":owner": this.owner,
        },
        ReturnConsumedCapacity: "INDEXES",
      })));
    } catch (error) {
      if (!(error instanceof ConditionalCheckFailedException)) throw error;
    }
  }

  private async putMarker(marker: StatsDueMarker): Promise<void> {
    await this.call("write", () => ddb.send(new PutCommand({
      TableName: tableName(),
      Item: marker,
      ReturnConsumedCapacity: "INDEXES",
    })));
  }

  private async deleteMarker(marker: StatsDueMarker): Promise<void> {
    await this.call("write", () => ddb.send(new DeleteCommand({
      TableName: tableName(),
      Key: { pk: marker.pk, sk: marker.sk },
      ReturnConsumedCapacity: "INDEXES",
    })));
  }

  /**
   * Reads the works (eventually consistent: every write below checks what
   * it read). Ids it could not read after retries are in `unread`.
   */
  private async readWorks(workIds: string[]): Promise<{
    items: Map<string, Record<string, unknown>>;
    unread: Set<string>;
  }> {
    const items = new Map<string, Record<string, unknown>>();
    let keys: Record<string, unknown>[] = workIds.map((id) => Keys.work(id));
    for (let attempt = 0; attempt < BATCH_GET_ATTEMPTS && keys.length; attempt++) {
      if (attempt > 0) await sleep(Math.min(100 * 2 ** attempt, Math.max(0, this.timeLeft())));
      const requested = keys;
      const result = await this.call("read", () => ddb.send(new BatchGetCommand({
        RequestItems: { [tableName()]: { Keys: requested } },
        ReturnConsumedCapacity: "INDEXES",
      })));
      for (const item of result.Responses?.[tableName()] ?? []) {
        if (typeof item.workId === "string") items.set(item.workId, item);
        else if (typeof item.pk === "string") items.set(item.pk.replace(/^WORK#/, ""), item);
      }
      keys = (result.UnprocessedKeys?.[tableName()]?.Keys ?? []) as Record<string, unknown>[];
    }
    const unread = new Set(
      keys.map((key) => String(key.pk).replace(/^WORK#/, "")),
    );
    return { items, unread };
  }

  private async readWorkNow(workId: string): Promise<Record<string, unknown> | undefined> {
    const result = await this.call("read", () => ddb.send(new GetCommand({
      TableName: tableName(),
      Key: Keys.work(workId),
      ConsistentRead: true,
      ReturnConsumedCapacity: "INDEXES",
    })));
    return result.Item;
  }

  // ---------------------------------------------------------- due works

  /** Settles the due markers; true when some are left for the next run. */
  private async settleDue(): Promise<boolean> {
    let startKey: Record<string, unknown> | undefined;
    for (;;) {
      if (this.timeLeft() <= 0) return true;
      const page = await this.call("read", () => ddb.send(new QueryCommand({
        TableName: tableName(),
        // Marker keys are `{due time}#{workId}`: everything due by now.
        KeyConditionExpression: "pk = :pk AND sk < :until",
        ExpressionAttributeValues: {
          ":pk": this.duePartition,
          ":until": `${this.nowIso}$`,
        },
        Limit: DUE_PAGE,
        ExclusiveStartKey: startKey,
        ReturnConsumedCapacity: "INDEXES",
      })));
      const markers = (page.Items ?? []) as StatsDueMarker[];
      this.summary.dueMarkers += markers.length;
      if (markers.length && !(await this.settleMarkers(markers))) return true;
      if (!page.LastEvaluatedKey) return false;
      startKey = page.LastEvaluatedKey;
    }
  }

  /**
   * While fetching is stopped, a marker whose counts cannot run out yet is
   * left for the next run without reading its work.
   */
  private canWait(marker: StatsDueMarker): boolean {
    return typeof marker.deadline === "number" && marker.deadline > this.nowMs;
  }

  /** Settles one page of markers; false when the time ran out first. */
  private async settleMarkers(markers: StatsDueMarker[]): Promise<boolean> {
    const groups = new Map<string, StatsDueMarker[]>();
    for (const marker of markers) {
      const workId = typeof marker.workId === "string" ? marker.workId : "";
      if (!workId) {
        await this.deleteMarker(marker);
        this.summary.orphanMarkers++;
        continue;
      }
      const kept = this.settled.get(workId);
      if (kept !== undefined) {
        // A second marker of a work settled in this run.
        if (marker.sk !== kept) await this.deleteMarker(marker);
        continue;
      }
      groups.set(workId, [...(groups.get(workId) ?? []), marker]);
    }
    const pending = [...groups].filter(([, held]) => this.mustSettleNow(held));
    if (!pending.length) return true;
    if (this.timeLeft() <= 0) return false;

    const { items, unread } = await this.readWorks(pending.map(([workId]) => workId));
    const toFetch: [WorkItem, StatsDueMarker[]][] = [];
    for (const [workId, held] of pending) {
      if (unread.has(workId)) continue;
      const item = items.get(workId);
      if (item?.itemType !== TABLE_ITEM_TYPE.Work) {
        // Gone, or an ID-only tombstone: nothing to refresh any more.
        for (const marker of held) await this.deleteMarker(marker);
        this.summary.orphanMarkers += held.length;
        continue;
      }
      const work = item as unknown as WorkItem;
      if (!this.dueForFetch(work) || work.gsi6pk === "SCHEDULED" || this.fetchStopped) {
        await this.settleWork(work, held, undefined, false);
      } else {
        toFetch.push([work, held]);
      }
    }
    if (!toFetch.length) return true;
    const stats = this.fetchStopped
      ? undefined
      : await this.fetchStats(toFetch.map(([work]) => work.youtubeVideoId ?? work.workId));
    const existence = stats ? await this.askOembed(toFetch.map(([work]) => work), stats) : undefined;
    for (const [work, held] of toFetch) {
      if (!stats && !this.mustSettleNow(held)) continue;
      const videoId = work.youtubeVideoId ?? work.workId;
      await this.settleWork(work, held, stats?.get(videoId), stats !== undefined,
        existence?.get(videoId));
    }
    return true;
  }

  /**
   * The counts are due, or the work is off the plaza with a "gone" stamp a
   * day old (the second answer that removes it).
   */
  private dueForFetch(work: WorkItem): boolean {
    return refreshDueMs(work) <= this.nowMs ||
      (isOffPlazaForYoutube(work) && goneLongEnough(work, this.now));
  }

  /** Whether a video this check may act on is missing from a trusted answer. */
  private missingOffPlaza(work: WorkItem, stats: YoutubeVideoStats | undefined): boolean {
    return stats?.missingFromTrustedAnswer === true && isOffPlazaForYoutube(work) &&
      isYoutubeVideoId(work.youtubeVideoId) && pastYoutubeHideGrace(work, this.now);
  }

  /**
   * Asks oEmbed (no quota) whether the videos of works off the plaza that
   * `videos.list` left out still exist. Every answer is "unknown" unless the
   * reference video answers first (youtubeVideoExistence).
   */
  private async askOembed(
    works: WorkItem[],
    stats: Map<string, YoutubeVideoStats>,
  ): Promise<Map<string, YoutubeExistence> | undefined> {
    const videoIds = works
      .filter((work) => this.missingOffPlaza(work, stats.get(work.youtubeVideoId)))
      .map((work) => work.youtubeVideoId);
    if (!videoIds.length) return undefined;
    this.summary.goneAsked += videoIds.length;
    return youtubeVideoExistence(videoIds);
  }

  private mustSettleNow(held: StatsDueMarker[]): boolean {
    if (!this.fetchStopped || !held.every((marker) => this.canWait(marker))) return true;
    this.summary.skippedWhileStopped += held.length;
    return false;
  }

  /**
   * One statistics call (with retries) for up to 49 videos. Undefined when
   * the day's budget is used up or every try failed; the run then stops
   * fetching.
   */
  private async fetchStats(videoIds: string[]): Promise<Map<string, YoutubeVideoStats> | undefined> {
    let lastError: unknown;
    for (let attempt = 0; attempt < FETCH_ATTEMPTS; attempt++) {
      // batchGetVideoStats reads the counts (their own bucket) and the
      // privacy status with videos.list (1 unit of the daily quota).
      if (!(await takeYoutubeQuota("system", 1, this.now))) {
        this.summary.quotaStopped = true;
        this.fetchStopped = true;
        return undefined;
      }
      this.summary.youtubeCalls++;
      try {
        return await batchGetVideoStats(videoIds, this.apiKey);
      } catch (error) {
        lastError = error;
        if (attempt + 1 >= FETCH_ATTEMPTS) break;
        const delay = retryDelayMs();
        if (delay > this.timeLeft()) break;
        await sleep(delay);
      }
    }
    console.warn(
      `統計の取り直しに失敗しました（${videoIds.length}件）:`,
      lastError,
    );
    this.summary.fetchFailed = true;
    this.fetchStopped = true;
    return undefined;
  }

  /**
   * Writes what the work needs and moves its markers to its next time. A
   * write refused because the work changed since it was read is decided
   * again from a strongly consistent read.
   */
  private async settleWork(
    read: WorkItem,
    held: StatsDueMarker[],
    stats: YoutubeVideoStats | undefined,
    fetched: boolean,
    existence?: YoutubeExistence,
  ): Promise<void> {
    let work = read;
    if (fetched) {
      const settled = await this.settleGone(work, stats, existence);
      if (settled === "removed") {
        for (const marker of held) await this.deleteMarker(marker);
        return;
      }
      work = settled;
    }
    for (let attempt = 0; ; attempt++) {
      const outcome = await this.writeWork(work, stats, fetched, attempt === MAX_CONFLICT_RETRIES);
      if (outcome.kind === "written") {
        work = outcome.work;
        break;
      }
      if (outcome.kind === "unchanged") break;
      this.summary.conflicts++;
      if (attempt >= MAX_CONFLICT_RETRIES) {
        // Still changing: the markers stay for the next run.
        this.settled.set(work.workId, held[0].sk);
        return;
      }
      const latestRaw = await this.readWorkNow(work.workId);
      if (latestRaw?.itemType === TABLE_ITEM_TYPE.Work) {
        work = latestRaw as unknown as WorkItem;
        continue;
      }
      // Replaced by an ID-only tombstone since it was read: nothing to do.
      for (const marker of held) await this.deleteMarker(marker);
      this.summary.orphanMarkers += held.length;
      return;
    }
    await this.moveMarkers(work.workId, held, statsDueMarkerFor(work, this.nowMs));
  }

  /**
   * The daily status check's rule for a video deleted on YouTube, for a work
   * off the plaza (see the class comment). Writes that the work refuses
   * because it changed since it was read are left for the next look.
   */
  private async settleGone(
    work: WorkItem,
    stats: YoutubeVideoStats | undefined,
    existence: YoutubeExistence | undefined,
  ): Promise<WorkItem | "removed"> {
    if (!stats || !isOffPlazaForYoutube(work)) return work;
    const missing = this.missingOffPlaza(work, stats);
    // Returned by videos.list in any state, or answered by oEmbed: it exists.
    if (stats.privacyStatus !== "unknown" || (missing && existence === "exists")) {
      if (!work.youtubeGoneAt) return work;
      if (!(await this.goneWrite((options) => clearYoutubeGone(work, options)))) return work;
      this.summary.goneCleared++;
      const cleared = { ...work };
      delete cleared.youtubeGoneAt;
      return cleared;
    }
    if (!missing || existence !== "gone") return work;
    if (!work.youtubeGoneAt) {
      if (!(await this.goneWrite((options) => markYoutubeGone(work, this.now, options)))) return work;
      this.summary.goneMarked++;
      return { ...work, youtubeGoneAt: this.nowIso };
    }
    if (!goneLongEnough(work, this.now)) return work;
    // removeGoneWork marks the work in lib/recentHides.ts first (a small put).
    this.pacer.recordWrite(1);
    const removed = await this.goneWrite((options) => removeGoneWork(work, this.now, options), 2);
    if (!removed) return work;
    this.summary.removedWorks++;
    return "removed";
  }

  /**
   * One write of lib/youtubeStatus.ts on a work off the plaza, paced like the
   * sweep's own. [refusedUnits]: what a refused write is counted as (it
   * reports no capacity; a refused transaction uses two units an item).
   */
  private async goneWrite(
    write: (options: YoutubeGoneWriteOptions) => Promise<boolean>,
    refusedUnits = 1,
  ): Promise<boolean> {
    let reported = false;
    try {
      const written = await write({
        scope: "offPlaza",
        onConsumed: (consumed) => {
          reported = true;
          this.pacer.record(consumed, "write");
        },
      });
      if (!reported) this.pacer.recordWrite(refusedUnits);
      return written;
    } finally {
      await this.pacer.wait();
    }
  }

  private async writeWork(
    work: WorkItem,
    stats: YoutubeVideoStats | undefined,
    fetched: boolean,
    lastAttempt: boolean,
  ): Promise<Outcome> {
    if (refreshDueMs(work) > this.nowMs) {
      this.summary.rescheduled++;
      return { kind: "unchanged" };
    }
    const scheduled = work.gsi6pk === "SCHEDULED";
    const returned = fetched && !scheduled && stats !== undefined &&
      COUNT_FIELDS.some((field) => stats[field] !== undefined);
    if (returned) return this.refresh(work, stats!, lastAttempt);
    if (!hasStoredCounts(work)) {
      this.summary.countless++;
      return { kind: "unchanged" };
    }
    if (this.nowMs <= forceDeleteDeadlineMs(work.lastFetchedAt)) {
      this.summary.waiting++;
      return { kind: "unchanged" };
    }
    return this.expire(work);
  }

  /** The condition that the work's counts are still the ones it was read with. */
  private fetchedUnchanged(work: WorkItem, values: Record<string, unknown>): string {
    if (work.lastFetchedAt === undefined) return "attribute_not_exists(lastFetchedAt)";
    values[":seenFetchedAt"] = work.lastFetchedAt;
    return "lastFetchedAt = :seenFetchedAt";
  }

  private async refresh(
    work: WorkItem,
    stats: YoutubeVideoStats,
    lastAttempt: boolean,
  ): Promise<Outcome> {
    const sets = ["lastFetchedAt = :fetchedAt"];
    const removes: string[] = [];
    const values: Record<string, unknown> = {
      ":fetchedAt": this.nowIso,
      ":expectedType": TABLE_ITEM_TYPE.Work,
    };
    const conditions = ["itemType = :expectedType", this.fetchedUnchanged(work, values)];
    const updated: WorkItem = { ...work, lastFetchedAt: this.nowIso };
    for (const field of COUNT_FIELDS) {
      const value = stats[field];
      if (value !== undefined) {
        sets.push(`${field} = :${field}`);
        values[`:${field}`] = value;
        updated[field] = value;
      } else if (work[field] !== undefined) {
        // Not returned this time: a count seen earlier would otherwise
        // carry over under the new fetch time.
        removes.push(field);
        delete updated[field];
      }
    }
    // Public and unlisted works both stay on the plaza, so the observed one
    // is kept. A private work is the status check's or the scheduled
    // release's ("unknown" means the API key cannot see the video).
    const observed = stats.privacyStatus;
    if (!lastAttempt && work.gsi6pk === undefined &&
      isOpenPrivacy(work.youtubePrivacyStatus) && isOpenPrivacy(observed) &&
      observed !== work.youtubePrivacyStatus) {
      sets.push("youtubePrivacyStatus = :status");
      values[":status"] = observed;
      values[":storedStatus"] = work.youtubePrivacyStatus;
      conditions.push("youtubePrivacyStatus = :storedStatus", "attribute_not_exists(gsi6pk)");
      updated.youtubePrivacyStatus = observed;
    }
    // Mark a change to unlisted first so the lists' eventually consistent
    // reads re-check it strongly (recentHides.ts). A
    // failure stops the write; the marker stays due and the next run retries.
    if (updated.youtubePrivacyStatus !== work.youtubePrivacyStatus &&
      updated.youtubePrivacyStatus === "unlisted") {
      await this.markHidden(work.workId);
    }
    const written = await this.updateWork(
      work.workId,
      `SET ${sets.join(", ")}` + (removes.length ? ` REMOVE ${removes.join(", ")}` : ""),
      conditions,
      values,
    );
    if (!written) return { kind: "conflict" };
    this.summary.refreshed++;
    return { kind: "written", work: updated };
  }

  /**
   * Deletes counts past their deadline. `lastFetchedAt` stays, so the next
   * try comes next week (and opening the work fetches them again).
   */
  private async expire(work: WorkItem): Promise<Outcome> {
    const values: Record<string, unknown> = { ":expectedType": TABLE_ITEM_TYPE.Work };
    const conditions = ["itemType = :expectedType", this.fetchedUnchanged(work, values)];
    const written = await this.updateWork(
      work.workId,
      "REMOVE viewCount, likeCount, commentCount",
      conditions,
      values,
    );
    if (!written) return { kind: "conflict" };
    this.summary.expired++;
    const updated: WorkItem = { ...work };
    for (const field of COUNT_FIELDS) delete updated[field];
    return { kind: "written", work: updated };
  }

  /** Marks a work just taken off a list (one small put, paced as 1 WCU). */
  private async markHidden(workId: string): Promise<void> {
    try {
      await markRecentlyHidden([workId], this.nowMs);
    } finally {
      this.pacer.recordWrite(1);
      await this.pacer.wait();
    }
  }

  private async updateWork(
    workId: string,
    updateExpression: string,
    conditions: string[],
    values: Record<string, unknown>,
  ): Promise<boolean> {
    try {
      await this.call("write", () => ddb.send(new UpdateCommand({
        TableName: tableName(),
        Key: Keys.work(workId),
        UpdateExpression: updateExpression,
        ConditionExpression: conditions.join(" AND "),
        ExpressionAttributeValues: values,
        ReturnConsumedCapacity: "INDEXES",
      })));
      return true;
    } catch (error) {
      if (error instanceof ConditionalCheckFailedException) return false;
      throw error;
    }
  }

  /** Writes the work's next marker (unless held) and deletes the others held. */
  private async moveMarkers(
    workId: string,
    held: StatsDueMarker[],
    target: StatsDueMarker,
  ): Promise<void> {
    const kept = held.some((marker) =>
      marker.sk === target.sk && marker.deadline === target.deadline);
    if (!kept) await this.putMarker(target);
    for (const marker of held) {
      if (marker.sk !== target.sk) await this.deleteMarker(marker);
    }
    this.settled.set(workId, target.sk);
  }

  // --------------------------------------------------------- table walk

  /**
   * Walks the table (paced, from where the last run stopped): rewrites each
   * work's marker and restores missing public index keys. Finishes the
   * page it is on even when the time runs out.
   */
  private async walkTable(pass: PassToRun): Promise<void> {
    let lastSaved = performance.now();
    for (;;) {
      if (this.timeLeft() <= 0) return;
      const cursor = pass.cursor;
      const page = await this.call("read", () => ddb.send(new ScanCommand({
        TableName: tableName(),
        FilterExpression: "itemType = :type",
        ExpressionAttributeValues: { ":type": TABLE_ITEM_TYPE.Work },
        Limit: PASS_PAGE,
        ExclusiveStartKey: cursor,
        ReturnConsumedCapacity: "INDEXES",
      })));
      for (const item of page.Items ?? []) {
        const work = item as WorkItem;
        if (typeof work.workId !== "string" || !work.workId) continue;
        this.summary.passWorks++;
        await this.backfillPublicIndexes(work);
        const marker = statsDueMarkerFor(work, this.nowMs);
        await this.putMarker(marker);
        this.summary.passMarkers++;
        if (marker.sk < `${this.nowIso}$`) this.madeDue = true;
      }
      if (!page.LastEvaluatedKey) {
        pass.cursor = undefined;
        this.summary.passCompleted = true;
        return;
      }
      pass.cursor = page.LastEvaluatedKey;
      if (performance.now() - lastSaved >= CURSOR_SAVE_MS) {
        await this.saveCursor(pass);
        lastSaved = performance.now();
      }
    }
  }

  /**
   * Restores the public index keys (GSI2/3/4) of a visible work that lacks
   * them. Every writer sets and removes them with the work's visibility;
   * this catches a work that ended up without them. Works pending a
   * scheduled release or hidden for YouTube (`gsi6pk`) are left alone.
   */
  private async backfillPublicIndexes(work: WorkItem): Promise<void> {
    if (work.gsi6pk !== undefined) return;
    if (typeof work.isNiarimPublished !== "boolean" ||
      typeof work.youtubePrivacyStatus !== "string") return;
    const forcedHidden = work.youtubePrivacyStatus === "private" ||
      work.youtubePrivacyStatus === "deleted";
    const isVisible = work.isNiarimPublished && !forcedHidden;
    if (!isVisible) return;
    if (hasPublicIndexes(work)) return;
    if (typeof work.bookmarkCount !== "number" || !work.authorId || !work.postedAt) return;
    const written = await this.updateWork(
      work.workId,
      "SET " + [
        "gsi2pk = :bmPk", "gsi2sk = :bm",
        "gsi3pk = :authorPk", "gsi3sk = :postedAt",
        "gsi4pk = :latestPk", "gsi4sk = :postedAt",
      ].join(", ") +
      // A "gone" stamp made while the work was off the plaza does not belong
      // to the daily check once the work is listed (lib/youtubeStatus.ts).
      " REMOVE youtubeGoneAt",
      [
        "itemType = :expectedType",
        "isNiarimPublished = :expectedPublished",
        "youtubePrivacyStatus = :expectedStatus",
        "attribute_not_exists(gsi6pk)",
        // The ranking key is written from the count read here.
        "bookmarkCount = :expectedBookmarkCount",
      ],
      {
        ":expectedType": TABLE_ITEM_TYPE.Work,
        ":expectedPublished": true,
        ":expectedStatus": work.youtubePrivacyStatus,
        ":expectedBookmarkCount": work.bookmarkCount,
        ":bmPk": "BOOKMARK_RANKING",
        ":bm": work.bookmarkCount,
        ":authorPk": `AUTHOR#${work.authorId}`,
        ":postedAt": work.postedAt,
        ":latestPk": "LATEST",
      },
    );
    if (written) this.summary.indexesAdded++;
  }
}

function passToRun(state: BatchStateItem, nowMs: number, nowIso: string): PassToRun | undefined {
  if (state.passCursor) {
    return { cursor: state.passCursor, startedAt: state.passStartedAt ?? nowIso };
  }
  const last = state.lastPassCompletedAt ? Date.parse(state.lastPassCompletedAt) : NaN;
  if (Number.isNaN(last) || last + PASS_EVERY_MS <= nowMs) return { startedAt: nowIso };
  return undefined;
}

function isOpenPrivacy(status: unknown): status is "public" | "unlisted" {
  return status === "public" || status === "unlisted";
}

function hasPublicIndexes(work: WorkItem): boolean {
  return work.gsi2pk != null &&
    work.gsi2sk != null &&
    work.gsi3pk != null &&
    work.gsi3sk != null &&
    work.gsi4pk != null &&
    work.gsi4sk != null;
}

async function invokeSelfAsync(payload: SweepEvent): Promise<void> {
  const functionName = requireEnv("SELF_FUNCTION_NAME");
  const client = new LambdaClient({});
  await client.send(
    new InvokeCommand({
      FunctionName: functionName,
      InvocationType: "Event",
      Payload: Buffer.from(JSON.stringify(payload)),
    }),
  );
}

function requireEnv(name: string): string {
  const value = process.env[name];
  if (!value) throw new Error(`${name}環境変数が設定されていません`);
  return value;
}
