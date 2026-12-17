import { createHash, randomUUID } from "node:crypto";
import { GetCommand, PutCommand, QueryCommand, TransactWriteCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import { getUser } from "./auth";
import { sendPushToUser } from "./push";
import {
  communityActivityType,
  communityNoticeContent,
  type ModerationNoticeKind,
} from "./communityNotifications";
import { readSecureParameter } from "./ssmParameters";
import {
  resendMailSender,
  takeDailyUnit,
  claimTargetSlot,
  type AuthorMailSender,
} from "./moderationNotify";
import { moderationConfig, type ModerationConfig } from "./moderation";
import { notFound } from "./response";
import type { ModerationMessageItem, ModerationMessageKind, WorkItem } from "./types";
import { TABLE_ITEM_TYPE } from "./types";

/**
 * Notices to the author of a reported work: automatic temporary hiding,
 * posting suspension, and follow-up messages an admin sends from the
 * admin page. Every notice is delivered as an in-app notice and, when the
 * author has a stored contact email, by mail at the same time.
 *
 * User-facing wording never calls the work a violation ("違反"): the
 * wording is "a post that may contain inappropriate content"
 * (不適切な内容の可能性がある投稿) until a moderator has decided.
 * The word may still appear in admin-only labels and internal reasons.
 */

const SUPPORT_MAIL = "support@miranima-studio.com";
const NOTICE_TTL_DAYS = 30;

/** Fixed templates for the admin message form (Japanese, user-facing). */
export const MODERATION_MESSAGE_TEMPLATES: Record<ModerationMessageKind, string> = {
  cleared:
    "確認の結果、不適切な内容は確認できませんでした。作品を再び表示しています。お待たせして申し訳ありませんでした。",
  upheld:
    "確認の結果、不適切な内容の可能性があると判断し、作品を非表示にしました。同じような内容の投稿はお控えください。ご不明な点がありましたらお問い合わせください。",
  info: "",
};

const digest = (...parts: string[]) =>
  createHash("sha256").update(JSON.stringify(parts)).digest("hex").slice(0, 32);

function useStream(): boolean {
  return process.env.NOTIFICATION_STREAM_ENABLED === "true";
}

interface NoticeStoreOptions {
  workId?: string;
  /** Admin-written message (follow-ups only); shown in the app as-is. */
  message?: string;
  occurredAt?: string;
}

/**
 * Stores one in-app moderation notice for the author and, unless the
 * notification stream delivers the push, sends the push directly.
 * Idempotent per (kind, work, time, message): returns false when the same
 * notice was already stored.
 */
export async function storeModerationNotice(
  userId: string,
  kind: ModerationNoticeKind,
  options: NoticeStoreOptions = {},
): Promise<boolean> {
  const occurredAt = options.occurredAt ?? new Date().toISOString();
  const epochMs = Date.parse(occurredAt);
  if (!Number.isSafeInteger(epochMs) || epochMs <= 0) return false;
  const eventId = `moderation_${digest(kind, options.workId ?? "", occurredAt, options.message ?? "")}`;
  const marker = {
    pk: `USER#${userId}`,
    sk: `COMMUNITY_NOTICE_KEY#${digest(kind, options.workId ?? "", occurredAt, options.message ?? "")}`,
  };
  const entry = Keys.missionActivity(userId, epochMs, eventId);
  const stream = useStream();
  try {
    await ddb.send(new TransactWriteCommand({ TransactItems: [
      { Put: {
        TableName: tableName(),
        Item: { ...marker, itemType: "COMMUNITY_NOTICE_DEDUPE_V1", eventId, createdAt: occurredAt },
        ConditionExpression: "attribute_not_exists(pk)",
      } },
      { Put: {
        TableName: tableName(),
        Item: {
          ...entry,
          itemType: communityActivityType,
          kind, eventId, occurredAt,
          displayKey: eventId,
          ...(options.workId ? { workId: options.workId } : {}),
          ...(options.message ? { message: options.message } : {}),
          ttl: Math.ceil((epochMs + NOTICE_TTL_DAYS * 86_400_000) / 1000),
          ...(stream ? { pushPending: true } : {}),
        },
        ConditionExpression: "attribute_not_exists(pk)",
      } },
      { ConditionCheck: {
        TableName: tableName(), Key: Keys.user(userId),
        ConditionExpression: "itemType = :user AND attribute_not_exists(erasureReceipt)",
        ExpressionAttributeValues: { ":user": TABLE_ITEM_TYPE.User },
      } },
    ] }));
  } catch {
    return false;
  }
  if (!stream) {
    const content = communityNoticeContent[kind];
    await sendPushToUser(userId, {
      title: "NIARIM",
      body: content.body,
      androidBodyLocKey: content.key,
      deviceHandled: true,
      data: {
        targetRoute: "/community/my-works",
        type: kind, owner: userId, eventId, occurredAt,
        displayKey: eventId, niarimNoticeVersion: "1",
      },
    });
  }
  return true;
}

// --- Author mail ---------------------------------------------------------------

async function authorMailSender(
  config: ModerationConfig,
  createSender?: (apiKey: string, config: ModerationConfig) => AuthorMailSender,
): Promise<AuthorMailSender | undefined> {
  const key = await readSecureParameter(config.resendApiKeyParameter);
  if (!key) return undefined;
  return (createSender ?? resendMailSender)(key, config);
}

/** Sends one author mail within the daily cap. Never throws. */
async function sendAuthorMail(
  to: string,
  subject: string,
  text: string,
  config: ModerationConfig,
  createSender?: (apiKey: string, config: ModerationConfig) => AuthorMailSender,
  now = Date.now(),
): Promise<boolean> {
  try {
    if (!await takeDailyUnit("authorMailCount", config.authorMailDailyCap, now)) return false;
    const send = await authorMailSender(config, createSender);
    if (!send) return false;
    return await send({ to, subject, text });
  } catch (error) {
    console.warn("Author mail skipped", error instanceof Error ? error.name : "UnknownError");
    return false;
  }
}

function oneLine(text: string, max: number): string {
  const flat = text.replace(/[\u0000-\u001f\u007f]+/g, " ").trim();
  return flat.length > max ? `${flat.slice(0, max)}…` : flat;
}

/**
 * Why a work was automatically hidden. The wording differs by reason:
 * "reporters" states that reports from established, active users reached the threshold; "ai" never states
 * a report count, because a critical AI triage can hide a work on a
 * single report.
 */
export type AutoHiddenReason = "reporters" | "ai";

export function authorAutoHiddenMail(workTitle: string, reason: AutoHiddenReason = "reporters") {
  const title = oneLine(workTitle, 100);
  const subject = `[NIARIM] 作品「${oneLine(workTitle, 40)}」を一時的に非表示にしています`;
  const text = reason === "ai" ? [
    `あなたの作品「${title}」は、内容の確認のため、一時的に非表示にしています。運営が内容を確認し、問題がないか判断いたします。対応の目安は受付から10営業日です。土日祝を除いて日本時間で数えます。`,
    "確認の結果は、確認が終わり次第アプリ内のお知らせとメールでお伝えします。",
    "",
    "ご不明な点がありましたら、下記までお問い合わせください。",
    SUPPORT_MAIL,
    "",
    "---",
    `Your work "${title}" has been temporarily hidden while we review its content. We will check the content and decide whether there is a problem. We will let you know the outcome in the app and by email. Our aim is to respond within 10 business days (excluding weekends and Japanese public holidays).`,
  ].join("\n") : [
    `あなたの作品「${title}」に、不適切な内容の可能性がある投稿として、利用実績のあるアクティブユーザーからの通報が基準に達したため、確認まで一時的に非表示にしています。`,
    "運営が内容を確認いたしますので、大変恐れ入りますが少々お待ちください。対応の目安は受付から10営業日です。土日祝を除いて日本時間で数えます。",
    "確認の結果は、確認が終わり次第アプリ内のお知らせとメールでお伝えします。",
    "",
    "ご不明な点がありましたら、下記までお問い合わせください。",
    SUPPORT_MAIL,
    "",
    "---",
    `Because reports from established, active users reached the threshold for your work "${title}" as a post that may contain inappropriate content, it has been temporarily hidden until review. We will let you know the outcome in the app and by email. Our aim is to respond within 10 business days (excluding weekends and Japanese public holidays).`,
  ].join("\n");
  return { subject, text };
}

export function authorSuspendedMail(strikeCount: number) {
  const subject = "[NIARIM] 作品広場への投稿を一時的に停止しています";
  const text = [
    "不適切な内容の可能性がある投稿が続いたため、作品広場への投稿を一時的に停止しています。",
    `現在確認している件数：${strikeCount}件`,
    "運営が内容を確認し、判断が変わる場合は改めてアプリ内のお知らせとメールでお伝えします。判断に納得できない場合は、下記までご連絡ください。",
    SUPPORT_MAIL,
    "",
    "---",
    "Posting to the Work Plaza has been temporarily suspended because multiple posts that may contain inappropriate content were found. We will let you know if this decision changes. If you disagree with this decision, please contact us at the address above.",
  ].join("\n");
  return { subject, text };
}

export function authorFollowUpMail(kind: ModerationMessageKind, message: string, workTitle?: string) {
  const subject = kind === "info"
    ? "[NIARIM] 運営からのお知らせ"
    : "[NIARIM] 通報の確認結果のお知らせ";
  const text = [
    ...(workTitle ? [`作品「${oneLine(workTitle, 100)}」について、運営からお知らせします。`, ""] : []),
    message,
    "",
    "このメールは NIARIM 運営からのお知らせです。ご不明な点がありましたら、下記までお問い合わせください。",
    SUPPORT_MAIL,
    "",
    "---",
    "This is a message from the NIARIM moderation team.",
  ].join("\n");
  return { subject, text };
}

// --- Automatic notices -----------------------------------------------------------

export interface AuthorNoticeOutcome {
  inAppSent: boolean;
  emailSent: boolean;
}

async function markWorkNotified(workId: string, now: string): Promise<void> {
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(), Key: Keys.work(workId),
      UpdateExpression: "SET moderationAuthorNotifiedAt = :now",
      ConditionExpression: "itemType = :work",
      ExpressionAttributeValues: { ":work": TABLE_ITEM_TYPE.Work, ":now": now },
    }));
  } catch { /* Best effort: the notice itself was already stored. */ }
}

