import { isBlockedBetween } from "./blocks";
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
import { feedChangeForListedWork, noteFeedChanges } from "../../lib/feedChanges";

type TagAction =
  | { action: "add"; tag: string }
  | { action: "remove"; tag: string }
  | { action: "rename"; tag: string; newTag: string }
  | { action: "lock"; tag: string }
  | { action: "unlock"; tag: string };

const MAX_TAG_LENGTH = 30;
// メールアドレス形式のタグは登録させない（自動入力などでアカウントの
// メールアドレスがタグとして公開されるのを防ぐ）。削除は既存分の
// 除去のため許可する。
const EMAIL_LIKE_TAG_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
function isEmailLikeTag(tag: string): boolean {
  return EMAIL_LIKE_TAG_PATTERN.test(tag.trim().replace(/^[#＃]+/, ""));
}
const MAX_TAGS_PER_WORK = 10;
const MAX_CONFLICT_RETRIES = 3;

/**
 * `PATCH /works/{id}/tags`。
 *
 * 追加/未ロックタグ削除はログイン済みユーザーなら誰でも可能。
 * lock/unlock、ロック済みタグの改名は作者本人のみ。ロック済みタグは直接削除できない。
 *
 * 誰でも編集できるため、単純な「Get → 配列全体SET」では同時操作時に
 * 後勝ちで片方の編集を消してしまう。そこで取得時のtags/lockedTagsを
 * ConditionExpressionで比較し、競合した場合だけ最新状態を再取得して
 * 最大3回再試行する。通常時のリクエスト数は従来と同じで、競合時だけ
 * 追加のGet/Updateが発生する。
 */
export async function updateTags(
  event: APIGatewayProxyEventV2,
  workId: string,
) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const body = parseBody(event.body);

  for (let attempt = 0; attempt < MAX_CONFLICT_RETRIES; attempt++) {
    const existing = await ddb.send(
      new GetCommand({ TableName: tableName(), Key: Keys.work(workId) }),
    );
    const raw = existing.Item;
    if (!raw || raw.itemType !== TABLE_ITEM_TYPE.Work) {
      notFound("作品が見つかりません");
    }
    const work = raw as WorkItem;
    if (await isBlockedBetween(auth.niarimUserId, work.authorId)) notFound();

    const isOwner = work.authorId === auth.niarimUserId;
    if (
      !isOwner &&
      (work.moderationHidden || !work.isNiarimPublished ||
        work.youtubePrivacyStatus === "private" ||
        work.youtubePrivacyStatus === "deleted")
    ) {
      notFound("作品が見つかりません");
    }
    if ((body.action === "lock" || body.action === "unlock") && !isOwner) {
      forbidden("タグのロック操作は投稿者本人のみ行えます");
    }
    if (body.action === "remove" && work.lockedTags.includes(body.tag)) {
      forbidden("ロックされているタグは削除できません");
    }
    if (body.action === "rename" && work.lockedTags.includes(body.tag) && !isOwner) {
      forbidden("ロックされているタグは投稿者本人のみ編集できます");
    }

    let tags = work.tags;
    let lockedTags = work.lockedTags;

    switch (body.action) {
      case "add":
        if (!tags.includes(body.tag)) {
          if (tags.length >= MAX_TAGS_PER_WORK) {
            badRequest(
              `タグは1作品につき${MAX_TAGS_PER_WORK}件までです`,
              "TAG_LIMIT_EXCEEDED",
            );
          }
          tags = [...tags, body.tag];
        }
        break;
      case "remove":
        tags = tags.filter((t) => t !== body.tag);
        lockedTags = lockedTags.filter((t) => t !== body.tag);
        break;
      case "rename":
        if (!tags.includes(body.tag) || (body.tag !== body.newTag && tags.includes(body.newTag))) {
          conflict("タグはすでに変更されています", "TAG_UPDATE_CONFLICT");
        }
        tags = tags.map((tag) => tag === body.tag ? body.newTag : tag);
        lockedTags = lockedTags.map((tag) => tag === body.tag ? body.newTag : tag);
        break;
      case "lock":
        if (!tags.includes(body.tag)) {
          badRequest("存在しないタグはロックできません");
        }
        if (!lockedTags.includes(body.tag)) {
          lockedTags = [...lockedTags, body.tag];
        }
        break;
      case "unlock":
        lockedTags = lockedTags.filter((t) => t !== body.tag);
        break;
    }

    try {
      const result = await ddb.send(
        new UpdateCommand({
          TableName: tableName(),
          Key: Keys.work(workId),
          UpdateExpression: "SET tags = :tags, lockedTags = :lockedTags",
          ConditionExpression:
            "itemType = :workType AND tags = :expectedTags AND lockedTags = :expectedLockedTags" +
            (isOwner
              ? " AND authorId = :authorId"
              : " AND isNiarimPublished = :published AND (attribute_not_exists(youtubePrivacyStatus) OR (youtubePrivacyStatus <> :private AND youtubePrivacyStatus <> :deleted))"),
          ExpressionAttributeValues: {
            ":tags": tags,
            ":lockedTags": lockedTags,
            ":expectedTags": work.tags,
            ":expectedLockedTags": work.lockedTags,
            ":workType": TABLE_ITEM_TYPE.Work,
            ...(isOwner
              ? { ":authorId": auth.niarimUserId }
              : { ":published": true, ":private": "private", ":deleted": "deleted" }),
          },
          ReturnValues: "ALL_NEW",
        }),
      );

      const updated = result.Attributes as WorkItem;
      await noteFeedChanges(feedChangeForListedWork(updated));
      return ok({ work: await withAuthor(toPublicWork(updated)) });
    } catch (error) {
      if (error instanceof ConditionalCheckFailedException) {
        if (attempt + 1 < MAX_CONFLICT_RETRIES) {
          continue;
        }
        conflict(
          "タグが同時に更新されました。もう一度お試しください",
          "TAG_UPDATE_CONFLICT",
        );
      }
      throw error;
    }
  }

  conflict(
    "タグが同時に更新されました。もう一度お試しください",
    "TAG_UPDATE_CONFLICT",
  );
}

function parseBody(raw: string | undefined): TagAction {
  const body = parseJsonObject(raw);
  if (!body.tag || typeof body.tag !== "string" || !body.tag.trim()) {
    badRequest("tagは必須です");
  }
  if (body.tag.trim().length > MAX_TAG_LENGTH) {
    badRequest(`タグは${MAX_TAG_LENGTH}文字以内にしてください`, "TAG_TOO_LONG");
  }
  if (
    typeof body.action !== "string" ||
    !["add", "remove", "rename", "lock", "unlock"].includes(body.action)
  ) {
    badRequest("actionはadd/remove/rename/lock/unlockのいずれかである必要があります");
  }
  const tag = body.tag.trim();
  if (body.action === "add" && isEmailLikeTag(tag)) {
    badRequest("メールアドレス形式のタグは登録できません", "TAG_EMAIL_NOT_ALLOWED");
  }
  if (body.action === "rename") {
    if (typeof body.newTag !== "string" || !body.newTag.trim()) badRequest("newTagは必須です");
    const newTag = body.newTag.trim();
    if (newTag.length > MAX_TAG_LENGTH) {
      badRequest(`タグは${MAX_TAG_LENGTH}文字以内にしてください`, "TAG_TOO_LONG");
    }
    if (isEmailLikeTag(newTag)) {
      badRequest("メールアドレス形式のタグは登録できません", "TAG_EMAIL_NOT_ALLOWED");
    }
    return { action: "rename", tag, newTag };
  }
  return { action: body.action, tag } as TagAction;
}
