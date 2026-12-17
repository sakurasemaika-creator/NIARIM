import { beforeEach, describe, expect, it, vi } from "vitest";
import { GetCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
const { send, collectionsLookup } = vi.hoisted(() => ({
  send: vi.fn(), collectionsLookup: vi.fn(),
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()), ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({
    niarimUserId: "Nverified-account", membershipTier: "free",
  })),
}));
vi.mock("../src/lib/msStoreVerification", async (original) => ({
  ...(await original<typeof import("../src/lib/msStoreVerification")>()),
  queryMsStoreCollections: collectionsLookup,
  fetchEntraAccessToken: vi.fn(async () => "collections-ticket-token"),
}));
import {
  getMsStorePurchaseAvailability, getMyPremium, verifyMyMsStorePremium,
} from "../src/api/routes/msStorePremium";
import {
  buildCollectionsQuery, buildEntraTokenRequestBody,
  evaluateMsStoreCollections, msStoreConfig, storeIdKeyPublisherUserId,
} from "../src/lib/msStoreVerification";

const monthlyStoreId = "9NBLGGH4R315";
const yearlyStoreId = "9NBLGGH4R316";
const storeIds = {
  niarim_premium_monthly: monthlyStoreId,
  niarim_premium_yearly: yearlyStoreId,
} as const;
const now = Date.parse("2026-12-16T00:00:00Z");
const activeItem = {
  productId: monthlyStoreId,
  skuId: "0010",
  skuType: "Full",
  status: "Active",
  startDate: "2026-12-01T00:00:00Z",
  endDate: "2027-01-01T00:00:00Z",
  itemId: "item-123",
  inAppOfferToken: "niarim_premium_monthly",
};
const keyFor = (userId: string) =>
  `header.${Buffer.from(JSON.stringify({ userId })).toString("base64url")}.sig`;
const request = (body: object) => ({
  headers: { authorization: "Bearer test-session" },
  body: JSON.stringify(body),
}) as unknown as APIGatewayProxyEventV2;

function configure() {
  process.env.MSSTORE_PURCHASE_VERIFICATION_ENABLED = "true";
  process.env.MSSTORE_TENANT_ID = "11111111-2222-3333-4444-555555555555";
  process.env.MSSTORE_CLIENT_ID = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee";
  process.env.MSSTORE_MONTHLY_STORE_ID = monthlyStoreId;
  process.env.MSSTORE_YEARLY_STORE_ID = yearlyStoreId;
}

beforeEach(() => {
  process.env.TABLE_NAME = "unit-test-table";
  for (const name of [
    "MSSTORE_PURCHASE_VERIFICATION_ENABLED", "MSSTORE_TENANT_ID",
    "MSSTORE_CLIENT_ID", "MSSTORE_MONTHLY_STORE_ID",
    "MSSTORE_YEARLY_STORE_ID", "MSSTORE_CLIENT_SECRET_PARAMETER",
  ]) delete process.env[name];
  send.mockReset();
  send.mockImplementation(async (command: unknown) =>
    command instanceof GetCommand ? { Item: { itemType: "USER" } } : {});
  collectionsLookup.mockReset();
  collectionsLookup.mockResolvedValue({ items: [activeItem] });
});

describe("Microsoft Store verification configuration", () => {
  it("is fail-closed by default and with partial configuration", async () => {
    expect(msStoreConfig()).toBeNull();
    const out = await getMsStorePurchaseAvailability(request({}));
    expect(JSON.parse(out.body ?? "{}")).toEqual({
      enabled: false, products: [],
    });
    await expect(verifyMyMsStorePremium(
      request({ storeIdKey: keyFor("Nverified-account") }),
    )).rejects.toMatchObject({ code: "MSSTORE_VERIFICATION_DISABLED" });
    expect(collectionsLookup).not.toHaveBeenCalled();
    expect(send).not.toHaveBeenCalled();

    configure();
    delete process.env.MSSTORE_YEARLY_STORE_ID;
    expect(msStoreConfig()).toBeNull();
    configure();
    process.env.MSSTORE_MONTHLY_STORE_ID = "not-a-store-id";
    expect(msStoreConfig()).toBeNull();
  });

  it("reports both add-on Store IDs when configured", async () => {
    configure();
    const out = await getMsStorePurchaseAvailability(request({}));
    expect(JSON.parse(out.body ?? "{}")).toEqual({
      enabled: true,
      products: [
        { productId: "niarim_premium_monthly", storeId: monthlyStoreId },
        { productId: "niarim_premium_yearly", storeId: yearlyStoreId },
      ],
    });
  });

  it("builds the Entra token and collection query requests", () => {
    const body = new URLSearchParams(buildEntraTokenRequestBody({
      clientId: "client", clientSecret: "secret value",
      audience: "https://onestore.microsoft.com",
    }));
    expect(body.get("grant_type")).toBe("client_credentials");
    expect(body.get("resource")).toBe("https://onestore.microsoft.com");
    expect(buildCollectionsQuery({
      storeIdKey: "key", localTicketReference: "Nuser",
      productStoreIds: [monthlyStoreId, yearlyStoreId],
    })).toEqual({
      beneficiaries: [{
        identityType: "b2b", identityValue: "key",
        localTicketReference: "Nuser",
      }],
      productTypes: ["Durable"],
      productSkuIds: [
        { productId: monthlyStoreId }, { productId: yearlyStoreId },
      ],
      validityType: "All",
      maxPageSize: 100,
    });
    expect(storeIdKeyPublisherUserId(keyFor("Nuser"))).toBe("Nuser");
    expect(storeIdKeyPublisherUserId("not-a-jwt")).toBeNull();
  });
});

