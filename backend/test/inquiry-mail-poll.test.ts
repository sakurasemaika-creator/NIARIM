// The inquiry mailbox poller with a fake mailbox and FakeDynamo: what is
// stored, what is deleted and when, the lease, the limits per run, and that
// the logs hold codes and counts only. Addresses are made up.
import { PutCommand } from "@aws-sdk/lib-dynamodb";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeDynamo } from "./helpers/fakeDynamo";

const mocks = vi.hoisted(() => ({ readSecureParameter: vi.fn() }));
vi.mock("../src/lib/ssmParameters", () => ({ readSecureParameter: mocks.readSecureParameter }));

import { ddb } from "../src/lib/dynamo";
import {
  clearInquiryMailConfigCache,
  createInquiryMailHandler,
  MAX_MESSAGES_PER_RUN,
  MAX_TEXT_BYTES,
  parseHost,
} from "../src/batch/inquiryMailPoll";
import type { MailboxClient, MailboxConfig, MailboxMessage } from "../src/batch/inquiryMailPoll";
import { mailInquiryId } from "../src/lib/inquiryRecord";
import type { MailStructure } from "../src/lib/mailInquiry";

const COPY_BOX = "inq-copy-7f3a@miranima-studio.com";
const PASSWORD = "copy-box-test-password";
const PARAMS: Record<string, string> = {
  "/niarim/inquiry/imap-host": "imap.example.com",
  "/niarim/inquiry/imap-user": COPY_BOX,
  "/niarim/inquiry/imap-password": PASSWORD,
};

const fake = new FakeDynamo();
const send = vi.spyOn(ddb, "send");

interface FakeMail {
  headers: string[];
  from?: { name?: string; address?: string }[];
  to?: string[];
  cc?: string[];
  subject?: string;
  messageId?: string;
  structure?: MailStructure;
  parts?: Record<string, string>;
  internalDate?: string;
}

class FakeMailbox implements MailboxClient {
  readonly uidValidity = "1700000000";
  mails = new Map<number, FakeMail>();
  removed: number[] = [];
  connected = true;
  downloads: { uid: number; part: string; maxBytes: number }[] = [];
  failDownload?: (uid: number) => Error | undefined;
  closed = false;

  add(uid: number, mail: FakeMail) {
    this.mails.set(uid, mail);
    return this;
  }

  async listUids() {
    return [...this.mails.keys()].sort((a, b) => a - b);
  }

  async fetch(uid: number): Promise<MailboxMessage | null> {
    const mail = this.mails.get(uid);
    if (!mail) return null;
    return {
      uid,
      headers: Buffer.from([...mail.headers, "", ""].join("\r\n")),
      envelope: {
        subject: mail.subject ?? "お問い合わせ",
        messageId: mail.messageId,
        from: mail.from ?? [{ name: "山田 花子", address: "hanako@example.com" }],
        to: (mail.to ?? ["support@miranima-studio.com"]).map((address) => ({ address })),
        cc: (mail.cc ?? []).map((address) => ({ address })),
      },
      bodyStructure: mail.structure ?? { type: "text/plain", size: 20 },
      internalDate: mail.internalDate ?? "2026-12-04T01:00:00.000Z",
    };
  }

  async download(uid: number, part: string, maxBytes: number) {
    this.downloads.push({ uid, part, maxBytes });
    const failure = this.failDownload?.(uid);
    if (failure) throw failure;
    const text = this.mails.get(uid)?.parts?.[part] ?? "本文です。";
    const bytes = Buffer.from(text, "utf8");
    return bytes.length > maxBytes
      ? { bytes: bytes.subarray(0, maxBytes), cut: true }
      : { bytes, cut: false };
  }

  async remove(uid: number) {
    this.mails.delete(uid);
    this.removed.push(uid);
  }

  usable() {
    return this.connected;
  }

  async close() {
    this.closed = true;
  }
}

let mailbox: FakeMailbox;
let connections: MailboxConfig[];
let logs: string[];
let now: number;

