import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { GetCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import { authenticateAdmin } from "../../lib/adminAuth";
import { authorProfiles } from "../../lib/authorProfiles";
import { batchGetItems, itemKey, type TableRow } from "../../lib/batchGetItems";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import {
  decodeReportId,
  dismissReport,
  encodeReportId,
  getReport,
  hideReport,
  isUserId,
  isWorkId,
  liftPostingSuspension,
  markReviewing,
  moderationConfig,
  reportsForTarget,
  reportStatsForTarget,
  suspendPosting,
  unhideWork,
  type ReportStats,
} from "../../lib/moderation";
import { decodePageCursor, encodePageCursor } from "../../lib/pagination";
import { parseJsonObject } from "../../lib/request";
import { badRequest, notFound, ok } from "../../lib/response";
import { triageBotStatus } from "../../lib/triageBot";
import {
  listAdminMessagesToAuthor,
  MODERATION_MESSAGE_TEMPLATES,
  notifyAuthorSuspended,
  sendAdminMessageToAuthor,
} from "../../lib/moderationNotices";
import type { ReportItem, ReportStatus, UserItem, WorkItem } from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";

/**
 * Moderation admin API for the browser admin page
 * (https://niarim.miranima-studio.com/admin/). Every route authenticates with
 * `authenticateAdmin` (Google ID token + allowlisted email). CORS for the
 * website origin is added by the router for `/admin/` paths.
 */

const STATUSES: ReportStatus[] = ["pending", "reviewing", "resolved"];

/**
 * [authorName] is the author's current name from their USER item, the same
 * name every Work Plaza screen shows; a work does not carry a copy of it.
 */
function workView(
  workId: string, work: TableRow | undefined, detail: TableRow | undefined,
  authorName: string,
) {
  if (!work || work.itemType !== TABLE_ITEM_TYPE.Work) {
    return { workId, available: false, deleted: work?.itemType === "WORK_TOMBSTONE" };
  }
  const w = work as unknown as WorkItem;
  return {
    workId,
    available: true,
    title: w.title,
    description: typeof detail?.description === "string" ? detail.description : "",
    tags: w.tags ?? [],
    youtubeVideoId: w.youtubeVideoId,
    youtubeUrl: w.youtubeUrl,
    thumbnailUrl: w.thumbnailUrl,
    authorId: w.authorId,
    channelName: authorName,
    postedAt: w.postedAt,
    isNiarimPublished: w.isNiarimPublished === true,
    youtubePrivacyStatus: w.youtubePrivacyStatus,
    moderationHidden: w.moderationHidden === true,
    autoHidden: w.moderationAutoHidden === true,
    autoHiddenReason: w.moderationAutoHiddenReason ?? null,
    autoHiddenAt: w.moderationAutoHiddenAt ?? null,
    authorNotifiedAt: w.moderationAuthorNotifiedAt ?? null,
    hiddenAt: w.moderationHiddenAt ?? null,
    hiddenBy: w.moderationHiddenBy ?? null,
    strikeRecorded: typeof w.moderationStrikeAt === "string",
  };
}

/** The current name on a USER row; empty for a missing or erased account. */
function liveUserName(user: TableRow | undefined): string {
  return user?.itemType === TABLE_ITEM_TYPE.User && !user.erasureReceipt &&
    typeof user.channelName === "string" ? user.channelName : "";
}

function userView(userId: string, user: TableRow | undefined) {
  if (!user || user.itemType !== TABLE_ITEM_TYPE.User || user.erasureReceipt) {
    return { userId, available: false };
  }
  const u = user as unknown as UserItem;
  return {
    userId,
    available: true,
    displayName: u.channelName ?? "",
    avatarUrl: u.channelAvatarUrl ?? "",
    youtubeChannelId: u.youtubeChannelId ?? null,
    strikeCount: u.moderationStrikeCount ?? 0,
    lastStrikeAt: u.moderationLastStrikeAt ?? null,
    suspensionNotifiedAt: u.moderationSuspendNotifiedAt ?? null,
    postingSuspended: u.postingSuspended === true,
    postingSuspendedAt: u.postingSuspendedAt ?? null,
    postingSuspendedReason: u.postingSuspendedReason ?? null,
    postingSuspendedBy: u.postingSuspendedBy ?? null,
  };
}

function reportSummary(report: ReportItem) {
  return {
    reportId: encodeReportId(report),
    status: report.status,
    createdAt: report.createdAt,
    reason: report.reason,
    category: report.category ?? "general",
    reporterId: report.reporterId,
    decision: report.decision ?? null,
    reviewedAt: report.reviewedAt ?? null,
    reviewedBy: report.reviewedBy ?? null,
    reviewNote: report.reviewNote ?? null,
    aiTriage: report.aiTriage ?? null,
  };
}

function targetPkOf(report: ReportItem): string {
  return report.workId ? Keys.work(report.workId).pk : report.pk;
}

/** Report rows with everything the review screen needs. */
async function reportViews(reports: ReportItem[]) {
  const keys: { pk: string; sk: string }[] = [];
  for (const report of reports) {
    if (report.workId) keys.push(Keys.work(report.workId), Keys.workDetail(report.workId));
    if (report.targetId) keys.push(Keys.user(report.targetId));
  }
  const [items, statsList] = await Promise.all([
    batchGetItems(keys),
    Promise.all([...new Set(reports.map(targetPkOf))].map(async (pk) =>
      [pk, await reportStatsForTarget(pk)] as const)),
  ]);
  const stats = new Map<string, ReportStats>(statsList);
  // A work report names its author in targetId, so the author's USER row is
  // normally in the batch above; read any other author separately.
  const authorOf = (report: ReportItem) => {
    const work = report.workId ? items.get(itemKey(Keys.work(report.workId))) : undefined;
    return (work?.itemType === TABLE_ITEM_TYPE.Work ? work.authorId as string : undefined) ??
      report.targetId;
  };
  const requested = new Set(keys.map(itemKey));
  const unread = reports.map(authorOf).filter((id): id is string =>
    typeof id === "string" && !requested.has(itemKey(Keys.user(id))));
  const otherAuthors = await authorProfiles(unread);
  const authorNameOf = (authorId: string | undefined) => {
    if (!authorId) return "";
    return requested.has(itemKey(Keys.user(authorId)))
      ? liveUserName(items.get(itemKey(Keys.user(authorId))))
      : otherAuthors.get(authorId)?.channelName ?? "";
  };
  return reports.map((report) => {
    const work = report.workId ? items.get(itemKey(Keys.work(report.workId))) : undefined;
    const detail = report.workId ? items.get(itemKey(Keys.workDetail(report.workId))) : undefined;
    const authorId = authorOf(report);
    const s = stats.get(targetPkOf(report)) ?? { reporters: 0, open: 0, total: 0 };
    return {
      ...reportSummary(report),
      targetType: report.workId ? "work" : "account",
      workId: report.workId ?? null,
      targetUserId: report.targetId ?? null,
      reporterCount: s.reporters,
      openReportCount: s.open,
      totalReportCount: s.total,
      work: report.workId
        ? workView(report.workId, work, detail, authorNameOf(authorId))
        : null,
      author: authorId
        ? userView(authorId, items.get(itemKey(Keys.user(authorId))))
        : null,
    };
  });
}

/** `limit` query parameter: 1〜50, 20 when absent. */
export function pageLimit(raw: string | undefined): number {
  if (raw === undefined) return 20;
  const value = Number(raw);
  if (!Number.isInteger(value) || value < 1 || value > 50) {
    badRequest("limitは1〜50で指定してください", "INVALID_PAGE_SIZE");
  }
  return value;
}

function reportKeyParam(raw: string): { pk: string; sk: string } {
  const key = decodeReportId(raw);
  if (!key) notFound("通報が見つかりません");
  return key;
}

function optionalNote(body: TableRow): string | undefined {
  if (body.note === undefined || body.note === null) return undefined;
  if (typeof body.note !== "string" || body.note.length > 1000) {
    badRequest("noteは1000文字以内の文字列で指定してください", "INVALID_NOTE");
  }
  return body.note.trim() || undefined;
}

async function singleReportView(key: { pk: string; sk: string }) {
  const report = await getReport(key);
  if (!report) notFound("通報が見つかりません");
  return (await reportViews([report]))[0];
}

/** GET /admin/me */
export async function getAdminMe(event: APIGatewayProxyEventV2) {
  const admin = await authenticateAdmin(event);
  return ok({ email: admin.email, settings: await adminSettings() });
}

/** The `settings` object of GET /admin/me (also returned after changes). */
export async function adminSettings() {
  const config = moderationConfig();
  return {
    reportHideThreshold: config.reportHideThreshold,
    strikeSuspendThreshold: config.strikeSuspendThreshold,
    mailDailyCap: config.mailDailyCap,
    reportCounts: await reportCountsByStatus(),
    triageBot: await triageBotStatus(),
  };
}

/** Unresolved report counts per status, for the admin dashboard. Best effort. */
async function reportCountsByStatus(): Promise<{ pending: number; reviewing: number }> {
  const counts = { pending: 0, reviewing: 0 };
  for (const status of ["pending", "reviewing"] as const) {
    try {
      const result = await ddb.send(new QueryCommand({
        TableName: tableName(),
        IndexName: "GSI7",
        KeyConditionExpression: "gsi7pk = :status",
        ExpressionAttributeValues: { ":status": `REPORT_STATUS#${status}` },
        Select: "COUNT",
      }));
      counts[status] = result.Count ?? 0;
    } catch {
      // Counts are a convenience; the lists themselves stay authoritative.
    }
  }
  return counts;
}

/** GET /admin/reports?status=pending|reviewing|resolved&order=oldest|newest&limit=&cursor= */
export async function listAdminReports(event: APIGatewayProxyEventV2) {
  await authenticateAdmin(event);
  const qp = event.queryStringParameters ?? {};
  const status = (qp.status ?? "pending") as ReportStatus;
  if (!STATUSES.includes(status)) {
    badRequest("statusはpending・reviewing・resolvedのいずれかです", "INVALID_STATUS");
  }
  const order = qp.order ?? (status === "resolved" ? "newest" : "oldest");
  if (order !== "oldest" && order !== "newest") {
    badRequest("orderはoldestかnewestです", "INVALID_ORDER");
  }
  const scope = `admin-reports|${status}|${order}`;
  const result = await ddb.send(new QueryCommand({
    TableName: tableName(),
    IndexName: "GSI7",
    KeyConditionExpression: "gsi7pk = :status",
    ExpressionAttributeValues: { ":status": `REPORT_STATUS#${status}` },
    ScanIndexForward: order === "oldest",
    Limit: pageLimit(qp.limit),
    ExclusiveStartKey: decodePageCursor(qp.cursor, scope),
  }));
  const reports = (result.Items ?? [])
    .filter((item) => item.itemType === TABLE_ITEM_TYPE.Report) as ReportItem[];
  return ok({
    status,
    order,
    reports: await reportViews(reports),
    nextCursor: encodePageCursor(result.LastEvaluatedKey, scope),
  });
}

/** GET /admin/reports/{reportId} */
export async function getAdminReport(event: APIGatewayProxyEventV2, reportId: string) {
  await authenticateAdmin(event);
  const key = reportKeyParam(reportId);
  const report = await getReport(key);
  if (!report) notFound("通報が見つかりません");
  const [view] = await reportViews([report]);
  const related = (await reportsForTarget(targetPkOf(report)))
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt))
    .map(reportSummary);
  return ok({ report: view, relatedReports: related });
}

