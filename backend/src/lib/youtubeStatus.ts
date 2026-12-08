import {
  ConditionalCheckFailedException,
  TransactionCanceledException,
  type ConsumedCapacity,
} from "@aws-sdk/client-dynamodb";
import { GetCommand, TransactWriteCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "./dynamo";
import { markRecentlyHidden } from "./recentHides";
import {
  TABLE_ITEM_TYPE,
  type WorkItem,
  type YoutubeHiddenReason,
} from "./types";
import { noteFeedChanges } from "./feedChanges";

/**
 * Hiding a Work Plaza work whose YouTube video the public can no longer see,
 * and showing it again when YouTube does.
 *
 * A hidden work keeps its item. It gets `youtubePrivacyStatus = "private"`
 * (every public listing and lookup already filters that out), loses its
 * listing keys (GSI2 bookmark ranking, GSI3 author page, GSI4 latest/search)
 * and is filed under the `YOUTUBE_HIDDEN` partition of the existing sparse
 * GSI6 index, so the daily check can find it again without a scan or a new
 * index. `youtubeHiddenReason` says what YouTube answered:
 * - "unavailable": the video is missing from `videos.list`. With an API key
 *   a deleted video and a private one look the same; YouTube's oEmbed
 *   endpoint (below) tells them apart.
 * - "private": YouTube returned the video as private.
 *
 * A missing video counts only when the same answer contains a reference
 * video that is always public: a well-formed reply that has lost its items
 * (an outage, a wrong request) must not hide the whole plaza.
 *
 * A video its owner deleted on YouTube removes the work from NIARIM (NIARIM
 * itself has no delete; the owner manages the video in YouTube Studio). For a
 * video missing from `videos.list` the daily check asks oEmbed (no API key,
 * no quota), which answers 404 for a video that does not exist and 401 for a
 * private one. The first "gone" answer stamps `youtubeGoneAt` on the hidden
 * work; a second one at least {@link YOUTUBE_GONE_CONFIRM_MS} later replaces
 * the work with its ID-only tombstone, the item account erasure leaves. A
 * video that exists again in between clears the stamp, and a failed or
 * untrusted answer changes nothing.
 *
 * A work its owner unpublished is filed under the `YOUTUBE_UNPUBLISHED`
 * partition of the same GSI6 index, so the daily check reads it in its
 * third stage. When its video is gone the check moves it to
 * `YOUTUBE_HIDDEN` with a stamp, and the hidden stage removes it, like any
 * hidden work. A work that goes back on the plaza leaves the partition (the
 * owner publishing it), and a work hidden without a "gone" answer loses its
 * stamp, so the daily check never confirms a stamp it did not make. A work
 * made private before this partition existed is on no list at all, so the
 * daily check does not read it; the hourly statistics sweep applies the
 * same rule to such a work with the "offPlaza" {@link YoutubeGoneScope}.
 *
 * A work waiting for its scheduled release is filed under the `SCHEDULED`
 * partition of the same index, so the daily check reads it in its fourth
 * stage. Its video is private until the release time, which is not
 * deleted, so only a "gone" answer moves it: to `YOUTUBE_HIDDEN` with a
 * stamp, off the schedule, and the hidden stage removes it. Without this
 * stage a deleted video would leave the work scheduled forever, retried
 * by the release every few minutes and seen by no periodic check.
 */

/** GSI6 partition of works hidden by the YouTube status check. */
export const YOUTUBE_HIDDEN_PARTITION = "YOUTUBE_HIDDEN";

/** GSI6 partition of works their owner unpublished (a video, but off the plaza). */
export const YOUTUBE_UNPUBLISHED_PARTITION = "YOUTUBE_UNPUBLISHED";

/** GSI6 partition of works waiting for their scheduled release. */
export const SCHEDULED_PARTITION = "SCHEDULED";

/**
 * Works registered less than this long ago are not hidden for a missing or
 * private answer: a just-uploaded video can take a moment to appear to an
 * API key, and the next check looks again.
 */
export const YOUTUBE_HIDE_GRACE_MS = 60 * 60 * 1000;

/**
 * Reference video sent with every status request (YouTube's first upload,
 * public since 2005). `YOUTUBE_STATUS_CANARY_VIDEO_ID` replaces it.
 */
export const DEFAULT_YOUTUBE_STATUS_CANARY_VIDEO_ID = "jNQXAC9IVRw";

/** videos.list accepts 50 ids; one is the reference video. */
export const MAX_WORK_IDS_PER_STATUS_REQUEST = 49;

/** Two "gone" answers at least this far apart remove a work. */
export const YOUTUBE_GONE_CONFIRM_MS = 24 * 60 * 60 * 1000;

/**
 * Which works a "gone" stamp is written on and acted on:
 * - "hidden": hidden by this check (`gsi6pk` YOUTUBE_HIDDEN, private).
 * - "offPlaza": on no plaza list and not in GSI6 ({@link isOffPlazaForYoutube}).
 */
export type YoutubeGoneScope = "hidden" | "offPlaza";

export interface YoutubeGoneWriteOptions {
  scope?: YoutubeGoneScope;
  /** Called with the capacity a write used (the statistics sweep paces by it). */
  onConsumed?: (consumed: ConsumedCapacity | ConsumedCapacity[] | undefined) => void;
}

/**
 * A work the daily check does not read: not in the latest index (GSI4, so on
 * no plaza list) and not in GSI6 (neither hidden by this check nor waiting
 * for a scheduled release).
 */
export function isOffPlazaForYoutube(work: Pick<WorkItem, "gsi4pk" | "gsi6pk">): boolean {
  return work.gsi4pk == null && work.gsi6pk == null;
}

function goneScopeCondition(scope: YoutubeGoneScope, values: Record<string, unknown>): string {
  if (scope === "offPlaza") return "attribute_not_exists(gsi4pk) AND attribute_not_exists(gsi6pk)";
  values[":hiddenPk"] = YOUTUBE_HIDDEN_PARTITION;
  values[":private"] = "private";
  return "gsi6pk = :hiddenPk AND youtubePrivacyStatus = :private";
}

/** oEmbed questions in flight at once. */
const OEMBED_CONCURRENCY = 8;

const VIDEO_ID = /^[A-Za-z0-9_-]{11}$/;

export function isYoutubeVideoId(value: unknown): value is string {
  return typeof value === "string" && VIDEO_ID.test(value);
}

export function youtubeStatusCanaryVideoId(): string {
  const configured = process.env.YOUTUBE_STATUS_CANARY_VIDEO_ID?.trim();
  return configured && isYoutubeVideoId(configured)
    ? configured : DEFAULT_YOUTUBE_STATUS_CANARY_VIDEO_ID;
}

export interface YoutubeVideoStatistics {
  viewCount?: string;
  likeCount?: string;
  commentCount?: string;
}

export interface YoutubeStatusAnswer {
  /** The reference video came back, so a missing id is a real answer. */
  trusted: boolean;
  /** `status.privacyStatus` of every video YouTube returned. */
  statuses: Map<string, string>;
  /** Videos whose owner turned embedding off (`status.embeddable` false). */
  notEmbeddable?: Set<string>;
  /** Videos YouTube reports as made for kids (`status.madeForKids` true).
   * Read from the same `part=status` call, so no extra quota is used. */
  madeForKids: Set<string>;
  /** Videos YouTube reports as age-restricted
   * (`contentDetails.contentRating.ytRating` is `ytAgeRestricted`).
   * Read from the same `videos.list` call (`part=contentDetails`), so no
   * extra quota is used. These videos stay visible; the app shows a
   * "Watch on YouTube" button instead of the embedded player, which
   * refuses them. */
  ageRestricted: Set<string>;
  /** `statistics` of every video YouTube returned (only when requested). */
  statistics?: Map<string, YoutubeVideoStatistics>;
}

/**
 * One `videos.list?part=status,contentDetails` call (1 quota unit) for up to
 * 49 videos plus the reference video. Throws on any HTTP, network or format
 * problem: callers treat a throw as "no answer" and change nothing.
 * With `includeStatistics`, the same call also asks for `statistics`
 * (still 1 quota unit) so callers can refresh counts without a second call.
 * `contentDetails` is always asked for in the same call (still 1 quota
 * unit) so age-restricted videos are recognised: they stay visible, and
 * the app shows a "Watch on YouTube" button instead of the embedded
 * player.
 */
export async function fetchYoutubeStatuses(
  videoIds: string[],
  apiKey: string,
  timeoutMs = 10_000,
  includeStatistics = false,
): Promise<YoutubeStatusAnswer> {
  const ids = [...new Set(videoIds)];
  if (ids.length > MAX_WORK_IDS_PER_STATUS_REQUEST) {
    throw new Error("Too many videos for one status request");
  }
  if (!ids.every(isYoutubeVideoId)) throw new Error("Invalid YouTube video id");
  const canary = youtubeStatusCanaryVideoId();
  const url = new URL("https://www.googleapis.com/youtube/v3/videos");
  url.searchParams.set("part", includeStatistics ? "status,statistics,contentDetails" : "status,contentDetails");
  url.searchParams.set("id", [...ids.filter((id) => id !== canary), canary].join(","));
  url.searchParams.set("key", apiKey);
  const response = await fetch(url, { signal: AbortSignal.timeout(timeoutMs) });
  if (!response.ok) {
    throw new Error(`YouTube status request returned ${response.status}`);
  }
  const data = await response.json() as {
    items?: Array<{
      id?: unknown;
      status?: { privacyStatus?: unknown; embeddable?: unknown; madeForKids?: unknown };
      contentDetails?: { contentRating?: { ytRating?: unknown } };
      statistics?: { viewCount?: unknown; likeCount?: unknown; commentCount?: unknown };
    }>;
  };
  if (!Array.isArray(data?.items)) throw new Error("YouTube status reply has no items");
  const statuses = new Map<string, string>();
  const notEmbeddable = new Set<string>();
  const madeForKids = new Set<string>();
  const ageRestricted = new Set<string>();
  const statistics = new Map<string, YoutubeVideoStatistics>();
  for (const item of data.items) {
    if (typeof item?.id !== "string") continue;
    const status = item.status?.privacyStatus;
    statuses.set(item.id, typeof status === "string" ? status : "");
    if (item.status?.embeddable === false) notEmbeddable.add(item.id);
    if (item.status?.madeForKids === true) madeForKids.add(item.id);
    if (item.contentDetails?.contentRating?.ytRating === "ytAgeRestricted") ageRestricted.add(item.id);
    if (includeStatistics && item.statistics) {
      const stats: YoutubeVideoStatistics = {};
      if (typeof item.statistics.viewCount === "string") stats.viewCount = item.statistics.viewCount;
      if (typeof item.statistics.likeCount === "string") stats.likeCount = item.statistics.likeCount;
      if (typeof item.statistics.commentCount === "string") stats.commentCount = item.statistics.commentCount;
      if (Object.keys(stats).length > 0) statistics.set(item.id, stats);
    }
  }
  const trusted = statuses.get(canary) === "public";
  // The reference video is not a work; never report it unless asked for.
  if (!ids.includes(canary)) statuses.delete(canary);
  if (!ids.includes(canary)) madeForKids.delete(canary);
  if (!ids.includes(canary)) ageRestricted.delete(canary);
  return { trusted, statuses, notEmbeddable, madeForKids, ageRestricted, ...(includeStatistics ? { statistics } : {}) };
}

export type YoutubeVerdict =
  /** Shown on YouTube; `embeddable` false means the embedded player refuses it. */
  | { kind: "visible"; status: "public" | "unlisted"; embeddable: boolean }
  | { kind: "private" }
  | { kind: "unavailable" }
  /** Missing, but the answer is not trusted. */
  | { kind: "missing" }
  /** Returned with a state this check does not act on. */
  | { kind: "unknown" };

export function youtubeVerdict(videoId: string, answer: YoutubeStatusAnswer): YoutubeVerdict {
  const status = answer.statuses.get(videoId);
  if (status === undefined) return answer.trusted ? { kind: "unavailable" } : { kind: "missing" };
  // Age-restricted videos are public on YouTube, so they stay visible.
  // The embedded player refuses them, but the app shows a "Watch on
  // YouTube" button instead (the flag is carried in `ageRestricted`).
  // Posting an age-restricted video is still refused; this is only for
  // videos YouTube restricted after they were posted.
  if (status === "public" || status === "unlisted") {
    return { kind: "visible", status, embeddable: !answer.notEmbeddable?.has(videoId) };
  }
  if (status === "private") return { kind: "private" };
  return { kind: "unknown" };
}

/** What YouTube's oEmbed endpoint says of a video. */
export type YoutubeExistence = "gone" | "exists" | "unknown";

/** The HTTP status oEmbed answers for [videoId], or undefined without one. */
async function oembedStatus(videoId: string, timeoutMs: number): Promise<number | undefined> {
  const url = new URL("https://www.youtube.com/oembed");
  url.searchParams.set("format", "json");
  url.searchParams.set("url", `https://www.youtube.com/watch?v=${videoId}`);
  try {
    const response = await fetch(url, { signal: AbortSignal.timeout(Math.max(1, timeoutMs)) });
    await response.body?.cancel().catch(() => undefined);
    return response.status;
  } catch {
    return undefined;
  }
}

/**
 * Whether each of [videoIds] still exists on YouTube, from its oEmbed
 * endpoint (no API key and no quota). 404 means the video does not exist;
 * 200 (public or unlisted), 401 (private) and 403 (embedding off) that it
 * does; anything else, a network failure or no answer within [deadlineMs]
 * (all the questions together) is "unknown". Every answer is "unknown"
 * unless the reference video answers 200 first, so an oEmbed outage or a
 * blocked request never reads as "gone". [OEMBED_CONCURRENCY] questions are
 * in flight at once.
 */
export async function youtubeVideoExistence(
  videoIds: string[],
  deadlineMs = 8_000,
  timeoutMs = 4_000,
): Promise<Map<string, YoutubeExistence>> {
  const canary = youtubeStatusCanaryVideoId();
  const ids = [...new Set(videoIds)].filter((id) => isYoutubeVideoId(id) && id !== canary);
  const answers = new Map<string, YoutubeExistence>(ids.map((id) => [id, "unknown"]));
  if (!ids.length) return answers;
  const started = performance.now();
  const left = () => deadlineMs - (performance.now() - started);
  if (await oembedStatus(canary, Math.min(timeoutMs, left())) !== 200) return answers;
  let next = 0;
  const worker = async () => {
    while (next < ids.length && left() > 0) {
      const id = ids[next++];
      const status = await oembedStatus(id, Math.min(timeoutMs, left()));
      answers.set(id, status === 404 ? "gone"
        : status === 200 || status === 401 || status === 403 ? "exists" : "unknown");
    }
  };
  await Promise.all(Array.from({ length: Math.min(OEMBED_CONCURRENCY, ids.length) }, worker));
  return answers;
}

/** True when the work is hidden by this check (and may be shown again by it). */
export function isHiddenForYoutube(work: Pick<WorkItem, "gsi6pk" | "youtubePrivacyStatus">): boolean {
  return work.gsi6pk === YOUTUBE_HIDDEN_PARTITION && work.youtubePrivacyStatus === "private";
}

/** Old enough that a missing or private answer is acted on. */
export function pastYoutubeHideGrace(work: Pick<WorkItem, "createdAt">, now: Date): boolean {
  const created = Date.parse(work.createdAt);
  return !Number.isFinite(created) || created <= now.getTime() - YOUTUBE_HIDE_GRACE_MS;
}

/**
 * Hides a work that YouTube no longer shows. Only a work that is currently
 * YouTube-visible (public/unlisted), past the grace period and not filed in
 * GSI6 changes, so repeating it is harmless. Returns whether it changed.
 * [gone]: oEmbed also said the video does not exist (the first such answer).
 */
export async function hideWorkForYoutube(
  work: Pick<WorkItem, "workId" | "youtubeVideoId">,
  reason: YoutubeHiddenReason,
  now = new Date(),
  gone = false,
): Promise<boolean> {
  const at = now.toISOString();
  // Before the hide, so the lists' eventually consistent reads cannot show
  // the work once it is hidden (recentHides.ts).
  await markRecentlyHidden([work.workId], now.getTime());
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(work.workId),
      UpdateExpression:
        "SET youtubePrivacyStatus = :private, youtubeHiddenAt = :at, " +
        "youtubeHiddenReason = :reason, gsi6pk = :hiddenPk, gsi6sk = :at" +
        (gone ? ", youtubeGoneAt = :at " : " ") +
        "REMOVE gsi2pk, gsi2sk, gsi3pk, gsi3sk, gsi4pk, gsi4sk" +
        // A stamp left from before the work was listed does not belong to this check.
        (gone ? "" : ", youtubeGoneAt"),
      ConditionExpression:
        "itemType = :work AND youtubeVideoId = :video " +
        "AND youtubePrivacyStatus IN (:public, :unlisted) " +
        "AND attribute_not_exists(gsi6pk) " +
        "AND (attribute_not_exists(createdAt) OR createdAt <= :graceEdge)",
      ExpressionAttributeValues: {
        ":private": "private",
        ":at": at,
        ":reason": reason,
        ":hiddenPk": YOUTUBE_HIDDEN_PARTITION,
        ":work": TABLE_ITEM_TYPE.Work,
        ":video": work.youtubeVideoId,
        ":public": "public",
        ":unlisted": "unlisted",
        ":graceEdge": new Date(now.getTime() - YOUTUBE_HIDE_GRACE_MS).toISOString(),
      },
    }));
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