function run(context: { awsRequestId?: string; getRemainingTimeInMillis?: () => number } = {}) {
  const handler = createInquiryMailHandler(async (config) => {
    connections.push(config);
    return mailbox;
  }, () => now);
  return handler({}, { awsRequestId: `req-${now}`, ...context });
}

const events = () => logs.map((line) => JSON.parse(line) as Record<string, unknown>);
const codes = () => events().filter((e) => e.event === "inquiry-mail").map((e) => e.code);
const summary = () => events().find((e) => e.event === "inquiry-mail-poll") as
  { code: string; counts: Record<string, number> };
const inquiries = () => [...fake.items.values()].filter((item) => item.pk === "INQUIRY");

beforeEach(() => {
  fake.items.clear();
  send.mockImplementation(fake.send as never);
  mocks.readSecureParameter.mockReset();
  mocks.readSecureParameter.mockImplementation(async (name: string) => PARAMS[name]);
  clearInquiryMailConfigCache();
  process.env.TABLE_NAME = "niarim-table";
  process.env.INQUIRY_IMAP_HOST_PARAMETER = "/niarim/inquiry/imap-host";
  process.env.INQUIRY_IMAP_USER_PARAMETER = "/niarim/inquiry/imap-user";
  process.env.INQUIRY_IMAP_PASSWORD_PARAMETER = "/niarim/inquiry/imap-password";
  mailbox = new FakeMailbox();
  connections = [];
  logs = [];
  now = Date.parse("2026-12-04T01:05:00.000Z");
  consoleSpies = [
    vi.spyOn(console, "log").mockImplementation((line: unknown) => {
      logs.push(String(line));
    }),
    vi.spyOn(console, "warn").mockImplementation(() => {}),
  ];
});

let consoleSpies: { mockRestore(): void }[] = [];
afterEach(() => {
  for (const spy of consoleSpies) spy.mockRestore();
});

describe("settings", () => {
  it("does nothing and says so when a parameter is missing", async () => {
    mocks.readSecureParameter.mockImplementation(async (name: string) =>
      name.endsWith("imap-password") ? undefined : PARAMS[name]);
    mailbox.add(1, { headers: [] });
    await run();
    expect(summary().code).toBe("not-configured");
    expect(connections).toEqual([]);
    expect(fake.items.size).toBe(0);
  });

  it("refuses a host it cannot read", async () => {
    mocks.readSecureParameter.mockImplementation(async (name: string) =>
      name.endsWith("imap-host") ? "imap.example.com:99999" : PARAMS[name]);
    await run();
    expect(summary().code).toBe("config-invalid");
    expect(connections).toEqual([]);
  });

  it("reads host:port and defaults to 993", () => {
    expect(parseHost("imap.example.com")).toEqual({ host: "imap.example.com", port: 993 });
    expect(parseHost(" imap.example.com:1993 ")).toEqual({ host: "imap.example.com", port: 1993 });
    expect(parseHost("imaps://imap.example.com")).toBeNull();
    expect(parseHost("imap.example.com:0")).toBeNull();
  });

  it("keeps the settings across warm runs", async () => {
    await run();
    await run();
    expect(mocks.readSecureParameter).toHaveBeenCalledTimes(3);
    expect(connections).toHaveLength(2);
    expect(connections[0]).toEqual({ host: "imap.example.com", port: 993, user: COPY_BOX, password: PASSWORD });
  });
});

