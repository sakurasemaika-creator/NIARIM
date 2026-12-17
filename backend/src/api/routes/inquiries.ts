import { timingSafeEqual } from "node:crypto";
import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  GetCommand,
  QueryCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import { authenticateAdmin } from "../../lib/adminAuth";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import {
  inquiryStatusPartition,
  putInquiry,
} from "../../lib/inquiryRecord";
import { moderationConfig } from "../../lib/moderation";
import {
  INQUIRY_REPLY_MAIL_ORIGIN,
  resendMailSender,
} from "../../lib/moderationNotify";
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
 * contact@ に届いたメールは、控えのメールボックスを IMAP で読む
 * 定期実行（`src/batch/inquiryMailPoll.ts`）が同じ形の行を直接書く
 *（`source: "mail"`。メールそのものは各メールボックスに残る）。
 * この口も `source: "mail"` をそのまま受け付ける。
 * 行の書き方（id・条件付きの Put・保存期間）は `lib/inquiryRecord.ts`。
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
/** A replyId is issued by the admin page per send (a UUID in practice). */
const REPLY_ID = /^[A-Za-z0-9_-]{1,128}$/;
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

/**
 * One line, no control characters. The name, kind and subject are sender
 * text shown as single lines (the admin page, the reply mail's greeting
 * and subject), so a line break in them must not forge a following line.
 */
function singleLine(text: string): string {
  return text.replace(/[\u0000-\u001f\u007f\u0085\u2028\u2029]+/g, " ").trim();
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
    return { name: singleLine(item.name), type: item.type, size: item.size };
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
  const name = singleLine(
    mail ? optionalString(body, "name", 200) : requiredString(body, "name", 200));
  const kind = singleLine(
    mail ? optionalString(body, "kind", 100) : requiredString(body, "kind", 100));
  const subject = singleLine(mail
    ? optionalString(body, "subject", 500)
    : requiredString(body, "subject", 500));
  if (!mail && (!name || !kind || !subject)) {
    badRequest("name・kind・subjectは必須です", "INVALID_INQUIRY");
  }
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

export {
  INQUIRY_RETENTION_DAYS,
  inquiryDeleteAtEpochSeconds,
  mailInquiryId,
} from "../../lib/inquiryRecord";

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
    // Mail only; null for the form and for rows stored before the
    // receiving server's SPF/DKIM/DMARC results were recorded.
    senderAuth: item.senderAuth ?? null,
    deleteAt: typeof item.ttl === "number" ? new Date(item.ttl * 1000).toISOString() : null,
    replies: item.replies ?? [],
  };
}

const gsi7pk = inquiryStatusPartition;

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
 * POST /inquiries — NIARIM-web のフォームからの取り込み用（Resend 送信の
 * 成功後に呼ぶ）。`source: "mail"` も受け付ける。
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
  const { id, duplicate } = await putInquiry(body, messageId);
  return duplicate ? ok({ id, duplicate: true }) : created({ id });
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

type InquiryReplyFrom = (typeof INQUIRY_REPLY_FROM_ADDRESSES)[number];

/**
 * 送信元ごとの名乗り。support@ は NIARIM のサポート、contact@ は
 * MIRANIMA（屋号）の総合窓口なので、署名・差出人名・件名の既定を分ける。
 * MIRANIMA の名前と URL は miranima-web（site.config.js の siteUrl）と同じ。
 */
const INQUIRY_REPLY_SENDERS: Record<
  InquiryReplyFrom,
  { displayName: string; signature: string; url: string }
> = {
  "support@miranima-studio.com": {
    displayName: "NIARIM",
    signature: "NIARIM運営",
    url: "https://niarim.miranima-studio.com/",
  },
  "contact@miranima-studio.com": {
    displayName: "MIRANIMA",
    signature: "MIRANIMA",
    url: "https://miranima-studio.com/",
  },
};

/**
 * 返信メールの件名と本文。件名は元の件名を引き継ぎ、種類も分かる。
 * 名前が空（名前の無いメールの問い合わせ）なら宛名の行を書かない。
 */
