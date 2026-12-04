// What the hourly statistics sweep (src/batch/statsSweep.ts) costs, measured
// on DynamoDB Local with the stack's own table and indexes (the units it
// reports follow DynamoDB's rounding). A table of N works with 20 other items
// a work (bookmarks, follows and the like, about 250 bytes; the model of
// README「表の中身の手入れ」), whose counts were fetched evenly over the last
// 29 days and which have no due markers yet, as in production before them:
// the first run (its table walk gives every work its marker), then 28 days
// of hourly runs (the next walk comes in the last one). Beside it, one hourly
// pass of the sweep before the markers (a Scan of 25 items a page, one Lambda
// call a page) replayed on the same table. Prints the figures, and writes
// them to NIARIM_STATS_SWEEP_COST_REPORT when that is set.
//
// Run with NIARIM_PLAZA_E2E_DYNAMODB (see test/e2e/README.md) and
// NIARIM_STATS_SWEEP_COST=1; NIARIM_STATS_SWEEP_COST_WORKS="1000,10000"
// picks the sizes and NIARIM_PLAZA_INDEX_STAGE the index stage. Skipped
// otherwise (it takes minutes).
import { appendFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { post, signIn } from "./e2e/plazaActors";
import { dynamoItemSize } from "./e2e/capacityMeter";
import type { StatsSweepSummary } from "../src/batch/statsSweep";

const endpoint = localDynamoEndpoint();
const enabled = Boolean(endpoint && process.env.NIARIM_STATS_SWEEP_COST);
const sizes = (process.env.NIARIM_STATS_SWEEP_COST_WORKS ?? "1000,10000")
  .split(",").map((s) => Number(s.trim())).filter((n) => Number.isSafeInteger(n) && n > 0);

const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;
const OTHER_ITEMS_PER_WORK = 20;
const OTHER_ITEM_BYTES = 250;
const WINDOW_HOURS = 28 * 24;

// The production pace and run budget (statsSweep.ts).
const PACE = { read: 2, write: 2, index: 0.5 };
const BURST_SECONDS = 10;
const RUN_SECONDS = 240;
const MEMORY_GB = 0.25;

type Raw = Record<string, any>;

interface Tick {
  hour: number;
  runs: number;
  read: number;
  write: number;
  index: Record<string, number>;
  walked: boolean;
  refreshed: number;
  expired: number;
  indexesAdded: number;
  youtubeCalls: number;
  dueMarkers: number;
}

/** Seconds the production pace makes a tick of this work take. */
function pacedSeconds(t: Pick<Tick, "read" | "write" | "index">): number {
  return Math.max(
    0,
    t.read / PACE.read - BURST_SECONDS,
    t.write / PACE.write - BURST_SECONDS,
    ...Object.values(t.index).map((u) => u / PACE.index - BURST_SECONDS),
  );
}

/** Lambda runs a tick takes in production (each run works 240 s at most). */
const pacedRuns = (t: Tick) => Math.max(1, Math.ceil(pacedSeconds(t) / RUN_SECONDS));

function addTick(sum: Omit<Tick, "hour" | "walked">, t: Tick): void {
  sum.runs += t.runs;
  sum.read += t.read;
  sum.write += t.write;
  for (const [name, used] of Object.entries(t.index)) sum.index[name] = (sum.index[name] ?? 0) + used;
  sum.refreshed += t.refreshed;
  sum.expired += t.expired;
  sum.indexesAdded += t.indexesAdded;
  sum.youtubeCalls += t.youtubeCalls;
  sum.dueMarkers += t.dueMarkers;
}

const emptySum = (): Omit<Tick, "hour" | "walked"> => ({
  runs: 0, read: 0, write: 0, index: {}, refreshed: 0, expired: 0,
  indexesAdded: 0, youtubeCalls: 0, dueMarkers: 0,
});

const round = (n: number, digits = 3) => Math.round(n * 10 ** digits) / 10 ** digits;

describe.skipIf(!enabled)("statistics sweep cost (local stack)", () => {
  for (const works of sizes) {
    it(`${works} works`, async () => {
      const plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
      try {
        const budget = await import("../src/lib/youtubeQuotaBudget");
        budget.resetYoutubeQuotaBudgetForTest();
        const report = await measure(plaza, works);
        const line = JSON.stringify(report);
        console.log(line);
        const file = process.env.NIARIM_STATS_SWEEP_COST_REPORT;
        if (file) appendFileSync(file, `${line}\n`);
      } finally {
        await plaza.stop();
      }
    }, 4 * 60 * 60 * 1000);
  }
});

async function batchWrite(plaza: LocalPlaza, items: Raw[]): Promise<void> {
  let requests = items.map((Item) => ({ PutRequest: { Item } }));
  for (let attempt = 0; requests.length; attempt++) {
    if (attempt > 20) throw new Error("BatchWriteItem kept leaving items");
    const result = await plaza.dynamo("BatchWriteItem", {
      RequestItems: { [plaza.tableName]: requests },
    });
    requests = result.UnprocessedItems?.[plaza.tableName] ?? [];
  }
}

async function writeAll(plaza: LocalPlaza, items: Raw[]): Promise<void> {
  const chunks: Raw[][] = [];
  for (let i = 0; i < items.length; i += 25) chunks.push(items.slice(i, i + 25));
  let next = 0;
  await Promise.all(Array.from({ length: 8 }, async () => {
    while (next < chunks.length) await batchWrite(plaza, chunks[next++]);
  }));
}

async function deletePartition(plaza: LocalPlaza, pk: string): Promise<void> {
  for (;;) {
    const r = await plaza.dynamo("Query", {
      TableName: plaza.tableName, KeyConditionExpression: "pk = :pk",
      ExpressionAttributeValues: { ":pk": { S: pk } }, ConsistentRead: true,
    });
    if (!r.Items?.length) return;
    for (const item of r.Items) {
      await plaza.dynamo("DeleteItem", { TableName: plaza.tableName, Key: { pk: item.pk, sk: item.sk } });
    }
  }
}

/** Replaces every string value equal to `from` (the template's id) with `to`. */
function withId(value: any, from: string, to: string): any {
  if (Array.isArray(value)) return value.map((v) => withId(v, from, to));
  if (value && typeof value === "object") {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, withId(v, from, to)]));
  }
  return typeof value === "string" ? value.split(from).join(to) : value;
}

