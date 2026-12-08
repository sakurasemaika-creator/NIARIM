// The daily YouTube status check and the playback check take a Work Plaza
// work off the plaza when YouTube no longer shows its video, and bring it
// back when YouTube shows it again. Nothing changes on a failed answer.
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";
import { UpdateCommand } from "@aws-sdk/lib-dynamodb";

import { ddb } from "../src/lib/dynamo";
import {
  DEFAULT_YOUTUBE_STATUS_CANARY_VIDEO_ID as CANARY,
  YOUTUBE_GONE_CONFIRM_MS,
  YOUTUBE_HIDDEN_PARTITION,
  YOUTUBE_UNPUBLISHED_PARTITION,
  removeGoneWork,
  youtubeVideoExistence,
} from "../src/lib/youtubeStatus";
import {
  runYoutubeStatusCheckStep,
  YOUTUBE_STATUS_MAX_PAGE_FAILURES,
  YOUTUBE_STATUS_RETRY_MS,
  type YoutubeStatusCheckState,
} from "../src/batch/youtubeStatusCheck";
import { clearPlaybackStatusCacheForTest, getPlaybackStatus } from "../src/api/routes/worksPlaybackStatus";

const fake = new FakeDynamo();
vi.spyOn(ddb, "send").mockImplementation(fake.send as never);

const AUTHOR = "N" + "a".repeat(32);
const POSTED = "2026-11-01T00:00:00.000Z";
// 2026-12-05 04:30 JST: inside the daily window.
const MORNING = new Date("2026-12-04T19:30:00.000Z");

type VideoState = "public" | "unlisted" | "private" | "privateListed" | "gone";
type Mode = "ok" | "http403" | "network" | "malformed" | "noCanary";
/** How YouTube's oEmbed endpoint behaves: "down" fails every question
 * (the reference video too), "error" and "network" fail all but the
 * reference video, "hang" never answers until the request is aborted. */
type OembedMode = "ok" | "down" | "error" | "network" | "hang";
const videos = new Map<string, VideoState>();
/** Videos YouTube reports as made for kids (`status.madeForKids`). */
const kidsVideos = new Set<string>();
/** Videos YouTube reports as age-restricted (`contentDetails.contentRating.ytRating`). */
const ageRestrictedVideos = new Set<string>();
let mode: Mode = "ok";
let oembedMode: OembedMode = "ok";
let requests: URL[] = [];
let oembedAsked: string[] = [];
let oembedInFlight = 0;
let oembedMostInFlight = 0;

/** YouTube's oEmbed endpoint: 404 for a video that does not exist, 401 for a private one. */
async function oembed(url: URL, signal: AbortSignal | undefined): Promise<Response> {
  const id = new URL(url.searchParams.get("url") ?? "").searchParams.get("v") ?? "";
  oembedAsked.push(id);
  oembedInFlight++;
  oembedMostInFlight = Math.max(oembedMostInFlight, oembedInFlight);
  try {
    if (oembedMode === "hang" && id !== CANARY) {
      await new Promise((_, reject) => signal?.addEventListener("abort", () => reject(signal.reason)));
    }
    await new Promise((resolve) => setTimeout(resolve, 1));
    if (oembedMode === "down") return new Response("Service Unavailable", { status: 503 });
    if (id !== CANARY) {
      if (oembedMode === "network") throw new TypeError("fetch failed");
      if (oembedMode === "error") return new Response("Internal Server Error", { status: 500 });
    }
    const state = id === CANARY ? "public" : videos.get(id) ?? "public";
    if (state === "gone") return new Response("Not Found", { status: 404 });
    if (state === "private" || state === "privateListed") return new Response("Unauthorized", { status: 401 });
    return Response.json({ type: "video", provider_name: "YouTube" });
  } finally {
    oembedInFlight--;
  }
}

/** YouTube Data API videos.list with an API key: private videos are not listed. */
const fetchStub = vi.fn(async (input: unknown, init?: RequestInit) => {
  const url = new URL(String(input));
  if (url.hostname === "www.youtube.com" && url.pathname === "/oembed") {
    return oembed(url, init?.signal ?? undefined);
  }
  requests.push(url);
  if (mode === "network") throw new TypeError("fetch failed");
  if (mode === "http403") {
    return new Response(JSON.stringify({ error: { code: 403, message: "quotaExceeded" } }),
      { status: 403, headers: { "content-type": "application/json" } });
  }
  if (mode === "malformed") return Response.json({ kind: "youtube#videoListResponse" });
  const items = (url.searchParams.get("id") ?? "").split(",").flatMap((id) => {
    if (id === CANARY) return mode === "noCanary" ? [] : [{ id, status: { privacyStatus: "public" } }];
    const state = videos.get(id) ?? "public";
    if (state === "gone" || state === "private") return [];
    return [{ id, status: { privacyStatus: state === "privateListed" ? "private" : state, ...(kidsVideos.has(id) ? { madeForKids: true } : {}) }, ...(ageRestrictedVideos.has(id) ? { contentDetails: { contentRating: { ytRating: "ytAgeRestricted" } } } : {}) }];
  });
  return Response.json({ kind: "youtube#videoListResponse", items });
});

function videoId(n: number): string {
  return `v${String(n).padStart(10, "0")}`;
}

function seedPlazaWork(id: string, extra: Record<string, unknown> = {}) {
  const published = extra.isNiarimPublished ?? true;
  fake.put({
    itemType: "WORK", pk: `WORK#${id}`, sk: "META", workId: id, youtubeVideoId: id,
    authorId: AUTHOR, title: `Title ${id}`, tags: [], lockedTags: [], channelName: "Channel",
    isNiarimPublished: published, youtubePrivacyStatus: "public",
    postedAt: POSTED, createdAt: POSTED, bookmarkCount: 3, repostCount: 0, isShort: false,
    gsi3AllPk: `AUTHOR_ALL#${AUTHOR}`, gsi3AllSk: POSTED,
    ...(published ? {
      gsi2pk: "BOOKMARK_RANKING", gsi2sk: 3,
      gsi3pk: `AUTHOR#${AUTHOR}`, gsi3sk: POSTED,
      gsi4pk: "LATEST", gsi4sk: POSTED,
    } : {}),
    ...extra,
  });
}

