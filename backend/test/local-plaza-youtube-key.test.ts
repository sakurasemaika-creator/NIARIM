import { describe, expect, it } from "vitest";
import { YOUTUBE_API_KEY_PARAMETER } from "../src/lib/youtubeApiKey";
import { LOCAL_YOUTUBE_API_KEY, LocalPlaza } from "./e2e/localPlaza";

/**
 * The plaza E2E harness must seed its local SSM with the dummy YouTube key
 * under the exact parameter name production reads. The CDK stack
 * environment gives every Lambda YOUTUBE_API_KEY_PARAMETER, and
 * youtubeApiKey() then ignores the YOUTUBE_API_KEY environment variable,
 * so an unseeded local SSM silently turned every E2E YouTube check into
 * YOUTUBE_NOT_CONFIGURED and blocked Backend CI deploys (2026-12-16/17).
 * This test runs without DynamoDB Local so the drift is caught in the
 * plain CI job too, not only in the E2E job.
 */
describe("LocalPlaza YouTube key seeding", () => {
  it("seeds the dummy key under the production SSM parameter name", () => {
    const plaza = new LocalPlaza({ dynamoEndpoint: "http://127.0.0.1:8701" });
    expect(plaza.ssm.get(YOUTUBE_API_KEY_PARAMETER)).toBe(
      LOCAL_YOUTUBE_API_KEY,
    );
  });
});
