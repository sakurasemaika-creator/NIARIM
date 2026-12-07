import {
  BatchGetCommand, QueryCommand,
  type BatchGetCommandOutput, type QueryCommandInput,
} from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import { rememberedListWorks, rememberListWorks } from "./listWorkCache";
import { recentlyHiddenWorkIds } from "./recentHides";
import type { WorkItem } from "./types";

/**
 * The four Work Plaza listing indexes. The ranking index holds all-time bookmark
 * WORK items plus compact period-bookmark and all-time repost score items.
 *
 * An index entry is rewritten whenever a projected attribute of its item
 * changes. With every attribute projected (ALL), one bookmark rewrote the
 * work's entry in all four indexes (its `bookmarkCount` changed), so a
 * bookmark used write capacity on indexes that never sort by it. The lean
 * indexes project only the attributes the code reads from the index
 * (`attributes`, the CDK stack projects exactly this list); everything else
 * is read again from the table. Their entries change only when a key or
 * one of these attributes changes.
 *
 * Each lean index replaces an index of the same keys that projects ALL
 * (`legacy`). CloudFormation can add or remove only one index per table
 * update and cannot change a projection in place, so production moves one
 * index at a time (backend/README.md「作品広場の索引の作り直し」). While the
 * lean index does not exist yet or is still backfilling, queries use the
 * legacy one; after the legacy one is gone, only the lean one. The code
 * reads only `attributes` from either, so it behaves the same in every step.
 */
export interface PlazaIndexSpec {
  /** Index with the narrow projection; queried first. */
  readonly lean: string;
  /** Index with projection ALL that the lean index replaces. */
  readonly legacy: string;
  readonly partitionKey: string;
  readonly sortKey: string;
  readonly sortKeyType: "S" | "N";
  /** Non-key attributes read from index entries (the lean INCLUDE list). */
  readonly attributes: readonly string[];
}

export const PLAZA_INDEXES = {
  /** Bookmark/repost ranking: all-time bookmarks (`BOOKMARK_RANKING`, WORK items),
   * period bookmarks (`BOOKMARK_PERIOD#…`) and all-time reposts
   * (`REPOST_RANKING`, REPOST_RANKING_SCORE items). The
   * ranking re-reads each work from the table with strong consistency. */
  ranking: {
    lean: "GSI2Lean", legacy: "GSI2",
    partitionKey: "gsi2pk", sortKey: "gsi2sk", sortKeyType: "N",
    attributes: ["itemType", "workId", "score"],
  },
  /** A visible author's works (author page, creator missions). */
  author: {
    lean: "GSI3Lean", legacy: "GSI3",
    partitionKey: "gsi3pk", sortKey: "gsi3sk", sortKeyType: "S",
    attributes: ["workId"],
  },
  /** All of an author's works whatever their state (the author's own list). */
  authorAll: {
    lean: "GSI3AllStatesLean", legacy: "GSI3AllStates",
    partitionKey: "gsi3AllPk", sortKey: "gsi3AllSk", sortKeyType: "S",
    attributes: ["workId"],
  },
  /** Newest visible works. Search matches the indexed title and tags (and
   * the author's current name, read by `authorId`) and a side list keeps
   * the works of its side (`isShort`) before reading the candidates again;
   * the daily YouTube status check reads the video id, privacy and creation
   * time, and compares the made-for-kids and age-restricted flags with
   * YouTube's answer (it writes a flag only when it changed). */
  latest: {
    lean: "GSI4Lean", legacy: "GSI4",
    partitionKey: "gsi4pk", sortKey: "gsi4sk", sortKeyType: "S",
    attributes: [
      "itemType", "workId", "authorId", "isShort", "youtubeVideoId", "title", "tags",
      "youtubePrivacyStatus", "createdAt", "youtubeMadeForKids", "youtubeAgeRestricted",
    ],
  },
} as const satisfies Record<string, PlazaIndexSpec>;

export type PlazaIndex = keyof typeof PLAZA_INDEXES;

/** A table item as the document client returns it (like `QueryCommand` Items). */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
type TableItem = Record<string, any>;

