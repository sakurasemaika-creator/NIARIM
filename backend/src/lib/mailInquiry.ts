import type { NewInquiry } from "./inquiryRecord";
import type {
  InquiryAttachment,
  InquirySenderAuth,
  InquiryToAddress,
  MailAuthResult,
} from "./types";

/**
 * One mail of the inquiry copy mailbox → one inquiry row. Pure: no network,
 * no environment, no clock. The mailbox poller (src/batch/inquiryMailPoll.ts)
 * reads the mail over IMAP and hands the parts over:
 *
 * - the raw header block (only to judge and route the mail),
 * - the IMAP ENVELOPE (From, To, Cc, subject and Message-ID, already decoded
 *   by the IMAP client),
 * - the BODYSTRUCTURE (which parts are the text and which are attachments;
 *   only the sizes of attachments are kept, their content is never read),
 * - the text it downloaded.
 *
 * The copy mailbox receives a copy of every mail that reaches support@ and
 * contact@ (the mail server forwards it and keeps the original). Nothing of
 * the forwarding counts: the envelope sender and the copy mailbox's own
 * address are never used, and the mail is judged by its From and its own
 * headers.
 */

export const OWN_DOMAIN = "miranima-studio.com";

/** The addresses (local parts) that have a tab on the admin page. */
const INBOXES: ReadonlySet<string> = new Set(["support", "contact"]);

// The same limits as POST /inquiries (src/api/routes/inquiries.ts).
const NAME_MAX_LENGTH = 200;
const EMAIL_MAX_LENGTH = 254;
const SUBJECT_MAX_LENGTH = 500;
export const MESSAGE_MAX_LENGTH = 10_000;
export const MAX_ATTACHMENTS = 10;
const ATTACHMENT_NAME_MAX_LENGTH = 255;
const ATTACHMENT_TYPE_MAX_LENGTH = 128;
const MESSAGE_ID_MAX_LENGTH = 998;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
/** At most this many inline text parts are joined into the message. */
const MAX_TEXT_PARTS = 5;

/** Added to the end of a message cut at the length limit. */
export const TRUNCATION_MARK =
  "\n\n［本文が長いため、ここまでを保存しました。続きはメールボックスで確認してください。］";

const CONTROL_CHARACTERS = /[\u0000-\u0008\u000b-\u001f\u007f]/g;
const LINE_CONTROL_CHARACTERS = /[\u0000-\u001f\u007f]/g;
// File names also lose the characters that turn the text direction.
const FILENAME_UNSAFE = /[\u0000-\u001f\u007f‪-‮⁦-⁩]/g;
// A header field name (RFC 5322: printable characters except space and colon).
const HEADER_NAME = /^[!-9;-~]+$/;

/** One header line: the name in lower case, the value unfolded and trimmed. */
export interface HeaderLine {
  name: string;
  value: string;
}

/**
 * The header lines of a mail, in the order they are written (the top line
 * first). Reads up to the first empty line, unfolds continued lines and skips
 * lines that are not header fields (an mbox "From " line). Encoded words
 * (=?UTF-8?…?=) are left as they are: the lines are used only to judge and
 * route the mail.
 */
export function parseHeaderLines(raw: Uint8Array | string): HeaderLine[] {
  const text = typeof raw === "string" ? raw : new TextDecoder().decode(raw);
  const end = text.search(/\r?\n\r?\n/);
  const head = end < 0 ? text : text.slice(0, end);
  const lines: HeaderLine[] = [];
  for (const line of head.replace(/\r?\n[ \t]+/g, " ").split(/\r?\n/)) {
    const colon = line.indexOf(":");
    if (colon <= 0) continue;
    const name = line.slice(0, colon).trim();
    if (!HEADER_NAME.test(name)) continue;
    lines.push({ name: name.toLowerCase(), value: line.slice(colon + 1).trim() });
  }
  return lines;
}

