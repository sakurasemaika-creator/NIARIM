// Ranking missions are settled from the CLOSED daily/weekly/monthly/yearly
// bookmark rankings, once per window, by the minute job (owner decision:
// 「２は案A：今の期間別のブックマーク数で判定するように作り直して、ミッションを出して」).
import { TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";
import { ddb, Keys } from "../src/lib/dynamo";
import {
  bookmarkPeriodPartitionOf, type BookmarkPeriod,
} from "../src/lib/periodBookmarkRanking";
import { CREATOR_MISSIONS } from "../src/lib/missionCatalog";
import {
  runRankingSettlementStep, settleRankingWindow,
  type RankingSettlementState,
} from "../src/batch/rankingSettlement";

const JST = 9 * 3_600_000;
const jst = (iso: string) => new Date(Date.parse(iso + "Z") - JST);
const bit = (id: string) => CREATOR_MISSIONS.find((m) => m.id === id)!.bit;
const mask = (...ids: string[]) => ids.reduce((sum, id) => sum + 2 ** bit(id), 0);
const ALL = ["bookmark_rank_50", "bookmark_rank_10", "bookmark_rank_3", "bookmark_rank_1"];

let fake: FakeDynamo;
let send: ReturnType<typeof vi.spyOn>;

beforeEach(() => {
  process.env.TABLE_NAME = "test";
  fake = new FakeDynamo();
  send = vi.spyOn(ddb, "send").mockImplementation(fake.send as never);
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.spyOn(console, "log").mockImplementation(() => {});
  vi.spyOn(console, "warn").mockImplementation(() => {});
});
afterEach(() => {
  vi.useRealTimers();
  vi.restoreAllMocks();
});

/** Runs one minute tick at a JST wall-clock time. */
async function tick(at: string) {
  const now = jst(at);
  vi.setSystemTime(now);
  return runRankingSettlementStep(now);
}

function author(id: string, erasing = false) {
  fake.put({
    ...Keys.user(id), itemType: "USER", niarimUserId: id,
    ...(erasing ? { erasureReceipt: "receipt" } : {}),
  });
}

type WorkOptions = {
  authorId?: string; isShort?: boolean; privacy?: string;
  hidden?: boolean; published?: boolean;
};
function work(workId: string, options: WorkOptions = {}) {
  const authorId = options.authorId ?? "N" + workId;
  author(authorId);
  fake.put({
    ...Keys.work(workId), itemType: "WORK", workId, authorId,
    title: "title " + workId, isShort: options.isShort ?? false,
    isNiarimPublished: options.published ?? true,
    youtubePrivacyStatus: options.privacy ?? "public",
    ...(options.hidden ? { moderationHidden: true } : {}),
    gsi2pk: "BOOKMARK_RANKING", gsi2sk: 0, bookmarkCount: 0,
  });
}

function score(workId: string, period: BookmarkPeriod, windowId: string, value: number) {
  fake.put({
    ...Keys.periodBookmarkScore(workId, period, windowId),
    itemType: "BOOKMARK_PERIOD_SCORE", workId, period, windowId,
    gsi2pk: bookmarkPeriodPartitionOf(period, windowId), gsi2sk: value, score: value,
    ttl: 4_000_000_000,
  });
}

const record = (workId: string, authorId = "N" + workId) =>
  fake.get(`USER#${authorId}`, `MISSION_WORK#${workId}`);
const state = () => fake.get("BATCHSTATE#RANKING_SETTLEMENT", "META") as
  RankingSettlementState | undefined;

/** The landscape and portrait works of the day 2026-05-12 (JST). */
function seedDay() {
  const day = "20260512";
  for (const [id, value, options] of [
    ["landscape01", 60, {}],
    ["erasing0001", 45, { authorId: "Nerasing" }],
    ["landscape02", 30, {}],
    ["landscape03", 30, {}],
    ["landscape08", 14, {}],
    ["landscape09", 4, {}],
    ["portrait001", 20, { isShort: true }],
    ["hiddenwork1", 100, { hidden: true }],
    ["unlisted001", 90, { privacy: "unlisted" }],
    ["privatework", 80, { privacy: "private" }],
    ["unpublished", 75, { published: false }],
  ] as Array<[string, number, WorkOptions]>) {
    work(id, options);
    score(id, "daily", day, value);
  }
  author("Nerasing", true);
  // A deleted work keeps its score item until it expires.
  score("deletedwork", "daily", day, 70);
}

describe("settling the closed period rankings", () => {
  it("starts from the windows that close after the first run", async () => {
    work("landscape01");
    score("landscape01", "daily", "20260511", 80);
    expect(await tick("2026-05-12T12:00:00")).toBe("started");
    expect(state()!.settled).toEqual({
      daily: "20260511", weekly: "2026W19", monthly: "202604", yearly: "2025",
    });
    // Nothing that ended before the job existed is paid.
    expect(record("landscape01")).toBeUndefined();
    expect(await tick("2026-05-12T12:01:00")).toBe("idle");
  });

  it("records each tier once, by the place within the side, after the grace", async () => {
    await tick("2026-05-12T12:00:00");
    seedDay();
    // Until the grace has passed, a late bookmark can still be counted.
    expect(await tick("2026-05-13T00:09:59")).toBe("idle");
    score("landscape08", "daily", "20260512", 15);
    expect(await tick("2026-05-13T00:10:00")).toBe("settled");
    expect(state()!.settled.daily).toBe("20260512");
    expect(state()!.lastWindow).toMatchObject({
      period: "daily", windowId: "20260512",
      rankedWorks: 8, placedWorks: 7, recordedWorks: 6, skippedAccounts: 1,
    });

    const at = (place: number, periodBookmarks: number) =>
      ({ period: "daily", windowId: "20260512", place, periodBookmarks });
    // The unlisted work ranks first; landscape01 is second.
    expect(record("unlisted001")).toMatchObject({
      rankAchievedMask: mask(...ALL), rankBest: at(1, 90),
    });
    expect(record("landscape01")).toMatchObject({
      itemType: "CREATOR_WORK_MISSIONS_V1", claimedMask: 0, totalMissionCoins: 0,
      revision: 1,
      rankAchievedMask: mask("bookmark_rank_50", "bookmark_rank_10", "bookmark_rank_3"),
      rankBest: at(2, 60),
    });
    // Equal scores share the better place: both are fourth, behind the
    // erasing account's work, which is still counted in the places.
    for (const id of ["landscape02", "landscape03"]) {
      expect(record(id)).toMatchObject({
        rankAchievedMask: mask("bookmark_rank_50", "bookmark_rank_10"),
        rankBest: at(4, 30),
      });
    }
    // Sixth with 15 bookmarks in the day: top 10 and top 50.
    expect(record("landscape08")).toMatchObject({
      rankAchievedMask: mask("bookmark_rank_50", "bookmark_rank_10"), rankBest: at(6, 15),
    });
    // Too few bookmarks in the window for any tier.
    expect(record("landscape09")).toBeUndefined();
    // Portrait works are placed among portrait works.
    expect(record("portrait001")).toMatchObject({
      rankAchievedMask: mask("bookmark_rank_50", "bookmark_rank_10"), rankBest: at(1, 20),
    });
    // Hidden, private, unpublished and deleted works are never
    // recorded, and an account being erased gets nothing new.
    for (const id of ["hiddenwork1", "privatework", "unpublished", "deletedwork"]) {
      expect(record(id)).toBeUndefined();
    }
    expect(record("erasing0001", "Nerasing")).toBeUndefined();

    // Settling the same window again changes nothing.
    const before = structuredClone([...fake.items.entries()]);
    expect(await settleRankingWindow("daily", "20260512")).toMatchObject({ recordedWorks: 0 });
    expect([...fake.items.entries()]).toEqual(before);
    expect(await tick("2026-05-13T00:11:00")).toBe("idle");
  });

  it("settles overlapping runs of the same tick once", async () => {
    await tick("2026-05-12T12:00:00");
    seedDay();
    vi.setSystemTime(jst("2026-05-13T00:10:00"));
    const outcomes = await Promise.all([
      runRankingSettlementStep(jst("2026-05-13T00:10:00")),
      runRankingSettlementStep(jst("2026-05-13T00:10:00")),
    ]);
    expect(outcomes.sort()).toEqual(["conflict", "settled"]);
    expect(record("landscape01")).toMatchObject({ revision: 1, rankAchievedMask: mask("bookmark_rank_50", "bookmark_rank_10", "bookmark_rank_3") });
    expect(state()!.settled.daily).toBe("20260512");
    expect(await tick("2026-05-13T00:11:00")).toBe("idle");
  });

  it("catches up missed ticks one window at a time and skips expired windows", async () => {
    await tick("2026-05-12T12:00:00");
    seedDay();
    work("later000013");
    score("later000013", "daily", "20260513", 50);
    work("later000014");
    score("later000014", "daily", "20260514", 50);
    // The job did not run for three days.
    const outcomes = [];
    for (let minute = 0; minute < 5; minute++) {
      outcomes.push(await tick(`2026-05-15T20:0${minute}:00`));
    }
    // 20260512 and 20260513 could have lost scores by 18:00 on the 15th.
    expect(outcomes).toEqual(["expired", "expired", "settled", "idle", "idle"]);
    expect(state()!.skipped).toEqual([
      { period: "daily", windowId: "20260512", at: jst("2026-05-15T20:00:00").toISOString() },
      { period: "daily", windowId: "20260513", at: jst("2026-05-15T20:01:00").toISOString() },
    ]);
    expect(record("landscape01")).toBeUndefined();
    expect(record("later000013")).toBeUndefined();
    expect(record("later000014")).toMatchObject({ rankBest: { windowId: "20260514", place: 1 } });
    // The 15th itself closes at midnight.
    expect(await tick("2026-05-16T00:10:00")).toBe("settled");
  });

  it("settles the day, the week and the month that close together", async () => {
    // 2026-06-01 (JST) is a Monday: the day 0531, the week 2026W22 and the
    // month 202605 all close at its midnight.
    await tick("2026-05-31T12:00:00");
    work("landscape02");
    work("rival000001");
    score("landscape02", "daily", "20260531", 20);
    score("rival000001", "daily", "20260531", 25);
    score("landscape02", "weekly", "2026W22", 55);
    score("rival000001", "weekly", "2026W22", 54);
    score("landscape02", "monthly", "202605", 120);
    score("rival000001", "monthly", "202605", 300);
    expect(await tick("2026-06-01T00:10:00")).toBe("settled");
    expect(record("landscape02")).toMatchObject({
      rankAchievedMask: mask("bookmark_rank_50", "bookmark_rank_10"),
      rankBest: { period: "daily", place: 2, periodBookmarks: 20 },
    });
    expect(await tick("2026-06-01T00:11:00")).toBe("settled");
    const weekly = { period: "weekly", windowId: "2026W22", place: 1, periodBookmarks: 55 };
    expect(record("landscape02")).toMatchObject({
      rankAchievedMask: mask(...ALL), rankBest: weekly,
      rankAchievements: {
        [bit("bookmark_rank_50")]: { period: "daily", windowId: "20260531" },
        [bit("bookmark_rank_1")]: weekly,
      },
    });
    expect(await tick("2026-06-01T00:12:00")).toBe("settled");
    // Second in the month adds nothing and keeps the best place.
    expect(record("landscape02")).toMatchObject({ revision: 2, rankBest: weekly });
    // First in the day already; the month adds the top-1 tier (50 bookmarks).
    expect(record("rival000001")).toMatchObject({
      rankAchievedMask: mask(...ALL),
      rankBest: { period: "daily", windowId: "20260531", place: 1 },
      rankAchievements: {
        [bit("bookmark_rank_3")]: { period: "weekly", place: 2 },
        [bit("bookmark_rank_1")]: { period: "monthly", windowId: "202605", place: 1 },
      },
    });
    expect(await tick("2026-06-01T00:13:00")).toBe("idle");
    expect(state()!.settled).toMatchObject({
      daily: "20260531", weekly: "2026W22", monthly: "202605",
    });
  });

  it("keeps claims made while it records a new tier", async () => {
    await tick("2026-05-12T12:00:00");
    seedDay();
    const claimed = mask("bookmark_rank_50");
    fake.put({
      ...Keys.creatorWorkMissionState("Nlandscape02", "landscape02"),
      itemType: "CREATOR_WORK_MISSIONS_V1", claimedMask: claimed, revision: 3,
      totalMissionCoins: 35, claimedAt: { 13: 1 }, pendingCoins: {},
      rankAchievedMask: claimed,
      rankAchievements: {
        13: { period: "daily", windowId: "20260509", place: 40, periodBookmarks: 6 },
      },
    });
    // A claim of another per-work mission lands between the settlement's
    // read and its write.
    let raced = false;
    send.mockImplementation(async (command: unknown) => {
      const items = (command as TransactWriteCommand).input?.TransactItems;
      if (!raced && command instanceof TransactWriteCommand &&
          items?.[0]?.Update?.Key?.sk === "MISSION_WORK#landscape02") {
        raced = true;
        const current = record("landscape02")!;
        fake.put({ ...current, claimedMask: (current.claimedMask as number) + 1,
          totalMissionCoins: 45, revision: 4 });
      }
      return fake.send(command);
    });
    expect(await tick("2026-05-13T00:10:00")).toBe("settled");
    expect(raced).toBe(true);
    expect(record("landscape02")).toMatchObject({
      claimedMask: claimed + 1, totalMissionCoins: 45, revision: 5,
      rankAchievedMask: mask("bookmark_rank_50", "bookmark_rank_10"),
      rankAchievements: {
        // The first placement that reached a tier stays.
        13: { windowId: "20260509", place: 40 },
        14: { windowId: "20260512", place: 4 },
      },
      rankBest: { windowId: "20260512", place: 4 },
    });
  });

  it("refuses to settle a window that has not ended", async () => {
    vi.setSystemTime(jst("2026-05-12T23:59:59"));
    await expect(settleRankingWindow("daily", "20260512")).rejects.toThrow(/has not ended/);
    await expect(settleRankingWindow("weekly", "2026W20")).rejects.toThrow(/has not ended/);
  });
});
