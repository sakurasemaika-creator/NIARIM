// Every server caller of the day's normal YouTube Data API quota goes through
// the shared budget (youtubeQuotaBudget.ts). Once the viewers' 80% is used,
// opening a work reports "unknown" and comments come from the short cache or
// are unavailable, never an error; the status sync and the scheduled release
// go on; posting checks and channel refreshes pause with 429; and the app's
// own thumbnail calls are counted once per reservation.
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { readdirSync, readFileSync } from "node:fs";
import { join, sep } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const state = vi.hoisted(() => ({
  db: undefined as unknown as { send: (command: unknown) => Promise<unknown> },
  user: {} as Record<string, unknown>,
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send: (command: unknown) => state.db.send(command) },
}));
vi.mock("../src/lib/auth", async (original) => ({
  ...(await original<typeof import("../src/lib/auth")>()),
  authenticate: vi.fn(async () => ({
    niarimUserId: "Nposter",
    googleSub: "sub",
    membershipTier: "premium",
  })),
  optionalAuthenticate: vi.fn(async () => undefined),
  getUser: vi.fn(async () => state.user),
}));
vi.mock("../src/lib/missionNotifications", () => ({
  recordMissionAchievement: vi.fn(async () => {}),
}));

import { handler } from "../src/api/handler";
import { handler as scheduledRelease } from "../src/batch/scheduledRelease";
import { runYoutubeStatusCheckStep } from "../src/batch/youtubeStatusCheck";
import { clearPlaybackStatusCacheForTest } from "../src/api/routes/worksPlaybackStatus";
import { Keys } from "../src/lib/dynamo";
import {
  ACCOUNT_STOP_UNITS,
  APP_THUMBNAIL_UNITS,
  resetYoutubeQuotaBudgetForTest,
  youtubeQuotaEstimate,
} from "../src/lib/youtubeQuotaBudget";
import { youtubeQuotaDay } from "../src/lib/youtubeQuotaDay";
import { DEFAULT_YOUTUBE_STATUS_CANARY_VIDEO_ID as CANARY } from "../src/lib/youtubeStatus";

// 2026-12-04 04:30 JST (Dec 3 11:30 PST): inside the status check's window.
const NOW = new Date("2026-12-03T19:30:00.000Z");
const DAY = youtubeQuotaDay(NOW);
const AUTHOR = "Nposter";
const POSTED = "2026-11-01T00:00:00.000Z";

let fake: FakeDynamo;
let youtubeCalls: URL[] = [];

/** What other instances already added to today's shared count. */
function usedElsewhere(counts: { units: number; viewer?: number; account?: number;
  system?: number; app?: number }) {
  fake.put({
    ...Keys.youtubeQuotaDay(DAY),
    itemType: "YOUTUBE_QUOTA_DAY",
    quotaDay: DAY,
    units: counts.units,
    viewerUnits: counts.viewer ?? 0,
    accountUnits: counts.account ?? 0,
    systemUnits: counts.system ?? 0,
    appUnits: counts.app ?? 0,
  });
}

function seedWork(id: string, extra: Record<string, unknown> = {}) {
  fake.put({
    itemType: "WORK", pk: `WORK#${id}`, sk: "META", workId: id, youtubeVideoId: id,
    authorId: AUTHOR, title: `Title ${id}`, tags: [], lockedTags: [],
    isNiarimPublished: true, youtubePrivacyStatus: "public",
    postedAt: POSTED, createdAt: POSTED, bookmarkCount: 0, repostCount: 0, isShort: false,
    gsi3AllPk: `AUTHOR_ALL#${AUTHOR}`, gsi3AllSk: POSTED,
    gsi4pk: "LATEST", gsi4sk: POSTED,
    ...extra,
  });
}

/** YouTube: every video is public; comments have one thread. */
const youtube = vi.fn(async (input: unknown) => {
  const url = new URL(String(input));
  youtubeCalls.push(url);
  if (url.pathname.endsWith("/commentThreads")) {
    return Response.json({
      items: [{ id: "t1", snippet: { topLevelComment: { id: "c1",
        snippet: { authorDisplayName: "Fan", textDisplay: "Nice" } }, totalReplyCount: 0 } }],
    });
  }
  const items = (url.searchParams.get("id") ?? "").split(",").filter(Boolean)
    .map((id) => ({ id, status: { privacyStatus: "public", embeddable: true },
      snippet: { channelId: "channel", publishedAt: POSTED, title: "Work" } }));
  return Response.json({ items });
});

function event(method: string, path: string, body?: unknown): APIGatewayProxyEventV2 {
  return {
    version: "2.0", routeKey: "$default", rawPath: path, rawQueryString: "",
    headers: { authorization: "Bearer checked-by-auth-mock" },
    requestContext: {
      accountId: "anonymous", apiId: "test", domainName: "example.test", domainPrefix: "example",
      http: { method, path, protocol: "HTTP/1.1", sourceIp: "127.0.0.1", userAgent: "test" },
      requestId: "test", routeKey: "$default", stage: "$default",
      time: "01/Jan/2026:00:00:00 +0000", timeEpoch: 0,
    },
    body: body === undefined ? undefined : JSON.stringify(body),
    isBase64Encoded: false,
  };
}

