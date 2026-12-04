import { describe, expect, it } from "vitest";
import {
  ACCOUNT_MISSIONS, CREATOR_MISSIONS, PER_WORK_MISSIONS, REPOST_MISSIONS,
  MAX_CREATOR_MISSION_COINS,
  claimMissionInMask, missionClaimed,
  missionRewardCoins, RANKING_MIN_BOOKMARKS,
} from "../src/lib/missionCatalog";

const originalWorkMissions = PER_WORK_MISSIONS.filter(m => m.kind !== "workReposts");

describe("creator missions with separate account and work scopes", () => {
  it("contains stable unique bit IDs within the 53-bit integer mask", () => {
    expect(CREATOR_MISSIONS).toHaveLength(78);
    expect(new Set(CREATOR_MISSIONS.map((m) => m.id)).size).toBe(78);
    // Account and per-work records use DIFFERENT DynamoDB keys. Bit indexes
    // can overlap safely between scopes, but never within a single scope.
    expect(new Set(ACCOUNT_MISSIONS.map((m) => m.bit)).size).toBe(27);
    expect(new Set(originalWorkMissions.map((m) => m.bit)).size).toBe(28);
    expect(CREATOR_MISSIONS.every((m) =>
      Number.isSafeInteger(m.coins) && m.coins > 0 &&
      m.bit >= 0 && m.bit <= 52)).toBe(true);
    expect(ACCOUNT_MISSIONS).toHaveLength(27);
    expect(originalWorkMissions).toHaveLength(28);
    expect(new Set(REPOST_MISSIONS.map(m => m.bit)).size).toBe(23);
    expect(REPOST_MISSIONS.map(m => [m.required, m.coins])).toEqual(
      originalWorkMissions.filter(m => m.kind === "workBookmarks" && m.required > 0)
        .map(m => [m.required, m.coins]),
    );
    expect(MAX_CREATOR_MISSION_COINS).toBe(
      ACCOUNT_MISSIONS.reduce((n, m) => n + m.coins, 0),
    );
  });

  it("tracks claims in one safe-number bitmask without duplicate awards", () => {
    for (const scope of [ACCOUNT_MISSIONS, originalWorkMissions, REPOST_MISSIONS]) {
      let mask = 0;
      for (const mission of scope) {
        expect(missionClaimed(mask, mission.bit)).toBe(false);
        mask = claimMissionInMask(mask, mission.bit);
        expect(missionClaimed(mask, mission.bit)).toBe(true);
        expect(claimMissionInMask(mask, mission.bit)).toBe(mask);
      }
      expect(Number.isSafeInteger(mask)).toBe(true);
    }
  });

  it("retains long-term edit and follower milestones while limiting work bookmarks", () => {
    const byId = (id: string) => CREATOR_MISSIONS.find((m) => m.id === id)!;
    expect(byId("edit_100000h").required).toBe(100000 * 3600);
    expect(byId("followers_1000000").required).toBe(1000000);
    expect(byId("work_posted").required).toBe(0);
    expect(byId("work_bookmarks_1000").required).toBe(1000);
    expect(CREATOR_MISSIONS.some((m)=>m.id==="works_10000_x_20")).toBe(false);
    expect(byId("edit_50h").coins).toBe(30);
    expect(CREATOR_MISSIONS.every(m => m.coins >= 1)).toBe(true);
    expect(byId("edit_50h").perWork).toBe(false);
    expect(byId("work_bookmarks_100").perWork).toBe(true);
    expect(byId("bookmark_rank_1").perWork).toBe(true);
  });

  it("pays every mission its catalog amount, as the base of the removed population scale did", () => {
    // The population scale was never measured in production, so every claim
    // paid its x1 tier: 5 * ceil(coins * 6 / 30). Removing the scale keeps
    // each amount.
    for (const m of CREATOR_MISSIONS) {
      const x1Tier = m.kind === "niarimBookmarkRanking"
        ? 5 * Math.ceil(m.coins * 6 / 30) : m.coins;
      expect(missionRewardCoins(m), m.id).toBe(x1Tier);
      expect(missionRewardCoins(m), m.id).toBe(m.coins);
    }
  });

  it("makes rare top rankings more valuable than ordinary bookmark goals", () => {
    const byId = (id: string) => CREATOR_MISSIONS.find((m) => m.id === id)!;
    const maxBookmarkReward = byId("work_bookmarks_1000").coins;
    expect(maxBookmarkReward).toBe(125);
    const orderedRanks = [50, 10, 3, 1].map(rank => byId(`bookmark_rank_${rank}`));
    expect(orderedRanks.map(m => m.coins)).toEqual([35, 80, 130, 205]);
    expect(orderedRanks[2].coins).toBeGreaterThan(maxBookmarkReward);
    expect(orderedRanks[3].coins).toBeGreaterThan(maxBookmarkReward);
    const prizes = orderedRanks.map(m => missionRewardCoins(m));
    expect(prizes).toEqual([35, 80, 130, 205]);
    expect(prizes.every(c => c > 0 && c % 5 === 0)).toBe(true);
  });

  it("pays each ranking tier its fixed amount",()=>{
    const byId = (id: string) => CREATOR_MISSIONS.find((m) => m.id === id)!;
    expect([50, 10, 3, 1].map(rank => missionRewardCoins(byId(`bookmark_rank_${rank}`))))
      .toEqual([35, 80, 130, 205]);
    expect(RANKING_MIN_BOOKMARKS).toEqual({50: 5, 10: 15, 3: 30, 1: 50});
  });

  it("never makes YouTube engagement metrics eligible for ranking rewards", () => {
    expect(PER_WORK_MISSIONS.filter((m) => m.id.startsWith("bookmark_rank"))
      .every((m) => m.kind === "niarimBookmarkRanking")).toBe(true);
  });
});
