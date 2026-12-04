import { randomUUID } from "node:crypto";
import { Keys, tableName } from "./dynamo";

/**
 * The double-reward ad chain that follows the daily login bonus.
 *
 * One row per account (`USER#{id}` / `LOGIN_AD_DOUBLE`) holds the current
 * single-use ticket, the Japan day it belongs to and the number of double
 * rewards granted on that day. The daily claim writes a fresh row in its own
 * transaction; starting a double ad binds the ticket to the ad session; the
 * verified AdMob callback consumes it, credits twice the base reward in the
 * same transaction and, while the day's count is under the limit, writes the
 * next ticket. Nothing here is a general coin deposit path: every credit
 * still needs a server-issued session and a signed AdMob callback.
 */
export const LOGIN_AD_DOUBLE_ITEM_TYPE = "LOGIN_AD_DOUBLE_V1";
export const LOGIN_AD_DOUBLE_DAILY_LIMIT = 15;
export const LOGIN_AD_DOUBLE_MULTIPLIER = 2;
export const LOGIN_AD_DOUBLE_HISTORY_SOURCE = "rewarded-ad-double";

const UUID_PATTERN = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;
const JST_DAY_PATTERN = /^[0-9]{4}-[0-9]{2}-[0-9]{2}$/;
/** Kept two days past the end of its day, then removed by DynamoDB TTL. */
const ROW_GRACE_SECONDS = 2 * 24 * 3600;

export function isLoginAdTicket(value: unknown): value is string {
  return typeof value === "string" && UUID_PATTERN.test(value);
}

/** The first millisecond of the next Japan day (JST has no daylight saving). */
export function jstDayEndMs(day: string): number {
  if (!JST_DAY_PATTERN.test(day)) throw new Error("Invalid JST day");
  const start = Date.parse(`${day}T00:00:00.000+09:00`);
  if (!Number.isFinite(start)) throw new Error("Invalid JST day");
  return start + 86_400_000;
}

export interface LoginAdDoubleRow {
  ticketId: string | null;
  chainDay: string;
  granted: number;
  expiresAtMs: number;
  sessionNonce: string | null;
}

/** Reads a stored row defensively; anything malformed counts as no chain. */
export function readLoginAdDoubleRow(
  raw: Record<string, unknown> | undefined,
): LoginAdDoubleRow | null {
  if (raw?.itemType !== LOGIN_AD_DOUBLE_ITEM_TYPE) return null;
  const granted = raw.granted;
  const expiresAtMs = raw.expiresAtMs;
  if (typeof raw.chainDay !== "string" || !JST_DAY_PATTERN.test(raw.chainDay) ||
      typeof granted !== "number" || !Number.isSafeInteger(granted) ||
      granted < 0 || granted > LOGIN_AD_DOUBLE_DAILY_LIMIT ||
      typeof expiresAtMs !== "number" || !Number.isSafeInteger(expiresAtMs)) {
    return null;
  }
  return {
    ticketId: isLoginAdTicket(raw.ticketId) ? raw.ticketId : null,
    chainDay: raw.chainDay,
    granted,
    expiresAtMs,
    sessionNonce: typeof raw.sessionNonce === "string" ? raw.sessionNonce : null,
  };
}

/** The Put that starts the day's chain inside the daily claim transaction. */
export function loginAdDoubleChainStart(userId: string, day: string) {
  const ticketId = randomUUID();
  const expiresAtMs = jstDayEndMs(day);
  return {
    ticketId,
    expiresAtMs,
    transactItem: {
      Put: {
        TableName: tableName(),
        Item: {
          ...Keys.loginAdDouble(userId),
          itemType: LOGIN_AD_DOUBLE_ITEM_TYPE,
          ticketId,
          chainDay: day,
          granted: 0,
          expiresAtMs,
          ttl: Math.floor(expiresAtMs / 1000) + ROW_GRACE_SECONDS,
        },
      },
    },
  };
}

/**
 * The step a verified callback may settle as a double reward: the session's
 * ticket must still be the row's ticket, bound to this very session, on the
 * same Japan day, with the count still under the limit.
 */
export function loginAdDoubleStep(
  row: LoginAdDoubleRow | null,
  session: { ticket: unknown; day: unknown; nonce: string },
): { granted: number } | null {
  if (row === null || !isLoginAdTicket(session.ticket) ||
      row.ticketId !== session.ticket || row.sessionNonce !== session.nonce ||
      row.chainDay !== session.day ||
      row.granted >= LOGIN_AD_DOUBLE_DAILY_LIMIT) {
    return null;
  }
  return { granted: row.granted };
}
