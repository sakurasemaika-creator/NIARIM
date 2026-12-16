import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import type { WorkItem } from "../src/lib/types";
const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
import {
  clearPlaybackStatusCacheForTest, getPlaybackStatus,
} from "../src/api/routes/worksPlaybackStatus";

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
    clearPlaybackStatusCacheForTest();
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

const DAY_MS = 24 * 60 * 60 * 1000;
const daysAgo = (days: number) =>
  new Date(Date.now() - days * DAY_MS).toISOString();

function makeWork(overrides: Partial<WorkItem> = {}): WorkItem {
  return {
    itemType: "WORK",
    pk: "WORK#abcdefghijk",
    sk: "META",
    workId: "abcdefghijk",
    youtubeVideoId: "abcdefghijk",
    authorId: "Nauthor",
    youtubeChannelId: "channel",
    channelName: "Channel",
    channelAvatarUrl: "",
    channelInfoCachedAt: "2026-09-01T00:00:00Z",
    title: "Work",
    postedAt: "2026-09-01T00:00:00Z",
    createdAt: "2026-09-01T00:00:00Z",
    youtubeUrl: "",
    thumbnailUrl: "",
    viewCount: 100,
    likeCount: 5,
    commentCount: 2,
    lastFetchedAt: daysAgo(10),
    bookmarkCount: 4,
    repostCount: 0,
    isNiarimPublished: true,
    youtubePrivacyStatus: "public",
    isShort: false,
    tags: [],
    lockedTags: [],
    gsi3AllPk: "AUTHOR#Nauthor",
    gsi3AllSk: "2026-09-01T00:00:00Z",
    ...overrides,
  };
}

let currentWork: WorkItem = makeWork();
let fetchMock: ReturnType<typeof vi.fn>;

function mockYoutube(item: unknown) {
  fetchMock.mockResolvedValueOnce(Response.json({ items: [item] }));
}

beforeEach(() => {
  send.mockReset();
  clearPlaybackStatusCacheForTest();
  process.env.TABLE_NAME = "test-table";
  process.env.YOUTUBE_API_KEY = "test-key";
  fetchMock = vi.fn();
  vi.stubGlobal("fetch", fetchMock);
  send.mockImplementation(async (c) => {
    if (c instanceof GetCommand) return { Item: currentWork };
    return {};
  });
});

afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

const updates = () =>
  send.mock.calls
    .map(([c]) => c)
    .filter((c) => c instanceof UpdateCommand);