/**
 * Notifies the author when their work was automatically hidden pending
 * review. Called from the reporter-threshold check and from the AI
 * triage path; the reason picks the wording (and the notice kind), so
 * the active-user threshold wording is only sent when reporters hid it.
 * Never throws.
 */
export async function notifyAuthorAutoHidden(
  work: WorkItem,
  options: {
    config?: ModerationConfig;
    createSender?: (apiKey: string, config: ModerationConfig) => AuthorMailSender;
    now?: string;
    reason?: AutoHiddenReason;
  } = {},
): Promise<AuthorNoticeOutcome> {
  const config = options.config ?? moderationConfig();
  const now = options.now ?? new Date().toISOString();
  const reason = options.reason ?? "reporters";
  const kind: ModerationNoticeKind = reason === "ai" ? "workAutoHiddenAi" : "workAutoHidden";
  const outcome: AuthorNoticeOutcome = { inAppSent: false, emailSent: false };
  try {
    outcome.inAppSent = await storeModerationNotice(work.authorId, kind, {
      workId: work.workId, occurredAt: now,
    });
    const user = await getUser(work.authorId);
    const email = user?.contactEmail;
    if (email) {
      const slot = await claimTargetSlot(`${Keys.work(work.workId).pk}#AUTHOR_AUTO_HIDDEN`, config, Date.parse(now));
      if (slot) {
        const mail = authorAutoHiddenMail(work.title, reason);
        outcome.emailSent = await sendAuthorMail(email, mail.subject, mail.text, config, options.createSender, Date.parse(now));
      }
    }
    if (outcome.inAppSent || outcome.emailSent) await markWorkNotified(work.workId, now);
  } catch (error) {
    console.warn("Author auto-hide notice skipped", error instanceof Error ? error.name : "UnknownError");
  }
  return outcome;
}

