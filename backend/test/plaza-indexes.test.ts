// Guards the narrow projections of the Work Plaza listing indexes and the
// step-by-step move to them (lib/plazaIndexLayout.ts, src/lib/plazaIndexes.ts,
// backend/README.md「作品広場の索引の作り直し」).
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { App } from "aws-cdk-lib";
import { Template } from "aws-cdk-lib/assertions";
import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { BatchGetCommand, QueryCommand, ScanCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import cdkJson from "../cdk.json";
import { NiarimBackendStack } from "../lib/niarim-backend-stack";
import {
  FINAL_PLAZA_INDEX_STAGE, FREE_TIER_CAPACITY, plazaIndexLayout, plazaIndexStageFrom,
  totalCapacity, type IndexDefinition, type TableLayout,
} from "../lib/plazaIndexLayout";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()), ddb: { send },
}));
import { PLAZA_INDEXES, queryAuthorWorks, queryPlazaIndex, readWorksById } from "../src/lib/plazaIndexes";
import { inspectWorkIndexKeys, repairWorkIndexKeys } from "../scripts/repair-work-index-keys";

const stages = Array.from({ length: FINAL_PLAZA_INDEX_STAGE + 1 }, (_, stage) => stage);
const legacyNames = Object.values(PLAZA_INDEXES).map((spec) => spec.legacy);
const leanNames = Object.values(PLAZA_INDEXES).map((spec) => spec.lean);
const byName = (layout: TableLayout) => new Map(layout.indexes.map((index) => [index.name, index]));
const sameIndex = (a: IndexDefinition, b: IndexDefinition) => JSON.stringify(a) === JSON.stringify(b);

