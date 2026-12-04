import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "./dynamo";
import {
  TABLE_ITEM_TYPE,
  type WorkItem,
  type YoutubeHiddenReason,
} from "./types";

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
 *   a deleted video and a private one look the same, so the work is never
 *   called deleted.
 * - "private": YouTube returned the video as private.
 *
 * A missing video counts only when the same answer contains a reference
 * video that is always public: a well-formed reply that has lost its items
 * (an outage, a wrong request) must not hide the whole plaza.
 */

/** GSI6 partition of works hidden by the YouTube status check. */
export const YOUTUBE_HIDDEN_PARTITION = "YOUTUBE_HIDDEN";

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
 */
export async function hideWorkForYoutube(
  work: Pick<WorkItem, "workId" | "youtubeVideoId">,
  reason: YoutubeHiddenReason,
  now = new Date(),
): Promise<boolean> {
  const at = now.toISOString();
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(work.workId),
      UpdateExpression:
        "SET youtubePrivacyStatus = :private, youtubeHiddenAt = :at, " +
        "youtubeHiddenReason = :reason, gsi6pk = :hiddenPk, gsi6sk = :at " +
        "REMOVE gsi2pk, gsi2sk, gsi3pk, gsi3sk, gsi4pk, gsi4sk",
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
    }
    try {
      await ddb.send(new UpdateCommand({
        TableName: tableName(),
        Key: Keys.work(workId),
        UpdateExpression:
          `SET ${sets.join(", ")} ` +
          "REMOVE gsi6pk, gsi6sk, youtubeHiddenAt, youtubeHiddenReason",
        ConditionExpression: conditions.join(" AND "),
        ExpressionAttributeValues: values,
      }));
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
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

/** What the playback check tells a viewer about a work this check hid. */
export function hiddenPlaybackStatus(
  work: Pick<WorkItem, "youtubeHiddenReason">,
): "private" | "unavailable" {
  return work.youtubeHiddenReason === "private" ? "private" : "unavailable";
}
