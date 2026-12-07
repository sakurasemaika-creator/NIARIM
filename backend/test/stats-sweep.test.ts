import { performance } from "node:perf_hooks";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import {
  BatchGetCommand,
  PutCommand,
  QueryCommand,
  ScanCommand,
  TransactWriteCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import type { WorkItem } from "../src/lib/types";
import { FakeDynamo } from "./helpers/fakeDynamo";

const { db, stats, quota, invoke } = vi.hoisted(() => ({
  db: { current: undefined as unknown as { send: (c: unknown) => Promise<unknown> } },
  stats: vi.fn(),
  quota: vi.fn(),
  invoke: vi.fn(),
}));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send: (command: unknown) => db.current.send(command) },
}));
vi.mock("../src/lib/youtube", () => ({ batchGetVideoStats: stats, MAX_VIDEOS_PER_STATS_REQUEST: 49 }));
vi.mock("../src/lib/youtubeQuotaBudget", () => ({ takeYoutubeQuota: quota }));
vi.mock("@aws-sdk/client-lambda", () => ({
  LambdaClient: class { send = invoke; },
  InvokeCommand: class { constructor(public input: unknown) {} },
}));
import {
  forceDeleteDeadlineMs,
  handler,
  runStatsSweep,
  type StatsSweepOptions,
} from "../src/batch/statsSweep";
import {
  countlessRetryMs,
  GONE_RECHECK_MS,
  markerTimeMs,
  refreshDueMs,
  statsDueMarkerFor,
} from "../src/lib/statsDue";
import type { YoutubeVideoStats } from "../src/lib/youtube";
import { DEFAULT_YOUTUBE_STATUS_CANARY_VIDEO_ID as CANARY } from "../src/lib/youtubeStatus";

// Fetched 1 Nov 10:00 in Japan: due 30 Nov 10:00, deleted after 30 Nov 23:00
// (the 30 days end 1 Dec 10:00).
const FETCHED_AT = "2026-11-01T10:00:00+09:00";
const CREATED_MS = Date.parse(FETCHED_AT);
const BEFORE_DUE = new Date("2026-11-30T09:00:00+09:00");
const DUE_NOON = new Date("2026-11-30T12:00:00+09:00");
const BEFORE_DEADLINE = new Date("2026-11-30T22:00:00+09:00");
const PAST_DEADLINE = new Date("2026-11-30T23:30:00+09:00");

let fake: FakeDynamo;

function makeWork(id: string, overrides: Partial<WorkItem> = {}): WorkItem {
  return {
    itemType: "WORK",
    pk: `WORK#${id}`,
    sk: "META",
    workId: id,
    youtubeVideoId: id,
    authorId: "Nauthor",
    youtubeChannelId: "channel",
    title: "Work",
    postedAt: "2026-09-01T00:00:00Z",
    createdAt: "2026-09-01T00:00:00Z",
    youtubeUrl: "",
    thumbnailUrl: "",
    viewCount: 100,
    likeCount: 5,
    commentCount: 2,
    lastFetchedAt: FETCHED_AT,
    bookmarkCount: 4,
    repostCount: 0,
    isNiarimPublished: true,
    youtubePrivacyStatus: "public",
    isShort: false,
    tags: [],
    lockedTags: [],
    gsi2pk: "BOOKMARK_RANKING",
    gsi2sk: 4,
    gsi3pk: "AUTHOR#Nauthor",
    gsi3sk: "2026-09-01T00:00:00Z",
    gsi4pk: "LATEST",
    gsi4sk: "2026-09-01T00:00:00Z",
    gsi3AllPk: "AUTHOR#Nauthor",
    gsi3AllSk: "2026-09-01T00:00:00Z",
    ...overrides,
  } as WorkItem;
}

/** A work as posted, with the marker worksCreate writes. */
function seed(work: WorkItem, markedAtMs = CREATED_MS): WorkItem {
  fake.put(work as unknown as Record<string, unknown>);
  fake.put(statsDueMarkerFor(work, markedAtMs) as unknown as Record<string, unknown>);
  return work;
}

const workOf = (id: string) => fake.get(`WORK#${id}`, "META") as WorkItem & Record<string, unknown>;
const markers = () =>
  [...fake.items.values()].filter((item) => item.pk === "STATS_DUE") as {
    sk: string; workId: string; deadline: number;
  }[];
const markersOf = (id: string) => markers().filter((m) => m.workId === id);
const workWrites = (id: string) =>
  fake.calls.filter((c) => c instanceof UpdateCommand && c.input.Key?.pk === `WORK#${id}`);
const state = () => fake.get("BATCHSTATE#STATS_SWEEP", "STATE") ?? {};

/** The table walk counts as done, so a run settles due markers only. */
function walkedAt(at: Date) {
  fake.put({ pk: "BATCHSTATE#STATS_SWEEP", sk: "STATE", itemType: "BATCH_STATE",
    lastPassCompletedAt: at.toISOString() });
}

const answer = (entries: Record<string, Partial<{ viewCount: number; likeCount: number;
  commentCount: number; privacyStatus: string }>>) =>
  async (ids: string[]) => new Map(ids.filter((id) => entries[id]).map((id) => [id,
    { id, privacyStatus: "public", ...entries[id] }]));

const run = (now: Date, options: StatsSweepOptions = {}) =>
  runStatsSweep({ now, chain: false, ...options });

beforeEach(() => {
  fake = new FakeDynamo();
  db.current = fake;
  stats.mockReset();
  quota.mockReset();
  quota.mockResolvedValue(true);
  invoke.mockReset();
  invoke.mockResolvedValue({});
  process.env.TABLE_NAME = "test-table";
  process.env.YOUTUBE_API_KEY = "test-key";
  process.env.SELF_FUNCTION_NAME = "niarim-stats-sweep";
  process.env.STATS_SWEEP_RETRY_DELAY_MS = "0";
});

afterEach(() => {
  vi.restoreAllMocks();
});

