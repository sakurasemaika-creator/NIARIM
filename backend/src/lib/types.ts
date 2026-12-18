/**
 * NIARIM作品広場バックエンドの型定義。
 *
 * DynamoDBはシングルテーブル設計（PK/SK文字列）を採用する。テーブル1本
 * （NiarimTable）に、作品・ユーザー・ブックマーク・リポスト・フォロー・
 * 通報・ブロック・通知・日次投稿カウンターの全アイテム種別を収める。
 * `29_動画投稿・ランキング機能仕様.md`（特に5章・8章・9章・11章・12章・
 * 16章・17章・22.5〜22.7節・23章）に対応する。
 *
 * ## キー設計の要点
 *
 * - **workId = youtubeVideoId** とする（17章の冪等キーそのものを主キーに
 *   採用することで、「videoIdが既に登録済みなら更新、未登録なら新規登録」
 *   という17章の要求をDynamoDBの`PutItem`一発で満たせる。6章の「NIARIM
 *   投稿作品であることの判定」もこの一意性で自然に成立する）。
 * - GSI1（RankingIndex）・GSI2（BookmarkRankingIndex）・GSI4（LatestIndex）
 *   は、13章のとおり非公開/強制非表示の作品にはソートキー属性自体を
 *   書き込まないことでGSIから除外する（8.2節の設計をLatest/Authorにも
 *   統一適用している。これは元の仕様書の「新着・作者別一覧は都度フィルタ」
 *   という記述より一歩進んだ実装だが、結果は同じで、かつQuery1回で
 *   完結するぶん効率的）。
 * - GSI3（AuthorWorksIndex）は8.4節の作者別一覧に使う。
 * - フォロー関係は「対象への被フォロー記録」と「フォロワー自身のフォロー
 *   中記録」を`TransactWriteItems`で両方書き込む二重書き込み方式にして
 *   おり、GSIを使わずどちらの向きのクエリもO(1)のPK/SK Queryで済む。
 */

export const TABLE_ITEM_TYPE = {
  Work: "WORK",
  User: "USER",
  GoogleSubLookup: "GOOGLE_SUB_LOOKUP",
  Bookmark: "BOOKMARK",
  Repost: "REPOST",
  /** A bookmark's time-ordered key (ownLists.ts), next to its record. */
  BookmarkTime: "BOOKMARK_TIME",
  /** A repost's time-ordered key (ownLists.ts), next to its record. */
  RepostTime: "REPOST_TIME",
  /** Written once every bookmark and repost has its time-ordered key. */
  OwnListTimeKeysReady: "OWN_LIST_TIME_KEYS_READY",
  FollowerRecord: "FOLLOWER_RECORD",
  FollowingRecord: "FOLLOWING_RECORD",
  Report: "REPORT",
  Inquiry: "INQUIRY",
  Block: "BLOCK",
  /** A message an admin sent to an author (in-app notice + mail). */
  ModerationMessage: "MODERATION_MESSAGE",
  DailyCounter: "DAILY_COUNTER",
  ReportCounter: "REPORT_COUNTER",
  DeviceToken: "DEVICE_TOKEN",
  BookmarkPeriodScore: "BOOKMARK_PERIOD_SCORE",
  RepostRankingScore: "REPOST_RANKING_SCORE",
  RepostPeriodScore: "REPOST_PERIOD_SCORE",
  BatchState: "BATCH_STATE",
  /** The day's shared YouTube Data API count (youtubeQuotaBudget.ts). */
  YoutubeQuotaDay: "YOUTUBE_QUOTA_DAY",
  /** When the statistics sweep looks at a work next (statsDue.ts). */
  StatsDue: "STATS_DUE",
  /** A change the following feed must see (feedChanges.ts). */
  FeedChange: "FEED_CHANGE",
  /** A long-lived NIARIM login session (auth.ts). */
  AuthSession: "AUTH_SESSION",
} as const;

/** What YouTube answered when the status check hid a work. */
export type YoutubeHiddenReason = "unavailable" | "private";

