import { beforeEach, describe, expect, it, vi } from "vitest";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  ConditionalCheckFailedException, TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import { GetCommand, TransactWriteCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";

const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async original => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({ niarimUserId: "Nowner", platform: "windows" })),
}));

import {
  CROSS_PLATFORM_MISSION_COINS, claimMyCrossPlatformMission,
  getMyCrossPlatformMission, recordCrossPlatformVisit,
} from "../src/api/routes/crossPlatformMission";

const req = (body: object = {}) => ({
  headers: { authorization: "Bearer session" },
  queryStringParameters: { userId: "Nattacker" },
  body: JSON.stringify(body),
}) as unknown as APIGatewayProxyEventV2;

const STATE = "CROSS_PLATFORM_MISSION_V1";
const both = { itemType: STATE, mobileVisited: true, windowsVisited: true };

beforeEach(() => {
  send.mockReset();
  send.mockResolvedValue({});
  process.env.TABLE_NAME = "test";
  delete process.env.RECURRING_MISSION_PAYOUTS_ENABLED;
});

describe("スマホ版×Windows版 linkage mission", () => {
  it("records each platform once, conditionally, and nothing when unknown", async () => {
    await recordCrossPlatformVisit("Nowner", undefined);
    expect(send).not.toHaveBeenCalled();
    await recordCrossPlatformVisit("Nowner", "windows");
    const update = send.mock.calls[0][0] as UpdateCommand;
    expect(update).toBeInstanceOf(UpdateCommand);
    expect(update.input.Key).toEqual({
      pk: "USER#Nowner", sk: "CROSS_PLATFORM_MISSION_STATE_V1",
    });
    expect(update.input.UpdateExpression).toContain("windowsVisited = :true");
    expect(update.input.ConditionExpression)
      .toContain("attribute_not_exists(windowsVisited)");
    // A repeat visit (condition failed) is a quiet no-op.
    send.mockRejectedValueOnce(new ConditionalCheckFailedException({
      $metadata: {}, message: "already recorded",
    }));
    await expect(recordCrossPlatformVisit("Nowner", "mobile"))
      .resolves.toBeUndefined();
  });

  it("GET is read-only and reports both sides", async () => {
    send.mockResolvedValueOnce({ Item: { itemType: STATE, mobileVisited: true } });
    const result = JSON.parse(
      (await getMyCrossPlatformMission(req())).body ?? "{}");
    expect(result).toMatchObject({
      enabled: false, coins: CROSS_PLATFORM_MISSION_COINS,
      mobileVisited: true, windowsVisited: false,
      eligible: false, claimed: false, ready: false,
    });
    expect(send).toHaveBeenCalledTimes(1);
    expect(send.mock.calls[0][0]).toBeInstanceOf(GetCommand);
  });

  it("claim is blocked while mission payouts are off", async () => {
    await expect(claimMyCrossPlatformMission(req()))
      .rejects.toMatchObject({ code: "CROSS_PLATFORM_PAYOUT_DISABLED" });
    expect(send).not.toHaveBeenCalled();
  });

  it("one platform alone cannot claim", async () => {
    process.env.RECURRING_MISSION_PAYOUTS_ENABLED = "true";
    send.mockResolvedValueOnce({
      Item: { itemType: STATE, windowsVisited: true },
    });
    await expect(claimMyCrossPlatformMission(req({ coins: 999999 })))
      .rejects.toMatchObject({ code: "CROSS_PLATFORM_NOT_ELIGIBLE" });
    expect(send).toHaveBeenCalledTimes(1);
  });

  it("approved claim is one atomic state+wallet+history transaction", async () => {
    process.env.RECURRING_MISSION_PAYOUTS_ENABLED = "true";
    send.mockResolvedValueOnce({ Item: both });
    const result = JSON.parse(
      (await claimMyCrossPlatformMission(req({ coins: 999999 }))).body ?? "{}");
    expect(result).toMatchObject({
      claimed: true, duplicate: false,
      awardedCoins: CROSS_PLATFORM_MISSION_COINS,
    });
    const transaction = send.mock.calls[1][0] as TransactWriteCommand;
    expect(transaction).toBeInstanceOf(TransactWriteCommand);
    const [state, wallet, journal] = transaction.input.TransactItems!;
    expect(state.Update?.Key?.pk).toBe("USER#Nowner");
    expect(state.Update?.ConditionExpression)
      .toContain("attribute_not_exists(claimed)");
    expect(wallet.Update?.ExpressionAttributeValues?.[":coins"])
      .toBe(CROSS_PLATFORM_MISSION_COINS);
    expect(journal.Put?.Item).toMatchObject({
      source: "cross-platform-mission",
      deltaCoins: CROSS_PLATFORM_MISSION_COINS,
    });
  });

  it("already claimed is a zero-coin idempotent no-write response", async () => {
    process.env.RECURRING_MISSION_PAYOUTS_ENABLED = "true";
    send.mockResolvedValueOnce({ Item: { ...both, claimed: true } });
    const result = JSON.parse(
      (await claimMyCrossPlatformMission(req())).body ?? "{}");
    expect(result).toMatchObject({ claimed: true, duplicate: true, awardedCoins: 0 });
    expect(send).toHaveBeenCalledTimes(1);
  });

  it("transaction race re-reads and reports duplicate without double credit", async () => {
    process.env.RECURRING_MISSION_PAYOUTS_ENABLED = "true";
    send.mockResolvedValueOnce({ Item: both })
      .mockRejectedValueOnce(new TransactionCanceledException({
        $metadata: {}, message: "already credited",
      }))
      .mockResolvedValueOnce({ Item: { ...both, claimed: true } });
    const result = JSON.parse(
      (await claimMyCrossPlatformMission(req())).body ?? "{}");
    expect(result).toMatchObject({ claimed: true, duplicate: true, awardedCoins: 0 });
    expect(send).toHaveBeenCalledTimes(3);
  });
});
