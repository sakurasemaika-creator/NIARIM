import { createHash } from "node:crypto";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

/**
 * Authorization matrix, authenticated cross-user rows (BOLA / BFLA /
 * BOPLA). The unauthenticated row lives in authorization-matrix.test.ts;
 * this file signs in as two real accounts (A and B, through the real
 * session-token path against an in-memory table) and has B reach for
 * A's objects, A's functions and fields B must never be able to set.
 * Every case also checks the stored state afterwards: a refusal that
 * still wrote, or a success that touched A's rows, fails here.
 */

const fake = vi.hoisted(() => ({ current: null as unknown }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send: (command: unknown) =>
    (fake.current as FakeDynamo).send(command) },
}));
// A NIARIM session token is not a Google ID token: admin routes must
// refuse it at Google verification, without any network call here.
vi.mock("google-auth-library", () => ({
  OAuth2Client: class {
    async verifyIdToken() {
      throw new Error("not a Google ID token");
    }
  },
  GoogleAuth: class {},
}));
import { handler } from "../src/api/handler";

const A = `N${"a".repeat(32)}`;
const B = `N${"b".repeat(32)}`;
const WORK = "abcdefghijk";
const SECRET_A = "A".repeat(43);
const SECRET_B = "B".repeat(43);
const tokenA = `Bearer ns1.${A}.${SECRET_A}`;
const tokenB = `Bearer ns1.${B}.${SECRET_B}`;

let db: FakeDynamo;

function seedUser(id: string, sub: string, secret: string) {
  db.put({
    pk: `USER#${id}`, sk: "META", itemType: "USER", niarimUserId: id,
    googleSub: sub, membershipTier: "free", followerCount: 0,
    followingCount: 0, createdAt: "2026-01-01T00:00:00.000Z",
    youtubeChannelId: `channel-${sub}`, youtubeChannelName: sub,
    youtubeChannelAvatarUrl: "",
  });
  db.put({
    pk: `USER#${id}`,
    sk: `AUTH_SESSION#${createHash("sha256").update(secret).digest("hex")}`,
    itemType: "AUTH_SESSION", niarimUserId: id, googleSub: sub,
    createdAt: new Date().toISOString(),
    lastUsedAt: new Date().toISOString(),
    expiresAtEpochMs: Date.now() + 60 * 60 * 1000,
  });
}

function seed() {
  db = new FakeDynamo();
  fake.current = db;
  seedUser(A, "sub-a", SECRET_A);
  seedUser(B, "sub-b", SECRET_B);
  // A's private work: never discoverable by B through any route.
  db.put({
    pk: `WORK#${WORK}`, sk: "META", itemType: "WORK", workId: WORK,
    youtubeVideoId: WORK, authorId: A, youtubeChannelId: "channel-sub-a",
    title: "Aだけの作品", postedAt: "2026-01-02T00:00:00.000Z",
    createdAt: "2026-01-02T00:00:00.000Z", youtubeUrl: "",
    thumbnailUrl: "", likeCount: 5, commentCount: 2, bookmarkCount: 4,
    repostCount: 0, isNiarimPublished: false,
    youtubePrivacyStatus: "private", isShort: false,
    tags: ["old"], lockedTags: ["old"],
  });
  // Wallets and blocks that must stay per-account.
  db.put({
    pk: `USER#${A}`, sk: "COIN_WALLET", itemType: "COIN_WALLET",
    balanceCoins: 999999, redeemedCoins: 0,
  });
  db.put({
    pk: `USER#${B}`, sk: "COIN_WALLET", itemType: "COIN_WALLET",
    balanceCoins: 60000, redeemedCoins: 0,
  });
  db.put({
    pk: `USER#${A}`, sk: `BLOCK#${B}`, itemType: "BLOCK", blockedId: B,
  });
  db.put({
    pk: `USER#${A}`, sk: `BOOKMARK#${WORK}`, itemType: "BOOKMARK",
    workId: WORK, bookmarkedAt: "2026-01-03T00:00:00.000Z",
  });
  // A's open post reservation.
  db.put({
    pk: `USER#${A}`, sk: `POST_RESERVATION#${"1".repeat(32)}`,
    itemType: "POST_RESERVATION", niarimUserId: A,
    reservationId: "1".repeat(32), status: "open", quotaDay: "20260101",
    createdAt: "2026-01-01T00:00:00.000Z", createdAtEpochMs: 0,
    expiresAt: "2027-01-01T00:00:00.000Z",
    expiresAtEpochMs: Date.now() + 60 * 60 * 1000, ttl: 0,
  });
}

