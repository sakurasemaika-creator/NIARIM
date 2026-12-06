import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { authenticate } from "../../lib/auth";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { feedChangeForListedWork, noteFeedChanges } from "../../lib/feedChanges";
import { markRecentlyHidden } from "../../lib/recentHides";
import { parseJsonObject } from "../../lib/request";
import { ApiError, badRequest, conflict, forbidden, notFound, ok } from "../../lib/response";
import type { WorkItem } from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";
import { getVideoSnippet, type YoutubeVideoSnippet } from "../../lib/youtube";
import {
  YOUTUBE_EDIT_THUMBNAIL_UNITS,
  YOUTUBE_EDIT_UNITS,
  takeYoutubeQuotaOrPause,
} from "../../lib/youtubeQuotaBudget";
import {
  YOUTUBE_HIDDEN_PARTITION,
  YOUTUBE_UNPUBLISHED_PARTITION,
} from "../../lib/youtubeStatus";
import { withAuthor } from "../../lib/authorProfiles";
import { toOwnerWork } from "./userWorks";

/**
 * Changing a posted video's YouTube settings from the app's work management
 * (title, description, visibility, schedule, declarations, thumbnail).
 *
 * The app changes the video itself with the owner's own Google sign-in
 * (`videos.update`, `thumbnails.set`); the server never holds a token that
 * can edit a video. Two routes surround those calls:
 *
 * - `POST /me/works/{id}/youtube-edit` reserves the units the app is about
 *   to spend from the day's shared YouTube quota (the `edit` share,
 *   youtubeQuotaBudget.ts). Refused, it answers 429 `YOUTUBE_CHECK_PAUSED`
 *   and the app does not call YouTube.
 * - `POST /me/works/{id}/youtube-sync` reads the video back with the owner's
 *   token (`videos.list`, 1 unit of the `account` share) and files the work
 *   the way YouTube now shows it, so a change takes effect on the Work
 *   Plaza at once instead of at the next daily status check:
 *   - public/unlisted: on the plaza lists while the owner keeps it
 *     published there, else filed under `YOUTUBE_UNPUBLISHED`. A scheduled
 *     work made visible early is released like the scheduled release does.
 *   - private with a release time: waiting for the scheduled release
 *     (`SCHEDULED`, scheduledRelease.ts publishes it once YouTube does).
 *   - private: off the lists, filed under `YOUTUBE_HIDDEN` (reason
 *     "private"), so the daily check brings it back when the owner makes
 *     the video visible again, even from YouTube Studio.
 *   The owner's token sees the owner's private videos, so the answer is
 *   authoritative: no grace period and no reference video are needed. A
 *   video the token cannot see is reported, never acted on: whether it was
 *   deleted is left to the daily check's two oEmbed answers.
 */

interface ReserveBody {
  /** Whether the edit also sets a new custom thumbnail. */
  thumbnail?: boolean;
}

export async function reserveWorkYoutubeEdit(
  event: APIGatewayProxyEventV2,
  workId: string,
) {
  const caller = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const body = parseJsonObject(event.body) as ReserveBody;
  if (body.thumbnail !== undefined && typeof body.thumbnail !== "boolean") {
    badRequest("thumbnailが不正です", "INVALID_THUMBNAIL_FLAG");
  }
  await readOwnWork(workId, caller.niarimUserId);
  const units = YOUTUBE_EDIT_UNITS + (body.thumbnail ? YOUTUBE_EDIT_THUMBNAIL_UNITS : 0);
  await takeYoutubeQuotaOrPause("edit", units);
  return ok({ reservedUnits: units });
}

