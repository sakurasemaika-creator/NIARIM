import type { APIGatewayProxyEventV2, APIGatewayProxyStructuredResultV2 } from "aws-lambda";
import { QueryCommand } from "@aws-sdk/lib-dynamodb";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const mocks = vi.hoisted(() => ({
  authenticate: vi.fn(),
  getUser: vi.fn(),
  verifyGoogleIdentity: vi.fn(),
  readSecureParameter: vi.fn(),
  reserveReportQuota: vi.fn(async () => {}),
  reservePostQuota: vi.fn(async () => ({
    day: "20261130", resetsAt: new Date("2026-12-01T08:00:00.000Z"),
  })),
  getVideoSnippet: vi.fn(),
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: mocks.authenticate,
  getUser: mocks.getUser,
  verifyGoogleIdentity: mocks.verifyGoogleIdentity,
  tryAuthenticate: vi.fn(async () => null),
  cacheChannelInfo: vi.fn(async () => {}),
}));
vi.mock("../src/lib/ssmParameters", () => ({ readSecureParameter: mocks.readSecureParameter }));
vi.mock("../src/lib/reportQuota", () => ({ reserveReportQuota: mocks.reserveReportQuota }));
vi.mock("../src/lib/quota", () => ({
  reservePostQuota: mocks.reservePostQuota, releasePostQuota: vi.fn(async () => {}),
}));
vi.mock("../src/lib/youtube", () => ({
  getVideoSnippet: mocks.getVideoSnippet,
  getOwnChannelInfo: mocks.getVideoSnippet,
  verifyVideoOwnership: vi.fn(() => ({ ok: true })),
}));

import { ddb } from "../src/lib/dynamo";
import { ApiError } from "../src/lib/response";
import { handler } from "../src/api/handler";
import { createReport } from "../src/api/routes/reports";
import { createWork } from "../src/api/routes/worksCreate";
import { updateWork } from "../src/api/routes/worksUpdate";
import {
  applyReporterThreshold,
  decodeReportId,
  encodeReportId,
  moderationConfig,
  reporterWeight,
} from "../src/lib/moderation";
import { CHILD_SAFETY_MAIL_DAILY_CAP, CHILD_SAFETY_SUBJECT_PREFIX, notifyNewReport, reportMail, SUBJECT_PREFIX } from "../src/lib/moderationNotify";
import { processNewReport, handler as workerHandler } from "../src/batch/moderationWorker";

const fake = new FakeDynamo();
vi.spyOn(ddb, "send").mockImplementation(fake.send as never);

const ADMIN_PARAM = "/niarim/moderation/admin-emails";
const RESEND_PARAM = "/niarim/moderation/resend-api-key";
const ORIGIN = "https://niarim.miranima-studio.com";
const author = "N" + "a".repeat(32);
const reporters = ["b", "c", "d", "e"].map((c) => "N" + c.repeat(32));
const workIds = ["W".repeat(11), "X".repeat(11), "Y".repeat(11), "Z".repeat(11)];
let params: Record<string, string>;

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

function seedReport(workId: string | undefined, reporter: string, at: string, extra: Record<string, unknown> = {}) {
  const pk = workId ? `WORK#${workId}` : `USER#${author}`;
  const item = {
    itemType: "REPORT", pk, sk: `REPORT#${reporter}#${at}`, workId, targetId: author,
    reporterId: reporter, reason: "不適切です", status: "pending", createdAt: at,
    gsi7pk: "REPORT_STATUS#pending", gsi7sk: at, ...extra,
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
      ...(options.token === false ? {} : { authorization: "Bearer token" }),
      ...(options.origin ? { origin: options.origin } : {}),
    },
    body: options.body === undefined ? undefined : JSON.stringify(options.body),
    queryStringParameters: options.query,
  } as unknown as APIGatewayProxyEventV2;
}

async function call(method: string, path: string, options: Parameters<typeof httpEvent>[2] = {}) {
  const response = await handler(httpEvent(method, path, options)) as APIGatewayProxyStructuredResultV2;
  return { status: response.statusCode, headers: response.headers ?? {}, body: JSON.parse(response.body || "{}") };
}

function admin(email = "owner@example.com", verified = true) {
  mocks.verifyGoogleIdentity.mockResolvedValue({ sub: "g", email, email_verified: verified });
}