function event(
  method: string, path: string, token: string, body?: unknown,
): APIGatewayProxyEventV2 {
  return {
    version: "2.0", routeKey: "$default", rawPath: path, rawQueryString: "",
    headers: { authorization: token },
    requestContext: {
      accountId: "test", apiId: "test", domainName: "example.test",
      domainPrefix: "example",
      http: {
        method, path, protocol: "HTTP/1.1", sourceIp: "127.0.0.1",
        userAgent: "cross-user-test",
      },
      requestId: "cross-user-test", routeKey: "$default", stage: "$default",
      time: "01/Jan/2026:00:00:00 +0000", timeEpoch: 0,
    },
    body: body === undefined ? undefined : JSON.stringify(body),
    isBase64Encoded: false,
  } as APIGatewayProxyEventV2;
}

const call = async (
  method: string, path: string, token: string, body?: unknown,
) => {
  const result = await handler(event(method, path, token, body));
  return {
    status: result.statusCode,
    body: result.body ? JSON.parse(result.body) : null,
    raw: result.body ?? "",
  };
};

beforeEach(() => {
  process.env.TABLE_NAME = "cross-user-test-table";
  process.env.GOOGLE_CLIENT_ID = "cross-user-test-client";
  delete process.env.COIN_REDEMPTION_ENABLED;
  delete process.env.COIN_REDEMPTION_REVIEW_APPROVED;
  delete process.env.COIN_FULL_PREMIUM_MONTH_COINS;
  delete process.env.COIN_PRICE_VERSION;
  seed();
});

describe("BOLA: B cannot read or change A's objects", () => {
  it("owner read works, the other account gets a plain 404", async () => {
    const own = await call("GET", `/me/works/${WORK}`, tokenA);
    expect(own.status).toBe(200);
    expect(own.body.work.title).toBe("Aだけの作品");

    const other = await call("GET", `/me/works/${WORK}`, tokenB);
    expect(other.status).toBe(404);
    expect(other.raw).not.toContain("Aだけの作品");
  });

  it("B cannot edit, retitle, re-tag or sync A's work", async () => {
    expect((await call("PATCH", `/works/${WORK}`, tokenB,
      { title: "乗っ取り" })).status).toBe(403);
    expect((await call("PATCH", `/works/${WORK}/metadata`, tokenB,
      { title: "乗っ取り", description: "x" })).status).toBe(403);
    expect((await call("PATCH", `/works/${WORK}/tags`, tokenB,
      { action: "unlock", tag: "old" })).status).toBe(404);
    expect((await call("POST", `/me/works/${WORK}/youtube-sync`, tokenB,
      { youtubeAccessToken: "b-token" })).status).toBe(404);
    expect((await call("POST", `/me/works/${WORK}/youtube-edit`, tokenB,
      {})).status).toBe(404);

    const work = db.get(`WORK#${WORK}`, "META");
    expect(work?.title).toBe("Aだけの作品");
    expect(work?.authorId).toBe(A);
    expect(work?.lockedTags).toEqual(["old"]);
  });

  it("B cannot register a push token for A", async () => {
    const result = await call("PUT", `/users/${A}/push-token`, tokenB,
      { token: "fcm-token-for-a", platform: "android" });
    expect(result.status).toBe(403);
    expect([...db.items.values()].some(
      (item) => item.itemType === "DEVICE_TOKEN")).toBe(false);
  });

  it("B cancelling A's reservation id leaves A's reservation open", async () => {
    const result = await call(
      "DELETE", `/me/post-reservations/${"1".repeat(32)}`, tokenB);
    expect(result.status).toBe(204);
    expect(db.get(`USER#${A}`, `POST_RESERVATION#${"1".repeat(32)}`)
      ?.status).toBe("open");
  });

  it("per-account reads return only the caller's rows", async () => {
    const rewards = await call("GET", "/me/rewards", tokenB);
    expect(rewards.status).toBe(200);
    expect(rewards.body.balanceCoins).toBe(60000);

    const blocks = await call("GET", "/me/blocks", tokenB);
    expect(blocks.status).toBe(200);
    expect(blocks.body.blockedUserIds).toEqual([]);

    const bookmarks = await call("GET", "/me/bookmarks", tokenB);
    expect(bookmarks.status).toBe(200);
    expect(bookmarks.body.userId).toBe(B);
    expect(bookmarks.body.works).toEqual([]);
  });

  it("A's session secret does not authenticate as B", async () => {
    const forged = `Bearer ns1.${B}.${SECRET_A}`;
    expect((await call("GET", "/me/rewards", forged)).status).toBe(401);
    expect((await call("GET", `/me/works/${WORK}`, forged)).status)
      .toBe(401);
  });
});

