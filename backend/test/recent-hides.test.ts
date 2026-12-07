// The plaza lists read works eventually consistently and read again, strongly,
// the works marked as just taken off the plaza (src/lib/recentHides.ts).
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import {
  BatchGetCommand, BatchWriteCommand, PutCommand, QueryCommand, TransactWriteCommand, UpdateCommand,
} from "@aws-sdk/lib-dynamodb";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
import {
  RECENT_HIDE_OVERLAP_MS, markRecentlyHidden, recentHideBuckets, recentlyHiddenWorkIds,
} from "../src/lib/recentHides";
import { readWorksById } from "../src/lib/plazaIndexes";
import { forgetListedWorks, LIST_WORK_TTL_MS } from "../src/lib/listWorkCache";
import { autoHideWork } from "../src/lib/moderation";
import { hideWorkForYoutube, removeGoneWork } from "../src/lib/youtubeStatus";

const HOUR = 60 * 60_000;
const at = (iso: string) => Date.parse(iso);
const id = (n: number) => `w${String(n).padStart(10, "0")}`;
const workItem = (workId: string, extra: Record<string, unknown> = {}) => ({
  pk: `WORK#${workId}`, sk: "META", itemType: "WORK", workId, ...extra,
});
const calls = () => send.mock.calls.map(([c]) => c);

beforeEach(() => {
  send.mockReset();
  process.env.TABLE_NAME = "test";
});

describe("the hours a list looks at", () => {
  it("is the current hour, and the previous one in its first 16.5 minutes", () => {
    expect(recentHideBuckets(at("2027-01-01T10:30:00Z"))).toEqual(["2027-01-01T10:00:00.000Z"]);
    expect(recentHideBuckets(at("2027-01-01T10:16:29Z")))
      .toEqual(["2027-01-01T09:00:00.000Z", "2027-01-01T10:00:00.000Z"]);
    expect(recentHideBuckets(at("2027-01-01T10:16:30Z"))).toEqual(["2027-01-01T10:00:00.000Z"]);
  });

  it("and the next one in the last seconds of an hour (another instance's clock may be ahead)", () => {
    expect(recentHideBuckets(at("2027-01-01T10:59:58Z")))
      .toEqual(["2027-01-01T10:00:00.000Z", "2027-01-01T11:00:00.000Z"]);
  });

  it("covers a mark made up to 15 minutes earlier, longer than a Lambda can run", () => {
    // A Lambda runs at most 15 minutes, so a hide follows its mark by at most
    // that. A work read for a list just before the hide is used from memory
    // for LIST_WORK_TTL_MS more, with a minute left for clock differences.
    expect(RECENT_HIDE_OVERLAP_MS).toBeGreaterThanOrEqual(15 * 60_000 + LIST_WORK_TTL_MS + 30_000);
    for (let made = at("2027-01-01T09:00:00Z"); made < at("2027-01-01T12:00:00Z"); made += 7 * 60_000) {
      for (const later of [0, 1_000, RECENT_HIDE_OVERLAP_MS - 1]) {
        const mark = new Date(Math.floor(made / HOUR) * HOUR).toISOString();
        expect(recentHideBuckets(made + later), `${new Date(made).toISOString()} +${later}`).toContain(mark);
      }
    }
  });
});

describe("marking", () => {
  it("puts one small item per work in the current hour, expiring a day after the hour", async () => {
    send.mockResolvedValue({});
    await markRecentlyHidden(["aaaaaaaaaaa"], at("2027-01-01T10:20:00Z"));
    const put = calls()[0] as PutCommand;
    expect(put).toBeInstanceOf(PutCommand);
    expect(put.input.Item).toEqual({
      pk: "RECENT_HIDES#2027-01-01T10:00:00.000Z", sk: "WORK#aaaaaaaaaaa",
      ttl: at("2027-01-02T11:00:00Z") / 1000,
    });
    expect(put.input.ConditionExpression).toBeUndefined();
  });

  it("writes many works 25 at a time, retries what DynamoDB left and fails if it keeps leaving it", async () => {
    let first = true;
    send.mockImplementation(async (c: BatchWriteCommand) => {
      const writes = c.input.RequestItems!.test;
      if (first) {
        first = false;
        return { UnprocessedItems: { test: writes.slice(0, 2) } };
      }
      return {};
    });
    await markRecentlyHidden(Array.from({ length: 30 }, (_, i) => id(i)));
    expect(calls().map((c) => (c as BatchWriteCommand).input.RequestItems!.test.length)).toEqual([25, 2, 5]);

    send.mockReset();
    send.mockImplementation(async (c: BatchWriteCommand) => ({ UnprocessedItems: c.input.RequestItems }));
    await expect(markRecentlyHidden([id(1), id(2)])).rejects.toThrow("retry");
  });

  it("does nothing for no works", async () => {
    await markRecentlyHidden([]);
    expect(send).not.toHaveBeenCalled();
  });
});