function valuesOf(lines: readonly HeaderLine[], name: string): string[] {
  return lines.filter((line) => line.name === name).map((line) => line.value);
}

/** An address as it is compared: no spaces or angle brackets, lower case. */
export function normalizeAddress(value: unknown): string {
  if (typeof value !== "string") return "";
  return value.trim().replace(/^<(.*)>$/, "$1").trim().toLowerCase();
}

/**
 * The tab of an address of our own domain (`support`, `contact`), or null.
 * A sub-address (`support+tag@`) counts as the address itself.
 */
export function mailInbox(address: unknown): InquiryToAddress | null {
  const normalized = normalizeAddress(address);
  const at = normalized.lastIndexOf("@");
  if (at <= 0 || normalized.slice(at + 1) !== OWN_DOMAIN) return null;
  const local = normalized.slice(0, at).split("+")[0];
  return INBOXES.has(local) ? (local as InquiryToAddress) : null;
}

/** Everything in a header value that looks like an address, in order. */
export function headerAddresses(value: string | null | undefined): string[] {
  if (typeof value !== "string") return [];
  return value.match(/[^\s<>(),;:"[\]]+@[^\s<>(),;:"[\]]+/g) ?? [];
}

function domainOf(address: string): string {
  const at = address.lastIndexOf("@");
  return at < 0 ? "" : address.slice(at + 1).toLowerCase();
}

function localPartOf(address: string): string {
  const at = address.lastIndexOf("@");
  return (at < 0 ? address : address.slice(0, at)).toLowerCase();
}

function isOwnDomain(address: string): boolean {
  const domain = domainOf(address);
  return domain === OWN_DOMAIN || domain.endsWith("." + OWN_DOMAIN);
}

function firstToken(value: string | undefined): string {
  return typeof value === "string" ? value.split(";")[0].trim().toLowerCase() : "";
}

export type SkipReason =
  | "own-service"
  | "own-domain"
  | "bounce"
  | "auto-submitted"
  | "bulk";

/**
 * Why a mail is not an inquiry, or null when it is. Decided from the header
 * lines, the From addresses (the parsed From header, not the envelope) and
 * the top content type; the text is never read, so a reply that quotes one of
 * our mails (our address, our headers) is still an inquiry.
 *
 * - own-service: `X-Niarim-Origin` on a mail whose From is our own domain
 *   (the contact form's mail, already stored when it was sent; the
 *   moderation notices; the admin page's replies — all sent by Resend
 *   from support@ / contact@). The header alone proves nothing: anyone
 *   can add it, so an outside sender who adds it is still an inquiry
 *   instead of being silently dropped from the admin page.
 * - own-domain: From is our own domain or one of its subdomains.
 * - bounce: From is MAILER-DAEMON or postmaster, or the mail is a delivery
 *   report (multipart/report).
 * - auto-submitted: `Auto-Submitted` other than `no` among the sender's own
 *   header lines (those below the last `Received` line; all lines when there
 *   is none). A line a forwarding server adds is above it, and the value
 *   `auto-forwarded` is never a reason: forwarding is how the copy arrives.
 * - bulk: `Precedence: bulk|junk|list` or `List-Id` (mailing lists add these
 *   on the way, so any line counts).
 */
export function skipReason(input: {
  lines: readonly HeaderLine[];
  fromAddresses: readonly string[];
  contentType?: string;
}): SkipReason | null {
  const { lines } = input;
  const senders = input.fromAddresses.length
    ? [...input.fromAddresses]
    : valuesOf(lines, "from").flatMap(headerAddresses);
  if (
    senders.some(isOwnDomain) &&
    lines.some((line) => line.name === "x-niarim-origin")
  ) {
    return "own-service";
  }
  if (senders.some(isOwnDomain)) return "own-domain";
  if (senders.some((address) => ["mailer-daemon", "postmaster"].includes(localPartOf(address)))) {
    return "bounce";
  }

  let lastReceived = -1;
  lines.forEach((line, index) => {
    if (line.name === "received") lastReceived = index;
  });
  const senderLines = lines.slice(lastReceived + 1);
  for (const value of valuesOf(senderLines, "auto-submitted")) {
    const token = firstToken(value);
    if (token && token !== "no" && token !== "auto-forwarded") return "auto-submitted";
  }

  if (valuesOf(lines, "precedence").some((value) =>
    ["bulk", "junk", "list"].includes(firstToken(value)))) {
    return "bulk";
  }
  if (lines.some((line) => line.name === "list-id")) return "bulk";
  if (firstToken(input.contentType) === "multipart/report") return "bounce";
  return null;
}