describe("index layout, step by step", () => {
  it("starts from the indexes production has", () => {
    const layout = plazaIndexLayout(0);
    expect(layout.table).toEqual({ read: 15, write: 15 });
    expect(layout.indexes.map((index) => [index.name, index.projection, index.capacity])).toEqual([
      ["GSI2", "ALL", { read: 2, write: 2 }],
      ["GSI3", "ALL", { read: 1, write: 1 }],
      ["GSI3AllStates", "ALL", { read: 1, write: 1 }],
      ["GSI4", "ALL", { read: 2, write: 2 }],
      ["GSI6Scheduled", "ALL", { read: 1, write: 1 }],
      ["GSI7", "ALL", { read: 1, write: 1 }],
    ]);
  });

  it("stays within the free tier at every stage, with at least one unit everywhere", () => {
    for (const stage of stages) {
      const layout = plazaIndexLayout(stage);
      const { read, write } = totalCapacity(layout);
      expect(read, `stage ${stage}`).toBeLessThanOrEqual(FREE_TIER_CAPACITY);
      expect(write, `stage ${stage}`).toBeLessThanOrEqual(FREE_TIER_CAPACITY);
      for (const capacity of [layout.table, ...layout.indexes.map((index) => index.capacity)]) {
        expect(capacity.read, `stage ${stage}`).toBeGreaterThanOrEqual(1);
        expect(capacity.write, `stage ${stage}`).toBeGreaterThanOrEqual(1);
      }
    }
  });

  it("ends with a 10x-model write reserve without changing indexes", () => {
    // Changing these numbers means measuring again (backend/README.md
    // 「作品広場の索引の作り直し」) and updating the runbook there.
    const final = plazaIndexLayout(FINAL_PLAZA_INDEX_STAGE);
    expect(final.table).toEqual({ read: 19, write: 9 });
    expect(Object.fromEntries(final.indexes.map((index) => [index.name, index.capacity]))).toEqual({
      GSI2Lean: { read: 1, write: 5 },
      GSI3Lean: { read: 1, write: 1 },
      GSI3AllStatesLean: { read: 1, write: 1 },
      GSI4Lean: { read: 1, write: 1 },
      GSI6Scheduled: { read: 1, write: 1 },
      GSI7: { read: 1, write: 1 },
    });
    expect(totalCapacity(final)).toEqual({ read: FREE_TIER_CAPACITY, write: 19 });
  });

  it("changes one index per migration stage and only trims table writes at the final stage", () => {
    for (const stage of stages.slice(1)) {
      const before = plazaIndexLayout(stage - 1);
      const after = plazaIndexLayout(stage);
      const was = byName(before);
      const now = byName(after);
      const added = [...now.keys()].filter((name) => !was.has(name));
      const removed = [...was.keys()].filter((name) => !now.has(name));
      const kept = [...now.keys()].filter((name) => was.has(name));
      const changed = kept.filter((name) => !sameIndex(was.get(name)!, now.get(name)!));
      const tableChanged = JSON.stringify(before.table) !== JSON.stringify(after.table);
      const label = `stage ${stage}`;
      if (added.length || removed.length) {
        // CloudFormation adds or removes one index per table update.
        expect(added.length + removed.length, label).toBe(1);
        expect(changed, label).toEqual([]);
        expect(tableChanged, label).toBe(false);
        // A legacy index goes only after its lean index is there.
        for (const name of removed) {
          const spec = Object.values(PLAZA_INDEXES).find((s) => s.legacy === name);
          expect(spec, label).toBeDefined();
          expect(now.has(spec!.lean), label).toBe(true);
        }
      } else if (stage === FINAL_PLAZA_INDEX_STAGE) {
        // The final capacity-only step lowers only table writes. No index,
        // projection, key or read capacity changes.
        expect(changed, label).toEqual([]);
        expect(tableChanged, label).toBe(true);
        expect(before.table, label).toEqual({ read: 19, write: 15 });
        expect(after.table, label).toEqual({ read: 19, write: 9 });
      } else {
        // Earlier capacity changes only raise; no projection or key changes.
        expect(changed.length + (tableChanged ? 1 : 0), label).toBeGreaterThan(0);
        for (const name of changed) {
          const a = was.get(name)!;
          const b = now.get(name)!;
          expect({ ...b, capacity: a.capacity }, label).toEqual(a);
          expect(b.capacity.read, label).toBeGreaterThanOrEqual(a.capacity.read);
          expect(b.capacity.write, label).toBeGreaterThanOrEqual(a.capacity.write);
        }
        expect(after.table.read, label).toBeGreaterThanOrEqual(before.table.read);
        expect(after.table.write, label).toBeGreaterThanOrEqual(before.table.write);
      }
    }
  });

  it("ends with only the lean listing indexes, projecting exactly what the code reads", () => {
    const final = plazaIndexLayout(FINAL_PLAZA_INDEX_STAGE);
    const names = final.indexes.map((index) => index.name);
    for (const legacy of legacyNames) expect(names).not.toContain(legacy);
    for (const spec of Object.values(PLAZA_INDEXES)) {
      const index = final.indexes.find((i) => i.name === spec.lean);
      expect(index, spec.lean).toBeDefined();
      expect(index).toMatchObject({
        partitionKey: spec.partitionKey, sortKey: spec.sortKey, sortKeyType: spec.sortKeyType,
        projection: { include: spec.attributes },
      });
    }
    // The two sparse, rarely written indexes keep ALL.
    expect(names).toEqual(expect.arrayContaining(["GSI6Scheduled", "GSI7"]));
    expect(names).toHaveLength(6);
  });

  it("never projects the counts that change on every bookmark, repost, report or open", () => {
    const counters = [
      "bookmarkCount", "repostCount", "reportCount", "openReportCount", "updatedAt",
      // Stored YouTube counts: written when the app asks for the playback status.
      "viewCount", "likeCount", "commentCount", "lastFetchedAt",
    ];
    for (const spec of Object.values(PLAZA_INDEXES)) {
      for (const counter of counters) expect(spec.attributes, spec.lean).not.toContain(counter);
    }
  });

  it("hands out layouts that share nothing with the steps or with each other", () => {
    const expected = stages.map((stage) => JSON.stringify(plazaIndexLayout(stage)));
    for (const stage of stages) {
      const layout = plazaIndexLayout(stage);
      layout.table.read = 99;
      for (const index of layout.indexes) index.capacity = Object.assign(index.capacity, { read: 99, write: 99 });
    }
    expect(stages.map((stage) => JSON.stringify(plazaIndexLayout(stage)))).toEqual(expected);
  });

  it("reads the stage from cdk.json and refuses a stage that does not exist", () => {
    expect(plazaIndexStageFrom(undefined)).toBe(0);
    expect(plazaIndexStageFrom("")).toBe(0);
    expect(plazaIndexStageFrom("3")).toBe(3);
    expect(plazaIndexStageFrom(FINAL_PLAZA_INDEX_STAGE)).toBe(FINAL_PLAZA_INDEX_STAGE);
    for (const bad of [-1, FINAL_PLAZA_INDEX_STAGE + 1, 1.5, "two", Number.NaN]) {
      expect(() => plazaIndexStageFrom(bad), String(bad)).toThrow(/plazaIndexStage/);
    }
    const deployed = (cdkJson.context as Record<string, unknown>).plazaIndexStage;
    expect(() => plazaIndexStageFrom(deployed)).not.toThrow();
  });

  it("synthesises each stage's table exactly as the layout says", () => {
    for (const stage of stages) {
      const app = new App({ context: { "aws:cdk:bundling-stacks": [], plazaIndexStage: stage } });
      const template = Template.fromStack(new NiarimBackendStack(app, `IndexStage${stage}`, {
        env: { account: "123456789012", region: "ap-northeast-1" },
      }));
      const [table] = Object.values(template.findResources("AWS::DynamoDB::Table")) as {
        Properties: {
          ProvisionedThroughput: { ReadCapacityUnits: number; WriteCapacityUnits: number };
          GlobalSecondaryIndexes: {
            IndexName: string;
            KeySchema: { AttributeName: string; KeyType: string }[];
            Projection: { ProjectionType: string; NonKeyAttributes?: string[] };
            ProvisionedThroughput: { ReadCapacityUnits: number; WriteCapacityUnits: number };
          }[];
          AttributeDefinitions: { AttributeName: string; AttributeType: string }[];
        };
      }[];
      const layout = plazaIndexLayout(stage);
      const p = table.Properties;
      expect(p.ProvisionedThroughput, `stage ${stage}`).toEqual({
        ReadCapacityUnits: layout.table.read, WriteCapacityUnits: layout.table.write,
      });
      expect(p.GlobalSecondaryIndexes.map((g) => ({
        name: g.IndexName,
        keys: g.KeySchema.map((k) => `${k.AttributeName}:${k.KeyType}`),
        projection: g.Projection.ProjectionType === "ALL"
          ? "ALL" : { include: g.Projection.NonKeyAttributes },
        capacity: { read: g.ProvisionedThroughput.ReadCapacityUnits, write: g.ProvisionedThroughput.WriteCapacityUnits },
      })), `stage ${stage}`).toEqual(layout.indexes.map((index) => ({
        name: index.name,
        keys: [`${index.partitionKey}:HASH`, `${index.sortKey}:RANGE`],
        projection: index.projection,
        capacity: index.capacity,
      })));
      for (const index of layout.indexes) {
        expect(p.AttributeDefinitions, `stage ${stage}`).toContainEqual(
          { AttributeName: index.sortKey, AttributeType: index.sortKeyType });
      }
    }
  }, 180_000);
});

