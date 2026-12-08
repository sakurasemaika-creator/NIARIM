// The post counters change day when YouTube's quota does (midnight Pacific
// Time), not at midnight UTC (owner, 2026-11-30: 「YouTubeのapiの投稿1日100本
// 制限って0時区切りでしたっけ？これに合わせて欲しいです。」). Reserving,
// reading and releasing must use the same day, and a refusal says when the
// day's posts come back.
import {
  ConditionalCheckFailedException,
  TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import {
  BatchGetCommand,
  GetCommand,
  TransactWriteCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

const { send, counters } = vi.hoisted(() => ({
  send: vi.fn(),
  counters: new Map<string, Record<string, unknown>>(),
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));

import { GLOBAL_COUNTER_USER_ID, Keys } from "../src/lib/dynamo";
import {
  DAILY_POST_LIMIT_GLOBAL,
  postCounterTtl,
  readPostQuota,
  releasePostQuota,
  reservePostQuota,
} from "../src/lib/quota";
import { ApiError, errorToResponse } from "../src/lib/response";

const metadata = { $metadata: {} };

type Update = {
  Key: { pk: string; sk: string };
  ConditionExpression?: string;
  ExpressionAttributeValues: Record<string, unknown>;
};

/** A tiny in-memory stand-in for the counter writes quota.ts sends. */
function fakeDynamo(command: unknown) {
  if (command instanceof BatchGetCommand) {
    const request = command.input.RequestItems?.["test-table"];
    return {
      Responses: {
        "test-table": (request?.Keys ?? []).flatMap((key) => {
          const item = counters.get((key as { pk: string }).pk);
          return item ? [item] : [];
        }),
      },
    };
  }
  if (command instanceof GetCommand) {
    const key = command.input.Key as { pk: string };
    return { Item: counters.get(key.pk) };
  }
  if (command instanceof TransactWriteCommand) {
    const updates = (command.input.TransactItems ?? []).map(
      (item) => item.Update as unknown as Update,
    );
    for (const update of updates) {
      const count = Number(counters.get(update.Key.pk)?.count ?? 0);
      const limit = update.ExpressionAttributeValues[":limit"] as number;
      if (!(count < limit)) {
        throw new TransactionCanceledException({
          message: "Transaction cancelled",
          ...metadata,
        });
      }
    }
    for (const update of updates) {
      const values = update.ExpressionAttributeValues;
      const before = counters.get(update.Key.pk);
      counters.set(update.Key.pk, {
        ...update.Key,
        niarimUserId: values[":uid"],
        date: values[":date"],
        ttl: values[":ttl"],
        count: Number(before?.count ?? 0) + 1,
      });
    }
    return {};
  }
  if (command instanceof UpdateCommand) {
    const key = command.input.Key as { pk: string };
    const before = counters.get(key.pk);
    const count = Number(before?.count ?? 0);
    if (!before || count <= 0) {
      throw new ConditionalCheckFailedException({
        message: "The conditional request failed",
        ...metadata,
      });
    }
    counters.set(key.pk, { ...before, count: count - 1 });
    return {};
  }
  throw new Error(`unexpected command ${String(command)}`);
}

const user = "Nposter";
const countOn = (id: string, day: string) =>
  counters.get(Keys.dailyCounter(id, day).pk)?.count ?? 0;

beforeEach(() => {
  process.env.TABLE_NAME = "test-table";
  counters.clear();
  send.mockReset();
  send.mockImplementation(async (command: unknown) => fakeDynamo(command));
});

afterEach(() => {
  vi.useRealTimers();
});

describe("post quota on the YouTube quota day", () => {
  it("reserves on the Pacific day, with an expiry after that day ends", async () => {
    // 2026-12-01 16:59 in Japan is still Nov 30 in Los Angeles.
    const now = new Date("2026-12-01T07:59:59.000Z");
    const reservation = await reservePostQuota(user, "free", now);
    expect(reservation).toEqual({
      day: "20261130",
      resetsAt: new Date("2026-12-01T08:00:00.000Z"),
    });
    expect(countOn(user, "20261130")).toBe(1);
    expect(countOn(GLOBAL_COUNTER_USER_ID, "20261130")).toBe(1);
    const counter = counters.get(Keys.dailyCounter(user, "20261130").pk);
    expect(counter?.date).toBe("20261130");
    expect(counter?.ttl).toBe(postCounterTtl(reservation.resetsAt));
    // The counter outlives its day, the 25-hour one included, by two days.
    expect((counter?.ttl as number) * 1000).toBe(
      Date.parse("2026-12-03T08:00:00.000Z"),
    );
  });

  it("refuses the second post of the day with resetsAt, and allows it after Pacific midnight", async () => {
    await reservePostQuota(user, "free", new Date("2026-12-01T00:30:00.000Z"));
    const refusal = await reservePostQuota(
      user,
      "free",
      new Date("2026-12-01T07:59:00.000Z"),
    ).catch((error: unknown) => error);
    expect(refusal).toBeInstanceOf(ApiError);
    expect(refusal).toMatchObject({
      statusCode: 409,
      code: "POST_QUOTA_EXCEEDED",
      details: { resetsAt: "2026-12-01T08:00:00.000Z" },
    });
    const reply = errorToResponse(refusal);
    expect(reply.statusCode).toBe(409);
    const body = JSON.parse(reply.body ?? "{}");
    expect(body).toEqual({
      error: expect.any(String),
      code: "POST_QUOTA_EXCEEDED",
      resetsAt: "2026-12-01T08:00:00.000Z",
    });
    expect(body.error).not.toContain("日をまたぐ");

    await expect(
      reservePostQuota(user, "free", new Date("2026-12-01T08:00:00.000Z")),
    ).resolves.toEqual({
      day: "20261201",
      resetsAt: new Date("2026-12-02T08:00:00.000Z"),
    });
  });

  it("reads, reserves and releases the same counter, in summer", async () => {
    const now = new Date("2026-07-15T06:30:00.000Z");
    expect(await readPostQuota(user, "free", now)).toEqual({
      limit: 1,
      used: 0,
      remaining: 1,
      resetsAt: "2026-07-15T07:00:00.000Z",
    });
    const reservation = await reservePostQuota(user, "free", now);
    expect(reservation.day).toBe("20260714");
    expect(await readPostQuota(user, "free", now)).toMatchObject({
      used: 1,
      remaining: 0,
    });
    await releasePostQuota(user, reservation.day);
    expect(await readPostQuota(user, "free", now)).toMatchObject({
      used: 0,
      remaining: 1,
    });
    expect(countOn(GLOBAL_COUNTER_USER_ID, "20260714")).toBe(0);
  });

  it("releases the reserved day even after Pacific midnight has passed", async () => {
    const reservation = await reservePostQuota(
      user,
      "free",
      new Date("2026-12-01T07:59:59.900Z"),
    );
    await reservePostQuota(user, "free", new Date("2026-12-01T08:00:00.100Z"));
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(new Date("2026-12-01T08:00:01.000Z"));
    await releasePostQuota(user, reservation.day);
    expect(countOn(user, "20261130")).toBe(0);
    expect(countOn(GLOBAL_COUNTER_USER_ID, "20261130")).toBe(0);
    // The new day's post stays counted.
    expect(countOn(user, "20261201")).toBe(1);
    expect(countOn(GLOBAL_COUNTER_USER_ID, "20261201")).toBe(1);
  });

  it("releases the current Pacific day when no day is given", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(new Date("2026-11-30T01:00:00.000Z"));
    await reservePostQuota(user, "free");
    expect(countOn(user, "20261129")).toBe(1);
    await releasePostQuota(user);
    expect(countOn(user, "20261129")).toBe(0);
  });

  it("keeps one day through the 25-hour day when daylight saving ends", async () => {
    // 2026-11-01 00:00 PDT (07:00 UTC) to 2026-11-02 00:00 PST (08:00 UTC).
    await reservePostQuota(user, "free", new Date("2026-11-01T07:00:00.000Z"));
    await expect(
      reservePostQuota(user, "free", new Date("2026-11-02T07:59:59.000Z")),
    ).rejects.toMatchObject({
      code: "POST_QUOTA_EXCEEDED",
      details: { resetsAt: "2026-11-02T08:00:00.000Z" },
    });
    await expect(
      reservePostQuota(user, "free", new Date("2026-11-02T08:00:00.000Z")),
    ).resolves.toMatchObject({ day: "20261102" });
  });

  it("starts the next day after 23 hours when daylight saving starts", async () => {
    // 2026-03-08 00:00 PST (08:00 UTC) to 2026-03-09 00:00 PDT (07:00 UTC).
    await reservePostQuota(user, "free", new Date("2026-03-08T08:00:00.000Z"));
    await expect(
      reservePostQuota(user, "free", new Date("2026-03-09T06:59:59.000Z")),
    ).rejects.toMatchObject({
      details: { resetsAt: "2026-03-09T07:00:00.000Z" },
    });
    await expect(
      reservePostQuota(user, "free", new Date("2026-03-09T07:00:00.000Z")),
    ).resolves.toMatchObject({ day: "20260309" });
  });

  it("closes NIARIM as a whole after 100 posts in the YouTube day, and reopens with YouTube", async () => {
    const now = new Date("2026-12-01T03:00:00.000Z");
    counters.set(Keys.dailyCounter(GLOBAL_COUNTER_USER_ID, "20261130").pk, {
      ...Keys.dailyCounter(GLOBAL_COUNTER_USER_ID, "20261130"),
      count: DAILY_POST_LIMIT_GLOBAL,
    });
    expect(await readPostQuota(user, "premium", now)).toMatchObject({
      remaining: 0,
      resetsAt: "2026-12-01T08:00:00.000Z",
    });
    await expect(reservePostQuota(user, "premium", now)).rejects.toMatchObject({
      code: "POST_QUOTA_EXCEEDED",
    });
    const later = new Date("2026-12-01T08:00:00.000Z");
    expect(await readPostQuota(user, "premium", later)).toMatchObject({
      remaining: 3,
    });
  });
});