describe("Microsoft Store collection evaluation", () => {
  it("accepts an active subscription and maps it to the plan", () => {
    const result = evaluateMsStoreCollections(
      { items: [activeItem] }, storeIds, now,
    );
    expect(result.active).toBe(true);
    expect(result.productId).toBe("niarim_premium_monthly");
    expect(result.expiresAtEpochMs).toBe(Date.parse(activeItem.endDate));
    expect(result.itemIdentity).toBe(`${monthlyStoreId}:item-123`);
  });

  it("prefers the later-ending plan when both are owned", () => {
    const result = evaluateMsStoreCollections({ items: [
      activeItem,
      { ...activeItem, productId: yearlyStoreId, itemId: "item-9",
        endDate: "2027-12-01T00:00:00Z" },
    ] }, storeIds, now);
    expect(result.productId).toBe("niarim_premium_yearly");
  });

  it("rejects expired, revoked, unknown and malformed items", () => {
    for (const item of [
      { ...activeItem, status: "Expired" },
      { ...activeItem, status: "Revoked" },
      { ...activeItem, endDate: "2026-12-01T00:00:00Z" },
      { ...activeItem, productId: "9XXXXXXXXXXX" },
      { ...activeItem, endDate: "not-a-date" },
    ]) {
      expect(evaluateMsStoreCollections(
        { items: [item] }, storeIds, now,
      ).active).toBe(false);
    }
    expect(evaluateMsStoreCollections(null, storeIds, now).active)
      .toBe(false);
    expect(evaluateMsStoreCollections({}, storeIds, now).active).toBe(false);
    // The expired item's identity is still reported for record clearing.
    expect(evaluateMsStoreCollections(
      { items: [{ ...activeItem, status: "Expired" }] }, storeIds, now,
    ).inactiveItemIdentity).toBe(`${monthlyStoreId}:item-123`);
  });
});

