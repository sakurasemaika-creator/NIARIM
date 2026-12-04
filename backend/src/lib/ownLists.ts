import { QueryCommand, type QueryCommandOutput } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName } from "./dynamo";
import { decodePageCursor, encodePageCursor } from "./pagination";
import { badRequest } from "./response";

/**
 * The lists an account keeps under its own partition key (`USER#{id}`):
 * bookmarks (`BOOKMARK#{workId}`), reposts (`REPOST#{workId}`) and follows
 * (`FOLLOWING#{id}`, `FOLLOWER#{id}`). A record is about 250 bytes, so 4 KB of
 * a Query holds about 16 of them.
 */

/** Every record of one list, following the Query's 1 MB pages. */
export async function ownListRecords(
  pk: string,
  prefix: string,
  options: { projection: string; consistent: boolean },
): Promise<Record<string, unknown>[]> {
  const records: Record<string, unknown>[] = [];
  let start: Record<string, unknown> | undefined;
  do {
    const result: QueryCommandOutput = await ddb.send(new QueryCommand({
      TableName: tableName(),
      KeyConditionExpression: "pk = :pk AND begins_with(sk, :prefix)",
      ExpressionAttributeValues: { ":pk": pk, ":prefix": prefix },
      ProjectionExpression: options.projection,
      ...(options.consistent ? { ConsistentRead: true } : {}),
      ...(start ? { ExclusiveStartKey: start } : {}),
    }));
    records.push(...(result?.Items ?? []));
    start = result?.LastEvaluatedKey;
  } while (start);
  return records;
}

/** A work in a list kept by time, and when it was added. */
export interface TimedEntry {
  workId: string;
  at: string;
}

/**
 * [entries] newest first; entries added at the same time by work ID, so
 * every page of a list sees the same order.
 */
export function newestFirst(entries: TimedEntry[]): TimedEntry[] {
  return [...entries].sort((a, b) =>
    a.at === b.at ? (a.workId < b.workId ? 1 : a.workId > b.workId ? -1 : 0)
      : a.at < b.at ? 1 : -1);
}

/** Whether [entry] comes after [cursor] in {@link newestFirst} order. */
function comesAfter(entry: TimedEntry, cursor: TimedEntry): boolean {
  return entry.at < cursor.at || (entry.at === cursor.at && entry.workId < cursor.workId);
}

/**
 * One page of a list kept by time ([sorted] is {@link newestFirst}). The
 * cursor is the last entry of the previous page (its time and work), not a
 * position: an entry added since starts the list and one removed since only
 * leaves it, so a page never repeats or skips an entry that stayed. A cursor
 * is tied to the list ([scope]) it was issued for.
 */
export function timedPage(
  sorted: TimedEntry[],
  rawCursor: string | undefined,
  list: { scope: string; pk: string; prefix: string },
  limit: number,
): { page: TimedEntry[]; nextCursor: string | null } {
  let rest = sorted;
  const key = decodePageCursor(rawCursor, list.scope);
  if (key) {
    const sk = key.sk as string;
    const workId = sk.slice(list.prefix.length);
    if (key.pk !== list.pk || !sk.startsWith(list.prefix) || workId.length === 0 ||
        workId.length > 128 || typeof key.at !== "string" || key.at.length > 64) {
      badRequest("ページカーソルが不正です", "INVALID_PAGE_CURSOR");
    }
    const cursor = { workId, at: key.at };
    const from = sorted.findIndex((entry) => comesAfter(entry, cursor));
    rest = from < 0 ? [] : sorted.slice(from);
  }
  const page = rest.slice(0, limit);
  const last = page[page.length - 1];
  return {
    page,
    nextCursor: rest.length > limit && last
      ? encodePageCursor({ pk: list.pk, sk: `${list.prefix}${last.workId}`, at: last.at }, list.scope)
      : null,
  };
}
