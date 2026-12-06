// A work whose video its owner deleted on YouTube leaves the Work Plaza, end
// to end over HTTP on DynamoDB Local with the stack's own table: the daily
// YouTube status check hides it, asks YouTube's oEmbed whether the video
// still exists, and replaces the work with its ID-only tombstone after two
// "gone" answers at least 24 hours apart. A private video, a video that comes
// back, an oEmbed that does not answer and a missed or repeated day never
// remove a work. A work its owner made private in the app is filed under
// GSI6 YOUTUBE_UNPUBLISHED and removed the same way by the daily check's
// third list; one made private before that list existed (on no list at all)
// is removed by the hourly statistics sweep. Run with
// NIARIM_PLAZA_E2E_DYNAMODB set to a local DynamoDB (see
// test/e2e/README.md); skipped otherwise.
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { getItem, post, signIn, type Actor } from "./e2e/plazaActors";
import type { StatsSweepSummary } from "../src/batch/statsSweep";

const endpoint = localDynamoEndpoint();

/** 04:00 JST [days] JST days from today (the status check's window). */
function morning(days: number): Date {
  const today = new Date(Date.now() + 9 * 3_600_000);
  const day = Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), today.getUTCDate());
  return new Date(day + days * 86_400_000 - 5 * 3_600_000);
}

