import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  ConditionalCheckFailedException,
  TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import {
  GetCommand,
  PutCommand,
  TransactWriteCommand,
} from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { authenticate, cacheChannelInfo, getUser } from "../../lib/auth";
import { postingMembershipTier } from "../../lib/postingTier";
import { releasePostQuota, reservePostQuota } from "../../lib/quota";
import {
  consumePostReservation,
  isPostReservationId,
  readPostReservation,
  usablePostReservation,
} from "../../lib/postReservation";
import {
  getVideoSnippet,
  getOwnChannelInfo,
  verifyReservedVideoOwnership,
  verifyVideoOwnership,
} from "../../lib/youtube";
import {
  APP_THUMBNAIL_UNITS,
  chargeYoutubeQuota,
  takeYoutubeQuotaOrPause,
} from "../../lib/youtubeQuotaBudget";
import { badRequest, conflict, created, forbidden } from "../../lib/response";
import { YOUTUBE_UNPUBLISHED_PARTITION } from "../../lib/youtubeStatus";
import { parseJsonObject } from "../../lib/request";
import type { WorkItem } from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";
import type { WorkWithProjectMetadata } from "../../lib/workProjectMetadata";
import { withAuthor } from "../../lib/authorProfiles";
import { toPublicWork } from "./_publicWork";
import { recordMissionAchievement } from "../../lib/missionNotifications";
import { assertPostingAllowed } from "../../lib/moderation";
import { statsDueMarkerFor } from "../../lib/statsDue";
import { feedChangeForListedWork, noteFeedChanges } from "../../lib/feedChanges";
import { exceedsGraphemes } from "../../lib/textLength";
import { assertOperatorNgAllowed } from "../../lib/operatorNg";

interface CreateWorkRequestBody {
  youtubeVideoId: string;
  youtubeAccessToken: string;
  scheduledPublishAt?: string;
  title?: string;
  description?: string;
  isShort?: boolean;
  isNiarimPublished?: boolean;
  containsGenerativeAiImageOrVideo?: boolean;
  projectFps?: number;
  projectFrameCount?: number;
  projectWorkSeconds?: number;
  projectCreatedAt?: string;
  projectCanvasWidth?: number;
  projectCanvasHeight?: number;
  /** アップロードの前に取った投稿枠の予約（`POST /me/post-reservations`）。 */
  reservationId?: string;
}

function isYoutubeVisible(status: WorkItem["youtubePrivacyStatus"]) {
  return status !== "private" && status !== "deleted";
}

