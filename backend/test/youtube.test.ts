import { afterEach, describe, expect, it, vi } from "vitest";
import {
  getVideoSnippet,
  verifyVideoOwnership,
  type YoutubeVideoSnippet,
} from "../src/lib/youtube";

function snippet(
  overrides: Partial<YoutubeVideoSnippet> = {},
): YoutubeVideoSnippet {
  return {
    id: "video1",
    channelId: "channelA",
    publishedAt: new Date().toISOString(),
    title: "テスト動画",
    thumbnailUrl: "https://example.com/thumb.jpg",
    privacyStatus: "public",
    madeForKids: false,
    ageRestricted: false,
    ...overrides,
  };
}

describe("getVideoSnippet（キッズ向け判定）", () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  const videoListReply = (madeForKids?: boolean, ytRating?: string) =>
    vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({
        items: [
          {
            id: "video1",
            snippet: {
              channelId: "channelA",
              publishedAt: "2026-09-01T00:00:00Z",
              title: "テスト動画",
              thumbnails: { high: { url: "https://example.com/thumb.jpg" } },
            },
            status: {
              privacyStatus: "public",
              ...(madeForKids === undefined ? {} : { madeForKids }),
            },
            ...(ytRating === undefined
              ? {}
              : { contentDetails: { contentRating: { ytRating } } }),
            statistics: { viewCount: "10", likeCount: "1", commentCount: "0" },
          },
        ],
      }),
    });

  it("reads status.madeForKids from the same videos.list call (no extra quota)", async () => {
    const fetchSpy = videoListReply(true);
    vi.stubGlobal("fetch", fetchSpy);
    const snippet = await getVideoSnippet("video1", "token");
    expect(snippet?.madeForKids).toBe(true);
    const url = fetchSpy.mock.calls[0][0] as URL;
    expect(url.searchParams.get("part")).toBe("snippet,status,statistics,contentDetails");
    expect(fetchSpy).toHaveBeenCalledTimes(1);
  });

  it("reports false when YouTube does not mark the video as made for kids", async () => {
    vi.stubGlobal("fetch", videoListReply(false));
    const snippet = await getVideoSnippet("video1", "token");
    expect(snippet?.madeForKids).toBe(false);
  });

  it("reports false when the field is absent (older API replies)", async () => {
    vi.stubGlobal("fetch", videoListReply(undefined));
    const snippet = await getVideoSnippet("video1", "token");
    expect(snippet?.madeForKids).toBe(false);
  });

  it("reads the age restriction from contentDetails in the same videos.list call (no extra quota)", async () => {
    const fetchSpy = videoListReply(false, "ytAgeRestricted");
    vi.stubGlobal("fetch", fetchSpy);
    const snippet = await getVideoSnippet("video1", "token");
    expect(snippet?.ageRestricted).toBe(true);
    const url = fetchSpy.mock.calls[0][0] as URL;
    expect(url.searchParams.get("part")).toContain("contentDetails");
    expect(fetchSpy).toHaveBeenCalledTimes(1);
  });

  it("reports false when the video is not age-restricted", async () => {
    vi.stubGlobal("fetch", videoListReply(false, "ytAgeNone"));
    const snippet = await getVideoSnippet("video1", "token");
    expect(snippet?.ageRestricted).toBe(false);
  });

  it("reports false when contentDetails is absent (older API replies)", async () => {
    vi.stubGlobal("fetch", videoListReply(false));
    const snippet = await getVideoSnippet("video1", "token");
    expect(snippet?.ageRestricted).toBe(false);
  });
});

describe("verifyVideoOwnership（6章：videoId所有者検証）", () => {
  it("連携済みチャンネルIDと一致し、直近に投稿された動画は許可する", () => {
    const now = new Date("2026-01-01T00:00:00Z");
    const result = verifyVideoOwnership(
      snippet({ publishedAt: new Date(now.getTime() - 60_000).toISOString() }),
      "channelA",
      now,
    );
    expect(result.ok).toBe(true);
  });

  it("連携済みチャンネルIDと異なる場合は拒否する（他人の動画IDの持ち込み防止）", () => {
    const result = verifyVideoOwnership(
      snippet({ channelId: "channelB" }),
      "channelA",
    );
    expect(result).toEqual({
      ok: false,
      reason: expect.stringContaining("チャンネルの投稿ではありません"),
    });
  });

  it("投稿から時間が経ちすぎている場合は拒否する（過去動画の使い回し防止）", () => {
    const now = new Date("2026-01-01T00:00:00Z");
    const oldPublishedAt = new Date(
      now.getTime() - 60 * 60 * 1000,
    ).toISOString(); // 1時間前
    const result = verifyVideoOwnership(
      snippet({ publishedAt: oldPublishedAt }),
      "channelA",
      now,
    );
    expect(result).toEqual({
      ok: false,
      reason: expect.stringContaining("投稿直後の動画ではない"),
      code: "VIDEO_NOT_RECENT",
    });
  });

  it("未来の日時（時計ズレ等の異常値）は拒否する", () => {
    const now = new Date("2026-01-01T00:00:00Z");
    const futurePublishedAt = new Date(now.getTime() + 60_000).toISOString();
    const result = verifyVideoOwnership(
      snippet({ publishedAt: futurePublishedAt }),
      "channelA",
      now,
    );
    expect(result.ok).toBe(false);
    // Not "too old": a clock disagreement is not a reason to close the
    // registration for good.
    expect(result).not.toHaveProperty("code");
  });

  it("maxAgeMinutesちょうどの境界では許可する", () => {
    const now = new Date("2026-01-01T00:00:00Z");
    const publishedAt = new Date(now.getTime() - 15 * 60 * 1000).toISOString();
    const result = verifyVideoOwnership(
      snippet({ publishedAt }),
      "channelA",
      now,
      15,
    );
    expect(result.ok).toBe(true);
  });
});