/**
 * Moves a work its owner unpublished (filed under `YOUTUBE_UNPUBLISHED`)
 * to `YOUTUBE_HIDDEN` when YouTube no longer shows its video. Only a work
 * filed under `YOUTUBE_UNPUBLISHED`, past the grace period, changes, so
 * repeating it is harmless. The stored `youtubePrivacyStatus` is not
 * checked: an unpublished work may have been created with a private video,
 * so only the oEmbed "gone" answer matters. The hidden stage then confirms
 * the stamp and removes the work, like any hidden work.
 * [gone]: oEmbed also said the video does not exist (the first such answer).
 */
export async function hideUnpublishedWorkForYoutube(
  work: Pick<WorkItem, "workId" | "youtubeVideoId">,
  reason: YoutubeHiddenReason,
  now = new Date(),
  gone = false,
): Promise<boolean> {
  const at = now.toISOString();
  // Before the move, so the lists' eventually consistent reads cannot show
  // the work once it is hidden (recentHides.ts).
  await markRecentlyHidden([work.workId], now.getTime());
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(work.workId),
      UpdateExpression:
        "SET youtubePrivacyStatus = :private, youtubeHiddenAt = :at, " +
        "youtubeHiddenReason = :reason, gsi6pk = :hiddenPk, gsi6sk = :at" +
        (gone ? ", youtubeGoneAt = :at " : " ") +
        "REMOVE gsi2pk, gsi2sk, gsi3pk, gsi3sk, gsi4pk, gsi4sk",
      ConditionExpression:
        "itemType = :work AND youtubeVideoId = :video " +
        "AND gsi6pk = :unpublishedPk " +
        "AND (attribute_not_exists(createdAt) OR createdAt <= :graceEdge)",
      ExpressionAttributeValues: {
        ":private": "private",
        ":at": at,
        ":reason": reason,
        ":hiddenPk": YOUTUBE_HIDDEN_PARTITION,
        ":unpublishedPk": YOUTUBE_UNPUBLISHED_PARTITION,
        ":work": TABLE_ITEM_TYPE.Work,
        ":video": work.youtubeVideoId,
        ":graceEdge": new Date(now.getTime() - YOUTUBE_HIDE_GRACE_MS).toISOString(),
      },
    }));
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

