import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import {
  clearEntraTokenCache,
  fetchEntraAccessToken,
  MSSTORE_COLLECTIONS_TIMEOUT_MS,
  MSSTORE_SERVICE_AUDIENCE,
  MSSTORE_TOKEN_TIMEOUT_MS,
  queryMsStoreCollections,
  type FetchLike,
  type MsStoreConfig,
} from "../src/lib/msStoreVerification";
import { RESEND_TIMEOUT_MS } from "../src/lib/moderationNotify";
import { YOUTUBE_API_TIMEOUT_MS } from "../src/lib/youtube";

/**
 * The API Lambda is killed at 10 seconds. Every external call on that
 * path must give up before then — serial calls together — so the caller
 * gets a shaped error instead of a killed Lambda. Batch Lambdas have
 * minutes and are not covered here.
 */
const API_LAMBDA_LIMIT_MS = 10_000;

function source(path: string): string {
  return readFileSync(resolve(__dirname, path), "utf8");
}

describe("external call timeouts on the API Lambda", () => {
  it("keeps single external calls inside the limit with room to spare", () => {
    for (const timeout of [
      YOUTUBE_API_TIMEOUT_MS,
      RESEND_TIMEOUT_MS,
    ]) {
      expect(timeout).toBeLessThanOrEqual(7_000);
      expect(timeout).toBeLessThan(API_LAMBDA_LIMIT_MS);
    }
    // Playback status and comments pass their timeout inline.
    expect(source("../src/api/routes/worksPlaybackStatus.ts"))
      .toContain("fetchYoutubeStatuses([videoId], apiKey, 7_000, true)");
    expect(source("../src/api/routes/youtubeComments.ts"))
      .toContain("AbortSignal.timeout(7_000)");
  });

  it("keeps the serial Microsoft Store calls inside the limit together", () => {
    expect(
      MSSTORE_TOKEN_TIMEOUT_MS + MSSTORE_COLLECTIONS_TIMEOUT_MS,
    ).toBeLessThanOrEqual(8_000);
  });

  it("bounds google-auth-library, whose transporter has no default timeout", () => {
    // gaxios: "A timeout for the request, in milliseconds. No timeout by
    // default." Every client built for the API path sets one.
    expect(source("../src/lib/auth.ts"))
      .toContain("transporterOptions: { timeout: 5_000 }");
    const play = source("../src/lib/playVerification.ts");
    expect(play).toContain("transporterOptions: { timeout: 5_000 }");
    expect(play).toContain("transporterOptions: { timeout: 3_000 }");
    expect(source("../src/lib/push.ts"))
      .toContain("transporterOptions: { timeout: 3_000 }");
  });

  it("passes an abort signal to both Microsoft Store fetches", async () => {
    const config: MsStoreConfig = {
      tenantId: "11111111-1111-4111-8111-111111111111",
      clientId: "22222222-2222-4222-8222-222222222222",
      storeIds: {
        niarim_premium_monthly: "AAAAAAAAAAAA",
        niarim_premium_yearly: "BBBBBBBBBBBB",
      },
      clientSecretParameter: "/test/msstore-secret",
    };
    const signals: unknown[] = [];
    const fetchFn: FetchLike = async (_url, init) => {
      signals.push(init.signal);
      return {
        ok: true,
        status: 200,
        json: async () => ({
          access_token: "test-access-token-value",
          expires_in: 3600,
          items: [],
        }),
      };
    };
    clearEntraTokenCache();
    await fetchEntraAccessToken(config, MSSTORE_SERVICE_AUDIENCE, {
      fetchFn,
      readSecret: async () => "test-secret",
    });
    clearEntraTokenCache();
    await queryMsStoreCollections(
      config,
      { storeIdKey: "key", localTicketReference: "user" },
      { fetchFn, readSecret: async () => "test-secret" } as never,
    );
    // Token mint inside the query, then the query itself: three fetches,
    // every one bounded.
    expect(signals).toHaveLength(3);
    for (const signal of signals) {
      expect(signal).toBeInstanceOf(AbortSignal);
    }
  });
});
