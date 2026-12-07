// How much the Work Plaza's lists read now that author names and icons come
// from the author's account (one eventually consistent read of each distinct
// author per reply, none while a warm Lambda remembers them), on LocalPlaza
// (the real API on DynamoDB Local with the table from the CDK stack). Measured
// with 25 authors x 4 works and 100 authors x 1 work, each request once with
// nothing remembered ("cold") and once right after ("warm").
// NIARIM_PLAZA_AUTHOR_COST_REPORT=<file> writes the numbers as JSON. Runs only
// with NIARIM_PLAZA_E2E_DYNAMODB set.
import { writeFileSync } from "node:fs";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { CapacityMeter, type CapacityTally } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, post, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const TEST_TIMEOUT = 600_000;

interface Measured {
  status: number;
  works: number;
  nextCursor: boolean;
  /** Replies it took (a search followed to its end). */
  replies: number;
  capacity: CapacityTally;
}
const report: Record<string, Record<string, { cold: Measured; warm: Measured }>> = {};

const meter = new CapacityMeter();
let attached = false;
// Present only where author names come from the account; measured the same
// way on a server without it (there every request is "cold").
let forgetAll: (() => void) | undefined;
// The works a Lambda remembers for lists (where present): forgotten before
// each request, so "warm" differs from "cold" only by the author names.
let forgetWorks: ((ids: Iterable<string>) => void) | undefined;

async function seed(authorCount: number, worksEach: number) {
  // The table is named after the clock. The previous group left the clock
  // faked at a fixed day, so without this every run would reuse the same
  // name and collide with a table a stopped run left in DynamoDB Local.
  vi.useRealTimers();
  const plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
  if (!attached) {
    meter.attach((await import("../src/lib/dynamo")).ddb);
    const path = ["..", "src", "lib", "authorProfiles"].join("/");
    const profiles = await import(/* @vite-ignore */ path).catch(() => undefined);
    forgetAll = profiles?.clearAuthorProfileCache;
    const cachePath = ["..", "src", "lib", "listWorkCache"].join("/");
    forgetWorks = (await import(/* @vite-ignore */ cachePath).catch(() => undefined))?.forgetListedWorks;
    attached = true;
  }
  vi.useFakeTimers({ toFake: ["Date"] });
  const start = Date.parse("2027-03-01T20:00:00Z");
  vi.setSystemTime(start);
  const width = String(authorCount - 1).length;
  const authors: Actor[] = [];
  for (let i = 0; i < authorCount; i++) {
    authors.push(await signIn(plaza, `au${String(i).padStart(width, "0")}`));
  }
  const fan = await signIn(plaza, "fan");
  const works: string[] = [];
  let n = 0;
  // One post a day each (the free daily limit), oldest first.
  for (let day = 0; day < worksEach; day++) {
    vi.setSystemTime(start + day * 86_400_000);
    for (const a of authors) {
      const title = n % 10 === 0 ? `Lantern Study ${n}` : `Study ${n}`;
      const posted = await post(a, { title, privacyStatus: "public" });
      if (posted.register.status !== 201) throw new Error(`post ${n}: ${posted.register.text}`);
      works.push(posted.workId);
      n++;
    }
  }
  vi.setSystemTime(start + worksEach * 86_400_000);
  for (const workId of works.slice(-20)) {
    await fan.post(`/works/${workId}/bookmark`);
    await fan.post(`/works/${workId}/repost`);
  }
  await plaza.drain();
  return { plaza, authors, fan, works };
}