/**
 * Moves a work waiting for its scheduled release (filed under
 * `SCHEDULED`) to `YOUTUBE_HIDDEN` when YouTube no longer has its video.
 * Only a work still filed under `SCHEDULED`, past the grace period,
 * changes, so repeating it is harmless and a work the release just
 * published (or the owner refiled) is never moved. The stored
 * `youtubePrivacyStatus` is not checked: a scheduled video is private
 * until its release time, so only the oEmbed "gone" answer matters; a
 * private video still waiting for its release is not deleted and stays
 * scheduled. `scheduledPublishAt` goes with the schedule, so the work is
 * no longer shown as awaiting a release that can never happen. The
 * hidden stage then confirms the stamp and removes the work, like any
 * hidden work.
 * [gone]: oEmbed also said the video does not exist (the first such answer).
 */
export async function hideScheduledWorkForYoutube(
  work: Pick<WorkItem, "workId" | "youtubeVideoId">,
  reason: YoutubeHiddenReason,
  now = new Date(),
  gone = false,
): Promise<boolean> {
  const at = now.toISOString();
  // Before the move, so the lists' eventually consistent reads cannot show
  // the work once it is hidden (recentHides.ts).
  await markRecentlyHidden([work.workId], now.getTime());
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(work.workId),
      UpdateExpression:
        "SET youtubePrivacyStatus = :private, youtubeHiddenAt = :at, " +
        "youtubeHiddenReason = :reason, gsi6pk = :hiddenPk, gsi6sk = :at" +
        (gone ? ", youtubeGoneAt = :at " : " ") +
        "REMOVE gsi2pk, gsi2sk, gsi3pk, gsi3sk, gsi4pk, gsi4sk, scheduledPublishAt",
      ConditionExpression:
        "itemType = :work AND youtubeVideoId = :video " +
        "AND gsi6pk = :scheduledPk " +
        "AND (attribute_not_exists(createdAt) OR createdAt <= :graceEdge)",
      ExpressionAttributeValues: {
        ":private": "private",
        ":at": at,
        ":reason": reason,
        ":hiddenPk": YOUTUBE_HIDDEN_PARTITION,
        ":scheduledPk": SCHEDULED_PARTITION,
        ":work": TABLE_ITEM_TYPE.Work,
        ":video": work.youtubeVideoId,
        ":graceEdge": new Date(now.getTime() - YOUTUBE_HIDE_GRACE_MS).toISOString(),
      },
    }));
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