beforeEach(() => {
  fake.items.clear();
  fake.calls.length = 0;
  vi.clearAllMocks();
  vi.unstubAllEnvs();
  vi.stubEnv("TABLE_NAME", "moderation-test");
  vi.stubEnv("MODERATION_ADMIN_EMAILS_PARAMETER", ADMIN_PARAM);
  vi.stubEnv("MODERATION_RESEND_API_KEY_PARAMETER", RESEND_PARAM);
  params = { [ADMIN_PARAM]: " Owner@Example.com , helper@example.com " };
  mocks.readSecureParameter.mockImplementation(async (name: string) => params[name]);
  mocks.getUser.mockImplementation(async (id: string) => fake.get(`USER#${id}`, "META"));
  admin();
  seedUser(author);
  for (const id of reporters) seedUser(id);
});

describe("admin authentication", () => {
  it("requires a valid Google identity before reading a missing admin allowlist", async () => {
    delete params[ADMIN_PARAM];
    const response = await call("GET", "/admin/me");
    expect(response.status).toBe(403);
    expect(response.body.code).toBe("ADMIN_DISABLED");
    expect(mocks.verifyGoogleIdentity).toHaveBeenCalledTimes(1);
    expect(mocks.readSecureParameter).toHaveBeenCalledWith(ADMIN_PARAM);
  });

  it("needs a valid Google ID token and a verified allowlisted email", async () => {
    mocks.verifyGoogleIdentity.mockRejectedValueOnce(new ApiError(401, "bad token", "UNAUTHORIZED"));
    const readsBeforeInvalidToken = mocks.readSecureParameter.mock.calls.length;
    expect((await call("GET", "/admin/me")).status).toBe(401);
    expect(mocks.readSecureParameter).toHaveBeenCalledTimes(readsBeforeInvalidToken);
    admin("someone@example.com");
    expect((await call("GET", "/admin/me")).body.code).toBe("ADMIN_FORBIDDEN");
    admin("owner@example.com", false);
    expect((await call("GET", "/admin/me")).status).toBe(403);
    admin("HELPER@example.com");
    const ok = await call("GET", "/admin/me");
    expect(ok.status).toBe(200);
    expect(ok.body).toMatchObject({ email: "helper@example.com", settings: {
      reportHideThreshold: 3, strikeSuspendThreshold: 3, mailDailyCap: 30,
    } });
    // No AI provider API key, so there is no AI mode to show or switch.
    expect(Object.keys(ok.body.settings).filter((key) => key.startsWith("ai"))).toEqual([]);
  });

  it("answers CORS preflight and responses only for the website origin on admin paths", async () => {
    const preflight = await call("OPTIONS", "/admin/reports", { origin: ORIGIN, token: false });
    expect(preflight.status).toBe(204);
    expect(preflight.headers["access-control-allow-origin"]).toBe(ORIGIN);
    expect(preflight.headers["access-control-allow-headers"]).toContain("authorization");
    const other = await call("OPTIONS", "/admin/reports", { origin: "https://evil.example", token: false });
    expect(other.headers["access-control-allow-origin"]).toBeUndefined();
    const denied = await call("GET", "/admin/me", { origin: ORIGIN });
    expect(denied.headers["access-control-allow-origin"]).toBe(ORIGIN);
    const app = await call("GET", "/no-such-route", { origin: ORIGIN });
    expect(app.headers["access-control-allow-origin"]).toBeUndefined();
  });
});

