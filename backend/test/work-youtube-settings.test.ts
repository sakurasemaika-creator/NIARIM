// Changing a posted video's YouTube settings from the app's work management
// (owner's decision, 2026-12-06 「権限を広げて全部変更可」). The app edits the
// video with the owner's own sign-in; the server reserves the quota before
// and files the work the way YouTube then shows it, so the change takes
// effect on the Work Plaza at once.
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const state = vi.hoisted(() => ({
  db: undefined as unknown as { send: (command: unknown) => Promise<unknown> },
  caller: "Nowner",
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send: (command: unknown) => state.db.send(command) },
}));
vi.mock("../src/lib/auth", async (original) => ({
  ...(await original<typeof import("../src/lib/auth")>()),
  authenticate: vi.fn(async () => ({
    niarimUserId: state.caller, googleSub: "sub", membershipTier: "free",
  })),
  optionalAuthenticate: vi.fn(async () => undefined),
}));

import { handler } from "../src/api/handler";
import { Keys } from "../src/lib/dynamo";
import {
  EDIT_SHARE_UNITS,
  YOUTUBE_EDIT_THUMBNAIL_UNITS,
  YOUTUBE_EDIT_UNITS,
  resetYoutubeQuotaBudgetForTest,
  youtubeQuotaEstimate,
} from "../src/lib/youtubeQuotaBudget";
import { youtubeQuotaDay } from "../src/lib/youtubeQuotaDay";

const NOW = new Date("2026-12-06T03:00:00.000Z");
const POSTED = "2026-11-01T00:00:00.000Z";
const OWNER = "Nowner";
const VIDEO = "vvvvvvvvvvv";

let fake: FakeDynamo;
/** What YouTube answers to the owner's videos.list (null: not found). */
let video: Record<string, unknown> | null;
let youtubeCalls: { url: URL; auth: string | null }[] = [];

const youtube = vi.fn(async (input: URL | string, init?: RequestInit) => {
  const url = new URL(String(input));
  const headers = new Headers(init?.headers);
  youtubeCalls.push({ url, auth: headers.get("authorization") });
  return new Response(JSON.stringify({ items: video ? [video] : [] }), {
    status: 200, headers: { "content-type": "application/json" },
  });
});

function answer(status: Record<string, unknown>, extra: Record<string, unknown> = {}) {
  video = {
    id: VIDEO,
    snippet: {
      channelId: "channel", publishedAt: POSTED, title: "On YouTube",
      thumbnails: { default: { url: `https://i.ytimg.com/vi/${VIDEO}/default.jpg` },
        high: { url: `https://i.ytimg.com/vi/${VIDEO}/hqdefault.jpg` } },
    },
    status: { madeForKids: false, ...status },
    statistics: {},
    ...extra,
  };
}

const LISTED = {
  gsi2pk: "BOOKMARK_RANKING", gsi2sk: 3,
  gsi3pk: `AUTHOR#${OWNER}`, gsi3sk: POSTED,
  gsi4pk: "LATEST", gsi4sk: POSTED,
};

function seedWork(extra: Record<string, unknown> = {}) {
  fake.put({
    itemType: "WORK", pk: `WORK#${VIDEO}`, sk: "META", workId: VIDEO, youtubeVideoId: VIDEO,
    youtubeChannelId: "channel", authorId: OWNER, title: "Work", tags: [], lockedTags: [],
    isNiarimPublished: true, youtubePrivacyStatus: "public",
    postedAt: POSTED, createdAt: POSTED, lastFetchedAt: POSTED,
    bookmarkCount: 3, repostCount: 0, isShort: false,
    youtubeUrl: `https://www.youtube.com/watch?v=${VIDEO}`,
    thumbnailUrl: `https://i.ytimg.com/vi/${VIDEO}/hqdefault.jpg`,
    gsi3AllPk: `AUTHOR#${OWNER}`, gsi3AllSk: POSTED,
    ...LISTED,
    ...extra,
  });
}

const stored = () => fake.get(`WORK#${VIDEO}`, "META") as Record<string, unknown>;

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

const sync = () => call("POST", `/me/works/${VIDEO}/youtube-sync`, { youtubeAccessToken: "owner-token" });
const workWrites = () => fake.calls.filter((c) =>
  (c as { input?: { Key?: { pk?: string } } }).input?.Key?.pk === `WORK#${VIDEO}` &&
  (c as { constructor: { name: string } }).constructor.name === "UpdateCommand");

beforeEach(() => {
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(NOW);
  process.env.TABLE_NAME = "test-table";
  fake = new FakeDynamo();
  state.db = fake;
  state.caller = OWNER;
  fake.put({ itemType: "USER", pk: `USER#${OWNER}`, sk: "META", niarimUserId: OWNER,
    youtubeChannelId: "channel", channelName: "Channel" });
  video = null;
  youtubeCalls = [];
  youtube.mockClear();
  vi.stubGlobal("fetch", youtube);
  resetYoutubeQuotaBudgetForTest();
});
afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

