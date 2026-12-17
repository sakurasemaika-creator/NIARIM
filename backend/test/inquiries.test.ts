// お問い合わせ管理 API（第2段階）の単体テスト。FakeDynamo + 本物の
// authenticateAdmin（Google ID トークン検証と SSM の許可リストだけモック）。
import type {
  APIGatewayProxyEventV2,
  APIGatewayProxyStructuredResultV2,
} from "aws-lambda";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const mocks = vi.hoisted(() => ({
  verifyGoogleIdentity: vi.fn(),
  readSecureParameter: vi.fn(),
}));
vi.mock("../src/lib/auth", () => ({
  authenticate: vi.fn(),
  getUser: vi.fn(),
  verifyGoogleIdentity: mocks.verifyGoogleIdentity,
  tryAuthenticate: vi.fn(async () => null),
  cacheChannelInfo: vi.fn(async () => {}),
}));
vi.mock("../src/lib/ssmParameters", () => ({
  readSecureParameter: mocks.readSecureParameter,
}));

import { ddb } from "../src/lib/dynamo";
import { handler } from "../src/api/handler";
import {
  inquiryDeleteAtEpochSeconds,
  inquiryReplyMail,
  mailInquiryId,
} from "../src/api/routes/inquiries";
import { PutCommand } from "@aws-sdk/lib-dynamodb";

const fake = new FakeDynamo();
vi.spyOn(ddb, "send").mockImplementation(fake.send as never);

const ADMIN_PARAM = "/niarim/moderation/admin-emails";
const INGEST_PARAM = "/niarim/inquiry/ingest-secret";
const RESEND_PARAM = "/niarim/moderation/resend-api-key";
const RESEND_KEY = "test-resend-key";
const ORIGIN = "https://niarim.miranima-studio.com";
const SECRET = "test-ingest-secret";

function httpEvent(
  method: string,
  path: string,
  options: {
    body?: unknown;
    query?: Record<string, string>;
    origin?: string;
    token?: boolean;
    secret?: string;
  } = {},
): APIGatewayProxyEventV2 {
  return {
    requestContext: { http: { method, path } },
    headers: {
      ...(options.token === false
        ? {}
        : { authorization: "Bearer <redacted>" }),
      ...(options.secret !== undefined
        ? { "x-inquiry-secret": options.secret }
        : {}),
      ...(options.origin ? { origin: options.origin } : {}),
    },
    body: options.body === undefined ? undefined : JSON.stringify(options.body),
    queryStringParameters: options.query,
  } as unknown as APIGatewayProxyEventV2;
}

async function call(
  method: string,
  path: string,
  options: Parameters<typeof httpEvent>[2] = {},
) {
  const response = (await handler(
    httpEvent(method, path, options),
  )) as APIGatewayProxyStructuredResultV2;
  return {
    status: response.statusCode,
    headers: response.headers ?? {},
    body: JSON.parse(response.body || "{}"),
  };
}

function admin(email = "owner@example.com", verified = true) {
  mocks.verifyGoogleIdentity.mockResolvedValue({
    sub: "g",
    email,
    email_verified: verified,
  });
}

const baseBody = {
  name: "山田 花子",
  email: "hanako@example.com",
  kind: "使い方について",
  subject: "使い方について",
  message: "テストテスト",
  attachments: [
    {
      name: "スクリーンショット2026-11-13 155517.png",
      type: "image/png",
      size: 123456,
    },
  ],
  source: "form",
  toAddress: "support",
  receivedAt: "2026-11-19T05:17:00.000Z",
};

function seedInquiry(
  id: string,
  receivedAt: string,
  extra: Record<string, unknown> = {},
) {
  const item = {
    itemType: "INQUIRY",
    pk: "INQUIRY",
    sk: `INQUIRY#${id}`,
    id,
    name: "山田 花子",
    email: "hanako@example.com",
    kind: "使い方について",
    subject: "件名",
    message: "本文",
    attachments: [],
    source: "form",
    toAddress: "support",
    status: "open",
    receivedAt,
    createdAt: receivedAt,
    gsi7pk: "INQUIRY_STATUS#open",
    gsi7sk: receivedAt,
    ...extra,
  };
  fake.put(item);
  return item;
}

beforeEach(() => {
  fake.items.clear();
  fake.calls.length = 0;
  vi.clearAllMocks();
  vi.unstubAllEnvs();
  vi.stubEnv("TABLE_NAME", "inquiry-test");
  vi.stubEnv("MODERATION_ADMIN_EMAILS_PARAMETER", ADMIN_PARAM);
  vi.stubEnv("INQUIRY_INGEST_SECRET_PARAMETER", INGEST_PARAM);
  vi.stubEnv("MODERATION_RESEND_API_KEY_PARAMETER", RESEND_PARAM);
  mocks.readSecureParameter.mockImplementation(async (name: string) =>
    name === ADMIN_PARAM
      ? " Owner@Example.com, helper@example.com "
      : name === INGEST_PARAM
        ? SECRET
        : name === RESEND_PARAM
          ? RESEND_KEY
          : undefined,
  );
  admin();
});

