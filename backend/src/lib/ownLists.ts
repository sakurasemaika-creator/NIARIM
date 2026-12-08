import { GetCommand, QueryCommand, type QueryCommandOutput } from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import { decodePageCursor, encodePageCursor } from "./pagination";
import { badRequest } from "./response";
import { TABLE_ITEM_TYPE } from "./types";

/**
 * The lists an account keeps under its own partition key (`USER#{id}`):
 * bookmarks (`BOOKMARK#{workId}`), reposts (`REPOST#{workId}`) and follows
 * (`FOLLOWING#{id}`, `FOLLOWER#{id}`). A record is about 250 bytes, so 4 KB of
 * a Query holds about 16 of them.
 *
 * Each bookmark and repost also has a time-ordered key under the same
 * partition key (`BOOKMARK_TIME#{time}#{workId}`, `REPOST_TIME#…`, about 120
 * bytes), written and deleted in the same transaction as its record (the
 * record keeps the time, so a removal finds the key). A page of those lists
 * is then one Query of the newest keys ({@link ownListPage}) instead of every
 * record. The records stay for toggles and direct state checks; the once-per-
 * session `/me/social` sync can read the compact time keys instead.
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

/** A list kept by time: its records and its time-ordered keys. */
export interface TimedList {
  /** What a cursor is tied to (a cursor of another list is refused). */
  scope: string;
  pk: string;
  /** The records' sort key prefix, one record per work (`BOOKMARK#`). */
  prefix: string;
  /** The time-ordered keys' prefix (`BOOKMARK_TIME#`, then `{time}#{workId}`). */
  timePrefix: string;
  /** The record attribute that holds the time. */
  at: "bookmarkedAt" | "repostedAt";
}

/** The time a bookmark or repost record holds (`""` if it has none). */
export function recordedTime(record: Record<string, unknown> | undefined, at: TimedList["at"]): string {
  const value = record?.[at];
  return typeof value === "string" ? value : "";
}

/** Whether [entry] comes after [cursor] in {@link newestFirst} order. */
function comesAfter(entry: TimedEntry, cursor: TimedEntry): boolean {
  return entry.at < cursor.at || (entry.at === cursor.at && entry.workId < cursor.workId);
}

/** The entry a page cursor points at (the last one of its page), checked. */
function decodeTimedCursor(
  rawCursor: string | undefined,
  list: { scope: string; pk: string; prefix: string },
): TimedEntry | undefined {
  const key = decodePageCursor(rawCursor, list.scope);
  if (!key) return undefined;
  const sk = key.sk as string;
  const workId = sk.slice(list.prefix.length);
  if (key.pk !== list.pk || !sk.startsWith(list.prefix) || workId.length === 0 ||
      workId.length > 128 || workId.includes("#") || typeof key.at !== "string" || key.at.length > 64) {
    badRequest("ページカーソルが不正です", "INVALID_PAGE_CURSOR");
  }
  return { workId, at: key.at as string };
}

function cursorAfter(last: TimedEntry | undefined, list: { scope: string; pk: string; prefix: string }): string | null {
  return last
    ? encodePageCursor({ pk: list.pk, sk: `${list.prefix}${last.workId}`, at: last.at }, list.scope)
    : null;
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
  const cursor = decodeTimedCursor(rawCursor, list);
  if (cursor) {
    const from = sorted.findIndex((entry) => comesAfter(entry, cursor));
    rest = from < 0 ? [] : sorted.slice(from);
  }
  const page = rest.slice(0, limit);
  return { page, nextCursor: rest.length > limit ? cursorAfter(page[page.length - 1], list) : null };
}

/** Until the backfill marks them ready, a Lambda asks again after this long. */
const TIME_KEYS_RECHECK_MS = 60_000;
let timeKeys: { ready: true } | { ready: false; checkedAt: number } | undefined;

/**
 * Whether every bookmark and repost has its time-ordered key: the marker
 * the one-off backfill writes (scripts/backfill-own-list-time-keys.mjs) once
 * the records stored before those keys have theirs. Read eventually
 * consistently (0.5 RCU); "ready" is kept for the life of the Lambda, "not
 * yet" for a minute.
 */
export async function ownListTimeKeysReady(): Promise<boolean> {
  if (timeKeys?.ready) return true;
  const now = Date.now();
  if (timeKeys && now >= timeKeys.checkedAt && now - timeKeys.checkedAt < TIME_KEYS_RECHECK_MS) return false;
  const marker = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.ownListTimeKeysReady(), ProjectionExpression: "itemType",
  }));
  const ready = marker?.Item?.itemType === TABLE_ITEM_TYPE.OwnListTimeKeysReady;
  timeKeys = ready ? { ready: true } : { ready: false, checkedAt: now };
  return ready;
}

