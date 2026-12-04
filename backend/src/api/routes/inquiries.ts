import { createHash, randomUUID, timingSafeEqual } from "node:crypto";
import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  GetCommand,
  PutCommand,
  QueryCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import { authenticateAdmin } from "../../lib/adminAuth";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import { moderationConfig } from "../../lib/moderation";
import { resendMailSender } from "../../lib/moderationNotify";
import { decodePageCursor, encodePageCursor } from "../../lib/pagination";
import { parseJsonObject } from "../../lib/request";
import {
  ApiError,
  badRequest,
  created,
  forbidden,
  notFound,
  ok,
} from "../../lib/response";
import { readSecureParameter } from "../../lib/ssmParameters";
import type {
  InquiryAttachment,
  InquiryItem,
  InquiryReply,
  InquirySource,
  InquiryStatus,
  InquiryToAddress,
} from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";
import { pageLimit } from "./admin";

/**
 * お問い合わせ管理 API（第2段階＋返信）。
 *
 * NIARIM-web の問い合わせハンドラーは Resend 送信の成功後に
 * `POST /inquiries` を呼んで取り込む（`source: "form"`）。support@・
 * contact@ に届いたメールは、NIARIM-web の Email Worker が写しを
 * 同じ口へ送る（`source: "mail"`。メールそのものはメールボックスにある）。
 * 管理画面は `/admin/inquiries` 以下から一覧・詳細・対応済み化を行う。返信は
 * `POST /admin/inquiries/{id}/reply` から Resend 経由で送り、送信に
 * 成功したものだけを問い合わせに記録して対応済みにする。
 *
 * 保存先は通報と同じシングルテーブル、新規パーティション `INQUIRY`
 *（`Keys.inquiry`）。一覧は通報の `listAdminReports` と同じ GSI7 の
 * 使い方だが、パーティション値は `INQUIRY_STATUS#{status}` とし、
 * 通報の `REPORT_STATUS#…` とは衝突しない。
 *
 * 取り込み認証は共有シークレット。既存の仕組みを調べたところ、
 * webhook 等の共有シークレットはなく、近いものは triage bot の
 * DynamoDB にハッシュ保存する bearer token と、SSM SecureString を
 * 使う管理者メール許可リストだった。NIARIM-web 側との契約どおり、
 * ここではSSM SecureString `/niarim/inquiry/ingest-secret` とヘッダ
 * `X-Inquiry-Secret` の一致で認証する。Lambda環境変数にはパラメーター名
 * だけを置き、値は既存の `readSecureParameter` で取得する。
 */

const INQUIRY_STATUSES: InquiryStatus[] = ["open", "resolved"];
const INQUIRY_SOURCES: InquirySource[] = ["form", "mail"];
const INQUIRY_TO_ADDRESSES: InquiryToAddress[] = ["support", "contact"];
/** 管理画面からの返信で送信元に選べるアドレス（Resend の送信ドメイン）。 */
const INQUIRY_REPLY_FROM_ADDRESSES = [
  "support@miranima-studio.com",
  "contact@miranima-studio.com",
] as const;
const MAX_REPLY_TEXT = 10000;
const INQUIRY_ID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const MAX_ATTACHMENTS = 10;
const MAX_ATTACHMENT_SIZE = 100 * 1024 * 1024;
/** RFC 5322's line limit; a Message-ID is one header line. */
const MAX_MESSAGE_ID = 998;
const CONTROL_CHARACTERS = /[\u0000-\u001f\u007f]/;
/**
 * How many GSI7 pages one list call reads at most while it looks for
 * `limit` inquiries that match the source and address filters.
 */
const MAX_LIST_READS = 5;

function headerValue(event: APIGatewayProxyEventV2, name: string): string | undefined {
  for (const [key, value] of Object.entries(event.headers ?? {})) {
    if (key.toLowerCase() === name && typeof value === "string") return value;
  }
  return undefined;
}

