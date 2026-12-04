// The inquiry mailbox poller end to end: a real IMAP server (GreenMail, IMAP
// over TLS) holding the copy mailbox, the production connector and handler,
// DynamoDB Local with the stack's table, and the SSM parameters through
// LocalPlaza's fake SSM. Mails are written the way copies arrive (forwarded,
// with the delivery lines a mail server adds). Addresses are made up.
//
// Runs only with both of these (otherwise skipped):
//   NIARIM_PLAZA_E2E_DYNAMODB=http://127.0.0.1:8980
//   NIARIM_INQUIRY_IMAP_E2E=127.0.0.1:8984  (IMAPS; the certificate must be
//     trusted by the process, e.g. NODE_EXTRA_CA_CERTS=<test CA>)
//   NIARIM_INQUIRY_IMAP_E2E_USER / _PASS (default copybox@example.com /
//     test-copy-pass, the user the GreenMail container was started with)
// backend/README.md「メールで届いたお問い合わせ」shows the commands.
import { ImapFlow } from "imapflow";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { mailInquiryId } from "../src/lib/inquiryRecord";

const endpoint = localDynamoEndpoint();
const imapServer = process.env.NIARIM_INQUIRY_IMAP_E2E;
const USER = process.env.NIARIM_INQUIRY_IMAP_E2E_USER ?? "copybox@example.com";
const PASS = process.env.NIARIM_INQUIRY_IMAP_E2E_PASS ?? "test-copy-pass";
const ADMIN = "moderator@example.test";

const ISO_2022_JP_BODY = Buffer.from(
  "1b244224332473244b2441244f2123467c4b5c386c244e4b5c4a382447243921231b2842", "hex");

function mail(headers: string[], body: string | Buffer): Buffer {
  return Buffer.concat([Buffer.from([...headers, "", ""].join("\r\n"), "latin1"), Buffer.from(body)]);
}

function base64Lines(bytes: Buffer): string {
  return (bytes.toString("base64").match(/.{1,76}/g) ?? []).join("\r\n");
}

const PDF = Buffer.alloc(12_345, 7);

