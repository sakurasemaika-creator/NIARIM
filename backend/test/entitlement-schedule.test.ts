import { beforeEach, describe, expect, it, vi } from "vitest";
import {
  GetCommand, QueryCommand, TransactWriteCommand,
} from "@aws-sdk/lib-dynamodb";

// When Opal entitlements overlap, the covered one keeps the time it had
// left: it moves past what covers it (the owner's decision, 2026-12-01).
// Months are counted on the buyer's clock and keep the run's day.
const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async original => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({
    niarimUserId: "Naccount", googleSub: "test", membershipTier: "free",
  })),
  getUser: vi.fn(async () => ({ itemType: "USER", membershipTier: "free" })),
}));
import {
  addPeriod, coveredBy, coveringOf, movedPast, plannedSpan, wallDay,
} from "../src/lib/entitlementSchedule";
import { redeemIndividualCoins } from "../src/lib/individualCoinRedemption";
import { redeemCoins } from "../src/api/routes/coinRedemption";
import { COIN_BENEFIT_PRICE_VERSION } from "../src/lib/coinBenefitProposal";

const DAY = 86_400_000;
const WEEK = 7 * DAY;
const JST = 9 * 60;
const requestId = "123e4567-e89b-12d3-a456-426614174000";
const jst = (iso: string) => Date.parse(`${iso}+09:00`);

describe("calendar months on the buyer's clock", () => {
  it("one month bought on the 1st at 05:00 in Japan ends on the 1st", () => {
    // In UTC this is the last day of the previous month (20:00), which
    // gave 28 days for March before.
    expect(addPeriod(jst("2026-03-01T05:00:00"), "month", 1, JST))
      .toBe(jst("2026-04-01T05:00:00"));
    expect(addPeriod(jst("2026-05-01T05:00:00"), "month", 1, JST))
      .toBe(jst("2026-06-01T05:00:00"));
    expect(addPeriod(jst("2026-03-31T05:00:00"), "month", 1, JST))
      .toBe(jst("2026-04-30T05:00:00"));
  });

  it("a run that started on the 31st keeps it month after month", () => {
    const start = jst("2026-01-31T10:00:00");
    const anchor = wallDay(start, JST);
    expect(anchor).toBe(31);
    const feb = addPeriod(start, "month", 1, JST, anchor);
    expect(feb).toBe(jst("2026-02-28T10:00:00"));
    const mar = addPeriod(feb, "month", 1, JST, anchor);
    expect(mar).toBe(jst("2026-03-31T10:00:00"));
    // The same as buying two months at once.
    expect(addPeriod(start, "month", 2, JST)).toBe(mar);
    // A leap year.
    const leap = addPeriod(jst("2028-01-31T10:00:00"), "month", 1, JST, 31);
    expect(leap).toBe(jst("2028-02-29T10:00:00"));
  });

  it("hours, days and weeks are exact lengths", () => {
    const start = jst("2026-12-01T14:03:00");
    expect(addPeriod(start, "hour", 3, JST)).toBe(start + 3 * 3_600_000);
    expect(addPeriod(start, "day", 2, JST)).toBe(start + 2 * DAY);
    expect(addPeriod(start, "week", 1, JST)).toBe(start + WEEK);
  });
});

