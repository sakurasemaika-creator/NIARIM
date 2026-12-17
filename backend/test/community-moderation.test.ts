import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { afterEach, describe, expect, it, vi, beforeEach } from "vitest";

const { send, authenticate, getUser, reserveReportQuota } = vi.hoisted(() => ({
  send: vi.fn(), authenticate: vi.fn(), getUser: vi.fn(), reserveReportQuota: vi.fn(),
}));
vi.mock("../src/lib/auth", () => ({ authenticate, getUser }));
vi.mock("../src/lib/reportQuota", () => ({ reserveReportQuota }));

import { ddb } from "../src/lib/dynamo";
import { TABLE_ITEM_TYPE } from "../src/lib/types";
import { blockedFromViewer, blocksAroundAccount, blocksAroundViewer, createBlock, deleteBlock, getMyBlocks, MAX_BLOCK_ROWS_PER_DIRECTION } from "../src/api/routes/blocks";
import { getLatestWorks } from "../src/api/routes/worksLatest";
import { createReport } from "../src/api/routes/reports";
import { clearAuthorProfileCache } from "../src/lib/authorProfiles";

vi.spyOn(ddb, "send").mockImplementation(send);
const viewer = "N" + "a".repeat(32);
const other = "N" + "b".repeat(32);
const unrelated = "N" + "c".repeat(32);
const workId = "X".repeat(11);

function event(body?: Record<string, unknown>, signedIn = true) {
  return {
    headers: signedIn ? { authorization: "mock" } : {},
    body: body && JSON.stringify(body),
    queryStringParameters: {},
  } as APIGatewayProxyEventV2;
}

afterEach(() => vi.useRealTimers());

beforeEach(() => {
  vi.clearAllMocks();
  clearAuthorProfileCache();
  vi.stubEnv("TABLE_NAME", "moderation-test");
  authenticate.mockResolvedValue({ niarimUserId: viewer });
});