/**
 * Shows a work hidden by this check again once YouTube shows its video.
 * The YouTube state comes back in any case; the listing keys come back only
 * while the owner keeps it published on the Work Plaza. A moderation hide
 * keeps its own flag, so such a work stays out of every public reply.
 * Returns whether it changed.
 */
export async function restoreWorkFromYoutube(
  workId: string,
  status: "public" | "unlisted",
): Promise<boolean> {
  for (let attempt = 0; attempt < 3; attempt++) {
    const current = await ddb.send(new GetCommand({
      TableName: tableName(), Key: Keys.work(workId), ConsistentRead: true,
    }));
    const work = current.Item as WorkItem | undefined;
    if (work?.itemType !== TABLE_ITEM_TYPE.Work || !isHiddenForYoutube(work)) return false;
    const sets = ["youtubePrivacyStatus = :status"];
    const conditions = [
      "itemType = :work", "gsi6pk = :hiddenPk", "youtubePrivacyStatus = :private",
      "isNiarimPublished = :published",
    ];
    const values: Record<string, unknown> = {
      ":status": status,
      ":work": TABLE_ITEM_TYPE.Work,
      ":hiddenPk": YOUTUBE_HIDDEN_PARTITION,
      ":private": "private",
      ":published": work.isNiarimPublished,
    };
    if (work.isNiarimPublished) {
      sets.push(
        "gsi2pk = :bmPk", "gsi2sk = :bm",
        "gsi3pk = :authorPk", "gsi3sk = :postedAt",
        "gsi4pk = :latestPk", "gsi4sk = :postedAt",
      );
      Object.assign(values, {
        ":bmPk": "BOOKMARK_RANKING",
        ":bm": work.bookmarkCount,
        ":authorPk": `AUTHOR#${work.authorId}`,
        ":postedAt": work.postedAt,
        ":latestPk": "LATEST",
      });
      // The ranking score is written from the count read above.
      conditions.push("bookmarkCount = :bm");
    } else {
      // The owner took the work off the plaza while it was hidden: it
      // stays tracked, filed under YOUTUBE_UNPUBLISHED, so the daily check
      // keeps watching its video instead of dropping it from every list.
      sets.push("gsi6pk = :unpublishedPk", "gsi6sk = :postedAt");
      Object.assign(values, {
        ":unpublishedPk": YOUTUBE_UNPUBLISHED_PARTITION,
        ":postedAt": work.postedAt,
      });
    }
    try {
      await ddb.send(new UpdateCommand({
        TableName: tableName(),
        Key: Keys.work(workId),
        UpdateExpression:
          `SET ${sets.join(", ")} ` +
          (work.isNiarimPublished
            ? "REMOVE gsi6pk, gsi6sk, youtubeHiddenAt, youtubeHiddenReason, youtubeGoneAt"
            : "REMOVE youtubeHiddenAt, youtubeHiddenReason, youtubeGoneAt"),
        ConditionExpression: conditions.join(" AND "),
        ExpressionAttributeValues: values,
      }));
      if (work.isNiarimPublished) {
        await noteFeedChanges([{ kind: "work", userId: work.authorId, workId }]);
      }
      return true;
    } catch (error) {
      if (!(error instanceof ConditionalCheckFailedException)) throw error;
    }
  }
  return false;
}