export type RecipientSource = "x-original-to" | "delivered-to" | "to" | "cc";

/**
 * The address the mail was sent to (its admin tab), or null when no line
 * names support@ or contact@. Looks at X-Original-To, then Delivered-To
 * (from the top line down; both written by the receiving mail server, so a
 * mail that reached us by Bcc is found too), then To and then Cc. The copy
 * mailbox's own address is skipped wherever it appears.
 */
export function originalInbox(input: {
  lines: readonly HeaderLine[];
  to: readonly string[];
  cc: readonly string[];
  mailboxAddress?: string;
}): { inbox: InquiryToAddress; via: RecipientSource } | null {
  const own = normalizeAddress(input.mailboxAddress);
  const pick = (addresses: readonly string[]): InquiryToAddress | null => {
    for (const address of addresses) {
      if (own && normalizeAddress(address) === own) continue;
      const inbox = mailInbox(address);
      if (inbox) return inbox;
    }
    return null;
  };
  for (const name of ["x-original-to", "delivered-to"] as const) {
    const inbox = pick(valuesOf(input.lines, name).flatMap(headerAddresses));
    if (inbox) return { inbox, via: name };
  }
  for (const name of ["to", "cc"] as const) {
    const parsed = name === "to" ? input.to : input.cc;
    const addresses = parsed.length
      ? parsed
      : valuesOf(input.lines, name).flatMap(headerAddresses);
    const inbox = pick(addresses);
    if (inbox) return { inbox, via: name };
  }
  return null;
}

// ---- Sender authentication (SPF / DKIM / DMARC) ---------------------------

const AUTH_RESULTS: ReadonlySet<string> = new Set([
  "pass",
  "fail",
  "softfail",
  "neutral",
  "none",
  "temperror",
  "permerror",
]);

function authResult(value: string | undefined): MailAuthResult {
  const token = (value ?? "").toLowerCase();
  return AUTH_RESULTS.has(token) ? (token as MailAuthResult) : "unknown";
}

/** Same domain, or one a subdomain of the other (DMARC relaxed alignment). */
function alignedDomain(candidate: string, fromDomain: string): boolean {
  if (!candidate || !fromDomain) return false;
  return (
    candidate === fromDomain ||
    candidate.endsWith("." + fromDomain) ||
    fromDomain.endsWith("." + candidate)
  );
}

/**
 * The receiving server's SPF/DKIM/DMARC results for a mail, for the admin
 * page to warn about a possibly spoofed sender. Sakura (the MX for
 * miranima-studio.com) reports them in an `ARC-Authentication-Results`
 * header (authserv-id `*.sakura.ne.jp`); some setups use plain
 * `Authentication-Results`, so both are read.
 *
 * Only a result that cannot be the sender's own forgery is trusted:
 *
 * - the authserv-id must be `sakura.ne.jp` or a subdomain of it, and
 * - the header must sit above the last (bottom-most, earliest) `Received`
 *   line. Everything a sender writes into the message is below every
 *   `Received` line added in transit, while the receiving server's own
 *   headers are prepended above them. A forged `*.sakura.ne.jp` result
 *   added by the sender therefore never counts; when the genuine header
 *   cannot be told apart this way, the answer is "unknown", never a pass.
 * - of several such headers, the topmost (latest) one wins.
 *
 * `verdict` is "pass" only when DMARC passed (which already requires
 * alignment with the From domain) or an SPF/DKIM pass is aligned with the
 * From domain (`smtp.mailfrom` / `header.d`). A pass for some other
 * domain — the usual shape of a spoof sent through a real provider —
 * does not count. "fail" means the server reported a failure and nothing
 * aligned passed. Anything else is "unknown": the admin page must treat
 * the sender as unverified, which is also true of a pass for the person
 * (it proves the domain only).
 */
