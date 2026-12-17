// The account's own lists (bookmarks, reposts, follows) are read page by
// page, and the IDs the app needs to mark cards come from one strong read.
import { beforeEach, describe, expect, it, vi } from "vitest";
import { BatchGetCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import type { WorkItem } from "../src/lib/types";

const { send, authenticate } = vi.hoisted(() => ({
  send: vi.fn(), authenticate: vi.fn(),
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", async (original) => ({
  ...(await original<typeof import("../src/lib/auth")>()),
  authenticate,
}));
import { getMyBookmarks } from "../src/api/routes/bookmarks";
import { getMySocialState } from "../src/api/routes/socialState";
import { clearAuthorProfileCache } from "../src/lib/authorProfiles";
import { forgetListedWorks } from "../src/lib/listWorkCache";
import { clearOwnListTimeKeysCache, newestFirst, timedPage } from "../src/lib/ownLists";
import { authorRowsReply } from "./helpers/authorRows";
import { ownListTimeKeysReply } from "./helpers/ownListTimeKeys";
import { recentHidesReply } from "./helpers/recentHides";

const me = "N" + "a".repeat(32);
const id = (n: number) => `w${String(n).padStart(10, "0")}`;
const at = (n: number) => `2026-12-01T00:${String(Math.floor(n / 60)).padStart(2, "0")}:${String(n % 60).padStart(2, "0")}Z`;
const work = (workId: string, extra: Partial<WorkItem> = {}) => ({
  itemType: "WORK", pk: `WORK#${workId}`, sk: "META", workId, youtubeVideoId: workId,
  authorId: "Nauthor", title: workId, postedAt: at(0), createdAt: at(0),
  isNiarimPublished: true, youtubePrivacyStatus: "public", tags: [], ...extra,
});
const event = (query?: Record<string, string>) => ({
  headers: { authorization: "Bearer me" },
  queryStringParameters: query,
}) as unknown as APIGatewayProxyEventV2;
const body = (res: { body?: string }) => JSON.parse(res.body ?? "{}");

let bookmarks: { workId: string; bookmarkedAt: string }[] = [];
const hidden = new Set<string>();
/** WORK keys each BatchGet asked for. */
const workReads = () => send.mock.calls
  .flatMap(([c]) => c instanceof BatchGetCommand ? c.input.RequestItems?.["test-table"]?.Keys ?? [] : [])
  .filter((key) => String(key.pk).startsWith("WORK#")).length;

beforeEach(() => {
  send.mockReset();
  clearAuthorProfileCache();
  clearOwnListTimeKeysCache();
  // Each test reads its own table, not what the last one left in memory.
  forgetListedWorks(Array.from({ length: 200 }, (_, n) => id(n)));
  process.env.TABLE_NAME = "test-table";
  authenticate.mockResolvedValue({ niarimUserId: me });
  bookmarks = Array.from({ length: 30 }, (_, n) => ({ workId: id(n), bookmarkedAt: at(n) }));
  hidden.clear();
  send.mockImplementation(async (c: unknown) => {
    const names = authorRowsReply(c, { Nauthor: { channelName: "Author" } });
    if (names) return names;
    const marks = recentHidesReply(c);
    if (marks) return marks;
    // Before the backfill: the pages read every record.
    const timeKeys = ownListTimeKeysReply(c);
    if (timeKeys) return timeKeys;
    if (c instanceof BatchGetCommand) {
      const keys = c.input.RequestItems!["test-table"].Keys ?? [];
      return { Responses: { "test-table": keys.map((key) => {
        const workId = String(key.pk).slice("WORK#".length);
        return work(workId, hidden.has(workId) ? { isNiarimPublished: false } : {});
      }) } };
    }
    if (c instanceof QueryCommand) {
      const prefix = c.input.ExpressionAttributeValues![":prefix"];
      if (prefix === "BOOKMARK#") {
        // The table returns records in sort key (work ID) order, and in
        // pages: the reader must follow them.
        const sorted = [...bookmarks].sort((a, b) => a.workId.localeCompare(b.workId));
        const start = c.input.ExclusiveStartKey ? Number(c.input.ExclusiveStartKey.page) : 0;
        const items = sorted.slice(start, start + 12);
        return {
          Items: items,
          ...(start + 12 < sorted.length ? { LastEvaluatedKey: { page: start + 12 } } : {}),
        };
      }
      if (prefix === "REPOST#") return { Items: [{ workId: id(1), repostedAt: at(1) }, { workId: id(2), repostedAt: at(5) }] };
      if (prefix === "FOLLOWING#") return { Items: [{ targetId: "Nb" }, { targetId: "Nc" }] };
      if (typeof prefix === "string" && prefix.startsWith("BLOCK")) return { Items: [] };
    }
    throw new Error("unexpected command");
  });
});

describe("the bookmark list", () => {
  it("pages newest first and reads only the page's works", async () => {
    const first = await getMyBookmarks(event({ limit: "10" }));
    expect(body(first).works.map((w: { workId: string }) => w.workId))
      .toEqual(Array.from({ length: 10 }, (_, i) => id(29 - i)));
    expect(workReads()).toBe(10);
    // The records are read eventually consistently, following every page.
    const queries = send.mock.calls.map(([c]) => c).filter((c) => c instanceof QueryCommand &&
      c.input.ExpressionAttributeValues?.[":prefix"] === "BOOKMARK#") as QueryCommand[];
    expect(queries).toHaveLength(3);
    expect(queries.every((q) => q.input.ConsistentRead !== true)).toBe(true);
    expect(queries[0].input.ProjectionExpression).toBe("workId, bookmarkedAt");

    let cursor = body(first).nextCursor as string | null;
    const seen: string[] = body(first).works.map((w: { workId: string }) => w.workId);
    while (cursor) {
      const page = await getMyBookmarks(event({ limit: "10", cursor }));
      seen.push(...body(page).works.map((w: { workId: string }) => w.workId));
      cursor = body(page).nextCursor;
    }
    expect(seen).toEqual(Array.from({ length: 30 }, (_, i) => id(29 - i)));
  });

  it("keeps a hidden work as a placeholder, so a page keeps its count", async () => {
    hidden.add(id(28));
    const page = await getMyBookmarks(event({ limit: "3" }));
    const works = body(page).works;
    expect(works).toHaveLength(3);
    expect(works[1]).toEqual(expect.objectContaining({ workId: id(28) }));
    expect(works[1]).toEqual(expect.objectContaining({ isUnavailable: true, title: "" }));
    expect(works[0].channelName).toBe("Author");
  });

  it("a bookmark added or removed between pages never repeats or skips one that stayed", async () => {
    const first = await getMyBookmarks(event({ limit: "10" }));
    bookmarks = [
      ...bookmarks.filter((b) => b.workId !== id(25) && b.workId !== id(15)),
      { workId: id(99), bookmarkedAt: at(200) },
    ];
    const second = await getMyBookmarks(event({ limit: "10", cursor: body(first).nextCursor }));
    expect(body(second).works.map((w: { workId: string }) => w.workId))
      .toEqual([19, 18, 17, 16, 14, 13, 12, 11, 10, 9].map(id));
  });

  it("has a default page and a maximum", async () => {
    const page = await getMyBookmarks(event());
    expect(body(page).works).toHaveLength(25);
    await expect(getMyBookmarks(event({ limit: "26" })))
      .rejects.toMatchObject({ statusCode: 400, code: "INVALID_PAGE_SIZE" });
    await expect(getMyBookmarks(event({ cursor: "x" })))
      .rejects.toMatchObject({ statusCode: 400, code: "INVALID_PAGE_CURSOR" });
  });
});

describe("GET /me/social", () => {
  it("reads the IDs strongly, newest first, without reading a work or an account", async () => {
    const res = await getMySocialState(event());
    expect(body(res)).toEqual({
      userId: me,
      bookmarks: Array.from({ length: 30 }, (_, i) => id(29 - i)),
      reposts: [{ workId: id(2), repostedAt: at(5) }, { workId: id(1), repostedAt: at(1) }],
      following: ["Nb", "Nc"],
    });
    const commands = send.mock.calls.map(([c]) => c);
    const markerReads = commands.filter((c) => c.constructor.name === "GetCommand");
    const queries = commands.filter((c) => c instanceof QueryCommand) as QueryCommand[];
    expect(markerReads).toHaveLength(1);
    expect(queries).toHaveLength(5);
    expect(queries.every((q) => q.input.ConsistentRead === true)).toBe(true);
    expect(queries.every((q) =>
      q.input.ExpressionAttributeValues?.[":pk"] === `USER#${me}`)).toBe(true);
    expect(queries.some((q) =>
      q.input.ExpressionAttributeValues?.[":prefix"] === "BOOKMARK#")).toBe(true);
    expect(queries.some((q) =>
      q.input.ExpressionAttributeValues?.[":prefix"] === "REPOST#")).toBe(true);
  });
});

describe("pages kept by time", () => {
  const list = { scope: "bookmarks:Nme", pk: "USER#Nme", prefix: "BOOKMARK#" };
  it("orders entries added at the same time by work ID, the same way on every page", () => {
    const sorted = newestFirst([
      { workId: "b", at: "2" }, { workId: "a", at: "2" }, { workId: "c", at: "1" }, { workId: "d", at: "3" },
    ]);
    expect(sorted.map((e) => e.workId)).toEqual(["d", "b", "a", "c"]);
    const first = timedPage(sorted, undefined, list, 2);
    expect(first.page.map((e) => e.workId)).toEqual(["d", "b"]);
    const second = timedPage(sorted, first.nextCursor!, list, 2);
    expect(second.page.map((e) => e.workId)).toEqual(["a", "c"]);
    expect(second.nextCursor).toBeNull();
  });

  it("refuses a cursor for another list", () => {
    const sorted = newestFirst([{ workId: "a", at: "2" }, { workId: "b", at: "1" }]);
    const cursor = timedPage(sorted, undefined, list, 1).nextCursor!;
    expect(() => timedPage(sorted, cursor, { ...list, scope: "bookmarks:Nother", pk: "USER#Nother" }, 1))
      .toThrow();
    expect(() => timedPage(sorted, cursor, { ...list, scope: "reposts:Nme", prefix: "REPOST#" }, 1))
      .toThrow();
  });
});
