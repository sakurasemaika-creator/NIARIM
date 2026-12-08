import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

const bookmarkSource = readFileSync(
  resolve(__dirname, "../src/api/routes/bookmarks.ts"),
  "utf8",
);
const handlerSource = readFileSync(
  resolve(__dirname, "../src/api/handler.ts"),
  "utf8",
);
const profileSource = readFileSync(
  resolve(__dirname, "../src/api/routes/userWorks.ts"),
  "utf8",
);

describe("private bookmark collection contract", () => {
  it("exposes only the authenticated owner's bookmark-list handler", () => {
    expect(bookmarkSource).toContain("export async function getMyBookmarks");
    expect(bookmarkSource).not.toContain("getUserBookmarks");
    expect(bookmarkSource).not.toContain("bookmarksPublic");
    expect(bookmarkSource).not.toContain("setMyBookmarkVisibility");
    expect(handlerSource).toContain('route("GET", "/me/bookmarks"');
    expect(handlerSource).not.toContain('route("GET", "/users/{id}/bookmarks"');
    expect(handlerSource).not.toContain('route("POST", "/me/bookmarks-visibility"');
    expect(profileSource).not.toContain("bookmarksPublic");
  });

  it("uses the work publication fields as the visibility source of truth", () => {
    expect(bookmarkSource).toContain("function isWorkPublic(work: WorkItem)");
    expect(bookmarkSource).toContain("work.isNiarimPublished &&");
    expect(bookmarkSource).toContain('work.youtubePrivacyStatus !== "private"');
    expect(bookmarkSource).toContain('work.youtubePrivacyStatus !== "deleted"');
  });

  it("retains a redacted placeholder without exposing hidden work metadata", () => {
    expect(bookmarkSource).toContain("toUnavailableWork(entry.workId)");
    expect(bookmarkSource).toContain("isWorkPublic(raw as WorkItem)");
  });

  it("does not allow a new bookmark on a hidden work for a non-author", () => {
    expect(bookmarkSource).toContain(
      "!isPublic && work.authorId !== auth.niarimUserId && !isBookmarked",
    );
  });

  it("still allows an existing bookmark to be removed after the work becomes hidden", () => {
    const guard = bookmarkSource.indexOf(
      "!isPublic && work.authorId !== auth.niarimUserId && !isBookmarked",
    );
    const removeBranch = bookmarkSource.indexOf("if (isBookmarked)", guard);
    expect(guard).toBeGreaterThanOrEqual(0);
    expect(removeBranch).toBeGreaterThan(guard);
  });
});

const {
  authenticate,
  ownListPage,
  blockedFromViewer,
  readWorksById,
  withAuthors,
} = vi.hoisted(() => ({
  authenticate: vi.fn(),
  ownListPage: vi.fn(),
  blockedFromViewer: vi.fn(),
  readWorksById: vi.fn(),
  withAuthors: vi.fn(),
}));

vi.mock("../src/lib/dynamo", async (load) => ({
  ...(await load<typeof import("../src/lib/dynamo")>()),
  ddb: { send: vi.fn() },
}));
vi.mock("../src/lib/auth", () => ({ authenticate }));
vi.mock("../src/lib/ownLists", async (load) => ({
  ...(await load<typeof import("../src/lib/ownLists")>()),
  ownListPage,
}));
vi.mock("../src/api/routes/blocks", async (load) => ({
  ...(await load<typeof import("../src/api/routes/blocks")>()),
  blockedFromViewer,
  isBlockedBetween: vi.fn().mockResolvedValue(false),
}));
vi.mock("../src/lib/plazaIndexes", async (load) => ({
  ...(await load<typeof import("../src/lib/plazaIndexes")>()),
  readWorksById,
}));
vi.mock("../src/lib/authorProfiles", async (load) => ({
  ...(await load<typeof import("../src/lib/authorProfiles")>()),
  withAuthors,
}));

import { getMyBookmarks } from "../src/api/routes/bookmarks";

const owner = "N" + "a".repeat(32);
const event = (query?: Record<string, string>) => ({
  headers: { authorization: "Bearer owner" },
  queryStringParameters: query,
}) as unknown as Parameters<typeof getMyBookmarks>[0];
const publicWork = (workId: string) => ({
  itemType: "WORK",
  workId,
  authorId: "creator",
  title: "Saved work",
  postedAt: "2026-12-01T00:00:00.000Z",
  youtubeUrl: `https://www.youtube.com/watch?v=${workId}`,
  thumbnailUrl: "https://example.invalid/thumb.jpg",
  bookmarkCount: 1,
  repostCount: 0,
  isShort: false,
  isNiarimPublished: true,
  moderationHidden: false,
  youtubePrivacyStatus: "public",
  tags: [],
  lockedTags: [],
});

beforeEach(() => {
  vi.stubEnv("TABLE_NAME", "test-table");
  vi.resetAllMocks();
  authenticate.mockResolvedValue({ niarimUserId: owner });
  ownListPage.mockResolvedValue({ page: [], nextCursor: null });
  blockedFromViewer.mockResolvedValue(new Set());
  readWorksById.mockResolvedValue(new Map());
  withAuthors.mockImplementation(async (works: unknown[]) => works);
});

afterEach(() => {
  vi.unstubAllEnvs();
});

it("queries only the signed-in user's own list and returns an empty first page", async () => {
  const response = await getMyBookmarks(event({ limit: "10" }));
  expect(response.statusCode).toBe(200);
  expect(JSON.parse(response.body ?? "{}")).toMatchObject({
    userId: owner,
    works: [],
    nextCursor: null,
  });
  expect(ownListPage).toHaveBeenCalledWith(
    expect.objectContaining({
      pk: `USER#${owner}`,
      prefix: "BOOKMARK#",
      timePrefix: "BOOKMARK_TIME#",
    }),
    undefined,
    10,
  );
  expect(blockedFromViewer).not.toHaveBeenCalled();
  expect(readWorksById).not.toHaveBeenCalled();
});

it("hydrates only the requested page of the owner's saved works", async () => {
  ownListPage.mockResolvedValueOnce({
    page: [{ workId: "saved-work", at: "2026-12-08T00:00:00.000Z" }],
    nextCursor: "next-page",
  });
  readWorksById.mockResolvedValueOnce(new Map([["saved-work", publicWork("saved-work")]]));

  const response = await getMyBookmarks(event());
  expect(response.statusCode).toBe(200);
  expect(JSON.parse(response.body ?? "{}")).toMatchObject({
    userId: owner,
    works: [{ workId: "saved-work" }],
    nextCursor: "next-page",
  });
  expect(readWorksById).toHaveBeenCalledWith(["saved-work"], { consistent: "list" });
  expect(withAuthors).toHaveBeenCalledTimes(1);
});
