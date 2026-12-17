/**
 * YouTube Data API v3 ラッパー（10章のクォータ表に対応する3メソッド＋
 * 23章のchannels.list＋動画削除用のvideos.delete）。
 *
 * このLambdaはユーザーの代わりに動画をアップロードしない（6章のとおり
 * `videos.insert`はアプリからYouTubeへ直接行う）。ここで呼ぶのは
 * 読み取り系（list/batchGetStats）と、ユーザー自身の希望による
 * `videos.delete`のみ。いずれもユーザーのOAuthアクセストークンを
 * そのまま使う（サーバー側に秘匿のAPIキーは持たない。動画の所有者本人
 * にしかできない操作のため、サービスアカウント等は不要）。
 *
 * 統計APIの形式はGoogle公式リファレンスに準拠する。
 * https://developers.google.com/youtube/v3/docs/videos/batchGetStats
 */

import { youtubeStatusCanaryVideoId } from "./youtubeStatus";

const API_BASE = "https://www.googleapis.com/youtube/v3";

/**
 * Timeout for the YouTube calls made on the API Lambda (10 second limit):
 * the call must fail with a shaped error before the Lambda is killed, with
 * room left for the DynamoDB writes around it. The batch statistics calls
 * below keep their longer timeout; their Lambda has minutes.
 */
export const YOUTUBE_API_TIMEOUT_MS = 7_000;

/** 統計の取り直しの1回の動画数。公開状態の`videos.list`には参照用の動画を
 * 1つ足す（50件まで）ので、49件。 */
export const MAX_VIDEOS_PER_STATS_REQUEST = 49;

export interface YoutubeVideoSnippet {
  id: string;
  channelId: string;
  publishedAt: string; // ISO8601
  title: string;
  thumbnailUrl: string;
  privacyStatus: "public" | "unlisted" | "private";
  publishAt?: string;
  /** YouTube側の「子ども向け」判定（`status.madeForKids`）。同じ
   * `videos.list` の呼び出しで取るため、追加の枠は使わない。 */
  madeForKids: boolean;
  /** YouTube側の年齢制限（`contentDetails.contentRating.ytRating` が
   * `ytAgeRestricted`）。同じ `videos.list` の呼び出しで取るため、追加の
   * 枠は使わない。年齢制限の動画は埋め込み自体が再生を拒否するため、
   * 作品広場には投稿できない。 */
  ageRestricted: boolean;
  // 投稿時の同じ呼び出しで取る再生回数・高評価数・コメント数。
  // 取れなかったときは無し（投稿したばかりの作品が「取得中」に
  // 見えないようにする）。
  viewCount?: number;
  likeCount?: number;
  commentCount?: number;
}

export interface YoutubeVideoStats {
  id: string;
  viewCount?: number;
  likeCount?: number;
  commentCount?: number;
  privacyStatus: "public" | "unlisted" | "private" | "unknown";
  /**
   * 公開状態の`videos.list`が参照用の動画（いつも公開）を返したのに、この
   * 動画を返さなかった。APIキーでは削除・非公開・その他の理由で見られない
   * 動画が同じに見えるので、削除かどうかはoEmbedで確かめる
   * （youtubeStatus.ts の`youtubeVideoExistence`）。
   */
  missingFromTrustedAnswer?: true;
}

