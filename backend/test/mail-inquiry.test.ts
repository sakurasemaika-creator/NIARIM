// One mail of the inquiry copy mailbox → one inquiry row: the header lines,
// the skip rules, which tab it goes to, the plan of its parts and the row.
// All addresses are made up (example.com and the site's own domain).
import { describe, expect, it } from "vitest";
import {
  buildInquiry,
  decodedSize,
  errorName,
  htmlToText,
  mailInbox,
  normalizedMessageId,
  originalInbox,
  parseHeaderLines,
  planMail,
  senderAuth,
  skipReason,
  TRUNCATION_MARK,
} from "../src/lib/mailInquiry";
import type { MailPlan } from "../src/lib/mailInquiry";

const COPY_BOX = "inq-copy-7f3a@miranima-studio.com";
const RECEIVED_AT = "2026-12-04T01:00:00.000Z";

function lines(...rows: string[]) {
  return parseHeaderLines([...rows, "", "body: not a header"].join("\r\n"));
}

const plainPlan = (extra: Partial<MailPlan> = {}): MailPlan => ({
  textParts: [{ part: "1", size: 10 }],
  htmlParts: [],
  attachments: [],
  contentType: "text/plain",
  truncated: false,
  ...extra,
});

describe("parseHeaderLines", () => {
  it("unfolds, keeps the order and stops at the body", () => {
    const parsed = parseHeaderLines(Buffer.from([
      "From hanako@example.com Fri Dec  4 10:00:00 2026",
      "Delivered-To: first@example.com",
      "Delivered-To: second@example.com",
      "Subject: a long",
      "\tsubject",
      "Bad Name: ignored",
      "no colon line",
      "",
      "X-In-Body: not a header",
    ].join("\n")));
    expect(parsed).toEqual([
      { name: "delivered-to", value: "first@example.com" },
      { name: "delivered-to", value: "second@example.com" },
      { name: "subject", value: "a long subject" },
    ]);
  });
});

describe("mailInbox", () => {
  it("knows support@ and contact@ of our domain only, sub-addresses too", () => {
    expect(mailInbox("Support@Miranima-Studio.com")).toBe("support");
    expect(mailInbox("<contact+web@miranima-studio.com>")).toBe("contact");
    expect(mailInbox("support@example.com")).toBeNull();
    expect(mailInbox("support@mail.miranima-studio.com")).toBeNull();
    expect(mailInbox(COPY_BOX)).toBeNull();
    expect(mailInbox(undefined)).toBeNull();
  });
});

