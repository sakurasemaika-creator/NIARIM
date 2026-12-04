/**
 * ランキング期間と期間の窓ID（8.1節・8.5節）。
 *
 * ライブのランキングはNIARIM独自ブックマークのみで、期間の切り替わりは
 * JST 0:00基準。期間別ブックマークランキング（periodBookmarkRanking.ts）
 * とランキングAPIがこの窓IDを使う。
 *
 * かつてここにあった再生数ランキングの計算（computeRankingScore /
 * computePeriodScore / rollStatsWindows / insertIntoTopList と
 * RANKINGSNAPSHOT スナップショット）は廃止した。再生数ランキングは
 * どの API・アプリからも読まれていなかったため、統計更新バッチから
 * 集計・書き込みごと削除した（2026-12-03）。
 */

/**
 * ランキング期間（1章冒頭・8章・14章）。
 */
export const RANKING_PERIODS = [
  "all",
  "yearly",
  "monthly",
  "weekly",
  "daily",
] as const;
export type RankingPeriod = (typeof RANKING_PERIODS)[number];

export function isRankingPeriod(period: string): period is RankingPeriod {
  return (RANKING_PERIODS as readonly string[]).includes(period);
}

/**
 * 現在の窓ID。JST（日本時間）0:00基準の固定境界で、年=YYYY・月=YYYYMM・週=ISO週・
 * 日=YYYYMMDD。
 */
export function currentWindowId(
  period: Exclude<RankingPeriod, "all">,
  now: Date = new Date(),
): string {
  // ランキング対象期間は日本時間の0:00に切り替わる。
  const jst = new Date(now.getTime() + 9 * 60 * 60 * 1000);
  const iso = jst.toISOString();
  switch (period) {
    case "yearly":
      return iso.slice(0, 4);
    case "monthly":
      return iso.slice(0, 7).replace("-", "");
    case "weekly":
      return isoWeekId(jst);
    case "daily":
      return iso.slice(0, 10).replace(/-/g, "");
  }
}

/** ISO 8601の「年-週番号」（例：2026W36）。週の始まりは月曜。 */
export function isoWeekId(now: Date): string {
  const d = new Date(
    Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()),
  );
  // ISO週：木曜日が属する年をその週の年とする。
  const dayNum = d.getUTCDay() || 7; // 月=1 … 日=7
  d.setUTCDate(d.getUTCDate() + 4 - dayNum);
  const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
  const week = Math.ceil(
    ((d.getTime() - yearStart.getTime()) / 86_400_000 + 1) / 7,
  );
  return `${d.getUTCFullYear()}W${String(week).padStart(2, "0")}`;
}
