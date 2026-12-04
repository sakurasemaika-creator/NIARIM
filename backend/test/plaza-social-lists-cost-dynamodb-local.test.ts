// How much the account's own lists read (bookmarks, reposts, follows), on
// LocalPlaza (the real API on DynamoDB Local with the table from the CDK
// stack): a fan with 60 bookmarks and 60 reposts who follows 40 accounts and
// has 40 followers. Each list is followed page by page to its end, with no
// author name remembered, and the app's start (`GET /me/social`) once.
// NIARIM_PLAZA_SOCIAL_COST_REPORT=<file> writes the numbers as JSON. Runs only
// with NIARIM_PLAZA_E2E_DYNAMODB set.
import { writeFileSync } from "node:fs";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { CapacityMeter, type CapacityTally } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, post, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const TEST_TIMEOUT = 600_000;
const AUTHORS = 12;
const DAYS = 5;
const OTHERS = 28;

interface Page {
  status: number;
  rows: string[];
  nextCursor: boolean;
  capacity: CapacityTally;
}
const report: Record<string, Page[]> = {};
const meter = new CapacityMeter();
let forgetAll: (() => void) | undefined;

const tableRead = (page: Page) => page.capacity.table?.read ?? 0;

describe.skipIf(!endpoint)("the account's own lists read only what a page needs (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  let fan: Actor;
  const works: string[] = [];
  const accounts: string[] = [];

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    meter.attach((await import("../src/lib/dynamo")).ddb);
    forgetAll = (await import("../src/lib/authorProfiles")).clearAuthorProfileCache;
    vi.useFakeTimers({ toFake: ["Date"] });
    const start = Date.parse("2027-04-01T20:00:00Z");
    vi.setSystemTime(start);
    const authors: Actor[] = [];
    for (let i = 0; i < AUTHORS; i++) authors.push(await signIn(plaza, `slau${String(i).padStart(2, "0")}`));
    const others: Actor[] = [];
    for (let i = 0; i < OTHERS; i++) others.push(await signIn(plaza, `slot${String(i).padStart(2, "0")}`));
    fan = await signIn(plaza, "slfan");
    // One post a day each (the free daily limit).
    for (let day = 0; day < DAYS; day++) {
      vi.setSystemTime(start + day * 86_400_000);
      for (const a of authors) {
        const posted = await post(a, { title: `List Study ${works.length}`, privacyStatus: "public" });
        if (posted.register.status !== 201) throw new Error(`post: ${posted.register.text}`);
        works.push(posted.workId);
      }
    }
    // A minute apart, so the newest bookmark and repost are the last work.
    let at = start + DAYS * 86_400_000;
    for (const workId of works) {
      vi.setSystemTime(at += 60_000);
      expect((await fan.post(`/works/${workId}/bookmark`)).status).toBe(200);
      expect((await fan.post(`/works/${workId}/repost`)).status).toBe(200);
    }
    for (const someone of [...authors, ...others]) {
      accounts.push(someone.id);
      expect((await fan.post(`/users/${someone.id}/follow`)).status).toBe(200);
      expect((await someone.post(`/users/${fan.id}/follow`)).status).toBe(200);
    }
    await plaza.drain();
  }, TEST_TIMEOUT);

  afterAll(async () => {
    vi.useRealTimers();
    await plaza?.stop();
    const file = process.env.NIARIM_PLAZA_SOCIAL_COST_REPORT;
    if (file) writeFileSync(file, JSON.stringify(report, null, 2));
  });

  /** Follows [path] page by page, each page measured with nothing remembered. */
  async function pages(name: string, path: string, asFan: boolean, rowsOf: (json: any) => string[]) {
    const list: Page[] = [];
    let cursor: string | null = null;
    do {
      const url: string = cursor ? `${path}${path.includes("?") ? "&" : "?"}cursor=${encodeURIComponent(cursor)}` : path;
      forgetAll?.();
      const tag = `${name}.${list.length + 1}`;
      const reply = await meter.measure(tag, () => asFan ? fan.get(url) : plaza.call("GET", url));
      expect(reply.status, `${tag}: ${reply.text}`).toBe(200);
      cursor = reply.json.nextCursor ?? null;
      list.push({
        status: reply.status, rows: rowsOf(reply.json), nextCursor: Boolean(cursor),
        capacity: meter.byLabel.get(tag) ?? {},
      });
    } while (cursor && list.length < 10);
    report[name] = list;
    return list;
  }

  it("pages every list to its end, newest first, with nothing repeated or skipped", async () => {
    const newestWorks = [...works].reverse();
    const sortedAccounts = [...accounts].sort();
    const bookmarks = await pages("bookmarks", `/users/${fan.id}/bookmarks`, true,
      (json) => json.works.map((w: any) => w.workId));
    const reposts = await pages("reposts", `/users/${fan.id}/reposts`, false,
      (json) => json.reposts.map((r: any) => r.work.workId));
    const following = await pages("following", `/users/${fan.id}/following`, true,
      (json) => json.following.map((u: any) => u.niarimUserId));
    const followers = await pages("followers", `/users/${fan.id}/followers`, true,
      (json) => json.followers.map((u: any) => u.niarimUserId));
    expect(bookmarks.flatMap((p) => p.rows)).toEqual(newestWorks);
    expect(reposts.flatMap((p) => p.rows)).toEqual(newestWorks);
    expect(following.flatMap((p) => p.rows)).toEqual(sortedAccounts);
    expect(followers.flatMap((p) => p.rows)).toEqual(sortedAccounts);
    for (const list of [bookmarks, reposts, following, followers]) {
      expect(list.map((p) => p.rows.length)).toEqual(list === following || list === followers ? [25, 15] : [25, 25, 10]);
      // The last page says there is no next one; no empty page is fetched.
      expect(list[list.length - 1].nextCursor).toBe(false);
    }
    // A page reads its records (60 records of about 250 bytes: 2 RCU
    // eventually consistent), its works (25 at 0.5 RCU), the recent-hide
    // marks and its authors (12 at 0.5 RCU), never the other pages' works;
    // the bookmark list also reads the owner's account and blocks.
    for (const page of bookmarks) expect(tableRead(page)).toBeLessThanOrEqual(26);
    for (const page of reposts) expect(tableRead(page)).toBeLessThanOrEqual(24);
    // A follow page is one Query of 26 records (the list of the account the
    // fan follows is read strongly), its accounts (25 at 0.5) and the
    // signed-in viewer's account.
    for (const page of [...following, ...followers]) expect(tableRead(page)).toBeLessThanOrEqual(18);
  }, TEST_TIMEOUT);

  it("gives the app every ID it marks cards with in one strong read of the records", async () => {
    forgetAll?.();
    const reply = await meter.measure("social", () => fan.get("/me/social"));
    expect(reply.status, reply.text).toBe(200);
    expect(reply.json.bookmarks).toEqual([...works].reverse());
    expect(reply.json.reposts.map((r: any) => r.workId)).toEqual([...works].reverse());
    expect([...reply.json.following].sort()).toEqual([...accounts].sort());
    const page: Page = { status: reply.status, rows: [], nextCursor: false, capacity: meter.byLabel.get("social") ?? {} };
    report.social = [page];
    // 60 + 60 + 40 records read strongly (about 1 RCU per 4 KB), no work and
    // no account.
    expect(tableRead(page)).toBeLessThanOrEqual(12);
    expect((await plaza.call("GET", "/me/social")).status).toBe(401);
  }, TEST_TIMEOUT);

  it("a bookmark removed and another added between pages leaves the rest in place", async () => {
    const first = await fan.get(`/users/${fan.id}/bookmarks?limit=10`);
    const shown: string[] = first.json.works.map((w: any) => w.workId);
    const onFirst = shown[3];
    const onSecond = [...works].reverse()[14];
    expect((await fan.post(`/works/${onFirst}/bookmark`)).json.bookmarked).toBe(false);
    expect((await fan.post(`/works/${onSecond}/bookmark`)).json.bookmarked).toBe(false);
    vi.setSystemTime(Date.now() + 3_600_000);
    expect((await fan.post(`/works/${onFirst}/bookmark`)).json.bookmarked).toBe(true);
    const second = await fan.get(
      `/users/${fan.id}/bookmarks?limit=10&cursor=${encodeURIComponent(first.json.nextCursor)}`);
    expect(second.json.works.map((w: any) => w.workId)).toEqual(
      [...works].reverse().slice(10, 21).filter((id) => id !== onSecond));
    const otherList = await plaza.call("GET",
      `/users/${fan.id}/reposts?cursor=${encodeURIComponent(first.json.nextCursor)}`);
    expect([otherList.status, otherList.json.code]).toEqual([400, "INVALID_PAGE_CURSOR"]);
  }, TEST_TIMEOUT);
});
