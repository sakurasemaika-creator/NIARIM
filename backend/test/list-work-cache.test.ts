// The plaza lists take the works a Lambda read for a list in the last
// 30 seconds from memory (src/lib/listWorkCache.ts), and still read every
// work marked as just hidden again strongly (src/lib/recentHides.ts).
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import {
  BatchGetCommand, BatchWriteCommand, DeleteCommand, DynamoDBDocumentClient, PutCommand, QueryCommand,
  TransactWriteCommand, UpdateCommand,
} from "@aws-sdk/lib-dynamodb";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
import {
  LIST_WORK_MAX_ENTRIES, LIST_WORK_TTL_MS, forgetListedWorks, forgetWorksWrittenBy, rememberListWorks,
  rememberedListWorks,
} from "../src/lib/listWorkCache";
import { readWorksById } from "../src/lib/plazaIndexes";
import { recentHideBuckets } from "../src/lib/recentHides";

const id = (n: number) => `w${String(n).padStart(10, "0")}`;
const workItem = (workId: string, extra: Record<string, unknown> = {}) => ({
  pk: `WORK#${workId}`, sk: "META", itemType: "WORK", workId, title: `title ${workId}`, ...extra,
});
const ids = (count: number) => Array.from({ length: count }, (_, n) => id(n));
const at = (iso: string) => Date.parse(iso);

/** Every id the tests use, so each test starts with nothing remembered. */
beforeEach(() => forgetListedWorks([...ids(LIST_WORK_MAX_ENTRIES + 10)]));