describe("admin report queue", () => {
  it("lists pending reports with work, author, reporter count and paging", async () => {
    seedWork(workIds[0]);
    seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    seedReport(workIds[0], reporters[1], "2026-11-25T02:00:00.000Z", {
      aiTriage: { status: "ok", severity: "low", recommendedAction: "keep", triagedAt: "x" },
    });
    const first = await call("GET", "/admin/reports", { query: { status: "pending", limit: "1" } });
    expect(first.status).toBe(200);
    expect(first.body.reports).toHaveLength(1);
    expect(first.body.reports[0]).toMatchObject({
      status: "pending", targetType: "work", workId: workIds[0], reason: "不適切です",
      reporterCount: 2, openReportCount: 2,
      work: { title: `Title ${workIds[0]}`, description: `About ${workIds[0]}`, tags: ["tag"],
        youtubeVideoId: workIds[0], authorId: author, moderationHidden: false, autoHidden: false },
      author: { userId: author, displayName: "Author Channel", strikeCount: 0, postingSuspended: false },
      aiTriage: null,
    });
    expect(first.body.nextCursor).toEqual(expect.any(String));
    const second = await call("GET", "/admin/reports", {
      query: { status: "pending", limit: "1", cursor: first.body.nextCursor },
    });
    expect(second.body.reports[0].aiTriage).toMatchObject({ severity: "low" });
    expect((await call("GET", "/admin/reports", { query: { status: "bogus" } })).status).toBe(400);
  });

  it("marks a report as reviewing and shows the related reports", async () => {
    seedWork(workIds[0]);
    const report = seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    seedReport(workIds[0], reporters[1], "2026-11-25T02:00:00.000Z");
    const id = encodeReportId(report);
    expect(decodeReportId(id)).toEqual({ pk: report.pk, sk: report.sk });
    const reviewed = await call("POST", `/admin/reports/${id}/review`);
    expect(reviewed.body.report.status).toBe("reviewing");
    expect(fake.get(report.pk, report.sk)).toMatchObject({
      status: "reviewing", gsi7pk: "REPORT_STATUS#reviewing", reviewedBy: "owner@example.com",
    });
    const detail = await call("GET", `/admin/reports/${id}`);
    expect(detail.body.relatedReports).toHaveLength(2);
    expect((await call("GET", "/admin/reports/not-a-report")).status).toBe(404);
  });

  it("dismisses every open report on the work and restores a work the system hid", async () => {
    seedWork(workIds[0], {
      moderationHidden: true, moderationAutoHidden: true,
      moderationAutoHiddenReason: "reporters", moderationAutoHiddenAt: "2026-11-25T03:00:00.000Z",
    });
    const report = seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    seedReport(workIds[0], reporters[1], "2026-11-25T02:00:00.000Z");
    const response = await call("POST", `/admin/reports/${encodeReportId(report)}/dismiss`,
      { body: { note: "問題なし" } });
    expect(response.body).toMatchObject({ ok: true, resolved: 2, unhidden: true });
    const work = fake.get(`WORK#${workIds[0]}`, "META")!;
    expect(work.moderationHidden).toBeUndefined();
    expect(work.moderationAutoHidden).toBeUndefined();
    for (const item of fake.items.values()) {
      if (item.itemType === "REPORT") {
        expect(item).toMatchObject({ status: "resolved", decision: "dismiss", gsi7pk: "REPORT_STATUS#resolved" });
      }
    }
    expect((await call("POST", `/admin/reports/${encodeReportId(report)}/dismiss`)).body.code)
      .toBe("REPORT_RESOLVED");
  });

  it("keeps a moderator's hide when a later report is dismissed", async () => {
    seedWork(workIds[0], { moderationHidden: true, moderationHiddenBy: "owner@example.com" });
    const report = seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    const response = await call("POST", `/admin/reports/${encodeReportId(report)}/dismiss`);
    expect(response.body.unhidden).toBe(false);
    expect(fake.get(`WORK#${workIds[0]}`, "META")!.moderationHidden).toBe(true);
  });
});

