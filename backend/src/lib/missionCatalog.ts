/**
 * Versioned owner-updated creator-mission coin amounts. Rules are versioned
 * and sourced in code. They are NEVER
 * triggered by locally reported work time or YouTube engagement metrics.
 *
 * Account-lifetime missions and per-published-work missions use separate,
 * compact DynamoDB claim bitmasks. IDs/bits are stable across releases.
 * A claimed amount is stored in the wallet and must never be recalculated.
 *
 * This catalog alone does not enable payments or mission claims.
 */
export type MissionKind =
  | "verifiedEditSeconds" | "workBookmarks" | "qualifiedWorks"
  | "followers" | "niarimBookmarkRanking" | "workReposts";

export interface MissionDefinition {
  id: string;
  /** Bit indices are stable, max 52 for an exactly representable JS integer. */
  bit: number;
  kind: MissionKind;
  required: number;
  /** Five-coin denominations: each harder goal awards at least 5 more. */
  coins: number;
  /** true: claimed once per WORK, false: claimed once per NIARIM User ID */
  perWork: boolean;
  eachWorkBookmarks?: number;
}

export const MISSION_CATALOG_VERSION = "creator-v11-reposts" as const;
const originalMissions: readonly MissionDefinition[] = [
  { id: "edit_1h", bit: 0, kind: "verifiedEditSeconds", required: 3600, coins: 10, perWork: false },
  { id: "edit_5h", bit: 1, kind: "verifiedEditSeconds", required: 18000, coins: 15, perWork: false },
  { id: "edit_20h", bit: 2, kind: "verifiedEditSeconds", required: 72000, coins: 25, perWork: false },
  { id: "edit_50h", bit: 3, kind: "verifiedEditSeconds", required: 180000, coins: 30, perWork: false },
  { id: "edit_100h", bit: 4, kind: "verifiedEditSeconds", required: 360000, coins: 35, perWork: false },
  { id: "edit_10h", bit: 17, kind: "verifiedEditSeconds", required: 36000, coins: 20, perWork: false },
  { id: "edit_250h", bit: 18, kind: "verifiedEditSeconds", required: 900000, coins: 40, perWork: false },
  { id: "edit_500h", bit: 19, kind: "verifiedEditSeconds", required: 1800000, coins: 45, perWork: false },
  { id: "edit_1000h", bit: 20, kind: "verifiedEditSeconds", required: 3600000, coins: 50, perWork: false },
  { id: "edit_2500h", bit: 21, kind: "verifiedEditSeconds", required: 9000000, coins: 55, perWork: false },
  { id: "edit_5000h", bit: 22, kind: "verifiedEditSeconds", required: 18000000, coins: 60, perWork: false },
  { id: "edit_10000h", bit: 23, kind: "verifiedEditSeconds", required: 36000000, coins: 65, perWork: false },
  { id: "edit_25000h", bit: 24, kind: "verifiedEditSeconds", required: 90000000, coins: 70, perWork: false },
  { id: "edit_50000h", bit: 25, kind: "verifiedEditSeconds", required: 180000000, coins: 75, perWork: false },
  { id: "edit_100000h", bit: 26, kind: "verifiedEditSeconds", required: 360000000, coins: 80, perWork: false },
  { id: "followers_10", bit: 10, kind: "followers", required: 10, coins: 10, perWork: false },
  { id: "followers_50", bit: 11, kind: "followers", required: 50, coins: 15, perWork: false },
  { id: "followers_100", bit: 12, kind: "followers", required: 100, coins: 20, perWork: false },
  { id: "followers_500", bit: 27, kind: "followers", required: 500, coins: 25, perWork: false },
  { id: "followers_1000", bit: 28, kind: "followers", required: 1000, coins: 30, perWork: false },
  { id: "followers_5000", bit: 29, kind: "followers", required: 5000, coins: 35, perWork: false },
  { id: "followers_10000", bit: 30, kind: "followers", required: 10000, coins: 40, perWork: false },
  { id: "followers_50000", bit: 31, kind: "followers", required: 50000, coins: 45, perWork: false },
  { id: "followers_100000", bit: 32, kind: "followers", required: 100000, coins: 50, perWork: false },
  { id: "followers_250000", bit: 33, kind: "followers", required: 250000, coins: 55, perWork: false },
  { id: "followers_500000", bit: 34, kind: "followers", required: 500000, coins: 60, perWork: false },
  { id: "followers_1000000", bit: 35, kind: "followers", required: 1000000, coins: 65, perWork: false },
  { id: "work_posted", bit: 0, kind: "workBookmarks", required: 0, coins: 10, perWork: true },
  { id: "work_bookmarks_20", bit: 1, kind: "workBookmarks", required: 20, coins: 20, perWork: true },
  { id: "work_bookmarks_30", bit: 2, kind: "workBookmarks", required: 30, coins: 25, perWork: true },
  { id: "work_bookmarks_40", bit: 3, kind: "workBookmarks", required: 40, coins: 30, perWork: true },
  { id: "work_bookmarks_60", bit: 4, kind: "workBookmarks", required: 60, coins: 40, perWork: true },
  { id: "work_bookmarks_70", bit: 8, kind: "workBookmarks", required: 70, coins: 45, perWork: true },
  { id: "work_bookmarks_80", bit: 9, kind: "workBookmarks", required: 80, coins: 50, perWork: true },
  { id: "work_bookmarks_90", bit: 10, kind: "workBookmarks", required: 90, coins: 55, perWork: true },
  { id: "work_bookmarks_150", bit: 11, kind: "workBookmarks", required: 150, coins: 65, perWork: true },
  { id: "work_bookmarks_200", bit: 12, kind: "workBookmarks", required: 200, coins: 70, perWork: true },
  { id: "work_bookmarks_250", bit: 17, kind: "workBookmarks", required: 250, coins: 75, perWork: true },
  { id: "work_bookmarks_300", bit: 18, kind: "workBookmarks", required: 300, coins: 80, perWork: true },
  { id: "work_bookmarks_350", bit: 19, kind: "workBookmarks", required: 350, coins: 85, perWork: true },
  { id: "work_bookmarks_400", bit: 20, kind: "workBookmarks", required: 400, coins: 90, perWork: true },
  { id: "work_bookmarks_450", bit: 21, kind: "workBookmarks", required: 450, coins: 95, perWork: true },
  { id: "work_bookmarks_600", bit: 22, kind: "workBookmarks", required: 600, coins: 105, perWork: true },
  { id: "work_bookmarks_700", bit: 23, kind: "workBookmarks", required: 700, coins: 110, perWork: true },
  { id: "work_bookmarks_800", bit: 24, kind: "workBookmarks", required: 800, coins: 115, perWork: true },
  { id: "work_bookmarks_900", bit: 25, kind: "workBookmarks", required: 900, coins: 120, perWork: true },
  { id: "work_bookmarks_10", bit: 5, kind: "workBookmarks", required: 10, coins: 15, perWork: true },
  { id: "work_bookmarks_50", bit: 6, kind: "workBookmarks", required: 50, coins: 35, perWork: true },
  { id: "work_bookmarks_100", bit: 7, kind: "workBookmarks", required: 100, coins: 60, perWork: true },
  { id: "work_bookmarks_500", bit: 46, kind: "workBookmarks", required: 500, coins: 100, perWork: true },
  { id: "work_bookmarks_1000", bit: 47, kind: "workBookmarks", required: 1000, coins: 125, perWork: true },
  { id: "bookmark_rank_50", bit: 13, kind: "niarimBookmarkRanking", required: 50, coins: 35, perWork: true },
  { id: "bookmark_rank_10", bit: 14, kind: "niarimBookmarkRanking", required: 10, coins: 80, perWork: true },
  { id: "bookmark_rank_3", bit: 15, kind: "niarimBookmarkRanking", required: 3, coins: 130, perWork: true },
  { id: "bookmark_rank_1", bit: 16, kind: "niarimBookmarkRanking", required: 1, coins: 205, perWork: true },
];

