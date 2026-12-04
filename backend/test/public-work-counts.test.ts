import { describe, expect, it } from "vitest";
import type { WorkItem } from "../src/lib/types";
import type { WorkWithProjectMetadata } from "../src/lib/workProjectMetadata";
import { toPublicWork } from "../src/api/routes/_publicWork";

function makeWork(overrides: Partial<WorkItem> = {}): WorkWithProjectMetadata {
  const work: WorkItem = {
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
    lastFetchedAt: "2026-09-01T00:00:00Z",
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
  return work;
}

describe("toPublicWork view/like/comment counts", () => {
  it("includes viewCount, likeCount and commentCount when present", () => {
    const out = toPublicWork(
      makeWork({ viewCount: 100, likeCount: 5, commentCount: 2 }),
    );
    expect(out.viewCount).toBe(100);
    expect(out.likeCount).toBe(5);
    expect(out.commentCount).toBe(2);
  });

  it("includes the keys when the counts are 0 (0 is not absence)", () => {
    const out = toPublicWork(
      makeWork({ viewCount: 0, likeCount: 0, commentCount: 0 }),
    );
    expect("viewCount" in out).toBe(true);
    expect("likeCount" in out).toBe(true);
    expect("commentCount" in out).toBe(true);
    expect(out.viewCount).toBe(0);
    expect(out.likeCount).toBe(0);
    expect(out.commentCount).toBe(0);
  });

  it("omits the keys when the attributes were force-deleted (expired)", () => {
    const work = makeWork();
    delete work.viewCount;
    delete work.likeCount;
    delete work.commentCount;
    const out = toPublicWork(work);
    expect("viewCount" in out).toBe(false);
    expect("likeCount" in out).toBe(false);
    expect("commentCount" in out).toBe(false);
  });

  it("omits only the missing key when one count is expired", () => {
    const work = makeWork({ viewCount: 100, likeCount: 7 });
    delete work.commentCount;
    const out = toPublicWork(work);
    expect(out.viewCount).toBe(100);
    expect(out.likeCount).toBe(7);
    expect("commentCount" in out).toBe(false);
  });
});

describe("toPublicWork made-for-kids flag", () => {
  it("exposes youtubeMadeForKids when YouTube reported the video as made for kids", () => {
    const out = toPublicWork(makeWork({ youtubeMadeForKids: true }));
    expect(out.youtubeMadeForKids).toBe(true);
  });

  it("exposes false when the flag was never saved (works registered before it existed)", () => {
    const work = makeWork();
    delete work.youtubeMadeForKids;
    const out = toPublicWork(work);
    expect(out.youtubeMadeForKids).toBe(false);
  });
});