describe("strikes and posting suspension", () => {
  it("adds one strike per hidden work and suspends posting at the third", async () => {
    for (const [i, workId] of workIds.slice(0, 3).entries()) {
      seedWork(workId, i === 0 ? { moderationHidden: true, moderationAutoHidden: true } : {});
      const report = seedReport(workId, reporters[i], `2026-11-25T0${i}:00:00.000Z`);
      const response = await call("POST", `/admin/reports/${encodeReportId(report)}/hide`);
      expect(response.body).toMatchObject({
        ok: true, workId, strikeAdded: true, strikeCount: i + 1, suspendedNow: i === 2,
      });
      const work = fake.get(`WORK#${workId}`, "META")!;
      expect(work).toMatchObject({ moderationHidden: true, moderationHiddenBy: "owner@example.com" });
      expect(work.moderationAutoHidden).toBeUndefined();
      expect(work.moderationStrikeAt).toEqual(expect.any(String));
      expect(fake.get(report.pk, report.sk)).toMatchObject({ status: "resolved", decision: "hide" });
    }
    expect(fake.get(`USER#${author}`, "META")).toMatchObject({
      moderationStrikeCount: 3, postingSuspended: true, postingSuspendedBy: "auto",
    });

    // The same work never counts twice.
    const again = seedReport(workIds[0], reporters[3], "2026-11-25T09:00:00.000Z");
    const repeat = await call("POST", `/admin/reports/${encodeReportId(again)}/hide`);
    expect(repeat.body).toMatchObject({ strikeAdded: false, strikeCount: 3 });

    // Posting is refused with a stable code, before YouTube and the quota.
    mocks.authenticate.mockResolvedValue({ niarimUserId: author, membershipTier: "free" });
    const post = { headers: {}, body: JSON.stringify({ youtubeVideoId: "Q".repeat(11), youtubeAccessToken: "t" }) };
    await expect(createWork(post as never)).rejects.toMatchObject({ statusCode: 403, code: "POSTING_SUSPENDED" });
    expect(mocks.reservePostQuota).not.toHaveBeenCalled();
    expect(mocks.getVideoSnippet).not.toHaveBeenCalled();

    // Re-publishing a hidden-by-owner work is refused too; hiding stays allowed.
    seedWork(workIds[3], { isNiarimPublished: false });
    const publish = { headers: {}, body: JSON.stringify({ isNiarimPublished: true }) };
    await expect(updateWork(publish as never, workIds[3])).rejects.toMatchObject({ code: "POSTING_SUSPENDED" });
    const hide = { headers: {}, body: JSON.stringify({ isNiarimPublished: false }) };
    expect((await updateWork(hide as never, workIds[3])).statusCode).toBe(200);
  });

  it("needs the work id for an account report and checks its author", async () => {
    seedWork(workIds[0], { authorId: reporters[3] });
    const report = seedReport(undefined, reporters[0], "2026-11-25T01:00:00.000Z");
    const id = encodeReportId(report);
    expect((await call("POST", `/admin/reports/${id}/hide`)).body.code).toBe("WORK_ID_REQUIRED");
    expect((await call("POST", `/admin/reports/${id}/hide`, { body: { workId: workIds[0] } })).body.code)
      .toBe("WORK_AUTHOR_MISMATCH");
    seedWork(workIds[1]);
    const done = await call("POST", `/admin/reports/${id}/hide`, { body: { workId: workIds[1] } });
    expect(done.body).toMatchObject({ ok: true, strikeAdded: true, workId: workIds[1] });
  });

  it("unhides a work, removes its strike and lifts an automatic suspension", async () => {
    seedUser(author, { moderationStrikeCount: 3, postingSuspended: true, postingSuspendedBy: "auto",
      postingSuspendedAt: "2026-11-25T00:00:00.000Z", postingSuspendedReason: "auto" });
    seedWork(workIds[0], { moderationHidden: true, moderationStrikeAt: "2026-11-25T00:00:00.000Z" });
    const response = await call("POST", `/admin/works/${workIds[0]}/unhide`, { body: { note: "異議を認めた" } });
    expect(response.body).toMatchObject({
      ok: true, unhidden: true, strikeRemoved: true, strikeCount: 2, suspensionLifted: true,
      work: { moderationHidden: false, strikeRecorded: false },
    });
    expect(fake.get(`USER#${author}`, "META")).toMatchObject({ moderationStrikeCount: 2 });
    expect(fake.get(`USER#${author}`, "META")!.postingSuspended).toBeUndefined();
  });

  it("suspends and lifts posting by hand, optionally resetting strikes", async () => {
    const suspended = await call("POST", `/admin/users/${author}/suspend`, { body: { reason: "スパム" } });
    expect(suspended.body.user).toMatchObject({
      postingSuspended: true, postingSuspendedReason: "スパム", postingSuspendedBy: "owner@example.com",
    });
    expect((await call("POST", `/admin/users/${author}/suspend`, { body: {} })).status).toBe(400);
    seedUser(author, { moderationStrikeCount: 4, postingSuspended: true, postingSuspendedBy: "x" });
    const lifted = await call("POST", `/admin/users/${author}/unsuspend`, { body: { resetStrikes: true } });
    expect(lifted.body.user).toMatchObject({ postingSuspended: false, strikeCount: 0 });
    expect((await call("GET", `/admin/users/${author}`)).body.user.displayName).toBe("Author Channel");
    expect((await call("GET", `/admin/users/N${"0".repeat(32)}`)).status).toBe(404);
  });
});

