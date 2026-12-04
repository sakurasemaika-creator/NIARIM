import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { GetCommand } from "@aws-sdk/lib-dynamodb";
const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
import { getPlaybackStatus } from "../src/api/routes/worksPlaybackStatus";

const body = (reply: any) => JSON.parse(reply.body ?? "{}");
const work = (privacy: string, overrides: Record<string, unknown> = {}) => ({
  pk: "WORK#aaaaaaaaaaa",
  sk: "META",
  itemType: "WORK",
  workId: "aaaaaaaaaaa",
  authorId: "author",
  youtubeVideoId: "aaaaaaaaaaa",
  youtubePrivacyStatus: privacy,
  isNiarimPublished: true,
  moderationHidden: false,
  ...overrides,
});
const fetchJson = (items: unknown) =>
  vi.fn().mockResolvedValue({ ok: true, json: async () => ({ items }) });
const item = (privacy: string, embeddable?: boolean) => ({
  id: "aaaaaaaaaaa",
  status: { privacyStatus: privacy, ...(embeddable === undefined ? {} : { embeddable }) },
});

describe("getPlaybackStatus", () => {
  const apiKey = process.env.YOUTUBE_API_KEY;
  beforeEach(() => {
    process.env.TABLE_NAME = "test";
    process.env.YOUTUBE_API_KEY = "test-key";
    send.mockReset();
  });
  afterEach(() => {
    vi.unstubAllGlobals();
    if (apiKey === undefined) delete process.env.YOUTUBE_API_KEY;
    else process.env.YOUTUBE_API_KEY = apiKey;
  });
  const stored = (w: Record<string, unknown>) => {
    send.mockImplementation(async (command: any) => {
      if (command instanceof GetCommand) return { Item: w };
      throw Error("unexpected command " + command.constructor.name);
    });
  };

  it("public and embeddable videos are available", async () => {
    stored(work("public"));
    vi.stubGlobal("fetch", fetchJson([item("public", true)]));
    expect(body(await getPlaybackStatus("aaaaaaaaaaa"))).toEqual({ status: "available" });
  });

  it("embedding-disabled videos are unavailable (player error 101)", async () => {
    stored(work("public"));
    vi.stubGlobal("fetch", fetchJson([item("public", false)]));
    expect(body(await getPlaybackStatus("aaaaaaaaaaa"))).toEqual({ status: "unavailable" });
  });

  it("unlisted videos are available", async () => {
    stored(work("unlisted"));
    vi.stubGlobal("fetch", fetchJson([item("unlisted", true)]));
    expect(body(await getPlaybackStatus("aaaaaaaaaaa"))).toEqual({ status: "available" });
  });

  it("a video missing from videos.list is unavailable", async () => {
    stored(work("public"));
    vi.stubGlobal("fetch", fetchJson([]));
    expect(body(await getPlaybackStatus("aaaaaaaaaaa"))).toEqual({ status: "unavailable" });
  });

  it("stored private works are private without calling YouTube", async () => {
    stored(work("private"));
    const fetchSpy = fetchJson([item("public", true)]);
    vi.stubGlobal("fetch", fetchSpy);
    expect(body(await getPlaybackStatus("aaaaaaaaaaa"))).toEqual({ status: "private" });
    expect(fetchSpy).not.toHaveBeenCalled();
  });

  it("stored deleted works are deleted without calling YouTube", async () => {
    stored(work("deleted"));
    const fetchSpy = fetchJson([item("public", true)]);
    vi.stubGlobal("fetch", fetchSpy);
    expect(body(await getPlaybackStatus("aaaaaaaaaaa"))).toEqual({ status: "deleted" });
    expect(fetchSpy).not.toHaveBeenCalled();
  });

  it("without an API key the status is unknown, never deleted", async () => {
    stored(work("public"));
    delete process.env.YOUTUBE_API_KEY;
    const fetchSpy = fetchJson([item("public", true)]);
    vi.stubGlobal("fetch", fetchSpy);
    expect(body(await getPlaybackStatus("aaaaaaaaaaa"))).toEqual({ status: "unknown" });
    expect(fetchSpy).not.toHaveBeenCalled();
  });
});