function sources(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? sources(path) : path.endsWith(".ts") ? [path] : [];
  });
}

it("queries the listing indexes only through src/lib/plazaIndexes.ts", () => {
  const root = join(__dirname, "..");
  const names = [...legacyNames, ...leanNames].join("|");
  const literal = new RegExp(`["'\`](${names})["'\`]`);
  for (const file of [...sources(join(root, "src")), ...sources(join(root, "scripts"))]) {
    if (file.endsWith(join("src", "lib", "plazaIndexes.ts"))) continue;
    const code = readFileSync(file, "utf8").replace(/\/\/.*$|\/\*[\s\S]*?\*\//gm, "");
    expect(code, file).not.toMatch(literal);
  }
});

describe("queryPlazaIndex", () => {
  let clock = Date.parse("2027-01-01T00:00:00Z");
  beforeEach(() => {
    process.env.TABLE_NAME = "plaza-test";
    send.mockReset();
    // Each test starts long after the previous one's "lean index missing"
    // memory (one minute) has run out.
    clock += 3_600_000;
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(clock);
  });
  afterEach(() => vi.useRealTimers());

  const missing = (name: string) => Object.assign(
    new Error(`The table does not have the specified index: ${name}`), { name: "ValidationException" });
  const work = {
    pk: "WORK#abcdefghijk", sk: "META", itemType: "WORK", workId: "abcdefghijk",
    gsi4pk: "LATEST", gsi4sk: "2026-12-01T00:00:00Z", title: "Title", tags: ["a"],
    bookmarkCount: 7, authorId: "Nauthor", isShort: true, description: "long text",
    channelName: "old copy",
  };
  const latest = { KeyConditionExpression: "gsi4pk = :p", ExpressionAttributeValues: { ":p": "LATEST" } };

  it("asks the lean index and hands back only its keys and declared attributes", async () => {
    send.mockResolvedValue({ Items: [work], LastEvaluatedKey: { pk: "WORK#abcdefghijk" } });
    const page = await queryPlazaIndex("latest", latest);
    expect((send.mock.calls[0][0] as QueryCommand).input).toMatchObject({
      TableName: "plaza-test", IndexName: "GSI4Lean",
    });
    expect(page.items).toEqual([{
      pk: work.pk, sk: work.sk, itemType: "WORK", workId: work.workId, authorId: "Nauthor",
      isShort: true, gsi4pk: work.gsi4pk, gsi4sk: work.gsi4sk, title: "Title", tags: ["a"],
    }]);
    expect(page.lastEvaluatedKey).toEqual({ pk: "WORK#abcdefghijk" });
  });

  it("falls back to the legacy index while the lean one is missing, and tries it again later", async () => {
    send.mockImplementation(async (command: QueryCommand) => {
      if (command.input.IndexName === "GSI4Lean") throw missing("GSI4Lean");
      return { Items: [work] };
    });
    const page = await queryPlazaIndex("latest", latest);
    // The whole item came back from the legacy index; the caller still sees
    // only what the lean index will have.
    expect(page.items[0]).not.toHaveProperty("bookmarkCount");
    expect(page.items[0]).not.toHaveProperty("description");
    expect(send.mock.calls.map(([c]) => (c as QueryCommand).input.IndexName)).toEqual(["GSI4Lean", "GSI4"]);

    send.mockClear();
    await queryPlazaIndex("latest", latest);
    expect(send.mock.calls.map(([c]) => (c as QueryCommand).input.IndexName)).toEqual(["GSI4"]);

    send.mockClear();
    vi.setSystemTime(clock + 61_000);
    send.mockResolvedValue({ Items: [] });
    await queryPlazaIndex("latest", latest);
    expect(send.mock.calls.map(([c]) => (c as QueryCommand).input.IndexName)).toEqual(["GSI4Lean"]);
  });

  it("falls back while the lean index is still backfilling", async () => {
    send.mockImplementation(async (command: QueryCommand) => {
      if (command.input.IndexName === "GSI3Lean") {
        throw Object.assign(new Error("Cannot read from backfilling global secondary index"), {
          name: "ValidationException",
        });
      }
      return { Items: [{ workId: "abcdefghijk", title: "not projected" }] };
    });
    const page = await queryPlazaIndex("author", {
      KeyConditionExpression: "gsi3pk = :p", ExpressionAttributeValues: { ":p": "AUTHOR#Na" },
    });
    expect(page.items).toEqual([{ workId: "abcdefghijk" }]);
    expect(send.mock.calls.map(([c]) => (c as QueryCommand).input.IndexName)).toEqual(["GSI3Lean", "GSI3"]);
  });

  it("uses the lean index once the legacy one is gone", async () => {
    send.mockImplementation(async (command: QueryCommand) => {
      if (command.input.IndexName === "GSI2Lean") throw missing("GSI2Lean");
      throw missing("GSI2");
    });
    await expect(queryPlazaIndex("ranking", {
      KeyConditionExpression: "gsi2pk = :p", ExpressionAttributeValues: { ":p": "BOOKMARK_RANKING" },
    })).rejects.toThrow(/GSI2/);
    send.mockReset();
    send.mockImplementation(async (command: QueryCommand) => {
      if (command.input.IndexName === "GSI2") throw missing("GSI2");
      return { Items: [{ pk: "WORK#abcdefghijk", sk: "META", itemType: "WORK", workId: "abcdefghijk", gsi2pk: "BOOKMARK_RANKING", gsi2sk: 3 }] };
    });
    const page = await queryPlazaIndex("ranking", {
      KeyConditionExpression: "gsi2pk = :p", ExpressionAttributeValues: { ":p": "BOOKMARK_RANKING" },
    });
    expect(page.items[0]).toMatchObject({ workId: "abcdefghijk", gsi2sk: 3 });
    expect(send.mock.calls.map(([c]) => (c as QueryCommand).input.IndexName)).toEqual(["GSI2", "GSI2Lean"]);
  });

  it("does not hide other errors behind the fallback", async () => {
    send.mockRejectedValueOnce(Object.assign(new Error("Throughput exceeded"), {
      name: "ProvisionedThroughputExceededException",
    }));
    await expect(queryPlazaIndex("latest", latest)).rejects.toThrow(/Throughput/);
    expect(send).toHaveBeenCalledTimes(1);
    send.mockRejectedValueOnce(Object.assign(new Error("Invalid KeyConditionExpression"), {
      name: "ValidationException",
    }));
    await expect(queryPlazaIndex("latest", latest)).rejects.toThrow(/KeyCondition/);
    expect(send).toHaveBeenCalledTimes(2);
  });
});

describe("reading works again from the table", () => {
  beforeEach(() => {
    process.env.TABLE_NAME = "plaza-test";
    send.mockReset();
  });
  const id = (n: number) => `w${String(n).padStart(10, "0")}`;
  const item = (workId: string) => ({ pk: `WORK#${workId}`, sk: "META", itemType: "WORK", workId });

  it("reads 100 works per request, retries unprocessed keys and skips ids that are not work ids", async () => {
    let first = true;
    send.mockImplementation(async (command: BatchGetCommand) => {
      const request = command.input.RequestItems!["plaza-test"];
      expect(request.ConsistentRead).toBe(true);
      const keys = request.Keys as { pk: string }[];
      if (first) {
        first = false;
        return {
          Responses: { "plaza-test": keys.slice(1).map((k) => item(k.pk.slice(5))) },
          UnprocessedKeys: { "plaza-test": { Keys: [keys[0]] } },
        };
      }
      return { Responses: { "plaza-test": keys.map((k) => item(k.pk.slice(5))) } };
    });
    const ids = [...Array.from({ length: 150 }, (_, n) => id(n)), id(3), "not a work id", ""];
    const works = await readWorksById(ids, { consistent: true });
    expect(works.size).toBe(150);
    expect(send.mock.calls.map(([c]) =>
      ((c as BatchGetCommand).input.RequestItems!["plaza-test"].Keys ?? []).length)).toEqual([100, 1, 50]);
  });

  it("fails instead of reporting a throttled work as missing", async () => {
    send.mockImplementation(async (command: BatchGetCommand) => ({
      Responses: { "plaza-test": [] },
      UnprocessedKeys: { "plaza-test": { Keys: command.input.RequestItems!["plaza-test"].Keys } },
    }));
    await expect(readWorksById([id(1)], { consistent: false })).rejects.toThrow(/did not complete/);
    expect(send).toHaveBeenCalledTimes(4);
  });

  it("keeps the index order of an author's works and drops works that left the table", async () => {
    const ids = [id(3), id(1), id(2)];
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof QueryCommand) {
        expect(command.input).toMatchObject({
          IndexName: "GSI3AllStatesLean", ScanIndexForward: false, Limit: 25,
          ExclusiveStartKey: { pk: "WORK#x" },
          ExpressionAttributeValues: { ":author": "AUTHOR#Nme" },
        });
        return { Items: ids.map((workId) => ({ workId })), LastEvaluatedKey: { pk: "next" } };
      }
      const request = (command as BatchGetCommand).input.RequestItems!["plaza-test"];
      expect(request.ConsistentRead).toBe(false);
      return { Responses: { "plaza-test": [item(id(2)), item(id(3))] } };
    });
    const page = await queryAuthorWorks("authorAll", "Nme", {
      limit: 25, exclusiveStartKey: { pk: "WORK#x" }, newestFirst: true,
    });
    expect(page.Items.map((w) => w.workId)).toEqual([id(3), id(2)]);
    expect(page.LastEvaluatedKey).toEqual({ pk: "next" });
  });
});

