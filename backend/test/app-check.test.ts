import { generateKeyPairSync, sign } from "node:crypto";
import { beforeEach, describe, expect, it } from "vitest";
import {
  appCheckConfigFromEnv,
  checkAppCheck,
  isAppCheckEnforcedRoute,
  resetAppCheckCountersForTest,
  resetAppCheckJwksCacheForTest,
  verifyAppCheckToken,
  type AppCheckConfig,
} from "../src/lib/appCheck";

/**
 * App Check 段階強制の土台。既定は観測のみで遮断せず、enforce かつ
 * 対象ルートに限ってトークン無し・不正を遮断する。管理画面と
 * サーバー間コールバックは設定に書かれても常に除外し、JWKS 障害は
 * fail-open する。署名はテスト用の RSA 鍵で作り、JWKS 取得は注入する。
 */

const { privateKey, publicKey } = generateKeyPairSync("rsa", {
  modulusLength: 2048,
});
const jwk = publicKey.export({ format: "jwk" });
const fetcher = async () => ({ keys: [{ ...jwk, kid: "test-kid" }] });
const nowSeconds = Math.floor(Date.now() / 1000);

function makeToken(
  payload: Record<string, unknown> = {},
  header: Record<string, unknown> = {},
): string {
  const encode = (value: unknown) =>
    Buffer.from(JSON.stringify(value)).toString("base64url");
  const head = encode({ alg: "RS256", typ: "JWT", kid: "test-kid", ...header });
  const body = encode({
    iss: "https://firebaseappcheck.googleapis.com/673224289740",
    aud: ["projects/673224289740"],
    sub: "1:673224289740:android:abc",
    iat: nowSeconds - 10,
    exp: nowSeconds + 3600,
    ...payload,
  });
  const signature = sign(
    "RSA-SHA256",
    Buffer.from(`${head}.${body}`),
    privateKey,
  ).toString("base64url");
  return `${head}.${body}.${signature}`;
}

function config(overrides: Partial<AppCheckConfig> = {}): AppCheckConfig {
  return {
    mode: "observe",
    enforceRoutes: [],
    allowedAppIds: [],
    projectNumber: "673224289740",
    ...overrides,
  };
}

beforeEach(() => {
  resetAppCheckJwksCacheForTest();
  resetAppCheckCountersForTest();
});

describe("App Check token verification", () => {
  it("accepts a correctly signed token for this project", async () => {
    const result = await verifyAppCheckToken(makeToken(), config(), { fetcher });
    expect(result.status).toBe("valid");
    expect(result.appId).toBe("1:673224289740:android:abc");
  });

  it("distinguishes missing, expired, wrong issuer and wrong audience", async () => {
    expect(
      (await verifyAppCheckToken(undefined, config(), { fetcher })).status,
    ).toBe("missing");
    expect(
      (await verifyAppCheckToken(
        makeToken({ exp: nowSeconds - 1 }), config(), { fetcher },
      )).status,
    ).toBe("invalid");
    expect(
      (await verifyAppCheckToken(
        makeToken({ iss: "https://example.com/1" }), config(), { fetcher },
      )).status,
    ).toBe("invalid");
    expect(
      (await verifyAppCheckToken(
        makeToken({ aud: ["projects/999"] }), config(), { fetcher },
      )).status,
    ).toBe("invalid");
  });

  it("rejects an app id outside the allowlist when one is set", async () => {
    const result = await verifyAppCheckToken(
      makeToken(),
      config({ allowedAppIds: ["1:673224289740:android:other"] }),
      { fetcher },
    );
    expect(result.status).toBe("invalid");
  });

  it("reports unavailable, not invalid, when the JWKS fetch fails", async () => {
    const result = await verifyAppCheckToken(makeToken(), config(), {
      fetcher: async () => {
        throw new Error("down");
      },
    });
    expect(result.status).toBe("unavailable");
  });
});

describe("App Check staged enforcement", () => {
  it("defaults to observe with no enforced routes", () => {
    const defaults = appCheckConfigFromEnv({});
    expect(defaults.mode).toBe("observe");
    expect(defaults.enforceRoutes).toEqual([]);
  });

  it("never blocks in observe or off mode", async () => {
    await expect(
      checkAppCheck("POST /reports", {}, { config: config(), fetcher }),
    ).resolves.toMatchObject({ status: "missing" });
    await expect(
      checkAppCheck("POST /reports", {}, {
        config: config({ mode: "off", enforceRoutes: ["POST /reports"] }),
        fetcher,
      }),
    ).resolves.toBeDefined();
  });

  it("blocks a missing token only on an enforced route", async () => {
    const enforcing = config({
      mode: "enforce",
      enforceRoutes: ["POST /reports"],
    });
    await expect(
      checkAppCheck("POST /reports", {}, { config: enforcing, fetcher }),
    ).rejects.toMatchObject({ statusCode: 403, code: "APP_CHECK_REQUIRED" });
    await expect(
      checkAppCheck("POST /works", {}, { config: enforcing, fetcher }),
    ).resolves.toMatchObject({ status: "missing" });
    await expect(
      checkAppCheck(
        "POST /reports",
        { "x-firebase-appcheck": makeToken() },
        { config: enforcing, fetcher },
      ),
    ).resolves.toMatchObject({ status: "valid" });
  });

  it("never enforces admin or server-to-server callbacks", async () => {
    const enforcing = config({
      mode: "enforce",
      enforceRoutes: ["POST /*", "GET /*"],
    });
    for (const signature of [
      "POST /play/rtdn",
      "POST /inquiries",
      "GET /admob/ssv",
      "GET /admin/reports",
      "POST /triage-bot/reports/{id}/triage",
    ]) {
      expect(isAppCheckEnforcedRoute(signature, enforcing)).toBe(false);
      await expect(
        checkAppCheck(signature, {}, { config: enforcing, fetcher }),
      ).resolves.toBeDefined();
    }
    expect(isAppCheckEnforcedRoute("POST /works", enforcing)).toBe(true);
  });

  it("fails open on an enforced route while the JWKS is unavailable", async () => {
    const enforcing = config({
      mode: "enforce",
      enforceRoutes: ["POST /reports"],
    });
    await expect(
      checkAppCheck(
        "POST /reports",
        { "x-firebase-appcheck": makeToken() },
        {
          config: enforcing,
          fetcher: async () => {
            throw new Error("down");
          },
        },
      ),
    ).resolves.toMatchObject({ status: "unavailable" });
  });
});
