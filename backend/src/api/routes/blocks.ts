import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import { GetCommand, QueryCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import type { TransactWriteCommandInput } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { authenticate } from "../../lib/auth";
import { badRequest, conflict, created, notFound, ok } from "../../lib/response";
import { parseJsonObject } from "../../lib/request";
import type { BlockItem } from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";

const readViewer = (event: APIGatewayProxyEventV2) => {
  const header = event.headers?.authorization ?? event.headers?.Authorization;
  return header ? authenticate(header) : null;
};

function inboundKey(blockerId: string, blockedId: string) {
  return { pk: Keys.user(blockedId).pk, sk: `BLOCKED_BY#${blockerId}` };
}

/**
 * The blocks around the viewer, by direction: the authors the viewer blocked
 * (`byViewer`) and the authors who blocked the viewer (`ofViewer`). Authors
 * who blocked each other are in both. Read from the viewer's own partition
 * (outbound `BLOCK#` rows and the inbound `BLOCKED_BY#` mirrors).
 */
export async function blocksAroundViewer(
  event: APIGatewayProxyEventV2,
): Promise<{ byViewer: Set<string>; ofViewer: Set<string> }> {
  const viewer = await readViewer(event);
  if (!viewer) return { byViewer: new Set<string>(), ofViewer: new Set<string>() };
  return blocksAroundAccount(viewer.niarimUserId);
}

/** [blocksAroundViewer] for an account already signed in. */
/**
 * Rows one direction of [blocksAroundAccount] reads at most. A crowd of
 * throwaway accounts can each block one victim, piling `BLOCKED_BY#`
 * mirrors into the victim's partition; without a cap every plaza read
 * of the victim would re-read all of them (strongly consistent) until
 * it timed out. 2,000 a direction is far beyond a person's real blocks,
 * and truncation only drops the tail of the sort-key order, so the
 * plaza still opens. Each direction is queried apart so a flood of
 * inbound mirrors cannot push the viewer's own blocks out of the cap.
 */
export const MAX_BLOCK_ROWS_PER_DIRECTION = 2_000;

export async function blocksAroundAccount(
  accountId: string,
): Promise<{ byViewer: Set<string>; ofViewer: Set<string> }> {
  const byViewer = new Set<string>();
  const ofViewer = new Set<string>();
  for (const prefix of ["BLOCK#", "BLOCKED_BY#"] as const) {
    let cursor: Record<string, unknown> | undefined;
    let read = 0;
    do {
      const page = await ddb.send(new QueryCommand({
        TableName: tableName(),
        ConsistentRead: true,
        KeyConditionExpression: "pk = :pk AND begins_with(sk, :prefix)",
        ExpressionAttributeValues: { ":pk": Keys.user(accountId).pk, ":prefix": prefix },
        ProjectionExpression: "itemType, blockerId, blockedId",
        Limit: MAX_BLOCK_ROWS_PER_DIRECTION - read,
        ExclusiveStartKey: cursor,
      }));
      for (const row of (page.Items ?? []) as BlockItem[]) {
        if (row.itemType !== TABLE_ITEM_TYPE.Block) continue;
        if (row.blockerId === accountId) byViewer.add(row.blockedId);
        if (row.blockedId === accountId) ofViewer.add(row.blockerId);
      }
      read += (page.Items ?? []).length;
      cursor = page.LastEvaluatedKey;
      if (cursor && read >= MAX_BLOCK_ROWS_PER_DIRECTION) {
        // Never the account: only that a direction was truncated.
        console.warn(`blocks truncated: ${prefix}`);
        break;
      }
    } while (cursor);
  }
  return { byViewer, ofViewer };
}

/** Authors blocked in either direction between them and the viewer. */
export async function blockedFromViewer(event: APIGatewayProxyEventV2): Promise<Set<string>> {
  const { byViewer, ofViewer } = await blocksAroundViewer(event);
  return new Set([...byViewer, ...ofViewer]);
}

// Direct reads also recognize older outbound records that had no mirror row.
export async function isBlockedBetween(first: string, second: string): Promise<boolean> {
  if (first === second) return false;
  const rows = await Promise.all([
    Keys.block(first, second), Keys.block(second, first),
  ].map(Key => ddb.send(new GetCommand({ TableName: tableName(), Key, ConsistentRead: true }))));
  return rows.some(row => row.Item?.itemType === TABLE_ITEM_TYPE.Block);
}

/**
 * The query parameter (`?blockedAuthor=view`) with which the app asks to
 * read, and only read, a work by an author the viewer blocked: the ranking's
 * "show for now" opens such a work with it. Every other way in, and every
 * write, keeps the block's refusal.
 */
export const BLOCKED_AUTHOR_VIEW = { param: "blockedAuthor", value: "view" } as const;

/**
 * How the viewer may read a work by `authorId` (its description, playback
 * status and YouTube comments):
 * - `"open"`: no block between them (or no viewer, or the viewer's own work);
 * - `"readOnly"`: the viewer blocked the author, the author did not block the
 *   viewer, and the request asked for it ([BLOCKED_AUTHOR_VIEW]); the reply
 *   says so with `authorBlockedByViewer: true`;
 * - `"refused"`: the author blocked the viewer, or the viewer blocked the
 *   author without asking to read the work.
 * Reads the two outbound block rows, like [isBlockedBetween].
 */
export async function blockedReadAccess(
  event: APIGatewayProxyEventV2,
  authorId: string,
): Promise<"open" | "readOnly" | "refused"> {
  const viewer = await readViewer(event);
  if (!viewer || viewer.niarimUserId === authorId) return "open";
  const [byViewer, ofViewer] = await Promise.all([
    Keys.block(viewer.niarimUserId, authorId), Keys.block(authorId, viewer.niarimUserId),
  ].map(async (Key) => {
    const row = await ddb.send(new GetCommand({ TableName: tableName(), Key, ConsistentRead: true }));
    return row.Item?.itemType === TABLE_ITEM_TYPE.Block;
  }));
  if (ofViewer) return "refused";
  if (!byViewer) return "open";
  const asked = event.queryStringParameters?.[BLOCKED_AUTHOR_VIEW.param] === BLOCKED_AUTHOR_VIEW.value;
  return asked ? "readOnly" : "refused";
}

function userId(value: unknown): string {
  if (typeof value !== "string" || !/^N[0-9a-f]{32}$/.test(value)) {
    badRequest("blockedUserIdの形式が不正です");
  }
  return value;
}

type Writes = NonNullable<TransactWriteCommandInput["TransactItems"]>;

/** Attempts of the block transaction when a follow changes meanwhile. */
const BLOCK_ATTEMPTS = 3;

/**
 * `POST /blocks`. Blocking also ends the follows between the two accounts in
 * both directions, in the same transaction as the block records, with both
 * accounts' follower/following counts. Each follow record is either deleted
 * (it must still exist) or checked to be absent, so a follow or unfollow that
 * commits meanwhile cancels the transaction and the block is rebuilt from a
 * fresh read; `toggleFollow` checks that no block exists when it follows.
 * Unblocking (`DELETE /blocks/{id}`) does not bring the follows back.
 */
export async function createBlock(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(event.headers?.authorization ?? event.headers?.Authorization);
  const blockedId = userId(parseJsonObject(event.body).blockedUserId);
  const blockerId = auth.niarimUserId;
  if (blockerId === blockedId) badRequest("自分自身をブロックすることはできません");
  const TableName = tableName();
  for (let attempt = 1; ; attempt++) {
    const read = (Key: Record<string, string>) =>
      ddb.send(new GetCommand({ TableName, Key, ConsistentRead: true })).then((r) => r.Item);
    const [blocker, blocked, blockerFollows, blockedFollows] = await Promise.all([
      read(Keys.user(blockerId)),
      read(Keys.user(blockedId)),
      read(Keys.followerRecord(blockedId, blockerId)),
      read(Keys.followerRecord(blockerId, blockedId)),
    ]);
    if (blocked?.itemType !== TABLE_ITEM_TYPE.User || blocked.erasureReceipt) {
      notFound("アカウントが見つかりません");
    }
    const record = { itemType: TABLE_ITEM_TYPE.Block, blockerId, blockedId, createdAt: new Date().toISOString() };
    const follows = [
      // [follower, target, the follow exists]
      [blockerId, blockedId, Boolean(blockerFollows)],
      [blockedId, blockerId, Boolean(blockedFollows)],
    ] as const;
    try {
      await ddb.send(new TransactWriteCommand({
        TransactItems: [
          accountUpdate(blockerId, blocker, {
            followingCount: follows[0][2], followerCount: follows[1][2],
          }),
          accountUpdate(blockedId, blocked, {
            followingCount: follows[1][2], followerCount: follows[0][2],
          }),
          ...follows.flatMap(([follower, target, exists]): Writes => exists
            ? [
                { Delete: {
                  TableName, Key: Keys.followerRecord(target, follower),
                  ConditionExpression: "attribute_exists(pk)",
                } },
                { Delete: { TableName, Key: Keys.followingRecord(follower, target) } },
              ]
            : [{ ConditionCheck: {
                TableName, Key: Keys.followerRecord(target, follower),
                ConditionExpression: "attribute_not_exists(pk)",
              } }]),
          ...[Keys.block(blockerId, blockedId), inboundKey(blockerId, blockedId)].map(Key => ({
            Put: { TableName, Item: { ...Key, ...record } },
          })),
        ],
      }));
    } catch (error) {
      // A follow or unfollow between the two accounts committed meanwhile.
      if (error instanceof TransactionCanceledException && attempt < BLOCK_ATTEMPTS) continue;
      if (error instanceof TransactionCanceledException) {
        conflict("もう一度お試しください", "BLOCK_CONFLICT");
      }
      throw error;
    }
    // No notifications are emitted for either write.
    return created({ ok: true });
  }
}

/**
 * The account's part of the block transaction: it must exist and not be
 * erased, and a count goes down by one for each follow the block ends. A
 * count already at zero stays there (as account erasure does).
 */
function accountUpdate(
  id: string,
  account: Record<string, unknown> | undefined,
  ended: { followerCount: boolean; followingCount: boolean },
): Writes[number] {
  const TableName = tableName();
  const names: Record<string, string> = {};
  const parts: string[] = [];
  const guards: string[] = [];
  for (const count of ["followerCount", "followingCount"] as const) {
    const value = account?.[count];
    if (!ended[count] || typeof value !== "number" || value <= 0) continue;
    names[`#${count}`] = count;
    parts.push(`#${count} :minus`);
    guards.push(`#${count} > :zero`);
  }
  const ConditionExpression = ["itemType = :type", "attribute_not_exists(erasureReceipt)", ...guards]
    .join(" AND ");
  if (!parts.length) {
    return { ConditionCheck: {
      TableName, Key: Keys.user(id), ConditionExpression,
      ExpressionAttributeValues: { ":type": TABLE_ITEM_TYPE.User },
    } };
  }
  return { Update: {
    TableName, Key: Keys.user(id),
    UpdateExpression: `ADD ${parts.join(", ")}`,
    ConditionExpression,
    ExpressionAttributeNames: names,
    ExpressionAttributeValues: { ":type": TABLE_ITEM_TYPE.User, ":minus": -1, ":zero": 0 },
  } };
}

export async function deleteBlock(event: APIGatewayProxyEventV2, target: string) {
  const auth = await authenticate(event.headers?.authorization ?? event.headers?.Authorization);
  const blockedId = userId(target);
  const blockerId = auth.niarimUserId;
  const TableName = tableName();
  await ddb.send(new TransactWriteCommand({
    TransactItems: [Keys.block(blockerId, blockedId), inboundKey(blockerId, blockedId)]
      .map(Key => ({ Delete: { TableName, Key } })),
  }));
  return ok({ ok: true });
}

export async function getMyBlocks(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(event.headers?.authorization ?? event.headers?.Authorization);
  const blockedUserIds: string[] = [];
  let cursor: Record<string, unknown> | undefined;
  do {
    const page = await ddb.send(new QueryCommand({
      TableName: tableName(),
      ConsistentRead: true,
      KeyConditionExpression: "pk = :pk AND begins_with(sk, :prefix)",
      ExpressionAttributeValues: { ":pk": Keys.user(auth.niarimUserId).pk, ":prefix": "BLOCK#" },
      ProjectionExpression: "itemType, blockedId",
      ExclusiveStartKey: cursor,
    }));
    for (const row of (page.Items ?? []) as BlockItem[]) {
      if (row.itemType === TABLE_ITEM_TYPE.Block) blockedUserIds.push(row.blockedId);
    }
    cursor = page.LastEvaluatedKey;
  } while (cursor);
  return ok({ blockedUserIds });
}
