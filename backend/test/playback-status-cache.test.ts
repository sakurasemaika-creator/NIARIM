// Opening a work is anonymous, so its YouTube check is kept per video for a
// few minutes instead of spending one quota unit on every open.
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { GetCommand } from "@aws-sdk/lib-dynamodb";
const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
import {
  PLAYBACK_STATUS_CACHE_MS,
  clearPlaybackStatusCacheForTest,
  getPlaybackStatus,
} from "../src/api/routes/worksPlaybackStatus";

const status = async (id: string) => JSON.parse((await getPlaybackStatus(id)).body ?? "{}").status;
const works = new Map<string, Record<string, unknown>>();
const youtube = new Map<string, string>();
let fetchMock: ReturnType<typeof vi.fn>;

function addWork(id: string, overrides: Record<string, unknown> = {}) {
  works.set(id, {
    pk: `WORK#${id}`, sk: "META", itemType: "WORK", workId: id, authorId: "author",
    youtubeVideoId: id, youtubePrivacyStatus: "public", isNiarimPublished: true,
    moderationHidden: false, viewCount: 1, likeCount: 1, commentCount: 1,
    lastFetchedAt: new Date().toISOString(), ...overrides,
  });
  youtube.set(id, "public");
}

beforeEach(() => {
  clearPlaybackStatusCacheForTest();
  works.clear();
  youtube.clear();
  process.env.TABLE_NAME = "test";
  process.env.YOUTUBE_API_KEY = "test-key";
  send.mockReset();
  send.mockImplementation(async (command: unknown) => {
    if (command instanceof GetCommand) {
      const id = String((command.input.Key as { pk: string }).pk).replace("WORK#", "");
      return { Item: works.get(id) };
    }
    return {};
  });
  fetchMock = vi.fn(async (url: string | URL) => {
    const ids = new URL(String(url)).searchParams.get("id")?.split(",") ?? [];
    const items = ids.filter((id) => youtube.has(id)).map((id) => ({
      id, status: { privacyStatus: youtube.get(id), embeddable: true },
      statistics: { viewCount: "1", likeCount: "1", commentCount: "1" },
    }));
    return { ok: true, json: async () => ({ items }) };
  });
  vi.stubGlobal("fetch", fetchMock);
});

afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

it("opening the same video again within five minutes asks YouTube only once", async () => {
  addWork("aaaaaaaaaaa");
  addWork("bbbbbbbbbbb");
  for (let i = 0; i < 20; i++) expect(await status("aaaaaaaaaaa")).toBe("available");
  expect(fetchMock).toHaveBeenCalledTimes(1);
  // Another video is its own entry.
  expect(await status("bbbbbbbbbbb")).toBe("available");
  expect(fetchMock).toHaveBeenCalledTimes(2);
});

it("opens arriving while the request is out share it", async () => {
  addWork("aaaaaaaaaaa");
  const answers = await Promise.all(Array.from({ length: 10 }, () => status("aaaaaaaaaaa")));
  expect(answers).toEqual(Array(10).fill("available"));
  expect(fetchMock).toHaveBeenCalledTimes(1);
});

it("after five minutes the next open asks YouTube again and sees the change", async () => {
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(new Date("2026-12-04T00:00:00Z"));
  addWork("aaaaaaaaaaa", { createdAt: "2026-12-01T00:00:00Z" });
  expect(await status("aaaaaaaaaaa")).toBe("available");
  youtube.set("aaaaaaaaaaa", "private");
  vi.setSystemTime(Date.now() + PLAYBACK_STATUS_CACHE_MS - 1_000);
  expect(await status("aaaaaaaaaaa")).toBe("available");
  expect(fetchMock).toHaveBeenCalledTimes(1);
  vi.setSystemTime(Date.now() + 2_000);
  expect(await status("aaaaaaaaaaa")).toBe("private");
  expect(fetchMock).toHaveBeenCalledTimes(2);
});

it("a clock that steps back does not keep an answer longer", async () => {
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(new Date("2026-12-04T12:00:00Z"));
  addWork("aaaaaaaaaaa");
  expect(await status("aaaaaaaaaaa")).toBe("available");
  vi.setSystemTime(new Date("2026-12-04T11:00:00Z"));
  expect(await status("aaaaaaaaaaa")).toBe("available");
  expect(fetchMock).toHaveBeenCalledTimes(2);
});

it("a failed request is not kept: the next open asks again", async () => {
  addWork("aaaaaaaaaaa");
  fetchMock.mockImplementationOnce(async () => { throw new Error("network"); });
  expect(await status("aaaaaaaaaaa")).toBe("unknown");
  expect(await status("aaaaaaaaaaa")).toBe("available");
  expect(fetchMock).toHaveBeenCalledTimes(2);
});

it("changes made in NIARIM apply at once: the table is read before the cache", async () => {
  addWork("aaaaaaaaaaa");
  expect(await status("aaaaaaaaaaa")).toBe("available");
  works.set("aaaaaaaaaaa", { ...works.get("aaaaaaaaaaa"), isNiarimPublished: false });
  expect(await status("aaaaaaaaaaa")).toBe("private");
  works.set("aaaaaaaaaaa", { ...works.get("aaaaaaaaaaa"), isNiarimPublished: true, moderationHidden: true });
  expect(await status("aaaaaaaaaaa")).toBe("private");
  expect(fetchMock).toHaveBeenCalledTimes(1);
});