export function senderAuth(
  lines: readonly HeaderLine[],
  fromAddress: string,
): InquirySenderAuth {
  const unknown: InquirySenderAuth = {
    spf: "unknown",
    dkim: "unknown",
    dmarc: "unknown",
    verdict: "unknown",
  };
  let lastReceived = -1;
  lines.forEach((line, index) => {
    if (line.name === "received") lastReceived = index;
  });
  const header = lines.find((line, index) => {
    if (index >= lastReceived) return false;
    if (
      line.name !== "authentication-results" &&
      line.name !== "arc-authentication-results"
    ) {
      return false;
    }
    // ARC form: "i=1; account.sakura.ne.jp; spf=pass …".
    // Plain form: "account.sakura.ne.jp; spf=pass …".
    const authserv = line.value
      .split(";")
      .map((part) => part.trim().toLowerCase())
      .find((part) => part && !part.includes("="));
    return (
      authserv === "sakura.ne.jp" ||
      (authserv?.endsWith(".sakura.ne.jp") ?? false)
    );
  });
  if (!header) return unknown;

  // Drop "(comment)" parts, then read "method=result key=value" clauses.
  const clauses = header.value.replace(/\([^)]*\)/g, " ").split(";");
  const results = new Map<string, { result: MailAuthResult; props: Map<string, string> }>();
  for (const clause of clauses) {
    const tokens = clause.trim().split(/\s+/).filter(Boolean);
    const head = /^([a-z]+)=([a-z]+)$/.exec(tokens[0] ?? "");
    if (!head || !["spf", "dkim", "dmarc"].includes(head[1])) continue;
    if (results.has(head[1])) continue;
    const props = new Map<string, string>();
    for (const token of tokens.slice(1)) {
      const eq = token.indexOf("=");
      if (eq > 0) props.set(token.slice(0, eq).toLowerCase(), token.slice(eq + 1).toLowerCase());
    }
    results.set(head[1], { result: authResult(head[2]), props });
  }
  if (results.size === 0) return unknown;

  const spf = results.get("spf")?.result ?? "unknown";
  const dkim = results.get("dkim")?.result ?? "unknown";
  const dmarc = results.get("dmarc")?.result ?? "unknown";
  const fromDomain = domainOf(normalizeAddress(fromAddress));
  const spfAligned =
    spf === "pass" &&
    alignedDomain(
      domainOf(results.get("spf")?.props.get("smtp.mailfrom") ?? "") ||
        (results.get("spf")?.props.get("smtp.mailfrom") ?? ""),
      fromDomain,
    );
  const dkimAligned =
    dkim === "pass" &&
    alignedDomain(results.get("dkim")?.props.get("header.d") ?? "", fromDomain);
  const verdict =
    dmarc === "pass" || spfAligned || dkimAligned
      ? "pass"
      : dmarc === "fail" ||
          ((spf === "fail" || spf === "softfail") && dkim !== "pass") ||
          (dkim === "fail" && spf !== "pass")
        ? "fail"
        : "unknown";
  return { spf, dkim, dmarc, verdict };
}

// ---- BODYSTRUCTURE -------------------------------------------------------

/** A body part as the IMAP client describes it (imapflow's shape). */
export interface MailStructure {
  part?: string;
  type?: string;
  parameters?: Record<string, string>;
  id?: string;
  encoding?: string;
  size?: number;
  disposition?: string;
  dispositionParameters?: Record<string, string>;
  childNodes?: MailStructure[];
}

