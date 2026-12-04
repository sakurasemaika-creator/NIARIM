// The hourly statistics sweep (src/batch/statsSweep.ts) end to end on
// DynamoDB Local with the stack's own table and the fake YouTube: works from
// before the due markers get theirs from the first run's table walk; a run
// reads nothing that is not due; works YouTube gives no counts for are asked
// once a week; counts are refreshed after 29 days and, when they cannot be
// refreshed (YouTube failing or the day's quota used up), deleted by the
// deadline (23:00 JST on the 29th day, within the 30 days of YouTube API
// policy III.E.4); a work pending its scheduled release is never fetched and
// only its counts are deleted; a hidden work is never shown again; the walk
// every 28 days restores a visible work's missing public index keys. Run with
// NIARIM_PLAZA_E2E_DYNAMODB set to a local DynamoDB (see test/e2e/README.md);
// skipped otherwise.
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import {
  getItem, post, putItem, queryPartition, scanAll, setAttributes, signIn,
} from "./e2e/plazaActors";
import type { StatsSweepSummary } from "../src/batch/statsSweep";

const endpoint = localDynamoEndpoint();
const MINUTE = 60_000;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;
const COUNT_FIELDS = ["viewCount", "likeCount", "commentCount"] as const;
const INDEX_KEYS = ["gsi2pk", "gsi2sk", "gsi3pk", "gsi3sk", "gsi4pk", "gsi4sk"] as const;
const iso = (ms: number) => new Date(ms).toISOString();

type Totals = Omit<StatsSweepSummary, "capacity"> & { tableRead: number };

/** The runs of one hour added up (a run and the runs it chained). */
function total(runs: StatsSweepSummary[]): Totals {
  const sum: Record<string, number | boolean> = { tableRead: 0 };
  for (const run of runs) {
    expect(run.leaseBusy).toBe(false);
    sum.tableRead = (sum.tableRead as number) + run.capacity.tableRead;
    for (const [key, value] of Object.entries(run)) {
      if (typeof value === "number") sum[key] = ((sum[key] as number | undefined) ?? 0) + value;
      else if (typeof value === "boolean") sum[key] = Boolean(sum[key]) || value;
    }
  }
  return sum as unknown as Totals;
}