export async function createWork(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const body = parseBody(event.body);

  // YouTube's returned video id is the NIARIM work id / idempotency key.
  // Resolve an existing item before making any YouTube calls so a client that lost
  // the first POST response can safely retry without re-validating or consuming quota.
  // Use a strongly consistent read: an eventually consistent miss immediately after
  // a successful first POST would otherwise send the retry through YouTube/quota work
  // again and can turn a harmless lost response into a misleading conflict.
  const existingResult = await ddb.send(
    new GetCommand({
      TableName: tableName(),
      Key: Keys.work(body.youtubeVideoId),
      ConsistentRead: true,
    }),
  );
  const existingRaw = existingResult.Item;
  if (existingRaw?.itemType === "WORK_TOMBSTONE") {
    conflict(
      "この動画はNIARIMから削除済みのため再登録できません",
      "WORK_DELETED",
    );
  }
  if (existingRaw && existingRaw.itemType !== TABLE_ITEM_TYPE.Work) {
    conflict(
      "この動画IDは既に別のデータで使用されています",
      "VIDEO_REGISTRATION_CONFLICT",
    );
  }
  const existing = existingRaw as WorkWithProjectMetadata | undefined;
  if (existing) {
    if (existing.authorId !== auth.niarimUserId) {
      conflict(
        "この動画は既に別のユーザーによってNIARIMへ登録されています",
        "VIDEO_ALREADY_REGISTERED",
      );
    }
    await saveDescriptionOnce(body.youtubeVideoId, auth.niarimUserId, body.description);
    return created({ work: await withAuthor(toPublicWork(existing)) });
  }

  const user = await getUser(auth.niarimUserId);
  if (!user) forbidden("NIARIMユーザー情報を取得できませんでした");
  // Repeated violations suspend posting (moderation.ts). Checked before any
  // YouTube call or quota reservation.
  assertPostingAllowed(user);

  // 予約してから上げた動画は、予約のときにその日の投稿枠を取ってある。
  // YouTubeを呼ぶ前に予約を確かめ、作品の登録と一緒に使う。
  const postReservation = body.reservationId
    ? usablePostReservation(
        await readPostReservation(auth.niarimUserId, body.reservationId),
        new Date(),
      )
    : undefined;

  let quotaReserved = false;
  // The YouTube quota day the reservation was made on: a release just after
  // Pacific midnight still gives back that day's counter, not the new day's.
  let quotaDay: string | undefined;
  try {
    // The ownership check below costs 1 unit (videos.list), 2 on the first
    // post (channels.list too), from the accounts' share of the day's
    // YouTube quota (youtubeQuotaBudget.ts).
    await takeYoutubeQuotaOrPause("account", user.youtubeChannelId ? 1 : 2);
    // First post resolves the channel name/avatar once. Later posts reuse the
    // cached channel ID and verify new video ownership via videos.list, avoiding
    // one redundant channels.list unit for each additional upload.
    // Explicit manual profile refresh will be a separate, rate-limited action.
    const channelInfo = user.youtubeChannelId
      ? null
      : await getOwnChannelInfo(body.youtubeAccessToken);
    const linkedChannelId = user.youtubeChannelId ?? channelInfo?.channelId;
    if (!linkedChannelId) {
      forbidden(
        "YouTubeチャンネル情報を取得できませんでした。YouTube投稿権限を確認してください",
      );
    }
    if (
      user.youtubeChannelId &&
      channelInfo?.channelId &&
      user.youtubeChannelId !== channelInfo.channelId
    ) {
      forbidden(
        "Googleアカウントと連携済みYouTubeチャンネルが一致しません。アカウントを切り替えてください",
      );
    }

    const snippet = await getVideoSnippet(
      body.youtubeVideoId,
      body.youtubeAccessToken,
    );
    if (!snippet) {
      badRequest("指定されたYouTube動画が見つかりません", "VIDEO_NOT_FOUND");
    }

    // 予約があれば、アップロードにかかった時間を問わず予約より後の動画を
    // 受け付ける。無ければ今までどおり15分以内の動画だけ（以前の版のアプリ）。
    const verification = postReservation
      ? verifyReservedVideoOwnership(
          snippet,
          linkedChannelId,
          new Date(postReservation.createdAtEpochMs),
        )
      : verifyVideoOwnership(snippet, linkedChannelId);
    if (!verification.ok) forbidden(verification.reason, verification.code);

    // タイトル未指定の旧アプリ等ではYouTube側タイトルが作品タイトルになる
    // ため、実際に保存されるタイトルを運営共通NGにかける（投稿枠の前）。
    assertOperatorNgAllowed(body.title ?? snippet.title, "title");

    // 年齢制限の動画は YouTube の埋め込み自体が再生を拒否するため、作品広場
    // には投稿できない。NIARIM は生年月日を持たないので、年齢による再生も
    // できない。投稿枠を取る前に弾く。
    if (snippet.ageRestricted) {
      badRequest(
        "この動画は YouTube で年齢制限がかかっているため、作品広場には投稿できません",
        "VIDEO_AGE_RESTRICTED",
      );
    }

    // A private video is only scheduled if YouTube confirms publishAt.
    // Never expose a fabricated client-supplied release date as fact.
    const youtubeSchedule = snippet.publishAt;
    // A registration retried after the release time sends the schedule it
    // was posted with, but YouTube has already published the video and no
    // longer reports publishAt. That is the schedule having happened, not
    // a mismatch; only a still-private video must match exactly.
    const scheduleReleased = body.scheduledPublishAt !== undefined &&
      snippet.privacyStatus !== "private" &&
      Date.parse(body.scheduledPublishAt) <= Date.now();
    if (body.scheduledPublishAt && !scheduleReleased &&
        (snippet.privacyStatus !== "private" ||
         !youtubeSchedule ||
         Math.abs(Date.parse(youtubeSchedule) -
                  Date.parse(body.scheduledPublishAt)) > 1000)) {
      badRequest("YouTube側の予約公開日時が一致しません", "SCHEDULE_MISMATCH");
    }
    const scheduledPublishAt = youtubeSchedule &&
      snippet.privacyStatus === "private"
      ? new Date(youtubeSchedule).toISOString() : undefined;

    // 予約で登録するときは、投稿枠を予約のときに取ってあるのでもう一度は取らない。
    if (!postReservation) {
      const reservation = await reservePostQuota(
        auth.niarimUserId,
        postingMembershipTier(auth.membershipTier, user.membershipTier),
      );
      quotaDay = reservation.day;
      quotaReserved = true;
    }

    if (channelInfo) {
      await cacheChannelInfo(auth.niarimUserId, {
        youtubeChannelId: channelInfo.channelId,
        channelName: channelInfo.channelName,
        channelAvatarUrl: channelInfo.channelAvatarUrl,
      });
    }

    const now = new Date().toISOString();
    const isNiarimPublished = body.isNiarimPublished ?? true;
    const isVisible =
      isNiarimPublished && isYoutubeVisible(snippet.privacyStatus);
    const work: WorkWithProjectMetadata = {
      itemType: TABLE_ITEM_TYPE.Work,
      ...Keys.work(body.youtubeVideoId),
      workId: body.youtubeVideoId,
      authorId: auth.niarimUserId,
      youtubeChannelId: snippet.channelId,
      youtubeVideoId: body.youtubeVideoId,
      // The author's name and icon are not copied here: every reply reads
      // them from the author's USER item (lib/authorProfiles.ts).
      title: body.title ?? snippet.title,
      postedAt: now,
      youtubeUrl: `https://www.youtube.com/watch?v=${body.youtubeVideoId}`,
      thumbnailUrl: snippet.thumbnailUrl,
      // 再生回数・高評価数・コメント数は投稿時の videos.list で一緒に取る
      // （追加の枠は使わない）。取れなかったときは初期化しない。
      // 0 で初期化すると「取れた結果が 0」と区別がつかなくなる。
      viewCount: snippet.viewCount,
      likeCount: snippet.likeCount,
      commentCount: snippet.commentCount,
      // lastFetchedAt は投稿時の統計取得の時刻。取れなかったときも
      // 取得を試みた時刻として残し、29日掃引の起点にする。
      lastFetchedAt: now,
      bookmarkCount: 0,
      bookmarkScore: isVisible ? 0 : undefined,
      repostCount: 0,
      isNiarimPublished,
      youtubePrivacyStatus: snippet.privacyStatus,
      // キッズ向けの判定も投稿時の同じ呼び出しで取ってある（追加の枠なし）。
      youtubeMadeForKids: snippet.madeForKids,
      // 年齢制限の判定も投稿時の同じ呼び出しで取ってある（追加の枠なし）。
      // 投稿時に年齢制限がかかっている動画は上で弾かれるので、ここでは
      // 常に false。投稿後に YouTube が制限を付けたときに、開くときの
      // 更新と日次チェックで true に取り直す。
      youtubeAgeRestricted: snippet.ageRestricted,
      scheduledPublishAt,
      // Off the plaza but with a video: filed under YOUTUBE_UNPUBLISHED so
      // the daily YouTube status check watches its video (a scheduled work
      // is filed under SCHEDULED instead, and filed here when released).
      gsi6pk: scheduledPublishAt
        ? "SCHEDULED"
        : !isVisible
          ? YOUTUBE_UNPUBLISHED_PARTITION
          : undefined,
      gsi6sk: scheduledPublishAt ?? (!isVisible ? now : undefined),
      isShort: body.isShort ?? false,
      containsGenerativeAiImageOrVideo:
        body.containsGenerativeAiImageOrVideo ?? false,
      tags: [],
      lockedTags: [],
      createdAt: now,
      projectFps: body.projectFps,
      projectFrameCount: body.projectFrameCount,
      projectWorkSeconds: body.projectWorkSeconds,
      projectCreatedAt: body.projectCreatedAt,
      projectCanvasWidth: body.projectCanvasWidth,
      projectCanvasHeight: body.projectCanvasHeight,
      gsi2pk: isVisible ? "BOOKMARK_RANKING" : undefined,
      gsi2sk: isVisible ? 0 : undefined,
      gsi3pk: isVisible ? `AUTHOR#${auth.niarimUserId}` : undefined,
      gsi3sk: isVisible ? now : undefined,
      gsi3AllPk: `AUTHOR#${auth.niarimUserId}`,
      gsi3AllSk: now,
      gsi4pk: isVisible ? "LATEST" : undefined,
      gsi4sk: isVisible ? now : undefined,
    };

    // The hourly statistics sweep reads only works whose marker is due
    // (lib/statsDue.ts). Written before the work, so a work never lacks
    // one; a marker left by a put that then fails is deleted by the sweep.
    await ddb.send(
      new PutCommand({
        TableName: tableName(),
        Item: statsDueMarkerFor(work, Date.parse(now)),
      }),
    );

    try {
      if (postReservation) {
        // 1つの予約で登録できる作品は1つ。作品の行と同じトランザクションで
        // 予約を「使った」にする。
        await ddb.send(
          new TransactWriteCommand({
            TransactItems: [
              {
                Put: {
                  TableName: tableName(),
                  Item: work,
                  ConditionExpression: "attribute_not_exists(pk)",
                },
              },
              consumePostReservation(
                auth.niarimUserId,
                postReservation.reservationId,
                work.workId,
                new Date(),
              ),
            ],
          }),
        );
      } else {
        await ddb.send(
          new PutCommand({
            TableName: tableName(),
            Item: work,
            ConditionExpression: "attribute_not_exists(pk)",
          }),
        );
      }
    } catch (error) {
      if (
        error instanceof ConditionalCheckFailedException ||
        error instanceof TransactionCanceledException
      ) {
        // Another request may have completed between our initial read and conditional
        // put. Re-read strongly and treat the same author's winning write exactly like
        // any other idempotent retry instead of surfacing a false conflict. The losing
        // request already reserved quota, so release only that reservation before
        // returning the canonical stored work.
        // 予約で登録するときはここで取った投稿枠が無いので、何も戻さない
        // （予約はトランザクションが取り消されて元のまま）。
        const racedResult = await ddb.send(
          new GetCommand({
            TableName: tableName(),
            Key: Keys.work(body.youtubeVideoId),
            ConsistentRead: true,
          }),
        );
        const racedRaw = racedResult.Item;
        if (racedRaw?.itemType === TABLE_ITEM_TYPE.Work) {
          const racedWork = racedRaw as WorkWithProjectMetadata;
          if (racedWork.authorId === auth.niarimUserId) {
            if (quotaReserved) {
              await releasePostQuota(auth.niarimUserId, quotaDay);
              quotaReserved = false;
            }
            await saveDescriptionOnce(body.youtubeVideoId, auth.niarimUserId, body.description);
            return created({ work: await withAuthor(toPublicWork(racedWork)) });
          }
          conflict(
            "この動画は既に別のユーザーによってNIARIMへ登録されています",
            "VIDEO_ALREADY_REGISTERED",
          );
        }
        if (racedRaw?.itemType === "WORK_TOMBSTONE") {
          conflict(
            "この動画はNIARIMから削除済みのため再登録できません",
            "WORK_DELETED",
          );
        }
        if (postReservation) {
          // 作品の行は空いているので、取り消しの理由は予約（同時に使われた・
          // 取り消された・期限が切れた）。それを返す。
          usablePostReservation(
            await readPostReservation(auth.niarimUserId, postReservation.reservationId),
            new Date(),
          );
        }
        conflict(
          "この動画IDは同時に別の登録処理で使用されました。作品一覧を更新してもう一度お試しください",
          "VIDEO_REGISTRATION_CONFLICT",
        );
      }
      throw error;
    }

    // Work row is now committed; a detail write failure must not undo quota.
    quotaReserved = false;
    // An app without post reservations sets its custom thumbnail itself
    // with the poster's sign-in; count those calls of the day's YouTube
    // quota here (with a reservation they were counted when reserving).
    if (!postReservation) await chargeYoutubeQuota("app", APP_THUMBNAIL_UNITS);
    await saveDescriptionOnce(body.youtubeVideoId, auth.niarimUserId, body.description);
    if (isVisible) {
      await noteFeedChanges(feedChangeForListedWork(work));
      // The publication operation already committed. A notification failure
      // MUST NOT roll back the work or release the user's posting quota.
      try {
        await recordMissionAchievement(auth.niarimUserId, {
          kind: "workPublished", missionId: "work_posted",
          workId: work.workId, workTitle: work.title,
          required: 0, occurredAt: work.postedAt,
        });
      } catch (noticeError) {
        console.warn("Mission publication notice could not be recorded",
          noticeError);
      }
    }
    return created({ work: await withAuthor(toPublicWork(work)) });
  } catch (err) {
    if (quotaReserved) {
      await releasePostQuota(auth.niarimUserId, quotaDay).catch(() => {});
    }
    throw err;
  }
}

