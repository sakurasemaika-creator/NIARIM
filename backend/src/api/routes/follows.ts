import { isBlockedBetween } from "./blocks";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  GetCommand,
  QueryCommand,
  TransactWriteCommand,
} from "@aws-sdk/lib-dynamodb";
import { TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { authenticate, getUser } from "../../lib/auth";
import { accountProfiles } from "../../lib/authorProfiles";
import { requestedPageSize } from "../../lib/pagination";
import { badRequest, forbidden, ok } from "../../lib/response";
import type {
  FollowerRecordItem,
  FollowingRecordItem,
} from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";

/**
 * `POST /users/{id}/follow`（22.5節）。フォロー/解除の操作ごとに
 * `TransactWriteItems`で「被フォロー側記録（FollowerRecord）」
 * 「フォロー側記録（FollowingRecord、二重書き込みでO(1)クエリ可能に
 * する）」「両ユーザーのfollowerCount/followingCountカウンター」を
 * まとめて更新する。通知用の個別フォローイベントは保存しない。
 */
export async function toggleFollow(
  event: APIGatewayProxyEventV2,
  targetId: string,
) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  if (auth.niarimUserId === targetId)
    badRequest("自分自身をフォローすることはできません");

  const followerKey = Keys.followerRecord(targetId, auth.niarimUserId);
  const existing = await ddb.send(
    new GetCommand({ TableName: tableName(), Key: followerKey }),
  );
  const isFollowing = Boolean(existing.Item);
  if (!isFollowing && await isBlockedBetween(auth.niarimUserId, targetId)) {
    forbidden();
  }
  const now = new Date().toISOString();

  try {
    if (isFollowing) {
      await ddb.send(
        new TransactWriteCommand({
          TransactItems: [
            {
              Delete: {
                TableName: tableName(),
                Key: followerKey,
                ConditionExpression: "attribute_exists(pk)",
              },
            },
            {
              Delete: {
                TableName: tableName(),
                Key: Keys.followingRecord(auth.niarimUserId, targetId),
              },
            },
            {
              Update: {
                TableName: tableName(),
                Key: Keys.user(targetId),
                UpdateExpression: "ADD followerCount :minus",
                ConditionExpression: "followerCount > :zero",
                ExpressionAttributeValues: { ":minus": -1, ":zero": 0 },
              },
            },
            {
              Update: {
                TableName: tableName(),
                Key: Keys.user(auth.niarimUserId),
                UpdateExpression: "ADD followingCount :minus",
                ConditionExpression: "followingCount > :zero",
                ExpressionAttributeValues: { ":minus": -1, ":zero": 0 },
              },
            },
          ],
        }),
      );
    } else {
      const followerRecord: FollowerRecordItem = {
        itemType: TABLE_ITEM_TYPE.FollowerRecord,
        ...followerKey,
        targetId,
        followerId: auth.niarimUserId,
        followedAt: now,
      };
      const followingRecord: FollowingRecordItem = {
        itemType: TABLE_ITEM_TYPE.FollowingRecord,
        ...Keys.followingRecord(auth.niarimUserId, targetId),
        followerId: auth.niarimUserId,
        targetId,
        followedAt: now,
      };

      await ddb.send(
        new TransactWriteCommand({
          TransactItems: [
            {
              Put: {
                TableName: tableName(),
                Item: followerRecord,
                ConditionExpression: "attribute_not_exists(pk)",
              },
            },
            { Put: { TableName: tableName(), Item: followingRecord } },
            {
              Update: {
                TableName: tableName(),
                Key: Keys.user(targetId),
                UpdateExpression: "ADD followerCount :plus",
                ConditionExpression: "itemType = :user AND attribute_not_exists(erasureReceipt)",
                ExpressionAttributeValues: { ":plus": 1, ":user": TABLE_ITEM_TYPE.User },
              },
            },
            {
              Update: {
                TableName: tableName(),
                Key: Keys.user(auth.niarimUserId),
                UpdateExpression: "ADD followingCount :plus",
                ConditionExpression: "itemType = :user AND attribute_not_exists(erasureReceipt)",
                ExpressionAttributeValues: { ":plus": 1, ":user": TABLE_ITEM_TYPE.User },
              },
            },
            // A block committed after the check above must not end up with
            // a follow beside it (blocking removes follows both ways).
            ...[
              Keys.block(auth.niarimUserId, targetId),
              Keys.block(targetId, auth.niarimUserId),
            ].map((Key) => ({
              ConditionCheck: {
                TableName: tableName(),
                Key,
                ConditionExpression: "attribute_not_exists(pk)",
              },
            })),
          ],
        }),
      );
    }
  } catch (err) {
    if (err instanceof TransactionCanceledException) {
      return ok({ following: isFollowing, conflict: true });
    }
    throw err;
  }

  return ok({ following: !isFollowing });
}

