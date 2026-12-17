// Work Plaza end to end over HTTP on DynamoDB Local: the whole journey in
// one narrative (second independent run) — reservation, scheduled release,
// visibility in every surface, edits/tags/flags, social actions,
// notifications and their settings, three reports, auto-hide, the
// republish-while-hidden trap, strikes and suspension, report quota,
// blocks in the bookmark list, work deletion and account erasure.
// Run with NIARIM_PLAZA_E2E_DYNAMODB (see test/e2e/README.md); skipped
// otherwise. Each test carries its own timeout: the shared VM is slow and
// the default 5 s vitest timeout is not enough for a full HTTP journey.
import { randomBytes } from "node:crypto";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import {
  type Actor, getItem, hiddenEverywhere, post, presence, queryPartition,
  setAttributes, signIn,
} from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const ADMIN = "moderator@example.test";
const TEST_TIMEOUT = 180_000;

describe.skipIf(!endpoint)("Work Plaza full journey, second run (local stack)", () => {
  let plaza: LocalPlaza;
  let admin: { call: (method: string, path: string, body?: unknown) => ReturnType<LocalPlaza["call"]> };

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint!, adminEmails: [ADMIN] }).start();
    const auth = plaza.bearer("google-moderator", { email: ADMIN, emailVerified: true });
    admin = { call: (method, path, body) => plaza.call(method, path, { auth, body }) };
  }, TEST_TIMEOUT);
  afterAll(async () => { await plaza?.stop(); });

  const reporters = async (n: number, prefix = "reporter") => {
    const out: Actor[] = [];
    for (let i = 0; i < n; i++) {
      const actor = await signIn(plaza, `${prefix}${i}`);
      // Automatic hiding weighs reporters by account age/activity, and a
      // brand-new free account weighs 0: age these past 30 days so each
      // counts the full 1.0, as established accounts do.
      await setAttributes(plaza, { pk: `USER#${actor.id}`, sk: "META" }, {
        createdAt: new Date(Date.now() - 31 * 24 * 60 * 60 * 1000).toISOString(),
      });
      out.push(actor);
    }
    return out;
  };
  const fcmFor = (token: string, type?: string) =>
    plaza.fcm.messages.filter((m) => m.message.token === token &&
      (type === undefined || m.message.data?.type === type));
  const publicationNotices = async (who: Actor, workId: string) => {
    const events = (await who.get("/me/missions/activity")).json.events as any[];
    return events.filter((e) => e.kind === "workPublicationConfirmed" && e.workId === workId);
  };

  it("schedule -> release -> visible everywhere -> edits/tags/flags propagate -> social -> opals -> notification settings", async () => {
    const author = await signIn(plaza, "journey");
    await author.put(`/users/${author.id}/push-token`, {
      token: "fcm-journey", platform: "android", enabled: true,
      localizedNotifications: true, deviceHandledNotices: true,
    });
    const fan1 = await signIn(plaza, "jfan1");
    const fan2 = await signIn(plaza, "jfan2");

    // Scheduled post: private on YouTube until its time, hidden everywhere.
    const at = new Date(Date.now() + 10 * 60_000).toISOString().replace(/\.\d{3}Z$/, ".000Z");
    const posted = await post(author, { title: "Journey Work", privacyStatus: "private", scheduledPublishAt: at });
    expect(posted.register.status).toBe(201);
    const w = { workId: posted.workId, authorId: author.id, title: "Journey Work" };
    expect(hiddenEverywhere(await presence(plaza, w))).toBe(true);
    expect((await author.get(`/me/works/${w.workId}`)).json.work.scheduledPublishAt).toBe(at);

    // Time passes and YouTube publishes it: the release job reveals it.
    plaza.youtube.videos.get(w.workId)!.privacyStatus = "public";
    const past = new Date(Date.now() - 60_000).toISOString();
    await setAttributes(plaza, { pk: `WORK#${w.workId}`, sk: "META" }, { scheduledPublishAt: past, gsi6sk: past });
    await plaza.runScheduledRelease();
    for (const reader of [undefined, fan1, author]) {
      expect(await presence(plaza, w, reader), reader?.name ?? "signed out")
        .toMatchObject({ latest: true, searchTitle: true, authorPage: true, rankingAll: true, rankingVisibility: true, metadata: 200 });
    }
    await plaza.drain();
    expect(fcmFor("fcm-journey", "scheduledRelease").length).toBe(1);
    expect(fcmFor("fcm-journey", "scheduledRelease")[0].message.data.targetRoute).toBe(`/community/work/${w.workId}`);

    // Edits: title/description, flags, and a tag added by someone else.
    expect((await author.patch(`/works/${w.workId}/metadata`, { title: "Second Dawn", description: "second words" })).status).toBe(200);
    expect((await presence(plaza, { ...w, title: "Second Dawn" })).searchTitle).toBe(true);
    expect((await presence(plaza, w)).searchTitle).toBe(false);
    expect((await author.patch(`/works/${w.workId}`, { isShort: true, containsGenerativeAiImageOrVideo: true })).status).toBe(200);
    const listed = (await plaza.call("GET", "/works/latest")).json.works.find((x: any) => x.workId === w.workId);
    expect(listed).toMatchObject({ isShort: true, containsGenerativeAiImageOrVideo: true, title: "Second Dawn" });
    expect((await fan1.patch(`/works/${w.workId}/tags`, { action: "add", tag: "journey" })).json.work.tags).toContain("journey");
    expect((await presence(plaza, { ...w, title: "Second Dawn", tag: "journey" })).searchTag).toBe(true);
    expect((await author.patch(`/works/${w.workId}/tags`, { action: "lock", tag: "journey" })).json.work.lockedTags).toContain("journey");
    expect((await fan1.patch(`/works/${w.workId}/tags`, { action: "remove", tag: "journey" })).status).toBe(403);

    // Social: bookmark, repost, follow; the work ranks on its bookmark.
    expect((await fan1.post(`/works/${w.workId}/bookmark`)).json).toEqual({ bookmarked: true });
    expect((await fan2.post(`/works/${w.workId}/repost`)).json).toEqual({ reposted: true });
    expect((await fan1.post(`/users/${author.id}/follow`)).json).toEqual({ following: true });
    expect((await plaza.call("GET", "/ranking/all")).json.works.find((x: any) => x.workId === w.workId).bookmarkCount).toBe(1);
    expect((await plaza.call("GET", `/ranking/visibility?ids=${w.workId}`)).json.visibility[w.workId]).toBe(true);
    expect((await fan1.get("/me/bookmarks")).json.works.find((x: any) => x.workId === w.workId).title)
      .toBe("Second Dawn");
    expect((await fan2.get(`/users/${fan1.id}/bookmarks`)).status).toBe(404);

    // The posting mission pays 10 opals once.
    const before = (await author.get("/me/rewards")).json.balanceCoins as number;
    expect((await author.post("/me/missions/claim", { missionId: "work_posted", workId: w.workId })).status).toBe(200);
    expect((await author.get("/me/rewards")).json.balanceCoins).toBe(before + 10);
    await author.post("/me/missions/claim", { missionId: "work_posted", workId: w.workId });
    expect((await author.get("/me/rewards")).json.balanceCoins).toBe(before + 10);

    // Notification settings: turning push off stops the publish notice;
    // turning it back on brings it back.
    const confirmedBefore = fcmFor("fcm-journey", "workPublicationConfirmed").length;
    expect((await author.put(`/users/${author.id}/push-token`, { token: "fcm-journey", platform: "android", enabled: false })).status).toBe(200);
    expect((await queryPartition(plaza, `USER#${author.id}`)).filter((i) => i.sk.startsWith("DEVICE#"))).toEqual([]);
    await author.patch(`/works/${w.workId}`, { isNiarimPublished: false });
    await author.patch(`/works/${w.workId}`, { isNiarimPublished: true });
    await plaza.drain();
    expect(fcmFor("fcm-journey", "workPublicationConfirmed").length).toBe(confirmedBefore);
    await author.put(`/users/${author.id}/push-token`, {
      token: "fcm-journey", platform: "android", enabled: true,
      localizedNotifications: true, deviceHandledNotices: true,
    });
    await author.patch(`/works/${w.workId}`, { isNiarimPublished: false });
    await author.patch(`/works/${w.workId}`, { isNiarimPublished: true });
    await plaza.drain();
    expect(fcmFor("fcm-journey", "workPublicationConfirmed").length).toBe(confirmedBefore + 1);
    expect(await presence(plaza, { ...w, title: "Second Dawn" })).toMatchObject({ latest: true, rankingVisibility: true });
    expect(plaza.streamFailures).toEqual([]);
  }, TEST_TIMEOUT);

  it("three reports auto-hide; republishing while hidden must not notify or re-earn; dismissal restores; three strikes suspend, unhide lifts it", async () => {
    const author = await signIn(plaza, "striker2");
    await setAttributes(plaza, { pk: `USER#${author.id}`, sk: "META" }, { membershipTier: "premium" });
    await author.put(`/users/${author.id}/push-token`, {
      token: "fcm-striker2", platform: "android", enabled: true,
      localizedNotifications: true, deviceHandledNotices: true,
    });
    const works: string[] = [];
    // Public videos: only public works are ranked (decision A, 2026-12-03).
    for (let i = 0; i < 3; i++) works.push((await post(author, { title: `Strike Two ${i}`, privacyStatus: "public" })).workId);
    const [r1, r2, r3] = await reporters(3, "sreporter");
    const w0 = { workId: works[0], authorId: author.id, title: "Strike Two 0" };

    // Three distinct reporters hide the first work.
    for (const r of [r1, r2, r3]) expect((await r.post("/reports", { workId: works[0], reason: "spam" })).status).toBe(201);
    expect(await getItem(plaza, { pk: `WORK#${works[0]}`, sk: "META" }))
      .toMatchObject({ moderationHidden: true, moderationAutoHidden: true });
    for (const reader of [undefined, r1, author]) {
      expect(hiddenEverywhere(await presence(plaza, w0, reader))).toBe(true);
    }

    // BUG-1 probe: the author unpublishes and republishes while hidden.
    // Nothing may claim the work is public: no publish push, no new
    // publication activity, and it stays hidden everywhere.
    await plaza.drain();
    const pushesBefore = fcmFor("fcm-striker2", "workPublicationConfirmed").length;
    const noticesBefore = (await publicationNotices(author, works[0])).length;
    expect((await author.patch(`/works/${works[0]}`, { isNiarimPublished: false })).status).toBe(200);
    expect((await author.patch(`/works/${works[0]}`, { isNiarimPublished: true })).status).toBe(200);
    await plaza.drain();
    expect(hiddenEverywhere(await presence(plaza, w0))).toBe(true);
    expect((await plaza.call("GET", `/ranking/visibility?ids=${works[0]}`)).json.visibility[works[0]]).toBe(false);
    expect(fcmFor("fcm-striker2", "workPublicationConfirmed").length).toBe(pushesBefore);
    expect((await publicationNotices(author, works[0])).length).toBe(noticesBefore);
    expect(plaza.streamFailures).toEqual([]);

    // Same class, milestones: bookmarking the hidden work up to a threshold
    // must not celebrate it either.
    await setAttributes(plaza, { pk: `WORK#${works[0]}`, sk: "META" }, { bookmarkCount: 19, gsi2sk: 19 });
    await plaza.drain();
    await author.post(`/works/${works[0]}/bookmark`);
    await plaza.drain();
    const milestones = (await author.get("/me/missions/activity")).json.events as any[];
    expect(milestones.filter((e) => e.missionId === "work_bookmarks_20" && e.workId === works[0])).toEqual([]);
    expect(fcmFor("fcm-striker2").filter((m) => String(m.message.data?.eventId ?? "").includes("work_bookmarks_20"))).toEqual([]);

    // Dismissal brings it back, and the posting mission still pays once.
    const list = await admin.call("GET", "/admin/reports?status=pending&limit=25");
    const mine = list.json.reports.find((r: any) => r.workId === works[0]);
    expect((await admin.call("POST", `/admin/reports/${encodeURIComponent(mine.reportId)}/dismiss`, { note: "fine" })).json)
      .toMatchObject({ ok: true, unhidden: true });
    expect(await presence(plaza, w0)).toMatchObject({ latest: true, authorPage: true, rankingAll: true });
    const before = (await author.get("/me/rewards")).json.balanceCoins as number;
    expect((await author.post("/me/missions/claim", { missionId: "work_posted", workId: works[0] })).status).toBe(200);
    expect((await author.get("/me/rewards")).json.balanceCoins).toBe(before + 10);

    // Moderator hides each work: strike 1, 2, 3 -> posting suspended.
    let last: any;
    for (const [i, workId] of works.entries()) {
      await r1.post("/reports", { workId, reason: `bad ${i}` }).catch(() => undefined);
      let target = (await admin.call("GET", "/admin/reports?status=pending&limit=25")).json.reports
        .find((r: any) => r.workId === workId);
      if (!target) {
        const extra = await reporters(1, `extra${i}`);
        await extra[0].post("/reports", { workId, reason: `bad ${i}` });
        target = (await admin.call("GET", "/admin/reports?status=pending&limit=25")).json.reports
          .find((r: any) => r.workId === workId);
      }
      last = await admin.call("POST", `/admin/reports/${encodeURIComponent(target.reportId)}/hide`, { note: `rule ${i}` });
      expect(last.status, JSON.stringify(last.json)).toBe(200);
      expect(last.json.strikeCount).toBe(i + 1);
      expect(hiddenEverywhere(await presence(plaza, { workId, authorId: author.id, title: `Strike Two ${i}` }))).toBe(true);
    }
    expect(last.json).toMatchObject({ postingSuspended: true, suspendedNow: true });
    expect(await author.post("/me/post-reservations", { requestId: "suspended-2nd-1" }))
      .toMatchObject({ status: 403, json: { code: "POSTING_SUSPENDED" } });
    expect((await author.get("/me/post-quota")).json.code).toBe("POSTING_SUSPENDED");
    // Unhiding one work removes its strike and lifts the automatic suspension.
    const unhidden = await admin.call("POST", `/admin/works/${works[2]}/unhide`, {});
    expect(unhidden.json).toMatchObject({ unhidden: true, strikeRemoved: true, strikeCount: 2, suspensionLifted: true });
    expect(await presence(plaza, { workId: works[2], authorId: author.id, title: "Strike Two 2" }))
      .toMatchObject({ latest: true });
    expect((await author.post("/me/post-reservations", { requestId: "after-unhide-2nd-1" })).status).not.toBe(403);
  }, TEST_TIMEOUT);

  it("report quota, blocks in the bookmark list, work deletion and account erasure", async () => {
    // One reporter, six different public works: the 6th report in 10 minutes
    // is refused (5 per window, 20 per day).
    const reporter = await signIn(plaza, "quota-reporter");
    const victims: string[] = [];
    for (let i = 0; i < 6; i++) {
      const a = await signIn(plaza, `victim${i}`);
      victims.push((await post(a, { title: `Victim ${i}` })).workId);
    }
    for (let i = 0; i < 5; i++) {
      expect((await reporter.post("/reports", { workId: victims[i], reason: "spam" })).status).toBe(201);
    }
    expect(await reporter.post("/reports", { workId: victims[5], reason: "spam" }))
      .toMatchObject({ status: 409, json: { code: "REPORT_RATE_LIMITED" } });

    // Blocking redacts the author's work in the blocker's own bookmark list.
    const author = await signIn(plaza, "blockee");
    const fan = await signIn(plaza, "blockfan");
    const posted = await post(author, { title: "Blocked And Bookmarked" });
    await fan.post(`/works/${posted.workId}/bookmark`);
    expect((await author.post("/blocks", { blockedUserId: fan.id })).status).toBe(201);
    const whileBlocked = (await fan.get("/me/bookmarks")).json.works
      .find((x: any) => x.workId === posted.workId);
    expect(whileBlocked).toMatchObject({ isUnavailable: true, title: "" });
    expect(hiddenEverywhere(await presence(plaza, { workId: posted.workId, authorId: author.id, title: "Blocked And Bookmarked" }, fan))).toBe(true);
    expect((await author.del(`/blocks/${fan.id}`)).status).toBe(200);
    expect((await fan.get("/me/bookmarks")).json.works
      .find((x: any) => x.workId === posted.workId)).toMatchObject({ title: "Blocked And Bookmarked" });

    // The owner cannot delete the work from NIARIM: it stays, with the readers' lists.
    await fan.post(`/works/${posted.workId}/repost`);
    expect(await author.del(`/works/${posted.workId}`))
      .toMatchObject({ status: 403, json: { code: "WORK_DELETION_DISABLED" } });
    expect(await getItem(plaza, { pk: `WORK#${posted.workId}`, sk: "META" })).toMatchObject({ itemType: "WORK" });
    expect((await fan.get("/me/bookmarks")).json.works
      .find((x: any) => x.workId === posted.workId)).toMatchObject({ title: "Blocked And Bookmarked" });
    expect(JSON.stringify((await plaza.call("GET", `/users/${fan.id}/reposts`)).json)).toContain("Blocked And Bookmarked");

    // Account erasure: works, reactions and follows go, counts on others
    // are fixed, and the old sign-in is refused.
    const gone = await signIn(plaza, "leaver2");
    const stay = await signIn(plaza, "stayer2");
    const goneWork = await post(gone, { title: "Leaving Two" });
    const stayWork = await post(stay, { title: "Staying Two" });
    await gone.post(`/works/${stayWork.workId}/bookmark`);
    await gone.post(`/works/${stayWork.workId}/repost`);
    await gone.post(`/users/${stay.id}/follow`);
    await stay.post(`/users/${gone.id}/follow`);
    await stay.post(`/works/${goneWork.workId}/bookmark`);
    const nonce = randomBytes(32).toString("hex");
    const idAuth = gone.auth({ nonce, email: gone.email, emailVerified: true });
    expect((await plaza.call("POST", "/account-deletion/verify", { auth: idAuth, body: { nonce } })).json)
      .toMatchObject({ state: "ready", email: gone.email });
    const submitted = await plaza.call("POST", "/account-deletion/submit", { auth: idAuth, body: { nonce, confirm: true } });
    expect(submitted).toMatchObject({ status: 202, json: { state: "pending" } });
    const receipt = submitted.json.receipt;
    await setAttributes(plaza, { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt }, { enqueuedAt: Date.now() - 60_000 });
    for (let i = 0; i < 40; i++) {
      if (await getItem(plaza, { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt })) {
        await setAttributes(plaza, { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt }, { leaseUntil: 0 });
      }
      await plaza.runAccountErasure();
      if ((await plaza.call("POST", "/account-deletion/status", { body: { receipt } })).json.state === "complete") break;
    }
    expect((await plaza.call("POST", "/account-deletion/status", { body: { receipt } })).json.state).toBe("complete");
    expect(hiddenEverywhere(await presence(plaza, { workId: goneWork.workId, authorId: gone.id, title: "Leaving Two" }))).toBe(true);
    expect(await getItem(plaza, { pk: `WORK#${goneWork.workId}`, sk: "META" })).toMatchObject({ itemType: "WORK_TOMBSTONE" });
    // The erased work's bookmark shows as unavailable, and the video cannot come back.
    expect((await stay.get("/me/bookmarks")).json.works
      .find((x: any) => x.workId === goneWork.workId)).toMatchObject({ isUnavailable: true, title: "" });
    expect(await stay.post("/works", { youtubeVideoId: goneWork.workId, youtubeAccessToken: stay.youtubeToken }))
      .toMatchObject({ status: 409, json: { code: "WORK_DELETED" } });
    expect(await getItem(plaza, { pk: `WORK#${stayWork.workId}`, sk: "META" }))
      .toMatchObject({ bookmarkCount: 0, gsi2sk: 0, repostCount: 0 });
    expect((await plaza.call("GET", `/users/${stay.id}/social-counts`)).json).toMatchObject({ followerCount: 0, followingCount: 0 });
    expect(await queryPartition(plaza, `USER#${gone.id}`)).toEqual([]);
    expect((await plaza.call("GET", "/me/works", { auth: gone.auth({ iat: Math.floor(Date.now() / 1000) - 60 }) })).status).toBe(410);
    expect(plaza.streamFailures).toEqual([]);
  }, TEST_TIMEOUT);
});
