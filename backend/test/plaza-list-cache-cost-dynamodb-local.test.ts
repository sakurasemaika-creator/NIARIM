// How much the plaza lists read when many viewers read the same top pages,
// with and without the works a Lambda remembers for 30 seconds
// (src/lib/listWorkCache.ts), on LocalPlaza (the real API on DynamoDB Local
// with the table from the CDK stack).
//
// One process is one Lambda instance. Each scenario sends it the share of
// the busiest hour's list traffic that one of I instances receives (the day
// of the capacity model in backend/README.md, 2.2 times the average, at 1x
// and 10x), as visits that arrive at random (Poisson): the app's newest
// works and rankings (page 1, sometimes page 2 or 3), searches for common
// words, authors' pages, and the website's Top 9 lists. Bookmarks arrive at
// the same share of the day's bookmark rate; each changes a work and makes
// this instance forget it. The same visits are then sent again with every
// work forgotten before each request (the reads without the cache).
//
// NIARIM_PLAZA_LIST_CACHE_REPORT=<file> writes the read units per request by
// scenario and list as JSON. Runs only with NIARIM_PLAZA_E2E_DYNAMODB set.
import { writeFileSync } from "node:fs";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { CapacityMeter, type CapacityTally } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, post, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const TEST_TIMEOUT = 1_800_000;
const AUTHORS = 20;
const DAYS = 6;
const FANS = 40;
const VIEWERS = 20;
const WORDS = ["sakura", "rain", "night", "cat", "walk", "loop", "sea", "robot", "dance", "city", "star", "train"];
/** Visits per scenario, about 470 list requests. */
const VISITS = 400;

/** Requests a day of the capacity model (1,000 people a day). */
const DAY = {
  latest: 3000, "ranking:all": 4500, "ranking:weekly": 1500, search: 900, "author-works": 1500,
  web: 1500, bookmark: 2000,
} as const;
const PEAK = 2.2;
type ListLabel = Exclude<keyof typeof DAY, "bookmark">;
const LISTS: ListLabel[] = ["latest", "ranking:all", "ranking:weekly", "search", "author-works", "web"];
/** Pages one visit reads, on average (see `visit`). */
const PAGES_PER_VISIT: Record<ListLabel, number> = {
  latest: 1.4, "ranking:all": 1.2, "ranking:weekly": 1.2, search: 1, "author-works": 1, web: 1,
};
const WEB_PATHS = ["/works/latest", "/ranking/bookmarks", "/ranking/daily", "/ranking/weekly",
  "/ranking/monthly", "/ranking/yearly"];

const SCENARIOS = [
  { name: "1x-1", scale: 1, instances: 1 },
  { name: "1x-2", scale: 1, instances: 2 },
  { name: "10x-2", scale: 10, instances: 2 },
  { name: "10x-4", scale: 10, instances: 4 },
  { name: "10x-8", scale: 10, instances: 8 },
  { name: "10x-16", scale: 10, instances: 16 },
];

