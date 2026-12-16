import { blockedFromViewer, isBlockedBetween } from "./blocks";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  GetCommand,
  TransactWriteCommand,
} from "@aws-sdk/lib-dynamodb";
import { TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { authenticate } from "../../lib/auth";
import { authorProfiles, withAuthors } from "../../lib/authorProfiles";
import { toPublicWork } from "./_publicWork";
import { readWorksById } from "../../lib/plazaIndexes";
import { notFound, ok } from "../../lib/response";
import { requestedPageSize } from "../../lib/pagination";
import { ownListPage, recordedTime, type TimedList } from "../../lib/ownLists";
import type { OwnListTimeKeyItem, RepostItem, WorkItem } from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";
import { feedWorkKey, noteFeedChanges } from "../../lib/feedChanges";
import {
  BOOKMARK_PERIODS, periodRepostWrites, periodsStillInWindow,
  PERIOD_SCORE_VERSION,
} from "../../lib/periodBookmarkRanking";

function isWorkPublic(work: WorkItem): boolean {
  return (
    work.isNiarimPublished && !work.moderationHidden &&
    work.youtubePrivacyStatus !== "private" &&
    work.youtubePrivacyStatus !== "deleted"
  );
}

/** The record's delete, only while it is the one that was read (same time). */
function deleteRepostRecord(key: { pk: string; sk: string }, at: string) {
  return {
    Delete: {
      TableName: tableName(),
      Key: key,
      ConditionExpression: at ? "repostedAt = :recordedAt" : "attribute_exists(pk)",
      ...(at ? { ExpressionAttributeValues: { ":recordedAt": at } } : {}),
    },
  };
}

/** Read the committed state after a concurrent toggle cancels our transaction. */
async function currentRepostState(key: { pk: string; sk: string }): Promise<boolean> {
  const result = await ddb.send(new GetCommand({
    TableName: tableName(), Key: key, ConsistentRead: true,
  }));
  return Boolean(result.Item);
}

/** Compact GSI2 entry for the all-time repost ranking. The score item is
 * updated in the same transaction as the work counter, so concurrent repost
 * toggles cannot make the ranking drift from repostCount. */
function repostRankingScoreItem(workId: string, score: number) {
  return {
    itemType: TABLE_ITEM_TYPE.RepostRankingScore,
    ...Keys.repostRankingScore(workId),
    workId,
    score,
    gsi2pk: "REPOST_RANKING",
    gsi2sk: score,
  };
}

/**
 * `POST /works/{id}/repost`（8.5bis節）。ブックマークと同じ
 * `TransactWriteItems`パターンで「リポスト記録の作成/削除」と
 * 「作品側repostCountの±1」をアトミックに行う。
 *
 * 自分自身が投稿した作品もリポスト可能（Task#134継続の仕様変更。
 * フォロワーへ改めて周知する用途を想定し、投稿者本人にも制限しない）。
 * ただし作品が非公開になった後の新規リポストは許可しない。公開中に
 * 作成済みだったリポストは、非公開後でも本人が解除できる。
 */
export async function toggleRepost(
  event: APIGatewayProxyEventV2,
  workId: string,
) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const repostKey = Keys.repost(auth.niarimUserId, workId);
  const workKey = Keys.work(workId);

  const [existingRepost, existingWork] = await Promise.all([
    ddb.send(new GetCommand({ TableName: tableName(), Key: repostKey })),
    ddb.send(new GetCommand({ TableName: tableName(), Key: workKey })),
  ]);
  const isReposted = Boolean(existingRepost.Item);
  // The record keeps its time, which names its time-ordered key: both are
  // removed together, and only while the record is still the one read here.
  const recordedAt = recordedTime(existingRepost.Item, "repostedAt");
  const timeKey = Keys.repostTime(auth.niarimUserId, recordedAt, workId);
  // A deleted work (a WORK_TOMBSTONE, or no record at all) has no count to
  // take back: only the account's own repost is removed, so it is not stuck.
  if (existingWork.Item?.itemType !== TABLE_ITEM_TYPE.Work) {
    if (!isReposted) notFound("作品が見つかりません");
    try {
      await ddb.send(new TransactWriteCommand({ TransactItems: [
        deleteRepostRecord(repostKey, recordedAt),
        { Delete: { TableName: tableName(), Key: timeKey } },
      ] }));
    } catch (err) {
      if (err instanceof TransactionCanceledException) {
        return ok({ reposted: await currentRepostState(repostKey), conflict: true });
      }
      throw err;
    }
    await noteFeedChanges([{ kind: "repost", userId: auth.niarimUserId }]);
    return ok({ reposted: false });
  }
  const work = existingWork.Item as WorkItem;
  const oldCount = Number.isSafeInteger(work.repostCount) ? work.repostCount : 0;
  const nextCount = oldCount + (isReposted ? -1 : 1);
  if (!isWorkPublic(work) && !isReposted) {
    notFound("作品が見つかりません");
  }
  if (!isReposted && await isBlockedBetween(auth.niarimUserId, work.authorId)) notFound();
  const actionAt = new Date();
  const now = actionAt.toISOString();
  // Period recommendation scores, exactly like period bookmarks: only
  // records counted at creation take their count back on removal, and only
  // from a window that is still open.
  const counted = existingRepost.Item &&
      (existingRepost.Item as RepostItem).periodScoreVersion === PERIOD_SCORE_VERSION
    ? (existingRepost.Item as RepostItem).periodScoreRecordedAt : undefined;
  const periodRemovals = periodsStillInWindow(counted, actionAt);
  const countedAt = counted ? new Date(counted) : actionAt;

  try {
    if (isReposted) {
      await ddb.send(
        new TransactWriteCommand({
          TransactItems: [
            deleteRepostRecord(repostKey, recordedAt),
            { Delete: { TableName: tableName(), Key: timeKey } },
            {
              Update: {
                TableName: tableName(),
                Key: workKey,
                UpdateExpression: "ADD repostCount :minus",
                ConditionExpression: "itemType = :workType AND repostCount = :oldCount AND repostCount > :zero",
                ExpressionAttributeValues: {
                  ":minus": -1, ":zero": 0, ":oldCount": oldCount,
                  ":workType": TABLE_ITEM_TYPE.Work,
                },
              },
            },
            ...(nextCount > 0
              ? [{ Put: { TableName: tableName(), Item: repostRankingScoreItem(workId, nextCount) } }]
              : [{ Delete: { TableName: tableName(), Key: Keys.repostRankingScore(workId) } }]),
            ...periodRepostWrites(workId, periodRemovals, -1, actionAt, countedAt),
          ],
        }),
      );
    } else {
      const repost: RepostItem = {
        itemType: TABLE_ITEM_TYPE.Repost,
        ...repostKey,
        niarimUserId: auth.niarimUserId,
        workId,
        repostedAt: now,
        periodScoreVersion: PERIOD_SCORE_VERSION,
        periodScoreRecordedAt: now,
      };
      const repostTime: OwnListTimeKeyItem = {
        itemType: TABLE_ITEM_TYPE.RepostTime,
        ...Keys.repostTime(auth.niarimUserId, now, workId),
        workId,
      };
      await ddb.send(
        new TransactWriteCommand({
          TransactItems: [
            {
              Put: {
                TableName: tableName(),
                Item: repost,
                ConditionExpression: "attribute_not_exists(pk)",
              },
            },
            { Put: { TableName: tableName(), Item: repostTime } },
            {
              Update: {
                TableName: tableName(),
                Key: workKey,
                UpdateExpression: "ADD repostCount :plus",
                ConditionExpression:
                  "itemType = :workType AND isNiarimPublished = :published " +
                  "AND (attribute_not_exists(moderationHidden) OR moderationHidden = :visible) " +
                  "AND (attribute_not_exists(youtubePrivacyStatus) OR " +
                  "(youtubePrivacyStatus <> :private AND youtubePrivacyStatus <> :deleted)) " +
                  "AND (attribute_not_exists(repostCount) OR repostCount = :oldCount)",
                ExpressionAttributeValues: {
                  ":plus": 1, ":oldCount": oldCount,
                  ":workType": TABLE_ITEM_TYPE.Work, ":published": true, ":visible": false,
                  ":private": "private", ":deleted": "deleted",
                },
              },
            },
            { Put: { TableName: tableName(), Item: repostRankingScoreItem(workId, nextCount) } },
            ...periodRepostWrites(workId, BOOKMARK_PERIODS, 1, actionAt),
          ],
        }),
      );
    }
  } catch (err) {
    if (err instanceof TransactionCanceledException) {
      return ok({ reposted: await currentRepostState(repostKey), conflict: true });
    }
    throw err;
  }

  await noteFeedChanges([{ kind: "repost", userId: auth.niarimUserId }]);
  return ok({ reposted: !isReposted });
}