/** 共有シークレット認証。未設定なら機能自体が無効（403）。 */
async function authenticateIngest(event: APIGatewayProxyEventV2): Promise<void> {
  const secret = await readSecureParameter(
    process.env.INQUIRY_INGEST_SECRET_PARAMETER,
  );
  if (!secret) {
    forbidden("問い合わせの取り込みは設定されていません", "INQUIRY_INGEST_DISABLED");
  }
  const presented = headerValue(event, "x-inquiry-secret") ?? "";
  const expected = Buffer.from(secret, "utf8");
  const actual = Buffer.from(presented, "utf8");
  if (actual.length !== expected.length || !timingSafeEqual(actual, expected)) {
    forbidden("共有シークレットが一致しません", "INQUIRY_INGEST_FORBIDDEN");
  }
}

function requiredString(
  body: Record<string, unknown>,
  field: string,
  maxLength: number,
): string {
  const value = body[field];
  if (typeof value !== "string" || !value.trim()) {
    badRequest(`${field}は必須です`, `INVALID_${field.toUpperCase()}`);
  }
  const trimmed = value.trim();
  if (trimmed.length > maxLength) {
    badRequest(`${field}は${maxLength}文字以内で指定してください`, `INVALID_${field.toUpperCase()}`);
  }
  return trimmed;
}

/** Like requiredString, but an absent or blank value is "". */
function optionalString(
  body: Record<string, unknown>,
  field: string,
  maxLength: number,
): string {
  const value = body[field];
  if (value === undefined || value === null) return "";
  if (typeof value !== "string") {
    badRequest(`${field}は文字列で指定してください`, `INVALID_${field.toUpperCase()}`);
  }
  const trimmed = value.trim();
  if (trimmed.length > maxLength) {
    badRequest(`${field}は${maxLength}文字以内で指定してください`, `INVALID_${field.toUpperCase()}`);
  }
  return trimmed;
}

function parseAttachments(body: Record<string, unknown>): InquiryAttachment[] {
  if (body.attachments === undefined) return [];
  if (!Array.isArray(body.attachments)) {
    badRequest("attachmentsは配列で指定してください", "INVALID_ATTACHMENTS");
  }
  if (body.attachments.length > MAX_ATTACHMENTS) {
    badRequest(`attachmentsは${MAX_ATTACHMENTS}件以内で指定してください`, "INVALID_ATTACHMENTS");
  }
  return body.attachments.map((raw, index) => {
    if (raw === null || typeof raw !== "object" || Array.isArray(raw)) {
      badRequest(`attachments[${index}]の形式が不正です`, "INVALID_ATTACHMENTS");
    }
    const item = raw as Record<string, unknown>;
    if (typeof item.name !== "string" || !item.name.trim() || item.name.trim().length > 255) {
      badRequest(`attachments[${index}].nameは1〜255文字で指定してください`, "INVALID_ATTACHMENTS");
    }
    if (typeof item.type !== "string" || item.type.length > 128) {
      badRequest(`attachments[${index}].typeは128文字以内で指定してください`, "INVALID_ATTACHMENTS");
    }
    if (typeof item.size !== "number" || !Number.isInteger(item.size) ||
        item.size < 0 || item.size > MAX_ATTACHMENT_SIZE) {
      badRequest(`attachments[${index}].sizeは0〜${MAX_ATTACHMENT_SIZE}の整数で指定してください`,
        "INVALID_ATTACHMENTS");
    }
    return { name: item.name.trim(), type: item.type, size: item.size };
  });
}

interface IngestBody {
  name: string;
  email: string;
  kind?: string;
  subject: string;
  message: string;
  attachments: InquiryAttachment[];
  source: InquirySource;
  toAddress: InquiryToAddress;
  receivedAt: string;
  /** Mail only: the Message-ID, used for the id and not stored. */
  messageId?: string;
  /** Mail only: stored only when true. */
  truncated?: true;
}

/** The Message-ID without its angle brackets, or undefined when absent. */
function parseMessageId(body: Record<string, unknown>): string | undefined {
  if (body.messageId === undefined || body.messageId === null) return undefined;
  if (typeof body.messageId !== "string") {
    badRequest("messageIdは文字列で指定してください", "INVALID_MESSAGE_ID");
  }
  const value = body.messageId.trim().replace(/^<(.*)>$/s, "$1").trim();
  if (!value) return undefined;
  if (value.length > MAX_MESSAGE_ID || CONTROL_CHARACTERS.test(value)) {
    badRequest(`messageIdは制御文字を含まない${MAX_MESSAGE_ID}文字以内で指定してください`,
      "INVALID_MESSAGE_ID");
  }
  return value;
}

