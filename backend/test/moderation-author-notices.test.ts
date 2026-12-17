import type { APIGatewayProxyEventV2, APIGatewayProxyStructuredResultV2 } from "aws-lambda";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const mocks = vi.hoisted(() => ({
  authenticate: vi.fn(),
  getUser: vi.fn(),
  verifyGoogleIdentity: vi.fn(),
  readSecureParameter: vi.fn(),
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: mocks.authenticate,
  getUser: mocks.getUser,
  verifyGoogleIdentity: mocks.verifyGoogleIdentity,
  tryAuthenticate: vi.fn(async () => null),
  cacheChannelInfo: vi.fn(async () => {}),
}));
vi.mock("../src/lib/ssmParameters", () => ({ readSecureParameter: mocks.readSecureParameter }));

import { ddb } from "../src/lib/dynamo";
import { ApiError } from "../src/lib/response";
import { handler } from "../src/api/handler";
import { processNewReport } from "../src/batch/moderationWorker";
import {
  authorAutoHiddenMail,
  authorSuspendedMail,
  MODERATION_MESSAGE_TEMPLATES,
} from "../src/lib/moderationNotices";
import { communityNoticeContent } from "../src/lib/communityNotifications";

const fake = new FakeDynamo();
vi.spyOn(ddb, "send").mockImplementation(fake.send as never);

const ADMIN_PARAM = "/niarim/moderation/admin-emails";
const RESEND_PARAM = "/niarim/moderation/resend-api-key";
const ORIGIN = "https://niarim.miranima-studio.com";
const author = "N" + "a".repeat(32);
const reporters = ["b", "c", "d"].map((c) => "N" + c.repeat(32));
const workIds = ["W".repeat(11), "X".repeat(11), "Y".repeat(11)];
let params: Record<string, string>;
let fetchCalls: { url: string; body: Record<string, unknown> }[];

function seedUser(id: string, extra: Record<string, unknown> = {}) {
  fake.put({
    itemType: "USER", pk: `USER#${id}`, sk: "META", niarimUserId: id, googleSub: id,
    membershipTier: "free", followerCount: 0, followingCount: 0, createdAt: "2026-11-01T00:00:00.000Z",
    channelName: id === author ? "Author Channel" : "Someone", ...extra,
  });
}

function seedWork(workId: string, extra: Record<string, unknown> = {}) {
  fake.put({
    itemType: "WORK", pk: `WORK#${workId}`, sk: "META", workId, youtubeVideoId: workId,
    authorId: author, title: `Title ${workId}`, tags: ["tag"], channelName: "Author Channel",
    youtubeUrl: `https://www.youtube.com/watch?v=${workId}`,
    thumbnailUrl: `https://i.ytimg.com/vi/${workId}/hqdefault.jpg`,
    isNiarimPublished: true, youtubePrivacyStatus: "public", postedAt: "2026-11-01T00:00:00.000Z",
    bookmarkCount: 0, repostCount: 0, ...extra,
  });
  fake.put({ itemType: "WORK_DETAIL", pk: `WORK#${workId}`, sk: "DETAIL", description: `About ${workId}` });
}

function seedReport(workId: string, reporter: string, at: string) {
  const item = {
    itemType: "REPORT", pk: `WORK#${workId}`, sk: `REPORT#${reporter}#${at}`, workId, targetId: author,
    reporterId: reporter, reason: "不適切です", status: "pending", createdAt: at,
    gsi7pk: "REPORT_STATUS#pending", gsi7sk: at,
  };
  fake.put(item);
  return item;
}

function httpEvent(method: string, path: string, options: {
  body?: unknown; query?: Record<string, string>; origin?: string; token?: boolean;
} = {}): APIGatewayProxyEventV2 {
  return {
    requestContext: { http: { method, path } },
    headers: {
      ...(options.token === false ? {} : { authorization: "Bearer <redacted>" }),
      ...(options.origin ? { origin: options.origin } : {}),
    },
    body: options.body === undefined ? undefined : JSON.stringify(options.body),
    queryStringParameters: options.query,
  } as unknown as APIGatewayProxyEventV2;
}

async function call(method: string, path: string, options: Parameters<typeof httpEvent>[2] = {}) {
  const response = await handler(httpEvent(method, path, options)) as APIGatewayProxyStructuredResultV2;
  return { status: response.statusCode, body: JSON.parse(response.body || "{}") };
}

function admin(email = "owner@example.com") {
  mocks.verifyGoogleIdentity.mockResolvedValue({ sub: "g", email, email_verified: true });
}

function noticesFor(userId: string, kind?: string) {
  return [...fake.items.values()].filter((item) =>
    item.pk === `USER#${userId}` && item.itemType === "COMMUNITY_ACTIVITY_V1" &&
    (kind === undefined || item.kind === kind));
}