export function inquiryReplyMail(
  item: InquiryItem,
  text: string,
  from: InquiryReplyFrom = "support@miranima-studio.com",
) {
  const sender = INQUIRY_REPLY_SENDERS[from];
  // The stored subject and name are sender-supplied text (form or mail):
  // flatten control characters so neither can break out of the Subject
  // header nor forge a line at the top of the body (rows stored before
  // ingest flattened them included).
  const originalSubject = singleLine(item.subject ?? "");
  const subject = originalSubject
    ? `Re: ${originalSubject}`
    : `Re: ${sender.displayName} お問い合わせ`;
  const name = singleLine(item.name ?? "");
  const body = [
    ...(name ? [`${name} 様`, ""] : []),
    "お問い合わせありがとうございます。",
    "",
    text,
    "",
    "---",
    sender.signature,
    sender.url,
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
  // Optional id of this one send, issued by the admin page. A retry of
  // the same send (the mail went out but the record or the response was
  // lost) carries the same replyId: it must not mail or record twice.
  // Older admin pages send none; those replies are recorded as before.
  const replyId = body.replyId;
  if (replyId !== undefined &&
      (typeof replyId !== "string" || !REPLY_ID.test(replyId))) {
    badRequest("replyIdが不正です", "INVALID_REPLY_ID");
  }
  const id = inquiryIdParam(inquiryId);
  const item = await getInquiryOr404(id);
  if (replyId !== undefined &&
      (item.replies ?? []).some((reply) => reply.replyId === replyId)) {
    return ok({ ok: true, inquiry: inquiryView(item) });
  }

  const config = moderationConfig();
  const resendKey = await readSecureParameter(config.resendApiKeyParameter);
  if (!resendKey) {
    throw new ApiError(
      503,
      "返信メールの送信が設定されていません",
      "INQUIRY_REPLY_UNAVAILABLE",
    );
  }
  const replyFrom = from as InquiryReplyFrom;
  const mail = inquiryReplyMail(item, text, replyFrom);
  const sent = await resendMailSender(resendKey, config)({
    to: item.email,
    subject: mail.subject,
    text: mail.text,
    from: `${INQUIRY_REPLY_SENDERS[replyFrom].displayName} <${from}>`,
    origin: INQUIRY_REPLY_MAIL_ORIGIN,
    // Scoped to this inquiry, so the same replyId reused elsewhere is a
    // different send. Resend keeps the key for 24 hours.
    ...(replyId !== undefined
      ? { idempotencyKey: `inquiry-reply:${id}:${replyId}` }
      : {}),
  });
  if (!sent) {
    throw new ApiError(
      502,
      "返信メールの送信に失敗しました。もう一度お試しください",
      "INQUIRY_REPLY_FAILED",
    );
  }

  // 送信に成功したものだけを記録する。list_appendで足すため、同時に
  // 送られた別の返信の記録を後勝ちで消さない。replyIdがあるときは
  // replyIds集合への追加を条件にし、同じ送信の記録が二重に残らない
  // ようにする（同時再送の片方は条件で落ち、記録済みの結果を返す）。
  const now = new Date().toISOString();
  const reply: InquiryReply = {
    ...(replyId !== undefined ? { replyId } : {}),
    from, text, sentAt: now, sentBy: admin.email,
  };
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.inquiry(id),
      UpdateExpression:
        "SET replies = list_append(if_not_exists(replies, :empty), :reply), " +
        "#status = :status, gsi7pk = :gsi7pk, " +
        "resolvedAt = :now, resolvedBy = :by" +
        (replyId !== undefined ? " ADD replyIds :replyIdSet" : ""),
      ConditionExpression:
        "attribute_exists(pk) AND itemType = :type" +
        (replyId !== undefined
          ? " AND (attribute_not_exists(replyIds) OR NOT contains(replyIds, :replyId))"
          : ""),
      ExpressionAttributeNames: { "#status": "status" },
      ExpressionAttributeValues: {
        ":empty": [],
        ":reply": [reply],
        ":status": "resolved",
        ":gsi7pk": gsi7pk("resolved"),
        ":now": now,
        ":by": admin.email,
        ":type": TABLE_ITEM_TYPE.Inquiry,
        ...(replyId !== undefined
          ? { ":replyId": replyId, ":replyIdSet": new Set([replyId]) }
          : {}),
      },
    }));
  } catch (error) {
    if (replyId !== undefined &&
        error instanceof ConditionalCheckFailedException) {
      const updated = await getInquiryOr404(id);
      if ((updated.replies ?? []).some((r) => r.replyId === replyId)) {
        return ok({ ok: true, inquiry: inquiryView(updated) });
      }
    }
    throw error;
  }
  const updated = await getInquiryOr404(id);
  return ok({ ok: true, inquiry: inquiryView(updated) });
}
