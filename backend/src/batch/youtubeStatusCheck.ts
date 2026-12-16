import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { GetCommand, PutCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "../lib/dynamo";
import { jstDay } from "../lib/moderation";
import { takeYoutubeQuota, youtubeQuotaAllows } from "../lib/youtubeQuotaBudget";
import { youtubeApiKey } from "../lib/youtubeApiKey";
import { queryPlazaIndex } from "../lib/plazaIndexes";
import { TABLE_ITEM_TYPE, type WorkItem } from "../lib/types";
import {
  SCHEDULED_PARTITION,
  YOUTUBE_HIDDEN_PARTITION,
  YOUTUBE_UNPUBLISHED_PARTITION,
  MAX_WORK_IDS_PER_STATUS_REQUEST,
  clearYoutubeGone,
  fetchYoutubeStatuses,
  goneLongEnough,
  hideScheduledWorkForYoutube,
  hideUnpublishedWorkForYoutube,
  hideWorkForYoutube,
  isHiddenForYoutube,
  isYoutubeVideoId,
  markYoutubeGone,
  pastYoutubeHideGrace,
  refreshAgeRestricted,
  refreshMadeForKids,
  removeGoneWork,
  restoreWorkFromYoutube,
  youtubeVerdict,
  youtubeVideoExistence,
  type YoutubeExistence,
} from "../lib/youtubeStatus";

/**
 * Daily YouTube status check of the Work Plaza.
 *
 * Once per JST day, from 04:00, a pass walks four lists one page per minute
 * tick (49 works per page, one `videos.list?part=status,contentDetails`
 * call = 1 quota unit per page):
 * 1. "hidden": works this check hid earlier (GSI6 `YOUTUBE_HIDDEN`). A work
 *    whose video YouTube shows again (public/unlisted) comes back.
 * 2. "plaza": every plaza-listed work (GSI4 `LATEST`). A work whose video
 *    YouTube no longer shows (missing, or private) is hidden. An
 *    age-restricted video is NOT hidden: it stays listed, and the app shows
 *    a "Watch on YouTube" button instead of the embedded player. Only
 *    its flag is refreshed.
 * 3. "unpublished": works their owner unpublished (GSI6
 *    `YOUTUBE_UNPUBLISHED`). Only a video YouTube deleted moves one: it is
 *    filed under `YOUTUBE_HIDDEN` with a first "gone" stamp, and the
 *    "hidden" stage removes it. A private video is not deleted, so the
 *    record stays.
 * 4. "scheduled": works waiting for their scheduled release (GSI6
 *    `SCHEDULED`). Their videos are private until the release time, which
 *    is not deleted, so only a deleted video moves one, exactly as in the
 *    "unpublished" stage: filed under `YOUTUBE_HIDDEN` with a first
 *    "gone" stamp, off the schedule, and the "hidden" stage removes it.
 *    Without this stage a deleted video would leave the work scheduled
 *    forever, retried by the release and seen by no periodic check.
 * Only statuses and the age-restriction flag are read; view counts and
 * statistics are never requested.
 *
 * A video missing from `videos.list` is also asked of YouTube's oEmbed
 * endpoint (no quota; all of a page's questions within 8 seconds): a video
 * gone from YouTube twice, at least 24 hours apart, removes the work from
 * NIARIM (ID-only tombstone, see youtubeStatus.ts). The "plaza" stage stamps
 * the first answer when it hides a work; the "hidden" stage stamps, confirms
 * or clears it; the "unpublished" and "scheduled" stages move a gone work
 * to "hidden" with its first stamp. A question oEmbed did not answer is
 * asked again the next day.
 *
 * Nothing changes on a failed answer: an HTTP, network or format error, or
 * a reply without the reference video while a work is missing from it,
 * keeps the page and retries it later. After repeated failures the pass
 * stops and the next day's pass starts over.
 *
 * Progress lives in one item (Keys.youtubeStatusCheck), replaced with a
 * revision check so overlapping ticks cannot both move the cursor.
 */

export const YOUTUBE_STATUS_PASS_START_HOUR_JST = 4;
export const YOUTUBE_STATUS_RETRY_MS = 15 * 60_000;
export const YOUTUBE_STATUS_MAX_PAGE_FAILURES = 4;

type Stage = "hidden" | "plaza" | "unpublished" | "scheduled" | "done";

export interface YoutubeStatusCheckState {
  itemType: typeof TABLE_ITEM_TYPE.BatchState;
  pk: string;
  sk: string;
  revision: number;
  /** JST day (yyyymmdd) the latest pass started. */
  passDay?: string;
  stage: Stage;
  pageKey?: Record<string, unknown>;
  passStartedAt?: string;
  passCompletedAt?: string;
  /** Set when a pass stopped on repeated failures. */
  passStoppedAt?: string;
  retryAt?: string;
  failures: number;
  checkedWorks: number;
  hiddenWorks: number;
  restoredWorks: number;
  /** Works stamped with a first "gone" answer. */
  goneMarked?: number;
  /** Stamps cleared because YouTube says the video exists. */
  goneCleared?: number;
  /** Works replaced by their tombstone (video gone twice, a day apart). */
  removedWorks?: number;
  lastError?: string;
}

export type YoutubeStatusStepOutcome =
  | "disabled" | "idle" | "waiting" | "checked" | "retry" | "stopped" | "conflict"
  /** The day's YouTube quota has no room for the sync; nothing was saved. */
  | "quota";

export async function runYoutubeStatusCheckStep(
  now = new Date(),
  // Tests pass a key directly; production resolves it from SSM.
  apiKey?: string,
): Promise<YoutubeStatusStepOutcome> {
  apiKey ??= await youtubeApiKey();
  if (!apiKey || apiKey === "REPLACE_ME") return "disabled";
  const loaded = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.youtubeStatusCheck(), ConsistentRead: true,
  }));
  const saved = loaded.Item as YoutubeStatusCheckState | undefined;
  if (saved?.retryAt && Date.parse(saved.retryAt) > now.getTime()) return "waiting";

  let state: YoutubeStatusCheckState;
  if (saved && (saved.stage === "hidden" || saved.stage === "plaza" ||
      saved.stage === "unpublished" || saved.stage === "scheduled")) {
    state = { ...saved };
  } else {
    const today = jstDay(now);
    const hour = (now.getUTCHours() + 9) % 24;
    if (saved?.passDay === today || hour < YOUTUBE_STATUS_PASS_START_HOUR_JST) return "idle";
    state = {
      ...Keys.youtubeStatusCheck(),
      itemType: TABLE_ITEM_TYPE.BatchState,
      revision: saved?.revision ?? 0,
      passDay: today,
      stage: "hidden",
      passStartedAt: now.toISOString(),
      failures: 0,
      checkedWorks: 0,
      hiddenWorks: 0,
      restoredWorks: 0,
      goneMarked: 0,
      goneCleared: 0,
      removedWorks: 0,
    };
  }
  delete state.retryAt;
  // The day's YouTube quota (youtubeQuotaBudget.ts) has no room for the
  // sync: nothing is saved, and a later tick (after Pacific midnight at the
  // latest) carries on from the same page.
  if (!await youtubeQuotaAllows("system", 1, now)) return "quota";

  const pageInput = {
    ScanIndexForward: true,
    Limit: MAX_WORK_IDS_PER_STATUS_REQUEST,
    ...(state.pageKey ? { ExclusiveStartKey: state.pageKey } : {}),
  };
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const page: { Items?: Record<string, any>[]; LastEvaluatedKey?: Record<string, unknown> } =
    state.stage === "hidden" || state.stage === "unpublished" || state.stage === "scheduled"
      ? await ddb.send(new QueryCommand({
        ...pageInput,
        TableName: tableName(),
        IndexName: "GSI6Scheduled",
        KeyConditionExpression: "gsi6pk = :pk",
        ExpressionAttributeValues: {
          ":pk": state.stage === "hidden" ? YOUTUBE_HIDDEN_PARTITION
            : state.stage === "unpublished" ? YOUTUBE_UNPUBLISHED_PARTITION
            : SCHEDULED_PARTITION,
        },
      }))
      // The latest index carries the video id, privacy and creation time.
      : await queryPlazaIndex("latest", {
        ...pageInput,
        KeyConditionExpression: "gsi4pk = :pk",
        ExpressionAttributeValues: { ":pk": "LATEST" },
      }).then((reply) => ({ Items: reply.items, LastEvaluatedKey: reply.lastEvaluatedKey }));
  const works = (page.Items ?? []).filter((item) =>
    item.itemType === TABLE_ITEM_TYPE.Work && isYoutubeVideoId(item.youtubeVideoId) &&
    (state.stage === "hidden"
      ? isHiddenForYoutube(item as WorkItem)
      : state.stage === "unpublished" || state.stage === "scheduled"
        // Neither is plaza-listed; the stored privacy may be "private"
        // (created with a private video, or still waiting for its
        // scheduled release), so the video's deletion, not the stored
        // status, decides.
        ? item.gsi4pk == null
        : item.youtubePrivacyStatus === "public" || item.youtubePrivacyStatus === "unlisted"),
  ) as WorkItem[];

  if (works.length) {
    if (!await takeYoutubeQuota("system", 1, now)) return "quota";
    try {
      const answer = await fetchYoutubeStatuses(
        works.map((work) => work.youtubeVideoId), apiKey,
      );
      if (state.stage === "plaza" && !answer.trusted &&
          works.some((work) => !answer.statuses.has(work.youtubeVideoId))) {
        throw new Error("YouTube status reply lacks the reference video");
      }
      const verdicts = works.map((work) => youtubeVerdict(work.youtubeVideoId, answer));
      // Whether the videos missing from videos.list still exist on YouTube.
      const existence = await youtubeVideoExistence(works
        .filter((work, i) => verdicts[i].kind === "unavailable" &&
          (state.stage === "hidden" || pastYoutubeHideGrace(work, now)))
        .map((work) => work.youtubeVideoId));
      const exists = (work: WorkItem): YoutubeExistence =>
        existence.get(work.youtubeVideoId) ?? "unknown";
      for (const [i, work] of works.entries()) {
        const verdict = verdicts[i];
        if (state.stage === "hidden") {
          if (verdict.kind === "visible") {
            if (await restoreWorkFromYoutube(work.workId, verdict.status)) state.restoredWorks++;
          } else if (verdict.kind === "unavailable" && exists(work) === "gone") {
            if (!work.youtubeGoneAt) {
              if (await markYoutubeGone(work, now)) count(state, "goneMarked");
            } else if (goneLongEnough(work, now) && await removeGoneWork(work, now)) {
              count(state, "removedWorks");
            }
          } else if (verdict.kind === "private" ||
              (verdict.kind === "unavailable" && exists(work) === "exists")) {
            if (await clearYoutubeGone(work)) count(state, "goneCleared");
          }
        } else if (state.stage === "unpublished" || state.stage === "scheduled") {
          // Only a deleted video removes an unpublished or scheduled
          // work: a private video is not deleted (a scheduled video is
          // private until its release time), and the work is already off
          // the plaza. The move stamps the first "gone" answer; the
          // hidden stage confirms it and removes the work.
          if (verdict.kind === "unavailable" && exists(work) === "gone" &&
              pastYoutubeHideGrace(work, now)) {
            const hide = state.stage === "scheduled"
              ? hideScheduledWorkForYoutube : hideUnpublishedWorkForYoutube;
            if (await hide(work, "unavailable", now, true)) {
              count(state, "goneMarked");
            }
          }
        } else if ((verdict.kind === "private" || verdict.kind === "unavailable") &&
            pastYoutubeHideGrace(work, now)) {
          const gone = verdict.kind === "unavailable" && exists(work) === "gone";
          if (await hideWorkForYoutube(work, verdict.kind, now, gone)) {
            state.hiddenWorks++;
            if (gone) count(state, "goneMarked");
          }
        }
        // キッズ向けの判定も同じ呼び出しで取り直す。YouTube側で後から
        // 「子ども向け」に変わることがある。変わったときだけ書く。
        // 書き込みの失敗はこのページの判定に影響させない。
        if (answer.statuses.has(work.youtubeVideoId)) {
          const madeForKids = answer.madeForKids.has(work.youtubeVideoId);
          if (madeForKids !== (work.youtubeMadeForKids ?? false)) {
            try {
              await refreshMadeForKids(work.workId, madeForKids);
            } catch (error) {
              console.warn("YouTube made-for-kids refresh failed",
                error instanceof Error ? error.name : "unknown");
            }
          }
          // 年齢制限の判定も同じ呼び出しで取り直す。投稿後に YouTube が
          // 制限を付けた作品は隠さず、旗だけ取り直す（アプリは「YouTube
          // で見る」ボタンを出す）。変わったときだけ書く。
          const ageRestricted = answer.ageRestricted.has(work.youtubeVideoId);
          if (ageRestricted !== (work.youtubeAgeRestricted ?? false)) {
            try {
              await refreshAgeRestricted(work.workId, ageRestricted);
            } catch (error) {
              console.warn("YouTube age-restricted refresh failed",
                error instanceof Error ? error.name : "unknown");
            }
          }
        }
      }
      state.checkedWorks += works.length;
    } catch (error) {
      return await failPage(state, now, error);
    }
  }

  state.failures = 0;
  delete state.lastError;
  advance(state, page.LastEvaluatedKey, now);
  if (!await save(state)) return "conflict";
  if (state.stage === "done") {
    console.log("YouTube status check finished", JSON.stringify({
      passDay: state.passDay,
      checkedWorks: state.checkedWorks,
      hiddenWorks: state.hiddenWorks,
      restoredWorks: state.restoredWorks,
      goneMarked: state.goneMarked ?? 0,
      goneCleared: state.goneCleared ?? 0,
      removedWorks: state.removedWorks ?? 0,
    }));
  }
  return "checked";
}

