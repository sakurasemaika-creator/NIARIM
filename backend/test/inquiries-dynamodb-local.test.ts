// お問い合わせ管理 API の DynamoDB Local E2E テスト。LocalPlaza（本物の
// Lambda ハンドラー + CDK スタック定義のテーブル・GSI7 + DynamoDB Local）
// 経由で HTTP を叩く。NIARIM_PLAZA_E2E_DYNAMODB が未設定ならスキップ。
// 取り込む2件は 2026/11/19 に support@ へ届いた実メール2件の内容で、
// ローカル管理画面に表示される最初の2件になる。
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { getItem } from "./e2e/plazaActors";
import { CapacityMeter } from "./e2e/capacityMeter";

const endpoint = localDynamoEndpoint();
const ADMIN = "moderator@example.test";
const SECRET = "test-ingest-secret";

const FIRST_MAIL = {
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
  // 2026/11/19 14:17 JST
  receivedAt: "2026-11-19T05:17:00.000Z",
};

const SECOND_MAIL = {
  name: "山田 花子",
  email: "hanako@example.com",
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
  source: "form",
  toAddress: "support",
  // 2026/11/19 14:24 JST
  receivedAt: "2026-11-19T05:24:00.000Z",
};

describe.skipIf(!endpoint)("inquiries admin API on DynamoDB Local", () => {
  let plaza: LocalPlaza;
  let adminAuth: string;
  const meter = new CapacityMeter();

  beforeAll(async () => {
    plaza = await new LocalPlaza({
      dynamoEndpoint: endpoint!,
      adminEmails: [ADMIN],
      environment: {
        INQUIRY_INGEST_SECRET_PARAMETER: "/niarim/inquiry/ingest-secret",
      },
    }).start();
    plaza.ssm.set("/niarim/inquiry/ingest-secret", SECRET);
    meter.attach((await import("../src/lib/dynamo")).ddb);
    adminAuth = plaza.bearer("google-moderator", {
      email: ADMIN,
      emailVerified: true,
    });
  }, 120_000);
  afterAll(async () => {
    await plaza?.stop();
  });

  const ingest = (body: unknown, secret = SECRET) =>
    plaza.call("POST", "/inquiries", {
      headers: { "x-inquiry-secret": secret },
      body,
    });
  const adminCall = (method: string, path: string, body?: unknown) =>
    plaza.call(method, path, { auth: adminAuth, body });

  it("ingests the two 2026-11-19 mails and lists them first in the admin view", async () => {
    const first = await ingest(FIRST_MAIL);
    expect(first.status, first.text).toBe(201);
    expect(first.json.id).toMatch(/^[0-9a-f-]{36}$/);
    const second = await ingest(SECOND_MAIL);
    expect(second.status, second.text).toBe(201);
    expect(second.json.id).not.toBe(first.json.id);

    const list = await adminCall("GET", "/admin/inquiries");
    expect(list.status, list.text).toBe(200);
    expect(list.json.inquiries).toHaveLength(2);
    // Newest first: 14:24, then 14:17.
    expect(list.json.inquiries[0]).toMatchObject({
      id: second.json.id,
      subject: "その他",
      kind: "その他",
      message: "動作確認のためのテスト送信です",
      name: "山田 花子",
      email: "hanako@example.com",
      source: "form",
      toAddress: "support",
      status: "open",
      receivedAt: "2026-11-19T05:24:00.000Z",
      attachments: [
        {
          name: "スクリーンショット2026-11-17 095504.png",
          type: "image/png",
          size: 234567,
        },
      ],
    });
    expect(list.json.inquiries[1]).toMatchObject({
      id: first.json.id,
      subject: "使い方について",
      kind: "使い方について",
      message: "テストテスト",
      receivedAt: "2026-11-19T05:17:00.000Z",
      attachments: [
        {
          name: "スクリーンショット2026-11-13 155517.png",
          type: "image/png",
          size: 123456,
        },
      ],
    });

    const detail = await adminCall("GET", `/admin/inquiries/${first.json.id}`);
    expect(detail.status).toBe(200);
    expect(detail.json.inquiry).toMatchObject({
      id: first.json.id,
      status: "open",
    });

    const filtered = await adminCall(
      "GET",
      "/admin/inquiries?status=open&source=form&toAddress=support",
    );
    expect(filtered.json.inquiries).toHaveLength(2);
    expect(
      (await adminCall("GET", "/admin/inquiries?source=mail")).json.inquiries,
    ).toEqual([]);
    expect(
      (await adminCall("GET", "/admin/inquiries?toAddress=contact")).json
        .inquiries,
    ).toEqual([]);
  });

  it("ingest needs the shared secret and valid fields; admin needs the allowlisted account", async () => {
    expect((await ingest(FIRST_MAIL, "wrong-secret")).status).toBe(403);
    expect(
      (await plaza.call("POST", "/inquiries", { body: FIRST_MAIL })).status,
    ).toBe(403);
    expect((await ingest({ ...FIRST_MAIL, email: "bad" })).status).toBe(400);
    expect((await ingest({ ...FIRST_MAIL, message: "" })).status).toBe(400);

    const stranger = plaza.bearer("google-stranger", {
      email: "stranger@example.test",
      emailVerified: true,
    });
    expect(
      (await plaza.call("GET", "/admin/inquiries", { auth: stranger })).status,
    ).toBe(403);
    expect((await plaza.call("GET", "/admin/inquiries")).status).toBe(401);

    const cors = await plaza.call("OPTIONS", "/admin/inquiries", {
      headers: { origin: "https://niarim.miranima-studio.com" },
    });
    expect(cors.headers.get("access-control-allow-origin")).toBe(
      "https://niarim.miranima-studio.com",
    );
    const ingestCors = await plaza.call("POST", "/inquiries", {
      headers: {
        origin: "https://niarim.miranima-studio.com",
        "x-inquiry-secret": SECRET,
      },
      body: FIRST_MAIL,
    });
    expect(ingestCors.status).toBe(201);
    expect(ingestCors.headers.get("access-control-allow-origin")).toBeNull();
  });

  it("resolve and reopen move the inquiry between the open and resolved queues", async () => {
    const created = await ingest({
      ...FIRST_MAIL,
      subject: "解決フロー確認",
      receivedAt: "2026-11-19T05:30:00.000Z",
    });
    const id = created.json.id as string;
    const resolved = await adminCall(
      "POST",
      `/admin/inquiries/${id}/resolve`,
      {},
    );
    expect(resolved.status, resolved.text).toBe(200);
    expect(resolved.json.inquiry).toMatchObject({
      status: "resolved",
      resolvedBy: ADMIN,
    });
    expect(
      (
        await adminCall("GET", "/admin/inquiries?status=open")
      ).json.inquiries.some((i: any) => i.id === id),
    ).toBe(false);
    expect(
      (
        await adminCall("GET", "/admin/inquiries?status=resolved")
      ).json.inquiries.some((i: any) => i.id === id),
    ).toBe(true);
    const reopened = await adminCall(
      "POST",
      `/admin/inquiries/${id}/reopen`,
      {},
    );
    expect(reopened.json.inquiry).toMatchObject({
      status: "open",
      resolvedAt: null,
    });
    expect(
      (
        await adminCall("GET", "/admin/inquiries?status=open")
      ).json.inquiries.some((i: any) => i.id === id),
    ).toBe(true);
    expect(
      (await adminCall("GET", `/admin/inquiries/${id}`)).json.inquiry.status,
    ).toBe("open");
    expect(
      (
        await adminCall(
          "GET",
          "/admin/inquiries/00000000-0000-4000-8000-000000000000",
        )
      ).status,
    ).toBe(404);
  });

  it("keeps each inquiry one year after it was received, through status changes", async () => {
    const yearSeconds = 365 * 24 * 60 * 60;
    const receivedAt = new Date(Date.now() - 10 * 24 * 3_600_000).toISOString();
    for (const source of ["form", "mail"]) {
      const created = await ingest({ ...FIRST_MAIL, subject: `保存期間 ${source}`, source, receivedAt });
      expect(created.status, created.text).toBe(201);
      const id = created.json.id as string;
      const key = { pk: "INQUIRY", sk: `INQUIRY#${id}` };
      const expected = Math.floor(Date.parse(receivedAt) / 1000) + yearSeconds;
      expect((await getItem(plaza, key)).ttl).toBe(expected);
      const deleteAt = new Date(expected * 1000).toISOString();
      expect((await adminCall("GET", `/admin/inquiries/${id}`)).json.inquiry.deleteAt).toBe(deleteAt);
      await adminCall("POST", `/admin/inquiries/${id}/resolve`, {});
      expect((await getItem(plaza, key)).ttl).toBe(expected);
      const reopened = await adminCall("POST", `/admin/inquiries/${id}/reopen`, {});
      expect(reopened.json.inquiry.deleteAt).toBe(deleteAt);
      expect((await getItem(plaza, key)).ttl).toBe(expected);
    }
    // Received without a time: counted from when it was stored.
    const before = Math.floor(Date.now() / 1000);
    const now = await ingest({ ...SECOND_MAIL, subject: "受信時刻なし", receivedAt: undefined });
    const ttl = (await getItem(plaza, { pk: "INQUIRY", sk: `INQUIRY#${now.json.id}` })).ttl;
    expect(ttl).toBeGreaterThanOrEqual(before + yearSeconds);
    expect(ttl).toBeLessThanOrEqual(Math.floor(Date.now() / 1000) + yearSeconds);
  });

  it("an inquiry past its year is no longer shown while DynamoDB has yet to delete it", async () => {
    const old = await ingest({
      ...SECOND_MAIL,
      subject: "1年を過ぎた問い合わせ",
      source: "mail",
      receivedAt: new Date(Date.now() - 366 * 24 * 3_600_000).toISOString(),
    });
    const id = old.json.id as string;
    expect((await getItem(plaza, { pk: "INQUIRY", sk: `INQUIRY#${id}` })).ttl * 1000).toBeLessThan(Date.now());
    expect((await adminCall("GET", `/admin/inquiries/${id}`)).status).toBe(404);
    for (const status of ["open", "all"]) {
      const listed = await adminCall("GET", `/admin/inquiries?status=${status}&limit=50`);
      expect(listed.json.inquiries.some((i: any) => i.id === id)).toBe(false);
    }
  });
  // A mail sent straight to contact@ (made-up addresses), as the Email Worker
  // sends it after forwarding it to the mailbox.
  const MAIL = {
    source: "mail",
    toAddress: "contact",
    name: "Example Sender",
    email: "sender@example.com",
    subject: "撮影のご相談",
    message: "はじめまして。作品の撮影についてご相談があります。".repeat(40),
    attachments: [{ name: "plan.pdf", type: "application/pdf", size: 52_000 }],
    receivedAt: new Date(Date.now() - 3_600_000).toISOString(),
    messageId: "<20261204.0001@mail.example.com>",
  };

  it("stores a mail once per delivery, keeps it a year and lists it under its address", async () => {
    const first = await meter.measure("mail-first", () => ingest(MAIL));
    expect(first.status, first.text).toBe(201);
    const id = first.json.id as string;
    const key = { pk: "INQUIRY", sk: `INQUIRY#${id}` };
    const stored = await getItem(plaza, key);
    expect(stored).toMatchObject({
      source: "mail",
      toAddress: "contact",
      subject: "撮影のご相談",
      email: "sender@example.com",
      ttl: Math.floor(Date.parse(MAIL.receivedAt) / 1000) + 365 * 24 * 60 * 60,
    });
    expect(stored.messageId).toBeUndefined();
    expect(stored.kind).toBeUndefined();

    const contact = await adminCall("GET", "/admin/inquiries?toAddress=contact&source=mail");
    expect(contact.json.inquiries.map((i: any) => i.id)).toEqual([id]);
    expect(contact.json.inquiries[0]).toMatchObject({
      subject: "撮影のご相談",
      name: "Example Sender",
      kind: null,
      truncated: false,
    });
    const support = await adminCall("GET", "/admin/inquiries?toAddress=support&limit=50");
    expect(support.json.inquiries.some((i: any) => i.id === id)).toBe(false);

    // Email Routing delivers it again after the owner resolved it.
    await adminCall("POST", `/admin/inquiries/${id}/resolve`, {});
    const again = await meter.measure("mail-again", () => ingest(MAIL));
    expect(again.status, again.text).toBe(200);
    expect(again.json).toEqual({ id, duplicate: true });
    expect(await getItem(plaza, key)).toMatchObject({ status: "resolved", ttl: stored.ttl });

    // The same mail to support@ is its own inquiry in the support tab.
    const toSupport = await ingest({ ...MAIL, toAddress: "support" });
    expect(toSupport.status).toBe(201);
    expect(toSupport.json.id).not.toBe(id);

    // What one delivery costs: the first writes the row and its GSI7 copy.
    // A repeat is one put whose condition fails: it reads nothing and writes
    // no index. DynamoDB Local reports no capacity for a failed put, so the
    // meter sees none; AWS charges it on the table as the size of the stored
    // row (the same units as the first table write) and nothing on GSI7.
    const firstCost = meter.byLabel.get("mail-first")!;
    const againCost = meter.byLabel.get("mail-again") ?? {};
    console.log("mail ingest capacity", JSON.stringify({ first: firstCost, again: againCost }));
    expect(firstCost.table.write).toBeGreaterThanOrEqual(2);
    expect(firstCost.GSI7.write).toBe(firstCost.table.write);
    expect(firstCost.table.read ?? 0).toBe(0);
    expect(againCost.GSI7?.write ?? 0).toBe(0);
    expect(againCost.table?.read ?? 0).toBe(0);
    expect(againCost.table?.write ?? 0).toBe(0);
  });

  it("the largest mail the backend takes fits one row", async () => {
    const largest = {
      ...MAIL,
      subject: "件".repeat(500),
      message: "長".repeat(10_000),
      attachments: Array.from({ length: 10 }, (_, i) => ({
        name: `${"添".repeat(249)}-${i}.png`,
        type: "image/png",
        size: 5_000_000,
      })),
      truncated: true,
      messageId: "<largest@mail.example.com>",
    };
    const response = await meter.measure("mail-largest", () => ingest(largest));
    expect(response.status, response.text).toBe(201);
    console.log("largest mail capacity", JSON.stringify(meter.byLabel.get("mail-largest")));
  });
});