/** YouTube側の公開状態（13章の判定表に対応）。 */
export type YoutubePrivacyStatus =
  | "public"
  | "unlisted"
  | "private"
  | "deleted";

/** 通報の対応状況（9章）。 */
export type ReportStatus = "pending" | "reviewing" | "resolved";

/** 会員種別（11章の投稿上限に影響）。 */
export type MembershipTier = "free" | "premium";

/**
 * 作品アイテム（5章のメタデータ表に対応）。
 * PK = `WORK#{workId}` / SK = `META`
 */
export interface WorkItem {
  itemType: typeof TABLE_ITEM_TYPE.Work;
  pk: string;
  sk: string;

  workId: string; // = youtubeVideoId（上記の設計メモ参照）
  authorId: string; // NIARIM User ID
  youtubeChannelId: string;
  youtubeVideoId: string;

  // 以前の版が作品の行へ写していた投稿者名・アイコン。新しい作品には書かず、
  // 読みもしない（投稿者名・アイコンは投稿者のUSERの行だけが持つ。
  // lib/authorProfiles.ts）。古い作品に残っていても害は無い。
  channelName?: string;
  channelAvatarUrl?: string;
  channelInfoCachedAt?: string; // ISO8601

  title: string;
  postedAt: string; // ISO8601
  youtubeUrl: string;
  thumbnailUrl: string;

  // 7章：YouTube側の値をそのまま表示する統計。再生数・高評価数・
  // コメント数は開いたときの更新と29日掃引で取り直す。30日以内に
  // 取り直せなかった場合は属性ごと削除する（期限切れのデータを残さ
  // ない）ため、存在しないことがある。再生数のランキング計算
  // （RANKINGSNAPSHOT）は別物で、誰も読んでいないため削除したまま
  // にする。表示する数だけを戻す。
  viewCount?: number;
  likeCount?: number;
  commentCount?: number;
  lastFetchedAt: string; // ISO8601

  // 8.5節：NIARIM独自のブックマーク数。0件のときも属性は残す
  // （GSI2用のbookmarkScoreのみ、非公開時に削除する）。
  bookmarkCount: number;
  bookmarkScore?: number; // = bookmarkCount（可視のときだけ存在。GSI2のソートキー）

  // 8.5bis節：リポスト数。
  repostCount: number;

  // 13章：NIARIM側の独立した公開/非公開設定。
  isNiarimPublished: boolean;
  moderationHidden?: boolean;
  // Moderation state (see moderation.ts). `moderationAutoHidden` marks a work
  // the system hid pending review (enough distinct reporters, or an AI triage
  // rated critical); dismissing its reports makes it visible again. A hide
  // decided by a moderator clears the marker and records one strike.
  moderationAutoHidden?: boolean;
  moderationAutoHiddenAt?: string;
  moderationAutoHiddenReason?: "reporters" | "ai";
  /** When the author was told about the automatic hiding (in-app + mail). */
  moderationAuthorNotifiedAt?: string;
  moderationHiddenAt?: string;
  moderationHiddenBy?: string;
  moderationStrikeAt?: string;
  // 13章：YouTube側の状態。強制非表示の判定に使う
  // （'private'または'deleted'のとき強制非表示）。
  youtubePrivacyStatus: YoutubePrivacyStatus;
  /**
   * YouTube側の「子ども向け」判定（`status.madeForKids`）。投稿時に
   * `videos.list` で取り、開くときの更新と日次チェックで取り直す。
   * キッズ向け動画は投稿・表示・通常再生は許可し、ミニプレイヤーだけ
   * 止める（コメントも YouTube 側で無効になる）ため、アプリがこの値で
   * 振る舞いを変える。古い作品は属性が無く、false 扱い。
   */
  youtubeMadeForKids?: boolean;
  /**
   * YouTube側の年齢制限（`contentDetails.contentRating.ytRating` が
   * `ytAgeRestricted`）。投稿時には年齢制限の動画は弾かれるが、投稿後に
   * YouTube が自動で年齢制限を付けた作品は広場に残す。その作品は埋め込み
   * では再生できないため、アプリは「YouTubeで見る」ボタンを出し、外部で
   * 開く。開くときの更新と日次チェックで取り直す。古い作品は属性が無く、
   * false 扱い。
   */
  youtubeAgeRestricted?: boolean;
  /** YouTube-confirmed reservation time (owner-only until publication). */
  scheduledPublishAt?: string;
  // Set while the YouTube status check keeps the work off the plaza because
  // YouTube no longer shows the video (see youtubeStatus.ts). Owner-only.
  youtubeHiddenReason?: YoutubeHiddenReason;
  // When the status check first found the video gone from YouTube itself
  // (missing from videos.list and oEmbed 404). A second such answer at
  // least 24 h later replaces the work with its ID-only tombstone.
  youtubeGoneAt?: string;
  youtubeHiddenAt?: string;
  // Sparse GSI6. Never exposed by public APIs.
  // "SCHEDULED": scheduled release; gsi6sk = next verification time.
  // "YOUTUBE_HIDDEN": hidden by the YouTube status check; gsi6sk = hide time.
  // "YOUTUBE_UNPUBLISHED": owner unpublished it (a video, but off the plaza);
  //   gsi6sk = postedAt. The daily YouTube status check reads this partition
  //   so a deleted video still removes the record.
  gsi6pk?: string;
  gsi6sk?: string;

