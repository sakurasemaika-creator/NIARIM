import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { PutCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({ niarimUserId: "Nauthor" })),
  getUser: vi.fn(async () => ({
    niarimUserId: "Nauthor",
    membershipTier: "free",
    youtubeChannelId: "channel",
  })),
  cacheChannelInfo: vi.fn(async () => {}),
}));
vi.mock("../src/lib/quota", () => ({
  reservePostQuota: vi.fn(async () => ({
    day: "20261130",
    resetsAt: new Date("2026-12-01T08:00:00.000Z"),
  })),
  releasePostQuota: vi.fn(async () => {}),
}));
vi.mock("../src/lib/youtube", () => ({
  getOwnChannelInfo: vi.fn(async () => ({
    channelId: "channel",
    channelName: "Channel",
    channelAvatarUrl: "",
  })),
  getVideoSnippet: vi.fn(async () => ({
    id: "abcdefghijk",
    channelId: "channel",
    publishedAt: "2026-09-01T00:00:00Z",
    title: "Work",
    thumbnailUrl: "",
    privacyStatus: "public",
  })),
  verifyVideoOwnership: vi.fn(() => ({ ok: true })),
}));
import { createWork } from "../src/api/routes/worksCreate";
import { getOwnChannelInfo, getVideoSnippet } from "../src/lib/youtube";

const source = readFileSync(
  resolve(__dirname, "../src/api/routes/worksCreate.ts"),
  "utf8",
);

describe("work registration idempotency contract", () => {
  it("treats the YouTube video id as the NIARIM work idempotency key", () => {
    expect(source).toContain("workId: body.youtubeVideoId");
    expect(source).toContain("youtubeVideoId: body.youtubeVideoId");
    expect(source).toContain("Key: Keys.work(body.youtubeVideoId)");
  });

  it("returns an existing work unchanged for a duplicate POST by the same author", () => {
    expect(source).toContain("if (existing) {");
    expect(source).toContain("existing.authorId !== auth.niarimUserId");
    expect(source).toContain(
      "return created({ work: await withAuthor(toPublicWork(existing)) })",
    );
    expect(source).not.toContain("new UpdateCommand");
  });

  it("does not reserve post quota before the duplicate-POST early return", () => {
    const duplicateReturn = source.indexOf(
      "return created({ work: await withAuthor(toPublicWork(existing)) })",
    );
    const quotaReservation = source.indexOf("await reservePostQuota");
    expect(duplicateReturn).toBeGreaterThan(-1);
    expect(quotaReservation).toBeGreaterThan(duplicateReturn);
  });

  it("applies the recent-upload ownership check only to a new work", () => {
    const duplicateReturn = source.indexOf(
      "return created({ work: await withAuthor(toPublicWork(existing)) })",
    );
    const ownershipCheck = source.indexOf("const verification = ");
    expect(ownershipCheck).toBeGreaterThan(duplicateReturn);
  });

  it("keeps publish-state changes outside POST /works", () => {
    expect(source).not.toContain("existing.isNiarimPublished");
    expect(source).not.toContain("hasPublicIndexes");
    expect(source).not.toContain("new UpdateCommand");
  });

  it("protects first registration from concurrent overwrite", () => {
    expect(source).toContain('ConditionExpression: "attribute_not_exists(pk)"');
    expect(source).toContain("ConditionalCheckFailedException");
    expect(source).toContain('"VIDEO_REGISTRATION_CONFLICT"');
  });

  it("never revives a deleted work id", () => {
    expect(source).toContain('existingRaw?.itemType === "WORK_TOMBSTONE"');
    expect(source).toContain('"WORK_DELETED"');
  });
});