describe("deadlines and markers", () => {
  it("deletes at 23:00 Japan time on the 29th day after the fetch", () => {
    expect(forceDeleteDeadlineMs("2026-11-01T10:00:00+09:00"))
      .toBe(Date.parse("2026-11-30T23:00:00+09:00"));
    // A fetch at midnight still leaves an hour before the 30 days end.
    expect(forceDeleteDeadlineMs("2026-11-01T00:00:00+09:00"))
      .toBe(Date.parse("2026-11-30T23:00:00+09:00"));
    expect(forceDeleteDeadlineMs(undefined)).toBe(0);
    expect(forceDeleteDeadlineMs("not a time")).toBe(0);
  });

  it("refreshes after 29 days, and at least 6 hours before the deadline", () => {
    expect(refreshDueMs(makeWork("a"))).toBe(Date.parse("2026-11-30T10:00:00+09:00"));
    // Fetched late in a Japanese day: 29 days end after the deadline.
    expect(refreshDueMs(makeWork("a", { lastFetchedAt: "2026-11-01T23:30:00+09:00" })))
      .toBe(Date.parse("2026-11-30T17:00:00+09:00"));
    expect(refreshDueMs(makeWork("a", { lastFetchedAt: "" }))).toBe(0);
  });

  it("puts a marker at the refresh time with the deadline of the stored counts", () => {
    const marker = statsDueMarkerFor(makeWork("abc"), CREATED_MS);
    expect(marker).toEqual({
      pk: "STATS_DUE",
      sk: `${new Date(Date.parse("2026-11-30T10:00:00+09:00")).toISOString()}#abc`,
      itemType: "STATS_DUE",
      workId: "abc",
      deadline: Date.parse("2026-11-30T23:00:00+09:00"),
    });
    // No GSI attribute: a marker never writes to an index.
    expect(Object.keys(marker).some((key) => key.startsWith("gsi"))).toBe(false);
  });

  it("tries a work without counts once a week, each work at its own time", () => {
    const countless = makeWork("abc", { viewCount: undefined, likeCount: undefined,
      commentCount: undefined });
    const now = DUE_NOON.getTime();
    const marker = statsDueMarkerFor(countless, now);
    const at = Date.parse(marker.sk.split("#")[0]);
    expect(at).toBeGreaterThan(now);
    expect(at).toBeLessThanOrEqual(now + 7 * 86_400_000);
    expect(countlessRetryMs("abc", at)).toBe(at + 7 * 86_400_000);
    expect(marker.deadline).toBe(now + 28 * 86_400_000);
    const spread = new Set(Array.from({ length: 50 }, (_, i) =>
      Math.floor((countlessRetryMs(`w${i}`, now) - now) / 3_600_000)));
    expect(spread.size).toBeGreaterThan(30);
  });

  it("looks again 25 hours after a first gone answer for a work off the plaza, then every 25 hours", () => {
    const stamp = DUE_NOON.toISOString();
    const offPlaza = makeWork("abc", { isNiarimPublished: false, viewCount: undefined,
      likeCount: undefined, commentCount: undefined, gsi2pk: undefined, gsi2sk: undefined,
      gsi3pk: undefined, gsi3sk: undefined, gsi4pk: undefined, gsi4sk: undefined,
      youtubeGoneAt: stamp });
    const now = DUE_NOON.getTime();
    expect(GONE_RECHECK_MS).toBe(25 * 3_600_000);
    expect(markerTimeMs(offPlaza, now)).toBe(now + GONE_RECHECK_MS);
    // A look that settled nothing: the next one.
    expect(markerTimeMs(offPlaza, now + GONE_RECHECK_MS)).toBe(now + 2 * GONE_RECHECK_MS);
    // A refresh due earlier still comes first.
    const counted = { ...offPlaza, viewCount: 1, lastFetchedAt: "2026-11-02T00:00:00+09:00" };
    expect(markerTimeMs(counted, now)).toBe(refreshDueMs(counted));
    // The daily check's works keep their own schedule.
    for (const listed of [makeWork("abc", { youtubeGoneAt: stamp }),
      { ...offPlaza, gsi6pk: "YOUTUBE_HIDDEN" }, { ...offPlaza, gsi6pk: "SCHEDULED" }]) {
      expect(markerTimeMs(listed, now)).toBe(markerTimeMs({ ...listed, youtubeGoneAt: undefined }, now));
    }
  });
});

