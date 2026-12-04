import { blockedFromViewer, isBlockedBetween } from "./blocks";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  GetCommand,
  DeleteCommand,
  QueryCommand,
  TransactWriteCommand,
} from "@aws-sdk/lib-dynamodb";
import { ConditionalCheckFailedException, TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { authenticate, tryAuthenticate } from "../../lib/auth";
import { forbidden, notFound, ok } from "../../lib/response";
import type { BookmarkItem, WorkItem } from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";
import { withAuthors } from "../../lib/authorProfiles";
import { toPublicWork, toUnavailableWork } from "./_publicWork";
import { readWorksById } from "../../lib/plazaIndexes";
import { PER_WORK_MISSIONS } from "../../lib/missionCatalog";
import { BOOKMARK_PERIODS, periodBookmarkWrites, periodsStillInWindow, PERIOD_SCORE_VERSION } from "../../lib/periodBookmarkRanking";
import { recordMissionAchievement } from "../../lib/missionNotifications";

function isWorkPublic(work: WorkItem): boolean {
  return (
    work.isNiarimPublished && !work.moderationHidden &&
    work.youtubePrivacyStatus !== "private" &&
    work.youtubePrivacyStatus !== "deleted"
  );
}

/**
 * `POST /works/{id}/bookmark`（8.5節）。ブックマーク/解除の操作ごとに
 * `TransactWriteItems`で「ユーザー別ブックマーク記録の作成/削除」と
 * 「作品側bookmarkCountの±1」をアトミックに行う。記録の存在チェック
 * （ConditionExpression）により、同一ユーザーが同じ作品を二重に
 * ブックマークしてカウントがずれることを防ぐ。
 */
export async function toggleBookmark(
  event: APIGatewayProxyEventV2,
  workId: string,
) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const bookmarkKey = Keys.bookmark(auth.niarimUserId, workId);
  const workKey = Keys.work(workId);

  const [existingBookmark, existingWork] = await Promise.all([
    ddb.send(new GetCommand({ TableName: tableName(), Key: bookmarkKey })),
    ddb.send(new GetCommand({ TableName: tableName(), Key: workKey })),
  ]);
  const rawWork = existingWork.Item;
  const isBookmarked = Boolean(existingBookmark.Item);
  // A deleted work remains as a WORK_TOMBSTONE, but contains no
  // bookmarkCount. Delete only this viewer's stale bookmark record: trying
  // to decrement the tombstone always fails and traps the redacted entry.
  // Never create a new bookmark for a deleted or missing work.
  if (rawWork?.itemType !== TABLE_ITEM_TYPE.Work) {
    if (!isBookmarked) notFound("作品が見つかりません");
    try {
      await ddb.send(new DeleteCommand({
        TableName: tableName(),
        Key: bookmarkKey,
        ConditionExpression: "attribute_exists(pk)",
      }));
    } catch (err) {
      if (err instanceof ConditionalCheckFailedException) {
        return ok({ bookmarked: false, conflict: true });
      }
      throw err;
    }
    return ok({ bookmarked: false });
  }
  const work = rawWork as WorkItem;
  const isPublic = isWorkPublic(work);
  if (!isBookmarked && await isBlockedBetween(auth.niarimUserId, work.authorId)) notFound();
  // 非公開作品はIDを知っていても新規ブックマークできない。既に公開中に
  // ブックマークしていた作品が後から非公開になった場合は、利用者が自分の
  // 記録を解除できなくなるのを避けるため解除だけ許可する。作者本人は
  // 自作品の管理用として非公開中でも操作可能。
  if (!isPublic && work.authorId !== auth.niarimUserId && !isBookmarked) {
    notFound("作品が見つかりません");
  }
  // The bookmark ranking score (gsi2sk) follows bookmarkCount whenever the work
  // is in that index, also while it is hidden from readers (moderation, a
  // private YouTube video). Republishing and unhiding read the work again
  // from the index, so a score left behind would rank it on stale bookmarks.
  const isVisible = work.gsi2pk === "BOOKMARK_RANKING";
  // Publication can change between the read above and the write below. The
  // write must still find the work as it was read, in or out of the index:
  // otherwise it leaves a sort key on a work outside the index (which then
  // stops account erasure from correcting the count) or a count on a work
  // that was deleted meanwhile. A changed work answers "conflict".
  const rankingIndexCondition = "itemType = :workType AND " + (isVisible
    ? "gsi2pk = :rankingPk"
    : "(attribute_not_exists(gsi2pk) OR gsi2pk <> :rankingPk)");

  const actionAt = new Date();
  const now = actionAt.toISOString();
  const counted = existingBookmark.Item &&
      (existingBookmark.Item as BookmarkItem).periodScoreVersion === PERIOD_SCORE_VERSION
    ? (existingBookmark.Item as BookmarkItem).periodScoreRecordedAt : undefined;
  const periodRemovals = periodsStillInWindow(counted, actionAt);
  // The count is taken back from the window it was added to.
  const countedAt = counted ? new Date(counted) : actionAt;
  const periodAdds = isPublic ? BOOKMARK_PERIODS : [];

  try {
    if (isBookmarked) {
      await ddb.send(
        new TransactWriteCommand({
          TransactItems: [
            {
              Delete: {
                TableName: tableName(),
                Key: bookmarkKey,
                ConditionExpression: "attribute_exists(pk)",
              },
            },
            {
              Update: {
                TableName: tableName(),
                Key: workKey,
                UpdateExpression: isVisible
                  ? "ADD bookmarkCount :minus, gsi2sk :minus"
                  : "ADD bookmarkCount :minus",
                ConditionExpression: `bookmarkCount > :zero AND ${rankingIndexCondition}`,
                ExpressionAttributeValues: {
                  ":minus": -1, ":zero": 0, ":workType": TABLE_ITEM_TYPE.Work,
                  ":rankingPk": "BOOKMARK_RANKING",
                },
              },
            },
            ...periodBookmarkWrites(workId, periodRemovals, -1, actionAt, countedAt),
          ],
        }),
      );
    } else {
      const bookmark: BookmarkItem = {
        itemType: TABLE_ITEM_TYPE.Bookmark,
        ...bookmarkKey,
        niarimUserId: auth.niarimUserId,
        workId,
        bookmarkedAt: now,
        ...(isPublic ? {
          periodScoreVersion: PERIOD_SCORE_VERSION,
          periodScoreRecordedAt: now,
        } : {}),
      };
      await ddb.send(
        new TransactWriteCommand({
          TransactItems: [
            {
              Put: {
                TableName: tableName(),
                Item: bookmark,
                ConditionExpression: "attribute_not_exists(pk)",
              },
            },
            {
              Update: {
                TableName: tableName(),
                Key: workKey,
                UpdateExpression: isVisible
                  ? "ADD bookmarkCount :plus, gsi2sk :plus"
                  : "ADD bookmarkCount :plus",
                ConditionExpression: rankingIndexCondition,
                ExpressionAttributeValues: {
                  ":plus": 1, ":workType": TABLE_ITEM_TYPE.Work, ":rankingPk": "BOOKMARK_RANKING",
                },
              },
            },
            ...periodBookmarkWrites(workId, periodAdds, 1, actionAt),
          ],
        }),
      );
    }
  } catch (err) {
    if (err instanceof TransactionCanceledException) {
      // 直前のGetCommandと実際の書き込みの間に競合が起きたケース
      // （同時に二重タップされた等）。呼び出し元には現在の状態を
      // 返し、ユーザーには再操作を促す想定。
      return ok({ bookmarked: isBookmarked, conflict: true });
    }
    throw err;
  }

  // With the stream enabled, only committed count changes drive milestones.
  if (process.env.NOTIFICATION_STREAM_ENABLED !== "true" && !isBookmarked && isPublic &&
      Number.isSafeInteger(work.bookmarkCount) &&
      work.bookmarkCount >= 0) {
    // Only the first crossing of a threshold creates its notification.
    // Server-side once-only markers absorb concurrent updates/retries.
    const oldCount = work.bookmarkCount;
    const nextCount = oldCount + 1;
    for (const milestone of PER_WORK_MISSIONS) {
      if (milestone.kind !== "workBookmarks" ||
          milestone.required <= 0 || milestone.required <= oldCount ||
          milestone.required > nextCount) continue;
      try {
        await recordMissionAchievement(work.authorId, {
          kind: "workBookmarks", missionId: milestone.id,
          workId: work.workId, workTitle: work.title,
          required: milestone.required, occurredAt: now,
        });
      } catch (noticeError) {
        // A notification is independent from the already committed bookmark.
        console.warn("Mission bookmark notice could not be recorded",
          noticeError);
      }
    }
  }
  return ok({ bookmarked: !isBookmarked });
}

