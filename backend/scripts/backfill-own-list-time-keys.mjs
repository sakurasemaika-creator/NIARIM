#!/usr/bin/env node
// One-off, run by hand after the deploy that adds the time-ordered keys of
// the bookmark and repost lists (`src/lib/ownLists.ts`): gives every bookmark
// and repost recorded before that deploy its time-ordered companion item
// (`USER#{id}` / `BOOKMARK_TIME#{bookmarkedAt}#{workId}`, `REPOST_TIME#…`),
// then writes the marker (`OWN_LIST_TIME_KEYS` / `META`) that lets the list
// pages read one page of companions instead of every record. Until the marker
// exists the pages read every record as before, so nothing goes missing.
//
// Nothing runs this automatically (not npm scripts, not CI, not deploys).
//
//   node scripts/backfill-own-list-time-keys.mjs --table niarim-table            # count only: writes nothing
//   node scripts/backfill-own-list-time-keys.mjs --table niarim-table --apply    # writes, checks again, marks done
//
// Run it only once the deploy has finished (a Lambda still running the
// previous code could record a bookmark without its companion after this
// script passed that account). Running it again is harmless.
//
// AWS credentials and the region come from the usual AWS environment
// (`--region` overrides; default ap-northeast-1). Only counts and capacity
// are printed, never account or work IDs.
//
// The table is read with an eventually consistent Scan (0.5 RCU per 4 KB),
// paced to `--rcu-per-second` (default 5). Each companion is written in a
// transaction with a check that its record is still there with the same
// time (2 x 1 WCU for the check and 2 x 1 WCU for the put), paced to
// `--wcu-per-second` (default 4): a bookmark removed meanwhile gets no
// companion, and the bookmark toggle deletes the companion with the record.
// A companion whose record is gone or has another time is deleted the same
// way. With --apply the table is read again afterwards; the marker is written
// only when nothing is left to fix.
import { setTimeout as sleep } from "node:timers/promises";
import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import { DynamoDBDocumentClient, PutCommand, ScanCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";

const LISTS = [
  { record: "BOOKMARK", companion: "BOOKMARK_TIME", recordPrefix: "BOOKMARK#", timePrefix: "BOOKMARK_TIME#", at: "bookmarkedAt" },
  { record: "REPOST", companion: "REPOST_TIME", recordPrefix: "REPOST#", timePrefix: "REPOST_TIME#", at: "repostedAt" },
];
const MARKER = { pk: "OWN_LIST_TIME_KEYS", sk: "META" };

const args = process.argv.slice(2);
function option(name) {
  const at = args.indexOf(name);
  return at >= 0 ? args[at + 1] : undefined;
}
const table = option("--table");
const region = option("--region") ?? process.env.AWS_REGION ?? "ap-northeast-1";
const apply = args.includes("--apply");
const rcuPerSecond = Number(option("--rcu-per-second") ?? 5);
const wcuPerSecond = Number(option("--wcu-per-second") ?? 4);
if (!table || !/^[A-Za-z0-9_.-]{3,255}$/.test(table) ||
    !(rcuPerSecond > 0) || !(wcuPerSecond > 0)) {
  console.error("usage: node scripts/backfill-own-list-time-keys.mjs --table <table name> [--region <region>] " +
    "[--rcu-per-second 5] [--wcu-per-second 4] [--apply]");
  process.exit(2);
}

const client = DynamoDBDocumentClient.from(new DynamoDBClient({ region }));

/** Every record and companion of both lists, from one paced Scan. */
async function listAll() {
  const records = new Map();
  const companions = [];
  let readUnits = 0;
  let start;
  do {
    const page = await client.send(new ScanCommand({
      TableName: table,
      FilterExpression: "itemType IN (:b, :r, :bt, :rt)",
      ExpressionAttributeValues: { ":b": "BOOKMARK", ":r": "REPOST", ":bt": "BOOKMARK_TIME", ":rt": "REPOST_TIME" },
      ProjectionExpression: "pk, sk, itemType, workId, bookmarkedAt, repostedAt",
      ReturnConsumedCapacity: "TOTAL",
      ...(start ? { ExclusiveStartKey: start } : {}),
    }));
    const units = page.ConsumedCapacity?.CapacityUnits ?? 0.5;
    readUnits += units;
    for (const item of page.Items ?? []) {
      const list = LISTS.find((l) => l.record === item.itemType || l.companion === item.itemType);
      if (!list || typeof item.pk !== "string" || !item.pk.startsWith("USER#") || typeof item.sk !== "string") continue;
      if (item.itemType === list.record) {
        if (!item.sk.startsWith(list.recordPrefix)) continue;
        records.set(`${item.pk}|${item.sk}`, { list, pk: item.pk, sk: item.sk,
          workId: item.sk.slice(list.recordPrefix.length), at: listedTime(item[list.at]),
          timed: typeof item[list.at] === "string" });
      } else if (item.sk.startsWith(list.timePrefix)) {
        companions.push({ list, pk: item.pk, sk: item.sk });
      }
    }
    start = page.LastEvaluatedKey;
    await sleep(Math.ceil((units / rcuPerSecond) * 1000));
  } while (start);
  return { records, companions, readUnits };
}

/**
 * The time the lists use for a record: its time, or "" when it has none
 * (such a record is listed last; `recordedTime` in src/lib/ownLists.ts).
 */
function listedTime(value) {
  return typeof value === "string" ? value : "";
}

/** What is missing and what is left over. */
function compare({ records, companions }) {
  const wanted = new Map();
  let unusable = 0;
  for (const record of records.values()) {
    // A page cursor holds at most 64 characters of time, and a work id with
    // "#" cannot be read back from a key: the lists cannot page past such a
    // record, so they are not marked ready while one exists.
    if (record.at.length > 64 || record.workId.length === 0 || record.workId.includes("#")) {
      unusable++;
      continue;
    }
    wanted.set(`${record.pk}|${record.list.timePrefix}${record.at}#${record.workId}`, record);
  }
  const present = new Set(companions.map((c) => `${c.pk}|${c.sk}`));
  const missing = [...wanted.entries()].filter(([key]) => !present.has(key)).map(([, record]) => record);
  const orphans = companions.filter((c) => !wanted.has(`${c.pk}|${c.sk}`));
  return { missing, orphans, unusable };
}

function report(label, listing, found) {
  for (const list of LISTS) {
    const records = [...listing.records.values()].filter((r) => r.list === list).length;
    const companions = listing.companions.filter((c) => c.list === list).length;
    const missing = found.missing.filter((r) => r.list === list).length;
    const orphans = found.orphans.filter((c) => c.list === list).length;
    console.log(`${label} ${list.record.toLowerCase()}s: records ${records}, time keys ${companions}, ` +
      `missing ${missing}, left over ${orphans}`);
  }
  if (found.unusable) console.log(`${label} records the lists cannot page past (fix by hand): ${found.unusable}`);
  console.log(`${label} read: about ${Math.ceil(listing.readUnits)} RCU (eventually consistent Scan of the whole table)`);
}

console.log(`${apply ? "APPLY" : "COUNT ONLY"}: ${table} (${region})`);
const first = await listAll();
const found = compare(first);
report("before:", first, found);
const writes = found.missing.length + found.orphans.length;
console.log(`to write: ${writes} transactions, about ${writes * 4} WCU ` +
  `(paced to ${wcuPerSecond} WCU/s: about ${Math.ceil((writes * 4) / wcuPerSecond)} s)`);

if (!apply) {
  console.log("Nothing was written. Run again with --apply to add the time keys and mark the lists ready.");
  process.exit(0);
}

let added = 0;
let removed = 0;
let skipped = 0;
for (const record of found.missing) {
  try {
    await client.send(new TransactWriteCommand({ TransactItems: [
      { ConditionCheck: {
        TableName: table, Key: { pk: record.pk, sk: record.sk },
        ConditionExpression: record.timed
          ? "itemType = :type AND #at = :at"
          : "itemType = :type AND NOT attribute_type(#at, :string)",
        ExpressionAttributeNames: { "#at": record.list.at },
        ExpressionAttributeValues: { ":type": record.list.record, ...(record.timed ? { ":at": record.at } : { ":string": "S" }) },
      } },
      { Put: {
        TableName: table,
        Item: { pk: record.pk, sk: `${record.list.timePrefix}${record.at}#${record.workId}`,
          itemType: record.list.companion, workId: record.workId },
        ConditionExpression: "attribute_not_exists(pk)",
      } },
    ] }));
    added++;
  } catch (error) {
    if (error?.name !== "TransactionCanceledException") throw error;
    skipped++;
  }
  await sleep(Math.ceil((4 / wcuPerSecond) * 1000));
}
for (const companion of found.orphans) {
  const rest = companion.sk.slice(companion.list.timePrefix.length);
  const hash = rest.lastIndexOf("#");
  const at = rest.slice(0, hash);
  const workId = rest.slice(hash + 1);
  try {
    await client.send(new TransactWriteCommand({ TransactItems: [
      { ConditionCheck: {
        TableName: table, Key: { pk: companion.pk, sk: `${companion.list.recordPrefix}${workId}` },
        // Gone, or recorded with another time ("" stands for no time).
        ConditionExpression: at
          ? "attribute_not_exists(pk) OR NOT (#at = :at)"
          : "attribute_not_exists(pk) OR (attribute_type(#at, :string) AND size(#at) > :zero)",
        ExpressionAttributeNames: { "#at": companion.list.at },
        ExpressionAttributeValues: at ? { ":at": at } : { ":string": "S", ":zero": 0 },
      } },
      { Delete: { TableName: table, Key: { pk: companion.pk, sk: companion.sk } } },
    ] }));
    removed++;
  } catch (error) {
    if (error?.name !== "TransactionCanceledException") throw error;
    skipped++;
  }
  await sleep(Math.ceil((4 / wcuPerSecond) * 1000));
}
console.log(`written: added ${added}, removed ${removed}, skipped ${skipped} (changed meanwhile)`);

const second = await listAll();
const after = compare(second);
report("after:", second, after);
if (after.unusable) {
  console.log("Some records cannot be listed by time: the lists are not marked ready.");
  process.exit(1);
}
if (after.missing.length || after.orphans.length) {
  console.log("Something changed meanwhile: the lists are not marked ready. Run again with --apply.");
  process.exit(1);
}
await client.send(new PutCommand({
  TableName: table,
  Item: { ...MARKER, itemType: "OWN_LIST_TIME_KEYS_READY", readyAt: new Date().toISOString() },
}));
console.log("done: every bookmark and repost has its time key; the list pages now read one page of keys.");
