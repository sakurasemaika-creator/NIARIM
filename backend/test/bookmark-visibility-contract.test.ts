import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { beforeEach, describe, expect, it, vi } from "vitest";

const source = readFileSync(
  resolve(__dirname, "../src/api/routes/bookmarks.ts"),
  "utf8",
);

describe("bookmark visibility contract", () => {
  it("uses the work publication fields as the visibility source of truth", () => {
    expect(source).toContain("function isWorkPublic(work: WorkItem)");
    expect(source).toContain("work.isNiarimPublished &&");
    expect(source).toContain('work.youtubePrivacyStatus !== "private"');
    expect(source).toContain('work.youtubePrivacyStatus !== "deleted"');
  });

  it("retains a redacted placeholder without exposing hidden work metadata", () => {
    expect(source).toContain("toUnavailableWork(entry.workId)");
    expect(source).toContain("isWorkPublic(raw as WorkItem)");
    expect(source).not.toContain("publicWorks");
  });

  it("does not allow a new bookmark on a hidden work for a non-author", () => {
    expect(source).toContain(
      "!isPublic && work.authorId !== auth.niarimUserId && !isBookmarked",
    );
  });

  it("still allows an existing bookmark to be removed after the work becomes hidden", () => {
    const guard = source.indexOf(
      "!isPublic && work.authorId !== auth.niarimUserId && !isBookmarked",
    );
    const removeBranch = source.indexOf("if (isBookmarked)", guard);
    expect(guard).toBeGreaterThanOrEqual(0);
    expect(removeBranch).toBeGreaterThan(guard);
  });

  it("defaults an unset bookmark visibility preference to private", () => {
    expect(source).toContain("owner.bookmarksPublic === true");
  });

  it("updates visibility only on the authenticated user's own META record", () => {
    expect(source).toContain('UpdateExpression: "SET bookmarksPublic = :value"');
    expect(source).toContain(
      'ConditionExpression: "itemType = :user AND attribute_not_exists(erasureReceipt)"',
    );
  });

  it("rechecks visibility after assembling work and author metadata", () => {
    const assembled = source.indexOf(
      "const hydratedWorks = await withAuthors(bookmarkWorks)",
    );
    const rechecked = source.indexOf(
      "const latestOwner = await getUser(targetUserId)",
      assembled,
    );
    const returned = source.indexOf("return ok({", rechecked);
    expect(assembled).toBeGreaterThanOrEqual(0);
    expect(rechecked).toBeGreaterThan(assembled);
    expect(returned).toBeGreaterThan(rechecked);
    expect(source.slice(rechecked, returned)).toContain(
      "if (!isOwner && !latestBookmarksPublic)",
    );
  });
});

const { send, tryAuthenticate, authenticate, getUser } = vi.hoisted(() => ({
  send: vi.fn(),
  tryAuthenticate: vi.fn(),
  authenticate: vi.fn(),
  getUser: vi.fn(),
}));

vi.mock("../src/lib/dynamo", async (load) => ({
  ...(await load<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({ tryAuthenticate, authenticate, getUser }));

import {
  getUserBookmarks,
  setMyBookmarkVisibility,
} from "../src/api/routes/bookmarks";

beforeEach(() => {
  vi.clearAllMocks();
});

it("keeps unset or private bookmark lists inaccessible to other viewers", async () => {
  tryAuthenticate.mockResolvedValueOnce(null).mockResolvedValueOnce({
    niarimUserId: "viewer",
  });
  getUser.mockResolvedValueOnce({}).mockResolvedValueOnce({ bookmarksPublic: false });
  const event = { headers: {} } as Parameters<typeof getUserBookmarks>[0];

  for (let i = 0; i < 2; i++) {
    await expect(getUserBookmarks(event, "author")).rejects.toMatchObject({
      statusCode: 403,
    });
  }
  expect(send).not.toHaveBeenCalled();
});

it("lets the owner read their bookmark list while it is private", async () => {
  tryAuthenticate.mockResolvedValueOnce({ niarimUserId: "author" });
  getUser.mockResolvedValue({ bookmarksPublic: false });
  send.mockResolvedValueOnce({ Items: [] });
  const event = { headers: {} } as Parameters<typeof getUserBookmarks>[0];

  const response = await getUserBookmarks(event, "author");
  expect(response.statusCode).toBe(200);
  expect(JSON.parse(response.body ?? "{}")).toMatchObject({
    userId: "author",
    bookmarksPublic: false,
    works: [],
    nextCursor: null,
  });
});

it("stops a public-list request if the owner switches to private while it is paging", async () => {
  tryAuthenticate.mockResolvedValueOnce({ niarimUserId: "viewer" });
  getUser.mockResolvedValueOnce({ bookmarksPublic: true })
    .mockResolvedValueOnce({ bookmarksPublic: false });
  send.mockResolvedValueOnce({ Items: [] });
  const event = { headers: {} } as Parameters<typeof getUserBookmarks>[0];

  await expect(getUserBookmarks(event, "author")).rejects.toMatchObject({
    statusCode: 403,
  });
  expect(send).toHaveBeenCalledTimes(1);
});

it("lets another viewer read the bookmark list only after it is made public", async () => {
  tryAuthenticate.mockResolvedValueOnce({ niarimUserId: "viewer" });
  getUser.mockResolvedValue({ bookmarksPublic: true });
  send.mockResolvedValueOnce({ Items: [] });
  const event = { headers: {} } as Parameters<typeof getUserBookmarks>[0];

  const response = await getUserBookmarks(event, "author");
  expect(response.statusCode).toBe(200);
  expect(JSON.parse(response.body ?? "{}")).toMatchObject({
    userId: "author",
    bookmarksPublic: true,
    works: [],
    nextCursor: null,
  });
});

it("stores the visibility choice for the signed-in account", async () => {
  authenticate.mockResolvedValueOnce({ niarimUserId: "author" });
  send.mockResolvedValueOnce({});
  const event = {
    headers: {},
    body: JSON.stringify({ bookmarksPublic: true }),
  } as Parameters<typeof setMyBookmarkVisibility>[0];

  const response = await setMyBookmarkVisibility(event);
  expect(response.statusCode).toBe(200);
  expect(JSON.parse(response.body ?? "{}")).toEqual({ bookmarksPublic: true });
  expect(send).toHaveBeenCalledTimes(1);
  const command = send.mock.calls[0][0];
  expect(command.input.Key).toEqual({ pk: "USER#author", sk: "META" });
  expect(command.input.ExpressionAttributeValues[":value"]).toBe(true);
});
