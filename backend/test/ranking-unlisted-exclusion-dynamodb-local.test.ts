// Unlisted works are excluded from bookmark rankings (decision A, 2026-12-03):
// period rankings and /ranking/all show public works only. Bookmarks are kept
// and the work returns to the rankings when re-published as public.
// Run with NIARIM_PLAZA_E2E_DYNAMODB=http://127.0.0.1:8701
// (DynamoDB Local on 127.0.0.1:8701) and `npm test -- ranking-unlisted-exclusion`.
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { createServer, type Server } from "node:http";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import {
  getItem, post, putItem, setAttributes, signIn, type Actor,
} from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
// Presence checks make dozens of HTTP calls; allow 120s per test.
vi.setConfig({ testTimeout: 120_000 });

/** JST 2026-09-01 00:00 = 2026-08-31T15:00:00Z. */
const T0 = "2026-08-31T15:00:00Z";

describe.skipIf(!endpoint)("ranking excludes unlisted works (local stack, fake clock)", () => {
  let plaza: LocalPlaza;
  let runStats: () => Promise<void>;
  // Imported once the plaza has set the environment (lib/statsDue loads the
  // DynamoDB client).
  let statsDueMarker: typeof import("../src/lib/statsDue").statsDueMarker;
  let lambdaServer: Server;
  let lambdaPort = 0;
  /** Self-invoke payloads the batch queued (one per extra scan page). */
  const lambdaQueue: Record<string, unknown>[] = [];
  const works = new Map<string, string>(); // name -> workId
  const authors = new Map<string, Actor>();

  const setTime = (iso: string) => vi.setSystemTime(new Date(iso));
  const setPrivacy = (name: string, privacyStatus: "public" | "unlisted" | "private") => {
    const v = plaza.youtube.videos.get(works.get(name)!);
    if (!v) throw new Error(`no fake video for ${name}`);
    v.privacyStatus = privacyStatus;
  };
  const storedPrivacy = async (name: string) =>
    (await getItem(plaza, { pk: `WORK#${works.get(name)}`, sk: "META" }))?.youtubePrivacyStatus;
  const storedBookmarks = async (name: string) =>
    (await getItem(plaza, { pk: `WORK#${works.get(name)}`, sk: "META" }))?.bookmarkCount;
  // The hourly sweep (statsSweep, successor of the daily statsUpdate batch)
  // only refreshes works whose lastFetchedAt is 29+ days old, read through
  // their due markers (lib/statsDue.ts), so make a work stale and due
  // before asking runStats() to re-observe it on YouTube.
  const makeStale = async (name: string) => {
    await setAttributes(plaza, { pk: `WORK#${works.get(name)}`, sk: "META" },
      { lastFetchedAt: "2026-08-01T15:00:00Z" }); // 30 days before T0
    await putItem(plaza, { ...statsDueMarker(works.get(name)!, Date.now() - 1000, Date.now() + 86_400_000) });
  };
  const rankIds = async (period: string) => {
    const r = await plaza.call("GET", `/ranking/${period}`);
    expect(r.status, `/ranking/${period}: ${r.text}`).toBe(200);
    return (r.json.works as any[]).map((w) => w.workId);
  };

  beforeAll(async () => {
    // Local Lambda endpoint for the batch's self-recursion: the production
    // handler invokes itself per scan page; here the payloads are queued
    // and runStats() drains them in order (no AWS involved).
    lambdaServer = createServer((req, res) => {
      const chunks: Buffer[] = [];
      req.on("data", (c: Buffer) => chunks.push(c));
      req.on("end", () => {
        try { lambdaQueue.push(JSON.parse(Buffer.concat(chunks).toString("utf8"))); } catch { /* ignore */ }
        res.writeHead(202, { "content-type": "application/json" });
        res.end("{}");
      });
    });
    await new Promise<void>((resolve) => lambdaServer.listen(0, "127.0.0.1", () => resolve()));
    lambdaPort = (lambdaServer.address() as { port: number }).port;
    process.env.AWS_ENDPOINT_URL_LAMBDA = `http://127.0.0.1:${lambdaPort}`;
    process.env.SELF_FUNCTION_NAME = "local-stats-update";
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    const mod = await import("../src/batch/statsSweep");
    statsDueMarker = (await import("../src/lib/statsDue")).statsDueMarker;
    runStats = async () => {
      await mod.handler();
      while (lambdaQueue.length) await mod.handler(lambdaQueue.shift() as never);
    };
    // Only the clock is faked: the SDK's retry backoff and the local
    // servers keep real timers, so a throttled call under load is retried
    // instead of waiting for a timer that never fires.
    vi.useFakeTimers({ toFake: ["Date"] });
    setTime(T0);
  }, 180_000);
  afterAll(async () => {
    vi.useRealTimers();
    await plaza?.stop();
    await new Promise<void>((resolve) => lambdaServer?.close(() => resolve()));
  });

  it("seeds a public, an unlisted and a public work, bookmarks the first two", async () => {
    for (const name of ["A", "B", "C"]) authors.set(name, await signIn(plaza, `unlist${name}`));
    for (const [name, privacy] of [
      ["A", "public"], ["B", "unlisted"], ["C", "public"],
    ] as const) {
      const posted = await post(authors.get(name)!, { title: `Unlist ${name}`, privacyStatus: privacy });
      expect(posted.register.status, `post ${name}: ${posted.register.text}`).toBe(201);
      works.set(name, posted.workId);
    }
    expect(await storedPrivacy("A")).toBe("public");
    expect(await storedPrivacy("B")).toBe("unlisted");
    const fan = await signIn(plaza, "unlistfan0");
    expect((await fan.post(`/works/${works.get("A")}/bookmark`)).json).toEqual({ bookmarked: true });
    expect((await fan.post(`/works/${works.get("B")}/bookmark`)).json).toEqual({ bookmarked: true });
    expect(await storedBookmarks("B")).toBe(1);
  });

  it("unlisted work B is absent from /ranking/all and the daily ranking", async () => {
    const all = await rankIds("all");
    expect(all).toContain(works.get("A"));
    expect(all).toContain(works.get("C"));
    expect(all).not.toContain(works.get("B"));
    const daily = await rankIds("daily");
    expect(daily).toEqual([works.get("A")]);
    // The bookmark itself is kept while the work is unlisted.
    expect(await storedBookmarks("B")).toBe(1);
  });

  it("re-publishing B as public brings it back with its bookmark", async () => {
    setPrivacy("B", "public");
    await makeStale("B");
    await runStats();
    expect(await storedPrivacy("B")).toBe("public");
    const all = await rankIds("all");
    expect(new Set(all)).toEqual(new Set([works.get("A"), works.get("B"), works.get("C")]));
    const daily = await rankIds("daily");
    expect(new Set(daily)).toEqual(new Set([works.get("A"), works.get("B")]));
    expect(await storedBookmarks("B")).toBe(1);
  });

  it("a video going private on YouTube is NOT observed by the API-key batch (known gap)", async () => {
    // An API key cannot see a private video at all: videos.list returns no
    // item, so stats.privacyStatus is "unknown" and the batch keeps the
    // stored status (statsSweep.ts). The work therefore stays ranked until
    // the author re-publishes or a moderator hides it; the live
    // playback-status preflight on open is what stops the player from
    // hitting an error for such a work.
    setPrivacy("B", "private");
    await makeStale("B");
    await runStats();
    expect(await storedPrivacy("B")).toBe("public");
    const daily = await rankIds("daily");
    expect(daily).toContain(works.get("B"));
    expect(await storedBookmarks("B")).toBe(1);
  });
});