/** POST /admin/reports/{reportId}/review */
export async function reviewAdminReport(event: APIGatewayProxyEventV2, reportId: string) {
  const admin = await authenticateAdmin(event);
  const key = reportKeyParam(reportId);
  await markReviewing(key, admin.email);
  return ok({ ok: true, report: await singleReportView(key) });
}

/** POST /admin/reports/{reportId}/dismiss  body: { note? } */
export async function dismissAdminReport(event: APIGatewayProxyEventV2, reportId: string) {
  const admin = await authenticateAdmin(event);
  const key = reportKeyParam(reportId);
  const note = optionalNote(parseJsonObject(event.body, { allowEmpty: true }));
  const outcome = await dismissReport(key, admin.email, note);
  return ok({ ok: true, ...outcome, report: await singleReportView(key) });
}

/** POST /admin/reports/{reportId}/hide  body: { workId? (account reports), note? } */
export async function hideAdminReport(event: APIGatewayProxyEventV2, reportId: string) {
  const admin = await authenticateAdmin(event);
  const key = reportKeyParam(reportId);
  const body = parseJsonObject(event.body, { allowEmpty: true });
  if (body.workId !== undefined && !isWorkId(body.workId)) {
    badRequest("workIdの形式が不正です", "INVALID_WORK_ID");
  }
  const outcome = await hideReport(key, admin.email, {
    workId: body.workId as string | undefined, note: optionalNote(body),
  });
  // The strike threshold can suspend posting in the same decision: tell
  // the author (in-app notice + mail) so they are not left wondering.
  if (outcome.suspendedNow) {
    const view = await singleReportView(key);
    const authorId = view.author?.userId ?? view.targetUserId ?? null;
    if (authorId) await notifyAuthorSuspended(authorId, outcome.strikeCount);
  }
  return ok({ ok: true, ...outcome, report: await singleReportView(key) });
}

