// Posting a work used to take the day's post quota only in POST /works, after
// the app had uploaded the video, and accepted only a video published in the
// last 15 minutes: a long upload, a slow connection or an app closed midway
// could never be registered. The owner decided (2026-11-30) that the app
// reserves the post before it uploads (taking the quota there), and that a
// video uploaded after the reservation is accepted however long the upload
// took. Older app versions send no reservation and keep the 15-minute rule.
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { PutCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const state = vi.hoisted(() => ({
  db: undefined as unknown as { send: (command: unknown) => Promise<unknown> },
  intercept: undefined as undefined | ((command: unknown) => Promise<void> | void),
  user: {} as Record<string, unknown>,
  tier: "free" as "free" | "premium",
  publishedAt: "",
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: {
    send: async (command: unknown) => {
      await state.intercept?.(command);
      return state.db.send(command);
    },
  },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({
    niarimUserId: "Nposter",
    googleSub: "sub",
    membershipTier: state.tier,
  })),
  getUser: vi.fn(async () => state.user),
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
    privacyStatus: "unlisted",
  })),
}));
vi.mock("../src/lib/missionNotifications", () => ({
  recordMissionAchievement: vi.fn(async () => {}),
}));

import { handler } from "../src/api/handler";
import { GLOBAL_COUNTER_USER_ID, Keys } from "../src/lib/dynamo";
import { postReservationIdFor } from "../src/lib/postReservation";

const USER = "Nposter";
const T0 = Date.parse("2026-12-01T20:00:00.000Z"); // 12:00 PST, Dec 1
const DAY = "20261201";
const RESETS_AT = "2026-12-02T08:00:00.000Z";
const MINUTE = 60_000;
const HOUR = 60 * MINUTE;

let fake: FakeDynamo;

function setNow(epochMs: number) {
  vi.setSystemTime(new Date(epochMs));
}

