// The deploy guard compares the live Lambda environment with cdk.json and
// blocks any difference. deploy-activations.json lets the flags it lists go
// from off to on, and nothing else.
import { spawnSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, expect, it } from "vitest";

const script = join(__dirname, "..", "scripts", "assert-live-coin-config.mjs");
const SECRET = "secret-value-never-printed-7f3a";

const exactContext = {
  coinFullPremiumMonthCoins: "5591",
  coinFullPremiumYearCoins: "55913",
  coinPriceVersion: "v-test",
  rewardedAdDailyLimit: "731",
  admobRewardedAdUnitId: "ca-app-pub-test/unit",
};
const exactLive = {
  COIN_FULL_PREMIUM_MONTH_COINS: "5591",
  COIN_FULL_PREMIUM_YEAR_COINS: "55913",
  COIN_PRICE_VERSION: "v-test",
  REWARDED_AD_DAILY_LIMIT: "731",
  ADMOB_REWARDED_AD_UNIT_ID: "ca-app-pub-test/unit",
};

const dirs: string[] = [];
afterEach(() => {
  for (const dir of dirs.splice(0)) rmSync(dir, { recursive: true, force: true });
});

function run(options: {
  context?: Record<string, string>;
  live?: Record<string, string>;
  activations?: unknown;
  env?: Record<string, string>;
}) {
  const dir = mkdtempSync(join(tmpdir(), "deploy-guard-"));
  dirs.push(dir);
  writeFileSync(join(dir, "cdk.json"), JSON.stringify({ context: { ...exactContext, ...options.context } }));
  if (options.activations !== undefined) {
    writeFileSync(join(dir, "deploy-activations.json"),
      typeof options.activations === "string" ? options.activations : JSON.stringify(options.activations));
  }
  const envFile = join(dir, "live-env.json");
  writeFileSync(envFile, JSON.stringify({
    ...exactLive,
    GOOGLE_CLIENT_ID: SECRET,
    YOUTUBE_API_KEY: SECRET,
    ...options.live,
  }));
  const clean = Object.fromEntries(Object.entries(process.env)
    .filter(([key]) => !key.startsWith("NIARIM_")));
  const result = spawnSync(process.execPath, [script, envFile], {
    cwd: dir, env: { ...clean, ...options.env }, encoding: "utf8",
  });
  const output = `${result.stdout}${result.stderr}`;
  // The live environment file holds secrets: no value is ever printed.
  expect(output).not.toContain(SECRET);
  for (const value of Object.values(exactLive)) expect(output).not.toContain(value);
  return { status: result.status, output };
}

it("passes when production and cdk.json agree, with or without an empty list", () => {
  for (const activations of [undefined, { activate: [] }]) {
    const result = run({ activations });
    expect(result.status).toBe(0);
    expect(result.output).toContain("PASS");
    expect(result.output).not.toContain("ACTIVATING");
  }
});

it("blocks turning a flag on that the list does not name", () => {
  const result = run({
    context: { playPurchaseVerificationEnabled: "true" },
    live: { PLAY_PURCHASE_VERIFICATION_ENABLED: "false" },
    activations: { activate: [] },
  });
  expect(result.status).toBe(1);
  expect(result.output).toContain("BLOCKED");
  expect(result.output).toContain("PLAY_PURCHASE_VERIFICATION_ENABLED");
});

it("lets a listed flag go from off (false or missing) to on, and says which", () => {
  for (const live of [{ PLAY_PURCHASE_VERIFICATION_ENABLED: "false" }, {}] as Record<string, string>[]) {
    const result = run({
      context: { playPurchaseVerificationEnabled: "true", creatorRankingRewardsReviewApproved: "true" },
      live,
      activations: { activate: ["PLAY_PURCHASE_VERIFICATION_ENABLED", "CREATOR_RANKING_REWARDS_REVIEW_APPROVED"] },
    });
    expect(result.status).toBe(0);
    expect(result.output).toContain(
      "ACTIVATING (off -> on, listed in deploy-activations.json): " +
      "CREATOR_RANKING_REWARDS_REVIEW_APPROVED, PLAY_PURCHASE_VERIFICATION_ENABLED",
    );
    expect(result.output).toContain("PASS");
  }
});