  // 8.9節：ショート/横動画の判定結果（投稿時にクライアントから受け取る）。
  isShort: boolean;

  // 投稿者申告: 生成AIによる画像・動画を含む。既存作品はAPI側でfalse扱い。
  containsGenerativeAiImageOrVideo?: boolean;

  // 8.7節：クラウド編集タグ。
  tags: string[];
  lockedTags: string[];
  /**
   * 投稿者が自分の作品に登録したタグNGワード。この語を含むタグは
   * 誰も付けられず、改名でその形に変えることもできない
   * （routes/tags.ts）。一覧自体は投稿者本人にだけ返し、公開応答には
   * 入れない（他者に見せると言い換え回避を招くため）。この導入より
   * 前の作品には属性が無く、空扱い。
   */
  tagNgWords?: string[];

  createdAt: string; // ISO8601

  // --- GSI attributes（可視のときのみ存在させる） ---
  gsi2pk?: string; // "BOOKMARK_RANKING"
  gsi2sk?: number; // bookmarkCount と同値
  gsi3pk?: string; // `AUTHOR#{authorId}`（可視のときのみ。他ユーザーが見る作者別一覧用）
  gsi3sk?: string; // postedAt
  gsi3AllPk: string; // `AUTHOR#{authorId}`（可視性を問わず常に存在。投稿者本人が自分の非公開作品も見るため）
  gsi3AllSk: string; // postedAt
  gsi4pk?: string; // "LATEST"（可視のときのみ）
  gsi4sk?: string; // postedAt
}

/**
 * ユーザー（NIARIM User ID）アイテム。4章のUser ID発行・23章の公開
 * プロフィール・8.5/22.5節の公開設定をまとめて持つ。
 * PK = `USER#{niarimUserId}` / SK = `META`
 */
export interface UserItem {
  itemType: typeof TABLE_ITEM_TYPE.User;
  pk: string;
  sk: string;

  niarimUserId: string;
  googleSub: string;
  /**
   * The Google account's email address, stored only so the operator can
   * send moderation notices (auto-hide, suspension, follow-ups) to the
   * author by mail as well as in the app. Set from the verified ID token
   * at sign-in; never shown to other users; deleted with the account.
   * Absent for accounts created before this was introduced, until their
   * next sign-in.
   */
  contactEmail?: string;
  membershipTier: MembershipTier;
  erasureReceipt?: string;
  // Play purchases are authenticated by Google, never by local preferences.
  // Cached verification expires quickly even when the Play expiry is later.
  playPremiumExpiresAtEpochMs?: number;
  playPremiumVerifiedUntilEpochMs?: number;
  playPremiumCheckedAtMs?: number;
  playPremiumProductId?: string;
  playPremiumTokenHash?: string;
  // Microsoft Store subscription, recorded beside the Play one
  // (msStorePremium.ts); the same short verification lease applies.
  msStorePremiumExpiresAtEpochMs?: number;
  msStorePremiumVerifiedUntilEpochMs?: number;
  msStorePremiumCheckedAtMs?: number;
  msStorePremiumProductId?: string;
  msStorePremiumItemHash?: string;
  msStoreShiftedUntilEpochMs?: number;
  playShiftedUntilEpochMs?: number;
  // Coin redemptions extend subscription-level capabilities atomically.
  coinPremiumExpiresAtEpochMs?: number;

