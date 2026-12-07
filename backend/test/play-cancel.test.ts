import { createHash } from "node:crypto";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
const { send, googleLookup, googleCancel, authenticateFn } = vi.hoisted(() => ({
  send: vi.fn(), googleLookup: vi.fn(), googleCancel: vi.fn(),
  authenticateFn: vi.fn(),
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()), ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({ authenticate: authenticateFn }));
vi.mock("../src/lib/playVerification", async (original) => ({
  ...(await original<typeof import("../src/lib/playVerification")>()),
  queryGooglePlaySubscription: googleLookup,
  cancelGooglePlaySubscription: googleCancel,
}));
import { cancelMyPlayPremium } from "../src/api/routes/playPremium";
import { ApiError } from "../src/lib/response";
const productId = "niarim_premium_monthly";
const purchaseToken = "long-google-play-token-1234567890";
const tokenHash = createHash("sha256").update(purchaseToken, "utf8")
  .digest("hex");
const expiryMs = Date.parse("2028-01-01T00:00:00Z");
const activeAnswer = {
  subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
  lineItems: [{ productId, expiryTime: "2028-01-01T00:00:00Z",
    autoRenewingPlan: { autoRenewEnabled: true } }],
};
const canceledAnswer = {
  ...activeAnswer, subscriptionState: "SUBSCRIPTION_STATE_CANCELED",
};
const ownedUser = {
  itemType: "USER", membershipTier: "free",
  playPremiumTokenHash: tokenHash, playPremiumProductId: productId,
};
const request = (body: object) => ({
  headers: { authorization: "Bearer test" },
  body: JSON.stringify(body),
}) as unknown as APIGatewayProxyEventV2;
const updateCommand = () => send.mock.calls.find(
  ([command]) => command instanceof UpdateCommand,
)?.[0] as UpdateCommand | undefined;
beforeEach(() => {
  process.env.TABLE_NAME = "unit-test-table";
  process.env.PLAY_ANDROID_PACKAGE_NAME = "com.niarim.niarim";
  process.env.PLAY_WIF_AUDIENCE =
    "//iam.googleapis.com/projects/123456789/locations/global/workloadIdentityPools/play-tests/providers/aws-lambda";
  process.env.PLAY_VERIFIER_SERVICE_ACCOUNT =
    "niarim-play-test@play-ci.iam.gserviceaccount.com";
  process.env.PLAY_PURCHASE_VERIFICATION_ENABLED = "true";
  authenticateFn.mockReset();
  authenticateFn.mockResolvedValue({
    niarimUserId: "Nverified-account", membershipTier: "free",
  });
  send.mockReset();
  send.mockImplementation(async (command: unknown) => {
    if (command instanceof GetCommand) return { Item: ownedUser };
    return {};
  });
  googleLookup.mockReset(); googleLookup.mockResolvedValue(canceledAnswer);
  googleCancel.mockReset(); googleCancel.mockResolvedValue(undefined);
});
describe("Google Play subscription cancellation from the app", () => {
  it("cancels through Google and re-syncs the record as no longer renewing",
    async () => {
      const result = await cancelMyPlayPremium(
        request({ productId, purchaseToken }));
      expect(googleCancel).toHaveBeenCalledTimes(1);
      expect(googleCancel).toHaveBeenCalledWith(
        "com.niarim.niarim", productId, purchaseToken);
      expect(googleLookup).toHaveBeenCalledTimes(1);
      const body = JSON.parse(result.body ?? "{}");
      expect(body.verified).toBe(true);
      expect(body.productId).toBe(productId);
      expect(body.autoRenewing).toBe(false);
      expect(body.expiresAtEpochMs).toBe(expiryMs);
      expect(body.verifiedUntilEpochMs).toBeGreaterThan(Date.now());
      expect(body.verifiedUntilEpochMs)
        .toBeLessThan(Date.now() + 16 * 60_000);
      expect(Math.abs(body.serverTimeEpochMs - Date.now()))
        .toBeLessThan(5000);
      const update = updateCommand();
      expect(update).toBeInstanceOf(UpdateCommand);
      expect(update!.input.ExpressionAttributeValues?.[":expires"])
        .toBe(expiryMs);
      expect(update!.input.ExpressionAttributeValues?.[":hash"])
        .toBe(tokenHash);
      // The raw purchase token never reaches the stored record.
      expect(JSON.stringify(update!.input)).not.toContain(purchaseToken);
    });
  it("refuses a token that is not the caller's recorded purchase, " +
    "before asking Google", async () => {
      send.mockImplementation(async (command: unknown) => {
        if (command instanceof GetCommand) {
          return { Item: { ...ownedUser,
            playPremiumTokenHash: "0".repeat(64) } };
        }
        return {};
      });
      await expect(cancelMyPlayPremium(request({ productId, purchaseToken })))
        .rejects.toMatchObject({
          code: "PLAY_PURCHASE_NOT_OWNED", statusCode: 403 });
      expect(googleCancel).not.toHaveBeenCalled();
      expect(googleLookup).not.toHaveBeenCalled();
      expect(updateCommand()).toBeUndefined();
    });
  it("refuses when the recorded purchase is a different product",
    async () => {
      send.mockImplementation(async (command: unknown) => {
        if (command instanceof GetCommand) {
          return { Item: { ...ownedUser,
            playPremiumProductId: "niarim_premium_yearly" } };
        }
        return {};
      });
      await expect(cancelMyPlayPremium(request({ productId, purchaseToken })))
        .rejects.toMatchObject({ code: "PLAY_PURCHASE_NOT_OWNED" });
      expect(googleCancel).not.toHaveBeenCalled();
      expect(googleLookup).not.toHaveBeenCalled();
    });
  it("treats an already-cancelled subscription as cancelled", async () => {
    googleCancel.mockRejectedValue(new Error("already cancelled"));
    const result = await cancelMyPlayPremium(
      request({ productId, purchaseToken }));
    const body = JSON.parse(result.body ?? "{}");
    expect(body.verified).toBe(true);
    expect(body.autoRenewing).toBe(false);
    expect(body.expiresAtEpochMs).toBe(expiryMs);
    expect(updateCommand()).toBeInstanceOf(UpdateCommand);
  });
  it("fails when Google rejects the cancel and the state is not cancelled",
    async () => {
      googleCancel.mockRejectedValue(new Error("google unavailable"));
      googleLookup.mockResolvedValue(activeAnswer);
      await expect(cancelMyPlayPremium(request({ productId, purchaseToken })))
        .rejects.toMatchObject({
          code: "PLAY_VERIFICATION_UNAVAILABLE", statusCode: 503 });
      expect(updateCommand()).toBeUndefined();
    });
  it("requires authentication", async () => {
    authenticateFn.mockRejectedValueOnce(
      new ApiError(401, "認証が必要です", "UNAUTHORIZED"));
    await expect(cancelMyPlayPremium(request({ productId, purchaseToken })))
      .rejects.toMatchObject({ code: "UNAUTHORIZED", statusCode: 401 });
    expect(send).not.toHaveBeenCalled();
    expect(googleCancel).not.toHaveBeenCalled();
    expect(googleLookup).not.toHaveBeenCalled();
  });
  it("never calls Google while purchase verification is disabled",
    async () => {
      delete process.env.PLAY_PURCHASE_VERIFICATION_ENABLED;
      await expect(cancelMyPlayPremium(request({ productId, purchaseToken })))
        .rejects.toMatchObject({ code: "PLAY_VERIFICATION_DISABLED" });
      expect(send).not.toHaveBeenCalled();
      expect(googleCancel).not.toHaveBeenCalled();
      expect(googleLookup).not.toHaveBeenCalled();
    });
  it("denies invalid IDs before Google", async () => {
    await expect(cancelMyPlayPremium(request({
      productId: "fake", purchaseToken,
    }))).rejects.toMatchObject({ code: "PLAY_INVALID_PRODUCT" });
    await expect(cancelMyPlayPremium(request({
      productId, purchaseToken: "bad",
    }))).rejects.toMatchObject({ code: "PLAY_INVALID_TOKEN" });
    expect(send).not.toHaveBeenCalled();
    expect(googleCancel).not.toHaveBeenCalled();
  });
});