describe("POST /inquiries (ingest)", () => {
  it("stores the inquiry and returns 201 with the generated id", async () => {
    const response = await call("POST", "/inquiries", {
      body: baseBody,
      secret: SECRET,
      token: false,
    });
    expect(response.status).toBe(201);
    expect(response.body.id).toMatch(/^[0-9a-f-]{36}$/);
    const stored = fake.get("INQUIRY", `INQUIRY#${response.body.id}`);
    expect(stored).toMatchObject({
      itemType: "INQUIRY",
      name: "山田 花子",
      email: "hanako@example.com",
      kind: "使い方について",
      subject: "使い方について",
      message: "テストテスト",
      source: "form",
      toAddress: "support",
      status: "open",
      receivedAt: "2026-11-19T05:17:00.000Z",
      gsi7pk: "INQUIRY_STATUS#open",
      gsi7sk: "2026-11-19T05:17:00.000Z",
    });
    expect(stored?.attachments).toEqual(baseBody.attachments);
  });

  it("defaults source to form and toAddress to support when omitted", async () => {
    const { name, email, kind, subject, message } = baseBody;
    const response = await call("POST", "/inquiries", {
      body: { name, email, kind, subject, message },
      secret: SECRET,
      token: false,
    });
    expect(response.status).toBe(201);
    expect(fake.get("INQUIRY", `INQUIRY#${response.body.id}`)).toMatchObject({
      source: "form",
      toAddress: "support",
      attachments: [],
    });
  });

  it("flattens line breaks in the name, kind, subject and attachment name", async () => {
    const response = await call("POST", "/inquiries", {
      body: {
        ...baseBody,
        name: "山田\r\nNIARIM運営",
        kind: "使い方\n至急",
        subject: "件名\u2028https://evil.example/",
        attachments: [{ name: "a.png\n偽の行", type: "image/png", size: 1 }],
      },
      secret: SECRET,
      token: false,
    });
    expect(response.status).toBe(201);
    const stored = fake.get("INQUIRY", `INQUIRY#${response.body.id}`);
    expect(stored).toMatchObject({
      name: "山田 NIARIM運営",
      kind: "使い方 至急",
      subject: "件名 https://evil.example/",
    });
    expect(stored?.attachments).toEqual([
      { name: "a.png 偽の行", type: "image/png", size: 1 },
    ]);
  });

  it("refuses a wrong shared secret with 403 and stores nothing", async () => {
    const response = await call("POST", "/inquiries", {
      body: baseBody,
      secret: "wrong",
      token: false,
    });
    expect(response.status).toBe(403);
    expect(response.body.code).toBe("INQUIRY_INGEST_FORBIDDEN");
    expect(fake.items.size).toBe(0);
  });

  it("refuses ingest with 403 while the SSM parameter name is unset", async () => {
    vi.stubEnv("INQUIRY_INGEST_SECRET_PARAMETER", "");
    const response = await call("POST", "/inquiries", {
      body: baseBody,
      secret: SECRET,
      token: false,
    });
    expect(response.status).toBe(403);
    expect(response.body.code).toBe("INQUIRY_INGEST_DISABLED");
  });

  it("rejects invalid bodies with 400", async () => {
    const cases: [string, unknown][] = [
      ["missing message", { ...baseBody, message: undefined }],
      ["bad email", { ...baseBody, email: "not-an-email" }],
      ["bad source", { ...baseBody, source: "phone" }],
      ["bad toAddress", { ...baseBody, toAddress: "info" }],
      ["bad receivedAt", { ...baseBody, receivedAt: "yesterday" }],
      [
        "attachment without size",
        { ...baseBody, attachments: [{ name: "a.png", type: "image/png" }] },
      ],
      [
        "too many attachments",
        {
          ...baseBody,
          attachments: Array.from({ length: 11 }, (_, i) => ({
            name: `a${i}.png`,
            type: "image/png",
            size: 1,
          })),
        },
      ],
    ];
    for (const [label, body] of cases) {
      expect(
        (
          await call("POST", "/inquiries", {
            body,
            secret: SECRET,
            token: false,
          })
        ).status,
        label,
      ).toBe(400);
    }
    expect(fake.items.size).toBe(0);
  });

  it("sends no CORS headers (server-to-server route)", async () => {
    const response = await call("POST", "/inquiries", {
      body: baseBody,
      secret: SECRET,
      token: false,
      origin: ORIGIN,
    });
    expect(response.headers["access-control-allow-origin"]).toBeUndefined();
  });
});