describe("work registration AI image/video disclosure", () => {
  const post = (extra: object) =>
    createWork({
      headers: {},
      body: JSON.stringify({
        youtubeVideoId: "abcdefghijk",
        youtubeAccessToken: "token",
        ...extra,
      }),
    } as APIGatewayProxyEventV2);
  // The statistics sweep's marker (lib/statsDue.ts) is put before the work,
  // and the following feed's change (lib/feedChanges.ts) after it.
  const workPuts = () =>
    send.mock.calls
      .map(([c]) => c)
      .filter((c) => c instanceof PutCommand &&
        c.input.Item?.itemType !== "STATS_DUE" && c.input.Item?.itemType !== "FEED_CHANGE") as PutCommand[];
  const storedWork = () => workPuts().map((c) => c.input.Item)[0];

  beforeEach(() => {
    send.mockReset();
    send.mockResolvedValue({});
    process.env.TABLE_NAME = "test-table";
  });

  it("reuses the linked channel on subsequent posts without channels.list", async () => {
    vi.mocked(getOwnChannelInfo).mockClear();
    const result = await post({});
    expect(result.statusCode).toBe(201);
    expect(getOwnChannelInfo).not.toHaveBeenCalled();
  });

  it("stores the uploader's NIARIM title and description in separate items", async () => {
    const result = await post({
      title: "My animation", description: "This was hand drawn",
    });
    expect(result.statusCode).toBe(201);
    const puts = workPuts();
    expect(puts).toHaveLength(2);
    expect(puts[0].input.Item?.title).toBe("My animation");
    expect(puts[0].input.Item?.description).toBeUndefined();
    expect(puts[1].input.Item).toMatchObject({
      pk: "WORK#abcdefghijk", sk: "DETAIL",
      itemType: "WORK_DETAIL", description: "This was hand drawn",
      authorId: "Nauthor",
    });
    expect(puts[1].input.Item?.gsi2pk).toBeUndefined();
  });

  it("puts the statistics sweep's marker before the work", async () => {
    const result = await post({});
    expect(result.statusCode).toBe(201);
    const puts = send.mock.calls.map(([c]) => c)
      .filter((c) => c instanceof PutCommand) as PutCommand[];
    const marker = puts.findIndex((c) => c.input.Item?.itemType === "STATS_DUE");
    const work = puts.findIndex((c) => c.input.Item?.itemType === "WORK");
    expect(marker).toBeGreaterThanOrEqual(0);
    expect(marker).toBeLessThan(work);
    expect(puts[marker].input.Item).toMatchObject({ pk: "STATS_DUE", workId: "abcdefghijk" });
    expect(typeof puts[marker].input.Item?.deadline).toBe("number");
  });

  it("stores the flag as false when the poster omits it", async () => {
    const result = await post({});
    expect(result.statusCode).toBe(201);
    expect(storedWork()?.containsGenerativeAiImageOrVideo).toBe(false);
    expect(
      JSON.parse(result.body ?? "{}").work.containsGenerativeAiImageOrVideo,
    ).toBe(false);
  });

  it("stores the flag when the poster declares AI images or video", async () => {
    const result = await post({ containsGenerativeAiImageOrVideo: true });
    expect(result.statusCode).toBe(201);
    expect(storedWork()?.containsGenerativeAiImageOrVideo).toBe(true);
    expect(
      JSON.parse(result.body ?? "{}").work.containsGenerativeAiImageOrVideo,
    ).toBe(true);
  });

  it("does not initialize view/like/comment counts when no statistics are returned", async () => {
    const result = await post({});
    expect(result.statusCode).toBe(201);
    // 投稿時の videos.list が統計を返さなかったときは、数を 0 で初期化
    // せず無しのままにする。取れた結果が 0 と区別がつかなくなるため。
    // 開くときの更新か 29 日掃引で後から値が入る。
    expect(storedWork()?.viewCount).toBeUndefined();
    expect(storedWork()?.likeCount).toBeUndefined();
    expect(storedWork()?.commentCount).toBeUndefined();
    const body = JSON.parse(result.body ?? "{}").work as Record<string, unknown>;
    expect("viewCount" in body).toBe(false);
    expect("likeCount" in body).toBe(false);
    expect("commentCount" in body).toBe(false);
  });

  it("saves view/like/comment counts fetched at posting time", async () => {
    vi.mocked(getVideoSnippet).mockResolvedValueOnce({
      id: "abcdefghijk",
      channelId: "channel",
      publishedAt: "2026-09-01T00:00:00Z",
      title: "Work",
      thumbnailUrl: "",
      privacyStatus: "public",
      madeForKids: true,
      ageRestricted: false,
      viewCount: 250,
      likeCount: 12,
      commentCount: 3,
    });
    const result = await post({});
    expect(result.statusCode).toBe(201);
    expect(storedWork()?.viewCount).toBe(250);
    expect(storedWork()?.likeCount).toBe(12);
    expect(storedWork()?.commentCount).toBe(3);
    expect(storedWork()?.youtubeMadeForKids).toBe(true);
    const body = JSON.parse(result.body ?? "{}").work as Record<
      string,
      unknown
    >;
    expect(body["viewCount"]).toBe(250);
    expect(body["likeCount"]).toBe(12);
    expect(body["commentCount"]).toBe(3);
    expect(body["youtubeMadeForKids"]).toBe(true);
  });

  it("still posts when the statistics are not returned", async () => {
    vi.mocked(getVideoSnippet).mockResolvedValueOnce({
      id: "abcdefghijk",
      channelId: "channel",
      publishedAt: "2026-09-01T00:00:00Z",
      title: "Work",
      thumbnailUrl: "",
      privacyStatus: "public",
      madeForKids: false,
      ageRestricted: false,
    });
    const result = await post({});
    expect(result.statusCode).toBe(201);
    expect(storedWork()?.viewCount).toBeUndefined();
    expect(storedWork()?.likeCount).toBeUndefined();
    expect(storedWork()?.commentCount).toBeUndefined();
    expect(storedWork()?.youtubeMadeForKids).toBe(false);
  });
});
