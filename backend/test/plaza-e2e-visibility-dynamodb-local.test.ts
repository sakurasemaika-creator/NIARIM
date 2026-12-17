// Work Plaza end to end over HTTP, on DynamoDB Local with the stack's own
// table: visibility, flags, titles, descriptions and tags, checked in every
// place a work can appear, for the owner, another account and signed-out
// readers, in both directions. Run with NIARIM_PLAZA_E2E_DYNAMODB set to a
// local DynamoDB (see test/e2e/README.md); skipped otherwise.
import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { forgetListedWorks } from "../src/lib/listWorkCache";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import {
  type Actor, getItem, hiddenEverywhere, post, presence, setAttributes, signIn,
} from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();

describe.skipIf(!endpoint)("Work Plaza visibility and flags (local stack)", () => {
  let plaza: LocalPlaza;
  let bob: Actor;

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    bob = await signIn(plaza, "bob");
  }, 120_000);
  afterAll(async () => { await plaza?.stop(); });

  // The free plan posts once per YouTube quota day, so each scenario posts as
  // a new account (the quota itself is covered by the posting scenarios).
  let author: Actor;
  // DynamoDB Local + the HTTP stack can exceed Vitest's 5s hook default on CI.
  beforeEach(async () => { author = await signIn(plaza, "author"); }, 60_000);
  const work = (workId: string, title: string, tag?: string) =>
    ({ workId, authorId: author.id, title, tag });

  it("a published work is everywhere; unpublish hides it everywhere; publish again brings it back with its bookmarks", async () => {
    const posted = await post(author, { title: "Round Trip Cat", privacyStatus: "public" });
    expect(posted.register.status).toBe(201);
    const w = work(posted.workId, "Round Trip Cat");
    expect(await bob.post(`/works/${w.workId}/bookmark`)).toMatchObject({ status: 200 });
    expect(await bob.post(`/works/${w.workId}/repost`)).toMatchObject({ status: 200 });

    for (const reader of [undefined, bob, author]) {
      const p = await presence(plaza, w, reader);
      expect(p, reader?.name ?? "signed out").toMatchObject({
        latest: true, searchTitle: true, authorPage: true, rankingAll: true,
        rankingBookmarks: true, rankingVisibility: true, metadata: 200, playback: "available",
      });
      expect(Object.values(p.rankingPeriods).every(Boolean)).toBe(true);
    }

    const off = await author.patch(`/works/${w.workId}`, { isNiarimPublished: false });
    expect(off.status).toBe(200);
    expect(off.json.work.isNiarimPublished).toBe(false);
    for (const reader of [undefined, bob, author]) {
      const p = await presence(plaza, w, reader);
      expect(hiddenEverywhere(p), `${reader?.name ?? "signed out"} ${JSON.stringify(p)}`).toBe(true);
    }
    // The owner still has it in "my works"; other places redact it.
    const mine = await author.get("/me/works");
    expect(mine.json.works.find((x: any) => x.workId === w.workId)).toMatchObject({ isNiarimPublished: false });
    const ownerAuthorPage = await author.get(`/users/${author.id}/works`);
    expect(ownerAuthorPage.json.works.map((x: any) => x.workId)).toContain(w.workId);
    expect((await plaza.call("GET", `/works/${w.workId}/metadata`)).status).toBe(404);
    expect((await bob.get(`/works/${w.workId}/metadata`)).status).toBe(404);
    expect((await author.get(`/works/${w.workId}/metadata`)).status).toBe(200);
    const bobBookmarks = await bob.get("/me/bookmarks");
    expect(bobBookmarks.json.works.find((x: any) => x.workId === w.workId))
      .toMatchObject({ isUnavailable: true, title: "" });
    const bobReposts = await plaza.call("GET", `/users/${bob.id}/reposts`);
    expect(JSON.stringify(bobReposts.json)).not.toContain("Round Trip Cat");
    // Nobody can bookmark, repost or report it while it is hidden.
    const carol = await signIn(plaza, "carol");
    expect((await carol.post(`/works/${w.workId}/bookmark`)).status).toBe(404);
    expect((await carol.post(`/works/${w.workId}/repost`)).status).toBe(404);
    expect((await carol.post("/reports", { workId: w.workId, reason: "spam" })).status).toBe(404);

    const on = await author.patch(`/works/${w.workId}`, { isNiarimPublished: true });
    expect(on.status).toBe(200);
    for (const reader of [undefined, bob]) {
      const p = await presence(plaza, w, reader);
      expect(p).toMatchObject({ latest: true, searchTitle: true, authorPage: true, rankingAll: true,
        rankingVisibility: true, metadata: 200 });
      expect(Object.values(p.rankingPeriods).every(Boolean)).toBe(true);
    }
    const ranked = (await plaza.call("GET", "/ranking/all")).json.works.find((x: any) => x.workId === w.workId);
    expect(ranked.bookmarkCount).toBe(1);
    expect((await bob.get("/me/bookmarks")).json.works.find((x: any) => x.workId === w.workId))
      .toMatchObject({ title: "Round Trip Cat" });
  }, 60_000);

  it("a work registered unpublished is only in the owner's lists until it is published", async () => {
    const posted = await post(author, { title: "Quiet Start", isNiarimPublished: false, privacyStatus: "public" });
    expect(posted.register.status).toBe(201);
    const w = work(posted.workId, "Quiet Start");
    expect(hiddenEverywhere(await presence(plaza, w))).toBe(true);
    expect(hiddenEverywhere(await presence(plaza, w, bob))).toBe(true);
    expect((await author.get("/me/works")).json.works.map((x: any) => x.workId)).toContain(w.workId);
    expect((await author.patch(`/works/${w.workId}`, { isNiarimPublished: true })).status).toBe(200);
    expect(await presence(plaza, w)).toMatchObject({ latest: true, authorPage: true, rankingAll: true });
  });

  it("YouTube private and deleted states hide the work whatever the NIARIM setting, and come back when YouTube is visible again", async () => {
    const posted = await post(author, { title: "Private On YouTube", privacyStatus: "private" });
    expect(posted.register.status).toBe(201);
    const w = work(posted.workId, "Private On YouTube");
    expect(hiddenEverywhere(await presence(plaza, w))).toBe(true);
    const owner = (await author.get(`/me/works/${w.workId}`)).json.work;
    expect(owner).toMatchObject({ youtubePrivacyStatus: "private", isNiarimPublished: true });
    // Publishing on NIARIM cannot reveal a private YouTube video.
    expect((await author.patch(`/works/${w.workId}`, { isNiarimPublished: true })).status).toBe(200);
    expect(hiddenEverywhere(await presence(plaza, w))).toBe(true);

    // An unlisted video is public on NIARIM.
    author = await signIn(plaza, "author");
    const unlisted = await post(author, { title: "Unlisted Is Fine", privacyStatus: "unlisted" });
    expect(await presence(plaza, work(unlisted.workId, "Unlisted Is Fine"))).toMatchObject({ latest: true });

    // The playback check follows YouTube: deleted on YouTube -> "deleted"/"unavailable".
    plaza.youtube.videos.get(unlisted.workId)!.deleted = true;
    const status = (await plaza.call("GET", `/works/${unlisted.workId}/playback-status`)).json.status;
    expect(["deleted", "unavailable"]).toContain(status);
  });

  it("a scheduled release stays private until YouTube confirms it public, then appears everywhere and notifies the owner", async () => {
    await author.put(`/users/${author.id}/push-token`, {
      token: "fcm-author-scheduled", platform: "android", enabled: true,
      localizedNotifications: true, deviceHandledNotices: true,
    });
    const at = new Date(Date.now() + 10 * 60_000).toISOString().replace(/\.\d{3}Z$/, ".000Z");
    const posted = await post(author, { title: "Later Today", privacyStatus: "private", scheduledPublishAt: at });
    expect(posted.register.status).toBe(201);
    const w = work(posted.workId, "Later Today");
    expect(hiddenEverywhere(await presence(plaza, w))).toBe(true);
    expect((await author.get(`/me/works/${w.workId}`)).json.work.scheduledPublishAt).toBe(at);

    // Time passes: the release is due, but YouTube still says private.
    const past = new Date(Date.now() - 60_000).toISOString();
    await setAttributes(plaza, { pk: `WORK#${w.workId}`, sk: "META" }, { scheduledPublishAt: past, gsi6sk: past });
    await plaza.runScheduledRelease();
    expect(hiddenEverywhere(await presence(plaza, w))).toBe(true);
    // YouTube publishes it; the release looks again after its retry time.
    plaza.youtube.videos.get(w.workId)!.privacyStatus = "public";
    expect(await getItem(plaza, { pk: `WORK#${w.workId}`, sk: "META" }))
      .toMatchObject({ gsi6pk: "SCHEDULED" });
    await setAttributes(plaza, { pk: `WORK#${w.workId}`, sk: "META" }, { gsi6sk: past });
    await plaza.runScheduledRelease();
    const p = await presence(plaza, w);
    expect(p).toMatchObject({ latest: true, authorPage: true, rankingAll: true });
    await plaza.drain();
    expect(plaza.fcm.messages.some((m) => m.message.token === "fcm-author-scheduled" &&
      m.message.data?.type === "scheduledRelease" && m.message.data?.targetRoute === `/community/work/${w.workId}`)).toBe(true);
    expect(plaza.streamFailures).toEqual([]);
  });

  it("orientation (isShort) and the AI disclosure change in every list, in both directions, without touching publication", async () => {
    const posted = await post(author, { title: "Turns Around", privacyStatus: "public" });
    const w = work(posted.workId, "Turns Around");
    const pick = async (path: string, reader?: Actor) => {
      const r = await plaza.call("GET", path, reader ? { auth: reader.auth() } : {});
      return r.json.works.find((x: any) => x.workId === w.workId);
    };
    const lists = ["/works/latest", `/users/${author.id}/works?public=true`, "/ranking/all"];
    for (const [isShort, ai] of [[true, true], [false, false], [true, false]] as const) {
      const r = await author.patch(`/works/${w.workId}`, { isShort, containsGenerativeAiImageOrVideo: ai });
      expect(r.status).toBe(200);
      for (const path of lists) {
        for (const reader of [undefined, bob]) {
          expect(await pick(path, reader), `${path} ${reader?.name}`)
            .toMatchObject({ isShort, containsGenerativeAiImageOrVideo: ai, isNiarimPublished: true });
        }
      }
      expect((await author.get("/me/works")).json.works.find((x: any) => x.workId === w.workId))
        .toMatchObject({ isShort, containsGenerativeAiImageOrVideo: ai });
    }
    // Only the owner may change flags; bad values are refused.
    expect((await bob.patch(`/works/${w.workId}`, { isShort: false })).status).toBe(403);
    expect((await plaza.call("PATCH", `/works/${w.workId}`, { body: { isShort: false } })).status).toBe(401);
    expect((await author.patch(`/works/${w.workId}`, { isShort: "yes" })).status).toBe(400);
    expect((await author.patch(`/works/${w.workId}`, { containsGenerativeAiImageOrVideo: 1 })).status).toBe(400);
  });

  it("title and description edits are searchable at once; the old title is not; limits match the create rules", async () => {
    const posted = await post(author, { title: "Old Name", description: "first words", privacyStatus: "public" });
    const w = work(posted.workId, "Old Name");
    expect((await plaza.call("GET", `/works/${w.workId}/metadata`)).json).toMatchObject({ description: "first words" });
    const edit = await author.patch(`/works/${w.workId}/metadata`, { title: "Brand New Name", description: "second words" });
    expect(edit.status).toBe(200);
    expect(await presence(plaza, { ...w, title: "Brand New Name" })).toMatchObject({ searchTitle: true });
    expect((await presence(plaza, w)).searchTitle).toBe(false);
    expect((await plaza.call("GET", `/works/${w.workId}/metadata`)).json).toMatchObject({
      title: "Brand New Name", description: "second words" });
    expect((await plaza.call("GET", "/ranking/all")).json.works.find((x: any) => x.workId === w.workId).title)
      .toBe("Brand New Name");
    // Not the owner / signed out / invalid.
    expect((await bob.patch(`/works/${w.workId}/metadata`, { title: "x", description: "" })).status).toBe(403);
    expect((await author.patch(`/works/${w.workId}/metadata`, { title: " ", description: "" })).status).toBe(400);
    expect((await author.patch(`/works/${w.workId}/metadata`, { title: "a".repeat(101), description: "" })).status).toBe(400);
    expect((await author.patch(`/works/${w.workId}/metadata`, { title: "ok", description: "d".repeat(2001) })).status).toBe(400);
    // PATCH /works/{id} keeps the same 100-character title limit as posting and the metadata edit.
    expect((await author.patch(`/works/${w.workId}`, { title: "t".repeat(101) })).status).toBe(400);
    expect((await author.patch(`/works/${w.workId}`, { title: "t".repeat(100) })).status).toBe(200);
  });

  it("tags: anyone adds, owner locks, locked tags resist removal and renames by others; tag search follows every change", async () => {
    const posted = await post(author, { title: "Tag Garden" });
    const w = work(posted.workId, "Tag Garden");
    const tags = (r: any) => r.json.work;
    expect(tags(await author.patch(`/works/${w.workId}/tags`, { action: "add", tag: "sunset" })))
      .toMatchObject({ tags: ["sunset"] });
    expect(tags(await bob.patch(`/works/${w.workId}/tags`, { action: "add", tag: "cats" })))
      .toMatchObject({ tags: ["sunset", "cats"] });
    expect(await presence(plaza, { ...w, tag: "cats" })).toMatchObject({ searchTag: true });
    expect((await presence(plaza, { ...w, tag: "cat" })).searchTag).toBe(false); // exact
    expect((await plaza.call("GET", "/works/latest?tagMode=true&q=cat")).json.works.map((x: any) => x.workId))
      .toContain(w.workId); // partial
    expect((await plaza.call("GET", `/works/latest?q=${encodeURIComponent("tag -cats")}`)).json.works
      .map((x: any) => x.workId)).not.toContain(w.workId); // negative term

    // Lock: owner only.
    expect((await bob.patch(`/works/${w.workId}/tags`, { action: "lock", tag: "cats" })).status).toBe(403);
    expect(tags(await author.patch(`/works/${w.workId}/tags`, { action: "lock", tag: "cats" })))
      .toMatchObject({ lockedTags: ["cats"] });
    expect((await bob.patch(`/works/${w.workId}/tags`, { action: "remove", tag: "cats" })).status).toBe(403);
    expect((await author.patch(`/works/${w.workId}/tags`, { action: "remove", tag: "cats" })).status).toBe(403);
    expect((await bob.patch(`/works/${w.workId}/tags`, { action: "rename", tag: "cats", newTag: "dogs" })).status).toBe(403);
    expect(tags(await author.patch(`/works/${w.workId}/tags`, { action: "rename", tag: "cats", newTag: "kittens" })))
      .toMatchObject({ tags: ["sunset", "kittens"], lockedTags: ["kittens"] });
    expect((await presence(plaza, { ...w, tag: "cats" })).searchTag).toBe(false);
    expect((await presence(plaza, { ...w, tag: "kittens" })).searchTag).toBe(true);
    expect(tags(await author.patch(`/works/${w.workId}/tags`, { action: "unlock", tag: "kittens" })))
      .toMatchObject({ lockedTags: [] });
    expect(tags(await bob.patch(`/works/${w.workId}/tags`, { action: "remove", tag: "kittens" })))
      .toMatchObject({ tags: ["sunset"] });
    // Invalid input and permissions.
    expect((await plaza.call("PATCH", `/works/${w.workId}/tags`, { body: { action: "add", tag: "x" } })).status).toBe(401);
    expect((await bob.patch(`/works/${w.workId}/tags`, { action: "add", tag: "" })).status).toBe(400);
    expect((await bob.patch(`/works/${w.workId}/tags`, { action: "explode", tag: "x" })).status).toBe(400);
    expect((await author.patch(`/works/${w.workId}/tags`, { action: "lock", tag: "missing" })).status).toBe(400);
    // Tags of a hidden work cannot be changed by others, and search does not find it.
    await author.patch(`/works/${w.workId}`, { isNiarimPublished: false });
    expect((await bob.patch(`/works/${w.workId}/tags`, { action: "add", tag: "hidden" })).status).toBe(404);
    expect((await presence(plaza, { ...w, tag: "sunset" })).searchTag).toBe(false);
    await author.patch(`/works/${w.workId}`, { isNiarimPublished: true });
    expect((await presence(plaza, { ...w, tag: "sunset" })).searchTag).toBe(true);
  });

  it("search by title, author name, quotes and exact match, and the tag-only mode", async () => {
    const posted = await post(author, { title: "Blue Whale Song" });
    const ids = async (q: string, extra = "") =>
      (await plaza.call("GET", `/works/latest?q=${encodeURIComponent(q)}${extra}`)).json.works.map((x: any) => x.workId);
    expect(await ids("whale")).toContain(posted.workId);
    expect(await ids("WHALE")).toContain(posted.workId);
    expect(await ids(posted.register.json.work.channelName)).toContain(posted.workId); // author name
    expect(await ids("\"blue whale\"")).toContain(posted.workId);
    expect(await ids("whale", "&exact=true")).not.toContain(posted.workId);
    expect(await ids("blue whale song", "&exact=true")).not.toContain(posted.workId); // three terms, each exact
    expect(await ids("\"blue whale song\"", "&exact=true")).toContain(posted.workId);
    expect(await ids("whale", "&tagMode=true")).not.toContain(posted.workId);
    expect(await ids("-whale")).not.toContain(posted.workId);
  });

  it("YouTube comments and the playback check follow the work's visibility", async () => {
    const posted = await post(author, { title: "Comments Here" });
    expect((await plaza.call("GET", `/works/${posted.workId}/youtube-comments?limit=100`)).status).toBe(200);
    expect((await plaza.call("GET", `/works/${posted.workId}/playback-status`)).json.status).toBe("available");
    await author.patch(`/works/${posted.workId}`, { isNiarimPublished: false });
    expect((await plaza.call("GET", `/works/${posted.workId}/youtube-comments?limit=100`)).status).toBe(404);
    expect((await bob.get(`/works/${posted.workId}/youtube-comments?limit=100`)).status).toBe(404);
    expect((await plaza.call("GET", `/works/${posted.workId}/playback-status`)).json.status).not.toBe("available");
    await author.patch(`/works/${posted.workId}`, { isNiarimPublished: true });
    expect((await plaza.call("GET", `/works/${posted.workId}/youtube-comments?limit=100`)).status).toBe(200);
    // YouTube makes it private: NIARIM's check notices without the owner doing anything.
    plaza.youtube.videos.get(posted.workId)!.privacyStatus = "private";
    expect((await plaza.call("GET", `/works/${posted.workId}/playback-status`)).json.status).not.toBe("available");
  });

  it("the bookmark ranking score stays equal to the bookmark count across moderation hiding", async () => {
    const posted = await post(author, { title: "Counted Right" });
    const carol = await signIn(plaza, "carol2");
    const dave = await signIn(plaza, "dave2");
    for (const who of [bob, carol, dave]) await who.post(`/works/${posted.workId}/bookmark`);
    const key = { pk: `WORK#${posted.workId}`, sk: "META" };
    expect(await getItem(plaza, key)).toMatchObject({ bookmarkCount: 3, gsi2sk: 3 });
    // A moderator hides the work; two readers take their bookmarks back meanwhile.
    await setAttributes(plaza, key, { moderationHidden: true });
    await bob.post(`/works/${posted.workId}/bookmark`);
    await carol.post(`/works/${posted.workId}/bookmark`);
    await setAttributes(plaza, key, { moderationHidden: false });
    const item = await getItem(plaza, key);
    expect(item.bookmarkCount).toBe(1);
    expect(item.gsi2sk).toBe(item.bookmarkCount);
  });

  it("the daily YouTube status check takes works off the plaza when YouTube no longer shows the video, and brings them back", async () => {
    const gone = await post(author, { title: "Gone From YouTube", privacyStatus: "public" });
    const hiddenAuthor = await signIn(plaza, "hidden-author");
    const quiet = await post(hiddenAuthor, { title: "Quiet On YouTube", privacyStatus: "public" });
    const moderatedAuthor = await signIn(plaza, "moderated-author");
    const moderated = await post(moderatedAuthor, { title: "Moderated Meanwhile", privacyStatus: "public" });
    for (const p of [gone, quiet, moderated]) expect(p.register.status).toBe(201);
    const wGone = work(gone.workId, "Gone From YouTube");
    const wQuiet = { workId: quiet.workId, authorId: hiddenAuthor.id, title: "Quiet On YouTube" };
    const wModerated = { workId: moderated.workId, authorId: moderatedAuthor.id, title: "Moderated Meanwhile" };
    await bob.post(`/works/${quiet.workId}/bookmark`);
    await setAttributes(plaza, { pk: `WORK#${moderated.workId}`, sk: "META" }, { moderationHidden: true });

    plaza.youtube.videos.get(gone.workId)!.deleted = true;
    plaza.youtube.videos.get(quiet.workId)!.privacyStatus = "private";
    plaza.youtube.videos.get(moderated.workId)!.privacyStatus = "private";
    const callsBefore = plaza.youtube.calls.length;
    expect((await plaza.runYoutubeStatusCheck()).every((o) => o === "checked")).toBe(true);
    // Status only, one call per page of up to 49 works plus the reference
    // video. oEmbed (no key, no quota) is asked only about videos that
    // videos.list does not show with the key (deleted or private), and about
    // the reference video.
    const checkCalls = plaza.youtube.calls.slice(callsBefore);
    const listCalls = checkCalls.filter((c) => c.method === "videos.list");
    expect(listCalls.every((c) => c.auth === "key")).toBe(true);
    expect(listCalls.every((c) => (c.ids ?? "").split(",").length <= 50)).toBe(true);
    const oembedCalls = checkCalls.filter((c) => c.method !== "videos.list");
    expect(oembedCalls.every((c) => c.method === "oembed" && c.auth === "none")).toBe(true);
    const listed = (id: string) => {
      const v = plaza.youtube.videos.get(id);
      return !!v && !v.deleted && v.privacyStatus !== "private";
    };
    expect(oembedCalls.filter((c) => c.ids !== "jNQXAC9IVRw" && listed(c.ids!))).toEqual([]);
    expect(oembedCalls.map((c) => c.ids)).toEqual(expect.arrayContaining([gone.workId, quiet.workId]));

    for (const w of [wGone, wQuiet, wModerated]) {
      for (const reader of [undefined, bob]) {
        const p = await presence(plaza, w, reader);
        expect(hiddenEverywhere(p), `${w.title} ${JSON.stringify(p)}`).toBe(true);
      }
      expect((await plaza.call("GET", `/works/${w.workId}/metadata`)).status).toBe(404);
    }
    expect((await plaza.call("GET", `/works/${gone.workId}/playback-status`)).json.status).toBe("unavailable");
    // The owner sees the app's existing "hidden while YouTube is private" state.
    expect((await author.get(`/me/works/${gone.workId}`)).json.work).toMatchObject({
      isNiarimPublished: true, youtubePrivacyStatus: "private", youtubeHiddenReason: "unavailable",
    });
    expect((await bob.get("/me/bookmarks")).json.works.find((x: any) => x.workId === quiet.workId))
      .toMatchObject({ isUnavailable: true, title: "" });
    expect(await getItem(plaza, { pk: `WORK#${quiet.workId}`, sk: "META" }))
      .toMatchObject({ gsi6pk: "YOUTUBE_HIDDEN", bookmarkCount: 1 });

    // YouTube shows two of them again; the next day's pass brings back the
    // one nothing else hides, with its bookmark. The moderation hide stays.
    // (Public videos: only public works are ranked, decision A 2026-12-03.)
    plaza.youtube.videos.get(quiet.workId)!.privacyStatus = "public";
    plaza.youtube.videos.get(moderated.workId)!.privacyStatus = "public";
    await plaza.runYoutubeStatusCheck();
    expect(await presence(plaza, wQuiet, bob)).toMatchObject({
      latest: true, searchTitle: true, authorPage: true, rankingAll: true, rankingBookmarks: true,
      rankingVisibility: true, metadata: 200, playback: "available",
    });
    const ranked = (await plaza.call("GET", "/ranking/bookmarks")).json.works.find((x: any) => x.workId === quiet.workId);
    expect(ranked.bookmarkCount).toBe(1);
    expect(hiddenEverywhere(await presence(plaza, wModerated))).toBe(true);
    expect(hiddenEverywhere(await presence(plaza, wGone))).toBe(true);
    expect((await moderatedAuthor.get(`/me/works/${moderated.workId}`)).json.work)
      .toMatchObject({ youtubePrivacyStatus: "public" });
    // Lifting the moderation hide later shows it as usual. (Written straight
    // to the table here: the admin's unhide through this Lambda's client
    // forgets the copy it remembers for lists, lib/listWorkCache.ts; other
    // Lambdas show the work within 30 seconds.)
    await setAttributes(plaza, { pk: `WORK#${moderated.workId}`, sk: "META" }, { moderationHidden: false });
    forgetListedWorks([moderated.workId]);
    expect(await presence(plaza, wModerated)).toMatchObject({ latest: true, authorPage: true, rankingAll: true });
    // Heavy local-stack test (3 posts, 2 status-check passes): the
    // default 5000ms timeout flakes in CI.
  }, 60_000);

  it("opening a work whose video YouTube no longer shows takes it off the plaza at once", async () => {
    const posted = await post(author, { title: "Opened After Removal", privacyStatus: "public" });
    const w = work(posted.workId, "Opened After Removal");
    const key = { pk: `WORK#${posted.workId}`, sk: "META" };
    // Registered two hours ago (a just-registered work is given an hour).
    await setAttributes(plaza, key, { createdAt: new Date(Date.now() - 2 * 3_600_000).toISOString() });
    plaza.youtube.videos.get(posted.workId)!.deleted = true;
    expect((await plaza.call("GET", `/works/${posted.workId}/playback-status`)).json.status).toBe("unavailable");
    expect(hiddenEverywhere(await presence(plaza, w))).toBe(true);
    expect(await getItem(plaza, key)).toMatchObject({ youtubePrivacyStatus: "private", youtubeHiddenReason: "unavailable" });

    // A failing YouTube answer changes nothing.
    plaza.youtube.videos.get(posted.workId)!.deleted = false;
    const realFetch = globalThis.fetch;
    globalThis.fetch = (async (input: string | URL | Request, init?: RequestInit) =>
      String(input).includes("/youtube/v3/videos")
        ? new Response(JSON.stringify({ error: { code: 403 } }), { status: 403 })
        : realFetch(input, init)) as typeof fetch;
    try {
      expect((await plaza.call("GET", `/works/${posted.workId}/playback-status`)).json.status).toBe("unavailable");
      expect(await getItem(plaza, key)).toMatchObject({ youtubePrivacyStatus: "private" });
    } finally {
      globalThis.fetch = realFetch;
    }
    // YouTube shows it again: opening it brings it back.
    expect((await plaza.call("GET", `/works/${posted.workId}/playback-status`)).json.status).toBe("available");
    expect(await presence(plaza, w)).toMatchObject({ latest: true, authorPage: true, rankingAll: true });
  });
});