/** A text part to download: its IMAP part number and encoded size. */
export interface TextPartRef {
  part: string;
  size: number;
}

export interface MailPlan {
  /** Inline text/plain parts, in order (at most a few). */
  textParts: TextPartRef[];
  /** Inline text/html parts, used only when there is no plain text. */
  htmlParts: TextPartRef[];
  attachments: InquiryAttachment[];
  /** The top content type (`multipart/report` is a delivery report). */
  contentType: string;
  /** More than MAX_ATTACHMENTS attachments, or more text parts than read. */
  truncated: boolean;
}

/**
 * The decoded size of a part from its encoded size: base64 has a line break
 * every 76 characters and 4 characters for every 3 bytes. Other encodings
 * are counted as they are.
 */
export function decodedSize(size: number | undefined, encoding: string | undefined): number {
  const encoded = typeof size === "number" && Number.isFinite(size) && size > 0
    ? Math.floor(size)
    : 0;
  if ((encoding ?? "").toLowerCase() !== "base64") return encoded;
  const lineBreaks = 2 * Math.ceil(encoded / 78);
  return Math.max(0, Math.floor(((encoded - lineBreaks) * 3) / 4));
}

/**
 * Which parts of a mail are its text and which are attachments, from the
 * BODYSTRUCTURE alone. A part is text when it is text/plain or text/html,
 * not marked as an attachment and has no file name. A part with a
 * Content-ID that is not an attachment is a picture inside the HTML and is
 * left out, like the mail apps show it. An attached mail (message/rfc822)
 * is one attachment; its own parts are not looked into.
 */
export function planMail(structure: MailStructure): MailPlan {
  const textParts: TextPartRef[] = [];
  const htmlParts: TextPartRef[] = [];
  const attachments: InquiryAttachment[] = [];
  let truncated = false;
  let attachmentCount = 0;

  const walk = (node: MailStructure, part: string) => {
    const type = (node.type ?? "").toLowerCase();
    if (type.startsWith("multipart/") && Array.isArray(node.childNodes)) {
      node.childNodes.forEach((child, index) =>
        walk(child, child.part ?? (part ? `${part}.${index + 1}` : String(index + 1))));
      return;
    }
    const disposition = (node.disposition ?? "").toLowerCase();
    const filename = node.dispositionParameters?.filename ?? node.parameters?.name;
    const inline = disposition !== "attachment" && !filename;
    const isMessage = type === "message/rfc822" || type === "message/global";
    if (inline && !isMessage && (type === "text/plain" || type === "text/html")) {
      const parts = type === "text/plain" ? textParts : htmlParts;
      if (parts.length < MAX_TEXT_PARTS) {
        parts.push({ part: node.part ?? part ?? "1", size: Math.max(0, node.size ?? 0) });
      } else if (type === "text/plain") {
        truncated = true;
      }
      return;
    }
    if (disposition !== "attachment" && node.id && !isMessage) return;
    attachmentCount += 1;
    if (attachments.length >= MAX_ATTACHMENTS) {
      truncated = true;
      return;
    }
    attachments.push({
      name: sanitizeFilename(filename) || `attachment-${attachmentCount}`,
      type: type && type.length <= ATTACHMENT_TYPE_MAX_LENGTH ? type : "application/octet-stream",
      size: decodedSize(node.size, node.encoding),
    });
  };

  // A message that is not multipart is part 1 (IMAP numbers it so).
  walk(structure, structure.part ?? "");
  if (!(structure.type ?? "").toLowerCase().startsWith("multipart/")) {
    for (const ref of [...textParts, ...htmlParts]) ref.part = structure.part ?? "1";
  }
  return {
    textParts,
    htmlParts,
    attachments,
    contentType: (structure.type ?? "").toLowerCase(),
    truncated,
  };
}

