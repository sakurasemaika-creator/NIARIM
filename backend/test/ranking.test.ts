import { describe, expect, it } from "vitest";
import {
  currentWindowId,
  isRankingPeriod,
  isoWeekId,
} from "../src/lib/ranking";

describe("ランキング期間の判定", () => {
  it("仕様書の5種類すべてを期間として認める", () => {
    for (const period of ["all", "yearly", "monthly", "weekly", "daily"]) {
      expect(isRankingPeriod(period)).toBe(true);
    }
  });

  it("未知の値は期間ではない", () => {
    expect(isRankingPeriod("bogus")).toBe(false);
  });
});

describe("currentWindowId", () => {
  const t = new Date("2026-09-02T12:34:56Z"); // 水曜日

  it("JST日付はUTC 15:00で翌日に切り替わる", () => {
    const before = new Date("2026-09-01T14:59:59Z");
    const after = new Date("2026-09-01T15:00:00Z");
    expect(currentWindowId("daily", before)).toBe("20260901");
    expect(currentWindowId("daily", after)).toBe("20260902");
  });

  it("週・月・年の境界もJST 0:00", () => {
    const before = new Date("2026-12-31T14:59:59Z");
    const after = new Date("2026-12-31T15:00:00Z");
    expect(currentWindowId("monthly", before)).toBe("202612");
    expect(currentWindowId("monthly", after)).toBe("202701");
    expect(currentWindowId("yearly", before)).toBe("2026");
    expect(currentWindowId("yearly", after)).toBe("2027");
    expect(currentWindowId("weekly", new Date("2026-09-06T14:59:59Z")))
      .toBe("2026W36");
    expect(currentWindowId("weekly", new Date("2026-09-06T15:00:00Z")))
      .toBe("2026W37");
  });

  it("年間は西暦4桁", () => {
    expect(currentWindowId("yearly", t)).toBe("2026");
  });

  it("月間はYYYYMM", () => {
    expect(currentWindowId("monthly", t)).toBe("202609");
  });

  it("デイリーはYYYYMMDD", () => {
    expect(currentWindowId("daily", t)).toBe("20260902");
  });

  it("週間はISO週（月曜始まり）で、同じ週の月曜と日曜が同一IDになる", () => {
    const monday = new Date("2026-08-31T00:00:00Z");
    const sunday = new Date("2026-09-06T14:59:59Z");
    const nextMonday = new Date("2026-09-06T15:00:00Z");
    expect(currentWindowId("weekly", monday)).toBe(
      currentWindowId("weekly", sunday),
    );
    expect(currentWindowId("weekly", nextMonday)).not.toBe(
      currentWindowId("weekly", monday),
    );
  });

  it("ISO週は年をまたぐ週で木曜の属する年を採る", () => {
    // 2027-01-01は金曜。その週の木曜は2026-12-31なので2026年の最終週。
    expect(isoWeekId(new Date("2027-01-01T00:00:00Z")).startsWith("2026")).toBe(
      true,
    );
  });
});