beforeEach(() => {
  fake.items.clear();
  fake.calls.length = 0;
  fetchCalls = [];
  vi.clearAllMocks();
  vi.unstubAllEnvs();
  vi.stubEnv("TABLE_NAME", "moderation-test");
  vi.stubEnv("MODERATION_ADMIN_EMAILS_PARAMETER", ADMIN_PARAM);
  vi.stubEnv("MODERATION_RESEND_API_KEY_PARAMETER", RESEND_PARAM);
  params = { [ADMIN_PARAM]: " Owner@Example.com , helper@example.com " };
  mocks.readSecureParameter.mockImplementation(async (name: string) => params[name]);
  mocks.getUser.mockImplementation(async (id: string) => fake.get(`USER#${id}`, "META"));
  mocks.authenticate.mockImplementation(async () => ({ niarimUserId: author, googleSub: author }));
  vi.stubGlobal("fetch", vi.fn(async (url: string, init: { body?: string }) => {
    fetchCalls.push({ url, body: JSON.parse(init.body ?? "{}") });
    return { ok: true, status: 200 } as Response;
  }));
  admin();
  seedUser(author, { contactEmail: "author@example.com" });
  for (const id of reporters) seedUser(id);
});

describe("author notice on automatic hiding", () => {
  it("notifies the author in-app once when the third distinct reporter arrives", async () => {
    seedWork(workIds[0]);
    const first = seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    await processNewReport({ pk: first.pk, sk: first.sk });
    const second = seedReport(workIds[0], reporters[1], "2026-11-25T02:00:00.000Z");
    await processNewReport({ pk: second.pk, sk: second.sk });
    expect(noticesFor(author, "workAutoHidden")).toHaveLength(0);
    const third = seedReport(workIds[0], reporters[2], "2026-11-25T03:00:00.000Z");
    await processNewReport({ pk: third.pk, sk: third.sk });
    const work = fake.get(`WORK#${workIds[0]}`, "META") as Record<string, unknown>;
    expect(work.moderationAutoHidden).toBe(true);
    expect(work.moderationAuthorNotifiedAt).toEqual(expect.any(String));
    const notices = noticesFor(author, "workAutoHidden");
    expect(notices).toHaveLength(1);
    expect(notices[0]).toMatchObject({ kind: "workAutoHidden", workId: workIds[0] });
    // Reprocessing the same report does not duplicate the notice or the mail.
    await processNewReport({ pk: third.pk, sk: third.sk });
    expect(noticesFor(author, "workAutoHidden")).toHaveLength(1);
  });

  it("mails the author as well when a contact email is stored", async () => {
    params[RESEND_PARAM] = "re_test_key";
    seedWork(workIds[0]);
    for (const [i, reporter] of reporters.entries()) {
      const report = seedReport(workIds[0], reporter, `2026-11-25T0${i + 1}:00:00.000Z`);
      await processNewReport({ pk: report.pk, sk: report.sk });
    }
    expect(fetchCalls).toHaveLength(3); // operator mail x2 (first + auto-hidden) + author mail
    const authorMail = fetchCalls.find((c) => (c.body.to as string[])[0] === "author@example.com");
    expect(authorMail).toBeDefined();
    expect(authorMail?.body.subject).toContain("一時的に非表示");
    expect(authorMail?.body.text as string).toContain("不適切な内容の可能性がある投稿");
    expect(authorMail?.body.text as string).toContain("利用実績のあるアクティブユーザーからの通報が基準に達した");
    expect(authorMail?.body.text as string).toContain("established, active users reached the threshold");
    expect(authorMail?.body.text as string).not.toContain("違反");
    expect(authorMail?.body.text as string).toContain("10営業日");
  });

  it("sends only the in-app notice when no contact email is stored", async () => {
    params[RESEND_PARAM] = "re_test_key";
    const user = fake.get(`USER#${author}`, "META") as Record<string, unknown>;
    delete user.contactEmail;
    fake.put(user as never);
    seedWork(workIds[0]);
    for (const [i, reporter] of reporters.entries()) {
      const report = seedReport(workIds[0], reporter, `2026-11-25T0${i + 1}:00:00.000Z`);
      await processNewReport({ pk: report.pk, sk: report.sk });
    }
    expect(noticesFor(author, "workAutoHidden")).toHaveLength(1);
    expect(fetchCalls.filter((c) => (c.body.to as string[])[0] === "author@example.com")).toHaveLength(0);
  });
});

