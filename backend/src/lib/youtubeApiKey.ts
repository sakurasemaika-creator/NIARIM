import { readSecureParameter } from "./ssmParameters";

/**
 * The YouTube Data API key, read from SSM Parameter Store (SecureString)
 * at runtime like every other secret here: only the parameter NAME is in
 * the Lambda environment (`YOUTUBE_API_KEY_PARAMETER`), so the key never
 * appears in the CloudFormation template, the Lambda console's
 * environment list, or a CDK context file. Rotating it is updating the
 * parameter; warm instances pick the new value up within the SSM cache
 * TTL (5 minutes).
 *
 * `YOUTUBE_API_KEY` in the environment is honoured only when no
 * parameter name is configured — the local/test path. Production CDK
 * always sets the parameter name and never the key, and when the
 * parameter is missing the key is simply absent (callers already treat
 * that as "YouTube check disabled"), never a plaintext fallback.
 */
export const YOUTUBE_API_KEY_PARAMETER = "/niarim/youtube/api-key";

export async function youtubeApiKey(): Promise<string | undefined> {
  const parameter = process.env.YOUTUBE_API_KEY_PARAMETER?.trim();
  if (parameter) {
    const value = await readSecureParameter(parameter);
    return value && value !== "REPLACE_ME" ? value : undefined;
  }
  const fromEnv = process.env.YOUTUBE_API_KEY?.trim();
  return fromEnv && fromEnv !== "REPLACE_ME" ? fromEnv : undefined;
}
