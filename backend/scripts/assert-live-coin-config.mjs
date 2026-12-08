import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

// Run with a read-only AWS role before any future CDK deployment.
// The Lambda environment file contains production secrets; NEVER print it.
// A missing flag is equivalent to "false" only for default-off switches.
//
// deploy-activations.json (next to cdk.json) lists the on/off flags this
// deployment turns on: {"activate": ["PLAY_PURCHASE_VERIFICATION_ENABLED"]}.
// A listed flag may go from off (live "false" or missing) to on ("true" in
// cdk.json); every other difference still blocks, in both directions.
// Only flag names are printed, never values.
const [deployedEnvPath] = process.argv.slice(2);
if (!deployedEnvPath) {
  console.error("Missing protected read-only Lambda environment input.");
  process.exit(2);
}
const context = JSON.parse(
  readFileSync(join(process.cwd(), "cdk.json"), "utf8"),
).context;
const deployed = JSON.parse(readFileSync(deployedEnvPath, "utf8"));
if (deployed === null || typeof deployed !== "object" ||
    Array.isArray(deployed)) {
  console.error(
    "BLOCKED: read-only AWS role cannot inspect Lambda environment. " +
    "Do not perform a full CDK deploy without a verified live configuration.",
  );
  process.exit(1);
}

const booleanFlags = {
  COIN_REDEMPTION_ENABLED: "coinRedemptionEnabled",
  COIN_REDEMPTION_REVIEW_APPROVED: "coinRedemptionReviewApproved",
  COIN_INDIVIDUAL_REDEMPTION_ENABLED: "coinIndividualRedemptionEnabled",
  COIN_INDIVIDUAL_REDEMPTION_REVIEW_APPROVED: "coinIndividualRedemptionReviewApproved",
  COIN_INDIVIDUAL_RIGHTS_CONSUMERS_APPROVED: "coinIndividualRightsConsumersApproved",
  COIN_PREMIUM_ANNUAL_REDEMPTION_ENABLED: "coinPremiumAnnualRedemptionEnabled",
  CREATOR_MISSION_CLAIMS_ENABLED: "creatorMissionClaimsEnabled",
  CREATOR_MISSION_CLAIMS_REVIEW_APPROVED: "creatorMissionClaimsReviewApproved",
  CREATOR_QUALIFIED_WORK_SCAN_ENABLED: "creatorQualifiedWorkScanEnabled",
  CREATOR_RANKING_REWARDS_REVIEW_APPROVED: "creatorRankingRewardsReviewApproved",
  CREATOR_EDIT_SESSION_PILOT_ENABLED: "creatorEditSessionPilotEnabled",
  LOGIN_BONUS_CLAIMS_ENABLED: "loginBonusClaimsEnabled",
  LOGIN_BONUS_REWARDS_REVIEW_APPROVED: "loginBonusRewardsReviewApproved",
  CREATOR_GRID_PAYOUTS_ENABLED: "creatorGridPayoutsEnabled",
  CREATOR_GRID_REWARDS_REVIEW_APPROVED: "creatorGridRewardsReviewApproved",
  RECURRING_MISSION_PAYOUTS_ENABLED: "recurringMissionPayoutsEnabled",
  PLAZA_MISSION_PAYOUTS_ENABLED: "plazaMissionPayoutsEnabled",
  REWARDED_AD_SSV_ENABLED: "rewardedAdSsvEnabled",
  REWARDED_AD_REVIEW_APPROVED: "rewardedAdReviewApproved",
  PLAY_PURCHASE_VERIFICATION_ENABLED: "playPurchaseVerificationEnabled",
};
const exactValues = {
  COIN_FULL_PREMIUM_MONTH_COINS: "coinFullPremiumMonthCoins",
  COIN_FULL_PREMIUM_YEAR_COINS: "coinFullPremiumYearCoins",
  COIN_PRICE_VERSION: "coinPriceVersion",
  REWARDED_AD_DAILY_LIMIT: "rewardedAdDailyLimit",
  ADMOB_REWARDED_AD_UNIT_ID: "admobRewardedAdUnitId",
};
const activations = readActivations();
const conflicts = [];
const opalActivation = process.env.NIARIM_ACTIVATE_OPAL_REDEMPTION === "true";
const opalActivationFlags = new Set([
  "COIN_INDIVIDUAL_REDEMPTION_REVIEW_APPROVED",
  "COIN_INDIVIDUAL_RIGHTS_CONSUMERS_APPROVED",
  "COIN_PREMIUM_ANNUAL_REDEMPTION_ENABLED",
]);
const activated = [];
const alreadyOn = [];
for (const [env, key] of Object.entries(booleanFlags)) {
  const expected = context[key] === "true" ? "true" : "false";
  const current = deployed[env] ?? "false";
  const turningOn = current === "false" && expected === "true";
  const activating = turningOn &&
    ((opalActivation && opalActivationFlags.has(env)) || activations.has(env));
  if (activations.has(env)) {
    if (turningOn) activated.push(env);
    else if (current === "true") alreadyOn.push(env);
  }
  if (current !== expected && !activating) conflicts.push(env);
}
for (const [env, key] of Object.entries(exactValues)) {
  const expected = String(context[key] ?? "");
  if (deployed[env] !== expected) conflicts.push(env);
}
// Once regional accounting is collecting data, a routine deployment must
// retain its layer and opt-in controls. Explicit true/false permits rollout
// or rollback through the repository's deployment configuration.
const countryDbConfigured = process.env.NIARIM_REWARDED_AD_COUNTRY_DATA === "true" ||
  Boolean(process.env.NIARIM_REWARDED_AD_COUNTRY_LAYER_ARN);