function seedUnpublishedWork(id: string, extra: Record<string, unknown> = {}) {
  fake.put({
    itemType: "WORK", pk: `WORK#${id}`, sk: "META", workId: id, youtubeVideoId: id,
    authorId: AUTHOR, title: `Title ${id}`, tags: [], lockedTags: [], channelName: "Channel",
    isNiarimPublished: false, youtubePrivacyStatus: "public",
    postedAt: POSTED, createdAt: POSTED, bookmarkCount: 0, repostCount: 0, isShort: false,
    gsi3AllPk: `AUTHOR_ALL#${AUTHOR}`, gsi3AllSk: POSTED,
    gsi6pk: YOUTUBE_UNPUBLISHED_PARTITION, gsi6sk: POSTED,
    ...extra,
  });
}

function seedScheduledWork(id: string, extra: Record<string, unknown> = {}) {
  const release = "2026-12-10T00:00:00.000Z";
  fake.put({
    itemType: "WORK", pk: `WORK#${id}`, sk: "META", workId: id, youtubeVideoId: id,
    authorId: AUTHOR, title: `Title ${id}`, tags: [], lockedTags: [], channelName: "Channel",
    isNiarimPublished: true, youtubePrivacyStatus: "private",
    scheduledPublishAt: release,
    postedAt: POSTED, createdAt: POSTED, bookmarkCount: 0, repostCount: 0, isShort: false,
    gsi3AllPk: `AUTHOR_ALL#${AUTHOR}`, gsi3AllSk: POSTED,
    gsi6pk: "SCHEDULED", gsi6sk: release,
    ...extra,
  });
}

function work(id: string) {
  return fake.get(`WORK#${id}`, "META")!;
}

function state() {
  return fake.get("BATCHSTATE#YOUTUBE_STATUS", "META") as YoutubeStatusCheckState | undefined;
}

function listed(id: string) {
  const w = work(id);
  return {
    ranking: w.gsi2pk === "BOOKMARK_RANKING",
    author: w.gsi3pk === `AUTHOR#${AUTHOR}`,
    latest: w.gsi4pk === "LATEST",
  };
}

const NOT_LISTED = { ranking: false, author: false, latest: false };
const LISTED = { ranking: true, author: true, latest: true };

/** Runs ticks one minute apart until the pass is done (or nothing to do). */
async function runPass(start = MORNING, maxTicks = 40) {
  const outcomes: string[] = [];
  let now = start;
  for (let i = 0; i < maxTicks; i++) {
    const outcome = await runYoutubeStatusCheckStep(now, "test-key");
    outcomes.push(outcome);
    if (outcome !== "checked" || state()?.stage === "done") break;
    now = new Date(now.getTime() + 60_000);
  }
  return outcomes;
}

async function playback(id: string): Promise<string> {
  const response = await getPlaybackStatus(id) as { body?: string };
  return JSON.parse(response.body ?? "{}").status;
}

beforeEach(() => {
  clearPlaybackStatusCacheForTest();
  fake.items.clear();
  fake.calls = [];
  videos.clear();
  kidsVideos.clear();
  ageRestrictedVideos.clear();
  mode = "ok";
  oembedMode = "ok";
  requests = [];
  oembedAsked = [];
  oembedInFlight = 0;
  oembedMostInFlight = 0;
  fetchStub.mockClear();
  vi.stubGlobal("fetch", fetchStub);
  process.env.TABLE_NAME = "niarim-test";
  process.env.YOUTUBE_API_KEY = "test-key";
  delete process.env.YOUTUBE_STATUS_CANARY_VIDEO_ID;
});

afterEach(() => {
  vi.unstubAllGlobals();
  delete process.env.YOUTUBE_API_KEY;
});