/**
 * Notifies the author when posting was suspended (automatic at the strike
 * threshold, or a moderator's decision). Never throws.
 */
export async function notifyAuthorSuspended(
  userId: string,
  strikeCount: number,
  options: {
    config?: ModerationConfig;
    createSender?: (apiKey: string, config: ModerationConfig) => AuthorMailSender;
    now?: string;
  } = {},
): Promise<AuthorNoticeOutcome> {
  const config = options.config ?? moderationConfig();
  const now = options.now ?? new Date().toISOString();
  const outcome: AuthorNoticeOutcome = { inAppSent: false, emailSent: false };
  try {
    outcome.inAppSent = await storeModerationNotice(userId, "postingSuspended", { occurredAt: now });
    const user = await getUser(userId);
    const email = user?.contactEmail;
    if (email) {
      const slot = await claimTargetSlot(`USER#${userId}#AUTHOR_SUSPENDED`, config, Date.parse(now));
      if (slot) {
        const mail = authorSuspendedMail(strikeCount);
        outcome.emailSent = await sendAuthorMail(email, mail.subject, mail.text, config, options.createSender, Date.parse(now));
      }
    }
    if (outcome.inAppSent || outcome.emailSent) {
      try {
        await ddb.send(new UpdateCommand({
          TableName: tableName(), Key: Keys.user(userId),
          UpdateExpression: "SET moderationSuspendNotifiedAt = :now",
          ConditionExpression: "itemType = :user",
          ExpressionAttributeValues: { ":user": TABLE_ITEM_TYPE.User, ":now": now },
        }));
      } catch { /* Best effort. */ }
    }
  } catch (error) {
    console.warn("Author suspension notice skipped", error instanceof Error ? error.name : "UnknownError");
  }
  return outcome;
}

