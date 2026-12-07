// Blocking ends the follows between the two accounts in both directions, in
// the block's own transaction with the follower/following counts, and
// unblocking does not bring them back (owner decision 2026-12-04).
import type { APIGatewayProxyEventV2, APIGatewayProxyStructuredResultV2 } from "aws-lambda";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const mocks = vi.hoisted(() => ({ signedIn: "" }));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({ niarimUserId: mocks.signedIn, googleSub: "sub", membershipTier: "free" })),
  tryAuthenticate: vi.fn(async () => null),
  getUser: vi.fn(async () => undefined),
  cacheChannelInfo: vi.fn(async () => {}),
}));

import { ddb, Keys } from "../src/lib/dynamo";
import { handler } from "../src/api/handler";

const fake = new FakeDynamo();
vi.spyOn(ddb, "send").mockImplementation(fake.send as never);

const alice = "N" + "a".repeat(32);
const bob = "N" + "b".repeat(32);
const carol = "N" + "c".repeat(32);

async function call(as: string, method: string, path: string, body?: unknown) {
  mocks.signedIn = as;
  const response = await handler({
    requestContext: { http: { method, path } },
    headers: { authorization: "Bearer token" },
    body: body === undefined ? undefined : JSON.stringify(body),
  } as unknown as APIGatewayProxyEventV2) as APIGatewayProxyStructuredResultV2;
  return { status: response.statusCode, body: JSON.parse(response.body || "{}") };
}

const counts = (id: string) => {
  const user = fake.get(`USER#${id}`, "META");
  return { followers: user?.followerCount, following: user?.followingCount };
};
const follows = (follower: string, target: string) =>
  Boolean(fake.get(Keys.followerRecord(target, follower).pk, Keys.followerRecord(target, follower).sk)) ||
  Boolean(fake.get(Keys.followingRecord(follower, target).pk, Keys.followingRecord(follower, target).sk));

describe("blocking ends follows both ways", () => {
  beforeEach(() => {
    vi.stubEnv("TABLE_NAME", "block-test");
    fake.items.clear();
    for (const id of [alice, bob, carol]) {
      fake.put({ ...Keys.user(id), itemType: "USER", niarimUserId: id, followerCount: 0, followingCount: 0 });
    }
  });

  it("removes both follows and their counts, and unblocking does not restore them", async () => {
    expect((await call(alice, "POST", `/users/${bob}/follow`)).body).toEqual({ following: true });
    expect((await call(bob, "POST", `/users/${alice}/follow`)).body).toEqual({ following: true });
    expect((await call(carol, "POST", `/users/${alice}/follow`)).body).toEqual({ following: true });
    expect(counts(alice)).toEqual({ followers: 2, following: 1 });
    expect(counts(bob)).toEqual({ followers: 1, following: 1 });

    expect((await call(alice, "POST", "/blocks", { blockedUserId: bob })).status).toBe(201);
    expect(follows(alice, bob)).toBe(false);
    expect(follows(bob, alice)).toBe(false);
    expect(counts(alice)).toEqual({ followers: 1, following: 0 });
    expect(counts(bob)).toEqual({ followers: 0, following: 0 });
    // A third account's follow is untouched.
    expect(follows(carol, alice)).toBe(true);
    expect(fake.get(`USER#${alice}`, `BLOCK#${bob}`)).toMatchObject({ blockerId: alice, blockedId: bob });

    // Neither can follow the other while blocked.
    expect((await call(bob, "POST", `/users/${alice}/follow`)).status).toBe(403);
    expect((await call(alice, "POST", `/users/${bob}/follow`)).status).toBe(403);

    expect((await call(alice, "DELETE", `/blocks/${bob}`)).status).toBe(200);
    expect(follows(alice, bob)).toBe(false);
    expect(follows(bob, alice)).toBe(false);
    expect(counts(alice)).toEqual({ followers: 1, following: 0 });
    expect(counts(bob)).toEqual({ followers: 0, following: 0 });
    // After unblocking, following again works and counts once.
    expect((await call(bob, "POST", `/users/${alice}/follow`)).body).toEqual({ following: true });
    expect(counts(alice)).toEqual({ followers: 2, following: 0 });
  });

  it("is idempotent and also ends a follow that is still there from before a repeated block", async () => {
    expect((await call(alice, "POST", "/blocks", { blockedUserId: bob })).status).toBe(201);
    expect(counts(alice)).toEqual({ followers: 0, following: 0 });
    // A follow left over from before this change (written directly).
    fake.put({ ...Keys.followerRecord(alice, bob), itemType: "FOLLOWER_RECORD", targetId: alice, followerId: bob });
    fake.put({ ...Keys.followingRecord(bob, alice), itemType: "FOLLOWING_RECORD", followerId: bob, targetId: alice });
    fake.put({ ...fake.get(`USER#${alice}`, "META")!, followerCount: 1 });
    fake.put({ ...fake.get(`USER#${bob}`, "META")!, followingCount: 1 });
    expect((await call(alice, "POST", "/blocks", { blockedUserId: bob })).status).toBe(201);
    expect(follows(bob, alice)).toBe(false);
    expect(counts(alice)).toEqual({ followers: 0, following: 0 });
    expect(counts(bob)).toEqual({ followers: 0, following: 0 });
  });

  it("keeps a count at zero instead of going below it", async () => {
    fake.put({ ...Keys.followerRecord(bob, alice), itemType: "FOLLOWER_RECORD", targetId: bob, followerId: alice });
    fake.put({ ...Keys.followingRecord(alice, bob), itemType: "FOLLOWING_RECORD", followerId: alice, targetId: bob });
    expect((await call(alice, "POST", "/blocks", { blockedUserId: bob })).status).toBe(201);
    expect(follows(alice, bob)).toBe(false);
    expect(counts(alice)).toEqual({ followers: 0, following: 0 });
    expect(counts(bob)).toEqual({ followers: 0, following: 0 });
  });

  it("a follow that races a block is refused by the follow transaction", async () => {
    // The block commits after the follow's pre-check read no block.
    const blocks = await import("../src/api/routes/blocks");
    const check = vi.spyOn(blocks, "isBlockedBetween").mockResolvedValueOnce(false);
    fake.put({ ...Keys.block(bob, alice), itemType: "BLOCK", blockerId: bob, blockedId: alice });
    const reply = await call(alice, "POST", `/users/${bob}/follow`);
    check.mockRestore();
    expect(reply.body).toEqual({ following: false, conflict: true });
    expect(follows(alice, bob)).toBe(false);
    expect(counts(bob)).toEqual({ followers: 0, following: 0 });
  });

  it("refuses unknown and erased accounts without writing", async () => {
    const before = fake.items.size;
    expect((await call(alice, "POST", "/blocks", { blockedUserId: "N" + "0".repeat(32) })).status).toBe(404);
    fake.put({ ...fake.get(`USER#${carol}`, "META")!, erasureReceipt: "r" });
    expect((await call(alice, "POST", "/blocks", { blockedUserId: carol })).status).toBe(404);
    expect(fake.items.size).toBe(before);
  });
});