function event(
  method: string,
  path: string,
  body?: unknown,
): APIGatewayProxyEventV2 {
  return {
    version: "2.0",
    routeKey: "$default",
    rawPath: path,
    rawQueryString: "",
    headers: { authorization: "Bearer checked-by-auth-mock" },
    requestContext: {
      accountId: "anonymous",
      apiId: "test",
      domainName: "example.test",
      domainPrefix: "example",
      http: {
        method,
        path,
        protocol: "HTTP/1.1",
        sourceIp: "127.0.0.1",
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

const reserve = (body?: unknown) => call("POST", "/me/post-reservations", body);
const cancel = (id: string) => call("DELETE", `/me/post-reservations/${id}`);
const postWork = (videoId: string, reservationId?: string) =>
  call("POST", "/works", {
    youtubeVideoId: videoId,
    youtubeAccessToken: "token",
    title: "Work",
    ...(reservationId === undefined ? {} : { reservationId }),
  });

const counter = (day = DAY, user = USER) =>
  fake.get(Keys.dailyCounter(user, day).pk, "META")?.count ?? 0;
const reservationItem = (id: string, user = USER) =>
  fake.get(Keys.postReservation(user, id).pk, Keys.postReservation(user, id).sk);
const work = (videoId: string) => fake.get(Keys.work(videoId).pk, "META");

beforeEach(() => {
  vi.useFakeTimers({ toFake: ["Date"] });
  setNow(T0);
  process.env.TABLE_NAME = "test-table";
  fake = new FakeDynamo();
  state.db = fake;
  state.intercept = undefined;
  state.tier = "free";
  state.user = {
    niarimUserId: USER,
    membershipTier: "free",
    youtubeChannelId: "channel",
  };
  state.publishedAt = new Date(T0 - MINUTE).toISOString();
});

afterEach(() => {
  vi.useRealTimers();
});

describe("POST /me/post-reservations", () => {
  it("takes the day's quota once and returns the reservation, its expiry and the reset time", async () => {
    const { status, body } = await reserve({ requestId: "upload-0001" });
    expect(status).toBe(201);
    expect(body).toEqual({
      reservationId: postReservationIdFor(USER, "upload-0001"),
      createdAt: "2026-12-01T20:00:00.000Z",
      expiresAt: "2026-12-02T20:00:00.000Z",
      resetsAt: RESETS_AT,
    });
    expect(body.reservationId).toMatch(/^[0-9a-f]{32}$/);
    expect(counter()).toBe(1);
    expect(counter(DAY, GLOBAL_COUNTER_USER_ID)).toBe(1);
    const item = reservationItem(body.reservationId);
    expect(item).toMatchObject({
      pk: `USER#${USER}`,
      sk: `POST_RESERVATION#${body.reservationId}`,
      itemType: "POST_RESERVATION",
      niarimUserId: USER,
      requestId: "upload-0001",
      status: "open",
      quotaDay: DAY,
      createdAtEpochMs: T0,
      expiresAtEpochMs: T0 + 24 * HOUR,
    });
    // Cleaned up by TTL some time after it expires.
    expect(item?.ttl).toBeGreaterThan((T0 + 24 * HOUR) / 1000);
  });

  it("returns the same reservation for the same requestId without taking the quota twice", async () => {
    const first = await reserve({ requestId: "upload-0001" });
    // A free member has used today's one post, yet the retry still succeeds.
    const again = await reserve({ requestId: "upload-0001" });
    expect(again).toEqual(first);
    expect(counter()).toBe(1);
    expect(counter(DAY, GLOBAL_COUNTER_USER_ID)).toBe(1);

    state.tier = "premium";
    const premium = await reserve({ requestId: "upload-0002" });
    expect(premium.status).toBe(201);
    expect(await reserve({ requestId: "upload-0002" })).toEqual(premium);
    expect(counter()).toBe(2);
  });

  it("refuses another post once the day is used, with POST_QUOTA_EXCEEDED and resetsAt", async () => {
    expect((await reserve({ requestId: "upload-0001" })).status).toBe(201);
    const refused = await reserve({ requestId: "upload-0002" });
    expect(refused).toEqual({
      status: 409,
      body: {
        error: expect.any(String),
        code: "POST_QUOTA_EXCEEDED",
        resetsAt: RESETS_AT,
      },
    });
    expect(refused.body.error).not.toContain("日をまたぐ");
    expect(reservationItem(postReservationIdFor(USER, "upload-0002"))).toBeUndefined();
    expect(counter()).toBe(1);
  });

  it("gives a new day's quota at midnight Pacific time, not midnight UTC", async () => {
    expect((await reserve()).status).toBe(201);
    setNow(Date.parse("2026-12-02T07:59:59.999Z")); // 23:59:59 PST, Dec 1
    expect((await reserve()).body.code).toBe("POST_QUOTA_EXCEEDED");
    setNow(Date.parse("2026-12-02T08:00:00.000Z")); // 00:00 PST, Dec 2
    const next = await reserve();
    expect(next.status).toBe(201);
    expect(next.body.resetsAt).toBe("2026-12-03T08:00:00.000Z");
    expect(counter("20261202")).toBe(1);
    expect(counter(DAY)).toBe(1);
  });

  it("makes a new reservation each time without a requestId", async () => {
    state.tier = "premium";
    const a = await reserve();
    const b = await reserve({});
    expect(a.status).toBe(201);
    expect(b.status).toBe(201);
    expect(a.body.reservationId).not.toBe(b.body.reservationId);
    expect(counter()).toBe(2);
  });

  it("refuses a suspended account with POSTING_SUSPENDED and takes no quota", async () => {
    state.user = { ...state.user, postingSuspended: true };
    const { status, body } = await reserve({ requestId: "upload-0001" });
    expect(status).toBe(403);
    expect(body.code).toBe("POSTING_SUSPENDED");
    expect(counter()).toBe(0);
  });

  it("rejects a malformed requestId", async () => {
    for (const requestId of ["short", "has space here", 12345678, null]) {
      const { status, body } = await reserve({ requestId });
      expect(status).toBe(400);
      expect(body.code).toBe("INVALID_REQUEST_ID");
    }
    expect(counter()).toBe(0);
  });

  it("refuses to replay a requestId whose reservation was cancelled", async () => {
    const { body } = await reserve({ requestId: "upload-0001" });
    expect((await cancel(body.reservationId)).status).toBe(204);
    const replay = await reserve({ requestId: "upload-0001" });
    expect(replay.status).toBe(409);
    expect(replay.body.code).toBe("RESERVATION_INVALID");
    expect(counter()).toBe(0);
  });
});

describe("DELETE /me/post-reservations/{id}", () => {
  it("cancels an open reservation and gives the quota back exactly once", async () => {
    const { body } = await reserve({ requestId: "upload-0001" });
    expect(counter()).toBe(1);
    expect(await cancel(body.reservationId)).toEqual({ status: 204, body: {} });
    expect(counter()).toBe(0);
    expect(counter(DAY, GLOBAL_COUNTER_USER_ID)).toBe(0);
    expect(reservationItem(body.reservationId)?.status).toBe("cancelled");

    // Someone else posts; a repeated cancel must not give back their slot.
    fake.put({ ...Keys.dailyCounter(GLOBAL_COUNTER_USER_ID, DAY), count: 1 });
    expect((await cancel(body.reservationId)).status).toBe(204);
    expect(counter()).toBe(0);
    expect(counter(DAY, GLOBAL_COUNTER_USER_ID)).toBe(1);

    // The free member can reserve again today.
    expect((await reserve({ requestId: "upload-0002" })).status).toBe(201);
  });

  it("gives back the quota of the day the reservation was made, after the day changed", async () => {
    const { body } = await reserve();
    setNow(Date.parse("2026-12-02T09:00:00.000Z")); // Dec 2 in Los Angeles
    expect((await reserve()).status).toBe(201);
    expect(counter("20261202")).toBe(1);
    expect((await cancel(body.reservationId)).status).toBe(204);
    expect(counter(DAY)).toBe(0);
    expect(counter("20261202")).toBe(1);
  });

  it("answers 204 and changes nothing for an unknown, used or someone else's reservation", async () => {
    const unknown = "f".repeat(32);
    expect((await cancel(unknown)).status).toBe(204);
    expect(reservationItem(unknown)).toBeUndefined();

    const { body } = await reserve();
    expect((await postWork("abcdefghijk", body.reservationId)).status).toBe(201);
    expect((await cancel(body.reservationId)).status).toBe(204);
    expect(reservationItem(body.reservationId)?.status).toBe("used");
    expect(counter()).toBe(1);

    const theirs = "e".repeat(32);
    fake.put({
      ...Keys.postReservation("Nsomeone", theirs),
      itemType: "POST_RESERVATION",
      niarimUserId: "Nsomeone",
      reservationId: theirs,
      status: "open",
      quotaDay: DAY,
    });
    expect((await cancel(theirs)).status).toBe(204);
    expect(reservationItem(theirs, "Nsomeone")?.status).toBe("open");
  });

  it("rejects a malformed reservation id", async () => {
    const { status, body } = await cancel("not-a-reservation");
    expect(status).toBe(400);
    expect(body.code).toBe("INVALID_RESERVATION_ID");
  });
});

describe("POST /works with a reservation", () => {
  it("registers a video uploaded hours after the reservation, without taking the quota again", async () => {
    const { body } = await reserve({ requestId: "upload-0001" });
    state.publishedAt = new Date(T0 + 2 * MINUTE).toISOString();
    setNow(T0 + 3 * HOUR); // the upload took almost three hours
    const result = await postWork("abcdefghijk", body.reservationId);
    expect(result.status).toBe(201);
    expect(result.body.work.workId).toBe("abcdefghijk");
    expect(work("abcdefghijk")?.authorId).toBe(USER);
    expect(counter()).toBe(1);
    expect(counter(DAY, GLOBAL_COUNTER_USER_ID)).toBe(1);
    expect(reservationItem(body.reservationId)).toMatchObject({
      status: "used",
      workId: "abcdefghijk",
    });
  });

  it("accepts a video published up to five minutes before the reservation (clock skew)", async () => {
    const { body } = await reserve();
    state.publishedAt = new Date(T0 - 4 * MINUTE).toISOString();
    setNow(T0 + HOUR);
    expect((await postWork("abcdefghijk", body.reservationId)).status).toBe(201);
  });

  it("rejects a video published before the reservation with VIDEO_NOT_RECENT and keeps the reservation", async () => {
    const { body } = await reserve();
    state.publishedAt = new Date(T0 - 6 * MINUTE).toISOString();
    const result = await postWork("abcdefghijk", body.reservationId);
    expect(result.status).toBe(403);
    expect(result.body.code).toBe("VIDEO_NOT_RECENT");
    expect(work("abcdefghijk")).toBeUndefined();
    // The quota belongs to the reservation: it is not given back here.
    expect(counter()).toBe(1);
    expect(reservationItem(body.reservationId)?.status).toBe("open");
  });

  it("registers only one work per reservation, and a retry of that work returns it again", async () => {
    state.tier = "premium";
    const { body } = await reserve();
    const first = await postWork("abcdefghijk", body.reservationId);
    expect(first.status).toBe(201);

    const second = await postWork("bcdefghijkl", body.reservationId);
    expect(second.status).toBe(409);
    expect(second.body.code).toBe("RESERVATION_INVALID");
    expect(work("bcdefghijkl")).toBeUndefined();

    // A lost response: the app sends the same registration again.
    const retry = await postWork("abcdefghijk", body.reservationId);
    expect(retry).toEqual(first);
    expect(counter()).toBe(1);
  });

  it("refuses an expired reservation with RESERVATION_EXPIRED", async () => {
    const { body } = await reserve();
    state.publishedAt = new Date(T0 + MINUTE).toISOString();
    setNow(T0 + 24 * HOUR + 1000);
    const result = await postWork("abcdefghijk", body.reservationId);
    expect(result.status).toBe(409);
    expect(result.body.code).toBe("RESERVATION_EXPIRED");
    expect(work("abcdefghijk")).toBeUndefined();
  });

  it("refuses a cancelled, unknown or someone else's reservation with RESERVATION_INVALID", async () => {
    const { body } = await reserve();
    await cancel(body.reservationId);
    const theirs = "e".repeat(32);
    fake.put({
      ...Keys.postReservation("Nsomeone", theirs),
      itemType: "POST_RESERVATION",
      niarimUserId: "Nsomeone",
      reservationId: theirs,
      status: "open",
      quotaDay: DAY,
      createdAtEpochMs: T0,
      expiresAtEpochMs: T0 + 24 * HOUR,
    });
    for (const id of [body.reservationId, "d".repeat(32), theirs]) {
      const result = await postWork("abcdefghijk", id);
      expect(result.status).toBe(409);
      expect(result.body.code).toBe("RESERVATION_INVALID");
    }
    expect(work("abcdefghijk")).toBeUndefined();
    expect(counter()).toBe(0);
  });

  it("does not register when the reservation is used by another request at the same moment", async () => {
    state.tier = "premium";
    const { body } = await reserve();
    const key = Keys.postReservation(USER, body.reservationId);
    state.intercept = (command) => {
      if (command instanceof TransactWriteCommand) {
        const item = fake.get(key.pk, key.sk)!;
        fake.put({ ...item, status: "used", workId: "zzzzzzzzzzz" });
        state.intercept = undefined;
      }
    };
    const result = await postWork("abcdefghijk", body.reservationId);
    expect(result.status).toBe(409);
    expect(result.body.code).toBe("RESERVATION_INVALID");
    expect(work("abcdefghijk")).toBeUndefined();
    expect(counter()).toBe(1);
  });

  it("rejects a malformed reservation id before any registration", async () => {
    const result = await postWork("abcdefghijk", "../META");
    expect(result.status).toBe(400);
    expect(result.body.code).toBe("INVALID_RESERVATION_ID");
  });
});

describe("POST /works without a reservation (older app versions)", () => {
  it("keeps the 15-minute rule and takes the quota of the Pacific day at registration", async () => {
    state.publishedAt = new Date(T0 - 16 * MINUTE).toISOString();
    const old = await postWork("abcdefghijk");
    expect(old.status).toBe(403);
    expect(old.body.code).toBe("VIDEO_NOT_RECENT");
    expect(counter()).toBe(0);

    state.publishedAt = new Date(T0 - MINUTE).toISOString();
    expect((await postWork("abcdefghijk")).status).toBe(201);
    expect(counter()).toBe(1);
    expect(counter(DAY, GLOBAL_COUNTER_USER_ID)).toBe(1);
  });

  it("refuses when the day is used with POST_QUOTA_EXCEEDED and resetsAt", async () => {
    fake.put({ ...Keys.dailyCounter(USER, DAY), count: 1 });
    const result = await postWork("abcdefghijk");
    expect(result).toEqual({
      status: 409,
      body: {
        error: expect.any(String),
        code: "POST_QUOTA_EXCEEDED",
        resetsAt: RESETS_AT,
      },
    });
  });

  it("gives back the quota of the day it was taken when the registration fails after midnight", async () => {
    state.intercept = (command) => {
      if (command instanceof PutCommand && command.input.Item?.itemType === "WORK") {
        // Pacific midnight passes between taking the quota and the failure.
        setNow(Date.parse("2026-12-02T08:00:01.000Z"));
        throw new Error("simulated DynamoDB outage");
      }
    };
    fake.put({ ...Keys.dailyCounter(USER, "20261202"), count: 1 });
    const result = await postWork("abcdefghijk");
    expect(result.status).toBe(500);
    expect(counter(DAY)).toBe(0);
    expect(counter(DAY, GLOBAL_COUNTER_USER_ID)).toBe(0);
    expect(counter("20261202")).toBe(1);
  });
});

describe("GET /me/post-quota", () => {
  it("says when the posting day resets (midnight Pacific time)", async () => {
    expect(await call("GET", "/me/post-quota")).toEqual({
      status: 200,
      body: { limit: 1, used: 0, remaining: 1, resetsAt: RESETS_AT },
    });
    await reserve();
    expect((await call("GET", "/me/post-quota")).body).toEqual({
      limit: 1,
      used: 1,
      remaining: 0,
      resetsAt: RESETS_AT,
    });
  });
});