describe("storing and deleting", () => {
  it("stores a mail in its tab, deletes the copy and logs no personal data", async () => {
    mailbox.add(7, {
      headers: [
        `Delivered-To: ${COPY_BOX}`,
        "X-Original-To: contact@miranima-studio.com",
        "From: 山田 花子 <hanako@example.com>",
        "To: someone@example.com",
      ],
      to: ["someone@example.com"],
      subject: "撮影のご相談",
      messageId: "<m1@mail.example.com>",
      parts: { "1": "よろしくお願いします。" },
    });
    await run();
    const rows = inquiries();
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({
      id: mailInquiryId("contact", "m1@mail.example.com"),
      source: "mail",
      toAddress: "contact",
      name: "山田 花子",
      email: "hanako@example.com",
      subject: "撮影のご相談",
      message: "よろしくお願いします。",
      attachments: [],
      status: "open",
      receivedAt: "2026-12-04T01:00:00.000Z",
      gsi7pk: "INQUIRY_STATUS#open",
      gsi7sk: "2026-12-04T01:00:00.000Z",
      ttl: Math.floor(Date.parse("2026-12-04T01:00:00.000Z") / 1000) + 365 * 86400,
    });
    expect(rows[0].messageId).toBeUndefined();
    expect(mailbox.removed).toEqual([7]);
    expect(codes()).toEqual(["stored"]);
    expect(events()[0]).toEqual({ event: "inquiry-mail", code: "stored", toAddress: "contact", via: "x-original-to" });
    expect(summary()).toEqual({ event: "inquiry-mail-poll", code: "done", counts: { waiting: 1, stored: 1 } });
    const all = logs.join("\n");
    for (const secret of ["hanako", "example.com", COPY_BOX, PASSWORD, "撮影", "よろしく", "m1@"]) {
      expect(all).not.toContain(secret);
    }
    expect(all).not.toMatch(/"uid"|\b7\b/);
    // The lease is given back.
    expect(fake.get("BATCHSTATE#INQUIRY_MAIL_POLL", "LOCK")).toBeUndefined();
    expect(mailbox.closed).toBe(true);
  });

  it("stores a mail sent to both addresses once in each tab", async () => {
    mailbox.add(1, {
      headers: ["X-Original-To: support@miranima-studio.com"],
      messageId: "<both@mail.example.com>",
      to: ["support@miranima-studio.com", "contact@miranima-studio.com"],
    });
    mailbox.add(2, {
      headers: ["X-Original-To: contact@miranima-studio.com"],
      messageId: "<both@mail.example.com>",
      to: ["support@miranima-studio.com", "contact@miranima-studio.com"],
    });
    await run();
    expect(inquiries().map((row) => row.toAddress).sort()).toEqual(["contact", "support"]);
    expect(mailbox.removed).toEqual([1, 2]);
  });

  it("deletes a copy it already stored without a second row", async () => {
    const mail = { headers: [], messageId: "<again@mail.example.com>" };
    mailbox.add(1, mail);
    await run();
    mailbox.add(2, mail);
    await run();
    expect(inquiries()).toHaveLength(1);
    expect(mailbox.removed).toEqual([1, 2]);
    expect(codes()).toEqual(["stored", "duplicate"]);
  });

  it("keeps a mail without a Message-ID to one row by its mailbox number", async () => {
    mailbox.add(5, { headers: [] });
    await run();
    // The copy was stored but not deleted (say the connection broke).
    mailbox.add(5, { headers: [] });
    await run();
    expect(inquiries()).toHaveLength(1);
    expect(codes()).toEqual(["stored", "duplicate"]);
  });

  it("stores under support and logs when no line names an address", async () => {
    mailbox.add(1, { headers: [`Delivered-To: ${COPY_BOX}`], to: [COPY_BOX] });
    await run();
    expect(inquiries()[0].toAddress).toBe("support");
    expect(codes()).toEqual(["toaddress-fallback", "stored"]);
    expect(events()[1]).toMatchObject({ via: "fallback" });
  });

  it("deletes mail that is not an inquiry and keeps the reason in the logs", async () => {
    mailbox.add(1, {
      headers: ["X-Niarim-Origin: contact-form"],
      from: [{ address: "support@miranima-studio.com" }],
    });
    mailbox.add(2, {
      headers: ["X-Niarim-Origin: inquiry-reply"],
      from: [{ address: "support@miranima-studio.com" }],
    });
    mailbox.add(3, { headers: [], from: [{ address: "noreply@miranima-studio.com" }] });
    mailbox.add(4, { headers: [], from: [{ address: "MAILER-DAEMON@mx.example.com" }] });
    mailbox.add(5, { headers: ["Auto-Submitted: auto-replied"] });
    mailbox.add(6, { headers: ["List-Id: <news.example.com>"] });
    mailbox.add(7, { headers: [], structure: { type: "multipart/report", childNodes: [] } });
    mailbox.add(8, { headers: [], from: [{ address: "nobody" }] });
    await run();
    expect(inquiries()).toEqual([]);
    expect(mailbox.removed).toEqual([1, 2, 3, 4, 5, 6, 7, 8]);
    expect(codes()).toEqual([
      "skipped:own-service",
      "skipped:own-service",
      "skipped:own-domain",
      "skipped:bounce",
      "skipped:auto-submitted",
      "skipped:bulk",
      "skipped:bounce",
      "skipped:invalid-sender",
    ]);
    expect(mailbox.downloads.filter((d) => d.uid !== 8)).toEqual([]);
  });

  it("keeps an inquirer's answer to our reply", async () => {
    mailbox.add(1, {
      headers: [
        "Received: from mx.example.com by mail.miranima-studio.com",
        "X-Original-To: support@miranima-studio.com",
        "From: 山田 花子 <hanako@example.com>",
        "To: NIARIM <support@miranima-studio.com>",
        "In-Reply-To: <reply.1@resend.example.com>",
      ],
      subject: "Re: Re: 使い方について",
      parts: {
        "1": "ありがとうございました。\n\n> 2026/12/04 NIARIM <support@miranima-studio.com>:\n> X-Niarim-Origin: inquiry-reply\n> 山田 花子 様",
      },
    });
    await run();
    expect(inquiries()).toHaveLength(1);
    expect(inquiries()[0]).toMatchObject({ toAddress: "support", email: "hanako@example.com" });
  });

  it("reads the plain text, else the HTML, never an attachment", async () => {
    mailbox.add(1, {
      headers: [],
      structure: {
        type: "multipart/mixed",
        childNodes: [
          { part: "1", type: "text/html", size: 50 },
          { part: "2", type: "application/pdf", disposition: "attachment", dispositionParameters: { filename: "a.pdf" }, size: 4000, encoding: "base64" },
        ],
      },
      parts: { "1": "<p>HTMLだけ&amp;です</p>" },
    });
    await run();
    expect(mailbox.downloads.map((d) => d.part)).toEqual(["1"]);
    expect(inquiries()[0]).toMatchObject({
      message: "HTMLだけ&です",
      attachments: [{ name: "a.pdf", type: "application/pdf", size: 2922 }],
    });
  });

  it("reads at most the text limit and marks the row", async () => {
    mailbox.add(1, { headers: [], parts: { "1": "a".repeat(MAX_TEXT_BYTES + 10) } });
    await run();
    expect(mailbox.downloads[0].maxBytes).toBe(MAX_TEXT_BYTES);
    expect(inquiries()[0].truncated).toBe(true);
  });
});

