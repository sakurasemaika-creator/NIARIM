import { createPublicKey, verify as verifySignature } from "node:crypto";
import { ApiError } from "./response";

/**
 * Firebase App Check の段階強制の土台（観測が既定、強制は既定オフ）。
 *
 * アプリ（Android）は Play Integrity のトークンを
 * `x-firebase-appcheck` ヘッダーで送る（lib/services/app_check_service.dart）。
 * ここではその JWT を Firebase 公式手順どおり検証する:
 * JWKS（https://firebaseappcheck.googleapis.com/v1/jwks）の RS256 署名、
 * typ=JWT、iss=https://firebaseappcheck.googleapis.com/<projectNumber>、
 * aud に projects/<projectNumber> を含むこと、exp/iat。
 * Admin SDK は足さない（依存と資格情報を増やさないため）。
 *
 * 運用スイッチはすべて環境変数で、デプロイなしに Lambda の環境変数更新
 * だけで即時に切り替え・無効化できる:
 * - APP_CHECK_MODE: "observe"（既定）| "enforce" | "off"。
 *   observe は検証して集計ログだけ出し、決して遮断しない。
 *   off は検証もしない（誤遮断時の即時無効化）。
 * - APP_CHECK_ENFORCE_ROUTES: enforce 時に遮断対象にするルート署名
 *   （"POST /reports" の形。末尾 "/*" で前方一致）。空（既定）なら
 *   enforce でも何も遮断しない。
 * - APP_CHECK_ALLOWED_APP_IDS: 許可する Firebase App ID（sub）の
 *   カンマ区切り。空ならプロジェクト内のどのアプリでもよい。
 * - APP_CHECK_PROJECT_NUMBER: 既定は NIARIM のプロジェクト番号。
 *
 * 遮断しないもの:
 * - ブラウザ管理画面・サーバー間コールバック（/admin/*、/triage-bot/*、
 *   POST /inquiries、GET /admob/ssv、POST /play/rtdn）は App Check
 *   トークンを付けられない呼び出し元なので、設定に書かれても常に除外。
 * - JWKS 取得に失敗したとき（Google 側障害・ネットワーク）は
 *   fail-open で通し、集計に unavailable として残す。トークンが無い・
 *   不正なときだけ、対象ルートで遮断する。
 *
 * 注意: Windows 版・Web は現時点でトークンを付けられない。共有ルートを
 * 強制対象にすると Windows 利用者を遮断するため、強制開始の条件は
 * backend/README.md「App Check の段階強制」を参照。
 *
 * ログはリクエストごとに出さない（CloudWatch Logs の無料枠を守るため）。
 * コンテナ内でルート署名×結果を数え、60 秒に 1 回まで
 * `{"appCheck": {...}}` の 1 行にまとめて出す。トークン自体は出さない。
 */

export type AppCheckMode = "off" | "observe" | "enforce";
export type AppCheckStatus = "valid" | "missing" | "invalid" | "unavailable";

export interface AppCheckConfig {
  mode: AppCheckMode;
  enforceRoutes: readonly string[];
  allowedAppIds: readonly string[];
  projectNumber: string;
}

const DEFAULT_PROJECT_NUMBER = "673224289740";
const JWKS_URL = "https://firebaseappcheck.googleapis.com/v1/jwks";
const JWKS_CACHE_MS = 6 * 60 * 60 * 1000;
const MAX_TOKEN_CHARS = 8192;
const LOG_FLUSH_INTERVAL_MS = 60_000;

/** App Check トークンを付けられない呼び出し元のルート。常に除外する。 */
const ALWAYS_EXEMPT_PREFIXES = ["/admin/", "/triage-bot/"] as const;
const ALWAYS_EXEMPT_SIGNATURES = new Set([
  "POST /inquiries",
  "GET /admob/ssv",
  "POST /play/rtdn",
]);

