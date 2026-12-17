import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { authenticate } from "../../lib/auth";
import {
  badRequest,
  conflict,
  forbidden,
  notFound,
  ok,
} from "../../lib/response";
import { parseJsonObject } from "../../lib/request";
import type { WorkItem } from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";
import { withAuthor } from "../../lib/authorProfiles";
import { toPublicWork } from "./_publicWork";
import { recordMissionAchievement } from "../../lib/missionNotifications";
import { assertUserMayPost } from "../../lib/moderation";
import { markRecentlyHidden } from "../../lib/recentHides";
import { YOUTUBE_UNPUBLISHED_PARTITION } from "../../lib/youtubeStatus";
import { feedChangeForListedWork, noteFeedChanges } from "../../lib/feedChanges";
import { exceedsGraphemes } from "../../lib/textLength";
import { assertOperatorNgAllowed } from "../../lib/operatorNg";

interface UpdateWorkRequestBody {
  isNiarimPublished?: boolean;
  title?: string;
  containsGenerativeAiImageOrVideo?: boolean;
  /** 作品広場の縦画面の側に出すか（投稿者が後から選び直す）。 */
  isShort?: boolean;
}

/**
 * `PATCH /works/{id}`（13章：NIARIM側の公開/非公開切り替え・メタデータ
 * 編集）。投稿枠は消費しない（`videos.insert`を使わないため）。
 *
 * 公開/非公開の切り替えは、GSI2/3/4のソートキー属性
 * （gsi2sk/gsi3sk/gsi4sk）を書き込む/削除することで、8.2節の
 * 「GSIにソートキー属性が無ければそのGSIから除外される」性質を使う。
 * ただしYouTube側が非公開・削除の場合（youtubePrivacyStatusが
 * 'private'/'deleted'）は、NIARIM側の設定に関わらず強制非表示のままに
 * する（13章の状態表）。
 */