describe("daily YouTube status check", () => {
  it("hides a work whose video was deleted from every listing, marked private and unavailable", async () => {
    seedPlazaWork(videoId(1));
    seedPlazaWork(videoId(2));
    videos.set(videoId(1), "gone");
    await runPass();
    expect(work(videoId(1))).toMatchObject({
      youtubePrivacyStatus: "private",
      youtubeHiddenReason: "unavailable",
      // Second tick: the first one walks the (empty) list of hidden works.
      youtubeHiddenAt: new Date(MORNING.getTime() + 60_000).toISOString(),
      gsi6pk: YOUTUBE_HIDDEN_PARTITION,
      isNiarimPublished: true,
      bookmarkCount: 3,
      // oEmbed also says the video does not exist: the first "gone" answer.
      youtubeGoneAt: new Date(MORNING.getTime() + 60_000).toISOString(),
    });
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
    // Untouched neighbour.
    expect(work(videoId(2))).toMatchObject({ youtubePrivacyStatus: "public" });
    expect(work(videoId(2)).gsi6pk).toBeUndefined();
    expect(listed(videoId(2))).toEqual(LISTED);
    expect(state()).toMatchObject({
      stage: "done", checkedWorks: 2, hiddenWorks: 1, restoredWorks: 0, goneMarked: 1, removedWorks: 0,
    });
  });

  it("hides a work whose video was made private (listed or not)", async () => {    seedPlazaWork(videoId(1));
    seedPlazaWork(videoId(2));
    videos.set(videoId(1), "private");
    videos.set(videoId(2), "privateListed");
    await runPass();
    expect(work(videoId(1))).toMatchObject({ youtubePrivacyStatus: "private", youtubeHiddenReason: "unavailable" });
    expect(work(videoId(2))).toMatchObject({ youtubePrivacyStatus: "private", youtubeHiddenReason: "private" });
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
    expect(listed(videoId(2))).toEqual(NOT_LISTED);
    // oEmbed says the unlisted private video exists (401): never "gone".
    expect(oembedAsked).toEqual([CANARY, videoId(1)]);
    expect(work(videoId(1)).youtubeGoneAt).toBeUndefined();
    expect(work(videoId(2)).youtubeGoneAt).toBeUndefined();
  });

  it("replaces a stamp left from before the work was listed: dropped on a hide that is not gone", async () => {
    // Stamped by the statistics sweep while the work was off the plaza.
    const left = "2026-10-01T00:00:00.000Z";
    seedPlazaWork(videoId(1), { youtubeGoneAt: left });
    seedPlazaWork(videoId(2), { youtubeGoneAt: left });
    videos.set(videoId(1), "private");
    videos.set(videoId(2), "gone");
    await runPass();
    expect(work(videoId(1))).toMatchObject({ gsi6pk: YOUTUBE_HIDDEN_PARTITION });
    expect(work(videoId(1)).youtubeGoneAt).toBeUndefined();
    // A gone answer stamps the work with today's.
    expect(work(videoId(2))).toMatchObject({ gsi6pk: YOUTUBE_HIDDEN_PARTITION,
      youtubeGoneAt: new Date(MORNING.getTime() + 60_000).toISOString() });
  });

  it("does not hide a work whose video became age-restricted, and records the flag", async () => {
    // A video YouTube restricted after it was posted stays in the plaza.
    // The app shows a "Watch on YouTube" button instead of the embedded
    // player; only the flag is saved.
    seedPlazaWork(videoId(1));
    seedPlazaWork(videoId(2));
    ageRestrictedVideos.add(videoId(1));
    await runPass();
    expect(work(videoId(1)).youtubeAgeRestricted).toBe(true);
    expect(work(videoId(1))).toMatchObject({ youtubePrivacyStatus: "public" });
    expect(listed(videoId(1))).toEqual(LISTED);
    // Untouched neighbour.
    expect(work(videoId(2))).toMatchObject({ youtubePrivacyStatus: "public" });
    expect(listed(videoId(2))).toEqual(LISTED);
    expect(state()).toMatchObject({ hiddenWorks: 0, restoredWorks: 0 });
  });

  it("clears the age-restricted flag when YouTube no longer reports the video as age-restricted", async () => {
    seedPlazaWork(videoId(1), { youtubeAgeRestricted: true });
    await runPass();
    expect(work(videoId(1)).youtubeAgeRestricted).toBe(false);
    expect(listed(videoId(1))).toEqual(LISTED);
  });

  it("brings a hidden work back on the next day's pass when the video is public or unlisted again", async () => {
    seedPlazaWork(videoId(1), { bookmarkCount: 3 });
    seedPlazaWork(videoId(2), { bookmarkCount: 3 });
    videos.set(videoId(1), "gone");
    videos.set(videoId(2), "privateListed");
    await runPass();
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
    expect(work(videoId(1)).youtubeGoneAt).toEqual(expect.any(String));
    // Bookmarks keep counting while hidden; the ranking uses the latest count.
    fake.put({ ...work(videoId(1)), bookmarkCount: 7 });

    videos.set(videoId(1), "public");
    videos.set(videoId(2), "unlisted");
    // Same JST day: no second pass.
    expect(await runYoutubeStatusCheckStep(new Date(MORNING.getTime() + 3_600_000), "test-key")).toBe("idle");
    await runPass(new Date(MORNING.getTime() + 86_400_000));
    expect(work(videoId(1))).toMatchObject({ youtubePrivacyStatus: "public", gsi2sk: 7, gsi3sk: POSTED, gsi4sk: POSTED });
    expect(work(videoId(2))).toMatchObject({ youtubePrivacyStatus: "unlisted" });
    for (const id of [videoId(1), videoId(2)]) {
      expect(listed(id)).toEqual(LISTED);
      expect(work(id).gsi6pk).toBeUndefined();
      expect(work(id).youtubeHiddenReason).toBeUndefined();
      expect(work(id).youtubeHiddenAt).toBeUndefined();
      expect(work(id).youtubeGoneAt).toBeUndefined();
    }
    expect(state()).toMatchObject({ passDay: "20261206", restoredWorks: 2, hiddenWorks: 0 });
  });

  it("changes nothing when YouTube fails, retries later, and stops the pass after repeated failures", async () => {
    seedPlazaWork(videoId(1));
    videos.set(videoId(1), "gone");
    const before = structuredClone(work(videoId(1)));
    let now = MORNING;
    // First tick: the (empty) list of works hidden earlier.
    expect(await runYoutubeStatusCheckStep(now, "test-key")).toBe("checked");
    expect(state()?.stage).toBe("plaza");
    for (const failure of ["http403", "network", "malformed", "noCanary"] as Mode[]) {
      mode = failure;
      const outcome = await runYoutubeStatusCheckStep(now, "test-key");
      expect(work(videoId(1))).toEqual(before);
      if (failure !== "noCanary") {
        expect(outcome).toBe("retry");
        expect(state()?.retryAt).toBe(new Date(now.getTime() + YOUTUBE_STATUS_RETRY_MS).toISOString());
        // Waits until the retry time.
        expect(await runYoutubeStatusCheckStep(new Date(now.getTime() + 60_000), "test-key")).toBe("waiting");
        now = new Date(now.getTime() + YOUTUBE_STATUS_RETRY_MS);
      } else {
        expect(outcome).toBe("stopped");
      }
    }
    expect(YOUTUBE_STATUS_MAX_PAGE_FAILURES).toBe(4);
    expect(state()).toMatchObject({ stage: "done", passDay: "20261205" });
    expect(state()?.passStoppedAt).toBeDefined();
    expect(state()?.passCompletedAt).toBeUndefined();
    expect(state()?.lastError).toContain("reference video");
    // The next day starts over and acts on a good answer.
    mode = "ok";
    await runPass(new Date(MORNING.getTime() + 86_400_000));
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
  });

  it("acts on a later good answer after a single failure", async () => {
    seedPlazaWork(videoId(1));
    videos.set(videoId(1), "gone");
    expect(await runYoutubeStatusCheckStep(MORNING, "test-key")).toBe("checked");
    mode = "http403";
    expect(await runYoutubeStatusCheckStep(MORNING, "test-key")).toBe("retry");
    expect(state()?.pageKey).toBeUndefined();
    mode = "ok";
    await runPass(new Date(MORNING.getTime() + YOUTUBE_STATUS_RETRY_MS));
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
    expect(state()).toMatchObject({ failures: 0, stage: "done" });
    expect(state()?.lastError).toBeUndefined();
  });

  it("does not hide when the reply has every work but lacks the reference video, as long as nothing is missing", async () => {
    seedPlazaWork(videoId(1));
    videos.set(videoId(1), "privateListed");
    mode = "noCanary";
    await runPass();
    // A work YouTube itself returns as private is a definite answer.
    expect(work(videoId(1))).toMatchObject({ youtubeHiddenReason: "private" });
  });

  it("keeps a moderation-hidden work hidden when YouTube shows the video again", async () => {
    seedPlazaWork(videoId(1), { moderationHidden: true });
    videos.set(videoId(1), "gone");
    await runPass();
    expect(work(videoId(1))).toMatchObject({ youtubePrivacyStatus: "private", moderationHidden: true });
    videos.set(videoId(1), "public");
    await runPass(new Date(MORNING.getTime() + 86_400_000));
    expect(work(videoId(1))).toMatchObject({ youtubePrivacyStatus: "public", moderationHidden: true });
    // Every public read requires !moderationHidden; the playback check says so too.
    expect(await playback(videoId(1))).toBe("private");
  });

  it("restores the YouTube state without listing a work the owner took off the plaza meanwhile", async () => {
    seedPlazaWork(videoId(1));
    videos.set(videoId(1), "gone");
    await runPass();
    fake.put({ ...work(videoId(1)), isNiarimPublished: false });
    videos.set(videoId(1), "public");
    await runPass(new Date(MORNING.getTime() + 86_400_000));
    expect(work(videoId(1))).toMatchObject({ youtubePrivacyStatus: "public", isNiarimPublished: false });
    // Restored, but the owner took it off the plaza: it stays tracked,
    // filed under YOUTUBE_UNPUBLISHED, so the daily check keeps watching it.
    expect(work(videoId(1))).toMatchObject({
      gsi6pk: YOUTUBE_UNPUBLISHED_PARTITION, gsi6sk: POSTED,
    });
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
  });

  it("leaves a work registered within the last hour alone", async () => {
    const fresh = new Date(MORNING.getTime() - 10 * 60_000).toISOString();
    seedPlazaWork(videoId(1), { createdAt: fresh, postedAt: fresh, gsi4sk: fresh, gsi3sk: fresh });
    videos.set(videoId(1), "gone");
    await runPass();
    expect(listed(videoId(1))).toEqual(LISTED);
    expect(work(videoId(1)).youtubePrivacyStatus).toBe("public");
  });

  it("leaves a scheduled work whose video is still private alone", async () => {
    // Waiting for its release: the video is private, which is not
    // deleted (oEmbed 401). The schedule is the release's to keep.
    seedScheduledWork(videoId(1));
    videos.set(videoId(1), "private");
    await runPass();
    expect(work(videoId(1))).toMatchObject({
      youtubePrivacyStatus: "private", gsi6pk: "SCHEDULED",
      scheduledPublishAt: "2026-12-10T00:00:00.000Z",
    });
    expect(work(videoId(1)).youtubeGoneAt).toBeUndefined();
    expect(work(videoId(1)).youtubeHiddenAt).toBeUndefined();
    expect(state()).toMatchObject({ checkedWorks: 1, goneMarked: 0, removedWorks: 0 });
  });

  it("leaves a scheduled work whose video is public alone", async () => {
    // The release time has come and YouTube shows the video; publishing
    // it is the scheduled release's job, not this check's.
    seedScheduledWork(videoId(1));
    videos.set(videoId(1), "public");
    await runPass();
    expect(work(videoId(1))).toMatchObject({
      youtubePrivacyStatus: "private", gsi6pk: "SCHEDULED",
      scheduledPublishAt: "2026-12-10T00:00:00.000Z",
    });
    expect(work(videoId(1)).youtubeGoneAt).toBeUndefined();
    expect(state()).toMatchObject({ checkedWorks: 1, goneMarked: 0, removedWorks: 0 });
  });

  it("moves a scheduled work whose video was deleted to hidden with a stamp", async () => {
    seedScheduledWork(videoId(1));
    seedScheduledWork(videoId(2));
    videos.set(videoId(1), "gone");
    videos.set(videoId(2), "private");
    await runPass();
    // Fourth tick: the first three walk the (empty) hidden, plaza and
    // unpublished lists.
    const at = new Date(MORNING.getTime() + 3 * 60_000).toISOString();
    expect(work(videoId(1))).toMatchObject({
      youtubePrivacyStatus: "private",
      youtubeHiddenReason: "unavailable",
      youtubeHiddenAt: at,
      gsi6pk: YOUTUBE_HIDDEN_PARTITION,
      isNiarimPublished: true,
      // oEmbed also says the video does not exist: the first "gone" answer.
      youtubeGoneAt: at,
    });
    // Off the schedule: no release is awaited any more.
    expect(work(videoId(1)).scheduledPublishAt).toBeUndefined();
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
    // Untouched neighbour, still waiting for its release.
    expect(work(videoId(2))).toMatchObject({
      youtubePrivacyStatus: "private", gsi6pk: "SCHEDULED",
      scheduledPublishAt: "2026-12-10T00:00:00.000Z",
    });
    // The work was not on the plaza, so it is not counted as hidden.
    expect(state()).toMatchObject({
      stage: "done", checkedWorks: 2, hiddenWorks: 0, restoredWorks: 0, goneMarked: 1, removedWorks: 0,
    });
  });

  it("leaves a scheduled work registered within the last hour alone", async () => {
    const fresh = new Date(MORNING.getTime() - 10 * 60_000).toISOString();
    seedScheduledWork(videoId(1), { createdAt: fresh, postedAt: fresh });
    videos.set(videoId(1), "gone");
    await runPass();
    expect(work(videoId(1))).toMatchObject({
      youtubePrivacyStatus: "private", gsi6pk: "SCHEDULED",
      scheduledPublishAt: "2026-12-10T00:00:00.000Z",
    });
    expect(work(videoId(1)).youtubeGoneAt).toBeUndefined();
  });

  it("moves an unpublished work whose video was deleted to hidden with a stamp", async () => {
    seedUnpublishedWork(videoId(1));
    seedUnpublishedWork(videoId(2));
    videos.set(videoId(1), "gone");
    await runPass();
    // Third tick: the first two walk the (empty) hidden and plaza lists.
    const at = new Date(MORNING.getTime() + 2 * 60_000).toISOString();
    expect(work(videoId(1))).toMatchObject({
      youtubePrivacyStatus: "private",
      youtubeHiddenReason: "unavailable",
      youtubeHiddenAt: at,
      gsi6pk: YOUTUBE_HIDDEN_PARTITION,
      isNiarimPublished: false,
      // oEmbed also says the video does not exist: the first "gone" answer.
      youtubeGoneAt: at,
    });
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
    // Untouched neighbour.
    expect(work(videoId(2))).toMatchObject({
      youtubePrivacyStatus: "public", gsi6pk: YOUTUBE_UNPUBLISHED_PARTITION,
    });
    // The work was not on the plaza, so it is not counted as hidden.
    expect(state()).toMatchObject({
      stage: "done", checkedWorks: 2, hiddenWorks: 0, restoredWorks: 0, goneMarked: 1, removedWorks: 0,
    });
  });

  it("leaves an unpublished work whose video is private alone", async () => {
    // Created with a private video: the stored status is private, and the
    // video still exists (oEmbed 401). A private video is not deleted.
    seedUnpublishedWork(videoId(1), { youtubePrivacyStatus: "private" });
    videos.set(videoId(1), "private");
    await runPass();
    expect(work(videoId(1))).toMatchObject({
      youtubePrivacyStatus: "private", gsi6pk: YOUTUBE_UNPUBLISHED_PARTITION,
    });
    expect(work(videoId(1)).youtubeGoneAt).toBeUndefined();
    expect(work(videoId(1)).youtubeHiddenAt).toBeUndefined();
    expect(state()).toMatchObject({ checkedWorks: 1, goneMarked: 0, removedWorks: 0 });
  });

  it("leaves an unpublished work whose video is public alone", async () => {
    seedUnpublishedWork(videoId(1));
    await runPass();
    expect(work(videoId(1))).toMatchObject({
      youtubePrivacyStatus: "public", gsi6pk: YOUTUBE_UNPUBLISHED_PARTITION,
    });
    expect(work(videoId(1)).youtubeGoneAt).toBeUndefined();
    expect(state()).toMatchObject({ checkedWorks: 1, goneMarked: 0, removedWorks: 0 });
  });

  it("does not read a work filed before the unpublished partition existed", async () => {
    // Neither plaza-listed nor filed in GSI6: no stage reads it, so a
    // deleted video leaves the record. Only works filed after this change
    // (creation, unpublishing, scheduled release, restore) are tracked.
    fake.put({
      itemType: "WORK", pk: `WORK#${videoId(1)}`, sk: "META", workId: videoId(1), youtubeVideoId: videoId(1),
      authorId: AUTHOR, isNiarimPublished: false, youtubePrivacyStatus: "public",
      postedAt: POSTED, createdAt: POSTED, bookmarkCount: 0,
      gsi3AllPk: `AUTHOR_ALL#${AUTHOR}`, gsi3AllSk: POSTED,
    });
    videos.set(videoId(1), "gone");
    await runPass();
    expect(work(videoId(1))).toMatchObject({ youtubePrivacyStatus: "public" });
    expect(work(videoId(1)).gsi6pk).toBeUndefined();
    expect(requests).toHaveLength(0);
    expect(state()).toMatchObject({ checkedWorks: 0 });
  });

  it("saves the made-for-kids flag when YouTube reports a video as made for kids", async () => {
    seedPlazaWork(videoId(1));
    kidsVideos.add(videoId(1));
    await runPass();
    expect(work(videoId(1)).youtubeMadeForKids).toBe(true);
    expect(listed(videoId(1))).toEqual(LISTED);
  });

  it("clears the made-for-kids flag when YouTube no longer reports the video as made for kids", async () => {
    seedPlazaWork(videoId(1), { youtubeMadeForKids: true });
    await runPass();
    expect(work(videoId(1)).youtubeMadeForKids).toBe(false);
    expect(listed(videoId(1))).toEqual(LISTED);
  });

  it("writes the made-for-kids and age-restricted flags only when YouTube changed them", async () => {
    // The pass reads the works from the latest index, so the index has to
    // carry both flags; otherwise every flagged work is rewritten each day.
    seedPlazaWork(videoId(1), { youtubeMadeForKids: true, youtubeAgeRestricted: true });
    seedPlazaWork(videoId(2), { youtubeMadeForKids: false, youtubeAgeRestricted: false });
    seedPlazaWork(videoId(3));
    kidsVideos.add(videoId(1));
    ageRestrictedVideos.add(videoId(1));
    fake.calls = [];
    await runPass();
    const flagWrites = fake.calls.filter((command) => command instanceof UpdateCommand &&
      /youtubeMadeForKids|youtubeAgeRestricted/.test(command.input.UpdateExpression ?? ""));
    expect(flagWrites).toEqual([]);
    expect(work(videoId(1))).toMatchObject({ youtubeMadeForKids: true, youtubeAgeRestricted: true });
    expect(state()).toMatchObject({ checkedWorks: 3 });
  });

  it("runs once per JST day from 04:00, 49 works and one status-only call per minute", async () => {
    for (let n = 1; n <= 120; n++) seedPlazaWork(videoId(n));
    videos.set(videoId(77), "gone");
    // 03:59 JST: not yet.
    expect(await runYoutubeStatusCheckStep(new Date("2026-12-04T18:59:00.000Z"), "test-key")).toBe("idle");
    expect(state()).toBeUndefined();
    const outcomes = await runPass();
    // One (empty) hidden page, then three plaza pages, then one (empty)
    // unpublished page and one (empty) scheduled page.
    expect(outcomes).toEqual(["checked", "checked", "checked", "checked", "checked", "checked"]);
    expect(requests).toHaveLength(3);
    for (const url of requests) {
      expect(url.pathname).toBe("/youtube/v3/videos");
      expect(url.searchParams.get("part")).toBe("status,contentDetails");
      const ids = url.searchParams.get("id")!.split(",");
      expect(ids.length).toBeLessThanOrEqual(50);
      expect(ids.at(-1)).toBe(CANARY);
    }
    expect(state()).toMatchObject({ checkedWorks: 120, hiddenWorks: 1, passDay: "20261205" });
    expect(listed(videoId(77))).toEqual(NOT_LISTED);
    // oEmbed is asked only of the one video missing from videos.list.
    expect(oembedAsked).toEqual([CANARY, videoId(77)]);
    // Later the same day: nothing.
    expect(await runYoutubeStatusCheckStep(new Date("2026-12-05T14:00:00.000Z"), "test-key")).toBe("idle");
    // The hidden work is checked first on the next pass, and only once.
    requests = [];
    await runPass(new Date(MORNING.getTime() + 86_400_000));
    const checked = requests.flatMap((url) => url.searchParams.get("id")!.split(",")).filter((id) => id !== CANARY);
    expect(checked.filter((id) => id === videoId(77))).toHaveLength(1);
    expect(checked).toHaveLength(120);
  });

  it("is off without an API key", async () => {
    seedPlazaWork(videoId(1));
    expect(await runYoutubeStatusCheckStep(MORNING, "REPLACE_ME")).toBe("disabled");
    delete process.env.YOUTUBE_API_KEY;
    expect(await runYoutubeStatusCheckStep(MORNING)).toBe("disabled");
    expect(await playback(videoId(1))).toBe("unknown");
    expect(requests).toHaveLength(0);
  });

  it("uses the configured reference video", async () => {
    process.env.YOUTUBE_STATUS_CANARY_VIDEO_ID = "abcdefghijk";
    seedPlazaWork(videoId(1));
    videos.set(videoId(1), "gone");
    videos.set("abcdefghijk", "gone");
    expect(await runPass()).toEqual(["checked", "retry"]);
    expect(requests[0].searchParams.get("id")).toBe(`${videoId(1)},abcdefghijk`);
    // The configured reference video is missing: not trusted, no change.
    expect(listed(videoId(1))).toEqual(LISTED);
    videos.set("abcdefghijk", "public");
    await runPass(new Date(MORNING.getTime() + YOUTUBE_STATUS_RETRY_MS + 60_000));
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
  });
});

