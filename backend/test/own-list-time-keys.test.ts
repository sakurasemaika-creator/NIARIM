// The bookmark and repost lists keep a time-ordered key next to each record
// (src/lib/ownLists.ts): written and deleted in the record's transaction, and,
// once the backfill marks them ready, read one page at a time instead of
// every record. Until then the pages read every record, so nothing goes
// missing, and a cursor from either way of reading works with the other.
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { QueryCommand } from "@aws-sdk/lib-dynamodb";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const me = "N" + "a".repeat(32);
vi.mock("../src/lib/auth", async (original) => ({
  ...(await original<typeof import("../src/lib/auth")>()),
  authenticate: vi.fn(async () => ({ niarimUserId: me, googleSub: "sub", membershipTier: "free" })),
  tryAuthenticate: vi.fn(async () => ({ niarimUserId: me, googleSub: "sub", membershipTier: "free" })),
}));

const fake = new FakeDynamo();
type Routes = {
  bookmarks: typeof import("../src/api/routes/bookmarks");
  reposts: typeof import("../src/api/routes/reposts");
  socialState: typeof import("../src/api/routes/socialState");
  Keys: typeof import("../src/lib/dynamo")["Keys"];
};
let routes: Routes;

/** A fresh copy of the server's modules (a Lambda that has read nothing yet). */
async function freshLambda(): Promise<Routes> {
  vi.resetModules();
  const dynamo = await import("../src/lib/dynamo");
  vi.spyOn(dynamo.ddb, "send").mockImplementation(fake.send as never);
  return {
    bookmarks: await import("../src/api/routes/bookmarks"),
    reposts: await import("../src/api/routes/reposts"),
    socialState: await import("../src/api/routes/socialState"),
    Keys: dynamo.Keys,
  };
}

const id = (n: number) => `w${String(n).padStart(10, "0")}`;
const event = (query?: Record<string, string>) => ({
  headers: { authorization: "Bearer me" },
  queryStringParameters: query,
}) as unknown as APIGatewayProxyEventV2;
const body = (res: { body?: string }) => JSON.parse(res.body ?? "{}");
const T0 = Date.parse("2026-12-01T00:00:00.000Z");

function putWork(workId: string) {
  fake.put({
    itemType: "WORK", pk: `WORK#${workId}`, sk: "META", workId, youtubeVideoId: workId,
    authorId: "N" + "z".repeat(32), title: workId, postedAt: "2026-11-01T00:00:00.000Z",
    createdAt: "2026-11-01T00:00:00.000Z", isNiarimPublished: true, youtubePrivacyStatus: "public",
    tags: [], bookmarkCount: 0, repostCount: 0, viewCount: 0,
  });
}
const markReady = () =>
  fake.put({ pk: "OWN_LIST_TIME_KEYS", sk: "META", itemType: "OWN_LIST_TIME_KEYS_READY" });
const rows = (prefix: string) => [...fake.items.values()]
  .filter((item) => item.pk === `USER#${me}` && String(item.sk).startsWith(prefix));
const queriesOf = (prefix: string) => fake.calls.filter((c): c is QueryCommand =>
  c instanceof QueryCommand && c.input.ExpressionAttributeValues?.[":prefix"] === prefix);

/** Every page of a list, following the cursors, with [limit] per page. */
async function allPages(read: (cursor?: string) => Promise<{ ids: string[]; next: string | null }>) {
  const seen: string[] = [];
  let cursor: string | undefined;
  for (;;) {
    const page = await read(cursor);
    seen.push(...page.ids);
    if (!page.next) return seen;
    cursor = page.next;
  }
}
const bookmarkPage = (limit: number) => async (cursor?: string) => {
  const res = body(await routes.bookmarks.getMyBookmarks(
    event({ limit: String(limit), ...(cursor ? { cursor } : {}) })));
  return { ids: res.works.map((w: { workId: string }) => w.workId) as string[], next: res.nextCursor as string | null };
};
const repostPage = (limit: number) => async (cursor?: string) => {
  const requestEvent = event({ limit: String(limit), ...(cursor ? { cursor } : {}) });
  const res = body(await routes.reposts.getUserReposts(requestEvent, me));
  return {
    ids: res.reposts.map((r: { work: { workId: string } }) => r.work.workId) as string[],
    next: res.nextCursor as string | null,
  };
};