// Reposts use their own per-work state key, so each keeps the corresponding
// bookmark bit position and reward without changing any existing claim bits.
export const REPOST_MISSIONS: readonly MissionDefinition[] = originalMissions
  .filter(m => m.kind === "workBookmarks" && m.required > 0)
  .sort((a, b) => a.required - b.required)
  .map(m => ({ ...m, id: `work_reposts_${m.required}`, kind: "workReposts" }));

export const CREATOR_MISSIONS: readonly MissionDefinition[] =
  Object.freeze([...originalMissions, ...REPOST_MISSIONS]);

export const ACCOUNT_MISSIONS = CREATOR_MISSIONS.filter((m) => !m.perWork);
export const PER_WORK_MISSIONS = CREATOR_MISSIONS.filter((m) => m.perWork)
  .sort((a, b) => a.kind === "workBookmarks" && b.kind === "workBookmarks"
    ? a.required - b.required : 0);

/** Account-wide guaranteed MAX; per-work missions have no account-wide cap. */
export const MAX_CREATOR_MISSION_COINS = ACCOUNT_MISSIONS.reduce(
  (sum, m) => sum + m.coins, 0,
);

// Ranking is a rare per-work achievement: the top three and first place pay
// more than the 125 coins for 1,000 bookmarks on a single work, and each
// stronger placement pays more. Placements are settled from the closed daily,
// weekly, monthly and yearly bookmark rankings (src/lib/rankingMissions.ts).

