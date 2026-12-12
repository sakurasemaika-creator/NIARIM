import type { WorkWithProjectMetadata } from "../../lib/workProjectMetadata";

// 既に登録されてしまったメールアドレス形式のタグは公開しない。
const EMAIL_LIKE_TAG_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
function publicTags(tags: string[] | undefined): string[] {
  return (tags ?? []).filter(
    (tag) => !EMAIL_LIKE_TAG_PATTERN.test(tag.trim().replace(/^[#＃]+/, "")),
  );
}

/**
 * 作品アイテムからクライアントへ公開してよいフィールドだけを抜き出す。
 * DynamoDBの内部キー（pk/sk/gsi*）・itemTypeはレスポンスに含めない。
 *
 * 投稿者名・アイコン（channelName・channelAvatarUrl）は入れない。返す前に
 * `withAuthors`／`withAuthor`（lib/authorProfiles.ts）で投稿者のUSERの行から
 * 足す（作品の行に残っている古い写しは読まない）。
 */
export function toPublicWork(item: WorkWithProjectMetadata) {
  return {
    workId: item.workId,
    authorId: item.authorId,
    title: item.title,
    postedAt: item.postedAt,
    youtubeUrl: item.youtubeUrl,
    thumbnailUrl: item.thumbnailUrl,
    bookmarkCount: item.bookmarkCount,
    repostCount: item.repostCount,
    // 再生回数・高評価数・コメント数は YouTube API の統計。30 日以内に
    // 取り直せなかった場合は属性ごと削除される（期限切れのデータを残さ
    // ない）ため、存在しないことがある。属性が無いときはキー自体を出さず、
    // 0 のときは 0 として出す（「数が無い」と「0 件」を区別する）。
    ...(typeof item.viewCount === "number"
      ? { viewCount: item.viewCount }
      : {}),
    ...(typeof item.likeCount === "number"
      ? { likeCount: item.likeCount }
      : {}),
    ...(typeof item.commentCount === "number"
      ? { commentCount: item.commentCount }
      : {}),
    // YouTube側の「子ども向け」判定。無い作品（この導入より前に登録された
    // もの）は false 扱い。
    youtubeMadeForKids: item.youtubeMadeForKids ?? false,
    // YouTube側の年齢制限。投稿後に YouTube が制限を付けた作品は広場に
    // 残し、アプリは「YouTubeで見る」ボタンを出す。無い作品は false 扱い。
    youtubeAgeRestricted: item.youtubeAgeRestricted ?? false,
    isShort: item.isShort,
    containsGenerativeAiImageOrVideo:
      item.containsGenerativeAiImageOrVideo ?? false,
    tags: publicTags(item.tags),
    lockedTags: publicTags(item.lockedTags),
    isNiarimPublished: item.isNiarimPublished && !item.moderationHidden,
    projectFps: item.projectFps ?? 0,
    projectFrameCount: item.projectFrameCount ?? 0,
    projectWorkSeconds: item.projectWorkSeconds ?? 0,
    projectCreatedAt: item.projectCreatedAt ?? null,
    projectCanvasWidth: item.projectCanvasWidth ?? 0,
    projectCanvasHeight: item.projectCanvasHeight ?? 0,
  };
}

/**
 * Redacted slot used solely by historical rankings and the owner's bookmarks.
 * Never return hidden author, title, tags, media URL or thumbnail metadata.
 */
export function toUnavailableWork(workId: string) {
  return {
    workId,
    authorId: "",
    channelName: "",
    channelAvatarUrl: "",
    title: "",
    postedAt: "1970-01-01T00:00:00.000Z",
    youtubeUrl: "",
    thumbnailUrl: "",
    bookmarkCount: 0,
    repostCount: 0,
    isShort: false,
    tags: [],
    lockedTags: [],
    isNiarimPublished: false,
    isUnavailable: true,
    containsGenerativeAiImageOrVideo: false,
    projectFps: 0,
    projectFrameCount: 0,
    projectWorkSeconds: 0,
    projectCreatedAt: null,
    projectCanvasWidth: 0,
    projectCanvasHeight: 0,
  };
}

/**
 * A ranking slot whose work the viewer may not see: its author blocked the
 * viewer. It keeps the slot, its place and its side (the app shows each side
 * of the plaza on its own) and nothing else; the id is the slot's position in
 * the Top 50 ("ranking-hidden-7"), never the work's id, so the slot cannot be
 * looked up or opened. Older clients show it as an unavailable work.
 */
export function toHiddenRankingSlot(position: number, isShort: boolean, rankingPlace: number) {
  return {
    ...toUnavailableWork(`ranking-hidden-${position}`),
    isShort,
    rankingPlace,
  };
}