async function workState(workId: string) {
  const [work, detail] = await Promise.all([
    ddb.send(new GetCommand({ TableName: tableName(), Key: Keys.work(workId), ConsistentRead: true })),
    ddb.send(new GetCommand({ TableName: tableName(), Key: Keys.workDetail(workId) })),
  ]);
  const authorId = work?.Item?.itemType === TABLE_ITEM_TYPE.Work
    ? work.Item.authorId as string : undefined;
  const authorName = authorId
    ? (await authorProfiles([authorId])).get(authorId)?.channelName ?? ""
    : "";
  return workView(workId, work?.Item, detail?.Item, authorName);
}

async function userState(userId: string) {
  const result = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.user(userId), ConsistentRead: true,
  }));
  return userView(userId, result?.Item);
}

/** POST /admin/works/{workId}/unhide  body: { keepStrike?, note? } */
export async function unhideAdminWork(event: APIGatewayProxyEventV2, workId: string) {
  const admin = await authenticateAdmin(event);
  if (!isWorkId(workId)) notFound("作品が見つかりません");
  const body = parseJsonObject(event.body, { allowEmpty: true });
  if (body.keepStrike !== undefined && typeof body.keepStrike !== "boolean") {
    badRequest("keepStrikeは真偽値です", "INVALID_KEEP_STRIKE");
  }
  const outcome = await unhideWork(workId, admin.email, {
    keepStrike: body.keepStrike === true, note: optionalNote(body),
  });
  return ok({ ok: true, ...outcome, work: await workState(workId) });
}