describe("reading the marks", () => {
  it("queries each hour strongly and follows the pages", async () => {
    send.mockImplementation(async (c: QueryCommand) => {
      const pk = c.input.ExpressionAttributeValues![":pk"];
      if (pk === "RECENT_HIDES#2027-01-01T09:00:00.000Z") return { Items: [{ sk: "WORK#aaaaaaaaaaa" }] };
      return c.input.ExclusiveStartKey
        ? { Items: [{ sk: "WORK#ccccccccccc" }] }
        : { Items: [{ sk: "WORK#bbbbbbbbbbb" }], LastEvaluatedKey: { pk, sk: "WORK#bbbbbbbbbbb" } };
    });
    const hidden = await recentlyHiddenWorkIds(at("2027-01-01T10:05:00Z"));
    expect([...hidden].sort()).toEqual(["aaaaaaaaaaa", "bbbbbbbbbbb", "ccccccccccc"]);
    expect(calls()).toHaveLength(3);
    expect(calls().every((c) => (c as QueryCommand).input.ConsistentRead === true)).toBe(true);
  });
});

describe("readWorksById as a list", () => {
  const table = new Map<string, Record<string, unknown>>();
  let marked: string[] = [];
  afterEach(() => vi.useRealTimers());
  beforeEach(() => {
    // Half past the hour: one hour of marks is read (two in the first
    // 16.5 minutes of an hour), so the calls do not depend on the clock.
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(Date.parse("2027-01-01T10:30:00Z"));
    // Each test reads its own table, not what the last one left in memory.
    forgetListedWorks(Array.from({ length: 20 }, (_, n) => id(n)));
    table.clear();
    marked = [];
    send.mockImplementation(async (c: unknown) => {
      if (c instanceof QueryCommand) return { Items: marked.map((w) => ({ sk: `WORK#${w}` })) };
      if (c instanceof BatchGetCommand) {
        const request = c.input.RequestItems!.test;
        const strong = request.ConsistentRead === true;
        return { Responses: { test: (request.Keys ?? []).flatMap((key) => {
          const workId = String(key.pk).slice("WORK#".length);
          const item = table.get(workId);
          // An eventually consistent read can still return the copy from
          // before the hide (or the delete).
          const seen = !strong && item?.staleCopy ? item.staleCopy as Record<string, unknown> : item;
          return seen ? [seen] : [];
        }) } };
      }
      throw new Error("unexpected command");
    });
  });

  it("reads two works or fewer strongly at once", async () => {
    table.set(id(1), workItem(id(1)));
    table.set(id(2), workItem(id(2)));
    const found = await readWorksById([id(1), id(2)], { consistent: "list" });
    expect([...found.keys()]).toEqual([id(1), id(2)]);
    expect(calls()).toHaveLength(1);
    expect((calls()[0] as BatchGetCommand).input.RequestItems!.test.ConsistentRead).toBe(true);
  });

  it("reads more eventually consistently, then the marks, then only the marked works strongly", async () => {
    for (let n = 1; n <= 5; n++) table.set(id(n), workItem(id(n), { moderationHidden: false }));
    // id(2) was hidden and id(4) erased a moment ago; the eventually
    // consistent read still sees both as they were.
    table.set(id(2), workItem(id(2), { moderationHidden: true, staleCopy: workItem(id(2), { moderationHidden: false }) }));
    table.delete(id(4));
    table.set(id(4), { pk: `WORK#${id(4)}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: id(4),
      staleCopy: workItem(id(4)) });
    marked = [id(2), id(4), id(9)];
    const found = await readWorksById([1, 2, 3, 4, 5].map(id), { consistent: "list" });
    expect(found.get(id(2))?.moderationHidden).toBe(true);
    expect(found.get(id(4))?.itemType).toBe("WORK_TOMBSTONE");
    expect(found.get(id(1))?.moderationHidden).toBe(false);
    const kinds = calls().map((c) => c instanceof QueryCommand ? "marks"
      : (c as BatchGetCommand).input.RequestItems!.test.ConsistentRead ? "strong" : "eventual");
    expect(kinds).toEqual(["eventual", "marks", "strong"]);
    const strongKeys = (calls()[2] as BatchGetCommand).input.RequestItems!.test.Keys!.map((k) => k.pk);
    expect(strongKeys).toEqual([`WORK#${id(2)}`, `WORK#${id(4)}`]);
  });

  it("drops a marked work the strong read no longer finds", async () => {
    for (let n = 1; n <= 3; n++) table.set(id(n), workItem(id(n)));
    table.set(id(3), { staleCopy: workItem(id(3)) } as never);
    table.delete(id(3));
    // The eventually consistent read still finds it; it is gone.
    send.mockImplementationOnce(async () => ({ Responses: { test: [1, 2, 3].map((n) => workItem(id(n))) } }));
    marked = [id(3)];
    const found = await readWorksById([1, 2, 3].map(id), { consistent: "list" });
    expect([...found.keys()]).toEqual([id(1), id(2)]);
  });

  it("fails rather than trusting a stale read when the marks cannot be read", async () => {
    for (let n = 1; n <= 3; n++) table.set(id(n), workItem(id(n)));
    const answer = send.getMockImplementation()!;
    send.mockImplementation(async (c: unknown) => {
      if (c instanceof QueryCommand) throw new Error("throttled");
      return answer(c);
    });
    await expect(readWorksById([1, 2, 3].map(id), { consistent: "list" })).rejects.toThrow("throttled");
  });
});

describe("every hide marks the work before it is written", () => {
  it("moderation's automatic hide", async () => {
    send.mockResolvedValue({});
    await autoHideWork("aaaaaaaaaaa", "reporters");
    expect(calls().map((c) => c.constructor.name)).toEqual(["PutCommand", "UpdateCommand"]);
    expect((calls()[0] as PutCommand).input.Item?.sk).toBe("WORK#aaaaaaaaaaa");
  });

  it("the YouTube hide", async () => {
    send.mockResolvedValue({});
    await hideWorkForYoutube({ workId: "aaaaaaaaaaa", youtubeVideoId: "aaaaaaaaaaa" }, "private");
    expect(calls().map((c) => c.constructor.name)).toEqual(["PutCommand", "UpdateCommand"]);
  });

  it("the removal of a work whose video YouTube deleted", async () => {
    send.mockResolvedValue({});
    const work = { workId: "aaaaaaaaaaa", youtubeVideoId: "aaaaaaaaaaa",
      youtubeGoneAt: "2027-01-01T00:00:00.000Z" };
    expect(await removeGoneWork(work, new Date("2027-01-02T10:20:00Z"))).toBe(true);
    expect(calls().map((c) => c.constructor.name)).toEqual(["PutCommand", "TransactWriteCommand"]);
    expect((calls()[0] as PutCommand).input.Item).toMatchObject({
      pk: "RECENT_HIDES#2027-01-02T10:00:00.000Z", sk: "WORK#aaaaaaaaaaa",
    });
  });

  it("and a mark that cannot be written stops the hide (the caller retries)", async () => {
    send.mockImplementation(async (c: unknown) => {
      if (c instanceof PutCommand) throw new Error("throttled");
      return {};
    });
    await expect(autoHideWork("aaaaaaaaaaa", "ai")).rejects.toThrow("throttled");
    await expect(hideWorkForYoutube({ workId: "aaaaaaaaaaa", youtubeVideoId: "aaaaaaaaaaa" }, "private"))
      .rejects.toThrow("throttled");
    await expect(removeGoneWork({ workId: "aaaaaaaaaaa", youtubeVideoId: "aaaaaaaaaaa",
      youtubeGoneAt: "2027-01-01T00:00:00.000Z" })).rejects.toThrow("throttled");
    expect(calls().some((c) => c instanceof UpdateCommand || c instanceof TransactWriteCommand)).toBe(false);
  });

  it("the server's source has no hide that does not mark first", () => {
    // Writes that take a work off the plaza: moderation, YouTube, the
    // owner unpublishing, account erasure, and the statistics sweep's
    // change to unlisted (out of the rankings). Each file that writes one
    // marks.
    const hides = [
      /"SET moderationHidden = :on/,
      /"SET youtubePrivacyStatus = :private/,
      /itemType: "WORK_TOMBSTONE"/,
      /"isNiarimPublished = :pub"/,
      /"youtubePrivacyStatus = :status"/,
    ];
    const files = (dir: string): string[] => readdirSync(dir).flatMap((name) => {
      const path = join(dir, name);
      return statSync(path).isDirectory() ? files(path) : path.endsWith(".ts") ? [path] : [];
    });
    const writers = files(join(__dirname, "../src")).filter((path) =>
      hides.some((pattern) => pattern.test(readFileSync(path, "utf8"))));
    expect(writers.map((path) => path.replace(/.*\/src\//, "")).sort()).toEqual([
      "api/routes/worksUpdate.ts", "batch/accountErasure.ts", "batch/statsSweep.ts", "lib/moderation.ts",
      "lib/youtubeStatus.ts",
    ]);
    for (const path of writers) {
      expect(readFileSync(path, "utf8"), path).toMatch(/await markRecentlyHidden\(/);
    }
  });
});