describe("failures", () => {
  it("leaves the mail when DynamoDB throttles and stops the run", async () => {
    mailbox.add(1, { headers: [] });
    mailbox.add(2, { headers: [] });
    send.mockImplementation((async (command: unknown) => {
      if (command instanceof PutCommand && (command.input.Item as { pk?: string }).pk === "INQUIRY") {
        throw Object.assign(new Error("slow down"), { name: "ProvisionedThroughputExceededException" });
      }
      return fake.send(command);
    }) as never);
    await run();
    expect(mailbox.removed).toEqual([]);
    expect(summary().code).toBe("throttled");
    expect(fake.get("BATCHSTATE#INQUIRY_MAIL_POLL", "LOCK")).toBeUndefined();
  });

  it("leaves the mail and counts nothing when the connection is lost", async () => {
    mailbox.add(1, { headers: [] });
    mailbox.failDownload = () => {
      mailbox.connected = false;
      return Object.assign(new Error("gone"), { code: "NoConnection" });
    };
    await run();
    expect(mailbox.removed).toEqual([]);
    expect(summary().code).toBe("connection-lost:NoConnection");
    expect([...fake.items.keys()].some((key) => key.includes("ATTEMPT"))).toBe(false);
  });

  it("deletes a mail it cannot read on the third run in a row", async () => {
    mailbox.add(3, { headers: [] });
    mailbox.failDownload = () => Object.assign(new Error("bad part"), { code: "BodyStructureTooLarge" });
    await run();
    await run();
    expect(mailbox.removed).toEqual([]);
    await run();
    expect(mailbox.removed).toEqual([3]);
    expect(codes()).toEqual([
      "parse-failed:BodyStructureTooLarge",
      "parse-failed:BodyStructureTooLarge",
      "parse-failed-deleted:BodyStructureTooLarge",
    ]);
    const attempt = fake.get("BATCHSTATE#INQUIRY_MAIL_POLL", "ATTEMPT#1700000000#3");
    expect(attempt).toMatchObject({ attempts: 3, itemType: "BATCH_STATE" });
    expect(typeof attempt?.ttl).toBe("number");
  });

  it("counts a mail with no structure as unreadable", async () => {
    mailbox.add(1, { headers: [] });
    mailbox.fetch = async () => ({ uid: 1 });
    await run();
    expect(codes()).toEqual(["parse-failed:no-structure"]);
  });

  it("reports a wrong password without the password", async () => {
    const handler = createInquiryMailHandler(async () => {
      throw Object.assign(new Error(`login failed for ${COPY_BOX}`), { authenticationFailed: true });
    }, () => now);
    await handler({}, { awsRequestId: "r1" });
    expect(summary().code).toBe("auth-failed");
    expect(logs.join("\n")).not.toContain(COPY_BOX);
    expect(fake.get("BATCHSTATE#INQUIRY_MAIL_POLL", "LOCK")).toBeUndefined();
  });

  it("does not run while another run holds the lease", async () => {
    fake.put({ pk: "BATCHSTATE#INQUIRY_MAIL_POLL", sk: "LOCK", owner: "other", leaseUntil: now + 60_000 });
    mailbox.add(1, { headers: [] });
    await run();
    expect(summary().code).toBe("locked");
    expect(connections).toEqual([]);
    expect(fake.get("BATCHSTATE#INQUIRY_MAIL_POLL", "LOCK")?.owner).toBe("other");
  });

  it("takes over a lease that ran out", async () => {
    fake.put({ pk: "BATCHSTATE#INQUIRY_MAIL_POLL", sk: "LOCK", owner: "other", leaseUntil: now - 1 });
    mailbox.add(1, { headers: [] });
    await run();
    expect(summary().code).toBe("done");
    expect(inquiries()).toHaveLength(1);
  });
});

describe("limits per run", () => {
  it("handles at most MAX_MESSAGES_PER_RUN mails", async () => {
    for (let uid = 1; uid <= MAX_MESSAGES_PER_RUN + 5; uid++) mailbox.add(uid, { headers: [] });
    await run();
    expect(mailbox.removed).toHaveLength(MAX_MESSAGES_PER_RUN);
    expect(summary().code).toBe("run-cap");
    await run();
    expect(mailbox.mails.size).toBe(0);
  });

  it("stops writing at the write budget but always writes one", async () => {
    const big = "あ".repeat(9_000);
    for (let uid = 1; uid <= 4; uid++) mailbox.add(uid, { headers: [], parts: { "1": big } });
    await run();
    // About 27 KB each: two fit into the budget, the third waits.
    expect(mailbox.removed).toEqual([1, 2]);
    expect(summary().code).toBe("write-budget");
  });

  it("stops before the function's time runs out", async () => {
    mailbox.add(1, { headers: [] });
    await run({ getRemainingTimeInMillis: () => 10_000 });
    expect(mailbox.removed).toEqual([]);
    expect(summary().code).toBe("time-up");
  });
});