/** Tests only: start the time-key migration check from an unknown state. */
export function clearOwnListTimeKeysCache(): void {
  timeKeys = undefined;
}

/**
 * All IDs and timestamps of a bookmark or repost list, newest first.
 * Once the one-time backfill is complete, read the compact time keys (about
 * half the bytes of the full reaction records) with strong consistency. If
 * the marker is absent, fall back to the records themselves so no old entry
 * is omitted. This is used by the once-per-session card-state sync, which
 * genuinely needs every ID rather than a 25-item display page.
 */
export async function ownListTimedRecords(
  list: TimedList,
  timeKeysReady: boolean,
): Promise<TimedEntry[]> {
  if (!timeKeysReady) {
    const records = await ownListRecords(list.pk, list.prefix, {
      projection: `workId, ${list.at}`, consistent: true,
    });
    return newestFirst(records.flatMap((record) => typeof record.workId === "string"
      ? [{ workId: record.workId, at: recordedTime(record, list.at) }]
      : []));
  }

  const entries: TimedEntry[] = [];
  let start: Record<string, unknown> | undefined;
  let malformed = false;
  do {
    const page: QueryCommandOutput = await ddb.send(new QueryCommand({
      TableName: tableName(),
      KeyConditionExpression: "pk = :pk AND begins_with(sk, :prefix)",
      ExpressionAttributeValues: { ":pk": list.pk, ":prefix": list.timePrefix },
      ProjectionExpression: "sk",
      ConsistentRead: true,
      ScanIndexForward: false,
      Limit: 100,
      ...(start ? { ExclusiveStartKey: start } : {}),
    }));
    for (const item of page.Items ?? []) {
      const sk = typeof item.sk === "string" ? item.sk : "";
      const suffix = sk.startsWith(list.timePrefix) ? sk.slice(list.timePrefix.length) : "";
      const separator = suffix.lastIndexOf("#");
      if (separator <= 0 || separator >= suffix.length - 1) {
        malformed = true;
        break;
      }
      entries.push({
        at: suffix.slice(0, separator),
        workId: suffix.slice(separator + 1),
      });
    }
    if (malformed) break;
    start = page.LastEvaluatedKey;
  } while (start);

  if (malformed) {
    const records = await ownListRecords(list.pk, list.prefix, {
      projection: `workId, ${list.at}`, consistent: true,
    });
    return newestFirst(records.flatMap((record) => typeof record.workId === "string"
      ? [{ workId: record.workId, at: recordedTime(record, list.at) }]
      : []));
  }
  // The sort key is {time}#{workId}, so reverse Query order is exactly the
  // stable newest-first order used by the regular list endpoint.
  return entries;
}
/**
 * One page of a bookmark or repost list, newest first (same order and
 * cursor as {@link timedPage}, so a cursor from either way of reading works
 * with the other). Once the time-ordered keys are ready it is one eventually
 * consistent Query of [limit] + 1 keys (about 4 KB for a page of 25: 0.5 RCU),
 * whatever the list's length; before that, every record is read and sorted
 * as before, so no entry goes missing.
 */
export async function ownListPage(
  list: TimedList,
  rawCursor: string | undefined,
  limit: number,
): Promise<{ page: TimedEntry[]; nextCursor: string | null }> {
  const cursor = decodeTimedCursor(rawCursor, list);
  if (!await ownListTimeKeysReady()) {
    const records = await ownListRecords(list.pk, list.prefix, {
      projection: `workId, ${list.at}`, consistent: false,
    });
    const sorted = newestFirst(records.flatMap((record) => typeof record.workId === "string"
      ? [{ workId: record.workId, at: recordedTime(record, list.at) }]
      : []));
    return timedPage(sorted, rawCursor, list, limit);
  }
  const result = await ddb.send(new QueryCommand({
    TableName: tableName(),
    KeyConditionExpression: "pk = :pk AND begins_with(sk, :prefix)",
    ExpressionAttributeValues: { ":pk": list.pk, ":prefix": list.timePrefix },
    ProjectionExpression: "sk",
    ScanIndexForward: false,
    Limit: limit + 1,
    ...(cursor ? { ExclusiveStartKey: { pk: list.pk, sk: `${list.timePrefix}${cursor.at}#${cursor.workId}` } } : {}),
  }));
  const entries = (result?.Items ?? []).flatMap((item) => {
    const sk = typeof item.sk === "string" ? item.sk : "";
    const rest = sk.slice(list.timePrefix.length);
    const hash = rest.lastIndexOf("#");
    return sk.startsWith(list.timePrefix) && hash >= 0 && hash < rest.length - 1
      ? [{ at: rest.slice(0, hash), workId: rest.slice(hash + 1) }]
      : [];
  });
  const page = entries.slice(0, limit);
  return { page, nextCursor: entries.length > limit ? cursorAfter(page[page.length - 1], list) : null };
}
