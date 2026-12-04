import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { BatchGetCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { ApiError } from "../src/lib/response";

const { authenticate, getUser, send } = vi.hoisted(() => ({
  authenticate: vi.fn(),
  getUser: vi.fn(),
  send: vi.fn(),
}));

vi.mock("../src/lib/auth", () => ({ authenticate, getUser }));
vi.mock("../src/lib/dynamo", async (load) => ({
  ...(await load<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
  tableName: () => "test-table",
}));

import { getFollowers, getFollowing, getSocialCounts } from "../src/api/routes/follows";
import { clearAuthorProfileCache } from "../src/lib/authorProfiles";
import { Keys } from "../src/lib/dynamo";

const owner = "N" + "a".repeat(32);
const follower = "N" + "b".repeat(32);
const removed = "N" + "c".repeat(32);
const request = (cursor?: string, limit?: number) => ({
  headers: { authorization: "Bearer owner" },
  queryStringParameters: cursor === undefined && limit === undefined ? undefined
    : { ...(cursor === undefined ? {} : { cursor }), ...(limit === undefined ? {} : { limit: String(limit) }) },
}) as unknown as APIGatewayProxyEventV2;

/** Accounts the BatchGet of profiles finds; [removed] has none. */
const accounts: Record<string, Record<string, unknown>> = {
  [follower]: {
    pk: Keys.user(follower).pk, itemType: "USER", niarimUserId: follower,
    channelName: "Alice", channelAvatarUrl: "https://example.com/a.png",
  },
};
const profileReply = (command: BatchGetCommand) => ({
  Responses: { "test-table": (command.input.RequestItems!["test-table"].Keys ?? [])
    .flatMap((key) => accounts[String(key.pk).slice("USER#".length)] ?? []) },
});

describe("follower directory access", () => {
  beforeEach(() => {
    vi.resetAllMocks();
    clearAuthorProfileCache();
    authenticate.mockResolvedValue({ niarimUserId: owner });
  });

  it("requires authentication and ownership before reading relationships", async () => {
    authenticate.mockRejectedValueOnce(new ApiError(401, "unauthenticated"));
    await expect(getFollowers(request(), owner)).rejects.toMatchObject({ statusCode: 401 });
    await expect(getFollowers(request(), follower)).rejects.toMatchObject({ statusCode: 403 });
    expect(send).not.toHaveBeenCalled();
    expect(getUser).not.toHaveBeenCalled();
  });

  it("returns only profile fields and scopes every page to the same owner", async () => {
    const third = "N" + "d".repeat(32);
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof BatchGetCommand) return profileReply(command);
      const query = command as QueryCommand;
      const records = [follower, removed, third].map((id) => ({ followerId: id }));
      const start = query.input.ExclusiveStartKey?.sk;
      const rest = start ? records.filter((r) => `FOLLOWER#${r.followerId}` > String(start)) : records;
      return { Items: rest.slice(0, query.input.Limit) };
    });

    const first = await getFollowers(request(undefined, 2), owner);
    expect(first.headers?.["cache-control"]).toBe("no-store");
    // The removed account is left out of the page; the cursor still moves on.
    expect(JSON.parse(first.body!)).toEqual({
      followers: [{ niarimUserId: follower, channelName: "Alice" }],
      nextCursor: removed,
    });
    const query = send.mock.calls[0][0] as QueryCommand;
    expect(query).toBeInstanceOf(QueryCommand);
    expect(query.input).toMatchObject({
      ExpressionAttributeValues: { ":pk": Keys.user(owner).pk, ":prefix": "FOLLOWER#" },
      Limit: 3,
    });
    expect(query.input.ConsistentRead).toBeUndefined();

    send.mockClear();
    const second = await getFollowers(request(removed, 2), owner);
    const next = send.mock.calls[0][0] as QueryCommand;
    expect(next.input.ExclusiveStartKey).toEqual(Keys.followerRecord(owner, removed));
    expect(JSON.parse(second.body!)).toEqual({ followers: [], nextCursor: null });
  });

  it("pages the accounts the owner follows, read strongly, with names from the account rows", async () => {
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof BatchGetCommand) return profileReply(command);
      return { Items: [{ targetId: follower }, { targetId: removed }] };
    });
    const page = await getFollowing(request(), owner);
    expect(JSON.parse(page.body!)).toEqual({
      followerId: owner,
      following: [{ niarimUserId: follower, channelName: "Alice", channelAvatarUrl: "https://example.com/a.png" }],
      nextCursor: null,
    });
    const query = send.mock.calls[0][0] as QueryCommand;
    expect(query.input).toMatchObject({
      ExpressionAttributeValues: { ":pk": Keys.user(owner).pk, ":prefix": "FOLLOWING#" },
      ConsistentRead: true,
      Limit: 26,
    });
    await expect(getFollowing(request("bad"), owner)).rejects.toMatchObject({ statusCode: 400 });
    await expect(getFollowing(request(undefined, 26), owner)).rejects.toMatchObject({ statusCode: 400 });
    await expect(getFollowing(request(), follower)).rejects.toMatchObject({ statusCode: 403 });
  });

  it("rejects invalid cursors and keeps public profile totals available", async () => {
    await expect(getFollowers(request("invalid"), owner)).rejects.toMatchObject({ statusCode: 400 });
    expect(send).not.toHaveBeenCalled();
    getUser.mockResolvedValue({ followerCount: 4, followingCount: 2 });
    const counts = await getSocialCounts(request(), owner);
    expect(JSON.parse(counts.body!)).toEqual({ followerCount: 4, followingCount: 2 });
  });
});