async function callYoutubeApi<T>(
  path: string,
  params: Record<string, string>,
  accessToken: string,
): Promise<T> {
  const url = new URL(`${API_BASE}/${path}`);
  for (const [k, v] of Object.entries(params)) url.searchParams.set(k, v);

  const res = await fetch(url, {
    signal: AbortSignal.timeout(YOUTUBE_API_TIMEOUT_MS),
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (!res.ok) {
    const body = await res.text().catch(() => "");
    throw new Error(
      `YouTube API呼び出しに失敗しました（${path}, status=${res.status}）: ${body}`,
    );
  }
  return (await res.json()) as T;
}

/**
 * `videos.list`（6章のvideoId所有者検証・13章の状態確認で使用）。
 * `part=snippet,status,statistics,contentDetails`。クォータ消費は通常枠で軽微（10章）。
 * statistics も同じ1回の呼び出しで取る（追加の枠は使わない）ため、
 * 投稿したばかりの作品に再生回数・高評価数・コメント数がすぐ入る。
 * contentDetails も同じ呼び出しで取り、年齢制限（ytAgeRestricted）だけを
 * 読む（part を増やしても枠は増えない）。
 */
export async function getVideoSnippet(
  videoId: string,
  accessToken: string,
): Promise<YoutubeVideoSnippet | null> {
  const data = await callYoutubeApi<{
    items: Array<{
      id: string;
      snippet: {
        channelId: string;
        publishedAt: string;
        title: string;
        thumbnails: { high?: { url: string }; default: { url: string } };
      };
      status: {
        privacyStatus: "public" | "unlisted" | "private";
        publishAt?: string;
        madeForKids?: boolean;
      };
      contentDetails?: {
        contentRating?: { ytRating?: string };
      };
      statistics?: { viewCount?: string; likeCount?: string; commentCount?: string };
    }>;
  }>("videos", { part: "snippet,status,statistics,contentDetails", id: videoId }, accessToken);

  const item = Array.isArray(data.items) ? data.items[0] : undefined;
  if (!item) return null;
  const thumbnails = item.snippet.thumbnails ?? {};
  return {
    id: item.id,
    channelId: item.snippet.channelId,
    publishedAt: item.snippet.publishedAt,
    title: item.snippet.title,
    // A just-uploaded video may have no thumbnail sizes yet; that must not
    // crash the registration (the status check fills the URL in later).
    thumbnailUrl:
      thumbnails.high?.url ?? thumbnails.default?.url ?? "",
    privacyStatus: item.status.privacyStatus,
    publishAt: item.status.publishAt,
    // `madeForKids` は `part=status` に既に含まれている。キッズ向け動画は
    // 投稿・表示・通常再生は許可し、ミニプレイヤーだけ止める（コメントも
    // YouTube側で無効になる）ため、作品に保存してアプリへ伝える。
    madeForKids: item.status.madeForKids === true,
    // 年齢制限は `part=contentDetails` の `contentRating.ytRating` で見る。
    // 年齢制限の動画は YouTube の埋め込み自体が再生を拒否するため、投稿
    // 時に弾く（NIARIM は生年月日を持たないので年齢による再生もできない）。
    ageRestricted:
      item.contentDetails?.contentRating?.ytRating === "ytAgeRestricted",
    // 統計が返らなかったとき（コメント無効など）は無し。投稿自体は
    // 失敗させず、開くときの更新か掃引で後から値が入る。
    viewCount: parseCount(item.statistics?.viewCount),
    likeCount: parseCount(item.statistics?.likeCount),
    commentCount: parseCount(item.statistics?.commentCount),
  };
}

/**
 * `videos.batchGetStats`（8.1節の統計更新バッチで使用。専用バケット
 * 10,000ユニット/日、10章）。最大49件ずつ処理する。
 * 統計レスポンスに公開状態は含まれないため、videos.listで別途確認する
 * （1ユニット）。その呼び出しには参照用の動画（youtubeStatus.ts、いつも
 * 公開）を1つ足し、それが返ったときだけ、返らなかった動画に
 * `missingFromTrustedAnswer`を付ける（同じ1ユニットのまま。中身を失った
 * 応答で動画が消えたと読まないため）。
 * 取得失敗を削除と断定せず、取得できた項目のみ更新する。
 * 再生数・高評価数・コメント数は開いたときの更新と29日掃引で取り直し、
 * 30日以内に必ず更新する（YouTube API開発者ポリシー III.E.4）。
 * 再生数のランキング計算（RANKINGSNAPSHOT）は別物で、誰も読んでいない
 * ため削除したままにする。ここで扱うのは表示する数だけである。
 *
 * サーバー側の統計更新バッチはAPIキー（アプリ用のプロジェクトAPIキー）
 * を使う想定とし、個々の投稿者のOAuthトークンには依存しない
 * （投稿者が後からアプリを削除・トークン失効しても統計取得を継続する
 * ため）。
 */
export async function batchGetVideoStats(
  videoIds: string[],
  apiKey: string,
): Promise<Map<string, YoutubeVideoStats>> {
  if (videoIds.length === 0) return new Map();

  const canary = youtubeStatusCanaryVideoId();
  const statusIds = [...new Set([...videoIds.filter((id) => id !== canary), canary])];
  if (statusIds.length > MAX_VIDEOS_PER_STATS_REQUEST + 1)
    throw new Error(`統計取得は${MAX_VIDEOS_PER_STATS_REQUEST}件以内で指定してください`);
  const url = new URL(`${API_BASE}/videos:batchGetStats`);
  url.searchParams.set("part", "statistics");
  // 同じクォータで再生回数・高評価数・コメント数を返す。不要なレスポンスを減らす。
  url.searchParams.set(
    "fields",
    "items(id,statistics/viewCount,statistics/likeCount,statistics/commentCount),summary",
  );
  url.searchParams.set("id", videoIds.join(","));
  url.searchParams.set("key", apiKey);

  const res = await fetch(url, { signal: AbortSignal.timeout(15_000) });
  if (!res.ok) {
    const body = await res.text().catch(() => "");
    throw new Error(
      `videos.batchGetStats呼び出しに失敗しました（status=${res.status}）: ${body}`,
    );
  }
  const data = (await res.json()) as {
    items: Array<{
      id: string;
      statistics: {
        viewCount?: string;
        likeCount?: string;
        commentCount?: string;
      };
    }>;
  };

  if (!Array.isArray(data.items))
    throw new Error("YouTube統計レスポンスが不正です");
  const statusUrl = new URL(`${API_BASE}/videos`);
  statusUrl.searchParams.set("part", "status");
  statusUrl.searchParams.set("id", statusIds.join(","));
  statusUrl.searchParams.set("key", apiKey);
  const statusResponse = await fetch(statusUrl, {
    signal: AbortSignal.timeout(15_000),
  });
  if (!statusResponse.ok)
    throw new Error(
      `YouTube公開状態の取得に失敗しました（status=${statusResponse.status}）`,
    );
  const statusData = (await statusResponse.json()) as {
    items: Array<{
      id: string;
      status: { privacyStatus: YoutubeVideoStats["privacyStatus"] };
    }>;
  };
  if (!Array.isArray(statusData.items))
    throw new Error("YouTube公開状態レスポンスが不正です");
  const statuses = new Map(
    statusData.items.map((item) => [item.id, item.status?.privacyStatus]),
  );
  const trusted = statuses.get(canary) === "public";
  const statistics = new Map(
    data.items.map((item) => [item.id, item.statistics]),
  );
  const result = new Map<string, YoutubeVideoStats>();
  for (const id of videoIds) {
    // 認証なしで取得できない場合は削除/非公開/限定公開を断定できない。
    // 既存の公開状態はバッチ呼び出し元で保持し、プレーヤーで再生可否を判定する。
    const privacyStatus = statuses.has(id) ? statuses.get(id) : "unknown";
    if (
      privacyStatus !== "public" &&
      privacyStatus !== "unlisted" &&
      privacyStatus !== "private" &&
      privacyStatus !== "unknown"
    ) {
      throw new Error("YouTube公開状態が不正です");
    }
    const stats = statistics.get(id);
    result.set(id, {
      id,
      privacyStatus,
      viewCount: parseCount(stats?.viewCount),
      likeCount: parseCount(stats?.likeCount),
      commentCount: parseCount(stats?.commentCount),
      ...(trusted && !statuses.has(id) ? { missingFromTrustedAnswer: true as const } : {}),
    });
  }
  return result;
}

function parseCount(value: unknown): number | undefined {
  if (typeof value !== "string" && typeof value !== "number") return undefined;
  if (!/^\d+$/.test(String(value))) return undefined;
  const count = Number(value);
  return Number.isSafeInteger(count) ? count : undefined;
}

export interface YoutubeChannelInfo {
  channelId: string;
  channelName: string;
  channelAvatarUrl: string;
}

/**
 * `channels.list`（23章：公開プロフィール用のチャンネル名・アイコン
 * 取得。連携時・投稿時にのみ呼び、結果をUserItemへキャッシュする。
 * 23.2節のとおり閲覧のたびには呼ばない）。
 */
export async function getOwnChannelInfo(
  accessToken: string,
): Promise<YoutubeChannelInfo | null> {
  const data = await callYoutubeApi<{
    items: Array<{
      id: string;
      snippet: { title: string; thumbnails: { default: { url: string } } };
    }>;
  }>("channels", { part: "snippet", mine: "true" }, accessToken);

  const item = Array.isArray(data.items) ? data.items[0] : undefined;
  if (!item) return null;
  return {
    channelId: item.id,
    channelName: item.snippet.title,
    channelAvatarUrl: item.snippet.thumbnails?.default?.url ?? "",
  };
}

export type VideoOwnershipResult =
  | { ok: true }
  | { ok: false; reason: string; code?: string };

function notOwnChannel(): VideoOwnershipResult {
  return {
    ok: false,
    reason: "この動画は連携済みチャンネルの投稿ではありません",
  };
}

/**
 * 投稿直後の動画ではない（`publishedAt`が`maxAgeMinutes`より前）ときのコード。
 * 同じ動画で何度送っても通らないので、アプリは再試行を出さずに登録を閉じる。
 */
export const VIDEO_NOT_RECENT_CODE = "VIDEO_NOT_RECENT";

/**
 * 6章のvideoId検証：`snippet.channelId`が連携済みチャンネルIDと一致し、
 * `snippet.publishedAt`が直近（既定15分以内）であることを確認する。
 * 古すぎるときだけ`code`に`VIDEO_NOT_RECENT_CODE`を付ける（ステータスは
 * 今までどおり403）。
 */
export function verifyVideoOwnership(
  snippet: YoutubeVideoSnippet,
  expectedChannelId: string,
  now: Date = new Date(),
  maxAgeMinutes = 15,
): VideoOwnershipResult {
  if (snippet.channelId !== expectedChannelId) return notOwnChannel();
  const publishedAt = new Date(snippet.publishedAt).getTime();
  const ageMs = now.getTime() - publishedAt;
  if (
    Number.isNaN(publishedAt) ||
    ageMs < 0 ||
    ageMs > maxAgeMinutes * 60 * 1000
  ) {
    return {
      ok: false,
      reason:
        "投稿直後の動画ではないため登録できません（過去動画の使い回し防止）",
      ...(ageMs > maxAgeMinutes * 60 * 1000
        ? { code: VIDEO_NOT_RECENT_CODE }
        : {}),
    };
  }
  return { ok: true };
}

/** 予約の時刻とYouTubeの時刻のずれとして許す長さ。 */
export const RESERVED_VIDEO_CLOCK_SKEW_MS = 5 * 60 * 1000;

/**
 * 投稿枠を予約してから上げた動画の検証。`snippet.channelId`が連携済み
 * チャンネルIDと一致し、`snippet.publishedAt`が予約した時刻より前ではない
 * こと（時計のずれとして`RESERVED_VIDEO_CLOCK_SKEW_MS`だけ前まで許す）。
 * アップロードにかかった時間は問わない。予約より前の動画は
 * `VIDEO_NOT_RECENT_CODE`、今より先の時刻（ずれの分を越えるもの）はコードなし。
 */
export function verifyReservedVideoOwnership(
  snippet: YoutubeVideoSnippet,
  expectedChannelId: string,
  reservedAt: Date,
  now: Date = new Date(),
): VideoOwnershipResult {
  if (snippet.channelId !== expectedChannelId) return notOwnChannel();
  const publishedAt = new Date(snippet.publishedAt).getTime();
  if (Number.isNaN(publishedAt) ||
      publishedAt > now.getTime() + RESERVED_VIDEO_CLOCK_SKEW_MS) {
    return {
      ok: false,
      reason: "動画の投稿日時を確かめられないため登録できません",
    };
  }
  if (publishedAt < reservedAt.getTime() - RESERVED_VIDEO_CLOCK_SKEW_MS) {
    return {
      ok: false,
      reason:
        "投稿を予約する前にアップロードした動画は登録できません（過去の動画の使い回しを防ぐため）",
      code: VIDEO_NOT_RECENT_CODE,
    };
  }
  return { ok: true };
}