describe("due works", () => {
  beforeEach(() => walkedAt(DUE_NOON));

  it("reads only due markers: nothing before the refresh time", async () => {
    seed(makeWork("abc"));
    const summary = await run(BEFORE_DUE);
    expect(summary.dueMarkers).toBe(0);
    expect(stats).not.toHaveBeenCalled();
    expect(fake.calls.some((c) => c instanceof ScanCommand)).toBe(false);
    expect(fake.calls.some((c) => c instanceof BatchGetCommand)).toBe(false);
  });

  it("refreshes the counts and the fetch time, and moves the marker", async () => {
    seed(makeWork("abc"));
    stats.mockImplementation(answer({ abc: { viewCount: 42, likeCount: 9, commentCount: 4 } }));
    const summary = await run(DUE_NOON);
    expect(summary).toMatchObject({ dueMarkers: 1, refreshed: 1, youtubeCalls: 1 });
    expect(workOf("abc")).toMatchObject({ viewCount: 42, likeCount: 9, commentCount: 4,
      lastFetchedAt: DUE_NOON.toISOString() });
    expect(markersOf("abc")).toEqual([
      expect.objectContaining(statsDueMarkerFor(workOf("abc"), DUE_NOON.getTime())),
    ]);
    // The next refresh is 29 days later.
    expect(Date.parse(markersOf("abc")[0].sk.split("#")[0]))
      .toBe(DUE_NOON.getTime() + 29 * 86_400_000);
    expect(quota).toHaveBeenCalledWith("system", 1, DUE_NOON);
  });

  it("removes a stored count YouTube no longer returns instead of keeping it under the new time", async () => {
    seed(makeWork("abc"));
    stats.mockImplementation(answer({ abc: { likeCount: 9, commentCount: 4 } }));
    await run(DUE_NOON);
    const work = workOf("abc");
    expect(work.viewCount).toBeUndefined();
    expect(work).toMatchObject({ likeCount: 9, commentCount: 4,
      lastFetchedAt: DUE_NOON.toISOString() });
  });

  it("refreshes rather than deletes when the refresh succeeds past the deadline", async () => {
    seed(makeWork("abc"));
    stats.mockImplementation(answer({ abc: { viewCount: 42, likeCount: 9, commentCount: 4 } }));
    await run(PAST_DEADLINE);
    expect(workOf("abc")).toMatchObject({ viewCount: 42, likeCount: 9, commentCount: 4 });
  });

  it("moves on without fetching a work refreshed since the marker was made", async () => {
    seed(makeWork("abc"));
    // Opened in the app the day before: refreshed then.
    fake.put({ ...workOf("abc"), lastFetchedAt: "2026-11-29T12:00:00+09:00" });
    const summary = await run(DUE_NOON);
    expect(summary).toMatchObject({ rescheduled: 1, youtubeCalls: 0 });
    expect(stats).not.toHaveBeenCalled();
    expect(workWrites("abc")).toHaveLength(0);
    expect(markersOf("abc").map((m) => m.sk))
      .toEqual([`${new Date(Date.parse("2026-12-28T12:00:00+09:00")).toISOString()}#abc`]);
  });

  it("keeps counts and their time when YouTube returns none before the deadline", async () => {
    seed(makeWork("abc"));
    stats.mockImplementation(answer({ abc: { privacyStatus: "unknown" } }));
    const before = markersOf("abc");
    const summary = await run(BEFORE_DEADLINE);
    expect(summary.waiting).toBe(1);
    expect(workWrites("abc")).toHaveLength(0);
    // The marker stays due, so the next hourly run asks again.
    expect(markersOf("abc")).toEqual(before);
  });

  it("retries a failed fetch and keeps everything before the deadline", async () => {
    seed(makeWork("abc"));
    stats.mockRejectedValue(new Error("YouTube did not answer"));
    const summary = await run(BEFORE_DEADLINE);
    expect(stats).toHaveBeenCalledTimes(3);
    expect(summary).toMatchObject({ fetchFailed: true, youtubeCalls: 3 });
    expect(workWrites("abc")).toHaveLength(0);
    expect(workOf("abc").likeCount).toBe(5);
  });

  it("deletes counts past the deadline when fetching keeps failing", async () => {
    seed(makeWork("abc"));
    stats.mockRejectedValue(new Error("YouTube did not answer"));
    const summary = await run(PAST_DEADLINE);
    expect(summary.expired).toBe(1);
    const work = workOf("abc");
    expect([work.viewCount, work.likeCount, work.commentCount]).toEqual([undefined, undefined, undefined]);
    // The time stays: the next try is the weekly one.
    expect(work.lastFetchedAt).toBe(FETCHED_AT);
    const at = Date.parse(markersOf("abc")[0].sk.split("#")[0]);
    expect(at).toBeGreaterThan(PAST_DEADLINE.getTime());
    expect(at).toBeLessThanOrEqual(PAST_DEADLINE.getTime() + 7 * 86_400_000);
  });

  it("deletes counts past the deadline when the video cannot be seen", async () => {
    seed(makeWork("abc"));
    stats.mockImplementation(answer({ abc: { privacyStatus: "unknown" } }));
    await run(PAST_DEADLINE);
    expect(workOf("abc").likeCount).toBeUndefined();
  });

  it("stops fetching when the day's YouTube budget is used up but still deletes what has run out", async () => {
    quota.mockResolvedValue(false);
    // Fetched the day before: their deadline (29 Nov 23:00) has passed.
    for (let i = 0; i < 50; i++) {
      seed(makeWork(`a${String(i).padStart(2, "0")}`, { lastFetchedAt: "2026-10-31T09:00:00+09:00" }));
    }
    seed(makeWork("old", { lastFetchedAt: "2026-10-31T11:00:00+09:00" }));
    // Due after the first page, with its deadline ahead: once fetching has
    // stopped, it is not even read.
    seed(makeWork("young"));
    const summary = await run(DUE_NOON);
    expect(summary).toMatchObject({ quotaStopped: true, expired: 51, youtubeCalls: 0,
      skippedWhileStopped: 1 });
    expect(stats).not.toHaveBeenCalled();
    expect(workOf("a00").likeCount).toBeUndefined();
    expect(workOf("old").likeCount).toBeUndefined();
    expect(workOf("young").likeCount).toBe(5);
    const read = fake.calls.filter((c) => c instanceof BatchGetCommand)
      .flatMap((c) => (Object.values(c.input.RequestItems!)[0].Keys as { pk: string }[]).map((k) => k.pk));
    expect(read).not.toContain("WORK#young");
  });

  it("asks YouTube about at most 49 videos a call (its status call also carries the reference video)", async () => {
    for (let i = 0; i < 120; i++) seed(makeWork(`w${String(i).padStart(3, "0")}`));
    stats.mockImplementation(async (ids: string[]) =>
      new Map(ids.map((id) => [id, { id, privacyStatus: "public", likeCount: 1, commentCount: 1 }])));
    const summary = await run(DUE_NOON);
    expect(summary.refreshed).toBe(120);
    expect(stats.mock.calls.map(([ids]) => ids.length)).toEqual([49, 49, 22]);
    expect(markers().every((m) => Date.parse(m.sk.split("#")[0]) > DUE_NOON.getTime())).toBe(true);
  });

  it("tries a work without counts again next week, not every hour", async () => {
    seed(makeWork("abc", { viewCount: undefined, likeCount: undefined, commentCount: undefined }));
    stats.mockImplementation(answer({ abc: { privacyStatus: "unknown" } }));
    const summary = await run(DUE_NOON);
    expect(summary.countless).toBe(1);
    expect(workWrites("abc")).toHaveLength(0);
    const at = Date.parse(markersOf("abc")[0].sk.split("#")[0]);
    expect(at).toBeGreaterThan(DUE_NOON.getTime());
    stats.mockClear();
    await run(new Date(DUE_NOON.getTime() + 3_600_000));
    expect(stats).not.toHaveBeenCalled();
  });

  it("deletes the marker of a work that is gone or replaced by a tombstone", async () => {
    seed(makeWork("gone"));
    fake.items.delete(`WORK#gone\u0000META`);
    seed(makeWork("tomb"));
    fake.put({ pk: "WORK#tomb", sk: "META", itemType: "WORK_TOMBSTONE", workId: "tomb" });
    const summary = await run(DUE_NOON);
    expect(summary.orphanMarkers).toBe(2);
    expect(markers()).toEqual([]);
    expect(stats).not.toHaveBeenCalled();
  });

  it("keeps one marker when a work has two", async () => {
    seed(makeWork("abc"));
    seed(makeWork("abc"), CREATED_MS - 86_400_000 * 3);
    fake.put({ ...statsDueMarkerFor(makeWork("abc"), CREATED_MS), sk: "2026-11-30T00:00:00.000Z#abc" });
    stats.mockImplementation(answer({ abc: { likeCount: 1, commentCount: 1 } }));
    const summary = await run(DUE_NOON);
    expect(summary.refreshed).toBe(1);
    expect(markersOf("abc")).toHaveLength(1);
  });
});

