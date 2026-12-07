// A work by an author the viewer blocked opens read only from the ranking's
// "show for now" (owner decision 2026-12-04): its description, playback
// status and YouTube comments answer with `authorBlockedByViewer: true`
// when the app asks with ?blockedAuthor=view. Without the flag, or when the
// author blocked the viewer, they keep refusing as before.
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { GetCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({ niarimUserId: "Nviewer" })),
}));
vi.mock("../src/lib/youtubeQuotaBudget", async (original) => ({
  ...(await original<typeof import("../src/lib/youtubeQuotaBudget")>()),
  takeYoutubeQuota: vi.fn(async () => true),
}));
import { blockedReadAccess } from "../src/api/routes/blocks";
import { getWorkMetadata } from "../src/api/routes/workMetadata";
import { getYoutubeComments } from "../src/api/routes/youtubeComments";
import { clearPlaybackStatusCacheForTest, getPlaybackStatus } from "../src/api/routes/worksPlaybackStatus";
import { TABLE_ITEM_TYPE } from "../src/lib/types";

const work = {
  pk: "WORK#abcdefghijk", sk: "META", itemType: "WORK",
  workId: "abcdefghijk", youtubeVideoId: "abcdefghijk",
  title: "Blocked author's work", authorId: "Nauthor",
  isNiarimPublished: true, youtubePrivacyStatus: "public",
};

let blocks: Array<[string, string]> = [];

const event = (opts: { view?: boolean; signedIn?: boolean } = {}): APIGatewayProxyEventV2 => ({
  headers: opts.signedIn === false ? {} : { authorization: "Bearer test" },
  queryStringParameters: opts.view ? { blockedAuthor: "view" } : {},
} as unknown as APIGatewayProxyEventV2);

const body = (r: { body?: string }) => JSON.parse(r.body ?? "{}");

beforeEach(() => {
  send.mockReset();
  blocks = [];
  clearPlaybackStatusCacheForTest();
  process.env.TABLE_NAME = "test-table";
  process.env.YOUTUBE_API_KEY = "demo-key";
  send.mockImplementation(async (cmd) => {
    if (!(cmd instanceof GetCommand)) return {};
    const { pk, sk } = cmd.input.Key as { pk: string; sk: string };
    if (sk === "META" && pk === work.pk) return { Item: work };
    if (sk === "DETAIL") return { Item: { pk, sk, description: "Saved description" } };
    if (sk.startsWith("BLOCK#")) {
      const blocker = pk.slice("USER#".length);
      const blocked = sk.slice("BLOCK#".length);
      const hit = blocks.some(([a, b]) => a === blocker && b === blocked);
      return hit ? { Item: { pk, sk, itemType: TABLE_ITEM_TYPE.Block, blockerId: blocker, blockedId: blocked } } : {};
    }
    return {};
  });
  vi.stubGlobal("fetch", vi.fn(async (input: string | URL) => {
    const url = new URL(String(input));
    if (url.pathname.endsWith("/commentThreads")) {
      return new Response(JSON.stringify({ items: [] }), { status: 200 });
    }
    return new Response(JSON.stringify({
      items: [{
        id: work.youtubeVideoId,
        status: { privacyStatus: "public", embeddable: true, uploadStatus: "processed" },
        statistics: { viewCount: "5" },
      }],
    }), { status: 200 });
  }));
});
afterEach(() => vi.unstubAllGlobals());

describe("blockedReadAccess", () => {
  it("is open with no block, for signed-out readers and for the author", async () => {
    expect(await blockedReadAccess(event({ view: true }), "Nauthor")).toBe("open");
    blocks = [["Nviewer", "Nauthor"]];
    expect(await blockedReadAccess(event({ view: true, signedIn: false }), "Nauthor")).toBe("open");
    expect(await blockedReadAccess(event({ view: true }), "Nviewer")).toBe("open");
  });

  it("opens read only when the viewer blocked the author and asked for it", async () => {
    blocks = [["Nviewer", "Nauthor"]];
    expect(await blockedReadAccess(event({ view: true }), "Nauthor")).toBe("readOnly");
    expect(await blockedReadAccess(event(), "Nauthor")).toBe("refused");
  });

  it("refuses when the author blocked the viewer, with or without the flag", async () => {
    blocks = [["Nauthor", "Nviewer"]];
    expect(await blockedReadAccess(event({ view: true }), "Nauthor")).toBe("refused");
    blocks = [["Nauthor", "Nviewer"], ["Nviewer", "Nauthor"]];
    expect(await blockedReadAccess(event({ view: true }), "Nauthor")).toBe("refused");
  });

  it("ignores any other value of the flag", async () => {
    blocks = [["Nviewer", "Nauthor"]];
    const other = { ...event(), queryStringParameters: { blockedAuthor: "yes" } } as unknown as APIGatewayProxyEventV2;
    expect(await blockedReadAccess(other, "Nauthor")).toBe("refused");
  });
});

describe("reading a blocked author's work", () => {
  it("answers the description, playback status and comments with the flag when asked", async () => {
    blocks = [["Nviewer", "Nauthor"]];
    expect(body(await getWorkMetadata(event({ view: true }), work.workId))).toEqual({
      title: work.title, description: "Saved description", authorBlockedByViewer: true,
    });
    expect(body(await getPlaybackStatus(work.workId, event({ view: true })))).toMatchObject({
      status: "available", viewCount: 5, authorBlockedByViewer: true,
    });
    expect(body(await getYoutubeComments(event({ view: true }), work.workId))).toEqual({
      comments: [], nextCursor: null, unavailable: false, authorBlockedByViewer: true,
    });
  });

  it("does not leave the flag in the shared comment cache", async () => {
    blocks = [["Nviewer", "Nauthor"]];
    await getYoutubeComments(event({ view: true }), work.workId);
    blocks = [];
    expect(body(await getYoutubeComments(event(), work.workId)).authorBlockedByViewer).toBeUndefined();
  });

  it("keeps refusing without the flag", async () => {
    blocks = [["Nviewer", "Nauthor"]];
    await expect(getWorkMetadata(event(), work.workId)).rejects.toMatchObject({ statusCode: 404 });
    expect(body(await getPlaybackStatus(work.workId, event()))).toEqual({ status: "unavailable" });
    await expect(getYoutubeComments(event(), work.workId)).rejects.toMatchObject({ statusCode: 404 });
  });

  it("keeps refusing a viewer the author blocked, even with the flag", async () => {
    blocks = [["Nauthor", "Nviewer"]];
    await expect(getWorkMetadata(event({ view: true }), work.workId)).rejects.toMatchObject({ statusCode: 404 });
    expect(body(await getPlaybackStatus(work.workId, event({ view: true })))).toEqual({ status: "unavailable" });
    await expect(getYoutubeComments(event({ view: true }), work.workId)).rejects.toMatchObject({ statusCode: 404 });
  });

  it("does not tell readers without a block about blocks", async () => {
    expect(body(await getWorkMetadata(event({ view: true }), work.workId)).authorBlockedByViewer).toBeUndefined();
    expect(body(await getPlaybackStatus(work.workId, event({ view: true }))).authorBlockedByViewer).toBeUndefined();
  });

  it("still hides a work the author stopped publishing", async () => {
    blocks = [["Nviewer", "Nauthor"]];
    send.mockImplementationOnce(async () => ({ Item: { ...work, isNiarimPublished: false } }));
    await expect(getWorkMetadata(event({ view: true }), work.workId)).rejects.toMatchObject({ statusCode: 404 });
  });
});