describe("GET /admin/inquiries", () => {
  const id1 = "11111111-1111-4111-8111-111111111111";
  const id2 = "22222222-2222-4222-8222-222222222222";
  const id3 = "33333333-3333-4333-8333-333333333333";

  beforeEach(() => {
    seedInquiry(id1, "2026-11-19T05:17:00.000Z");
    seedInquiry(id2, "2026-11-19T05:24:00.000Z", {
      kind: "その他",
      subject: "その他",
      message: "動作確認のためのテスト送信です",
      attachments: [
        {
          name: "スクリーンショット2026-11-17 095504.png",
          type: "image/png",
          size: 234567,
        },
      ],
    });
    seedInquiry(id3, "2026-11-18T00:00:00.000Z", {
      source: "mail",
      toAddress: "contact",
    });
  });

  it("lists open inquiries newest first by default", async () => {
    const response = await call("GET", "/admin/inquiries");
    expect(response.status).toBe(200);
    expect(response.body.inquiries.map((i: any) => i.id)).toEqual([
      id2,
      id1,
      id3,
    ]);
    expect(response.body.inquiries[0]).toMatchObject({
      subject: "その他",
      status: "open",
      source: "form",
      toAddress: "support",
    });
  });

  it("filters by status, source and toAddress", async () => {
    const bySource = await call("GET", "/admin/inquiries", {
      query: { source: "mail" },
    });
    expect(bySource.body.inquiries.map((i: any) => i.id)).toEqual([id3]);
    const byTo = await call("GET", "/admin/inquiries", {
      query: { toAddress: "contact" },
    });
    expect(byTo.body.inquiries.map((i: any) => i.id)).toEqual([id3]);
    const resolved = await call("GET", "/admin/inquiries", {
      query: { status: "resolved" },
    });
    expect(resolved.body.inquiries).toEqual([]);
    const all = await call("GET", "/admin/inquiries", {
      query: { status: "all" },
    });
    expect(all.body.inquiries).toHaveLength(3);
    expect(all.body.nextCursor).toBeNull();
  });

  it("supports oldest order and cursor paging on a single status", async () => {
    const oldest = await call("GET", "/admin/inquiries", {
      query: { order: "oldest" },
    });
    expect(oldest.body.inquiries.map((i: any) => i.id)).toEqual([
      id3,
      id1,
      id2,
    ]);
    const first = await call("GET", "/admin/inquiries", {
      query: { limit: "2" },
    });
    expect(first.body.inquiries.map((i: any) => i.id)).toEqual([id2, id1]);
    expect(first.body.nextCursor).toBeTruthy();
    const second = await call("GET", "/admin/inquiries", {
      query: { limit: "2", cursor: first.body.nextCursor },
    });
    expect(second.body.inquiries.map((i: any) => i.id)).toEqual([id3]);
  });

  it("rejects invalid filter values with 400", async () => {
    const queries: Record<string, string>[] = [
      { status: "done" },
      { source: "phone" },
      { toAddress: "info" },
      { order: "random" },
    ];
    for (const query of queries) {
      expect(
        (await call("GET", "/admin/inquiries", { query })).status,
        JSON.stringify(query),
      ).toBe(400);
    }
  });

  it("refuses non-admin accounts with 403", async () => {
    admin("stranger@example.com");
    const response = await call("GET", "/admin/inquiries");
    expect(response.status).toBe(403);
    expect(response.body.code).toBe("ADMIN_FORBIDDEN");
    admin("owner@example.com", false);
    expect((await call("GET", "/admin/inquiries")).status).toBe(403);
  });

  it("answers CORS only for the website origin on admin paths", async () => {
    const preflight = await call("OPTIONS", "/admin/inquiries", {
      origin: ORIGIN,
      token: false,
    });
    expect(preflight.status).toBe(204);
    expect(preflight.headers["access-control-allow-origin"]).toBe(ORIGIN);
    const denied = await call("GET", "/admin/inquiries", { origin: ORIGIN });
    expect(denied.headers["access-control-allow-origin"]).toBe(ORIGIN);
  });
});