function parseIngestBody(raw: string | undefined): IngestBody {
  const body = parseJsonObject(raw);
  const email = requiredString(body, "email", 254);
  if (!EMAIL.test(email)) badRequest("emailの形式が不正です", "INVALID_EMAIL");

  let source: InquirySource = "form";
  if (body.source !== undefined) {
    if (typeof body.source !== "string" ||
        !(INQUIRY_SOURCES as string[]).includes(body.source)) {
      badRequest("sourceはformかmailです", "INVALID_SOURCE");
    }
    source = body.source as InquirySource;
  }
  // A form always has a name, a type, a subject and a message. A mail's
  // subject and text are whatever the mail had (possibly none), and a mail
  // has no type.
  const mail = source === "mail";
  const name = mail ? optionalString(body, "name", 200) : requiredString(body, "name", 200);
  const kind = mail ? optionalString(body, "kind", 100) : requiredString(body, "kind", 100);
  const subject = mail
    ? optionalString(body, "subject", 500)
    : requiredString(body, "subject", 500);
  const message = mail
    ? optionalString(body, "message", 10000)
    : requiredString(body, "message", 10000);
  let messageId: string | undefined;
  let truncated: true | undefined;
  if (mail) {
    messageId = parseMessageId(body);
    if (body.truncated !== undefined && typeof body.truncated !== "boolean") {
      badRequest("truncatedは真偽値で指定してください", "INVALID_TRUNCATED");
    }
    if (body.truncated === true) truncated = true;
  } else if (body.messageId !== undefined || body.truncated !== undefined) {
    badRequest("messageId・truncatedはメールの取り込みだけで指定できます", "INVALID_SOURCE");
  }
  let toAddress: InquiryToAddress = "support";
  if (body.toAddress !== undefined) {
    if (typeof body.toAddress !== "string" ||
        !(INQUIRY_TO_ADDRESSES as string[]).includes(body.toAddress)) {
      badRequest("toAddressはsupportかcontactです", "INVALID_TO_ADDRESS");
    }
    toAddress = body.toAddress as InquiryToAddress;
  }
  let receivedAt = new Date().toISOString();
  if (body.receivedAt !== undefined) {
    if (typeof body.receivedAt !== "string" ||
        !Number.isFinite(Date.parse(body.receivedAt))) {
      badRequest("receivedAtはISO 8601の日付で指定してください", "INVALID_RECEIVED_AT");
    }
    receivedAt = new Date(body.receivedAt).toISOString();
  }
  return {
    name, email, ...(kind ? { kind } : {}), subject, message,
    attachments: parseAttachments(body), source, toAddress, receivedAt,
    ...(messageId ? { messageId } : {}),
    ...(truncated ? { truncated } : {}),
  };
}

/**
 * The id of a mail's inquiry: a UUID (version 8) made from the address it
 * was sent to and its Message-ID, so a mail delivered twice (a retry, or
 * both directly and as a forwarded copy) is stored once, while one mail
 * sent to both support@ and contact@ is one inquiry in each. The
 * Message-ID itself is not stored.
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
 * The same message also reaches the support mailbox through Resend before
 * it is stored here, and deleting this copy does not touch the mailbox.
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

/**
 * Past its deletion time. DynamoDB deletes expired rows within a few days,
 * not at the second, so the admin API stops showing them at the time itself.
 */
function inquiryExpired(item: InquiryItem, nowMs = Date.now()): boolean {
  return typeof item.ttl === "number" && item.ttl * 1000 <= nowMs;
}

function inquiryView(item: InquiryItem) {
  return {
    id: item.id,
    name: item.name,
    email: item.email,
    kind: item.kind ?? null,
    subject: item.subject,
    message: item.message,
    attachments: item.attachments,
    source: item.source,
    toAddress: item.toAddress,
    status: item.status,
    receivedAt: item.receivedAt,
    createdAt: item.createdAt,
    resolvedAt: item.resolvedAt ?? null,
    resolvedBy: item.resolvedBy ?? null,
    truncated: item.truncated === true,
    deleteAt: typeof item.ttl === "number" ? new Date(item.ttl * 1000).toISOString() : null,
    replies: item.replies ?? [],
  };
}