describe("repairing work index keys", () => {
  beforeEach(() => {
    process.env.TABLE_NAME = "plaza-test";
    send.mockReset();
  });
  const visible = {
    pk: "WORK#abcdefghijk", sk: "META", itemType: "WORK", bookmarkCount: 3,
    gsi2pk: "BOOKMARK_RANKING", gsi2sk: 3, gsi3pk: "AUTHOR#Na", gsi3sk: "t",
    gsi3AllPk: "AUTHOR#Na", gsi3AllSk: "t", gsi4pk: "LATEST", gsi4sk: "t",
  };
  const hidden = {
    pk: "WORK#bcdefghijkl", sk: "META", itemType: "WORK", bookmarkCount: 2,
    gsi3AllPk: "AUTHOR#Na", gsi3AllSk: "t", gsi6pk: "SCHEDULED", gsi6sk: "t",
  };
  const without = (item: Record<string, unknown>, ...names: string[]) =>
    Object.fromEntries(Object.entries(item).filter(([name]) => !names.includes(name)));
  const kinds = (item: Record<string, unknown>) =>
    inspectWorkIndexKeys(item).map((finding) => [finding.kind, finding.detail]);

  it("finds nothing on visible, hidden and non-work items", () => {
    expect(kinds(visible)).toEqual([]);
    expect(kinds(hidden)).toEqual([]);
    expect(kinds({ pk: "USER#Na", sk: "META", itemType: "USER", gsi2sk: 1 })).toEqual([]);
    expect(kinds({ pk: "PERIOD", sk: "x", itemType: "BOOKMARK_PERIOD_SCORE", gsi2pk: "BOOKMARK_PERIOD#DAILY#20270101" }))
      .toEqual([]);
  });

  it("names each ranking key problem once, with a repair conditioned on what was read", () => {
    const stray = inspectWorkIndexKeys({ ...hidden, gsi2sk: 5 });
    expect(stray).toEqual([{
      pk: hidden.pk, kind: "strayRankingSort", detail: "gsi2sk 5 without gsi2pk",
      repair: {
        UpdateExpression: "REMOVE gsi2sk",
        ConditionExpression: "itemType = :work AND attribute_not_exists(gsi2pk) AND gsi2sk = :seen",
        ExpressionAttributeValues: { ":work": "WORK", ":seen": 5 },
      },
    }]);
    expect(kinds({ ...visible, gsi2sk: 9 })).toEqual([["staleRankingSort", "gsi2sk 9, bookmarkCount 3"]]);
    expect(inspectWorkIndexKeys({ ...visible, gsi2sk: 9 })[0].repair).toMatchObject({
      UpdateExpression: "SET gsi2sk = :count",
      ExpressionAttributeValues: { ":count": 3, ":seen": 9 },
    });
    expect(kinds(without(visible, "gsi2sk")))
      .toEqual([["missingRankingSort", "gsi2pk without gsi2sk, bookmarkCount 3"]]);
  });

  it("reports, without repairing, keys that need a look at the work", () => {
    expect(inspectWorkIndexKeys(without(visible, "gsi4sk"))).toEqual([{
      pk: visible.pk, kind: "partialIndexKeys", detail: "gsi4pk alone",
    }]);
    expect(kinds(without(visible, "gsi4pk", "gsi4sk")))
      .toEqual([["partialIndexKeys", "only gsi2pk, gsi3pk"]]);
    expect(kinds(without(visible, "gsi3AllPk", "gsi3AllSk")))
      .toEqual([["partialIndexKeys", "not on the author's own list"]]);
    // A ranking repair plus an unrelated problem: both are named.
    expect(kinds({ ...without(visible, "gsi2sk", "gsi6sk"), gsi6pk: "SCHEDULED" })).toEqual([
      ["missingRankingSort", "gsi2pk without gsi2sk, bookmarkCount 3"],
      ["partialIndexKeys", "gsi6pk alone"],
    ]);
  });

  const scanReplying = (pages: Record<string, unknown>[][]) => {
    let page = 0;
    return (command: ScanCommand) => {
      expect(command.input).toMatchObject({ TableName: "plaza-test", ReturnConsumedCapacity: "TOTAL" });
      expect(command.input.ExclusiveStartKey).toEqual(page ? { pk: `page${page}` } : undefined);
      const items = pages[page++];
      return {
        Items: items, ConsumedCapacity: { CapacityUnits: 0.5 },
        ...(page < pages.length ? { LastEvaluatedKey: { pk: `page${page}` } } : {}),
      };
    };
  };
  const broken = [
    { ...hidden, gsi2sk: 5 },
    { ...visible, pk: "WORK#cdefghijklm", gsi2sk: 9 },
    without({ ...visible, pk: "WORK#defghijklmn" }, "gsi2sk"),
    without({ ...visible, pk: "WORK#efghijklmno" }, "gsi4sk"),
  ];

  it("writes nothing on a dry run and logs every finding", async () => {
    const replies = scanReplying([[visible, broken[0], broken[1]], [broken[2], broken[3], hidden]]);
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof ScanCommand) return replies(command);
      throw new Error("a dry run must not write");
    });
    const lines: string[] = [];
    const summary = await repairWorkIndexKeys({ apply: false, readUnitsPerSecond: 1000, log: (l) => lines.push(l) });
    expect(summary).toEqual({
      scannedItems: 6, works: 6, repaired: 0, changedMeanwhile: 0, readUnits: 1,
      findings: { strayRankingSort: 1, staleRankingSort: 1, missingRankingSort: 1, partialIndexKeys: 1 },
    });
    expect(lines.map((line) => JSON.parse(line).outcome))
      .toEqual(["would repair", "would repair", "would repair", "report only"]);
    expect(send.mock.calls.every(([c]) => c instanceof ScanCommand)).toBe(true);
  });

  it("repairs with --apply, skips works that changed meanwhile and stops on other errors", async () => {
    const replies = scanReplying([broken]);
    const updates: UpdateCommand[] = [];
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof ScanCommand) return replies(command);
      const update = command as UpdateCommand;
      updates.push(update);
      if (update.input.Key!.pk === "WORK#cdefghijklm") {
        throw new ConditionalCheckFailedException({ message: "changed", $metadata: {} });
      }
      return {};
    });
    const lines: string[] = [];
    const summary = await repairWorkIndexKeys({ apply: true, readUnitsPerSecond: 1000, log: (l) => lines.push(l) });
    expect(summary).toMatchObject({ repaired: 2, changedMeanwhile: 1 });
    expect(updates.map((u) => [u.input.Key, u.input.UpdateExpression])).toEqual([
      [{ pk: hidden.pk, sk: "META" }, "REMOVE gsi2sk"],
      [{ pk: "WORK#cdefghijklm", sk: "META" }, "SET gsi2sk = :count"],
      [{ pk: "WORK#defghijklmn", sk: "META" }, "SET gsi2sk = :count"],
    ]);
    expect(updates.every((u) => u.input.TableName === "plaza-test" && u.input.ConditionExpression)).toBe(true);
    expect(lines.map((line) => JSON.parse(line).outcome))
      .toEqual(["repaired", "changed meanwhile, skipped", "repaired", "report only"]);

    const again = scanReplying([broken]);
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof ScanCommand) return again(command);
      throw Object.assign(new Error("Throughput exceeded"), { name: "ProvisionedThroughputExceededException" });
    });
    await expect(repairWorkIndexKeys({ apply: true, log: () => {} })).rejects.toThrow(/Throughput/);
  });
});
