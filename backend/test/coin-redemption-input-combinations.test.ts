import { beforeEach, describe, expect, it, vi } from "vitest";
import { TransactWriteCommand } from "@aws-sdk/lib-dynamodb";

// Combination audit (2026-12-14): malformed exchange inputs and exact
// expiry boundaries. Every refusal must happen before any debit
// transaction is sent.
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
import { redeemIndividualCoins } from "../src/lib/individualCoinRedemption";
import { redeemCoins } from "../src/api/routes/coinRedemption";
import {
  addPeriod, movedPast, plannedSpan,
} from "../src/lib/entitlementSchedule";
import { COIN_BENEFIT_PRICE_VERSION } from "../src/lib/coinBenefitProposal";
import type { APIGatewayProxyEventV2 } from "aws-lambda";

const requestId = "123e4567-e89b-12d3-a456-426614174000";
const ind = (patch: Record<string, unknown>) => ({
  targets: ["toneCurve"], duration: "week", quantity: 1,
  priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId, ...patch,
});
const fullEvent = (patch: Record<string, unknown>) => ({
  headers: { authorization: "Bearer test" },
  body: JSON.stringify({
    target: "fullPremium", duration: "week", quantity: 1,
    priceVersion: COIN_BENEFIT_PRICE_VERSION, requestId, ...patch,
  }),
}) as unknown as APIGatewayProxyEventV2;
const noDebit = () => expect(
  send.mock.calls.some(([cmd]) => cmd instanceof TransactWriteCommand),
).toBe(false);

beforeEach(() => {
  send.mockReset();
  send.mockResolvedValue({});
  process.env.TABLE_NAME = "test-table";
  process.env.COIN_PRICE_VERSION = COIN_BENEFIT_PRICE_VERSION;
  process.env.COIN_INDIVIDUAL_REDEMPTION_ENABLED = "true";
  process.env.COIN_INDIVIDUAL_REDEMPTION_REVIEW_APPROVED = "true";
  process.env.COIN_INDIVIDUAL_RIGHTS_CONSUMERS_APPROVED = "true";
  process.env.COIN_REDEMPTION_ENABLED = "true";
  process.env.COIN_REDEMPTION_REVIEW_APPROVED = "true";
  process.env.COIN_FULL_PREMIUM_MONTH_COINS = "55000";
  process.env.COIN_FULL_PREMIUM_YEAR_COINS = "550000";
  process.env.COIN_PREMIUM_ANNUAL_REDEMPTION_ENABLED = "true";
});

describe("malformed individual selections refuse before debit", () => {
  it.each([
    [{ targets: [] }, "REDEMPTION_INVALID_SELECTION"],
    [{ targets: "toneCurve" }, "REDEMPTION_INVALID_SELECTION"],
    [{ targets: [42] }, "REDEMPTION_INVALID_SELECTION"],
    [{ targets: Array(12).fill("toneCurve") }, "REDEMPTION_INVALID_SELECTION"],
    [{ targets: ["toneCurve", "toneCurve"] }, "REDEMPTION_INVALID_SELECTION"],
    [{ targets: ["noSuchBenefit"] }, "REDEMPTION_INVALID_SELECTION"],
    [{ targets: ["fullPremium", "toneCurve"] }, "REDEMPTION_OVERLAPPING_BUNDLE"],
    [{ targets: ["allAds", "canvasAds"] }, "REDEMPTION_OVERLAPPING_ADS"],
    [{ duration: "year" }, "REDEMPTION_INVALID_DURATION"],
    [{ quantity: 0 }, "REDEMPTION_INVALID_QUANTITY"],
    [{ quantity: 121 }, "REDEMPTION_INVALID_QUANTITY"],
    [{ quantity: -1 }, "REDEMPTION_INVALID_QUANTITY"],
    [{ quantity: 1.5 }, "REDEMPTION_INVALID_DURATION"],
    [{ quantity: "1" }, "REDEMPTION_INVALID_DURATION"],
    [{ requestId: "not-a-uuid" }, "REDEMPTION_REQUEST_ID_INVALID"],
    [{ requestId: requestId.toUpperCase() }, "REDEMPTION_REQUEST_ID_INVALID"],
    [{ priceVersion: "old-version" }, "REDEMPTION_PRICE_CHANGED"],
    [{ utcOffsetMinutes: 841 }, "REDEMPTION_INVALID_OFFSET"],
    [{ utcOffsetMinutes: -721 }, "REDEMPTION_INVALID_OFFSET"],
    [{ utcOffsetMinutes: 540.5 }, "REDEMPTION_INVALID_OFFSET"],
    [{ utcOffsetMinutes: "540" }, "REDEMPTION_INVALID_OFFSET"],
  ] as const)("rejects %o", async (patch, code) => {
    await expect(redeemIndividualCoins("Naccount", ind(patch)))
      .rejects.toMatchObject({ code });
    noDebit();
  });

  it.each([-720, 0, 540, 840])(
    "accepts the UTC offset boundary %i minutes", async (offset) => {
      const result = await redeemIndividualCoins(
        "Naccount", ind({ utcOffsetMinutes: offset }));
      expect(JSON.parse(result.body ?? "{}").redeemed).toBe(true);
    });
});

