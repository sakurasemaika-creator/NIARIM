import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  RELEASE_CAMPAIGN_ENDS_AT_MS,
  getReleaseCampaign,
  isCampaignActiveAt,
} from "../src/api/routes/campaign";

const request = () => ({ headers: {} }) as unknown as APIGatewayProxyEventV2;

beforeEach(() => {
  delete process.env.RELEASE_CAMPAIGN_ENABLED;
});

afterEach(() => {
  vi.restoreAllMocks();
});

describe("release campaign (2026 year-end, owner decision 2026-12-07)", () => {
  it("ends at 2027-01-01 00:00 JST", () => {
    expect(RELEASE_CAMPAIGN_ENDS_AT_MS).toBe(
      Date.parse("2026-12-31T15:00:00.000Z"),
    );
  });

  it("is inactive before the end only when the flag is on", () => {
    expect(isCampaignActiveAt(true, RELEASE_CAMPAIGN_ENDS_AT_MS - 1)).toBe(
      true,
    );
    expect(isCampaignActiveAt(true, RELEASE_CAMPAIGN_ENDS_AT_MS)).toBe(false);
    expect(isCampaignActiveAt(true, RELEASE_CAMPAIGN_ENDS_AT_MS + 1)).toBe(
      false,
    );
    expect(isCampaignActiveAt(false, RELEASE_CAMPAIGN_ENDS_AT_MS - 1)).toBe(
      false,
    );
  });

  it("is off by default and needs no authentication", async () => {
    const out = await getReleaseCampaign(request());
    const body = JSON.parse(out.body ?? "{}");
    expect(body).toEqual({
      campaignActive: false,
      serverTimeEpochMs: expect.any(Number),
      endsAtEpochMs: RELEASE_CAMPAIGN_ENDS_AT_MS,
    });
  });

  it("is active while the flag is on and the server time is before the end", async () => {
    process.env.RELEASE_CAMPAIGN_ENABLED = "true";
    vi.spyOn(Date, "now").mockReturnValue(
      Date.parse("2026-12-15T12:00:00.000Z"),
    );
    const body = JSON.parse((await getReleaseCampaign(request())).body ?? "{}");
    expect(body.campaignActive).toBe(true);
    expect(body.serverTimeEpochMs).toBe(
      Date.parse("2026-12-15T12:00:00.000Z"),
    );
  });

  it("ends exactly at 2027-01-01 00:00 JST even with the flag on", async () => {
    process.env.RELEASE_CAMPAIGN_ENABLED = "true";
    vi.spyOn(Date, "now").mockReturnValue(RELEASE_CAMPAIGN_ENDS_AT_MS);
    const body = JSON.parse((await getReleaseCampaign(request())).body ?? "{}");
    expect(body.campaignActive).toBe(false);
  });
});
