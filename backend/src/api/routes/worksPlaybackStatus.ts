import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { blockedReadAccess } from "./blocks";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { TABLE_ITEM_TYPE, type WorkItem, type YoutubeHiddenReason } from "../../lib/types";
import { ok } from "../../lib/response";
import { YoutubeQuotaUsedUp, takeYoutubeQuota } from "../../lib/youtubeQuotaBudget";
import {
  fetchYoutubeStatuses,
  hiddenPlaybackStatus,
  hideWorkForYoutube,
  isHiddenForYoutube,
  pastYoutubeHideGrace,
  restoreWorkFromYoutube,
  youtubeVerdict,
  type YoutubeStatusAnswer,
  type YoutubeVerdict,
} from "../../lib/youtubeStatus";
import { noteFeedChanges } from "../../lib/feedChanges";
import { youtubeApiKey } from "../../lib/youtubeApiKey";

/**
 * Cheap, metadata-free preflight before opening a video. Public YouTube API
 * cannot reliably distinguish a deleted video from a private one: when the
 * ID disappears from videos.list, say unavailable rather than guessing.
 * Network/quota failures are unknown, NEVER "deleted".
 *
 * A definite answer also updates the work the same way the daily YouTube
 * status check does: a plaza work whose video YouTube no longer shows is
 * hidden at once, and a work that check hid comes back once YouTube shows
 * the video again. Both writes are conditional and repeat harmlessly.
 *
 * 開くたびの統計更新もここで行う。すでに呼んでいる `videos.list` の1回の
 * 呼び出しに `part=statistics` を追加するだけなので、追加の YouTube API
 * 枠は使わない（同じリクエストで1ユニット）。観測できた再生回数・
 * 高評価数・コメント数を保存し、`lastFetchedAt` を更新する。これが YouTube API
 * 開発者ポリシー III.E.4（30日以内の取り直し）の主経路で、29日掃引は
 * 誰にも開かれなかった作品の受け皿である。
 * 保存は再生可否の判定に影響しない。保存に失敗しても "available" は
 * そのまま返し、次回開かれたときか掃引で取り直す.
 */