describe("author notice on AI triage auto-hide", () => {
  it("notifies the author with the ai wording when a critical triage hides the work", async () => {
    params[RESEND_PARAM] = "re_test_key";
    seedWork(workIds[0]);
    const report = seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    const { applyTriageJudgment } = await import("../src/lib/moderationTriage");
    const result = await applyTriageJudgment(
      { pk: report.pk, sk: report.sk },
      { severity: "critical", category: "other", recommendedAction: "hide", rationale: "テスト用の見立てです" },
      "subscription",
    );
    expect(result).toEqual({ autoHidden: true });
    const work = fake.get(`WORK#${workIds[0]}`, "META") as Record<string, unknown>;
    expect(work.moderationAutoHidden).toBe(true);
    expect(work.moderationAutoHiddenReason).toBe("ai");
    expect(work.moderationAuthorNotifiedAt).toEqual(expect.any(String));
    const notices = noticesFor(author, "workAutoHiddenAi");
    expect(notices).toHaveLength(1);
    expect(notices[0]).toMatchObject({ kind: "workAutoHiddenAi", workId: workIds[0] });
    expect(noticesFor(author, "workAutoHidden")).toHaveLength(0);
    const authorMail = fetchCalls.find((c) => (c.body.to as string[])[0] === "author@example.com");
    expect(authorMail).toBeDefined();
    expect(authorMail?.body.text as string).toContain("内容の確認のため");
    expect(authorMail?.body.text as string).toContain("10営業日");
    expect(authorMail?.body.text as string).toContain("within 10 business days");
    expect(authorMail?.body.text as string).not.toContain("利用実績のあるアクティブユーザーからの通報が基準に達した");
    expect(authorMail?.body.text as string).not.toContain("established, active users reached the threshold");
    expect(authorMail?.body.text as string).not.toContain("違反");
    // A later report does not notify again.
    const second = seedReport(workIds[0], reporters[1], "2026-11-25T02:00:00.000Z");
    await processNewReport({ pk: second.pk, sk: second.sk });
    expect(noticesFor(author, "workAutoHiddenAi")).toHaveLength(1);
    expect(noticesFor(author, "workAutoHidden")).toHaveLength(0);
  });

  it("uses the ai wording when the worker notifies after a triage hide", async () => {
    params[RESEND_PARAM] = "re_test_key";
    seedWork(workIds[0], {
      moderationHidden: true, moderationAutoHidden: true,
      moderationAutoHiddenAt: "2026-11-25T00:30:00.000Z", moderationAutoHiddenReason: "ai",
    });
    const report = seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    await processNewReport({ pk: report.pk, sk: report.sk });
    const notices = noticesFor(author, "workAutoHiddenAi");
    expect(notices).toHaveLength(1);
    expect(notices[0]).toMatchObject({ kind: "workAutoHiddenAi", workId: workIds[0] });
    expect(noticesFor(author, "workAutoHidden")).toHaveLength(0);
    const authorMail = fetchCalls.find((c) => (c.body.to as string[])[0] === "author@example.com");
    expect(authorMail?.body.text as string).toContain("内容の確認のため");
    expect(authorMail?.body.text as string).not.toContain("利用実績のあるアクティブユーザーからの通報が基準に達した");
    expect(authorMail?.body.text as string).not.toContain("established, active users reached the threshold");
  });
});

describe("author notice on posting suspension", () => {
  it("notifies the author when the third strike suspends posting", async () => {
    for (const workId of workIds) {
      seedWork(workId);
      const report = seedReport(workId, reporters[0], "2026-11-25T01:00:00.000Z");
      const { encodeReportId } = await import("../src/lib/moderation");
      const response = await call("POST", `/admin/reports/${encodeReportId(report)}/hide`, { body: {} });
      expect(response.status).toBe(200);
    }
    const user = fake.get(`USER#${author}`, "META") as Record<string, unknown>;
    expect(user.postingSuspended).toBe(true);
    expect(user.moderationSuspendNotifiedAt).toEqual(expect.any(String));
    const notices = noticesFor(author, "postingSuspended");
    expect(notices).toHaveLength(1);
    expect(notices[0]).toMatchObject({ kind: "postingSuspended" });
  });

  it("notifies the author on a manual suspension from the admin page", async () => {
    seedUser(author, { contactEmail: "author@example.com" });
    const response = await call("POST", `/admin/users/${author}/suspend`, { body: { reason: "運営の判断による停止" } });
    expect(response.status).toBe(200);
    expect(noticesFor(author, "postingSuspended")).toHaveLength(1);
  });
});

