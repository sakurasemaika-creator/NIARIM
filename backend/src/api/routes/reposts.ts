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
import { newestFirst, ownListRecords, timedPage } from "../../lib/ownLists";
import type { RepostItem, WorkItem } from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";

function isWorkPublic(work: WorkItem): boolean {
  return (
    work.isNiarimPublished && !work.moderationHidden &&
    work.youtubePrivacyStatus !== "private" &&
    work.youtubePrivacyStatus !== "deleted"
  );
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
  const work = existingWork.Item as WorkItem | undefined;
  if (!work) notFound("作品が見つかりません");

  const isReposted = Boolean(existingRepost.Item);
  if (!isWorkPublic(work) && !isReposted) {
    notFound("作品が見つかりません");
  }
  if (!isReposted && await isBlockedBetween(auth.niarimUserId, work.authorId)) notFound();
  const now = new Date().toISOString();

  try {
    if (isReposted) {
      await ddb.send(
        new TransactWriteCommand({
          TransactItems: [
            {
              Delete: {
                TableName: tableName(),
                Key: repostKey,
                ConditionExpression: "attribute_exists(pk)",
              },
            },
            {
              Update: {
                TableName: tableName(),
                Key: workKey,
                UpdateExpression: "ADD repostCount :minus",
                ConditionExpression: "repostCount > :zero",
                ExpressionAttributeValues: { ":minus": -1, ":zero": 0 },
              },
            },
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
            {
              Update: {
                TableName: tableName(),
                Key: workKey,
                UpdateExpression: "ADD repostCount :plus",
                ExpressionAttributeValues: { ":plus": 1 },
              },
            },
          ],
        }),
      );
    }
  } catch (err) {
    if (err instanceof TransactionCanceledException) {
      return ok({ reposted: isReposted, conflict: true });
    }
    throw err;
  }

  return ok({ reposted: !isReposted });
}

/**
 * `GET /users/{id}/reposts?limit&cursor`. One page of a user's reposts,
 * newest first, with each reposted work as the public sees it and the
 * reposter's current name (`channelName`, on a page with reposts). Reposts are
 * public like the repost count (they exist to show the work to the
 * reposter's followers), so no sign-in is needed; works hidden since they
 * were reposted are left out, so a page can come back shorter. The records
 * live under the user's own partition key (`USER#{id}` / `REPOST#{workId}`)
 * and are read eventually consistently (about 250 bytes each, 16 to 4 KB);
 * a page reads only its own works, so a follower's feed costs about the
 * same for a user with 30 or 3,000 reposts. The cursor is the last repost
 * of the previous page (its time and work), so a repost added or removed
 * between pages never repeats or skips one that stayed.
 */
export async function getUserReposts(
  event: APIGatewayProxyEventV2,
  userId: string,
) {
  const query = event.queryStringParameters ?? {};
  const limit = requestedPageSize(query.limit);
  const list = { scope: `reposts:${userId}`, pk: `USER#${userId}`, prefix: "REPOST#" };
  const blocked = await blockedFromViewer(event);
  if (blocked.has(userId)) return ok({ userId, reposts: [], nextCursor: null });
  const records = await ownListRecords(list.pk, list.prefix, {
    projection: "workId, repostedAt", consistent: false,
  });
  const sorted = newestFirst(records.flatMap((record) => typeof record.workId === "string"
    ? [{ workId: record.workId, at: typeof record.repostedAt === "string" ? record.repostedAt : "" }]
    : []));
  const { page, nextCursor } = timedPage(sorted, query.cursor, list, limit);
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
  // The reposter's current name (for 「○○さんがリポスト」) is read in the
  // same BatchGet as the works' authors, which withAuthors then reuses.
  const profiles = await authorProfiles([userId, ...shown.map((entry) => entry.work.authorId)]);
  const named = await withAuthors(shown.map((entry) => entry.work));
  return ok({
    userId,
    channelName: profiles.get(userId)?.channelName ?? "",
    reposts: shown.map((entry, i) => ({ repostedAt: entry.repostedAt, work: named[i] })),
    nextCursor,
  });
}