/** Public numerical counts only: never return follower or following identities. */
export async function getSocialCounts(
  _event: APIGatewayProxyEventV2,
  targetId: string,
) {
  const user = await getUser(targetId);
  return ok({
    followerCount: user?.followerCount ?? 0,
    followingCount: user?.followingCount ?? 0,
  });
}

/** A cursor of a follow list: the account ID of the previous page's last row. */
function followCursor(raw: string | undefined): string | undefined {
  if (raw !== undefined && !/^N[a-f0-9]{32}$/.test(raw)) {
    badRequest("カーソルが不正です", "INVALID_PAGE_CURSOR");
  }
  return raw;
}

/**
 * One page of a follow list kept under [pk] (`FOLLOWER#` or `FOLLOWING#`
 * records, in account ID order), from the record after [cursor]. Reads one
 * more record than the page to know whether another page follows, so the
 * last page never needs a request that returns nothing.
 */
async function followPage(
  pk: string,
  prefix: string,
  idOf: (record: Record<string, unknown>) => unknown,
  cursor: string | undefined,
  limit: number,
  consistent: boolean,
): Promise<{ ids: string[]; nextCursor: string | null }> {
  const result = await ddb.send(new QueryCommand({
    TableName: tableName(),
    KeyConditionExpression: "pk = :pk AND begins_with(sk, :prefix)",
    ExpressionAttributeValues: { ":pk": pk, ":prefix": prefix },
    ...(consistent ? { ConsistentRead: true } : {}),
    Limit: limit + 1,
    ...(cursor ? { ExclusiveStartKey: { pk, sk: `${prefix}${cursor}` } } : {}),
  }));
  const ids = (result.Items ?? []).flatMap((record) => {
    const id = idOf(record);
    return typeof id === "string" ? [id] : [];
  });
  const page = ids.slice(0, limit);
  return {
    ids: page,
    nextCursor: ids.length > limit ? page[page.length - 1] ?? null : null,
  };
}

/**
 * `GET /users/{id}/followers?limit&cursor`: one page of the owner's
 * followers in account ID order. Read eventually consistently: a follower
 * who just came or went shows up or leaves on the next read. Erased or
 * missing accounts are left out, so a page can come back shorter.
 */
export async function getFollowers(
  event: APIGatewayProxyEventV2,
  targetId: string,
) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  if (auth.niarimUserId !== targetId) {
    forbidden("自分のフォロワーのみ取得できます");
  }
  const query = event.queryStringParameters ?? {};
  const limit = requestedPageSize(query.limit);
  const { ids, nextCursor } = await followPage(
    Keys.user(targetId).pk, "FOLLOWER#", (record) => record.followerId,
    followCursor(query.cursor), limit, false,
  );
  const profiles = await accountProfiles(ids);
  return ok({
    followers: ids.flatMap((id) => {
      const profile = profiles.get(id);
      return profile ? [{ niarimUserId: id, channelName: profile.channelName }] : [];
    }),
    nextCursor,
  });
}

/**
 * `GET /users/{id}/following?limit&cursor`: one page of the accounts the
 * owner follows, in account ID order. The records are read strongly: a
 * reload after an unfollow must see the committed deletion (a page is one
 * Query of at most 26 records, about 2 RCU). Erased or missing accounts are
 * left out, so a page can come back shorter.
 */
export async function getFollowing(
  event: APIGatewayProxyEventV2,
  followerId: string,
) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  if (auth.niarimUserId !== followerId) {
    forbidden("自分がフォロー中のデータのみ取得できます");
  }
  const query = event.queryStringParameters ?? {};
  const limit = requestedPageSize(query.limit);
  const { ids, nextCursor } = await followPage(
    Keys.user(followerId).pk, "FOLLOWING#", (record) => record.targetId,
    followCursor(query.cursor), limit, true,
  );
  const profiles = await accountProfiles(ids);
  return ok({
    followerId,
    following: ids.flatMap((id) => {
      const profile = profiles.get(id);
      return profile
        ? [{ niarimUserId: id, channelName: profile.channelName, channelAvatarUrl: profile.channelAvatarUrl }]
        : [];
    }),
    nextCursor,
  });
}
