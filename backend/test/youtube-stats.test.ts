import { afterEach, describe, expect, it, vi } from "vitest";
import { batchGetVideoStats } from "../src/lib/youtube";
import { DEFAULT_YOUTUBE_STATUS_CANARY_VIDEO_ID as CANARY } from "../src/lib/youtubeStatus";

afterEach(() => vi.unstubAllGlobals());
function mockResponses(stats: unknown, statuses: unknown) {
  const fetch = vi
    .fn()
    .mockResolvedValueOnce(Response.json(stats))
    .mockResolvedValueOnce(Response.json(statuses));
  vi.stubGlobal("fetch", fetch);
  return fetch;
}

describe("YouTube statistics and visibility", () => {
  it("uses the documented endpoint and reads privacy separately", async () => {
    const fetch = mockResponses(
      {
        items: [
          {
            id: "video",
            statistics: { viewCount: "42", likeCount: "3", commentCount: "5" },
          },
        ],
      },
      { items: [{ id: "video", status: { privacyStatus: "unlisted" } }] },
    );
    const result = await batchGetVideoStats(["video"], "test-key");
    const url = fetch.mock.calls[0][0] as URL;
    expect(url.pathname).toBe("/youtube/v3/videos:batchGetStats");
    expect(url.searchParams.get("part")).toBe("statistics");
    // 再生回数・高評価数・コメント数を同じ呼び出しで返す。
    expect(url.searchParams.get("fields")).toBe(
      "items(id,statistics/viewCount,statistics/likeCount,statistics/commentCount),summary",
    );
    expect((fetch.mock.calls[1][0] as URL).searchParams.get("part")).toBe(
      "status",
    );
    expect(result.get("video")).toEqual({
      id: "video",
      privacyStatus: "unlisted",
      viewCount: 42,
      likeCount: 3,
      commentCount: 5,
    });
  });

  it("does not turn a partial statistics failure into deletion or zero counts", async () => {
    mockResponses(
      { items: [], summary: { failedVideoIds: ["video"] } },
      { items: [{ id: "video", status: { privacyStatus: "public" } }] },
    );
    expect((await batchGetVideoStats(["video"], "key")).get("video")).toEqual({
      id: "video",
      privacyStatus: "public",
      viewCount: undefined,
      likeCount: undefined,
      commentCount: undefined,
    });
  });

  it("keeps an inaccessible video hidden without declaring it deleted", async () => {
    mockResponses({ items: [] }, { items: [] });
    expect(
      (await batchGetVideoStats(["video"], "key")).get("video")?.privacyStatus,
    ).toBe("unknown");
  });

  it("carries the reference video in the status call and flags a video missing from a trusted answer", async () => {
    const fetch = mockResponses(
      { items: [{ id: "kept0000001", statistics: { likeCount: "1" } }] },
      { items: [
        { id: "kept0000001", status: { privacyStatus: "public" } },
        { id: CANARY, status: { privacyStatus: "public" } },
      ] },
    );
    const result = await batchGetVideoStats(["kept0000001", "gone0000001"], "key");
    // The statistics call asks about the works only; the status call (still
    // 1 unit) adds the reference video.
    expect((fetch.mock.calls[0][0] as URL).searchParams.get("id")).toBe("kept0000001,gone0000001");
    expect((fetch.mock.calls[1][0] as URL).searchParams.get("id"))
      .toBe(`kept0000001,gone0000001,${CANARY}`);
    expect(result.get("gone0000001")).toEqual({ id: "gone0000001", privacyStatus: "unknown",
      missingFromTrustedAnswer: true });
    expect(result.get("kept0000001")?.missingFromTrustedAnswer).toBeUndefined();
    expect(result.has(CANARY)).toBe(false);
  });

  it("flags nothing when the answer lacks the reference video", async () => {
    mockResponses({ items: [] }, { items: [] });
    const stats = (await batchGetVideoStats(["gone0000001"], "key")).get("gone0000001");
    expect(stats).toEqual({ id: "gone0000001", privacyStatus: "unknown" });
    expect("missingFromTrustedAnswer" in stats!).toBe(false);
  });

  it("takes at most 49 videos a call", async () => {
    mockResponses({ items: [] }, { items: [] });
    const ids = Array.from({ length: 50 }, (_, i) => `v${String(i).padStart(10, "0")}`);
    await expect(batchGetVideoStats(ids, "key")).rejects.toThrow("49件以内");
  });

  it("rejects an unknown privacy response instead of treating it as public", async () => {
    mockResponses({ items: [] }, { items: [{ id: "video", status: {} }] });
    await expect(batchGetVideoStats(["video"], "key")).rejects.toThrow(
      "公開状態が不正",
    );
  });

  it("preserves previous values when counters are missing, negative or unsafe", async () => {
    mockResponses(
      {
        items: [
          {
            id: "video",
            statistics: {
              likeCount: "-1",
              commentCount: "9007199254740992",
            },
          },
        ],
      },
      { items: [{ id: "video", status: { privacyStatus: "public" } }] },
    );
    const stats = (await batchGetVideoStats(["video"], "key")).get("video");
    expect(stats?.likeCount).toBeUndefined();
    expect(stats?.commentCount).toBeUndefined();
  });
});
