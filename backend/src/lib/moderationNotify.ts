import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { UpdateCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import { epochSeconds, jstDay, type ModerationConfig } from "./moderation";

/**
 * Mail to the support mailbox about new Work Plaza reports, sent with the
 * Resend HTTP API. Every subject starts with SUBJECT_PREFIX so the owner can
 * filter the mails into their own folder.
 *
 * Throttled so a flood of reports cannot send hundreds of mails: at most one
 * mail per target (work or account) per hour, and at most `mailDailyCap`
 * mails per Japan-time day; the first report over the cap sends a single
 * "多数の通報があります" mail instead. The counters are small TTL items.
 */
export const SUBJECT_PREFIX = "[NIARIM通報]";
export const CHILD_SAFETY_SUBJECT_PREFIX = "[NIARIM通報][児童安全・優先]";
/** Separate safety lane: it does not consume the ordinary 30-mail daily budget. */
export const CHILD_SAFETY_MAIL_DAILY_CAP = 100;
const RESEND_ENDPOINT = "https://api.resend.com/emails";
/**
 * Marks every mail this backend sends. The inquiry mailbox poller
 * (src/batch/inquiryMailPoll.ts) does not copy a mail with this header into
 * the admin page's inquiries (the report notices are not inquiries). The
 * mail itself still reaches the mailbox as usual.
 */
export const SERVICE_MAIL_HEADERS = { "X-Niarim-Origin": "moderation-notice" } as const;
/**
 * The same mark on the admin page's replies to inquiries. A reply goes to
 * the inquirer; if one is ever addressed to support@ or contact@, its copy
 * is not stored as a new inquiry.
 */
export const INQUIRY_REPLY_MAIL_ORIGIN = "inquiry-reply";
const DAY_TTL_SECONDS = 3 * 24 * 3600;

export interface ReportMailFacts {
  target: "work" | "account";
  category?: "child_safety";
  reason: string;
  createdAt: string;
  workTitle?: string;
  youtubeUrl?: string;
  /** Distinct reporters with open reports on the same target. */
  reporterCount: number;
  autoHidden?: "reporters" | "ai";
}

function jstTime(iso: string): string {
  const time = Date.parse(iso);
  if (!Number.isFinite(time)) return iso;
  return new Date(time + 9 * 3_600_000).toISOString().slice(0, 16).replace("T", " ");
}

/** One line, no control characters (the title and reason are user text). */
function oneLine(text: string, max: number): string {
  const flat = text.replace(/[\u0000-\u001f\u007f\u0085\u2028\u2029]+/g, " ").trim();
  return flat.length > max ? `${flat.slice(0, max)}…` : flat;
}

/**
 * The report reason as quoted lines. The reason is user text with line
 * breaks, so quoting every line keeps a crafted reason from forging the
 * mail's own lines (a fake 状態： or 管理ページ： line with a fake URL)
 * ahead of the real ones.
 */
function quotedLines(text: string): string[] {
  const lines = text
    .replace(/\r\n?/g, "\n")
    .replace(/[\u0085\u2028\u2029]/g, "\n")
    .replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]/g, " ")
    .split("\n");
  return lines.map((line) => `> ${line}`);
}

export function reportMail(facts: ReportMailFacts, config: ModerationConfig) {
  const prefix = facts.category === "child_safety" ? CHILD_SAFETY_SUBJECT_PREFIX : SUBJECT_PREFIX;
  const subject = prefix + (facts.target === "work"
    ? `作品「${oneLine(facts.workTitle ?? "", 40)}」への通報（${facts.reporterCount}人）`
    : `アカウントへの通報（${facts.reporterCount}人）`);
  const status = facts.autoHidden === "reporters"
    ? `状態：通報が${facts.reporterCount}人に達したため、確認まで自動で非掲載にしています。`
    : facts.autoHidden === "ai"
      ? "状態：AIが重大と判定したため、確認まで自動で非掲載にしています。"
      : "状態：掲載中（確認待ち）";
  const text = [
    facts.category === "child_safety"
      ? "【児童安全・優先確認】CSAE/CSAMに関する可能性がある通報です。通常の複数通報閾値を待たず、優先して内容を確認してください。"
      : "作品広場に新しい通報がありました。",
    "",
    `対象：${facts.target === "work" ? "作品" : "アカウント"}`,
    ...(facts.target === "work" ? [
      `作品名：${oneLine(facts.workTitle ?? "", 200)}`,
      `YouTube：${facts.youtubeUrl ?? ""}`,
    ] : []),
    "通報の理由：",
    ...quotedLines(facts.reason),
    `未対応の通報をした人数：${facts.reporterCount}人`,
    ...(facts.target === "work" ? [status] : []),
    "",
    `受付日時：${jstTime(facts.createdAt)}（日本時間）`,
    `管理ページ：${config.adminPageUrl}`,
    ...(facts.category === "child_safety" ? [] : ["目安：10営業日以内に対応してください。"]),
  ].join("\n");
  return { subject, text };
}