/** GET /admin/users/{userId} */
export async function getAdminUser(event: APIGatewayProxyEventV2, userId: string) {
  await authenticateAdmin(event);
  if (!isUserId(userId)) notFound("アカウントが見つかりません");
  const user = await userState(userId);
  if (!user.available) notFound("アカウントが見つかりません");
  return ok({ user });
}

/** POST /admin/users/{userId}/suspend  body: { reason } */
export async function suspendAdminUser(event: APIGatewayProxyEventV2, userId: string) {
  const admin = await authenticateAdmin(event);
  if (!isUserId(userId)) notFound("アカウントが見つかりません");
  const body = parseJsonObject(event.body);
  if (typeof body.reason !== "string" || !body.reason.trim() || body.reason.length > 500) {
    badRequest("reasonは1〜500文字で指定してください", "INVALID_REASON");
  }
  await suspendPosting(userId, admin.email, body.reason.trim());
  const user = await userState(userId);
  // Tell the author about the suspension (in-app notice + mail).
  await notifyAuthorSuspended(userId, user.strikeCount ?? 0);
  return ok({ ok: true, user });
}

/** POST /admin/users/{userId}/unsuspend  body: { resetStrikes? } */
export async function unsuspendAdminUser(event: APIGatewayProxyEventV2, userId: string) {
  const admin = await authenticateAdmin(event);
  if (!isUserId(userId)) notFound("アカウントが見つかりません");
  const body = parseJsonObject(event.body, { allowEmpty: true });
  if (body.resetStrikes !== undefined && typeof body.resetStrikes !== "boolean") {
    badRequest("resetStrikesは真偽値です", "INVALID_RESET_STRIKES");
  }
  await liftPostingSuspension(userId, admin.email, { resetStrikes: body.resetStrikes === true });
  return ok({ ok: true, user: await userState(userId) });
}

