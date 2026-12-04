// How much a refresh of the following feed reads, on LocalPlaza (the real
// API on DynamoDB Local with the table from the CDK stack), for a viewer who
// follows 50 or 300 authors, when 0, 1 or 10 of them posted since the last
// refresh:
//
// - before: one works page and one reposts page per followed author (the
//   app's refresh before `GET /me/feed-changes`);
// - first of a session: `GET /me/feed-changes` without `since`, then every
//   page (the same reads plus the blocks digest);
// - after: `GET /me/feed-changes?since=` and only the pages it names, chosen
//   the way the app chooses them (lib/services/community_service.dart).
//
// Every refresh starts two minutes after the last one with nothing a Lambda
// remembers (the works of the lists, the author names): one cold instance,
// the most a refresh can read. One more run notes 500 changes of accounts
// the viewer does not follow before the refresh, the log of a busy plaza.
//
// DynamoDB Local charges nothing for a read that finds nothing; DynamoDB
// charges a Query or GetItem at least 0.5 (eventually consistent) or 1
// (strongly consistent) read unit. The `floor` column adds that minimum to
// the reads Local reported as 0.
//
// NIARIM_PLAZA_FEED_COST_REPORT=<file> writes the numbers as JSON. Runs only
// with NIARIM_PLAZA_E2E_DYNAMODB set.
import { createHash } from "node:crypto";
import { writeFileSync } from "node:fs";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { CapacityMeter, type CapacityTally } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, post, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const TEST_TIMEOUT = 3_600_000;
const AUTHORS = 300;
/** Every third author also reposts a work, so reposts pages are not all empty. */
const REPOSTING_EVERY = 3;
/** The plaza takes 100 posts a day; the setup spreads them over days. */
const POSTS_PER_DAY = 90;
const FOLLOWS = [50, 300] as const;
const NEW_POSTS = [0, 1, 10] as const;

interface Refresh {
  requests: number;
  pages: { works: number; reposts: number };
  capacity: CapacityTally;
  /** Reads Local reported as 0 units, which DynamoDB charges at least 0.5 or 1. */
  floor: number;
}
const report: Record<string, Refresh> = {};
const meter = new CapacityMeter();

/** The app's hashed keys (lib/services/api/feed_keys.dart). */
const userKey = (id: string) => createHash("sha256").update(`user:${id}`).digest("hex").slice(0, 16);
const workKey = (id: string) => createHash("sha256").update(`work:${id}`).digest("hex").slice(0, 16);

interface FeedChanges {
  asOf: string; complete: boolean; blocks: string;
  authors: string[]; reposters: string[]; renamed: string[]; works: string[];
}

/** What the app keeps of a page to tell whether a change touches it. */
interface Snapshot { works: Set<string>; authors: Set<string> }