describe("Microsoft Store premium recording", () => {
  it("records a verified subscription bound by item hash", async () => {
    configure();
    const result = await verifyMyMsStorePremium(
      request({ storeIdKey: keyFor("Nverified-account") }),
    );
    const body = JSON.parse(result.body ?? "{}");
    expect(body.verified).toBe(true);
    expect(body.source).toBe("microsoftStore");
    expect(body.productId).toBe("niarim_premium_monthly");
    expect(body.expiresAtEpochMs).toBe(Date.parse(activeItem.endDate));
    expect(body.autoRenewing).toBeNull();
    const tx = send.mock.calls.find(
      ([command]) => command instanceof TransactWriteCommand,
    )?.[0] as TransactWriteCommand;
    expect(tx).toBeInstanceOf(TransactWriteCommand);
    const itemUpdate = tx.input.TransactItems![0].Update;
    expect(itemUpdate?.Key?.pk).toMatch(/^MSSTORE_PURCHASE#[a-f0-9]{64}$/);
    expect(itemUpdate?.ConditionExpression).toContain("niarimUserId = :owner");
    expect(JSON.stringify(tx.input)).not.toContain("item-123");
  });

  it("refuses a Store ID key minted for another account", async () => {
    configure();
    await expect(verifyMyMsStorePremium(
      request({ storeIdKey: keyFor("Nsomeone-else") }),
    )).rejects.toMatchObject({ code: "MSSTORE_PURCHASE_NOT_OWNED" });
    expect(collectionsLookup).not.toHaveBeenCalled();
    expect(send).not.toHaveBeenCalled();
  });

  it("leaves the record alone when no matching item is owned", async () => {
    configure();
    collectionsLookup.mockResolvedValue({ items: [] });
    const result = await verifyMyMsStorePremium(
      request({ storeIdKey: keyFor("Nverified-account") }),
    );
    const body = JSON.parse(result.body ?? "{}");
    expect(body.verified).toBe(false);
    expect(body.recordCleared).toBe(false);
    expect(send.mock.calls.some(
      ([command]) => command instanceof TransactWriteCommand,
    )).toBe(false);
  });
});

describe("unified premium read", () => {
  it("returns the later-ending of the Play and Microsoft records", async () => {
    const future = Date.now() + 30 * 24 * 3600_000;
    send.mockResolvedValue({ Item: {
      itemType: "USER",
      playPremiumProductId: "niarim_premium_monthly",
      playPremiumExpiresAtEpochMs: future,
      playPremiumVerifiedUntilEpochMs: future,
      msStorePremiumProductId: "niarim_premium_yearly",
      msStorePremiumExpiresAtEpochMs: future + 300 * 24 * 3600_000,
      msStorePremiumVerifiedUntilEpochMs: future,
    } });
    const body = JSON.parse((await getMyPremium(request({}))).body ?? "{}");
    expect(body.premium.source).toBe("microsoftStore");
    expect(body.premium.productId).toBe("niarim_premium_yearly");
  });

  it("keeps a cross-platform term only within the record lease", async () => {
    const day = 24 * 3600_000;
    const checkedAt = Date.now() - day;
    send.mockResolvedValue({ Item: {
      itemType: "USER",
      playPremiumProductId: "niarim_premium_yearly",
      playPremiumExpiresAtEpochMs: Date.now() + 300 * day,
      // The 15-minute lease is long gone; the 7-day record lease stands.
      playPremiumVerifiedUntilEpochMs: checkedAt + 15 * 60_000,
      playPremiumCheckedAtMs: checkedAt,
    } });
    const body = JSON.parse((await getMyPremium(request({}))).body ?? "{}");
    expect(body.premium.source).toBe("googlePlay");
    expect(body.premium.verifiedUntilEpochMs).toBe(checkedAt + 7 * day);
  });

  it("drops a term nobody has re-verified within the lease (refund)", async () => {
    const day = 24 * 3600_000;
    send.mockResolvedValue({ Item: {
      itemType: "USER",
      // Paid through far in the future, but last verified 8 days ago:
      // a refund on the selling store must not premium this platform
      // until the paid-through date.
      msStorePremiumProductId: "niarim_premium_yearly",
      msStorePremiumExpiresAtEpochMs: Date.now() + 300 * day,
      msStorePremiumVerifiedUntilEpochMs: Date.now() - 8 * day,
      msStorePremiumCheckedAtMs: Date.now() - 8 * day,
      // A fresher, shorter Play term still counts.
      playPremiumProductId: "niarim_premium_monthly",
      playPremiumExpiresAtEpochMs: Date.now() + 20 * day,
      playPremiumVerifiedUntilEpochMs: Date.now() - day,
      playPremiumCheckedAtMs: Date.now() - day,
    } });
    const body = JSON.parse((await getMyPremium(request({}))).body ?? "{}");
    expect(body.premium.source).toBe("googlePlay");
    expect(body.premium.productId).toBe("niarim_premium_monthly");
  });

  it("returns null when both records have ended", async () => {
    const past = Date.now() - 1000;
    send.mockResolvedValue({ Item: {
      itemType: "USER",
      playPremiumProductId: "niarim_premium_monthly",
      playPremiumExpiresAtEpochMs: past,
      msStorePremiumProductId: "niarim_premium_monthly",
      msStorePremiumExpiresAtEpochMs: past,
    } });
    const body = JSON.parse((await getMyPremium(request({}))).body ?? "{}");
    expect(body.premium).toBeNull();
  });
});

describe("Microsoft Store fetch timeouts", () => {
  it("bounds both Microsoft calls with an abort signal", async () => {
    const actual = await vi.importActual<
      typeof import("../src/lib/msStoreVerification")>(
      "../src/lib/msStoreVerification");
    configure();
    const config = actual.msStoreConfig()!;
    const inits: { signal?: AbortSignal }[] = [];
    const fetchFn = vi.fn(async (_url: string, init: { signal?: AbortSignal }) => {
      inits.push(init);
      return {
        ok: true, status: 200,
        json: async () => ({ access_token: "x".repeat(32), expires_in: 3600, items: [] }),
      };
    });
    await actual.fetchEntraAccessToken(
      config, actual.MSSTORE_SERVICE_AUDIENCE,
      { fetchFn: fetchFn as never, readSecret: async () => "secret" });
    await actual.queryMsStoreCollections(
      config, { storeIdKey: "key", localTicketReference: "ref" },
      { fetchFn: fetchFn as never, serviceToken: "token" });
    expect(inits).toHaveLength(2);
    for (const init of inits) {
      expect(init.signal).toBeInstanceOf(AbortSignal);
      expect(init.signal!.aborted).toBe(false);
    }
  });
});