export function appCheckConfigFromEnv(
  env: Record<string, string | undefined> = process.env,
): AppCheckConfig {
  const rawMode = (env.APP_CHECK_MODE ?? "observe").trim().toLowerCase();
  const mode: AppCheckMode =
    rawMode === "enforce" || rawMode === "off" ? rawMode : "observe";
  const split = (value: string | undefined) =>
    (value ?? "").split(",").map((part) => part.trim()).filter(Boolean);
  const projectNumber =
    (env.APP_CHECK_PROJECT_NUMBER ?? "").trim() || DEFAULT_PROJECT_NUMBER;
  return {
    mode,
    enforceRoutes: split(env.APP_CHECK_ENFORCE_ROUTES),
    allowedAppIds: split(env.APP_CHECK_ALLOWED_APP_IDS),
    projectNumber: /^[0-9]+$/.test(projectNumber)
      ? projectNumber
      : DEFAULT_PROJECT_NUMBER,
  };
}

export function isAppCheckExempt(signature: string): boolean {
  if (ALWAYS_EXEMPT_SIGNATURES.has(signature)) return true;
  const path = signature.slice(signature.indexOf(" ") + 1);
  return ALWAYS_EXEMPT_PREFIXES.some((prefix) => path.startsWith(prefix));
}

export function isAppCheckEnforcedRoute(
  signature: string,
  config: AppCheckConfig,
): boolean {
  if (config.mode !== "enforce" || isAppCheckExempt(signature)) return false;
  return config.enforceRoutes.some((pattern) =>
    pattern.endsWith("/*")
      ? signature.startsWith(pattern.slice(0, -1))
      : signature === pattern,
  );
}

interface Jwk {
  kid?: string;
  kty?: string;
  n?: string;
  e?: string;
}

export type JwksFetcher = () => Promise<{ keys: Jwk[] }>;

const defaultFetchJwks: JwksFetcher = async () => {
  const response = await fetch(JWKS_URL, {
    signal: AbortSignal.timeout(3000),
  });
  if (!response.ok) throw new Error(`JWKS HTTP ${response.status}`);
  return (await response.json()) as { keys: Jwk[] };
};

let jwksCache: { keys: Jwk[]; fetchedAt: number } | undefined;

export function resetAppCheckJwksCacheForTest(): void {
  jwksCache = undefined;
}

async function loadJwks(
  fetcher: JwksFetcher,
  now: number,
  forceRefresh: boolean,
): Promise<Jwk[]> {
  if (
    !forceRefresh &&
    jwksCache &&
    now - jwksCache.fetchedAt < JWKS_CACHE_MS
  ) {
    return jwksCache.keys;
  }
  const { keys } = await fetcher();
  if (!Array.isArray(keys)) throw new Error("JWKS malformed");
  jwksCache = { keys, fetchedAt: now };
  return keys;
}

function decodeJsonSegment(segment: string): Record<string, unknown> {
  const parsed: unknown = JSON.parse(
    Buffer.from(segment, "base64url").toString("utf8"),
  );
  if (typeof parsed !== "object" || parsed === null) {
    throw new Error("JWT segment is not an object");
  }
  return parsed as Record<string, unknown>;
}

export interface AppCheckVerification {
  status: AppCheckStatus;
  appId?: string;
}

/**
 * トークン 1 件を検証する。例外は投げず、結果を status で返す
 * （missing / invalid / unavailable を区別して集計するため）。
 */
