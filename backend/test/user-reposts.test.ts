import { beforeEach, describe, expect, it, vi } from "vitest";
import { BatchGetCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import type { RepostItem, WorkItem } from "../src/lib/types";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
import { getUserReposts } from "../src/api/routes/reposts";
import { handler } from "../src/api/handler";
import { clearAuthorProfileCache } from "../src/lib/authorProfiles";
import { authorRowsReply } from "./helpers/authorRows";
import { recentHidesReply } from "./helpers/recentHides";

const baseWork: WorkItem = {
  itemType: "WORK",
  pk: "WORK#aaaaaaaaaaa",
  sk: "META",
  workId: "aaaaaaaaaaa",
  youtubeVideoId: "aaaaaaaaaaa",
  authorId: "Nauthor",
  youtubeChannelId: "channel",
  // A copy older works may still carry; it is never shown.
  channelName: "Old channel copy",
  channelAvatarUrl: "https://example.invalid/old.png",
  channelInfoCachedAt: "2026-09-01T00:00:00Z",
  title: "Work",
  postedAt: "2026-09-01T00:00:00Z",
  createdAt: "2026-09-01T00:00:00Z",
  youtubeUrl: "",
  thumbnailUrl: "",
  likeCount: 1,
  commentCount: 0,
  lastFetchedAt: "2026-09-01T00:00:00Z",
  bookmarkCount: 0,
  repostCount: 1,
  isNiarimPublished: true,
  youtubePrivacyStatus: "public",
  isShort: false,
  tags: [],
  lockedTags: [],
  gsi3AllPk: "AUTHOR#Nauthor",
  gsi3AllSk: "2026-09-01T00:00:00Z",
};
const work = (id: string, extra: Partial<WorkItem> = {}): WorkItem => ({
  ...baseWork,
  pk: `WORK#${id}`,
  workId: id,
  youtubeVideoId: id,
  ...extra,
});
const repost = (workId: string, repostedAt: string): RepostItem => ({
  itemType: "REPOST",
  pk: "USER#Nfan",
  sk: `REPOST#${workId}`,
  niarimUserId: "Nfan",
  workId,
  repostedAt,
});

const works: Record<string, WorkItem> = {
  older0000aa: work("older0000aa"),
  newer0000bb: work("newer0000bb", { containsGenerativeAiImageOrVideo: true }),
  hidden000cc: work("hidden000cc", { isNiarimPublished: false }),
  ytprivatedd: work("ytprivatedd", { youtubePrivacyStatus: "private" }),
};

/** The table's reply to a BatchGet of WORK keys, from [workOf]. */
const workReads = (c: unknown, workOf: (id: string) => WorkItem | undefined) => {
  if (!(c instanceof BatchGetCommand)) return undefined;
  const keys = c.input.RequestItems?.["test-table"]?.Keys ?? [];
  if (!keys.every((key) => String(key.pk).startsWith("WORK#"))) return undefined;
  return { Responses: { "test-table": keys.flatMap((key) => {
    const item = workOf(String(key.pk).replace("WORK#", ""));
    return item ? [item] : [];
  }) } };
};
/** How many WORK items the reads asked for. */
const workKeysRead = () => send.mock.calls
  .flatMap(([c]) => c instanceof BatchGetCommand ? c.input.RequestItems?.["test-table"]?.Keys ?? [] : [])
  .filter((key) => String(key.pk).startsWith("WORK#")).length;

const authors = {
  Nauthor: { channelName: "Channel now", channelAvatarUrl: "https://example.invalid/now.png" },
};

beforeEach(() => {
  send.mockReset();
  clearAuthorProfileCache();
  process.env.TABLE_NAME = "test-table";
  send.mockImplementation(async (c) => {
    const names = authorRowsReply(c, authors);
    if (names) return names;
    const marks = recentHidesReply(c);
    if (marks) return marks;
    const read = workReads(c, (id) => works[id]);
    if (read) return read;
    if (c instanceof QueryCommand) {
      return {
        Items: [
          repost("older0000aa", "2026-09-02T00:00:00Z"),
          repost("hidden000cc", "2026-09-05T00:00:00Z"),
          repost("newer0000bb", "2026-09-04T00:00:00Z"),
          repost("ytprivatedd", "2026-09-06T00:00:00Z"),
          repost("gone0000000", "2026-09-07T00:00:00Z"),
        ],
      };
    }
    throw new Error("unexpected command");
  });
});

const body = (res: { body?: string }) => JSON.parse(res.body ?? "{}");

describe("GET /users/{id}/reposts", () => {
  it("lists the user's public reposts newest first with the work", async () => {
    const res = await getUserReposts(
      { headers: {} } as APIGatewayProxyEventV2,
      "Nfan",
    );
    const json = body(res);
    expect(json.userId).toBe("Nfan");
    expect(
      json.reposts.map((r: { work: { workId: string } }) => r.work.workId),
    ).toEqual(["newer0000bb", "older0000aa"]);
    expect(json.reposts[0].repostedAt).toBe("2026-09-04T00:00:00Z");
    // The public shape carries the poster's AI declaration so the app's
    // filters apply to reposted works too.
    expect(json.reposts[0].work.containsGenerativeAiImageOrVideo).toBe(true);
    // The author's name and icon are the account's current ones, not the
    // copy an older work still carries; one read serves the whole page.
    expect(json.reposts.map((r: { work: { channelName: string } }) => r.work.channelName))
      .toEqual(["Channel now", "Channel now"]);
    expect(json.reposts[0].work.channelAvatarUrl).toBe("https://example.invalid/now.png");
    const authorReads = send.mock.calls.filter(([c]) => authorRowsReply(c, {}) !== undefined);
    expect(authorReads).toHaveLength(1);
    const query = send.mock.calls
      .map(([c]) => c)
      .find((c) => c instanceof QueryCommand)!;
    expect(query.input.KeyConditionExpression).toBe(
      "pk = :pk AND begins_with(sk, :prefix)",
    );
    expect(query.input.ExpressionAttributeValues).toEqual({
      ":pk": "USER#Nfan",
      ":prefix": "REPOST#",
    });
    expect(query.input.IndexName).toBeUndefined();
  });

  it("a page reads only the works on that page, not every repost the user made", async () => {
    const many = Array.from({ length: 60 }, (_, i) =>
      repost(`work${String(i).padStart(7, "0")}`, `2026-09-01T00:${String(i).padStart(2, "0")}:00Z`));
    send.mockImplementation(async (c) => {
      const names = authorRowsReply(c, authors);
      if (names) return names;
      const marks = recentHidesReply(c);
      if (marks) return marks;
      const read = workReads(c, (id) => id === "work0000058" ? work(id, { isNiarimPublished: false }) : work(id));
      if (read) return read;
      if (c instanceof QueryCommand) return { Items: many };
      throw new Error("unexpected command");
    });
    const first = await getUserReposts({ queryStringParameters: { limit: "25" } } as never, "Nfan");
    expect(workKeysRead()).toBe(25);
    // Newest first; a work hidden since it was reposted leaves a shorter page.
    expect(body(first).reposts.map((r: { work: { workId: string } }) => r.work.workId).slice(0, 2))
      .toEqual(["work0000059", "work0000057"]);
    expect(body(first).reposts).toHaveLength(24);
    expect(body(first).nextCursor).toBe("25");
    send.mockClear();
    const last = await getUserReposts({ queryStringParameters: { limit: "25", cursor: "50" } } as never, "Nfan");
    expect(workKeysRead()).toBe(10);
    expect(body(last).reposts).toHaveLength(10);
    expect(body(last).nextCursor).toBeNull();
  });

  it("is routed without sign-in", async () => {
    const res = await handler({
      requestContext: { http: { method: "GET", path: "/users/Nfan/reposts" } },
      headers: {},
    } as unknown as APIGatewayProxyEventV2);
    expect(res.statusCode).toBe(200);
    expect(body(res).reposts).toHaveLength(2);
  });
});