async function measure(plaza: LocalPlaza, works: number) {
  // A posted work is the template every seeded work is copied from.
  const actor = await signIn(plaza, "cost-author");
  const posted = await post(actor, { title: "Cost template", privacyStatus: "unlisted" });
  expect(posted.register.status).toBe(201);
  const templateId = posted.workId;
  const template = (await plaza.dynamo("GetItem", {
    TableName: plaza.tableName,
    Key: { pk: { S: `WORK#${templateId}` }, sk: { S: "META" } },
    ConsistentRead: true,
  })).Item as Raw;
  const channelId = plaza.youtube.videos.get(templateId)!.channelId;
  await plaza.dynamo("DeleteItem", {
    TableName: plaza.tableName, Key: { pk: { S: `WORK#${templateId}` }, sk: { S: "META" } },
  });

  const t0 = Math.floor(Date.now() / HOUR) * HOUR;
  const seeded: Raw[] = [];
  const workBytes: number[] = [];
  for (let i = 0; i < works; i++) {
    const id = `cw${i.toString(36).padStart(9, "0")}`;
    const fetched = t0 - Math.round(((i + 0.5) / works) * 29 * DAY);
    const item = withId(template, templateId, id) as Raw;
    item.lastFetchedAt = { S: new Date(fetched).toISOString() };
    item.likeCount = { N: String(i % 97) };
    item.commentCount = { N: String(i % 13) };
    item.viewCount = { N: String(100 + i) };
    seeded.push(item);
    workBytes.push(dynamoItemSize(item));
    plaza.youtube.addVideo({
      id, channelId, privacyStatus: "unlisted",
      likeCount: (i % 97) + 1, commentCount: i % 13, viewCount: 101 + i,
    });
  }
  const others: Raw[] = [];
  for (let j = 0; j < works * OTHER_ITEMS_PER_WORK; j++) {
    const item: Raw = {
      pk: { S: `USER#cost${Math.floor(j / 40).toString(36)}` },
      sk: { S: `BOOKMARK#cw${(j % works).toString(36).padStart(9, "0")}#${j}` },
      itemType: { S: "BOOKMARK" },
      createdAt: { S: new Date(t0 - (j % 1000) * HOUR).toISOString() },
    };
    item.pad = { S: "x".repeat(Math.max(0, OTHER_ITEM_BYTES - dynamoItemSize(item) - 3)) };
    others.push(item);
  }
  await writeAll(plaza, [...seeded, ...others]);
  // As in production before the markers: none.
  await deletePartition(plaza, "STATS_DUE");

  let items = 0;
  let countFrom: unknown;
  do {
    const r = await plaza.dynamo("Scan", {
      TableName: plaza.tableName, Select: "COUNT", ExclusiveStartKey: countFrom,
    });
    items += r.Count ?? 0;
    countFrom = r.LastEvaluatedKey;
  } while (countFrom);

  // Before: one hourly pass of the old sweep (25 items a page, a Lambda call
  // a page and a statistics call for each page with a work 29 days old).
  const oldNow = t0 + HOUR;
  let oldPages = 0;
  let oldRead = 0;
  let oldStatsCalls = 0;
  let oldWorks = 0;
  let start: unknown;
  do {
    const r = await plaza.dynamo("Scan", {
      TableName: plaza.tableName,
      FilterExpression: "itemType = :type",
      ExpressionAttributeValues: { ":type": { S: "WORK" } },
      Limit: 25,
      ExclusiveStartKey: start,
      ReturnConsumedCapacity: "TOTAL",
    });
    oldPages++;
    oldRead += r.ConsumedCapacity?.CapacityUnits ?? 0;
    oldWorks += r.Items?.length ?? 0;
    const stale = (r.Items ?? []).filter((item: Raw) =>
      oldNow - Date.parse(item.lastFetchedAt.S) >= 29 * DAY).length;
    oldStatsCalls += Math.ceil(stale / 50);
    start = r.LastEvaluatedKey;
  } while (start);
  expect(oldWorks).toBe(works);

  // After: the first run and 28 days of hourly runs.
  const ticks: Tick[] = [];
  for (let hour = 0; hour <= WINDOW_HOURS; hour++) {
    const runs: StatsSweepSummary[] = await plaza.runStatsSweep(new Date(t0 + hour * HOUR), 200);
    const tick: Tick = {
      hour, runs: runs.length, read: 0, write: 0, index: {}, walked: false,
      refreshed: 0, expired: 0, indexesAdded: 0, youtubeCalls: 0, dueMarkers: 0,
    };
    for (const run of runs) {
      expect(run.leaseBusy).toBe(false);
      expect(run.fetchFailed).toBe(false);
      expect(run.quotaStopped).toBe(false);
      tick.read += run.capacity.tableRead;
      tick.write += run.capacity.tableWrite;
      for (const [name, used] of Object.entries(run.capacity.indexWrite)) {
        tick.index[name] = (tick.index[name] ?? 0) + used;
      }
      tick.walked ||= run.passWorks > 0;
      tick.refreshed += run.refreshed;
      tick.expired += run.expired;
      tick.indexesAdded += run.indexesAdded;
      tick.youtubeCalls += run.youtubeCalls;
      tick.dueMarkers += run.dueMarkers;
    }
    expect(runs.at(-1)!.backlog).toBe(false);
    ticks.push(tick);
  }
  const first = ticks[0];
  const window = ticks.slice(1);
  expect(first.walked).toBe(true);
  expect(window.filter((t) => t.walked).map((t) => t.hour)).toEqual([WINDOW_HOURS]);

  // Every work was refreshed in time and none lost its counts.
  const end = t0 + WINDOW_HOURS * HOUR;
  const due = await import("../src/lib/statsDue");
  let stored = 0;
  let start2: unknown;
  do {
    const r = await plaza.dynamo("Scan", {
      TableName: plaza.tableName,
      FilterExpression: "itemType = :type",
      ExpressionAttributeValues: { ":type": { S: "WORK" } },
      ExclusiveStartKey: start2,
    });
    for (const item of r.Items ?? []) {
      expect(item.likeCount).toBeDefined();
      expect(end).toBeLessThanOrEqual(due.forceDeleteDeadlineMs(item.lastFetchedAt.S));
      stored++;
    }
    start2 = r.LastEvaluatedKey;
  } while (start2);
  expect(stored).toBe(works);
  const total = emptySum();
  for (const t of ticks) addTick(total, t);
  expect(total.expired).toBe(0);
  expect(total.refreshed).toBeGreaterThanOrEqual(Math.floor(works * 27 / 29));

  const walkTick = window.at(-1)!;
  const hourly = window.slice(0, -1);
  const hourlySum = emptySum();
  for (const t of hourly) addTick(hourlySum, t);
  const windowSum = emptySum();
  for (const t of window) addTick(windowSum, t);
  const indexMax = (index: Record<string, number>) => Math.max(0, ...Object.values(index));
  const seconds = WINDOW_HOURS * 3600;
  const pacedWindowRuns = window.reduce((n, t) => n + pacedRuns(t), 0);
  const pacedWindowSeconds = window.reduce((n, t) => n + pacedSeconds(t), 0);
  const busiest = hourly.reduce((a, t) => (pacedSeconds(t) > pacedSeconds(a) ? t : a), hourly[0]);

  return {
    works,
    tableItems: items,
    otherItemsPerWork: OTHER_ITEMS_PER_WORK,
    workItemBytes: Math.round(workBytes.reduce((a, b) => a + b, 0) / works),
    before: {
      pagesPerHour: oldPages,
      tableReadPerHour: round(oldRead),
      tableReadPerSecond: round(oldRead / 3600),
      lambdaCallsPerMonth: oldPages * 720,
      statsCallsPerHour: oldStatsCalls,
    },
    firstRun: {
      tableRead: round(first.read),
      tableWrite: round(first.write),
      indexWriteMax: round(indexMax(first.index)),
      pacedSeconds: Math.round(pacedSeconds(first)),
      pacedLambdaRuns: pacedRuns(first),
    },
    after28Days: {
      runsInTest: windowSum.runs,
      tableRead: round(windowSum.read),
      tableWrite: round(windowSum.write),
      indexWrite: Object.fromEntries(Object.entries(windowSum.index).map(([k, v]) => [k, round(v)])),
      tableReadPerSecond: round(windowSum.read / seconds, 4),
      tableWritePerSecond: round(windowSum.write / seconds, 4),
      indexWritePerSecondMax: round(indexMax(windowSum.index) / seconds, 4),
      refreshed: windowSum.refreshed,
      statsCalls: windowSum.youtubeCalls,
      hourlyRunsOnly: {
        tableRead: round(hourlySum.read),
        tableWrite: round(hourlySum.write),
        indexWrite: Object.fromEntries(Object.entries(hourlySum.index).map(([k, v]) => [k, round(v)])),
      },
      walk: {
        tableRead: round(walkTick.read),
        tableWrite: round(walkTick.write),
        pacedSeconds: Math.round(pacedSeconds(walkTick)),
        pacedLambdaRuns: pacedRuns(walkTick),
      },
      busiestHour: {
        tableRead: round(busiest.read),
        tableWrite: round(busiest.write),
        indexWriteMax: round(indexMax(busiest.index)),
        pacedSeconds: Math.round(pacedSeconds(busiest)),
      },
      pacedLambdaRuns: pacedWindowRuns,
      pacedLambdaGbSeconds: Math.round(MEMORY_GB * (pacedWindowSeconds + pacedWindowRuns)),
      // Each write to a work is a MODIFY the API Lambda's stream filter passes.
      streamLambdaCalls: windowSum.refreshed + windowSum.expired + windowSum.indexesAdded,
    },
    perUnit: {
      walkReadPerItem: round(walkTick.read / items, 6),
      walkWritePerWork: round(walkTick.write / works, 4),
      refreshReadPerWork: round((hourlySum.read - hourly.length * idleRead(hourly)) / Math.max(1, hourlySum.refreshed), 4),
      refreshWritePerWork: round((hourlySum.write - hourly.length * idleWrite(hourly)) / Math.max(1, hourlySum.refreshed), 4),
      refreshIndexWritePerWork: Object.fromEntries(Object.entries(hourlySum.index)
        .map(([k, v]) => [k, round(v / Math.max(1, hourlySum.refreshed), 4)])),
      idleRunRead: idleRead(hourly),
      idleRunWrite: idleWrite(hourly),
      oldReadPerItem: round(oldRead / items, 6),
    },
  };
}

/** What a run with nothing due uses (the lease and the marker query). */
function idleRead(ticks: Tick[]): number {
  const idle = ticks.filter((t) => t.dueMarkers === 0);
  return idle.length ? round(idle.reduce((n, t) => n + t.read, 0) / idle.length) : 0;
}

function idleWrite(ticks: Tick[]): number {
  const idle = ticks.filter((t) => t.dueMarkers === 0);
  return idle.length ? round(idle.reduce((n, t) => n + t.write, 0) / idle.length) : 0;
}
