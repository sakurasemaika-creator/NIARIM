import { BatchWriteCommand, PutCommand, QueryCommand, type QueryCommandOutput } from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import { forgetListedWorks, LIST_WORK_TTL_MS } from "./listWorkCache";

/**
 * Lets the plaza lists read works with eventually consistent reads (half the
 * read capacity of strongly consistent ones) without showing a work that was
 * just taken off the plaza.
 *
 * An eventually consistent read may return the copy from before a write that
 * finished a moment ago. So every write that takes a work off the plaza
 * (moderation, unpublishing, a YouTube hide, account erasure) first puts a
 * small mark for the work in the current hour (`RECENT_HIDES#{hour}` /
 * `WORK#{id}`, 1 WCU). A list reads its works eventually consistently, then
 * reads the hour's marks strongly (one Query, 1 RCU per 4 KB of marks), and
 * reads the marked works again strongly. A hide that finished before the
 * list read its works was marked before that, and the strong read that
 * comes after sees the mark: a list that starts after a hide finished never
 * shows the hidden work.
 *
 * The lists also take works a Lambda read up to {@link LIST_WORK_TTL_MS}
 * before from memory (listWorkCache.ts), and check them against the marks in
 * the same way. A mark is read for {@link RECENT_HIDE_OVERLAP_MS} after it
 * was made: longer than any Lambda can run (15 minutes), so the hide that
 * follows a mark in the same invocation always falls inside it, plus the
 * time a remembered work is used, plus a minute for clock differences and
 * replication. A work remembered before its hide is therefore still checked
 * against its mark until it is forgotten. A list reads one hour, or two in
 * the first 16.5 minutes of an hour (about 1.28 RCU). Marks expire by TTL a
 * day later; nothing reads an old hour.
 *
 * Writes that make a work visible again (unhiding, republishing) need no
 * mark: a list that shows the work a moment late is still right.
 */
export const RECENT_HIDE_BUCKET_MS = 60 * 60_000;
export const RECENT_HIDE_OVERLAP_MS = 15 * 60_000 + LIST_WORK_TTL_MS + 60_000;
/** Clock difference allowed between two Lambda instances. */
const CLOCK_SKEW_MS = 5_000;
const KEEP_MS = 24 * 60 * 60_000;

function bucketOf(ms: number): string {
  return new Date(Math.floor(ms / RECENT_HIDE_BUCKET_MS) * RECENT_HIDE_BUCKET_MS).toISOString();
}

/** The hours a list read at [nowMs] must look at (one, or two at an edge). */
export function recentHideBuckets(nowMs: number): string[] {
  return [...new Set([
    bucketOf(nowMs - RECENT_HIDE_OVERLAP_MS), bucketOf(nowMs), bucketOf(nowMs + CLOCK_SKEW_MS),
  ])];
}

/**
 * Marks [workIds] as just taken off the plaza. Call it before the write that
 * hides them and let a failure stop that write (the caller retries): a hide
 * without its mark could stay visible to an eventually consistent read for
 * a moment. A mark for a hide that then does not happen only makes lists
 * read that work strongly for a while.
 */
export async function markRecentlyHidden(workIds: Iterable<string>, now = Date.now()): Promise<void> {
  const bucket = bucketOf(now);
  const ttl = Math.ceil((Math.floor(now / RECENT_HIDE_BUCKET_MS) * RECENT_HIDE_BUCKET_MS +
    RECENT_HIDE_BUCKET_MS + KEEP_MS) / 1000);
  const ids = [...new Set(workIds)];
  forgetListedWorks(ids);
  const items = ids.map((workId) => ({ ...Keys.recentHide(bucket, workId), ttl }));
  const table = tableName();
  if (items.length === 1) {
    await ddb.send(new PutCommand({ TableName: table, Item: items[0] }));
    return;
  }
  for (let start = 0; start < items.length; start += 25) {
    let writes: { PutRequest: { Item: Record<string, unknown> } }[] | undefined =
      items.slice(start, start + 25).map((Item) => ({ PutRequest: { Item } }));
    for (let attempt = 0; writes?.length && attempt < 4; attempt++) {
      const result = await ddb.send(new BatchWriteCommand({ RequestItems: { [table]: writes } }));
      writes = result?.UnprocessedItems?.[table] as typeof writes;
    }
    if (writes?.length) throw new Error("Recent hide marks were not written; retry the request");
  }
}

/**
 * The works marked in the hours a list read at [nowMs] must look at, read
 * strongly. Call it after the eventually consistent reads it checks.
 */
export async function recentlyHiddenWorkIds(nowMs = Date.now()): Promise<Set<string>> {
  return hiddenWorkIdsIn(recentHideBuckets(nowMs));
}

/**
 * Every hour from the one holding [fromMs] to the one holding [toMs] plus the
 * allowed clock difference, oldest first (the following feed's changes since
 * its last read, feedChanges.ts).
 */
export function recentHideBucketsBetween(fromMs: number, toMs: number): string[] {
  const buckets: string[] = [];
  const last = Math.floor((toMs + CLOCK_SKEW_MS) / RECENT_HIDE_BUCKET_MS);
  for (let hour = Math.floor(fromMs / RECENT_HIDE_BUCKET_MS); hour <= last; hour++) {
    buckets.push(bucketOf(hour * RECENT_HIDE_BUCKET_MS));
  }
  return buckets;
}

/** The works marked in [buckets], read strongly. */
export async function hiddenWorkIdsIn(buckets: Iterable<string>): Promise<Set<string>> {
  const hidden = new Set<string>();
  for (const bucket of buckets) {
    let start: Record<string, unknown> | undefined;
    do {
      const result: QueryCommandOutput = await ddb.send(new QueryCommand({
        TableName: tableName(),
        KeyConditionExpression: "pk = :pk",
        ExpressionAttributeValues: { ":pk": Keys.recentHide(bucket, "").pk },
        ProjectionExpression: "sk",
        ConsistentRead: true,
        ...(start ? { ExclusiveStartKey: start } : {}),
      }));
      for (const item of result?.Items ?? []) {
        if (typeof item.sk === "string" && item.sk.startsWith("WORK#")) hidden.add(item.sk.slice("WORK#".length));
      }
      start = result?.LastEvaluatedKey;
    } while (start);
  }
  return hidden;
}