/**
 * `GET /users/{id}/reposts?limit&cursor`. One page of a user's reposts,
 * newest first, with each reposted work as the public sees it and the
 * reposter's current name (`channelName`, on a page with reposts). Reposts are
 * public like the repost count (they exist to show the work to the
 * reposter's followers), so no sign-in is needed; works hidden since they
 * were reposted are left out, so a page can come back shorter. The records
 * live under the user's own partition key (`USER#{id}` / `REPOST#{workId}`);
 * a page is one eventually consistent Query of the newest time-ordered keys
 * (`REPOST_TIME#…`, ownLists.ts; every record, read and sorted, until the
 * backfill marks the keys ready) and reads only its own works, so a
 * follower's feed costs about the same for a user with 30 or 3,000
 * reposts. The cursor is the last repost
 * of the previous page (its time and work), so a repost added or removed
 * between pages never repeats or skips one that stayed.
 */
export async function getUserReposts(
  event: APIGatewayProxyEventV2,
  userId: string,
) {
  const query = event.queryStringParameters ?? {};
  const limit = requestedPageSize(query.limit);
  const list: TimedList = {
    scope: `reposts:${userId}`, pk: `USER#${userId}`,
    prefix: "REPOST#", timePrefix: "REPOST_TIME#", at: "repostedAt",
  };
  const blocked = await blockedFromViewer(event);
  if (blocked.has(userId)) return ok({ userId, reposts: [], nextCursor: null });
  const { page, nextCursor } = await ownListPage(list, query.cursor, limit);
  if (page.length === 0) return ok({ userId, reposts: [], nextCursor });
  // Read as a list (readWorksById "list"): a work hidden before this read
  // started is never shown, other fields can be a moment old.
  const works = await readWorksById(page.map((entry) => entry.workId), { consistent: "list" });
  const shown = page.flatMap((entry) => {
    const work = works.get(entry.workId) as WorkItem | undefined;
    return work?.itemType === TABLE_ITEM_TYPE.Work && isWorkPublic(work) && !blocked.has(work.authorId)
      ? [{ repostedAt: entry.at, work: toPublicWork(work) }]
      : [];
  });
  // Works left out because they are hidden or not public now, as hashed keys
  // (feedChanges.ts): the following feed asks for this page again when one of
  // them is shown again.
  const hiddenWorkKeys = page.flatMap((entry) => {
    const work = works.get(entry.workId) as WorkItem | undefined;
    return work?.itemType === TABLE_ITEM_TYPE.Work && !isWorkPublic(work)
      ? [feedWorkKey(entry.workId)]
      : [];
  });
  // The reposter's current name (for 「○○さんがリポスト」) is read in the
  // same BatchGet as the works' authors, which withAuthors then reuses.
  const profiles = await authorProfiles([userId, ...shown.map((entry) => entry.work.authorId)]);
  const named = await withAuthors(shown.map((entry) => entry.work));
  return ok({
    userId,
    channelName: profiles.get(userId)?.channelName ?? "",
    reposts: shown.map((entry, i) => ({ repostedAt: entry.repostedAt, work: named[i] })),
    nextCursor,
    ...(hiddenWorkKeys.length ? { hiddenWorkKeys } : {}),
  });
}