  youtubeChannelId?: string;
  channelName?: string;
  channelAvatarUrl?: string;
  channelInfoCachedAt?: string;
  /** JST日付につき成功1回の手動YouTubeプロフィール更新。 */
  channelInfoManualUpdatedJstDay?: string;

  followerCount: number; // 常時公開の集計値（22.5節）
  followingCount: number; // 常時公開の集計値（22.5節）
  /** Whether this account's bookmark collection is visible on its profile. */

  // Moderation: works hidden by a moderator count as strikes. At the
  // configured threshold posting is suspended automatically ("auto"); a
  // moderator can also suspend or lift it (their email in postingSuspendedBy).
  moderationStrikeCount?: number;
  moderationLastStrikeAt?: string;
  /** When the author was told posting was suspended (in-app + mail). */
  moderationSuspendNotifiedAt?: string;
  postingSuspended?: boolean;
  postingSuspendedAt?: string;
  postingSuspendedReason?: string;
  postingSuspendedBy?: string;

  createdAt: string;
}

/**
 * Google `sub` → NIARIM User ID の逆引き（4章）。
 * PK = `GOOGLESUB#{sub}` / SK = `META`
 */
export interface GoogleSubLookupItem {
  itemType: typeof TABLE_ITEM_TYPE.GoogleSubLookup;
  pk: string;
  sk: string;
  googleSub: string;
  niarimUserId: string;
}

/**
 * ログインセッション（アプリが再起動をまたいでログイン状態を保つため）。
 * PK = `USER#{niarimUserId}` / SK = `AUTH_SESSION#{sha256(secret)}`
 *
 * The app holds an opaque token `ns1.{niarimUserId}.{secret}` in secure
 * storage; only the secret's hash is stored here, never the token itself.
 * The item lives in the user's own partition, so account erasure removes
 * it with the rest of the account. `ttl` (epoch seconds) lets DynamoDB
 * drop expired sessions without a sweep.
 */
export interface AuthSessionItem {
  itemType: typeof TABLE_ITEM_TYPE.AuthSession;
  pk: string;
  sk: string;
  niarimUserId: string;
  googleSub: string;
  /** App family the session was issued to (auth.ts platformOfAudience). */
  platform?: "windows" | "mobile";
  createdAt: string; // ISO8601
  lastUsedAt: string; // ISO8601
  expiresAtEpochMs: number;
  ttl: number; // epoch seconds
}

/**
 * ブックマーク記録（8.5節）。
 * PK = `USER#{niarimUserId}` / SK = `BOOKMARK#{workId}`
 *
 * Written and deleted in the same transaction as its time-ordered key
 * (`BOOKMARK_TIME#{bookmarkedAt}#{workId}`, {@link OwnListTimeKeyItem}),
 * which the bookmark list pages read.
 */
export interface BookmarkItem {
  itemType: typeof TABLE_ITEM_TYPE.Bookmark;
  pk: string;
  sk: string;
  niarimUserId: string;
  workId: string;
  bookmarkedAt: string;
  /** Only newly recorded visible bookmarks participate in period ranking. */
  periodScoreVersion?: number;
  periodScoreRecordedAt?: string;
}

/**
 * リポスト記録（8.5bis節）。
 * PK = `USER#{niarimUserId}` / SK = `REPOST#{workId}`
 *
 * Written and deleted in the same transaction as its time-ordered key
 * (`REPOST_TIME#{repostedAt}#{workId}`, {@link OwnListTimeKeyItem}).
 */
