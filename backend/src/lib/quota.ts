import {
  ConditionalCheckFailedException,
  TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import {
  TransactWriteCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import type { TransactWriteCommandInput } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys, GLOBAL_COUNTER_USER_ID } from "./dynamo";
import type { MembershipTier } from "./types";
import { conflict } from "./response";
import { isActiveRewardEntitlement, resolvePostMembershipTier, type RewardEntitlementName } from "./rewardEntitlement";
import { batchGetItems, itemKey } from "./batchGetItems";
import { nextYoutubeQuotaReset, youtubeQuotaDay } from "./youtubeQuotaDay";

/** 投稿枠の予約と同じトランザクションで書く、ほかの書き込み。 */
export type PostQuotaTransactItem = NonNullable<
  TransactWriteCommandInput["TransactItems"]
>[number];

/** 11.1節の初期仕様。 */
export const DAILY_POST_LIMIT_PER_USER: Record<MembershipTier, number> = {
  free: 1,
  premium: 3,
};

/**
 * 11.1節：NIARIM全体の1日あたり投稿上限（YouTubeの`videos.insert`の
 * 100件/日と同じ数）。
 *
 * 投稿枠の「1日」は、利用者ごと・全体ともYouTubeのクォータの1日
 * （太平洋時間の0時から次の0時まで。`youtubeQuotaDay`）。YouTubeの100件が
 * 戻るのと同じ時刻に、NIARIMの枠も戻る。
 */
export const DAILY_POST_LIMIT_GLOBAL = 100;

/**
 * カウンターTTL：その日が終わって（次の太平洋時間の0時から）2日で自動失効
 * させる。その日のうちは必ず残る（夏時間の切り替えで1日が25時間の日も）。
 */
const COUNTER_TTL_DAYS_AFTER_DAY = 2;

/** [resetsAt]（その日が終わる時刻）から決めた、カウンターの失効時刻（秒）。 */
export function postCounterTtl(resetsAt: Date): number {
  return (
    Math.floor(resetsAt.getTime() / 1000) +
    COUNTER_TTL_DAYS_AFTER_DAY * 24 * 60 * 60
  );
}

/** 投稿枠を予約した日（解放するときに同じ日のカウンターを戻すため）。 */
export interface PostQuotaReservation {
  /** 予約したYouTubeのクォータの1日（太平洋時間の日付、yyyymmdd）。 */
  day: string;
  /** その日の枠が戻る時刻（次の太平洋時間の0時）。 */
  resetsAt: Date;
}

/** 投稿枠が尽きたときの409（`POST_QUOTA_EXCEEDED`）。[resetsAt]も返す。 */
function postQuotaExceeded(resetsAt: Date): never {
  conflict(
    "1日の投稿の上限に達しています。YouTubeの1日が切り替わる時刻（米国太平洋時間の0時）から、また投稿できます。",
    "POST_QUOTA_EXCEEDED",
    { resetsAt: resetsAt.toISOString() },
  );
}

/**
 * 12.2節「投稿枠の原子的な予約」。
 *
 * ユーザー単位・全体単位の両カウンターを、DynamoDBの条件付き書き込み
 * （`ConditionExpression`）で「上限未満の場合のみインクリメント」する
 * ことでアトミックに予約する。`TransactWriteItems`で2件を同時に更新し、
 * どちらかが上限超過なら両方ロールバックされる（中途半端に片方だけ
 * 加算される事態を防ぐ）。
 *
 * 上限に達している場合は409（`POST_QUOTA_EXCEEDED`、枠が戻る時刻
 * `resetsAt`つき）を投げる（アプリが「何時からまた投稿できるか」の文へ
 * 変える。11.3節）。予約した日（[PostQuotaReservation]）を返すので、
 * 解放するときは同じ日を`releasePostQuota`へ渡す。
 *
 * [extra]は2つのカウンターと同じトランザクションで書くほかの書き込み
 * （アップロード前の投稿の予約の記録）。[extra]の条件で取り消されたときは、
 * 受け取った`TransactionCanceledException`をそのまま投げる（呼び出し元が
 * 理由を調べる）。
 */
export async function reservePostQuota(
  niarimUserId: string,
  tier: MembershipTier,
  now: Date = new Date(),
  extra: readonly PostQuotaTransactItem[] = [],
): Promise<PostQuotaReservation> {
  const date = youtubeQuotaDay(now);
  const resetsAt = nextYoutubeQuotaReset(now);
  // Use only entitlements obtained from the authenticated, server-side NIARIM ID.
  // An expired/paused reward reverts to free quota, but previously posted
  // works and the already-used daily counter remain unchanged.
  const effectiveTier = await resolvePostMembershipTier(niarimUserId, tier, now);
  const userLimit = DAILY_POST_LIMIT_PER_USER[effectiveTier];
  const ttl = postCounterTtl(resetsAt);

  const userKey = Keys.dailyCounter(niarimUserId, date);
  const globalKey = Keys.dailyCounter(GLOBAL_COUNTER_USER_ID, date);

  try {
    await ddb.send(
      new TransactWriteCommand({
        TransactItems: [
          {
            Update: {
              TableName: tableName(),
              Key: userKey,
              UpdateExpression:
                "SET niarimUserId = :uid, #d = :date, itemType = :type, #ttl = :ttl ADD #c :one",
              ConditionExpression: "attribute_not_exists(#c) OR #c < :limit",
              ExpressionAttributeNames: { "#c": "count", "#d": "date", "#ttl": "ttl" },
              ExpressionAttributeValues: {
                ":one": 1,
                ":limit": userLimit,
                ":uid": niarimUserId,
                ":date": date,
                ":type": "DAILY_COUNTER",
                ":ttl": ttl,
              },
            },
          },
          {
            Update: {
              TableName: tableName(),
              Key: globalKey,
              UpdateExpression:
                "SET niarimUserId = :uid, #d = :date, itemType = :type, #ttl = :ttl ADD #c :one",
              ConditionExpression: "attribute_not_exists(#c) OR #c < :limit",
              ExpressionAttributeNames: { "#c": "count", "#d": "date", "#ttl": "ttl" },
              ExpressionAttributeValues: {
                ":one": 1,
                ":limit": DAILY_POST_LIMIT_GLOBAL,
                ":uid": GLOBAL_COUNTER_USER_ID,
                ":date": date,
                ":type": "DAILY_COUNTER",
                ":ttl": ttl,
              },
            },
          },
          ...extra,
        ],
      }),
    );
  } catch (err) {
    if (
      err instanceof TransactionCanceledException &&
      (err.CancellationReasons ?? [])
        .slice(2)
        .some((reason) => reason?.Code === "ConditionalCheckFailed")
    ) {
      throw err;
    }
    if (
      err instanceof TransactionCanceledException ||
      err instanceof ConditionalCheckFailedException
    ) {
      postQuotaExceeded(resetsAt);
    }
    throw err;
  }
  return { day: date, resetsAt };
}

/** 今日の投稿枠の残り（`GET /me/post-quota`の応答）。 */
export interface PostQuotaStatus {
  /** この利用者の1日の上限（会員種別・特典で決まる）。 */
  limit: number;
  /** この利用者が今日（YouTubeのクォータの1日）すでに使った数。 */
  used: number;
  /** 今投稿できる数。利用者の残りとNIARIM全体の残りの小さい方（0以上）。 */
  remaining: number;
  /**
   * 今日の枠が戻る時刻（次の太平洋時間の0時、ISO 8601のUTC）。アプリは
   * 投稿できなくなったとき「何時からまた投稿できるか」をこれで出す。
   */
  resetsAt: string;
}

/**
 * 今日の投稿枠を読むだけ（書き込まない）。アプリはYouTubeへアップロードする
 * 前にこれを見て、枠が無ければアップロードを始めない（アップロードした後で
 * `POST /works`が409になり、動画だけがYouTubeに残るのを防ぐ）。
 *
 * カウンターのキー・日付・会員種別の決め方は`reservePostQuota`と同じ。
 * 決めるのは今までどおり`reservePostQuota`の条件付き書き込みで、ここは目安
 * （読んでからアップロードし終えるまでに、別の端末の投稿で枠が埋まることは
 * ある）。利用者・全体のカウンターと無料会員の権利情報を、強整合性のBatchGet 1回で読む。
 */
export async function readPostQuota(
  niarimUserId: string,
  tier: MembershipTier,
  now: Date = new Date(),
): Promise<PostQuotaStatus> {
  const date = youtubeQuotaDay(now);
  const userCounterKey = Keys.dailyCounter(niarimUserId, date);
  const globalCounterKey = Keys.dailyCounter(GLOBAL_COUNTER_USER_ID, date);
  const entitlementTargets: RewardEntitlementName[] = tier === "premium"
    ? []
    : ["communityPostQuota", "fullPremium"];
  const entitlementKeys = entitlementTargets.map((target) =>
    Keys.rewardEntitlement(niarimUserId, target));
  // One strongly-consistent BatchGet replaces four independent GetItem
  // requests (two entitlements and two counters) without changing quota truth.
  const rows = await batchGetItems(
    [...entitlementKeys, userCounterKey, globalCounterKey],
    { consistentRead: true },
  );
  const effectiveTier = tier === "premium" || entitlementTargets.some((target) => {
    const key = Keys.rewardEntitlement(niarimUserId, target);
    return isActiveRewardEntitlement(rows.get(itemKey(key)), target, now);
  }) ? "premium" : "free";
  const countOf = (key: { pk: string; sk: string }) => {
    const count = rows.get(itemKey(key))?.count;
    return typeof count === "number" && Number.isSafeInteger(count) && count > 0
      ? count : 0;
  };
  const used = countOf(userCounterKey);
  const globalUsed = countOf(globalCounterKey);
  const limit = DAILY_POST_LIMIT_PER_USER[effectiveTier];
  const remaining = Math.max(
    0,
    Math.min(limit - used, DAILY_POST_LIMIT_GLOBAL - globalUsed),
  );
  return {
    limit,
    used,
    remaining,
    resetsAt: nextYoutubeQuotaReset(now).toISOString(),
  };
}

/**
 * 予約した投稿枠を解放する（12.2節：YouTubeアップロード自体が失敗した
 * 場合に、予約済みカウンターを1つ戻す）。ConditionExpressionで0未満に
 * ならないようにガードする。
 *
 * [day]は`reservePostQuota`が返した予約の日。予約の直後に太平洋時間の0時を
 * またいでも、予約した日のカウンターを戻す（省くと今の日）。
 */
export async function releasePostQuota(
  niarimUserId: string,
  day: string = youtubeQuotaDay(new Date()),
): Promise<void> {
  const date = day;
  // ユーザー単位と全体の2カウンターは互いに独立で、どちらも best-effort。
  // 直列にawaitするとDynamoDBへの往復が2回ぶん待ち時間になるため並列に送る。
  await Promise.all(
    [
      Keys.dailyCounter(niarimUserId, date),
      Keys.dailyCounter(GLOBAL_COUNTER_USER_ID, date),
    ].map((key) =>
      ddb
        .send(
          new UpdateCommand({
            TableName: tableName(),
            Key: key,
            UpdateExpression: "ADD #c :minusOne",
            ConditionExpression: "attribute_exists(#c) AND #c > :zero",
            ExpressionAttributeNames: { "#c": "count" },
            ExpressionAttributeValues: { ":minusOne": -1, ":zero": 0 },
          }),
        )
        .catch((err: unknown) => {
          // 既に0まで戻っている等は無視してよい（解放は best-effort）。
          if (!(err instanceof ConditionalCheckFailedException)) throw err;
        }),
    ),
  );
}