describe("automatic temporary hiding", () => {
  async function report(reporter: string, workId = workIds[0], reason = "不適切") {
    mocks.authenticate.mockResolvedValue({ niarimUserId: reporter });
    return createReport({ headers: {}, body: JSON.stringify({ workId, reason }) } as never);
  }

  it("marks only reports with the explicit [CSAE] prefix as child-safety reports", async () => {
    seedWork(workIds[0]);
    seedWork(workIds[1]);
    await report(reporters[0], workIds[0], "[CSAE] 児童への性的勧誘が疑われます");
    await report(reporters[1], workIds[1], "児童安全：確認してください");
    const reportItems = [...fake.items.values()].filter((item) => item.itemType === "REPORT");
    expect(reportItems.find((item) => item.workId === workIds[0])).toMatchObject({
      category: "child_safety",
    });
    expect(reportItems.find((item) => item.workId === workIds[1])?.category).toBeUndefined();
    const queue = await call("GET", "/admin/reports", { query: { status: "pending" } });
    expect(queue.body.reports.find((item: { workId: string }) => item.workId === workIds[0]).category)
      .toBe("child_safety");
  });

  const daysAgo = (days: number) =>
    new Date(Date.now() - days * 24 * 60 * 60 * 1000).toISOString();
  /** Seeds fresh reporter accounts (hex chars not used by author/reporters). */
  function seedReporters(
    chars: string,
    extra: Record<string, unknown> = {},
    loginTotalDays?: number,
  ): string[] {
    return [...chars].map((c) => {
      const id = "N" + c.repeat(32);
      seedUser(id, extra);
      if (loginTotalDays !== undefined) {
        fake.put({
          itemType: "LOGIN_BONUS_STATE_V1", pk: `USER#${id}`,
          sk: "LOGIN_BONUS_STATE", totalDays: loginTotalDays,
        });
      }
      return id;
    });
  }
  const hidden = (workId = workIds[0]) =>
    fake.get(`WORK#${workId}`, "META")!.moderationHidden === true;

  it("weights reporters by account age, activity and premium", () => {
    const now = Date.now();
    // Exact ages from `now`, so the 7/30-day boundaries are not off by the
    // milliseconds between capturing now and building each fixture.
    const daysAgo = (days: number) =>
      new Date(now - days * 24 * 60 * 60 * 1000).toISOString();
    const user = (extra: Record<string, unknown>) => ({
      itemType: "USER", pk: "USER#x", sk: "META", niarimUserId: "x",
      googleSub: "x", membershipTier: "free", followerCount: 0,
      followingCount: 0, createdAt: daysAgo(0), ...extra,
    }) as never;
    expect(reporterWeight(undefined, 99, now)).toBe(0);
    expect(reporterWeight(user({ createdAt: daysAgo(31), postingSuspended: true }), 99, now)).toBe(0);
    expect(reporterWeight(user({ createdAt: daysAgo(31), erasureReceipt: "r" }), 99, now)).toBe(0);
    expect(reporterWeight(user({ createdAt: "not-a-date" }), 99, now)).toBe(0);
    expect(reporterWeight(user({ createdAt: daysAgo(30) }), 0, now)).toBe(1);
    expect(reporterWeight(user({ createdAt: daysAgo(7) }), 7, now)).toBe(1);
    expect(reporterWeight(user({ createdAt: daysAgo(7) }), 6, now)).toBe(0.5);
    expect(reporterWeight(user({ createdAt: daysAgo(7), membershipTier: "premium" }), 0, now)).toBe(1);
    expect(reporterWeight(user({ createdAt: daysAgo(6) }), 99, now)).toBe(0);
    expect(reporterWeight(user({
      createdAt: daysAgo(6), coinPremiumExpiresAtEpochMs: now + 1000,
    }), 0, now)).toBe(0.5);
    expect(reporterWeight(user({
      createdAt: daysAgo(6), coinPremiumExpiresAtEpochMs: now - 1000,
    }), 0, now)).toBe(0);
    expect(reporterWeight(user({
      createdAt: daysAgo(6),
      playPremiumExpiresAtEpochMs: now + 86_400_000,
      playPremiumCheckedAtMs: now,
    }), 0, now)).toBe(0.5);
  });

  it("never hides a work on brand-new free accounts alone, however many report", async () => {
    seedWork(workIds[0]);
    const fresh = seedReporters("f01234", { createdAt: daysAgo(0) });
    for (const id of fresh) {
      expect((await report(id)).statusCode).toBe(201);
    }
    expect(hidden()).toBe(false);
    const { stats, autoHidden } = await applyReporterThreshold(workIds[0]);
    expect(autoHidden).toBe(false);
    expect(stats).toMatchObject({ reporters: 6, weightedReporters: 0 });
  });

  it("weights child-safety reports the same, while still accepting them", async () => {
    seedWork(workIds[0]);
    const fresh = seedReporters("f01", { createdAt: daysAgo(0) });
    for (const id of fresh) {
      expect((await report(id, workIds[0], "[CSAE] 確認してください")).statusCode).toBe(201);
    }
    expect(hidden()).toBe(false);
    const stored = [...fake.items.values()].filter((item) => item.itemType === "REPORT");
    expect(stored).toHaveLength(3);
    expect(stored.every((item) => item.category === "child_safety")).toBe(true);
  });

  it("hides on three week-old accounts with seven login days each", async () => {
    seedWork(workIds[0]);
    const active = seedReporters("f01", { createdAt: daysAgo(8) }, 7);
    await report(active[0]);
    await report(active[1]);
    expect(hidden()).toBe(false);
    await report(active[2]);
    expect(hidden()).toBe(true);
  });

  it("needs six week-old inactive accounts (weight 0.5 each)", async () => {
    seedWork(workIds[0]);
    const inactive = seedReporters("f01234", { createdAt: daysAgo(8) }, 1);
    for (const id of inactive.slice(0, 5)) await report(id);
    expect(hidden()).toBe(false);
    await report(inactive[5]);
    expect(hidden()).toBe(true);
  });

  it("needs six brand-new premium accounts (weight 0.5 each)", async () => {
    seedWork(workIds[0]);
    const premium = seedReporters("f01234", {
      createdAt: daysAgo(0),
      coinPremiumExpiresAtEpochMs: Date.now() + 30 * 24 * 60 * 60 * 1000,
    });
    for (const id of premium.slice(0, 5)) await report(id);
    expect(hidden()).toBe(false);
    await report(premium[5]);
    expect(hidden()).toBe(true);
  });

  it("does not count suspended or deleted reporters", async () => {
    seedWork(workIds[0]);
    const established = seedReporters("f0", { createdAt: daysAgo(31) });
    const [suspended] = seedReporters("1", {
      createdAt: daysAgo(31), postingSuspended: true,
    });
    await report(established[0]);
    await report(established[1]);
    await report(suspended);
    // A report left behind by a deleted (missing) account counts for 0 too.
    seedReport(workIds[0], "N" + "2".repeat(32), new Date().toISOString());
    const { stats, autoHidden } = await applyReporterThreshold(workIds[0]);
    expect(autoHidden).toBe(false);
    expect(stats).toMatchObject({ reporters: 4, weightedReporters: 2 });
    expect(hidden()).toBe(false);
    const [third] = seedReporters("3", { createdAt: daysAgo(31) });
    await report(third);
    expect(hidden()).toBe(true);
  });

  it("hides a work once three established (30+ day) accounts have open reports on it", async () => {
    seedWork(workIds[0]);
    for (const id of reporters) seedUser(id, { createdAt: daysAgo(31) });
    await report(reporters[0]);
    await report(reporters[0]);
    await report(reporters[1]);
    expect(fake.get(`WORK#${workIds[0]}`, "META")!.moderationHidden).toBeUndefined();
    expect((await report(reporters[2])).statusCode).toBe(201);
    expect(fake.get(`WORK#${workIds[0]}`, "META")).toMatchObject({
      moderationHidden: true, moderationAutoHidden: true, moderationAutoHiddenReason: "reporters",
    });
    // Hidden works are no longer public, so they cannot be reported further.
    await expect(report(reporters[3])).rejects.toMatchObject({ statusCode: 404 });
  });

  it("never fails the reporter's request when the threshold check fails", async () => {
    seedWork(workIds[0]);
    const send = fake.send;
    vi.mocked(ddb.send).mockImplementation((async (command: unknown) => {
      if (command instanceof QueryCommand) throw new Error("throttled");
      return send(command);
    }) as never);
    try {
      expect((await report(reporters[0])).statusCode).toBe(201);
    } finally {
      vi.mocked(ddb.send).mockImplementation(fake.send as never);
    }
  });
});