it("still blocks every other difference, in both directions", () => {
  // Listing one flag does not let another one change.
  let result = run({
    context: { playPurchaseVerificationEnabled: "true", loginBonusClaimsEnabled: "true" },
    activations: { activate: ["PLAY_PURCHASE_VERIFICATION_ENABLED"] },
  });
  expect(result.status).toBe(1);
  expect(result.output).toContain("LOGIN_BONUS_CLAIMS_ENABLED");
  expect(result.output).not.toMatch(/BLOCKED[^\n]*PLAY_PURCHASE_VERIFICATION_ENABLED/);
  // Turning a flag off is never allowed by the list.
  result = run({
    context: { playPurchaseVerificationEnabled: "true" },
    live: { PLAY_PURCHASE_VERIFICATION_ENABLED: "true", REWARDED_AD_SSV_ENABLED: "true" },
    activations: { activate: ["PLAY_PURCHASE_VERIFICATION_ENABLED"] },
  });
  expect(result.status).toBe(1);
  expect(result.output).toContain("REWARDED_AD_SSV_ENABLED");
  // A live value that is neither false nor missing is not "off".
  result = run({
    context: { playPurchaseVerificationEnabled: "true" },
    live: { PLAY_PURCHASE_VERIFICATION_ENABLED: "1" },
    activations: { activate: ["PLAY_PURCHASE_VERIFICATION_ENABLED"] },
  });
  expect(result.status).toBe(1);
  // Exact values are not touched by the list.
  result = run({
    live: { COIN_PRICE_VERSION: "v-other" },
    activations: { activate: [] },
  });
  expect(result.status).toBe(1);
  expect(result.output).toContain("COIN_PRICE_VERSION");
});

it("blocks a list naming something that is not a protected on/off flag", () => {
  for (const name of ["COIN_PRICE_VERSION", "NOT_A_FLAG", "playPurchaseVerificationEnabled"]) {
    const result = run({ activations: { activate: [name] } });
    expect(result.status).toBe(1);
    expect(result.output).toContain("not protected on/off flags: " + name);
  }
});

it("blocks a listed flag that cdk.json does not set to true", () => {
  for (const context of [{}, { playPurchaseVerificationEnabled: "false" }, { playPurchaseVerificationEnabled: "TRUE" }] as Record<string, string>[]) {
    const result = run({ context, activations: { activate: ["PLAY_PURCHASE_VERIFICATION_ENABLED"] } });
    expect(result.status).toBe(1);
    expect(result.output).toContain(
      'cdk.json does not set to "true": PLAY_PURCHASE_VERIFICATION_ENABLED (playPurchaseVerificationEnabled)',
    );
  }
});

it("blocks a malformed list", () => {
  for (const activations of ["{not json", "[]", "null", { activate: "PLAY_PURCHASE_VERIFICATION_ENABLED" }, { activate: [1] }, {}]) {
    const result = run({ activations });
    expect(result.status).toBe(1);
    expect(result.output).toContain("BLOCKED: deploy-activations.json");
  }
});

it("a listed flag that is already on is harmless and noted", () => {
  const result = run({
    context: { playPurchaseVerificationEnabled: "true" },
    live: { PLAY_PURCHASE_VERIFICATION_ENABLED: "true" },
    activations: { activate: ["PLAY_PURCHASE_VERIFICATION_ENABLED"] },
  });
  expect(result.status).toBe(0);
  expect(result.output).toContain(
    "NOTE: PLAY_PURCHASE_VERIFICATION_ENABLED is already on in production; it can be removed from deploy-activations.json.",
  );
  expect(result.output).not.toContain("ACTIVATING");
});

it("the Opal redemption switch works as before", () => {
  const context = { coinPremiumAnnualRedemptionEnabled: "true" };
  let result = run({ context, activations: { activate: [] } });
  expect(result.status).toBe(1);
  result = run({ context, activations: { activate: [] }, env: { NIARIM_ACTIVATE_OPAL_REDEMPTION: "true" } });
  expect(result.status).toBe(0);
  expect(result.output).toContain("Explicit Opal redemption activation is permitted.");
  // It still covers only its own three flags.
  result = run({
    context: { ...context, playPurchaseVerificationEnabled: "true" },
    activations: { activate: [] },
    env: { NIARIM_ACTIVATE_OPAL_REDEMPTION: "true" },
  });
  expect(result.status).toBe(1);
  expect(result.output).toContain("PLAY_PURCHASE_VERIFICATION_ENABLED");
});

it("blocks without the live environment, as before", () => {
  const result = spawnSync(process.execPath, [script], { encoding: "utf8" });
  expect(result.status).toBe(2);
});

it("the committed list is the fixed shape", async () => {
  const { readFileSync } = await import("node:fs");
  const committed = JSON.parse(readFileSync(join(__dirname, "..", "deploy-activations.json"), "utf8"));
  expect(Object.keys(committed)).toEqual(["activate"]);
  expect(Array.isArray(committed.activate)).toBe(true);
});
