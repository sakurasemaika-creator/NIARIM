import { createHash, randomUUID } from "node:crypto";
import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { PutCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import type {
  InquiryAttachment,
  InquiryItem,
  InquirySenderAuth,
  InquirySource,
  InquiryStatus,
  InquiryToAddress,
} from "./types";
import { TABLE_ITEM_TYPE } from "./types";

/**
 * How an inquiry row is written. Two writers share it: `POST /inquiries`
 * (the contact form, src/api/routes/inquiries.ts) and the mailbox poller
 * (mail sent to support@ and contact@, src/batch/inquiryMailPoll.ts), so
 * both store the same fields with the same id and retention.
 */

/** What a writer hands over: the row without its keys, status and dates. */
export interface NewInquiry {
  name: string;
  email: string;
  /** The form's inquiry type. Mail has none. */
  kind?: string;
  subject: string;
  message: string;
  attachments: InquiryAttachment[];
  source: InquirySource;
  toAddress: InquiryToAddress;
  receivedAt: string;
  /** Mail only, and only when the copy is shorter than the mail. */
  truncated?: true;
  /**
   * Mail only: the receiving server's SPF/DKIM/DMARC results. Only the
   * mailbox poller sets this; `POST /inquiries` does not accept it.
   */
  senderAuth?: InquirySenderAuth;
}

/**
 * The id of a mail's inquiry: a UUID (version 8) made from the address it
 * was sent to and a key of the mail (its Message-ID), so a mail stored
 * twice (a retry, or two copies of it) is one row, while one mail sent to
 * both support@ and contact@ is one inquiry in each. The key itself is not
 * stored.
 */
export function mailInquiryId(toAddress: InquiryToAddress, messageId: string): string {
  const hex = createHash("sha256")
    .update(`niarim-mail-inquiry\n${toAddress}\n${messageId}`, "utf8")
    .digest("hex")
    .slice(0, 32)
    .split("");
  hex[12] = "8";
  hex[16] = ((Number.parseInt(hex[16], 16) & 0x3) | 0x8).toString(16);
  const h = hex.join("");
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
}

/**
 * How long the backend keeps an inquiry: one year after it was received,
 * then DynamoDB's TTL deletes the row (TTL deletions use no write capacity).
 * The message itself is also in the support@ or contact@ mailbox, and
 * deleting this copy does not touch the mailbox.
 */
export const INQUIRY_RETENTION_DAYS = 365;

/**
 * The TTL (epoch seconds) of an inquiry received at [receivedAt]. A time in
 * the future counts from now, so a wrong clock cannot keep a row longer.
 */
export function inquiryDeleteAtEpochSeconds(receivedAt: string, nowMs = Date.now()): number {
  const received = Math.min(Date.parse(receivedAt), nowMs);
  return Math.floor(received / 1000) + INQUIRY_RETENTION_DAYS * 24 * 60 * 60;
}

/** GSI7 partition of the inquiries with this status. */
export function inquiryStatusPartition(status: InquiryStatus): string {
  return `INQUIRY_STATUS#${status}`;
}

/** The row [putInquiry] writes. */
export function newInquiryItem(
  inquiry: NewInquiry,
  id: string,
  nowMs = Date.now(),
): InquiryItem {
  return {
    itemType: TABLE_ITEM_TYPE.Inquiry,
    ...Keys.inquiry(id),
    id,
    ...inquiry,
    status: "open",
    createdAt: new Date(nowMs).toISOString(),
    gsi7pk: inquiryStatusPartition("open"),
    gsi7sk: inquiry.receivedAt,
    ttl: inquiryDeleteAtEpochSeconds(inquiry.receivedAt, nowMs),
  };
}

/**
 * Writes one inquiry. With a [dedupKey] (a mail's Message-ID) the id comes
 * from the address and the key, and a conditional put
 * (`attribute_not_exists(pk)`) writes it once: a second copy of the same
 * mail stops at the condition and comes back as `duplicate` (the earlier
 * row stays as it is, even when resolved; nothing is read). Without one the
 * id is random. Other errors (throttling among them) are thrown.
 */
export async function putInquiry(
  inquiry: NewInquiry,
  dedupKey?: string,
  nowMs = Date.now(),
): Promise<{ id: string; duplicate: boolean }> {
  const id = dedupKey ? mailInquiryId(inquiry.toAddress, dedupKey) : randomUUID();
  try {
    await ddb.send(new PutCommand({
      TableName: tableName(),
      Item: newInquiryItem(inquiry, id, nowMs),
      ConditionExpression: "attribute_not_exists(pk)",
    }));
  } catch (error) {
    if (dedupKey && error instanceof ConditionalCheckFailedException) {
      return { id, duplicate: true };
    }
    throw error;
  }
  return { id, duplicate: false };
}
