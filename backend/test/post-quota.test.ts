// The daily post limit was only checked by POST /works, after the app had
// already uploaded the video to YouTube: a second post on the same day left a
// video on YouTube that could never be registered (found by walking the app
// against a local copy of the backend, 2026-11-28). GET /me/post-quota lets
// the app look before it uploads, with the same counters and tier rules.
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { BatchGetCommand, GetCommand } from "@aws-sdk/lib-dynamodb";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

const { send, items } = vi.hoisted(() => {
  const items = new Map<string, Record<string, unknown>>();
  const send = vi.fn();
  return { send, items };
});
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
const signedIn = vi.hoisted(() => ({ tier: "free" as "free" | "premium" }));
vi.mock("../src/lib/auth", async (original) => ({
  ...(await original<typeof import("../src/lib/auth")>()),
  authenticate: vi.fn(async () => ({
    niarimUserId: "Nposter",
    googleSub: "sub",
    membershipTier: signedIn.tier,
  })),
}));

import { handler } from "../src/api/handler";
import { GLOBAL_COUNTER_USER_ID, Keys } from "../src/lib/dynamo";
import {
  DAILY_POST_LIMIT_GLOBAL,
  readPostQuota,
} from "../src/lib/quota";
import { youtubeQuotaDay } from "../src/lib/youtubeQuotaDay";

const keyOf = (key: { pk: string; sk: string }) => `${key.pk}|${key.sk}`;
const put = (key: { pk: string; sk: string }, item: Record<string, unknown>) =>
  items.set(keyOf(key), { ...key, ...item });
const today = () => youtubeQuotaDay(new Date());

// 2026-11-30 10:00 in Japan = 2026-11-29 17:00 in Los Angeles: the YouTube
// quota day is the 29th and comes back at 17:00 in Japan.
const NOW = new Date("2026-11-30T01:00:00.000Z");
const RESETS_AT = "2026-11-30T08:00:00.000Z";