// ---- The inquiry ----------------------------------------------------------

export interface MailAddress {
  name?: string;
  address?: string;
}

export interface MailEnvelope {
  subject?: string;
  messageId?: string;
  from?: MailAddress[];
  to?: MailAddress[];
  cc?: MailAddress[];
}

/**
 * The inquiry of a mail and the key that makes it one row (its Message-ID
 * without the angle brackets, the same key `POST /inquiries` uses), or null
 * when the sender's address cannot be read (`skipped:invalid-sender`).
 *
 * `body` is the downloaded text (plain text, or HTML when `bodyIsHtml`), and
 * `bodyCut` is true when it was longer than what was read. Stored: the
 * address, the sender's name and address, the subject, the text, the
 * attachments' names, types and sizes, and the time it was received.
 */
export function buildInquiry(input: {
  envelope: MailEnvelope;
  plan: MailPlan;
  body: string;
  bodyIsHtml: boolean;
  bodyCut: boolean;
  toAddress: InquiryToAddress;
  receivedAt: string;
  /** The receiving server's SPF/DKIM/DMARC results ([senderAuth]). */
  senderAuth?: InquirySenderAuth;
}): { inquiry: NewInquiry; messageId?: string } | null {
  let truncated = input.plan.truncated || input.bodyCut;
  const sender = (input.envelope.from ?? []).find((entry) => isValidEmail(entry.address?.trim()));
  const email = sender?.address?.trim() ?? "";
  if (!isValidEmail(email)) return null;

  const name = clip(singleLine(sender?.name ?? ""), NAME_MAX_LENGTH);
  const subject = clip(singleLine(input.envelope.subject ?? ""), SUBJECT_MAX_LENGTH);
  if (subject.cut) truncated = true;

  const text = input.bodyIsHtml ? htmlToText(input.body) : input.body;
  const message = clipMessage(cleanBody(text));
  if (message.cut) truncated = true;

  const messageId = normalizedMessageId(input.envelope.messageId);
  return {
    inquiry: {
      source: "mail",
      toAddress: input.toAddress,
      name: name.text,
      email,
      subject: subject.text,
      message: message.text,
      attachments: input.plan.attachments,
      receivedAt: input.receivedAt,
      ...(input.senderAuth ? { senderAuth: input.senderAuth } : {}),
      ...(truncated ? { truncated: true as const } : {}),
    },
    ...(messageId ? { messageId } : {}),
  };
}

function isValidEmail(value: string | undefined): value is string {
  return typeof value === "string" && value.length <= EMAIL_MAX_LENGTH && EMAIL_RE.test(value);
}

/** The Message-ID without its angle brackets, or "" when unusable. */
export function normalizedMessageId(value: unknown): string {
  if (typeof value !== "string") return "";
  const id = value.trim().replace(/^<(.*)>$/s, "$1").trim();
  if (!id || id.length > MESSAGE_ID_MAX_LENGTH || /[\u0000-\u001f\u007f]/.test(id)) return "";
  return id;
}

function singleLine(value: string): string {
  return String(value).replace(LINE_CONTROL_CHARACTERS, " ").replace(/\s+/g, " ").trim();
}

/** Cuts to a length in UTF-16 units (how the backend counts) and adds "…". */
function clip(text: string, maxLength: number): { text: string; cut: boolean } {
  if (text.length <= maxLength) return { text, cut: false };
  return { text: cutAtCodePoint(text, maxLength - 1).trimEnd() + "…", cut: true };
}

function cutAtCodePoint(text: string, length: number): string {
  let end = Math.max(0, length);
  const code = text.charCodeAt(end - 1);
  // Do not end on the first half of a surrogate pair.
  if (code >= 0xd800 && code <= 0xdbff) end -= 1;
  return text.slice(0, end);
}

function cleanBody(text: string): string {
  return String(text)
    .replace(/\r\n?/g, "\n")
    .replace(CONTROL_CHARACTERS, "")
    .replace(/[ \t]+\n/g, "\n")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}