const MAILS: Buffer[] = [
  // 1. Japanese mail to support@, forwarded: the server's delivery lines.
  mail([
    "Return-Path: <SRS0=xx=yy=example.com=hanako@miranima-studio.com>",
    `Delivered-To: ${USER}`,
    "Received: from forwarder by copybox.example.com",
    "X-Original-To: support@miranima-studio.com",
    "Delivered-To: support@miranima-studio.com",
    "Received: from mx.example.com by mail.miranima-studio.com",
    "Received: from client by mx.example.com",
    "From: =?ISO-2022-JP?B?GyRCOjRGIxsoQiAbJEIwbE86GyhC?= <ichiro@example.com>",
    "To: support@miranima-studio.com",
    "Subject: =?ISO-2022-JP?B?GyRCOyMxRiROJDRBakNMGyhC?=",
    "Message-ID: <jp.1@mail.example.com>",
    "Date: Fri, 04 Dec 2026 10:00:00 +0900",
    "MIME-Version: 1.0",
    "Content-Type: text/plain; charset=ISO-2022-JP",
    "Content-Transfer-Encoding: 7bit",
  ], ISO_2022_JP_BODY),
  // 2. contact@, multipart with a PDF; the forwarder marked it auto-forwarded.
  mail([
    `Delivered-To: ${USER}`,
    "Auto-Submitted: auto-forwarded",
    "Delivered-To: contact@miranima-studio.com",
    "Received: from mx.example.com by mail.miranima-studio.com",
    "From: \"Hanako Yamada\" <hanako@example.com>",
    "To: contact@miranima-studio.com",
    "Subject: Collaboration",
    "Message-ID: <pdf.1@mail.example.com>",
    "MIME-Version: 1.0",
    "Content-Type: multipart/mixed; boundary=\"b1\"",
  ], [
    "--b1",
    "Content-Type: text/plain; charset=utf-8",
    "Content-Transfer-Encoding: base64",
    "",
    base64Lines(Buffer.from("資料を添付します。\nよろしくお願いします。")),
    "--b1",
    "Content-Type: application/pdf; name=\"=?UTF-8?B?5LyB55S75pu4LnBkZg==?=\"",
    "Content-Disposition: attachment; filename=\"=?UTF-8?B?5LyB55S75pu4LnBkZg==?=\"",
    "Content-Transfer-Encoding: base64",
    "",
    base64Lines(PDF),
    "--b1--",
    "",
  ].join("\r\n")),
  // 3. HTML only, quoted-printable, contact@ only in Cc.
  mail([
    "Received: from mx.example.com by copybox.example.com",
    "From: Taro <taro@example.com>",
    "To: someone@example.com",
    "Cc: contact@miranima-studio.com",
    "Subject: HTML",
    "Message-ID: <html.1@mail.example.com>",
    "MIME-Version: 1.0",
    "Content-Type: text/html; charset=utf-8",
    "Content-Transfer-Encoding: quoted-printable",
  ], "<p>=E3=81=93=E3=82=93=E3=81=AB=E3=81=A1=E3=81=AF<br>2=E8=A1=8C=E7=9B=AE &amp; =E7=B5=82=E3=82=8F=E3=82=8A</p>\r\n"),
  // 4. The contact form's own mail: already stored when it was sent.
  mail([
    "From: NIARIM <support@miranima-studio.com>",
    "Reply-To: hanako@example.com",
    "To: support@miranima-studio.com",
    "Subject: form",
    "X-Niarim-Origin: contact-form",
    "Message-ID: <form.1@resend.example.com>",
    "Content-Type: text/plain; charset=utf-8",
  ], "form"),
  // 5. Our own domain.
  mail([
    "From: robot@miranima-studio.com",
    "To: support@miranima-studio.com",
    "Subject: own",
    "Message-ID: <own.1@mail.example.com>",
    "Content-Type: text/plain; charset=utf-8",
  ], "own"),
  // 6. An inquirer answering the admin page's reply (it quotes our mail).
  mail([
    "X-Original-To: support@miranima-studio.com",
    "Received: from mx.example.com by mail.miranima-studio.com",
    "From: Hanako <hanako@example.com>",
    "To: NIARIM <support@miranima-studio.com>",
    "Subject: Re: Re: question",
    "In-Reply-To: <reply.1@resend.example.com>",
    "Message-ID: <answer.1@mail.example.com>",
    "Content-Type: text/plain; charset=utf-8",
  ], "Thanks!\r\n\r\n> NIARIM <support@miranima-studio.com> wrote:\r\n> X-Niarim-Origin: inquiry-reply\r\n"),
  // 7. Bcc to contact@: only the delivery line names it.
  mail([
    "X-Original-To: contact@miranima-studio.com",
    "From: bcc@example.com",
    "To: someone@example.com",
    "Subject: bcc",
    "Message-ID: <bcc.1@mail.example.com>",
    "Content-Type: text/plain; charset=utf-8",
  ], "bcc"),
  // 8. Nothing names support@ or contact@ (the fallback).
  mail([
    `Delivered-To: ${USER}`,
    "From: lost@example.com",
    `To: ${USER}`,
    "Subject: lost",
    "Message-ID: <lost.1@mail.example.com>",
    "Content-Type: text/plain; charset=utf-8",
  ], "lost"),
  // 9. A second copy of mail 1.
  mail([
    "X-Original-To: support@miranima-studio.com",
    "From: ichiro@example.com",
    "To: support@miranima-studio.com",
    "Subject: again",
    "Message-ID: <jp.1@mail.example.com>",
    "Content-Type: text/plain; charset=utf-8",
  ], "again"),
];