/** Bookmarks a work needs within the ranked window, per rank tier, so a
 * single bookmark on a quiet day is not a first place. */
export const RANKING_MIN_BOOKMARKS: Readonly<Record<number,number>> =
  Object.freeze({50:5,10:15,3:30,1:50});

/** Coins a mission pays: its catalog amount. A quote stored by an earlier
 * claim flow is honored instead when that claim is paid. */
export function missionRewardCoins(mission: MissionDefinition): number {
  return mission.coins;
}

export function missionClaimed(mask: number, bit: number): boolean {
  if (!Number.isSafeInteger(mask) || mask < 0 ||
      !Number.isSafeInteger(bit) || bit < 0 || bit > 52) return false;
  return Math.floor(mask / 2 ** bit) % 2 === 1;
}

export function claimMissionInMask(mask: number, bit: number): number {
  if (!Number.isSafeInteger(mask) || mask < 0 ||
      !Number.isSafeInteger(bit) || bit < 0 || bit > 52) {
    throw new Error("Invalid mission mask");
  }
  if (missionClaimed(mask, bit)) return mask;
  const result = mask + 2 ** bit;
  if (!Number.isSafeInteger(result)) throw new Error("Mission mask overflow");
  return result;
}

/** One compact record per account (no per-action production logs). */
export interface CreatorMissionState {
  itemType: "CREATOR_MISSIONS_V1";
  claimedMask: number;
  verifiedEditSeconds: number;
  totalMissionCoins: number;
  claimedAt?: Record<string, number>;
  /** Legacy server quotes for claims that were pending before immediate payout. */
  pendingCoins?: Record<string, number>;
}

/** One compact record only when a specific published work earns missions. */
export interface CreatorWorkMissionState {
  itemType: "CREATOR_WORK_MISSIONS_V1";
  claimedMask: number;
  revision: number;
  claimedAt?: Record<string, number>;
  pendingCoins?: Record<string, number>;
  /** Ranking tiers the settlement job found reached (bits of the missions). */
  rankAchievedMask?: number;
  /** The placement that first reached each tier, by mission bit. */
  rankAchievements?: Record<string, unknown>;
  /** The best settled placement of the work so far. */
  rankBest?: unknown;
}