describe("reserving an edit", () => {
  it("takes the app's units from the edits' share before the app calls YouTube", async () => {
    seedWork();
    expect(await call("POST", `/me/works/${VIDEO}/youtube-edit`, {}))
      .toEqual({ status: 200, body: { reservedUnits: YOUTUBE_EDIT_UNITS } });
    expect(await call("POST", `/me/works/${VIDEO}/youtube-edit`, { thumbnail: true }))
      .toEqual({ status: 200, body: { reservedUnits: YOUTUBE_EDIT_UNITS + YOUTUBE_EDIT_THUMBNAIL_UNITS } });
    expect((await youtubeQuotaEstimate()).edit)
      .toBe(2 * YOUTUBE_EDIT_UNITS + YOUTUBE_EDIT_THUMBNAIL_UNITS);
    expect(youtubeCalls).toHaveLength(0);
  });

  it("pauses when the edits' share of the day is used", async () => {
    seedWork();
    const day = youtubeQuotaDay(NOW);
    fake.put({ ...Keys.youtubeQuotaDay(day), itemType: "YOUTUBE_QUOTA_DAY", quotaDay: day,
      units: EDIT_SHARE_UNITS, viewerUnits: 0, accountUnits: 0, systemUnits: 0, appUnits: 0,
      editUnits: EDIT_SHARE_UNITS });
    const reply = await call("POST", `/me/works/${VIDEO}/youtube-edit`, {});
    expect(reply.status).toBe(429);
    expect(reply.body.code).toBe("YOUTUBE_CHECK_PAUSED");
  });

  it("is only for the owner's own work", async () => {
    seedWork();
    state.caller = "Nsomeone";
    expect((await call("POST", `/me/works/${VIDEO}/youtube-edit`, {})).status).toBe(404);
    expect((await call("POST", `/me/works/${VIDEO}/youtube-sync`, { youtubeAccessToken: "t" })).status)
      .toBe(404);
    expect((await youtubeQuotaEstimate()).units).toBe(0);
  });

  it("refuses a malformed request", async () => {
    seedWork();
    expect((await call("POST", `/me/works/${VIDEO}/youtube-edit`, { thumbnail: "yes" })).status)
      .toBe(400);
    expect((await call("POST", `/me/works/${VIDEO}/youtube-sync`, {})).body.code)
      .toBe("INVALID_YOUTUBE_TOKEN");
  });
});