export async function verifyAppCheckToken(
  token: string | undefined,
  config: AppCheckConfig,
  options: { fetcher?: JwksFetcher; nowMs?: number } = {},
): Promise<AppCheckVerification> {
  if (!token) return { status: "missing" };
  if (token.length > MAX_TOKEN_CHARS) return { status: "invalid" };
  const parts = token.split(".");
  if (parts.length !== 3) return { status: "invalid" };

  let header: Record<string, unknown>;
  let payload: Record<string, unknown>;
  try {
    header = decodeJsonSegment(parts[0]);
    payload = decodeJsonSegment(parts[1]);
  } catch {
    return { status: "invalid" };
  }
  if (header.alg !== "RS256" || header.typ !== "JWT") {
    return { status: "invalid" };
  }
  const kid = typeof header.kid === "string" ? header.kid : undefined;
  if (!kid) return { status: "invalid" };

  const nowMs = options.nowMs ?? Date.now();
  const nowSeconds = Math.floor(nowMs / 1000);
  const exp = typeof payload.exp === "number" ? payload.exp : undefined;
  const iat = typeof payload.iat === "number" ? payload.iat : undefined;
  if (exp === undefined || exp <= nowSeconds) return { status: "invalid" };
  if (iat !== undefined && iat > nowSeconds + 300) {
    return { status: "invalid" };
  }
  if (
    payload.iss !==
    `https://firebaseappcheck.googleapis.com/${config.projectNumber}`
  ) {
    return { status: "invalid" };
  }
  const audiences = Array.isArray(payload.aud)
    ? payload.aud
    : [payload.aud];
  if (!audiences.includes(`projects/${config.projectNumber}`)) {
    return { status: "invalid" };
  }
  const appId = typeof payload.sub === "string" ? payload.sub : undefined;
  if (
    config.allowedAppIds.length > 0 &&
    (appId === undefined || !config.allowedAppIds.includes(appId))
  ) {
    return { status: "invalid" };
  }

  const fetcher = options.fetcher ?? defaultFetchJwks;
  let keys: Jwk[];
  try {
    keys = await loadJwks(fetcher, nowMs, false);
    if (!keys.some((key) => key.kid === kid)) {
      // 鍵ローテーション直後の可能性。1 回だけ取り直す。
      keys = await loadJwks(fetcher, nowMs, true);
    }
  } catch {
    return { status: "unavailable" };
  }
  const jwk = keys.find((key) => key.kid === kid && key.kty === "RSA");
  if (!jwk || !jwk.n || !jwk.e) return { status: "invalid" };

  try {
    const publicKey = createPublicKey({
      key: { kty: "RSA", n: jwk.n, e: jwk.e },
      format: "jwk",
    });
    const signed = Buffer.from(`${parts[0]}.${parts[1]}`, "utf8");
    const signature = Buffer.from(parts[2], "base64url");
    const ok = verifySignature("RSA-SHA256", signed, publicKey, signature);
    return ok ? { status: "valid", appId } : { status: "invalid" };
  } catch {
    return { status: "invalid" };
  }
}

// --- 集計ログ（60 秒に 1 行まで） ---

const counters = new Map<string, number>();
let lastFlushAt = 0;

function recordObservation(
  signature: string,
  status: AppCheckStatus,
  enforced: boolean,
  nowMs: number,
): void {
  const key = `${signature}|${status}|${enforced ? "enforced" : "observed"}`;
  counters.set(key, (counters.get(key) ?? 0) + 1);
  if (nowMs - lastFlushAt < LOG_FLUSH_INTERVAL_MS) return;
  lastFlushAt = nowMs;
  const summary: Record<string, number> = {};
  for (const [counterKey, count] of counters) summary[counterKey] = count;
  counters.clear();
  console.log(JSON.stringify({ appCheck: summary }));
}

export function resetAppCheckCountersForTest(): void {
  counters.clear();
  lastFlushAt = 0;
}

/**
 * ルート処理の前に呼ぶ。observe / off では決して遮断しない。
 * enforce かつ対象ルートで、トークンが無い・不正なときだけ
 * 403 APP_CHECK_REQUIRED を投げる。JWKS 障害（unavailable）は通す。
 */
export async function checkAppCheck(
  signature: string,
  headers: Record<string, string | undefined> | undefined,
  options: {
    config?: AppCheckConfig;
    fetcher?: JwksFetcher;
    nowMs?: number;
  } = {},
): Promise<AppCheckVerification> {
  const config = options.config ?? appCheckConfigFromEnv();
  if (config.mode === "off" || isAppCheckExempt(signature)) {
    return { status: "missing" };
  }
  const token =
    headers?.["x-firebase-appcheck"] ?? headers?.["X-Firebase-AppCheck"];
  const result = await verifyAppCheckToken(token, config, options);
  const enforced = isAppCheckEnforcedRoute(signature, config);
  recordObservation(
    signature,
    result.status,
    enforced,
    options.nowMs ?? Date.now(),
  );
  if (
    enforced &&
    (result.status === "missing" || result.status === "invalid")
  ) {
    throw new ApiError(
      403,
      "アプリの確認ができませんでした。アプリを最新版にして、もう一度お試しください。",
      "APP_CHECK_REQUIRED",
    );
  }
  return result;
}
