import { readSecureParameter } from "./ssmParameters";

/**
 * Microsoft Store subscription verification (Windows版, 2026-12-16).
 *
 * Windows.Services.Store has no client-side receipt, so the purchase is
 * verified server-side with the Microsoft Store collection API
 * (https://learn.microsoft.com/windows/uwp/monetize/view-and-grant-products-from-a-service):
 *
 * 1. This service mints Microsoft Entra ID access tokens with the
 *    client-credentials grant. Three audiences exist: the service token
 *    (`https://onestore.microsoft.com`, Authorization header for the
 *    collection API, never sent to the client), the collections ID key
 *    ticket (`https://onestore.microsoft.com/b2b/keys/create/collections`,
 *    handed to the app), and the purchase ID key ticket (unused here).
 * 2. The app calls StoreContext.GetCustomerCollectionsIdAsync(ticket,
 *    publisherUserId) and sends the resulting Microsoft Store ID key (a
 *    JWT representing the Microsoft account signed in to the Store on
 *    that device, valid 30 days) to this backend.
 * 3. This service queries POST
 *    https://collections.mp.microsoft.com/v6.0/collections/query with
 *    the service token and the key, and reads the owned Durable
 *    add-ons (subscription add-ons are Durable products).
 *
 * The Entra application must be associated with the app in Partner
 * Center (app > Services > Product collections and purchases > Client
 * ID) or the collection API answers nothing for it. Configuration is
 * environment-driven and fail-closed, exactly like the Play path: with
 * any value missing the feature reports itself disabled and no
 * Microsoft endpoint is called, so production keeps its current
 * behaviour until the owner finishes the Partner Center / Entra setup.
 * The client secret lives in SSM Parameter Store; only its parameter
 * name is an environment variable.
 */

export const MSSTORE_PLAN_PRODUCTS = [
  "niarim_premium_monthly",
  "niarim_premium_yearly",
] as const;
export type MsStorePlanProductId = (typeof MSSTORE_PLAN_PRODUCTS)[number];

export const MSSTORE_SERVICE_AUDIENCE = "https://onestore.microsoft.com";
export const MSSTORE_COLLECTIONS_TICKET_AUDIENCE =
  "https://onestore.microsoft.com/b2b/keys/create/collections";
export const MSSTORE_COLLECTIONS_QUERY_URL =
  "https://collections.mp.microsoft.com/v6.0/collections/query";

/** Default SSM parameter holding the Entra client secret. */
export const MSSTORE_CLIENT_SECRET_PARAMETER =
  "/niarim/msstore/client-secret";

export interface MsStoreConfig {
  tenantId: string;
  clientId: string;
  /** Partner Center Store ID (12 characters) of each subscription add-on. */
  storeIds: Record<MsStorePlanProductId, string>;
  clientSecretParameter: string;
}

const GUID = /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/;
/** Partner Center Store IDs are 12 alphanumeric characters. */
const STORE_ID = /^[A-Za-z0-9]{12}$/;

/**
 * The configured Microsoft Store verification identity, or null when
 * anything is missing or malformed. The enabled flag alone never turns
 * the feature on: tenant, client and both add-on Store IDs must also
 * be present, mirroring playWorkloadIdentityConfig().
 */
export function msStoreConfig(
  env: NodeJS.ProcessEnv = process.env,
): MsStoreConfig | null {
  if (env.MSSTORE_PURCHASE_VERIFICATION_ENABLED !== "true") return null;
  const tenantId = env.MSSTORE_TENANT_ID?.trim() ?? "";
  const clientId = env.MSSTORE_CLIENT_ID?.trim() ?? "";
  const monthly = env.MSSTORE_MONTHLY_STORE_ID?.trim() ?? "";
  const yearly = env.MSSTORE_YEARLY_STORE_ID?.trim() ?? "";
  if (!GUID.test(tenantId) || !GUID.test(clientId)) return null;
  if (!STORE_ID.test(monthly) || !STORE_ID.test(yearly)) return null;
  if (monthly === yearly) return null;
  const clientSecretParameter =
    env.MSSTORE_CLIENT_SECRET_PARAMETER?.trim() ||
    MSSTORE_CLIENT_SECRET_PARAMETER;
  return {
    tenantId,
    clientId,
    storeIds: {
      niarim_premium_monthly: monthly,
      niarim_premium_yearly: yearly,
    },
    clientSecretParameter,
  };
}

export type FetchLike = (
  url: string,
  init: {
    method: string;
    headers: Record<string, string>;
    body: string;
    signal?: AbortSignal;
  },
) => Promise<{ ok: boolean; status: number; json(): Promise<unknown> }>;

