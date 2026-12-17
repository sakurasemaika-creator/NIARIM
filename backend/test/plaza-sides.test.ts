// The plaza's two sides (landscape and portrait works) on the ranking and
// latest routes, and the place each ranked work carries (`rankingPlace`):
// counted within its side, ties sharing the better place, the same way the
// ranking missions settle a closed window. Blocks between the viewer and an
// author do not move any slot: the viewer's own block keeps the work with a
// flag, a block by the author leaves a hidden slot (owner request
// 2026-12-04).
import { beforeEach, describe, expect, it, vi } from "vitest";
import { BatchGetCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";

const { send, byViewer, ofViewer } = vi.hoisted(() => ({
  send: vi.fn(), byViewer: new Set<string>(), ofViewer: new Set<string>(),
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/api/routes/blocks", async (original) => ({
  ...(await original<typeof import("../src/api/routes/blocks")>()),
  blocksAroundViewer: async () => ({ byViewer: new Set(byViewer), ofViewer: new Set(ofViewer) }),
}));
import { getRanking, getRankingVisibility } from "../src/api/routes/ranking";
import { getLatestWorks } from "../src/api/routes/worksLatest";
import { clearAuthorProfileCache } from "../src/lib/authorProfiles";
import { forgetListedWorks } from "../src/lib/listWorkCache";
import { sidePlaces } from "../src/lib/rankingMissions";
import { ApiError } from "../src/lib/response";
import { authorRowsReply } from "./helpers/authorRows";
import { recentHidesReply } from "./helpers/recentHides";

const id = (n: number) => `w${String(n).padStart(10, "0")}`;
interface Fixture { id: string; isShort: boolean; score: number; author: string; hidden?: boolean }
const work = (f: Fixture) => ({
  ...(f.hidden ? { moderationHidden: true } : {}),
  pk: "WORK#" + f.id, sk: "META", itemType: "WORK", workId: f.id, authorId: f.author,
  title: "title " + f.id, postedAt: "2027-01-01T00:00:00.000Z", tags: [], lockedTags: [],
  bookmarkCount: f.score, repostCount: 0, isNiarimPublished: true,
  youtubePrivacyStatus: "public", isShort: f.isShort,
  gsi2pk: "BOOKMARK_RANKING", gsi2sk: f.score,
  gsi4pk: "LATEST", gsi4sk: f.id,
});

// L = landscape, P = portrait; in ranking order (score, then the index's order).
let fixtures: Fixture[];
const L1 = id(1), P1 = id(2), L2 = id(3), L3 = id(4), P2 = id(5), L4 = id(6), P3 = id(7);
const reset = () => {
  fixtures = [
    { id: L1, isShort: false, score: 30, author: "a1" },
    { id: P1, isShort: true, score: 30, author: "a2" },
    { id: L2, isShort: false, score: 20, author: "a3" },
    { id: L3, isShort: false, score: 20, author: "a4" },
    { id: P2, isShort: true, score: 10, author: "a5" },
    { id: L4, isShort: false, score: 5, author: "a6" },
    { id: P3, isShort: true, score: 5, author: "a7" },
  ];
};
const authors = Object.fromEntries(Array.from({ length: 7 }, (_, i) => [
  `a${i + 1}`, { channelName: `Creator ${i + 1}` },
]));

const queries: QueryCommand[] = [];
const ev = (query: Record<string, string>) => ({
  queryStringParameters: query, headers: {},
}) as unknown as APIGatewayProxyEventV2;
const body = (reply: { body?: string }) => JSON.parse(reply.body ?? "{}");
const placesOf = (reply: any) =>
  reply.works.map((w: any) => [w.workId, w.rankingPlace]);

beforeEach(() => {
  reset();
  byViewer.clear();
  ofViewer.clear();
  queries.length = 0;
  process.env.TABLE_NAME = "test";
  clearAuthorProfileCache();
  // Each test reads its own table, not what the last one left in memory.
  forgetListedWorks(Array.from({ length: 200 }, (_, n) => id(n)));
  send.mockReset();
  send.mockImplementation(async (cmd: unknown) => {
    const names = authorRowsReply(cmd, authors);
    if (names) return names;
    const marks = recentHidesReply(cmd);
    if (marks) return marks;
    if (cmd instanceof QueryCommand) {
      queries.push(cmd);
      const pk = cmd.input.ExpressionAttributeValues?.[":pk"];
      const start = Number((cmd.input.ExclusiveStartKey as any)?.gsi4sk ?? 0);
      const limit = cmd.input.Limit ?? fixtures.length;
      const rows = pk === "LATEST" ? fixtures.map(work)
        : pk === "BOOKMARK_RANKING" ? fixtures.map(work)
        : fixtures.map((f) => ({ itemType: "BOOKMARK_PERIOD_SCORE", workId: f.id, score: f.score }));
      const page = rows.slice(start, start + limit);
      const end = start + page.length;
      return {
        Items: page,
        ...(end < rows.length ? { LastEvaluatedKey: { pk: "x", sk: "y", gsi4pk: "LATEST", gsi4sk: String(end) } } : {}),
      };
    }
    if (cmd instanceof BatchGetCommand) {
      const keys = (cmd.input.RequestItems?.test?.Keys ?? []).map((k: any) => k.pk);
      return { Responses: { test: fixtures.map(work).filter((w) => keys.includes(w.pk)) } };
    }
    throw Error("Unexpected DynamoDB command");
  });
});

describe("ranking places within a side", () => {
  it("numbers each side on its own and gives tied works the better place", async () => {
    for (const period of ["daily", "bookmarks"]) {
      const reply = body(await getRanking(ev({ limit: "25" }), period));
      expect(placesOf(reply), period).toEqual([
        [L1, 1], [P1, 1], [L2, 2], [L3, 2], [P2, 2], [L4, 4], [P3, 3],
      ]);
      expect(reply.side).toBeUndefined();
    }
  });

  it("is the place the ranking missions settle on", async () => {
    const reply = body(await getRanking(ev({ limit: "25" }), "weekly"));
    const settled = sidePlaces(fixtures.map((f) => ({
      workId: f.id, authorId: f.author, isShort: f.isShort, score: f.score,
    })));
    expect(placesOf(reply)).toEqual(settled.map((e) => [e.workId, e.place]));
  });

  it("returns one side with `side`, with the same places", async () => {
    const landscape = body(await getRanking(ev({ limit: "25", side: "landscape" }), "monthly"));
    expect(landscape.side).toBe("landscape");
    expect(placesOf(landscape)).toEqual([[L1, 1], [L2, 2], [L3, 2], [L4, 4]]);
    expect(landscape.works.map((w: any) => w.periodBookmarkCount)).toEqual([30, 20, 20, 5]);
    const portrait = body(await getRanking(ev({ limit: "25", side: "portrait" }), "bookmarks"));
    expect(portrait.side).toBe("portrait");
    expect(placesOf(portrait)).toEqual([[P1, 1], [P2, 2], [P3, 3]]);
    expect(portrait.nextCursor).toBeNull();
  });

  it("pages within a side", async () => {
    const first = body(await getRanking(ev({ limit: "2", side: "landscape" }), "daily"));
    expect(placesOf(first)).toEqual([[L1, 1], [L2, 2]]);
    expect(first.nextCursor).toBe(`2.${first.windowId}`);
    const second = body(await getRanking(
      ev({ limit: "2", side: "landscape", cursor: first.nextCursor }), "daily"));
    expect(placesOf(second)).toEqual([[L3, 2], [L4, 4]]);
    expect(second.nextCursor).toBeNull();

    const all1 = body(await getRanking(ev({ limit: "1", side: "portrait" }), "bookmarks"));
    expect(all1.nextCursor).toBe("1");
    const all2 = body(await getRanking(ev({ limit: "1", side: "portrait", cursor: "1" }), "bookmarks"));
    expect(placesOf(all2)).toEqual([[P2, 2]]);
  });

  it("smallest first keeps each work's place", async () => {
    const reply = body(await getRanking(
      ev({ limit: "25", side: "landscape", ascending: "true" }), "yearly"));
    expect(placesOf(reply)).toEqual([[L4, 4], [L3, 2], [L2, 2], [L1, 1]]);
  });

  it("keeps a work whose author the viewer blocked, with its data and a flag", async () => {
    byViewer.add("a3");
    const reply = body(await getRanking(ev({ limit: "25", side: "landscape" }), "daily"));
    expect(placesOf(reply)).toEqual([[L1, 1], [L2, 2], [L3, 2], [L4, 4]]);
    const l2 = reply.works.find((w: any) => w.workId === L2);
    expect(l2).toMatchObject({
      authorBlockedByViewer: true, title: "title " + L2, authorId: "a3",
      channelName: "Creator 3", periodBookmarkCount: 20,
    });
    expect(reply.works.filter((w: any) => w.authorBlockedByViewer)).toHaveLength(1);
  });

  it("leaves a hidden slot for a work whose author blocked the viewer", async () => {
    ofViewer.add("a3");
    ofViewer.add("a5");
    for (const period of ["daily", "bookmarks"]) {
      const reply = body(await getRanking(ev({ limit: "25" }), period));
      expect(placesOf(reply), period).toEqual([
        [L1, 1], [P1, 1], ["ranking-hidden-3", 2], [L3, 2], ["ranking-hidden-5", 2], [L4, 4], [P3, 3],
      ]);
      for (const [n, isShort] of [[3, false], [5, true]] as const) {
        expect(reply.works[n - 1]).toEqual(expect.objectContaining({
          workId: `ranking-hidden-${n}`, isUnavailable: true, isShort, authorId: "",
          title: "", thumbnailUrl: "", youtubeUrl: "", channelName: "", bookmarkCount: 0,
        }));
        expect(reply.works[n - 1].periodBookmarkCount).toBeUndefined();
        expect(reply.works[n - 1].authorBlockedByViewer).toBeUndefined();
      }
      const text = JSON.stringify(reply);
      for (const leak of [L2, P2, "title " + L2, "Creator 3", "Creator 5", "a3", "a5"]) {
        expect(text, `${period} ${leak}`).not.toContain(leak);
      }
    }
    // The hidden authors' names are not even read.
    const userReads = send.mock.calls.flatMap(([cmd]) => cmd instanceof BatchGetCommand
      ? (cmd.input.RequestItems?.test?.Keys ?? []).map((k: any) => k.pk)
        .filter((pk: string) => pk.startsWith("USER#"))
      : []);
    expect(userReads).not.toContain("USER#a3");
    expect(userReads).not.toContain("USER#a5");
  });

  it("hides the work when both blocked each other", async () => {
    byViewer.add("a3");
    ofViewer.add("a3");
    const reply = body(await getRanking(ev({ limit: "25", side: "landscape" }), "weekly"));
    expect(placesOf(reply)).toEqual([[L1, 1], ["ranking-hidden-3", 2], [L3, 2], [L4, 4]]);
    expect(JSON.stringify(reply)).not.toContain(L2);
  });

  it("gives every viewer the same pages, cursors and places", async () => {
    const pages = async (query: Record<string, string>, period: string) => {
      const out: any[] = [];
      let cursor: string | undefined;
      do {
        const reply = body(await getRanking(ev({ ...query, ...(cursor ? { cursor } : {}) }), period));
        out.push({ next: reply.nextCursor, places: reply.works.map((w: any) => w.rankingPlace) });
        cursor = reply.nextCursor ?? undefined;
      } while (cursor);
      return out;
    };
    const queries: Array<Record<string, string>> = [
      { limit: "2" }, { limit: "2", side: "landscape" }, { limit: "1", side: "portrait" },
      { limit: "3", ascending: "true" },
    ];
    for (const query of queries) {
      for (const period of ["daily", "bookmarks"]) {
        byViewer.clear();
        ofViewer.clear();
        const plain = await pages(query, period);
        byViewer.add("a1");
        ofViewer.add("a3");
        ofViewer.add("a7");
        expect(await pages(query, period), JSON.stringify({ query, period })).toEqual(plain);
      }
    }
  });

  it("checks visibility the way the ranking shows the works", async () => {
    byViewer.add("a1");
    ofViewer.add("a3");
    byViewer.add("a5");
    ofViewer.add("a5");
    const reply = body(await getRankingVisibility(ev({ ids: [L1, L2, P1, P2].join(",") })));
    expect(reply.visibility).toEqual({ [L1]: true, [L2]: false, [P1]: true, [P2]: false });
    expect(reply.authorBlockedByViewer).toEqual([L1]);
    byViewer.clear();
    ofViewer.clear();
    const plain = body(await getRankingVisibility(ev({ ids: [L1, L2].join(",") })));
    expect(plain).toEqual({ visibility: { [L1]: true, [L2]: true }, authorBlockedByViewer: [] });
  });

  it("counts only works shown in the ranking", async () => {
    // L1 is hidden by moderation: still in the index, not in the ranking.
    fixtures[0] = { ...fixtures[0], hidden: true };
    const reply = body(await getRanking(ev({ limit: "25", side: "landscape" }), "daily"));
    expect(placesOf(reply)).toEqual([[L2, 1], [L3, 1], [L4, 3]]);
  });

  it("reads only as far as a short page of one side needs", async () => {
    // Many landscape works above one portrait work.
    fixtures = Array.from({ length: 40 }, (_, i) => ({
      id: id(100 + i), isShort: i === 30, score: 100 - i, author: "a1",
    }));
    const reply = body(await getRanking(ev({ limit: "1", side: "portrait" }), "daily"));
    expect(placesOf(reply)).toEqual([[id(130), 1]]);
    // Reads go on in steps of at least 10 works and stop at the Top 50.
    expect(queries.map((q) => q.input.Limit)).toEqual([10, 10, 10, 10]);
    expect(queries.reduce((sum, q) => sum + (q.input.Limit ?? 0), 0)).toBeLessThanOrEqual(50);
  });

  it("rejects an unknown side", async () => {
    for (const side of ["vertical", "LANDSCAPE", "both"]) {
      const failure = await getRanking(ev({ side }), "daily").catch((e) => e);
      expect(failure).toBeInstanceOf(ApiError);
      expect(failure.code).toBe("INVALID_PLAZA_SIDE");
    }
  });
});

describe("latest works of one side", () => {
  it("lists only the side asked for and reads again only those works", async () => {
    const portrait = body(await getLatestWorks(ev({ limit: "25", side: "portrait" })));
    expect(portrait.works.map((w: any) => w.workId)).toEqual([P1, P2, P3]);
    const reread = send.mock.calls.flatMap(([cmd]) => cmd instanceof BatchGetCommand
      ? (cmd.input.RequestItems?.test?.Keys ?? []).map((k: any) => k.pk)
        .filter((pk: string) => pk.startsWith("WORK#"))
      : []);
    expect(reread.sort()).toEqual([P1, P2, P3].map((x) => "WORK#" + x).sort());
    const landscape = body(await getLatestWorks(ev({ limit: "25", side: "landscape" })));
    expect(landscape.works.map((w: any) => w.workId)).toEqual([L1, L2, L3, L4]);
    const both = body(await getLatestWorks(ev({ limit: "25" })));
    expect(both.works).toHaveLength(7);
  });

  it("does not show a work whose side changed after the index was written", async () => {
    // The index still says landscape; the work is portrait now.
    const real = send.getMockImplementation()!;
    send.mockImplementation(async (cmd: unknown) => {
      if (cmd instanceof BatchGetCommand) {
        const reply: any = await real(cmd);
        if (reply?.Responses?.test) {
          reply.Responses.test = reply.Responses.test.map((w: any) =>
            w.workId === L2 ? { ...w, isShort: true } : w);
        }
        return reply;
      }
      return real(cmd);
    });
    const landscape = body(await getLatestWorks(ev({ limit: "25", side: "landscape" })));
    expect(landscape.works.map((w: any) => w.workId)).toEqual([L1, L3, L4]);
  });

  it("keeps a cursor to its side", async () => {
    const first = body(await getLatestWorks(ev({ limit: "2", side: "landscape" })));
    expect(first.works.map((w: any) => w.workId)).toEqual([L1, L2]);
    expect(first.nextCursor).toBeTruthy();
    const other = await getLatestWorks(ev({ limit: "2", side: "portrait", cursor: first.nextCursor }))
      .catch((e) => e);
    expect(other).toBeInstanceOf(ApiError);
    const second = body(await getLatestWorks(
      ev({ limit: "2", side: "landscape", cursor: first.nextCursor })));
    expect(second.works.map((w: any) => w.workId)).toEqual([L3, L4]);
  });

  it("rejects an unknown side", async () => {
    const failure = await getLatestWorks(ev({ side: "square" })).catch((e) => e);
    expect(failure).toBeInstanceOf(ApiError);
    expect(failure.code).toBe("INVALID_PLAZA_SIDE");
  });
});