describe.skipIf(!endpoint || !imapServer)("inquiry mailbox poller on IMAP + DynamoDB Local", () => {
  let plaza: LocalPlaza;
  let adminAuth: string;
  const [host, port] = (imapServer ?? "127.0.0.1:8984").split(":");

  async function seedClient() {
    const client = new ImapFlow({
      host, port: Number(port), secure: true, auth: { user: USER, pass: PASS },
      logger: false, disableAutoIdle: true,
    });
    client.on("error", () => {});
    await client.connect();
    return client;
  }

  async function mailboxCount(): Promise<number> {
    const client = await seedClient();
    try {
      const status = await client.status("INBOX", { messages: true });
      return status ? status.messages ?? -1 : -1;
    } finally {
      await client.logout();
    }
  }

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint!, adminEmails: [ADMIN] }).start();
    plaza.ssm.set("/niarim/inquiry/imap-host", imapServer!);
    plaza.ssm.set("/niarim/inquiry/imap-user", USER);
    plaza.ssm.set("/niarim/inquiry/imap-password", PASS);
    adminAuth = plaza.bearer("google-moderator", { email: ADMIN, emailVerified: true });
    const client = await seedClient();
    try {
      const lock = await client.getMailboxLock("INBOX");
      try {
        const old = await client.search({ all: true }, { uid: true });
        if (Array.isArray(old) && old.length) await client.messageDelete(old, { uid: true });
        // One minute apart, in order, so the admin list's order is fixed.
        for (const [index, raw] of MAILS.entries()) {
          await client.append("INBOX", raw, [], new Date(Date.UTC(2026, 11, 4, 1, index)));
        }
      } finally {
        lock.release();
      }
    } finally {
      await client.logout();
    }
  }, 120_000);

  afterAll(async () => {
    await plaza?.stop();
  });

  it("stores each mail in its tab, skips the rest and empties the copy mailbox", async () => {
    expect(await mailboxCount()).toBe(MAILS.length);
    const logs: string[] = [];
    const original = console.log;
    console.log = (line: unknown) => { logs.push(String(line)); };
    try {
      const { handler } = await import("../src/batch/inquiryMailPoll");
      await handler({}, { awsRequestId: "e2e-1", getRemainingTimeInMillis: () => 110_000 });
    } finally {
      console.log = original;
    }
    const summary = logs.map((l) => JSON.parse(l)).find((e) => e.event === "inquiry-mail-poll");
    expect(summary, logs.join("\n")).toMatchObject({ code: "done" });
    expect(summary.counts).toMatchObject({
      waiting: 9, stored: 6, duplicate: 1, skipped: 2,
      "skipped:own-service": 1, "skipped:own-domain": 1,
    });
    expect(logs.map((l) => JSON.parse(l).code)).toContain("toaddress-fallback");
    const all = logs.join("\n");
    for (const secret of ["example.com", USER, PASS, "Collaboration", "資料"]) expect(all).not.toContain(secret);
    expect(await mailboxCount()).toBe(0);

    const list = async (toAddress: string) => {
      const response = await plaza.call("GET", `/admin/inquiries?toAddress=${toAddress}&order=oldest`, {
        auth: adminAuth,
      });
      expect(response.status, response.text).toBe(200);
      return response.json.inquiries as Record<string, any>[];
    };
    const support = await list("support");
    const contact = await list("contact");
    expect(support.map((i) => i.email)).toEqual(["ichiro@example.com", "hanako@example.com", "lost@example.com"]);
    expect(contact.map((i) => i.email)).toEqual(["hanako@example.com", "taro@example.com", "bcc@example.com"]);

    expect(support[0]).toMatchObject({
      id: mailInquiryId("support", "jp.1@mail.example.com"),
      source: "mail",
      name: "佐藤 一郎",
      subject: "撮影のご相談",
      message: "こんにちは。日本語の本文です。",
      attachments: [],
      truncated: false,
      status: "open",
    });
    expect(support[1]).toMatchObject({ subject: "Re: Re: question", message: expect.stringContaining("Thanks!") });
    expect(contact[0]).toMatchObject({
      name: "Hanako Yamada",
      subject: "Collaboration",
      message: "資料を添付します。\nよろしくお願いします。",
    });
    expect(contact[0].attachments).toHaveLength(1);
    expect(contact[0].attachments[0]).toMatchObject({ name: "企画書.pdf", type: "application/pdf" });
    expect(Math.abs(contact[0].attachments[0].size - PDF.length)).toBeLessThanOrEqual(2);
    expect(contact[1]).toMatchObject({ name: "Taro", message: "こんにちは\n2行目 & 終わり" });
  }, 120_000);

  it("does nothing more on the next run", async () => {
    const logs: string[] = [];
    const original = console.log;
    console.log = (line: unknown) => { logs.push(String(line)); };
    try {
      const { handler } = await import("../src/batch/inquiryMailPoll");
      await handler({}, { awsRequestId: "e2e-2", getRemainingTimeInMillis: () => 110_000 });
    } finally {
      console.log = original;
    }
    expect(JSON.parse(logs.at(-1)!)).toEqual({ event: "inquiry-mail-poll", code: "done", counts: { waiting: 0 } });
  }, 60_000);
});