describe("readWorksById as a list, with the works this Lambda read lately", () => {
  /** The table as a strong read sees it, and what an eventual read still sees. */
  const table = new Map<string, Record<string, unknown>>();
  const stale = new Map<string, Record<string, unknown>>();
  /** Marks by hour (`RECENT_HIDES#{hour}`). */
  const marks = new Map<string, string[]>();
  const kinds = () => send.mock.calls.map(([c]) => c instanceof QueryCommand ? "marks"
    : (c as BatchGetCommand).input.RequestItems!.test.ConsistentRead ? "strong" : "eventual");
  const keysOf = (n: number) =>
    (send.mock.calls[n][0] as BatchGetCommand).input.RequestItems!.test.Keys!.map((k) => k.pk);

  afterEach(() => vi.useRealTimers());
  beforeEach(() => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(at("2027-01-01T10:30:00Z"));
    process.env.TABLE_NAME = "test";
    table.clear();
    stale.clear();
    marks.clear();
    for (const workId of ids(6)) table.set(workId, workItem(workId));
    send.mockReset();
    send.mockImplementation(async (c: unknown) => {
      if (c instanceof QueryCommand) {
        const hour = String(c.input.ExpressionAttributeValues![":pk"]).slice("RECENT_HIDES#".length);
        return { Items: (marks.get(hour) ?? []).map((w) => ({ sk: `WORK#${w}` })) };
      }
      if (c instanceof BatchGetCommand) {
        const request = c.input.RequestItems!.test;
        return { Responses: { test: (request.Keys ?? []).flatMap((key) => {
          const workId = String(key.pk).slice("WORK#".length);
          const item = (!request.ConsistentRead && stale.get(workId)) || table.get(workId);
          return item ? [item] : [];
        }) } };
      }
      throw new Error("unexpected command");
    });
  });

  it("reads the works once and then only the marks for 30 seconds", async () => {
    await readWorksById(ids(5), { consistent: "list" });
    expect(kinds()).toEqual(["eventual", "marks"]);

    send.mockClear();
    vi.setSystemTime(at("2027-01-01T10:30:00Z") + LIST_WORK_TTL_MS - 1);
    const again = await readWorksById(ids(6), { consistent: "list" });
    expect([...again.keys()].sort()).toEqual(ids(6));
    // Only the work not read before is read; the others come from memory.
    expect(kinds()).toEqual(["eventual", "marks"]);
    expect(keysOf(0)).toEqual([`WORK#${id(5)}`]);

    send.mockClear();
    vi.setSystemTime(at("2027-01-01T10:30:00Z") + LIST_WORK_TTL_MS);
    await readWorksById(ids(5), { consistent: "list" });
    expect(kinds()).toEqual(["eventual", "marks"]);
    expect(keysOf(0)).toHaveLength(5);
  });

  it("shows counts and titles up to 30 seconds old, then the table's", async () => {
    await readWorksById(ids(3), { consistent: "list" });
    table.set(id(1), workItem(id(1), { title: "renamed", bookmarkCount: 9 }));
    vi.setSystemTime(at("2027-01-01T10:30:20Z"));
    expect((await readWorksById(ids(3), { consistent: "list" })).get(id(1))?.title).toBe(`title ${id(1)}`);
    vi.setSystemTime(at("2027-01-01T10:30:31Z"));
    const fresh = (await readWorksById(ids(3), { consistent: "list" })).get(id(1));
    expect([fresh?.title, fresh?.bookmarkCount]).toEqual(["renamed", 9]);
  });

  it("never serves a remembered work that was hidden since: the mark wins", async () => {
    await readWorksById(ids(4), { consistent: "list" });
    // Another Lambda hides id(2): it marks the work, then writes the hide.
    marks.set("2027-01-01T10:00:00.000Z", [id(2)]);
    table.set(id(2), workItem(id(2), { moderationHidden: true }));
    stale.set(id(2), workItem(id(2)));
    vi.setSystemTime(at("2027-01-01T10:30:05Z"));
    send.mockClear();
    const found = await readWorksById(ids(4), { consistent: "list" });
    expect(found.get(id(2))?.moderationHidden).toBe(true);
    expect(kinds()).toEqual(["marks", "strong"]);
    expect(keysOf(1)).toEqual([`WORK#${id(2)}`]);
    // While marked, the work is read again strongly every time, and only that.
    send.mockClear();
    expect((await readWorksById(ids(4), { consistent: "list" })).get(id(2))?.moderationHidden).toBe(true);
    expect(kinds()).toEqual(["marks", "strong"]);
  });

  it("drops a remembered work that a marked hide erased", async () => {
    await readWorksById(ids(3), { consistent: "list" });
    marks.set("2027-01-01T10:00:00.000Z", [id(1)]);
    table.delete(id(1));
    const found = await readWorksById(ids(3), { consistent: "list" });
    expect([...found.keys()].sort()).toEqual([id(0), id(2)]);
  });

  it("still sees a mark made a whole Lambda run before the hide of a work read just before it", async () => {
    // A Lambda marks id(1) at 09:59:59 and hides it 15 minutes later, the
    // longest a Lambda runs. This Lambda read id(1) just before the hide
    // and uses it until 30 seconds later, in the next hour's first minutes.
    const marked = at("2027-01-01T09:59:59Z");
    const hiddenAt = marked + 15 * 60_000;
    vi.setSystemTime(hiddenAt - 1);
    await readWorksById(ids(3), { consistent: "list" });
    marks.set("2027-01-01T09:00:00.000Z", [id(1)]);
    table.set(id(1), workItem(id(1), { moderationHidden: true }));
    stale.set(id(1), workItem(id(1)));
    const listedAt = hiddenAt + LIST_WORK_TTL_MS - 2;
    expect(recentHideBuckets(listedAt)).toContain("2027-01-01T09:00:00.000Z");
    vi.setSystemTime(listedAt);
    expect((await readWorksById(ids(3), { consistent: "list" })).get(id(1))?.moderationHidden).toBe(true);
  });

  it("remembers what a strong read of two works found", async () => {
    await readWorksById(ids(2), { consistent: "list" });
    expect(kinds()).toEqual(["strong"]);
    send.mockClear();
    await readWorksById(ids(3), { consistent: "list" });
    expect(kinds()).toEqual(["eventual", "marks"]);
    expect(keysOf(0)).toEqual([`WORK#${id(2)}`]);
  });

  it("does not remember a work it did not find", async () => {
    table.delete(id(1));
    await readWorksById(ids(3), { consistent: "list" });
    table.set(id(1), workItem(id(1)));
    send.mockClear();
    expect((await readWorksById(ids(3), { consistent: "list" })).has(id(1))).toBe(true);
    expect(keysOf(0)).toEqual([`WORK#${id(1)}`]);
  });

  it("reads other modes from the table every time", async () => {
    await readWorksById(ids(3), { consistent: "list" });
    send.mockClear();
    await readWorksById(ids(3), { consistent: true });
    await readWorksById(ids(3), { consistent: false });
    expect(kinds()).toEqual(["strong", "eventual"]);
  });
});