describe.skipIf(!endpoint)("hourly statistics sweep (local stack)", () => {
  let plaza: LocalPlaza;
  // Imported once the plaza has set the environment (they load the DynamoDB
  // client).
  let due: typeof import("../src/lib/statsDue");
  let budget: typeof import("../src/lib/youtubeQuotaBudget");
  let quotaDay: typeof import("../src/lib/youtubeQuotaDay").youtubeQuotaDay;
  let hides: typeof import("../src/lib/recentHides");

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    due = await import("../src/lib/statsDue");
    budget = await import("../src/lib/youtubeQuotaBudget");
    quotaDay = (await import("../src/lib/youtubeQuotaDay")).youtubeQuotaDay;
    hides = await import("../src/lib/recentHides");
  }, 120_000);
  afterAll(async () => { await plaza?.stop(); });

  const workKey = (id: string) => ({ pk: `WORK#${id}`, sk: "META" });
  const work = (id: string) => getItem(plaza, workKey(id));
  const markers = () => queryPartition(plaza, "STATS_DUE");
  const markerKeysOf = async (id: string) =>
    (await markers()).filter((m) => m.workId === id).map((m) => m.sk as string);
  const hasCounts = (w: Record<string, unknown>) => COUNT_FIELDS.some((f) => w[f] !== undefined);
  const countsOf = (w: Record<string, unknown>) =>
    Object.fromEntries(COUNT_FIELDS.map((f) => [f, w[f]]));
  const statsCalls = () => plaza.youtube.calls.filter((c) => c.method === "videos.batchGetStats");
  const fetchedSince = (from: number) =>
    statsCalls().slice(from).flatMap((c) => (c.ids ?? "").split(",")).filter(Boolean);
  const sweep = async (at: number) => total(await plaza.runStatsSweep(new Date(at)));
  const removeAttributes = (id: string, names: readonly string[]) => plaza.dynamo("UpdateItem", {
    TableName: plaza.tableName,
    Key: { pk: { S: `WORK#${id}` }, sk: { S: "META" } },
    UpdateExpression: `REMOVE ${names.join(", ")}`,
  });
  /** What other instances already added to the Pacific day of [at]. */
  const quotaUsedUp = async (at: number) => {
    const day = quotaDay(new Date(at));
    await putItem(plaza, {
      pk: `YOUTUBE_QUOTA#${day}`, sk: "DAY", itemType: "YOUTUBE_QUOTA_DAY", quotaDay: day,
      units: budget.SYSTEM_STOP_UNITS, viewerUnits: 0, accountUnits: 0,
      systemUnits: budget.SYSTEM_STOP_UNITS, appUnits: 0,
    });
    budget.resetYoutubeQuotaBudgetForTest();
  };
  const isVisible = (w: Record<string, unknown>) => w.isNiarimPublished === true &&
    w.youtubePrivacyStatus !== "private" && w.youtubePrivacyStatus !== "deleted";
  const hasIndexKeys = (w: Record<string, unknown>) => INDEX_KEYS.every((k) => w[k] != null);
  const hasNoIndexKeys = (w: Record<string, unknown>) => INDEX_KEYS.every((k) => w[k] === undefined);

  /** Works seen with two markers. */
  const doubled = new Set<string>();

  /** Holds after every run: markers, the index keys, the 30 days. */
  async function expectTableSound(at: number) {
    const items = await scanAll(plaza);
    const works = items.filter((i) => i.itemType === "WORK");
    const held = items.filter((i) => i.pk === "STATS_DUE");
    const workIds = new Set(works.map((w) => w.workId as string));
    for (const marker of held) {
      expect(workIds.has(marker.workId), `marker of a missing work: ${marker.sk}`).toBe(true);
      expect(Object.keys(marker).some((k) => k.startsWith("gsi"))).toBe(false);
    }
    for (const w of works) {
      const id = w.workId as string;
      // A walk after an outside refresh (opening the work) puts the new
      // marker beside the old one, which goes when it comes due.
      const mine = held.filter((m) => m.workId === id);
      expect(mine.length, `markers of ${id}`).toBeGreaterThanOrEqual(1);
      expect(mine.length, `markers of ${id}`).toBeLessThanOrEqual(2);
      if (mine.length > 1) doubled.add(id);
      const next = Math.min(...mine.map((m) => Date.parse(String(m.sk).split("#")[0])));
      expect(next, `next look at ${id}`).toBeLessThanOrEqual(due.markerTimeMs(w as never, at));
      if (hasCounts(w)) {
        for (const m of mine) {
          expect(m.deadline as number, `deadline on a marker of ${id}`)
            .toBeLessThanOrEqual(due.forceDeleteDeadlineMs(w.lastFetchedAt));
        }
      }
      if (isVisible(w)) expect(hasIndexKeys(w), `index keys of ${id}`).toBe(true);
      else expect(hasNoIndexKeys(w), `no index keys on ${id}`).toBe(true);
      // A work its owner unpublished is filed for the daily YouTube check
      // whatever its video's privacy; the other GSI6 lists hold private works.
      if (w.gsi6pk === "YOUTUBE_UNPUBLISHED") expect(isVisible(w), `filed ${id}`).toBe(false);
      else if (w.gsi6pk !== undefined) expect(w.youtubePrivacyStatus).toBe("private");
      if (hasCounts(w)) {
        const fetched = Date.parse(w.lastFetchedAt);
        expect(fetched + 30 * DAY, `counts of ${id} past 30 days`).toBeGreaterThan(at);
        expect(at, `counts of ${id} past the deadline`)
          .toBeLessThanOrEqual(due.forceDeleteDeadlineMs(w.lastFetchedAt));
      }
    }
    const state = await getItem(plaza, { pk: "BATCHSTATE#STATS_SWEEP", sk: "STATE" });
    expect(state?.leaseUntil).toBeUndefined();
  }

  it("refreshes by day 29, deletes by the deadline, leaves scheduled works and repairs index keys", async () => {
    const names = [
      "fresh", "noviews", "flip", "unpublished", "broken", "old",
      "countless", "hidden", "scheduled",
    ] as const;
    type Name = typeof names[number];
    const ids = {} as Record<Name, string>;
    for (const name of names) {
      // One post a day is the free limit; each work posts from its own account.
      const actor = await signIn(plaza, `sweep-${name}`);
      const posted = await post(actor, {
        title: `Sweep ${name}`,
        privacyStatus: name === "scheduled" ? "private" : name === "flip" ? "public" : "unlisted",
        ...(name === "scheduled"
          ? { scheduledPublishAt: iso(Date.now() + 20 * DAY) }
          : {}),
        ...(name === "unpublished" ? { isNiarimPublished: false } : {}),
      });
      expect(posted.register.status, `${name}: ${posted.register.text}`).toBe(201);
      ids[name] = posted.workId;
    }
    await plaza.drain();
    const video = (name: Name) => plaza.youtube.videos.get(ids[name])!;
    // Registration writes each work's first marker.
    for (const name of names) expect(await markerKeysOf(ids[name])).toHaveLength(1);
    expect(await work(ids.scheduled)).toMatchObject({ gsi6pk: "SCHEDULED", youtubePrivacyStatus: "private" });

    // The daily status check hides the work whose video went private.
    video("hidden").privacyStatus = "private";
    await plaza.runYoutubeStatusCheck();
    expect(await work(ids.hidden)).toMatchObject({
      youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_HIDDEN",
    });
    budget.resetYoutubeQuotaBudgetForTest();

    // The counts as fetched at F; `old` was fetched 29.5 days before, and
    // YouTube gives `countless` no counts (its video is gone).
    const F = Math.floor(Date.now() / MINUTE) * MINUTE;
    for (const name of names) {
      await setAttributes(plaza, workKey(ids[name]), { lastFetchedAt: iso(F), likeCount: 4, commentCount: 1 });
    }
    await setAttributes(plaza, workKey(ids.noviews), { viewCount: 500 });
    await setAttributes(plaza, workKey(ids.old), { lastFetchedAt: iso(F - 29.5 * DAY), likeCount: 7 });
    await setAttributes(plaza, workKey(ids.countless), { lastFetchedAt: iso(F - 30 * DAY) });
    await removeAttributes(ids.countless, COUNT_FIELDS);
    video("countless").deleted = true;
    video("old").likeCount = 3;
    // The works from before the markers: none has one yet.
    for (const m of await markers()) {
      await plaza.dynamo("DeleteItem", {
        TableName: plaza.tableName, Key: { pk: { S: m.pk }, sk: { S: m.sk } },
      });
    }
    // A marker left behind by a work that no longer exists.
    await putItem(plaza, { ...due.statsDueMarker("ghostVideo1", F - DAY, F + DAY) });
    await removeAttributes(ids.broken, INDEX_KEYS);
    await plaza.drain();

    // Run 1 (F + 1 h) walks the table: every work gets its marker, the ghost
    // marker goes, the visible work without its keys gets them back, and the
    // marker that is already due (`old`) is settled in the same run.
    let from = statsCalls().length;
    const z0 = F + HOUR;
    const first = await sweep(z0);
    expect(first).toMatchObject({
      passCompleted: true, passWorks: names.length, passMarkers: names.length,
      orphanMarkers: 1, indexesAdded: 1, refreshed: 1, youtubeCalls: 1,
    });
    expect(fetchedSince(from)).toEqual([ids.old]);
    expect(await work(ids.old)).toMatchObject({ lastFetchedAt: iso(z0), likeCount: 3 });
    expect(hasIndexKeys(await work(ids.broken))).toBe(true);
    expect(hasNoIndexKeys(await work(ids.hidden))).toBe(true);
    expect(hasNoIndexKeys(await work(ids.unpublished))).toBe(true);
    const dueAtF = due.refreshDueMs({ lastFetchedAt: iso(F) });
    for (const name of ["fresh", "noviews", "flip", "unpublished", "broken", "hidden", "scheduled"] as const) {
      expect(await markerKeysOf(ids[name])).toEqual([`${iso(dueAtF)}#${ids[name]}`]);
    }
    const slot = due.countlessRetryMs(ids.countless, z0);
    expect(slot).toBeGreaterThan(z0);
    expect(slot).toBeLessThanOrEqual(z0 + 7 * DAY);
    expect(await markerKeysOf(ids.countless)).toEqual([`${iso(slot)}#${ids.countless}`]);
    await expectTableSound(z0);

    // Nothing is read before it is due; the work without counts is asked
    // once a week.
    for (const at of [slot, slot + 7 * DAY]) {
      if (at - MINUTE > z0) {
        const idle = await sweep(at - MINUTE);
        expect(idle).toMatchObject({ dueMarkers: 0, youtubeCalls: 0, passWorks: 0 });
        expect(idle.tableRead).toBeLessThanOrEqual(1);
      }
      from = statsCalls().length;
      expect(await sweep(at)).toMatchObject({ dueMarkers: 1, countless: 1, youtubeCalls: 1 });
      expect(fetchedSince(from)).toEqual([ids.countless]);
      expect(await markerKeysOf(ids.countless)).toEqual([`${iso(at + 7 * DAY)}#${ids.countless}`]);
    }
    await expectTableSound(slot + 7 * DAY);

    // The walk comes again 28 days after the last: a visible work that lost
    // its keys keeps waiting for it, then gets them back.
    await removeAttributes(ids.broken, INDEX_KEYS);
    const beforeWalk = await sweep(F + 28 * DAY);
    expect(beforeWalk).toMatchObject({ passWorks: 0, passCompleted: false });
    expect(hasNoIndexKeys(await work(ids.broken))).toBe(true);
    const walk = await sweep(z0 + 28 * DAY);
    expect(walk).toMatchObject({ passCompleted: true, passWorks: names.length, indexesAdded: 1 });
    const broken = await work(ids.broken);
    expect(broken).toMatchObject({
      gsi2pk: "BOOKMARK_RANKING", gsi2sk: broken.bookmarkCount,
      gsi3pk: `AUTHOR#${broken.authorId}`, gsi3sk: broken.postedAt,
      gsi4pk: "LATEST", gsi4sk: broken.postedAt,
    });
    expect(hasNoIndexKeys(await work(ids.hidden))).toBe(true);
    expect(hasNoIndexKeys(await work(ids.unpublished))).toBe(true);
    await expectTableSound(z0 + 28 * DAY);

    // Day 29: every run of the hour, from two hours before the first work is
    // due until the last deadline has passed.
    video("fresh").viewCount = 1234;
    video("fresh").likeCount = 6;
    video("fresh").commentCount = 2;
    video("noviews").likeCount = 9;
    video("flip").privacyStatus = "unlisted";
    const refreshing = ["fresh", "noviews", "flip", "unpublished", "broken", "old"] as const;
    const expiring = ["hidden", "scheduled"] as const;
    const fetchedAt = {} as Record<Name, string>;
    for (const name of [...refreshing, ...expiring]) fetchedAt[name] = (await work(ids[name])).lastFetchedAt;
    const scheduledBefore = await work(ids.scheduled);
    const refreshedAt = {} as Partial<Record<Name, number>>;
    const expiredAt = {} as Partial<Record<Name, number>>;
    const onGrid = (at: number) => F + Math.ceil((at - F) / HOUR) * HOUR;
    const firstDue = Math.min(...refreshing.map((n) => due.refreshDueMs({ lastFetchedAt: fetchedAt[n] })));
    const lastDeadline = Math.max(
      ...[...refreshing, ...expiring].map((n) => due.forceDeleteDeadlineMs(fetchedAt[n])),
    );
    from = statsCalls().length;
    for (let at = onGrid(firstDue - 2 * HOUR); at <= lastDeadline + HOUR; at += HOUR) {
      const before = Object.fromEntries(await Promise.all(
        names.map(async (n) => [n, await work(ids[n])] as const)));
      await sweep(at);
      for (const name of refreshing) {
        const now = await work(ids[name]);
        if (refreshedAt[name] !== undefined) continue;
        if (at >= due.refreshDueMs({ lastFetchedAt: fetchedAt[name] })) {
          // Refreshed at the first run once due, before the deadline.
          expect(now.lastFetchedAt, `${name} at ${iso(at)}`).toBe(iso(at));
          expect(at).toBeLessThanOrEqual(due.forceDeleteDeadlineMs(fetchedAt[name]));
          refreshedAt[name] = at;
        } else {
          expect(now.lastFetchedAt, `${name} at ${iso(at)}`).toBe(fetchedAt[name]);
          expect(countsOf(now)).toEqual(countsOf(before[name]));
        }
      }
      for (const name of expiring) {
        const now = await work(ids[name]);
        expect(now.lastFetchedAt).toBe(fetchedAt[name]);
        if (at <= due.forceDeleteDeadlineMs(fetchedAt[name])) {
          expect(countsOf(now), `${name} at ${iso(at)}`).toEqual(countsOf(before[name]));
        } else if (expiredAt[name] === undefined) {
          expect(hasCounts(now), `${name} at ${iso(at)}`).toBe(false);
          expiredAt[name] = at;
        }
      }
      await expectTableSound(at);
    }
    for (const name of refreshing) expect(refreshedAt[name], name).toBeDefined();
    for (const name of expiring) {
      expect(expiredAt[name]! - Date.parse(fetchedAt[name])).toBeLessThanOrEqual(30 * DAY);
    }
    expect(await work(ids.fresh)).toMatchObject({ viewCount: 1234, likeCount: 6, commentCount: 2 });
    const noviews = await work(ids.noviews);
    expect(noviews.likeCount).toBe(9);
    expect(noviews.viewCount).toBeUndefined();
    expect(await work(ids.flip)).toMatchObject({ youtubePrivacyStatus: "unlisted", gsi4pk: "LATEST" });
    // Unlisted works are left out of the rankings: the change was marked for
    // the lists' strong re-reads; the works that stayed public were not.
    const marked = await hides.recentlyHiddenWorkIds(refreshedAt.flip!);
    expect(marked.has(ids.flip)).toBe(true);
    expect(marked.has(ids.fresh)).toBe(false);
    expect(marked.has(ids.noviews)).toBe(false);
    for (const name of refreshing) {
      const next = due.refreshDueMs({ lastFetchedAt: iso(refreshedAt[name]!) });
      expect(await markerKeysOf(ids[name])).toEqual([`${iso(next)}#${ids[name]}`]);
    }
    // The scheduled work is never fetched and keeps everything but its counts.
    expect(statsCalls().flatMap((c) => (c.ids ?? "").split(","))).not.toContain(ids.scheduled);
    const scheduledAfter = await work(ids.scheduled);
    const { viewCount: _v, likeCount: _l, commentCount: _c, ...scheduledRest } = scheduledBefore;
    expect(scheduledAfter).toEqual(scheduledRest);
    expect(await work(ids.hidden)).toMatchObject({
      gsi6pk: "YOUTUBE_HIDDEN", youtubePrivacyStatus: "private",
    });
    expect(fetchedSince(from)).toContain(ids.hidden);

    // Day 58: `old` was opened (and so refreshed) a day after the sweep did.
    // YouTube fails until the others' deadline: their counts stay until then
    // and go at the first run after it. Then the day's quota is used up:
    // `old` keeps its counts until its own deadline and loses them after.
    const openedAt = refreshedAt.old! + DAY;
    await setAttributes(plaza, workKey(ids.old), { lastFetchedAt: iso(openedAt), likeCount: 11 });
    const group = ["fresh", "noviews", "flip", "unpublished", "broken"] as const;
    const groupFetched = iso(refreshedAt.fresh!);
    for (const name of group) expect(refreshedAt[name]).toBe(refreshedAt.fresh);
    const groupDeadline = due.forceDeleteDeadlineMs(groupFetched);
    const oldDeadline = due.forceDeleteDeadlineMs(iso(openedAt));
    expect(oldDeadline).toBeGreaterThan(groupDeadline);
    const stopAt = onGrid(groupDeadline + 1);
    const seen = { failed: 0, skipped: 0, quota: 0, rescheduled: 0 };
    let groupExpired: number | undefined;
    let oldExpired: number | undefined;
    for (let at = onGrid(due.refreshDueMs({ lastFetchedAt: groupFetched }) - HOUR);
      at <= oldDeadline + HOUR; at += HOUR) {
      const youtubeDown = at <= stopAt;
      plaza.youtube.statsDown = youtubeDown;
      if (!youtubeDown) await quotaUsedUp(at);
      from = statsCalls().length;
      const run = await sweep(at);
      if (run.fetchFailed) seen.failed++;
      seen.skipped += run.skippedWhileStopped;
      seen.rescheduled += run.rescheduled;
      if (!youtubeDown) {
        expect(run.youtubeCalls).toBe(0);
        expect(statsCalls().length).toBe(from);
        if (run.quotaStopped) seen.quota++;
      }
      for (const name of group) {
        const now = await work(ids[name]);
        expect(now.lastFetchedAt).toBe(groupFetched);
        if (at <= groupDeadline) expect(hasCounts(now), `${name} at ${iso(at)}`).toBe(true);
        else expect(hasCounts(now), `${name} at ${iso(at)}`).toBe(false);
      }
      if (at > groupDeadline && groupExpired === undefined) {
        expect(run.expired).toBe(group.length);
        groupExpired = at;
      }
      const old = await work(ids.old);
      expect(old.lastFetchedAt).toBe(iso(openedAt));
      if (at <= oldDeadline) {
        expect(old.likeCount, `old at ${iso(at)}`).toBe(11);
      } else if (oldExpired === undefined) {
        expect(hasCounts(old)).toBe(false);
        expect(run).toMatchObject({ expired: 1, quotaStopped: true });
        oldExpired = at;
      }
      await expectTableSound(at);
    }
    expect(groupExpired).toBe(stopAt);
    expect(groupExpired! - Date.parse(groupFetched)).toBeLessThanOrEqual(30 * DAY);
    expect(oldExpired).toBeDefined();
    expect(oldExpired! - openedAt).toBeLessThanOrEqual(30 * DAY);
    expect(seen.failed).toBeGreaterThan(0);
    expect(seen.skipped).toBeGreaterThan(0);
    expect(seen.quota).toBeGreaterThan(0);
    expect(seen.rescheduled).toBe(1);
    expect(statsCalls().flatMap((c) => (c.ids ?? "").split(","))).not.toContain(ids.scheduled);
    // Only the opened work had a second marker, and it is gone again.
    expect([...doubled].every((id) => id === ids.old)).toBe(true);
    for (const name of names) expect(await markerKeysOf(ids[name]), name).toHaveLength(1);
    plaza.youtube.statsDown = false;
    await plaza.drain();
    expect(plaza.streamFailures).toEqual([]);
  }, 600_000);
});