export async function getPlaybackStatus(workId: string, event?: APIGatewayProxyEventV2) {
  if (!/^[a-zA-Z0-9_-]{1,64}$/.test(workId)) {
    return ok({ status: "unavailable" });
  }
  const result = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.work(workId), ConsistentRead: true,
  }));
  const raw = result.Item;
  if (raw?.itemType === "WORK_TOMBSTONE") {
    return ok({ status: "deleted" });
  }
  if (raw?.itemType !== TABLE_ITEM_TYPE.Work) {
    return ok({ status: "unavailable" });
  }
  const work = raw as WorkItem;
  const access = event ? await blockedReadAccess(event, work.authorId) : "open";
  if (access === "refused") return ok({ status: "unavailable" });
  // A viewer reading a work by an author they blocked is told so.
  const reply = (body: { status: string } & Record<string, unknown>) =>
    ok(access === "readOnly" ? { ...body, authorBlockedByViewer: true } : body);
  if (work.youtubePrivacyStatus === "deleted") return reply({ status: "deleted" });
  if (work.moderationHidden || !work.isNiarimPublished) return reply({ status: "private" });
  const hiddenByCheck = isHiddenForYoutube(work);
  if (work.youtubePrivacyStatus === "private" && !hiddenByCheck) {
    return reply({ status: "private" });
  }

  // A stale cached 'public' flag is insufficient: check YouTube on opening,
  // so removals between ranking fetches do not lead into a player error.
  const apiKey = await youtubeApiKey();
  if (!apiKey) {
    return reply({ status: hiddenByCheck ? hiddenPlaybackStatus(work) : "unknown" });
  }
  let verdict: YoutubeVerdict;
  let answer: YoutubeStatusAnswer;
  let answerFetchedAt: string;
  try {
    const cached = await cachedYoutubeAnswer(work.youtubeVideoId, apiKey);
    answer = cached.answer;
    answerFetchedAt = cached.fetchedAt;
    verdict = youtubeVerdict(work.youtubeVideoId, answer);
  } catch {
    return reply({ status: hiddenByCheck ? hiddenPlaybackStatus(work) : "unknown" });
  }

  // 開くたびの統計更新（再生可否の判定とは独立。public/unlisted のときだけ）。
  // 取り直した数を画面にもすぐ返す。保存しなかった場合（最近取り直した
  // ばかり）でも、画面が持っている古い数を新しい数で置き換え
  // られる。取れなかった項目はキーを出さない（画面は前回の数を表示した
  // ままにし、一度も取れていないときだけ「取得中」）。
  // キッズ向けの判定も同じ呼び出しで取り直す。画面へは true のときだけ
  // 返す（false は一覧の値と同じで、無いときは false 扱い）。
  // 年齢制限の判定も同じ呼び出しで取り直す。投稿後に YouTube が制限を
  // 付けた作品は広場に残し、画面へ true を返す（アプリは埋め込みの代わり
  // に「YouTubeで見る」ボタンを出す）。
  let freshCounts: { viewCount?: number; likeCount?: number; commentCount?: number } = {};
  let freshMadeForKids = false;
  let freshAgeRestricted = false;
  if (verdict.kind === "visible") {
    const stats = answer.statistics?.get(work.youtubeVideoId);
    const answerIsNewer = isObservationNewer(work.lastFetchedAt, answerFetchedAt);
    freshMadeForKids = answer.madeForKids.has(work.youtubeVideoId);
    freshAgeRestricted = answer.ageRestricted.has(work.youtubeVideoId);
    if (answerIsNewer) {
      await refreshCountsOnOpen(
        work, stats, freshMadeForKids, freshAgeRestricted, answerFetchedAt,
      );
    }
    // A different warm Lambda may already have saved a newer YouTube answer.
    // Never let this instance's five-minute cache roll shared counts back.
    const viewCount = answerIsNewer
      ? parseCount(stats?.viewCount)
      : parseCount(work.viewCount);
    const likeCount = answerIsNewer
      ? parseCount(stats?.likeCount)
      : parseCount(work.likeCount);
    const commentCount = answerIsNewer
      ? parseCount(stats?.commentCount)
      : parseCount(work.commentCount);
    freshCounts = {
      ...(viewCount !== undefined ? { viewCount } : {}),
      ...(likeCount !== undefined ? { likeCount } : {}),
      ...(commentCount !== undefined ? { commentCount } : {}),
    };
  }

  if (hiddenByCheck) {
    if (verdict.kind === "visible" &&
        await settle(() => restoreWorkFromYoutube(work.workId, verdict.status))) {
      return reply({
        status: verdict.embeddable ? "available" : "unavailable",
        ...(verdict.embeddable ? freshCounts : {}),
        ...(verdict.embeddable && freshMadeForKids ? { youtubeMadeForKids: true } : {}),
        ...(verdict.embeddable && freshAgeRestricted ? { youtubeAgeRestricted: true } : {}),
      });
    }
    return reply({ status: hiddenPlaybackStatus(work) });
  }
  switch (verdict.kind) {
    case "visible":
      // Embedding-disabled videos are still shown on YouTube, yet the
      // embedded player fails with error 101: unplayable here, not hidden.
      return reply({
        status: verdict.embeddable ? "available" : "unavailable",
        ...(verdict.embeddable ? freshCounts : {}),
        ...(verdict.embeddable && freshMadeForKids ? { youtubeMadeForKids: true } : {}),
        ...(verdict.embeddable && freshAgeRestricted ? { youtubeAgeRestricted: true } : {}),
      });
    case "private":
      await hideOnAnswer(work, "private");
      return reply({ status: "private" });
    case "unavailable":
      await hideOnAnswer(work, "unavailable");
      return reply({ status: "unavailable" });
    case "missing":
      // Not trusted enough to hide anything, but the player would fail.
      return reply({ status: "unavailable" });
    default:
      return reply({ status: "unknown" });
  }
}

