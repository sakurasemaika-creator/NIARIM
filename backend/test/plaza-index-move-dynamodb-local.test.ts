// The move of the Work Plaza listing indexes to lean projections
// (lib/plazaIndexLayout.ts, backend/README.md「作品広場の索引の作り直し」) on
// LocalPlaza (the real handlers on DynamoDB Local, the table from the CDK
// stack):
// - one table walked through every step with UpdateTable, as CloudFormation
//   does it in production: every list answers the same before and after each
//   step, also for data written before the new index existed;
// - the capacity a bookmark, a post and each list use at the first and the
//   last step (NIARIM_PLAZA_INDEX_CAPACITY_REPORT=<file> writes it as JSON);
// - scripts/repair-work-index-keys.ts on real items, dry run and --apply.
//
// Runs only with NIARIM_PLAZA_E2E_DYNAMODB set (see backend/README.md
// 「作品広場をローカルで動かして確かめる」). Nothing reaches AWS or Google.
import { randomUUID } from "node:crypto";
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { FINAL_PLAZA_INDEX_STAGE, plazaIndexLayout } from "../lib/plazaIndexLayout";
import { PLAZA_INDEXES } from "../src/lib/plazaIndexes";
import { CapacityMeter, type CapacityTally } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { getItem, post, setAttributes, signIn, type Actor } from "./e2e/plazaActors";
import { stackDefinitions } from "./e2e/stack";

const endpoint = localDynamoEndpoint();
vi.setConfig({ testTimeout: 600_000, hookTimeout: 120_000 });

// A free account posts once a YouTube day; each post here is a day later.
const DAY = 24 * 60 * 60_000;
const meter = new CapacityMeter();
let meterAttached = false;
async function startPlaza(stage: number, name: string): Promise<LocalPlaza> {
  const plaza = await new LocalPlaza({
    // Not the clock alone: the tests fix it, so every run would ask for the same name and fail on a
    // table that a stopped earlier run left in DynamoDB Local.
    dynamoEndpoint: endpoint!, tableName: `niarim-index-${name}-${Date.now()}-${randomUUID().slice(0, 8)}`,
    indexStage: stage,
  }).start();
  if (!meterAttached) {
    meter.attach((await import("../src/lib/dynamo")).ddb);
    meterAttached = true;
  }
  return plaza;
}

