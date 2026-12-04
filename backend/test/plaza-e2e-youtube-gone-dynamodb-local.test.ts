// A work whose video its owner deleted on YouTube leaves the Work Plaza, end
// to end over HTTP on DynamoDB Local with the stack's own table: the daily
// YouTube status check hides it, asks YouTube's oEmbed whether the video
// still exists, and replaces the work with its ID-only tombstone after two
// "gone" answers at least 24 hours apart. A private video, a video that comes
// back, an oEmbed that does not answer and a missed or repeated day never
// remove a work. Run with NIARIM_PLAZA_E2E_DYNAMODB set to a local DynamoDB
// (see test/e2e/README.md); skipped otherwise.
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { getItem, post, signIn } from "./e2e/plazaActors";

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
});
