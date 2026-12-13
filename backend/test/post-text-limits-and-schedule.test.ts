// The post form counts characters as grapheme clusters (Flutter
// maxLength), but the server counted UTF-16 code units: a title of 51
// emoji fit the 100-character field, the video uploaded, and only then
// POST /works refused it. The same mismatch sat in the metadata edit and
// in tags. Also, a registration retried after a scheduled release sent
// the original (now past) schedule and was refused before YouTube was
// even asked, so it could never be registered.
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const state = vi.hoisted(() => ({
  db: undefined as unknown as { send: (command: unknown) => Promise<unknown> },
  privacy: "unlisted" as string,
  publishAt: undefined as string | undefined,
  publishedAt: "",
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send: (command: unknown) => state.db.send(command) },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({
    niarimUserId: "Nposter",
    googleSub: "sub",
    membershipTier: "free",
  })),
  getUser: vi.fn(async () => ({
    niarimUserId: "Nposter",
    membershipTier: "free",
    youtubeChannelId: "channel",
  })),
  cacheChannelInfo: vi.fn(async () => {}),
}));
vi.mock("../src/lib/youtube", async (original) => ({
  ...(await original<typeof import("../src/lib/youtube")>()),
  getOwnChannelInfo: vi.fn(),
  getVideoSnippet: vi.fn(async (id: string) => ({
    id,
    channelId: "channel",
    publishedAt: state.publishedAt,
    title: "Work",
    thumbnailUrl: "",
    privacyStatus: state.privacy,
    publishAt: state.publishAt,
    madeForKids: false,
    ageRestricted: false,
  })),
}));
vi.mock("../src/lib/missionNotifications", () => ({
  recordMissionAchievement: vi.fn(async () => {}),
}));

import { handler } from "../src/api/handler";
import { exceedsGraphemes, graphemeLengthUpTo } from "../src/lib/textLength";
import { getVideoSnippet } from "../src/lib/youtube";

const T0 = Date.parse("2026-12-01T20:00:00.000Z");

function event(method: string, path: string, body?: unknown): APIGatewayProxyEventV2 {
  return {
    version: "2.0",
    routeKey: "$default",
    rawPath: path,
    rawQueryString: "",
    headers: { authorization: "Bearer <redacted>" },
    requestContext: {
      accountId: "anonymous",
      apiId: "test",
      domainName: "example.test",
      domainPrefix: "example",
      http: {
        method, path, protocol: "HTTP/1.1", sourceIp: "127.0.0.1",
        userAgent: "test",
      },
      requestId: "test",
      routeKey: "$default",
      stage: "$default",
      time: "01/Jan/2026:00:00:00 +0000",
      timeEpoch: 0,
    },
    body: body === undefined ? undefined : JSON.stringify(body),
    isBase64Encoded: false,
  };
}

async function call(method: string, path: string, body?: unknown) {
  const result = await handler(event(method, path, body));
  return { status: result.statusCode, body: JSON.parse(result.body ?? "{}") };
}

const postWork = (videoId: string, extra: Record<string, unknown> = {}) =>
  call("POST", "/works", {
    youtubeVideoId: videoId,
    youtubeAccessToken: "token",
    title: "Work",
    ...extra,
  });

beforeEach(() => {
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(new Date(T0));
  process.env.TABLE_NAME = "test-table";
  state.db = new FakeDynamo();
  state.privacy = "unlisted";
  state.publishAt = undefined;
  state.publishedAt = new Date(T0 - 60_000).toISOString();
});
afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

describe("grapheme character limits", () => {
  it("counts emoji and combining sequences as one character each", () => {
    expect(graphemeLengthUpTo("🎉".repeat(51), 100)).toBe(51);
    expect(exceedsGraphemes("👨‍👩‍👧‍👦".repeat(100), 100)).toBe(false);
    expect(exceedsGraphemes("👨‍👩‍👧‍👦".repeat(101), 100)).toBe(true);
    expect(exceedsGraphemes("か\u3099".repeat(100), 100)).toBe(false);
    expect(exceedsGraphemes("a".repeat(101), 100)).toBe(true);
  });

  it("registers a work whose title is 100 emoji", async () => {
    const { status } = await postWork("emojiTitle1", {
      title: "🎉".repeat(100),
      description: "🎉".repeat(2000),
    });
    expect(status).toBe(201);
  });

  it("still refuses 101 graphemes", async () => {
    const { status, body } = await postWork("emojiTitle2", {
      title: "🎉".repeat(101),
    });
    expect(status).toBe(400);
    expect(body.code).toBe("INVALID_TITLE");
  });
});

describe("a schedule that has already been released", () => {
  it("registers when YouTube now shows the video and the schedule is past", async () => {
    state.privacy = "public";
    const { status } = await postWork("released001", {
      scheduledPublishAt: new Date(T0 - 3_600_000).toISOString(),
    });
    expect(status).toBe(201);
  });

  it("still refuses a past schedule while YouTube keeps the video private", async () => {
    state.privacy = "private";
    state.publishAt = new Date(T0 + 3_600_000).toISOString();
    const { status, body } = await postWork("released002", {
      scheduledPublishAt: new Date(T0 - 3_600_000).toISOString(),
    });
    expect(status).toBe(400);
    expect(body.code).toBe("SCHEDULE_MISMATCH");
  });

  it("refuses an impossible calendar date instead of rolling it over", async () => {
    const { status, body } = await postWork("released003", {
      scheduledPublishAt: "2027-02-31T00:00:00.000Z",
    });
    expect(status).toBe(400);
    expect(body.code).toBe("INVALID_SCHEDULE");
  });

  it("refuses a schedule with trailing junk", async () => {
    const { status, body } = await postWork("released004", {
      scheduledPublishAt: "2027-02-01T00:00:00junk",
    });
    expect(status).toBe(400);
    expect(body.code).toBe("INVALID_SCHEDULE");
  });
});

describe("getVideoSnippet with a just-uploaded video", () => {
  it("does not crash when no thumbnail sizes exist yet", async () => {
    // The real implementation, not the mock above: call through the
    // original module with a stubbed fetch.
    const original = await vi.importActual<typeof import("../src/lib/youtube")>(
      "../src/lib/youtube",
    );
    vi.stubGlobal("fetch", vi.fn(async () =>
      new Response(JSON.stringify({
        items: [{
          id: "videoAbc012",
          snippet: {
            channelId: "channel",
            publishedAt: "2026-12-01T19:59:00Z",
            title: "Work",
            thumbnails: {},
          },
          status: { privacyStatus: "unlisted" },
        }],
      }), { status: 200, headers: { "content-type": "application/json" } })));
    const snippet = await original.getVideoSnippet("videoAbc012", "token");
    expect(snippet?.thumbnailUrl).toBe("");
    expect(getVideoSnippet).toBeDefined();
  });
});