describe("what is remembered", () => {
  const now = at("2027-01-01T10:30:00Z");

  it("gives copies, so a caller cannot change what the next request sees", () => {
    const read = new Map<string, Record<string, any>>([[id(1), workItem(id(1), { tags: ["a"] })]]);
    rememberListWorks([id(1)], read, now);
    read.get(id(1))!.tags.push("changed in the read");
    const first = rememberedListWorks([id(1)], now).found.get(id(1))!;
    first.tags.push("changed by a caller");
    expect(rememberedListWorks([id(1)], now).found.get(id(1))!.tags).toEqual(["a"]);
  });

  it(`keeps at most ${LIST_WORK_MAX_ENTRIES} works, forgetting the least recently used`, () => {
    const all = ids(LIST_WORK_MAX_ENTRIES + 1);
    rememberListWorks(all.slice(0, LIST_WORK_MAX_ENTRIES),
      new Map(all.slice(0, LIST_WORK_MAX_ENTRIES).map((w) => [w, workItem(w)])), now);
    // Using id(0) makes id(1) the least recently used.
    expect(rememberedListWorks([id(0)], now).missing).toEqual([]);
    rememberListWorks([all[LIST_WORK_MAX_ENTRIES]], new Map([[all[LIST_WORK_MAX_ENTRIES], workItem("x")]]), now);
    const { missing } = rememberedListWorks(all, now);
    expect(missing).toEqual([id(1)]);
  });

  it("forgets on request, and treats a read from a later clock as unknown", () => {
    rememberListWorks([id(1), id(2)], new Map([[id(1), workItem(id(1))], [id(2), workItem(id(2))]]), now);
    forgetListedWorks([id(1)]);
    expect(rememberedListWorks([id(1), id(2)], now).missing).toEqual([id(1)]);
    expect(rememberedListWorks([id(2)], now - 1).missing).toEqual([id(2)]);
  });
});

describe("a write through the client forgets the work", () => {
  function client(reply: () => Promise<unknown> = async () => ({})) {
    const doc = DynamoDBDocumentClient.from(new DynamoDBClient({
      region: "ap-northeast-1", credentials: { accessKeyId: "a", secretAccessKey: "b" },
    }), { marshallOptions: { removeUndefinedValues: true } });
    forgetWorksWrittenBy(doc);
    // Answer before anything is sent.
    doc.middlewareStack.add(() => async () => ({ output: { $metadata: {}, ...(await reply() as object) }, response: {} }),
      { step: "build", name: "answerLocally" });
    return doc;
  }
  const remember = (...workIds: string[]) =>
    rememberListWorks(workIds, new Map(workIds.map((w) => [w, workItem(w)])), Date.now());
  const remembered = (workId: string) => rememberedListWorks([workId], Date.now()).missing.length === 0;
  const key = (workId: string) => ({ pk: `WORK#${workId}`, sk: "META" });

  it("for every kind of write to a work's META item", async () => {
    const doc = client();
    const writes = [
      new PutCommand({ TableName: "t", Item: { ...key(id(1)), title: "x" } }),
      new UpdateCommand({ TableName: "t", Key: key(id(2)), UpdateExpression: "SET a = :a",
        ExpressionAttributeValues: { ":a": 1 } }),
      new DeleteCommand({ TableName: "t", Key: key(id(3)) }),
      new TransactWriteCommand({ TransactItems: [
        { Put: { TableName: "t", Item: { pk: `USER#u`, sk: `BOOKMARK#${id(4)}` } } },
        { Update: { TableName: "t", Key: key(id(4)), UpdateExpression: "ADD c :one",
          ExpressionAttributeValues: { ":one": 1 } } },
        { Delete: { TableName: "t", Key: key(id(5)) } },
        { Put: { TableName: "t", Item: { ...key(id(6)) } } },
      ] }),
      new BatchWriteCommand({ RequestItems: { t: [
        { PutRequest: { Item: { ...key(id(7)) } } }, { DeleteRequest: { Key: key(id(8)) } },
      ] } }),
    ];
    remember(...ids(9));
    for (const write of writes) await doc.send(write as never);
    expect(ids(9).filter(remembered)).toEqual([id(0)]);
  });

  it("even when the write fails, and not for other items", async () => {
    const doc = client(async () => { throw new Error("ConditionalCheckFailed"); });
    remember(id(1), id(2));
    await expect(doc.send(new UpdateCommand({ TableName: "t", Key: key(id(1)),
      UpdateExpression: "SET a = :a", ExpressionAttributeValues: { ":a": 1 } }))).rejects.toThrow();
    await expect(doc.send(new PutCommand({ TableName: "t", Item: { pk: `WORK#${id(2)}`, sk: "DETAIL" } })))
      .rejects.toThrow();
    await expect(doc.send(new PutCommand({ TableName: "t", Item: { pk: `RECENT_HIDES#x`, sk: `WORK#${id(2)}` } })))
      .rejects.toThrow();
    expect([remembered(id(1)), remembered(id(2))]).toEqual([false, true]);
  });

  it("but not for a read", async () => {
    const doc = client(async () => ({ Item: workItem(id(1)) }));
    remember(id(1));
    await doc.send(new BatchGetCommand({ RequestItems: { t: { Keys: [key(id(1))] } } }));
    expect(remembered(id(1))).toBe(true);
  });
});