/**
 * Saves a freshly observed made-for-kids flag for one work. Callers only
 * call this when the value differs from what is stored, so a write here
 * always means YouTube reclassified the video (or the flag was never
 * saved). The listing keys are untouched: a kids video stays listed.
 * Returns whether it changed.
 */
export async function refreshMadeForKids(
  workId: string,
  madeForKids: boolean,
): Promise<boolean> {
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(workId),
      UpdateExpression: "SET youtubeMadeForKids = :kids",
      ConditionExpression: "itemType = :work",
      ExpressionAttributeValues: {
        ":kids": madeForKids,
        ":work": TABLE_ITEM_TYPE.Work,
      },
    }));
    // The app's content filters read the flag on the pages that list it.
    await noteFeedChanges([{ kind: "work", workId }]);
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

/**
 * Saves a freshly observed age-restriction flag for one work. Callers only
 * call this when the value differs from what is stored, so a write here
 * always means YouTube applied (or lifted) the restriction after posting
 * (or the flag was never saved). The listing keys are untouched: an
 * age-restricted video stays listed, and the app shows a "Watch on
 * YouTube" button instead of the embedded player.
 * Returns whether it changed.
 */
export async function refreshAgeRestricted(
  workId: string,
  ageRestricted: boolean,
): Promise<boolean> {
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(workId),
      UpdateExpression: "SET youtubeAgeRestricted = :ageRestricted",
      ConditionExpression: "itemType = :work",
      ExpressionAttributeValues: {
        ":ageRestricted": ageRestricted,
        ":work": TABLE_ITEM_TYPE.Work,
      },
    }));
    await noteFeedChanges([{ kind: "work", workId }]);
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