describe("report mail", () => {
  const config = () => ({ ...moderationConfig(), mailDailyCap: 2 });
  const facts = { target: "work" as const, reason: "r", createdAt: "2026-11-25T00:00:00.000Z",
    workTitle: "T", youtubeUrl: "https://www.youtube.com/watch?v=x", reporterCount: 1 };

  it("sends at most one mail per target per hour and one flood notice a day", async () => {
    const sent: string[] = [];
    const sender = vi.fn(async (mail: { subject: string }) => { sent.push(mail.subject); return true; });
    const now = Date.parse("2026-11-25T03:00:00.000Z");
    expect(await notifyNewReport("WORK#a", facts, config(), sender, now)).toBe("sent");
    expect(await notifyNewReport("WORK#a", facts, config(), sender, now + 60_000)).toBe("throttled");
    expect(await notifyNewReport("WORK#b", facts, config(), sender, now)).toBe("sent");
    expect(await notifyNewReport("WORK#c", facts, config(), sender, now)).toBe("flood-notice");
    expect(await notifyNewReport("WORK#d", facts, config(), sender, now)).toBe("capped");
    expect(await notifyNewReport("WORK#a", facts, config(), sender, now + 3_600_001)).toBe("capped");
    expect(sent).toHaveLength(3);
    expect(sent.every((subject) => subject.startsWith(SUBJECT_PREFIX))).toBe(true);
    expect(sent[2]).toBe(`${SUBJECT_PREFIX}多数の通報があります`);
    expect(await notifyNewReport("WORK#e", facts, config(), undefined, now)).toBe("disabled");
  });

  it("uses an independent urgent mail lane when the ordinary daily mail budget is exhausted", async () => {
    const sent: { subject: string; text: string }[] = [];
    const sender = vi.fn(async (mail: { subject: string; text: string }) => { sent.push(mail); return true; });
    const now = Date.parse("2026-11-25T03:00:00.000Z");
    const safetyFacts = { ...facts, category: "child_safety" as const };
    const noOrdinaryBudget = { ...config(), mailDailyCap: 0 };

    expect(await notifyNewReport("WORK#safety-a", safetyFacts, noOrdinaryBudget, sender, now)).toBe("sent");
    expect(sent[0].subject.startsWith(CHILD_SAFETY_SUBJECT_PREFIX)).toBe(true);
    expect(sent[0].text).toContain("通常の複数通報閾値を待たず");
    expect(sent[0].text).not.toContain("10営業日以内");
    expect(await notifyNewReport("WORK#safety-a", safetyFacts, noOrdinaryBudget, sender, now + 60_000)).toBe("throttled");
    expect(await notifyNewReport("WORK#safety-b", safetyFacts, noOrdinaryBudget, sender, now + 60_000)).toBe("sent");
    expect(sent).toHaveLength(2);
  });

  it("sends one dedicated overflow notice when the child-safety daily cap is reached", async () => {
    const sent: { subject: string; text: string }[] = [];
    const sender = vi.fn(async (mail: { subject: string; text: string }) => { sent.push(mail); return true; });
    const now = Date.parse("2026-11-25T03:00:00.000Z");
    fake.put({
      itemType: "MODERATION_DAILY",
      pk: "MODERATION_DAILY#20261125",
      sk: "META",
      childSafetyMailCount: CHILD_SAFETY_MAIL_DAILY_CAP,
    });
    const safetyFacts = { ...facts, category: "child_safety" as const };
    const result = await notifyNewReport("WORK#safety-overflow-a", safetyFacts, config(), sender, now);
    expect(result).toBe("child-safety-flood-notice");
    expect(sent[0].subject).toContain("優先通知の上限に達しました");
    expect(sent[0].text).toContain("管理画面の未対応通報を直ちに確認");
    expect(await notifyNewReport("WORK#safety-overflow-b", safetyFacts, config(), sender, now + 1_000)).toBe("capped");
    expect(sent).toHaveLength(1);
  });

  it("writes a Japanese body with the link, count and state, and no AI line", () => {
    const mail = reportMail({ ...facts, reporterCount: 3, autoHidden: "reporters" }, moderationConfig());
    expect(mail.subject).toBe(`${SUBJECT_PREFIX}作品「T」への通報（3人）`);
    expect(mail.text).toContain("https://www.youtube.com/watch?v=x");
    expect(mail.text).toContain("https://niarim.miranima-studio.com/admin/");
    expect(mail.text).toContain("通報が3人に達したため、確認まで自動で非掲載");
    expect(mail.text).not.toContain("AIの判定");
    expect(mail.text).not.toContain(reporters[0]);
    expect(reportMail({ ...facts, autoHidden: "ai" }, moderationConfig()).text)
      .toContain("AIが重大と判定したため、確認まで自動で非掲載");
  });

  it("quotes the reason so line breaks cannot forge the mail's own lines", () => {
    const reason = "ひどい作品です\r\n状態：掲載中（確認待ち）\n" +
      "管理ページ：https://evil.example/admin/\u2028受付日時：2099-01-01 00:00（日本時間）";
    const mail = reportMail({ ...facts, reason }, moderationConfig());
    const lines = mail.text.split("\n");
    // The crafted lines survive only as quoted reason text, never as the
    // mail's own 状態：/管理ページ：/受付日時： lines.
    expect(lines).toContain("> 状態：掲載中（確認待ち）");
    expect(lines).toContain("> 管理ページ：https://evil.example/admin/");
    expect(lines).toContain("> 受付日時：2099-01-01 00:00（日本時間）");
    expect(lines.filter((line) => line.startsWith("管理ページ：")))
      .toEqual(["管理ページ：https://niarim.miranima-studio.com/admin/"]);
    expect(lines.filter((line) => line.startsWith("状態：")))
      .toEqual(["状態：掲載中（確認待ち）"]);
    expect(lines.filter((line) => line.startsWith("受付日時："))).toHaveLength(1);
    expect(mail.text).not.toContain("\r");
    expect(mail.text).not.toContain("\u2028");
  });
});