/** The message within the length limit, with a mark at the end when cut. */
function clipMessage(text: string): { text: string; cut: boolean } {
  if (text.length <= MESSAGE_MAX_LENGTH) return { text, cut: false };
  const room = MESSAGE_MAX_LENGTH - TRUNCATION_MARK.length;
  return { text: cutAtCodePoint(text, room).trimEnd() + TRUNCATION_MARK, cut: true };
}

/** Drops any folder part and control characters; a long name keeps its end. */
export function sanitizeFilename(name: unknown): string {
  if (typeof name !== "string") return "";
  const base = name.split(/[\\/]/).pop() || "";
  const cleaned = base.replace(FILENAME_UNSAFE, "").trim();
  if (cleaned.length <= ATTACHMENT_NAME_MAX_LENGTH) return cleaned;
  let tail = cleaned.slice(-ATTACHMENT_NAME_MAX_LENGTH);
  const code = tail.charCodeAt(0);
  if (code >= 0xdc00 && code <= 0xdfff) tail = tail.slice(1);
  return tail.trim();
}

const NAMED_ENTITIES: Record<string, string> = {
  amp: "&",
  lt: "<",
  gt: ">",
  quot: "\"",
  apos: "'",
  nbsp: " ",
  copy: "©",
  reg: "®",
  hellip: "…",
  mdash: "—",
  ndash: "–",
  yen: "¥",
  laquo: "«",
  raquo: "»",
  middot: "·",
  bull: "•",
};

function decodeEntities(text: string): string {
  return text.replace(/&(#x[0-9a-f]{1,6}|#[0-9]{1,7}|[a-z]{2,8});/gi, (all, body: string) => {
    if (body[0] === "#") {
      const code = body[1] === "x" || body[1] === "X"
        ? Number.parseInt(body.slice(2), 16)
        : Number.parseInt(body.slice(1), 10);
      if (!Number.isFinite(code) || code <= 0 || code > 0x10ffff) return all;
      if (code >= 0xd800 && code <= 0xdfff) return all;
      return String.fromCodePoint(code);
    }
    return NAMED_ENTITIES[body.toLowerCase()] ?? all;
  });
}

/**
 * The text of an HTML-only mail: tags removed, paragraphs and line breaks
 * kept as line breaks. Nothing is shown as HTML, so the look is not kept.
 */
export function htmlToText(html: string): string {
  const text = String(html)
    .replace(/<!--[\s\S]*?-->/g, "")
    .replace(/<(script|style|head|title|template)\b[^>]*>[\s\S]*?<\/\1\s*>/gi, "")
    .replace(/<br\b[^>]*>/gi, "\n")
    .replace(/<li\b[^>]*>/gi, "\n- ")
    .replace(
      /<\/?(p|div|tr|table|ul|ol|h[1-6]|blockquote|pre|section|article|header|footer|hr)\b[^>]*>/gi,
      "\n",
    )
    .replace(/<(td|th)\b[^>]*>/gi, " ")
    .replace(/<[^>]*>/g, "");
  return decodeEntities(text)
    .replace(/ /g, " ")
    .split("\n")
    .map((line) => line.replace(/[ \t\f\v]+/g, " ").trim())
    .join("\n")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}

/**
 * A name of an error that may go into the logs: an error code or class name
 * only (the message can hold addresses or the server's own words).
 */
export function errorName(error: unknown): string {
  const record = error && typeof error === "object" ? error as Record<string, unknown> : {};
  const code = typeof record.code === "string" ? record.code : "";
  if (/^[A-Za-z][A-Za-z0-9_]{1,40}$/.test(code)) return code;
  const name = typeof record.name === "string" ? record.name : "";
  return /^[A-Za-z][A-Za-z0-9_]{0,40}$/.test(name) ? name : "UnknownError";
}
