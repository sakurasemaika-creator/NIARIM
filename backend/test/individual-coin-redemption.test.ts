import {beforeEach,describe,expect,it,vi} from "vitest";
import {GetCommand,QueryCommand,TransactWriteCommand} from "@aws-sdk/lib-dynamodb";
const {send}=vi.hoisted(()=>({send:vi.fn()}));
vi.mock("../src/lib/dynamo",async original=>({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb:{send},
}));
vi.mock("../src/lib/auth",()=>({
  getUser:vi.fn(async()=>({itemType:"USER",membershipTier:"free"})),
}));
import {getUser} from "../src/lib/auth";
import {
  redeemIndividualCoins,individualCoinRedemptionEnabled,
} from "../src/lib/individualCoinRedemption";

const requestId="123e4567-e89b-12d3-a456-426614174000";
const priceVersion="v8-complete-pack-half-20261116";
const input=()=>({targets:["toneCurve","levelAdjustment"],duration:"week",
  quantity:1,priceVersion,requestId});
const enable=()=>{
  process.env.COIN_INDIVIDUAL_REDEMPTION_ENABLED="true";
  process.env.COIN_INDIVIDUAL_REDEMPTION_REVIEW_APPROVED="true";
  process.env.COIN_INDIVIDUAL_RIGHTS_CONSUMERS_APPROVED="true";
  process.env.COIN_PRICE_VERSION=priceVersion;
};
beforeEach(()=>{
  send.mockReset();send.mockResolvedValue({});
  vi.mocked(getUser).mockReset();
  vi.mocked(getUser).mockResolvedValue({
    itemType:"USER",membershipTier:"free",
  } as Awaited<ReturnType<typeof getUser>>);
  process.env.TABLE_NAME="test-table";
  delete process.env.COIN_INDIVIDUAL_REDEMPTION_ENABLED;
  delete process.env.COIN_INDIVIDUAL_REDEMPTION_REVIEW_APPROVED;
  delete process.env.COIN_INDIVIDUAL_RIGHTS_CONSUMERS_APPROVED;
  delete process.env.COIN_PRICE_VERSION;
});
describe("fail closed individual benefit redemption",()=>{
  it("cannot debit coins or grant entitlements unless all independent approvals are true",async()=>{
    expect(individualCoinRedemptionEnabled()).toBe(false);
    await expect(redeemIndividualCoins("Naccount",input()))
      .rejects.toMatchObject({code:"REDEMPTION_DISABLED"});
    // Only the committed-receipt read may run while switched off:
    // a lost response must still answer duplicate, never debit.
    expect(send.mock.calls.some(([cmd])=>cmd instanceof TransactWriteCommand)).toBe(false);
    process.env.COIN_INDIVIDUAL_REDEMPTION_ENABLED="true";
    process.env.COIN_PRICE_VERSION="wrong";
    expect(individualCoinRedemptionEnabled()).toBe(false);
    // Price and feature switch alone must never authorize a real debit.
    enable();
    delete process.env.COIN_INDIVIDUAL_REDEMPTION_REVIEW_APPROVED;
    expect(individualCoinRedemptionEnabled()).toBe(false);
    await expect(redeemIndividualCoins("Naccount",input()))
      .rejects.toMatchObject({code:"REDEMPTION_DISABLED"});
    // Only the committed-receipt read may run while switched off:
    // a lost response must still answer duplicate, never debit.
    expect(send.mock.calls.some(([cmd])=>cmd instanceof TransactWriteCommand)).toBe(false);
    enable();
    delete process.env.COIN_INDIVIDUAL_RIGHTS_CONSUMERS_APPROVED;
    expect(individualCoinRedemptionEnabled()).toBe(false);
    await expect(redeemIndividualCoins("Naccount",input()))
      .rejects.toMatchObject({code:"REDEMPTION_DISABLED"});
    // Only the committed-receipt read may run while switched off:
    // a lost response must still answer duplicate, never debit.
    expect(send.mock.calls.some(([cmd])=>cmd instanceof TransactWriteCommand)).toBe(false);
  });
  it("charges only the server-computed fixed price, granting two account-owned rights atomically",async()=>{
    enable();
    const result=await redeemIndividualCoins("Naccount",{
      ...input(), ...({costCoins:1,accountId:"attacker"} as Record<string,unknown>),
    });
    expect(JSON.parse(result.body??"{}")).toMatchObject({
      redeemed:true,costCoins:17800,duplicate:false,
    });
    const tx=send.mock.calls.find(([cmd])=>cmd instanceof TransactWriteCommand)?.[0] as TransactWriteCommand;
    expect(tx).toBeInstanceOf(TransactWriteCommand);
    const rows=tx.input.TransactItems!;
    expect(rows).toHaveLength(7);
    expect(rows[0].Put?.Item?.selectionKey).toBe("toneCurve,levelAdjustment");
    expect(rows[1].Update?.Key?.pk).toBe("USER#Naccount");
    expect(rows[1].Update?.ExpressionAttributeValues?.[":minus"]).toBe(-17800);
    expect(rows[2].Update?.Key?.sk).toBe("ENTITLEMENT#toneCurve");
    expect(rows[3].Update?.Key?.sk).toBe("ENTITLEMENT#levelAdjustment");
    // The membership and Play term are checked in the SAME transaction as
    // the coin debit. A Play purchase committed after preflight must block it.
    expect(rows[4].ConditionCheck?.Key).toMatchObject({
      pk:"USER#Naccount",sk:"META",
    });
    expect(rows[4].ConditionCheck?.ConditionExpression)
      .toContain("membershipTier = :free");
    expect(rows[4].ConditionCheck?.ConditionExpression)
      .toContain("playPremiumExpiresAtEpochMs <= :now");
    expect(rows[4].ConditionCheck?.ConditionExpression)
      .toContain("msStorePremiumExpiresAtEpochMs <= :now");
    expect(rows[4].ConditionCheck?.ExpressionAttributeValues?.[":free"])
      .toBe("free");
    expect(rows[5].ConditionCheck?.Key?.sk).toBe("ENTITLEMENT#fullPremium");
    expect(rows[6].Put?.Item?.deltaCoins).toBe(-17800);
    expect(rows[2].Update?.ConditionExpression).toContain("attribute_not_exists(expiresAtEpochMs)");
  });
  it("rejects price tampering, overlapping ad rights and duplicate targets",async()=>{
    enable();
    await expect(redeemIndividualCoins("Naccount",{
      ...input(),priceVersion:"v5-shortterm-rebalanced-20261113",
    })).rejects.toMatchObject({code:"REDEMPTION_PRICE_CHANGED"});
    await expect(redeemIndividualCoins("Naccount",{
      ...input(),targets:["allAds","canvasAds"],
    })).rejects.toMatchObject({code:"REDEMPTION_OVERLAPPING_ADS"});
    await expect(redeemIndividualCoins("Naccount",{
      ...input(),targets:["toneCurve","toneCurve"],
    })).rejects.toMatchObject({code:"REDEMPTION_INVALID_SELECTION"});
    expect(send.mock.calls.map(([command])=>command.constructor))
      .toEqual([GetCommand]);
    expect(QueryCommand).toBeDefined();
  });
  it.each([
    ["canvasAds", ["allAds", "fullPremium"]],
    // All Ads also guards the placements it covers as read: one bought
    // after this read must not run under All Ads unmoved.
    ["allAds", ["fullPremium", "projectListAds", "canvasAds",
      "timelineAds", "processingAds"]],
  ] as const)("checks what covers %s, unchanged, in the debit transaction", async (
    target, covering,
  ) => {
    enable();
    await redeemIndividualCoins("Naccount", { ...input(), targets: [target] });
    const transaction = send.mock.calls.find(
      ([command]) => command instanceof TransactWriteCommand,
    )?.[0] as TransactWriteCommand;
    const checks = transaction.input.TransactItems!
      .map(item => item.ConditionCheck)
      .filter(check => check?.Key?.sk?.startsWith("ENTITLEMENT#"));
    expect(checks.map(check => check?.Key?.sk)).toEqual(
      covering.map(name => `ENTITLEMENT#${name}`),
    );
    for (const check of checks) {
      expect(check?.ConditionExpression).toBe("attribute_not_exists(itemType)");
    }
  });
  it("refuses to charge an account with an active verified Play Premium term",async()=>{
    enable();
    vi.mocked(getUser).mockResolvedValueOnce({
      itemType:"USER",membershipTier:"free",
      playPremiumExpiresAtEpochMs:Date.now()+120000,
    } as Awaited<ReturnType<typeof getUser>>);
    await expect(redeemIndividualCoins("Naccount",input()))
      .rejects.toMatchObject({code:"REDEMPTION_SUBSCRIPTION_CONFLICT"});
    expect(send.mock.calls.some(([cmd])=>cmd instanceof TransactWriteCommand))
      .toBe(false);
  });
  it("refuses to charge an account with an active Microsoft Store Premium term",async()=>{
    enable();
    vi.mocked(getUser).mockResolvedValueOnce({
      itemType:"USER",membershipTier:"free",
      msStorePremiumExpiresAtEpochMs:Date.now()+120000,
    } as Awaited<ReturnType<typeof getUser>>);
    await expect(redeemIndividualCoins("Naccount",input()))
      .rejects.toMatchObject({code:"REDEMPTION_SUBSCRIPTION_CONFLICT"});
    expect(send.mock.calls.some(([cmd])=>cmd instanceof TransactWriteCommand))
      .toBe(false);
  });
  it("replays a receipt from before the price change at its recorded amount",async()=>{
    enable();
    const receiptVersion="v5-shortterm-rebalanced-20261113";
    send.mockImplementation(async(cmd:unknown)=>{
      if(cmd instanceof GetCommand && cmd.input.Key?.sk ===
        `COIN_TX#redeem-${requestId}`) {
        return {Item:{
          itemType:"COIN_REDEMPTION",target:"individualBenefits",
          requestId,selectionKey:"toneCurve,levelAdjustment",
          duration:"week",quantity:1,priceVersion:receiptVersion,costCoins:24750,
          expiresAtByTarget:{toneCurve:1900000000000,levelAdjustment:1900000000000},
        }};
      }
      return {};
    });
    const response=await redeemIndividualCoins("Naccount",{
      ...input(),priceVersion:receiptVersion,
    });
    expect(JSON.parse(response.body??"{}")).toMatchObject({
      redeemed:true,duplicate:true,costCoins:24750,
    });
    expect(send.mock.calls.some(([cmd])=>cmd instanceof TransactWriteCommand))
      .toBe(false);
  });
  it("replays a committed receipt while the exchange is switched off",async()=>{
    // Not enabled: a lost response retried after switch-off must answer
    // duplicate, or the app drops its saved request and debits again
    // when the exchange is switched back on.
    send.mockImplementation(async(cmd:unknown)=>{
      if(cmd instanceof GetCommand && cmd.input.Key?.sk ===
        `COIN_TX#redeem-${requestId}`) {
        return {Item:{
          itemType:"COIN_REDEMPTION",target:"individualBenefits",
          requestId,selectionKey:"toneCurve,levelAdjustment",
          duration:"week",quantity:1,priceVersion,costCoins:17800,
          expiresAtByTarget:{toneCurve:1900000000000,levelAdjustment:1900000000000},
        }};
      }
      return {};
    });
    const response=await redeemIndividualCoins("Naccount",input());
    expect(JSON.parse(response.body??"{}")).toMatchObject({
      redeemed:true,duplicate:true,costCoins:17800,
    });
    expect(send.mock.calls.some(([cmd])=>cmd instanceof TransactWriteCommand))
      .toBe(false);
  });
  it("refuses an entitlement status it never writes, before any debit",async()=>{
    enable();
    send.mockImplementation(async(cmd:unknown)=>{
      if(cmd instanceof QueryCommand) {
        return {Items:[{
          pk:"USER#Naccount",sk:"ENTITLEMENT#toneCurve",
          itemType:"REWARD_ENTITLEMENT",status:"expired",
          expiresAtEpochMs:1900000000000,
        }]};
      }
      return {};
    });
    await expect(redeemIndividualCoins("Naccount",input()))
      .rejects.toMatchObject({code:"ENTITLEMENT_INVALID"});
    expect(send.mock.calls.some(([cmd])=>cmd instanceof TransactWriteCommand))
      .toBe(false);
  });
});
