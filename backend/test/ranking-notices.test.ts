// The notice an author gets when a closed bookmark ranking settles with their
// work placed in it (owner decision 「アプリ内のお知らせとプッシュ通知」):
// one in-app notice per work and window, pushed through the table stream,
// never twice for a window settled again, and with the place, period and
// side the device writes into the push text.
import { createHash } from "node:crypto";
import type { DynamoDBRecord } from "aws-lambda";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const { push, authenticate } = vi.hoisted(() => ({ push: vi.fn(), authenticate: vi.fn() }));
vi.mock("../src/lib/push", () => ({ sendPushToUser: push }));
vi.mock("../src/lib/auth", () => ({ authenticate }));

import { ddb, Keys } from "../src/lib/dynamo";
import {
  communityActivityType, communityKinds, handleNotificationStream,
} from "../src/lib/communityNotifications";
import {
  RANKING_NOTICE_ITEM_TYPE, RANKING_NOTICE_KIND, rankingNoticeEventId,
  rankingNoticeFields, storeRankingNotice,
} from "../src/lib/rankingNotices";
import { bookmarkPeriodPartitionOf, type BookmarkPeriod } from "../src/lib/periodBookmarkRanking";
import { runRankingSettlementStep, settleRankingWindow } from "../src/batch/rankingSettlement";
import { getMyMissionActivity } from "../src/api/routes/creatorMissionActivity";

const JST = 9 * 3_600_000;
const jst = (iso: string) => new Date(Date.parse(iso + "Z") - JST);
const ownerOf = (workId: string) =>
  "N" + createHash("md5").update(workId).digest("hex");

let fake: FakeDynamo;

beforeEach(() => {
  process.env.TABLE_NAME = "test";
  fake = new FakeDynamo();
  vi.spyOn(ddb, "send").mockImplementation(fake.send as never);
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.spyOn(console, "log").mockImplementation(() => {});
  vi.spyOn(console, "warn").mockImplementation(() => {});
  push.mockReset().mockResolvedValue(undefined);
  authenticate.mockReset();
});
afterEach(() => {
  vi.useRealTimers();
  vi.restoreAllMocks();
});

function author(id: string, erasing = false) {
  fake.put({
    ...Keys.user(id), itemType: "USER", niarimUserId: id,
    ...(erasing ? { erasureReceipt: "receipt" } : {}),
  });
}

function work(workId: string, value: number, options: { isShort?: boolean; owner?: string } = {}) {
  const owner = options.owner ?? ownerOf(workId);
  author(owner);
  fake.put({
    ...Keys.work(workId), itemType: "WORK", workId, authorId: owner,
    title: "Title " + workId, isShort: options.isShort ?? false,
    isNiarimPublished: true, youtubePrivacyStatus: "public",
    gsi2pk: "BOOKMARK_RANKING", gsi2sk: value, bookmarkCount: value,
  });
  score(workId, "daily", "20260512", value);
}

function score(workId: string, period: BookmarkPeriod, windowId: string, value: number) {
  fake.put({
    ...Keys.periodBookmarkScore(workId, period, windowId),
    itemType: "BOOKMARK_PERIOD_SCORE", workId, period, windowId,
    gsi2pk: bookmarkPeriodPartitionOf(period, windowId), gsi2sk: value, score: value,
    ttl: 4_000_000_000,
  });
}

const notices = () => [...fake.items.values()].filter((item) =>
  item.itemType === communityActivityType && item.kind === RANKING_NOTICE_KIND);
const noticeOf = (workId: string) => notices().find((n) => n.workId === workId);

/** The INSERT stream record of a stored row, as DynamoDB sends it. */
function insert(row: Record<string, unknown>): DynamoDBRecord {
  const image = Object.fromEntries(Object.entries(row).map(([k, v]) => [k,
    typeof v === "boolean" ? { BOOL: v } :
      typeof v === "number" ? { N: String(v) } : { S: String(v) }]));
  return { eventSource: "aws:dynamodb", eventName: "INSERT", dynamodb: {
    SequenceNumber: "1", NewImage: image as never,
  } };
}

function seedDay() {
  work("Landscape01", 60);
  work("Landscape02", 30);
  work("Landscape03", 30);
  work("Landscape04", 4); // Fewer than the 5 bookmarks a placement needs.
  work("Portrait001", 20, { isShort: true });
  work("Erasing0001", 45, { owner: ownerOf("Nerasing") });
  author(ownerOf("Nerasing"), true);
}

