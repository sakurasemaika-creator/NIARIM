import { beforeEach, describe, expect, it, vi } from "vitest";
import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import {
  GetCommand,
  ScanCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import type { WorkItem } from "../src/lib/types";

const { send, stats } = vi.hoisted(() => ({ send: vi.fn(), stats: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/youtube", () => ({ batchGetVideoStats: stats }));
import {
  forceDeleteDeadlineMs,
  handler,
  isExpired,
} from "../src/batch/statsSweep";

// 固定時刻で検証する。最終更新は11月1日10時（日本時間）。
// 29日経過日は11月30日で、強制削除の期限はその日の23時。
// 30日の期限は12月1日10時なので、それより前に消える。
const FETCHED_AT = "2026-11-01T10:00:00+09:00";
const NOW_29TH_NOON = new Date("2026-11-30T12:00:00+09:00");
const NOW_BEFORE_DEADLINE = new Date("2026-11-30T22:00:00+09:00");
const NOW_PAST_DEADLINE = new Date("2026-11-30T23:30:00+09:00");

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
    lastFetchedAt: FETCHED_AT,
    bookmarkCount: 4,
    repostCount: 0,
    isNiarimPublished: true,
    youtubePrivacyStatus: "public",
    isShort: false,
    tags: [],
    lockedTags: [],
    gsi2pk: "BOOKMARK_RANKING",
    gsi2sk: 4,
    gsi3pk: "AUTHOR#Nauthor",
    gsi3sk: "2026-09-01T00:00:00Z",
    gsi4pk: "LATEST",
    gsi4sk: "2026-09-01T00:00:00Z",
    gsi3AllPk: "AUTHOR#Nauthor",
    gsi3AllSk: "2026-09-01T00:00:00Z",
    ...overrides,
  };
}

const updatesFor = (work: WorkItem) =>
  send.mock.calls
    .map(([c]) => c)
    .filter(
      (c) => c instanceof UpdateCommand && c.input.Key?.pk === work.pk,
    );

let currentWork: WorkItem = makeWork();

beforeEach(() => {
  send.mockReset();
  stats.mockReset();
  process.env.TABLE_NAME = "test-table";
  process.env.YOUTUBE_API_KEY = "test-key";
  process.env.STATS_SWEEP_RETRY_DELAY_MS = "0";
  send.mockImplementation(async (c) =>
    c instanceof ScanCommand ? { Items: [currentWork] } : {},
  );
});

describe("force-delete deadline (23:00 on the 29th day, JST)", () => {
  it("is 23:00 on the 29th calendar day after the last fetch", () => {
    expect(forceDeleteDeadlineMs("2026-11-01T10:00:00+09:00")).toBe(
      new Date("2026-11-30T23:00:00+09:00").getTime(),
    );
    // 最終更新が0時ちょうどの場合も同じ日の23時（30日の期限は翌日0時）。
    expect(forceDeleteDeadlineMs("2026-11-01T00:00:00+09:00")).toBe(
      new Date("2026-11-30T23:00:00+09:00").getTime(),
    );
    expect(forceDeleteDeadlineMs(undefined)).toBe(0);
  });

  it("expires only after 23:00 on the 29th day", () => {
    const work = makeWork();
    expect(isExpired(work, NOW_BEFORE_DEADLINE)).toBe(false);
    expect(isExpired(work, new Date("2026-11-30T23:00:00+09:00"))).toBe(false);
    expect(isExpired(work, NOW_PAST_DEADLINE)).toBe(true);
  });
});

describe("29-day statistics sweep", () => {
  it("refreshes view, like and comment counts and the fetch timestamp for a stale work", async () => {
    currentWork = makeWork();
    stats.mockResolvedValue(new Map([[currentWork.workId, {
      id: currentWork.workId, privacyStatus: "public", viewCount: 42, likeCount: 9, commentCount: 4,
    }]]));
    await handler({}, NOW_29TH_NOON);
    const input = updatesFor(currentWork)[0].input;
    expect(input.ExpressionAttributeValues).toMatchObject({
      ":views": 42,
      ":likes": 9,
      ":comments": 4,
      ":status": "public",
    });
    expect(input.UpdateExpression).toContain("lastFetchedAt = :now");
    expect(input.UpdateExpression).toContain("viewCount = :views");
  });

  it("overwrites counts when refresh succeeds past the deadline instead of deleting them", async () => {
    currentWork = makeWork({ lastFetchedAt: "2026-10-31T10:00:00+09:00" });
    stats.mockResolvedValue(new Map([[currentWork.workId, {
      id: currentWork.workId, privacyStatus: "public", viewCount: 42, likeCount: 9, commentCount: 4,
    }]]));
    await handler({}, NOW_29TH_NOON);
    const input = updatesFor(currentWork)[0].input;
    expect(input.ExpressionAttributeValues).toMatchObject({
      ":views": 42,
      ":likes": 9,
      ":comments": 4,
    });
    expect(input.UpdateExpression).toContain("lastFetchedAt = :now");
    expect(input.UpdateExpression).not.toContain("REMOVE likeCount");
  });

  it("leaves a fresh work untouched", async () => {
    currentWork = makeWork({ lastFetchedAt: "2026-11-30T11:00:00+09:00" });
    await handler({}, NOW_29TH_NOON);
    expect(stats).not.toHaveBeenCalled();
    expect(updatesFor(currentWork)).toHaveLength(0);
  });

  it("does not write or reset the clock when the fetch returns no counts", async () => {
    currentWork = makeWork();
    stats.mockResolvedValue(
      new Map([[currentWork.workId, { id: currentWork.workId, privacyStatus: "public" }]]),
    );
    await handler({}, NOW_29TH_NOON);
    expect(updatesFor(currentWork)).toHaveLength(0);
  });

  it("retries a failed fetch immediately and still does not reset the clock", async () => {
    currentWork = makeWork();
    stats.mockRejectedValue(new Error("YouTube APIが応答しませんでした"));
    await handler({}, NOW_29TH_NOON);
    expect(stats).toHaveBeenCalledTimes(3);
    expect(updatesFor(currentWork)).toHaveLength(0);
  });

  it("does not delete counts before 23:00 on the 29th day", async () => {
    currentWork = makeWork();
    stats.mockRejectedValue(new Error("YouTube APIが応答しませんでした"));
    await handler({}, NOW_BEFORE_DEADLINE);
    expect(updatesFor(currentWork)).toHaveLength(0);
  });

  it("deletes expired counts when refresh keeps failing past the deadline", async () => {
    currentWork = makeWork();
    stats.mockRejectedValue(new Error("YouTube APIが応答しませんでした"));
    await handler({}, NOW_PAST_DEADLINE);
    const input = updatesFor(currentWork)[0].input;
    expect(input.UpdateExpression).toContain("REMOVE viewCount, likeCount, commentCount");
    expect(input.UpdateExpression).not.toContain("lastFetchedAt");
  });

  it("deletes expired counts when the video is no longer observable", async () => {
    currentWork = makeWork();
    stats.mockResolvedValue(new Map([[currentWork.workId, {
      id: currentWork.workId, privacyStatus: "unknown",
    }]]));
    await handler({}, NOW_PAST_DEADLINE);
    const input = updatesFor(currentWork)[0].input;
    expect(input.UpdateExpression).toContain("REMOVE viewCount, likeCount, commentCount");
  });

  it("restores missing public indexes for a visible fresh work", async () => {
    currentWork = makeWork({
      lastFetchedAt: "2026-11-30T11:00:00+09:00",
      gsi2pk: undefined,
      gsi2sk: undefined,
      gsi3pk: undefined,
      gsi3sk: undefined,
      gsi4pk: undefined,
      gsi4sk: undefined,
    });
    await handler({}, NOW_29TH_NOON);
    expect(stats).not.toHaveBeenCalled();
    const input = updatesFor(currentWork)[0].input;
    expect(input.UpdateExpression).toContain("gsi2pk = :bmPk");
    expect(input.UpdateExpression).not.toContain("likeCount =");
  });

  it("does not rewrite the privacy status of a scheduled-release work", async () => {
    currentWork = makeWork({
      youtubePrivacyStatus: "private",
      gsi6pk: "SCHEDULED",
      gsi6sk: "2026-09-02T00:00:00Z",
      scheduledPublishAt: "2026-09-02T00:00:00Z",
    });
    stats.mockResolvedValue(new Map([[currentWork.workId, {
      id: currentWork.workId, privacyStatus: "public", likeCount: 9, commentCount: 4,
    }]]));
    await handler({}, NOW_29TH_NOON);
    const input = updatesFor(currentWork)[0].input;
    // 公開状態は毎分の scheduledRelease バッチが扱うため、掃引では
    // 保存値の "private" のままにする。
    expect(input.ExpressionAttributeValues[":status"]).toBe("private");
    expect(input.ExpressionAttributeValues).toMatchObject({
      ":likes": 9,
      ":comments": 4,
    });
  });

  it("keeps an unlisted video discoverable", async () => {
    currentWork = makeWork();
    stats.mockResolvedValue(new Map([[currentWork.workId, {
      id: currentWork.workId, privacyStatus: "unlisted", likeCount: 9, commentCount: 4,
    }]]));
    await handler({}, NOW_29TH_NOON);
    const input = updatesFor(currentWork)[0].input;
    expect(input.ExpressionAttributeValues[":status"]).toBe("unlisted");
    expect(input.UpdateExpression).not.toContain("gsi2pk");
  });

  it("does not treat an unobservable video as deleted", async () => {
    currentWork = makeWork({ youtubePrivacyStatus: "unlisted" });
    stats.mockResolvedValue(new Map([[currentWork.workId, {
      id: currentWork.workId, privacyStatus: "unknown",
    }]]));
    await handler({}, NOW_29TH_NOON);
    // 29日経過日の23時前なので、数は消さず、公開状態も維持する。
    expect(updatesFor(currentWork)).toHaveLength(0);
  });

  it("hides an inaccessible video while preserving the owner's publication preference", async () => {
    currentWork = makeWork();
    stats.mockResolvedValue(
      new Map([[currentWork.workId, { id: currentWork.workId, privacyStatus: "private", likeCount: 9, commentCount: 4 }]]),
    );
    await handler({}, NOW_29TH_NOON);
    const input = updatesFor(currentWork)[0].input;
    expect(input.ExpressionAttributeValues[":status"]).toBe("private");
    expect(input.UpdateExpression).not.toContain("isNiarimPublished =");
    for (const key of [
      "gsi2pk",
      "gsi2sk",
      "gsi3pk",
      "gsi3sk",
      "gsi4pk",
      "gsi4sk",
    ]) {
      expect(input.UpdateExpression.split(" REMOVE ")[1]).toContain(key);
    }
  });

  it.each(["hidden", "tombstone"])(
    "does not republish a concurrent %s work",
    async (state) => {
      currentWork = makeWork();
      stats.mockResolvedValue(
        new Map([
          [
            currentWork.workId,
            { id: currentWork.workId, privacyStatus: "public", likeCount: 9, commentCount: 4 },
          ],
        ]),
      );
      let attempts = 0;
      send.mockImplementation(async (command) => {
        if (command instanceof ScanCommand) return { Items: [currentWork] };
        if (command instanceof GetCommand) {
          expect(command.input.ConsistentRead).toBe(true);
          return {
            Item:
              state === "hidden"
                ? { ...currentWork, isNiarimPublished: false }
                : { itemType: "WORK_TOMBSTONE" },
          };
        }
        if (
          command instanceof UpdateCommand &&
          command.input.Key?.pk === currentWork.pk &&
          attempts++ === 0
        ) {
          throw new ConditionalCheckFailedException({
            message: "changed",
            $metadata: {},
          });
        }
        return {};
      });
      await handler({}, NOW_29TH_NOON);
      expect(updatesFor(currentWork)).toHaveLength(state === "hidden" ? 2 : 1);
      if (state === "hidden")
        expect(updatesFor(currentWork)[1].input.UpdateExpression).toContain(" REMOVE ");
    },
  );
});
