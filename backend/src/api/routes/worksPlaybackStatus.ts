import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { isBlockedForViewer } from "./blocks";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { TABLE_ITEM_TYPE, type WorkItem, type YoutubeHiddenReason } from "../../lib/types";
import { ok } from "../../lib/response";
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
  if (event && await isBlockedForViewer(event, work.authorId)) return ok({ status: "unavailable" });
  if (work.youtubePrivacyStatus === "deleted") return ok({ status: "deleted" });
  if (work.moderationHidden || !work.isNiarimPublished) return ok({ status: "private" });
  const hiddenByCheck = isHiddenForYoutube(work);
  if (work.youtubePrivacyStatus === "private" && !hiddenByCheck) {
    return ok({ status: "private" });
  }

  // A stale cached 'public' flag is insufficient: check YouTube on opening,
  // so removals between ranking fetches do not lead into a player error.
  const apiKey = process.env.YOUTUBE_API_KEY;
  if (!apiKey || apiKey === "REPLACE_ME") {
    return ok({ status: hiddenByCheck ? hiddenPlaybackStatus(work) : "unknown" });
  }
  let verdict: YoutubeVerdict;
  let answer: YoutubeStatusAnswer;
  try {
    answer = await fetchYoutubeStatuses(
      [work.youtubeVideoId], apiKey, 8000, /* includeStatistics */ true,
    );
    verdict = youtubeVerdict(work.youtubeVideoId, answer);
  } catch {
    return ok({ status: hiddenByCheck ? hiddenPlaybackStatus(work) : "unknown" });
  }

  // 開くたびの統計更新（再生可否の判定とは独立。public/unlisted のときだけ）。
  // 取り直した数を画面にもすぐ返す。保存しなかった場合（最近取り直した
  // ばかりで数も同じ）でも、画面が持っている古い数を新しい数で置き換え
  // られる。取れなかった項目はキーを出さない（画面は前回の数を表示した
  // ままにし、一度も取れていないときだけ「取得中」）。
  let freshCounts: { viewCount?: number; likeCount?: number; commentCount?: number } = {};
  if (verdict.kind === "visible") {
    const stats = answer.statistics?.get(work.youtubeVideoId);
    await refreshCountsOnOpen(work, stats);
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
      return ok({
        status: verdict.embeddable ? "available" : "unavailable",
        ...(verdict.embeddable ? freshCounts : {}),
      });
    }
    return ok({ status: hiddenPlaybackStatus(work) });
  }
  switch (verdict.kind) {
    case "visible":
      // Embedding-disabled videos are still shown on YouTube, yet the
      // embedded player fails with error 101: unplayable here, not hidden.
      return ok({
        status: verdict.embeddable ? "available" : "unavailable",
        ...(verdict.embeddable ? freshCounts : {}),
      });
    case "private":
      await hideOnAnswer(work, "private");
      return ok({ status: "private" });
    case "unavailable":
      await hideOnAnswer(work, "unavailable");
      return ok({ status: "unavailable" });
    case "missing":
      // Not trusted enough to hide anything, but the player would fail.
      return ok({ status: "unavailable" });
    default:
      return ok({ status: "unknown" });
  }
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
 * 開いたときの再生回数・高評価数・コメント数の保存。観測できた数だけ保存し、
 * `lastFetchedAt` を更新する。書き込みを抑えるため、次の場合にだけ書く。
 * - 保存されている数と違う（実際に変わった）
 * - 前回の取り直しから24時間以上経っている（時計の更新）
 * - 数が削除済み（期限切れで消されたあと、開かれて取り直す）
 * それ以外（最近取り直したばかりで数も同じ）は書かない。
 * 保存に失敗しても呼び出し元には伝えない（判定は "available" のまま）。
 */
async function refreshCountsOnOpen(
  work: WorkItem,
  statistics: { viewCount?: string; likeCount?: string; commentCount?: string } | undefined,
): Promise<void> {
  const viewCount = parseCount(statistics?.viewCount);
  const likeCount = parseCount(statistics?.likeCount);
  const commentCount = parseCount(statistics?.commentCount);
  if (viewCount === undefined && likeCount === undefined && commentCount === undefined) return;
  const now = new Date();
  const fetchedAt = work.lastFetchedAt ? Date.parse(work.lastFetchedAt) : NaN;
  const ageMs = Number.isNaN(fetchedAt)
    ? Number.POSITIVE_INFINITY
    : now.getTime() - fetchedAt;
  const changed = (viewCount !== undefined && viewCount !== work.viewCount) ||
    (likeCount !== undefined && likeCount !== work.likeCount) ||
    (commentCount !== undefined && commentCount !== work.commentCount);
  const countsWereExpired = work.viewCount === undefined ||
    work.likeCount === undefined ||
    work.commentCount === undefined;
  if (!changed && !countsWereExpired && ageMs < 24 * 60 * 60 * 1000) return;
  // 取れた数だけ書く（片方だけ欠けているとき、もう片方の保存値もなければ
  // その項目は SET に含めない。未定義の値を渡すと更新が失敗するため）。
  const views = viewCount ?? work.viewCount;
  const likes = likeCount ?? work.likeCount;
  const comments = commentCount ?? work.commentCount;
  if (views === undefined && likes === undefined && comments === undefined) return;
  const setParts = ["lastFetchedAt = :now"];
  const values: Record<string, unknown> = {
    ":now": now.toISOString(),
    ":type": TABLE_ITEM_TYPE.Work,
  };
  if (views !== undefined) {
    setParts.push("viewCount = :views");
    values[":views"] = views;
  }
  if (likes !== undefined) {
    setParts.push("likeCount = :likes");
    values[":likes"] = likes;
  }
  if (comments !== undefined) {
    setParts.push("commentCount = :comments");
    values[":comments"] = comments;
  }
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.work(work.workId),
      UpdateExpression: `SET ${setParts.join(", ")}`,
      ConditionExpression: "itemType = :type",
      ExpressionAttributeValues: values,
    }));
  } catch {
    // 保存の失敗は再生可否に影響させない。次回か掃引で取り直す。
  }
}

function parseCount(value: unknown): number | undefined {
  if (typeof value !== "string" && typeof value !== "number") return undefined;
  if (!/^\d+$/.test(String(value))) return undefined;
  const count = Number(value);
  return Number.isSafeInteger(count) ? count : undefined;
}
