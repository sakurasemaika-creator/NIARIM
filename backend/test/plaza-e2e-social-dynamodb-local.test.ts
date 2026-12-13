// Work Plaza end to end over HTTP on DynamoDB Local: bookmarks (all-time and
// period rankings), reposts (the following feed), follows, blocks, and the
// milestone notifications the stream sends for them.
// Run with NIARIM_PLAZA_E2E_DYNAMODB (see test/e2e/README.md).
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, type Reply, getItem, post, presence, setAttributes, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();

describe.skipIf(!endpoint)("Work Plaza bookmarks, reposts, follows and blocks (local stack)", () => {
  let plaza: LocalPlaza;
  beforeAll(async () => { plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start(); }, 120_000);
  afterAll(async () => { await plaza?.stop(); });

  const rankOf = async (path: string, workId: string, reader?: Actor) => {
    const r = await plaza.call("GET", path, reader ? { auth: reader.auth() } : {});
    expect(r.status).toBe(200);
    return r.json.works.find((w: any) => w.workId === workId);
  };

  it("bookmarks count once per account, rank the work, show in the bookmarker's own list only, and undo cleanly", async () => {
    const a = await signIn(plaza, "bmauthor");
    const posted = await post(a, { title: "Bookmark Me", privacyStatus: "public" });
    const fans = [await signIn(plaza, "fan1"), await signIn(plaza, "fan2")];
    for (const f of fans) expect((await f.post(`/works/${posted.workId}/bookmark`)).json).toEqual({ bookmarked: true });
    expect((await rankOf("/ranking/all", posted.workId)).bookmarkCount).toBe(2);
    for (const p of ["daily", "weekly", "monthly", "yearly"]) {
      expect((await rankOf(`/ranking/${p}`, posted.workId)).periodBookmarkCount, p).toBe(2);
    }
    // The authenticated account selects its own private list; a different
    // account can only read its own list and cannot supply another user's ID.
    expect((await fans[0].get("/me/bookmarks")).json.works.map((w: any) => w.workId)).toContain(posted.workId);
    expect((await fans[1].get("/me/bookmarks")).json.works.map((w: any) => w.workId)).toContain(posted.workId);
    expect((await plaza.call("GET", "/me/bookmarks")).status).toBe(401);
    expect((await fans[1].get(`/users/${fans[0].id}/bookmarks`)).status).toBe(404);
    // Undo.
    expect((await fans[0].post(`/works/${posted.workId}/bookmark`)).json).toEqual({ bookmarked: false });
    expect((await rankOf("/ranking/all", posted.workId)).bookmarkCount).toBe(1);
    expect((await rankOf("/ranking/daily", posted.workId)).periodBookmarkCount).toBe(1);
    expect(await getItem(plaza, { pk: `WORK#${posted.workId}`, sk: "META" }))
      .toMatchObject({ bookmarkCount: 1, gsi2sk: 1 });
    // The same account may bookmark again after removing its active record.
    expect((await fans[0].post(`/works/${posted.workId}/bookmark`)).json)
      .toEqual({ bookmarked: true });
    expect((await rankOf("/ranking/all", posted.workId)).bookmarkCount).toBe(2);
    expect((await fans[0].get("/me/bookmarks")).json.works
      .filter((w: any) => w.workId === posted.workId)).toHaveLength(1);
    // The author may bookmark their own work too; signed out may not.
    expect((await a.post(`/works/${posted.workId}/bookmark`)).status).toBe(200);
    expect((await plaza.call("POST", `/works/${posted.workId}/bookmark`)).status).toBe(401);
    expect((await fans[1].post("/works/AAAAAAAAAAA/bookmark")).status).toBe(404);
  });

  it("the bookmark ranking orders by bookmarks and, ascending, from the fewest", async () => {
    const authors = [await signIn(plaza, "r1"), await signIn(plaza, "r2"), await signIn(plaza, "r3")];
    const works: string[] = [];
    for (const [i, a] of authors.entries()) works.push((await post(a, { title: `Ranked ${i}`, privacyStatus: "public" })).workId);
    const fans: Actor[] = [];
    for (let i = 0; i < 3; i++) fans.push(await signIn(plaza, `rf${i}`));
    // works[2] gets 3, works[0] gets 2, works[1] gets 1.
    for (const f of fans) await f.post(`/works/${works[2]}/bookmark`);
    for (const f of fans.slice(0, 2)) await f.post(`/works/${works[0]}/bookmark`);
    await fans[0].post(`/works/${works[1]}/bookmark`);
    const order = (r: any) => r.json.works.map((w: any) => w.workId).filter((id: string) => works.includes(id));
    expect(order(await plaza.call("GET", "/ranking/all"))).toEqual([works[2], works[0], works[1]]);
    expect(order(await plaza.call("GET", "/ranking/weekly"))).toEqual([works[2], works[0], works[1]]);
    const asc = order(await plaza.call("GET", "/ranking/all?ascending=true"));
    expect(asc.indexOf(works[1])).toBeLessThan(asc.indexOf(works[2]));
    expect((await plaza.call("GET", "/ranking/hourly")).status).toBe(400);
    expect((await plaza.call("GET", "/ranking/all?cursor=7")).status).toBe(400);
  });

  it("reposts are public, feed the following tab, disappear when the work is hidden and come back", async () => {
    const a = await signIn(plaza, "rpauthor");
    const posted = await post(a, { title: "Pass It On" });
    const r = await signIn(plaza, "reposter");
    expect((await r.post(`/works/${posted.workId}/repost`)).json).toEqual({ reposted: true });
    const feed = async () => (await plaza.call("GET", `/users/${r.id}/reposts`)).json.reposts.map((x: any) => x.work.workId);
    expect(await feed()).toContain(posted.workId);
    expect((await rankOf("/works/latest", posted.workId)).repostCount).toBe(1);
    await a.patch(`/works/${posted.workId}`, { isNiarimPublished: false });
    expect(await feed()).not.toContain(posted.workId);
    await a.patch(`/works/${posted.workId}`, { isNiarimPublished: true });
    expect(await feed()).toContain(posted.workId);
    expect((await r.post(`/works/${posted.workId}/repost`)).json).toEqual({ reposted: false });
    expect(await feed()).not.toContain(posted.workId);
    expect((await rankOf("/works/latest", posted.workId)).repostCount).toBe(0);
    // The same account may repost again after removing its active record.
    expect((await r.post(`/works/${posted.workId}/repost`)).json).toEqual({ reposted: true });
    expect(await feed()).toContain(posted.workId);
    expect((await rankOf("/works/latest", posted.workId)).repostCount).toBe(1);
    expect((await plaza.call("GET", `/users/${r.id}/reposts?cursor=3`)).status).toBe(400);
  });

  it("follow and unfollow update both counters and the owner-only lists; following yourself is refused", async () => {
    const a = await signIn(plaza, "star");
    const b = await signIn(plaza, "follower");
    expect((await b.post(`/users/${a.id}/follow`)).json).toEqual({ following: true });
    expect((await plaza.call("GET", `/users/${a.id}/social-counts`)).json).toMatchObject({ followerCount: 1 });
    expect((await plaza.call("GET", `/users/${b.id}/social-counts`)).json).toMatchObject({ followingCount: 1 });
    expect((await b.get(`/users/${b.id}/following`)).json.following.map((u: any) => u.id ?? u.niarimUserId ?? u.userId ?? u))
      .toEqual(expect.arrayContaining([expect.anything()]));
    expect(JSON.stringify((await b.get(`/users/${b.id}/following`)).json)).toContain(a.id);
    expect(JSON.stringify((await a.get(`/users/${a.id}/followers`)).json)).toContain(b.id);
    expect((await a.get(`/users/${b.id}/following`)).status).toBe(403);
    expect((await b.get(`/users/${a.id}/followers`)).status).toBe(403);
    expect((await a.post(`/users/${a.id}/follow`)).status).toBe(400);
    expect((await b.post(`/users/${a.id}/follow`)).json).toEqual({ following: false });
    expect((await plaza.call("GET", `/users/${a.id}/social-counts`)).json).toMatchObject({ followerCount: 0 });
  });

  it("blocking hides each other's works and actions both ways, ends the follows both ways, and unblocking restores the works only", async () => {
    const a = await signIn(plaza, "blocker");
    const b = await signIn(plaza, "blocked");
    const bw = await post(b, { title: "Blocked Work", privacyStatus: "public" });
    const aw = await post(a, { title: "Blocker Work", privacyStatus: "public" });
    // Both follow each other before the block (and a third account follows a).
    const c = await signIn(plaza, "bystander");
    // A bookmark keeps a's work in the all-time Top 50.
    expect((await c.post(`/works/${aw.workId}/bookmark`)).status).toBe(200);
    await b.post(`/users/${a.id}/follow`);
    await a.post(`/users/${b.id}/follow`);
    await c.post(`/users/${a.id}/follow`);
    const socialCounts = async (id: string) => (await plaza.call("GET", `/users/${id}/social-counts`)).json;
    expect(await socialCounts(a.id)).toEqual({ followerCount: 2, followingCount: 1 });
    expect(await socialCounts(b.id)).toEqual({ followerCount: 1, followingCount: 1 });
    expect((await a.post("/blocks", { blockedUserId: b.id })).status).toBe(201);
    expect((await a.get("/me/blocks")).json.blockedUserIds).toEqual([b.id]);
    // Blocking ends the follows both ways, with the counts (owner decision 2026-12-04).
    expect(await socialCounts(a.id)).toEqual({ followerCount: 1, followingCount: 0 });
    expect(await socialCounts(b.id)).toEqual({ followerCount: 0, followingCount: 0 });
    expect(JSON.stringify((await a.get(`/users/${a.id}/following`)).json)).not.toContain(b.id);
    expect(JSON.stringify((await b.get(`/users/${b.id}/following`)).json)).not.toContain(a.id);
    expect(JSON.stringify((await a.get(`/users/${a.id}/followers`)).json)).not.toContain(b.id);
    expect(JSON.stringify((await a.get(`/users/${a.id}/followers`)).json)).toContain(c.id);
    const wb = { workId: bw.workId, authorId: b.id, title: "Blocked Work" };
    const wa = { workId: aw.workId, authorId: a.id, title: "Blocker Work" };
    // Neither sees the other's work in the lists; signed-out readers still
    // see both. In the ranking the slots stay (owner request 2026-12-04):
    // the blocker gets b's work with a flag (the app shows a placeholder it
    // may reveal), b gets a hidden slot with a's place and nothing else.
    for (const [reader, w] of [[a, wb], [b, wa]] as const) {
      const p = await presence(plaza, w, reader);
      expect(p, reader.name).toMatchObject({ latest: false, searchTitle: false, authorPage: false });
      expect(p.metadata).toBe(404);
    }
    expect(await presence(plaza, wb, a)).toMatchObject({ rankingAll: true, rankingVisibility: true });
    expect(await presence(plaza, wa, b)).toMatchObject({ rankingAll: false, rankingVisibility: false });
    // The whole Top 50 (two pages), as each reader sees it.
    const top50 = async (reader?: typeof a) => {
      const works: any[] = [];
      let cursor: string | null = null;
      do {
        const path: string = `/ranking/all${cursor ? `?cursor=${cursor}` : ""}`;
        const page: Reply = reader ? await reader.get(path) : await plaza.call("GET", path);
        expect(page.status, page.text).toBe(200);
        works.push(...page.json.works);
        cursor = page.json.nextCursor;
      } while (cursor);
      return works;
    };
    const signedOut = await top50();
    const blockerView = await top50(a);
    const blockedView = await top50(b);
    for (const view of [blockerView, blockedView]) {
      expect(view.map((w) => w.rankingPlace)).toEqual(signedOut.map((w) => w.rankingPlace));
    }
    expect(blockerView.filter((w) => w.authorBlockedByViewer).map((w) => w.workId)).toEqual([bw.workId]);
    expect(blockerView.find((w) => w.workId === bw.workId)).toMatchObject({ title: "Blocked Work", authorId: b.id });
    const at = signedOut.findIndex((w) => w.workId === aw.workId);
    expect(at).toBeGreaterThanOrEqual(0);
    expect(blockedView[at]).toMatchObject({
      isUnavailable: true, title: "", authorId: "", rankingPlace: signedOut[at].rankingPlace,
      isShort: signedOut[at].isShort,
    });
    expect(JSON.stringify(blockedView)).not.toContain(aw.workId);
    expect(JSON.stringify(blockedView)).not.toContain("Blocker Work");
    expect(blockedView.filter((w) => w.authorBlockedByViewer)).toEqual([]);
    expect(await presence(plaza, wb)).toMatchObject({ latest: true, authorPage: true });
    // Read only (owner decision 2026-12-04): the blocker may open b's work
    // from the ranking's "show for now" with ?blockedAuthor=view and read
    // its description, playback status and comments, told it is blocked.
    // b may not read a's work that way, and without the flag nothing opens.
    const view = "?blockedAuthor=view";
    const readMeta = await a.get(`/works/${bw.workId}/metadata${view}`);
    expect(readMeta.status, readMeta.text).toBe(200);
    expect(readMeta.json).toMatchObject({ title: "Blocked Work", authorBlockedByViewer: true });
    const readPlayback = await a.get(`/works/${bw.workId}/playback-status${view}`);
    expect(readPlayback.json.status).not.toBe("unavailable");
    expect(readPlayback.json.authorBlockedByViewer).toBe(true);
    const readComments = await a.get(`/works/${bw.workId}/youtube-comments${view}`);
    expect(readComments.status, readComments.text).toBe(200);
    expect(readComments.json).toMatchObject({ authorBlockedByViewer: true });
    expect((await b.get(`/works/${aw.workId}/metadata${view}`)).status).toBe(404);
    expect((await b.get(`/works/${aw.workId}/playback-status${view}`)).json).toEqual({ status: "unavailable" });
    expect((await b.get(`/works/${aw.workId}/youtube-comments${view}`)).status).toBe(404);
    expect((await a.get(`/works/${bw.workId}/youtube-comments`)).status).toBe(404);
    expect((await a.get(`/works/${bw.workId}/playback-status`)).json).toEqual({ status: "unavailable" });
    // Signed-out and unblocked readers are never told about a block.
    expect((await plaza.call("GET", `/works/${bw.workId}/metadata${view}`)).json.authorBlockedByViewer).toBeUndefined();
    expect((await c.get(`/works/${bw.workId}/playback-status${view}`)).json.authorBlockedByViewer).toBeUndefined();
    // The flag opens no write: the blocker still may not bookmark, repost,
    // tag or follow; reporting is not block-checked and stays open.
    expect((await a.post(`/works/${bw.workId}/bookmark${view}`)).status).toBe(404);
    expect((await a.post(`/works/${bw.workId}/repost${view}`)).status).toBe(404);
    expect((await a.patch(`/works/${bw.workId}/tags${view}`, { action: "add", tag: "x" })).status).toBe(404);
    expect((await a.post(`/users/${b.id}/follow${view}`)).status).toBe(403);
    expect((await a.post("/reports", { workId: bw.workId, reason: "read-only report" })).status).toBe(201);
    // No new bookmarks, reposts, tags, follows or reports across the block.
    expect((await b.post(`/works/${aw.workId}/bookmark`)).status).toBe(404);
    expect((await b.post(`/works/${aw.workId}/repost`)).status).toBe(404);
    expect((await b.patch(`/works/${aw.workId}/tags`, { action: "add", tag: "x" })).status).toBe(404);
    expect((await a.post(`/users/${b.id}/follow`)).status).toBe(403);
    expect((await b.post(`/users/${a.id}/follow`)).status).toBe(403);
    // Unblock: the follows do not come back.
    expect((await a.del(`/blocks/${b.id}`)).status).toBe(200);
    expect(await socialCounts(a.id)).toEqual({ followerCount: 1, followingCount: 0 });
    expect(await socialCounts(b.id)).toEqual({ followerCount: 0, followingCount: 0 });
    expect(JSON.stringify((await b.get(`/users/${b.id}/following`)).json)).not.toContain(a.id);
    expect(await presence(plaza, wb, a)).toMatchObject({ latest: true, authorPage: true, rankingAll: true });
    expect((await b.post(`/works/${aw.workId}/bookmark`)).status).toBe(200);
    // Self block and unknown accounts.
    expect((await a.post("/blocks", { blockedUserId: a.id })).status).toBe(400);
    expect((await a.post("/blocks", { blockedUserId: "N" + "0".repeat(32) })).status).toBe(404);
    // Long HTTP journey: the default 5 s vitest timeout is not enough when
    // the E2E files run in parallel on a shared runner (same as the journey
    // test's per-test timeouts).
  }, 60_000);

  it("bookmark, repost and follower milestones are recorded by the stream and pushed to the author", async () => {
    const a = await signIn(plaza, "milestone");
    await a.put(`/users/${a.id}/push-token`, { token: "fcm-milestone", platform: "android",
      enabled: true, localizedNotifications: true, deviceHandledNotices: true });
    const posted = await post(a, { title: "Milestone Work" });
    await plaza.drain();
    // 19 bookmarks, 19 reposts and 9 followers already (the first milestones are 20 and 10).
    await setAttributes(plaza, { pk: `WORK#${posted.workId}`, sk: "META" },
      { bookmarkCount: 19, gsi2sk: 19, repostCount: 19 });
    await setAttributes(plaza, { pk: `USER#${a.id}`, sk: "META" }, { followerCount: 9 });
    await plaza.drain();
    const fan = await signIn(plaza, "mfan");
    await fan.post(`/works/${posted.workId}/bookmark`);
    await fan.post(`/works/${posted.workId}/repost`);
    await fan.post(`/users/${a.id}/follow`);
    await plaza.drain();
    const missions = (await a.get("/me/missions/activity")).json.events.map((e: any) => e.missionId);
    expect(missions).toEqual(expect.arrayContaining(
      ["work_posted", "work_bookmarks_20", "work_reposts_20", "followers_10"]));
    const pushes = plaza.fcm.messages.filter((m) => m.message.token === "fcm-milestone")
      .map((m) => m.message.data.eventId as string);
    for (const id of ["work_bookmarks_20", "work_reposts_20", "followers_10"]) {
      expect(pushes.some((e) => e.includes(id)), id).toBe(true);
    }
    // Taking the bookmark back and giving it again does not notify twice.
    const before = plaza.fcm.messages.length;
    await fan.post(`/works/${posted.workId}/bookmark`);
    await fan.post(`/works/${posted.workId}/bookmark`);
    await plaza.drain();
    expect(plaza.fcm.messages.slice(before).filter((m) => String(m.message.data?.eventId).includes("work_bookmarks_20")))
      .toEqual([]);
    expect(plaza.streamFailures).toEqual([]);
  });
});