describe("ranking notices", () => {
  it("are the plaza's activity rows of a kind the stream delivers", () => {
    expect(RANKING_NOTICE_ITEM_TYPE).toBe(communityActivityType);
    expect(communityKinds).toContain(RANKING_NOTICE_KIND);
  });

  it("gives each placed work's author one notice for the window, with its place", async () => {
    vi.setSystemTime(jst("2026-05-12T12:00:00"));
    expect(await runRankingSettlementStep(jst("2026-05-12T12:00:00"))).toBe("started");
    seedDay();
    vi.setSystemTime(jst("2026-05-13T00:10:00"));
    expect(await runRankingSettlementStep(jst("2026-05-13T00:10:00"))).toBe("settled");
    const state = fake.get("BATCHSTATE#RANKING_SETTLEMENT", "META") as Record<string, any>;
    expect(state.lastWindow).toMatchObject({ placedWorks: 5, notifiedWorks: 4, skippedAccounts: 1 });

    const end = "2026-05-12T15:00:00.000Z"; // 2026-05-13 00:00 JST
    expect(noticeOf("Landscape01")).toMatchObject({
      ...Keys.missionActivity(ownerOf("Landscape01"), Date.parse(end),
        rankingNoticeEventId("daily", "20260512", "Landscape01")),
      eventId: "ranking_daily_20260512_Landscape01",
      displayKey: "ranking_daily_20260512_Landscape01",
      occurredAt: end, workId: "Landscape01", workTitle: "Title Landscape01",
      rankPeriod: "daily", rankWindowId: "20260512", rankPlace: 1,
      rankSide: "landscape", periodBookmarks: 60, pushPending: true,
    });
    // Equal scores share the better place, behind the erasing account's work.
    expect(noticeOf("Landscape02")).toMatchObject({ rankPlace: 3 });
    expect(noticeOf("Landscape03")).toMatchObject({ rankPlace: 3 });
    expect(noticeOf("Portrait001")).toMatchObject({ rankPlace: 1, rankSide: "portrait" });
    // Too few bookmarks for a placement, and an account being erased: none.
    expect(noticeOf("Landscape04")).toBeUndefined();
    expect(noticeOf("Erasing0001")).toBeUndefined();
    // The in-app list keeps them 30 days from when they were written.
    expect(noticeOf("Landscape01")!.ttl)
      .toBe(Math.ceil((jst("2026-05-13T00:10:00").getTime() + 30 * 86_400_000) / 1000));

    // Settled again (overlapping ticks, a retry): nothing new, nothing pushed again.
    const before = structuredClone([...fake.items.entries()]);
    expect(await settleRankingWindow("daily", "20260512")).toMatchObject({ notifiedWorks: 0 });
    expect([...fake.items.entries()]).toEqual(before);
  });

  it("is pushed only when the window closed within a day", async () => {
    author(ownerOf("Landscape01"));
    const notice = {
      owner: ownerOf("Landscape01"), workId: "Landscape01", period: "daily" as const,
      windowId: "20260512", place: 2, side: "landscape" as const, periodBookmarks: 9,
    };
    vi.setSystemTime(jst("2026-05-15T00:10:00"));
    expect(await storeRankingNotice(notice)).toBe("stored");
    expect(noticeOf("Landscape01")).not.toHaveProperty("pushPending");
    // Kept 30 days from when it was written, not from the window's end.
    expect(noticeOf("Landscape01")!.ttl)
      .toBe(Math.ceil((jst("2026-05-15T00:10:00").getTime() + 30 * 86_400_000) / 1000));
    expect(await storeRankingNotice(notice)).toBe("known");
    expect(notices()).toHaveLength(1);
  });

  it("is pushed once with the place, period and side, and opens the work", async () => {
    vi.setSystemTime(jst("2026-05-13T00:10:00"));
    work("Landscape01", 60);
    await storeRankingNotice({
      owner: ownerOf("Landscape01"), workId: "Landscape01", workTitle: "Title Landscape01",
      period: "weekly", windowId: "2026W20", place: 10, side: "landscape", periodBookmarks: 15,
    });
    const row = noticeOf("Landscape01")!;
    expect(await handleNotificationStream([insert(row)])).toEqual({ batchItemFailures: [] });
    expect(push).toHaveBeenCalledTimes(1);
    expect(push).toHaveBeenCalledWith(ownerOf("Landscape01"), expect.objectContaining({
      androidBodyLocKey: "push_ranking_placed", deviceHandled: true, allowLegacy: false,
      data: {
        targetRoute: "/community/work/Landscape01", type: "rankingPlaced",
        owner: ownerOf("Landscape01"), eventId: row.eventId, displayKey: row.eventId,
        occurredAt: row.occurredAt, rankPeriod: "weekly", rankPlace: "10",
        rankSide: "landscape", niarimNoticeVersion: "1",
      },
    }));
    // The stream may hand the same record again: the claim stops a second push.
    await handleNotificationStream([insert(row)]);
    expect(push).toHaveBeenCalledTimes(1);
  });

  it("is not pushed when the work is no longer public", async () => {
    vi.setSystemTime(jst("2026-05-13T00:10:00"));
    work("Landscape01", 60);
    await storeRankingNotice({
      owner: ownerOf("Landscape01"), workId: "Landscape01", period: "daily",
      windowId: "20260512", place: 1, side: "landscape", periodBookmarks: 60,
    });
    const row = noticeOf("Landscape01")!;
    fake.put({ ...fake.get("WORK#Landscape01", "META")!, moderationHidden: true });
    await handleNotificationStream([insert(row)]);
    expect(push).not.toHaveBeenCalled();
  });

  it("is listed in the app with the work and where it placed", async () => {
    vi.setSystemTime(jst("2026-05-13T00:10:00"));
    work("Portrait001", 20, { isShort: true });
    const owner = ownerOf("Portrait001");
    await storeRankingNotice({
      owner, workId: "Portrait001", workTitle: "Title Portrait001", period: "monthly",
      windowId: "202605", place: 3, side: "portrait", periodBookmarks: 30,
    });
    authenticate.mockResolvedValue({ niarimUserId: owner });
    const reply = await getMyMissionActivity({
      headers: {}, queryStringParameters: { includeCommunity: "true" },
    } as unknown as Parameters<typeof getMyMissionActivity>[0]);
    expect(JSON.parse(reply.body!).events).toEqual([{
      eventId: "ranking_monthly_202605_Portrait001", kind: "rankingPlaced",
      occurredAt: "2026-05-31T15:00:00.000Z", workId: "Portrait001",
      workTitle: "Title Portrait001", rankPeriod: "monthly", rankWindowId: "202605",
      rankPlace: 3, rankSide: "portrait", targetRoute: "/community/work/Portrait001",
    }]);
  });

  it("reads only valid ranking fields", () => {
    const valid = { rankPeriod: "yearly", rankWindowId: "2026", rankPlace: 50, rankSide: "portrait" };
    expect(rankingNoticeFields(valid)).toEqual({ period: "yearly", windowId: "2026", place: 50, side: "portrait" });
    for (const broken of [
      { rankPeriod: "hourly" }, { rankWindowId: "x" }, { rankPlace: 0 }, { rankPlace: 51 },
      { rankPlace: 2.5 }, { rankPlace: "3" }, { rankSide: "square" },
    ]) {
      expect(rankingNoticeFields({ ...valid, ...broken }), JSON.stringify(broken)).toBeUndefined();
    }
  });

  it("claims with the same condition as the other notices", async () => {
    // Guards the reuse of `deliver`: a push is claimed before it is sent.
    vi.setSystemTime(jst("2026-05-13T00:10:00"));
    work("Landscape01", 60);
    await storeRankingNotice({
      owner: ownerOf("Landscape01"), workId: "Landscape01", period: "daily",
      windowId: "20260512", place: 1, side: "landscape", periodBookmarks: 60,
    });
    const sent = vi.mocked(ddb.send);
    sent.mockClear();
    await handleNotificationStream([insert(noticeOf("Landscape01")!)]);
    const commands = sent.mock.calls.map(([command]) => command);
    expect(commands.some((c) => c instanceof GetCommand && c.input.ConsistentRead === true)).toBe(true);
    expect(commands.some((c) => c instanceof UpdateCommand &&
      c.input.ConditionExpression === "pushPending = :pending")).toBe(true);
    expect(noticeOf("Landscape01")).not.toHaveProperty("pushPending");
  });
});