/**
 * A separate non-GSI detail record keeps descriptions out of seven ALL-projected
 * indexes. On a lost response an idempotent POST retries just this missing item.
 */
async function saveDescriptionOnce(workId: string, authorId: string, description?: string) {
  if (!description) return;
  try {
    await ddb.send(new PutCommand({
      TableName: tableName(),
      Item: {
        ...Keys.workDetail(workId), itemType: "WORK_DETAIL",
        authorId, description, updatedAt: new Date().toISOString(),
      },
      ConditionExpression: "attribute_not_exists(pk)",
    }));
  } catch (error) {
    if (!(error instanceof ConditionalCheckFailedException)) throw error;
  }
}

function parseBody(raw: string | undefined): CreateWorkRequestBody {
  const body = parseJsonObject(raw);
  if (body.title !== undefined &&
      (typeof body.title !== "string" ||
       !body.title.trim() || exceedsGraphemes(body.title.trim(), 100))) {
    badRequest("作品タイトルは1〜100文字で入力してください", "INVALID_TITLE");
  }
  if (body.description !== undefined &&
      (typeof body.description !== "string" || exceedsGraphemes(body.description, 2000))) {
    badRequest("概要欄は2000文字以内で入力してください", "INVALID_DESCRIPTION");
  }
  // 運営共通NG（なりすまし・明らかな違法勧誘・個人情報形式）。YouTubeを
  // 呼ぶ前に弾く。タイトル未指定時はYouTube側タイトルを後で同じ判定にかける。
  if (typeof body.title === "string") assertOperatorNgAllowed(body.title, "title");
  if (typeof body.description === "string") {
    assertOperatorNgAllowed(body.description, "description");
  }
  if (
    typeof body.youtubeVideoId !== "string" ||
    !/^[A-Za-z0-9_-]{11}$/.test(body.youtubeVideoId)
  ) {
    badRequest("youtubeVideoIdの形式が不正です");
  }
  if (
    typeof body.youtubeAccessToken !== "string" ||
    body.youtubeAccessToken.length === 0 ||
    body.youtubeAccessToken.length > 4096
  ) {
    badRequest("youtubeAccessTokenは必須です");
  }
  if (body.scheduledPublishAt !== undefined) {
    // A past time is not refused here: a registration retried after the
    // release sends the original schedule, and the mismatch check above
    // decides from what YouTube shows. What must not pass is a malformed
    // or impossible date (2026-02-31 parses as March 3 in JS).
    if (typeof body.scheduledPublishAt !== "string" ||
        !isIsoDateTime(body.scheduledPublishAt)) {
      badRequest("予約公開日時は有効なISO日時にしてください", "INVALID_SCHEDULE");
    }
  }
  if (body.isShort !== undefined && typeof body.isShort !== "boolean") {
    badRequest("isShortは真偽値である必要があります");
  }
  if (
    body.containsGenerativeAiImageOrVideo !== undefined &&
    typeof body.containsGenerativeAiImageOrVideo !== "boolean"
  ) {
    badRequest("containsGenerativeAiImageOrVideoは真偽値である必要があります");
  }
  if (
    body.isNiarimPublished !== undefined &&
    typeof body.isNiarimPublished !== "boolean"
  ) {
    badRequest("isNiarimPublishedは真偽値である必要があります");
  }

  const projectFps = optionalNonNegativeInt(body.projectFps, "projectFps", 240);
  const projectFrameCount = optionalNonNegativeInt(
    body.projectFrameCount,
    "projectFrameCount",
    10_000_000,
  );
  const projectWorkSeconds = optionalNonNegativeInt(
    body.projectWorkSeconds,
    "projectWorkSeconds",
    1_000_000_000,
  );
  const projectCanvasWidth = optionalNonNegativeInt(
    body.projectCanvasWidth,
    "projectCanvasWidth",
    100_000,
  );
  const projectCanvasHeight = optionalNonNegativeInt(
    body.projectCanvasHeight,
    "projectCanvasHeight",
    100_000,
  );

  let projectCreatedAt: string | undefined;
  if (body.projectCreatedAt !== undefined) {
    if (
      typeof body.projectCreatedAt !== "string" ||
      body.projectCreatedAt.length > 64 ||
      Number.isNaN(Date.parse(body.projectCreatedAt))
    ) {
      badRequest("projectCreatedAtの形式が不正です");
    }
    projectCreatedAt = new Date(body.projectCreatedAt).toISOString();
  }

  if (body.reservationId !== undefined && !isPostReservationId(body.reservationId)) {
    badRequest("reservationIdの形式が不正です", "INVALID_RESERVATION_ID");
  }

  return {
    youtubeVideoId: body.youtubeVideoId,
    youtubeAccessToken: body.youtubeAccessToken,
    scheduledPublishAt: body.scheduledPublishAt as string | undefined,
    title: typeof body.title === "string" ? body.title.trim() : undefined,
    description: typeof body.description === "string" ? body.description.trim() : undefined,
    isShort: body.isShort,
    isNiarimPublished: body.isNiarimPublished,
    containsGenerativeAiImageOrVideo:
      body.containsGenerativeAiImageOrVideo as boolean | undefined,
    projectFps,
    projectFrameCount,
    projectWorkSeconds,
    projectCreatedAt,
    projectCanvasWidth,
    projectCanvasHeight,
    reservationId: body.reservationId as string | undefined,
  };
}

function optionalNonNegativeInt(
  value: unknown,
  fieldName: string,
  max: number,
): number | undefined {
  if (value === undefined) return undefined;
  if (
    typeof value !== "number" ||
    !Number.isSafeInteger(value) ||
    value < 0 ||
    value > max
  ) {
    badRequest(`${fieldName}の値が不正です`);
  }
  return value;
}

/** A strict ISO 8601 date-time whose calendar date actually exists. */
function isIsoDateTime(value: string): boolean {
  const match =
    /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(\.\d{1,9})?(Z|[+-]\d{2}:\d{2})$/
      .exec(value);
  if (!match) return false;
  const [, year, month, day, hour, minute, second] = match;
  const date = new Date(Date.UTC(
    Number(year), Number(month) - 1, Number(day),
    Number(hour), Number(minute), Number(second),
  ));
  return date.getUTCFullYear() === Number(year) &&
    date.getUTCMonth() === Number(month) - 1 &&
    date.getUTCDate() === Number(day) &&
    date.getUTCHours() === Number(hour) &&
    date.getUTCMinutes() === Number(minute) &&
    date.getUTCSeconds() === Number(second) &&
    Number.isFinite(Date.parse(value));
}
