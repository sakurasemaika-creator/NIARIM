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
  const apiKey = process.env.YOUTUBE_API_KEY;
  if (!apiKey || apiKey === "REPLACE_ME") {
    return reply({ status: hiddenByCheck ? hiddenPlaybackStatus(work) : "unknown" });
  }
  let verdict: YoutubeVerdict;
  let answer: YoutubeStatusAnswer;
  try {
    answer = await cachedYoutubeAnswer(work.youtubeVideoId, apiKey);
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
    freshMadeForKids = answer.madeForKids.has(work.youtubeVideoId);
    freshAgeRestricted = answer.ageRestricted.has(work.youtubeVideoId);
    await refreshCountsOnOpen(work, stats, freshMadeForKids, freshAgeRestricted);
    const viewCount = parseCount(stats?.viewCount);
    const likeCount = parseCount(stats?.likeCount);
    const commentCount = parseCount(stats?.commentCount);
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
const answerCache = new Map<string, { expiresAtMs: number; answer: Promise<YoutubeStatusAnswer> }>();

function cachedYoutubeAnswer(videoId: string, apiKey: string): Promise<YoutubeStatusAnswer> {
  const now = Date.now();
  const cached = answerCache.get(videoId);
  if (cached && cached.expiresAtMs > now && cached.expiresAtMs - now <= PLAYBACK_STATUS_CACHE_MS) {
    return cached.answer;
  }
  answerCache.delete(videoId);
  const answer = askYoutube(videoId, apiKey);
  const entry = { expiresAtMs: now + PLAYBACK_STATUS_CACHE_MS, answer };
  answerCache.set(videoId, entry);
  if (answerCache.size > MAX_CACHED_PLAYBACK_ANSWERS) {
    const oldest = answerCache.keys().next().value;
    if (oldest !== undefined) answerCache.delete(oldest);
  }
  answer.catch(() => {
    if (answerCache.get(videoId) === entry) answerCache.delete(videoId);
  });
  return answer;
}

/**
 * One `videos.list` call (1 unit) of the viewers' share of the day's YouTube
 * quota (youtubeQuotaBudget.ts). When that share is used up it fails like
 * an unreachable YouTube: the work is reported "unknown" (or keeps the
 * status the daily check gave it), and the failure is not cached.
 */
async function askYoutube(videoId: string, apiKey: string): Promise<YoutubeStatusAnswer> {
  if (!await takeYoutubeQuota("viewer")) throw new YoutubeQuotaUsedUp();
  return fetchYoutubeStatuses([videoId], apiKey, 8000, /* includeStatistics */ true);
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
 * 同じ作品の数を、開くたびの取り直しで保存し直す最短の間隔。人気の作品は
 * 開くたびに再生回数が増えるので、数が変わっただけではこの間隔に1回しか
 * 書かない（1回の書き込みは作品の大きさで約2 WCU。段階0では索引の分も）。
 * 画面へはいつも取り直した数を返すので、保存が少し遅れても表示は新しい。
 */
export const PLAYBACK_COUNTS_WRITE_INTERVAL_MS = 10 * 60_000;

/**
 * 開いたときの再生回数・高評価数・コメント数の保存。観測できた数だけ保存し
 * （返らなかった数は保存してあっても消す）、`lastFetchedAt` を更新する。書き込みを抑えるため、次の場合にだけ書く。
 * - 保存されていない数をYouTubeが返した（期限切れで消されたあと等）
 * - 前回の取り直しから24時間以上経っている（時計の更新）
 * - 保存されている数と違い、前回の取り直しから
 *   {@link PLAYBACK_COUNTS_WRITE_INTERVAL_MS} 以上経っている
 * - キッズ向け・年齢制限の判定が変わった（数に変化が無くても書く。
 *   YouTube側で後から変わることがある）
 * YouTubeが返さない数（高評価を非公開にした動画の高評価数など）は、
 * 保存されていなくても書く理由にしない（以前は開くたびに書いていた）。
 * 書き込みは読んだ `lastFetchedAt` のままのときだけ（別のインスタンスが
 * 先に書いていたら書かない。条件で断られた書き込みは索引を書かない）。
 * 保存に失敗しても呼び出し元には伝えない（判定は "available" のまま）。
 */
async function refreshCountsOnOpen(
  work: WorkItem,
  statistics: { viewCount?: string; likeCount?: string; commentCount?: string } | undefined,
  madeForKids?: boolean,
  ageRestricted?: boolean,
): Promise<void> {
  const viewCount = parseCount(statistics?.viewCount);
  const likeCount = parseCount(statistics?.likeCount);
  const commentCount = parseCount(statistics?.commentCount);
  const kidsChanged =
    madeForKids !== undefined &&
    madeForKids !== (work.youtubeMadeForKids ?? false);
  const ageChanged =
    ageRestricted !== undefined &&
    ageRestricted !== (work.youtubeAgeRestricted ?? false);
  if (
    viewCount === undefined &&
    likeCount === undefined &&
    commentCount === undefined &&
    !kidsChanged &&
    !ageChanged
  ) return;
  const now = new Date();
  const fetchedAt = work.lastFetchedAt ? Date.parse(work.lastFetchedAt) : NaN;
  const ageMs = Number.isNaN(fetchedAt)
    ? Number.POSITIVE_INFINITY
    : now.getTime() - fetchedAt;
  const observed: [number | undefined, number | undefined][] = [
    [viewCount, work.viewCount], [likeCount, work.likeCount], [commentCount, work.commentCount],
  ];
  const filled = observed.some(([fresh, stored]) => fresh !== undefined && stored === undefined);
  const changed = observed.some(([fresh, stored]) => fresh !== undefined && stored !== undefined && fresh !== stored);
  const due = ageMs >= 24 * 60 * 60 * 1000 || filled ||
    (changed && ageMs >= PLAYBACK_COUNTS_WRITE_INTERVAL_MS);
  if (!due && !kidsChanged && !ageChanged) return;
  // 取れた数だけ書き、取れなかった数は保存してあっても消す。`lastFetchedAt`
  // はそこにある数を取った時刻なので、前に取った数を新しい時刻のまま残すと、
  // 30日を過ぎても消されない（統計の掃引は `lastFetchedAt` で期限を決める）。
  // 数を1つも取れなかったとき（判定だけが変わったとき）は時刻も数も変えない。
  const returned =
    viewCount !== undefined || likeCount !== undefined || commentCount !== undefined;
  const setParts: string[] = [];
  const removeParts: string[] = [];
  const values: Record<string, unknown> = {
    ":type": TABLE_ITEM_TYPE.Work,
  };
  const seen = typeof work.lastFetchedAt === "string" ? work.lastFetchedAt : undefined;
  if (seen !== undefined) values[":seen"] = seen;
  if (returned) {
    setParts.push("lastFetchedAt = :now");
    values[":now"] = now.toISOString();
    const counts: [string, string, number | undefined, number | undefined][] = [
      ["viewCount", ":views", viewCount, work.viewCount],
      ["likeCount", ":likes", likeCount, work.likeCount],
      ["commentCount", ":comments", commentCount, work.commentCount],
    ];
    for (const [field, name, fresh, stored] of counts) {
      if (fresh !== undefined) {
        setParts.push(`${field} = ${name}`);
        values[name] = fresh;
      } else if (stored !== undefined) {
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
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(work.workId),
      UpdateExpression: `SET ${setParts.join(", ")}` +
        (removeParts.length ? ` REMOVE ${removeParts.join(", ")}` : ""),
      ConditionExpression: seen !== undefined
        ? "itemType = :type AND lastFetchedAt = :seen"
        : "itemType = :type AND attribute_not_exists(lastFetchedAt)",
      ExpressionAttributeValues: values,
    }));
  } catch {
    // 保存の失敗は再生可否に影響させない。次回か掃引で取り直す。
    return;
  }
  // The app's content filters read these flags on the pages that list it.
  if (kidsChanged || ageChanged) await noteFeedChanges([{ kind: "work", workId: work.workId }]);
}

function parseCount(value: unknown): number | undefined {
  if (typeof value !== "string" && typeof value !== "number") return undefined;
  if (!/^\d+$/.test(String(value))) return undefined;
  const count = Number(value);
  return Number.isSafeInteger(count) ? count : undefined;
}