/**
 * YouTube's answer for one video, kept for five minutes in this Lambda
 * instance's memory (no DynamoDB) and shared by every open of that video in
 * the meantime, including opens that arrive while the request is still out.
 *
 * Opening a work is anonymous, so the per-account limits do not cover it,
 * and without this every open spent one unit of the YouTube API quota:
 * a flood of opens of one popular work could use up the day's quota, after
 * which no work's playback status or counts could be checked. With the
 * cache one video costs at most 12 units an hour per warm instance (288 a
 * day), however often it is opened.
 *
 * Five minutes is short next to the other freshness the plaza relies on:
 * the daily YouTube status check, the 24-hour refresh of the stored counts
 * and YouTube's own delay in public counts. A video its owner makes private
 * on YouTube can still be reported playable for up to five minutes (the
 * player then shows YouTube's own error), as it already could between the
 * check and the player loading. Changes made in NIARIM (unpublishing,
 * moderation, deletion) are read from the table before the cache, so they
 * apply at once. Failures are not kept, so the next open asks again.
 */
export const PLAYBACK_STATUS_CACHE_MS = 5 * 60_000;
const MAX_CACHED_PLAYBACK_ANSWERS = 2_000;
const answerCache = new Map<string, {
  expiresAtMs: number;
  result: Promise<{ answer: YoutubeStatusAnswer; fetchedAt: string }>;
}>();

/** One videos.list call (status + statistics) within the viewers' quota. */
async function askYoutube(
  videoId: string, apiKey: string,
): Promise<YoutubeStatusAnswer> {
  if (!await takeYoutubeQuota("viewer")) throw new YoutubeQuotaUsedUp();
  return fetchYoutubeStatuses([videoId], apiKey, 10_000, true);
}

function cachedYoutubeAnswer(videoId: string, apiKey: string): Promise<{
  answer: YoutubeStatusAnswer;
  fetchedAt: string;
}> {
  const now = Date.now();
  const cached = answerCache.get(videoId);
  if (cached && cached.expiresAtMs > now && cached.expiresAtMs - now <= PLAYBACK_STATUS_CACHE_MS) {
    return cached.result;
  }
  answerCache.delete(videoId);
  // Timestamp the completed observation and keep it with the cached answer.
  // Another Lambda may fetch and save a newer answer while this instance still
  // holds its five-minute cache.
  const result = askYoutube(videoId, apiKey).then((answer) => ({
    answer,
    fetchedAt: new Date().toISOString(),
  }));
  const entry = { expiresAtMs: now + PLAYBACK_STATUS_CACHE_MS, result };
  answerCache.set(videoId, entry);
  if (answerCache.size > MAX_CACHED_PLAYBACK_ANSWERS) {
    const oldest = answerCache.keys().next().value;
    if (oldest !== undefined) answerCache.delete(oldest);
  }
  result.catch(() => {
    if (answerCache.get(videoId) === entry) answerCache.delete(videoId);
  });
  return result;
}
/** Test support: forgets every cached YouTube answer. */
export function clearPlaybackStatusCacheForTest(): void {
  answerCache.clear();
}

async function hideOnAnswer(work: WorkItem, reason: YoutubeHiddenReason): Promise<void> {
  if (!pastYoutubeHideGrace(work, new Date())) return;
  await settle(() => hideWorkForYoutube(work, reason));
}

/** The viewer's answer never depends on whether the follow-up write worked. */
async function settle(write: () => Promise<boolean>): Promise<boolean> {
  try {
    return await write();
  } catch (error) {
    console.error("playback-status: YouTube visibility write failed",
      error instanceof Error ? error.name : "unknown");
    return false;
  }
}

/**
 * A cached YouTube answer may be older than a value another Lambda has saved.
 * Only observations newer than the stored lastFetchedAt may replace shared counts.
 */
function isObservationNewer(
  lastFetchedAt: string | undefined,
  observedAt: string,
): boolean {
  const observedMs = Date.parse(observedAt);
  if (!Number.isFinite(observedMs)) return false;
  if (lastFetchedAt === undefined) return true;
  const storedMs = Date.parse(lastFetchedAt);
  return !Number.isFinite(storedMs) || observedMs >= storedMs;
}

/**
 * Open-time statistics:
 * - changed counts are saved immediately;
 * - missing stored counts are filled immediately;
 * - unchanged counts only refresh lastFetchedAt once per 24 hours;
 * - absent YouTube fields are not treated as changes.
 *
 * lastFetchedAt records when YouTube answered, not when the DB write happened.
 * A monotonic condition lets newer observations win and prevents an old
 * five-minute cache from rolling shared counts back.
 */