describe("playback check", () => {
  it("hides a plaza work at once on a definite answer, and keeps answering for it", async () => {
    seedPlazaWork(videoId(1));
    seedPlazaWork(videoId(2));
    videos.set(videoId(1), "gone");
    videos.set(videoId(2), "privateListed");
    expect(await playback(videoId(1))).toBe("unavailable");
    expect(await playback(videoId(2))).toBe("private");
    expect(work(videoId(1))).toMatchObject({ youtubePrivacyStatus: "private", youtubeHiddenReason: "unavailable" });
    expect(work(videoId(2))).toMatchObject({ youtubePrivacyStatus: "private", youtubeHiddenReason: "private" });
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
    // Repeating it writes nothing more.
    const writes = fake.calls.length;
    expect(await playback(videoId(1))).toBe("unavailable");
    expect(fake.calls.length).toBe(writes + 1); // the Get only
  });

  it("brings a hidden work back when YouTube shows the video again", async () => {
    seedPlazaWork(videoId(1));
    videos.set(videoId(1), "gone");
    await runPass();
    videos.set(videoId(1), "public");
    expect(await playback(videoId(1))).toBe("available");
    expect(listed(videoId(1))).toEqual(LISTED);
    expect(work(videoId(1)).youtubePrivacyStatus).toBe("public");
  });

  it("changes nothing on a failed or untrusted answer", async () => {
    seedPlazaWork(videoId(1));
    videos.set(videoId(1), "gone");
    const before = structuredClone(work(videoId(1)));
    for (const failure of ["http403", "network", "malformed"] as Mode[]) {
      mode = failure;
      expect(await playback(videoId(1))).toBe("unknown");
    }
    mode = "noCanary";
    expect(await playback(videoId(1))).toBe("unavailable");
    expect(work(videoId(1))).toEqual(before);
  });

  it("answers for a hidden work from what it stored when YouTube fails", async () => {
    seedPlazaWork(videoId(1));
    videos.set(videoId(1), "gone");
    await runPass();
    mode = "http403";
    expect(await playback(videoId(1))).toBe("unavailable");
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
  });

  it("does not hide a work registered within the last hour", async () => {
    seedPlazaWork(videoId(1), { createdAt: new Date().toISOString() });
    videos.set(videoId(1), "gone");
    expect(await playback(videoId(1))).toBe("unavailable");
    expect(listed(videoId(1))).toEqual(LISTED);
  });

  it("still says available for a visible video and asks for statistics on the same call", async () => {
    seedPlazaWork(videoId(1));
    expect(await playback(videoId(1))).toBe("available");
    // 開くたびの統計更新は同じ videos.list 呼び出しに part=statistics を
    // 追加するだけ（追加の枠は使わない）ため、再生可否の確認も統計付き。
    expect(requests[0].searchParams.get("part")).toBe("status,statistics,contentDetails");
    expect(requests[0].searchParams.get("id")).toBe(`${videoId(1)},${CANARY}`);
  });
});