/**
 * Stamps the first "gone" answer on a work this check hid (or, with the
 * "offPlaza" scope, on a work off the plaza). Only a work of the same video
 * in the scope without a stamp changes, so repeating it is harmless.
 */
export async function markYoutubeGone(
  work: Pick<WorkItem, "workId" | "youtubeVideoId">,
  now: Date,
  { scope = "hidden", onConsumed }: YoutubeGoneWriteOptions = {},
): Promise<boolean> {
  const values: Record<string, unknown> = {
    ":at": now.toISOString(),
    ":work": TABLE_ITEM_TYPE.Work,
    ":video": work.youtubeVideoId,
  };
  const condition = "itemType = :work AND youtubeVideoId = :video AND " +
    goneScopeCondition(scope, values) + " AND attribute_not_exists(youtubeGoneAt)";
  try {
    const result = await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(work.workId),
      UpdateExpression: "SET youtubeGoneAt = :at",
      ConditionExpression: condition,
      ExpressionAttributeValues: values,
      ...(onConsumed ? { ReturnConsumedCapacity: "INDEXES" as const } : {}),
    }));
    onConsumed?.(result?.ConsumedCapacity);
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

/**
 * Drops the "gone" stamp: YouTube says the video exists after all. With the
 * "offPlaza" scope, only while the work is off the plaza.
 */
