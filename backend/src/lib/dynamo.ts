import { createHash } from "node:crypto";
import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import { DynamoDBDocumentClient } from "@aws-sdk/lib-dynamodb";
import { forgetWorksWrittenBy } from "./listWorkCache";

/**
 * DynamoDBクライアント。テーブル名は環境変数`TABLE_NAME`から取る
 * （CDKスタック側でLambdaの環境変数として注入する。lib/niarim-backend-stack.ts参照）。
 */
const client = new DynamoDBClient({});
export const ddb = DynamoDBDocumentClient.from(client, {
  marshallOptions: {
    removeUndefinedValues: true, // GSI属性を省略（undefined）したいケースがあるため
  },
});
// 作品を書き換えたら、このLambdaが一覧のために覚えている作品を忘れる（listWorkCache.ts）。
forgetWorksWrittenBy(ddb);

export function tableName(): string {
  const name = process.env.TABLE_NAME;
  if (!name) throw new Error("TABLE_NAME環境変数が設定されていません");
  return name;
}

// --- キー生成ヘルパー（types.tsのキー設計と対応） ---

export const Keys = {
  work: (workId: string) => ({ pk: `WORK#${workId}`, sk: "META" }),
  workDetail: (workId: string) => ({ pk: `WORK#${workId}`, sk: "DETAIL" }),
  user: (niarimUserId: string) => ({ pk: `USER#${niarimUserId}`, sk: "META" }),
  googleSubLookup: (sub: string) => ({ pk: `GOOGLESUB#${sub}`, sk: "META" }),
  /** A login session, keyed by the hash of its secret (auth.ts). */
  authSession: (niarimUserId: string, secretHash: string) => ({
    pk: `USER#${niarimUserId}`,
    sk: `AUTH_SESSION#${secretHash}`,
  }),
  accountErasureJob: (receipt: string) => ({ pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt }),
  accountErasureReceipt: (receipt: string) => ({ pk: `ACCOUNT_ERASURE#${receipt}`, sk: "META" }),
  accountErasureBoundary: (sub: string) => ({
    pk: `ACCOUNT_ERASURE_BOUNDARY#${createHash("sha256").update(sub).digest("hex")}`,
    sk: "META",
  }),
  /** A Play purchase token is bound to a single account by its SHA256 hash. */
  playPurchaseToken: (hash: string) => ({ pk: `PLAY_PURCHASE#${hash}`, sk: "META" }),
  /** A Microsoft Store subscription item bound to one account by hash. */
  msStorePurchaseItem: (hash: string) => ({ pk: `MSSTORE_PURCHASE#${hash}`, sk: "META" }),
  /** Reward entitlement is server-issued only; clients cannot write this key. */
  rewardEntitlement: (niarimUserId: string, entitlement: string) => ({
    pk: `USER#${niarimUserId}`,
    sk: `ENTITLEMENT#${entitlement}`,
  }),
  /** One compact per-account record for weekly and monthly server visits. */
  recurringMissionState: (userId: string) => ({
    pk: `USER#${userId}`, sk: "RECURRING_MISSIONS_STATE_V1",
  }),
  /** One compact server-clock plaza timer/claim mask per account. */
  plazaMissionState: (userId: string) => ({
    pk: "USER#" + userId, sk: "PLAZA_MISSIONS_STATE_V1",
  }),
  /** One-time スマホ版×Windows版 linkage mission state per account. */
  crossPlatformMissionState: (userId: string) => ({
    pk: `USER#${userId}`, sk: "CROSS_PLATFORM_MISSION_STATE_V1",
  }),
  loginBonusState: (userId: string) => ({
    pk: `USER#${userId}`, sk: "LOGIN_BONUS_STATE",
  }),
  loginBonusMilestone: (userId: string, days: number) => ({
    pk: `USER#${userId}`, sk: `LOGIN_BONUS_MILESTONE#${days}`,
  }),
  /** Operator-issued opal coupon; one partition keeps admin listing a Query. */
  opalCoupon: (code: string) => ({ pk: "OPAL_COUPON", sk: `CODE#${code}` }),
  /** Once-per-account coupon redemption marker. */
  opalCouponRedemption: (userId: string, code: string) => ({
    pk: `USER#${userId}`, sk: `OPAL_COUPON_REDEEMED#${code}`,
  }),
  /** Per-account hourly coupon attempt counter (expires by TTL). */
  opalCouponAttempts: (userId: string, windowId: string) => ({
    pk: `USER#${userId}`, sk: `OPAL_COUPON_ATTEMPTS#${windowId}`,
  }),
  /** Operator-issued opal present. Ids start with a fixed-width time. */
  opalPresent: (presentId: string) => ({ pk: "OPAL_PRESENT", sk: `PRESENT#${presentId}` }),
  /** Small list of presents that are active and not yet expired. */
  opalPresentIndex: () => ({ pk: "OPAL_PRESENT", sk: "ACTIVE" }),
  /** Once-per-account present claim marker. */
  opalPresentClaim: (userId: string, presentId: string) => ({
    pk: `USER#${userId}`, sk: `OPAL_PRESENT_CLAIM#${presentId}`,
  }),
  coinWallet: (niarimUserId: string) => ({
    pk: `USER#${niarimUserId}`, sk: "COIN_WALLET",
  }),
  /** 20 account-owned shards, each containing 24 independent grid bits. */
  creatorGridShard: (userId: string, workGoal: number) => ({
    pk: `USER#${userId}`, sk: `MISSION_GRID#${workGoal}`,
  }),
  /** Once-only marker for each distinct mission achievement event. */
  missionNoticeDedupe: (userId: string, eventId: string) => ({
    pk: `USER#${userId}`, sk: `MISSION_NOTICE_KEY#${eventId}`,
  }),
  /** Newest-first ordered personal activity entry. */
  missionActivity: (userId: string, epochMs: number, eventId: string) => ({
    pk: `USER#${userId}`,
    sk: `MISSION_ACTIVITY#${String(9_999_999_999_999-epochMs).padStart(13,"0")}#${eventId}`,
  }),
  creatorMissionState: (niarimUserId: string) => ({
    pk: `USER#${niarimUserId}`, sk: "MISSION_STATE_V1",
  }),
  /** Server-owned bounded progress scanner; never a spendable coin proof. */
  creatorQualifiedWorksScan: (userId: string) => ({
    pk: `USER#${userId}`, sk: "MISSION_QUALIFIED_WORK_SCAN_V1",
  }),
  /** Persistent per-work bitmask; one tiny item only after a work earns a reward. */
  creatorWorkMissionState: (niarimUserId: string, workId: string, repost = false) => ({
    pk: `USER#${niarimUserId}`, sk: repost
      ? `MISSION_WORK#REPOST#${workId}` : `MISSION_WORK#${workId}`,
  }),
  coinTransaction: (niarimUserId: string, transactionId: string) => ({
    pk: `USER#${niarimUserId}`, sk: `COIN_TX#${transactionId}`,
  }),
  /** Chronological per-user movement journal, written atomically with coins. */
  coinHistory: (userId: string, occurredAtEpochMs: number, id: string) => ({
    pk: `USER#${userId}`,
    sk: `COIN_HISTORY#${String(9_999_999_999_999 - occurredAtEpochMs).padStart(13, "0")}#${id}`,
  }),
  /** Global SSV receipt: a transaction ID is unique across ALL accounts.
   * Short retention is safe only because callback timestamps expire in 7d.
   */
  admobReceipt: (transactionId: string) => ({
    pk: `ADMOB_TX#${transactionId}`, sk: "META",
  }),
  /** One replaceable ad invitation per signed-in account. */
  rewardedAdSession: (niarimUserId: string, nonce?: string) => ({
    pk: `USER#${niarimUserId}`,
    sk: nonce === undefined ? "REWARDED_AD_SESSION" : `REWARDED_AD_SESSION#${nonce}`,
  }),
  rewardAdRateSnapshot: () => ({ pk: "REWARDED_AD_OPTIMIZATION", sk: "RATES" }),
  rewardAdRevenueSnapshot: () => ({ pk: "REWARDED_AD_OPTIMIZATION", sk: "REVENUE" }),
  rewardAdCountryDay: (day: string, country: string) => ({
    pk: "REWARDED_AD_OPTIMIZATION", sk: `DAY#${day}#${country}`,
  }),
  /** One compact per-account per-UTC-day counter only when capped. */
  rewardAdDailyCount: (niarimUserId: string, dayUtc: string) => ({
    pk: `USER#${niarimUserId}`, sk: `REWARDED_AD_DAY#${dayUtc}`,
  }),
  /** The day's double-reward ad chain after the login bonus: the current
   * single-use ticket, the Japan day it belongs to and the grants so far. */
  loginAdDouble: (niarimUserId: string) => ({
    pk: `USER#${niarimUserId}`, sk: "LOGIN_AD_DOUBLE",
  }),

  periodBookmarkScore: (workId: string, period: string, windowId: string) => ({
    pk: "BOOKMARK_PERIOD#" + period.toUpperCase() + "#" + windowId + "#" + workId,
    sk: "META",
  }),
  periodRepostScore: (workId: string, period: string, windowId: string) => ({
    pk: "REPOST_PERIOD#" + period.toUpperCase() + "#" + windowId + "#" + workId,
    sk: "META",
  }),
  repostRankingScore: (workId: string) => ({
    pk: `REPOST_RANKING#${workId}`, sk: "META",
  }),
  bookmark: (niarimUserId: string, workId: string) => ({
    pk: `USER#${niarimUserId}`,
    sk: `BOOKMARK#${workId}`,
  }),
  repost: (niarimUserId: string, workId: string) => ({
    pk: `USER#${niarimUserId}`,
    sk: `REPOST#${workId}`,
  }),
  /** A bookmark's time-ordered key ([at] is the record's `bookmarkedAt`). */
  bookmarkTime: (niarimUserId: string, at: string, workId: string) => ({
    pk: `USER#${niarimUserId}`,
    sk: `BOOKMARK_TIME#${at}#${workId}`,
  }),
  /** A repost's time-ordered key ([at] is the record's `repostedAt`). */
  repostTime: (niarimUserId: string, at: string, workId: string) => ({
    pk: `USER#${niarimUserId}`,
    sk: `REPOST_TIME#${at}#${workId}`,
  }),
  /** Present once every bookmark and repost has its time-ordered key. */
  ownListTimeKeysReady: () => ({ pk: "OWN_LIST_TIME_KEYS", sk: "META" }),
  followerRecord: (targetId: string, followerId: string) => ({
    pk: `USER#${targetId}`,
    sk: `FOLLOWER#${followerId}`,
  }),
  followingRecord: (followerId: string, targetId: string) => ({
    pk: `USER#${followerId}`,
    sk: `FOLLOWING#${targetId}`,
  }),
  /** お問い合わせ記録。1件の問い合わせが1アイテム（新規パーティション）。 */
  inquiry: (inquiryId: string) => ({ pk: "INQUIRY", sk: `INQUIRY#${inquiryId}` }),
  report: (workId: string, reporterId: string, createdAt: string) => ({
    pk: `WORK#${workId}`,
    sk: `REPORT#${reporterId}#${createdAt}`,
  }),
  block: (blockerId: string, blockedId: string) => ({
    pk: `USER#${blockerId}`,
    sk: `BLOCK#${blockedId}`,
  }),
  /** YouTubeへ上げる前に取った投稿枠の予約（期限つき、TTLで消える）。 */
  postReservation: (niarimUserId: string, reservationId: string) => ({
    pk: `USER#${niarimUserId}`,
    sk: `POST_RESERVATION#${reservationId}`,
  }),
  /**
   * 11章・12章：投稿枠の日次カウンター。日はYouTubeのクォータの1日
   * （太平洋時間の日付、`youtubeQuotaDay`）。以前はUTCの日付で
   * `COUNTER#{id}#{yyyymmdd}`だったので、`PT`を付けて別のキーにしてある
   * （切り替えた日に、UTCの日のカウンターを太平洋時間の別の日として
   * 数えないため）。
   */
  dailyCounter: (niarimUserId: string, youtubeQuotaDay: string) => ({
    pk: `COUNTER#${niarimUserId}#PT${youtubeQuotaDay}`,
    sk: "META",
  }),
  /**
   * The hourly statistics sweep's lease and table pass (statsSweep.ts).
   * No GSI attributes.
   */
  statsSweepState: () => ({ pk: "BATCHSTATE#STATS_SWEEP", sk: "STATE" }),
  /**
   * When the statistics sweep looks at a work next (`dueIso` = that time,
   * statsDue.ts). One partition, read up to the current time. No GSI
   * attributes.
   */
  statsDue: (dueIso: string, workId: string) => ({ pk: "STATS_DUE", sk: `${dueIso}#${workId}` }),
  /** Progress of the daily YouTube status check (youtubeStatusCheck.ts). */
  youtubeStatusCheck: () => ({ pk: "BATCHSTATE#YOUTUBE_STATUS", sk: "META" }),
  /**
   * The lease that keeps two runs of the inquiry mailbox poller
   * (inquiryMailPoll.ts) from reading the mailbox at once. No GSI
   * attributes; deleted by TTL after the lease.
   */
  inquiryMailPollLock: () => ({ pk: "BATCHSTATE#INQUIRY_MAIL_POLL", sk: "LOCK" }),
  /**
   * How many runs in a row could not read one mail of the copy mailbox
   * (its UIDVALIDITY and UID). No GSI attributes; deleted by TTL.
   */
  inquiryMailAttempt: (uidValidity: string, uid: number) => ({
    pk: "BATCHSTATE#INQUIRY_MAIL_POLL",
    sk: `ATTEMPT#${uidValidity}#${uid}`,
  }),
  /**
   * The YouTube Data API units the servers used on a Pacific day (yyyymmdd,
   * `youtubeQuotaDay`), shared by every instance (youtubeQuotaBudget.ts).
   * No GSI attributes; deleted by TTL three days after the day.
   */
  youtubeQuotaDay: (day: string) => ({ pk: `YOUTUBE_QUOTA#${day}`, sk: "DAY" }),
  /**
   * A work taken off the plaza in one hour (`bucket` = the hour's ISO
   * start), so the lists can read works eventually consistently
   * (recentHides.ts). No GSI attributes; deleted by TTL a day later.
   */
  recentHide: (bucket: string, workId: string) => ({ pk: `RECENT_HIDES#${bucket}`, sk: `WORK#${workId}` }),
  /**
   * One change the following feed must see (feedChanges.ts), in the UTC day
   * it was noted (yyyymmdd), ordered by time. No GSI attributes; deleted by
   * TTL three days later.
   */
  feedChange: (day: string, sortKey: string) => ({ pk: `FEED_CHANGES#${day}`, sk: sortKey }),
  /** Which closed period ranking windows the ranking missions have settled. */
  rankingSettlement: () => ({ pk: "BATCHSTATE#RANKING_SETTLEMENT", sk: "META" }),
  /** Daily moderation mail / AI counters (JST day, expire by TTL). */
  moderationDaily: (yyyymmdd: string) => ({
    pk: `MODERATION_DAILY#${yyyymmdd}`, sk: "META",
  }),
  /** Moderation settings changed from the admin page (the AI triage mode). */
  moderationSettings: () => ({ pk: "MODERATION_SETTINGS", sk: "META" }),
  /** Last report mail for one target (`WORK#id` / `USER#id`), expires by TTL. */
  moderationNotice: (targetPk: string) => ({
    pk: `MODERATION_NOTICE#${targetPk}`, sk: "META",
  }),
  /**
   * 通報レート制限用の窓カウンター（20章）。窓ごとに別アイテムへ分けて
   * おり、ADDによる原子的インクリメント＋TTLで自動失効させる。
   */
  reportCounter: (reporterId: string, windowId: string) => ({
    pk: `REPORTCOUNTER#${reporterId}#${windowId}`,
    sk: "META",
  }),
  /** 22.7節：プッシュ通知の端末トークン。1ユーザーに複数端末ぶら下がる。 */
  deviceOwner: (tokenHash: string) => ({
    pk: `DEVICE_OWNER#${tokenHash}`, sk: "META",
  }),
  deviceToken: (niarimUserId: string, tokenHash: string) => ({
    pk: `USER#${niarimUserId}`,
    sk: `DEVICE#${tokenHash}`,
  }),
} as const;

/** 全体投稿カウンター専用のNIARIM User ID（12章：全体上限も同じ形で扱う）。 */
export const GLOBAL_COUNTER_USER_ID = "GLOBAL";
