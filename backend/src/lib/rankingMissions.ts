import {
  CREATOR_MISSIONS,
  RANKING_MIN_BOOKMARKS,
  type MissionDefinition,
} from "./missionCatalog";
import { BOOKMARK_PERIODS, type BookmarkPeriod } from "./periodBookmarkRanking";

/**
 * Ranking missions (`bookmark_rank_50/10/3/1`) are judged on the CLOSED
 * calendar windows of the daily, weekly, monthly and yearly bookmark
 * rankings (src/lib/periodBookmarkRanking.ts), never on the live list:
 *
 * - Once a window has ended (JST), the settlement job reads its public
 *   Top 50 with the same visibility rules as the ranking pages
 *   (`periodRankingEntries`).
 * - A work's place is counted among the works of its own side (landscape or
 *   portrait), as the app numbers the ranking it shows. Works with the same
 *   number of bookmarks in the window share the better place, so the order
 *   DynamoDB returns equal scores in never decides a reward.
 * - A tier also needs `RANKING_MIN_BOOKMARKS[tier]` bookmarks in that window.
 * - The achievement is recorded once per work and tier in the work's mission
 *   record (USER#owner / MISSION_WORK#workId) and claimed from there, so when
 *   the owner claims does not change what they get.
 */
export const RANKING_MISSIONS: readonly MissionDefinition[] = CREATOR_MISSIONS
  .filter((m) => m.kind === "niarimBookmarkRanking")
  .sort((a, b) => b.required - a.required);

/**
 * Whether ranking rewards are paid: the creator mission claims and the
 * ranking reward release switch (cdk.json `creatorRankingRewardsReviewApproved`)
 * must all be on. Placements are settled either way, so turning the switch on
 * pays every placement recorded before.
 */
export function rankingRewardsEnabled(): boolean {
  return process.env.CREATOR_MISSION_CLAIMS_ENABLED === "true" &&
    process.env.CREATOR_MISSION_CLAIMS_REVIEW_APPROVED === "true" &&
    process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED === "true";
}

/** The calendar periods whose closed rankings count (the all-time list does not). */
export const RANKING_MISSION_PERIODS: readonly BookmarkPeriod[] = BOOKMARK_PERIODS;

/** One settled place of a work in a closed window. */
export interface RankingPlacement {
  period: BookmarkPeriod;
  windowId: string;
  /** Place among the works of the same side; equal scores share a place. */
  place: number;
  /** Bookmarks the work received within the window. */
  periodBookmarks: number;
}

export interface RankedEntry {
  workId: string;
  authorId: string;
  isShort: boolean;
  score: number;
}

/**
 * Places within each side: 1 + the works of the same side with strictly more
 * bookmarks in the window. Independent of the order of equal scores.
 */
export function sidePlaces<T extends RankedEntry>(entries: readonly T[]): Array<T & {place: number}> {
  return entries.map((entry) => ({
    ...entry,
    place: 1 + entries.filter((other) =>
      other.isShort === entry.isShort && other.score > entry.score).length,
  }));
}

/** The ranking missions a placement reaches (place and period bookmarks). */
export function rankingMissionsReached(place: number, periodBookmarks: number): MissionDefinition[] {
  if (!Number.isSafeInteger(place) || place < 1 ||
      !Number.isSafeInteger(periodBookmarks) || periodBookmarks < 1) return [];
  return RANKING_MISSIONS.filter((m) =>
    place <= m.required && periodBookmarks >= RANKING_MIN_BOOKMARKS[m.required]);
}

/** The better of two placements: the lower place; on a tie the earlier one. */
export function betterPlacement(
  current: RankingPlacement | undefined, candidate: RankingPlacement,
): RankingPlacement {
  if (!current) return candidate;
  if (candidate.place < current.place) return candidate;
  return current;
}

const PERIOD_SET = new Set<string>(BOOKMARK_PERIODS);

/** A stored placement, or undefined when the value is not one. */
export function parseRankingPlacement(raw: unknown): RankingPlacement | undefined {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return undefined;
  const value = raw as Record<string, unknown>;
  if (typeof value.period !== "string" || !PERIOD_SET.has(value.period) ||
      typeof value.windowId !== "string" || !/^[0-9W]{4,8}$/.test(value.windowId) ||
      !Number.isSafeInteger(value.place) || (value.place as number) < 1 ||
      !Number.isSafeInteger(value.periodBookmarks) ||
      (value.periodBookmarks as number) < 1) return undefined;
  return {
    period: value.period as BookmarkPeriod,
    windowId: value.windowId,
    place: value.place as number,
    periodBookmarks: value.periodBookmarks as number,
  };
}

/** Ranking tiers achieved so far, as a mask of the missions' bits. */
export function parseRankAchievedMask(raw: unknown): number {
  if (!Number.isSafeInteger(raw) || (raw as number) < 0) return 0;
  let mask = 0;
  for (const mission of RANKING_MISSIONS) {
    if (Math.floor((raw as number) / 2 ** mission.bit) % 2 === 1) mask += 2 ** mission.bit;
  }
  return mask;
}

/** The placement that first reached each tier, by mission bit. */
export function parseRankAchievements(raw: unknown): Record<string, RankingPlacement> {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return {};
  const out: Record<string, RankingPlacement> = {};
  for (const mission of RANKING_MISSIONS) {
    const placement = parseRankingPlacement((raw as Record<string, unknown>)[String(mission.bit)]);
    if (placement) out[String(mission.bit)] = placement;
  }
  return out;
}
