// The following feed reads only the followed authors' pages that changed
// since its last read (src/lib/feedChanges.ts): every write that changes one
// notes a small change row, and `GET /me/feed-changes` returns them hashed.
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { BatchWriteCommand, PutCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
import {
  FEED_CHANGE_OVERLAP_MS, FEED_CHANGES_MAX_EVENTS, FEED_CHANGES_WINDOW_MS,
  blocksDigest, feedChangeForListedWork, feedUserKey, feedWorkKey, noteFeedChanges, readFeedChanges,
} from "../src/lib/feedChanges";
import { LIST_WORK_TTL_MS } from "../src/lib/listWorkCache";

const at = (iso: string) => Date.parse(iso);
const calls = () => send.mock.calls.map(([c]) => c);
const queries = () => calls().filter((c) => c instanceof QueryCommand) as QueryCommand[];
const changeQueries = () => queries().filter((q) =>
  String(q.input.ExpressionAttributeValues?.[":pk"]).startsWith("FEED_CHANGES#"));

beforeEach(() => {
  send.mockReset();
  process.env.TABLE_NAME = "test";
});
afterEach(() => vi.restoreAllMocks());

describe("hashed keys", () => {
  it("are 16 hex digits, the same every time, and differ for an account and a work of the same id", () => {
    expect(feedUserKey("Nabc")).toMatch(/^[0-9a-f]{16}$/);
    expect(feedUserKey("Nabc")).toBe(feedUserKey("Nabc"));
    expect(feedWorkKey("abcdefghijk")).toMatch(/^[0-9a-f]{16}$/);
    expect(feedUserKey("x")).not.toBe(feedWorkKey("x"));
    expect(feedUserKey("Nabc")).not.toBe(feedUserKey("Nabd"));
  });

  it("the blocks digest does not depend on the order and tells the directions apart", () => {
    expect(blocksDigest(["Na", "Nb"], ["Nc"])).toBe(blocksDigest(["Nb", "Na"], ["Nc"]));
    expect(blocksDigest(["Na"], [])).not.toBe(blocksDigest([], ["Na"]));
    expect(blocksDigest([], [])).not.toBe(blocksDigest(["Na"], []));
  });
});

describe("noting a change", () => {
  it("puts one small row per change under the UTC day, hashed work, no index keys, kept a day", async () => {
    send.mockResolvedValue({});
    const now = at("2027-01-01T23:59:59.500Z");
    await noteFeedChanges([{ kind: "work", userId: "Nauthor", workId: "abcdefghijk" }], now);
    const put = calls()[0] as PutCommand;
    expect(put).toBeInstanceOf(PutCommand);
    const item = put.input.Item!;
    expect(item.pk).toBe("FEED_CHANGES#20270101");
    expect(item.sk).toMatch(/^2027-01-01T23:59:59\.500Z#[0-9a-f]{12}$/);
    expect(item).toMatchObject({
      itemType: "FEED_CHANGE", kind: "work", feedUserId: "Nauthor", workKey: feedWorkKey("abcdefghijk"),
      ttl: Math.ceil((now + 24 * 60 * 60_000) / 1000),
    });
    expect(JSON.stringify(item)).not.toContain("abcdefghijk");
    expect(Object.keys(item).filter((k) => k.startsWith("gsi"))).toEqual([]);
  });

  it("writes many in batches of 25 and writes again what was left over", async () => {
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof BatchWriteCommand) {
        const writes = command.input.RequestItems!.test!;
        const first = send.mock.calls.length === 1;
        return { UnprocessedItems: first ? { test: writes.slice(0, 3) } : {} };
      }
      return {};
    });
    const changes = Array.from({ length: 30 }, (_, i) => ({ kind: "repost" as const, userId: `N${i}` }));
    await noteFeedChanges(changes, at("2027-01-01T00:00:00Z"));
    const batches = calls() as BatchWriteCommand[];
    expect(batches.map((b) => b.input.RequestItems!.test!.length)).toEqual([25, 3, 5]);
    const sks = new Set(batches.flatMap((b) =>
      b.input.RequestItems!.test!.map((w) => w.PutRequest!.Item!.sk)));
    expect(sks.size).toBe(30);
  });

  it("never fails the write it follows", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    send.mockRejectedValue(new Error("throttled"));
    await expect(noteFeedChanges([{ kind: "author", userId: "N1" }])).resolves.toBeUndefined();
    expect(warn).toHaveBeenCalled();
    await noteFeedChanges([]);
    expect(send).toHaveBeenCalledTimes(1);
  });

  it("a work is noted for its author's page only while it is listed there", () => {
    expect(feedChangeForListedWork({ workId: "abcdefghijk", authorId: "Na", gsi3pk: "AUTHOR#Na" }))
      .toEqual([{ kind: "work", workId: "abcdefghijk", userId: "Na" }]);
    expect(feedChangeForListedWork({ workId: "abcdefghijk", authorId: "Na" })).toEqual([]);
  });
});

