import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { DeleteCommand, PutCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import type { Readable } from "node:stream";
import { ImapFlow } from "imapflow";
import { ddb, Keys, tableName } from "../lib/dynamo";
import { newInquiryItem, putInquiry } from "../lib/inquiryRecord";
import type { NewInquiry } from "../lib/inquiryRecord";
import {
  buildInquiry,
  errorName,
  originalInbox,
  parseHeaderLines,
  planMail,
  senderAuth,
  skipReason,
} from "../lib/mailInquiry";
import type { MailEnvelope, MailPlan, MailStructure, TextPartRef } from "../lib/mailInquiry";
import { readSecureParameter } from "../lib/ssmParameters";
import { TABLE_ITEM_TYPE } from "../lib/types";
import type { InquiryToAddress } from "../lib/types";

/**
 * Mail to support@ and contact@ → the admin page's inquiries.
 *
 * The mail server (Sakura) keeps every mail in the support@ and contact@
 * mailboxes and forwards a copy to one copy mailbox. Every five minutes this
 * job reads that copy mailbox over IMAP (TLS), stores each mail as an
 * inquiry (`source: "mail"`, the same row as `POST /inquiries` writes) and
 * deletes the copy. The originals stay in support@ and contact@.
 *
 * - The host, user and password come from SSM (parameter names in the
 *   environment). A missing one logs `not-configured` and ends the run.
 * - Runs never overlap: a lease item in the table (BATCHSTATE#INQUIRY_MAIL_POLL)
 *   is taken with a conditional put; a run that finds it taken ends.
 * - At most MAX_MESSAGES_PER_RUN mails and about WRITE_BUDGET_WCU write units
 *   per run (the status index GSI7 has 1 WCU); the rest waits for the next run.
 * - Only the header block, the BODYSTRUCTURE and the text parts are read
 *   (at most MAX_TEXT_BYTES); attachments' content never leaves the server.
 * - A copy is deleted once stored, already stored (the same Message-ID and
 *   address), or not an inquiry (own mail, bounces, automatic mail, lists).
 *   On throttling or a lost connection it stays and the next run retries.
 *   A mail that cannot be read three runs in a row is deleted with a code.
 * - The logs hold codes and counts only: never an address, a subject, a
 *   text or a message number.
 */

export const MAX_MESSAGES_PER_RUN = 20;
/** The text parts read of one mail, in decoded bytes. */
export const MAX_TEXT_BYTES = 512 * 1024;
/** The write units one run may use (estimated from the rows' size). */
export const WRITE_BUDGET_WCU = 60;
/** A mail that could not be read this many runs is deleted. */
export const MAX_PARSE_ATTEMPTS = 3;
/** Stop taking new mail when less than this much time is left. */
const STOP_BEFORE_TIMEOUT_MS = 30_000;
/** How long a run holds the lease (the function's timeout is 2 minutes). */
const LEASE_MS = 4 * 60_000;
const ATTEMPT_TTL_SECONDS = 7 * 24 * 3600;
/** The SSM values are kept this long by a warm instance. */
const CONFIG_CACHE_MS = 15 * 60_000;
const THROTTLE_ERRORS = new Set([
  "ProvisionedThroughputExceededException",
  "ThrottlingException",
  "RequestLimitExceeded",
]);

export interface MailboxConfig {
  host: string;
  port: number;
  user: string;
  password: string;
}

/** One mail as the mailbox gives it (the parts this job reads). */
export interface MailboxMessage {
  uid: number;
  headers?: Uint8Array;
  envelope?: MailEnvelope;
  bodyStructure?: MailStructure;
  internalDate?: Date | string;
}

/** The copy mailbox (INBOX, selected). The real one is IMAP; tests fake it. */
export interface MailboxClient {
  /** The mailbox's UIDVALIDITY (UIDs are unique within it). */
  readonly uidValidity: string;
  /** The UIDs of the mails in the mailbox, oldest first. */
  listUids(): Promise<number[]>;
  /** The header block, envelope and structure of one mail; null when gone. */
  fetch(uid: number): Promise<MailboxMessage | null>;
  /**
   * One text part, its transfer encoding removed and its charset turned into
   * UTF-8, up to [maxBytes]; null when the part is gone.
   */
  download(uid: number, part: string, maxBytes: number): Promise<{ bytes: Buffer; cut: boolean } | null>;
  /** Deletes the mail (flag \Deleted and expunge). */
  remove(uid: number): Promise<void>;
  /** False once the connection is lost (then nothing more can be done). */
  usable(): boolean;
  close(): Promise<void>;
}

export type ConnectMailbox = (config: MailboxConfig) => Promise<MailboxClient>;

export interface PollContext {
  awsRequestId?: string;
  getRemainingTimeInMillis?: () => number;
}

type Counts = Record<string, number>;

function log(code: string, extra: Record<string, string> = {}) {
  console.log(JSON.stringify({ event: "inquiry-mail", code, ...extra }));
}

function isThrottle(error: unknown): boolean {
  return THROTTLE_ERRORS.has(errorName(error));
}

/** The host, with an optional ":port" (993, IMAP over TLS, when absent). */
export function parseHost(value: string): { host: string; port: number } | null {
  const match = /^([A-Za-z0-9.-]{1,253})(?::([0-9]{1,5}))?$/.exec(value.trim());
  if (!match) return null;
  const port = match[2] ? Number(match[2]) : 993;
  if (!Number.isInteger(port) || port < 1 || port > 65535) return null;
  return { host: match[1], port };
}

let configCache: { value: MailboxConfig | null | "invalid"; expiresAt: number } | undefined;

async function readConfig(nowMs: number): Promise<MailboxConfig | null | "invalid"> {
  if (configCache && configCache.expiresAt > nowMs) return configCache.value;
  const options = { foundTtlMs: CONFIG_CACHE_MS };
  const [host, user, password] = await Promise.all([
    readSecureParameter(process.env.INQUIRY_IMAP_HOST_PARAMETER, options),
    readSecureParameter(process.env.INQUIRY_IMAP_USER_PARAMETER, options),
    readSecureParameter(process.env.INQUIRY_IMAP_PASSWORD_PARAMETER, options),
  ]);
  let value: MailboxConfig | null | "invalid" = null;
  if (host && user && password) {
    const server = parseHost(host);
    value = server ? { ...server, user, password } : "invalid";
  }
  // A missing value is asked again on the next run (readSecureParameter
  // keeps it for a minute), so a parameter created later starts the job.
  configCache = { value, expiresAt: value ? nowMs + CONFIG_CACHE_MS : 0 };
  return value;
}

/** Test hook: forget the cached mailbox settings. */
export function clearInquiryMailConfigCache(): void {
  configCache = undefined;
}

async function takeLease(owner: string, nowMs: number): Promise<boolean> {
  try {
    await ddb.send(new PutCommand({
      TableName: tableName(),
      Item: {
        ...Keys.inquiryMailPollLock(),
        itemType: TABLE_ITEM_TYPE.BatchState,
        owner,
        leaseUntil: nowMs + LEASE_MS,
        ttl: Math.floor((nowMs + LEASE_MS) / 1000) + 24 * 3600,
      },
      ConditionExpression: "attribute_not_exists(pk) OR leaseUntil < :now",
      ExpressionAttributeValues: { ":now": nowMs },
    }));
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

async function releaseLease(owner: string): Promise<void> {
  try {
    await ddb.send(new DeleteCommand({
      TableName: tableName(),
      Key: Keys.inquiryMailPollLock(),
      ConditionExpression: "#owner = :owner",
      ExpressionAttributeNames: { "#owner": "owner" },
      ExpressionAttributeValues: { ":owner": owner },
    }));
  } catch (error) {
    // Taken over after the lease ran out, or the table is busy: the lease
    // ends by itself.
    if (!(error instanceof ConditionalCheckFailedException)) {
      log(`lease-release-failed:${errorName(error)}`);
    }
  }
}

/** Counts one failed read of a mail; returns how many runs failed so far. */
async function countFailedRead(uidValidity: string, uid: number, nowMs: number): Promise<number> {
  const result = await ddb.send(new UpdateCommand({
    TableName: tableName(),
    Key: Keys.inquiryMailAttempt(uidValidity, uid),
    UpdateExpression: "ADD attempts :one SET itemType = :type, #ttl = :ttl",
    ExpressionAttributeNames: { "#ttl": "ttl" },
    ExpressionAttributeValues: {
      ":one": 1,
      ":type": TABLE_ITEM_TYPE.BatchState,
      ":ttl": Math.floor(nowMs / 1000) + ATTEMPT_TTL_SECONDS,
    },
    ReturnValues: "ALL_NEW",
  }));
  const attempts = result?.Attributes?.attempts;
  return typeof attempts === "number" ? attempts : MAX_PARSE_ATTEMPTS;
}

/** A mail this run could not read (counted toward MAX_PARSE_ATTEMPTS). */
class UnreadableMail extends Error {
  constructor(readonly reason: string) {
    super(reason);
  }
}

/** Write units of a row, as DynamoDB counts them (1 KB each, rounded up). */
export function estimatedWriteUnits(inquiry: NewInquiry, nowMs: number): number {
  const item = newInquiryItem(inquiry, "00000000-0000-8000-8000-000000000000", nowMs);
  return Math.max(1, Math.ceil(Buffer.byteLength(JSON.stringify(item), "utf8") / 1024));
}

async function readText(
  mailbox: MailboxClient,
  uid: number,
  parts: readonly TextPartRef[],
): Promise<{ text: string; cut: boolean }> {
  const texts: string[] = [];
  let room = MAX_TEXT_BYTES;
  let cut = false;
  for (const ref of parts) {
    if (room <= 0) {
      cut = true;
      break;
    }
    const result = await mailbox.download(uid, ref.part, room);
    if (!result) continue;
    room -= result.bytes.length;
    let text = new TextDecoder("utf-8").decode(result.bytes);
    if (result.cut) {
      cut = true;
      // A character split at the cut decodes as U+FFFD.
      text = text.replace(/�$/, "");
    }
    texts.push(text);
  }
  return { text: texts.join("\n"), cut };
}

/**
 * What to do with one mail. Throws UnreadableMail when the mail itself is
 * the problem; any other error (the connection, DynamoDB) ends the run.
 */
async function handleMail(
  mailbox: MailboxClient,
  message: MailboxMessage,
  mailboxAddress: string,
): Promise<
  | { kind: "skip"; code: string }
  | {
      kind: "store";
      inquiry: NewInquiry;
      dedupKey: string;
      via: string;
    }
> {
  if (!message.headers || !message.bodyStructure || !message.envelope) {
    throw new UnreadableMail("no-structure");
  }
  const lines = parseHeaderLines(message.headers);
  let plan: MailPlan;
  try {
    plan = planMail(message.bodyStructure);
  } catch {
    throw new UnreadableMail("structure");
  }
  const addresses = (list: MailEnvelope["from"]) =>
    (list ?? []).map((entry) => entry.address ?? "").filter(Boolean);
  const reason = skipReason({
    lines,
    fromAddresses: addresses(message.envelope.from),
    contentType: plan.contentType,
  });
  if (reason) return { kind: "skip", code: `skipped:${reason}` };

  const found = originalInbox({
    lines,
    to: addresses(message.envelope.to),
    cc: addresses(message.envelope.cc),
    mailboxAddress,
  });
  const toAddress: InquiryToAddress = found?.inbox ?? "support";
  const via = found?.via ?? "fallback";

  const useHtml = plan.textParts.length === 0;
  const { text, cut } = await readText(mailbox, message.uid, useHtml ? plan.htmlParts : plan.textParts);
  const received = message.internalDate ? new Date(message.internalDate) : new Date();
  const built = buildInquiry({
    envelope: message.envelope,
    plan,
    body: text,
    bodyIsHtml: useHtml,
    bodyCut: cut,
    toAddress,
    receivedAt: Number.isFinite(received.getTime()) ? received.toISOString() : new Date().toISOString(),
    // The receiving server's SPF/DKIM/DMARC results, so the admin page
    // can warn when the sender may be spoofed. Never a reason to drop
    // the mail: a failed check is shown, the inquiry is still stored.
    senderAuth: senderAuth(lines, addresses(message.envelope.from)[0] ?? ""),
  });
  if (!built) return { kind: "skip", code: "skipped:invalid-sender" };
  return {
    kind: "store",
    inquiry: built.inquiry,
    // Without a Message-ID, the mailbox's own number keeps a retry (a copy
    // stored but not deleted) to one row.
    dedupKey: built.messageId ?? `imap-uid ${mailbox.uidValidity} ${message.uid}`,
    via,
  };
}

/**
 * The job. [connect] opens the copy mailbox (IMAP in production; a fake in
 * the tests). Never throws: every outcome is a log line.
 */
export function createInquiryMailHandler(connect: ConnectMailbox, clock: () => number = Date.now) {
  return async function handler(_event?: unknown, context: PollContext = {}): Promise<void> {
    const counts: Counts = {};
    const count = (code: string) => {
      counts[code] = (counts[code] ?? 0) + 1;
    };
    const summary = (code: string) =>
      console.log(JSON.stringify({ event: "inquiry-mail-poll", code, counts }));
    const timeLeft = () => context.getRemainingTimeInMillis?.() ?? Number.POSITIVE_INFINITY;

    let config: MailboxConfig | null | "invalid";
    try {
      config = await readConfig(clock());
    } catch (error) {
      summary(`config-failed:${errorName(error)}`);
      return;
    }
    if (config === null) return summary("not-configured");
    if (config === "invalid") return summary("config-invalid");

    const owner = context.awsRequestId ?? `run-${clock()}-${Math.random().toString(36).slice(2)}`;
    try {
      if (!(await takeLease(owner, clock()))) return summary("locked");
    } catch (error) {
      return summary(`lease-failed:${errorName(error)}`);
    }

    let mailbox: MailboxClient | undefined;
    let outcome = "done";
    try {
      try {
        mailbox = await connect(config);
      } catch (error) {
        const record = error as { authenticationFailed?: unknown } | undefined;
        outcome = record?.authenticationFailed === true
          ? "auth-failed"
          : `connect-failed:${errorName(error)}`;
        return;
      }
      const uids = await mailbox.listUids();
      counts.waiting = uids.length;
      let budget = WRITE_BUDGET_WCU;
      let written = 0;
      let handled = 0;
      for (const uid of uids) {
        if (handled >= MAX_MESSAGES_PER_RUN) {
          outcome = "run-cap";
          break;
        }
        if (timeLeft() < STOP_BEFORE_TIMEOUT_MS) {
          outcome = "time-up";
          break;
        }
        handled += 1;
        const message = await mailbox.fetch(uid);
        if (!message) {
          count("gone");
          continue;
        }
        let action: Awaited<ReturnType<typeof handleMail>>;
        try {
          action = await handleMail(mailbox, message, config.user);
        } catch (error) {
          if (!mailbox.usable()) throw error;
          const reason = error instanceof UnreadableMail ? error.reason : errorName(error);
          count("unreadable");
          const attempts = await countFailedRead(mailbox.uidValidity, uid, clock());
          if (attempts >= MAX_PARSE_ATTEMPTS) {
            await mailbox.remove(uid);
            log(`parse-failed-deleted:${reason}`);
            count("parse-failed-deleted");
          } else {
            log(`parse-failed:${reason}`);
          }
          continue;
        }
        if (action.kind === "skip") {
          await mailbox.remove(uid);
          log(action.code);
          count("skipped");
          count(action.code);
          continue;
        }
        const units = estimatedWriteUnits(action.inquiry, clock());
        if (written > 0 && units > budget) {
          outcome = "write-budget";
          break;
        }
        let duplicate: boolean;
        try {
          ({ duplicate } = await putInquiry(action.inquiry, action.dedupKey, clock()));
        } catch (error) {
          outcome = isThrottle(error) ? "throttled" : `store-failed:${errorName(error)}`;
          break;
        }
        budget -= units;
        written += 1;
        if (action.via === "fallback") log("toaddress-fallback", { toAddress: action.inquiry.toAddress });
        log(duplicate ? "duplicate" : "stored", { toAddress: action.inquiry.toAddress, via: action.via });
        count(duplicate ? "duplicate" : "stored");
        try {
          await mailbox.remove(uid);
        } catch (error) {
          // Stored but still in the mailbox: the next run finds it stored.
          log(`delete-failed:${errorName(error)}`);
          if (!mailbox.usable()) throw error;
        }
      }
    } catch (error) {
      outcome = isThrottle(error)
        ? "throttled"
        : mailbox && !mailbox.usable()
          ? `connection-lost:${errorName(error)}`
          : `failed:${errorName(error)}`;
    } finally {
      if (mailbox) {
        await mailbox.close().catch(() => {});
      }
      await releaseLease(owner);
      summary(outcome);
    }
  };
}

/** Reads a download stream into one buffer, stopping after [maxBytes]. */
async function readLimited(stream: Readable, maxBytes: number): Promise<{ bytes: Buffer; cut: boolean }> {
  const chunks: Buffer[] = [];
  let total = 0;
  let cut = false;
  try {
    for await (const chunk of stream) {
      const buffer = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk as Uint8Array);
      chunks.push(buffer);
      total += buffer.length;
      if (total > maxBytes) {
        cut = true;
        break;
      }
    }
  } finally {
    if (cut) stream.destroy();
  }
  const bytes = Buffer.concat(chunks);
  return { bytes: cut ? bytes.subarray(0, maxBytes) : bytes, cut };
}

/** The copy mailbox over IMAP with TLS (imapflow), INBOX selected. */
export const connectImap: ConnectMailbox = async (config) => {
  const client = new ImapFlow({
    host: config.host,
    port: config.port,
    // Implicit TLS only (993): never a plain connection that may or may
    // not be upgraded.
    secure: true,
    auth: { user: config.user, pass: config.password },
    logger: false,
    emitLogs: false,
    disableAutoIdle: true,
    connectionTimeout: 20_000,
    greetingTimeout: 15_000,
    socketTimeout: 30_000,
    tls: { rejectUnauthorized: true, minVersion: "TLSv1.2" },
  });
  // Without a listener an 'error' event ends the process.
  client.on("error", () => {});
  await client.connect();
  let lock: { release(): void } | undefined;
  try {
    lock = await client.getMailboxLock("INBOX");
  } catch (error) {
    client.close();
    throw error;
  }
  const mailbox = client.mailbox;
  const uidValidity = mailbox ? String(mailbox.uidValidity) : "0";
  return {
    uidValidity,
    async listUids() {
      const found = await client.search({ all: true }, { uid: true });
      return Array.isArray(found) ? [...found].sort((a, b) => a - b) : [];
    },
    async fetch(uid) {
      const message = await client.fetchOne(
        String(uid),
        { uid: true, envelope: true, bodyStructure: true, headers: true, internalDate: true },
        { uid: true },
      );
      if (!message) return null;
      return {
        uid: message.uid,
        headers: message.headers,
        envelope: message.envelope as MailEnvelope | undefined,
        bodyStructure: message.bodyStructure as MailStructure | undefined,
        internalDate: message.internalDate,
      };
    },
    async download(uid, part, maxBytes) {
      const result = await client.download(String(uid), part, { uid: true, maxBytes: maxBytes + 1 });
      if (!result.content) return null;
      return readLimited(result.content, maxBytes);
    },
    async remove(uid) {
      await client.messageDelete(String(uid), { uid: true });
    },
    usable: () => client.usable,
    async close() {
      lock?.release();
      try {
        await client.logout();
      } catch {
        client.close();
      }
    },
  };
};

export const handler = createInquiryMailHandler(connectImap);