describe("admin follow-up messages to the author", () => {
  it("delivers in-app and by mail at the same time, and keeps a history", async () => {
    params[RESEND_PARAM] = "re_test_key";
    const sent = await call("POST", `/admin/users/${author}/message`, {
      body: { kind: "cleared", message: "確認の結果、問題ありませんでした。作品を再び表示しています。" },
    });
    expect(sent.status).toBe(200);
    expect(sent.body).toMatchObject({ ok: true, inAppSent: true, emailSent: true });
    const notices = noticesFor(author, "moderationFollowUp");
    expect(notices).toHaveLength(1);
    expect(notices[0].message).toBe("確認の結果、問題ありませんでした。作品を再び表示しています。");
    const authorMail = fetchCalls.find((c) => (c.body.to as string[])[0] === "author@example.com");
    expect(authorMail?.body.text as string).toContain("確認の結果、問題ありませんでした。");
    const listed = await call("GET", `/admin/users/${author}/messages`);
    expect(listed.status).toBe(200);
    expect(listed.body.messages).toHaveLength(1);
    expect(listed.body.messages[0]).toMatchObject({ kind: "cleared", emailSent: true, inAppSent: true });
  });

  it("rejects bad kinds, empty messages and unknown accounts", async () => {
    expect((await call("POST", `/admin/users/${author}/message`, {
      body: { kind: "bogus", message: "x" },
    })).status).toBe(400);
    expect((await call("POST", `/admin/users/${author}/message`, {
      body: { kind: "info", message: "   " },
    })).status).toBe(400);
    const unknown = "N" + "f".repeat(32);
    const missing = await call("POST", `/admin/users/${unknown}/message`, {
      body: { kind: "info", message: "hello" },
    });
    expect(missing.status).toBe(404);
  });

  it("shows pending and reviewing counts in the admin settings", async () => {
    seedWork(workIds[0]);
    seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    const me = await call("GET", "/admin/me");
    expect(me.status).toBe(200);
    expect(me.body.settings.reportCounts).toEqual({ pending: 1, reviewing: 0 });
  });
});

describe("author-facing wording", () => {
  it("never calls the work a violation in auto-hide, suspension or template texts", () => {
    const texts = [
      authorAutoHiddenMail("タイトル").subject + authorAutoHiddenMail("タイトル").text,
      authorSuspendedMail(3).subject + authorSuspendedMail(3).text,
      // The "info" template is intentionally empty (free text), so only
      // the fixed templates are checked for the phrasing.
      MODERATION_MESSAGE_TEMPLATES.cleared,
      MODERATION_MESSAGE_TEMPLATES.upheld,
    ];
    // The AI-triage variant states no reason beyond a content review, so
    // it contains neither "不適切" nor a report count.
    const aiText = authorAutoHiddenMail("タイトル", "ai").subject + authorAutoHiddenMail("タイトル", "ai").text;
    for (const text of [...texts, aiText]) expect(text).not.toContain("違反");
    for (const text of texts) expect(text).toContain("不適切");
    expect(aiText).toContain("内容の確認のため");
    // The auto-hide mail states the active-user report threshold.
    const autoHidden = authorAutoHiddenMail("タイトル").text;
    expect(autoHidden).toContain("利用実績のあるアクティブユーザーからの通報が基準に達した");
    expect(autoHidden).toContain("established, active users reached the threshold");
    // The AI-triage variant never states a report count.
    const autoHiddenAi = authorAutoHiddenMail("タイトル", "ai").text;
    expect(autoHiddenAi).toContain("内容の確認のため");
    expect(autoHiddenAi).toContain("10営業日");
    expect(autoHiddenAi).toContain("within 10 business days");
    expect(autoHiddenAi).not.toContain("利用実績のあるアクティブユーザーからの通報が基準に達した");
    expect(autoHiddenAi).not.toContain("established, active users reached the threshold");
  });

  it("states the 10-business-day aim in the in-app auto-hide notice for both reasons", () => {
    // The 3-reporter notice states the threshold and the response aim.
    const autoHidden = communityNoticeContent.workAutoHidden.body;
    expect(autoHidden).toContain("利用実績のあるアクティブユーザーからの通報が基準に達した");
    expect(autoHidden).toContain("10営業日");
    expect(autoHidden).toContain("土日祝を除いて日本時間で数えます");
    // The AI-triage notice states the aim but never a report count.
    const autoHiddenAi = communityNoticeContent.workAutoHiddenAi.body;
    expect(autoHiddenAi).toContain("10営業日");
    expect(autoHiddenAi).not.toContain("利用実績のあるアクティブユーザーからの通報が基準に達した");
  });

  it("rejects the suspended posting error without the word violation", async () => {
    const { assertPostingAllowed } = await import("../src/lib/moderation");
    expect(() => assertPostingAllowed({ postingSuspended: true })).toThrow(ApiError);
    try {
      assertPostingAllowed({ postingSuspended: true });
    } catch (error) {
      expect((error as ApiError).message).not.toContain("違反");
    }
  });
});