function mulberry32(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** An index into [n] things, the first ones most likely (Zipf, s = 1). */
function zipf(rand: () => number, n: number): number {
  const total = Array.from({ length: n }, (_, i) => 1 / (i + 1)).reduce((a, b) => a + b, 0);
  let x = rand() * total;
  for (let i = 0; i < n; i++) {
    x -= 1 / (i + 1);
    if (x <= 0) return i;
  }
  return n - 1;
}

interface ListCost { calls: number; tally: CapacityTally }
const report: Record<string, Record<string, Record<string, ListCost>>> = {};
const meter = new CapacityMeter();

const tableReadPerCall = (cost: ListCost | undefined) =>
  cost && cost.calls ? (cost.tally.table?.read ?? 0) / cost.calls : 0;

describe.skipIf(!endpoint)("the plaza lists with the works a Lambda read lately (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  let forgetWorks: (ids: Iterable<string>) => void;
  const authors: Actor[] = [];
  const fans: Actor[] = [];
  const viewers: Actor[] = [];
  /** Newest last; popular first in `byPopularity`. */
  const works: string[] = [];
  let byPopularity: string[] = [];
  let clock = 0;

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    meter.attach((await import("../src/lib/dynamo")).ddb);
    forgetWorks = (await import("../src/lib/listWorkCache")).forgetListedWorks;
    vi.useFakeTimers({ toFake: ["Date"] });
    // Tuesday 00:30 in Japan, so the visits stay inside one ranking day.
    const lastDay = Date.parse("2027-04-05T15:30:00Z");
    const start = lastDay - DAYS * 86_400_000;
    vi.setSystemTime(start);
    for (let i = 0; i < AUTHORS; i++) authors.push(await signIn(plaza, `lcau${String(i).padStart(2, "0")}`));
    for (let i = 0; i < FANS; i++) fans.push(await signIn(plaza, `lcfa${String(i).padStart(2, "0")}`));
    for (let i = 0; i < VIEWERS; i++) viewers.push(await signIn(plaza, `lcvw${String(i).padStart(2, "0")}`));
    const rand = mulberry32(20261204);
    for (let day = 0; day < DAYS; day++) {
      vi.setSystemTime(start + day * 86_400_000);
      for (const a of authors) {
        const title = `${WORDS[zipf(rand, WORDS.length)]} ${WORDS[zipf(rand, WORDS.length)]} ${works.length}`;
        const posted = await post(a, { title, privacyStatus: "public" });
        if (posted.register.status !== 201) throw new Error(`post: ${posted.register.text}`);
        works.push(posted.workId);
      }
    }
    // Popularity: a random order; fans bookmark the popular works most.
    byPopularity = [...works].sort(() => rand() - 0.5);
    clock = lastDay;
    for (const fan of fans) {
      const chosen = new Set<string>();
      while (chosen.size < 12) chosen.add(byPopularity[zipf(rand, byPopularity.length)]);
      for (const workId of chosen) {
        vi.setSystemTime(clock += 1_000);
        expect((await fan.post(`/works/${workId}/bookmark`)).status).toBe(200);
      }
    }
    await plaza.drain();
  }, TEST_TIMEOUT);

  afterAll(async () => {
    vi.useRealTimers();
    await plaza?.stop();
    const file = process.env.NIARIM_PLAZA_LIST_CACHE_REPORT;
    if (file) writeFileSync(file, JSON.stringify(report, null, 2));
  });

  /**
   * One visit: the pages a viewer reads in a row. The clock moves only
   * between visits (their arrivals): other viewers' visits overlap the
   * seconds between one viewer's pages, so moving it per page would spread
   * an instance's requests out more than they are.
   */
  async function visit(rand: () => number, list: ListLabel, record: (label: ListLabel, run: () => Promise<number>) => Promise<void>) {
    const viewer = viewers[Math.floor(rand() * viewers.length)];
    const page = async (path: string, auth: boolean) => {
      let next: string | undefined;
      await record(list, async () => {
        const reply = auth ? await viewer.get(path) : await plaza.call("GET", path);
        next = reply.json?.nextCursor ?? undefined;
        return reply.status;
      });
      return next;
    };
    const follow = async (first: string, more: number[]) => {
      let cursor = await page(first, true);
      for (const chance of more) {
        if (!cursor || rand() >= chance) return;
        cursor = await page(`${first}${first.includes("?") ? "&" : "?"}cursor=${encodeURIComponent(cursor)}`, true);
      }
    };
    switch (list) {
      case "latest": return follow("/works/latest", [0.3, 1 / 3]);
      case "ranking:all": return follow("/ranking/bookmarks", [0.2]);
      case "ranking:weekly": return follow("/ranking/weekly", [0.2]);
      case "search": return follow(`/works/latest?q=${WORDS[zipf(rand, WORDS.length)]}`, []);
      case "author-works": return follow(`/users/${authors[zipf(rand, authors.length)].id}/works`, []);
      case "web": {
        await page(`${WEB_PATHS[Math.floor(rand() * WEB_PATHS.length)]}?limit=9`, false);
      }
    }
  }

  /** Sends one instance its share of the traffic; [cold] forgets every work before each request. */
  async function run(scenario: typeof SCENARIOS[number], cold: boolean): Promise<Record<string, ListCost>> {
    const rand = mulberry32(7 * scenario.scale + scenario.instances);
    const perSecond = (day: number) => day * scenario.scale * PEAK / 86_400 / scenario.instances;
    const visitRates = LISTS.map((list) => perSecond(DAY[list] / PAGES_PER_VISIT[list]));
    const bookmarkRate = perSecond(DAY.bookmark);
    const total = visitRates.reduce((a, b) => a + b, 0) + bookmarkRate;
    // Two minutes apart: nothing remembered from the last run (works 30 s,
    // author names 60 s).
    vi.setSystemTime(clock += 120_000);
    const tag = `${scenario.name}|${cold ? "cold" : "cached"}`;
    const counts: Record<string, number> = {};
    const record = async (label: ListLabel, request: () => Promise<number>) => {
      if (cold) forgetWorks(works);
      const status = await meter.measure(`${tag}|${label}`, request);
      expect(status, `${tag} ${label}`).toBe(200);
      counts[label] = (counts[label] ?? 0) + 1;
    };
    let visits = 0;
    while (visits < VISITS) {
      vi.setSystemTime(clock += Math.round(-Math.log(1 - rand()) / total * 1000));
      let pick = rand() * total;
      const index = visitRates.findIndex((rate) => (pick -= rate) <= 0);
      if (index < 0) {
        const fan = fans[Math.floor(rand() * fans.length)];
        const workId = byPopularity[zipf(rand, byPopularity.length)];
        expect((await meter.measure(`${tag}|bookmark`, () => fan.post(`/works/${workId}/bookmark`))).status).toBe(200);
        continue;
      }
      visits++;
      await visit(rand, LISTS[index], record);
    }
    return Object.fromEntries(LISTS.map((label) => [label, {
      calls: counts[label] ?? 0,
      tally: meter.byLabel.get(`${tag}|${label}`) ?? {},
    }]));
  }

  it("reads fewer works from the table the more often an instance lists the same pages", async () => {
    for (const scenario of SCENARIOS) {
      const cached = await run(scenario, false);
      const cold = await run(scenario, true);
      report[scenario.name] = { cached, cold };
      const sum = (costs: Record<string, ListCost>) =>
        Object.values(costs).reduce((a, c) => a + (c.tally.table?.read ?? 0), 0);
      const calls = (costs: Record<string, ListCost>) => Object.values(costs).reduce((a, c) => a + c.calls, 0);
      console.log(`${scenario.name}: table RCU per list request ${(sum(cached) / calls(cached)).toFixed(2)}`
        + ` (without the cache ${(sum(cold) / calls(cold)).toFixed(2)}); `
        + LISTS.map((label) => `${label} ${tableReadPerCall(cached[label]).toFixed(2)}/${tableReadPerCall(cold[label]).toFixed(2)}`).join(", "));
      expect(sum(cached) / calls(cached)).toBeLessThanOrEqual(sum(cold) / calls(cold));
    }
    // At the busy instance's rate, most top-page works come from memory.
    const busy = report["10x-4"];
    expect(tableReadPerCall(busy.cached["ranking:all"])).toBeLessThan(tableReadPerCall(busy.cold["ranking:all"]) / 2);
  }, TEST_TIMEOUT);
});
