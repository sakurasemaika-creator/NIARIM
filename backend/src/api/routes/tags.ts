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
import { exceedsGraphemes } from "../../lib/textLength";
import { assertOperatorNgAllowed } from "../../lib/operatorNg";

type TagAction =
  | { action: "add"; tag: string }
  | { action: "remove"; tag: string }
  | { action: "rename"; tag: string; newTag: string }
  | { action: "lock"; tag: string }
  | { action: "unlock"; tag: string }
  | { action: "addNgWord"; word: string }
  | { action: "removeNgWord"; word: string };

const MAX_TAG_LENGTH = 30;
const MAX_TAGS_PER_WORK = 10;
/** 1作品に登録できるタグNGワードの上限（タグ自体の上限10件とは別枠）。 */
const MAX_TAG_NG_WORDS_PER_WORK = 30;
const MAX_CONFLICT_RETRIES = 3;

/**
 * タグとNGワードの照合キー。タグ検索（worksLatest.ts）とアプリ側の
 * 非表示タグ（community_service.dart の `_tagKey`）と同じ正規化に揃える:
 * 前後の空白を落とし、小文字化し、先頭の `#`/`＃` と空白を取り除く。
 * タグの保存形自体は従来どおり前後空白を落とすだけなので、表示は
 * 付けた人の表記のまま残る。
 */