export async function clearYoutubeGone(
  work: Pick<WorkItem, "workId" | "youtubeGoneAt">,
  { scope, onConsumed }: YoutubeGoneWriteOptions = {},
): Promise<boolean> {
  if (!work.youtubeGoneAt) return false;
  const values: Record<string, unknown> = {
    ":work": TABLE_ITEM_TYPE.Work, ":goneAt": work.youtubeGoneAt,
  };
  try {
    const result = await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(work.workId),
      UpdateExpression: "REMOVE youtubeGoneAt",
      ConditionExpression: "itemType = :work AND youtubeGoneAt = :goneAt" +
        (scope === "offPlaza" ? ` AND ${goneScopeCondition(scope, values)}` : ""),
      ExpressionAttributeValues: values,
      ...(onConsumed ? { ReturnConsumedCapacity: "INDEXES" as const } : {}),
    }));
    onConsumed?.(result?.ConsumedCapacity);
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

/** True when a "gone" answer at [now] confirms the one stamped on [work]. */
export function goneLongEnough(work: Pick<WorkItem, "youtubeGoneAt">, now: Date): boolean {
  const first = Date.parse(work.youtubeGoneAt ?? "");
  return Number.isFinite(first) && now.getTime() - first >= YOUTUBE_GONE_CONFIRM_MS;
}