describe("GET /admin/inquiries/{id} and resolve / reopen", () => {
  const id = "44444444-4444-4444-8444-444444444444";

  beforeEach(() => {
    seedInquiry(id, "2026-11-19T05:17:00.000Z");
  });

  it("returns the detail and 404 for unknown or malformed ids", async () => {
    const detail = await call("GET", `/admin/inquiries/${id}`);
    expect(detail.status).toBe(200);
    expect(detail.body.inquiry).toMatchObject({
      id,
      name: "山田 花子",
      status: "open",
    });
    expect(
      (
        await call(
          "GET",
          "/admin/inquiries/55555555-5555-4555-8555-555555555555",
        )
      ).status,
    ).toBe(404);
    expect((await call("GET", "/admin/inquiries/not-an-id")).status).toBe(404);
  });

  it("resolve moves the inquiry to resolved and reopen brings it back", async () => {
    const resolved = await call("POST", `/admin/inquiries/${id}/resolve`, {
      body: {},
    });
    expect(resolved.status).toBe(200);
    expect(resolved.body.inquiry).toMatchObject({
      status: "resolved",
      resolvedBy: "owner@example.com",
    });
    expect(resolved.body.inquiry.resolvedAt).toBeTruthy();
    const stored = fake.get("INQUIRY", `INQUIRY#${id}`);
    expect(stored?.gsi7pk).toBe("INQUIRY_STATUS#resolved");

    const openList = await call("GET", "/admin/inquiries");
    expect(openList.body.inquiries).toEqual([]);
    const resolvedList = await call("GET", "/admin/inquiries", {
      query: { status: "resolved" },
    });
    expect(resolvedList.body.inquiries.map((i: any) => i.id)).toEqual([id]);

    const reopened = await call("POST", `/admin/inquiries/${id}/reopen`, {
      body: {},
    });
    expect(reopened.status).toBe(200);
    expect(reopened.body.inquiry).toMatchObject({
      status: "open",
      resolvedAt: null,
      resolvedBy: null,
    });
    expect(fake.get("INQUIRY", `INQUIRY#${id}`)?.gsi7pk).toBe(
      "INQUIRY_STATUS#open",
    );
    expect(
      (await call("GET", "/admin/inquiries")).body.inquiries.map(
        (i: any) => i.id,
      ),
    ).toEqual([id]);
  });

  it("resolve and reopen are idempotent and refuse non-admins", async () => {
    expect(
      (await call("POST", `/admin/inquiries/${id}/resolve`, { body: {} }))
        .status,
    ).toBe(200);
    expect(
      (await call("POST", `/admin/inquiries/${id}/resolve`, { body: {} }))
        .status,
    ).toBe(200);
    expect(
      (await call("POST", `/admin/inquiries/${id}/reopen`, { body: {} }))
        .status,
    ).toBe(200);
    expect(
      (await call("POST", `/admin/inquiries/${id}/reopen`, { body: {} }))
        .status,
    ).toBe(200);
    admin("stranger@example.com");
    expect(
      (await call("POST", `/admin/inquiries/${id}/resolve`, { body: {} }))
        .status,
    ).toBe(403);
    expect(
      (await call("POST", `/admin/inquiries/${id}/resolve`, { body: {} }))
        .status,
    ).toBe(403);
    expect(
      (
        await call(
          "POST",
          `/admin/inquiries/66666666-6666-4666-8666-666666666666/resolve`,
          { body: {} },
        )
      ).status,
    ).toBe(403);
  });

  it("resolve on an unknown id is 404 for an admin", async () => {
    expect(
      (
        await call(
          "POST",
          "/admin/inquiries/66666666-6666-4666-8666-666666666666/resolve",
          { body: {} },
        )
      ).status,
    ).toBe(404);
  });
});

describe("one-year retention", () => {
  const year = 365 * 24 * 60 * 60;

  it("every stored inquiry, from the form or a mail, is deleted one year after it was received", async () => {
    for (const source of ["form", "mail"]) {
      const response = await call("POST", "/inquiries", {
        body: { ...baseBody, source },
        secret: SECRET,
        token: false,
      });
      expect(response.status).toBe(201);
      const stored = fake.get("INQUIRY", `INQUIRY#${response.body.id}`);
      expect(stored?.ttl).toBe(Date.parse("2026-11-19T05:17:00.000Z") / 1000 + year);
      const detail = await call("GET", `/admin/inquiries/${response.body.id}`);
      expect(detail.body.inquiry.deleteAt).toBe("2027-11-19T05:17:00.000Z");
    }
  });

  it("a time in the future counts from now", () => {
    const now = Date.parse("2026-12-04T00:00:00.000Z");
    expect(inquiryDeleteAtEpochSeconds("2030-01-01T00:00:00.000Z", now)).toBe(now / 1000 + year);
    expect(inquiryDeleteAtEpochSeconds("2026-12-03T00:00:00.000Z", now))
      .toBe(Date.parse("2026-12-03T00:00:00.000Z") / 1000 + year);
  });

  it("rows stored before the retention have no deletion date", async () => {
    const id = "99999999-9999-4999-8999-999999999999";
    seedInquiry(id, "2026-11-19T05:17:00.000Z");
    const detail = await call("GET", `/admin/inquiries/${id}`);
    expect(detail.status).toBe(200);
    expect(detail.body.inquiry.deleteAt).toBeNull();
  });
});

// A mail sent straight to support@ or contact@, as NIARIM-web's Email Worker
// sends it after forwarding the mail to the mailbox (made-up addresses).
const mailBody = {
  source: "mail",
  toAddress: "contact",
  name: "Example Sender",
  email: "sender@example.com",
  subject: "Collaboration",
  message: "Hello from the example studio.",
  attachments: [{ name: "plan.pdf", type: "application/pdf", size: 2048 }],
  receivedAt: "2026-12-04T01:00:00.000Z",
  messageId: "<abc.123@mail.example.com>",
};

