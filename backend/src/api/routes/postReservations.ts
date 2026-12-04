import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { authenticate, getUser } from "../../lib/auth";
import { assertPostingAllowed } from "../../lib/moderation";
import { postingMembershipTier } from "../../lib/postingTier";
import {
  cancelPostReservation,
  createPostReservation,
  isPostReservationId,
  isPostReservationRequestId,
} from "../../lib/postReservation";
import { parseJsonObject } from "../../lib/request";
import { APP_THUMBNAIL_UNITS, chargeYoutubeQuota } from "../../lib/youtubeQuotaBudget";
import { badRequest, created, forbidden, noContent } from "../../lib/response";

function authorization(event: APIGatewayProxyEventV2) {
  return event.headers["authorization"] ?? event.headers["Authorization"];
}

/**
 * `POST /me/post-reservations`：YouTubeへアップロードを始める前に、その日の
 * 投稿枠を取って予約する。本文は任意で`{ requestId }`（アプリが付ける再送用の
 * ID。同じIDで送り直すと同じ予約を返し、投稿枠を2回取らない）。
 *
 * `customThumbnail`（任意の真偽値）は、アプリが自分でサムネイルを設定するか。
 *
 * `GET /me/post-quota`・`POST /works`と同じ順で確かめる：利用者の記録を読み、
 * 投稿を停止しているアカウントは`POSTING_SUSPENDED`（403）。投稿枠が無ければ
 * `POST_QUOTA_EXCEEDED`（409、`resetsAt`つき）。
 */
export async function createMyPostReservation(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(authorization(event));
  const body = parseJsonObject(event.body, { allowEmpty: true });
  if (
    body.requestId !== undefined &&
    !isPostReservationRequestId(body.requestId)
  ) {
    badRequest("requestIdが不正です", "INVALID_REQUEST_ID");
  }
  if (
    body.customThumbnail !== undefined &&
    typeof body.customThumbnail !== "boolean"
  ) {
    badRequest("customThumbnailが不正です", "INVALID_CUSTOM_THUMBNAIL");
  }
  const user = await getUser(auth.niarimUserId);
  if (!user) forbidden("NIARIMユーザー情報を取得できませんでした");
  assertPostingAllowed(user);

  const { reservation, resetsAt, created: isNew } = await createPostReservation(
    auth.niarimUserId,
    postingMembershipTier(auth.membershipTier, user.membershipTier),
    body.requestId as string | undefined,
    new Date(),
  );
  // The app sets a custom thumbnail itself with the poster's sign-in
  // (thumbnails.set and processing checks). The server cannot stop those
  // calls, so it counts them in the day's YouTube quota now, once per
  // reservation (youtubeQuotaBudget.ts). An app that does not say counts as
  // setting one.
  if (isNew && body.customThumbnail !== false) {
    await chargeYoutubeQuota("app", APP_THUMBNAIL_UNITS);
  }
  return created({
    reservationId: reservation.reservationId,
    createdAt: reservation.createdAt,
    expiresAt: reservation.expiresAt,
    resetsAt: resetsAt.toISOString(),
  });
}

/**
 * `DELETE /me/post-reservations/{reservationId}`：アップロードをやめたとき、
 * 予約を取り消して予約した日の投稿枠を戻す。無い・使った・取り消し済みの
 * 予約でも204（戻すのは1回だけ）。
 */
export async function cancelMyPostReservation(
  event: APIGatewayProxyEventV2,
  reservationId: string,
) {
  const auth = await authenticate(authorization(event));
  if (!isPostReservationId(reservationId)) {
    badRequest("reservationIdの形式が不正です", "INVALID_RESERVATION_ID");
  }
  await cancelPostReservation(auth.niarimUserId, reservationId, new Date());
  return noContent();
}