function count(
  state: YoutubeStatusCheckState,
  name: "goneMarked" | "goneCleared" | "removedWorks",
): void {
  state[name] = (state[name] ?? 0) + 1;
}

function advance(
  state: YoutubeStatusCheckState,
  nextKey: Record<string, unknown> | undefined,
  now: Date,
): void {
  if (nextKey) {
    state.pageKey = nextKey;
    return;
  }
  delete state.pageKey;
  if (state.stage === "hidden") {
    state.stage = "plaza";
  } else if (state.stage === "plaza") {
    state.stage = "unpublished";
  } else if (state.stage === "unpublished") {
    state.stage = "scheduled";
  } else {
    state.stage = "done";
    state.passCompletedAt = now.toISOString();
  }
}

async function failPage(
  state: YoutubeStatusCheckState,
  now: Date,
  error: unknown,
): Promise<YoutubeStatusStepOutcome> {
  const message = error instanceof Error ? error.message : String(error);
  state.failures++;
  state.lastError = message.slice(0, 300);
  if (state.failures >= YOUTUBE_STATUS_MAX_PAGE_FAILURES) {
    // Stop the pass rather than skip works; the next JST day starts over.
    console.error("YouTube status check stopped for today", state.lastError);
    state.stage = "done";
    state.failures = 0;
    state.passStoppedAt = now.toISOString();
    delete state.pageKey;
    return await save(state) ? "stopped" : "conflict";
  }
  console.warn("YouTube status check will retry", state.lastError);
  state.retryAt = new Date(now.getTime() + YOUTUBE_STATUS_RETRY_MS).toISOString();
  return await save(state) ? "retry" : "conflict";
}

async function save(state: YoutubeStatusCheckState): Promise<boolean> {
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