export function childSafetyFloodMail(config: ModerationConfig) {
  return {
    subject: `${CHILD_SAFETY_SUBJECT_PREFIX}優先通知の上限に達しました`,
    text: [
      "本日（日本時間）の児童安全・優先通知が専用上限に達しました。",
      "児童安全の通報自体は受け付けて保存しています。メール通知が届かない新着もあるため、管理画面の未対応通報を直ちに確認してください。",
      "",
      `管理ページ：${config.adminPageUrl}`,
    ].join("\n"),
  };
}

export function floodMail(config: ModerationConfig) {
  return {
    subject: `${SUBJECT_PREFIX}多数の通報があります`,
    text: [
      "本日（日本時間）の通報のお知らせが上限に達したため、これ以降の通報はメールでお知らせしません。",
      "通報は受け付けて保存しています。管理ページで確認してください。",
      "",
      `管理ページ：${config.adminPageUrl}`,
    ].join("\n"),
  };
}

export type MailSender = (mail: { subject: string; text: string }) => Promise<boolean>;

/** Sends one mail to any address (author notices). Returns false on failure, never throws. */
export type AuthorMailSender = (mail: {
  to: string;
  subject: string;
  text: string;
  /** 送信元。未指定なら `config.notifyFrom`。 */
  from?: string;
  /** `X-Niarim-Origin` の値。未指定なら通報のお知らせ（`moderation-notice`）。 */
  origin?: string;
  /**
   * Resend `Idempotency-Key`: a retry with the same key does not deliver
   * a second copy when the first send succeeded but its record was lost.
   */
  idempotencyKey?: string;
}) => Promise<boolean>;

/**
 * Resend timeout. The inquiry reply runs on the API Lambda (10 second
 * limit) with DynamoDB reads/writes around the send, so the send itself
 * must give up well inside it; the batch notices share the same sender.
 */
export const RESEND_TIMEOUT_MS = 7_000;

export function resendMailSender(apiKey: string, config: ModerationConfig): AuthorMailSender {
  return async ({ to, subject, text, from, origin, idempotencyKey }) => {
    try {
      const response = await fetch(RESEND_ENDPOINT, {
        method: "POST",
        signal: AbortSignal.timeout(RESEND_TIMEOUT_MS),
        headers: {
          Authorization: `Bearer ${apiKey}`,
          "Content-Type": "application/json",
          ...(idempotencyKey ? { "Idempotency-Key": idempotencyKey } : {}),
        },
        body: JSON.stringify({
          from: from ?? config.notifyFrom,
          to: [to],
          subject,
          text,
          headers: origin ? { "X-Niarim-Origin": origin } : SERVICE_MAIL_HEADERS,
        }),
      });
      if (!response.ok) console.warn("Author mail was not accepted", response.status);
      return response.ok;
    } catch (error) {
      console.warn("Author mail failed", error instanceof Error ? error.name : "UnknownError");
      return false;
    }
  };
}

export function resendSender(apiKey: string, config: ModerationConfig): MailSender {
  const sendTo = resendMailSender(apiKey, config);
  return async ({ subject, text }) => sendTo({ to: config.notifyTo, subject, text });
}

/** Claims this target's hourly mail slot. False when a mail went out recently. */
export async function claimTargetSlot(targetPk: string, config: ModerationConfig, now: number): Promise<boolean> {
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.moderationNotice(targetPk),
      UpdateExpression: "SET itemType = :type, lastMailAt = :now, #ttl = :ttl",
      ConditionExpression: "attribute_not_exists(lastMailAt) OR lastMailAt <= :since",
      ExpressionAttributeNames: { "#ttl": "ttl" },
      ExpressionAttributeValues: {
        ":type": "MODERATION_NOTICE", ":now": now,
        ":since": now - config.mailPerTargetIntervalMs,
        ":ttl": epochSeconds(now + config.mailPerTargetIntervalMs) + 3600,
      },
    }));
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