async function call(method: string, path: string, body?: unknown) {
  const result = await handler(event(method, path, body));
  return { status: result.statusCode, body: JSON.parse(result.body ?? "{}") };
}

beforeEach(() => {
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(NOW);
  process.env.TABLE_NAME = "test-table";
  process.env.YOUTUBE_API_KEY = "test-key";
  fake = new FakeDynamo();
  state.db = fake;
  state.user = {
    itemType: "USER", pk: `USER#${AUTHOR}`, sk: "META", niarimUserId: AUTHOR,
    youtubeChannelId: "channel", channelName: "Channel", membershipTier: "premium",
  };
  youtubeCalls = [];
  youtube.mockClear();
  vi.stubGlobal("fetch", youtube);
  resetYoutubeQuotaBudgetForTest();
  clearPlaybackStatusCacheForTest();
});
afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

describe("viewers fall back once their 80% of the day is used", () => {
  it("opening a work asks YouTube below the stop and reports unknown at it", async () => {
    seedWork("aaaaaaaaaaa");
    usedElsewhere({ units: 7_999 });
    expect((await call("GET", "/works/aaaaaaaaaaa/playback-status")).body)
      .toEqual(expect.objectContaining({ status: "available" }));
    expect(youtubeCalls).toHaveLength(1);
    expect((await youtubeQuotaEstimate()).viewer).toBe(1);

    clearPlaybackStatusCacheForTest();
    const reply = await call("GET", "/works/aaaaaaaaaaa/playback-status");
    expect(reply).toEqual({ status: 200, body: { status: "unknown" } });
    expect(youtubeCalls).toHaveLength(1);
  });

  it("a work the daily check hid keeps its status at the stop", async () => {
    seedWork("bbbbbbbbbbb", {
      youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_HIDDEN", gsi6sk: POSTED,
      youtubeHiddenReason: "unavailable", youtubeHiddenAt: POSTED,
    });
    usedElsewhere({ units: 8_000 });
    expect((await call("GET", "/works/bbbbbbbbbbb/playback-status")).body)
      .toEqual({ status: "unavailable" });
    expect(youtubeCalls).toHaveLength(0);
  });

  it("comments come from the expired cache, or are unavailable, at the stop", async () => {
    seedWork("ccccccccccc");
    seedWork("ddddddddddd");
    usedElsewhere({ units: 7_999 });
    const first = await call("GET", "/works/ccccccccccc/youtube-comments");
    expect(first.status).toBe(200);
    expect(first.body.comments).toHaveLength(1);
    expect(youtubeCalls).toHaveLength(1);

    // The 45-second cache has expired; the viewers' share is now used up.
    vi.setSystemTime(new Date(NOW.getTime() + 46_000));
    const again = await call("GET", "/works/ccccccccccc/youtube-comments");
    expect(again).toEqual(first);
    const other = await call("GET", "/works/ddddddddddd/youtube-comments");
    expect(other).toEqual({
      status: 200, body: { comments: [], nextCursor: null, unavailable: true },
    });
    expect(youtubeCalls).toHaveLength(1);
  });
});

describe("the sync and the scheduled release keep the rest of the day", () => {
  it("the status sync runs past the viewers' stop and waits at its own", async () => {
    seedWork("eeeeeeeeeee");
    usedElsewhere({ units: 8_500, viewer: 8_000 });
    // The hidden list (empty here), then the plaza's one page, then the
    // unpublished list (empty here), then the scheduled list (empty here).
    expect(await runYoutubeStatusCheckStep(NOW, "test-key")).toBe("checked");
    expect(await runYoutubeStatusCheckStep(NOW, "test-key")).toBe("checked");
    expect(await runYoutubeStatusCheckStep(NOW, "test-key")).toBe("checked");
    expect(await runYoutubeStatusCheckStep(NOW, "test-key")).toBe("checked");
    expect(fake.get("BATCHSTATE#YOUTUBE_STATUS", "META")?.stage).toBe("done");
    expect(youtubeCalls).toHaveLength(1);
    expect(youtubeCalls[0].searchParams.get("id")).toContain(CANARY);
    expect((await youtubeQuotaEstimate(NOW)).system).toBe(1);

    resetYoutubeQuotaBudgetForTest();
    fake.items.delete(`BATCHSTATE#YOUTUBE_STATUS\u0000META`);
    usedElsewhere({ units: 9_800 });
    youtubeCalls = [];
    expect(await runYoutubeStatusCheckStep(NOW, "test-key")).toBe("quota");
    expect(youtubeCalls).toHaveLength(0);
    // Nothing saved: the next tick starts the same pass.
    expect(fake.get("BATCHSTATE#YOUTUBE_STATUS", "META")).toBeUndefined();
  });

  it("the scheduled release runs past the viewers' stop and waits at its own", async () => {
    const scheduled = {
      youtubePrivacyStatus: "private", scheduledPublishAt: "2026-12-03T19:00:00.000Z",
      gsi6pk: "SCHEDULED", gsi6sk: "2026-12-03T19:00:00.000Z",
      gsi4pk: undefined, gsi4sk: undefined,
    };
    seedWork("fffffffffff", scheduled);
    usedElsewhere({ units: 9_800 });
    await scheduledRelease();
    expect(youtubeCalls).toHaveLength(0);
    expect(fake.get("WORK#fffffffffff", "META")?.gsi6pk).toBe("SCHEDULED");

    resetYoutubeQuotaBudgetForTest();
    usedElsewhere({ units: 8_500, viewer: 8_000 });
    await scheduledRelease();
    expect(youtubeCalls).toHaveLength(1);
    expect(fake.get("WORK#fffffffffff", "META")?.youtubePrivacyStatus).toBe("public");
  });
});

