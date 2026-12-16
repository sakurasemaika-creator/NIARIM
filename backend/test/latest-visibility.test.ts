import { beforeEach, describe, expect, it, vi } from "vitest";
import { BatchGetCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
import { getLatestWorks } from "../src/api/routes/worksLatest";
import { clearAuthorProfileCache } from "../src/lib/authorProfiles";
import { forgetListedWorks } from "../src/lib/listWorkCache";
import { authorRowsReply } from "./helpers/authorRows";
import { isRecentHidesQuery, recentHidesReply } from "./helpers/recentHides";

const a = "aaaaaaaaaaa", b = "bbbbbbbbbbb", c = "ccccccccccc";
const work = (id: string, status: "public" | "unlisted" | "private", published = true) => ({
  pk: "WORK#" + id, sk: "META", itemType: "WORK", workId: id,
  // Older works may still carry a copy of the author's name; it is never
  // matched or shown. The name is the author's USER row (`authors`).
  title: "Current title " + id, channelName: "Stale copy " + id, authorId: "author-" + id,
  postedAt: "2026-11-09T12:00:00.000Z", tags: [], lockedTags: [],
  bookmarkCount: 2, isNiarimPublished: published,
  youtubePrivacyStatus: status,
  thumbnailUrl: "private-img:" + id,
});
const authors = Object.fromEntries([a, b, c].map((id) => [
  "author-" + id, { channelName: "Creator " + id, channelAvatarUrl: "https://example.invalid/" + id },
]));
const workKeys = (cmd: unknown) => cmd instanceof BatchGetCommand
  ? (cmd.input.RequestItems?.test?.Keys ?? []).filter((k: any) => String(k.pk).startsWith("WORK#"))
  : [];
const event = (q = "") => ({
  queryStringParameters: q ? { q } : {},
}) as unknown as APIGatewayProxyEventV2;
const body = (result: { body?: string }) => JSON.parse(result.body ?? "{}");
/** Works an eventually consistent read still sees as public, and marked as just hidden. */
let justHidden: string[] = [];

beforeEach(() => {
  justHidden = [];
  process.env.TABLE_NAME = "test";
  send.mockReset();
  clearAuthorProfileCache();
  // Each test reads its own table, not what the last one left in memory.
  forgetListedWorks([a, b, c]);
  send.mockImplementation(async (cmd: unknown) => {
    const names = authorRowsReply(cmd, authors);
    if (names) return names;
    const marks = recentHidesReply(cmd, justHidden);
    if (marks) return marks;
    if (cmd instanceof QueryCommand) {
      // Stale GSI4 has all three works published, and old metadata.
      return { Items: [
        { ...work(a, "public"), title: "Stale title a" },
        { ...work(b, "public"), title: "Stale title b" },
        { ...work(c, "public"), title: "Stale title c" },
      ] };
    }
    if (cmd instanceof BatchGetCommand) {
      const ids = (cmd.input.RequestItems?.test?.Keys ?? []).map((k: any) => k.pk);
      const stale = cmd.input.RequestItems?.test?.ConsistentRead !== true;
      return { Responses: { test: [
        work(a, "public"),
        work(b, stale && justHidden.includes(b) ? "public" : "private"),
        work(c, "unlisted"),
      ].filter(w => ids.includes(w.pk)) } };
    }
    throw Error("Unexpected DynamoDB command");
  });
});

describe("latest/search public metadata privacy", () => {
  it("refuses an over-long search query before reading the table", async () => {
    await expect(getLatestWorks(event("a ".repeat(150))))
      .rejects.toMatchObject({ code: "SEARCH_QUERY_TOO_LONG" });
    expect(send).not.toHaveBeenCalled();
  });

  it("does not disclose a newly private work from stale GSI4 metadata", async () => {
    const result = body(await getLatestWorks(event()));
    expect(result.works.map((w: any) => w.workId)).toEqual([a, c]);
    expect(result.works.map((w: any) => w.title)).toEqual([
      "Current title " + a, "Current title " + c,
    ]);
    expect(JSON.stringify(result)).not.toContain("Stale title");
    expect(JSON.stringify(result)).not.toContain("private-img:" + b);
  });

  it("reads works eventually consistently and a work hidden just now again strongly", async () => {
    // b was hidden a moment ago: an eventually consistent read can still
    // return it public, but its hide left a mark.
    justHidden = [b];
    const result = body(await getLatestWorks(event()));
    expect(result.works.map((w: any) => w.workId)).toEqual([a, c]);
    expect(JSON.stringify(result)).not.toContain("private-img:" + b);
    const calls = send.mock.calls.map(([cmd]) => cmd);
    const reads = calls.filter((cmd) => workKeys(cmd).length > 0);
    expect(reads.map((cmd) => cmd.input.RequestItems.test.ConsistentRead)).toEqual([false, true]);
    expect(workKeys(reads[1]).map((k: any) => k.pk)).toEqual(["WORK#" + b]);
    // The marks are read strongly, after the works and before the re-read.
    const marks = calls.findIndex(isRecentHidesQuery);
    expect(calls[marks].input.ConsistentRead).toBe(true);
    expect(marks).toBeGreaterThan(calls.indexOf(reads[0]));
    expect(marks).toBeLessThan(calls.indexOf(reads[1]));
    // Without the mark the stale copy would have been shown (by a Lambda
    // that has not read these works yet).
    forgetListedWorks([a, b, c]);
    justHidden = [];
    send.mockClear();
    const unmarked = send.getMockImplementation()!;
    send.mockImplementation(async (cmd: unknown) => {
      if (cmd instanceof BatchGetCommand && workKeys(cmd).length) {
        const ids = workKeys(cmd).map((k: any) => k.pk);
        return { Responses: { test: [work(a, "public"), work(b, "public"), work(c, "unlisted")]
          .filter((w) => ids.includes(w.pk)) } };
      }
      return unmarked(cmd);
    });
    expect(body(await getLatestWorks(event())).works.map((w: any) => w.workId)).toEqual([a, b, c]);
  });

  it("matches search against current work metadata, not stale indexed title", async () => {
    // The index copy only chooses which works are read again (a search no
    // longer reads every scanned work); each is matched again on its current
    // copy. A stale indexed title neither shows a work nor leaks.
    const stale = body(await getLatestWorks(event("Stale title")));
    expect(stale.works).toEqual([]);
    expect(JSON.stringify(stale)).not.toContain("Stale title");
    // Once the index has the current titles, the current title finds them.
    const caughtUp = send.getMockImplementation()!;
    send.mockImplementation(async (cmd: unknown) => cmd instanceof QueryCommand
      ? { Items: [work(a, "public"), work(b, "public"), work(c, "public")] }
      : caughtUp(cmd));
    const result = body(await getLatestWorks(event("Current title")));
    expect(result.works.map((w: any) => w.workId)).toEqual([a, c]);
    // Only the matching candidates were read again.
    const keys = send.mock.calls.map(([cmd]) => workKeys(cmd).length).filter((n) => n > 0);
    expect(keys.at(-1)).toBe(3);
    send.mockClear();
    body(await getLatestWorks(event("nothing matches")));
    expect(send.mock.calls.some(([cmd]) => workKeys(cmd).length > 0)).toBe(false);
  });

  it("matches public author names in keyword search only", async () => {
    const search = (q: string, options: Record<string, string> = {}) =>
      getLatestWorks({ ...event(q), queryStringParameters: { q, ...options } });
    expect(body(await search("CREATOR aaaa")).works.map((w: any) => w.workId))
      .toEqual([a]);
    expect(body(await search("Creator bbbb")).works).toEqual([]);
    expect(body(await search('"Creator aaaaaaaaaaa"', { exact: "true" })).works
      .map((w: any) => w.workId)).toEqual([a]);
    expect(body(await search("Creator", { tagMode: "true" })).works).toEqual([]);
  });

  it("matches and shows the author's current name, never a copy an older work carries", async () => {
    const search = (q: string) =>
      getLatestWorks({ ...event(q), queryStringParameters: { q } });
    expect(body(await search("Stale copy")).works).toEqual([]);
    const found = body(await search("creator aaaa")).works;
    expect(found.map((w: any) => [w.workId, w.channelName, w.channelAvatarUrl]))
      .toEqual([[a, "Creator " + a, "https://example.invalid/" + a]]);
    // A rename reaches search and the listing once this Lambda forgets the
    // old name (the account's own refresh does that; others after a minute).
    const before = authors["author-" + a];
    authors["author-" + a] = { channelName: "Renamed", channelAvatarUrl: "" };
    try {
      clearAuthorProfileCache();
      expect(body(await search("renamed")).works.map((w: any) => w.workId)).toEqual([a]);
      expect(body(await search("creator aaaa")).works).toEqual([]);
      expect(body(await getLatestWorks(event())).works.map((w: any) => w.channelName))
        .toEqual(["Renamed", "Creator " + c]);
    } finally {
      authors["author-" + a] = before;
    }
  });

  it("a term that is only # matches nothing, and a damaged authorId cannot stall paging", async () => {
    const caughtUp = send.getMockImplementation()!;
    send.mockImplementation(async (cmd: unknown) => cmd instanceof QueryCommand
      ? { Items: [work(a, "public"), work(c, "unlisted")] }
      : caughtUp(cmd));
    // "#" alone used to match every title on the server while the app
    // filtered every reply out, paging through the whole plaza empty.
    expect(body(await getLatestWorks(event("#"))).works).toEqual([]);
    expect(body(await getLatestWorks(event('""'))).works).toEqual([]);
    expect(body(await getLatestWorks(event("-# current"))).works
      .map((w: any) => w.workId)).toEqual([a, c]);

    // An authorId too long for the profile reader: the name is unknown,
    // the work is still decided by its title, and no cursor repeats.
    const damaged = { ...work(a, "public"), authorId: "x".repeat(65) };
    send.mockImplementation(async (cmd: unknown) => {
      if (cmd instanceof QueryCommand) return { Items: [damaged] };
      if (cmd instanceof BatchGetCommand && workKeys(cmd).length) {
        return { Responses: { test: [damaged] } };
      }
      return caughtUp(cmd);
    });
    const byTitle = body(await getLatestWorks(event("current")));
    expect(byTitle.works.map((w: any) => w.workId)).toEqual([a]);
    expect(byTitle.nextCursor).toBeNull();
    const byAuthor = body(await getLatestWorks(event("creator")));
    expect(byAuthor.works).toEqual([]);
    expect(byAuthor.nextCursor).toBeNull();
  });
});