export async function syncWorkFromYoutube(
  event: APIGatewayProxyEventV2,
  workId: string,
) {
  const caller = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const body = parseJsonObject(event.body);
  const token = body.youtubeAccessToken;
  if (typeof token !== "string" || token.length === 0 || token.length > 4096) {
    badRequest("YouTubeアクセストークンを指定してください", "INVALID_YOUTUBE_TOKEN");
  }
  const work = await readOwnWork(workId, caller.niarimUserId);

  // videos.list (1 unit) of the accounts' share of the day's YouTube quota.
  await takeYoutubeQuotaOrPause("account");
  let snippet: YoutubeVideoSnippet | null;
  try {
    snippet = await getVideoSnippet(work.youtubeVideoId, token);
  } catch (error) {
    console.warn("youtube-sync: videos.list failed",
      error instanceof Error ? error.name : "unknown");
    throw new ApiError(502, "YouTubeに接続できませんでした", "YOUTUBE_UNAVAILABLE");
  }
  if (!snippet) {
    throw new ApiError(404, "YouTubeで動画が見つかりません", "VIDEO_NOT_FOUND");
  }
  if (snippet.channelId !== work.youtubeChannelId) {
    forbidden("現在のYouTubeアカウントが投稿したチャンネルと一致しません", "CHANNEL_MISMATCH");
  }

  let current = work;
  for (let attempt = 0; attempt < 3; attempt++) {
    const now = new Date();
    const write = planYoutubeSync(current, snippet, now);
    if (!write) return ok({ work: await withAuthor(toOwnerWork(current)) });
    // Taking a listed work off the plaza: mark it first, so the lists'
    // eventually consistent reads cannot show it (recentHides.ts).
    if (write.unlists) await markRecentlyHidden([current.workId], now.getTime());
    try {
      const result = await ddb.send(new UpdateCommand({
        TableName: tableName(),
        Key: Keys.work(current.workId),
        UpdateExpression: [
          write.sets.length ? `SET ${write.sets.join(", ")}` : "",
          write.removes.length ? `REMOVE ${write.removes.join(", ")}` : "",
        ].filter(Boolean).join(" "),
        ConditionExpression: write.conditions.join(" AND "),
        ExpressionAttributeValues: write.values,
        ReturnValues: "ALL_NEW",
      }));
      const updated = result.Attributes as WorkItem;
      await noteFeedChanges([
        ...feedChangeForListedWork(updated),
        ...(write.unlists ? [{ kind: "work" as const, userId: updated.authorId, workId: updated.workId }] : []),
      ]);
      return ok({ work: await withAuthor(toOwnerWork(updated)) });
    } catch (error) {
      if (!(error instanceof ConditionalCheckFailedException)) throw error;
      current = await readOwnWork(workId, caller.niarimUserId);
    }
  }
  conflict("作品が同時に更新されました。もう一度お試しください", "WORK_CHANGED");
}

async function readOwnWork(workId: string, ownerId: string): Promise<WorkItem> {
  if (!/^[a-zA-Z0-9_-]{1,64}$/.test(workId)) notFound("作品が見つかりません");
  const item = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.work(workId), ConsistentRead: true,
  }));
  const work = item.Item as WorkItem | undefined;
  if (work?.itemType !== TABLE_ITEM_TYPE.Work || work.authorId !== ownerId) {
    notFound("作品が見つかりません");
  }
  return work;
}

export interface YoutubeSyncWrite {
  sets: string[];
  removes: string[];
  conditions: string[];
  values: Record<string, unknown>;
  /** The work leaves the plaza lists. */
  unlists: boolean;
}

const LISTING_KEYS = ["gsi2pk", "gsi2sk", "gsi3pk", "gsi3sk", "gsi4pk", "gsi4sk"];

/**
 * The write that files [work] the way [video] (read with the owner's token)
 * shows it, or null when nothing would change. Conditioned on every stored
 * value it was planned from, so a concurrent bookmark, owner edit or status
 * check makes it plan again.
 */
