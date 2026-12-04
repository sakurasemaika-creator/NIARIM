// The plaza's two sides on LocalPlaza (the real API on DynamoDB Local with the
// table from the CDK stack): landscape and portrait works ranked by real
// bookmarks, read one side at a time with `side=`, the place each work shows
// (`rankingPlace`, counted within its side with ties sharing the better
// place) and the place the ranking missions settle on after the day closes,
// which must be the same number. Also the latest list of one side, a viewer
// who blocks an author, and what a side page reads. Runs only with
// NIARIM_PLAZA_E2E_DYNAMODB set.
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from "vitest";
import { CapacityMeter } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, getItem, post, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const TEST_TIMEOUT = 300_000;

describe.skipIf(!endpoint)("ranking sides and places (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  const meter = new CapacityMeter();

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    const { ddb } = await import("../src/lib/dynamo");
    meter.attach(ddb);
  }, 120_000);

  afterEach(() => {
    vi.useRealTimers();
  });

  afterAll(async () => {
    await plaza?.stop();
  });

  const at = (iso: string) => vi.setSystemTime(new Date(iso));
  const people = async (prefix: string, n: number): Promise<Actor[]> => {
    const out: Actor[] = [];
    for (let i = 0; i < n; i++) out.push(await signIn(plaza, `${prefix}${i}`));
    return out;
  };
  const read = async (path: string, who?: Actor) => {
    const reply = await plaza.call("GET", path, { auth: who?.auth() });
    expect(reply.status, reply.text).toBe(200);
    return reply.json;
  };
  const placesOf = (reply: any) =>
    reply.works.map((w: any) => [w.workId, w.rankingPlace]);

  it("shows each side with the places the missions settle on", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    at("2027-05-10T11:00:00+09:00");
    const authors = await people("side", 6);
    const readers = await people("sider", 10);
    const posted: Record<string, string> = {};
    let minute = 0;
    const postAs = async (key: string, author: Actor, isShort: boolean) => {
      // One minute apart, so the latest list has one order.
      at(`2027-05-10T12:${String(minute++).padStart(2, "0")}:00+09:00`);
      const result = await post(author, { title: `Side ${key}`, privacyStatus: "public", isShort });
      expect(result.register.status, result.register.text).toBe(201);
      posted[key] = result.workId;
    };
    await postAs("LA", authors[0], false);
    await postAs("PA", authors[1], true);
    await postAs("LB", authors[2], false);
    await postAs("LC", authors[3], false);
    await postAs("PB", authors[4], true);
    await postAs("LD", authors[5], false);
    const { LA, PA, LB, LC, PB, LD } = posted;

    // The settlement starts before the day it settles.
    at("2027-05-11T00:30:00+09:00");
    expect(await plaza.rankingSettlementTick(new Date())).toBe("started");

    // 11 May: LA and PA lead their sides with the same 8; LB and LC tie.
    at("2027-05-11T12:00:00+09:00");
    const bookmarks: Array<[string, number]> = [[LA, 8], [PA, 8], [LB, 6], [LC, 6], [PB, 5], [LD, 3]];
    for (const [workId, count] of bookmarks) {
      for (const r of readers.slice(0, count)) {
        const reply = await r.post(`/works/${workId}/bookmark`);
        expect(reply.status, reply.text).toBe(200);
      }
    }

    // Both sides together: each work's place within its own side.
    const both = await read("/ranking/daily?limit=25");
    expect(new Map(placesOf(both))).toEqual(new Map([
      [LA, 1], [PA, 1], [LB, 2], [LC, 2], [PB, 2], [LD, 4],
    ]));
    // One side at a time, with the same places and that side's pages.
    const landscape = await read("/ranking/daily?limit=25&side=landscape");
    expect(landscape.side).toBe("landscape");
    expect(placesOf(landscape).map((p: any) => p[1])).toEqual([1, 2, 2, 4]);
    expect(landscape.works.map((w: any) => w.workId).slice(0, 1)).toEqual([LA]);
    expect(new Set(landscape.works.map((w: any) => w.workId))).toEqual(new Set([LA, LB, LC, LD]));
    const portrait = await read("/ranking/daily?limit=25&side=portrait");
    expect(placesOf(portrait)).toEqual([[PA, 1], [PB, 2]]);
    const page1 = await read("/ranking/daily?limit=2&side=landscape");
    expect(page1.works.map((w: any) => w.rankingPlace)).toEqual([1, 2]);
    const page2 = await read(`/ranking/daily?limit=2&side=landscape&cursor=${page1.nextCursor}`);
    expect(page2.works.map((w: any) => w.rankingPlace)).toEqual([2, 4]);
    expect(page2.nextCursor).toBeNull();
    // The all-time list is split the same way.
    const allPortrait = await read("/ranking/bookmarks?limit=25&side=portrait");
    expect(placesOf(allPortrait)).toEqual([[PA, 1], [PB, 2]]);

    // Blocks keep every slot (owner request 2026-12-04). A viewer who blocks
    // LB's author still gets LB in its slot, flagged; a reader whom LB's
    // author blocked gets a hidden slot with LB's place and side only.
    const viewer = readers[9];
    expect((await viewer.post("/blocks", { blockedUserId: authors[2].id })).status).toBe(201);
    const blockedView = await read("/ranking/daily?limit=25&side=landscape", viewer);
    expect(placesOf(blockedView)).toEqual(placesOf(landscape));
    expect(blockedView.works.filter((w: any) => w.authorBlockedByViewer).map((w: any) => w.workId))
      .toEqual([LB]);
    const shut = readers[8];
    expect((await authors[2].post("/blocks", { blockedUserId: shut.id })).status).toBe(201);
    const shutView = await read("/ranking/daily?limit=25&side=landscape", shut);
    const lb = landscape.works.findIndex((w: any) => w.workId === LB);
    expect(shutView.works.map((w: any) => w.rankingPlace))
      .toEqual(landscape.works.map((w: any) => w.rankingPlace));
    expect(shutView.works[lb]).toMatchObject({ isUnavailable: true, isShort: false, rankingPlace: 2, title: "" });
    expect(JSON.stringify(shutView)).not.toContain(LB);
    const shutPage1 = await read("/ranking/daily?limit=2&side=landscape", shut);
    expect(shutPage1.nextCursor).toBe(page1.nextCursor);

    // The latest list of one side.
    const latestPortrait = await read("/works/latest?limit=25&side=portrait");
    expect(latestPortrait.works.map((w: any) => w.workId)).toEqual([PB, PA]);
    const latestLandscape = await read("/works/latest?limit=2&side=landscape");
    expect(latestLandscape.works.map((w: any) => w.workId)).toEqual([LD, LC]);
    const latestMore = await read(`/works/latest?limit=2&side=landscape&cursor=${latestLandscape.nextCursor}`);
    expect(latestMore.works.map((w: any) => w.workId)).toEqual([LB, LA]);
    const wrongSide = await plaza.call("GET", "/ranking/daily?side=square");
    expect(wrongSide.status).toBe(400);
    expect(wrongSide.json.code).toBe("INVALID_PLAZA_SIDE");

    // What a short page of one side reads: the site asks for 9 works.
    const cost = await meter.measure("ranking:side page of 9", () =>
      plaza.call("GET", "/ranking/daily?limit=9&side=portrait"));
    expect(cost.status).toBe(200);

    // The day closes; the settlement records the same places.
    at("2027-05-11T23:59:00+09:00");
    const closing = await read("/ranking/daily?limit=25");
    const windowId = closing.windowId;
    expect(windowId).toBe("20270511");
    at("2027-05-12T00:11:00+09:00");
    expect(await plaza.runRankingSettlement(new Date("2027-05-12T00:11:00+09:00")))
      .toContain("settled");
    at("2027-05-12T09:00:00+09:00");
    // The closed day is still readable by its cursor, with the same places.
    const closed = await read(`/ranking/daily?limit=25&cursor=0.${windowId}`);
    expect(placesOf(closed)).toEqual(placesOf(closing));
    const owners: Record<string, Actor> = {
      [LA]: authors[0], [PA]: authors[1], [LB]: authors[2], [LC]: authors[3], [PB]: authors[4],
    };
    for (const [workId, place] of placesOf(closing) as Array<[string, number]>) {
      const owner = owners[workId];
      if (!owner) continue; // LD has 3 bookmarks, below the 5 a placement needs.
      const record = await getItem(plaza, { pk: `USER#${owner.id}`, sk: `MISSION_WORK#${workId}` });
      expect(record?.rankBest, workId).toMatchObject({ period: "daily", windowId, place });
    }
    expect((await getItem(plaza, { pk: `USER#${authors[5].id}`, sk: `MISSION_WORK#${LD}` }))?.rankBest)
      .toBeUndefined();
    // A side page of 9 reads a handful of capacity units.
    const perCall = meter.perCall("ranking:side page of 9");
    const reads = Object.values(perCall).reduce((sum, v) => sum + v.read, 0);
    expect(reads).toBeLessThan(25);
  }, TEST_TIMEOUT);
});