describe("skipReason", () => {
  const judge = (headerLines: string[], from = ["sender@example.com"], contentType = "text/plain") =>
    skipReason({ lines: lines(...headerLines), fromAddresses: from, contentType });

  it("lets an ordinary mail through", () => {
    expect(judge(["From: Sender <sender@example.com>", "To: support@miranima-studio.com"])).toBeNull();
  });

  it("skips our own services' mail by X-Niarim-Origin", () => {
    for (const origin of ["contact-form", "moderation-notice", "inquiry-reply"]) {
      expect(judge([`X-Niarim-Origin: ${origin}`], ["support@miranima-studio.com"]))
        .toBe("own-service");
    }
  });

  it("does not let an outside sender hide an inquiry with X-Niarim-Origin", () => {
    // Anyone can add the header; only our own services send from our domain.
    expect(judge(["X-Niarim-Origin: contact-form"], ["sender@example.com"])).toBeNull();
  });

  it("skips our own domain and its subdomains by the parsed From", () => {
    expect(judge([], ["support@miranima-studio.com"])).toBe("own-domain");
    expect(judge([], ["robot@mail.miranima-studio.com"])).toBe("own-domain");
    expect(judge([], ["someone@notmiranima-studio.com"])).toBeNull();
  });

  it("judges From, not a display name or the text, so a reply quoting us is kept", () => {
    // An inquirer answering our reply: the quoted text and the display name
    // mention support@, but From is the inquirer.
    expect(judge([
      "From: \"support@miranima-studio.com さんへの返信\" <hanako@example.com>",
      "To: NIARIM <support@miranima-studio.com>",
      "In-Reply-To: <reply.1@resend.example.com>",
      "References: <reply.1@resend.example.com>",
      "Subject: Re: Re: 使い方について",
    ], ["hanako@example.com"])).toBeNull();
    // A header line quoted in the text is not a header.
    const parsed = parseHeaderLines([
      "From: hanako@example.com",
      "",
      "> X-Niarim-Origin: inquiry-reply",
      "X-Niarim-Origin: inquiry-reply",
    ].join("\r\n"));
    expect(skipReason({ lines: parsed, fromAddresses: ["hanako@example.com"] })).toBeNull();
  });

  it("falls back to the From line when the envelope has no address", () => {
    expect(judge(["From: x <robot@miranima-studio.com>"], [])).toBe("own-domain");
  });

  it("skips bounces", () => {
    expect(judge([], ["MAILER-DAEMON@mx.example.com"])).toBe("bounce");
    expect(judge([], ["postmaster@example.com"])).toBe("bounce");
    expect(judge([], ["sender@example.com"], "multipart/report")).toBe("bounce");
  });

  it("skips automatic mail by the sender's own Auto-Submitted", () => {
    expect(judge([
      "Received: from mx.example.com by mail.miranima-studio.com",
      "Received: from sender by mx.example.com",
      "Auto-Submitted: auto-replied",
    ])).toBe("auto-submitted");
    expect(judge(["Auto-Submitted: auto-generated; owner-email=\"x@example.com\""]))
      .toBe("auto-submitted");
    expect(judge(["Auto-Submitted: no"])).toBeNull();
  });

  it("does not skip a copy because the forwarding server marked it", () => {
    // Added by the server that forwarded the copy: above its Received line.
    expect(judge([
      "Received: from forwarder by copybox.example.com",
      "Auto-Submitted: auto-generated",
      "Received: from forwarder by mail.miranima-studio.com",
      "Received: from sender by mx.example.com",
      "From: Sender <sender@example.com>",
    ])).toBeNull();
    // `auto-forwarded` anywhere is how a copy arrives.
    expect(judge([
      "Received: from forwarder by copybox.example.com",
      "From: Sender <sender@example.com>",
      "Auto-Submitted: auto-forwarded",
    ])).toBeNull();
  });

  it("skips mailing lists and bulk mail", () => {
    expect(judge(["Precedence: bulk"])).toBe("bulk");
    expect(judge(["Precedence: list"])).toBe("bulk");
    expect(judge(["Precedence: junk"])).toBe("bulk");
    expect(judge(["List-Id: <news.example.com>"])).toBe("bulk");
    expect(judge(["Precedence: first-class"])).toBeNull();
  });
});