/** Entries are WORK items, and the ranking index also holds compact score items. */
type IndexSource = Omit<WorkItem, "itemType"> & { itemType: string; score: number };
type EntryAttribute<K extends PlazaIndex> =
  | (typeof PLAZA_INDEXES)[K]["attributes"][number]
  | (typeof PLAZA_INDEXES)[K]["partitionKey"]
  | (typeof PLAZA_INDEXES)[K]["sortKey"];

/** What an entry of [K] may be read for: its keys and its projected attributes. */
export type PlazaIndexEntry<K extends PlazaIndex> =
  { pk: string; sk: string } & Partial<Pick<IndexSource, EntryAttribute<K> & keyof IndexSource>>;

export interface PlazaIndexPage<K extends PlazaIndex> {
  items: PlazaIndexEntry<K>[];
  lastEvaluatedKey?: Record<string, unknown>;
}

/** Lean indexes recently answered "no such index" (or still backfilling),
 * per Lambda container: try the legacy index first until this time. */
const leanMissingUntil = new Map<string, number>();
const LEAN_RETRY_MS = 60_000;

/** A query to an index that does not exist (yet, or any more) or is still
 * backfilling. DynamoDB names the index in the message ("The table does not
 * have the specified index: …", "Cannot read from backfilling global
 * secondary index: …"). */
function isUnavailableIndex(error: unknown, indexName: string): boolean {
  const e = error as { name?: string; message?: string } | undefined;
  return (e?.name === "ValidationException" || e?.name === "ResourceNotFoundException") &&
    typeof e.message === "string" &&
    (e.message.includes(indexName) || /backfilling global secondary index/i.test(e.message));
}

/** Only the keys and the declared attributes, whichever index answered. */
function entryOf<K extends PlazaIndex>(index: K, item: Record<string, unknown>): PlazaIndexEntry<K> {
  const spec: PlazaIndexSpec = PLAZA_INDEXES[index];
  const entry: Record<string, unknown> = {};
  for (const name of ["pk", "sk", spec.partitionKey, spec.sortKey, ...spec.attributes]) {
    if (item[name] !== undefined) entry[name] = item[name];
  }
  return entry as PlazaIndexEntry<K>;
}

/**
 * Queries a Work Plaza listing index: the lean one when it is there, else
 * the legacy one. Returns only the keys and the declared attributes of each
 * entry (also when the legacy index answered with the whole item), so a
 * caller cannot come to depend on an attribute the lean index leaves out.
 * Page keys name the same attributes on both indexes, so a cursor from one
 * continues on the other.
 */
export async function queryPlazaIndex<K extends PlazaIndex>(
  index: K,
  input: Omit<QueryCommandInput, "TableName" | "IndexName">,
): Promise<PlazaIndexPage<K>> {
  const spec: PlazaIndexSpec = PLAZA_INDEXES[index];
  const names = (leanMissingUntil.get(spec.lean) ?? 0) > Date.now()
    ? [spec.legacy, spec.lean] : [spec.lean, spec.legacy];
  let lastError: unknown;
  for (const name of names) {
    try {
      const result = await ddb.send(new QueryCommand({
        ...input, TableName: tableName(), IndexName: name,
      }));
      if (name === spec.lean) leanMissingUntil.delete(spec.lean);
      return {
        items: (result?.Items ?? []).map((item) => entryOf(index, item)),
        lastEvaluatedKey: result?.LastEvaluatedKey,
      };
    } catch (error) {
      if (!isUnavailableIndex(error, name)) throw error;
      if (name === spec.lean) leanMissingUntil.set(spec.lean, Date.now() + LEAN_RETRY_MS);
      lastError = error;
    }
  }
  throw lastError;
}

/**
 * Reads the WORK items of [workIds] from the table (100 per request,
 * unprocessed keys retried). Returns found items by work id, whatever their
 * item type (a deleted work is a WORK_TOMBSTONE); callers check the type and
 * state. Throws when DynamoDB keeps keys unprocessed, so a throttled read
 * never looks like a missing work.
 *
 * `consistent: "list"` is for the plaza lists: the works this Lambda read
 * for a list in the last 30 seconds are taken from memory (listWorkCache.ts),
 * the others are read eventually consistently (half the capacity), and the
 * works taken off the plaza lately (recentHides.ts) are read again strongly
 * whichever way they came, so a work hidden before the request started is
 * never returned as it was. Other fields (counts, title) can be up to 30
 * seconds old. Two works or fewer are read strongly at once, which costs no
 * more than reading the marks.
 */
