// The time-ordered keys of the bookmark and repost lists (src/lib/ownLists.ts)
// on LocalPlaza (the real API on DynamoDB Local with the table from the CDK
// stack): the one-off backfill gives the records made before the keys their
// key, and the list pages then read one page of keys instead of every record.
//
// Records made before the deploy are written straight into the table. The
// backfill script (scripts/backfill-own-list-time-keys.mjs) only counts
// without --apply, adds the missing keys, removes the ones without their
// record, marks the lists ready and never prints an ID. The pages read the
// same works in the same order before and after.
//
// NIARIM_OWN_LIST_TIME_KEYS_REPORT=<file> writes the read units per page (60
// and 1,000 records, before and after the backfill) and the write units of a
// bookmark and a repost as JSON. Runs only with NIARIM_PLAZA_E2E_DYNAMODB set.
import { spawn, spawnSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { marshall } from "@aws-sdk/util-dynamodb";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { CapacityMeter, type CapacityTally } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, getItem, post, queryPartition, setAttributes, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const script = join(__dirname, "..", "scripts", "backfill-own-list-time-keys.mjs");
const TEST_TIMEOUT = 900_000;
const MARKER = { pk: "OWN_LIST_TIME_KEYS", sk: "META" };

it("nothing runs the backfill automatically", () => {
  const pkg = readFileSync(join(__dirname, "..", "package.json"), "utf8");
  expect(pkg).not.toContain("backfill-own-list-time-keys");
});

it("asks for the table and writes nothing without it", () => {
  const result = spawnSync(process.execPath, [script], { encoding: "utf8" });
  expect(result.status).toBe(2);
});

interface PageCost { rows: number; tally: CapacityTally }
const report: Record<string, unknown> = {};
const meter = new CapacityMeter();

describe.skipIf(!endpoint)("the time-ordered keys of the own lists (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  let forgetWorks: (ids: Iterable<string>) => void;
  let author: Actor;
  /** 60 and 1,000 records of each list, made before the keys. */
  let small: Actor;
  let large: Actor;
  const works: string[] = [];
  let clock = Date.parse("2027-01-10T00:00:00.000Z");
  const ids = () => [small.id, large.id, author.id, ...works];

  /** Puts [items] 25 at a time. */
  async function putAll(items: Record<string, unknown>[]) {
    for (let at = 0; at < items.length; at += 25) {
      let requests: unknown[] = items.slice(at, at + 25).map((item) => ({ PutRequest: { Item: marshall(item) } }));
      while (requests.length) {
        const reply = await plaza.dynamo("BatchWriteItem", { RequestItems: { [plaza.tableName]: requests } });
        requests = reply.UnprocessedItems?.[plaza.tableName] ?? [];
      }
    }
  }

  const minute = (n: number) => new Date(Date.parse("2026-11-01T00:00:00.000Z") + n * 60_000).toISOString();

  /** The records of [count] bookmarks and reposts made before the keys, newest
   * last; two share a time, and the small list has one bookmark without a time. */
  function records(owner: Actor, count: number) {
    const rows: Record<string, unknown>[] = [];
    for (let n = 0; n < count; n++) {
      const workId = works[n];
      const at = minute(n === 7 ? 6 : n);
      rows.push({ itemType: "BOOKMARK", pk: `USER#${owner.id}`, sk: `BOOKMARK#${workId}`,
        niarimUserId: owner.id, workId, ...(owner === small && n === 3 ? {} : { bookmarkedAt: at }) });
      rows.push({ itemType: "REPOST", pk: `USER#${owner.id}`, sk: `REPOST#${workId}`,
        niarimUserId: owner.id, workId, repostedAt: at });
    }
    return rows;
  }

  // Not spawnSync: the backfill can take minutes on DynamoDB Local, and while this process is blocked it
  // does not see DynamoDB Local close its idle connections, so the next request writes to a closed one (EPIPE).
  const run = async (...extra: string[]) => {
    const child = spawn(process.execPath,
      [script, "--table", plaza.tableName, "--rcu-per-second", "100000", "--wcu-per-second", "100000", ...extra], {
        env: {
          PATH: process.env.PATH ?? "",
          AWS_ENDPOINT_URL_DYNAMODB: endpoint!,
          AWS_ACCESS_KEY_ID: "local", AWS_SECRET_ACCESS_KEY: "local", AWS_REGION: "ap-northeast-1",
        },
      });
    let stdout = "";
    let stderr = "";
    child.stdout.setEncoding("utf8").on("data", (chunk: string) => { stdout += chunk; });
    child.stderr.setEncoding("utf8").on("data", (chunk: string) => { stderr += chunk; });
    const status = await new Promise<number | null>((resolve, reject) => {
      child.on("error", reject);
      child.on("close", resolve);
    });
    const output = `${stdout}${stderr}`;
    for (const id of ids()) expect(output).not.toContain(id);
    return { status, output };
  };

  const keysOf = async (owner: Actor, prefix: string) =>
    (await queryPartition(plaza, `USER#${owner.id}`)).map((row) => row.sk as string)
      .filter((sk) => sk.startsWith(prefix)).sort();

  /** The time-ordered keys the records of [owner] should have. */
  const wantedKeys = async (owner: Actor, record: string, at: string) =>
    (await queryPartition(plaza, `USER#${owner.id}`))
      .filter((row) => row.itemType === record)
      .map((row) => `${record}_TIME#${typeof row[at] === "string" ? row[at] : ""}#${row.workId}`).sort();

  /** Every page of a list, with the read units of each page (every work read from the table). */
  async function pages(owner: Actor, list: "bookmarks" | "reposts", label: string, maxPages = Infinity) {
    const seen: string[] = [];
    const costs: PageCost[] = [];
    let cursor: string | undefined;
    while (costs.length < maxPages) {
      forgetWorks(works);
      const path = `/users/${owner.id}/${list}?limit=25${cursor ? `&cursor=${encodeURIComponent(cursor)}` : ""}`;
      const tag = `${label}|${costs.length}`;
      const reply = await meter.measure(tag, () => owner.get(path));
      expect(reply.status, `${tag} ${reply.text}`).toBe(200);
      const rows: string[] = list === "bookmarks"
        ? reply.json.works.map((w: { workId: string }) => w.workId)
        : reply.json.reposts.map((r: { work: { workId: string } }) => r.work.workId);
      seen.push(...rows);
      costs.push({ rows: rows.length, tally: meter.byLabel.get(tag) ?? {} });
      cursor = reply.json.nextCursor ?? undefined;
      if (!cursor) break;
    }
    return { seen, costs };
  }

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    meter.attach((await import("../src/lib/dynamo")).ddb);
    forgetWorks = (await import("../src/lib/listWorkCache")).forgetListedWorks;
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(clock);
    author = await signIn(plaza, "tkau");
    small = await signIn(plaza, "tksm");
    large = await signIn(plaza, "tklg");
    const posted = await post(author, { title: "time keys", privacyStatus: "public" });
    expect(posted.register.status, posted.register.text).toBe(201);
    // 1,000 works like the posted one (a real work item's size).
    const base = await getItem(plaza, { pk: `WORK#${posted.workId}`, sk: "META" });
    works.push(posted.workId);
    const copies: Record<string, unknown>[] = [];
    for (let n = 1; n < 1000; n++) {
      const workId = `tk${String(n).padStart(9, "0")}`;
      works.push(workId);
      copies.push({ ...base, pk: `WORK#${workId}`, workId, youtubeVideoId: workId, title: `time keys ${n}` });
    }
    await putAll(copies);
    await putAll([...records(small, 60), ...records(large, 1000)]);
    // The counts of the work both lists hold (the records above did not add them).
    const { gsi2sk } = base;
    await setAttributes(plaza, { pk: `WORK#${posted.workId}`, sk: "META" }, {
      bookmarkCount: 2, repostCount: 2, ...(typeof gsi2sk === "number" ? { gsi2sk: 2 } : {}),
    });
    // Left over from a removed bookmark, and a key with another time than its record.
    await putAll([
      { itemType: "BOOKMARK_TIME", pk: `USER#${small.id}`, sk: `BOOKMARK_TIME#${minute(999)}#${works[900]}`, workId: works[900] },
      { itemType: "REPOST_TIME", pk: `USER#${small.id}`, sk: `REPOST_TIME#${minute(500)}#${works[10]}`, workId: works[10] },
    ]);
  }, TEST_TIMEOUT);

  afterAll(async () => {
    vi.useRealTimers();
    await plaza?.stop();
    const file = process.env.NIARIM_OWN_LIST_TIME_KEYS_REPORT;
    if (file) writeFileSync(file, JSON.stringify(report, null, 2));
  });

  let before: Record<string, string[]> = {};

  it("reads every record until the backfill, which counts first and writes nothing", async () => {
    for (const [owner, size] of [[small, 60], [large, 1000]] as const) {
      for (const list of ["bookmarks", "reposts"] as const) {
        const read = await pages(owner, list, `before|${list}|${size}`, size === 60 ? Infinity : 2);
        before[`${list}|${size}`] = read.seen;
        report[`before|${list}|${size}`] = read.costs;
      }
    }
    expect(before["bookmarks|60"]).toHaveLength(60);
    // Newest first, the same time by work ID, no time last.
    expect(before["bookmarks|60"].slice(0, 3)).toEqual([works[59], works[58], works[57]]);
    expect(before["bookmarks|60"].slice(-1)).toEqual([works[3]]);
    expect(before["reposts|60"]).toHaveLength(60);

    const counted = await run();
    expect(counted.status, counted.output).toBe(0);
    expect(counted.output).toContain("COUNT ONLY");
    expect(counted.output).toContain("bookmarks: records 1060, time keys 1, missing 1060, left over 1");
    expect(counted.output).toContain("reposts: records 1060, time keys 1, missing 1060, left over 1");
    expect(counted.output).toContain("Nothing was written.");
    expect(await keysOf(small, "BOOKMARK_TIME#")).toEqual([`BOOKMARK_TIME#${minute(999)}#${works[900]}`]);
    expect(await keysOf(large, "BOOKMARK_TIME#")).toEqual([]);
    expect(await getItem(plaza, MARKER)).toBeUndefined();
  }, TEST_TIMEOUT);

  it("adds the missing keys, removes the left over ones, marks the lists ready; pages stay the same", async () => {
    const applied = await run("--apply");
    expect(applied.status, applied.output).toBe(0);
    expect(applied.output).toContain("written: added 2120, removed 2, skipped 0");
    expect(applied.output).toContain("after: bookmarks: records 1060, time keys 1060, missing 0, left over 0");
    expect(applied.output).toContain("done:");
    for (const owner of [small, large]) {
      expect(await keysOf(owner, "BOOKMARK_TIME#")).toEqual(await wantedKeys(owner, "BOOKMARK", "bookmarkedAt"));
      expect(await keysOf(owner, "REPOST_TIME#")).toEqual(await wantedKeys(owner, "REPOST", "repostedAt"));
    }
    expect(await keysOf(small, `BOOKMARK_TIME##${works[3]}`)).toHaveLength(1);
    expect(await getItem(plaza, MARKER)).toMatchObject({ itemType: "OWN_LIST_TIME_KEYS_READY" });

    // The Lambda asks again a minute after it saw "not yet".
    vi.setSystemTime(clock += 120_000);
    for (const [owner, size] of [[small, 60], [large, 1000]] as const) {
      for (const list of ["bookmarks", "reposts"] as const) {
        const read = await pages(owner, list, `after|${list}|${size}`, size === 60 ? Infinity : 2);
        expect(read.seen, `${list} ${size}`).toEqual(before[`${list}|${size}`]);
        report[`after|${list}|${size}`] = read.costs;
      }
    }
    const tableRead = (costs: unknown) => (costs as PageCost[])[0].tally.table?.read ?? 0;
    // A page reads a page of keys, whatever the number of records.
    expect(tableRead(report["after|bookmarks|1000"]))
      .toBeLessThan(tableRead(report["before|bookmarks|1000"]) / 2);
    expect(tableRead(report["after|bookmarks|1000"]) - tableRead(report["after|bookmarks|60"])).toBeLessThan(1);

    const again = await run("--apply");
    expect(again.status, again.output).toBe(0);
    expect(again.output).toContain("to write: 0 transactions");
  }, TEST_TIMEOUT);

  it("writes and removes the key with the record", async () => {
    const work = works[0];
    const tally = async (label: string, request: () => Promise<{ status: number; text: string }>) => {
      vi.setSystemTime(clock += 5_000);
      const reply = await meter.measure(label, request);
      expect(reply.status, `${label} ${reply.text}`).toBe(200);
      return meter.byLabel.get(label) ?? {};
    };
    // The large list already holds works[0]: remove it, add it again, remove it.
    report["write|unbookmark"] = await tally("w1", () => large.post(`/works/${work}/bookmark`));
    expect(await keysOf(large, "BOOKMARK_TIME#")).toHaveLength(999);
    report["write|bookmark"] = await tally("w2", () => large.post(`/works/${work}/bookmark`));
    const at = new Date(clock).toISOString();
    expect(await keysOf(large, `BOOKMARK_TIME#${at}#${work}`)).toHaveLength(1);
    report["write|unrepost"] = await tally("w3", () => large.post(`/works/${work}/repost`));
    report["write|repost"] = await tally("w4", () => large.post(`/works/${work}/repost`));
    const reposted = new Date(clock).toISOString();
    expect(await keysOf(large, `REPOST_TIME#${reposted}#${work}`)).toHaveLength(1);
    for (const owner of [large]) {
      expect(await keysOf(owner, "BOOKMARK_TIME#")).toEqual(await wantedKeys(owner, "BOOKMARK", "bookmarkedAt"));
      expect(await keysOf(owner, "REPOST_TIME#")).toEqual(await wantedKeys(owner, "REPOST", "repostedAt"));
    }
    // The newest first in the list.
    const first = await pages(large, "bookmarks", "after-toggle", 1);
    expect(first.seen[0]).toBe(work);
  }, TEST_TIMEOUT);

  it("does not mark the lists ready while a record cannot be listed by its key", async () => {
    await plaza.dynamo("DeleteItem", { TableName: plaza.tableName, Key: marshall(MARKER) });
    await putAll([{ itemType: "BOOKMARK", pk: `USER#${small.id}`, sk: "BOOKMARK#a#b", niarimUserId: small.id,
      workId: "a#b", bookmarkedAt: minute(1) }]);
    const stopped = await run("--apply");
    expect(stopped.status).toBe(1);
    expect(stopped.output).toContain("records the lists cannot page past (fix by hand): 1");
    expect(await getItem(plaza, MARKER)).toBeUndefined();
    await plaza.dynamo("DeleteItem", { TableName: plaza.tableName,
      Key: marshall({ pk: `USER#${small.id}`, sk: "BOOKMARK#a#b" }) });
    const done = await run("--apply");
    expect(done.status, done.output).toBe(0);
    expect(await getItem(plaza, MARKER)).toMatchObject({ itemType: "OWN_LIST_TIME_KEYS_READY" });
  }, TEST_TIMEOUT);
});