describe("senderAuth", () => {
  const auth = (headerLines: string[], from = "hanako@example.com") =>
    senderAuth(lines(...headerLines), from);
  const received = [
    "Received: from mx.example.com by miranima-mail.sakura.ne.jp",
    "Received: from sender by mx.example.com",
    "From: Hanako <hanako@example.com>",
  ];

  it("reads Sakura's ARC-Authentication-Results above the Received lines", () => {
    expect(auth([
      "ARC-Authentication-Results: i=1; miranima.sakura.ne.jp; spf=pass smtp.mailfrom=hanako@example.com smtp.helo=mx.example.com; dkim=pass (good signature) header.d=example.com header.s=sel1; dmarc=pass header.from=example.com; arc=none",
      ...received,
    ])).toEqual({ spf: "pass", dkim: "pass", dmarc: "pass", verdict: "pass" });
  });

  it("reports a failure with no aligned pass as fail", () => {
    expect(auth([
      "Authentication-Results: miranima.sakura.ne.jp; spf=fail smtp.mailfrom=hanako@example.com; dkim=none; dmarc=fail header.from=example.com",
      ...received,
    ])).toEqual({ spf: "fail", dkim: "none", dmarc: "fail", verdict: "fail" });
  });

  it("does not count a pass for another domain (a spoof through a real provider)", () => {
    expect(auth([
      "ARC-Authentication-Results: i=1; miranima.sakura.ne.jp; spf=pass smtp.mailfrom=attacker@evil.example.net; dkim=pass header.d=evil.example.net; dmarc=fail header.from=example.com",
      ...received,
    ]).verdict).toBe("fail");
  });

  it("counts an aligned DKIM pass when forwarding broke SPF", () => {
    expect(auth([
      "ARC-Authentication-Results: i=1; miranima.sakura.ne.jp; spf=softfail smtp.mailfrom=list@lists.example.net; dkim=pass header.d=example.com",
      ...received,
    ]).verdict).toBe("pass");
  });

  it("ignores a result the sender forged below the Received lines", () => {
    expect(auth([
      ...received,
      "ARC-Authentication-Results: i=1; miranima.sakura.ne.jp; spf=pass smtp.mailfrom=hanako@example.com; dkim=pass header.d=example.com; dmarc=pass header.from=example.com",
    ])).toEqual({ spf: "unknown", dkim: "unknown", dmarc: "unknown", verdict: "unknown" });
  });

  it("ignores another server's result and a mail with no result", () => {
    expect(auth([
      "Authentication-Results: mx.google.com; spf=pass smtp.mailfrom=hanako@example.com; dmarc=pass header.from=example.com",
      ...received,
    ]).verdict).toBe("unknown");
    expect(auth(received).verdict).toBe("unknown");
    expect(auth([]).verdict).toBe("unknown");
  });
});

describe("originalInbox", () => {
  const find = (headerLines: string[], to: string[] = [], cc: string[] = []) =>
    originalInbox({ lines: lines(...headerLines), to, cc, mailboxAddress: COPY_BOX });

  it("prefers X-Original-To, then Delivered-To, then To and Cc", () => {
    expect(find(["X-Original-To: contact@miranima-studio.com"], ["support@miranima-studio.com"]))
      .toEqual({ inbox: "contact", via: "x-original-to" });
    expect(find(["Delivered-To: contact@miranima-studio.com"], ["support@miranima-studio.com"]))
      .toEqual({ inbox: "contact", via: "delivered-to" });
    expect(find([], ["someone@example.com", "contact@miranima-studio.com"]))
      .toEqual({ inbox: "contact", via: "to" });
    expect(find([], ["someone@example.com"], ["support@miranima-studio.com"]))
      .toEqual({ inbox: "support", via: "cc" });
  });

  it("skips the copy mailbox's own address in the delivery lines", () => {
    expect(find([
      `X-Original-To: ${COPY_BOX}`,
      `Delivered-To: ${COPY_BOX}`,
      "Delivered-To: contact@miranima-studio.com",
    ], ["support@miranima-studio.com"])).toEqual({ inbox: "contact", via: "delivered-to" });
  });

  it("finds a Bcc recipient only through the delivery lines", () => {
    expect(find(["X-Original-To: contact@miranima-studio.com"], ["someone@example.com"]))
      .toEqual({ inbox: "contact", via: "x-original-to" });
    expect(find([`Delivered-To: ${COPY_BOX}`], ["someone@example.com"])).toBeNull();
  });

  it("reads the To and Cc lines when the envelope has none", () => {
    expect(find(["To: A <a@example.com>, Contact <contact@miranima-studio.com>"]))
      .toEqual({ inbox: "contact", via: "to" });
  });
});