export async function readWorksById(
  workIds: readonly string[], options: { consistent: boolean | "list" },
): Promise<Map<string, TableItem>> {
  if (options.consistent === "list") {
    const ids = [...new Set(workIds)];
    const startedAt = Date.now();
    if (ids.length <= 2) {
      const fresh = await readWorksById(ids, { consistent: true });
      rememberListWorks(ids, fresh, startedAt);
      return fresh;
    }
    const { found, missing } = rememberedListWorks(ids, startedAt);
    if (missing.length) {
      const read = await readWorksById(missing, { consistent: false });
      rememberListWorks(missing, read, startedAt);
      for (const [id, item] of read) found.set(id, item);
    }
    const hidden = await recentlyHiddenWorkIds();
    const again = ids.filter((id) => hidden.has(id));
    if (again.length) {
      const fresh = await readWorksById(again, { consistent: true });
      // Remembered too: while marked, a work is read strongly every time,
      // and only that.
      rememberListWorks(again, fresh, startedAt);
      for (const id of again) {
        const item = fresh.get(id);
        if (item) found.set(id, item); else found.delete(id);
      }
    }
    return found;
  }
  const ids = [...new Set(workIds.filter((id) => /^[A-Za-z0-9_-]{11}$/.test(id)))];
  const found = new Map<string, TableItem>();
  const table = tableName();
  for (let start = 0; start < ids.length; start += 100) {
    let request: Record<string, { Keys: Record<string, unknown>[]; ConsistentRead: boolean }> | undefined = {
      [table]: { Keys: ids.slice(start, start + 100).map(Keys.work), ConsistentRead: options.consistent },
    };
    for (let attempt = 0; request && attempt < 4; attempt++) {
      const result: BatchGetCommandOutput = await ddb.send(new BatchGetCommand({ RequestItems: request }));
      for (const item of result?.Responses?.[table] ?? []) {
        if (typeof item.pk === "string" && item.pk.startsWith("WORK#") && item.sk === "META") {
          found.set(item.pk.slice("WORK#".length), item);
        }
      }
      const rest = result?.UnprocessedKeys?.[table]?.Keys;
      request = rest?.length
        ? { [table]: { Keys: rest, ConsistentRead: options.consistent } } : undefined;
    }
    if (request) throw new Error("Work reads did not complete; retry the request");
  }
  return found;
}

/**
 * A page of an author's works from [index] ("author": visible works,
 * "authorAll": every state), each read again from the table, in index order.
 * Works that left the table meanwhile are left out. The shape mirrors a
 * Query reply so the creator-mission pages keep their paging.
 */
export async function queryAuthorWorks(
  index: "author" | "authorAll",
  authorId: string,
  page: { limit: number; exclusiveStartKey?: Record<string, unknown>; newestFirst?: boolean; consistent?: boolean },
): Promise<{ Items: TableItem[]; LastEvaluatedKey?: Record<string, unknown> }> {
  const spec = PLAZA_INDEXES[index];
  const reply = await queryPlazaIndex(index, {
    KeyConditionExpression: `${spec.partitionKey} = :author`,
    ExpressionAttributeValues: { ":author": `AUTHOR#${authorId}` },
    ...(page.newestFirst ? { ScanIndexForward: false } : {}),
    Limit: page.limit,
    ...(page.exclusiveStartKey ? { ExclusiveStartKey: page.exclusiveStartKey } : {}),
  });
  const ids = reply.items.map((entry) => entry.workId).filter((id): id is string => typeof id === "string");
  const works = await readWorksById(ids, { consistent: page.consistent === true });
  return {
    Items: ids.flatMap((id) => {
      const work = works.get(id);
      return work ? [work] : [];
    }),
    LastEvaluatedKey: reply.lastEvaluatedKey,
  };
}