describe.skipIf(!endpoint)("the following feed reads only the pages that changed (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  let forgetWorks: (ids: Iterable<string>) => void;
  let forgetNames: () => void;
  let noteFeedChanges: (changes: { kind: "repost"; userId: string }[]) => Promise<void>;
  const authors: Actor[] = [];
  const viewers = new Map<number, Actor>();
  const works: string[] = [];
  let clock = 0;
  let nextPoster = 0;
  let label = "other";
  const floors = new Map<string, number>();

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    const { ddb } = await import("../src/lib/dynamo");
    meter.attach(ddb);
    // The minimum DynamoDB charges for a read Local reports as free.
    ddb.middlewareStack.add(
      (next, context) => async (args) => {
        const command = String((context as { commandName?: string }).commandName ?? "");
        const input = (args as { input: Record<string, unknown> }).input;
        const counted = command === "QueryCommand" || command === "GetItemCommand";
        if (counted && input.ReturnConsumedCapacity === undefined) input.ReturnConsumedCapacity = "INDEXES";
        const result = await next(args);
        if (counted) {
          const used = (result.output as { ConsumedCapacity?: { CapacityUnits?: number } }).ConsumedCapacity;
          if (!used?.CapacityUnits) {
            floors.set(label, (floors.get(label) ?? 0) + (input.ConsistentRead ? 1 : 0.5));
          }
        }
        return result;
      },
      { step: "initialize", name: "feedCostFloor" },
    );
    forgetWorks = (await import("../src/lib/listWorkCache")).forgetListedWorks;
    forgetNames = (await import("../src/lib/authorProfiles")).clearAuthorProfileCache;
    noteFeedChanges = (await import("../src/lib/feedChanges")).noteFeedChanges;
    vi.useFakeTimers({ toFake: ["Date"] });
    const start = Date.parse("2027-04-01T20:00:00Z");
    vi.setSystemTime(clock = start);
    for (let i = 0; i < AUTHORS; i++) authors.push(await signIn(plaza, `fcau${String(i).padStart(3, "0")}`));
    for (const count of FOLLOWS) viewers.set(count, await signIn(plaza, `fcvw${count}`));
    for (let i = 0; i < AUTHORS; i++) {
      vi.setSystemTime(clock = start + Math.floor(i / POSTS_PER_DAY) * 86_400_000 + (i % POSTS_PER_DAY) * 1_000);
      const posted = await post(authors[i], { title: `Feed Study ${i}`, privacyStatus: "public" });
      if (posted.register.status !== 201) throw new Error(`post: ${posted.register.text}`);
      works.push(posted.workId);
    }
    // Reposts of another author's work, three seconds apart (30 a minute is
    // the toggles' rate limit).
    for (let i = 0; i < AUTHORS; i += REPOSTING_EVERY) {
      vi.setSystemTime(clock += 3_000);
      expect((await authors[i].post(`/works/${works[(i + 1) % AUTHORS]}/repost`)).status).toBe(200);
    }
    for (const [count, viewer] of viewers) {
      for (let i = 0; i < count; i++) {
        vi.setSystemTime(clock += 3_000);
        expect((await viewer.post(`/users/${authors[i].id}/follow`)).status).toBe(200);
      }
    }
    // The next day, so the scenario posts are each author's second post.
    vi.setSystemTime(clock = start + Math.ceil(AUTHORS / POSTS_PER_DAY) * 86_400_000 + 3_600_000);
    await plaza.drain();
  }, TEST_TIMEOUT);

  afterAll(async () => {
    vi.useRealTimers();
    await plaza?.stop();
    const file = process.env.NIARIM_PLAZA_FEED_COST_REPORT;
    if (file) writeFileSync(file, JSON.stringify(report, null, 2));
  });

  /** Two minutes later, with nothing a Lambda remembers. */
  function later() {
    vi.setSystemTime(clock += 120_000);
    forgetWorks(works);
    forgetNames();
  }

  async function measured<T>(name: string, run: () => Promise<T>): Promise<T> {
    label = name;
    try {
      return await meter.measure(name, run);
    } finally {
      label = "other";
    }
  }

  /**
   * One refresh of [viewer]'s feed of the first [count] authors: every page
   * when [changes] is undefined, else only the pages the changes touch.
   */
  async function readPages(
    viewer: Actor,
    count: number,
    snapshots: { works: Map<string, Snapshot>; reposts: Map<string, Snapshot> },
    changes?: FeedChanges,
  ): Promise<{ works: number; reposts: number }> {
    const changed = changes && {
      authors: new Set(changes.authors), reposters: new Set(changes.reposters),
      renamed: new Set(changes.renamed), works: new Set(changes.works),
    };
    const touches = (key: string, snapshot: Snapshot | undefined, own: "authors" | "reposters") =>
      !changed || !snapshot || changed[own].has(key) || changed.renamed.has(key) ||
      [...snapshot.works].some((w) => changed.works.has(w)) ||
      [...snapshot.authors].some((a) => changed.renamed.has(a));
    const read = { works: 0, reposts: 0 };
    for (const author of authors.slice(0, count)) {
      const key = userKey(author.id);
      if (touches(key, snapshots.works.get(author.id), "authors")) {
        const page = await viewer.get(`/users/${author.id}/works?limit=25&public=true`);
        expect(page.status).toBe(200);
        snapshots.works.set(author.id, {
          works: new Set(page.json.works.map((w: { workId: string }) => workKey(w.workId))),
          authors: new Set(),
        });
        read.works++;
      }
      if (touches(key, snapshots.reposts.get(author.id), "reposters")) {
        const page = await viewer.get(`/users/${author.id}/reposts?limit=25`);
        expect(page.status).toBe(200);
        const items: { work: { workId: string; authorId?: string } }[] = page.json.reposts ?? [];
        snapshots.reposts.set(author.id, {
          works: new Set([...items.map((i) => workKey(i.work.workId)), ...(page.json.hiddenWorkKeys ?? [])]),
          authors: new Set(items.flatMap((i) => (i.work.authorId ? [userKey(i.work.authorId)] : []))),
        });
        read.reposts++;
      }
    }
    return read;
  }

  async function refresh(
    name: string,
    viewer: Actor,
    count: number,
    snapshots: { works: Map<string, Snapshot>; reposts: Map<string, Snapshot> },
    since: string | null | undefined,
  ): Promise<FeedChanges | undefined> {
    later();
    let changes: FeedChanges | undefined;
    let requests = 0;
    let pages = { works: 0, reposts: 0 };
    await measured(name, async () => {
      if (since !== undefined) {
        const reply = await viewer.get(`/me/feed-changes${since ? `?since=${encodeURIComponent(since)}` : ""}`);
        expect(reply.status).toBe(200);
        changes = reply.json;
        requests++;
      }
      const known = !!changes?.complete && !!since;
      pages = await readPages(viewer, count, snapshots, known ? changes : undefined);
      requests += pages.works + pages.reposts;
    });
    report[name] = { requests, pages, capacity: meter.byLabel.get(name) ?? {}, floor: floors.get(name) ?? 0 };
    return changes;
  }

  it("reads the log and the changed pages instead of every followed author's pages", async () => {
    for (const count of FOLLOWS) {
      const viewer = viewers.get(count)!;
      for (const posts of NEW_POSTS) {
        const snapshots = { works: new Map<string, Snapshot>(), reposts: new Map<string, Snapshot>() };
        await refresh(`${count}|${posts}|before`, viewer, count, snapshots, undefined);
        const first = await refresh(`${count}|${posts}|first`, viewer, count, snapshots, null);
        expect(first?.complete).toBe(false);
        later();
        const posters: Actor[] = [];
        for (let i = 0; i < posts; i++) {
          const author = authors[nextPoster++];
          vi.setSystemTime(clock += 5_000);
          const posted = await post(author, { title: `Feed Study new ${nextPoster}`, privacyStatus: "public" });
          expect(posted.register.status, posted.register.text).toBe(201);
          works.push(posted.workId);
          posters.push(author);
        }
        await plaza.drain();
        const changes = await refresh(`${count}|${posts}|after`, viewer, count, snapshots, first!.asOf);
        expect(changes?.complete).toBe(true);
        // Only the authors who posted: their works pages.
        expect(report[`${count}|${posts}|after`].pages).toEqual({ works: posts, reposts: 0 });
        expect(new Set(changes!.authors)).toEqual(new Set(posters.map((a) => userKey(a.id))));
      }
    }
    // A busy log: 500 changes of accounts the viewer does not follow.
    const viewer = viewers.get(300)!;
    const snapshots = { works: new Map<string, Snapshot>(), reposts: new Map<string, Snapshot>() };
    const first = await refresh("300|busy|first", viewer, 300, snapshots, null);
    later();
    await noteFeedChanges(Array.from({ length: 500 }, (_, i) => ({ kind: "repost" as const, userId: `Nbusy${i}` })));
    const changes = await refresh("300|busy|after", viewer, 300, snapshots, first!.asOf);
    expect(changes?.complete).toBe(true);
    expect(report["300|busy|after"].pages).toEqual({ works: 0, reposts: 0 });

    const reads = (name: string) =>
      Object.values(report[name].capacity).reduce((sum, c) => sum + c.read, 0) + report[name].floor;
    for (const count of FOLLOWS) {
      for (const posts of NEW_POSTS) {
        expect(reads(`${count}|${posts}|after`)).toBeLessThan(reads(`${count}|${posts}|before`) / 4);
      }
    }
  }, TEST_TIMEOUT);
});