describe("playback-status on-open statistics refresh", () => {
  it("requests status and statistics in one call and saves the counts", async () => {
    currentWork = makeWork();
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public" },
      statistics: { viewCount: "42", likeCount: "9", commentCount: "4" },
    });
    const res = await getPlaybackStatus("abcdefghijk");
    expect((res as { body: string }).body).toContain("available");
    const url = fetchMock.mock.calls[0][0] as URL;
    expect(url.searchParams.get("part")).toBe("status,statistics,contentDetails");
    expect(updates()).toHaveLength(1);
    expect(updates()[0].input.ExpressionAttributeValues).toMatchObject({
      ":views": 42,
      ":likes": 9,
      ":comments": 4,
    });
    expect(updates()[0].input.UpdateExpression).toContain("lastFetchedAt = :observedAt");
  });

  it("does not write when the video has no observable statistics", async () => {
    currentWork = makeWork();
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public" },
    });
    const res = await getPlaybackStatus("abcdefghijk");
    expect((res as { body: string }).body).toContain("available");
    expect(updates()).toHaveLength(0);
  });

  it("does not write when the counts are unchanged and recently refreshed", async () => {
    currentWork = makeWork({ lastFetchedAt: new Date().toISOString() });
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public" },
      statistics: { viewCount: "100", likeCount: "5", commentCount: "2" },
    });
    await getPlaybackStatus("abcdefghijk");
    expect(updates()).toHaveLength(0);
  });

  it("restores counts deleted as expired when the work is opened", async () => {
    currentWork = makeWork({
      viewCount: undefined,
      likeCount: undefined,
      commentCount: undefined,
      lastFetchedAt: daysAgo(30),
    });
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public" },
      statistics: { viewCount: "42", likeCount: "9", commentCount: "4" },
    });
    await getPlaybackStatus("abcdefghijk");
    expect(updates()).toHaveLength(1);
    expect(updates()[0].input.ExpressionAttributeValues).toMatchObject({
      ":views": 42,
      ":likes": 9,
      ":comments": 4,
    });
  });

  it("returns the freshly observed counts so the screen updates at once", async () => {
    currentWork = makeWork({
      viewCount: undefined,
      likeCount: undefined,
      commentCount: undefined,
      lastFetchedAt: daysAgo(10),
    });
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public" },
      statistics: { viewCount: "42", likeCount: "9", commentCount: "4" },
    });
    const res = await getPlaybackStatus("abcdefghijk");
    const body = JSON.parse((res as { body: string }).body) as Record<
      string,
      unknown
    >;
    expect(body["status"]).toBe("available");
    expect(body["viewCount"]).toBe(42);
    expect(body["likeCount"]).toBe(9);
    expect(body["commentCount"]).toBe(4);
  });

  it("omits counts from the response when YouTube returns no statistics", async () => {
    currentWork = makeWork();
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public" },
    });
    const res = await getPlaybackStatus("abcdefghijk");
    const body = JSON.parse((res as { body: string }).body) as Record<
      string,
      unknown
    >;
    expect(body["status"]).toBe("available");
    // 画面は前回の数を表示したままにし、一度も取れていないときだけ
    // 「取得中」になる。
    expect("likeCount" in body).toBe(false);
    expect("commentCount" in body).toBe(false);
  });

  it("returns youtubeMadeForKids when YouTube reports the video as made for kids", async () => {
    currentWork = makeWork();
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public", madeForKids: true },
      statistics: { viewCount: "42", likeCount: "9", commentCount: "4" },
    });
    const res = await getPlaybackStatus("abcdefghijk");
    const body = JSON.parse((res as { body: string }).body) as Record<
      string,
      unknown
    >;
    expect(body["status"]).toBe("available");
    expect(body["youtubeMadeForKids"]).toBe(true);
  });

  it("omits youtubeMadeForKids from the response when the video is not made for kids", async () => {
    currentWork = makeWork();
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public", madeForKids: false },
      statistics: { viewCount: "42", likeCount: "9", commentCount: "4" },
    });
    const res = await getPlaybackStatus("abcdefghijk");
    const body = JSON.parse((res as { body: string }).body) as Record<
      string,
      unknown
    >;
    expect(body["status"]).toBe("available");
    expect("youtubeMadeForKids" in body).toBe(false);
  });

  it("writes the flag when YouTube reclassifies the video, even when the counts are unchanged", async () => {
    currentWork = makeWork({
      lastFetchedAt: new Date().toISOString(),
      youtubeMadeForKids: false,
    });
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public", madeForKids: true },
      statistics: { viewCount: "100", likeCount: "5", commentCount: "2" },
    });
    const res = await getPlaybackStatus("abcdefghijk");
    const body = JSON.parse((res as { body: string }).body) as Record<
      string,
      unknown
    >;
    expect(body["youtubeMadeForKids"]).toBe(true);
    expect(updates()).toHaveLength(1);
    expect(updates()[0].input.ExpressionAttributeValues).toMatchObject({
      ":kids": true,
    });
    expect(updates()[0].input.UpdateExpression).toContain(
      "youtubeMadeForKids = :kids",
    );
  });

  it("does not save counts for an unavailable video", async () => {
    currentWork = makeWork();
    mockYoutube({ id: "other-video" });
    const res = await getPlaybackStatus("abcdefghijk");
    expect((res as { body: string }).body).toContain("unavailable");
    expect(updates()).toHaveLength(0);
  });

  it("returns youtubeAgeRestricted when YouTube reports the video as age-restricted (and keeps it available)", async () => {
    // A video YouTube restricted after it was posted stays in the plaza.
    // The embedded player refuses it, so the app shows a "Watch on
    // YouTube" button instead; the playback status stays "available".
    currentWork = makeWork();
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public" },
      contentDetails: { contentRating: { ytRating: "ytAgeRestricted" } },
      statistics: { viewCount: "42", likeCount: "9", commentCount: "4" },
    });
    const res = await getPlaybackStatus("abcdefghijk");
    const body = JSON.parse((res as { body: string }).body) as Record<
      string,
      unknown
    >;
    expect(body["status"]).toBe("available");
    expect(body["youtubeAgeRestricted"]).toBe(true);
  });

  it("omits youtubeAgeRestricted from the response when the video is not age-restricted", async () => {
    currentWork = makeWork();
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public" },
      statistics: { viewCount: "42", likeCount: "9", commentCount: "4" },
    });
    const res = await getPlaybackStatus("abcdefghijk");
    const body = JSON.parse((res as { body: string }).body) as Record<
      string,
      unknown
    >;
    expect(body["status"]).toBe("available");
    expect("youtubeAgeRestricted" in body).toBe(false);
  });

  it("writes the flag when YouTube applies the restriction after posting, even when the counts are unchanged", async () => {
    currentWork = makeWork({
      lastFetchedAt: new Date().toISOString(),
      youtubeAgeRestricted: false,
    });
    mockYoutube({
      id: "abcdefghijk",
      status: { privacyStatus: "public" },
      contentDetails: { contentRating: { ytRating: "ytAgeRestricted" } },
      statistics: { viewCount: "100", likeCount: "5", commentCount: "2" },
    });
    const res = await getPlaybackStatus("abcdefghijk");
    const body = JSON.parse((res as { body: string }).body) as Record<
      string,
      unknown
    >;
    expect(body["youtubeAgeRestricted"]).toBe(true);
    expect(updates()).toHaveLength(1);
    expect(updates()[0].input.ExpressionAttributeValues).toMatchObject({
      ":ageRestricted": true,
    });
    expect(updates()[0].input.UpdateExpression).toContain(
      "youtubeAgeRestricted = :ageRestricted",
    );
  });

  it("does not save counts when the YouTube call fails", async () => {
    currentWork = makeWork();
    fetchMock.mockRejectedValueOnce(new Error("network down"));
    const res = await getPlaybackStatus("abcdefghijk");
    expect((res as { body: string }).body).toContain("unknown");
    expect(updates()).toHaveLength(0);
  });
});