/** Takes one unit of a daily counter on the JST-day item. False at the cap. */
export async function takeDailyUnit(
  counter: "mailCount" | "authorMailCount" | "childSafetyMailCount",
  cap: number,
  now = Date.now(),
): Promise<boolean> {
  if (cap <= 0) return false;
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.moderationDaily(jstDay(new Date(now))),
      UpdateExpression: "SET itemType = :type, #ttl = :ttl ADD #counter :one",
      ConditionExpression: "attribute_not_exists(#counter) OR #counter < :cap",
      ExpressionAttributeNames: { "#ttl": "ttl", "#counter": counter },
      ExpressionAttributeValues: {
        ":type": "MODERATION_DAILY", ":one": 1, ":cap": cap,
        ":ttl": epochSeconds(now) + DAY_TTL_SECONDS,
      },
    }));
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

async function claimChildSafetyFloodNotice(now: number): Promise<boolean> {
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.moderationDaily(jstDay(new Date(now))),
      UpdateExpression: "SET itemType = :type, childSafetyFloodNoticeSentAt = :now, #ttl = :ttl",
      ConditionExpression: "attribute_not_exists(childSafetyFloodNoticeSentAt)",
      ExpressionAttributeNames: { "#ttl": "ttl" },
      ExpressionAttributeValues: {
        ":type": "MODERATION_DAILY", ":now": now, ":ttl": epochSeconds(now) + DAY_TTL_SECONDS,
      },
    }));
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}

async function claimFloodNotice(now: number): Promise<boolean> {
  try {
    await ddb.send(new UpdateCommand({
      TableName: tableName(),
      Key: Keys.moderationDaily(jstDay(new Date(now))),
      UpdateExpression: "SET itemType = :type, floodNoticeSentAt = :now, #ttl = :ttl",
      ConditionExpression: "attribute_not_exists(floodNoticeSentAt)",
      ExpressionAttributeNames: { "#ttl": "ttl" },
      ExpressionAttributeValues: {
        ":type": "MODERATION_DAILY", ":now": now, ":ttl": epochSeconds(now) + DAY_TTL_SECONDS,
      },
    }));
    return true;
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return false;
    throw error;
  }
}


/**
 * A child-safety report uses its own hourly target slot and daily counter.
 * It never consumes the ordinary report-mail budget, so a routine report
 * flood cannot exhaust the quota needed for a CSAE/CSAM concern.
 */
async function notifyChildSafetyReport(
  targetPk: string,
  facts: ReportMailFacts,
  config: ModerationConfig,
  send: MailSender,
  now: number,
): Promise<NotifyOutcome> {
  try {
    if (!await claimTargetSlot(`${targetPk}#CHILD_SAFETY`, config, now)) return "throttled";
    if (!await takeDailyUnit("childSafetyMailCount", CHILD_SAFETY_MAIL_DAILY_CAP, now)) {
      if (!await claimChildSafetyFloodNotice(now)) return "capped";
      return await send(childSafetyFloodMail(config)) ? "child-safety-flood-notice" : "failed";
    }
    return await send(reportMail(facts, config)) ? "sent" : "failed";
  } catch (error) {
    console.warn("Child-safety report mail skipped", error instanceof Error ? error.name : "UnknownError");
    return "failed";
  }
}

export type NotifyOutcome = "sent" | "throttled" | "flood-notice" | "child-safety-flood-notice" | "capped" | "failed" | "disabled";

/**
 * Sends the mail for one new report, within the throttles. Never throws.
 * `send` is undefined when no Resend key is configured (mail is skipped).
 */
export async function notifyNewReport(
  targetPk: string,
  facts: ReportMailFacts,
  config: ModerationConfig,
  send: MailSender | undefined,
  now = Date.now(),
): Promise<NotifyOutcome> {
  if (!send) return "disabled";
  if (facts.category === "child_safety") {
    return notifyChildSafetyReport(targetPk, facts, config, send, now);
  }
  try {
    if (!await claimTargetSlot(targetPk, config, now)) return "throttled";
    if (!await takeDailyUnit("mailCount", config.mailDailyCap, now)) {
      if (!await claimFloodNotice(now)) return "capped";
      return await send(floodMail(config)) ? "flood-notice" : "failed";
    }
    return await send(reportMail(facts, config)) ? "sent" : "failed";
  } catch (error) {
    console.warn("Report mail skipped", error instanceof Error ? error.name : "UnknownError");
    return "failed";
  }
}
