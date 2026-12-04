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
import { authorRowsReply } from "./helpers/authorRows";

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

beforeEach(() => {
  process.env.TABLE_NAME = "test";
  send.mockReset();
  clearAuthorProfileCache();
  send.mockImplementation(async (cmd: unknown) => {
    const names = authorRowsReply(cmd, authors);
    if (names) return names;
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
      return { Responses: { test: [
        work(a, "public"),
        work(b, "private"),
        work(c, "unlisted"),
      ].filter(w => ids.includes(w.pk)) } };
    }
    throw Error("Unexpected DynamoDB command");
  });
});

describe("latest/search public metadata privacy", () => {
  it("does not disclose a newly private work from stale GSI4 metadata", async () => {
    const result = body(await getLatestWorks(event()));
    expect(result.works.map((w: any) => w.workId)).toEqual([a, c]);
    expect(result.works.map((w: any) => w.title)).toEqual([
      "Current title " + a, "Current title " + c,
    ]);
    expect(JSON.stringify(result)).not.toContain("Stale title");
    expect(JSON.stringify(result)).not.toContain("private-img:" + b);
    const batch = send.mock.calls.find(([cmd]) => cmd instanceof BatchGetCommand)?.[0];
    expect(batch?.input.RequestItems?.test?.ConsistentRead).toBe(true);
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
});