describe("scheduled releases and privacy", () => {
  beforeEach(() => walkedAt(DUE_NOON));

  it("never fetches or changes a work pending a scheduled release", async () => {
    seed(makeWork("abc", { youtubePrivacyStatus: "private", gsi6pk: "SCHEDULED",
      gsi6sk: "2027-01-01T00:00:00Z", scheduledPublishAt: "2027-01-01T00:00:00Z",
      gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined, gsi3sk: undefined,
      gsi4pk: undefined, gsi4sk: undefined }));
    const before = workOf("abc");
    await run(BEFORE_DEADLINE);
    expect(stats).not.toHaveBeenCalled();
    expect(workOf("abc")).toEqual(before);
  });

  it("still deletes counts of a scheduled work past the deadline (and nothing else)", async () => {
    seed(makeWork("abc", { youtubePrivacyStatus: "private", gsi6pk: "SCHEDULED",
      gsi6sk: "2027-01-01T00:00:00Z", scheduledPublishAt: "2027-01-01T00:00:00Z",
      gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined, gsi3sk: undefined,
      gsi4pk: undefined, gsi4sk: undefined }));
    const before = workOf("abc");
    await run(PAST_DEADLINE);
    expect(stats).not.toHaveBeenCalled();
    const { viewCount: _v, likeCount: _l, commentCount: _c, ...rest } = before;
    expect(workOf("abc")).toEqual(rest);
  });

  it("keeps public and unlisted alike: follows the video between them without touching indexes", async () => {
    seed(makeWork("abc"));
    stats.mockImplementation(answer({ abc: { privacyStatus: "unlisted", likeCount: 1 } }));
    await run(DUE_NOON);
    expect(workOf("abc")).toMatchObject({ youtubePrivacyStatus: "unlisted", gsi2pk: "BOOKMARK_RANKING",
      gsi4pk: "LATEST" });
    const update = (workWrites("abc")[0] as UpdateCommand).input;
    expect(update.UpdateExpression).not.toMatch(/gsi/);
  });

  it("marks a work it changes to unlisted (out of the rankings) before writing it", async () => {
    seed(makeWork("abc"));
    stats.mockImplementation(answer({ abc: { privacyStatus: "unlisted", likeCount: 1 } }));
    await run(DUE_NOON);
    const writes: unknown[] = fake.calls.filter((c) => c instanceof PutCommand || c instanceof UpdateCommand);
    const mark = writes.findIndex((c) => c instanceof PutCommand &&
      String(c.input.Item?.pk).startsWith("RECENT_HIDES#"));
    expect(mark).toBeGreaterThanOrEqual(0);
    expect((writes[mark] as PutCommand).input.Item).toMatchObject({
      pk: "RECENT_HIDES#2026-11-30T03:00:00.000Z", sk: "WORK#abc" });
    expect(mark).toBeLessThan(writes.indexOf(workWrites("abc")[0]));
  });

  it.each([
    ["stays public", "public", "public"],
    ["becomes public again", "unlisted", "public"],
    ["stays unlisted", "unlisted", "unlisted"],
  ])("writes no mark when the work %s", async (_label, stored, observed) => {
    seed(makeWork("abc", { youtubePrivacyStatus: stored } as Partial<WorkItem>));
    stats.mockImplementation(answer({ abc: { privacyStatus: observed, likeCount: 1 } }));
    await run(DUE_NOON);
    expect(workOf("abc")).toMatchObject({ youtubePrivacyStatus: observed, likeCount: 1 });
    expect([...fake.items.values()].some((item) => String(item.pk).startsWith("RECENT_HIDES#")))
      .toBe(false);
  });

  it("leaves the work and its marker as they were when the mark cannot be written", async () => {
    seed(makeWork("abc"));
    const marker = markersOf("abc")[0].sk;
    stats.mockImplementation(answer({ abc: { privacyStatus: "unlisted", likeCount: 1 } }));
    db.current = {
      send: async (command: unknown) => {
        if (command instanceof PutCommand && String(command.input.Item?.pk).startsWith("RECENT_HIDES#")) {
          throw new Error("throttled");
        }
        return fake.send(command);
      },
    };
    await expect(run(DUE_NOON)).rejects.toThrow("throttled");
    expect(workOf("abc")).toMatchObject({ youtubePrivacyStatus: "public", likeCount: 5,
      lastFetchedAt: FETCHED_AT });
    expect(markersOf("abc").map((m) => m.sk)).toEqual([marker]);
    // The next run writes the mark and the change.
    db.current = fake;
    await run(DUE_NOON);
    expect(workOf("abc")).toMatchObject({ youtubePrivacyStatus: "unlisted", likeCount: 1 });
    expect(fake.get("RECENT_HIDES#2026-11-30T03:00:00.000Z", "WORK#abc")).toBeDefined();
  });

  it.each([
    ["stored private", { youtubePrivacyStatus: "private" }],
    ["hidden for YouTube", { youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_HIDDEN",
      gsi6sk: "2026-11-01T00:00:00Z" }],
  ])("never flips a %s work to public", async (_label, overrides) => {
    seed(makeWork("abc", { ...overrides, gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined,
      gsi3sk: undefined, gsi4pk: undefined, gsi4sk: undefined } as Partial<WorkItem>));
    stats.mockImplementation(answer({ abc: { privacyStatus: "public", likeCount: 7 } }));
    await run(DUE_NOON);
    expect(workOf("abc")).toMatchObject({ youtubePrivacyStatus: "private", likeCount: 7 });
    expect(workOf("abc").gsi4pk).toBeUndefined();
  });

  it("does not flip privacy over a status check that hid the work meanwhile", async () => {
    seed(makeWork("abc"));
    stats.mockImplementation(async (ids: string[]) => {
      // The daily status check hides the work while the sweep is fetching.
      const work = workOf("abc");
      fake.put({ ...work, youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_HIDDEN",
        gsi6sk: DUE_NOON.toISOString(), gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined,
        gsi3sk: undefined, gsi4pk: undefined, gsi4sk: undefined });
      return answer({ abc: { privacyStatus: "unlisted", likeCount: 3 } })(ids);
    });
    const summary = await run(DUE_NOON);
    expect(summary.conflicts).toBe(1);
    expect(workOf("abc")).toMatchObject({ youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_HIDDEN",
      likeCount: 3 });
    expect(workOf("abc").gsi4pk).toBeUndefined();
  });

  it("writes nothing over a work that became a tombstone meanwhile", async () => {
    seed(makeWork("abc"));
    stats.mockImplementation(async (ids: string[]) => {
      fake.put({ pk: "WORK#abc", sk: "META", itemType: "WORK_TOMBSTONE", workId: "abc" });
      return answer({ abc: { likeCount: 3 } })(ids);
    });
    await run(DUE_NOON);
    expect(workOf("abc")).toEqual({ pk: "WORK#abc", sk: "META", itemType: "WORK_TOMBSTONE",
      workId: "abc" });
    expect(markers()).toEqual([]);
  });
});