/** Only the bookmark owner can read their list. Hidden works use tombstones. */
export async function getUserBookmarks(
  event: APIGatewayProxyEventV2,
  targetUserId: string,
) {
  const caller = await tryAuthenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  if (caller?.niarimUserId !== targetUserId) {
    forbidden("本人のブックマーク一覧のみ取得できます");
  }

  const result = await ddb.send(
    new QueryCommand({
      TableName: tableName(),
      KeyConditionExpression: "pk = :pk AND begins_with(sk, :prefix)",
      ExpressionAttributeValues: {
        ":pk": `USER#${targetUserId}`,
        ":prefix": "BOOKMARK#",
      },
      ScanIndexForward: false,
    }),
  );
  const bookmarks = (result.Items ?? []) as BookmarkItem[];
  const blocked = await blockedFromViewer(event);

  // Read as a list (readWorksById "list"): a work hidden before this read
  // started is never shown, other fields can be a moment old.
  const works = await readWorksById(bookmarks.map((b) => b.workId), { consistent: "list" });
  // Bookmarks belong to this authenticated user. Preserve their order and
  // count even if the work was deleted, privatized or tombstoned.
  // Never return metadata for a hidden work.
  const bookmarkWorks = bookmarks.map((bookmark, index) => {
    const raw = works.get(bookmark.workId);
    if (raw?.itemType === TABLE_ITEM_TYPE.Work &&
        isWorkPublic(raw as WorkItem) && !blocked.has((raw as WorkItem).authorId)) {
      return toPublicWork(raw as WorkItem);
    }
    return toUnavailableWork(bookmarks[index].workId);
  });

  return ok({ userId: targetUserId, works: await withAuthors(bookmarkWorks) });
}
