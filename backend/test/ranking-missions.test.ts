import { describe, expect, it } from "vitest";
import { currentWindowId } from "../src/lib/ranking";
import {
  BOOKMARK_PERIODS, PERIOD_CLOCK_SKEW_MS, PERIOD_SCORE_TTL_DAYS,
  bookmarkWindowEndMs, bookmarkWindowStartMs, nextBookmarkWindowId,
  previousBookmarkWindowId,
} from "../src/lib/periodBookmarkRanking";
import {
  RANKING_MISSIONS, betterPlacement, parseRankAchievedMask,
  parseRankAchievements, parseRankingPlacement, rankingMissionsReached,
  sidePlaces,
} from "../src/lib/rankingMissions";
import {
  RANKING_SETTLEMENT_GRACE_MS, RANKING_SETTLEMENT_SAFETY_MS,
  latestSettleableWindowId, settlementDeadlineMs,
} from "../src/batch/rankingSettlement";

const JST = 9 * 3_600_000;
const jst = (iso: string) => new Date(Date.parse(iso + "Z") - JST);

describe("calendar windows of the period rankings (JST)", () => {
  it("walks every window from 2026 to 2028 without gaps or overlaps", () => {
    const from = jst("2025-12-29T00:00:00").getTime();
    const until = jst("2029-01-02T00:00:00").getTime();
    for (const period of BOOKMARK_PERIODS) {
      let id = currentWindowId(period, new Date(from));
      let start = bookmarkWindowStartMs(period, id);
      let windows = 0;
      while (start < until) {
        const end = bookmarkWindowEndMs(period, id);
        expect(end).toBeGreaterThan(start);
        expect(currentWindowId(period, new Date(start))).toBe(id);
        expect(currentWindowId(period, new Date(end - 1))).toBe(id);
        const next = nextBookmarkWindowId(period, id);
        expect(bookmarkWindowStartMs(period, next)).toBe(end);
        expect(previousBookmarkWindowId(period, next)).toBe(id);
        // Every window starts at 00:00 JST.
        expect(new Date(start + JST).toISOString().slice(11)).toBe("00:00:00.000Z");
        id = next;
        start = end;
        windows++;
      }
      expect(windows).toBeGreaterThan(period === "yearly" ? 3 : 4);
    }
  });

  it("knows the long ISO year and the month and leap-day lengths", () => {
    // 2026 starts on a Thursday, so it has an ISO week 53.
    expect(currentWindowId("weekly", jst("2026-12-31T12:00:00"))).toBe("2026W53");
    expect(bookmarkWindowStartMs("weekly", "2026W53")).toBe(jst("2026-12-28T00:00:00").getTime());
    expect(nextBookmarkWindowId("weekly", "2026W53")).toBe("2027W01");
    expect(bookmarkWindowEndMs("weekly", "2026W53")).toBe(jst("2027-01-04T00:00:00").getTime());
    expect(previousBookmarkWindowId("weekly", "2026W01")).toBe("2025W52");
    expect(bookmarkWindowStartMs("weekly", "2026W01")).toBe(jst("2025-12-29T00:00:00").getTime());
    expect(() => bookmarkWindowStartMs("weekly", "2027W53")).toThrow();
    expect(nextBookmarkWindowId("daily", "20280228")).toBe("20280229");
    expect(nextBookmarkWindowId("daily", "20270228")).toBe("20270301");
    expect(bookmarkWindowEndMs("monthly", "202802") - bookmarkWindowStartMs("monthly", "202802"))
      .toBe(29 * 86_400_000);
    expect(nextBookmarkWindowId("monthly", "202612")).toBe("202701");
    expect(bookmarkWindowEndMs("yearly", "2028") - bookmarkWindowStartMs("yearly", "2028"))
      .toBe(366 * 86_400_000);
  });

  it("refuses ids that are not a window", () => {
    for (const [period, id] of [
      ["daily", "20260230"], ["daily", "2026-01-01"], ["daily", "202601011"],
      ["weekly", "2026W00"], ["weekly", "2026w05"], ["monthly", "202613"],
      ["monthly", "202600"], ["yearly", "26"], ["yearly", "2026W"],
    ] as const) {
      expect(() => bookmarkWindowStartMs(period, id), `${period} ${id}`).toThrow();
    }
  });
});