beforeEach(async () => {
  vi.stubEnv("TABLE_NAME", "test-table");
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(T0);
  fake.items.clear();
  fake.calls.length = 0;
  // Public-list endpoints now verify the owner's visibility preference from
  // USER#.../META before and after paging. This test reads the owner's own
  // list, so the account record must exist in the fake table.
  fake.put({
    pk: `USER#${me}`, sk: "META", itemType: "USER", niarimUserId: me,
    bookmarksPublic: false,
  });
  for (let n = 0; n < 40; n++) putWork(id(n));
  routes = await freshLambda();
});
afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllEnvs();
});

/** Bookmarks [count] works, one second apart (two of them in the same millisecond). */
async function bookmarkMany(count: number, toggle = routes.bookmarks.toggleBookmark) {
  for (let n = 0; n < count; n++) {
    vi.setSystemTime(T0 + (n === 5 ? 4 : n) * 1000);
    expect(body(await toggle(event(), id(n)))).toMatchObject({ bookmarked: true });
  }
}

describe("the toggles keep a time-ordered key with each record", () => {
  it("a bookmark writes its key in the record's transaction, and unbookmarking removes it", async () => {
    vi.setSystemTime(T0 + 7_000);
    await routes.bookmarks.toggleBookmark(event(), id(1));
    const at = new Date(T0 + 7_000).toISOString();
    expect(rows("BOOKMARK_TIME#")).toEqual([
      { pk: `USER#${me}`, sk: `BOOKMARK_TIME#${at}#${id(1)}`, itemType: "BOOKMARK_TIME", workId: id(1) },
    ]);
    expect(rows("BOOKMARK#")).toEqual([expect.objectContaining({ bookmarkedAt: at })]);

    expect(body(await routes.bookmarks.toggleBookmark(event(), id(1)))).toEqual({ bookmarked: false });
    expect(rows("BOOKMARK")).toEqual([]);
  });

  it("a repost does the same", async () => {
    vi.setSystemTime(T0 + 9_000);
    await routes.reposts.toggleRepost(event(), id(2));
    const at = new Date(T0 + 9_000).toISOString();
    expect(rows("REPOST_TIME#")).toEqual([
      { pk: `USER#${me}`, sk: `REPOST_TIME#${at}#${id(2)}`, itemType: "REPOST_TIME", workId: id(2) },
    ]);
    expect(fake.get(`REPOST_RANKING#${id(2)}`, "META")).toMatchObject({
      itemType: "REPOST_RANKING_SCORE", workId: id(2), score: 1,
      gsi2pk: "REPOST_RANKING", gsi2sk: 1,
    });
    expect(body(await routes.reposts.toggleRepost(event(), id(2)))).toEqual({ reposted: false });
    expect(rows("REPOST")).toEqual([]);
    expect(fake.get(`REPOST_RANKING#${id(2)}`, "META")).toBeUndefined();
  });

  it("a bookmark can be added again after it has been removed", async () => {
    vi.setSystemTime(T0 + 1_000);
    expect(body(await routes.bookmarks.toggleBookmark(event(), id(8)))).toEqual({ bookmarked: true });
    expect(fake.get(`WORK#${id(8)}`, "META")?.bookmarkCount).toBe(1);

    vi.setSystemTime(T0 + 2_000);
    expect(body(await routes.bookmarks.toggleBookmark(event(), id(8)))).toEqual({ bookmarked: false });
    expect(fake.get(`WORK#${id(8)}`, "META")?.bookmarkCount).toBe(0);
    expect(rows("BOOKMARK#")).toEqual([]);
    expect(rows("BOOKMARK_TIME#")).toEqual([]);

    vi.setSystemTime(T0 + 3_000);
    expect(body(await routes.bookmarks.toggleBookmark(event(), id(8)))).toEqual({ bookmarked: true });
    expect(fake.get(`WORK#${id(8)}`, "META")?.bookmarkCount).toBe(1);
    expect(rows("BOOKMARK#")).toEqual([
      expect.objectContaining({ sk: `BOOKMARK#${id(8)}`, bookmarkedAt: new Date(T0 + 3_000).toISOString() }),
    ]);
    expect(rows("BOOKMARK_TIME#")).toEqual([
      expect.objectContaining({ sk: `BOOKMARK_TIME#${new Date(T0 + 3_000).toISOString()}#${id(8)}` }),
    ]);
  });

  it("a repost can be added again after it has been removed", async () => {
    vi.setSystemTime(T0 + 1_000);
    expect(body(await routes.reposts.toggleRepost(event(), id(9)))).toEqual({ reposted: true });
    expect(fake.get(`WORK#${id(9)}`, "META")?.repostCount).toBe(1);
    expect(fake.get(`REPOST_RANKING#${id(9)}`, "META")?.score).toBe(1);

    vi.setSystemTime(T0 + 2_000);
    expect(body(await routes.reposts.toggleRepost(event(), id(9)))).toEqual({ reposted: false });
    expect(fake.get(`WORK#${id(9)}`, "META")?.repostCount).toBe(0);
    expect(rows("REPOST#")).toEqual([]);
    expect(rows("REPOST_TIME#")).toEqual([]);
    expect(fake.get(`REPOST_RANKING#${id(9)}`, "META")).toBeUndefined();

    vi.setSystemTime(T0 + 3_000);
    expect(body(await routes.reposts.toggleRepost(event(), id(9)))).toEqual({ reposted: true });
    expect(fake.get(`WORK#${id(9)}`, "META")?.repostCount).toBe(1);
    expect(fake.get(`REPOST_RANKING#${id(9)}`, "META")).toMatchObject({
      itemType: "REPOST_RANKING_SCORE", score: 1, gsi2pk: "REPOST_RANKING", gsi2sk: 1,
    });
    expect(rows("REPOST#")).toEqual([
      expect.objectContaining({ sk: `REPOST#${id(9)}`, repostedAt: new Date(T0 + 3_000).toISOString() }),
    ]);
    expect(rows("REPOST_TIME#")).toEqual([
      expect.objectContaining({ sk: `REPOST_TIME#${new Date(T0 + 3_000).toISOString()}#${id(9)}` }),
    ]);
  });

  it("a legacy work without repostCount can receive its first repost", async () => {
    const legacy = fake.get(`WORK#${id(7)}`, "META")!;
    delete legacy.repostCount;
    fake.put(legacy);

    expect(body(await routes.reposts.toggleRepost(event(), id(7)))).toEqual({ reposted: true });
    expect(fake.get(`WORK#${id(7)}`, "META")?.repostCount).toBe(1);
    expect(fake.get(`REPOST_RANKING#${id(7)}`, "META")).toMatchObject({
      itemType: "REPOST_RANKING_SCORE", score: 1, gsi2pk: "REPOST_RANKING",
    });
  });

  it("a record made before the keys (no key, or no time) is still removed", async () => {
    fake.put({ ...fake.get(`WORK#${id(3)}`, "META"), bookmarkCount: 1 });
    fake.put({ ...fake.get(`WORK#${id(4)}`, "META"), repostCount: 1 });
    fake.put({ ...routes.Keys.bookmark(me, id(3)), itemType: "BOOKMARK", niarimUserId: me, workId: id(3),
      bookmarkedAt: "2026-10-01T00:00:00.000Z" });
    fake.put({ ...routes.Keys.repost(me, id(4)), itemType: "REPOST", niarimUserId: me, workId: id(4) });
    expect(body(await routes.bookmarks.toggleBookmark(event(), id(3)))).toEqual({ bookmarked: false });
    expect(body(await routes.reposts.toggleRepost(event(), id(4)))).toEqual({ reposted: false });
    expect(rows("BOOKMARK")).toEqual([]);
    expect(rows("REPOST")).toEqual([]);
  });

  it("a record changed since it was read is not removed with the other key", async () => {
    await routes.bookmarks.toggleBookmark(event(), id(5));
    // Another request removed it and bookmarked again a moment later.
    const again = new Date(T0 + 60_000).toISOString();
    fake.put({ ...fake.get(`USER#${me}`, `BOOKMARK#${id(5)}`), bookmarkedAt: again });
    fake.items.delete(`USER#${me}\u0000BOOKMARK_TIME#${new Date(T0).toISOString()}#${id(5)}`);
    fake.put({ pk: `USER#${me}`, sk: `BOOKMARK_TIME#${again}#${id(5)}`, itemType: "BOOKMARK_TIME", workId: id(5) });
    const send = fake.send;
    // The toggle reads the old record, then the table changes under it.
    let first = true;
    vi.spyOn((await import("../src/lib/dynamo")).ddb, "send").mockImplementation((async (c: unknown) => {
      const reply = await send(c);
      if (first && (c as { input?: { Key?: { sk?: string } } }).input?.Key?.sk === `BOOKMARK#${id(5)}`) {
        first = false;
        return { Item: { ...reply.Item, bookmarkedAt: new Date(T0).toISOString() } };
      }
      return reply;
    }) as never);
    expect(body(await routes.bookmarks.toggleBookmark(event(), id(5))))
      .toEqual({ bookmarked: true, conflict: true });
    expect(rows("BOOKMARK").map((row) => row.sk)).toEqual([`BOOKMARK#${id(5)}`, `BOOKMARK_TIME#${again}#${id(5)}`]);
  });

  it("a repost of a deleted work can be removed, with its key, and never made anew", async () => {
    await routes.reposts.toggleRepost(event(), id(6));
    fake.put({ pk: `WORK#${id(6)}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: id(6) });
    expect(body(await routes.reposts.toggleRepost(event(), id(6)))).toEqual({ reposted: false });
    expect(rows("REPOST")).toEqual([]);
    expect(fake.get(`WORK#${id(6)}`, "META")).toEqual({
      pk: `WORK#${id(6)}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: id(6),
    });
    await expect(routes.reposts.toggleRepost(event(), id(6))).rejects.toThrow();
    expect(rows("REPOST")).toEqual([]);
  });
});

describe("the list pages", () => {
  it("read every record until the backfill marks the keys ready, then one page of keys", async () => {
    await bookmarkMany(30);
    // The same order both ways: newest first, the same time by work ID.
    const expected = [...Array.from({ length: 30 }, (_, n) => n)]
      .sort((a, b) => ((b === 5 ? 4 : b) - (a === 5 ? 4 : a)) || (b - a)).map(id);

    fake.calls.length = 0;
    expect(await allPages(bookmarkPage(10))).toEqual(expected);
    expect(queriesOf("BOOKMARK#").length).toBeGreaterThan(0);
    expect(queriesOf("BOOKMARK_TIME#")).toEqual([]);

    markReady();
    // A Lambda that saw "not yet" asks again after a minute.
    vi.setSystemTime(T0 + 30_000);
    fake.calls.length = 0;
    await bookmarkPage(10)();
    expect(queriesOf("BOOKMARK_TIME#")).toEqual([]);
    vi.setSystemTime(T0 + 100_000);
    fake.calls.length = 0;
    expect(await allPages(bookmarkPage(10))).toEqual(expected);
    expect(queriesOf("BOOKMARK#")).toEqual([]);
    const pages = queriesOf("BOOKMARK_TIME#");
    const marker = () => fake.calls.filter((c) =>
      (c as { input?: { Key?: { pk?: string } } }).input?.Key?.pk === "OWN_LIST_TIME_KEYS");
    expect(marker()).toHaveLength(1);
    expect(pages).toHaveLength(3);
    for (const query of pages) {
      expect(query.input).toMatchObject({ ScanIndexForward: false, Limit: 11, ProjectionExpression: "sk" });
      expect(query.input.ConsistentRead).toBeUndefined();
    }
    // "Ready" is not asked again.
    vi.setSystemTime(T0 + 10_000_000);
    fake.calls.length = 0;
    await bookmarkPage(10)();
    expect(marker()).toEqual([]);
  });

  it("a cursor from one way of reading continues in the other", async () => {
    await bookmarkMany(30);
    const before = await bookmarkPage(10)();
    markReady();
    routes = await freshLambda();
    const after = await allPages(async (cursor) => bookmarkPage(10)(cursor ?? before.next!));
    const ready = await allPages(bookmarkPage(10));
    expect([...before.ids, ...after]).toEqual(ready);

    // And back: a cursor from the keys, read by a Lambda before the marker.
    const first = await bookmarkPage(7)();
    fake.items.delete(`OWN_LIST_TIME_KEYS\u0000META`);
    routes = await freshLambda();
    const rest = await allPages(async (cursor) => bookmarkPage(7)(cursor ?? first.next!));
    expect([...first.ids, ...rest]).toEqual(ready);
  });

  it("a bookmark added or removed between pages never repeats or skips one that stayed", async () => {
    await bookmarkMany(30);
    markReady();
    const first = await bookmarkPage(10)();
    vi.setSystemTime(T0 + 3_600_000);
    await routes.bookmarks.toggleBookmark(event(), id(35)); // newest: before the cursor
    await routes.bookmarks.toggleBookmark(event(), id(25)); // already shown
    await routes.bookmarks.toggleBookmark(event(), id(12)); // not shown yet
    const rest = await allPages(async (cursor) => bookmarkPage(10)(cursor ?? first.next!));
    expect(first.ids).toContain(id(25));
    expect([...first.ids, ...rest]).toEqual(
      [...Array.from({ length: 30 }, (_, n) => n)]
        .sort((a, b) => ((b === 5 ? 4 : b) - (a === 5 ? 4 : a)) || (b - a))
        .filter((n) => n !== 12).map(id),
    );
  });

  it("the repost page reads one page of keys too", async () => {
    for (let n = 0; n < 12; n++) {
      vi.setSystemTime(T0 + n * 1000);
      await routes.reposts.toggleRepost(event(), id(n));
    }
    const before = await allPages(repostPage(5));
    markReady();
    routes = await freshLambda();
    fake.calls.length = 0;
    expect(await allPages(repostPage(5))).toEqual(before);
    expect(before).toEqual(Array.from({ length: 12 }, (_, n) => id(11 - n)));
    expect(queriesOf("REPOST#")).toEqual([]);
    expect(queriesOf("REPOST_TIME#")).toHaveLength(3);
  });

  it("syncs every social ID from compact time keys with strong consistency", async () => {
    const older = new Date(T0 + 1_000).toISOString();
    const newer = new Date(T0 + 2_000).toISOString();
    const reposted = new Date(T0 + 3_000).toISOString();
    markReady();
    fake.put({
      pk: `USER#${me}`, sk: `BOOKMARK_TIME#${older}#${id(1)}`,
      itemType: "BOOKMARK_TIME", workId: id(1),
    });
    fake.put({
      pk: `USER#${me}`, sk: `BOOKMARK_TIME#${newer}#${id(2)}`,
      itemType: "BOOKMARK_TIME", workId: id(2),
    });
    fake.put({
      pk: `USER#${me}`, sk: `REPOST_TIME#${reposted}#${id(3)}`,
      itemType: "REPOST_TIME", workId: id(3),
    });
    fake.put({
      pk: `USER#${me}`, sk: `FOLLOWING#${"N" + "b".repeat(32)}`,
      itemType: "FOLLOWING_RECORD", targetId: "N" + "b".repeat(32),
    });
    // The Lambda must not reuse the pre-migration "not ready" answer.
    routes = await freshLambda();
    fake.calls.length = 0;

    const reply = body(await routes.socialState.getMySocialState(event()));

    expect(reply).toEqual({
      userId: me,
      bookmarks: [id(2), id(1)],
      reposts: [{ workId: id(3), repostedAt: reposted }],
      following: ["N" + "b".repeat(32)],
    });
    const queries = fake.calls.filter((command): command is QueryCommand =>
      command instanceof QueryCommand);
    expect(queries).toHaveLength(3);
    expect(queries.every((query) => query.input.ConsistentRead === true)).toBe(true);
    expect(queries.map((query) => query.input.ExpressionAttributeValues?.[":prefix"]))
      .toEqual(["BOOKMARK_TIME#", "REPOST_TIME#", "FOLLOWING#"]);
    expect(queries.slice(0, 2).every((query) => query.input.ProjectionExpression === "sk"))
      .toBe(true);
  });

  it("falls back to reaction records when a migrated time key is malformed", async () => {
    const at = new Date(T0 + 4_000).toISOString();
    markReady();
    fake.put({
      pk: `USER#${me}`, sk: "BOOKMARK_TIME#broken",
      itemType: "BOOKMARK_TIME", workId: id(4),
    });
    fake.put({
      pk: `USER#${me}`, sk: `BOOKMARK#${id(4)}`,
      itemType: "BOOKMARK", workId: id(4), bookmarkedAt: at,
    });
    routes = await freshLambda();
    fake.calls.length = 0;

    const reply = body(await routes.socialState.getMySocialState(event()));

    expect(reply.bookmarks).toEqual([id(4)]);
    const prefixes = fake.calls
      .filter((command): command is QueryCommand => command instanceof QueryCommand)
      .map((query) => query.input.ExpressionAttributeValues?.[":prefix"]);
    expect(prefixes).toContain("BOOKMARK_TIME#");
    expect(prefixes).toContain("BOOKMARK#");
  });

  it("refuses a cursor whose time or work could not be a key", async () => {
    markReady();
    const { encodePageCursor } = await import("../src/lib/pagination");
    const scope = `bookmarks:${me}`;
    for (const key of [
      { pk: `USER#${me}`, sk: `BOOKMARK#a#b`, at: "2026-12-01T00:00:00.000Z" },
      { pk: `USER#${me}`, sk: `BOOKMARK#${id(1)}`, at: "x".repeat(65) },
      { pk: `USER#${me}`, sk: `BOOKMARK#${id(1)}`, at: 5 },
    ]) {
      await expect(routes.bookmarks.getMyBookmarks(event({ cursor: encodePageCursor(key, scope)! })))
        .rejects.toMatchObject({ statusCode: 400 });
    }
  });
});
