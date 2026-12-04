// The owner asked for the daily post limit to change days when YouTube's
// does (2026-11-30: 「YouTubeのapiの投稿1日100本制限って0時区切りでしたっけ？
// これに合わせて欲しいです。」). YouTube Data API quotas, the 100-a-day
// videos.insert bucket included, reset at midnight Pacific Time; the post
// counters used the UTC date (09:00 in Japan) instead.
import { describe, expect, it } from "vitest";
import {
  nextYoutubeQuotaReset,
  youtubeQuotaDay,
} from "../src/lib/youtubeQuotaDay";

const at = (iso: string) => new Date(iso);
const HOUR = 60 * 60 * 1000;

// 「ends each day …」は2026〜2027年の毎時（約17,500回）× youtubeQuotaDay /
// nextYoutubeQuotaReset を回すため、共有VMでは単独でも3.4〜3.9秒かかり、
// CIの並列実行では約7.4秒で既定の5秒タイムアウトに当たった。アサーションの
// 失敗ではなく時間切れだけなので、このテストだけタイムアウトを延ばす。
// 30秒はCIでの最悪の観測値（約7.4秒）の約4倍。
const EXHAUSTIVE_TEST_TIMEOUT = 30_000;

describe("youtubeQuotaDay / nextYoutubeQuotaReset", () => {
  it("changes day at 08:00 UTC in winter (17:00 in Japan)", () => {
    const before = at("2026-12-01T07:59:59.999Z");
    expect(youtubeQuotaDay(before)).toBe("20261130");
    expect(nextYoutubeQuotaReset(before).toISOString()).toBe(
      "2026-12-01T08:00:00.000Z",
    );
    const midnight = at("2026-12-01T08:00:00.000Z");
    expect(youtubeQuotaDay(midnight)).toBe("20261201");
    expect(nextYoutubeQuotaReset(midnight).toISOString()).toBe(
      "2026-12-02T08:00:00.000Z",
    );
  });

  it("changes day at 07:00 UTC in summer (16:00 in Japan)", () => {
    const before = at("2026-07-15T06:59:59.999Z");
    expect(youtubeQuotaDay(before)).toBe("20260714");
    expect(nextYoutubeQuotaReset(before).toISOString()).toBe(
      "2026-07-15T07:00:00.000Z",
    );
    const midnight = at("2026-07-15T07:00:00.000Z");
    expect(youtubeQuotaDay(midnight)).toBe("20260715");
    expect(nextYoutubeQuotaReset(midnight).toISOString()).toBe(
      "2026-07-16T07:00:00.000Z",
    );
  });

  it("is not the UTC date between 00:00 and 08:00 UTC (09:00–17:00 in Japan)", () => {
    const morningInJapan = at("2027-01-01T00:30:00.000Z");
    expect(youtubeQuotaDay(morningInJapan)).toBe("20261231");
    expect(nextYoutubeQuotaReset(morningInJapan).toISOString()).toBe(
      "2027-01-01T08:00:00.000Z",
    );
  });

  it("has a 23-hour day when daylight saving starts (2nd Sunday of March)", () => {
    // 2026-03-08: 02:00 PST becomes 03:00 PDT.
    expect(youtubeQuotaDay(at("2026-03-08T07:59:59.999Z"))).toBe("20260307");
    expect(nextYoutubeQuotaReset(at("2026-03-08T07:59:59.999Z")).toISOString())
      .toBe("2026-03-08T08:00:00.000Z");
    for (const iso of [
      "2026-03-08T08:00:00.000Z", // 00:00 PST
      "2026-03-08T09:59:59.999Z", // 01:59 PST
      "2026-03-08T10:00:00.000Z", // 03:00 PDT
      "2026-03-09T06:59:59.999Z", // 23:59 PDT
    ]) {
      expect(youtubeQuotaDay(at(iso))).toBe("20260308");
      expect(nextYoutubeQuotaReset(at(iso)).toISOString()).toBe(
        "2026-03-09T07:00:00.000Z",
      );
    }
    expect(youtubeQuotaDay(at("2026-03-09T07:00:00.000Z"))).toBe("20260309");
    expect(nextYoutubeQuotaReset(at("2026-03-09T07:00:00.000Z")).toISOString())
      .toBe("2026-03-10T07:00:00.000Z");
    // 2027: March 14.
    expect(nextYoutubeQuotaReset(at("2027-03-14T12:00:00.000Z")).toISOString())
      .toBe("2027-03-15T07:00:00.000Z");
    expect(nextYoutubeQuotaReset(at("2027-03-13T12:00:00.000Z")).toISOString())
      .toBe("2027-03-14T08:00:00.000Z");
  });

  it("has a 25-hour day when daylight saving ends (1st Sunday of November)", () => {
    // 2026-11-01: 02:00 PDT becomes 01:00 PST; 01:00–01:59 comes twice.
    expect(youtubeQuotaDay(at("2026-11-01T06:59:59.999Z"))).toBe("20261031");
    expect(nextYoutubeQuotaReset(at("2026-11-01T06:59:59.999Z")).toISOString())
      .toBe("2026-11-01T07:00:00.000Z");
    for (const iso of [
      "2026-11-01T07:00:00.000Z", // 00:00 PDT
      "2026-11-01T08:30:00.000Z", // 01:30 PDT
      "2026-11-01T09:30:00.000Z", // 01:30 PST
      "2026-11-02T07:59:59.999Z", // 23:59 PST
    ]) {
      expect(youtubeQuotaDay(at(iso))).toBe("20261101");
      expect(nextYoutubeQuotaReset(at(iso)).toISOString()).toBe(
        "2026-11-02T08:00:00.000Z",
      );
    }
    expect(youtubeQuotaDay(at("2026-11-02T08:00:00.000Z"))).toBe("20261102");
    // 2027: November 7.
    expect(nextYoutubeQuotaReset(at("2027-11-07T12:00:00.000Z")).toISOString())
      .toBe("2027-11-08T08:00:00.000Z");
    expect(nextYoutubeQuotaReset(at("2027-11-06T12:00:00.000Z")).toISOString())
      .toBe("2027-11-07T07:00:00.000Z");
  });

  it("crosses the year", () => {
    expect(youtubeQuotaDay(at("2026-12-31T23:00:00.000Z"))).toBe("20261231");
    expect(nextYoutubeQuotaReset(at("2026-12-31T23:00:00.000Z")).toISOString())
      .toBe("2027-01-01T08:00:00.000Z");
    expect(youtubeQuotaDay(at("2027-01-01T08:00:00.000Z"))).toBe("20270101");
  });

  it("ends each day at the next reset, every hour of 2026 and 2027", () => {
    const start = Date.UTC(2026, 0, 1);
    const end = Date.UTC(2028, 0, 1);
    for (let t = start; t < end; t += HOUR - 1000) {
      const now = new Date(t);
      const day = youtubeQuotaDay(now);
      const reset = nextYoutubeQuotaReset(now);
      expect(reset.getTime()).toBeGreaterThan(t);
      expect(reset.getTime() - t).toBeLessThanOrEqual(25 * HOUR);
      expect(youtubeQuotaDay(new Date(reset.getTime() - 1))).toBe(day);
      expect(youtubeQuotaDay(reset)).not.toBe(day);
      // The reset is a midnight on a whole hour (07:00 or 08:00 UTC).
      expect([7, 8]).toContain(reset.getUTCHours());
      expect(reset.getTime() % HOUR).toBe(0);
    }
  }, EXHAUSTIVE_TEST_TIMEOUT);

  it("gives only the change-over Sundays a day that is not 24 hours", () => {
    const lengths = new Map<string, number>();
    let dayStart = nextYoutubeQuotaReset(at("2025-12-31T12:00:00.000Z"));
    while (dayStart.getTime() < Date.UTC(2028, 0, 1)) {
      const next = nextYoutubeQuotaReset(dayStart);
      lengths.set(youtubeQuotaDay(dayStart), (next.getTime() - dayStart.getTime()) / HOUR);
      dayStart = next;
    }
    const unusual = [...lengths].filter(([, hours]) => hours !== 24);
    expect(unusual).toEqual([
      ["20260308", 23],
      ["20261101", 25],
      ["20270314", 23],
      ["20271107", 25],
    ]);
  });
});