async function refreshCountsOnOpen(
  work: WorkItem,
  statistics: { viewCount?: string; likeCount?: string; commentCount?: string } | undefined,
  madeForKids: boolean,
  ageRestricted: boolean,
  observedAt: string,
): Promise<void> {
  if (!isObservationNewer(work.lastFetchedAt, observedAt)) return;
  const viewCount = parseCount(statistics?.viewCount);
  const likeCount = parseCount(statistics?.likeCount);
  const commentCount = parseCount(statistics?.commentCount);
  const kidsChanged = madeForKids !== (work.youtubeMadeForKids ?? false);
  const ageChanged = ageRestricted !== (work.youtubeAgeRestricted ?? false);
  const returned =
    viewCount !== undefined || likeCount !== undefined || commentCount !== undefined;
  if (!returned && !kidsChanged && !ageChanged) return;

  const observedMs = Date.parse(observedAt);
  const storedMs = work.lastFetchedAt ? Date.parse(work.lastFetchedAt) : NaN;
  const ageMs = Number.isFinite(storedMs)
    ? observedMs - storedMs
    : Number.POSITIVE_INFINITY;
  const observed: [number | undefined, number | undefined][] = [
    [viewCount, work.viewCount], [likeCount, work.likeCount], [commentCount, work.commentCount],
  ];
  const filled = observed.some(([fresh, stored]) => fresh !== undefined && stored === undefined);
  const changed = observed.some(([fresh, stored]) => fresh !== undefined && stored !== undefined && fresh !== stored);
  const removed = returned && observed.some(([fresh, stored]) => fresh === undefined && stored !== undefined);
  const refreshClock = returned && ageMs >= 24 * 60 * 60 * 1000;
  if (!filled && !changed && !removed && !refreshClock && !kidsChanged && !ageChanged) return;

  // lastFetchedAt is the source-observation time. Do not advance it to the
  // write time, which could make an older cached answer appear newer.
  const setParts: string[] = [];
  const removeParts: string[] = [];
  const values: Record<string, unknown> = {
    ":type": TABLE_ITEM_TYPE.Work,
  };
  if (returned) {
    values[":observedAt"] = observedAt;
    setParts.push("lastFetchedAt = :observedAt");
    const counts: [string, string, number | undefined, number | undefined][] = [
      ["viewCount", ":views", viewCount, work.viewCount],
      ["likeCount", ":likes", likeCount, work.likeCount],
      ["commentCount", ":comments", commentCount, work.commentCount],
    ];
    for (const [field, name, fresh, stored] of counts) {
      if (fresh !== undefined && fresh !== stored) {
        setParts.push(field + " = " + name);
        values[name] = fresh;
      } else if (fresh === undefined && stored !== undefined) {
        removeParts.push(field);
      }
    }
  }
  if (kidsChanged) {
    setParts.push("youtubeMadeForKids = :kids");
    values[":kids"] = madeForKids;
  }
  if (ageChanged) {
    setParts.push("youtubeAgeRestricted = :ageRestricted");
    values[":ageRestricted"] = ageRestricted;
  }

  const seen = typeof work.lastFetchedAt === "string" ? work.lastFetchedAt : undefined;
  if (seen !== undefined) values[":seen"] = seen;
  const condition = returned
    ? "itemType = :type AND (attribute_not_exists(lastFetchedAt) OR lastFetchedAt <= :observedAt)"
    : seen !== undefined
      ? "itemType = :type AND lastFetchedAt = :seen"
      : "itemType = :type AND attribute_not_exists(lastFetchedAt)";
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(work.workId),
      UpdateExpression: "SET " + setParts.join(", ") +
        (removeParts.length ? " REMOVE " + removeParts.join(", ") : ""),
      ConditionExpression: condition,
      ExpressionAttributeValues: values,
    }));
  } catch {
    // A newer answer may have won the race. The playback status still stands;
    // a later open can retry from a newer cached answer or a new YouTube call.
    return;
  }
  if (kidsChanged || ageChanged) await noteFeedChanges([{ kind: "work", workId: work.workId }]);
}
function parseCount(value: unknown): number | undefined {
  if (typeof value !== "string" && typeof value !== "number") return undefined;
  if (!/^\d+$/.test(String(value))) return undefined;
  const count = Number(value);
  return Number.isSafeInteger(count) ? count : undefined;
}