describe("malformed Full Premium requests refuse before debit", () => {
  it.each([
    [{ target: "toneCurve" }, "REDEMPTION_NOT_AVAILABLE"],
    [{ duration: "year" }, "REDEMPTION_INVALID_DURATION"],
    [{ quantity: 0 }, "REDEMPTION_INVALID_QUANTITY"],
    [{ quantity: 121 }, "REDEMPTION_INVALID_QUANTITY"],
    [{ quantity: 1.5 }, "REDEMPTION_INVALID_DURATION"],
    [{ months: 1, quantity: 2, duration: "month" },
      "REDEMPTION_INVALID_DURATION"],
    [{ months: 1, duration: "week", quantity: undefined },
      "REDEMPTION_INVALID_DURATION"],
    [{ requestId: "x" }, "REDEMPTION_REQUEST_ID_INVALID"],
    [{ priceVersion: "old" }, "REDEMPTION_PRICE_CHANGED"],
    [{ utcOffsetMinutes: 9999 }, "REDEMPTION_INVALID_OFFSET"],
  ] as const)("rejects %o", async (patch, code) => {
    await expect(redeemCoins(fullEvent(patch)))
      .rejects.toMatchObject({ code });
    noDebit();
  });
});

describe("exact expiry boundaries", () => {
  const now = Date.parse("2026-12-14T00:00:00Z");
  const DAY = 86_400_000;

  it("a benefit ending exactly now is not running and does not queue", () => {
    const planned = plannedSpan({
      now,
      current: { expiresAtEpochMs: now, activeSinceEpochMs: now - 7 * DAY },
      coveringEnds: [now],
      duration: "day", quantity: 1, offsetMinutes: 540,
    });
    expect(planned.start).toBe(now);
    expect(planned.expiresAtEpochMs).toBe(now + DAY);
    expect(planned.activeSinceEpochMs).toBe(now);
  });

  it("a covering end 1ms ahead queues the start by that 1ms", () => {
    const planned = plannedSpan({
      now, coveringEnds: [now + 1],
      duration: "day", quantity: 1, offsetMinutes: 540,
    });
    expect(planned.start).toBe(now + 1);
    expect(planned.expiresAtEpochMs).toBe(now + 1 + DAY);
  });

  it("movedPast leaves an end exactly at the start, moves 1ms past it", () => {
    expect(movedPast({ expiresAtEpochMs: now }, now, DAY)).toBeNull();
    expect(movedPast(
      { expiresAtEpochMs: now + 1, activeSinceEpochMs: now }, now, DAY,
    )).toEqual({
      expiresAtEpochMs: now + 1 + DAY, activeSinceEpochMs: now + DAY,
    });
    // A run that started before the covering time keeps its start.
    expect(movedPast(
      { expiresAtEpochMs: now + DAY, activeSinceEpochMs: now - 1 }, now, DAY,
    )).toEqual({
      expiresAtEpochMs: now + 2 * DAY, activeSinceEpochMs: now - 1,
    });
  });

  it("extending a waiting month run keeps its anchor day", () => {
    const start = Date.parse("2027-01-31T01:00:00Z"); // 10:00 JST
    const planned = plannedSpan({
      now,
      current: {
        expiresAtEpochMs: start, activeSinceEpochMs: start - 31 * DAY,
        monthAnchorDay: 31,
      },
      coveringEnds: [],
      duration: "month", quantity: 1, offsetMinutes: 540,
    });
    expect(planned.start).toBe(start);
    expect(planned.expiresAtEpochMs).toBe(Date.parse("2027-02-28T01:00:00Z"));
    expect(planned.monthAnchorDay).toBe(31);
  });

  it("month quantity boundaries are exact lengths of calendar time", () => {
    const start = Date.parse("2026-01-31T01:00:00Z");
    expect(addPeriod(start, "month", 120, 540))
      .toBe(Date.parse("2036-01-31T01:00:00Z"));
    expect(() => addPeriod(start, "month", 121, 540)).toThrow();
    expect(() => addPeriod(start, "month", 0, 540)).toThrow();
  });
});