describe("reading the changes", () => {
  const now = at("2027-01-02T00:00:30Z");
  const answer = (rows: Record<string, unknown>[], hidden: string[] = []) =>
    send.mockImplementation(async (command: unknown) => {
      if (!(command instanceof QueryCommand)) return {};
      const pk = String(command.input.ExpressionAttributeValues?.[":pk"]);
      if (pk.startsWith("FEED_CHANGES#")) return { Items: pk === "FEED_CHANGES#20270102" ? rows : [] };
      return { Items: hidden.map((workId) => ({ sk: `WORK#${workId}` })) };
    });

  it("without a usable time it reads nothing and asks for a full read", async () => {
    answer([]);
    for (const since of [undefined, "", "yesterday", "2027-01-01T00:00:00+09:00",
      new Date(now - FEED_CHANGES_WINDOW_MS - 1).toISOString(),
      new Date(now + 5 * 60_000 + 1000).toISOString()]) {
      const reply = await readFeedChanges(since, "digest", now);
      expect(reply, String(since)).toEqual({
        asOf: new Date(now).toISOString(), complete: false, blocks: "digest",
        authors: [], reposters: [], renamed: [], works: [],
      });
    }
    expect(send).not.toHaveBeenCalled();
  });

  it("reads every UTC day from a minute before the last read, and hashes what changed", async () => {
    answer([
      { kind: "work", feedUserId: "Na", workKey: feedWorkKey("w1") },
      { kind: "work", workKey: feedWorkKey("w2") },
      { kind: "repost", feedUserId: "Nr" },
      { kind: "repost", workKey: feedWorkKey("w3") },
      { kind: "author", feedUserId: "Nn" },
      { kind: "work", feedUserId: "Na", workKey: feedWorkKey("w1") },
    ], ["w4"]);
    const since = "2027-01-01T23:59:50.000Z";
    const reply = await readFeedChanges(since, "digest", now);
    expect(reply.complete).toBe(true);
    expect(reply.authors).toEqual([feedUserKey("Na")]);
    expect(reply.reposters).toEqual([feedUserKey("Nr")]);
    expect(reply.renamed).toEqual([feedUserKey("Nn")]);
    expect([...reply.works].sort()).toEqual(["w1", "w2", "w3", "w4"].map(feedWorkKey).sort());
    expect(JSON.stringify(reply)).not.toMatch(/"N[arn]"/);
    const days = changeQueries();
    expect(days.map((q) => q.input.ExpressionAttributeValues?.[":pk"]))
      .toEqual(["FEED_CHANGES#20270101", "FEED_CHANGES#20270102"]);
    for (const q of days) {
      expect(q.input.ExpressionAttributeValues?.[":from"])
        .toBe(new Date(at(since) - FEED_CHANGE_OVERLAP_MS).toISOString());
      expect(q.input.ConsistentRead).toBeFalsy();
      expect(q.input.ProjectionExpression).toBe("kind, feedUserId, workKey");
    }
  });

  it("reaches back past the time a Lambda keeps the works of a list", () => {
    expect(FEED_CHANGE_OVERLAP_MS).toBeGreaterThan(LIST_WORK_TTL_MS);
  });

  it("asks for a full read when more changed than it reads", async () => {
    send.mockImplementation(async (command: unknown) => {
      if (!(command instanceof QueryCommand)) return {};
      const pk = String(command.input.ExpressionAttributeValues?.[":pk"]);
      if (!pk.startsWith("FEED_CHANGES#")) return { Items: [] };
      const started = command.input.ExclusiveStartKey !== undefined;
      return {
        Items: Array.from({ length: 1_000 }, () => ({ kind: "repost", feedUserId: "Nr" })),
        ...(started && changeQueries().length > 2 ? {} : { LastEvaluatedKey: { pk, sk: "x" } }),
      };
    });
    const reply = await readFeedChanges("2027-01-02T00:00:00.000Z", "digest", now);
    expect(reply.complete).toBe(false);
    expect(reply.reposters).toEqual([]);
    expect(changeQueries().length).toBeLessThanOrEqual(Math.ceil(FEED_CHANGES_MAX_EVENTS / 1_000) + 1);
  });
});

describe("the writes a followed page shows", () => {
  // Every write that lists a work on its author's page, shows it again,
  // changes a name, a title, tags, a flag the app filters by, or a repost
  // notes the change. The statistics sweep's repair of index keys is the one
  // exception (the feed reads the repaired page at the next session start).
  const writes: [string, RegExp][] = [
    ["lists a work on its author's page", /"gsi3pk = :authorPk"|gsi3pk: isVisible/],
    ["shows a hidden work again", /REMOVE moderationHidden/],
    ["changes a name or icon", /channelName = :|channelAvatarUrl = :/],
    ["changes a title or tags", /title = :title|SET tags = :/],
    ["changes a flag the app filters by", /youtubeMadeForKids = :|youtubeAgeRestricted = :/],
    ["adds or removes a repost", /Keys\.repostTime\(/],
  ];
  const exempt = new Set(["src/batch/statsSweep.ts", "src/lib/feedChanges.ts"]);
  const files = (dir: string): string[] => readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? files(path) : path.endsWith(".ts") ? [path] : [];
  });

  it("note the change for the following feed", () => {
    const missing: string[] = [];
    let found = 0;
    for (const file of files("src")) {
      if (exempt.has(file)) continue;
      const source = readFileSync(file, "utf8");
      for (const [what, pattern] of writes) {
        if (!pattern.test(source)) continue;
        found++;
        if (!source.includes("noteFeedChanges(")) missing.push(`${file} ${what}`);
      }
    }
    expect(missing).toEqual([]);
    expect(found).toBeGreaterThanOrEqual(10);
  });
});