export interface RepostItem {
  itemType: typeof TABLE_ITEM_TYPE.Repost;
  pk: string;
  sk: string;
  niarimUserId: string;
  workId: string;
  repostedAt: string;
  /** Only newly recorded visible reposts participate in period ranking. */
  periodScoreVersion?: number;
  periodScoreRecordedAt?: string;
}

/**
 * The time-ordered key of a bookmark or repost, under the same partition
 * key as its record: PK = `USER#{niarimUserId}` / SK =
 * `BOOKMARK_TIME#{bookmarkedAt}#{workId}` or `REPOST_TIME#{repostedAt}#{workId}`.
 * A list page is one Query of these, newest first (ownLists.ts). The record
 * holds the time, so removing the record finds this key.
 */
export interface OwnListTimeKeyItem {
  itemType: typeof TABLE_ITEM_TYPE.BookmarkTime | typeof TABLE_ITEM_TYPE.RepostTime;
  pk: string;
  sk: string;
  workId: string;
}

/**
 * フォロー関係（22.5節）。「targetIdのフォロワーにfollowerIdがいる」
 * ことを表す被フォロー側の記録。
 * PK = `USER#{targetId}` / SK = `FOLLOWER#{followerId}`
 */
export interface FollowerRecordItem {
  itemType: typeof TABLE_ITEM_TYPE.FollowerRecord;
  pk: string;
  sk: string;
  targetId: string;
  followerId: string;
  followedAt: string;
}

/**
 * フォロー関係のミラー記録。「followerIdはtargetIdをフォロー中」を
 * 表すフォロー側の記録（followingIdsOfをO(1)クエリにするための
 * 二重書き込み。FollowerRecordItemと同じTransactWriteItemsで作成/削除）。
 * PK = `USER#{followerId}` / SK = `FOLLOWING#{targetId}`
 */
export interface FollowingRecordItem {
  itemType: typeof TABLE_ITEM_TYPE.FollowingRecord;
  pk: string;
  sk: string;
  followerId: string;
  targetId: string;
  followedAt: string;
}

/**
 * 通報記録（9章）。
 * PK = `WORK#{workId}` / SK = `REPORT#{reporterId}#{createdAt}`
 * 運営の対応状況一覧用にGSI7も張る。
 */
export interface ReportItem {
  itemType: typeof TABLE_ITEM_TYPE.Report;
  pk: string;
  sk: string;
  workId?: string;
  targetId?: string;
  reporterId: string;
  reason: string;
  /** Explicit child-safety flag from the [CSAE] report marker. */
  category?: "child_safety";
  status: ReportStatus;
  createdAt: string;
  gsi7pk: string; // `REPORT_STATUS#{status}`
  gsi7sk: string; // createdAt
  // Set by a moderator (admin API or scripts/review-reports.ts).
  decision?: string;
  reviewedAt?: string;
  reviewedBy?: string;
  reviewNote?: string;
  // Muse's advisory judgment, pasted back from the owner's Muse chat
  // (moderationTriage.ts).
  aiTriage?: AiTriageRecord;
}

/** Stored AI triage of one report. Advisory only; a moderator decides. */
export interface AiTriageRecord {
  status: "ok" | "refused" | "failed";
  severity?: "critical" | "high" | "medium" | "low" | "none";
  category?: string;
  recommendedAction?: "hide" | "keep" | "review";
  rationale?: string;
  model?: string;
  refusalCategory?: string | null;
  /**
   * Where the judgment came from: the triage bot's bearer-token path
   * (`subscription`, currently undriven — see moderationTriage.ts) or a
   * result pasted back from a Muse chat on the admin page (`chat`). No AI
   * provider API key is used.
   */
  source?: "subscription" | "chat";
  triagedAt: string;
}

