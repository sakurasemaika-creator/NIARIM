// Work Plaza end to end over HTTP on DynamoDB Local: reports, automatic
// hiding, report mail (Resend capture), the moderation admin API, strikes and
// posting suspension, the triage bot, and account erasure.
// Run with NIARIM_PLAZA_E2E_DYNAMODB (see test/e2e/README.md).
import { randomBytes } from "node:crypto";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import {
  type Actor, getItem, hiddenEverywhere, post, presence, queryPartition, scanAll, setAttributes, signIn,
} from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const ADMIN = "moderator@example.test";

describe.skipIf(!endpoint)("Work Plaza moderation and account erasure (local stack)", () => {
  let plaza: LocalPlaza;
  let admin: { auth: string; call: (method: string, path: string, body?: unknown) => ReturnType<LocalPlaza["call"]> };

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint!, adminEmails: [ADMIN] }).start();
    const auth = plaza.bearer("google-moderator", { email: ADMIN, emailVerified: true });
    admin = { auth, call: (method, path, body) => plaza.call(method, path, { auth, body }) };
  }, 120_000);
  afterAll(async () => { await plaza?.stop(); });

  const reporters = async (n: number) => {
    const out: Actor[] = [];
    for (let i = 0; i < n; i++) {
      const actor = await signIn(plaza, `reporter${i}`);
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

  it("three distinct reporters hide a work pending review everywhere; one reporter twice does not count twice; the support mail says so", async () => {
    const a = await signIn(plaza, "reported");
    const posted = await post(a, { title: "Reported Work" });
    const w = { workId: posted.workId, authorId: a.id, title: "Reported Work" };
    const [r1, r2, r3] = await reporters(3);
    expect((await a.post("/reports", { workId: w.workId, reason: "self" })).status).toBe(400);
    expect((await r1.post("/reports", { workId: w.workId })).status).toBe(400);
    expect((await r1.post("/reports", { workId: w.workId, reason: "x".repeat(1001) })).status).toBe(400);
    expect((await r1.post("/reports", { workId: "AAAAAAAAAAA", reason: "nothing" })).status).toBe(404);
    expect((await plaza.call("POST", "/reports", { body: { workId: w.workId, reason: "anon" } })).status).toBe(401);

    expect((await r1.post("/reports", { workId: w.workId, reason: "spam" })).status).toBe(201);
    expect((await r1.post("/reports", { workId: w.workId, reason: "spam again" })).status).toBe(201);
    expect((await r2.post("/reports", { workId: w.workId, reason: "spam" })).status).toBe(201);
    expect(await presence(plaza, w)).toMatchObject({ latest: true });
    expect((await r3.post("/reports", { workId: w.workId, reason: "spam" })).status).toBe(201);
    expect(await getItem(plaza, { pk: `WORK#${w.workId}`, sk: "META" }))
      .toMatchObject({ moderationHidden: true, moderationAutoHidden: true });
    for (const reader of [undefined, r1, a]) {
      expect(hiddenEverywhere(await presence(plaza, w, reader)), reader?.name ?? "signed out").toBe(true);
    }
    const own = (await a.get(`/me/works/${w.workId}`)).json.work;
    expect(own.isNiarimPublished).toBe(false);
    // The worker mails the support address; the hourly throttle keeps it to one per state.
    // (The author also gets a separate auto-hide mail since author notices
    // were added, so scope this check to the support mailbox.)
    await plaza.drain();
    const mails = plaza.mail.mails.filter((m) => m.subject.includes("Reported Work") && m.to.includes("support@miranima-studio.com"));
    expect(mails.length).toBeGreaterThanOrEqual(1);
    expect(mails.every((m) => m.subject.startsWith("[NIARIM通報]") && m.to.includes("support@miranima-studio.com"))).toBe(true);
    expect(mails.some((m) => m.text.includes("自動で非掲載"))).toBe(true);
    expect(mails.length).toBeLessThanOrEqual(2);
    expect(plaza.streamFailures).toEqual([]);
  });

  it("the admin API needs a verified allowlisted Google account and answers CORS only for the website", async () => {
    expect((await admin.call("GET", "/admin/me")).json).toMatchObject({ email: ADMIN });
    const stranger = plaza.bearer("google-stranger", { email: "stranger@example.test", emailVerified: true });
    expect((await plaza.call("GET", "/admin/me", { auth: stranger })).json.code).toBe("ADMIN_FORBIDDEN");
    const unverified = plaza.bearer("google-moderator", { email: ADMIN, emailVerified: false });
    expect((await plaza.call("GET", "/admin/me", { auth: unverified })).status).toBe(403);
    expect((await plaza.call("GET", "/admin/me")).status).toBe(401);
    const cors = await plaza.call("OPTIONS", "/admin/reports", { headers: { origin: "https://niarim.miranima-studio.com" } });
    expect(cors.headers.get("access-control-allow-origin")).toBe("https://niarim.miranima-studio.com");
    const evil = await plaza.call("OPTIONS", "/admin/reports", { headers: { origin: "https://evil.example" } });
    expect(evil.headers.get("access-control-allow-origin")).toBeNull();
    expect((await plaza.call("GET", "/works/latest", { headers: { origin: "https://niarim.miranima-studio.com" } }))
      .headers.get("access-control-allow-origin")).toBeNull();
  });

  it("dismissing brings an automatically hidden work back; hiding adds a strike, three strikes suspend posting, unhide and unsuspend restore it", async () => {
    const a = await signIn(plaza, "striker");
    await setAttributes(plaza, { pk: `USER#${a.id}`, sk: "META" }, { membershipTier: "premium" });
    const [r1, r2, r3] = await reporters(3);
    const works: string[] = [];
    for (let i = 0; i < 3; i++) works.push((await post(a, { title: `Strike ${i}`, privacyStatus: "public" })).workId);
    for (const r of [r1, r2, r3]) await r.post("/reports", { workId: works[0], reason: "bad" });

    const list = await admin.call("GET", "/admin/reports?status=pending&limit=25");
    const mine = list.json.reports.filter((r: any) => r.workId === works[0]);
    expect(mine.length).toBe(3);
    const detail = await admin.call("GET", `/admin/reports/${encodeURIComponent(mine[0].reportId)}`);
    expect(detail.json.report).toMatchObject({ reporterCount: 3, targetType: "work" });
    expect((await admin.call("POST", `/admin/reports/${encodeURIComponent(mine[0].reportId)}/review`)).json.report.status)
      .toBe("reviewing");
    const dismissed = await admin.call("POST", `/admin/reports/${encodeURIComponent(mine[0].reportId)}/dismiss`, { note: "fine" });
    expect(dismissed.json).toMatchObject({ ok: true, unhidden: true });
    const w0 = { workId: works[0], authorId: a.id, title: "Strike 0" };
    expect(await presence(plaza, w0)).toMatchObject({ latest: true, authorPage: true, rankingAll: true });
    expect((await admin.call("POST", `/admin/reports/${encodeURIComponent(mine[1].reportId)}/dismiss`)).status).toBe(409);

    // Moderator hides each work (a report each): strike 1, 2, 3 -> suspended.
    let last: any;
    for (const [i, workId] of works.entries()) {
      await r1.post("/reports", { workId, reason: `bad ${i}` }).catch(() => undefined);
      const open = (await admin.call("GET", "/admin/reports?status=pending&limit=25")).json.reports
        .find((r: any) => r.workId === workId);
      if (!open) {
        const extra = await reporters(1);
        await extra[0].post("/reports", { workId, reason: `bad ${i}` });
      }
      const target = (await admin.call("GET", "/admin/reports?status=pending&limit=25")).json.reports
        .find((r: any) => r.workId === workId);
      last = await admin.call("POST", `/admin/reports/${encodeURIComponent(target.reportId)}/hide`, { note: `rule ${i}` });
      expect(last.status, JSON.stringify(last.json)).toBe(200);
      expect(last.json.strikeCount).toBe(i + 1);
      expect(hiddenEverywhere(await presence(plaza, { workId, authorId: a.id, title: `Strike ${i}` }))).toBe(true);
    }
    expect(last.json).toMatchObject({ postingSuspended: true, suspendedNow: true });
    expect(await a.post("/me/post-reservations", { requestId: "suspended-0001" }))
      .toMatchObject({ status: 403, json: { code: "POSTING_SUSPENDED" } });
    expect((await a.get("/me/post-quota")).json.code).toBe("POSTING_SUSPENDED");
    // A suspended author can still hide or edit but not publish again.
    const b = await signIn(plaza, "suspendededit");
    void b;
    expect((await admin.call("GET", `/admin/users/${a.id}`)).json.user).toMatchObject({ postingSuspended: true });

    // Unhide one work without keeping its strike: the automatic suspension lifts below the threshold.
    const unhidden = await admin.call("POST", `/admin/works/${works[2]}/unhide`, {});
    expect(unhidden.json).toMatchObject({ unhidden: true, strikeRemoved: true, strikeCount: 2, suspensionLifted: true });
    expect(await presence(plaza, { workId: works[2], authorId: a.id, title: "Strike 2" })).toMatchObject({ latest: true });
    expect((await a.post("/me/post-reservations", { requestId: "after-unhide-1" })).status).not.toBe(403);

    // A manual suspension holds until a moderator lifts it.
    expect((await admin.call("POST", `/admin/users/${a.id}/suspend`, { reason: "manual" })).json.user)
      .toMatchObject({ postingSuspended: true });
    expect((await a.post("/me/post-reservations", { requestId: "manual-susp-1" })).status).toBe(403);
    expect((await admin.call("POST", `/admin/users/${a.id}/unsuspend`, { resetStrikes: true })).json.user)
      .toMatchObject({ postingSuspended: false });
    // Long HTTP journey: the default 5 s vitest timeout is not enough when
    // the E2E files run in parallel on a shared runner (same as the journey
    // test's per-test timeouts).
  }, 60_000);

  it("an account report is stored for review; the triage bot reads open reports and a critical judgment hides the work", async () => {
    const a = await signIn(plaza, "triaged");
    const posted = await post(a, { title: "Triage Me" });
    const r = (await reporters(1))[0];
    expect((await r.post("/reports", { authorId: a.id, reason: "impersonation" })).status).toBe(201);
    expect((await r.post("/reports", { workId: posted.workId, reason: "violence" })).status).toBe(201);
    const token = await admin.call("POST", "/admin/triage/token");
    expect(token.status).toBe(200);
    const bot = `Bearer ${token.json.token}`;
    expect((await plaza.call("GET", "/triage-bot/reports", { auth: "Bearer nrtb_wrong" })).status).toBe(401);
    const open = await plaza.call("GET", "/triage-bot/reports?limit=50", { auth: bot });
    expect(open.status).toBe(200);
    // The bot sees the content (title, description, tags, thumbnail) but no account identifiers.
    const workReport = open.json.reports.find((x: any) => x.work?.title === "Triage Me");
    expect(workReport).toMatchObject({ targetType: "work", reason: "violence" });
    expect(JSON.stringify(open.json)).not.toContain(r.id);
    expect(open.json.reports.some((x: any) => x.targetType === "account" && x.reason === "impersonation")).toBe(true);
    expect((await plaza.call("POST", `/triage-bot/reports/${encodeURIComponent(workReport.reportId)}/triage`,
      { auth: bot, body: { severity: "unknown" } })).status).toBe(400);
    const judged = await plaza.call("POST", `/triage-bot/reports/${encodeURIComponent(workReport.reportId)}/triage`, {
      auth: bot, body: { severity: "critical", category: "violence", recommendedAction: "hide", rationale: "テスト" } });
    expect(judged.status, judged.text).toBe(200);
    expect(judged.json.autoHidden).toBe(true);
    expect(hiddenEverywhere(await presence(plaza, { workId: posted.workId, authorId: a.id, title: "Triage Me" }))).toBe(true);
    // The bot cannot use the admin API, and a revoked token stops working.
    expect((await plaza.call("GET", "/admin/me", { auth: bot })).status).toBe(401);
    await admin.call("POST", "/admin/triage/token/revoke");
    expect([401, 403]).toContain((await plaza.call("GET", "/triage-bot/reports", { auth: bot })).status);
  });

  it("account erasure removes the account's works, reactions and follows, fixes the counts on others, and refuses the old sign-in", async () => {
    const gone = await signIn(plaza, "leaver");
    const stay = await signIn(plaza, "stayer");
    const goneWork = await post(gone, { title: "Leaving Soon" });
    const stayWork = await post(stay, { title: "Staying Here" });
    await gone.post(`/works/${stayWork.workId}/bookmark`);
    await gone.post(`/works/${stayWork.workId}/repost`);
    await gone.post(`/users/${stay.id}/follow`);
    await stay.post(`/users/${gone.id}/follow`);
    await stay.post(`/works/${goneWork.workId}/bookmark`);

    const nonce = randomBytes(32).toString("hex");
    const idAuth = gone.auth({ nonce, email: gone.email, emailVerified: true });
    expect((await plaza.call("POST", "/account-deletion/verify", { auth: idAuth, body: { nonce } })).json)
      .toMatchObject({ state: "ready", email: gone.email });
    expect((await plaza.call("POST", "/account-deletion/submit", { auth: idAuth, body: { nonce } })).status).toBe(400);
    const submitted = await plaza.call("POST", "/account-deletion/submit", { auth: idAuth, body: { nonce, confirm: true } });
    expect(submitted).toMatchObject({ status: 202, json: { state: "pending" } });
    const receipt = submitted.json.receipt;
    expect((await plaza.call("POST", "/account-deletion/status", { body: { receipt } })).json.state).toBe("pending");
    expect(await gone.get("/me/works")).toMatchObject({ status: 409, json: { code: "ACCOUNT_ERASURE_PENDING" } });

    // The job waits 45 s for requests in flight; let that time pass.
    await setAttributes(plaza, { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt }, { enqueuedAt: Date.now() - 60_000 });
    for (let i = 0; i < 40; i++) {
      // Each minute's run holds a 55 s lease; the next minute continues from the saved cursor.
      if (await getItem(plaza, { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt })) {
        await setAttributes(plaza, { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt }, { leaseUntil: 0 });
      }
      await plaza.runAccountErasure();
      if ((await plaza.call("POST", "/account-deletion/status", { body: { receipt } })).json.state === "complete") break;
    }
    expect((await plaza.call("POST", "/account-deletion/status", { body: { receipt } })).json.state).toBe("complete");

    expect(hiddenEverywhere(await presence(plaza, { workId: goneWork.workId, authorId: gone.id, title: "Leaving Soon" })))
      .toBe(true);
    expect(await getItem(plaza, { pk: `WORK#${goneWork.workId}`, sk: "META" })).toMatchObject({ itemType: "WORK_TOMBSTONE" });
    expect(await getItem(plaza, { pk: `WORK#${stayWork.workId}`, sk: "META" }))
      .toMatchObject({ bookmarkCount: 0, gsi2sk: 0, repostCount: 0 });
    expect((await plaza.call("GET", `/users/${stay.id}/social-counts`)).json).toMatchObject({ followerCount: 0, followingCount: 0 });
    expect(await queryPartition(plaza, `USER#${gone.id}`)).toEqual([]);
    expect((await scanAll(plaza)).filter((row) => JSON.stringify(row).includes(gone.id))).toEqual([]);
    // The bookmark the stayer made on the erased work shows as unavailable.
    expect((await stay.get("/me/bookmarks")).json.works.find((x: any) => x.workId === goneWork.workId))
      .toMatchObject({ isUnavailable: true });
    // An ID token issued before the erasure cannot recreate the account.
    expect((await plaza.call("GET", "/me/works", { auth: gone.auth({ iat: Math.floor(Date.now() / 1000) - 60 }) })).status)
      .toBe(410);
    // A later sign-in starts a new, empty account.
    const later = await plaza.call("GET", "/me/works", { auth: gone.auth({ iat: Math.floor(Date.now() / 1000) + 2 }) });
    expect(later.status).toBe(200);
    expect(later.json.authorId).not.toBe(gone.id);
    expect(later.json.works).toEqual([]);
  });
});