async function measureAll(name: string, plaza: LocalPlaza, authors: Actor[], fan: Actor, works: string[]) {
  const latest = await plaza.call("GET", "/works/latest");
  // A search followed through every "load more" until it has no next page.
  const followAll = (first: string) => async () => {
    let reply = await plaza.call("GET", first);
    let replies = 1;
    const works = [...(reply.json.works ?? [])];
    while (reply.status === 200 && reply.json.nextCursor && replies < 40) {
      reply = await plaza.call("GET",
        `${first}&cursor=${encodeURIComponent(reply.json.nextCursor)}`);
      replies++;
      works.push(...(reply.json.works ?? []));
    }
    return { status: reply.status, text: reply.text,
      json: { works, nextCursor: reply.json.nextCursor, replies } };
  };
  const oneAuthor = authors[Math.floor(authors.length / 3)].name;
  const requests: Record<string, () => Promise<{ status: number; json: any; text: string }>> = {
    latest: () => plaza.call("GET", "/works/latest"),
    latestPage2: () => plaza.call("GET",
      `/works/latest?cursor=${encodeURIComponent(latest.json.nextCursor ?? "")}`),
    searchTitle: () => plaza.call("GET", "/works/latest?q=lantern"),
    searchOneAuthor: () => plaza.call("GET", `/works/latest?q=${oneAuthor}`),
    searchOneAuthorAll: followAll(`/works/latest?q=${oneAuthor}`),
    searchEveryAuthor: () => plaza.call("GET", "/works/latest?q=channel"),
    searchRare: () => plaza.call("GET", "/works/latest?q=zqxwv"),
    searchRareAll: followAll("/works/latest?q=zqxwv"),
    searchTag: () => plaza.call("GET", "/works/latest?q=lantern&tagMode=true"),
    rankingAll: () => plaza.call("GET", "/ranking/all"),
    authorPage: () => plaza.call("GET", `/users/${authors[0].id}/works?public=true`),
    bookmarks: () => fan.get(`/users/${fan.id}/bookmarks`),
    reposts: () => plaza.call("GET", `/users/${fan.id}/reposts`),
  };
  const results: Record<string, { cold: Measured; warm: Measured }> = {};
  for (const [label, request] of Object.entries(requests)) {
    const once = async (kind: "cold" | "warm"): Promise<Measured> => {
      const tag = `${name}.${label}.${kind}`;
      const reply = await meter.measure(tag, request);
      expect(reply.status, `${tag}: ${reply.text}`).toBe(200);
      const listed = reply.json.works ?? reply.json.reposts ?? [];
      return {
        status: reply.status,
        works: listed.length,
        nextCursor: Boolean(reply.json.nextCursor),
        replies: reply.json.replies ?? 1,
        capacity: meter.byLabel.get(tag) ?? {},
      };
    };
    forgetAll?.();
    forgetWorks?.(works);
    const cold = await once("cold");
    forgetWorks?.(works);
    const warm = await once("warm");
    results[label] = { cold, warm };
  }
  report[name] = results;
  return results;
}

const tableRead = (m: Measured) => m.capacity.table?.read ?? 0;

describe.skipIf(!endpoint)("author name read cost (DynamoDB Local)", () => {
  afterAll(() => {
    vi.useRealTimers();
    const file = process.env.NIARIM_PLAZA_AUTHOR_COST_REPORT;
    if (file) writeFileSync(file, JSON.stringify(report, null, 2));
  });

  for (const [authorCount, worksEach] of [[25, 4], [100, 1]] as const) {
    describe(`${authorCount} authors x ${worksEach} works`, () => {
      let world: Awaited<ReturnType<typeof seed>>;
      beforeAll(async () => {
        world = await seed(authorCount, worksEach);
      }, TEST_TIMEOUT);
      afterAll(async () => {
        await world?.plaza.stop();
      });

      it("reads each author once per reply, and nothing more while warm", async () => {
        const name = `${authorCount}x${worksEach}`;
        const m = await measureAll(name, world.plaza, world.authors, world.fan, world.works);
        if (!forgetAll) return; // a server without account names: numbers only
        // A reply of 25 works reads at most its 25 authors (0.5 RCU each) on
        // top of what it read before, and a warm Lambda reads none of them.
        for (const label of ["latest", "latestPage2", "rankingAll", "bookmarks", "reposts", "authorPage"]) {
          expect([label, tableRead(m[label].cold) - tableRead(m[label].warm)])
            .toEqual([label, expect.any(Number)]);
          expect(tableRead(m[label].cold) - tableRead(m[label].warm), label).toBeLessThanOrEqual(12.5);
        }
        // A search reply reads at most 25 names it does not remember (12.5
        // RCU) and stops before the first work it could not decide, so the
        // next reply goes on from there.
        for (const label of ["searchTitle", "searchOneAuthor", "searchEveryAuthor", "searchRare"]) {
          expect(tableRead(m[label].cold) - tableRead(m[label].warm), label).toBeLessThanOrEqual(12.5);
        }
        // A word no work has reads nothing but names: at most 12.5 RCU a reply.
        expect(tableRead(m.searchRareAll.cold))
          .toBeLessThanOrEqual(12.5 * m.searchRareAll.cold.replies);
        // A tag search never needs a name.
        expect(tableRead(m.searchTag.cold)).toBe(tableRead(m.searchTag.warm));
        // Searching by the current name finds all that author's works, and
        // nothing is skipped between replies.
        expect(m.searchOneAuthorAll.cold.works).toBe(worksEach);
        expect(m.searchOneAuthorAll.warm.works).toBe(worksEach);
      }, TEST_TIMEOUT);
    });
  }
});
