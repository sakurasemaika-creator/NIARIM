import { randomUUID, timingSafeEqual } from "node:crypto";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import {
  GetCommand,
  PutCommand,
  QueryCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import { authenticateAdmin } from "../../lib/adminAuth";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import { decodePageCursor, encodePageCursor } from "../../lib/pagination";
import { parseJsonObject } from "../../lib/request";
import { readSecureParameter } from "../../lib/ssmParameters";
import { badRequest, created, forbidden, notFound, ok } from "../../lib/response";
import type {
  InquiryAttachment,
  InquiryItem,
  InquirySource,
  InquiryStatus,
  InquiryToAddress,
} from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";
import { pageLimit } from "./admin";

/**
 * お問い合わせ管理 API（第2段階）。
 *
 * NIARIM-web の問い合わせハンドラーは Resend 送信の成功後に
 * `POST /inquiries` を呼んで取り込む。管理画面は `/admin/inquiries`
 * 以下から一覧・詳細・対応済み化を行う。返信そのものはここでは送らない。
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
const INQUIRY_ID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const MAX_ATTACHMENTS = 10;
const MAX_ATTACHMENT_SIZE = 100 * 1024 * 1024;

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
  kind: string;
  subject: string;
  message: string;
  attachments: InquiryAttachment[];
  source: InquirySource;
  toAddress: InquiryToAddress;
  receivedAt: string;
}

function parseIngestBody(raw: string | undefined): IngestBody {
  const body = parseJsonObject(raw);
  const name = requiredString(body, "name", 200);
  const email = requiredString(body, "email", 254);
  if (!EMAIL.test(email)) badRequest("emailの形式が不正です", "INVALID_EMAIL");
  const kind = requiredString(body, "kind", 100);
  const subject = requiredString(body, "subject", 500);
  const message = requiredString(body, "message", 10000);

  let source: InquirySource = "form";
  if (body.source !== undefined) {
    if (typeof body.source !== "string" ||
        !(INQUIRY_SOURCES as string[]).includes(body.source)) {
      badRequest("sourceはformかmailです", "INVALID_SOURCE");
    }
    source = body.source as InquirySource;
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
    name, email, kind, subject, message,
    attachments: parseAttachments(body), source, toAddress, receivedAt,
  };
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
    kind: item.kind,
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
    deleteAt: typeof item.ttl === "number" ? new Date(item.ttl * 1000).toISOString() : null,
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
 * POST /inquiries — NIARIM-web の問い合わせハンドラーからの取り込み用。
 * Resend 送信の成功後に呼ばれる。認証は共有シークレット
 *（`X-Inquiry-Secret` ヘッダとSSM SecureString）。
 * 添付はファイル本体ではなく名前・種類・サイズのみ保存する。
 */
export async function ingestInquiry(event: APIGatewayProxyEventV2) {
  await authenticateIngest(event);
  const body = parseIngestBody(event.body);
  const id = randomUUID();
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
  await ddb.send(new PutCommand({
    TableName: tableName(),
    Item: item,
    ConditionExpression: "attribute_not_exists(pk)",
  }));
  return created({ id });
}

/**
 * GET /admin/inquiries?status=open|resolved|all&source=form|mail|all
 * &toAddress=support|contact|all&order=newest|oldest&limit=&cursor=
 * 管理画面用。`status=all` は open と resolved の両パーティションを
 * 引いて受信日時順に並べるため、カーソルによるページングは単一
 * status のときだけ有効で、all のとき nextCursor は null になる。
 * source / toAddress の絞り込みは取得後に行うため、1ページの件数が
 * limit より少なくなることがある（問い合わせ件数が少ない前提）。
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

  const pages = await Promise.all(statuses.map((s) => ddb.send(new QueryCommand({
    TableName: tableName(),
    IndexName: "GSI7",
    KeyConditionExpression: "gsi7pk = :status",
    ExpressionAttributeValues: { ":status": gsi7pk(s) },
    ScanIndexForward: order === "oldest",
    Limit: limit,
    ExclusiveStartKey: status === "all" ? undefined : decodePageCursor(qp.cursor, scope),
  }))));
  const items = pages.flatMap((page) => (page.Items ?? [])
    .filter((item) => item.itemType === TABLE_ITEM_TYPE.Inquiry) as InquiryItem[])
    .filter((item) => !inquiryExpired(item) &&
      (source === "all" || item.source === source) &&
      (toAddress === "all" || item.toAddress === toAddress));
  items.sort((a, b) => order === "oldest"
    ? a.receivedAt.localeCompare(b.receivedAt)
    : b.receivedAt.localeCompare(a.receivedAt));
  const pageItems = status === "all" ? items.slice(0, limit) : items;
  const nextCursor = status === "all"
    ? null
    : encodePageCursor(pages[0].LastEvaluatedKey, scope);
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