export async function updateWork(
  event: APIGatewayProxyEventV2,
  workId: string,
) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const body = parseBody(event.body);

  // Re-read on conditional conflicts: statistics and deletion can change the
  // work while the owner is editing it. Never rebuild indexes from stale data.
  for (let attempt = 0; attempt < 3; attempt++) {
    const existing = await ddb.send(
      new GetCommand({
        TableName: tableName(),
        Key: Keys.work(workId),
        ConsistentRead: true,
      }),
    );
    const raw = existing.Item;
    if (!raw || raw.itemType !== TABLE_ITEM_TYPE.Work) {
      notFound("作品が見つかりません");
    }
    const work = raw as WorkItem;
    if (work.authorId !== auth.niarimUserId)
      forbidden("この作品の投稿者本人のみ編集できます");
    // A suspended account cannot publish (again) to the Work Plaza.
    // Hiding a work or editing its metadata stays possible.
    if (body.isNiarimPublished === true && !work.isNiarimPublished) {
      await assertUserMayPost(auth.niarimUserId);
    }

    const updates: string[] = [];
    const removes: string[] = [];
    const conditions = ["itemType = :workType", "authorId = :authorId"];
    const values: Record<string, unknown> = {
      ":workType": TABLE_ITEM_TYPE.Work,
      ":authorId": auth.niarimUserId,
    };
    if (body.title !== undefined) {
      updates.push("title = :title");
      values[":title"] = body.title;
    }
    if (body.containsGenerativeAiImageOrVideo !== undefined) {
      updates.push("containsGenerativeAiImageOrVideo = :aiImageVideo");
      values[":aiImageVideo"] = body.containsGenerativeAiImageOrVideo;
    }
    // 横画面・縦画面の側。どの索引のキーにも入っていないので、公開状態・
    // 順位の索引は書き換えない（一覧は作品の項目から側を読む）。
    if (body.isShort !== undefined) {
      updates.push("isShort = :isShort");
      values[":isShort"] = body.isShort;
    }

    // A metadata-only PATCH must not change publication or ranking indexes.
    if (body.isNiarimPublished !== undefined) {
      updates.push("isNiarimPublished = :pub");
      values[":pub"] = body.isNiarimPublished;
      conditions.push("youtubePrivacyStatus = :privacy");
      values[":privacy"] = work.youtubePrivacyStatus;
      const forcedHidden =
        work.youtubePrivacyStatus === "private" ||
        work.youtubePrivacyStatus === "deleted";
      if (body.isNiarimPublished && !forcedHidden) {
        updates.push(
          "gsi2pk = :bmPk",
          "gsi2sk = :bm",
          "gsi3pk = :authorPk",
          "gsi3sk = :postedAt",
          "gsi4pk = :latestPk",
          "gsi4sk = :postedAt",
        );
        Object.assign(values, {
          ":bmPk": "BOOKMARK_RANKING",
          ":bm": work.bookmarkCount,
          ":authorPk": `AUTHOR#${work.authorId}`,
          ":postedAt": work.postedAt,
          ":latestPk": "LATEST",
        });
        if (!work.isNiarimPublished && (work.youtubePrivacyStatus === "public" || work.youtubePrivacyStatus === "unlisted") &&
            !work.moderationHidden) {
          updates.push("plazaPublicationConfirmedAt = :confirmedAt");
          conditions.push("isNiarimPublished = :wasPublished");
          values[":wasPublished"] = false;
          values[":confirmedAt"] = new Date().toISOString();
        }
        // ブックマーク変更と公開状態変更の競合は防止する。
        conditions.push("bookmarkCount = :bookmarkCount");
        values[":bookmarkCount"] = work.bookmarkCount;
        // 作品広場にない間に統計の掃引が付けた「YouTubeで削除」の1回目の
        // 印は、一覧に戻ると毎日の確認の印ではなくなるので外す
        // （lib/youtubeStatus.ts）。
        removes.push("youtubeGoneAt");
        // Back on the plaza: leave the unpublished filing, if it had one.
        if (work.gsi6pk === YOUTUBE_UNPUBLISHED_PARTITION) {
          removes.push("gsi6pk", "gsi6sk");
        }
      } else {
        removes.push(
          "gsi2pk",
          "gsi2sk",
          "gsi3pk",
          "gsi3sk",
          "gsi4pk",
          "gsi4sk",
        );
        // Off the plaza but with a video: file it under
        // YOUTUBE_UNPUBLISHED so the daily YouTube status check watches
        // its video. A work already filed (scheduled, or hidden by the
        // check) keeps its filing.
        if (work.gsi6pk === undefined) {
          updates.push("gsi6pk = :unpubPk", "gsi6sk = :postedAt");
          values[":unpubPk"] = YOUTUBE_UNPUBLISHED_PARTITION;
          values[":postedAt"] = work.postedAt;
        }
      }
    }

    if (updates.length === 0) return ok({ work: await withAuthor(toPublicWork(work)) });
    // Unpublishing takes the work off the plaza: mark it before the write so
    // the lists' eventually consistent reads cannot show it (recentHides.ts).
    if (body.isNiarimPublished === false && work.isNiarimPublished) await markRecentlyHidden([workId]);
    try {
      const result = await ddb.send(
        new UpdateCommand({
          TableName: tableName(),
          Key: Keys.work(workId),
          UpdateExpression:
            `SET ${updates.join(", ")}` +
            (removes.length ? ` REMOVE ${removes.join(", ")}` : ""),
          ConditionExpression: conditions.join(" AND "),
          ExpressionAttributeValues: values,
          ReturnValues: "ALL_NEW",
        }),
      );
      const updated = result.Attributes as WorkItem;
      await noteFeedChanges(feedChangeForListedWork(updated));
      // A work the moderators hid must not earn its publication mission by
      // being flipped off and on again while it stays hidden.
      if (body.isNiarimPublished === true &&
          work.isNiarimPublished !== true &&
          updated.moderationHidden !== true &&
          updated.gsi2pk === "BOOKMARK_RANKING") {
        try {
          await recordMissionAchievement(auth.niarimUserId, {
            kind: "workPublished", missionId: "work_posted",
            workId: updated.workId, workTitle: updated.title,
            required: 0, occurredAt: new Date().toISOString(),
          });
        } catch (noticeError) {
          console.warn("Mission publication notice could not be recorded",
            noticeError);
        }
      }
      return ok({ work: await withAuthor(toPublicWork(updated)) });
    } catch (error) {
      if (!(error instanceof ConditionalCheckFailedException)) throw error;
    }
  }
  conflict("作品が更新されました。もう一度お試しください", "WORK_CHANGED");
}

function parseBody(raw: string | undefined): UpdateWorkRequestBody {
  const body = parseJsonObject(raw, { allowEmpty: true });
  if (
    body.isNiarimPublished !== undefined &&
    typeof body.isNiarimPublished !== "boolean"
  ) {
    badRequest("isNiarimPublishedは真偽値である必要があります");
  }
  if (
    body.containsGenerativeAiImageOrVideo !== undefined &&
    typeof body.containsGenerativeAiImageOrVideo !== "boolean"
  ) {
    badRequest("containsGenerativeAiImageOrVideoは真偽値である必要があります");
  }
  if (body.isShort !== undefined && typeof body.isShort !== "boolean") {
    badRequest("isShortは真偽値である必要があります");
  }
  // The same limit as posting (POST /works) and the metadata edit: a longer
  // title here would make every later metadata edit of the work fail.
  if (
    body.title !== undefined &&
    (typeof body.title !== "string" ||
      !body.title.trim() ||
      exceedsGraphemes(body.title.trim(), 100))
  ) {
    badRequest("作品タイトルは1〜100文字で入力してください", "INVALID_TITLE");
  }
  if (typeof body.title === "string") assertOperatorNgAllowed(body.title, "title");
  return {
    isNiarimPublished: body.isNiarimPublished as boolean | undefined,
    containsGenerativeAiImageOrVideo:
      body.containsGenerativeAiImageOrVideo as boolean | undefined,
    isShort: body.isShort as boolean | undefined,
    title: typeof body.title === "string" ? body.title.trim() : undefined,
  };
}