function gsi7pk(status: InquiryStatus): string {
  return `INQUIRY_STATUS#${status}`;
}

function inquiryIdParam(raw: string): string {
  if (!INQUIRY_ID.test(raw)) notFound("お問い合わせが見つかりません");
  return raw;
}

async function getInquiryOr404(id: string): Promise<InquiryItem> {
  const result = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.inquiry(id), ConsistentRead: true,
  }));
  const item = result?.Item as InquiryItem | undefined;
  if (!item || item.itemType !== TABLE_ITEM_TYPE.Inquiry || inquiryExpired(item)) {
    notFound("お問い合わせが見つかりません");
  }
  return item;
}

/**
 * POST /inquiries — NIARIM-web からの取り込み用。フォームは Resend 送信の
 * 成功後に、メールは Email Worker が写しを作って呼ぶ。
 * 認証は共有シークレット（`X-Inquiry-Secret` ヘッダとSSM SecureString）。
 * 添付はファイル本体ではなく名前・種類・サイズのみ保存する。
 *
 * メールに Message-ID があれば、宛先と Message-ID から id を作り、
 * 条件付きの Put（`attribute_not_exists(pk)`）で一度だけ書く。同じメールが
 * もう一度届くと条件で止まり、200 `{ id, duplicate: true }` を返す
 *（前の行は対応済みでもそのまま。読み取りはしない）。
 */
export async function ingestInquiry(event: APIGatewayProxyEventV2) {
  await authenticateIngest(event);
  const { messageId, ...body } = parseIngestBody(event.body);
  const id = messageId ? mailInquiryId(body.toAddress, messageId) : randomUUID();
  const now = new Date().toISOString();
  const item: InquiryItem = {
    itemType: TABLE_ITEM_TYPE.Inquiry,
    ...Keys.inquiry(id),
    id,
    ...body,
    status: "open",
    createdAt: now,
    gsi7pk: gsi7pk("open"),
    gsi7sk: body.receivedAt,
    ttl: inquiryDeleteAtEpochSeconds(body.receivedAt),
  };
  try {
    await ddb.send(new PutCommand({
      TableName: tableName(),
      Item: item,
      ConditionExpression: "attribute_not_exists(pk)",
    }));
  } catch (error) {
    if (messageId && error instanceof ConditionalCheckFailedException) {
      return ok({ id, duplicate: true });
    }
    throw error;
  }
  return created({ id });
}

/**
 * GET /admin/inquiries?status=open|resolved|all&source=form|mail|all
 * &toAddress=support|contact|all&order=newest|oldest&limit=&cursor=
 * 管理画面用。`status=all` は open と resolved の両パーティションを
 * 引いて受信日時順に並べるため、カーソルによるページングは単一
 * status のときだけ有効で、all のとき nextCursor は null になる。
 *
 * source / toAddress の絞り込みは取得後に行う。管理画面は宛先ごとの
 * タブで一覧を出すので、合う行が `limit` 件そろうか最後まで読むまで、
 * 1回の呼び出しで最大 MAX_LIST_READS ページ（`limit` 行ずつ）続けて
 * 読む。それでも足りないときは、それまでの行と続きのカーソルを返す
 *（1ページの件数は `limit` より少ないことも、最後に読んだページの
 * 分だけ多いこともある）。
 */