/**
 * Replaces a work whose video YouTube said was gone twice, a day apart, with
 * its ID-only tombstone (the item account erasure leaves) and deletes its
 * detail. The work must still be hidden by this check (or, with the
 * "offPlaza" scope, still off the plaza) with the same video and stamp, so a
 * video that came back, or a second run, changes nothing. The work is
 * already off the plaza; it is marked in lib/recentHides.ts all the same,
 * like every write that takes a work off a list, so whatever defers to the
 * marks (the lists' strong re-reads and their short-lived caches) also
 * drops it.
 */
export async function removeGoneWork(
  work: Pick<WorkItem, "workId" | "youtubeVideoId" | "youtubeGoneAt">,
  now = new Date(),
  { scope = "hidden", onConsumed }: YoutubeGoneWriteOptions = {},
): Promise<boolean> {
  if (!work.youtubeGoneAt) return false;
  const key = Keys.work(work.workId);
  // Before the removal; a failure stops it (the next check retries).
  await markRecentlyHidden([work.workId], now.getTime());
  const values: Record<string, unknown> = {
    ":work": TABLE_ITEM_TYPE.Work,
    ":video": work.youtubeVideoId,
    ":goneAt": work.youtubeGoneAt,
  };
  const condition = "itemType = :work AND youtubeVideoId = :video AND youtubeGoneAt = :goneAt " +
    "AND " + goneScopeCondition(scope, values);
  try {
    const result = await ddb.send(new TransactWriteCommand({
      TransactItems: [
        { Put: {
          TableName: tableName(),
          Item: { ...key, itemType: "WORK_TOMBSTONE", workId: work.workId },
          ConditionExpression: condition,
          ExpressionAttributeValues: values,
        } },
        { Delete: { TableName: tableName(), Key: Keys.workDetail(work.workId) } },
        { Delete: { TableName: tableName(), Key: Keys.repostRankingScore(work.workId) } },
      ],
      ...(onConsumed ? { ReturnConsumedCapacity: "INDEXES" as const } : {}),
    }));
    onConsumed?.(result?.ConsumedCapacity);
    return true;
  } catch (error) {
    if (error instanceof TransactionCanceledException) return false;
    throw error;
  }
}

/** What the playback check tells a viewer about a work this check hid. */
export function hiddenPlaybackStatus(
  work: Pick<WorkItem, "youtubeHiddenReason">,
): "private" | "unavailable" {
  return work.youtubeHiddenReason === "private" ? "private" : "unavailable";
}
