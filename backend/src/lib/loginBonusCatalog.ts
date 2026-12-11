/**
 * Owner-approved cumulative login rewards (10 coins per JST visit;
 * 54 milestone bonuses at flat tier amounts: 5-50 days every 5 days = 10,
 * 60-100 every 10 = 20, 150-500 every 50 = 50, 600-1000 every 100 = 100,
 * 1100-3600 every 100 = 150; milestone days only, never daily).
 * Distinct calendar days, not
 * consecutive streaks; missed days never reset accumulated progress.
 *
 * Pricing is final; server-side issuance remains independently gated
 * pending integrity/operational approval. Server day changes at JST 00:00.
 */
export const DAILY_LOGIN_COINS = 10;
export const LOGIN_BONUS_CATALOG_VERSION = "cumulative-login-v5-tiered";
export const LOGIN_BONUS_MAX_MILESTONE = 3600;

export type LoginMilestone = {
  days: number;
  coins: number;
};
const tiers = [
  {from:5,to:50,step:5,coins:10},
  {from:60,to:100,step:10,coins:20},
  {from:150,to:500,step:50,coins:50},
  {from:600,to:1000,step:100,coins:100},
  {from:1100,to:3600,step:100,coins:150},
] as const;

export const LOGIN_BONUS_MILESTONES: readonly LoginMilestone[] =
  Object.freeze(tiers.flatMap(tier => {
    const rows:LoginMilestone[] = [];
    for (let days= tier.from; days <= tier.to; days += tier.step) {
      rows.push({days,coins:tier.coins});
    }
    return rows;
  }));
export function milestoneCoins(days:number):number|undefined {
  return LOGIN_BONUS_MILESTONES.find(m=>m.days===days)?.coins;
}
export function jstLoginDay(now=Date.now()):string {
  return new Date(now+9*60*60*1000).toISOString().slice(0,10);
}
export function loginBonusRewardEnabled():boolean {
  return process.env.LOGIN_BONUS_CLAIMS_ENABLED==="true" &&
    process.env.LOGIN_BONUS_REWARDS_REVIEW_APPROVED==="true";
}
