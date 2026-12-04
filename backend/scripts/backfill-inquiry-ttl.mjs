#!/usr/bin/env node
// One-off, run by hand: give the inquiries stored before 2026-12-04 the same
// one-year deletion time (DynamoDB TTL, attribute `ttl`) that new inquiries
// get when they are stored (`src/api/routes/inquiries.ts`,
// `inquiryDeleteAtEpochSeconds`): received time + 365 days, in epoch seconds;
// a received time in the future counts from now.
//
// The privacy policy (Art. 9 item 4) says inquiries saved on the server are
// deleted automatically once a year has passed since receipt, so rows without
// `ttl` must get one.
//
// Nothing runs this automatically (not npm scripts, not CI, not deploys).
//
//   node scripts/backfill-inquiry-ttl.mjs --table niarim-table           # dry run: lists, writes nothing
//   node scripts/backfill-inquiry-ttl.mjs --table niarim-table --write   # sets ttl where it is missing
//
// AWS credentials and the region come from the usual AWS environment
// (`--region` overrides; default ap-northeast-1). Only ids, received times,
// deletion times and sizes are printed: never names, addresses or messages.
//
// Each write is `SET ttl` with a condition (the row is still an inquiry with
// the same received time and still has no `ttl`), so nothing else changes
// and a row changed meanwhile is skipped. GSI7 projects every attribute, so
// each write also writes the GSI7 copy; GSI7 has 1 provisioned WCU, so the
// script waits one second per estimated GSI7 WCU after each write.
import { setTimeout as sleep } from "node:timers/promises";
import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import { DynamoDBDocumentClient, QueryCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";

const RETENTION_SECONDS = 365 * 24 * 60 * 60;
const INQUIRY_ITEM_TYPE = "INQUIRY";

const args = process.argv.slice(2);
function option(name) {
  const at = args.indexOf(name);
  return at >= 0 ? args[at + 1] : undefined;
}
const table = option("--table");
const region = option("--region") ?? process.env.AWS_REGION ?? "ap-northeast-1";
const write = args.includes("--write");
const pauseMsPerWcu = Number(option("--pause-ms-per-wcu") ?? 1000);
if (!table || !/^[A-Za-z0-9_.-]{3,255}$/.test(table) || !Number.isFinite(pauseMsPerWcu) || pauseMsPerWcu < 0) {
  console.error("usage: node scripts/backfill-inquiry-ttl.mjs --table <table name> [--region <region>] [--write]");
  process.exit(2);
}

function deleteAtEpochSeconds(receivedAt, nowMs = Date.now()) {
  return Math.floor(Math.min(Date.parse(receivedAt), nowMs) / 1000) + RETENTION_SECONDS;
}

/** DynamoDB's item size rules (attribute names + values), in bytes. */
function sizeOf(value) {
  if (value === null || value === undefined || typeof value === "boolean") return 1;
  if (typeof value === "string") return Buffer.byteLength(value, "utf8");
  if (typeof value === "number") return Math.ceil(String(Math.abs(value)).replace(/[.-]/g, "").length / 2) + 1;
  if (Array.isArray(value)) return 3 + value.reduce((sum, v) => sum + 1 + sizeOf(v), 0);
  if (typeof value === "object") {
    return 3 + Object.entries(value)
      .reduce((sum, [k, v]) => sum + 1 + Buffer.byteLength(k, "utf8") + sizeOf(v), 0);
  }
  return Buffer.byteLength(String(value), "utf8");
}
function itemSize(item) {
  return Object.entries(item).reduce((sum, [k, v]) => sum + Buffer.byteLength(k, "utf8") + sizeOf(v), 0);
}

const client = DynamoDBDocumentClient.from(new DynamoDBClient({ region }));
const now = Date.now();
const rows = [];
let readBytes = 0;
let cursor;
do {
  const page = await client.send(new QueryCommand({
    TableName: table,
    KeyConditionExpression: "pk = :pk",
    ExpressionAttributeValues: { ":pk": "INQUIRY" },
    ConsistentRead: true,
    ExclusiveStartKey: cursor,
  }));
  for (const item of page.Items ?? []) {
    readBytes += itemSize(item);
    rows.push(item);
  }
  cursor = page.LastEvaluatedKey;
} while (cursor);

const pending = [];
let alreadySet = 0;
const unreadable = [];
for (const item of rows) {
  if (item.itemType !== INQUIRY_ITEM_TYPE) continue;
  if (typeof item.ttl === "number") {
    alreadySet++;
    continue;
  }
  if (typeof item.receivedAt !== "string" || !Number.isFinite(Date.parse(item.receivedAt))) {
    unreadable.push(String(item.sk));
    continue;
  }
  const ttl = deleteAtEpochSeconds(item.receivedAt, now);
  const after = itemSize({ ...item, ttl });
  // A write costs 1 WCU per started KB of the larger of the old and new item,
  // once for the table and once for the GSI7 copy (projection ALL).
  const wcu = Math.max(1, Math.ceil(after / 1024));
  pending.push({ sk: String(item.sk), receivedAt: item.receivedAt, ttl, wcu });
}

const tableWcu = pending.reduce((sum, row) => sum + row.wcu, 0);
console.log(`${write ? "WRITE" : "DRY RUN"}: ${table} (${region})`);
console.log(
  `inquiries: ${rows.filter((r) => r.itemType === INQUIRY_ITEM_TYPE).length}, ` +
  `already have ttl: ${alreadySet}, to set: ${pending.length}, unreadable receivedAt (left as is): ${unreadable.length}`,
);
console.log(`read cost of this listing: about ${Math.max(1, Math.ceil(readBytes / 4096))} RCU (strongly consistent query)`);
console.log(
  `write cost: about ${tableWcu} WCU on the table and ${tableWcu} WCU on GSI7 ` +
  `(paced to GSI7's 1 WCU: about ${Math.ceil((tableWcu * pauseMsPerWcu) / 1000)} s)`,
);
for (const row of pending) {
  const deleteAt = new Date(row.ttl * 1000).toISOString();
  const past = row.ttl * 1000 <= now ? "  (past: deleted by DynamoDB within a few days)" : "";
  console.log(`  ${row.sk}  received ${row.receivedAt}  delete at ${deleteAt}  ttl=${row.ttl}  ~${row.wcu} WCU${past}`);
}
for (const sk of unreadable) console.log(`  ${sk}  receivedAt is not a date: not changed (check it by hand)`);

if (!write) {
  console.log("Nothing was written. Run again with --write to set these ttl values.");
  process.exit(0);
}

let written = 0;
let skipped = 0;
for (const row of pending) {
  try {
    await client.send(new UpdateCommand({
      TableName: table,
      Key: { pk: "INQUIRY", sk: row.sk },
      UpdateExpression: "SET #ttl = :ttl",
      ConditionExpression:
        "attribute_exists(pk) AND itemType = :type AND receivedAt = :received AND attribute_not_exists(#ttl)",
      ExpressionAttributeNames: { "#ttl": "ttl" },
      ExpressionAttributeValues: { ":ttl": row.ttl, ":type": INQUIRY_ITEM_TYPE, ":received": row.receivedAt },
    }));
    written++;
    console.log(`  set ${row.sk}`);
  } catch (error) {
    if (error?.name !== "ConditionalCheckFailedException") throw error;
    skipped++;
    console.log(`  skipped ${row.sk} (changed meanwhile or already has ttl)`);
  }
  await sleep(row.wcu * pauseMsPerWcu);
}
console.log(`done: set ${written}, skipped ${skipped}. Run again without --write to check that nothing is left.`);