describe("table walk", () => {
  const hiddenKeys = { gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined, gsi3sk: undefined,
    gsi4pk: undefined, gsi4sk: undefined };

  it("gives every work a marker and restores missing public keys of visible works only", async () => {
    // Works from before the markers: none has one.
    const put = (w: WorkItem) => fake.put(w as unknown as Record<string, unknown>);
    put(makeWork("fresh", { lastFetchedAt: "2026-11-20T10:00:00+09:00" }));
    put(makeWork("lost", { ...hiddenKeys, lastFetchedAt: "2026-11-20T10:00:00+09:00" }));
    put(makeWork("unlisted", { ...hiddenKeys, youtubePrivacyStatus: "unlisted",
      lastFetchedAt: "2026-11-20T10:00:00+09:00" }));
    put(makeWork("off", { ...hiddenKeys, isNiarimPublished: false }));
    put(makeWork("private", { ...hiddenKeys, youtubePrivacyStatus: "private" }));
    put(makeWork("ythidden", { ...hiddenKeys, youtubePrivacyStatus: "private",
      gsi6pk: "YOUTUBE_HIDDEN", gsi6sk: "2026-11-01T00:00:00Z" }));
    put(makeWork("scheduled", { ...hiddenKeys, youtubePrivacyStatus: "private",
      gsi6pk: "SCHEDULED", gsi6sk: "2027-01-01T00:00:00Z", scheduledPublishAt: "2027-01-01T00:00:00Z" }));
    // A visible work with keys left over is not changed: no key is removed.
    put(makeWork("odd", { isNiarimPublished: false }));
    fake.put({ pk: "USER#x", sk: "META", itemType: "USER" });
    stats.mockImplementation(async (ids: string[]) =>
      new Map(ids.map((id) => [id, { id, privacyStatus: "public", likeCount: 1, commentCount: 1 }])));
    const summary = await run(DUE_NOON);
    expect(summary).toMatchObject({ passWorks: 8, passMarkers: 8, indexesAdded: 2, passCompleted: true });
    for (const id of ["fresh", "lost", "unlisted", "off", "private", "ythidden", "scheduled", "odd"]) {
      expect(markersOf(id), id).toHaveLength(1);
    }
    expect(workOf("lost")).toMatchObject({ gsi2pk: "BOOKMARK_RANKING", gsi2sk: 4,
      gsi3pk: "AUTHOR#Nauthor", gsi3sk: "2026-09-01T00:00:00Z", gsi4pk: "LATEST",
      gsi4sk: "2026-09-01T00:00:00Z" });
    expect(workOf("unlisted").gsi4pk).toBe("LATEST");
    for (const id of ["off", "private", "ythidden", "scheduled"]) {
      expect(workOf(id).gsi2pk, id).toBeUndefined();
      expect(workOf(id).gsi4pk, id).toBeUndefined();
    }
    expect(workOf("odd").gsi4pk).toBe("LATEST");
    expect(state()).toMatchObject({ lastPassCompletedAt: DUE_NOON.toISOString() });
    expect(state().passCursor).toBeUndefined();
    expect(state().leaseUntil).toBeUndefined();
    // Works already due are settled in the same run.
    for (const id of ["off", "private", "ythidden", "odd"]) {
      expect(Date.parse(markersOf(id)[0].sk.split("#")[0]), id).toBeGreaterThan(DUE_NOON.getTime());
    }
    // Not fetched before its release: its counts wait for the deadline.
    expect(workOf("scheduled").likeCount).toBe(5);
    expect(Date.parse(markersOf("scheduled")[0].sk.split("#")[0])).toBeLessThan(DUE_NOON.getTime());
  });

  it("does not restore keys from a bookmark count that changed meanwhile", async () => {
    fake.put(makeWork("lost", { ...hiddenKeys, lastFetchedAt: "2026-11-20T10:00:00+09:00" }) as never);
    const original = fake.send;
    fake.send = async (command: unknown) => {
      if (command instanceof UpdateCommand && command.input.Key?.pk === "WORK#lost") {
        fake.put({ ...workOf("lost"), bookmarkCount: 5 });
      }
      return original(command);
    };
    const summary = await run(DUE_NOON);
    expect(summary.indexesAdded).toBe(0);
    expect(workOf("lost").gsi2pk).toBeUndefined();
  });

  it("walks the table again only after 28 days", async () => {
    seed(makeWork("abc", { lastFetchedAt: "2026-11-20T10:00:00+09:00" }));
    await run(DUE_NOON);
    expect(fake.calls.filter((c) => c instanceof ScanCommand)).toHaveLength(1);
    await run(new Date(DUE_NOON.getTime() + 27 * 86_400_000));
    expect(fake.calls.filter((c) => c instanceof ScanCommand)).toHaveLength(1);
    await run(new Date(DUE_NOON.getTime() + 28 * 86_400_000));
    expect(fake.calls.filter((c) => c instanceof ScanCommand)).toHaveLength(2);
  });

  it("goes on from where a run stopped", async () => {
    for (let i = 0; i < 250; i++) {
      fake.put(makeWork(`w${String(i).padStart(3, "0")}`,
        { lastFetchedAt: "2026-11-20T10:00:00+09:00" }) as never);
    }
    // Each page of the walk takes 50 seconds of the run's time.
    let clock = 0;
    vi.spyOn(performance, "now").mockImplementation(() => clock);
    const original = fake.send;
    fake.send = async (command: unknown) => {
      if (command instanceof ScanCommand) clock += 50_000;
      return original(command);
    };
    const first = await run(DUE_NOON, { budgetMs: 90_000 });
    // Two pages of 100 items (the first holds the sweep's own state item).
    expect(first).toMatchObject({ passCompleted: false, passMarkers: 199 });
    expect(state().passCursor).toBeDefined();
    expect(state().passStartedAt).toBe(DUE_NOON.toISOString());
    const later = new Date(DUE_NOON.getTime() + 3_600_000);
    const second = await run(later, { budgetMs: 90_000 });
    expect(second).toMatchObject({ passCompleted: true, passMarkers: 51 });
    expect(markers()).toHaveLength(250);
    // The 28 days count from when the walk started.
    expect(state()).toMatchObject({ lastPassCompletedAt: DUE_NOON.toISOString() });
  });
});