export async function listAdminInquiries(event: APIGatewayProxyEventV2) {
  await authenticateAdmin(event);
  const qp = event.queryStringParameters ?? {};
  const status = (qp.status ?? "open") as InquiryStatus | "all";
  if (status !== "all" && !INQUIRY_STATUSES.includes(status)) {
    badRequest("statusはopen・resolved・allのいずれかです", "INVALID_STATUS");
  }
  const source = (qp.source ?? "all") as InquirySource | "all";
  if (source !== "all" && !INQUIRY_SOURCES.includes(source)) {
    badRequest("sourceはform・mail・allのいずれかです", "INVALID_SOURCE");
  }
  const toAddress = (qp.toAddress ?? "all") as InquiryToAddress | "all";
  if (toAddress !== "all" && !INQUIRY_TO_ADDRESSES.includes(toAddress)) {
    badRequest("toAddressはsupport・contact・allのいずれかです", "INVALID_TO_ADDRESS");
  }
  const order = qp.order ?? "newest";
  if (order !== "oldest" && order !== "newest") {
    badRequest("orderはoldestかnewestです", "INVALID_ORDER");
  }
  const limit = pageLimit(qp.limit);
  const scope = `admin-inquiries|${status}|${source}|${toAddress}|${order}`;
  const statuses: InquiryStatus[] = status === "all" ? ["open", "resolved"] : [status];
  const matches = (item: InquiryItem) =>
    item.itemType === TABLE_ITEM_TYPE.Inquiry &&
    !inquiryExpired(item) &&
    (source === "all" || item.source === source) &&
    (toAddress === "all" || item.toAddress === toAddress);

  const reads = await Promise.all(statuses.map(async (s) => {
    const found: InquiryItem[] = [];
    let key = status === "all" ? undefined : decodePageCursor(qp.cursor, scope);
    for (let read = 0; read < MAX_LIST_READS; read++) {
      const page = await ddb.send(new QueryCommand({
        TableName: tableName(),
        IndexName: "GSI7",
        KeyConditionExpression: "gsi7pk = :status",
        ExpressionAttributeValues: { ":status": gsi7pk(s) },
        ScanIndexForward: order === "oldest",
        Limit: limit,
        ExclusiveStartKey: key,
      }));
      found.push(...((page.Items ?? []) as InquiryItem[]).filter(matches));
      key = page.LastEvaluatedKey;
      if (!key || found.length >= limit) break;
    }
    return { found, key };
  }));
  const items = reads.flatMap((read) => read.found);
  items.sort((a, b) => order === "oldest"
    ? a.receivedAt.localeCompare(b.receivedAt)
    : b.receivedAt.localeCompare(a.receivedAt));
  const pageItems = status === "all" ? items.slice(0, limit) : items;
  const nextCursor = status === "all"
    ? null
    : encodePageCursor(reads[0].key, scope);
  return ok({
    status,
    source,
    toAddress,
    order,
    inquiries: pageItems.map(inquiryView),
    nextCursor,
  });
}

/** GET /admin/inquiries/{id} */
export async function getAdminInquiry(event: APIGatewayProxyEventV2, inquiryId: string) {
  await authenticateAdmin(event);
  const item = await getInquiryOr404(inquiryIdParam(inquiryId));
  return ok({ inquiry: inquiryView(item) });
}

async function setInquiryStatus(
  id: string,
  status: InquiryStatus,
  adminEmail: string,
): Promise<InquiryItem> {
  const now = new Date().toISOString();
  if (status === "resolved") {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.inquiry(id),
      UpdateExpression:
        "SET #status = :status, gsi7pk = :gsi7pk, resolvedAt = :now, resolvedBy = :by",
      ConditionExpression: "attribute_exists(pk) AND itemType = :type",
      ExpressionAttributeNames: { "#status": "status" },
      ExpressionAttributeValues: {
        ":status": status, ":gsi7pk": gsi7pk(status),
        ":now": now, ":by": adminEmail, ":type": TABLE_ITEM_TYPE.Inquiry,
      },
    }));
  } else {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.inquiry(id),
      UpdateExpression:
        "SET #status = :status, gsi7pk = :gsi7pk REMOVE resolvedAt, resolvedBy",
      ConditionExpression: "attribute_exists(pk) AND itemType = :type",
      ExpressionAttributeNames: { "#status": "status" },
      ExpressionAttributeValues: {
        ":status": status, ":gsi7pk": gsi7pk(status), ":type": TABLE_ITEM_TYPE.Inquiry,
      },
    }));
  }
  return getInquiryOr404(id);
}

/** POST /admin/inquiries/{id}/resolve — 対応済みにする（冪等）。 */
export async function resolveAdminInquiry(event: APIGatewayProxyEventV2, inquiryId: string) {
  const admin = await authenticateAdmin(event);
  parseJsonObject(event.body, { allowEmpty: true });
  const id = inquiryIdParam(inquiryId);
  // 存在確認を先に行い、ない id は 404 にする（Update の条件失敗は
  // ConditionalCheckFailed になり 500 相当になるため）。
  await getInquiryOr404(id);
  const item = await setInquiryStatus(id, "resolved", admin.email);
  return ok({ ok: true, inquiry: inquiryView(item) });
}

