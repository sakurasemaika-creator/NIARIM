// Work Plaza end to end over HTTP on DynamoDB Local: posting (reservation,
// YouTube upload, registration), the daily quota on the YouTube quota day,
// refusals, deletion with tombstones, notifications and mission side effects.
// Run with NIARIM_PLAZA_E2E_DYNAMODB (see test/e2e/README.md).
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import {
  type Actor, getItem, hiddenEverywhere, post, presence, queryPartition, setAttributes, signIn, upload,
} from "./e2e/plazaActors";
import { nextYoutubeQuotaReset, youtubeQuotaDay } from "../src/lib/youtubeQuotaDay";

const endpoint = localDynamoEndpoint();
const minutesAgo = (n: number) => new Date(Date.now() - n * 60_000).toISOString();

describe.skipIf(!endpoint)("Work Plaza posting, quota and deletion (local stack)", () => {
  let plaza: LocalPlaza;
  let viewer: Actor;

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    viewer = await signIn(plaza, "viewer");
  }, 120_000);
  afterAll(async () => { await plaza?.stop(); });

  it("reserve -> upload -> register; the reservation is idempotent, used once, and the free day allows one post", async () => {
    const a = await signIn(plaza, "poster");
    const quota0 = (await a.get("/me/post-quota")).json;
    expect(quota0).toMatchObject({ limit: 1, used: 0, remaining: 1,
      resetsAt: nextYoutubeQuotaReset(new Date()).toISOString() });

    const first = await a.post("/me/post-reservations", { requestId: "upload-request-0001" });
    expect(first.status).toBe(201);
    const again = await a.post("/me/post-reservations", { requestId: "upload-request-0001" });
    expect(again.json.reservationId).toBe(first.json.reservationId);
    expect((await a.get("/me/post-quota")).json).toMatchObject({ used: 1, remaining: 0 });
    const full = await a.post("/me/post-reservations", { requestId: "upload-request-0002" });
    expect(full).toMatchObject({ status: 409, json: { code: "POST_QUOTA_EXCEEDED" } });
    expect(full.json.resetsAt ?? full.json.details?.resetsAt).toBe(quota0.resetsAt);
    const counter = await getItem(plaza, { pk: `COUNTER#${a.id}#PT${youtubeQuotaDay(new Date())}`, sk: "META" });
    expect(counter.count).toBe(1);

    const videoId = await upload(a, { title: "Reserved", privacyStatus: "unlisted" });
    const body = { youtubeVideoId: videoId, youtubeAccessToken: a.youtubeToken,
      reservationId: first.json.reservationId, title: "Reserved" };
    const created = await a.post("/works", body);
    expect(created.status).toBe(201);
    // A lost response is retried: the same work, no second quota.
    const retried = await a.post("/works", body);
    expect(retried.status).toBe(201);
    expect(retried.json.work.workId).toBe(videoId);
    expect((await a.get("/me/post-quota")).json).toMatchObject({ used: 1 });
    expect(await getItem(plaza, { pk: `USER#${a.id}`, sk: `POST_RESERVATION#${first.json.reservationId}` }))
      .toMatchObject({ status: "used", workId: videoId });
    // The used reservation cannot register a second video.
    const second = await upload(a, { title: "Second", privacyStatus: "unlisted" });
    expect(await a.post("/works", { ...body, youtubeVideoId: second }))
      .toMatchObject({ status: 409, json: { code: "RESERVATION_INVALID" } });
    // Someone else cannot register the work or use the reservation.
    expect(await viewer.post("/works", { ...body, youtubeAccessToken: viewer.youtubeToken }))
      .toMatchObject({ status: 409, json: { code: "VIDEO_ALREADY_REGISTERED" } });
    expect(plaza.youtube.count("videos.insert")).toBeGreaterThan(0);
  });

  it("a cancelled reservation gives the day back once; expired, foreign and malformed reservations are refused", async () => {
    const a = await signIn(plaza, "canceller");
    const r = await a.post("/me/post-reservations", { requestId: "cancel-me-0001" });
    expect((await a.get("/me/post-quota")).json.remaining).toBe(0);
    expect((await a.del(`/me/post-reservations/${r.json.reservationId}`)).status).toBe(204);
    expect((await a.del(`/me/post-reservations/${r.json.reservationId}`)).status).toBe(204);
    expect((await a.get("/me/post-quota")).json).toMatchObject({ used: 0, remaining: 1 });
    // A cancelled requestId cannot come back to life.
    expect(await a.post("/me/post-reservations", { requestId: "cancel-me-0001" }))
      .toMatchObject({ status: 409, json: { code: "RESERVATION_INVALID" } });

    const r2 = await a.post("/me/post-reservations", { requestId: "expire-me-0001" });
    await setAttributes(plaza, { pk: `USER#${a.id}`, sk: `POST_RESERVATION#${r2.json.reservationId}` },
      { expiresAt: minutesAgo(1), expiresAtEpochMs: Date.now() - 60_000 });
    const v = await upload(a, { title: "Late", privacyStatus: "unlisted" });
    expect(await a.post("/works", { youtubeVideoId: v, youtubeAccessToken: a.youtubeToken,
      reservationId: r2.json.reservationId })).toMatchObject({ status: 409, json: { code: "RESERVATION_EXPIRED" } });

    const b = await signIn(plaza, "thief");
    const vb = await upload(b, { title: "Not mine", privacyStatus: "unlisted" });
    expect(await b.post("/works", { youtubeVideoId: vb, youtubeAccessToken: b.youtubeToken,
      reservationId: r2.json.reservationId })).toMatchObject({ status: 409, json: { code: "RESERVATION_INVALID" } });
    expect(await b.post("/works", { youtubeVideoId: vb, youtubeAccessToken: b.youtubeToken,
      reservationId: "nothex" })).toMatchObject({ status: 400, json: { code: "INVALID_RESERVATION_ID" } });
    expect(await b.post("/me/post-reservations", { requestId: "bad id!" }))
      .toMatchObject({ status: 400, json: { code: "INVALID_REQUEST_ID" } });
    expect((await plaza.call("POST", "/me/post-reservations", { body: {} })).status).toBe(401);
  });

  it("videos uploaded before the reservation, other channels' videos, missing videos and bad input are refused without using the day", async () => {
    const a = await signIn(plaza, "careful");
    const r = await a.post("/me/post-reservations", { requestId: "careful-0001" });
    const base = { youtubeAccessToken: a.youtubeToken, reservationId: r.json.reservationId };
    const old = await upload(a, { title: "Old", privacyStatus: "unlisted", publishedAt: minutesAgo(30) });
    expect(await a.post("/works", { ...base, youtubeVideoId: old }))
      .toMatchObject({ status: 403, json: { code: "VIDEO_NOT_RECENT" } });
    const other = await signIn(plaza, "other");
    const theirs = await upload(other, { title: "Theirs", privacyStatus: "unlisted" });
    expect((await a.post("/works", { ...base, youtubeVideoId: theirs })).status).toBe(403);
    expect(await a.post("/works", { ...base, youtubeVideoId: "AAAAAAAAAAA" }))
      .toMatchObject({ status: 400, json: { code: "VIDEO_NOT_FOUND" } });
    expect((await a.post("/works", { ...base, youtubeVideoId: "short" })).status).toBe(400);
    expect((await a.post("/works", { reservationId: r.json.reservationId, youtubeVideoId: old })).status).toBe(400);
    const fresh = await upload(a, { title: "Fresh", privacyStatus: "unlisted" });
    expect(await a.post("/works", { ...base, youtubeVideoId: fresh, title: "x".repeat(101) }))
      .toMatchObject({ status: 400, json: { code: "INVALID_TITLE" } });
    expect(await a.post("/works", { ...base, youtubeVideoId: fresh, description: "d".repeat(2001) }))
      .toMatchObject({ status: 400, json: { code: "INVALID_DESCRIPTION" } });
    expect((await a.post("/works", { ...base, youtubeVideoId: fresh, isShort: "no" })).status).toBe(400);
    // None of the refusals used the reservation: it still registers.
    expect((await a.post("/works", { ...base, youtubeVideoId: fresh })).status).toBe(201);
    expect((await a.get("/me/post-quota")).json).toMatchObject({ used: 1 });
  });

  it("the older app's path without a reservation takes the day at registration and accepts only videos from the last 15 minutes", async () => {
    const a = await signIn(plaza, "legacy");
    const stale = await upload(a, { title: "Stale", privacyStatus: "unlisted", publishedAt: minutesAgo(20) });
    expect(await a.post("/works", { youtubeVideoId: stale, youtubeAccessToken: a.youtubeToken }))
      .toMatchObject({ status: 403, json: { code: "VIDEO_NOT_RECENT" } });
    expect((await a.get("/me/post-quota")).json.used).toBe(0);
    const posted = await post(a, { title: "Legacy Post", reserve: false });
    expect(posted.register.status).toBe(201);
    expect((await a.get("/me/post-quota")).json.used).toBe(1);
    const more = await post(a, { title: "Legacy Two", reserve: false });
    expect(more.register).toMatchObject({ status: 409, json: { code: "POST_QUOTA_EXCEEDED" } });
  });

  it("premium (stored tier), a reward post-quota entitlement and the global daily cap", async () => {
    const p = await signIn(plaza, "premium");
    await setAttributes(plaza, { pk: `USER#${p.id}`, sk: "META" }, { membershipTier: "premium" });
    expect((await p.get("/me/post-quota")).json).toMatchObject({ limit: 3 });
    for (let i = 0; i < 3; i++) expect((await post(p, { title: `Premium ${i}` })).register.status).toBe(201);
    expect((await post(p, { title: "Premium 4" })).register.status).toBe(409);

    const r = await signIn(plaza, "rewarded");
    const ent = { pk: `USER#${r.id}`, sk: "ENTITLEMENT#communityPostQuota" };
    await plaza.dynamo("PutItem", { TableName: plaza.tableName, Item: {
      pk: { S: ent.pk }, sk: { S: ent.sk }, itemType: { S: "REWARD_ENTITLEMENT" },
      entitlement: { S: "communityPostQuota" }, status: { S: "active" },
      expiresAtEpochMs: { N: String(Date.now() + 3_600_000) } } });
    expect((await r.get("/me/post-quota")).json.limit).toBe(3);
    await setAttributes(plaza, ent, { status: "paused" });
    expect((await r.get("/me/post-quota")).json.limit).toBe(1);

    const g = await signIn(plaza, "global");
    const day = youtubeQuotaDay(new Date());
    await plaza.dynamo("PutItem", { TableName: plaza.tableName, Item: {
      pk: { S: `COUNTER#GLOBAL#PT${day}` }, sk: { S: "META" }, count: { N: "100" } } });
    expect((await g.get("/me/post-quota")).json.remaining).toBe(0);
    expect(await g.post("/me/post-reservations", { requestId: "global-full-1" }))
      .toMatchObject({ status: 409, json: { code: "POST_QUOTA_EXCEEDED" } });
    await plaza.dynamo("DeleteItem", { TableName: plaza.tableName,
      Key: { pk: { S: `COUNTER#GLOBAL#PT${day}` }, sk: { S: "META" } } });
  });

  it("a scheduled post must match YouTube's schedule and be in the future", async () => {
    const a = await signIn(plaza, "scheduler");
    const at = new Date(Date.now() + 30 * 60_000).toISOString().replace(/\.\d{3}Z$/, ".000Z");
    const r = await a.post("/me/post-reservations", { requestId: "schedule-0001" });
    const v = await upload(a, { title: "Scheduled", privacyStatus: "private", publishAt: at });
    const base = { youtubeVideoId: v, youtubeAccessToken: a.youtubeToken, reservationId: r.json.reservationId };
    expect(await a.post("/works", { ...base, scheduledPublishAt: new Date(Date.now() + 40 * 60_000).toISOString() }))
      .toMatchObject({ status: 400, json: { code: "SCHEDULE_MISMATCH" } });
    expect(await a.post("/works", { ...base, scheduledPublishAt: new Date(Date.now() + 10_000).toISOString() }))
      .toMatchObject({ status: 400, json: { code: "INVALID_SCHEDULE" } });
    const ok = await a.post("/works", { ...base, scheduledPublishAt: at });
    expect(ok.status).toBe(201);
    expect((await a.get(`/me/works/${v}`)).json.work).toMatchObject({ scheduledPublishAt: at, youtubePrivacyStatus: "private" });
  });

  it("posting notifies the owner's Android device and records the mission; an unpublished post only says it was posted", async () => {
    const a = await signIn(plaza, "notified");
    expect((await a.put(`/users/${a.id}/push-token`, { token: "fcm-notified", platform: "android",
      enabled: true, localizedNotifications: true, deviceHandledNotices: true })).status).toBe(200);
    expect((await viewer.put(`/users/${a.id}/push-token`, { token: "x", platform: "android" })).status).toBe(403);
    const posted = await post(a, { title: "Ping" });
    await plaza.drain();
    const mine = plaza.fcm.messages.filter((m) => m.message.token === "fcm-notified");
    expect(mine.map((m) => m.message.data.type).sort()).toEqual(["mission_achievement", "workPublicationConfirmed"]);
    expect(mine.find((m) => m.message.data.type === "workPublicationConfirmed")!.message.data.targetRoute)
      .toBe(`/community/work/${posted.workId}`);
    const activity = (await a.get("/me/missions/activity")).json.events;
    expect(activity.map((e: any) => e.missionId ?? e.kind)).toContain("work_posted");

    const b = await signIn(plaza, "quietpost");
    await b.put(`/users/${b.id}/push-token`, { token: "fcm-quiet", platform: "android",
      enabled: true, localizedNotifications: true, deviceHandledNotices: true });
    const hidden = await post(b, { title: "Not Yet", isNiarimPublished: false });
    expect(hidden.register.status).toBe(201);
    await plaza.drain();
    const quiet = plaza.fcm.messages.filter((m) => m.message.token === "fcm-quiet").map((m) => m.message.data.type);
    expect(quiet).toEqual(["workPosted"]);
    // Publishing later sends "published" and the mission.
    await b.patch(`/works/${hidden.workId}`, { isNiarimPublished: true });
    await plaza.drain();
    const later = plaza.fcm.messages.filter((m) => m.message.token === "fcm-quiet").map((m) => m.message.data.type);
    expect(later.sort()).toEqual(["mission_achievement", "workPosted", "workPublicationConfirmed"]);

    // A token FCM no longer knows is removed after the first failed send.
    plaza.fcm.unregistered.add("fcm-notified");
    await a.patch(`/works/${posted.workId}`, { isNiarimPublished: false });
    await a.patch(`/works/${posted.workId}`, { isNiarimPublished: true });
    await plaza.drain();
    const devices = (await queryPartition(plaza, `USER#${a.id}`)).filter((i) => i.sk.startsWith("DEVICE#"));
    expect(devices).toEqual([]);
    expect(plaza.streamFailures).toEqual([]);
  });

  it("the posting mission pays its opals once, only for the author's own visible work", async () => {
    const a = await signIn(plaza, "earner");
    const balance = async (who: Actor) => (await who.get("/me/rewards")).json.balanceCoins as number;
    const before = await balance(a);
    const posted = await post(a, { title: "Earns Opals" });
    await plaza.drain();
    const missions = await a.get(`/me/missions?workId=${posted.workId}`);
    expect(missions.status).toBe(200);
    const claim = await a.post("/me/missions/claim", { missionId: "work_posted", workId: posted.workId });
    expect(claim.status, claim.text).toBe(200);
    expect(await balance(a)).toBe(before + 10);
    // A repeated claim (a lost reply) answers again without paying twice.
    await a.post("/me/missions/claim", { missionId: "work_posted", workId: posted.workId });
    expect(await balance(a)).toBe(before + 10);
    const history = (await a.get("/me/rewards/history")).json;
    expect(JSON.stringify(history)).toContain("work_posted");
    // Someone else cannot claim it for this work; signed out cannot claim at all.
    expect((await viewer.post("/me/missions/claim", { missionId: "work_posted", workId: posted.workId })).status).toBe(403);
    expect((await plaza.call("POST", "/me/missions/claim", { body: { missionId: "work_posted" } })).status).toBe(401);
    // An unpublished work does not qualify.
    const b = await signIn(plaza, "earner2");
    const hidden = await post(b, { title: "Hidden Earner", isNiarimPublished: false });
    expect((await b.post("/me/missions/claim", { missionId: "work_posted", workId: hidden.workId })).status).toBe(403);
  });

  it("deleting a work leaves a tombstone: it is gone everywhere, cannot come back, keeps the day used, and cleans readers' lists", async () => {
    const a = await signIn(plaza, "deleter");
    const posted = await post(a, { title: "Going Away" });
    const w = { workId: posted.workId, authorId: a.id, title: "Going Away" };
    await viewer.post(`/works/${w.workId}/bookmark`);
    await viewer.post(`/works/${w.workId}/repost`);
    expect((await viewer.del(`/works/${w.workId}`)).status).toBe(403);
    expect((await plaza.call("DELETE", `/works/${w.workId}`)).status).toBe(401);
    expect((await a.del(`/works/${w.workId}`, { deleteYoutubeVideo: true })).status).toBe(400);

    expect((await a.del(`/works/${w.workId}`)).status).toBe(204);
    expect(await getItem(plaza, { pk: `WORK#${w.workId}`, sk: "META" })).toMatchObject({ itemType: "WORK_TOMBSTONE" });
    expect(await getItem(plaza, { pk: `WORK#${w.workId}`, sk: "DETAIL" })).toBeUndefined();
    for (const reader of [undefined, viewer, a]) {
      expect(hiddenEverywhere(await presence(plaza, w, reader))).toBe(true);
    }
    expect((await a.get("/me/works")).json.works.map((x: any) => x.workId)).not.toContain(w.workId);
    expect((await a.get(`/me/works/${w.workId}`)).status).toBe(404);
    expect((await a.get("/me/post-quota")).json.used).toBe(1);
    // The same video cannot be registered again (also not by its owner).
    expect(await a.post("/works", { youtubeVideoId: w.workId, youtubeAccessToken: a.youtubeToken }))
      .toMatchObject({ status: 409, json: { code: "WORK_DELETED" } });
    // Readers: the bookmark shows as unavailable and can be removed; the repost is gone.
    const bm = (await viewer.get(`/users/${viewer.id}/bookmarks`)).json.works.find((x: any) => x.workId === w.workId);
    expect(bm).toMatchObject({ isUnavailable: true, title: "" });
    expect(await viewer.post(`/works/${w.workId}/bookmark`)).toMatchObject({ status: 200, json: { bookmarked: false } });
    expect((await viewer.get(`/users/${viewer.id}/bookmarks`)).json.works.map((x: any) => x.workId)).not.toContain(w.workId);
    expect((await viewer.post(`/works/${w.workId}/bookmark`)).status).toBe(404);
    expect(JSON.stringify((await plaza.call("GET", `/users/${viewer.id}/reposts`)).json)).not.toContain("Going Away");
    expect((await a.del(`/works/${w.workId}`)).status).toBe(404);
  });

  it("deleting with deleteYoutubeVideo also deletes the owner's YouTube video", async () => {
    const a = await signIn(plaza, "wipe");
    const posted = await post(a, { title: "Wipe Both" });
    expect((await a.del(`/works/${posted.workId}`, { deleteYoutubeVideo: true, youtubeAccessToken: a.youtubeToken })).status)
      .toBe(204);
    expect(plaza.youtube.videos.get(posted.workId)?.deleted).toBe(true);
    expect((await plaza.call("GET", `/works/${posted.workId}/playback-status`)).json.status).not.toBe("available");
  });

  it("the YouTube channel name can be refreshed once a day, only for the linked channel", async () => {
    const a = await signIn(plaza, "renamer");
    expect(await a.post("/me/youtube-channel/refresh", { youtubeAccessToken: a.youtubeToken }))
      .toMatchObject({ status: 403, json: { code: "CHANNEL_NOT_LINKED" } });
    const posted = await post(a, { title: "Channel Name" });
    plaza.youtube.linkChannel(a.youtubeToken, a.channelId, "Renamed Channel");
    const refreshed = await a.post("/me/youtube-channel/refresh", { youtubeAccessToken: a.youtubeToken });
    expect(refreshed).toMatchObject({ status: 200, json: { channelName: "Renamed Channel" } });
    expect(await getItem(plaza, { pk: `USER#${a.id}`, sk: "META" })).toMatchObject({ channelName: "Renamed Channel" });
    expect(await a.post("/me/youtube-channel/refresh", { youtubeAccessToken: a.youtubeToken }))
      .toMatchObject({ status: 429, json: { code: "CHANNEL_REFRESH_DAILY_LIMIT" } });
    const b = await signIn(plaza, "renamer2");
    await post(b, { title: "Other Channel" });
    expect(await b.post("/me/youtube-channel/refresh", { youtubeAccessToken: viewer.youtubeToken }))
      .toMatchObject({ status: 403, json: { code: "CHANNEL_MISMATCH" } });
    expect(posted.register.status).toBe(201);
  });
});