describe("the schedule", () => {
  const now = jst("2026-12-01T12:00:00");

  it("a new entitlement starts now", () => {
    expect(plannedSpan({
      now, coveringEnds: [], duration: "week", quantity: 1,
      offsetMinutes: JST,
    })).toEqual({
      start: now, expiresAtEpochMs: now + WEEK, activeSinceEpochMs: now,
    });
  });

  it("buying more of a running one adds to its end and keeps its start", () => {
    const since = now - 2 * DAY;
    const span = plannedSpan({
      now, current: { expiresAtEpochMs: now + 3 * DAY, activeSinceEpochMs: since },
      coveringEnds: [], duration: "week", quantity: 1, offsetMinutes: JST,
    });
    expect(span.expiresAtEpochMs).toBe(now + 3 * DAY + WEEK);
    expect(span.activeSinceEpochMs).toBe(since);
  });

  it("one bought while something covering it runs starts when that ends", () => {
    const coverEnd = now + 5 * DAY;
    const span = plannedSpan({
      now, coveringEnds: [coverEnd, now - DAY], duration: "week",
      quantity: 1, offsetMinutes: JST,
    });
    expect(span.activeSinceEpochMs).toBe(coverEnd);
    expect(span.expiresAtEpochMs).toBe(coverEnd + WEEK);
  });

  it("a covered one keeps what it had left past the covering time", () => {
    // Canvas Ads had 5 days left; All Ads bought for a week from now.
    const moved = movedPast(
      { expiresAtEpochMs: now + 5 * DAY, activeSinceEpochMs: now - 2 * DAY },
      now, WEEK);
    expect(moved).toEqual({
      expiresAtEpochMs: now + 5 * DAY + WEEK, activeSinceEpochMs: now - 2 * DAY,
    });
    // One waiting to start after the covering time starts later too.
    expect(movedPast(
      { expiresAtEpochMs: now + 9 * DAY, activeSinceEpochMs: now + 2 * DAY },
      now, WEEK,
    )).toEqual({
      expiresAtEpochMs: now + 9 * DAY + WEEK, activeSinceEpochMs: now + 9 * DAY,
    });
    // One that ends before the covering time starts is left alone.
    expect(movedPast({ expiresAtEpochMs: now - 1 }, now, WEEK)).toBeNull();
  });

  it("Full Premium covers All Ads as well as every single benefit", () => {
    // Regression: INDIVIDUAL_BENEFITS alone omits the All Ads bundle, so
    // its time left used to run down during Full Premium / Play Premium.
    expect(coveredBy("fullPremium")).toContain("allAds");
    expect(coveredBy("fullPremium")).toContain("toneCurve");
    expect(coveredBy("fullPremium")).toContain("canvasAds");
    expect(coveredBy("fullPremium")).not.toContain("fullPremium");
    expect(coveringOf("allAds")).toEqual(["fullPremium"]);
    expect(coveredBy("allAds")).toEqual([
      "projectListAds", "canvasAds", "timelineAds", "processingAds",
    ]);
  });

  it("expiry exactly at the boundary is not still running", () => {
    // A covered entitlement ending exactly when the covering time starts
    // has nothing left to move.
    expect(movedPast({ expiresAtEpochMs: now }, now, WEEK)).toBeNull();
    expect(movedPast(
      { expiresAtEpochMs: now + 1, activeSinceEpochMs: now - DAY },
      now, WEEK,
    )?.expiresAtEpochMs).toBe(now + 1 + WEEK);
    // Buying more at the exact moment the current run ends starts a new
    // run now (the old start/anchor are not carried over).
    expect(plannedSpan({
      now,
      current: {
        expiresAtEpochMs: now, activeSinceEpochMs: now - 30 * DAY,
        monthAnchorDay: 31,
      },
      coveringEnds: [], duration: "week", quantity: 1, offsetMinutes: JST,
    })).toEqual({
      start: now, expiresAtEpochMs: now + WEEK, activeSinceEpochMs: now,
    });
    // A covering entitlement ending exactly now no longer defers the start,
    // and one ending 1ms later defers it by exactly that millisecond.
    expect(plannedSpan({
      now, coveringEnds: [now], duration: "week", quantity: 1,
      offsetMinutes: JST,
    }).start).toBe(now);
    expect(plannedSpan({
      now, coveringEnds: [now + 1], duration: "week", quantity: 1,
      offsetMinutes: JST,
    })).toMatchObject({
      start: now + 1, expiresAtEpochMs: now + 1 + WEEK,
      activeSinceEpochMs: now + 1,
    });
  });
});

function rowsOf(rows: Record<string, { expiresAtEpochMs: number; activeSinceEpochMs?: number }>) {
  return Object.entries(rows).map(([target, row]) => ({
    pk: "USER#Naccount", sk: `ENTITLEMENT#${target}`,
    itemType: "REWARD_ENTITLEMENT", entitlement: target, status: "active",
    ...row,
  }));
}

function transaction(): TransactWriteCommand {
  return send.mock.calls.find(
    ([command]) => command instanceof TransactWriteCommand,
  )?.[0] as TransactWriteCommand;
}

function updateOf(target: string) {
  return transaction().input.TransactItems!
    .map(item => item.Update)
    .find(update => update?.Key?.sk === `ENTITLEMENT#${target}`);
}