describe("community moderation", () => {
  it("blocks and unblocks both views atomically without writing a notification", async () => {
    // Both accounts, then the two follow records (neither follows the other).
    send.mockResolvedValueOnce({ Item: { itemType: TABLE_ITEM_TYPE.User } });
    send.mockResolvedValueOnce({ Item: { itemType: TABLE_ITEM_TYPE.User } });
    send.mockResolvedValueOnce({});
    send.mockResolvedValueOnce({});
    send.mockResolvedValueOnce({});
    await createBlock(event({ blockedUserId: other }));
    const operations = send.mock.calls[4][0].input.TransactItems;
    const writes = operations.filter((item: { Put?: unknown }) => item.Put);
    expect(writes).toHaveLength(2);
    expect(writes.map(({ Put }: { Put: { Item: Record<string, unknown> } }) => Put.Item)).toEqual([
      expect.objectContaining({ pk: "USER#" + viewer, sk: "BLOCK#" + other }),
      expect.objectContaining({ pk: "USER#" + other, sk: "BLOCKED_BY#" + viewer }),
    ]);
    // No follow to end: both follow records are checked to be absent.
    expect(operations.filter((item: { Delete?: unknown }) => item.Delete)).toHaveLength(0);
    send.mockResolvedValueOnce({});
    await deleteBlock(event(), other);
    expect(send.mock.calls[5][0].input.TransactItems).toHaveLength(2);
  });

  it("uses inbound blocks internally without showing callers who blocked them", async () => {
    const incoming = { itemType: TABLE_ITEM_TYPE.Block, blockerId: other, blockedId: viewer };
    // Outbound direction first (none), then the inbound mirrors.
    send.mockResolvedValueOnce({ Items: [] });
    send.mockResolvedValueOnce({ Items: [incoming] });
    expect(await blockedFromViewer(event())).toEqual(new Set([other]));
    expect(send.mock.calls[0][0].input.ConsistentRead).toBe(true);
    expect(send.mock.calls[0][0].input.ProjectionExpression)
      .toBe("itemType, blockerId, blockedId");
    expect(send.mock.calls[0][0].input.Limit).toBe(MAX_BLOCK_ROWS_PER_DIRECTION);

    send.mockResolvedValueOnce({ Items: [] });
    const response = await getMyBlocks(event());
    expect(JSON.parse(response.body!).blockedUserIds).toEqual([]);
    expect(await blockedFromViewer(event(undefined, false))).toEqual(new Set());
  });

  it("tells the viewer's own blocks from blocks by others", async () => {
    const outbound = { itemType: TABLE_ITEM_TYPE.Block, blockerId: viewer, blockedId: other };
    const inbound = { itemType: TABLE_ITEM_TYPE.Block, blockerId: unrelated, blockedId: viewer };
    const mutual = { itemType: TABLE_ITEM_TYPE.Block, blockerId: other, blockedId: viewer };
    send.mockResolvedValueOnce({ Items: [outbound, mutual] });
    send.mockResolvedValueOnce({ Items: [inbound, mutual] });
    expect(await blocksAroundViewer(event())).toEqual({
      byViewer: new Set([other]), ofViewer: new Set([unrelated, other]),
    });
    expect(await blocksAroundViewer(event(undefined, false))).toEqual({
      byViewer: new Set(), ofViewer: new Set(),
    });
  });

  it("omits posts from a blocked creator and hides moderation-stopped posts without changing the author's settings", async () => {
    const publicWork = {
      pk: "WORK#" + workId,
      sk: "META",
      itemType: TABLE_ITEM_TYPE.Work,
      workId,
      authorId: other,
      isNiarimPublished: true,
      youtubePrivacyStatus: "public",
      title: "published",
    };
    const hidden = {
      ...publicWork, pk: "WORK#" + "Y".repeat(11), workId: "Y".repeat(11), authorId: unrelated, moderationHidden: true,
    };
    const visible = { ...publicWork, pk: "WORK#" + "Z".repeat(11), workId: "Z".repeat(11), authorId: unrelated };
    // Half past the hour: one hour of recent-hide marks is read (two in the
    // first 16.5 minutes of an hour), so the calls do not depend on the clock.
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(Date.parse("2027-01-01T10:30:00Z"));
    send
      // Blocks around the viewer: outbound (none), then inbound mirrors.
      .mockResolvedValueOnce({ Items: [] })
      .mockResolvedValueOnce({ Items: [{ itemType: TABLE_ITEM_TYPE.Block, blockerId: other, blockedId: viewer }] })
      .mockResolvedValueOnce({ Items: [publicWork, hidden, visible] })
      .mockResolvedValueOnce({ Responses: { "moderation-test": [publicWork, hidden, visible] } })
      // No work was hidden in the last minutes (lib/recentHides.ts).
      .mockResolvedValueOnce({ Items: [] })
      // The author name of the one work shown (lib/authorProfiles.ts).
      .mockResolvedValueOnce({ Responses: { "moderation-test": [] } });
    const response = await getLatestWorks(event());
    expect(JSON.parse(response.body!).works.map((work: { workId: string }) => work.workId)).toEqual([visible.workId]);
    expect(hidden.isNiarimPublished).toBe(true);
  });

  it("stores a private pending report for a valid creator or public work", async () => {
    getUser.mockResolvedValueOnce({ itemType: TABLE_ITEM_TYPE.User });
    reserveReportQuota.mockResolvedValue(undefined);
    send.mockResolvedValueOnce({});
    await createReport(event({ authorId: other, reason: "  example  " }));
    expect(send.mock.calls[0][0].input.TransactItems.at(-1).Put.Item).toMatchObject({
      targetId: other, pk: "USER#" + other, reporterId: viewer,
      reason: "example", status: "pending", gsi7pk: "REPORT_STATUS#pending",
    });
    send.mockResolvedValueOnce({ Item: {
      itemType: TABLE_ITEM_TYPE.Work, workId, isNiarimPublished: false,
      authorId: other, youtubePrivacyStatus: "public",
    } });
    await expect(createReport(event({ workId, reason: "example" }))).rejects.toMatchObject({ statusCode: 404 });
    expect(reserveReportQuota).toHaveBeenCalledTimes(1);
  });
});

describe("block reads are bounded", () => {
  it("stops at the per-direction cap and still answers", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    const row = (i: number) => ({
      itemType: TABLE_ITEM_TYPE.Block,
      blockerId: `N${String(i).padStart(32, "0")}`,
      blockedId: viewer,
    });
    // Outbound: none. Inbound: a full capped page with more behind it.
    send.mockResolvedValueOnce({ Items: [] });
    send.mockResolvedValueOnce({
      Items: Array.from({ length: MAX_BLOCK_ROWS_PER_DIRECTION }, (_, i) => row(i)),
      LastEvaluatedKey: { pk: "USER#" + viewer, sk: "BLOCKED_BY#more" },
    });
    const result = await blocksAroundAccount(viewer);
    expect(result.ofViewer.size).toBe(MAX_BLOCK_ROWS_PER_DIRECTION);
    expect(result.byViewer.size).toBe(0);
    // Exactly two queries: the capped direction is not paged further.
    expect(send.mock.calls).toHaveLength(2);
    expect(warn).toHaveBeenCalledWith("blocks truncated: BLOCKED_BY#");
    warn.mockRestore();
  });
});
