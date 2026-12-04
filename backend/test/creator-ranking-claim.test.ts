// Ranking rewards are claimed from the placements the settlement recorded
// for a closed period ranking (rankingSettlement.ts): once per work and tier,
// only while the work is shown in the rankings, whatever the claim timing.
import { TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const mocks = vi.hoisted(() => ({ signedIn: "Nowner" }));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(async () => ({ niarimUserId: mocks.signedIn })),
}));

import { ddb, Keys } from "../src/lib/dynamo";
import { claimCreatorMission } from "../src/api/routes/creatorMissions";
import { bookmarkPeriodPartitionOf } from "../src/lib/periodBookmarkRanking";
import { settleRankingWindow } from "../src/batch/rankingSettlement";

const JST = 9 * 3_600_000;
const jst = (iso: string) => new Date(Date.parse(iso + "Z") - JST);
const workId = "abcdefghijk";
const DAY = "20260512";

let fake: FakeDynamo;
let send: ReturnType<typeof vi.spyOn>;

function seedWork(id: string, authorId: string, score: number) {
  fake.put({ ...Keys.user(authorId), itemType: "USER", niarimUserId: authorId });
  fake.put({
    ...Keys.work(id), itemType: "WORK", workId: id, authorId, title: "ranked " + id,
    isNiarimPublished: true, youtubePrivacyStatus: "public", isShort: false,
    gsi2pk: "BOOKMARK_RANKING", gsi2sk: score, bookmarkCount: score,
  });
  fake.put({
    ...Keys.periodBookmarkScore(id, "daily", DAY),
    itemType: "BOOKMARK_PERIOD_SCORE", workId: id, period: "daily", windowId: DAY,
    gsi2pk: bookmarkPeriodPartitionOf("daily", DAY), gsi2sk: score, score,
    ttl: 4_000_000_000,
  });
}

beforeEach(async () => {
  process.env.TABLE_NAME = "test";
  process.env.CREATOR_MISSION_CLAIMS_ENABLED = "true";
  process.env.CREATOR_MISSION_CLAIMS_REVIEW_APPROVED = "true";
  process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED = "true";
  mocks.signedIn = "Nowner";
  fake = new FakeDynamo();
  send = vi.spyOn(ddb, "send").mockImplementation(fake.send as never);
  vi.spyOn(console, "log").mockImplementation(() => {});
  vi.useFakeTimers({ toFake: ["Date"] });
  // The owner's work is first in the day with 60 bookmarks (every tier);
  // another work is 12th with 20 (top 50 only).
  seedWork(workId, "Nowner", 60);
  for (let i = 0; i < 10; i++) seedWork(`filler00${String(i).padStart(3, "0")}`, "Nother", 59 - i);
  seedWork("secondworkk", "Nowner", 20);
  vi.setSystemTime(jst("2026-05-13T00:10:00"));
  await settleRankingWindow("daily", DAY);
  vi.setSystemTime(jst("2026-05-20T09:00:00"));
});
afterEach(() => {
  vi.useRealTimers();
  vi.restoreAllMocks();
});

const claim = async (missionId: string, id = workId) => {
  const response = await claimCreatorMission({
    headers: { authorization: "Bearer valid" },
    body: JSON.stringify({ missionId, workId: id }),
  } as unknown as APIGatewayProxyEventV2);
  return JSON.parse(response.body ?? "{}");
};
const balance = (user = "Nowner") =>
  (fake.get(`USER#${user}`, "COIN_WALLET")?.balanceCoins as number | undefined) ?? 0;
const history = (user = "Nowner") => [...fake.items.values()]
  .filter((item) => item.pk === `USER#${user}` && String(item.sk).startsWith("COIN_HISTORY#"));
const setWork = (changes: Record<string, unknown>, id = workId) =>
  fake.put({ ...fake.get(`WORK#${id}`, "META")!, ...changes });