describe("exchanges follow the schedule", () => {
  beforeEach(() => {
    send.mockReset();
    process.env.TABLE_NAME = "test-table";
    process.env.COIN_INDIVIDUAL_REDEMPTION_ENABLED = "true";
    process.env.COIN_INDIVIDUAL_REDEMPTION_REVIEW_APPROVED = "true";
    process.env.COIN_INDIVIDUAL_RIGHTS_CONSUMERS_APPROVED = "true";
    process.env.COIN_PRICE_VERSION = COIN_BENEFIT_PRICE_VERSION;
  });

  function withRows(rows: ReturnType<typeof rowsOf>) {
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof QueryCommand) return { Items: rows };
      if (command instanceof GetCommand) return {};
      return {};
    });
  }

  it("All Ads over a running Canvas Ads moves Canvas Ads' time left past it", async () => {
    const now = Date.now();
    withRows(rowsOf({
      canvasAds: { expiresAtEpochMs: now + 5 * DAY, activeSinceEpochMs: now - DAY },
    }));
    const response = await redeemIndividualCoins("Naccount", {
      targets: ["allAds"], duration: "week", quantity: 1,
      priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId, utcOffsetMinutes: JST,
    });
    const body = JSON.parse(response.body ?? "{}");
    const allAdsEnd = body.expiresAtByTarget.allAds as number;
    expect(allAdsEnd - body.activeSinceByTarget.allAds).toBe(WEEK);
    expect(body.movedByTarget.canvasAds).toBe(now + 5 * DAY + WEEK);
    const canvas = updateOf("canvasAds")!;
    expect(canvas.ExpressionAttributeValues![":expiry"]).toBe(now + 5 * DAY + WEEK);
    expect(canvas.ExpressionAttributeValues![":oldExpiry"]).toBe(now + 5 * DAY);
    expect(canvas.ConditionExpression).toContain("expiresAtEpochMs = :oldExpiry");
  });

  it("Canvas Ads bought during All Ads starts when All Ads ends", async () => {
    const now = Date.now();
    const allAdsEnd = now + 3 * DAY;
    withRows(rowsOf({ allAds: { expiresAtEpochMs: allAdsEnd } }));
    const response = await redeemIndividualCoins("Naccount", {
      targets: ["canvasAds"], duration: "week", quantity: 1,
      priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId, utcOffsetMinutes: JST,
    });
    const body = JSON.parse(response.body ?? "{}");
    expect(body.activeSinceByTarget.canvasAds).toBe(allAdsEnd);
    expect(body.expiresAtByTarget.canvasAds).toBe(allAdsEnd + WEEK);
    // All Ads is checked unchanged in the same transaction.
    const check = transaction().input.TransactItems!
      .map(item => item.ConditionCheck)
      .find(c => c?.Key?.sk === "ENTITLEMENT#allAds");
    expect(check?.ConditionExpression).toBe("expiresAtEpochMs = :expiry");
    expect(check?.ExpressionAttributeValues?.[":expiry"]).toBe(allAdsEnd);
  });

  it("a single benefit bought during Opal Premium starts when Premium ends", async () => {
    const now = Date.now();
    const premiumEnd = now + 10 * DAY;
    withRows(rowsOf({ fullPremium: { expiresAtEpochMs: premiumEnd } }));
    const response = await redeemIndividualCoins("Naccount", {
      targets: ["toneCurve"], duration: "day", quantity: 2,
      priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId, utcOffsetMinutes: JST,
    });
    const body = JSON.parse(response.body ?? "{}");
    expect(body.activeSinceByTarget.toneCurve).toBe(premiumEnd);
    expect(body.expiresAtByTarget.toneCurve).toBe(premiumEnd + 2 * DAY);
  });

  it("Opal Premium moves every running single benefit past its time", async () => {
    const now = Date.now();
    withRows(rowsOf({
      toneCurve: { expiresAtEpochMs: now + 2 * DAY, activeSinceEpochMs: now - DAY },
      canvasAds: { expiresAtEpochMs: now + 4 * DAY },
      // All Ads is a bundle, not a single benefit: it moves too.
      allAds: { expiresAtEpochMs: now + 6 * DAY, activeSinceEpochMs: now - DAY },
      watermark: { expiresAtEpochMs: now - DAY },
    }));
    process.env.COIN_REDEMPTION_ENABLED = "true";
    process.env.COIN_REDEMPTION_REVIEW_APPROVED = "true";
    const { FINAL_PREMIUM_MONTHLY_COINS } = await import("../src/lib/coinBenefitProposal");
    process.env.COIN_FULL_PREMIUM_MONTH_COINS = String(FINAL_PREMIUM_MONTHLY_COINS);
    const response = await redeemCoins({
      headers: { authorization: "Bearer x" },
      body: JSON.stringify({
        target: "fullPremium", duration: "week", quantity: 1,
        requestId, priceVersion: COIN_BENEFIT_PRICE_VERSION,
        utcOffsetMinutes: JST,
      }),
    } as never);
    const body = JSON.parse(response.body ?? "{}");
    expect(body.redeemed).toBe(true);
    const gained = body.expiresAtEpochMs - body.activeSinceEpochMs;
    expect(gained).toBe(WEEK);
    expect(body.movedByTarget).toEqual({
      toneCurve: now + 2 * DAY + WEEK, canvasAds: now + 4 * DAY + WEEK,
      allAds: now + 6 * DAY + WEEK,
    });
    expect(updateOf("allAds")?.ExpressionAttributeValues![":expiry"])
      .toBe(now + 6 * DAY + WEEK);
    expect(updateOf("watermark")).toBeUndefined();
  });
});
