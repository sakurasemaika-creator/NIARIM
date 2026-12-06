// The day's shared YouTube Data API budget end to end over HTTP, on DynamoDB
// Local with the stack's own table: every server call is counted as the
// (fake) YouTube charges it, in one item per Pacific day with no GSI
// attributes; viewers fall back once 80% of the day is used, the daily
// status check goes on, and posting pauses at the accounts' stop. Run with
// NIARIM_PLAZA_E2E_DYNAMODB set to a local DynamoDB (see test/e2e/README.md);
// skipped otherwise.
import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { getItem, post, putItem, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();

/** 04:00 JST [days] JST days from today (the status check's window). */
function morning(days: number): Date {
  const today = new Date(Date.now() + 9 * 3_600_000);
  const day = Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), today.getUTCDate());
  return new Date(day + days * 86_400_000 - 5 * 3_600_000);
}

describe.skipIf(!endpoint)("the day's YouTube quota budget (local stack)", () => {
  let plaza: LocalPlaza;
  let budget: typeof import("../src/lib/youtubeQuotaBudget");
  let quotaDay: (at: Date) => string;
  let playback: typeof import("../src/api/routes/worksPlaybackStatus");

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    budget = await import("../src/lib/youtubeQuotaBudget");
    quotaDay = (await import("../src/lib/youtubeQuotaDay")).youtubeQuotaDay;
    playback = await import("../src/api/routes/worksPlaybackStatus");
  }, 120_000);
  afterAll(async () => { await plaza?.stop(); });
  // Each scenario starts as a fresh Lambda instance would.
  beforeEach(() => {
    budget.resetYoutubeQuotaBudgetForTest();
    playback.clearPlaybackStatusCacheForTest();
  });

  const dayKey = (at: Date) => ({ pk: `YOUTUBE_QUOTA#${quotaDay(at)}`, sk: "DAY" });
  /** What other instances already added to the Pacific day of [at]. */
  const usedElsewhere = (at: Date, units: number, account = 0) => putItem(plaza, {
    ...dayKey(at), itemType: "YOUTUBE_QUOTA_DAY", quotaDay: quotaDay(at),
    units, viewerUnits: 0, accountUnits: account, systemUnits: 0, appUnits: 0, editUnits: 0,
  });

  it("counts every server call as YouTube charges it, in one item per Pacific day", async () => {
    const youtubeBefore = plaza.youtube.standardQuotaUnits();
    const author = await signIn(plaza, "quota-author");
    // Reserve (the app's own thumbnail calls: 62), register (first post:
    // channels.list and videos.list), then viewers open it and read comments.
    const posted = await post(author, { title: "Counted Call By Call" });
    expect(posted.register.status).toBe(201);
    // 25 opens, each one past the five-minute answer cache.
    for (let i = 0; i < 25; i++) {
      playback.clearPlaybackStatusCacheForTest();
      expect((await plaza.call("GET", `/works/${posted.workId}/playback-status`)).json.status)
        .toBe("available");
    }
    expect((await plaza.call("GET", `/works/${posted.workId}/youtube-comments`)).status).toBe(200);

    const estimate = await budget.youtubeQuotaEstimate();
    const charged = plaza.youtube.standardQuotaUnits() - youtubeBefore;
    expect(charged).toBe(28);
    expect(estimate).toMatchObject({ viewer: 26, account: 2, system: 0, app: 62 });
    expect(estimate.units - estimate.app).toBe(charged);

    // The instance added its count to the day's item along the way.
    const item = await getItem(plaza, dayKey(new Date()));
    expect(item).toMatchObject({ itemType: "YOUTUBE_QUOTA_DAY", quotaDay: quotaDay(new Date()) });
    expect(item.units).toBeGreaterThanOrEqual(62 + 25);
    expect(item.units).toBe(item.viewerUnits + item.accountUnits + item.systemUnits + item.appUnits + (item.editUnits ?? 0));
    expect(Object.keys(item).filter((name) => name.startsWith("gsi"))).toEqual([]);
    // Deleted by TTL three days after the Pacific day ends.
    const reset = (await import("../src/lib/youtubeQuotaDay")).nextYoutubeQuotaReset(new Date());
    expect(item.ttl).toBe(Math.floor(reset.getTime() / 1000) + 3 * 86_400);
  });

  it("viewers fall back at 80%, the status check goes on, and posting pauses at the accounts' stop", async () => {
    const author = await signIn(plaza, "quota-poster");
    const posted = await post(author, { title: "Still Shown" });
    expect(posted.register.status).toBe(201);
    budget.resetYoutubeQuotaBudgetForTest();

    // 8,000 of the day used: no viewer call reaches YouTube, and nothing fails.
    await usedElsewhere(new Date(), 8_000);
    const listed = plaza.youtube.count("videos.list");
    const comments = plaza.youtube.count("commentThreads.list");
    expect(await plaza.call("GET", `/works/${posted.workId}/playback-status`))
      .toMatchObject({ status: 200, json: { status: "unknown" } });
    expect(await plaza.call("GET", `/works/${posted.workId}/youtube-comments`)).toMatchObject({
      status: 200, json: { comments: [], nextCursor: null, unavailable: true },
    });
    expect(plaza.youtube.count("videos.list")).toBe(listed);
    expect(plaza.youtube.count("commentThreads.list")).toBe(comments);

    // The daily status check still runs on such a day.
    const first = morning(30);
    await usedElsewhere(first, 8_000);
    budget.resetYoutubeQuotaBudgetForTest();
    const outcomes = await plaza.runYoutubeStatusCheck(first);
    expect(outcomes.length).toBeGreaterThan(0);
    expect(outcomes.every((outcome) => outcome === "checked")).toBe(true);
    expect(plaza.youtube.count("videos.list")).toBeGreaterThan(listed);
    // ...and waits, saving nothing, once its own stop is reached.
    const second = morning(31);
    await usedElsewhere(second, 9_800);
    budget.resetYoutubeQuotaBudgetForTest();
    const checked = plaza.youtube.count("videos.list");
    expect(await plaza.runYoutubeStatusCheck(second)).toEqual(["quota"]);
    expect(plaza.youtube.count("videos.list")).toBe(checked);
    expect((await getItem(plaza, { pk: "BATCHSTATE#YOUTUBE_STATUS", sk: "META" })).stage)
      .toBe("done");

    // The accounts' share is used up: registering is refused before any
    // YouTube call and can be sent again later.
    budget.resetYoutubeQuotaBudgetForTest();
    await usedElsewhere(new Date(), 3_000, 3_000);
    const late = await signIn(plaza, "quota-late");
    const before = plaza.youtube.standardQuotaUnits();
    const refused = await post(late, { title: "Waits For Tomorrow" });
    expect(refused.register.status).toBe(429);
    expect(refused.register.json.code).toBe("YOUTUBE_CHECK_PAUSED");
    expect(plaza.youtube.standardQuotaUnits()).toBe(before);
    expect(await getItem(plaza, { pk: `WORK#${refused.workId}`, sk: "META" })).toBeUndefined();
  });
});