/**
 * お問い合わせ記録（問い合わせ管理・第2段階）。
 * PK = `INQUIRY` / SK = `INQUIRY#{id}`（新規パーティション）。
 * 通報と同じく対応状況一覧用にGSI7を張るが、パーティション値は
 * `INQUIRY_STATUS#{status}` とし、通報の `REPORT_STATUS#…` とは
 * 衝突しない。gsi7sk は receivedAt（受信日時、ISO 8601）。
 * 添付はファイル本体ではなく名前・種類・サイズのみ保存する。
 *
 * `source: "mail"` は support@・contact@ へ届いたメールの写し
 *（控えのメールボックスを IMAP で読む定期実行
 * `src/batch/inquiryMailPoll.ts` が書く）。id は宛先と Message-ID から
 * 作るので、同じメールが二度届いても1行のまま。
 * メールには種別が無いので `kind` を持たない。
 */
export type InquiryStatus = "open" | "resolved";
export type InquirySource = "form" | "mail";
export type InquiryToAddress = "support" | "contact";

export interface InquiryAttachment {
  name: string;
  type: string;
  size: number;
}

/** One SPF/DKIM/DMARC result as the receiving mail server reported it. */
export type MailAuthResult =
  | "pass"
  | "fail"
  | "softfail"
  | "neutral"
  | "none"
  | "temperror"
  | "permerror"
  | "unknown";

/**
 * What the receiving mail server (Sakura) reported about a mail inquiry's
 * sender authentication, read from its Authentication-Results /
 * ARC-Authentication-Results header by the mailbox poller
 * (`senderAuth` in `src/lib/mailInquiry.ts`). Mail only; the form has no
 * such check, and `POST /inquiries` never accepts this field, so a sender
 * cannot claim a pass. `verdict` is "pass" only when DMARC passed or an
 * aligned SPF/DKIM passed, "fail" when the server reported a failure with
 * no aligned pass, and "unknown" when no trustworthy result was present
 * (including rows stored before this field existed, which have none).
 * A pass proves the sending domain, not the person.
 */
export interface InquirySenderAuth {
  spf: MailAuthResult;
  dkim: MailAuthResult;
  dmarc: MailAuthResult;
  verdict: "pass" | "fail" | "unknown";
}

/**
 * 管理画面からの返信1件。送信に成功したものだけを残し、新しいものほど
 * 後ろに追加する（`replies` は送信順）。本文は管理者が書いた原文。
 */
export interface InquiryReply {
  /** Client-issued id of this send, when the admin page sent one. */
  replyId?: string;
  from: string;
  text: string;
  sentAt: string;
  sentBy: string;
}

export interface InquiryItem {
  itemType: typeof TABLE_ITEM_TYPE.Inquiry;
  pk: string;
  sk: string;
  id: string;
  name: string;
  email: string;
  /** The form's inquiry type. Mail has none. */
  kind?: string;
  subject: string;
  message: string;
  attachments: InquiryAttachment[];
  source: InquirySource;
  toAddress: InquiryToAddress;
  status: InquiryStatus;
  receivedAt: string;
  createdAt: string;
  gsi7pk: string; // `INQUIRY_STATUS#{status}`
  gsi7sk: string; // receivedAt
  resolvedAt?: string;
  resolvedBy?: string;
  /**
   * Mail only, and only when true: the copy is shorter than the mail (a
   * long body, more than 10 attachments, or a mail too large to read whole).
   * The whole mail is in the mailbox.
   */
  truncated?: boolean;
  /** Mail only: the receiving server's SPF/DKIM/DMARC results. */
  senderAuth?: InquirySenderAuth;
  /**
   * DynamoDB TTL (epoch seconds): one year after `receivedAt`. Rows stored
   * before 2026-12-04 have none.
   */
  ttl?: number;
  /** 管理画面から送った返信（送信順）。未送信なら未設定。 */
  replies?: InquiryReply[];
  /** Recorded replyIds, for refusing a duplicate record of one send. */
  replyIds?: Set<string>;
}

/**
 * ブロック記録（9章）。
 * PK = `USER#{blockerId}` / SK = `BLOCK#{blockedId}`
 */
