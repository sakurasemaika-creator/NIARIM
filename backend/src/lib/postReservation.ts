import { createHash, randomBytes } from "node:crypto";
import {
  ConditionalCheckFailedException,
  TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import type { TransactWriteCommandInput } from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import { conflict } from "./response";
import { releasePostQuota, reservePostQuota } from "./quota";
import { nextYoutubeQuotaReset, youtubeQuotaDay } from "./youtubeQuotaDay";
import type { MembershipTier } from "./types";

/**
 * 投稿枠の予約。アプリはYouTubeへアップロードを始める前に予約し（その日の
 * 投稿枠もここで取る）、アップロードし終えたら予約のIDを添えて`POST /works`で
 * 登録する。アップロードにどれだけ時間がかかっても、予約した後に上げた動画
 * なら受け付ける（予約が無い登録は今までどおり15分以内の動画だけ）。
 *
 * 予約は利用者のパーティション（`USER#{id}`）に1件ずつ置く。インデックスは
 * 使わない。状態は`open`（使える）→`used`（作品の登録に使った）または
 * `cancelled`（取り消して投稿枠を戻した）。期限を過ぎた`open`の予約は使えず、
 * 投稿枠も戻らない（取り消せば戻る）。
 */
export const POST_RESERVATION_ITEM_TYPE = "POST_RESERVATION";

/** 予約を使える長さ。 */
export const POST_RESERVATION_LIFETIME_MS = 24 * 60 * 60 * 1000;

/** 期限の後、TTLで消えるまでの長さ（作ってから3日）。 */
const POST_RESERVATION_KEEP_AFTER_EXPIRY_S = 2 * 24 * 60 * 60;

export type PostReservationStatus = "open" | "used" | "cancelled";

export interface PostReservationItem {
  pk: string;
  sk: string;
  itemType: typeof POST_RESERVATION_ITEM_TYPE;
  niarimUserId: string;
  reservationId: string;
  /** アプリが付けた再送用のID（付けなかったときは無い）。 */
  requestId?: string;
  status: PostReservationStatus;
  /**
   * 投稿枠を取ったYouTubeのクォータの1日（`reservePostQuota`の`day`。太平洋時間の
   * 日付、yyyymmdd）。取り消すとこの日の枠を戻す。
   */
  quotaDay: string;
  createdAt: string;
  createdAtEpochMs: number;
  expiresAt: string;
  expiresAtEpochMs: number;
  ttl: number;
  /** 登録に使った作品（`used`のとき）。 */
  workId?: string;
  usedAt?: string;
  cancelledAt?: string;
}

type TransactItem = NonNullable<TransactWriteCommandInput["TransactItems"]>[number];

const RESERVATION_ID_FORMAT = /^[0-9a-f]{32}$/;
const REQUEST_ID_FORMAT = /^[A-Za-z0-9-]{8,64}$/;

export function isPostReservationId(value: unknown): value is string {
  return typeof value === "string" && RESERVATION_ID_FORMAT.test(value);
}

export function isPostReservationRequestId(value: unknown): value is string {
  return typeof value === "string" && REQUEST_ID_FORMAT.test(value);
}

/**
 * 予約のID。再送用のIDがあれば、利用者とそのIDから決まるIDにする（同じIDで
 * 送り直すと同じ予約になり、投稿枠を2回取らない）。無ければ乱数。
 */
export function postReservationIdFor(
  niarimUserId: string,
  requestId?: string,
): string {
  if (requestId === undefined) return randomBytes(16).toString("hex");
  return createHash("sha256")
    .update(`${niarimUserId}\n${requestId}`)
    .digest("hex")
    .slice(0, 32);
}

/** 利用者の予約を強い整合性で読む。無い・別の利用者の物は`undefined`。 */
export async function readPostReservation(
  niarimUserId: string,
  reservationId: string,
): Promise<PostReservationItem | undefined> {
  const result = await ddb.send(
    new GetCommand({
      TableName: tableName(),
      Key: Keys.postReservation(niarimUserId, reservationId),
      ConsistentRead: true,
    }),
  );
  const item = result?.Item;
  if (
    item?.itemType !== POST_RESERVATION_ITEM_TYPE ||
    item.niarimUserId !== niarimUserId
  ) {
    return undefined;
  }
  return item as PostReservationItem;
}

/**
 * 作品の登録に使える予約か確かめる。無い・使った・取り消した予約は
 * `RESERVATION_INVALID`、期限を過ぎた予約は`RESERVATION_EXPIRED`（どちらも409）。
 */
export function usablePostReservation(
  reservation: PostReservationItem | undefined,
  now: Date,
): PostReservationItem {
  if (
    !reservation ||
    reservation.status !== "open" ||
    typeof reservation.createdAtEpochMs !== "number"
  ) {
    conflict(
      "投稿の予約が見つからないか、すでに使われています。もう一度投稿してください",
      "RESERVATION_INVALID",
    );
  }
  if (
    typeof reservation.expiresAtEpochMs !== "number" ||
    reservation.expiresAtEpochMs <= now.getTime()
  ) {
    conflict(
      "投稿の予約の期限が切れています。もう一度投稿してください",
      "RESERVATION_EXPIRED",
    );
  }
  return reservation;
}

/** 予約と、今の投稿枠が戻る時刻（次の太平洋時間の0時）。 */
export interface CreatedPostReservation {
  reservation: PostReservationItem;
  resetsAt: Date;
  /** False when the same requestId's earlier reservation came back. */
  created: boolean;
}

/**
 * 予約を作り、その日の投稿枠を取る（予約の書き込みと2つのカウンターを
 * `reservePostQuota`の1つのトランザクションで）。同じ`requestId`で送り直した
 * ときは、前に作った予約をそのまま返す（投稿枠は取らない）。その予約が
 * 使えなくなっていれば409。投稿枠が無ければ`POST_QUOTA_EXCEEDED`
 * （`resetsAt`つき）。
 */
export async function createPostReservation(
  niarimUserId: string,
  tier: MembershipTier,
  requestId: string | undefined,
  now: Date = new Date(),
): Promise<CreatedPostReservation> {
  const reservationId = postReservationIdFor(niarimUserId, requestId);
  const createdAtEpochMs = now.getTime();
  const expiresAtEpochMs = createdAtEpochMs + POST_RESERVATION_LIFETIME_MS;
  const item: PostReservationItem = {
    ...Keys.postReservation(niarimUserId, reservationId),
    itemType: POST_RESERVATION_ITEM_TYPE,
    niarimUserId,
    reservationId,
    ...(requestId === undefined ? {} : { requestId }),
    status: "open",
    // `reservePostQuota`が同じ[now]で決める日と同じ。
    quotaDay: youtubeQuotaDay(now),
    createdAt: new Date(createdAtEpochMs).toISOString(),
    createdAtEpochMs,
    expiresAt: new Date(expiresAtEpochMs).toISOString(),
    expiresAtEpochMs,
    ttl:
      Math.floor(expiresAtEpochMs / 1000) + POST_RESERVATION_KEEP_AFTER_EXPIRY_S,
  };
  try {
    const quota = await reservePostQuota(niarimUserId, tier, now, [
      {
        Put: {
          TableName: tableName(),
          Item: item,
          ConditionExpression: "attribute_not_exists(pk)",
        },
      },
    ]);
    return { reservation: item, resetsAt: quota.resetsAt, created: true };
  } catch (err) {
    if (requestId !== undefined) {
      // 前に同じ再送用のIDで作った予約があれば、それを返す（取り消しの理由が
      // 予約の書き込みでも、投稿枠でも）。
      const existing = await readPostReservation(niarimUserId, reservationId);
      if (existing) {
        return {
          reservation: usablePostReservation(existing, now),
          resetsAt: nextYoutubeQuotaReset(now),
          created: false,
        };
      }
    }
    if (err instanceof TransactionCanceledException) {
      conflict(
        "ほかの予約の処理と重なったため、予約できませんでした。もう一度お試しください",
        "RESERVATION_CONFLICT",
      );
    }
    throw err;
  }
}

/**
 * 作品の登録と同じトランザクションで予約を使う書き込み。使える（`open`で
 * 期限内の）利用者自身の予約でなければ取り消される（1つの予約で登録できる
 * 作品は1つ）。
 */
export function consumePostReservation(
  niarimUserId: string,
  reservationId: string,
  workId: string,
  now: Date,
): TransactItem {
  return {
    Update: {
      TableName: tableName(),
      Key: Keys.postReservation(niarimUserId, reservationId),
      UpdateExpression: "SET #st = :used, workId = :work, usedAt = :at",
      ConditionExpression:
        "itemType = :type AND niarimUserId = :uid AND #st = :open AND expiresAtEpochMs > :nowMs",
      ExpressionAttributeNames: { "#st": "status" },
      ExpressionAttributeValues: {
        ":used": "used",
        ":open": "open",
        ":work": workId,
        ":at": now.toISOString(),
        ":type": POST_RESERVATION_ITEM_TYPE,
        ":uid": niarimUserId,
        ":nowMs": now.getTime(),
      },
    },
  };
}

/**
 * 予約を取り消し、予約した日の投稿枠を1つ戻す。使える（`open`の）予約だけ
 * （期限を過ぎていても取り消せる）。無い・使った・取り消し済みの予約では
 * 何もしない（戻すのは1回だけ）。取り消したら`true`。
 */
export async function cancelPostReservation(
  niarimUserId: string,
  reservationId: string,
  now: Date = new Date(),
): Promise<boolean> {
  let cancelled: Record<string, unknown> | undefined;
  try {
    const result = await ddb.send(
      new UpdateCommand({
        TableName: tableName(),
        Key: Keys.postReservation(niarimUserId, reservationId),
        UpdateExpression: "SET #st = :cancelled, cancelledAt = :at",
        ConditionExpression:
          "itemType = :type AND niarimUserId = :uid AND #st = :open",
        ExpressionAttributeNames: { "#st": "status" },
        ExpressionAttributeValues: {
          ":cancelled": "cancelled",
          ":open": "open",
          ":at": now.toISOString(),
          ":type": POST_RESERVATION_ITEM_TYPE,
          ":uid": niarimUserId,
        },
        ReturnValues: "ALL_NEW",
      }),
    );
    cancelled = result?.Attributes;
  } catch (err) {
    if (err instanceof ConditionalCheckFailedException) return false;
    throw err;
  }
  const quotaDay = cancelled?.quotaDay;
  // 状態を先に`cancelled`へ変えているので、送り直しても2回は戻さない。
  // 予約した日が分からない記録では、別の日の枠を戻さないよう何もしない。
  if (typeof quotaDay === "string" && /^\d{8}$/.test(quotaDay)) {
    await releasePostQuota(niarimUserId, quotaDay);
  }
  return true;
}
