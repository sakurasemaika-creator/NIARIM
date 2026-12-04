// The ranking missions (bookmark_rank_*) on LocalPlaza: real bookmarks through
// the API, the settlement as the minute ticks run it, and claims over HTTP, on
// DynamoDB Local with the table from the CDK stack. Covers the JST day, week
// and month boundaries, bookmarks in the last moment of a day and on a server
// whose clock is behind, the first run, missed and overlapping ticks, works
// that are not shown in the rankings, an account being erased, concurrent
// claims, and what a tick costs. Runs only with NIARIM_PLAZA_E2E_DYNAMODB set.
import { randomBytes } from "node:crypto";
import { writeFileSync } from "node:fs";
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from "vitest";
import { CapacityMeter } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, getItem, post, queryPartition, setAttributes, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const TEST_TIMEOUT = 600_000;

const TIERS = { rank50: 13, rank10: 14, rank3: 15, rank1: 16 } as const;
const maskOf = (...bits: number[]) => bits.reduce((sum, bit) => sum + 2 ** bit, 0);

describe.skipIf(!endpoint)("ranking missions settled from the closed period rankings (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  const meter = new CapacityMeter();
  let settlement: typeof import("../src/batch/rankingSettlement");
  let moderation: typeof import("../src/lib/moderation");

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    const { ddb } = await import("../src/lib/dynamo");
    settlement = await import("../src/batch/rankingSettlement");
    moderation = await import("../src/lib/moderation");
    meter.attach(ddb);
  }, 120_000);

  afterEach(() => {
    vi.useRealTimers();
  });

  afterAll(async () => {
    await plaza?.stop();
  });

  const at = (iso: string) => vi.setSystemTime(new Date(iso));
  const tick = async (iso: string, label?: string) => {
    at(iso);
    const run = () => plaza.rankingSettlementTick(new Date(iso));
    return label ? meter.measure(label, run) : run();
  };
  const people = async (prefix: string, n: number): Promise<Actor[]> => {
    const out: Actor[] = [];
    for (let i = 0; i < n; i++) out.push(await signIn(plaza, `${prefix}${i}`));
    return out;
  };
  const bookmark = async (who: Actor, workId: string, expected = true) => {
    const reply = await who.post(`/works/${workId}/bookmark`);
    expect(reply.status, reply.text).toBe(200);
    expect(reply.json.bookmarked).toBe(expected);
  };
  const record = (owner: Actor, workId: string) =>
    getItem(plaza, { pk: `USER#${owner.id}`, sk: `MISSION_WORK#${workId}` });
  const state = () => getItem(plaza, { pk: "BATCHSTATE#RANKING_SETTLEMENT", sk: "META" });
  const claim = (owner: Actor, missionId: string, workId: string) =>
    owner.post("/me/missions/claim", { missionId, workId });
  const wallet = async (owner: Actor) =>
    (await getItem(plaza, { pk: `USER#${owner.id}`, sk: "COIN_WALLET" }))?.balanceCoins ?? 0;

  async function eraseRequest(a: Actor): Promise<string> {
    const nonce = randomBytes(32).toString("hex");
    const auth = a.auth({ nonce, email: a.email, emailVerified: true });
    const submitted = await plaza.call("POST", "/account-deletion/submit", { auth, body: { nonce, confirm: true } });
    expect(submitted.status, submitted.text).toBe(202);
    return submitted.json.receipt;
  }

  async function finishErasure(receipt: string): Promise<void> {
    const job = { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt };
    await setAttributes(plaza, job, { enqueuedAt: Date.now() - 60_000 });
    for (let i = 0; i < 400; i++) {
      if (await getItem(plaza, job)) await setAttributes(plaza, job, { leaseUntil: 0 });
      await plaza.runAccountErasure();
      if ((await plaza.call("POST", "/account-deletion/status", { body: { receipt } })).json.state === "complete") return;
    }
    throw new Error("erasure did not finish");
  }

  it("settles each closed window once and pays each reached tier once", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });

    // ------------------------------------------------ before the job exists
    at("2027-02-27T12:00:00+09:00");
    const [owner, bAuthor, sAuthor, lAuthor, hAuthor, uAuthor, eAuthor, fAuthor, wAuthor, mAuthor] =
      await people("rm", 10);
    const readers = await people("rmr", 50);
    const posted: Record<string, string> = {};
    const postAs = async (key: string, author: Actor, isShort = false) => {
      const result = await post(author, { title: `Ranking ${key}`, privacyStatus: "public", isShort });
      expect(result.register.status, result.register.text).toBe(201);
      posted[key] = result.workId;
    };
    await postAs("A", owner);
    await postAs("B", bAuthor);
    await postAs("S", sAuthor, true);
    await postAs("L", lAuthor);
    await postAs("H", hAuthor);
    await postAs("U", uAuthor);
    await postAs("E", eAuthor);
    await postAs("F", fAuthor);
    await postAs("W", wAuthor);
    await postAs("M", mAuthor);
    const { A, B, S, L, H, U, E, F, W, M } = posted;

    // F leads the day of 28 February, before the settlement first runs.
    at("2027-02-28T12:00:00+09:00");
    for (const r of readers.slice(0, 6)) await bookmark(r, F);

    // The first run starts with the windows that close after it.
    expect(await tick("2027-03-01T09:00:00+09:00", "tick:first")).toBe("started");
    expect(await tick("2027-03-01T09:01:00+09:00", "tick:idle")).toBe("idle");
    expect((await state()).settled).toEqual({
      daily: "20270228", weekly: "2027W08", monthly: "202702", yearly: "2026",
    });

    // ------------------------------------------------------- the 1st of March
    at("2027-03-01T12:00:00+09:00");
    for (const r of readers.slice(0, 50)) await bookmark(r, A);
    for (const r of readers.slice(0, 20)) await bookmark(r, E);
    for (const r of readers.slice(0, 16)) await bookmark(r, B);
    for (const r of readers.slice(0, 6)) await bookmark(r, S);
    for (const r of readers.slice(0, 4)) await bookmark(r, L);
    for (const r of readers.slice(0, 30)) await bookmark(r, H);
    for (const r of readers.slice(0, 25)) await bookmark(r, U);
    // H is hidden by a moderator, U turns unlisted on YouTube.
    at("2027-03-01T20:00:00+09:00");
    expect((await readers[40].post("/reports", { workId: H, reason: "test" })).status).toBe(201);
    const hReport = (await moderation.reportsForTarget(`WORK#${H}`))[0];
    await moderation.hideReport({ pk: hReport.pk, sk: hReport.sk }, "local-admin");
    await setAttributes(plaza, { pk: `WORK#${U}`, sk: "META" }, { youtubePrivacyStatus: "unlisted" });

    // The last moment of the day is counted, the next moment is not.
    at("2027-03-01T23:59:59.990+09:00");
    await bookmark(readers[4], L);
    at("2027-03-02T00:00:00.050+09:00");
    await bookmark(readers[5], L);
    // What the ranking page showed for the day.
    at("2027-03-02T00:01:00+09:00");
    const page = await plaza.call("GET", "/ranking/daily?limit=25&cursor=0.20270301");
    expect(page.status, page.text).toBe(200);

    // The day is not settled before the grace period has passed...
    expect(await tick("2027-03-02T00:03:00+09:00")).toBe("idle");
    // ...so a bookmark from a server whose clock is a minute behind still
    // counts for the 1st, as does a bookmark removed after midnight.
    at("2027-03-01T23:59:00+09:00");
    await bookmark(readers[16], B);
    at("2027-03-02T00:05:00+09:00");
    await bookmark(readers[0], A, false);
    // E asks for the account to be erased; the job has not run yet.
    at("2027-03-02T00:06:00+09:00");
    const receipt = await eraseRequest(eAuthor);
    expect(await tick("2027-03-02T00:09:59+09:00")).toBe("idle");
    expect(await tick("2027-03-02T00:10:00+09:00", "tick:day1")).toBe("settled");
    expect(await tick("2027-03-02T00:11:00+09:00")).toBe("idle");

    const settled = await state();
    expect(settled.settled.daily).toBe("20270301");
    expect(settled.lastWindow).toMatchObject({
      period: "daily", windowId: "20270301",
      rankedWorks: 5, placedWorks: 5, recordedWorks: 4, skippedAccounts: 1,
    });
    const day1 = (place: number, periodBookmarks: number) =>
      ({ period: "daily", windowId: "20270301", place, periodBookmarks });
    // Places are counted within each side; H and U take no place.
    expect(await record(owner, A)).toMatchObject({
      rankAchievedMask: maskOf(13, 14, 15, 16), claimedMask: 0, rankBest: day1(1, 50),
      rankAchievements: { 13: day1(1, 50), 14: day1(1, 50), 15: day1(1, 50), 16: day1(1, 50) },
    });
    expect(await record(bAuthor, B)).toMatchObject({
      rankAchievedMask: maskOf(13, 14), rankBest: day1(3, 17),
    });
    expect(await record(lAuthor, L)).toMatchObject({ rankAchievedMask: maskOf(13), rankBest: day1(4, 5) });
    expect(await record(sAuthor, S)).toMatchObject({ rankAchievedMask: maskOf(13), rankBest: day1(1, 6) });
    for (const [who, workId] of [[hAuthor, H], [uAuthor, U], [eAuthor, E], [fAuthor, F]] as const) {
      expect(await record(who, workId), workId).toBeUndefined();
    }
    // The same works in the same order as the ranking page (one place lower
    // there for B: the page read before the late bookmark).
    expect(page.json.works.map((w: any) => [w.workId, w.periodBookmarkCount, w.isShort]))
      .toEqual([[A, 50, false], [E, 20, false], [B, 16, false], [S, 6, true], [L, 5, false]]);

    // Settling the same window again changes nothing.
    const before = (await record(owner, A)).revision;
    expect(await settlement.settleRankingWindow("daily", "20270301"))
      .toMatchObject({ recordedWorks: 0, placedWorks: 5 });
    expect((await record(owner, A)).revision).toBe(before);

    // The erasure removes the account and its work; no record is left.
    await finishErasure(receipt);
    expect((await queryPartition(plaza, `USER#${eAuthor.id}`))
      .filter((item) => String(item.sk).startsWith("MISSION_WORK#"))).toEqual([]);

    // ----------------------------------------------------- claims (2 March)
    at("2027-03-02T09:00:00+09:00");
    const missions = await owner.get(`/me/missions?workId=${A}`);
    expect(missions.status, missions.text).toBe(200);
    const rows = missions.json.missions.filter((m: any) => m.kind === "niarimBookmarkRanking");
    expect(rows.map((m: any) => [m.id, m.readyForClaim, m.rewardEnabled, m.progress])).toEqual([
      ["bookmark_rank_50", true, true, 1], ["bookmark_rank_10", true, true, 1],
      ["bookmark_rank_3", true, true, 1], ["bookmark_rank_1", true, true, 1],
    ]);
    expect((await owner.get("/me/missions/attention")).json).toMatchObject({
      hasAchievedUnclaimed: true, source: "ranking",
    });
    const achievements = await owner.get("/me/missions/work-achievements");
    expect(achievements.status, achievements.text).toBe(200);
    expect(achievements.json.items
      .filter((item: any) => item.kind === "niarimBookmarkRanking")
      .map((item: any) => [item.missionId, item.readyForClaim, item.coins]))
      .toEqual([
        ["bookmark_rank_50", true, 35], ["bookmark_rank_10", true, 80],
        ["bookmark_rank_3", true, 130], ["bookmark_rank_1", true, 205],
      ]);

    // Hidden by a moderator: not paid, and paid once shown again.
    expect((await readers[41].post("/reports", { workId: A, reason: "test" })).status).toBe(201);
    const aReport = (await moderation.reportsForTarget(`WORK#${A}`))[0];
    await moderation.hideReport({ pk: aReport.pk, sk: aReport.sk }, "local-admin");
    const refused = await claim(owner, "bookmark_rank_1", A);
    expect(refused.status, refused.text).toBe(403);
    expect(refused.json.code).toBe("MISSION_WORK_NOT_ELIGIBLE");
    await moderation.unhideWork(A, "local-admin");

    // The same tier claimed six times at once pays once.
    const same = await meter.measure("claim:race", () =>
      Promise.all(Array.from({ length: 6 }, () => claim(owner, "bookmark_rank_1", A))));
    expect(same.filter((r) => r.status === 200 && r.json.awardedCoins === 205)).toHaveLength(1);
    for (const r of same) expect([200, 409], r.text).toContain(r.status);
    // Different tiers racing each other each pay once.
    const tiers = ["bookmark_rank_50", "bookmark_rank_10", "bookmark_rank_3"];
    for (let round = 0; round < 6; round++) {
      await Promise.all(tiers.flatMap((t) => [claim(owner, t, A), claim(owner, t, A)]));
    }
    expect(await wallet(owner)).toBe(35 + 80 + 130 + 205);
    expect(await record(owner, A)).toMatchObject({ claimedMask: maskOf(13, 14, 15, 16), totalMissionCoins: 450 });
    const history = (await queryPartition(plaza, `USER#${owner.id}`))
      .filter((item) => String(item.sk).startsWith("COIN_HISTORY#"));
    expect(history.map((item) => item.deltaCoins).sort((x, y) => x - y)).toEqual([35, 80, 130, 205]);
    expect((await owner.get("/me/missions/attention")).json.source).not.toBe("ranking");
    // Another account cannot claim the placement, nor a tier B did not reach.
    expect((await claim(bAuthor, "bookmark_rank_1", A)).status).toBe(403);
    expect((await claim(bAuthor, "bookmark_rank_3", B)).json.code).toBe("MISSION_NOT_YET_COMPLETE");
    expect((await claim(bAuthor, "bookmark_rank_10", B)).json).toMatchObject({ awardedCoins: 80 });
    // The excluded works have nothing to claim.
    expect((await claim(uAuthor, "bookmark_rank_50", U)).status).toBe(403);
    await setAttributes(plaza, { pk: `WORK#${U}`, sk: "META" }, { youtubePrivacyStatus: "public" });
    expect((await claim(uAuthor, "bookmark_rank_50", U)).json.code).toBe("MISSION_NOT_YET_COMPLETE");
    await setAttributes(plaza, { pk: `WORK#${U}`, sk: "META" }, { youtubePrivacyStatus: "unlisted" });

    // ---------------------------------- 2 March: overlapping ticks, better place
    at("2027-03-02T12:00:00+09:00");
    for (const r of readers.slice(17, 22)) await bookmark(r, B);
    for (const r of readers.slice(30, 34)) await bookmark(r, W);
    const bRevision = (await record(bAuthor, B)).revision;
    at("2027-03-03T00:10:00+09:00");
    const overlapping = await Promise.all([0, 1, 2].map(() =>
      plaza.rankingSettlementTick(new Date("2027-03-03T00:10:00+09:00"))));
    expect(overlapping.filter((o) => o === "settled")).toHaveLength(1);
    for (const o of overlapping) expect(["settled", "conflict", "idle"]).toContain(o);
    expect((await state()).settled.daily).toBe("20270302");
    // A better place is kept as the best; the tiers already reached stay.
    const bRecord = await record(bAuthor, B);
    expect(bRecord.revision).toBe(bRevision + 1);
    expect(bRecord).toMatchObject({
      rankAchievedMask: maskOf(13, 14),
      rankBest: { period: "daily", windowId: "20270302", place: 1, periodBookmarks: 5 },
      rankAchievements: { 13: day1(3, 17), 14: day1(3, 17) },
    });
    // L's bookmark of 00:00:00.050 counts only for the 2nd (1, below the minimum).
    expect((await record(lAuthor, L)).rankBest).toEqual(day1(4, 5));

    // ----------------------------- the week of 1-7 March, ticks missed until the 8th
    for (const day of ["03", "04", "05"]) {
      at(`2027-03-${day}T12:00:00+09:00`);
      const offset = 34 + (Number(day) - 3) * 4;
      for (const r of readers.slice(offset, offset + 4)) await bookmark(r, W);
    }
    at("2027-03-08T00:10:00+09:00");
    const catchUp = await meter.measure("tick:catch-up", () =>
      plaza.runRankingSettlement(new Date("2027-03-08T00:10:00+09:00")));
    // One window per tick, oldest first: the days whose scores may have
    // expired (3-5 March) are skipped, 6 and 7 March and then the week settled.
    expect(catchUp).toEqual(["expired", "expired", "expired", "settled", "settled", "settled", "idle"]);
    expect((await state()).skipped.map((s: any) => `${s.period}:${s.windowId}`))
      .toEqual(["daily:20270303", "daily:20270304", "daily:20270305"]);
    expect((await state()).settled).toMatchObject({ daily: "20270307", weekly: "2027W09" });
    // A 49 (one removed on the 2nd), B 22, W 16: W is third of the long side.
    expect(await record(wAuthor, W)).toMatchObject({
      rankAchievedMask: maskOf(13, 14),
      rankBest: { period: "weekly", windowId: "2027W09", place: 3, periodBookmarks: 16 },
    });
    expect((await record(owner, A)).rankBest).toEqual(day1(1, 50));

    // ------------------------------- M over March: a week, then the month
    // A tick every night: each day is settled, and on the 15th the week.
    for (let day = 8; day <= 14; day++) {
      at(`2027-03-${String(day).padStart(2, "0")}T12:00:00+09:00`);
      for (const r of readers.slice((day - 8) * 4, (day - 8) * 4 + 4)) await bookmark(r, M);
      const night = `2027-03-${String(day + 1).padStart(2, "0")}T00:10:00+09:00`;
      at(night);
      expect(await plaza.runRankingSettlement(new Date(night)), night)
        .toEqual(day === 14 ? ["settled", "settled", "idle"] : ["settled", "idle"]);
    }
    at("2027-03-15T12:00:00+09:00");
    for (const r of readers.slice(28, 32)) await bookmark(r, M);
    expect(await record(mAuthor, M)).toMatchObject({
      rankAchievedMask: maskOf(13, 14),
      rankBest: { period: "weekly", windowId: "2027W10", place: 1, periodBookmarks: 28 },
    });
    // On 1 April the days and the week whose scores may have expired are
    // skipped, the rest of March is settled, and then the month.
    at("2027-04-01T00:10:00+09:00");
    const april = await plaza.runRankingSettlement(new Date("2027-04-01T00:10:00+09:00"));
    expect(april).toEqual([
      // A day can be settled until 18:00 on the second day after it, so on
      // 1 April only the 30th and the 31st are still settleable.
      ...Array(15).fill("expired"), "settled", "settled", // days 15-29, 30-31
      "expired", "settled", // weeks W11 (15-21), W12 (22-28)
      "settled", // March
      "idle",
    ]);
    const finalState = await state();
    expect(finalState.settled).toMatchObject({ daily: "20270331", weekly: "2027W12", monthly: "202703" });
    expect(finalState.skipped.map((s: any) => `${s.period}:${s.windowId}`)).toContain("weekly:2027W11");
    // A 49, M 32: M is second for March with 32 bookmarks.
    expect(await record(mAuthor, M)).toMatchObject({
      rankAchievedMask: maskOf(13, 14, 15),
      rankAchievements: { 15: { period: "monthly", windowId: "202703", place: 2, periodBookmarks: 32 } },
      rankBest: { period: "weekly", windowId: "2027W10", place: 1, periodBookmarks: 28 },
    });
    expect(await record(fAuthor, F)).toBeUndefined();
    expect(await record(hAuthor, H)).toBeUndefined();

    // ------------------------------------------------------------ the cost
    const report = {
      firstRun: meter.perCall("tick:first"),
      idleTick: meter.perCall("tick:idle"),
      settledDay: meter.perCall("tick:day1"),
      catchUpSixWindows: meter.byLabel.get("tick:catch-up"),
      sixConcurrentClaims: meter.byLabel.get("claim:race"),
    };
    const out = process.env.NIARIM_RANKING_MISSIONS_REPORT;
    if (out) writeFileSync(out, JSON.stringify(report, null, 2));
    else console.log("ranking settlement capacity", JSON.stringify(report));
    // An idle tick is one strongly consistent read of the progress item.
    expect(report.idleTick.table).toEqual({ read: 1, write: 0 });
  }, TEST_TIMEOUT);

  it("hides the ranking rewards while the review flag is off, and keeps the placements", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    at("2028-05-10T12:00:00+09:00");
    const [author, ...fans] = await people("off", 9);
    const work = (await post(author, { title: "Flag Off", privacyStatus: "public" })).workId;
    for (const f of fans) await bookmark(f, work);
    const saved = process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED;
    try {
      // As if the job had run every minute until the day before.
      await setAttributes(plaza, { pk: "BATCHSTATE#RANKING_SETTLEMENT", sk: "META" }, {
        settled: { daily: "20280509", weekly: "2028W18", monthly: "202804", yearly: "2027" },
      });
      at("2028-05-11T00:10:00+09:00");
      expect(await plaza.runRankingSettlement(new Date("2028-05-11T00:10:00+09:00")))
        .toEqual(["settled", "idle"]);
      expect((await record(author, work))?.rankAchievedMask).toBe(maskOf(13));

      process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED = "false";
      const rows = (await author.get(`/me/missions?workId=${work}`)).json.missions
        .filter((m: any) => m.kind === "niarimBookmarkRanking");
      expect(rows.every((m: any) => m.rewardEnabled === false)).toBe(true);
      const items = (await author.get("/me/missions/work-achievements")).json.items
        .filter((item: any) => item.kind === "niarimBookmarkRanking");
      expect(items.map((item: any) => [item.missionId, item.rewardEnabled])).toEqual([["bookmark_rank_50", false]]);
      expect((await author.get("/me/missions/attention")).json.source).not.toBe("ranking");
      const refused = await claim(author, "bookmark_rank_50", work);
      expect(refused.status).toBe(403);
      expect(refused.json.code).toBe("RANKING_REWARD_REVIEW_PENDING");

      process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED = "true";
      expect((await claim(author, "bookmark_rank_50", work)).json).toMatchObject({ awardedCoins: 35 });
    } finally {
      if (saved === undefined) delete process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED;
      else process.env.CREATOR_RANKING_REWARDS_REVIEW_APPROVED = saved;
    }
  }, TEST_TIMEOUT);
});