export function planYoutubeSync(
  work: WorkItem,
  video: YoutubeVideoSnippet,
  now: Date,
): YoutubeSyncWrite | null {
  const nowIso = now.toISOString();
  const privacy = video.privacyStatus;
  const visible = privacy === "public" || privacy === "unlisted";
  const scheduleMs = privacy === "private" && video.publishAt
    ? Date.parse(video.publishAt) : Number.NaN;
  const schedule = Number.isFinite(scheduleMs) ? new Date(scheduleMs).toISOString() : undefined;
  const listedBefore = work.gsi4pk !== undefined;
  const listed = visible && work.isNiarimPublished;

  const sets: string[] = [];
  const removes: string[] = [];
  const values: Record<string, unknown> = {};
  const set = (name: string, value: unknown) => {
    const key = `:${name}`;
    sets.push(`${name} = ${key}`);
    values[key] = value;
  };
  let changes = false;
  const setIfDifferent = (name: keyof WorkItem & string, value: unknown) => {
    if (work[name] !== value) {
      changes = true;
      set(name, value);
    }
  };
  const removeIfPresent = (name: keyof WorkItem & string) => {
    if (work[name] !== undefined) {
      changes = true;
      removes.push(name);
    }
  };

  setIfDifferent("youtubePrivacyStatus", privacy);
  if (video.madeForKids !== (work.youtubeMadeForKids ?? false)) {
    changes = true;
    set("youtubeMadeForKids", video.madeForKids);
  }
  if (video.ageRestricted !== (work.youtubeAgeRestricted ?? false)) {
    changes = true;
    set("youtubeAgeRestricted", video.ageRestricted);
  }
  if (video.thumbnailUrl && video.thumbnailUrl !== work.thumbnailUrl) {
    changes = true;
    set("thumbnailUrl", video.thumbnailUrl);
  }
  // The owner's token sees the video, so it exists: no "gone" stamp stays.
  removeIfPresent("youtubeGoneAt");

  let postedAt = work.postedAt;
  if (visible) {
    // A scheduled work YouTube shows now: released, like scheduledRelease.ts
    // does, at its release time, or now when the owner released it early.
    if (work.gsi6pk === "SCHEDULED" && work.scheduledPublishAt) {
      const due = Date.parse(work.scheduledPublishAt);
      postedAt = Number.isFinite(due) && due <= now.getTime() ? work.scheduledPublishAt : nowIso;
      changes = true;
      set("postedAt", postedAt);
      set("gsi3AllSk", postedAt);
      if (privacy === "public") set("scheduledReleaseConfirmedAt", nowIso);
      if (!(Number.isFinite(due) && due <= now.getTime())) removes.push("scheduledPublishAt");
    } else {
      removeIfPresent("scheduledPublishAt");
    }
    removeIfPresent("youtubeHiddenAt");
    removeIfPresent("youtubeHiddenReason");
    if (listed) {
      const keys: Record<string, unknown> = {
        gsi2pk: "BOOKMARK_RANKING", gsi2sk: work.bookmarkCount,
        gsi3pk: `AUTHOR#${work.authorId}`, gsi3sk: postedAt,
        gsi4pk: "LATEST", gsi4sk: postedAt,
      };
      for (const [name, value] of Object.entries(keys)) {
        if ((work as unknown as Record<string, unknown>)[name] !== value) {
          changes = true;
          set(name, value);
        }
      }
      removeIfPresent("gsi6pk");
      removeIfPresent("gsi6sk");
    } else {
      for (const name of LISTING_KEYS) removeIfPresent(name as keyof WorkItem & string);
      if (work.gsi6pk !== YOUTUBE_UNPUBLISHED_PARTITION) {
        changes = true;
        set("gsi6pk", YOUTUBE_UNPUBLISHED_PARTITION);
        set("gsi6sk", postedAt);
      }
    }
  } else if (schedule) {
    // Waiting for YouTube's scheduled release (scheduledRelease.ts checks it
    // from the release time on).
    setIfDifferent("scheduledPublishAt", schedule);
    for (const name of LISTING_KEYS) removeIfPresent(name as keyof WorkItem & string);
    removeIfPresent("youtubeHiddenAt");
    removeIfPresent("youtubeHiddenReason");
    if (work.gsi6pk !== "SCHEDULED" || work.gsi6sk !== schedule) {
      changes = true;
      set("gsi6pk", "SCHEDULED");
      set("gsi6sk", schedule);
    }
  } else {
    // Private: hidden like the status check hides a private video, so the
    // daily check shows it again once YouTube does.
    removeIfPresent("scheduledPublishAt");
    for (const name of LISTING_KEYS) removeIfPresent(name as keyof WorkItem & string);
    if (work.gsi6pk !== YOUTUBE_HIDDEN_PARTITION || work.youtubeHiddenReason !== "private") {
      changes = true;
      set("gsi6pk", YOUTUBE_HIDDEN_PARTITION);
      set("gsi6sk", nowIso);
      set("youtubeHiddenReason", "private");
      set("youtubeHiddenAt", nowIso);
    }
  }
  if (!changes) return null;

  // Planned from these values: any concurrent change plans again.
  const conditions = ["itemType = :workType", "authorId = :authorId",
    "youtubePrivacyStatus = :wasPrivacy", "isNiarimPublished = :wasPublished",
    "bookmarkCount = :wasBookmarks"];
  values[":workType"] = TABLE_ITEM_TYPE.Work;
  values[":authorId"] = work.authorId;
  values[":wasPrivacy"] = work.youtubePrivacyStatus;
  values[":wasPublished"] = work.isNiarimPublished;
  values[":wasBookmarks"] = work.bookmarkCount;
  const same = (name: string, value: unknown) => {
    if (value === undefined) {
      conditions.push(`attribute_not_exists(${name})`);
    } else {
      conditions.push(`${name} = :was_${name}`);
      values[`:was_${name}`] = value;
    }
  };
  same("gsi6pk", work.gsi6pk);
  same("scheduledPublishAt", work.scheduledPublishAt);

  return { sets, removes, conditions, values, unlists: listedBefore && !listed };
}