describe("planMail", () => {
  it("numbers a single-part mail as part 1", () => {
    expect(planMail({ type: "text/plain", size: 120, encoding: "7bit" })).toEqual({
      textParts: [{ part: "1", size: 120 }],
      htmlParts: [],
      attachments: [],
      contentType: "text/plain",
      truncated: false,
    });
  });

  it("takes plain and HTML text, attachments and leaves inline pictures out", () => {
    const plan = planMail({
      type: "multipart/mixed",
      childNodes: [
        {
          part: "1",
          type: "multipart/alternative",
          childNodes: [
            { part: "1.1", type: "text/plain", size: 40 },
            {
              part: "1.2",
              type: "multipart/related",
              childNodes: [
                { part: "1.2.1", type: "text/html", size: 300 },
                { part: "1.2.2", type: "image/png", id: "<logo@x>", disposition: "inline", size: 999 },
              ],
            },
          ],
        },
        {
          part: "2",
          type: "image/png",
          encoding: "base64",
          size: 1366,
          disposition: "attachment",
          dispositionParameters: { filename: "C:\\Users\\a\\スクリーンショット.png" },
        },
        { part: "3", type: "text/plain", parameters: { name: "notes.txt" }, size: 12 },
        { part: "4", type: "message/rfc822", size: 2048 },
      ],
    });
    expect(plan.textParts).toEqual([{ part: "1.1", size: 40 }]);
    expect(plan.htmlParts).toEqual([{ part: "1.2.1", size: 300 }]);
    expect(plan.attachments).toEqual([
      // 1366 base64 characters in 18 lines: (1366 − 36) × 3 / 4.
      { name: "スクリーンショット.png", type: "image/png", size: 997 },
      { name: "notes.txt", type: "text/plain", size: 12 },
      { name: "attachment-3", type: "message/rfc822", size: 2048 },
    ]);
    expect(plan.truncated).toBe(false);
  });

  it("keeps ten attachments and marks the rest as cut", () => {
    const childNodes = [
      { part: "1", type: "text/plain", size: 5 },
      ...Array.from({ length: 12 }, (_, i) => ({
        part: String(i + 2), type: "application/pdf", disposition: "attachment",
        dispositionParameters: { filename: `f${i}.pdf` }, size: 100,
      })),
    ];
    const plan = planMail({ type: "multipart/mixed", childNodes });
    expect(plan.attachments).toHaveLength(10);
    expect(plan.truncated).toBe(true);
  });

  it("estimates the decoded size of base64", () => {
    // 3000 bytes → 4000 characters in 53 lines of 76 (CRLF each).
    expect(decodedSize(4000 + 2 * 53, "base64")).toBe(3000);
    expect(decodedSize(500, "quoted-printable")).toBe(500);
    expect(decodedSize(undefined, "base64")).toBe(0);
  });

  it("sees a delivery report at the top", () => {
    expect(planMail({ type: "multipart/report", childNodes: [] }).contentType).toBe("multipart/report");
  });
});