export interface BlockItem {
  itemType: typeof TABLE_ITEM_TYPE.Block;
  pk: string;
  sk: string;
  blockerId: string;
  blockedId: string;
  createdAt: string;
}

/**
 * 日次投稿カウンター（11章・12章）。ユーザー単位・全体単位の両方に使う
 * （全体単位はniarimUserId="GLOBAL"として同じ形で扱う）。日はYouTubeの
 * クォータの1日（太平洋時間の日付）。
 * PK = `COUNTER#{niarimUserId}#PT{yyyymmdd}` / SK = `META`
 */
export interface DailyCounterItem {
  itemType: typeof TABLE_ITEM_TYPE.DailyCounter;
  pk: string;
  sk: string;
  niarimUserId: string;
  date: string; // yyyymmdd（太平洋時間の日付）
  count: number;
  ttl: number; // その日が終わってから2日で自動失効させ、テーブルを肥大化させない
}

/**
 * 統計の掃引の進行状態（statsSweep.ts：重ならないための借り・表の巡回の
 * 続きと完了印）。
 * PK = `BATCHSTATE#STATS_SWEEP` / SK = `STATE`
 */
export interface BatchStateItem {
  itemType: typeof TABLE_ITEM_TYPE.BatchState;
  pk: string;
  sk: string;
  /** Until when the run holding the lease may run (epoch ms). */
  leaseUntil?: number;
  leaseOwner?: string;
  /** Where the unfinished table pass goes on (the Scan's LastEvaluatedKey). */
  passCursor?: Record<string, unknown>;
  passStartedAt?: string;
  lastPassCompletedAt?: string;
}

/**
 * 通報レート制限のカウンター（20章）。通報者×時間窓ごとに1件。
 * TTLで自動失効するため掃除は不要。
 * PK = `REPORTCOUNTER#{reporterId}#{windowId}` / SK = `META`
 */
export interface ReportCounterItem {
  itemType: typeof TABLE_ITEM_TYPE.ReportCounter;
  pk: string;
  sk: string;
  reporterId: string;
  windowId: string;
  count: number;
  ttl: number;
}

/**
 * プッシュ通知の宛先端末（22.7節）。1ユーザーに複数端末がぶら下がる。
 * SKにはトークン本体ではなくSHA-256ハッシュを入れる（テーブルを読める
 * 立場の人間にそのまま送信可能なトークンを晒さないため。送信に使う
 * 実体はtoken属性に持つが、キーに出さないだけでも取り違え事故は減る）。
 * FCMから「無効なトークン」と返された時点で削除する。
 * PK = `USER#{niarimUserId}` / SK = `DEVICE#{tokenHash}`
 */
export interface DeviceTokenItem {
  itemType: typeof TABLE_ITEM_TYPE.DeviceToken;
  pk: string;
  sk: string;
  niarimUserId: string;
  token: string;
  localizedNotifications?: boolean;
  deviceHandledNotices?: boolean;
  platform: "android" | "ios";
  updatedAt: string;
  ttl: number; // 長期間更新されない端末は自動失効させる（180日）
}
/**
 * One message an admin sent to a work's author about moderation
 * (follow-up after a review). The same text is delivered as an in-app
 * notice and, when the author has a stored contact email, by mail.
 * PK = `USER#{authorId}` / SK = `MODERATION_MESSAGE#{sentAt}#{messageId}`.
 * The text is the admin's own wording (Japanese); it must not call the
 * work a violation before a decision is made.
 */
export type ModerationMessageKind = "cleared" | "upheld" | "info";

export interface ModerationMessageItem {
  itemType: typeof TABLE_ITEM_TYPE.ModerationMessage;
  pk: string;
  sk: string;
  messageId: string;
  toUserId: string;
  kind: ModerationMessageKind;
  message: string;
  workId?: string;
  workTitle?: string;
  sentAt: string;
  sentBy: string;
  /** Whether the in-app notice was stored. */
  inAppSent: boolean;
  /** Whether the mail was accepted by Resend (false when no address/key). */
  emailSent: boolean;
}