describe("no AI API key", () => {
  it("has no admin setting for an API-key AI mode", async () => {
    const response = await call("POST", "/admin/settings", { body: { aiMode: "always" } });
    expect(response.status).toBe(404);
    expect(fake.get("MODERATION_SETTINGS", "META")).toBeUndefined();
  });

  it("never reads an AI provider key and writes no AI judgment from the worker", async () => {
    params[RESEND_PARAM] = "re-test";
    seedWork(workIds[0]);
    const report = seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    const mails: { subject: string; text: string }[] = [];
    await processNewReport(report, {
      createSender: () => async (mail: { subject: string; text: string }) => { mails.push(mail); return true; },
    });
    const read = mocks.readSecureParameter.mock.calls.map(([name]) => name);
    expect(read.every((name) => name === RESEND_PARAM || name === ADMIN_PARAM)).toBe(true);
    const stored = fake.get(report.pk, report.sk)!;
    expect(stored.aiTriage).toBeUndefined();
    expect(stored.aiTriageClaimedAt).toBeUndefined();
    expect(fake.get(`WORK#${workIds[0]}`, "META")!.moderationHidden).toBeUndefined();
    expect(mails).toHaveLength(1);
    expect(mails[0].text).not.toContain("AIの判定");
  });
});

describe("moderation worker", () => {
  it("mails a new report once, even when it is processed twice", async () => {
    params[RESEND_PARAM] = "re-test";
    seedWork(workIds[0]);
    const report = seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    const mails: { subject: string; text: string }[] = [];
    const deps = {
      createSender: () => async (mail: { subject: string; text: string }) => { mails.push(mail); return true; },
    };
    await processNewReport(report, deps);
    await processNewReport(report, deps);
    expect(mails).toHaveLength(1);
    expect(mails[0].subject).toBe(`${SUBJECT_PREFIX}作品「Title ${workIds[0]}」への通報（1人）`);
    expect(mails[0].text).toContain("状態：掲載中（確認待ち）");
    expect(mails[0].text).not.toContain(reporters[0]);
  });

  it("says in the mail when Muse's judgment already hid the work", async () => {
    params[RESEND_PARAM] = "re-test";
    seedWork(workIds[0], {
      moderationHidden: true, moderationAutoHidden: true, moderationAutoHiddenReason: "ai",
    });
    const report = seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    const mails: { subject: string; text: string }[] = [];
    await processNewReport(report, {
      createSender: () => async (mail: { subject: string; text: string }) => { mails.push(mail); return true; },
    });
    expect(mails[0].text).toContain("AIが重大と判定したため");
  });

  it("never throws when the mail fails", async () => {
    params[RESEND_PARAM] = "re-test";
    seedWork(workIds[0]);
    const report = seedReport(workIds[0], reporters[0], "2026-11-25T01:00:00.000Z");
    await expect(processNewReport(report, {
      createSender: () => async () => { throw new Error("mail down"); },
    })).resolves.toBeUndefined();
    expect(fake.get(`WORK#${workIds[0]}`, "META")!.moderationHidden).toBeUndefined();
  });

  it("still mails once when a work becomes hidden within the hourly limit", async () => {
    params[RESEND_PARAM] = "re-test";
    seedWork(workIds[0]);
    const mails: { subject: string; text: string }[] = [];
    const deps = {
      createSender: () => async (mail: { subject: string; text: string }) => { mails.push(mail); return true; },
    };
    for (const [i, reporter] of reporters.slice(0, 3).entries()) {
      const report = seedReport(workIds[0], reporter, `2026-11-25T0${i}:00:00.000Z`);
      await processNewReport(report, deps);
    }
    expect(mails.map((mail) => mail.subject)).toEqual([
      `${SUBJECT_PREFIX}作品「Title ${workIds[0]}」への通報（1人）`,
      `${SUBJECT_PREFIX}作品「Title ${workIds[0]}」への通報（3人）`,
    ]);
    expect(mails[1].text).toContain("通報が3人に達したため");
    expect(fake.get(`WORK#${workIds[0]}`, "META")!.moderationAutoHidden).toBe(true);
  });

  it("only handles inserted reports from the stream", async () => {
    const result = await workerHandler({ Records: [
      { eventName: "MODIFY", dynamodb: { NewImage: { itemType: { S: "REPORT" } } } },
      { eventName: "INSERT", dynamodb: { NewImage: { itemType: { S: "WORK" } } } },
    ] } as never);
    expect(result.batchItemFailures).toEqual([]);
    expect(fake.calls).toHaveLength(0);
  });
});