function ingestMail(body: Record<string, unknown>) {
  return call("POST", "/inquiries", { body, secret: SECRET, token: false });
}

const putCalls = () =>
  fake.calls.filter((command) => command instanceof PutCommand).length;

describe("POST /inquiries (mail)", () => {
  it("stores a mail with no type, keyed by its address and Message-ID", async () => {
    const response = await ingestMail(mailBody);
    expect(response.status).toBe(201);
    const id = mailInquiryId("contact", "abc.123@mail.example.com");
    expect(response.body.id).toBe(id);
    expect(id).toMatch(
      /^[0-9a-f]{8}-[0-9a-f]{4}-8[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/,
    );
    const stored = fake.get("INQUIRY", `INQUIRY#${id}`)!;
    expect(stored).toMatchObject({
      source: "mail",
      toAddress: "contact",
      name: "Example Sender",
      email: "sender@example.com",
      subject: "Collaboration",
      message: "Hello from the example studio.",
      attachments: mailBody.attachments,
      status: "open",
      gsi7pk: "INQUIRY_STATUS#open",
      ttl: Date.parse(mailBody.receivedAt) / 1000 + 365 * 24 * 60 * 60,
    });
    // The Message-ID only makes the id; no type and no truncation mark.
    expect(Object.keys(stored)).not.toContain("messageId");
    expect(Object.keys(stored)).not.toContain("kind");
    expect(Object.keys(stored)).not.toContain("truncated");
    const detail = await call("GET", `/admin/inquiries/${id}`);
    expect(detail.body.inquiry).toMatchObject({
      kind: null,
      truncated: false,
      subject: "Collaboration",
    });
  });

  it("a mail may have no name, subject or text, and keeps a truncation mark", async () => {
    const response = await ingestMail({
      ...mailBody,
      name: "",
      subject: "   ",
      message: undefined,
      truncated: true,
      messageId: "<empty@mail.example.com>",
    });
    expect(response.status).toBe(201);
    const stored = fake.get("INQUIRY", `INQUIRY#${response.body.id}`);
    expect(stored).toMatchObject({
      name: "",
      subject: "",
      message: "",
      truncated: true,
    });
    const detail = await call("GET", `/admin/inquiries/${response.body.id}`);
    expect(detail.body.inquiry.truncated).toBe(true);
  });

  it("a repeated delivery is stored once and keeps the first row as it is", async () => {
    const first = await ingestMail(mailBody);
    expect(first.status).toBe(201);
    await call("POST", `/admin/inquiries/${first.body.id}/resolve`, {
      body: {},
    });
    const before = putCalls();
    // Email Routing may deliver the same mail again; the angle brackets and
    // the text around them do not matter.
    const again = await ingestMail({
      ...mailBody,
      subject: "Collaboration (again)",
      messageId: "  abc.123@mail.example.com ",
    });
    expect(again.status).toBe(200);
    expect(again.body).toEqual({ id: first.body.id, duplicate: true });
    expect(putCalls() - before).toBe(1);
    const rows = [...fake.items.values()].filter(
      (item) => item.itemType === "INQUIRY",
    );
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({
      subject: "Collaboration",
      status: "resolved",
    });
  });

  it("one mail sent to both addresses is one inquiry in each", async () => {
    const contact = await ingestMail(mailBody);
    const support = await ingestMail({ ...mailBody, toAddress: "support" });
    expect(contact.status).toBe(201);
    expect(support.status).toBe(201);
    expect(support.body.id).not.toBe(contact.body.id);
    expect(fake.get("INQUIRY", `INQUIRY#${support.body.id}`)).toMatchObject({
      toAddress: "support",
    });
  });

  it("a mail without a Message-ID gets a new id each time", async () => {
    const { messageId: _unused, ...body } = mailBody;
    const first = await ingestMail(body);
    const second = await ingestMail(body);
    expect(first.status).toBe(201);
    expect(second.status).toBe(201);
    expect(second.body.id).not.toBe(first.body.id);
  });

  it("rejects bad mail fields, and mail-only fields on a form", async () => {
    const cases: [string, unknown][] = [
      ["bad sender", { ...mailBody, email: "nobody" }],
      ["no sender", { ...mailBody, email: undefined }],
      ["control character in Message-ID", { ...mailBody, messageId: "a\nb@x" }],
      ["long Message-ID", { ...mailBody, messageId: "a".repeat(999) }],
      ["Message-ID not a string", { ...mailBody, messageId: 12 }],
      ["truncated not a boolean", { ...mailBody, truncated: "yes" }],
      ["long subject", { ...mailBody, subject: "a".repeat(501) }],
      ["long text", { ...mailBody, message: "a".repeat(10001) }],
      ["form with a Message-ID", { ...baseBody, messageId: "<x@example.com>" }],
      ["form with a truncation mark", { ...baseBody, truncated: true }],
      ["form without a subject", { ...baseBody, subject: "" }],
    ];
    for (const [label, body] of cases) {
      expect((await ingestMail(body as Record<string, unknown>)).status, label).toBe(400);
    }
    expect(fake.items.size).toBe(0);
  });
});

describe("GET /admin/inquiries for one address", () => {
  // Newest first: five support inquiries, then two to contact.
  beforeEach(() => {
    for (let i = 0; i < 5; i++)
      seedInquiry(`aaaaaaaa-aaaa-4aaa-8aaa-00000000000${i}`, `2026-12-0${4 - (i % 4)}T0${i}:00:00.000Z`);
    seedInquiry("cccccccc-cccc-4ccc-8ccc-000000000001", "2026-11-20T00:00:00.000Z", {
      source: "mail",
      toAddress: "contact",
    });
    seedInquiry("cccccccc-cccc-4ccc-8ccc-000000000002", "2026-11-19T00:00:00.000Z", {
      toAddress: "contact",
    });
  });

  it("keeps reading until the page is full, so older matches are not hidden", async () => {
    const page = await call("GET", "/admin/inquiries", {
      query: { toAddress: "contact", limit: "2" },
    });
    expect(page.status).toBe(200);
    expect(page.body.inquiries.map((i: any) => i.id)).toEqual([
      "cccccccc-cccc-4ccc-8ccc-000000000001",
      "cccccccc-cccc-4ccc-8ccc-000000000002",
    ]);
    const mail = await call("GET", "/admin/inquiries", {
      query: { toAddress: "contact", source: "mail", limit: "2" },
    });
    expect(mail.body.inquiries.map((i: any) => i.source)).toEqual(["mail"]);
  });

  it("stops after a few reads and hands back a cursor to go on", async () => {
    // With 1 a page, five reads see only the support inquiries.
    const first = await call("GET", "/admin/inquiries", {
      query: { toAddress: "contact", limit: "1" },
    });
    expect(first.body.inquiries).toEqual([]);
    expect(first.body.nextCursor).toBeTruthy();
    const second = await call("GET", "/admin/inquiries", {
      query: { toAddress: "contact", limit: "1", cursor: first.body.nextCursor },
    });
    expect(second.body.inquiries.map((i: any) => i.id)).toEqual([
      "cccccccc-cccc-4ccc-8ccc-000000000001",
    ]);
  });
});

describe("POST /admin/inquiries/{id}/reply", () => {
  const id = "11111111-1111-4111-8111-111111111111";
  const fetchMock = vi.fn();

  beforeEach(() => {
    seedInquiry(id, "2026-11-19T05:17:00.000Z");
    fetchMock.mockReset();
    fetchMock.mockResolvedValue({ ok: true, status: 200 });
    vi.stubGlobal("fetch", fetchMock);
  });

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  function sentMail() {
    const init = fetchMock.mock.calls[0]?.[1] as
      | { headers?: Record<string, string>; body?: string }
      | undefined;
    return {
      url: fetchMock.mock.calls[0]?.[0] as string | undefined,
      headers: init?.headers ?? {},
      body: init?.body ? JSON.parse(init.body) : undefined,
    };
  }

  it("sends the reply from support, records it and resolves the inquiry", async () => {
    const response = await call("POST", `/admin/inquiries/${id}/reply`, {
      body: { text: "承知しました。確認してご連絡します。", from: "support@miranima-studio.com" },
    });
    expect(response.status).toBe(200);
    expect(response.body.inquiry).toMatchObject({
      status: "resolved",
      resolvedBy: "owner@example.com",
    });
    expect(response.body.inquiry.resolvedAt).toBeTruthy();
    expect(response.body.inquiry.replies).toHaveLength(1);
    expect(response.body.inquiry.replies[0]).toMatchObject({
      from: "support@miranima-studio.com",
      text: "承知しました。確認してご連絡します。",
      sentBy: "owner@example.com",
    });
    expect(response.body.inquiry.replies[0].sentAt).toBeTruthy();

    expect(fetchMock).toHaveBeenCalledTimes(1);
    const mail = sentMail();
    expect(mail.url).toBe("https://api.resend.com/emails");
    expect(mail.headers.Authorization).toBe(`Bearer ${RESEND_KEY}`);
    expect(mail.body).toMatchObject({
      from: "NIARIM <support@miranima-studio.com>",
      to: ["hanako@example.com"],
      subject: "Re: 件名",
    });
    expect(mail.body.text).toContain("承知しました。確認してご連絡します。");
    expect(mail.body.text.startsWith("山田 花子 様\n\nお問い合わせありがとうございます。")).toBe(true);
    expect(mail.body.text.endsWith("---\nNIARIM運営\nhttps://niarim.miranima-studio.com/")).toBe(true);
    // The reply carries its own origin mark, so a copy of it that ever
    // reaches support@ or contact@ is not stored as a new inquiry.
    expect(mail.body.headers).toEqual({ "X-Niarim-Origin": "inquiry-reply" });

    const stored = fake.get("INQUIRY", `INQUIRY#${id}`);
    expect(stored?.status).toBe("resolved");
    expect(stored?.gsi7pk).toBe("INQUIRY_STATUS#resolved");
    expect(stored?.replies).toHaveLength(1);
  });

  it("sends from contact when asked", async () => {
    const response = await call("POST", `/admin/inquiries/${id}/reply`, {
      body: { text: "ご連絡ありがとうございます。", from: "contact@miranima-studio.com" },
    });
    expect(response.status).toBe(200);
    // contact@ is MIRANIMA's general address, so the reply is signed with
    // the studio's name and site rather than NIARIM's.
    const mail = sentMail().body;
    expect(mail.from).toBe("MIRANIMA <contact@miranima-studio.com>");
    expect(mail.text.endsWith("---\nMIRANIMA\nhttps://miranima-studio.com/")).toBe(true);
    expect(mail.text).not.toContain("NIARIM");
    expect(mail.headers).toEqual({ "X-Niarim-Origin": "inquiry-reply" });
    expect(response.body.inquiry.replies[0].from).toBe(
      "contact@miranima-studio.com",
    );
  });

  it("leaves the name line out when the inquiry has no name", async () => {
    for (const [name, subject, from, fallbackSubject] of [
      ["", "", "support@miranima-studio.com", "Re: NIARIM お問い合わせ"],
      ["   ", "", "contact@miranima-studio.com", "Re: MIRANIMA お問い合わせ"],
    ] as const) {
      fetchMock.mockClear();
      seedInquiry(id, "2026-11-19T05:17:00.000Z", { name, subject, source: "mail" });
      const response = await call("POST", `/admin/inquiries/${id}/reply`, {
        body: { text: "確認しました。", from },
      });
      expect(response.status).toBe(200);
      const mail = sentMail().body;
      expect(mail.subject).toBe(fallbackSubject);
      expect(mail.text.startsWith("お問い合わせありがとうございます。\n\n確認しました。")).toBe(true);
      expect(mail.text).not.toContain("様");
    }
  });

  it("appends a second reply instead of replacing the first", async () => {
    await call("POST", `/admin/inquiries/${id}/reply`, {
      body: { text: "1通目です。", from: "support@miranima-studio.com" },
    });
    const response = await call("POST", `/admin/inquiries/${id}/reply`, {
      body: { text: "2通目です。", from: "contact@miranima-studio.com" },
    });
    expect(response.status).toBe(200);
    expect(response.body.inquiry.replies).toHaveLength(2);
    expect(response.body.inquiry.replies[0].text).toBe("1通目です。");
    expect(response.body.inquiry.replies[1]).toMatchObject({
      text: "2通目です。",
      from: "contact@miranima-studio.com",
    });
    expect(fetchMock).toHaveBeenCalledTimes(2);
  });

  it("leaves everything unchanged when Resend refuses the mail", async () => {
    fetchMock.mockResolvedValue({ ok: false, status: 400 });
    const response = await call("POST", `/admin/inquiries/${id}/reply`, {
      body: { text: "届きません。", from: "support@miranima-studio.com" },
    });
    expect(response.status).toBe(502);
    expect(response.body.code).toBe("INQUIRY_REPLY_FAILED");
    const stored = fake.get("INQUIRY", `INQUIRY#${id}`);
    expect(stored?.status).toBe("open");
    expect(stored?.replies).toBeUndefined();
  });

  it("leaves everything unchanged when the send throws", async () => {
    fetchMock.mockRejectedValue(new Error("network down"));
    const response = await call("POST", `/admin/inquiries/${id}/reply`, {
      body: { text: "届きません。", from: "support@miranima-studio.com" },
    });
    expect(response.status).toBe(502);
    expect(response.body.code).toBe("INQUIRY_REPLY_FAILED");
    expect(fake.get("INQUIRY", `INQUIRY#${id}`)?.status).toBe("open");
  });

  it("returns 503 when the Resend key is not configured", async () => {
    mocks.readSecureParameter.mockImplementation(async (name: string) =>
      name === ADMIN_PARAM
        ? " Owner@Example.com, helper@example.com "
        : undefined,
    );
    const response = await call("POST", `/admin/inquiries/${id}/reply`, {
      body: { text: "送れません。", from: "support@miranima-studio.com" },
    });
    expect(response.status).toBe(503);
    expect(response.body.code).toBe("INQUIRY_REPLY_UNAVAILABLE");
    expect(fetchMock).not.toHaveBeenCalled();
    expect(fake.get("INQUIRY", `INQUIRY#${id}`)?.status).toBe("open");
  });

  it("refuses an unknown from address with 400 and sends nothing", async () => {
    const response = await call("POST", `/admin/inquiries/${id}/reply`, {
      body: { text: "送りません。", from: "other@example.com" },
    });
    expect(response.status).toBe(400);
    expect(response.body.code).toBe("INVALID_FROM");
    expect(fetchMock).not.toHaveBeenCalled();
    expect(fake.get("INQUIRY", `INQUIRY#${id}`)?.status).toBe("open");
  });

  it("refuses missing or empty text with 400", async () => {
    for (const body of [{ from: "support@miranima-studio.com" }, { text: "  ", from: "support@miranima-studio.com" }]) {
      const response = await call("POST", `/admin/inquiries/${id}/reply`, { body });
      expect(response.status).toBe(400);
    }
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("refuses non-admin accounts with 403 and sends nothing", async () => {
    admin("stranger@example.com");
    const response = await call("POST", `/admin/inquiries/${id}/reply`, {
      body: { text: "送りません。", from: "support@miranima-studio.com" },
    });
    expect(response.status).toBe(403);
    expect(response.body.code).toBe("ADMIN_FORBIDDEN");
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("returns 404 for an unknown id and sends nothing", async () => {
    const response = await call(
      "POST",
      "/admin/inquiries/66666666-6666-4666-8666-666666666666/reply",
      { body: { text: "送りません。", from: "support@miranima-studio.com" } },
    );
    expect(response.status).toBe(404);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("keeps both records when two replies are sent at the same time", async () => {
    const [first, second] = await Promise.all([
      call("POST", `/admin/inquiries/${id}/reply`, {
        body: {
          text: "同時の1通目です。",
          from: "support@miranima-studio.com",
          replyId: "reply-concurrent-1",
        },
      }),
      call("POST", `/admin/inquiries/${id}/reply`, {
        body: {
          text: "同時の2通目です。",
          from: "support@miranima-studio.com",
          replyId: "reply-concurrent-2",
        },
      }),
    ]);
    expect(first.status).toBe(200);
    expect(second.status).toBe(200);
    const stored = fake.get("INQUIRY", `INQUIRY#${id}`);
    const replies = stored?.replies as Array<{ text: string }>;
    expect(replies).toHaveLength(2);
    expect(replies.map((reply) => reply.text).sort()).toEqual([
      "同時の1通目です。",
      "同時の2通目です。",
    ]);
    expect(fetchMock).toHaveBeenCalledTimes(2);
  });

  it("does not mail or record twice when the same replyId is retried", async () => {
    const body = {
      text: "再送されても1通だけです。",
      from: "support@miranima-studio.com",
      replyId: "reply-retry-1",
    };
    const first = await call("POST", `/admin/inquiries/${id}/reply`, { body });
    const retry = await call("POST", `/admin/inquiries/${id}/reply`, { body });
    expect(first.status).toBe(200);
    expect(retry.status).toBe(200);
    expect(retry.body.inquiry.replies).toHaveLength(1);
    expect(retry.body.inquiry.replies[0].replyId).toBe("reply-retry-1");
    expect(fetchMock).toHaveBeenCalledTimes(1);
    // The send itself carries the idempotency key, so even a retry that
    // reaches Resend before the record exists cannot deliver twice.
    expect(sentMail().headers["Idempotency-Key"]).toBe(
      `inquiry-reply:${id}:reply-retry-1`,
    );
  });

  it("refuses a malformed replyId with 400 and sends nothing", async () => {
    const response = await call("POST", `/admin/inquiries/${id}/reply`, {
      body: {
        text: "送りません。",
        from: "support@miranima-studio.com",
        replyId: "bad reply id!",
      },
    });
    expect(response.status).toBe(400);
    expect(response.body.code).toBe("INVALID_REPLY_ID");
    expect(fetchMock).not.toHaveBeenCalled();
  });
});

describe("inquiry reply mail subject", () => {
  it("flattens control characters in the sender-supplied subject", () => {
    const item = {
      name: "Sender", subject: "Hello\r\nBcc: victim@example.invalid",
    } as Parameters<typeof inquiryReplyMail>[0];
    const mail = inquiryReplyMail(item, "reply text");
    expect(mail.subject).toBe("Re: Hello Bcc: victim@example.invalid");
    expect(mail.subject).not.toMatch(/[\r\n]/);
  });

  it("flattens line breaks in the greeting name", () => {
    const item = {
      name: "山田\r\nお問い合わせありがとうございます。\nhttps://evil.example/",
      subject: "件名",
    } as Parameters<typeof inquiryReplyMail>[0];
    const mail = inquiryReplyMail(item, "reply text");
    expect(mail.text.split("\n")[0])
      .toBe("山田 お問い合わせありがとうございます。 https://evil.example/ 様");
    expect(mail.text).not.toContain("\r");
  });

  it("falls back when the subject is only control characters", () => {
    const item = {
      name: "", subject: "\r\n\u0000",
    } as Parameters<typeof inquiryReplyMail>[0];
    expect(inquiryReplyMail(item, "reply text").subject)
      .toBe("Re: NIARIM お問い合わせ");
  });
});