/**
 * Timeouts for the two serial Microsoft calls (Entra token, then the
 * collection query) on the API Lambda, whose limit is 10 seconds: each
 * call gets 4 seconds so the pair, plus the DynamoDB work around them,
 * still ends with a shaped error instead of a killed Lambda.
 */
export const MSSTORE_TOKEN_TIMEOUT_MS = 4_000;
export const MSSTORE_COLLECTIONS_TIMEOUT_MS = 4_000;

/** Form body for the Entra client-credentials token request. */
export function buildEntraTokenRequestBody(input: {
  clientId: string;
  clientSecret: string;
  audience: string;
}): string {
  const params = new URLSearchParams({
    grant_type: "client_credentials",
    client_id: input.clientId,
    client_secret: input.clientSecret,
    resource: input.audience,
  });
  return params.toString();
}

interface CachedToken {
  token: string;
  expiresAtEpochMs: number;
}
const tokenCache = new Map<string, CachedToken>();

/**
 * Mints (or reuses) an Entra access token for one audience. Tokens live
 * about 60 minutes; the cache keeps a five-minute safety margin. The
 * client secret is read from SSM on each mint and never logged.
 */
export async function fetchEntraAccessToken(
  config: MsStoreConfig,
  audience: string,
  deps: {
    fetchFn?: FetchLike;
    readSecret?: (name: string) => Promise<string | undefined>;
    now?: number;
  } = {},
): Promise<string> {
  const now = deps.now ?? Date.now();
  const cacheKey = `${config.tenantId}:${config.clientId}:${audience}`;
  const cached = tokenCache.get(cacheKey);
  if (cached && cached.expiresAtEpochMs - 5 * 60_000 > now) {
    return cached.token;
  }
  const secret = await (deps.readSecret ?? readSecureParameter)(
    config.clientSecretParameter,
  );
  if (!secret) {
    throw new Error("Microsoft Store client secret is not configured");
  }
  const fetchFn = deps.fetchFn ?? (fetch as unknown as FetchLike);
  const response = await fetchFn(
    `https://login.microsoftonline.com/${config.tenantId}/oauth2/token`,
    {
      method: "POST",
      signal: AbortSignal.timeout(MSSTORE_TOKEN_TIMEOUT_MS),
      headers: { "content-type": "application/x-www-form-urlencoded" },
      body: buildEntraTokenRequestBody({
        clientId: config.clientId,
        clientSecret: secret,
        audience,
      }),
    },
  );
  if (!response.ok) {
    throw new Error(`Entra token request failed (${response.status})`);
  }
  const raw = (await response.json()) as {
    access_token?: unknown;
    expires_in?: unknown;
  };
  if (typeof raw.access_token !== "string" || raw.access_token.length < 16) {
    throw new Error("Entra token response had no access token");
  }
  const expiresInSeconds =
    typeof raw.expires_in === "number" && raw.expires_in > 0
      ? raw.expires_in
      : 3600;
  tokenCache.set(cacheKey, {
    token: raw.access_token,
    expiresAtEpochMs: now + expiresInSeconds * 1000,
  });
  return raw.access_token;
}

/** Test hook: forget cached Entra tokens. */
export function clearEntraTokenCache(): void {
  tokenCache.clear();
}

/**
 * Body of the collection API query. `localTicketReference` must be the
 * userId claim embedded in the Store ID key (the publisherUserId the
 * app passed to GetCustomerCollectionsIdAsync, here the NIARIM user
 * id). validityType "All" also returns expired/revoked items so a
 * refunded or lapsed subscription can clear its record; the evaluator
 * decides what is active.
 */
export function buildCollectionsQuery(input: {
  storeIdKey: string;
  localTicketReference: string;
  productStoreIds: string[];
}): Record<string, unknown> {
  return {
    beneficiaries: [
      {
        identityType: "b2b",
        identityValue: input.storeIdKey,
        localTicketReference: input.localTicketReference,
      },
    ],
    productTypes: ["Durable"],
    productSkuIds: input.productStoreIds.map((productId) => ({ productId })),
    validityType: "All",
    maxPageSize: 100,
  };
}

export interface MsStoreEntitlement {
  active: boolean;
  /** Plan product id (niarim_premium_monthly / _yearly) when active. */
  productId: MsStorePlanProductId | null;
  expiresAtEpochMs: number | null;
  /**
   * Stable identity of the owned item (itemId, falling back to the
   * transaction/order id). Hashed by the caller and bound to one
   * NIARIM account, like the Play purchase token hash, so one
   * Microsoft account's subscription cannot premium-enable several
   * Google accounts.
   */
  itemIdentity: string | null;
  /**
   * The same identity for an inactive (expired/revoked) item, so the
   * caller can clear the record only when it is the same purchase.
   */
  inactiveItemIdentity: string | null;
}