describe("runs", () => {
  it("does nothing while another run holds the lease", async () => {
    walkedAt(DUE_NOON);
    seed(makeWork("abc"));
    fake.put({ ...state(), leaseUntil: DUE_NOON.getTime() + 60_000, leaseOwner: "other" });
    const summary = await run(DUE_NOON);
    expect(summary.leaseBusy).toBe(true);
    expect(fake.calls.some((c) => c instanceof QueryCommand)).toBe(false);
    expect(stats).not.toHaveBeenCalled();
    // A lease left by a run that died runs out.
    const later = await run(new Date(DUE_NOON.getTime() + 120_000));
    expect(later.refreshed + later.waiting).toBe(1);
  });

  it("starts the next run when work is left, up to 12 in a row", async () => {
    for (let i = 0; i < 3; i++) seed(makeWork(`w${i}`));
    const summary = await runStatsSweep({ now: DUE_NOON, budgetMs: 0 });
    expect(summary).toMatchObject({ backlog: true, chained: true });
    expect(invoke).toHaveBeenCalledTimes(1);
    expect(JSON.parse(Buffer.from(invoke.mock.calls[0][0].input.Payload).toString()))
      .toEqual({ chainLink: 1 });
    invoke.mockClear();
    const last = await runStatsSweep({ now: DUE_NOON, budgetMs: 0, chainLink: 12 });
    expect(last).toMatchObject({ backlog: true, chained: false });
    expect(invoke).not.toHaveBeenCalled();
  });

  it("does not start another run when nothing is left", async () => {
    walkedAt(DUE_NOON);
    seed(makeWork("abc"));
    stats.mockImplementation(answer({ abc: { likeCount: 1 } }));
    const summary = await runStatsSweep({ now: DUE_NOON });
    expect(summary).toMatchObject({ backlog: false, chained: false });
    expect(invoke).not.toHaveBeenCalled();
  });

  it("runs as a Lambda with the scheduled event and its context", async () => {
    walkedAt(new Date());
    seed(makeWork("abc"), Date.now() - 40 * 86_400_000);
    stats.mockImplementation(answer({ abc: { likeCount: 1 } }));
    const log = vi.spyOn(console, "log").mockImplementation(() => {});
    const summary = await handler({ "detail-type": "Scheduled Event" } as never,
      { getRemainingTimeInMillis: () => 300_000 });
    expect(summary).toMatchObject({ chainLink: 0, refreshed: 1 });
    expect(JSON.parse(log.mock.calls[0][0] as string).statsSweep.refreshed).toBe(1);
    const chained = await handler({ chainLink: 3 }, { getRemainingTimeInMillis: () => 300_000 });
    expect(chained.chainLink).toBe(3);
    expect((await handler()).chainLink).toBe(0);
  });

  it("keeps every work's public keys present exactly when it is visible", async () => {
    const states: Partial<WorkItem>[] = [
      {}, { youtubePrivacyStatus: "unlisted" }, { isNiarimPublished: false },
      { youtubePrivacyStatus: "private" },
    ];
    for (const [i, s] of states.entries()) {
      const visible = (s.isNiarimPublished ?? true) && s.youtubePrivacyStatus !== "private";
      seed(makeWork(`w${i}`, { ...s, ...(visible ? {} : { gsi2pk: undefined, gsi2sk: undefined,
        gsi3pk: undefined, gsi3sk: undefined, gsi4pk: undefined, gsi4sk: undefined }) }));
    }
    stats.mockImplementation(async (ids: string[]) => new Map(ids.map((id, i) =>
      [id, { id, privacyStatus: i % 2 ? "unlisted" : "public", likeCount: 2 }])));
    await run(DUE_NOON);
    await run(PAST_DEADLINE);
    for (const [i] of states.entries()) {
      const work = workOf(`w${i}`);
      const visible = work.isNiarimPublished && !["private", "deleted"].includes(work.youtubePrivacyStatus);
      for (const key of ["gsi2pk", "gsi2sk", "gsi3pk", "gsi3sk", "gsi4pk", "gsi4sk"]) {
        expect(work[key] !== undefined, `w${i} ${key}`).toBe(visible);
      }
    }
  });
});