describe("playback-status on-open writes", () => {
  const minutesAgo = (minutes: number) => new Date(Date.now() - minutes * 60_000).toISOString();
  // Only the work's own writes (the quota budget also writes now and then).
  const updates = () =>
    send.mock.calls
      .map(([c]) => c)
      .filter((c) => c instanceof UpdateCommand && String(c.input.Key?.pk).startsWith("WORK#"));
  const answer = (statistics: Record<string, string>) => mockYoutube({
    id: "abcdefghijk",
    status: { privacyStatus: "public" },
    statistics,
  });

  it("saves changed counts immediately even when the previous save was only minutes ago", async () => {
    currentWork = makeWork({ lastFetchedAt: minutesAgo(3) });
    answer({ viewCount: "101", likeCount: "5", commentCount: "2" });
    const res = await getPlaybackStatus("abcdefghijk");
    expect(body(res).viewCount).toBe(101);
    expect(updates()).toHaveLength(1);
    expect(updates()[0].input.ExpressionAttributeValues).toMatchObject({ ":views": 101 });
    expect(updates()[0].input.ExpressionAttributeValues).not.toHaveProperty(":likes");
    expect(updates()[0].input.ExpressionAttributeValues).not.toHaveProperty(":comments");
    expect(updates()[0].input.ConditionExpression).toContain(
      "lastFetchedAt <= :observedAt",
    );
  });

  it("does not write for counts YouTube does not return (hidden likes, no view count)", async () => {
    // Stored without a like count because the owner hides likes; YouTube
    // keeps leaving it out. This used to write on every open.
    currentWork = makeWork({ likeCount: undefined, viewCount: undefined, lastFetchedAt: minutesAgo(1) });
    answer({ commentCount: "2" });
    await getPlaybackStatus("abcdefghijk");
    expect(updates()).toHaveLength(0);
  });

  it("still fills a count YouTube returns that is not stored, at once", async () => {
    currentWork = makeWork({ likeCount: undefined, lastFetchedAt: minutesAgo(1) });
    answer({ viewCount: "100", likeCount: "7", commentCount: "2" });
    await getPlaybackStatus("abcdefghijk");
    expect(updates()).toHaveLength(1);
    expect(updates()[0].input.ExpressionAttributeValues).toMatchObject({ ":likes": 7 });
  });

  it("still refreshes the clock once a day when nothing changed", async () => {
    currentWork = makeWork({ lastFetchedAt: daysAgo(1.01) });
    answer({ viewCount: "100", likeCount: "5", commentCount: "2" });
    await getPlaybackStatus("abcdefghijk");
    expect(updates()).toHaveLength(1);
    expect(updates()[0].input.UpdateExpression).toContain("lastFetchedAt = :observedAt");
    expect(updates()[0].input.UpdateExpression).not.toContain("viewCount =");
    expect(updates()[0].input.UpdateExpression).not.toContain("likeCount =");
    expect(updates()[0].input.UpdateExpression).not.toContain("commentCount =");
  });

  it("writes only if no other instance wrote since the work was read", async () => {
    const seen = daysAgo(2);
    currentWork = makeWork({ lastFetchedAt: seen });
    answer({ viewCount: "150", likeCount: "5", commentCount: "2" });
    await getPlaybackStatus("abcdefghijk");
    expect(updates()[0].input.ConditionExpression).toContain(
      "lastFetchedAt <= :observedAt",
    );
    expect(Date.parse(updates()[0].input.ExpressionAttributeValues[":observedAt"] as string))
      .toBeGreaterThan(Date.parse(seen));
  });

  it("does not let a five-minute cached answer overwrite newer stored counts", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    const start = new Date("2026-12-15T00:00:00.000Z");
    vi.setSystemTime(start);
    currentWork = makeWork({
      viewCount: 100,
      lastFetchedAt: new Date(start.getTime() - 60_000).toISOString(),
    });
    // Populate this Lambda's cache with the older observation.
    answer({ viewCount: "100", likeCount: "5", commentCount: "2" });
    await getPlaybackStatus("abcdefghijk");
    expect(updates()).toHaveLength(0);

    // Simulate another Lambda saving a later observation while this one still
    // has the five-minute cache.
    vi.setSystemTime(new Date(start.getTime() + 60_000));
    currentWork = makeWork({
      viewCount: 105,
      lastFetchedAt: new Date(start.getTime() + 30_000).toISOString(),
    });
    const res = await getPlaybackStatus("abcdefghijk");
    expect(updates()).toHaveLength(0);
    expect(body(res).viewCount).toBe(105);
  });

  it("ignores a write another instance won (the condition failed)", async () => {
    currentWork = makeWork({ lastFetchedAt: daysAgo(2) });
    send.mockImplementation(async (c) => {
      if (c instanceof GetCommand) return { Item: currentWork };
      if (c instanceof UpdateCommand) {
        throw Object.assign(new Error("conditional"), { name: "ConditionalCheckFailedException" });
      }
      return {};
    });
    answer({ viewCount: "150", likeCount: "5", commentCount: "2" });
    const res = await getPlaybackStatus("abcdefghijk");
    expect(body(res)).toMatchObject({ status: "available", viewCount: 150 });
  });
});
