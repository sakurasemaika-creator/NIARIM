import { createHash, randomBytes } from "node:crypto";
import { BatchWriteCommand, PutCommand, QueryCommand, type QueryCommandOutput } from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import { LIST_WORK_TTL_MS } from "./listWorkCache";
import { hiddenWorkIdsIn, RECENT_HIDE_OVERLAP_MS, recentHideBucketsBetween } from "./recentHides";
import { TABLE_ITEM_TYPE } from "./types";

/**
 * What changed for the following feed since the app last read it, so a feed
 * refresh reads only the followed authors' pages that changed instead of one
 * works page and one repost page per followed author.
 *
 * The app keeps the first page of every followed author's works
 * (`/users/{id}/works`) and reposts (`/users/{id}/reposts`). A page changes
 * when the author posts, publishes, edits or reposts, when the author or a
 * reposted work's author changes name or icon, when a work on it is hidden
 * or shown again, and when a block starts or ends. So every write that does
 * one of these notes a small change row (`FEED_CHANGES#{UTC day}` /
 * `{time}#{nonce}`, about 200 bytes, 1 WCU, no GSI attributes, deleted by
 * TTL a day later) after the write; hiding a work is already marked
 * (recentHides.ts) and blocks are compared as a digest of the viewer's own
 * block rows. `GET /me/feed-changes?since=` returns them since the app's
 * last read, so the cost of a refresh grows with what happened, not with
 * how many authors the viewer follows.
 *
 * The reply names accounts and works only as hashes (feedUserKey,
 * feedWorkKey): the app hashes the IDs it already holds and compares them,
 * and the reply lists no IDs of accounts it does not follow. Work IDs are
 * YouTube video IDs.
 *
 * Counts (bookmarks, reposts, views) are not changes here: the feed shows
 * them as they were when its page was last read, like the other lists.
 */

/** How far back a reply may reach; an older `since` asks for a full read. */
export const FEED_CHANGES_WINDOW_MS = 6 * 60 * 60_000;
/**
 * Changes are returned from this long before `since` again: longer than an
 * eventually consistent read and a GSI take to catch up, and than the works
 * a Lambda keeps for the lists (listWorkCache.ts), so the last read of a
 * changed page always comes after the change shows on it.
 */
export const FEED_CHANGE_OVERLAP_MS = 60_000;
/** A `since` this far ahead of the server's clock is not trusted. */
const FUTURE_SKEW_MS = 5 * 60_000;
const KEEP_MS = 24 * 60 * 60_000;
/** More changes than this are not read: the app reads the pages instead. */
export const FEED_CHANGES_MAX_EVENTS = 2_000;

if (FEED_CHANGE_OVERLAP_MS <= LIST_WORK_TTL_MS) {
  throw new Error("The feed's overlap must be longer than the lists' work cache");
}

export type FeedChangeKind = "work" | "repost" | "author";

export interface FeedChange {
  /** `work`: a work was published or edited; `repost`: a repost toggled; `author`: a name or icon changed. */
  kind: FeedChangeKind;
  /** The account whose page changed (the author, the reposter, the renamed account). */
  userId?: string;
  /** The work that changed, for the pages that hold it. */
  workId?: string;
}

/** The hashed key of an account in a reply (first 16 hex digits of SHA-256). */
export function feedUserKey(userId: string): string {
  return createHash("sha256").update(`user:${userId}`).digest("hex").slice(0, 16);
}

/** The hashed key of a work in a reply (first 16 hex digits of SHA-256). */
export function feedWorkKey(workId: string): string {
  return createHash("sha256").update(`work:${workId}`).digest("hex").slice(0, 16);
}

function dayOf(ms: number): string {
  return new Date(ms).toISOString().slice(0, 10).replace(/-/g, "");
}

/**
 * Notes [changes] for the following feed. Call it after the write it
 * describes. A failure is logged and never fails the request: the write
 * already happened, and a feed that misses it shows the page as it was until
 * the app's next full read (the start of a session).
 */
export async function noteFeedChanges(changes: FeedChange[], now = Date.now()): Promise<void> {
  if (changes.length === 0) return;
  const at = new Date(now).toISOString();
  const ttl = Math.ceil((now + KEEP_MS) / 1000);
  const items = changes.map((change) => ({
    ...Keys.feedChange(dayOf(now), `${at}#${randomBytes(6).toString("hex")}`),
    itemType: TABLE_ITEM_TYPE.FeedChange,
    kind: change.kind,
    ...(change.userId ? { feedUserId: change.userId } : {}),
    ...(change.workId ? { workKey: feedWorkKey(change.workId) } : {}),
    ttl,
  }));
  const table = tableName();
  try {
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
      if (writes?.length) throw new Error(`${writes.length} feed changes were not written`);
    }
  } catch (error) {
    console.warn("Feed changes could not be noted", error);
  }
}