if (deployed.REWARDED_AD_COUNTRY_DB && !countryDbConfigured) {
  conflicts.push("REWARDED_AD_COUNTRY_DB");
}
const admobReportCredentialConfigured =
  Boolean(process.env.NIARIM_ADMOB_REPORT_OAUTH_PARAMETER_NAME) ||
  Boolean(process.env.NIARIM_ADMOB_REPORT_OAUTH_SECRET_ARN);
if (deployed.REWARDED_AD_REPORTING_ENABLED === "true" && !admobReportCredentialConfigured) {
  conflicts.push("REWARDED_AD_REPORTING_ENABLED");
}
if (deployed.REWARDED_AD_AUTO_RATES_ENABLED === "true" &&
    (!admobReportCredentialConfigured ||
      !["true", "false"].includes(process.env.NIARIM_REWARDED_AD_AUTO_RATES))) {
  conflicts.push("REWARDED_AD_AUTO_RATES_ENABLED");
}
if (deployed.REWARDED_AD_UNIT_TIERS && !process.env.NIARIM_REWARDED_AD_UNIT_TIERS) {
  conflicts.push("REWARDED_AD_UNIT_TIERS");
}
if (conflicts.length) {
  console.error(
    "BLOCKED: CDK would overwrite current production coin/reward settings: " +
      conflicts.join(", "),
  );
  process.exit(1);
}
if (activated.length) {
  console.log("ACTIVATING (off -> on, listed in deploy-activations.json): " + activated.join(", "));
}
for (const env of alreadyOn) {
  console.log(
    `NOTE: ${env} is already on in production; ` +
    "it can be removed from deploy-activations.json.",
  );
}
console.log(
  "PASS: checked " +
  (Object.keys(booleanFlags).length + Object.keys(exactValues).length) +
  " protected live coin/reward settings (no secret values logged)." +
  (opalActivation ? " Explicit Opal redemption activation is permitted." : ""),
);

/**
 * The flags deploy-activations.json lists. A missing file lists none. An
 * unreadable file, a name that is not a protected on/off flag, or a listed
 * flag that cdk.json does not set to "true" blocks the deployment.
 */
function readActivations() {
  const path = join(process.cwd(), "deploy-activations.json");
  if (!existsSync(path)) return new Set();
  let parsed;
  try {
    parsed = JSON.parse(readFileSync(path, "utf8"));
  } catch {
    blocked("deploy-activations.json is not valid JSON.");
  }
  const list = parsed?.activate;
  if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed) ||
      !Array.isArray(list) || !list.every((name) => typeof name === "string")) {
    blocked('deploy-activations.json must be {"activate": [<flag names>]}.');
  }
  const unknown = list.filter((name) => !Object.hasOwn(booleanFlags, name));
  if (unknown.length) {
    blocked(
      "deploy-activations.json lists names that are not protected on/off flags: " +
      unknown.join(", "),
    );
  }
  const notOn = list.filter((name) => context[booleanFlags[name]] !== "true");
  if (notOn.length) {
    blocked(
      'deploy-activations.json turns on flags that cdk.json does not set to "true": ' +
      notOn.map((name) => `${name} (${booleanFlags[name]})`).join(", "),
    );
  }
  return new Set(list);
}

function blocked(message) {
  console.error("BLOCKED: " + message);
  process.exit(1);
}