describe("works off the plaza whose video was deleted on YouTube", () => {
  const HOUR = 3_600_000;
  /** oEmbed's answer per video (200 when not set); the reference video answers 200. */
  const oembed = new Map<string, number>();
  let oembedDown = false;
  let oembedAsked: string[] = [];
  const id = (n: number) => `g${String(n).padStart(10, "0")}`;
  const at = (marker: { sk: string }) => Date.parse(marker.sk.split("#")[0]);
  const withoutUndefined = (work: WorkItem): WorkItem => {
    for (const [key, value] of Object.entries(work)) {
      if (value === undefined) delete (work as unknown as Record<string, unknown>)[key];
    }
    return work;
  };
  const offList = { gsi2pk: undefined, gsi2sk: undefined, gsi3pk: undefined, gsi3sk: undefined,
    gsi4pk: undefined, gsi4sk: undefined };
  /** A work the owner made private in the app: on no list and not in GSI6. */
  const offPlaza = (n: number, overrides: Partial<WorkItem> = {}) =>
    seed(withoutUndefined(makeWork(id(n), { isNiarimPublished: false, ...offList, ...overrides })));
  /**
   * videos.list as the API key sees it: the videos in [listed], and the
   * others missing (from an answer with the reference video unless [untrusted]).
   */
  const listAnswer = (listed: Record<string, Partial<YoutubeVideoStats>>, untrusted = false) =>
    async (ids: string[]) => new Map(ids.map((v) => [v, listed[v]
      ? { id: v, privacyStatus: "public", ...listed[v] }
      : { id: v, privacyStatus: "unknown", ...(untrusted ? {} : { missingFromTrustedAnswer: true }) }]));

  beforeEach(() => {
    walkedAt(DUE_NOON);
    oembed.clear();
    oembedDown = false;
    oembedAsked = [];
    vi.stubGlobal("fetch", vi.fn(async (input: unknown) => {
      const url = new URL(String(input));
      expect(url.hostname).toBe("www.youtube.com");
      const video = new URL(url.searchParams.get("url") ?? "").searchParams.get("v") ?? "";
      oembedAsked.push(video);
      if (oembedDown) return new Response("Service Unavailable", { status: 503 });
      return new Response("", { status: video === CANARY ? 200 : oembed.get(video) ?? 200 });
    }));
  });
  afterEach(() => vi.unstubAllGlobals());

  it("stamps the first gone answer, looks again 25 hours later and then leaves only the tombstone", async () => {
    offPlaza(1);
    fake.put({ pk: `WORK#${id(1)}`, sk: "DETAIL", itemType: "WORK_DETAIL", workId: id(1) });
    // On the plaza: the daily status check's.
    seed(makeWork(id(2)));
    oembed.set(id(1), 404);
    oembed.set(id(2), 404);
    stats.mockImplementation(listAnswer({}));

    const first = await run(DUE_NOON);
    expect(first).toMatchObject({ goneAsked: 1, goneMarked: 1, removedWorks: 0, waiting: 2,
      youtubeCalls: 1 });
    expect(oembedAsked).toEqual([CANARY, id(1)]);
    expect(workOf(id(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: DUE_NOON.toISOString(),
      likeCount: 5 });
    expect(workOf(id(2)).youtubeGoneAt).toBeUndefined();

    // Later the same day: less than 24 hours after the first answer.
    const evening = await run(PAST_DEADLINE);
    expect(evening).toMatchObject({ goneMarked: 0, removedWorks: 0, expired: 2 });
    expect(workOf(id(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: DUE_NOON.toISOString() });
    // The next look comes 25 hours after the first answer, not next week.
    expect(markersOf(id(1)).map(at)).toEqual([DUE_NOON.getTime() + 25 * HOUR]);

    const next = new Date(DUE_NOON.getTime() + 25 * HOUR);
    const second = await run(next);
    expect(second).toMatchObject({ removedWorks: 1 });
    expect(workOf(id(1))).toEqual({ pk: `WORK#${id(1)}`, sk: "META", itemType: "WORK_TOMBSTONE",
      workId: id(1) });
    expect(fake.get(`WORK#${id(1)}`, "DETAIL")).toBeUndefined();
    expect(markersOf(id(1))).toEqual([]);
    // Marked for the lists' strong re-reads before it was replaced (recentHides.ts).
    expect(fake.get("RECENT_HIDES#2026-12-01T04:00:00.000Z", `WORK#${id(1)}`)).toBeDefined();
    const writes = fake.calls.filter((c) => c instanceof PutCommand || c instanceof UpdateCommand ||
      c instanceof TransactWriteCommand);
    const mark = writes.findIndex((c) => c instanceof PutCommand &&
      String(c.input.Item?.pk).startsWith("RECENT_HIDES#2026-12-01"));
    expect(mark).toBeGreaterThanOrEqual(0);
    expect(mark).toBeLessThan(writes.findIndex((c) => c instanceof TransactWriteCommand));
    expect(workOf(id(2))).toMatchObject({ itemType: "WORK" });
    expect(workOf(id(2)).youtubeGoneAt).toBeUndefined();
    // Later runs find nothing of it.
    expect((await run(new Date(next.getTime() + 30 * 86_400_000))).removedWorks).toBe(0);
  });

  it("drops the stamp when the video turns out to exist, and goes back to the counts' schedule", async () => {
    const stamp = new Date(DUE_NOON.getTime() - 25 * HOUR).toISOString();
    offPlaza(1, { youtubeGoneAt: stamp });
    offPlaza(2, { youtubeGoneAt: stamp });
    offPlaza(3, { youtubeGoneAt: stamp });
    // Listed again on YouTube; private there (oEmbed 401); unlisted with embedding off (403).
    oembed.set(id(2), 401);
    oembed.set(id(3), 403);
    stats.mockImplementation(listAnswer({ [id(1)]: { privacyStatus: "unlisted", likeCount: 8 } }));
    const summary = await run(DUE_NOON);
    expect(summary).toMatchObject({ goneAsked: 2, goneCleared: 3, goneMarked: 0, removedWorks: 0,
      refreshed: 1, waiting: 2 });
    for (const n of [1, 2, 3]) {
      expect(workOf(id(n)).itemType).toBe("WORK");
      expect(workOf(id(n)).youtubeGoneAt, String(n)).toBeUndefined();
    }
    expect(markersOf(id(1)).map(at)).toEqual([DUE_NOON.getTime() + 29 * 86_400_000]);
    // A later gone answer starts the 24 hours again.
    oembed.set(id(2), 404);
    stats.mockImplementation(listAnswer({}));
    const later = new Date(DUE_NOON.getTime() + HOUR);
    // Refreshed a moment ago, the first is not looked at; the third exists.
    expect(await run(later)).toMatchObject({ goneMarked: 1, removedWorks: 0 });
    expect(workOf(id(2)).youtubeGoneAt).toBe(later.toISOString());
  });

  it("removes nothing on an answer that settles nothing", async () => {
    const stamp = new Date(DUE_NOON.getTime() - 25 * HOUR).toISOString();
    offPlaza(1, { youtubeGoneAt: stamp });
    oembed.set(id(1), 404);
    stats.mockImplementation(listAnswer({}));
    const hour = (n: number) => new Date(DUE_NOON.getTime() + n * HOUR);

    // oEmbed does not answer for the reference video.
    oembedDown = true;
    expect(await run(hour(0))).toMatchObject({ goneAsked: 1, removedWorks: 0 });
    oembedDown = false;
    // oEmbed fails for the video itself.
    oembed.set(id(1), 500);
    expect(await run(hour(1))).toMatchObject({ goneAsked: 1, removedWorks: 0 });
    oembed.set(id(1), 404);
    // videos.list did not return the reference video: oEmbed is not asked.
    oembedAsked = [];
    stats.mockImplementation(listAnswer({}, true));
    expect(await run(hour(2))).toMatchObject({ goneAsked: 0, removedWorks: 0 });
    expect(oembedAsked).toEqual([]);
    // videos.list failed.
    stats.mockRejectedValue(new Error("YouTube did not answer"));
    expect(await run(hour(3))).toMatchObject({ fetchFailed: true, goneAsked: 0, removedWorks: 0 });
    expect(oembedAsked).toEqual([]);
    expect(workOf(id(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: stamp, likeCount: 5 });

    // A good answer at last.
    stats.mockImplementation(listAnswer({}));
    expect(await run(hour(4))).toMatchObject({ removedWorks: 1 });
    expect(workOf(id(1)).itemType).toBe("WORK_TOMBSTONE");
  });

  it("leaves the daily check's works, works pending release and new works alone", async () => {
    const stamp = new Date(DUE_NOON.getTime() - 25 * HOUR).toISOString();
    // On the plaza, also when hidden by moderation.
    seed(makeWork(id(1)));
    seed(makeWork(id(2), { moderationHidden: true } as Partial<WorkItem>));
    // Hidden by the daily check, stamped by it.
    offPlaza(3, { youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_HIDDEN",
      gsi6sk: "2026-11-01T00:00:00Z", youtubeGoneAt: stamp });
    // Pending a scheduled release.
    offPlaza(4, { youtubePrivacyStatus: "private", gsi6pk: "SCHEDULED",
      gsi6sk: "2027-01-01T00:00:00Z", scheduledPublishAt: "2027-01-01T00:00:00Z" });
    // Registered within the last hour.
    offPlaza(5, { createdAt: new Date(DUE_NOON.getTime() - 30 * 60_000).toISOString() });
    // Not a YouTube video id.
    seed(withoutUndefined(makeWork("short", { isNiarimPublished: false, ...offList })));
    for (const n of [1, 2, 3, 4, 5]) oembed.set(id(n), 404);
    stats.mockImplementation(listAnswer({}));
    const before = [1, 2, 3, 4, 5].map((n) => workOf(id(n)));
    const summary = await run(DUE_NOON);
    expect(summary).toMatchObject({ goneAsked: 0, goneMarked: 0, goneCleared: 0, removedWorks: 0 });
    expect(oembedAsked).toEqual([]);
    expect(stats.mock.calls.flatMap(([ids]) => ids)).not.toContain(id(4));
    for (const [i, n] of [1, 2, 3, 4, 5].entries()) {
      expect(workOf(id(n)).itemType).toBe("WORK");
      expect(workOf(id(n)).youtubeGoneAt, String(n)).toBe(before[i].youtubeGoneAt);
    }
    expect(workOf("short").youtubeGoneAt).toBeUndefined();
    // The daily check's stamp and its work stay even when the video is listed again.
    stats.mockImplementation(listAnswer({ [id(3)]: { privacyStatus: "public", likeCount: 1 } }));
    await run(new Date(DUE_NOON.getTime() + HOUR));
    expect(workOf(id(3))).toMatchObject({ youtubeGoneAt: stamp, gsi6pk: "YOUTUBE_HIDDEN" });
  });

  it("drops a stamp made off the plaza when the walk lists the work again", async () => {
    fake.items.delete("BATCHSTATE#STATS_SWEEP\u0000STATE");
    fake.put(withoutUndefined(makeWork(id(1), { ...offList,
      lastFetchedAt: "2026-11-20T10:00:00+09:00",
      youtubeGoneAt: new Date(DUE_NOON.getTime() - HOUR).toISOString() })) as never);
    const summary = await run(DUE_NOON);
    expect(summary).toMatchObject({ indexesAdded: 1, passCompleted: true });
    expect(workOf(id(1)).gsi4pk).toBe("LATEST");
    expect(workOf(id(1)).youtubeGoneAt).toBeUndefined();
  });

  it("paces its writes like the sweep's own", async () => {
    offPlaza(1, { youtubeGoneAt: new Date(DUE_NOON.getTime() - 25 * HOUR).toISOString() });
    offPlaza(2);
    oembed.set(id(1), 404);
    oembed.set(id(2), 404);
    stats.mockImplementation(listAnswer({}));
    // The stamp and the removal report what they used; nothing else does here.
    const used = (units: number) => ({ ConsumedCapacity: [{ TableName: "test-table",
      CapacityUnits: units, Table: { CapacityUnits: units } }] });
    db.current = {
      send: async (command: unknown) => {
        const result = await fake.send(command);
        const input = (command as { input: Record<string, unknown> }).input;
        if (command instanceof TransactWriteCommand) {
          expect(input.ReturnConsumedCapacity).toBe("INDEXES");
          return { ...result, ...used(7) };
        }
        if (command instanceof UpdateCommand && input.UpdateExpression === "SET youtubeGoneAt = :at") {
          expect(input.ReturnConsumedCapacity).toBe("INDEXES");
          return { ...result, ...used(5) };
        }
        return result;
      },
    };
    const summary = await run(DUE_NOON);
    expect(summary).toMatchObject({ goneMarked: 1, removedWorks: 1 });
    // 5 for the stamp, 7 for the removal and 1 for its mark in recentHides.ts.
    expect(summary.capacity.tableWrite).toBe(13);
  });
});