/** A work that is publicly listed on its author's page after a write. */
export function feedChangeForListedWork(work: { workId?: unknown; authorId?: unknown; gsi3pk?: unknown }): FeedChange[] {
  if (typeof work.workId !== "string" || typeof work.gsi3pk !== "string") return [];
  return [{ kind: "work", workId: work.workId, ...(typeof work.authorId === "string" ? { userId: work.authorId } : {}) }];
}

export interface FeedChangesReply {
  /** The server's time of this reply: the app's next `since`. */
  asOf: string;
  /** False when the changes cannot be told: the app reads every page. */
  complete: boolean;
  /** A digest of the blocks around the viewer; a different one asks for a full read. */
  blocks: string;
  /** Accounts whose works page changed. */
  authors: string[];
  /** Accounts whose reposts page changed. */
  reposters: string[];
  /** Accounts whose name or icon changed (on their pages and on pages showing their works). */
  renamed: string[];
  /** Works that changed or were hidden or shown again. */
  works: string[];
}

/** The parsed `since`, or undefined when it cannot be used. */
function sinceOf(since: string | undefined, nowMs: number): number | undefined {
  if (typeof since !== "string" || since.length > 40 ||
      !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,3})?Z$/.test(since)) return undefined;
  const ms = Date.parse(since);
  if (!Number.isFinite(ms) || ms < nowMs - FEED_CHANGES_WINDOW_MS || ms > nowMs + FUTURE_SKEW_MS) {
    return undefined;
  }
  return ms;
}

/** The changes noted since [fromMs], or undefined when there are too many. */
async function changesSince(fromMs: number, nowMs: number): Promise<Record<string, unknown>[] | undefined> {
  const from = new Date(fromMs).toISOString();
  const days: string[] = [];
  for (let day = Date.UTC(new Date(fromMs).getUTCFullYear(), new Date(fromMs).getUTCMonth(),
      new Date(fromMs).getUTCDate()); day <= nowMs + FUTURE_SKEW_MS; day += 86_400_000) {
    days.push(dayOf(day));
  }
  const rows: Record<string, unknown>[] = [];
  for (const day of days) {
    let start: Record<string, unknown> | undefined;
    do {
      const page: QueryCommandOutput = await ddb.send(new QueryCommand({
        TableName: tableName(),
        KeyConditionExpression: "pk = :pk AND sk >= :from",
        ExpressionAttributeValues: { ":pk": Keys.feedChange(day, "").pk, ":from": from },
        ProjectionExpression: "kind, feedUserId, workKey",
        ...(start ? { ExclusiveStartKey: start } : {}),
      }));
      rows.push(...(page?.Items ?? []));
      if (rows.length > FEED_CHANGES_MAX_EVENTS) return undefined;
      start = page?.LastEvaluatedKey;
    } while (start);
  }
  return rows;
}

/**
 * The reply of `GET /me/feed-changes`. Without a usable [since] (the app's
 * first read of a session, or one too old) only `asOf` and `blocks` are
 * read, and `complete` is false.
 */
export async function readFeedChanges(
  since: string | undefined,
  blocks: string,
  nowMs = Date.now(),
): Promise<FeedChangesReply> {
  const asOf = new Date(nowMs).toISOString();
  const empty = { authors: [], reposters: [], renamed: [], works: [] };
  const sinceMs = sinceOf(since, nowMs);
  if (sinceMs === undefined) return { asOf, complete: false, blocks, ...empty };
  const rows = await changesSince(sinceMs - FEED_CHANGE_OVERLAP_MS, nowMs);
  if (!rows) return { asOf, complete: false, blocks, ...empty };
  // Hides were marked before they were written; read strongly, after the
  // changes, like the lists read them (recentHides.ts).
  const hidden = await hiddenWorkIdsIn(recentHideBucketsBetween(sinceMs - RECENT_HIDE_OVERLAP_MS, nowMs));
  const authors = new Set<string>();
  const reposters = new Set<string>();
  const renamed = new Set<string>();
  const works = new Set<string>([...hidden].map(feedWorkKey));
  for (const row of rows) {
    const user = typeof row.feedUserId === "string" ? feedUserKey(row.feedUserId) : undefined;
    if (typeof row.workKey === "string") works.add(row.workKey);
    if (!user) continue;
    if (row.kind === "work") authors.add(user);
    else if (row.kind === "repost") reposters.add(user);
    else if (row.kind === "author") renamed.add(user);
  }
  return {
    asOf, complete: true, blocks,
    authors: [...authors], reposters: [...reposters], renamed: [...renamed], works: [...works],
  };
}

/** A digest of the blocks around a viewer (both directions). */
export function blocksDigest(byViewer: Iterable<string>, ofViewer: Iterable<string>): string {
  const lines = [...[...byViewer].map((id) => `by:${id}`), ...[...ofViewer].map((id) => `of:${id}`)].sort();
  return createHash("sha256").update(lines.join("\n")).digest("hex").slice(0, 16);
}
