import type { DynamoDBDocumentClient } from "@aws-sdk/lib-dynamodb";

/**
 * The works the plaza lists read lately, kept in this Lambda instance's
 * memory for {@link LIST_WORK_TTL_MS}, so that many viewers reading the same
 * top pages (newest, rankings, the website's Top 9) do not read the same
 * works from the table again and again. Only `readWorksById(…, { consistent:
 * "list" })` uses it; the detail screen and every write read the table.
 *
 * Hidden works: a list request reads the recently hidden works strongly
 * (recentHides.ts) after taking works from here, and reads every marked work
 * again strongly whatever is remembered. A mark is read for longer than the
 * longest Lambda run plus {@link LIST_WORK_TTL_MS}, so a hide that happened
 * after a remembered work was read is always still marked while that work
 * may be used. A hidden or unpublished work is therefore never served from
 * here. Other fields (counts, title) can be up to {@link LIST_WORK_TTL_MS}
 * old in the lists, and a work shown again (unhidden, republished) can
 * appear that much later.
 *
 * Why 30 seconds: the lists' counts and titles stay within half a minute of
 * the table (pull to refresh shows a bookmark made a moment ago at the
 * latest after that), while a page read by several viewers a minute reads
 * its works about twice a minute per instance instead of once per viewer.
 * A longer time saves little more once a page is read more often than the
 * entries expire, and makes edits look stale for longer.
 *
 * Bounded to {@link LIST_WORK_MAX_ENTRIES} works, the least recently used
 * going first: a work item is about 1 KB in the table and a few KB in
 * memory, so the cache stays a few MB of the 256 MB function.
 *
 * A write to a work through this instance's client forgets it at once
 * ({@link forgetWorksWrittenBy}), so the instance that took a bookmark,
 * an edit or a hide does not show the old copy.
 */
export const LIST_WORK_TTL_MS = 30_000;
export const LIST_WORK_MAX_ENTRIES = 2_000;

// eslint-disable-next-line @typescript-eslint/no-explicit-any
type TableItem = Record<string, any>;

/** Insertion order is the use order: the first entry is the least recent. */
const entries = new Map<string, { item: TableItem; readAt: number }>();

/**
 * The remembered works of [workIds] read less than {@link LIST_WORK_TTL_MS}
 * before [nowMs] (copies, so a caller may change them), and the ids that
 * must be read.
 */
export function rememberedListWorks(
  workIds: readonly string[], nowMs: number,
): { found: Map<string, TableItem>; missing: string[] } {
  const found = new Map<string, TableItem>();
  const missing: string[] = [];
  for (const id of workIds) {
    const entry = entries.get(id);
    if (!entry || nowMs - entry.readAt >= LIST_WORK_TTL_MS || entry.readAt > nowMs) {
      if (entry) entries.delete(id);
      missing.push(id);
      continue;
    }
    entries.delete(id);
    entries.set(id, entry);
    found.set(id, structuredClone(entry.item));
  }
  return { found, missing };
}

/**
 * Remembers what a read that started at [readAtMs] found for [workIds]
 * (a copy of each item). An id the read did not find is forgotten.
 */
export function rememberListWorks(
  workIds: readonly string[], read: ReadonlyMap<string, TableItem>, readAtMs: number,
): void {
  for (const id of workIds) {
    const item = read.get(id);
    entries.delete(id);
    if (!item) continue;
    entries.set(id, { item: structuredClone(item), readAt: readAtMs });
    if (entries.size > LIST_WORK_MAX_ENTRIES) {
      entries.delete(entries.keys().next().value as string);
    }
  }
}

/** Forgets [workIds]: the next list read takes them from the table. */
export function forgetListedWorks(workIds: Iterable<string>): void {
  for (const id of workIds) entries.delete(id);
}

type Key = Record<string, unknown> | undefined;

function keyText(value: unknown): string | undefined {
  if (typeof value === "string") return value;
  const s = (value as { S?: unknown } | undefined)?.S;
  return typeof s === "string" ? s : undefined;
}

/** The work id of a `WORK#{id}` / `META` key or item, plain or marshalled. */
function workIdOf(key: Key): string | undefined {
  const pk = keyText(key?.pk);
  return pk?.startsWith("WORK#") && keyText(key?.sk) === "META" ? pk.slice("WORK#".length) : undefined;
}

/** The work items a write command input changes (Put, Update, Delete,
 * batch and transaction writes). */
function writtenWorkIds(input: Record<string, unknown>): string[] {
  const keys: Key[] = [input.Key as Key, input.Item as Key];
  for (const action of (input.TransactItems as Record<string, { Key?: Key; Item?: Key }>[] | undefined) ?? []) {
    keys.push(action.Put?.Item, action.Update?.Key, action.Delete?.Key);
  }
  const batches = (input.RequestItems ?? {}) as Record<string, unknown>;
  for (const requests of Object.values(batches)) {
    if (!Array.isArray(requests)) continue;
    for (const request of requests as { PutRequest?: { Item?: Key }; DeleteRequest?: { Key?: Key } }[]) {
      keys.push(request?.PutRequest?.Item, request?.DeleteRequest?.Key);
    }
  }
  return keys.flatMap((key) => workIdOf(key) ?? []);
}

const WRITE_COMMANDS = new Set([
  "PutItemCommand", "UpdateItemCommand", "DeleteItemCommand",
  "BatchWriteItemCommand", "TransactWriteItemsCommand",
]);

/**
 * Makes every write to a work through [client] forget that work (after the
 * write, whether it succeeded or not), so this instance never lists its own
 * older copy of a work it just changed.
 */
export function forgetWorksWrittenBy(client: DynamoDBDocumentClient): void {
  client.middlewareStack.add(
    (next, context) => async (args) => {
      const command = String((context as { commandName?: string }).commandName ?? "");
      if (!WRITE_COMMANDS.has(command)) return next(args);
      const ids = writtenWorkIds((args as { input: Record<string, unknown> }).input ?? {});
      try {
        return await next(args);
      } finally {
        forgetListedWorks(ids);
      }
    },
    { step: "initialize", name: "forgetWrittenListWorks" },
  );
}
