// Works hidden by moderation on LocalPlaza: real posts, bookmarks and reposts
// through the API, a moderator hiding and showing a work again, and the
// creator missions over HTTP, on DynamoDB Local with the table from the CDK
// stack. A hidden work earns no bookmark, repost or work-count mission and
// sets no attention marker; shown again, it earns from its numbers at that
// time, which hold nothing from the hidden period because nobody else can
// bookmark or repost it while it is hidden. Runs only with
// NIARIM_PLAZA_E2E_DYNAMODB set.
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, getItem, post, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const TEST_TIMEOUT = 300_000;

describe.skipIf(!endpoint)("creator missions skip works hidden by moderation (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  let moderation: typeof import("../src/lib/moderation");

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    moderation = await import("../src/lib/moderation");
  }, 120_000);

  afterEach(() => {
    vi.useRealTimers();
  });

  afterAll(async () => {
    await plaza?.stop();
  });

  const at = (iso: string) => vi.setSystemTime(new Date(iso));
  const wallet = async (owner: Actor) =>
    (await getItem(plaza, { pk: `USER#${owner.id}`, sk: "COIN_WALLET" }))?.balanceCoins ?? 0;
  const work = (workId: string) => getItem(plaza, { pk: `WORK#${workId}`, sk: "META" });
  const missionsOf = async (owner: Actor, workId: string) => {
    const reply = await owner.get(`/me/missions?workId=${workId}`);
    expect(reply.status, reply.text).toBe(200);
    return (id: string) => reply.json.missions.find((m: any) => m.id === id);
  };
  const workAchievements = async (owner: Actor, workId: string) => {
    const reply = await owner.get("/me/missions/work-achievements");
    expect(reply.status, reply.text).toBe(200);
    return reply.json.items
      .filter((item: any) => item.workId === workId)
      .map((item: any) => item.missionId);
  };
  const claim = (owner: Actor, missionId: string, workId?: string) =>
    owner.post("/me/missions/claim", workId ? { missionId, workId } : { missionId });

  it("pays nothing while a work is hidden and pays once it is shown again", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });

    // Three works on three days (one post a day on the free plan).
    const owner = await signIn(plaza, "hidowner");
    const readers: Actor[] = [];
    for (let i = 0; i < 24; i++) readers.push(await signIn(plaza, `hidr${i}`));
    const works: string[] = [];
    for (const day of ["2027-04-01", "2027-04-02", "2027-04-03"]) {
      at(`${day}T12:00:00-07:00`);
      const result = await post(owner, { title: `Hidden ${day}`, privacyStatus: "public" });
      expect(result.register.status, result.register.text).toBe(201);
      works.push(result.workId);
    }
    const [W, X, Y] = works;
    // The other two works' "posted" rows are collected first, so W is the
    // only work with anything to claim.
    for (const other of [X, Y]) {
      const reply = await claim(owner, "work_posted", other);
      expect(reply.json, reply.text).toMatchObject({ claimed: true, awardedCoins: 10 });
    }

    at("2027-04-04T12:00:00+09:00");
    for (const r of readers.slice(0, 20)) {
      const reply = await r.post(`/works/${W}/bookmark`);
      expect(reply.status, reply.text).toBe(200);
    }
    for (const r of readers.slice(0, 10)) {
      const reply = await r.post(`/works/${W}/repost`);
      expect(reply.status, reply.text).toBe(200);
    }
    expect(await work(W)).toMatchObject({ bookmarkCount: 20, repostCount: 10 });

    // Shown: the milestones are there (nothing claimed yet).
    let byId = await missionsOf(owner, W);
    expect(byId("work_bookmarks_20")).toMatchObject({ eligible: true, readyForClaim: true });
    expect(byId("work_reposts_10")).toMatchObject({ eligible: true, readyForClaim: true });
    expect(await workAchievements(owner, W)).toEqual(
      expect.arrayContaining(["work_bookmarks_20", "work_reposts_10"]));

    // A moderator hides W.
    const report = await readers[22].post("/reports", { workId: W, reason: "test" });
    expect(report.status, report.text).toBe(201);
    const reportItem = (await moderation.reportsForTarget(`WORK#${W}`))[0];
    await moderation.hideReport({ pk: reportItem.pk, sk: reportItem.sk }, "local-admin");
    expect((await work(W)).moderationHidden).toBe(true);

    // Nothing counts while hidden: no milestone, no marker, no work count.
    byId = await missionsOf(owner, W);
    for (const id of ["work_posted", "work_bookmarks_10", "work_bookmarks_20", "work_reposts_10"]) {
      expect(byId(id), id).toMatchObject({ eligible: false, readyForClaim: false });
    }
    expect(await workAchievements(owner, W)).toEqual([]);
    expect((await owner.get("/me/missions/attention")).json)
      .toMatchObject({ hasAchievedUnclaimed: false, source: "none", complete: true });
    const grid = (await owner.get("/me/missions/grid")).json;
    expect(grid).toMatchObject({ complete: true, scanned: 2 });
    expect(grid.missions.find((m: any) => m.id === "works_3_x_0"))
      .toMatchObject({ eligible: false, readyForClaim: false });
    for (const missionId of ["work_bookmarks_20", "work_reposts_10", "work_posted"]) {
      const refused = await claim(owner, missionId, W);
      expect(refused.status, refused.text).toBe(403);
      expect(refused.json.code).toBe("MISSION_WORK_NOT_ELIGIBLE");
    }
    const gridRefused = await claim(owner, "works_3_x_0");
    expect(gridRefused.json.code, gridRefused.text).toBe("MISSION_NOT_YET_COMPLETE");
    expect(await wallet(owner)).toBe(20);

    // Nobody else can bookmark or repost W while it is hidden.
    for (const r of readers.slice(20, 22)) {
      expect((await r.post(`/works/${W}/bookmark`)).status).not.toBe(200);
      expect((await r.post(`/works/${W}/repost`)).status).not.toBe(200);
    }
    expect(await work(W)).toMatchObject({ bookmarkCount: 20, repostCount: 10 });

    // Another work of the same author is not affected.
    expect((await missionsOf(owner, X))("work_posted"))
      .toMatchObject({ eligible: true, claimed: true });

    // Shown again: W counts from its numbers now and pays once per milestone.
    await moderation.unhideWork(W, "local-admin");
    expect((await work(W)).moderationHidden).toBeUndefined();
    byId = await missionsOf(owner, W);
    expect(byId("work_bookmarks_20")).toMatchObject({ eligible: true, readyForClaim: true });
    expect(byId("work_reposts_10")).toMatchObject({ eligible: true, readyForClaim: true });
    expect((await owner.get("/me/missions/attention")).json)
      .toMatchObject({ hasAchievedUnclaimed: true, source: "work" });
    expect((await owner.get("/me/missions/grid")).json).toMatchObject({ scanned: 3 });
    const paid = await claim(owner, "work_bookmarks_20", W);
    expect(paid.status, paid.text).toBe(200);
    expect(paid.json).toMatchObject({ claimed: true, awardedCoins: 20 });
    const reposts = await claim(owner, "work_reposts_10", W);
    expect(reposts.json, reposts.text).toMatchObject({ claimed: true, awardedCoins: 15 });
    const gridPaid = await claim(owner, "works_3_x_0");
    expect(gridPaid.json, gridPaid.text).toMatchObject({ claimed: true });
    const again = await claim(owner, "work_bookmarks_20", W);
    expect(again.json, again.text).toMatchObject({ awardedCoins: 0 });
    expect(await wallet(owner)).toBe(10 + 10 + 20 + 15 + gridPaid.json.awardedCoins);

    // Hidden again after the claims: the paid coins stay, nothing new is paid.
    const report2 = await readers[23].post("/reports", { workId: W, reason: "test" });
    expect(report2.status, report2.text).toBe(201);
    const open = (await moderation.reportsForTarget(`WORK#${W}`))
      .find((item) => item.status === "pending")!;
    await moderation.hideReport({ pk: open.pk, sk: open.sk }, "local-admin");
    const before = await wallet(owner);
    expect((await claim(owner, "work_bookmarks_10", W)).json.code).toBe("MISSION_WORK_NOT_ELIGIBLE");
    expect(await wallet(owner)).toBe(before);
  }, TEST_TIMEOUT);
});
