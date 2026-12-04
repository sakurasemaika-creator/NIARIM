// Account erasure end to end over HTTP on DynamoDB Local: the account first
// makes every kind of record the server keeps today, through the same API the
// app and the admin page use (plus the two records only Google can sign, put
// directly), then deletes itself. Afterwards no row in the whole table may
// name the account, its Google subject or its e-mail, except the records the
// privacy policy says are kept (article 7, paragraph 6): the hashed Google
// identifier for 2 hours, the completion receipt for 24 hours, the stripped
// ad-reward receipt and the work-ID-only tombstone.
// Run with NIARIM_PLAZA_E2E_DYNAMODB (see test/e2e/README.md).
import { createHash, randomBytes } from "node:crypto";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, getItem, post, putItem, scanAll, setAttributes, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const ADMIN = "moderator@example.test";

describe.skipIf(!endpoint)("Work Plaza account erasure of every record kind (local stack)", () => {
  let plaza: LocalPlaza;
  let admin: (method: string, path: string, body?: unknown) => ReturnType<LocalPlaza["call"]>;

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint!, adminEmails: [ADMIN] }).start();
    const auth = plaza.bearer("google-moderator", { email: ADMIN, emailVerified: true });
    admin = (method, path, body) => plaza.call(method, path, { auth, body });
  }, 120_000);
  afterAll(async () => { await plaza?.stop(); });

  const ok = async (label: string, reply: Promise<{ status: number; text: string; json?: any }>, ...statuses: number[]) => {
    const r = await reply;
    expect(statuses.length ? statuses : [200, 201, 204], `${label}: ${r.text}`).toContain(r.status);
    return r;
  };

  async function erase(a: Actor): Promise<void> {
    const nonce = randomBytes(32).toString("hex");
    const auth = a.auth({ nonce, email: a.email, emailVerified: true });
    const submitted = await plaza.call("POST", "/account-deletion/submit", { auth, body: { nonce, confirm: true } });
    expect(submitted.status, submitted.text).toBe(202);
    const receipt = submitted.json.receipt;
    const job = { pk: "ACCOUNT_ERASURE_QUEUE", sk: receipt };
    await setAttributes(plaza, job, { enqueuedAt: Date.now() - 60_000 });
    for (let i = 0; i < 400; i++) {
      if (await getItem(plaza, job)) await setAttributes(plaza, job, { leaseUntil: 0 });
      await plaza.runAccountErasure();
      if ((await plaza.call("POST", "/account-deletion/status", { body: { receipt } })).json.state === "complete") return;
    }
    throw new Error("erasure did not finish");
  }

  it("removes every record that names the account and keeps only what the privacy policy lists", async () => {
    const leaver = await signIn(plaza, "leaver");
    const other = await signIn(plaza, "other");
    const third = await signIn(plaza, "third");

    // Works: one reservation made and taken back, one posted (reservation
    // used, daily counter, overview row), and another person's work to react to.
    const dropped = await ok("reservation", leaver.post("/me/post-reservations", { requestId: randomBytes(8).toString("hex") }));
    await ok("cancel reservation", leaver.del(`/me/post-reservations/${dropped.json.reservationId}`));
    const own = await post(leaver, { title: "Leaver Work", description: "about my work" });
    expect(own.register.status, own.register.text).toBe(201);
    await ok("overview", leaver.patch(`/works/${own.workId}/metadata`, { title: "Leaver Work", description: "edited overview" }));
    const theirs = await post(other, { title: "Other Work" });
    expect(theirs.register.status, theirs.register.text).toBe(201);

    // Reactions, tags, follows both ways, blocks both ways.
    await ok("bookmark", leaver.post(`/works/${theirs.workId}/bookmark`));
    await ok("repost", leaver.post(`/works/${theirs.workId}/repost`));
    await ok("tag", leaver.patch(`/works/${theirs.workId}/tags`, { action: "add", tag: "leaver-tag" }));
    await ok("bookmark own", other.post(`/works/${own.workId}/bookmark`));
    await ok("follow out", leaver.post(`/users/${other.id}/follow`));
    await ok("follow in", other.post(`/users/${leaver.id}/follow`));
    await ok("block out", leaver.post("/blocks", { blockedUserId: third.id }));
    await ok("block in", third.post("/blocks", { blockedUserId: leaver.id }));

    // Reports as the reporter (a work and an account) and as the target.
    await ok("report work", leaver.post("/reports", { workId: theirs.workId, reason: "leaver reports" }));
    await ok("report account", leaver.post("/reports", { authorId: other.id, reason: "leaver reports account" }));
    await ok("reported work", other.post("/reports", { workId: own.workId, reason: "about leaver work" }));
    const fourth = await signIn(plaza, "fourth");
    await ok("reported account", fourth.post("/reports", { authorId: leaver.id, reason: "about leaver" }));

    // Push notifications (token row and the device-to-owner binding).
    await ok("push token", leaver.put(`/users/${leaver.id}/push-token`, { token: "fcm-leaver-device", platform: "android" }));

    // Opal coupon (wallet, history, redemption marker, attempt counter) and a
    // present addressed to this account and another one.
    const until = new Date(Date.now() + 7 * 86_400_000).toISOString();
    const coupon = await ok("coupon", admin("POST", "/admin/gifts/coupons", { coins: 100, validUntil: until, code: "LEAVERCOUPON" }));
    const code = coupon.json?.coupon?.code ?? "LEAVERCOUPON";
    await ok("wrong code", leaver.post("/me/gifts/coupons/redeem", { code: "NOSUCHCODE99", requestId: randomBytes(8).toString("hex") }), 404, 409, 400);
    await ok("redeem", leaver.post("/me/gifts/coupons/redeem", { code, requestId: randomBytes(8).toString("hex") }));
    const present = await ok("present", admin("POST", "/admin/gifts/presents", {
      coins: 50, title: "For you two", claimUntil: until, eligibility: { accountIds: [leaver.id, other.id] },
    }));
    const presentId = present.json.present.id ?? present.json.present.presentId;
    await ok("claim", leaver.post(`/me/gifts/presents/${presentId}/claim`, { requestId: randomBytes(8).toString("hex") }));

    // Login bonus, missions, the plaza timer and a rewarded-ad invitation.
    await ok("visit", leaver.post("/me/login-bonus/visit"));
    await ok("bonus", leaver.get("/me/login-bonus"));
    await ok("recurring", leaver.get("/me/missions/recurring"));
    await ok("missions", leaver.get("/me/missions"));
    await ok("plaza pulse", leaver.post("/me/missions/plaza/pulse", { sessionId: randomBytes(16).toString("hex") }));
    await ok("ad session", leaver.post("/me/rewards/ad-session"));
    // The daily claim starts the day's double-reward ad chain (one row
    // naming the account), and a double ad session binds its ticket.
    const claimed = await ok("daily bonus", leaver.post("/me/login-bonus/claim", { kind: "daily" }));
    const offer = claimed.json.adDouble;
    expect(offer?.ticket, claimed.text).toEqual(expect.any(String));
    await ok("double ad session", leaver.post("/me/login-bonus/ad-session", {
      ticket: offer.ticket, rewardCoins: offer.rewardCoins, offerVersion: offer.offerVersion,
    }));

    // Moderation: an admin message (in-app notice + mail) and the mail
    // throttle markers the report worker writes; publication notices.
    await ok("admin message", admin("POST", `/admin/users/${leaver.id}/message`, { kind: "info", message: "hello" }));
    await plaza.drain();

    // The two records only Google can sign: a Play purchase-token binding and
    // a verified AdMob reward receipt.
    const tx = randomBytes(8).toString("hex");
    const purchase = createHash("sha256").update("leaver-purchase-token").digest("hex");
    await putItem(plaza, { pk: `PLAY_PURCHASE#${purchase}`, sk: "META", itemType: "PLAY_PURCHASE_TOKEN",
      niarimUserId: leaver.id, productId: "niarim_premium_monthly" });
    await putItem(plaza, { pk: `ADMOB_TX#${tx}`, sk: "META", itemType: "REWARDED_AD_RECEIPT",
      niarimUserId: leaver.id, transactionId: tx, offerVersion: "v1", earnedCoins: 10,
      sessionNonce: randomBytes(8).toString("hex"), adUnitSuffix: "1", receivedAtMs: Date.now(),
      ttl: Math.floor(Date.now() / 1000) + 3600 });
    const doubleTx = randomBytes(8).toString("hex");
    await putItem(plaza, { pk: `ADMOB_TX#${doubleTx}`, sk: "META", itemType: "REWARDED_AD_RECEIPT",
      niarimUserId: leaver.id, transactionId: doubleTx, offerVersion: "v1", earnedCoins: 20,
      bonusMultiplier: 2, sessionNonce: randomBytes(8).toString("hex"), adUnitSuffix: "1",
      receivedAtMs: Date.now(), ttl: Math.floor(Date.now() / 1000) + 3600 });

    const names = (row: unknown) => {
      const text = JSON.stringify(row);
      return text.includes(leaver.id) || text.includes(leaver.sub) || text.includes(leaver.email);
    };
    const before = (await scanAll(plaza)).filter(names);
    const kinds = new Set(before.map((row) => row.itemType ?? row.pk.split("#")[0]));
    // Every kind of record the account makes is in the table before erasure.
    for (const kind of [
      "USER", "GOOGLE_SUB_LOOKUP", "WORK", "WORK_DETAIL", "POST_RESERVATION", "DAILY_COUNTER",
      "BOOKMARK", "BOOKMARK_TIME", "REPOST", "REPOST_TIME", "FOLLOWER_RECORD", "FOLLOWING_RECORD", "BLOCK", "REPORT", "REPORT_COUNTER",
      "DEVICE_TOKEN", "DEVICE_OWNER_V1", "COIN_WALLET", "COIN_HISTORY", "OPAL_COUPON_REDEMPTION",
      "OPAL_COUPON_ATTEMPTS", "OPAL_PRESENT", "OPAL_PRESENT_CLAIM", "MODERATION_MESSAGE",
      "PLAY_PURCHASE_TOKEN", "REWARDED_AD_RECEIPT", "REWARDED_AD_SESSION", "FEED_CHANGE",
      "LOGIN_AD_DOUBLE_V1",
    ]) expect([...kinds], kind).toContain(kind);

    await erase(leaver);

    const after = await scanAll(plaza);
    expect(after.filter(names).map((row) => `${row.pk} ${row.sk} ${row.itemType}`)).toEqual([]);
    // What the policy keeps.
    const hashed = createHash("sha256").update(leaver.sub).digest("hex");
    const boundary = after.find((row) => row.pk === `ACCOUNT_ERASURE_BOUNDARY#${hashed}`);
    expect(boundary?.ttl - Date.now() / 1000).toBeLessThanOrEqual(2 * 3600);
    const complete = after.filter((row) => row.itemType === "ACCOUNT_ERASURE_COMPLETE");
    expect(complete.length).toBe(1);
    expect(complete[0].ttl - Date.now() / 1000).toBeLessThanOrEqual(24 * 3600);
    expect(await getItem(plaza, { pk: `WORK#${own.workId}`, sk: "META" }))
      .toEqual({ pk: `WORK#${own.workId}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: own.workId });
    expect(await getItem(plaza, { pk: `ADMOB_TX#${tx}`, sk: "META" }))
      .toEqual({ pk: `ADMOB_TX#${tx}`, sk: "META", itemType: "REWARDED_AD_RECEIPT", transactionId: tx,
        ttl: expect.any(Number) });
    expect(await getItem(plaza, { pk: `ADMOB_TX#${doubleTx}`, sk: "META" }))
      .toEqual({ pk: `ADMOB_TX#${doubleTx}`, sk: "META", itemType: "REWARDED_AD_RECEIPT",
        transactionId: doubleTx, ttl: expect.any(Number) });
    // Other people keep their records and their counts are corrected.
    const presentRow = after.find((row) => row.itemType === "OPAL_PRESENT");
    expect(presentRow.eligibility.accountIds).toEqual([other.id]);
    expect((await plaza.call("GET", `/users/${other.id}/social-counts`)).json)
      .toEqual({ followerCount: 0, followingCount: 0 });
    expect(await getItem(plaza, { pk: `WORK#${theirs.workId}`, sk: "META" }))
      .toMatchObject({ bookmarkCount: 0, repostCount: 0, authorId: other.id });
    expect((await other.get("/me/blocks")).json.blockedUserIds).toEqual([]);
    expect((await third.get("/me/blocks")).json.blockedUserIds).toEqual([]);
    // The other person can still claim the present addressed to them.
    await ok("other claims", other.post(`/me/gifts/presents/${presentId}/claim`, { requestId: randomBytes(8).toString("hex") }));
  }, 300_000);
});
