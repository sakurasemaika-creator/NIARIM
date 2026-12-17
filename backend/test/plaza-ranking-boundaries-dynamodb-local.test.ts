// The ranking's edges in time and under races, on LocalPlaza (the real API on
// DynamoDB Local with the table from the CDK stack, local Google/YouTube):
// a page read just after JST midnight, a bookmark removed on a server whose
// clock is a little behind, a bookmark racing an unpublish, a work coming
// back from moderation, how much a short page reads, and concurrent mission
// claims. Runs only with NIARIM_PLAZA_E2E_DYNAMODB set.
import { randomBytes } from "node:crypto";
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from "vitest";
import { CapacityMeter } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, getItem, post, scanAll, setAttributes, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();

const TEST_TIMEOUT = 180_000;

describe.skipIf(!endpoint)("ranking edges (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  const meter = new CapacityMeter();
  let ddb: typeof import("../src/lib/dynamo")["ddb"];
  let moderation: typeof import("../src/lib/moderation");

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    ddb = (await import("../src/lib/dynamo")).ddb;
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
  const people = async (prefix: string, n: number): Promise<Actor[]> => {
    const out: Actor[] = [];
    for (let i = 0; i < n; i++) out.push(await signIn(plaza, `${prefix}${i}`));
    return out;
  };
  const ranking = (period: string, query = "", who?: Actor) =>
    plaza.call("GET", `/ranking/${period}${query}`, { auth: who?.auth() });

  it("a page read just after JST midnight continues the window of the page before it", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    at("2027-01-10T23:30:00+09:00");
    const authors = await people("mid", 6);
    const readers = await people("midr", 6);
    const works: string[] = [];
    for (const a of authors) {
      const posted = await post(a, { title: `Midnight ${a.name}`, privacyStatus: "public" });
      expect(posted.register.status, posted.register.text).toBe(201);
      works.push(posted.workId);
    }
    // Work i gets i + 1 bookmarks today.
    for (let i = 0; i < works.length; i++) {
      for (let r = 0; r <= i; r++) {
        expect((await readers[r].post(`/works/${works[i]}/bookmark`)).json.bookmarked).toBe(true);
      }
    }
    at("2027-01-10T23:59:58+09:00");
    const first = await ranking("daily", "?limit=5");
    expect(first.json).toMatchObject({ windowId: "20270110" });
    expect(first.json.works.map((w: any) => w.workId)).toEqual([...works].reverse().slice(0, 5));
    expect(first.json.nextCursor).toEqual(expect.any(String));

    at("2027-01-11T00:00:02+09:00");
    // The new day starts empty.
    expect((await ranking("daily")).json).toMatchObject({ windowId: "20270111", works: [] });
    // The second page of yesterday's list is still yesterday's.
    const second = await ranking("daily", `?limit=5&cursor=${encodeURIComponent(first.json.nextCursor)}`);
    expect(second.status, second.text).toBe(200);
    expect(second.json).toMatchObject({ windowId: "20270110", nextCursor: null });
    expect(second.json.works.map((w: any) => [w.workId, w.periodBookmarkCount]))
      .toEqual([[works[0], 1]]);
    // A legacy numeric cursor (older servers) still reads the current window.
    expect((await ranking("daily", "?limit=5&cursor=5")).json).toMatchObject({ windowId: "20270111", works: [] });
    // A cursor cannot name a window that has not started.
    expect((await ranking("daily", "?limit=5&cursor=5.20270112")).json)
      .toMatchObject({ code: "INVALID_PAGE_CURSOR" });
  }, TEST_TIMEOUT);

  it("a bookmark removed on a server whose clock is a little behind still leaves the period rankings", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    at("2027-01-12T11:00:00+09:00");
    const [author, reader] = await people("skew", 2);
    const posted = await post(author, { title: "Skewed Clocks", privacyStatus: "public" });
    const work = posted.workId;
    // Added on one server, removed 40 ms "earlier" on another.
    at("2027-01-12T12:00:00.050+09:00");
    expect((await reader.post(`/works/${work}/bookmark`)).json.bookmarked).toBe(true);
    at("2027-01-12T12:00:00.010+09:00");
    expect((await reader.post(`/works/${work}/bookmark`)).json.bookmarked).toBe(false);
    for (const period of ["daily", "weekly", "monthly", "yearly"]) {
      expect((await ranking(period)).json.works.map((w: any) => w.workId), period).not.toContain(work);
    }
    // The same across JST midnight: added just after it, removed on a clock
    // that still shows the day before.
    at("2027-01-13T00:00:00.020+09:00");
    expect((await reader.post(`/works/${work}/bookmark`)).json.bookmarked).toBe(true);
    at("2027-01-12T23:59:59.990+09:00");
    expect((await reader.post(`/works/${work}/bookmark`)).json.bookmarked).toBe(false);
    at("2027-01-13T00:00:05+09:00");
    expect((await ranking("daily")).json).toMatchObject({ windowId: "20270113", works: [] });
    expect((await ranking("weekly")).json.works.map((w: any) => w.workId)).not.toContain(work);
  }, TEST_TIMEOUT);

  it("a bookmark that races an unpublish leaves no stray ranking key, so the reader can still be erased", async () => {
    const [author, reader] = await people("race", 2);
    const posted = await post(author, { title: "Racing Unpublish", privacyStatus: "public" });
    const work = posted.workId;
    // The owner unpublishes between the bookmark's read and its write.
    let armed = true;
    const hook = "raceUnpublishHook";
    ddb.middlewareStack.add((next, context) => async (args) => {
      const name = (context as { commandName?: string }).commandName;
      if (armed && name === "TransactWriteItemsCommand" &&
          JSON.stringify((args as { input: unknown }).input).includes(`WORK#${work}`)) {
        armed = false;
        const unpublished = await author.patch(`/works/${work}`, { isNiarimPublished: false });
        expect(unpublished.status, unpublished.text).toBe(200);
      }
      return next(args);
    }, { step: "initialize", name: hook });
    try {
      const reply = await reader.post(`/works/${work}/bookmark`);
      expect(reply.status, reply.text).toBe(200);
      expect(reply.json).toMatchObject({ conflict: true });
    } finally {
      ddb.middlewareStack.remove(hook);
    }
    const item = await getItem(plaza, { pk: `WORK#${work}`, sk: "META" });
    expect(item.gsi2pk).toBeUndefined();
    expect(item.gsi2sk).toBeUndefined();
    expect(item.bookmarkCount).toBe(0);
    // The reader asks again on the unpublished work: the server refuses it as
    // before, and the reader's account erasure goes through.
    expect((await reader.post(`/works/${work}/bookmark`)).status).toBe(404);
    const nonce = randomBytes(32).toString("hex");
    const idAuth = reader.auth({ nonce, email: reader.email, emailVerified: true });
    expect((await plaza.call("POST", "/account-deletion/verify", { auth: idAuth, body: { nonce } })).status).toBe(200);
    const submitted = await plaza.call("POST", "/account-deletion/submit", { auth: idAuth, body: { nonce, confirm: true } });
    const receipt = submitted.json.receipt;
    await setAttributes(plaza, { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt }, { enqueuedAt: Date.now() - 60_000 });
    for (let i = 0; i < 20; i++) {
      if (await getItem(plaza, { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt })) {
        await setAttributes(plaza, { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt }, { leaseUntil: 0 });
      }
      await plaza.runAccountErasure();
      if ((await plaza.call("POST", "/account-deletion/status", { body: { receipt } })).json.state === "complete") break;
    }
    expect((await plaza.call("POST", "/account-deletion/status", { body: { receipt } })).json.state).toBe("complete");
    // No work anywhere carries a ranking sort key outside the ranking index.
    const stray = (await scanAll(plaza)).filter((i) => i.gsi2sk !== undefined && i.gsi2pk === undefined);
    expect(stray).toEqual([]);
  }, TEST_TIMEOUT);

  it("a work coming back from moderation ranks by its bookmark count, also when an older server left it behind", async () => {
    const [author, ...others] = await people("back", 6);
    const auto = (await post(author, { title: "Auto Hidden", privacyStatus: "public" })).workId;
    for (const r of others.slice(0, 4)) await r.post(`/works/${auto}/bookmark`);
    // Automatic hiding weighs reporters by account age/activity, and a
    // brand-new free account weighs 0: age the reporters past 30 days so
    // each counts the full 1.0, as established accounts do.
    for (const r of others.slice(0, 3)) {
      await setAttributes(plaza, { pk: `USER#${r.id}`, sk: "META" }, {
        createdAt: new Date(Date.now() - 31 * 24 * 60 * 60 * 1000).toISOString(),
      });
    }
    for (const r of others.slice(0, 3)) {
      expect((await r.post("/reports", { workId: auto, reason: "test" })).status).toBe(201);
    }
    expect(await getItem(plaza, { pk: `WORK#${auto}`, sk: "META" })).toMatchObject({ moderationHidden: true });
    // What an older server left: bookmarks removed while hidden did not lower
    // the sort key.
    await setAttributes(plaza, { pk: `WORK#${auto}`, sk: "META" }, { gsi2sk: 9 });
    const open = (await moderation.reportsForTarget(`WORK#${auto}`)).find((r) => r.status === "pending")!;
    expect(await moderation.dismissReport({ pk: open.pk, sk: open.sk }, "local-admin"))
      .toMatchObject({ unhidden: true });
    expect(await getItem(plaza, { pk: `WORK#${auto}`, sk: "META" }))
      .toMatchObject({ bookmarkCount: 4, gsi2sk: 4 });

    // A moderator's hide and unhide, with bookmarks removed meanwhile.
    const [author2] = await people("back2", 1);
    const kept = (await post(author2, { title: "Moderator Hidden", privacyStatus: "public" })).workId;
    for (const r of others) await r.post(`/works/${kept}/bookmark`);
    await others[0].post("/reports", { workId: kept, reason: "test" });
    const report = (await moderation.reportsForTarget(`WORK#${kept}`))[0];
    await moderation.hideReport({ pk: report.pk, sk: report.sk }, "local-admin");
    for (const r of others.slice(0, 3)) {
      expect((await r.post(`/works/${kept}/bookmark`)).json.bookmarked).toBe(false);
    }
    await setAttributes(plaza, { pk: `WORK#${kept}`, sk: "META" }, { gsi2sk: 5 });
    await moderation.unhideWork(kept, "local-admin");
    expect(await getItem(plaza, { pk: `WORK#${kept}`, sk: "META" }))
      .toMatchObject({ bookmarkCount: 2, gsi2sk: 2 });
  }, TEST_TIMEOUT);

  it("a short ranking page reads only the works it needs", async () => {
    const authors = await people("cost", 30);
    for (const a of authors) await post(a, { title: `Cost ${a.name}`, privacyStatus: "public" });
    const read = async (query: string) => {
      const label = `ranking${query}${randomBytes(2).toString("hex")}`;
      const reply = await meter.measure(label, () => ranking("bookmarks", query));
      expect(reply.status, reply.text).toBe(200);
      return { reply, table: meter.byLabel.get(label)?.table?.read ?? 0 };
    };
    // Nine works, as the website asks: about ten strongly consistent reads.
    const nine = await read("?limit=9");
    expect(nine.reply.json.works).toHaveLength(9);
    expect(nine.table).toBeLessThanOrEqual(12);
    // Pages still join up into the same order as one long read.
    const full = (await read("?limit=25")).reply.json.works.map((w: any) => w.workId);
    const p2 = await read(`?limit=9&cursor=${encodeURIComponent(nine.reply.json.nextCursor)}`);
    expect([...nine.reply.json.works, ...p2.reply.json.works].map((w: any) => w.workId))
      .toEqual(full.slice(0, 18));
    // Smallest-first still covers the whole Top 50.
    const asc = await read("?limit=9&ascending=true");
    expect(asc.reply.json.works).toHaveLength(9);
  }, TEST_TIMEOUT);

  it("a search reads again only the works that match", async () => {
    const [author, ...others] = await people("find", 13);
    const target = (await post(author, { title: "Quokka Sunrise", privacyStatus: "public" })).workId;
    for (const a of others) await post(a, { title: `Other ${a.name}`, privacyStatus: "public" });
    // The author part of a search matches each author's current name (their
    // USER item), so a Lambda that does not remember the names of the
    // authors whose titles cannot decide reads them first: at most 25 names
    // a reply, 0.5 RCU each (and the shown work's author, as every list
    // does). The earlier tests' authors are not remembered (their names were
    // read more than a minute ago, some under a fake clock).
    const cold = `search-cold${randomBytes(2).toString("hex")}`;
    const first = await meter.measure(cold, () => plaza.call("GET", "/works/latest?q=quokka"));
    expect(first.json.works.map((w: any) => w.workId)).toEqual([target]);
    expect(meter.byLabel.get(cold)?.table?.read ?? 0).toBeLessThanOrEqual(1 + 0.5 * (25 + 1));
    // With the names remembered (for a minute), the same search reads from
    // the table only the match again: one strongly consistent read, none for
    // the other works.
    const label = `search${randomBytes(2).toString("hex")}`;
    const reply = await meter.measure(label, () => plaza.call("GET", "/works/latest?q=quokka"));
    expect(reply.json.works.map((w: any) => w.workId)).toEqual([target]);
    expect(meter.byLabel.get(label)?.table?.read ?? 0).toBeLessThanOrEqual(2);
    // A renamed work is found by its new title and not by the old one.
    await author.patch(`/works/${target}`, { title: "Wombat Dusk" });
    expect((await plaza.call("GET", "/works/latest?q=quokka")).json.works).toEqual([]);
    expect((await plaza.call("GET", "/works/latest?q=wombat")).json.works.map((w: any) => w.workId))
      .toEqual([target]);
    // Unpublished: no longer found.
    await author.patch(`/works/${target}`, { isNiarimPublished: false });
    expect((await plaza.call("GET", "/works/latest?q=wombat")).json.works).toEqual([]);
  }, TEST_TIMEOUT);

  it("concurrent and repeated claims of a bookmark mission pay once", async () => {
    const [author, ...readers] = await people("claim", 11);
    const work = (await post(author, { title: "Ten Bookmarks", privacyStatus: "public" })).workId;
    for (const r of readers) await r.post(`/works/${work}/bookmark`);
    await plaza.drain();
    const balance = async () => (await author.get("/me/rewards")).json.balanceCoins as number;
    const before = await balance();
    const claims = await Promise.all(Array.from({ length: 4 }, () =>
      author.post("/me/missions/claim", { missionId: "work_bookmarks_10", workId: work })));
    expect(claims.map((c) => c.status).sort()).toEqual(
      expect.arrayContaining([200]));
    expect(claims.every((c) => c.status === 200 || c.json?.code === "MISSION_STATE_CHANGED"), JSON.stringify(claims.map((c) => c.json)))
      .toBe(true);
    expect(await balance()).toBe(before + 15);
    // Later retries and a drop below ten do not pay or take back.
    await readers[0].post(`/works/${work}/bookmark`);
    expect((await author.post("/me/missions/claim", { missionId: "work_bookmarks_10", workId: work })).json)
      .toMatchObject({ claimed: true, awardedCoins: 0 });
    expect(await balance()).toBe(before + 15);
  }, TEST_TIMEOUT);
});