function tagKey(value: string): string {
  return value.trim().toLowerCase().replace(/^[#＃\s]+/, "").trim();
}

/** [tag] がNGワードのどれかを含むか（照合キー同士の部分一致）。 */
function containsNgWord(tag: string, ngWords: string[]): boolean {
  const key = tagKey(tag);
  return ngWords.some((word) => {
    const wordKey = tagKey(word);
    return wordKey !== "" && key.includes(wordKey);
  });
}

/**
 * `PATCH /works/{id}/tags`。
 *
 * 追加/未ロックタグ削除/未ロックタグ改名はログイン済みユーザーなら
 * 誰でも可能（ニコニコ式のタグ付け文化を維持する）。
 * lock/unlock、ロック済みタグの改名は作者本人のみ。ロック済みタグは
 * 直接削除できない。
 *
 * 作者は自分の作品にタグNGワードを登録できる（addNgWord/removeNgWord、
 * 作者本人のみ）。NGワードを含むタグは作者本人を含め誰も付けられず、
 * 改名でその形に変えることもできない。登録した時点で既に付いている
 * 該当タグは、ロック済みのものも含めてその場で外す（隠すだけだと
 * 検索索引とタグ枠に残り続けるため。作者が自分の意思で登録するので、
 * ロックで守る対象でもない）。NGワードの一覧は作者本人への応答にだけ
 * 入れ、他者には返さない（見せると言い換え回避を招くため）。拒否の
 * エラー文言にもNGワード自体は含めない。
 *
 * 誰でも編集できるため、単純な「Get → 配列全体SET」では同時操作時に
 * 後勝ちで片方の編集を消してしまう。そこで取得時の
 * tags/lockedTags/tagNgWordsをConditionExpressionで比較し、競合した
 * 場合だけ最新状態を再取得して最大3回再試行する。tagNgWordsも条件に
 * 入れることで、「NGワード登録」と「該当タグの追加」が同時に走っても
 * 後勝ちでNGタグが復活しない。通常時のリクエスト数は従来と同じで、
 * 競合時だけ追加のGet/Updateが発生する。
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
    if (
      (body.action === "addNgWord" || body.action === "removeNgWord") &&
      !isOwner
    ) {
      forbidden("タグのNGワードは投稿者本人のみ設定できます");
    }
    if (body.action === "remove" && work.lockedTags.includes(body.tag)) {
      forbidden("ロックされているタグは削除できません");
    }
    if (body.action === "rename" && work.lockedTags.includes(body.tag) && !isOwner) {
      forbidden("ロックされているタグは投稿者本人のみ編集できます");
    }

    // 運営共通NGは作者NGより先に見る（エラーコードで区別できるように）。
    // 削除・ロック・NGワード登録自体は対象外（外す操作を妨げない）。
    if (body.action === "add") assertOperatorNgAllowed(body.tag, "tag");
    if (body.action === "rename") assertOperatorNgAllowed(body.newTag, "tag");

    const ngWords = work.tagNgWords ?? [];
    // NGワードを含むタグは付けられない。改名先も同じ。作者本人も例外に
    // しない（付けたい場合は先にNGワードを外す）。既に付いているタグと
    // 同じ名前の再追加も、該当するならここで弾く（登録時に外れている
    // はずなので通常は起きないが、競合再試行で最新状態を見直すため）。
    if (
      (body.action === "add" && containsNgWord(body.tag, ngWords)) ||
      (body.action === "rename" && containsNgWord(body.newTag, ngWords))
    ) {
      forbidden("この作品では付けられないタグです", "TAG_NG_WORD_BLOCKED");
    }

    let tags = work.tags;
    let lockedTags = work.lockedTags;
    let tagNgWords = ngWords;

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
      case "addNgWord": {
        const wordKey = tagKey(body.word);
        if (!tagNgWords.some((word) => tagKey(word) === wordKey)) {
          if (tagNgWords.length >= MAX_TAG_NG_WORDS_PER_WORK) {
            badRequest(
              `タグのNGワードは1作品につき${MAX_TAG_NG_WORDS_PER_WORK}件までです`,
              "TAG_NG_WORD_LIMIT_EXCEEDED",
            );
          }
          tagNgWords = [...tagNgWords, body.word];
        }
        // 既に付いている該当タグはロック済みも含めて外す。
        tags = tags.filter((tag) => !containsNgWord(tag, [body.word]));
        lockedTags = lockedTags.filter(
          (tag) => !containsNgWord(tag, [body.word]),
        );
        break;
      }
      case "removeNgWord": {
        const wordKey = tagKey(body.word);
        tagNgWords = tagNgWords.filter((word) => tagKey(word) !== wordKey);
        break;
      }
    }

    // tagNgWordsが無い古い作品でも条件が通るよう、属性なしを許す。
    const ngCondition = work.tagNgWords === undefined
      ? " AND (attribute_not_exists(tagNgWords) OR tagNgWords = :expectedTagNgWords)"
      : " AND tagNgWords = :expectedTagNgWords";

    try {
      const result = await ddb.send(
        new UpdateCommand({
          TableName: tableName(),
          Key: Keys.work(workId),
          UpdateExpression:
            "SET tags = :tags, lockedTags = :lockedTags, tagNgWords = :tagNgWords",
          ConditionExpression:
            "itemType = :workType AND tags = :expectedTags AND lockedTags = :expectedLockedTags" +
            ngCondition +
            (isOwner
              ? " AND authorId = :authorId"
              : " AND isNiarimPublished = :published AND (attribute_not_exists(moderationHidden) OR moderationHidden = :notHidden) AND (attribute_not_exists(youtubePrivacyStatus) OR (youtubePrivacyStatus <> :private AND youtubePrivacyStatus <> :deleted))"),
          ExpressionAttributeValues: {
            ":tags": tags,
            ":lockedTags": lockedTags,
            ":tagNgWords": tagNgWords,
            ":expectedTags": work.tags,
            ":expectedLockedTags": work.lockedTags,
            ":expectedTagNgWords": ngWords,
            ":workType": TABLE_ITEM_TYPE.Work,
            ...(isOwner
              ? { ":authorId": auth.niarimUserId }
              : { ":published": true, ":notHidden": false, ":private": "private", ":deleted": "deleted" }),
          },
          ReturnValues: "ALL_NEW",
        }),
      );

      const updated = result.Attributes as WorkItem;
      await noteFeedChanges(feedChangeForListedWork(updated));
      return ok({
        work: await withAuthor({
          ...toPublicWork(updated),
          // NGワードの一覧は作者本人にだけ返す。
          ...(isOwner ? { tagNgWords: updated.tagNgWords ?? [] } : {}),
        }),
      });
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
  if (
    typeof body.action !== "string" ||
    !["add", "remove", "rename", "lock", "unlock", "addNgWord", "removeNgWord"]
      .includes(body.action)
  ) {
    badRequest(
      "actionはadd/remove/rename/lock/unlock/addNgWord/removeNgWordのいずれかである必要があります",
    );
  }
  if (body.action === "addNgWord" || body.action === "removeNgWord") {
    if (typeof body.word !== "string" || !body.word.trim()) {
      badRequest("wordは必須です");
    }
    // 保存形はタグと同じく前後空白を落とし、先頭の#も落とす
    // （「#荒らし」と「荒らし」を別物として二重登録させない）。
    // 大小文字は作者の表記のまま残し、照合時だけ小文字化する。
    const word = body.word.trim().replace(/^[#＃\s]+/, "").trim();
    if (!word) {
      badRequest("wordは必須です");
    }
    if (exceedsGraphemes(word, MAX_TAG_LENGTH)) {
      badRequest(`タグは${MAX_TAG_LENGTH}文字以内にしてください`, "TAG_TOO_LONG");
    }
    return { action: body.action, word };
  }
  if (!body.tag || typeof body.tag !== "string" || !body.tag.trim()) {
    badRequest("tagは必須です");
  }
  if (exceedsGraphemes(body.tag.trim(), MAX_TAG_LENGTH)) {
    badRequest(`タグは${MAX_TAG_LENGTH}文字以内にしてください`, "TAG_TOO_LONG");
  }
  const tag = body.tag.trim();
  if (body.action === "rename") {
    if (typeof body.newTag !== "string" || !body.newTag.trim()) badRequest("newTagは必須です");
    const newTag = body.newTag.trim();
    if (exceedsGraphemes(newTag, MAX_TAG_LENGTH)) {
      badRequest(`タグは${MAX_TAG_LENGTH}文字以内にしてください`, "TAG_TOO_LONG");
    }
    return { action: "rename", tag, newTag };
  }
  return { action: body.action, tag } as TagAction;
}
