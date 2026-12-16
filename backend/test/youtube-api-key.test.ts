// The YouTube Data API key lives in SSM Parameter Store (SecureString),
// never in a Lambda environment variable or CDK context. Only the
// parameter name is configured in production; the plain environment
// variable remains a local/test path, used only when no parameter name
// is set, so a missing parameter can never fall back to plaintext.
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

const { readParameter } = vi.hoisted(() => ({ readParameter: vi.fn() }));
vi.mock("../src/lib/ssmParameters", () => ({
  readSecureParameter: readParameter,
}));

import { youtubeApiKey } from "../src/lib/youtubeApiKey";

beforeEach(() => {
  readParameter.mockReset();
  delete process.env.YOUTUBE_API_KEY;
  delete process.env.YOUTUBE_API_KEY_PARAMETER;
});

afterEach(() => {
  delete process.env.YOUTUBE_API_KEY;
  delete process.env.YOUTUBE_API_KEY_PARAMETER;
});

describe("youtubeApiKey", () => {
  it("reads the key from the configured SSM parameter", async () => {
    process.env.YOUTUBE_API_KEY_PARAMETER = "/niarim/youtube/api-key";
    readParameter.mockResolvedValue("ssm-key");
    await expect(youtubeApiKey()).resolves.toBe("ssm-key");
    expect(readParameter).toHaveBeenCalledWith("/niarim/youtube/api-key");
  });

  it("never falls back to a plaintext environment key in production shape", async () => {
    process.env.YOUTUBE_API_KEY_PARAMETER = "/niarim/youtube/api-key";
    process.env.YOUTUBE_API_KEY = "plaintext-key";
    readParameter.mockResolvedValue(undefined);
    await expect(youtubeApiKey()).resolves.toBeUndefined();
  });

  it("uses the environment key only when no parameter is configured", async () => {
    process.env.YOUTUBE_API_KEY = "local-key";
    await expect(youtubeApiKey()).resolves.toBe("local-key");
    expect(readParameter).not.toHaveBeenCalled();
  });

  it("treats the old REPLACE_ME placeholder as unconfigured", async () => {
    process.env.YOUTUBE_API_KEY = "REPLACE_ME";
    await expect(youtubeApiKey()).resolves.toBeUndefined();
    process.env.YOUTUBE_API_KEY_PARAMETER = "/niarim/youtube/api-key";
    readParameter.mockResolvedValue("REPLACE_ME");
    await expect(youtubeApiKey()).resolves.toBeUndefined();
  });
});