describe("buildInquiry", () => {
  const envelope = {
    subject: "使い方について",
    messageId: "<abc.1@mail.example.com>",
    from: [{ name: "山田 花子", address: "hanako@example.com" }],
  };

  it("makes the row the admin page shows", () => {
    const built = buildInquiry({
      envelope,
      plan: plainPlan({ attachments: [{ name: "a.png", type: "image/png", size: 10 }] }),
      body: "こんにちは。\r\n\r\n\r\n\r\nよろしくお願いします。  \r\n",
      bodyIsHtml: false,
      bodyCut: false,
      toAddress: "contact",
      receivedAt: RECEIVED_AT,
    });
    expect(built).toEqual({
      inquiry: {
        source: "mail",
        toAddress: "contact",
        name: "山田 花子",
        email: "hanako@example.com",
        subject: "使い方について",
        message: "こんにちは。\n\nよろしくお願いします。",
        attachments: [{ name: "a.png", type: "image/png", size: 10 }],
        receivedAt: RECEIVED_AT,
      },
      messageId: "abc.1@mail.example.com",
    });
  });

  it("turns HTML into text", () => {
    const built = buildInquiry({
      envelope,
      plan: plainPlan(),
      body: "<html><head><title>t</title><style>p{}</style></head><body><p>一行目<br>二行目</p>" +
        "<ul><li>項目&amp;1</li></ul><p>&#x3042;&nbsp;&#12354;</p></body></html>",
      bodyIsHtml: true,
      bodyCut: false,
      toAddress: "support",
      receivedAt: RECEIVED_AT,
    });
    expect(built?.inquiry.message).toBe("一行目\n二行目\n\n- 項目&1\n\nあ あ");
  });

  it("cuts a long text with the mark and marks the row", () => {
    const built = buildInquiry({
      envelope,
      plan: plainPlan(),
      body: "あ".repeat(12_000),
      bodyIsHtml: false,
      bodyCut: false,
      toAddress: "support",
      receivedAt: RECEIVED_AT,
    });
    expect(built?.inquiry.message.length).toBe(10_000);
    expect(built?.inquiry.message.endsWith(TRUNCATION_MARK)).toBe(true);
    expect(built?.inquiry.truncated).toBe(true);
  });

  it("marks a row whose text or attachments were not read whole", () => {
    for (const [plan, bodyCut] of [[plainPlan({ truncated: true }), false], [plainPlan(), true]] as const) {
      const built = buildInquiry({
        envelope, plan, body: "x", bodyIsHtml: false, bodyCut, toAddress: "support", receivedAt: RECEIVED_AT,
      });
      expect(built?.inquiry.truncated).toBe(true);
    }
  });

  it("keeps the name empty when the mail has none and returns null without a sender", () => {
    const noName = buildInquiry({
      envelope: { from: [{ address: "anon@example.com" }] },
      plan: plainPlan(), body: "", bodyIsHtml: false, bodyCut: false,
      toAddress: "support", receivedAt: RECEIVED_AT,
    });
    expect(noName?.inquiry).toMatchObject({ name: "", email: "anon@example.com", subject: "", message: "" });
    expect(noName?.messageId).toBeUndefined();
    expect(buildInquiry({
      envelope: { from: [{ name: "x", address: "not an address" }] },
      plan: plainPlan(), body: "x", bodyIsHtml: false, bodyCut: false,
      toAddress: "support", receivedAt: RECEIVED_AT,
    })).toBeNull();
  });

  it("cleans names and subjects into one line", () => {
    const built = buildInquiry({
      envelope: { ...envelope, subject: "a\r\n\tb", from: [{ name: "x\u0007y", address: "a@example.com" }] },
      plan: plainPlan(), body: "x", bodyIsHtml: false, bodyCut: false,
      toAddress: "support", receivedAt: RECEIVED_AT,
    });
    expect(built?.inquiry.subject).toBe("a b");
    expect(built?.inquiry.name).toBe("x y");
  });
});

describe("helpers", () => {
  it("normalizes Message-IDs like POST /inquiries", () => {
    expect(normalizedMessageId(" <a@b> ")).toBe("a@b");
    expect(normalizedMessageId("a\u0000b")).toBe("");
    expect(normalizedMessageId("x".repeat(999))).toBe("");
  });

  it("names errors without their messages", () => {
    expect(errorName(Object.assign(new Error("user@example.com failed"), { code: "ETIMEDOUT" })))
      .toBe("ETIMEDOUT");
    expect(errorName(Object.assign(new Error("x"), { name: "ThrottlingException" })))
      .toBe("ThrottlingException");
    expect(errorName({ code: "has space", name: "a@b" })).toBe("UnknownError");
    expect(errorName(undefined)).toBe("UnknownError");
  });

  it("keeps line breaks of block elements in HTML", () => {
    expect(htmlToText("<div>a</div><div>b</div><table><tr><td>c</td><td>d</td></tr></table>"))
      .toBe("a\n\nb\n\nc d");
  });
});