/** Waits until the table and every index are ACTIVE. */
async function settle(plaza: LocalPlaza): Promise<string[]> {
  for (let i = 0; i < 300; i++) {
    const { Table } = await plaza.dynamo("DescribeTable", { TableName: plaza.tableName });
    const indexes = (Table.GlobalSecondaryIndexes ?? []) as { IndexName: string; IndexStatus: string }[];
    if (Table.TableStatus === "ACTIVE" && indexes.every((g) => g.IndexStatus === "ACTIVE")) {
      return indexes.map((g) => g.IndexName).sort();
    }
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error("table did not settle");
}

/**
 * One deploy of the runbook: the UpdateTable CloudFormation makes for the
 * change from [from] to [to] (one index added or removed; capacity is not
 * provisioned on DynamoDB Local).
 */
async function deployStep(plaza: LocalPlaza, from: number, to: number): Promise<void> {
  const before = stackDefinitions(from).table;
  const after = stackDefinitions(to).table;
  const had = new Set(before.globalSecondaryIndexes.map((g) => g.IndexName));
  const has = new Set(after.globalSecondaryIndexes.map((g) => g.IndexName));
  const added = after.globalSecondaryIndexes.filter((g) => !had.has(g.IndexName));
  const removed = [...had].filter((name) => !has.has(name));
  expect(added.length + removed.length, `step ${to}`).toBeLessThanOrEqual(1);
  if (added.length) {
    const keys = new Set(added[0].KeySchema.map((k) => k.AttributeName));
    await plaza.dynamo("UpdateTable", {
      TableName: plaza.tableName,
      AttributeDefinitions: after.attributeDefinitions.filter((d) => keys.has(d.AttributeName)),
      GlobalSecondaryIndexUpdates: [{ Create: added[0] }],
    });
  }
  if (removed.length) {
    await plaza.dynamo("UpdateTable", {
      TableName: plaza.tableName,
      GlobalSecondaryIndexUpdates: [{ Delete: { IndexName: removed[0] } }],
    });
  }
  expect(await settle(plaza), `step ${to}`).toEqual(
    after.globalSecondaryIndexes.map((g) => g.IndexName).sort());
}

type Work = { workId: string; title?: string; bookmarkCount?: number; tags?: string[] };

async function listAll(plaza: LocalPlaza, label: string, path: string, auth?: Actor): Promise<Work[]> {
  const works: Work[] = [];
  let cursor: string | undefined;
  for (let page = 0; page < 20; page++) {
    const url = cursor ? `${path}${path.includes("?") ? "&" : "?"}cursor=${encodeURIComponent(cursor)}` : path;
    const reply = await meter.measure(label, () => plaza.call("GET", url, { auth: auth?.auth() }));
    expect(reply.status, `${url}: ${reply.text}`).toBe(200);
    works.push(...(reply.json.works as Work[]));
    cursor = reply.json.nextCursor ?? undefined;
    if (!cursor) return works;
  }
  throw new Error(`${path} did not finish`);
}

/** What the listing routes answer, in a form that compares across tables
 * (titles instead of random ids) and keeps each work's whole public shape. */
async function lists(plaza: LocalPlaza, label: string, alice: Actor, tag: string) {
  const view = (works: Work[]) => works.map((w) => ({
    title: w.title, bookmarks: w.bookmarkCount, tags: w.tags, fields: Object.keys(w).sort().join(","),
  }));
  const missions = async (path: string) => {
    const reply = await meter.measure(`${label}:missions`, () => plaza.call("GET", path, { auth: alice.auth() }));
    expect(reply.status, `${path}: ${reply.text}`).toBe(200);
    return reply.json;
  };
  return {
    latest: view(await listAll(plaza, `${label}:latest`, "/works/latest")),
    search: view(await listAll(plaza, `${label}:search`, `/works/latest?q=${encodeURIComponent(tag)}&tagMode=true&exact=true`)),
    titleSearch: view(await listAll(plaza, `${label}:search`, "/works/latest?q=walk")),
    author: view(await listAll(plaza, `${label}:author-works`, `/users/${alice.id}/works`)),
    mine: view(await listAll(plaza, `${label}:me-works`, "/me/works", alice)),
    rankingAll: view(await listAll(plaza, `${label}:ranking:all`, "/ranking/all")),
    rankingDaily: view(await listAll(plaza, `${label}:ranking:daily`, "/ranking/daily")),
    rankingMonthly: view(await listAll(plaza, `${label}:ranking:monthly`, "/ranking/monthly")),
    missions: await missions("/me/missions"),
    grid: await missions("/me/missions/grid"),
    achievements: await missions("/me/missions/work-achievements"),
  };
}

function indexesUsed(label: string): { reads: string[]; writes: string[] } {
  const reads = new Set<string>();
  const writes = new Set<string>();
  for (const [name, tally] of meter.byLabel) {
    if (!name.startsWith(`${label}:`)) continue;
    for (const [index, units] of Object.entries(tally)) {
      if (index === "table") continue;
      if (units.read > 0) reads.add(index);
      if (units.write > 0) writes.add(index);
    }
  }
  return { reads: [...reads].sort(), writes: [...writes].sort() };
}

describe.skipIf(!endpoint)("lean listing indexes (DynamoDB Local)", () => {
  beforeAll(() => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(new Date("2027-03-10T03:00:00Z"));
  });
  afterAll(() => vi.useRealTimers());

  it("answers the same at every step of the move, on one table", async () => {
    const plaza = await startPlaza(0, "walk");
    try {
      const alice = await signIn(plaza, "alice");
      const bob = await signIn(plaza, "bob");
      const viewers = [await signIn(plaza, "carol"), await signIn(plaza, "dave")];
      const ids: string[] = [];
      for (let i = 0; i < 4; i++) {
        const posted = await post(i === 3 ? bob : alice, {
          title: `walk ${i}`, privacyStatus: i === 2 ? "unlisted" : "public",
        });
        expect(posted.register.status, posted.register.text).toBe(201);
        ids.push(posted.workId);
        vi.setSystemTime(Date.now() + DAY);
      }
      for (const [n, viewer] of viewers.entries()) {
        for (const id of ids.slice(0, 3 - n)) {
          expect((await viewer.post(`/works/${id}/bookmark`)).json.bookmarked).toBe(true);
        }
      }
      expect((await alice.patch(`/works/${ids[1]}/tags`, { action: "add", tag: "walktag" })).status).toBe(200);
      await plaza.drain();

      let previous = await lists(plaza, "walk0", alice, "walktag");
      expect(previous.latest.map((w) => w.title)).toEqual(["walk 3", "walk 2", "walk 1", "walk 0"]);
      expect(previous.rankingAll.map((w) => [w.title, w.bookmarks]).sort())
        .toEqual([["walk 0", 2], ["walk 1", 2], ["walk 3", 0]]);
      expect(previous.search.map((w) => w.title)).toEqual(["walk 1"]);
      expect(previous.mine.map((w) => w.title).sort()).toEqual(["walk 0", "walk 1", "walk 2"]);

      for (let stage = 1; stage <= FINAL_PLAZA_INDEX_STAGE; stage++) {
        await deployStep(plaza, stage - 1, stage);
        // Past the minute a Lambda container remembers a missing lean index.
        vi.setSystemTime(Date.now() + 61_000);
        const now = await lists(plaza, `walk${stage}`, alice, "walktag");
        expect(now, `after step ${stage}`).toEqual(previous);

        // Each list is read from the lean index as soon as it is there.
        const layout = new Set(plazaIndexLayout(stage).indexes.map((index) => index.name));
        const { reads } = indexesUsed(`walk${stage}`);
        for (const spec of Object.values(PLAZA_INDEXES)) {
          const expected = layout.has(spec.lean) ? spec.lean : spec.legacy;
          const other = layout.has(spec.lean) ? spec.legacy : spec.lean;
          expect(reads, `step ${stage}`).toContain(expected);
          expect(reads, `step ${stage}`).not.toContain(other);
        }

        // Writes at this step show up in the lists after the next one.
        const viewer = viewers[stage % 2];
        const target = ids[stage % 2];
        await viewer.post(`/works/${target}/bookmark`);
        if (stage === 4) {
          expect((await alice.patch(`/works/${ids[0]}`, { isNiarimPublished: false })).status).toBe(200);
        }
        if (stage === 6) {
          expect((await alice.patch(`/works/${ids[0]}`, { isNiarimPublished: true })).status).toBe(200);
        }
        if (stage === 7) {
          expect((await alice.patch(`/works/${ids[0]}/tags`, { action: "add", tag: "walktag" })).status).toBe(200);
        }
        await plaza.drain();
        previous = await lists(plaza, `walk${stage}b`, alice, "walktag");
      }
      expect(previous.search.map((w) => w.title).sort()).toEqual(["walk 0", "walk 1"]);
      expect(previous.latest.map((w) => w.title)).toEqual(["walk 3", "walk 2", "walk 1", "walk 0"]);
      const stored = await getItem(plaza, { pk: `WORK#${ids[0]}`, sk: "META" });
      expect(previous.rankingAll.find((w) => w.title === "walk 0")?.bookmarks).toBe(stored.bookmarkCount);
    } finally {
      await plaza.stop();
    }
  });

  it("measures what a bookmark, a post and each list use, first and last step", async () => {
    const runs: Record<string, Record<string, CapacityTally>> = {};
    for (const stage of [0, FINAL_PLAZA_INDEX_STAGE]) {
      const plaza = await startPlaza(stage, `capacity${stage}`);
      const label = `s${stage}`;
      try {
        const alice = await signIn(plaza, "alice");
        const viewers: Actor[] = [];
        for (const name of ["carol", "dave", "erin", "frank"]) viewers.push(await signIn(plaza, name));
        const ids: string[] = [];
        for (let i = 0; i < 6; i++) {
          const posted = await meter.measure(`${label}:post`, () => post(alice, {
            title: `capacity ${i}`, privacyStatus: "public",
            description: "A short description so the item has a realistic size. ".repeat(4),
          }));
          expect(posted.register.status, posted.register.text).toBe(201);
          ids.push(posted.workId);
          vi.setSystemTime(Date.now() + DAY);
        }
        for (const viewer of viewers) {
          for (const id of ids) {
            const reply = await meter.measure(`${label}:bookmark`, () => viewer.post(`/works/${id}/bookmark`));
            expect(reply.json.bookmarked).toBe(true);
          }
        }
        for (const id of ids) {
          const reply = await meter.measure(`${label}:unbookmark`, () => viewers[0].post(`/works/${id}/bookmark`));
          expect(reply.json.bookmarked).toBe(false);
          await meter.measure(`${label}:tags`, () => alice.patch(`/works/${id}/tags`, { action: "add", tag: "cap" }));
        }
        for (const id of ids.slice(0, 3)) {
          for (const published of [false, true]) {
            const reply = await meter.measure(`${label}:patch:visibility`, () =>
              alice.patch(`/works/${id}`, { isNiarimPublished: published }));
            expect(reply.status, reply.text).toBe(200);
          }
        }
        await meter.measure(`${label}:stream`, () => plaza.drain());
        for (let i = 0; i < 3; i++) await lists(plaza, label, alice, "cap");
      } finally {
        await plaza.stop();
      }
      runs[stage] = Object.fromEntries([...meter.byLabel.keys()]
        .filter((name) => name.startsWith(`${label}:`))
        .map((name) => [name.slice(label.length + 1), meter.perCall(name)]));
    }

    const first = runs[0];
    const last = runs[FINAL_PLAZA_INDEX_STAGE];
    const report = { stages: { first: 0, last: FINAL_PLAZA_INDEX_STAGE }, perCall: { first, last } };
    const path = process.env.NIARIM_PLAZA_INDEX_CAPACITY_REPORT;
    if (path) {
      mkdirSync(dirname(path), { recursive: true });
      writeFileSync(path, JSON.stringify(report, null, 2));
    }
    console.log(JSON.stringify(report, null, 1));

    const writes = (tally: CapacityTally | undefined, name: string) => tally?.[name]?.write ?? 0;
    const indexWrites = (tally: CapacityTally | undefined) =>
      Object.entries(tally ?? {}).filter(([name]) => name !== "table").reduce((n, [, u]) => n + u.write, 0);
    // A bookmark changes the count and the ranking key only: the author,
    // own-list and latest indexes are not written at all.
    for (const kind of ["bookmark", "unbookmark"]) {
      for (const spec of [PLAZA_INDEXES.author, PLAZA_INDEXES.authorAll, PLAZA_INDEXES.latest]) {
        expect(writes(first[kind], spec.legacy), `${kind} ${spec.legacy}`).toBeGreaterThan(0);
        expect(writes(last[kind], spec.lean), `${kind} ${spec.lean}`).toBe(0);
      }
      expect(writes(last[kind], PLAZA_INDEXES.ranking.lean))
        .toBeLessThan(writes(first[kind], PLAZA_INDEXES.ranking.legacy));
      expect(indexWrites(last[kind])).toBeLessThan(indexWrites(first[kind]) / 2);
    }
    // No listing index costs more to keep up for any write.
    for (const kind of ["post", "tags", "patch:visibility"]) {
      for (const spec of Object.values(PLAZA_INDEXES)) {
        expect(writes(last[kind], spec.lean), `${kind} ${spec.lean}`)
          .toBeLessThanOrEqual(writes(first[kind], spec.legacy) + 1e-9);
      }
    }
    // The last step never touches a legacy index, the first never a lean one.
    for (const spec of Object.values(PLAZA_INDEXES)) {
      for (const tally of Object.values(last)) expect(tally).not.toHaveProperty(spec.legacy);
      for (const tally of Object.values(first)) expect(tally).not.toHaveProperty(spec.lean);
    }
  });

  it("repairs ranking keys that disagree with the work, and only with --apply", async () => {
    const plaza = await startPlaza(FINAL_PLAZA_INDEX_STAGE, "repair");
    try {
      const alice = await signIn(plaza, "alice");
      const viewer = await signIn(plaza, "carol");
      const ids: string[] = [];
      for (let i = 0; i < 5; i++) {
        const posted = await post(alice, { title: `repair ${i}`, privacyStatus: "public" });
        expect(posted.register.status, posted.register.text).toBe(201);
        ids.push(posted.workId);
        vi.setSystemTime(Date.now() + DAY);
        await viewer.post(`/works/${posted.workId}/bookmark`);
      }
      await plaza.drain();
      const key = (id: string) => ({ pk: `WORK#${id}`, sk: "META" });
      // A stray sort key on a work out of the ranking (account erasure fails
      // on it), a stale one, and a ranked work without one.
      expect((await alice.patch(`/works/${ids[0]}`, { isNiarimPublished: false })).status).toBe(200);
      await setAttributes(plaza, key(ids[0]), { gsi2sk: 1 });
      await setAttributes(plaza, key(ids[1]), { gsi2sk: 9 });
      await plaza.dynamo("UpdateItem", {
        TableName: plaza.tableName, Key: { pk: { S: key(ids[2]).pk }, sk: { S: "META" } },
        UpdateExpression: "REMOVE gsi2sk",
      });
      const { repairWorkIndexKeys } = await import("../scripts/repair-work-index-keys");
      const lines: string[] = [];
      const dry = await repairWorkIndexKeys({ apply: false, readUnitsPerSecond: 1000, log: (l) => lines.push(l) });
      expect(dry.findings).toEqual({ strayRankingSort: 1, staleRankingSort: 1, missingRankingSort: 1 });
      expect(dry.repaired).toBe(0);
      expect(dry.works).toBe(5);
      expect((await getItem(plaza, key(ids[0]))).gsi2sk).toBe(1);
      expect(lines.map((l) => JSON.parse(l).outcome)).not.toContain("repaired");

      const applied = await repairWorkIndexKeys({ apply: true, readUnitsPerSecond: 1000, log: () => undefined });
      expect(applied.repaired).toBe(3);
      expect((await getItem(plaza, key(ids[0]))).gsi2sk).toBeUndefined();
      expect((await getItem(plaza, key(ids[1]))).gsi2sk).toBe(1);
      expect((await getItem(plaza, key(ids[2]))).gsi2sk).toBe(1);
      const again = await repairWorkIndexKeys({ apply: false, readUnitsPerSecond: 1000, log: () => undefined });
      expect(again.findings).toEqual({});
      const ranking = await listAll(plaza, "repair:ranking", "/ranking/all");
      expect(ranking.map((w) => w.title).sort()).toEqual(["repair 1", "repair 2", "repair 3", "repair 4"]);
    } finally {
      await plaza.stop();
    }
  });
});