function parseDateMs(value: unknown): number | null {
  if (typeof value !== "string") return null;
  const ms = Date.parse(value);
  return Number.isFinite(ms) ? ms : null;
}

/**
 * Reads one collection API response. Only the two configured
 * subscription add-ons count; an item is active when its status is
 * Active and its end date is still ahead. When both plans are owned
 * (plan change overlap), the later end wins. The collection API does
 * not report auto-renew state, so callers surface it as unknown.
 */
export function evaluateMsStoreCollections(
  raw: unknown,
  storeIds: Record<MsStorePlanProductId, string>,
  now: number,
): MsStoreEntitlement {
  const inactive: MsStoreEntitlement = {
    active: false,
    productId: null,
    expiresAtEpochMs: null,
    itemIdentity: null,
    inactiveItemIdentity: null,
  };
  if (typeof raw !== "object" || raw === null) return inactive;
  const items = (raw as { items?: unknown }).items;
  if (!Array.isArray(items)) return inactive;
  const planByStoreId = new Map<string, MsStorePlanProductId>([
    [storeIds.niarim_premium_monthly, "niarim_premium_monthly"],
    [storeIds.niarim_premium_yearly, "niarim_premium_yearly"],
  ]);
  let best: MsStoreEntitlement | null = null;
  let inactiveIdentity: string | null = null;
  for (const item of items) {
    if (typeof item !== "object" || item === null) continue;
    const record = item as Record<string, unknown>;
    const productId =
      typeof record.productId === "string"
        ? planByStoreId.get(record.productId)
        : undefined;
    if (!productId) continue;
    const identity =
      typeof record.itemId === "string" && record.itemId
        ? `${record.productId}:${record.itemId}`
        : typeof record.transactionId === "string" && record.transactionId
          ? `${record.productId}:tx:${record.transactionId}`
          : typeof record.orderId === "string" && record.orderId
            ? `${record.productId}:order:${record.orderId}`
            : null;
    const endMs = parseDateMs(record.endDate);
    const isActive =
      record.status === "Active" && endMs !== null && endMs > now;
    if (!isActive) {
      if (identity && inactiveIdentity === null) {
        inactiveIdentity = identity;
      }
      continue;
    }
    if (best === null || endMs! > (best.expiresAtEpochMs ?? 0)) {
      best = {
        active: true,
        productId,
        expiresAtEpochMs: endMs,
        itemIdentity: identity,
        inactiveItemIdentity: null,
      };
    }
  }
  if (best) return { ...best, inactiveItemIdentity: inactiveIdentity };
  return { ...inactive, inactiveItemIdentity: inactiveIdentity };
}

/**
 * The publisherUserId claim embedded in a Microsoft Store ID key. The
 * key is a JWT; the signature is validated by Microsoft when the
 * collection API consumes the key, so here only the payload is read,
 * to refuse a key minted for a different NIARIM account.
 */
export function storeIdKeyPublisherUserId(key: string): string | null {
  const parts = key.split(".");
  if (parts.length !== 3) return null;
  try {
    const payload = JSON.parse(
      Buffer.from(parts[1], "base64url").toString("utf8"),
    ) as Record<string, unknown>;
    return typeof payload.userId === "string" ? payload.userId : null;
  } catch {
    return null;
  }
}

/** Queries the collection API for one Store ID key. */
export async function queryMsStoreCollections(
  config: MsStoreConfig,
  input: { storeIdKey: string; localTicketReference: string },
  deps: { fetchFn?: FetchLike; serviceToken?: string } = {},
): Promise<unknown> {
  const serviceToken =
    deps.serviceToken ??
    (await fetchEntraAccessToken(config, MSSTORE_SERVICE_AUDIENCE, deps));
  const fetchFn = deps.fetchFn ?? (fetch as unknown as FetchLike);
  const response = await fetchFn(MSSTORE_COLLECTIONS_QUERY_URL, {
    method: "POST",
    signal: AbortSignal.timeout(MSSTORE_COLLECTIONS_TIMEOUT_MS),
    headers: {
      authorization: `Bearer ${serviceToken}`,
      "content-type": "application/json",
    },
    body: JSON.stringify(
      buildCollectionsQuery({
        storeIdKey: input.storeIdKey,
        localTicketReference: input.localTicketReference,
        productStoreIds: [
          config.storeIds.niarim_premium_monthly,
          config.storeIds.niarim_premium_yearly,
        ],
      }),
    ),
  });
  if (!response.ok) {
    throw new Error(`Collection API query failed (${response.status})`);
  }
  return response.json();
}