/** POST /admin/inquiries/{id}/reopen — 未対応に戻す（冪等）。 */
export async function reopenAdminInquiry(event: APIGatewayProxyEventV2, inquiryId: string) {
  const admin = await authenticateAdmin(event);
  parseJsonObject(event.body, { allowEmpty: true });
  const id = inquiryIdParam(inquiryId);
  await getInquiryOr404(id);
  const item = await setInquiryStatus(id, "open", admin.email);
  return ok({ ok: true, inquiry: inquiryView(item) });
}

/** 返信メールの件名と本文。件名は元の件名を引き継ぎ、種類も分かる。 */
export function inquiryReplyMail(item: InquiryItem, text: string) {
  const subject = item.subject
    ? `Re: ${item.subject}`
    : "Re: NIARIM お問い合わせ";
  const body = [
    `${item.name} 様`,
    "",
    "お問い合わせありがとうございます。",
    "",
    text,
    "",
    "---",
    "NIARIM運営",
    "https://niarim.miranima-studio.com/",
  ].join("\n");
  return { subject, text: body };
}

/**
 * POST /admin/inquiries/{id}/reply — 管理画面から返信する。
 * 送信先は問い合わせのメールアドレス。送信元は `from` で
 * support@miranima-studio.com か contact@miranima-studio.com を選ぶ。
 * 送信は Resend 経由。成功したときだけ返信の記録を追加し、問い合わせを
 * 対応済みにする。送信に失敗したときは何も変えずにエラーを返す。
 * 返信の記録は複数回分残る（新しいものほど後ろ）。
 */
export async function replyAdminInquiry(event: APIGatewayProxyEventV2, inquiryId: string) {
  const admin = await authenticateAdmin(event);
  const body = parseJsonObject(event.body);
  const text = requiredString(body, "text", MAX_REPLY_TEXT);
  const from = body.from;
  if (typeof from !== "string" ||
      !(INQUIRY_REPLY_FROM_ADDRESSES as readonly string[]).includes(from)) {
    badRequest(
      "fromはsupport@miranima-studio.comかcontact@miranima-studio.comです",
      "INVALID_FROM",
    );
  }
  const id = inquiryIdParam(inquiryId);
  const item = await getInquiryOr404(id);

  const config = moderationConfig();
  const resendKey = await readSecureParameter(config.resendApiKeyParameter);
  if (!resendKey) {
    throw new ApiError(
      503,
      "返信メールの送信が設定されていません",
      "INQUIRY_REPLY_UNAVAILABLE",
    );
  }
  const mail = inquiryReplyMail(item, text);
  const sent = await resendMailSender(resendKey, config)({
    to: item.email,
    subject: mail.subject,
    text: mail.text,
    from: `NIARIM <${from}>`,
  });
  if (!sent) {
    throw new ApiError(
      502,
      "返信メールの送信に失敗しました。もう一度お試しください",
      "INQUIRY_REPLY_FAILED",
    );
  }

  // 送信に成功したものだけを記録する。読み取った一覧に新しい返信を
  // 足して丸ごと書き戻す（管理者の返信は人の手で送るため、同時送信の
  // 競合は想定しない）。
  const now = new Date().toISOString();
  const reply: InquiryReply = { from, text, sentAt: now, sentBy: admin.email };
  await ddb.send(new UpdateCommand({
    TableName: tableName(),
    Key: Keys.inquiry(id),
    UpdateExpression:
      "SET replies = :replies, #status = :status, gsi7pk = :gsi7pk, " +
      "resolvedAt = :now, resolvedBy = :by",
    ConditionExpression: "attribute_exists(pk) AND itemType = :type",
    ExpressionAttributeNames: { "#status": "status" },
    ExpressionAttributeValues: {
      ":replies": [...(item.replies ?? []), reply],
      ":status": "resolved",
      ":gsi7pk": gsi7pk("resolved"),
      ":now": now,
      ":by": admin.email,
      ":type": TABLE_ITEM_TYPE.Inquiry,
    },
  }));
  const updated = await getInquiryOr404(id);
  return ok({ ok: true, inquiry: inquiryView(updated) });
}