describe("filing the work the way YouTube shows it", () => {
  it("reads the video with the owner's token from the accounts' share", async () => {
    seedWork();
    answer({ privacyStatus: "public" });
    const reply = await sync();
    expect(reply.status).toBe(200);
    expect(youtubeCalls).toHaveLength(1);
    expect(youtubeCalls[0].auth).toBe("Bearer owner-token");
    expect(youtubeCalls[0].url.searchParams.get("id")).toBe(VIDEO);
    expect((await youtubeQuotaEstimate()).account).toBe(1);
    // Nothing changed on YouTube: nothing is written.
    expect(workWrites()).toHaveLength(0);
  });

  it("a video made private leaves the plaza and comes back with the daily check", async () => {
    seedWork({ youtubeGoneAt: "2026-12-05T00:00:00.000Z" });
    answer({ privacyStatus: "private" });
    const reply = await sync();
    expect(reply.status).toBe(200);
    expect(reply.body.work).toMatchObject({ youtubePrivacyStatus: "private", youtubeHiddenReason: "private" });
    const work = stored();
    expect(work).toMatchObject({ youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_HIDDEN",
      youtubeHiddenReason: "private", youtubeHiddenAt: NOW.toISOString() });
    for (const key of Object.keys(LISTED)) expect(work[key], key).toBeUndefined();
    expect(work.youtubeGoneAt).toBeUndefined();
    expect(workWrites()).toHaveLength(1);
    // Marked before the write, so the lists cannot show it from a stale read.
    expect([...fake.items.keys()].some((key) => key.startsWith("RECENT_HIDES#"))).toBe(true);
  });

  it("a private video made public goes back on the plaza", async () => {
    seedWork({ youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_HIDDEN", gsi6sk: POSTED,
      youtubeHiddenReason: "private", youtubeHiddenAt: POSTED,
      gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined, gsi3sk: undefined,
      gsi4pk: undefined, gsi4sk: undefined });
    answer({ privacyStatus: "unlisted" });
    expect((await sync()).status).toBe(200);
    const work = stored();
    expect(work).toMatchObject({ youtubePrivacyStatus: "unlisted", ...LISTED });
    for (const key of ["gsi6pk", "gsi6sk", "youtubeHiddenReason", "youtubeHiddenAt"]) {
      expect(work[key], key).toBeUndefined();
    }
  });

  it("a work posted private and made public joins the plaza", async () => {
    seedWork({ youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_UNPUBLISHED", gsi6sk: POSTED,
      gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined, gsi3sk: undefined,
      gsi4pk: undefined, gsi4sk: undefined });
    answer({ privacyStatus: "public" });
    expect((await sync()).status).toBe(200);
    expect(stored()).toMatchObject({ youtubePrivacyStatus: "public", ...LISTED });
    expect(stored().gsi6pk).toBeUndefined();
  });

  it("a work its owner keeps off the plaza stays off it whatever YouTube shows", async () => {
    seedWork({ isNiarimPublished: false, gsi6pk: "YOUTUBE_UNPUBLISHED", gsi6sk: POSTED,
      gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined, gsi3sk: undefined,
      gsi4pk: undefined, gsi4sk: undefined });
    answer({ privacyStatus: "unlisted" });
    expect((await sync()).status).toBe(200);
    expect(stored()).toMatchObject({ youtubePrivacyStatus: "unlisted", gsi6pk: "YOUTUBE_UNPUBLISHED" });
    expect(stored().gsi4pk).toBeUndefined();
  });

  it("a release time set on YouTube waits for the scheduled release", async () => {
    seedWork();
    const at = "2026-12-24T09:00:00.000Z";
    answer({ privacyStatus: "private", publishAt: "2026-12-24T09:00:00Z" });
    expect((await sync()).status).toBe(200);
    const work = stored();
    expect(work).toMatchObject({ youtubePrivacyStatus: "private", scheduledPublishAt: at,
      gsi6pk: "SCHEDULED", gsi6sk: at });
    expect(work.gsi4pk).toBeUndefined();
    expect(work.youtubeHiddenReason).toBeUndefined();
  });

  it("a scheduled video released early is released now and announced", async () => {
    const at = "2026-12-24T09:00:00.000Z";
    seedWork({ youtubePrivacyStatus: "private", scheduledPublishAt: at, gsi6pk: "SCHEDULED",
      gsi6sk: at, gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined, gsi3sk: undefined,
      gsi4pk: undefined, gsi4sk: undefined });
    answer({ privacyStatus: "public" });
    expect((await sync()).status).toBe(200);
    const work = stored();
    const now = NOW.toISOString();
    expect(work).toMatchObject({ youtubePrivacyStatus: "public", postedAt: now, gsi3AllSk: now,
      gsi3sk: now, gsi4sk: now, gsi4pk: "LATEST", scheduledReleaseConfirmedAt: now });
    expect(work.scheduledPublishAt).toBeUndefined();
    expect(work.gsi6pk).toBeUndefined();
  });

  it("a scheduled video made private without a time just stays private", async () => {
    const at = "2026-12-24T09:00:00.000Z";
    seedWork({ youtubePrivacyStatus: "private", scheduledPublishAt: at, gsi6pk: "SCHEDULED",
      gsi6sk: at, gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined, gsi3sk: undefined,
      gsi4pk: undefined, gsi4sk: undefined });
    answer({ privacyStatus: "private" });
    expect((await sync()).status).toBe(200);
    expect(stored()).toMatchObject({ gsi6pk: "YOUTUBE_HIDDEN", youtubeHiddenReason: "private" });
    expect(stored().scheduledPublishAt).toBeUndefined();
  });

  it("a new thumbnail and YouTube's own flags are kept", async () => {
    seedWork();
    answer({ privacyStatus: "public", madeForKids: true });
    (video!.snippet as { thumbnails: Record<string, unknown> }).thumbnails.high =
      { url: `https://i.ytimg.com/vi/${VIDEO}/hqdefault.jpg?v=2` };
    expect((await sync()).status).toBe(200);
    expect(stored()).toMatchObject({ youtubeMadeForKids: true,
      thumbnailUrl: `https://i.ytimg.com/vi/${VIDEO}/hqdefault.jpg?v=2`, ...LISTED });
  });

  it("a video the token cannot see is reported and changes nothing", async () => {
    seedWork();
    video = null;
    const reply = await sync();
    expect(reply).toMatchObject({ status: 404, body: { code: "VIDEO_NOT_FOUND" } });
    expect(workWrites()).toHaveLength(0);
  });

  it("a video of another channel is refused", async () => {
    seedWork();
    answer({ privacyStatus: "private" });
    (video!.snippet as { channelId: string }).channelId = "someone-else";
    const reply = await sync();
    expect(reply).toMatchObject({ status: 403, body: { code: "CHANNEL_MISMATCH" } });
    expect(workWrites()).toHaveLength(0);
  });

  it("pauses when the accounts' share of the day is used", async () => {
    seedWork();
    const day = youtubeQuotaDay(NOW);
    fake.put({ ...Keys.youtubeQuotaDay(day), itemType: "YOUTUBE_QUOTA_DAY", quotaDay: day,
      units: 3_000, viewerUnits: 0, accountUnits: 3_000, systemUnits: 0, appUnits: 0 });
    answer({ privacyStatus: "private" });
    expect((await sync()).body.code).toBe("YOUTUBE_CHECK_PAUSED");
    expect(youtubeCalls).toHaveLength(0);
  });
});