const MESSAGE_KINDS = ["cleared", "upheld", "info"] as const;

/** POST /admin/users/{userId}/message  body: { kind, message, workId?, workTitle? } */
export async function sendAdminMessage(event: APIGatewayProxyEventV2, userId: string) {
  const admin = await authenticateAdmin(event);
  if (!isUserId(userId)) notFound("アカウントが見つかりません");
  const body = parseJsonObject(event.body);
  const kind = body.kind;
  if (typeof kind !== "string" || !(MESSAGE_KINDS as readonly string[]).includes(kind)) {
    badRequest("kindはcleared・upheld・infoのいずれかです", "INVALID_MESSAGE_KIND");
  }
  if (typeof body.message !== "string" || !body.message.trim() || body.message.length > 1000) {
    badRequest("messageは1〜1000文字で指定してください", "INVALID_MESSAGE");
  }
  const workId = body.workId;
  if (workId !== undefined && !isWorkId(workId)) {
    badRequest("workIdの形式が不正です", "INVALID_WORK_ID");
  }
  const workTitle = body.workTitle;
  if (workTitle !== undefined && (typeof workTitle !== "string" || workTitle.length > 200)) {
    badRequest("workTitleは200文字以内の文字列です", "INVALID_WORK_TITLE");
  }
  const outcome = await sendAdminMessageToAuthor({
    toUserId: userId,
    by: admin.email,
    kind: kind as (typeof MESSAGE_KINDS)[number],
    message: body.message,
    ...(workId ? { workId: workId as string } : {}),
    ...(workTitle ? { workTitle: workTitle as string } : {}),
  });
  return ok({ ok: true, ...outcome, templates: MODERATION_MESSAGE_TEMPLATES });
}

/** GET /admin/users/{userId}/messages */
export async function listAdminMessages(event: APIGatewayProxyEventV2, userId: string) {
  await authenticateAdmin(event);
  if (!isUserId(userId)) notFound("アカウントが見つかりません");
  const messages = await listAdminMessagesToAuthor(userId);
  return ok({
    userId,
    messages: messages.map((m) => ({
      messageId: m.messageId,
      kind: m.kind,
      message: m.message,
      workId: m.workId ?? null,
      workTitle: m.workTitle ?? null,
      sentAt: m.sentAt,
      sentBy: m.sentBy,
      inAppSent: m.inAppSent,
      emailSent: m.emailSent,
    })),
  });
}