describe("when a window is settled", () => {
  it("waits past the bookmark clock skew after the window ends", () => {
    expect(RANKING_SETTLEMENT_GRACE_MS).toBeGreaterThan(PERIOD_CLOCK_SKEW_MS);
    // The day of 2026-03-31 (JST) ends at 2026-04-01 00:00 JST.
    expect(latestSettleableWindowId("daily", jst("2026-04-01T00:09:59"))).toBe("20260330");
    expect(latestSettleableWindowId("daily", jst("2026-04-01T00:10:00"))).toBe("20260331");
    // ...which also closes the month of March and the ISO week 2026W14 is still open.
    expect(latestSettleableWindowId("monthly", jst("2026-04-01T00:10:00"))).toBe("202603");
    expect(latestSettleableWindowId("weekly", jst("2026-04-01T00:10:00"))).toBe("2026W13");
    expect(latestSettleableWindowId("yearly", jst("2027-01-01T00:10:00"))).toBe("2026");
    expect(latestSettleableWindowId("yearly", jst("2027-01-01T00:09:00"))).toBe("2025");
  });

  it("gives up on a window before its first score could have expired", () => {
    for (const period of BOOKMARK_PERIODS) {
      const id = currentWindowId(period, jst("2026-12-31T23:00:00"));
      const start = bookmarkWindowStartMs(period, id);
      const end = bookmarkWindowEndMs(period, id);
      const deadline = settlementDeadlineMs(period, id);
      // A score last written at the start of the window lives this long.
      expect(deadline).toBe(start + PERIOD_SCORE_TTL_DAYS[period] * 86_400_000 -
        RANKING_SETTLEMENT_SAFETY_MS);
      // There is always more than a day to settle it after it closes.
      expect(deadline - end - RANKING_SETTLEMENT_GRACE_MS).toBeGreaterThan(86_400_000);
    }
  });
});

describe("places and tiers of a closed window", () => {
  const entry = (workId: string, score: number, isShort = false) =>
    ({ workId, authorId: "N" + workId, isShort, score });

  it("counts places within each side and lets equal scores share the better place", () => {
    const placed = sidePlaces([
      entry("a", 40), entry("b", 30), entry("c", 30), entry("d", 20),
      entry("p", 25, true), entry("q", 10, true),
    ]);
    expect(Object.fromEntries(placed.map((x) => [x.workId, x.place]))).toEqual({
      a: 1, b: 2, c: 2, d: 4, p: 1, q: 2,
    });
    // The order DynamoDB returns equal scores in does not matter.
    const reversed = sidePlaces([
      entry("d", 20), entry("c", 30), entry("b", 30), entry("a", 40),
    ]);
    expect(reversed.find((x) => x.workId === "b")!.place).toBe(2);
    expect(reversed.find((x) => x.workId === "c")!.place).toBe(2);
  });

  it("needs the place and the bookmarks in the window for each tier", () => {
    const ids = (place: number, bookmarks: number) =>
      rankingMissionsReached(place, bookmarks).map((m) => m.id).sort();
    expect(RANKING_MISSIONS.map((m) => m.id))
      .toEqual(["bookmark_rank_50", "bookmark_rank_10", "bookmark_rank_3", "bookmark_rank_1"]);
    expect(ids(1, 50)).toEqual(["bookmark_rank_1", "bookmark_rank_10", "bookmark_rank_3", "bookmark_rank_50"]);
    expect(ids(1, 49)).toEqual(["bookmark_rank_10", "bookmark_rank_3", "bookmark_rank_50"]);
    expect(ids(1, 4)).toEqual([]);
    expect(ids(3, 30)).toEqual(["bookmark_rank_10", "bookmark_rank_3", "bookmark_rank_50"]);
    expect(ids(4, 500)).toEqual(["bookmark_rank_10", "bookmark_rank_50"]);
    expect(ids(10, 15)).toEqual(["bookmark_rank_10", "bookmark_rank_50"]);
    expect(ids(11, 500)).toEqual(["bookmark_rank_50"]);
    expect(ids(50, 5)).toEqual(["bookmark_rank_50"]);
    expect(ids(51, 500)).toEqual([]);
    expect(ids(0, 50)).toEqual([]);
    expect(ids(1.5, 50)).toEqual([]);
    expect(ids(1, 0)).toEqual([]);
  });

  it("keeps the better placement and the earlier one on a tie", () => {
    const at = (place: number, windowId: string) =>
      ({ period: "daily" as const, windowId, place, periodBookmarks: 20 });
    expect(betterPlacement(undefined, at(5, "20260101"))).toEqual(at(5, "20260101"));
    expect(betterPlacement(at(5, "20260101"), at(3, "20260102"))).toEqual(at(3, "20260102"));
    expect(betterPlacement(at(3, "20260101"), at(3, "20260102"))).toEqual(at(3, "20260101"));
    expect(betterPlacement(at(3, "20260101"), at(7, "20260102"))).toEqual(at(3, "20260101"));
  });

  it("reads only well-formed stored records", () => {
    const good = { period: "weekly", windowId: "2026W53", place: 2, periodBookmarks: 31 };
    expect(parseRankingPlacement(good)).toEqual(good);
    for (const bad of [
      null, [], "x", { ...good, period: "alltime" }, { ...good, windowId: "../" },
      { ...good, place: 0 }, { ...good, place: 2.5 }, { ...good, periodBookmarks: 0 },
    ]) expect(parseRankingPlacement(bad)).toBeUndefined();

    const bits = RANKING_MISSIONS.map((m) => m.bit);
    const all = bits.reduce((sum, bit) => sum + 2 ** bit, 0);
    // Bits of other missions (here bit 0) are not ranking tiers.
    expect(parseRankAchievedMask(all + 1)).toBe(all);
    expect(parseRankAchievedMask(-1)).toBe(0);
    expect(parseRankAchievedMask("8192")).toBe(0);
    expect(parseRankAchievements({ [bits[0]]: good, 0: good, [bits[1]]: { place: 1 } }))
      .toEqual({ [bits[0]]: good });
  });
});