describe("checks a signed-in person waits on pause with 429", () => {
  it("posting is refused before any YouTube call once the accounts' share is used", async () => {
    usedElsewhere({ units: 3_000, account: 3_000 });
    const reply = await call("POST", "/works", {
      youtubeVideoId: "ggggggggggg", youtubeAccessToken: "token", title: "Work",
    });
    expect(reply.status).toBe(429);
    expect(reply.body.code).toBe("YOUTUBE_CHECK_PAUSED");
    expect(youtubeCalls).toHaveLength(0);
    expect(fake.get("WORK#ggggggggggg", "META")).toBeUndefined();
  });

  it("refreshing the channel is refused at the accounts' stop", async () => {
    usedElsewhere({ units: ACCOUNT_STOP_UNITS });
    const reply = await call("POST", "/me/youtube-channel/refresh", {
      youtubeAccessToken: "token",
    });
    expect(reply.status).toBe(429);
    expect(reply.body.code).toBe("YOUTUBE_CHECK_PAUSED");
    expect(youtubeCalls).toHaveLength(0);
  });
});

describe("the app's own thumbnail calls", () => {
  it("are counted once per reservation that sets a custom thumbnail", async () => {
    const reserve = async (body: Record<string, unknown>) => {
      const reply = await call("POST", "/me/post-reservations", body);
      expect(reply.status).toBe(201);
      return (await youtubeQuotaEstimate()).app;
    };
    expect(await reserve({ requestId: "upload-0001", customThumbnail: true }))
      .toBe(APP_THUMBNAIL_UNITS);
    // The same request again (a lost reply) is the same reservation.
    expect(await reserve({ requestId: "upload-0001", customThumbnail: true }))
      .toBe(APP_THUMBNAIL_UNITS);
    // No custom thumbnail: nothing to count.
    expect(await reserve({ requestId: "upload-0002", customThumbnail: false }))
      .toBe(APP_THUMBNAIL_UNITS);
    // An app that does not say is counted as setting one.
    expect(await reserve({ requestId: "upload-0003" })).toBe(2 * APP_THUMBNAIL_UNITS);
    expect((await call("POST", "/me/post-reservations", { customThumbnail: "yes" })).status)
      .toBe(400);
  });
});

describe("every server caller of the normal YouTube quota", () => {
  it("takes its units from the day's budget before calling", () => {
    const sources = (dir: string): string[] =>
      readdirSync(dir, { withFileTypes: true }).flatMap((entry) =>
        entry.isDirectory()
          ? sources(join(dir, entry.name))
          : entry.name.endsWith(".ts") ? [join(dir, entry.name)] : []);
    // The helpers that make the calls; the callers are the files using them.
    const helpers = new Set(["src/lib/youtube.ts", "src/lib/youtubeStatus.ts"]);
    const calls =
      /googleapis\.com\/youtube\/v3|fetchYoutubeStatuses\(|getOwnChannelInfo\(|getVideoSnippet\(|batchGetVideoStats\(/;
    const callers = sources("src")
      .map((file) => file.split(sep).join("/"))
      .filter((file) => !helpers.has(file) && calls.test(readFileSync(file, "utf8")))
      .sort();
    expect(callers).toEqual([
      "src/api/routes/workYoutubeSettings.ts",
      "src/api/routes/worksCreate.ts",
      "src/api/routes/worksPlaybackStatus.ts",
      "src/api/routes/youtubeChannelRefresh.ts",
      "src/api/routes/youtubeComments.ts",
      "src/batch/scheduledRelease.ts",
      "src/batch/statsSweep.ts",
      "src/batch/youtubeStatusCheck.ts",
    ]);
    for (const file of callers) {
      expect(readFileSync(file, "utf8"), file).toMatch(/takeYoutubeQuota(OrPause)?\(/);
    }
  });
});