function request(): APIGatewayProxyEventV2 {
  return {
    version: "2.0",
    routeKey: "$default",
    rawPath: "/me/post-quota",
    rawQueryString: "",
    headers: { authorization: "Bearer checked-by-auth-mock" },
    requestContext: {
      accountId: "anonymous",
      apiId: "test",
      domainName: "example.test",
      domainPrefix: "example",
      http: {
        method: "GET",
        path: "/me/post-quota",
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
    isBase64Encoded: false,
  };
}

async function quota() {
  const result = await handler(request());
  return { status: result.statusCode, body: JSON.parse(result.body ?? "{}") };
}

beforeEach(() => {
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(NOW);
  process.env.TABLE_NAME = "test-table";
  signedIn.tier = "free";
  items.clear();
  send.mockReset();
  send.mockImplementation(async (command: unknown) => {
    if (command instanceof GetCommand) {
      const key = command.input.Key as { pk: string; sk: string };
      return { Item: items.get(keyOf(key)) };
    }
    if (!(command instanceof BatchGetCommand)) {
      throw new Error(`GET /me/post-quota must only read: ${String(command)}`);
    }
    const request = command.input.RequestItems?.["test-table"];
    if (request?.ConsistentRead !== true) {
      throw new Error("GET /me/post-quota must use strongly consistent batch reads");
    }
    return {
      Responses: {
        "test-table": (request.Keys ?? []).flatMap((key) => {
          const item = items.get(keyOf(key as { pk: string; sk: string }));
          return item ? [item] : [];
        }),
      },
    };
  });
  put(Keys.user("Nposter"), {
    itemType: "USER",
    niarimUserId: "Nposter",
    membershipTier: "free",
  });
});

afterEach(() => {
  vi.useRealTimers();
});

describe("GET /me/post-quota", () => {
  it("gives a free member one post a day, and none after it is used", async () => {
    expect(await quota()).toEqual({
      status: 200,
      body: { limit: 1, used: 0, remaining: 1, resetsAt: RESETS_AT },
    });
    put(Keys.dailyCounter("Nposter", today()), { count: 1 });
    expect(await quota()).toEqual({
      status: 200,
      body: { limit: 1, used: 1, remaining: 0, resetsAt: RESETS_AT },
    });
  });

  it("counts a post-quota reward as three a day, like the reservation", async () => {
    put(Keys.rewardEntitlement("Nposter", "communityPostQuota"), {
      itemType: "REWARD_ENTITLEMENT",
      entitlement: "communityPostQuota",
      status: "active",
      expiresAtEpochMs: Date.now() + 3_600_000,
    });
    put(Keys.dailyCounter("Nposter", today()), { count: 2 });
    expect((await quota()).body).toEqual({
      limit: 3,
      used: 2,
      remaining: 1,
      resetsAt: RESETS_AT,
    });
  });

  it("uses the stored membership tier, as POST /works does", async () => {
    put(Keys.user("Nposter"), {
      itemType: "USER",
      niarimUserId: "Nposter",
      membershipTier: "premium",
    });
    put(Keys.dailyCounter("Nposter", today()), { count: 1 });
    expect((await quota()).body).toEqual({
      limit: 3,
      used: 1,
      remaining: 2,
      resetsAt: RESETS_AT,
    });
  });

  it("gives a verified Google Play subscriber three a day although the stored tier says free", async () => {
    // authenticate() reports premium for a verified Play subscription (or
    // Premium redeemed with Opals); the stored user record is not updated.
    signedIn.tier = "premium";
    put(Keys.dailyCounter("Nposter", today()), { count: 1 });
    expect((await quota()).body).toEqual({
      limit: 3,
      used: 1,
      remaining: 2,
      resetsAt: RESETS_AT,
    });
  });

  it("has nothing left when NIARIM as a whole is full for the day", async () => {
    put(Keys.dailyCounter(GLOBAL_COUNTER_USER_ID, today()), {
      count: DAILY_POST_LIMIT_GLOBAL,
    });
    expect((await quota()).body).toEqual({
      limit: 1,
      used: 0,
      remaining: 0,
      resetsAt: RESETS_AT,
    });
  });

  it("counts only the YouTube quota day's (Pacific) counter, like the reservation", async () => {
    // 09:30 on New Year's Day in Japan is still Dec 31 in Los Angeles.
    const now = new Date("2027-01-01T00:30:00.000Z");
    put(Keys.dailyCounter("Nposter", "20270101"), { count: 1 });
    expect(await readPostQuota("Nposter", "free", now)).toEqual({
      limit: 1,
      used: 0,
      remaining: 1,
      resetsAt: "2027-01-01T08:00:00.000Z",
    });
    put(Keys.dailyCounter("Nposter", "20261231"), { count: 1 });
    expect(await readPostQuota("Nposter", "free", now)).toEqual({
      limit: 1,
      used: 1,
      remaining: 0,
      resetsAt: "2027-01-01T08:00:00.000Z",
    });
  });

  it("does not read the old UTC-day counter on the day of the change", async () => {
    // Before the change the key was COUNTER#{id}#{UTC yyyymmdd}.
    items.set("COUNTER#Nposter#20261130|META", {
      pk: "COUNTER#Nposter#20261130",
      sk: "META",
      count: 1,
    });
    items.set("COUNTER#Nposter#20261129|META", {
      pk: "COUNTER#Nposter#20261129",
      sk: "META",
      count: 1,
    });
    expect((await quota()).body).toMatchObject({ used: 0, remaining: 1 });
  });

  for (const [season, before, midnight, nextReset] of [
    [
      "winter",
      "2026-12-01T07:59:59.999Z",
      "2026-12-01T08:00:00.000Z",
      "2026-12-02T08:00:00.000Z",
    ],
    [
      "summer",
      "2026-07-15T06:59:59.999Z",
      "2026-07-15T07:00:00.000Z",
      "2026-07-16T07:00:00.000Z",
    ],
  ] as const) {
    it(`comes back at Pacific midnight in ${season}`, async () => {
      vi.setSystemTime(new Date(before));
      put(Keys.dailyCounter("Nposter", today()), { count: 1 });
      expect(await quota()).toEqual({
        status: 200,
        body: { limit: 1, used: 1, remaining: 0, resetsAt: midnight },
      });
      vi.setSystemTime(new Date(midnight));
      expect(await quota()).toEqual({
        status: 200,
        body: { limit: 1, used: 0, remaining: 1, resetsAt: nextReset },
      });
    });
  }

  it("refuses a suspended account with POSTING_SUSPENDED before any upload", async () => {
    put(Keys.user("Nposter"), {
      itemType: "USER",
      niarimUserId: "Nposter",
      membershipTier: "free",
      postingSuspended: true,
    });
    const { status, body } = await quota();
    expect(status).toBe(403);
    expect(body.code).toBe("POSTING_SUSPENDED");
  });

  it("is read-only", async () => {
    await quota();
    expect(send).toHaveBeenCalledTimes(2);
    const userRead = send.mock.calls[0][0] as GetCommand;
    expect(userRead.input.Key).toEqual(Keys.user("Nposter"));
    const quotaRead = send.mock.calls[1][0] as BatchGetCommand;
    expect(quotaRead.input.RequestItems?.["test-table"]?.ConsistentRead).toBe(true);
    expect(quotaRead.input.RequestItems?.["test-table"]?.Keys).toHaveLength(4);
  });
});
