import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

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

const {
  send,
  tryAuthenticate,
  authenticate,
  getUser,
  ownListPage,
  blockedFromViewer,
  isBlockedBetween,
  readWorksById,
  withAuthors,
} = vi.hoisted(() => ({
  send: vi.fn(),
  tryAuthenticate: vi.fn(),
  authenticate: vi.fn(),
  getUser: vi.fn(),
  ownListPage: vi.fn(),
  blockedFromViewer: vi.fn(),
  isBlockedBetween: vi.fn(),
  readWorksById: vi.fn(),
  withAuthors: vi.fn(),
}));

vi.mock("../src/lib/dynamo", async (load) => ({
  ...(await load<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({ tryAuthenticate, authenticate, getUser }));
vi.mock("../src/lib/ownLists", async (load) => ({
  ...(await load<typeof import("../src/lib/ownLists")>()),
  ownListPage,
}));
vi.mock("../src/api/routes/blocks", async (load) => ({
  ...(await load<typeof import("../src/api/routes/blocks")>()),
  blockedFromViewer,
  isBlockedBetween,
}));
vi.mock("../src/lib/plazaIndexes", async (load) => ({
  ...(await load<typeof import("../src/lib/plazaIndexes")>()),
  readWorksById,
}));
vi.mock("../src/lib/authorProfiles", async (load) => ({
  ...(await load<typeof import("../src/lib/authorProfiles")>()),
  withAuthors,
}));

import {
  getUserBookmarks,
  setMyBookmarkVisibility,
} from "../src/api/routes/bookmarks";

beforeEach(() => {
  vi.stubEnv("TABLE_NAME", "test-table");
  // Reset one-time responses as well as call history: a queued response from
  // a previous privacy scenario must not leak into the next one.
  vi.resetAllMocks();
  ownListPage.mockResolvedValue({ page: [], nextCursor: null });
  blockedFromViewer.mockResolvedValue(new Set());
  isBlockedBetween.mockResolvedValue(false);
  readWorksById.mockResolvedValue(new Map());
  withAuthors.mockImplementation(async (works: unknown[]) => works);
});

afterEach(() => {
  vi.unstubAllEnvs();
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
  expect(ownListPage).toHaveBeenCalledTimes(1);
  expect(send).not.toHaveBeenCalled();
});

it("rechecks visibility after hydrating works and author metadata", async () => {
  tryAuthenticate.mockResolvedValueOnce({ niarimUserId: "viewer" });
  getUser.mockResolvedValueOnce({ bookmarksPublic: true })
    .mockResolvedValueOnce({ bookmarksPublic: false });
  ownListPage.mockResolvedValueOnce({
    page: [{ workId: "saved-work", at: "2026-12-08T00:00:00.000Z" }],
    nextCursor: null,
  });
  readWorksById.mockResolvedValueOnce(new Map([["saved-work", {
    itemType: "WORK",
    workId: "saved-work",
    authorId: "creator",
    title: "Private after request",
    postedAt: "2026-12-01T00:00:00.000Z",
    youtubeUrl: "https://www.youtube.com/watch?v=saved-work",
    thumbnailUrl: "https://example.invalid/thumb.jpg",
    bookmarkCount: 1,
    repostCount: 0,
    isShort: false,
    isNiarimPublished: true,
    moderationHidden: false,
    youtubePrivacyStatus: "public",
    tags: [],
    lockedTags: [],
  }]]));
  const event = { headers: {} } as Parameters<typeof getUserBookmarks>[0];

  await expect(getUserBookmarks(event, "author")).rejects.toMatchObject({
    statusCode: 403,
  });
  expect(readWorksById).toHaveBeenCalledTimes(1);
  expect(withAuthors).toHaveBeenCalledTimes(1);
  expect(getUser).toHaveBeenCalledTimes(2);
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