describe("videos deleted on YouTube", () => {
  const day = (n: number) => new Date(MORNING.getTime() + n * 86_400_000);

  function seedDetail(id: string) {
    fake.put({ pk: `WORK#${id}`, sk: "DETAIL", itemType: "WORK_DETAIL", workId: id, description: "A work." });
  }

  it("removes a work whose video is still gone a day after the first answer, and nothing else", async () => {
    expect(YOUTUBE_GONE_CONFIRM_MS).toBe(86_400_000);
    seedPlazaWork(videoId(1));
    seedPlazaWork(videoId(2));
    seedDetail(videoId(1));
    seedDetail(videoId(2));
    videos.set(videoId(1), "gone");
    await runPass(day(0));
    const stamp = new Date(MORNING.getTime() + 60_000).toISOString();
    expect(work(videoId(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: stamp });
    // The next morning is less than 24 hours after the stamp: kept.
    await runPass(day(1));
    expect(work(videoId(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: stamp, gsi6pk: YOUTUBE_HIDDEN_PARTITION });
    expect(state()).toMatchObject({ removedWorks: 0, goneMarked: 0 });
    await runPass(day(2));
    expect(work(videoId(1))).toEqual({
      pk: `WORK#${videoId(1)}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: videoId(1),
    });
    expect(fake.get(`WORK#${videoId(1)}`, "DETAIL")).toBeUndefined();
    expect(state()).toMatchObject({ removedWorks: 1, hiddenWorks: 0 });
    expect(await playback(videoId(1))).toBe("deleted");
    // The neighbour is untouched.
    expect(listed(videoId(2))).toEqual(LISTED);
    expect(fake.get(`WORK#${videoId(2)}`, "DETAIL")).toBeDefined();
    // The tombstone is on no list: the next pass does not ask about it.
    oembedAsked = [];
    requests = [];
    await runPass(day(3));
    expect(oembedAsked).toEqual([]);
    expect(requests.flatMap((url) => url.searchParams.get("id")!.split(","))).not.toContain(videoId(1));
    expect(work(videoId(1)).itemType).toBe("WORK_TOMBSTONE");
  });

  it("removes an unpublished work whose video is still gone a day after the first answer", async () => {
    expect(YOUTUBE_GONE_CONFIRM_MS).toBe(86_400_000);
    seedUnpublishedWork(videoId(1));
    seedUnpublishedWork(videoId(2));
    seedDetail(videoId(1));
    seedDetail(videoId(2));
    videos.set(videoId(1), "gone");
    await runPass(day(0));
    // Third tick: the first two walk the (empty) hidden and plaza lists.
    const stamp = new Date(MORNING.getTime() + 2 * 60_000).toISOString();
    expect(work(videoId(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: stamp });
    expect(work(videoId(1)).gsi6pk).toBe(YOUTUBE_HIDDEN_PARTITION);
    // The next morning is less than 24 hours after the stamp: kept.
    await runPass(day(1));
    expect(work(videoId(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: stamp, gsi6pk: YOUTUBE_HIDDEN_PARTITION });
    expect(state()).toMatchObject({ removedWorks: 0, goneMarked: 0 });
    await runPass(day(2));
    expect(work(videoId(1))).toEqual({
      pk: `WORK#${videoId(1)}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: videoId(1),
    });
    expect(fake.get(`WORK#${videoId(1)}`, "DETAIL")).toBeUndefined();
    expect(state()).toMatchObject({ removedWorks: 1, hiddenWorks: 0 });
    expect(await playback(videoId(1))).toBe("deleted");
    // The neighbour is untouched, still filed as unpublished.
    expect(work(videoId(2))).toMatchObject({ gsi6pk: YOUTUBE_UNPUBLISHED_PARTITION });
    expect(fake.get(`WORK#${videoId(2)}`, "DETAIL")).toBeDefined();
  });

  it("removes a scheduled work whose video is still gone a day after the first answer", async () => {
    expect(YOUTUBE_GONE_CONFIRM_MS).toBe(86_400_000);
    seedScheduledWork(videoId(1));
    seedScheduledWork(videoId(2));
    seedDetail(videoId(1));
    seedDetail(videoId(2));
    videos.set(videoId(1), "gone");
    videos.set(videoId(2), "private");
    await runPass(day(0));
    // Fourth tick: the first three walk the (empty) hidden, plaza and
    // unpublished lists.
    const stamp = new Date(MORNING.getTime() + 3 * 60_000).toISOString();
    expect(work(videoId(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: stamp });
    expect(work(videoId(1)).gsi6pk).toBe(YOUTUBE_HIDDEN_PARTITION);
    expect(work(videoId(1)).scheduledPublishAt).toBeUndefined();
    // The next morning is less than 24 hours after the stamp: kept.
    await runPass(day(1));
    expect(work(videoId(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: stamp, gsi6pk: YOUTUBE_HIDDEN_PARTITION });
    expect(state()).toMatchObject({ removedWorks: 0, goneMarked: 0 });
    await runPass(day(2));
    expect(work(videoId(1))).toEqual({
      pk: `WORK#${videoId(1)}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: videoId(1),
    });
    expect(fake.get(`WORK#${videoId(1)}`, "DETAIL")).toBeUndefined();
    expect(state()).toMatchObject({ removedWorks: 1, hiddenWorks: 0 });
    expect(await playback(videoId(1))).toBe("deleted");
    // The neighbour is untouched, still waiting for its release.
    expect(work(videoId(2))).toMatchObject({
      gsi6pk: "SCHEDULED", scheduledPublishAt: "2026-12-10T00:00:00.000Z",
    });
    expect(fake.get(`WORK#${videoId(2)}`, "DETAIL")).toBeDefined();
  });

  it("brings an unpublished work back to its partition when the video exists again", async () => {
    seedUnpublishedWork(videoId(1));
    videos.set(videoId(1), "gone");
    await runPass(day(0));
    expect(work(videoId(1))).toMatchObject({ itemType: "WORK", gsi6pk: YOUTUBE_HIDDEN_PARTITION });
    expect(work(videoId(1)).youtubeGoneAt).toEqual(expect.any(String));
    // The video is back: the hidden stage clears the stamp and files the
    // work under YOUTUBE_UNPUBLISHED again, without listing it.
    videos.set(videoId(1), "public");
    await runPass(day(1));
    expect(work(videoId(1))).toMatchObject({
      itemType: "WORK", youtubePrivacyStatus: "public", isNiarimPublished: false,
      gsi6pk: YOUTUBE_UNPUBLISHED_PARTITION, gsi6sk: POSTED,
    });
    expect(work(videoId(1)).youtubeGoneAt).toBeUndefined();
    expect(work(videoId(1)).youtubeHiddenAt).toBeUndefined();
    expect(listed(videoId(1))).toEqual(NOT_LISTED);
    expect(state()).toMatchObject({ restoredWorks: 1, removedWorks: 0 });
  });

  it("keeps the work when YouTube says the video exists again before the second answer", async () => {
    seedPlazaWork(videoId(1));
    seedPlazaWork(videoId(2));
    videos.set(videoId(1), "gone");
    videos.set(videoId(2), "gone");
    await runPass(day(0));
    expect(work(videoId(1)).youtubeGoneAt).toEqual(expect.any(String));
    expect(work(videoId(2)).youtubeGoneAt).toEqual(expect.any(String));
    // Private: missing from videos.list but 401 from oEmbed, or listed as private.
    videos.set(videoId(1), "private");
    videos.set(videoId(2), "privateListed");
    await runPass(day(1));
    for (const id of [videoId(1), videoId(2)]) {
      expect(work(id)).toMatchObject({ itemType: "WORK", gsi6pk: YOUTUBE_HIDDEN_PARTITION });
      expect(work(id).youtubeGoneAt).toBeUndefined();
    }
    expect(state()).toMatchObject({ goneCleared: 2, removedWorks: 0 });
    // Gone again: a new first answer, counted from today.
    videos.set(videoId(1), "gone");
    await runPass(day(2));
    expect(work(videoId(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: day(2).toISOString() });
    expect(state()).toMatchObject({ goneMarked: 1, removedWorks: 0 });
    await runPass(day(3));
    expect(work(videoId(1)).itemType).toBe("WORK_TOMBSTONE");
    // Still hidden (the reason it was hidden with stays), never removed.
    expect(work(videoId(2))).toMatchObject({ itemType: "WORK", gsi6pk: YOUTUBE_HIDDEN_PARTITION });
    expect(work(videoId(2)).youtubeGoneAt).toBeUndefined();
  });

  it("changes nothing when oEmbed is down, fails or the reference video is not answered", async () => {
    seedPlazaWork(videoId(1));
    videos.set(videoId(1), "gone");
    oembedMode = "down";
    await runPass(day(0));
    // Hidden as before, but not stamped.
    expect(work(videoId(1))).toMatchObject({ youtubeHiddenReason: "unavailable" });
    expect(work(videoId(1)).youtubeGoneAt).toBeUndefined();
    expect(oembedAsked).toEqual([CANARY]);
    for (const [n, failure] of (["network", "error", "down"] as OembedMode[]).entries()) {
      oembedMode = failure;
      await runPass(day(n + 1));
      expect(work(videoId(1))).toMatchObject({ itemType: "WORK", gsi6pk: YOUTUBE_HIDDEN_PARTITION });
      expect(work(videoId(1)).youtubeGoneAt).toBeUndefined();
    }
    // Two definite answers are still needed after the failed days.
    oembedMode = "ok";
    await runPass(day(4));
    expect(work(videoId(1))).toMatchObject({ itemType: "WORK", youtubeGoneAt: day(4).toISOString() });
    await runPass(day(5));
    expect(work(videoId(1)).itemType).toBe("WORK_TOMBSTONE");
  });

  it("does not ask oEmbed when videos.list fails, and changes nothing", async () => {
    seedPlazaWork(videoId(1));
    videos.set(videoId(1), "gone");
    await runPass(day(0));
    const before = structuredClone(work(videoId(1)));
    oembedAsked = [];
    mode = "http403";
    await runPass(day(2));
    expect(oembedAsked).toEqual([]);
    expect(work(videoId(1))).toEqual(before);
  });

  it("asks eight at a time and gives up on unanswered questions at the deadline", async () => {
    const ids = Array.from({ length: 20 }, (_, n) => videoId(100 + n));
    ids.forEach((id, n) => videos.set(id, n < 10 ? "gone" : n < 15 ? "private" : "public"));
    const answers = await youtubeVideoExistence([...ids, ids[0], CANARY, "not-an-id"]);
    expect(oembedAsked[0]).toBe(CANARY);
    expect(oembedAsked.slice(1).sort()).toEqual([...ids].sort());
    expect(oembedMostInFlight).toBe(8);
    expect([...answers.keys()].sort()).toEqual([...ids].sort());
    ids.forEach((id, n) => expect(answers.get(id)).toBe(n < 10 ? "gone" : "exists"));

    oembedAsked = [];
    oembedMostInFlight = 0;
    oembedMode = "hang";
    const started = performance.now();
    const late = await youtubeVideoExistence(ids, 200, 100);
    expect(performance.now() - started).toBeLessThan(2_000);
    expect(oembedMostInFlight).toBeLessThanOrEqual(8);
    expect(oembedAsked.length).toBeLessThan(ids.length + 1);
    expect([...late.values()].every((answer) => answer === "unknown")).toBe(true);
    expect(late.size).toBe(ids.length);
  });

  it("trusts no answer unless the reference video answers 200 first", async () => {
    videos.set(videoId(1), "gone");
    oembedMode = "down";
    expect(await youtubeVideoExistence([videoId(1)])).toEqual(new Map([[videoId(1), "unknown"]]));
    expect(oembedAsked).toEqual([CANARY]);
    oembedAsked = [];
    expect(await youtubeVideoExistence([])).toEqual(new Map());
    expect(oembedAsked).toEqual([]);
  });

  it("removes only the same hidden work with the same stamp, once", async () => {
    seedPlazaWork(videoId(1));
    seedPlazaWork(videoId(2));
    seedDetail(videoId(1));
    videos.set(videoId(1), "gone");
    videos.set(videoId(2), "gone");
    await runPass(day(0));
    const hidden = structuredClone(work(videoId(1)));
    expect(await removeGoneWork({ ...hidden, youtubeGoneAt: day(-1).toISOString() } as never)).toBe(false);
    expect(await removeGoneWork({ ...hidden, youtubeVideoId: videoId(9) } as never)).toBe(false);
    expect(await removeGoneWork({ ...hidden, youtubeGoneAt: undefined } as never)).toBe(false);
    expect(work(videoId(1))).toEqual(hidden);
    expect(fake.get(`WORK#${videoId(1)}`, "DETAIL")).toBeDefined();
    expect(await removeGoneWork(hidden as never)).toBe(true);
    const tombstone = structuredClone(work(videoId(1)));
    expect(await removeGoneWork(hidden as never)).toBe(false);
    expect(work(videoId(1))).toEqual(tombstone);
    // A work YouTube showed again in the meantime is not removed.
    const restoredLater = structuredClone(work(videoId(2)));
    videos.set(videoId(2), "public");
    await runPass(day(1));
    expect(await removeGoneWork(restoredLater as never)).toBe(false);
    expect(work(videoId(2))).toMatchObject({ itemType: "WORK", youtubePrivacyStatus: "public" });
  });
});