describe("tag editing against a moderation hide that lands mid-request", () => {
  it("a non-author tag edit does not slip through after the hide", async () => {
    // A's work is listed and public, so B may edit its tags.
    const work = db.get(`WORK#${WORK}`, "META")!;
    db.put({
      ...work,
      isNiarimPublished: true,
      youtubePrivacyStatus: "public",
      tags: ["old"],
      lockedTags: [],
    });
    // The seed blocks B; a tag editor is not blocked.
    db.items.delete([...db.items.keys()].find(
      (key) => key.includes(`BLOCK#${B}`))!);
    // The operator hides the work after B's read but before B's write:
    // flip the stored row just as the tag UpdateCommand arrives.
    const originalSend = db.send;
    let hidden = false;
    db.send = async (command: unknown) => {
      const input = (command as { input?: Record<string, unknown> }).input;
      if (!hidden &&
          typeof input?.UpdateExpression === "string" &&
          input.UpdateExpression.includes("SET tags")) {
        hidden = true;
        const current = db.get(`WORK#${WORK}`, "META")!;
        db.put({ ...current, moderationHidden: true });
      }
      return originalSend(command);
    };
    try {
      const result = await call("PATCH", `/works/${WORK}/tags`, tokenB,
        { action: "add", tag: "sneaked" });
      // The write condition refuses, the retry re-reads, and the hidden
      // work is a plain 404 for a non-author.
      expect(result.status, JSON.stringify(result.body)).toBe(404);
    } finally {
      db.send = originalSend;
    }
    expect(hidden).toBe(true);
    expect(db.get(`WORK#${WORK}`, "META")?.tags).toEqual(["old"]);
  });
});

describe("BFLA: a normal account cannot use admin or bot functions", () => {
  it.each([
    ["GET", "/admin/reports"],
    ["GET", `/admin/users/${A}`],
    ["POST", `/admin/users/${A}/suspend`],
    ["POST", "/admin/gifts/presents"],
    ["POST", "/admin/gifts/coupons"],
    ["POST", "/admin/triage/token"],
    ["GET", "/triage-bot/reports"],
  ] as const)("%s %s refuses B's session", async (method, path) => {
    const result = await call(method, path, tokenB,
      method === "GET" ? undefined : { reason: "x", coins: 100 });
    expect(result.status).toBeGreaterThanOrEqual(400);
    expect(result.status).toBeLessThan(500);
  });

  it("the refused admin calls changed nothing", async () => {
    await call("POST", `/admin/users/${A}/suspend`, tokenB,
      { reason: "x" });
    await call("POST", "/admin/gifts/presents", tokenB, { coins: 100 });
    expect(db.get(`USER#${A}`, "META")?.postingSuspendedAt).toBeUndefined();
    expect([...db.items.values()].some(
      (item) => item.pk === "OPAL_PRESENT")).toBe(false);
  });
});

describe("BOPLA: fields the client must never set are ignored", () => {
  it("editing a work cannot move authorship or inflate counts", async () => {
    const result = await call("PATCH", `/works/${WORK}`, tokenA, {
      title: "新しい題名",
      authorId: B, likeCount: 999999, bookmarkCount: 999999,
      membershipTier: "premium", isAdmin: true,
      youtubePrivacyStatus: "public",
    });
    expect(result.status).toBe(200);
    const work = db.get(`WORK#${WORK}`, "META");
    expect(work?.title).toBe("新しい題名");
    expect(work?.authorId).toBe(A);
    expect(work?.likeCount).toBe(5);
    expect(work?.bookmarkCount).toBe(4);
    expect(work?.youtubePrivacyStatus).toBe("private");
    expect(db.get(`USER#${A}`, "META")?.membershipTier).toBe("free");
  });

  it("redeeming cannot name another account, price or balance", async () => {
    process.env.COIN_REDEMPTION_ENABLED = "true";
    process.env.COIN_REDEMPTION_REVIEW_APPROVED = "true";
    process.env.COIN_FULL_PREMIUM_MONTH_COINS = "55000";
    process.env.COIN_PRICE_VERSION = "v8-complete-pack-half-20261116";
    const result = await call("POST", "/me/rewards/redeem", tokenB, {
      target: "fullPremium", months: 1,
      priceVersion: "v8-complete-pack-half-20261116",
      requestId: "123e4567-e89b-12d3-a456-426614174000",
      // Mass-assignment attempts: all of these must be ignored.
      niarimUserId: A, userId: A, costCoins: 0, priceCoins: 0,
      balanceCoins: 999999, membershipTier: "premium",
    });
    expect(result.status).toBe(200);
    expect(result.body.costCoins).toBe(55000);
    // B paid the server price; A's wallet and tier are untouched, and
    // the entitlement landed under B only.
    expect(db.get(`USER#${B}`, "COIN_WALLET")?.balanceCoins).toBe(5000);
    expect(db.get(`USER#${A}`, "COIN_WALLET")?.balanceCoins).toBe(999999);
    expect(db.get(`USER#${B}`, "META")?.membershipTier).toBe("free");
    expect(db.get(`USER#${B}`, "ENTITLEMENT#fullPremium")).toBeDefined();
    expect(db.get(`USER#${A}`, "ENTITLEMENT#fullPremium")).toBeUndefined();
  });
});
