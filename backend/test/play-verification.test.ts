import { beforeEach, describe, expect, it, vi } from "vitest";
import { GetCommand, QueryCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
const { send, googleLookup } = vi.hoisted(() => ({
  send: vi.fn(), googleLookup: vi.fn(),
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()), ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({
    niarimUserId: "Nverified-account", membershipTier: "free",
  })),
}));
vi.mock("../src/lib/playVerification", async (original) => ({
  ...(await original<typeof import("../src/lib/playVerification")>()),
  queryGooglePlaySubscription: googleLookup,
}));
import { verifyMyPlayPremium, getPlayPurchaseAvailability } from "../src/api/routes/playPremium";
import {
  evaluatePlaySubscription, playObfuscatedAccountId,
  playPurchaseBelongsToAccount, playWorkloadIdentityConfig,
} from "../src/lib/playVerification";
const productId = "niarim_premium_monthly";
const purchaseToken = "long-google-play-token-1234567890";
const valid = {
  subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
  lineItems: [{ productId, expiryTime: "2028-01-01T00:00:00Z" }],
};
const request = (body: object) => ({
  headers: { authorization: "Bearer test" },
  body: JSON.stringify(body),
}) as unknown as APIGatewayProxyEventV2;
beforeEach(() => {
  process.env.TABLE_NAME = "unit-test-table";
  process.env.PLAY_ANDROID_PACKAGE_NAME = "com.niarim.niarim";
  process.env.PLAY_WIF_AUDIENCE =
    "//iam.googleapis.com/projects/123456789/locations/global/workloadIdentityPools/play-tests/providers/aws-lambda";
  process.env.PLAY_VERIFIER_SERVICE_ACCOUNT =
    "niarim-play-test@play-ci.iam.gserviceaccount.com";
  delete process.env.PLAY_PURCHASE_VERIFICATION_ENABLED;
  send.mockReset(); send.mockResolvedValue({});
  googleLookup.mockReset(); googleLookup.mockResolvedValue(valid);
});
describe("Google Play purchase verification", () => {
  it("declines Billing preflight when backend verifier is off", async () => {
    const out = await getPlayPurchaseAvailability(request({}));
    expect(JSON.parse(out.body ?? "{}")).toEqual({enabled:false,products:[]});
    expect(send).not.toHaveBeenCalled();
    expect(googleLookup).not.toHaveBeenCalled();
  });
  it("never offers paid Billing when the Google Play WIF identity is absent", async () => {
    process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
    delete process.env.PLAY_WIF_AUDIENCE;
    expect(playWorkloadIdentityConfig()).toBeNull();
    expect(JSON.parse((await getPlayPurchaseAvailability(request({}))).body ?? "{}"))
      .toMatchObject({ enabled: false, products: [] });
    await expect(verifyMyPlayPremium(request({ productId, purchaseToken })))
      .rejects.toMatchObject({ code: "PLAY_VERIFICATION_DISABLED" });
    expect(googleLookup).not.toHaveBeenCalled();
    expect(send).not.toHaveBeenCalled();
  });
  it("rejects malformed WIF identifiers and never falls back to FCM credentials", async () => {
    process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
    process.env.PLAY_WIF_AUDIENCE = "https://example.invalid/redirect";
    process.env.FCM_WIF_AUDIENCE = "//iam.googleapis.com/projects/123456789/locations/global/workloadIdentityPools/fcm/providers/aws";
    process.env.FCM_SENDER_SERVICE_ACCOUNT = "fcm@test.iam.gserviceaccount.com";
    expect(playWorkloadIdentityConfig()).toBeNull();
    expect(JSON.parse((await getPlayPurchaseAvailability(request({}))).body ?? "{}"))
      .toMatchObject({ enabled: false, products: [] });
    expect(send).not.toHaveBeenCalled();
  });
  it("only reports server-side product IDs when enabled", async () => {
    process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
    const out = await getPlayPurchaseAvailability(request({}));
    expect(JSON.parse(out.body ?? "{}")).toMatchObject({
      enabled: true, products: ["niarim_premium_monthly", "niarim_premium_yearly"],
    });
    expect(send).not.toHaveBeenCalled();
  });
  it("shows the temporary suspension message while purchase verification is off", async () => {
    await expect(verifyMyPlayPremium(request({productId,purchaseToken})))
      .rejects.toMatchObject({
        code: "PLAY_VERIFICATION_DISABLED",
        message: "Google Playでの購入確認は一時的に停止しています",
      });
    expect(googleLookup).not.toHaveBeenCalled();
    expect(send).not.toHaveBeenCalled();
  });
  it("is fail-closed by default", async () => {
    await expect(verifyMyPlayPremium(request({productId,purchaseToken})))
      .rejects.toMatchObject({code: "PLAY_VERIFICATION_DISABLED"});
    expect(googleLookup).not.toHaveBeenCalled();
    expect(send).not.toHaveBeenCalled();
  });
  it("checks Google then binds hashed receipt once per user", async () => {
    process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
    const result = await verifyMyPlayPremium(request({productId,purchaseToken}));
    const body = JSON.parse(result.body ?? "{}");
    expect(body.verified).toBe(true);
    expect(body.expiresAtEpochMs).toBe(Date.parse("2028-01-01T00:00:00Z"));
    expect(body.verifiedUntilEpochMs).toBeLessThan(Date.now()+16*60_000);
    // The app measures the lease from the server's clock.
    expect(Math.abs(body.serverTimeEpochMs - Date.now())).toBeLessThan(5000);
    expect(body.autoRenewing).toBe(false);
    const tx = send.mock.calls.find(
      ([command]) => command instanceof TransactWriteCommand,
    )?.[0] as TransactWriteCommand;
    expect(tx).toBeInstanceOf(TransactWriteCommand);
    // Token and user updates, plus a guard on each of the 12 covered
    // Opal entitlements as read (none exist here), so an exchange
    // committing after the read cannot slip an unshifted benefit in.
    expect(tx.input.TransactItems).toHaveLength(14);
    const tokenUpdate = tx.input.TransactItems![0].Update;
    expect(tokenUpdate?.Key?.pk).toMatch(/^PLAY_PURCHASE#[a-f0-9]{64}$/);
    expect(tokenUpdate?.ConditionExpression).toContain("niarimUserId = :owner");
    expect(JSON.stringify(tx.input)).not.toContain(purchaseToken);
  });
  it("moves the Opal time left past the subscription, once per period", async () => {
    // The owner's decision (2026-12-01): while the Google Play subscription
    // runs, Opal Premium and single benefits do not run down.
    process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
    const now = Date.now();
    const playEnd = Date.parse("2028-01-01T00:00:00Z");
    googleLookup.mockResolvedValue({
      ...valid,
      lineItems: [{ productId, expiryTime: "2028-01-01T00:00:00Z",
        autoRenewingPlan: { autoRenewEnabled: true } }],
    });
    let shiftedUntil: number | undefined;
    send.mockImplementation(async (command: unknown) => {
      if (command instanceof GetCommand) {
        return { Item: { itemType: "USER", membershipTier: "free",
          ...(shiftedUntil === undefined ? {} : { playShiftedUntilEpochMs: shiftedUntil }) } };
      }
      if (command instanceof QueryCommand) {
        return { Items: [
          { pk: "USER#Nverified-account", sk: "ENTITLEMENT#fullPremium",
            itemType: "REWARD_ENTITLEMENT", status: "active",
            expiresAtEpochMs: now + 10 * 86_400_000, activeSinceEpochMs: now - 86_400_000 },
          { pk: "USER#Nverified-account", sk: "ENTITLEMENT#canvasAds",
            itemType: "REWARD_ENTITLEMENT", status: "active",
            expiresAtEpochMs: now - 1000 },
        ] };
      }
      if (command instanceof TransactWriteCommand) {
        const user = command.input.TransactItems![1].Update!;
        if (user.UpdateExpression!.includes("playShiftedUntilEpochMs")) {
          shiftedUntil = user.ExpressionAttributeValues![":expires"] as number;
        }
      }
      return {};
    });
    const result = await verifyMyPlayPremium(request({productId,purchaseToken}));
    expect(JSON.parse(result.body ?? "{}").autoRenewing).toBe(true);
    const tx = send.mock.calls.find(
      ([command]) => command instanceof TransactWriteCommand,
    )?.[0] as TransactWriteCommand;
    const moves = tx.input.TransactItems!.slice(2)
      .map(item => item.Update).filter(update => update !== undefined);
    expect(moves.map(m => m.Key!.sk)).toEqual(["ENTITLEMENT#fullPremium"]);
    const moved = moves[0].ExpressionAttributeValues![":expiry"] as number;
    // Ten days left, kept past the subscription's end.
    expect(Math.abs(moved - (playEnd + 10 * 86_400_000))).toBeLessThan(5000);
    const user = tx.input.TransactItems![1].Update!;
    expect(user.ExpressionAttributeValues![":coinExpiry"]).toBe(moved);
    expect(user.ConditionExpression).toContain(
      "attribute_not_exists(playShiftedUntilEpochMs)");
    expect(shiftedUntil).toBe(playEnd);

    // The next check of the same period moves nothing again.
    send.mockClear();
    await verifyMyPlayPremium(request({productId,purchaseToken}));
    const again = send.mock.calls.find(
      ([command]) => command instanceof TransactWriteCommand,
    )?.[0] as TransactWriteCommand;
    expect(again.input.TransactItems).toHaveLength(2);
    expect(again.input.TransactItems![1].Update!.ConditionExpression)
      .toContain("playShiftedUntilEpochMs = :shiftedUntil");
  });
  it("denies invalid IDs before Google", async () => {
    process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
    await expect(verifyMyPlayPremium(request({
      productId:"fake",purchaseToken,
    }))).rejects.toMatchObject({code:"PLAY_INVALID_PRODUCT"});
    await expect(verifyMyPlayPremium(request({
      productId,purchaseToken:"bad",
    }))).rejects.toMatchObject({code:"PLAY_INVALID_TOKEN"});
    expect(googleLookup).not.toHaveBeenCalled();
  });
  it("accepts canceled-unexpired but rejects paused, hold, pending, expired", () => {
    const now=Date.parse("2027-01-01T00:00:00Z");
    for (const state of ["SUBSCRIPTION_STATE_PAUSED","SUBSCRIPTION_STATE_ON_HOLD",
      "SUBSCRIPTION_STATE_PENDING","SUBSCRIPTION_STATE_EXPIRED"]) {
      expect(evaluatePlaySubscription({...valid,subscriptionState:state},
        productId,now).active).toBe(false);
    }
    expect(evaluatePlaySubscription({...valid,
      subscriptionState:"SUBSCRIPTION_STATE_CANCELED"},productId,now).active)
      .toBe(true);
    expect(evaluatePlaySubscription({...valid,
      lineItems:[{productId:"other",expiryTime:"2028-01-01T00:00:00Z"}]},
      productId,now).active).toBe(false);
  });
});

describe("obfuscated account binding", () => {
  it("issues this account's obfuscated id only while checkout may open", async () => {
    process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
    const out = await getPlayPurchaseAvailability(request({}));
    const body = JSON.parse(out.body ?? "{}");
    expect(body.obfuscatedAccountId).toBe(
      playObfuscatedAccountId("Nverified-account"));
    expect(body.obfuscatedAccountId).toMatch(/^[0-9a-f]{64}$/);
    expect(body.obfuscatedAccountId).not.toContain("Nverified-account");
  });

  it("refuses a purchase bought under another account, writing nothing", async () => {
    process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
    googleLookup.mockResolvedValue({
      ...valid,
      externalAccountIdentifiers: {
        obfuscatedExternalAccountId:
          playObfuscatedAccountId("Nanother-account"),
      },
    });
    await expect(verifyMyPlayPremium(request({ productId, purchaseToken })))
      .rejects.toMatchObject({ code: "PLAY_PURCHASE_NOT_OWNED" });
    expect(send.mock.calls.some(
      ([command]) => command instanceof TransactWriteCommand)).toBe(false);
  });

  it("accepts its own bound purchase and a legacy unbound one", async () => {
    process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
    googleLookup.mockResolvedValue({
      ...valid,
      externalAccountIdentifiers: {
        obfuscatedExternalAccountId:
          playObfuscatedAccountId("Nverified-account"),
      },
    });
    expect(JSON.parse((await verifyMyPlayPremium(
      request({ productId, purchaseToken }))).body ?? "{}").verified)
      .toBe(true);
    // No external id at all: bought before the app set one. The hashed
    // token-owner row still binds it to the first verifying account.
    expect(playPurchaseBelongsToAccount(valid, "Nverified-account"))
      .toBe(true);
    expect(playPurchaseBelongsToAccount(
      { externalAccountIdentifiers: { obfuscatedExternalAccountId: "x" } },
      "Nverified-account")).toBe(false);
  });
});