// --- Admin follow-up messages ------------------------------------------------------

export interface AdminMessageInput {
  toUserId: string;
  by: string;
  kind: ModerationMessageKind;
  message: string;
  workId?: string;
  workTitle?: string;
  config?: ModerationConfig;
  createSender?: (apiKey: string, config: ModerationConfig) => AuthorMailSender;
  now?: string;
}

export interface AdminMessageOutcome {
  messageId: string;
  inAppSent: boolean;
  emailSent: boolean;
}

/**
 * Sends a follow-up message from the admin page to an author: stored for
 * the admin's history, shown as an in-app notice, and mailed at the same
 * time when the author has a contact email.
 */
export async function sendAdminMessageToAuthor(
  input: AdminMessageInput,
): Promise<AdminMessageOutcome> {
  const config = input.config ?? moderationConfig();
  const now = input.now ?? new Date().toISOString();
  const message = input.message.trim();
  const user = await getUser(input.toUserId);
  if (!user) notFound("アカウントが見つかりません");
  const messageId = randomUUID();
  const item: ModerationMessageItem = {
    itemType: TABLE_ITEM_TYPE.ModerationMessage,
    pk: `USER#${input.toUserId}`,
    sk: `MODERATION_MESSAGE#${now}#${messageId}`,
    messageId,
    toUserId: input.toUserId,
    kind: input.kind,
    message,
    ...(input.workId ? { workId: input.workId } : {}),
    ...(input.workTitle ? { workTitle: input.workTitle } : {}),
    sentAt: now,
    sentBy: input.by,
    inAppSent: false,
    emailSent: false,
  };
  const inAppSent = await storeModerationNotice(input.toUserId, "moderationFollowUp", {
    workId: input.workId, message, occurredAt: now,
  });
  let emailSent = false;
  const email = user.contactEmail;
  if (email) {
    const mail = authorFollowUpMail(input.kind, message, input.workTitle);
    emailSent = await sendAuthorMail(email, mail.subject, mail.text, config, input.createSender, Date.parse(now));
  }
  item.inAppSent = inAppSent;
  item.emailSent = emailSent;
  await ddb.send(new PutCommand({ TableName: tableName(), Item: item }));
  return { messageId, inAppSent, emailSent };
}

/** Messages an admin sent to one author, newest first. */
export async function listAdminMessagesToAuthor(
  userId: string,
  limit = 20,
): Promise<ModerationMessageItem[]> {
  const result = await ddb.send(new QueryCommand({
    TableName: tableName(),
    KeyConditionExpression: "pk = :pk AND begins_with(sk, :prefix)",
    ExpressionAttributeValues: { ":pk": `USER#${userId}`, ":prefix": "MODERATION_MESSAGE#" },
    ScanIndexForward: false,
    Limit: limit,
    ConsistentRead: true,
  }));
  return ((result.Items ?? []) as ModerationMessageItem[])
    .filter((item) => item.itemType === TABLE_ITEM_TYPE.ModerationMessage);
}