describe("claiming settled ranking placements", () => {
  it("is switched off without the ranking reward approval", async () => {
    delete process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED;
    send.mockClear();
    await expect(claim("bookmark_rank_1")).rejects.toMatchObject({
      code: "RANKING_REWARD_REVIEW_PENDING",
    });
    expect(send).not.toHaveBeenCalled();
  });

  it("pays the base reward of each reached tier once", async () => {
    expect(await claim("bookmark_rank_1")).toMatchObject({ claimed: true, awardedCoins: 205 });
    expect(await claim("bookmark_rank_1")).toMatchObject({ claimed: true, awardedCoins: 0 });
    expect(await claim("bookmark_rank_3")).toMatchObject({ awardedCoins: 130 });
    expect(await claim("bookmark_rank_10")).toMatchObject({ awardedCoins: 80 });
    expect(await claim("bookmark_rank_50")).toMatchObject({ awardedCoins: 35 });
    expect(balance()).toBe(450);
    expect(history().map((item) => item.deltaCoins).sort()).toEqual([130, 205, 35, 80]);
    expect(fake.get("USER#Nowner", `MISSION_WORK#${workId}`)).toMatchObject({
      claimedMask: 2 ** 13 + 2 ** 14 + 2 ** 15 + 2 ** 16, totalMissionCoins: 450,
    });
    // The 12th work reached only the top 50.
    await expect(claim("bookmark_rank_10", "secondworkk"))
      .rejects.toMatchObject({ code: "MISSION_NOT_YET_COMPLETE" });
    expect(await claim("bookmark_rank_50", "secondworkk")).toMatchObject({ awardedCoins: 35 });
    expect(balance()).toBe(485);
  });

  it("pays once when the same tier is claimed many times at once", async () => {
    const results = await Promise.allSettled(
      Array.from({ length: 6 }, () => claim("bookmark_rank_1")));
    const paid = results.filter((r) => r.status === "fulfilled" && r.value.awardedCoins > 0);
    expect(paid).toHaveLength(1);
    for (const r of results) {
      if (r.status === "rejected") expect(r.reason).toMatchObject({ code: "MISSION_STATE_CHANGED" });
    }
    expect(balance()).toBe(205);
    expect(history()).toHaveLength(1);
  });

  it("pays every tier exactly once when different tiers race", async () => {
    const tiers = ["bookmark_rank_1", "bookmark_rank_3", "bookmark_rank_10", "bookmark_rank_50"];
    for (let round = 0; round < 6; round++) {
      await Promise.allSettled(tiers.flatMap((tier) => [claim(tier), claim(tier)]));
    }
    expect(balance()).toBe(450);
    expect(history()).toHaveLength(4);
  });

  it("does not pay a work that is not shown in the rankings", async () => {
    for (const changes of [
      { moderationHidden: true }, { youtubePrivacyStatus: "unlisted" },
      { youtubePrivacyStatus: "private" }, { youtubePrivacyStatus: "deleted" },
      { isNiarimPublished: false },
    ]) {
      const original = fake.get(`WORK#${workId}`, "META")!;
      setWork(changes);
      await expect(claim("bookmark_rank_1"), JSON.stringify(changes))
        .rejects.toMatchObject({ code: "MISSION_WORK_NOT_ELIGIBLE" });
      fake.put(original);
    }
    fake.items.delete(`WORK#${workId}\u0000META`);
    await expect(claim("bookmark_rank_1")).rejects.toMatchObject({ code: "MISSION_WORK_NOT_ELIGIBLE" });
    expect(balance()).toBe(0);
  });

  it("does not pay when the work is hidden while the claim is paid", async () => {
    let hidden = false;
    send.mockImplementation(async (command: unknown) => {
      if (!hidden && command instanceof TransactWriteCommand) {
        hidden = true;
        setWork({ moderationHidden: true });
      }
      return fake.send(command);
    });
    await expect(claim("bookmark_rank_1")).rejects.toMatchObject({ code: "MISSION_STATE_CHANGED" });
    expect(balance()).toBe(0);
    expect(history()).toHaveLength(0);
    // Shown again: the recorded placement is still there to claim.
    setWork({ moderationHidden: false });
    expect(await claim("bookmark_rank_1")).toMatchObject({ awardedCoins: 205 });
  });

  it("does not pay another account's placement or a work that never placed", async () => {
    mocks.signedIn = "Nother";
    await expect(claim("bookmark_rank_1")).rejects.toMatchObject({ code: "MISSION_WORK_NOT_ELIGIBLE" });
    mocks.signedIn = "Nowner";
    seedWork("neverplaced", "Nowner", 0);
    await expect(claim("bookmark_rank_50", "neverplaced"))
      .rejects.toMatchObject({ code: "MISSION_NOT_YET_COMPLETE" });
    expect(balance("Nother")).toBe(0);
    expect(balance()).toBe(0);
  });

  it("asks to reload when a new placement is recorded during the claim", async () => {
    // A second window adds the record's revision between the claim's read
    // and its write.
    let raced = false;
    send.mockImplementation(async (command: unknown) => {
      if (!raced && command instanceof TransactWriteCommand) {
        raced = true;
        const record = fake.get("USER#Nowner", `MISSION_WORK#${workId}`)!;
        fake.put({ ...record, revision: (record.revision as number) + 1 });
      }
      return fake.send(command);
    });
    await expect(claim("bookmark_rank_3")).rejects.toMatchObject({ code: "MISSION_STATE_CHANGED" });
    expect(balance()).toBe(0);
    expect(await claim("bookmark_rank_3")).toMatchObject({ awardedCoins: 130 });
  });

  it("keeps an amount quoted by the earlier claim flow", async () => {
    const key = Keys.creatorWorkMissionState("Nowner", workId);
    fake.put({ ...fake.get(key.pk, key.sk)!, pendingCoins: { 16: 200 } });
    expect(await claim("bookmark_rank_1")).toMatchObject({ awardedCoins: 200 });
    expect(fake.get(key.pk, key.sk)).toMatchObject({ pendingCoins: {} });
  });
});