describe.skipIf(!endpoint)("works whose YouTube video was deleted (local stack)", () => {
  let plaza: LocalPlaza;

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
  }, 120_000);
  afterAll(async () => { await plaza?.stop(); });

  const work = (id: string) => getItem(plaza, { pk: `WORK#${id}`, sk: "META" });
  /** Whether the work was marked in lib/recentHides.ts in the hour of [at]. */
  const markedAt = async (at: Date, id: string) => {
    const hour = new Date(Math.floor(at.getTime() / 3_600_000) * 3_600_000).toISOString();
    return (await getItem(plaza, { pk: `RECENT_HIDES#${hour}`, sk: `WORK#${id}` })) !== undefined;
  };

  it("removes a deleted video's work after two answers a day apart, and nothing else", async () => {
    const author = await signIn(plaza, "gone-author");
    const fan = await signIn(plaza, "gone-fan");
    const ids: Record<string, string> = {};
    for (const name of ["deleted", "private", "back", "silent", "kept"]) {
      // One post a day is the free limit; each name posts from its own account.
      const poster = name === "deleted" ? author : await signIn(plaza, `gone-${name}`);
      const posted = await post(poster, { title: `Gone ${name}`, privacyStatus: "public" });
      expect(posted.register.status).toBe(201);
      ids[name] = posted.workId;
    }
    expect((await fan.post(`/works/${ids.deleted}/bookmark`)).status).toBe(200);
    await plaza.drain();

    const video = (name: string) => plaza.youtube.videos.get(ids[name])!;
    video("deleted").deleted = true;
    video("private").privacyStatus = "private";
    video("back").deleted = true;
    video("silent").deleted = true;
    plaza.youtube.oembedFailures.add(ids.silent);

    // Day 1: every one of them is hidden; the deleted ones are stamped once.
    expect((await plaza.runYoutubeStatusCheck(morning(40))).every((o) => o === "checked")).toBe(true);
    for (const name of ["deleted", "private", "back", "silent"]) {
      expect(await work(ids[name])).toMatchObject({
        itemType: "WORK", youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_HIDDEN",
      });
    }
    const stamped = (await work(ids.deleted)).youtubeGoneAt;
    expect(stamped).toEqual(expect.any(String));
    expect((await work(ids.back)).youtubeGoneAt).toEqual(expect.any(String));
    expect((await work(ids.private)).youtubeGoneAt).toBeUndefined();
    expect((await work(ids.silent)).youtubeGoneAt).toBeUndefined();
    expect(await work(ids.kept)).toMatchObject({ youtubePrivacyStatus: "public", gsi4pk: "LATEST" });
    // The owner's 作品管理 is told that YouTube no longer has the video, in
    // the list and in the single work (owner-only fields).
    expect((await author.get(`/me/works/${ids.deleted}`)).json.work)
      .toMatchObject({ youtubeGoneAt: stamped, youtubePrivacyStatus: "private" });
    expect((await author.get("/me/works")).json.works
      .find((x: any) => x.workId === ids.deleted)?.youtubeGoneAt).toBe(stamped);
    expect((await author.get(`/users/${author.id}/works`)).json.works
      .find((x: any) => x.workId === ids.deleted)?.youtubeGoneAt).toBe(stamped);
    expect((await fan.get(`/users/${author.id}/works`)).json.works
      .find((x: any) => x.workId === ids.deleted)).toBeUndefined();
    // Each hide was marked for the lists' strong re-reads (recentHides.ts).
    for (const name of ["deleted", "private", "back", "silent"]) {
      expect(await markedAt(morning(40), ids[name]), name).toBe(true);
    }
    expect(await markedAt(morning(40), ids.kept)).toBe(false);

    // The video came back on YouTube before the next day.
    video("back").deleted = false;
    // Day 2: less than 24 hours after the first answer, nothing is removed;
    // the video that came back is shown again without its stamp.
    await plaza.runYoutubeStatusCheck(morning(41));
    expect(await work(ids.deleted)).toMatchObject({ itemType: "WORK", youtubeGoneAt: stamped });
    const back = await work(ids.back);
    expect(back).toMatchObject({ itemType: "WORK", youtubePrivacyStatus: "public", gsi4pk: "LATEST" });
    expect(back.youtubeGoneAt).toBeUndefined();

    // Day 3: the second answer, a day after the first, removes the work.
    plaza.youtube.oembedFailures.delete(ids.silent);
    await plaza.runYoutubeStatusCheck(morning(42));
    expect(await work(ids.deleted)).toEqual({
      pk: `WORK#${ids.deleted}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: ids.deleted,
    });
    expect(await getItem(plaza, { pk: `WORK#${ids.deleted}`, sk: "DETAIL" })).toBeUndefined();
    // The removal is marked too, like every write that takes a work off the plaza.
    expect(await markedAt(morning(42), ids.deleted)).toBe(true);
    expect(await markedAt(morning(42), ids.private)).toBe(false);
    expect((await plaza.call("GET", `/works/${ids.deleted}/playback-status`)).json.status).toBe("deleted");
    expect((await plaza.call("GET", `/works/${ids.deleted}/metadata`)).status).toBe(404);
    // A bookmark of it stays in its place without anything of the work, as
    // for an erased account's work, and can be taken off.
    expect((await fan.get(`/users/${fan.id}/bookmarks`)).json.works).toContainEqual(
      expect.objectContaining({ workId: ids.deleted, isUnavailable: true, title: "" }));
    expect((await fan.post(`/works/${ids.deleted}/bookmark`)).json).toMatchObject({ bookmarked: false });
    expect((await fan.get(`/users/${fan.id}/bookmarks`)).json.works).toEqual([]);
    // The private video and the one oEmbed did not answer for stay hidden;
    // the latter got its first stamp now that oEmbed answers.
    expect((await work(ids.private))).toMatchObject({ itemType: "WORK", gsi6pk: "YOUTUBE_HIDDEN" });
    expect((await work(ids.private)).youtubeGoneAt).toBeUndefined();
    const silent = await work(ids.silent);
    expect(silent).toMatchObject({ itemType: "WORK", gsi6pk: "YOUTUBE_HIDDEN" });
    expect(silent.youtubeGoneAt).toEqual(expect.any(String));

    // The same morning again does nothing (the day's pass is done).
    expect(await plaza.runYoutubeStatusCheck(morning(42))).toEqual(["idle"]);

    // An oEmbed outage (the reference video does not answer) changes nothing.
    plaza.youtube.oembedDown = true;
    await plaza.runYoutubeStatusCheck(morning(43));
    expect(await work(ids.silent)).toMatchObject({ itemType: "WORK", youtubeGoneAt: silent.youtubeGoneAt });
    plaza.youtube.oembedDown = false;

    // Days missed in between: the next pass that runs removes it.
    await plaza.runYoutubeStatusCheck(morning(46));
    expect((await work(ids.silent)).itemType).toBe("WORK_TOMBSTONE");
    expect(await markedAt(morning(46), ids.silent)).toBe(true);
    expect((await work(ids.private)).itemType).toBe("WORK");
    expect((await work(ids.back)).itemType).toBe("WORK");
    expect((await work(ids.kept)).itemType).toBe("WORK");
  });

  it("removes a work made private in the app from the daily check's unpublished list", async () => {
    const ids: Record<string, string> = {};
    const owners: Record<string, Actor> = {};
    for (const name of ["unpubDeleted", "unpubPrivate", "unpubBack"]) {
      owners[name] = await signIn(plaza, `unpub-${name}`);
      const posted = await post(owners[name], { title: `Unpub ${name}`, privacyStatus: "public" });
      expect(posted.register.status).toBe(201);
      ids[name] = posted.workId;
      // Off the plaza, and filed for the daily check.
      expect((await owners[name].patch(`/works/${ids[name]}`, { isNiarimPublished: false })).status)
        .toBe(200);
      expect(await work(ids[name])).toMatchObject({ gsi6pk: "YOUTUBE_UNPUBLISHED" });
      expect((await work(ids[name])).gsi4pk).toBeUndefined();
    }
    await plaza.drain();
    const video = (name: string) => plaza.youtube.videos.get(ids[name])!;
    video("unpubDeleted").deleted = true;
    video("unpubPrivate").privacyStatus = "private";
    video("unpubBack").deleted = true;

    // Day 1: the deleted videos move to the hidden list with a first stamp;
    // a private video exists (oEmbed 401), so that work stays where it is.
    await plaza.runYoutubeStatusCheck(morning(50));
    for (const name of ["unpubDeleted", "unpubBack"]) {
      const hidden = await work(ids[name]);
      expect(hidden, name).toMatchObject({ itemType: "WORK", gsi6pk: "YOUTUBE_HIDDEN" });
      expect(hidden.youtubeGoneAt, name).toEqual(expect.any(String));
      expect(await markedAt(morning(50), ids[name]), name).toBe(true);
    }
    const stamped = (await work(ids.unpubDeleted)).youtubeGoneAt;
    expect(await work(ids.unpubPrivate)).toMatchObject({ gsi6pk: "YOUTUBE_UNPUBLISHED" });
    expect((await work(ids.unpubPrivate)).youtubeGoneAt).toBeUndefined();

    // Day 2, under 24 hours after the stamp: nothing is removed. The video
    // that came back loses its stamp and goes back to the unpublished list
    // (its owner still keeps it off the plaza).
    video("unpubBack").deleted = false;
    await plaza.runYoutubeStatusCheck(morning(51));
    expect(await work(ids.unpubDeleted)).toMatchObject({ itemType: "WORK", youtubeGoneAt: stamped });
    const back = await work(ids.unpubBack);
    expect(back).toMatchObject({ itemType: "WORK", gsi6pk: "YOUTUBE_UNPUBLISHED", isNiarimPublished: false });
    expect(back.youtubeGoneAt).toBeUndefined();
    expect(back.gsi4pk).toBeUndefined();

    // Day 3: the second answer removes the work, leaving only its ID.
    await plaza.runYoutubeStatusCheck(morning(52));
    expect(await work(ids.unpubDeleted)).toEqual({
      pk: `WORK#${ids.unpubDeleted}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: ids.unpubDeleted,
    });
    expect(await getItem(plaza, { pk: `WORK#${ids.unpubDeleted}`, sk: "DETAIL" })).toBeUndefined();
    expect((await plaza.call("GET", `/works/${ids.unpubDeleted}/playback-status`)).json.status)
      .toBe("deleted");
    // Its owner can never post the same video again.
    expect((await owners.unpubDeleted.post("/works", { youtubeVideoId: ids.unpubDeleted,
      youtubeAccessToken: owners.unpubDeleted.youtubeToken, title: "Again", description: "",
      isShort: false, isNiarimPublished: true, containsGenerativeAiImageOrVideo: false })).status)
      .toBe(409);
    for (const name of ["unpubPrivate", "unpubBack"]) {
      expect((await work(ids[name])).itemType, name).toBe("WORK");
    }
  }, 120_000);

  it("removes, from the hourly statistics sweep, a work made private before the unpublished list existed", async () => {
    const HOUR = 3_600_000;
    const ids: Record<string, string> = {};
    const owners: Record<string, Actor> = {};
    for (const name of ["offDeleted", "offPrivate", "offBack", "plazaDeleted"]) {
      owners[name] = await signIn(plaza, `sweep-${name}`);
      const posted = await post(owners[name], { title: `Sweep ${name}`, privacyStatus: "public" });
      expect(posted.register.status).toBe(201);
      ids[name] = posted.workId;
    }
    // Three owners made theirs private in the app with an earlier server,
    // which filed them on no list: off the plaza and outside GSI6.
    for (const name of ["offDeleted", "offPrivate", "offBack"]) {
      expect((await owners[name].patch(`/works/${ids[name]}`, { isNiarimPublished: false })).status)
        .toBe(200);
      await plaza.dynamo("UpdateItem", {
        TableName: plaza.tableName,
        Key: { pk: { S: `WORK#${ids[name]}` }, sk: { S: "META" } },
        UpdateExpression: "REMOVE gsi6pk, gsi6sk",
      });
      const off = await work(ids[name]);
      expect(off.gsi4pk).toBeUndefined();
      expect(off.gsi6pk).toBeUndefined();
    }
    await plaza.drain();
    const video = (name: string) => plaza.youtube.videos.get(ids[name])!;
    video("offDeleted").deleted = true;
    video("offPrivate").privacyStatus = "private";
    video("offBack").deleted = true;
    video("plazaDeleted").deleted = true;
    const sweep = async (at: number) => {
      const runs: StatsSweepSummary[] = await plaza.runStatsSweep(new Date(at));
      const sum = (key: "goneAsked" | "goneMarked" | "goneCleared" | "removedWorks") =>
        runs.reduce((total, run) => total + run[key], 0);
      return { goneAsked: sum("goneAsked"), goneMarked: sum("goneMarked"),
        goneCleared: sum("goneCleared"), removedWorks: sum("removedWorks") };
    };

    // The sweep looks at them when their counts are due, 29 days after the post.
    const first = Date.parse((await work(ids.offDeleted)).lastFetchedAt) + 29 * 86_400_000 + 60_000;
    expect(await sweep(first)).toEqual({ goneAsked: 3, goneMarked: 2, goneCleared: 0, removedWorks: 0 });
    expect(await work(ids.offDeleted)).toMatchObject({ itemType: "WORK",
      youtubeGoneAt: new Date(first).toISOString() });
    expect((await work(ids.offBack)).youtubeGoneAt).toEqual(expect.any(String));
    // Private on YouTube (oEmbed 401) exists; a work on the plaza is the daily check's.
    expect((await work(ids.offPrivate)).youtubeGoneAt).toBeUndefined();
    expect(await work(ids.plazaDeleted)).toMatchObject({ itemType: "WORK", gsi4pk: "LATEST" });
    expect((await work(ids.plazaDeleted)).youtubeGoneAt).toBeUndefined();

    // One video comes back on YouTube before the next look, 25 hours later.
    video("offBack").deleted = false;
    const second = first + 25 * HOUR;
    expect(await sweep(second)).toMatchObject({ goneMarked: 0, goneCleared: 1, removedWorks: 1 });
    expect(await work(ids.offDeleted)).toEqual({
      pk: `WORK#${ids.offDeleted}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: ids.offDeleted,
    });
    expect(await getItem(plaza, { pk: `WORK#${ids.offDeleted}`, sk: "DETAIL" })).toBeUndefined();
    expect(await markedAt(new Date(second), ids.offDeleted)).toBe(true);
    expect((await plaza.call("GET", `/works/${ids.offDeleted}/playback-status`)).json.status)
      .toBe("deleted");
    expect((await plaza.call("GET", `/works/${ids.offDeleted}/metadata`)).status).toBe(404);
    // Its owner can never post the same video again.
    expect((await owners.offDeleted.post("/works", { youtubeVideoId: ids.offDeleted,
      youtubeAccessToken: owners.offDeleted.youtubeToken, title: "Again", description: "",
      isShort: false, isNiarimPublished: true, containsGenerativeAiImageOrVideo: false })).status)
      .toBe(409);
    const back = await work(ids.offBack);
    expect(back.itemType).toBe("WORK");
    expect(back.youtubeGoneAt).toBeUndefined();
    for (const name of ["offPrivate", "plazaDeleted"]) {
      expect((await work(ids[name])).itemType, name).toBe("WORK");
    }
  }, 120_000);
});
