import { AD_PLACEMENT_BENEFITS, INDIVIDUAL_BENEFITS } from "./coinBenefitProposal";
import type { BenefitDuration } from "./coinBenefitProposal";

/**
 * When an Opal entitlement starts and ends, when another entitlement that
 * covers it is added (the owner's decision, 2026-12-01):
 *
 * - Full Premium covers every single benefit; All Ads covers the four ad
 *   placements; a Google Play subscription covers every Opal entitlement.
 * - When a covering entitlement gains time [start, end), each covered
 *   entitlement still running after `start` keeps the part it had left:
 *   it is moved past the new time (its end moves by `end - start`; a covered
 *   entitlement that had not started yet starts that much later too).
 * - A covered entitlement bought while something covering it is active
 *   starts when the covering one ends.
 *
 * Calendar months are counted on the buyer's wall clock (their UTC offset at
 * the time of buying) and keep the day of the month the run started on, so
 * one month bought on the 1st at 05:00 in Japan runs to the 1st of the next
 * month at 05:00, and a 31st run goes 31 Jan → 28 Feb → 31 Mar.
 */
export type ScheduledEntitlement = (typeof INDIVIDUAL_BENEFITS)[number] | "fullPremium";

export interface EntitlementSpan {
  expiresAtEpochMs: number;
  /** Start of the current run (may be in the future when it waits). */
  activeSinceEpochMs?: number;
  /** Day of the month (1-31) a run counted in months keeps. */
  monthAnchorDay?: number;
}

const MIN_OFFSET = -12 * 60;
const MAX_OFFSET = 14 * 60;

/** A UTC offset in minutes sent by the app, or 0 when it is missing. */
export function parseUtcOffsetMinutes(value: unknown): number | null {
  if (value === undefined) return 0;
  if (typeof value !== "number" || !Number.isSafeInteger(value) ||
      value < MIN_OFFSET || value > MAX_OFFSET) {
    return null;
  }
  return value;
}

/** The entitlements [covering] covers (not itself). */
export function coveredBy(covering: ScheduledEntitlement): ScheduledEntitlement[] {
  // INDIVIDUAL_BENEFITS is the single benefits only: All Ads is a bundle of
  // its own, and Full Premium covers it too, so its time left moves past
  // Full Premium like every single benefit's.
  if (covering === "fullPremium") return [...INDIVIDUAL_BENEFITS, "allAds"];
  if (covering === "allAds") return [...AD_PLACEMENT_BENEFITS];
  return [];
}

/** The Opal entitlements that cover [target]. */
export function coveringOf(target: ScheduledEntitlement): ScheduledEntitlement[] {
  if (target === "fullPremium") return [];
  if ((AD_PLACEMENT_BENEFITS as readonly string[]).includes(target)) {
    return ["allAds", "fullPremium"];
  }
  return ["fullPremium"];
}

function lastDayOfMonth(year: number, month: number): number {
  return new Date(Date.UTC(year, month + 1, 0)).getUTCDate();
}

/** The day of the month of [epochMs] on a wall clock [offsetMinutes] ahead of UTC. */
export function wallDay(epochMs: number, offsetMinutes: number): number {
  return new Date(epochMs + offsetMinutes * 60_000).getUTCDate();
}

/**
 * [start] plus [quantity] hours, days, weeks or calendar months. Months are
 * counted on the wall clock [offsetMinutes] ahead of UTC; [anchorDay] is the
 * day the run keeps when [start] is on its schedule (a shorter month clamps).
 */
export function addPeriod(
  start: number, duration: BenefitDuration, quantity: number,
  offsetMinutes = 0, anchorDay?: number,
): number {
  if (!Number.isSafeInteger(start) || start < 0 ||
      !Number.isSafeInteger(quantity) || quantity < 1 || quantity > 120 ||
      !Number.isSafeInteger(offsetMinutes) ||
      offsetMinutes < MIN_OFFSET || offsetMinutes > MAX_OFFSET) {
    throw new Error("Invalid entitlement period");
  }
  if (duration !== "month") {
    const unit = duration === "hour" ? 3_600_000
      : duration === "day" ? 86_400_000
      : duration === "week" ? 604_800_000 : 0;
    if (!unit) throw new Error("Invalid entitlement duration");
    const out = start + quantity * unit;
    if (!Number.isSafeInteger(out)) throw new Error("Entitlement expiry overflow");
    return out;
  }
  const offsetMs = offsetMinutes * 60_000;
  const wall = new Date(start + offsetMs);
  const year = wall.getUTCFullYear();
  const month = wall.getUTCMonth();
  const day = wall.getUTCDate();
  // The run's own day is kept only when the start is on its schedule (the
  // anchor day, or the end of a month too short for it).
  const onSchedule = anchorDay !== undefined &&
    Number.isSafeInteger(anchorDay) && anchorDay >= 1 && anchorDay <= 31 &&
    day === Math.min(anchorDay, lastDayOfMonth(year, month));
  const keepDay = onSchedule ? anchorDay! : day;
  const n = year * 12 + month + quantity;
  const targetYear = Math.floor(n / 12);
  const targetMonth = n % 12;
  const out = Date.UTC(targetYear, targetMonth,
    Math.min(keepDay, lastDayOfMonth(targetYear, targetMonth)),
    wall.getUTCHours(), wall.getUTCMinutes(), wall.getUTCSeconds(),
    wall.getUTCMilliseconds()) - offsetMs;
  if (!Number.isSafeInteger(out)) throw new Error("Entitlement expiry overflow");
  return out;
}

/** The new span of a bought entitlement, from what it and its coverers have now. */
export function plannedSpan(input: {
  now: number;
  current?: EntitlementSpan;
  coveringEnds: number[];
  duration: BenefitDuration;
  quantity: number;
  offsetMinutes: number;
}): EntitlementSpan & { start: number } {
  const { now, current, duration, quantity, offsetMinutes } = input;
  const running = current !== undefined && current.expiresAtEpochMs > now;
  const coveredUntil = Math.max(
    0, ...input.coveringEnds.filter(end => end > now));
  const start = Math.max(now, running ? current!.expiresAtEpochMs : 0,
    coveredUntil);
  const continues = running && start === current!.expiresAtEpochMs;
  const anchor = continues ? current!.monthAnchorDay : undefined;
  const expiresAtEpochMs = addPeriod(start, duration, quantity,
    offsetMinutes, anchor);
  const activeSinceEpochMs = continues
    ? current!.activeSinceEpochMs
    : start;
  const monthAnchorDay = duration === "month"
    ? (continues && anchor !== undefined ? anchor : wallDay(start, offsetMinutes))
    : (continues ? current!.monthAnchorDay : undefined);
  return {
    start, expiresAtEpochMs,
    ...(activeSinceEpochMs === undefined ? {} : { activeSinceEpochMs }),
    ...(monthAnchorDay === undefined ? {} : { monthAnchorDay }),
  };
}

/**
 * A covered entitlement after its coverer gained [start, start + gained):
 * the part left after `start` moves past the new time. Unchanged (null)
 * when it ends by `start`.
 */
export function movedPast(
  span: EntitlementSpan, start: number, gained: number,
): EntitlementSpan | null {
  if (gained <= 0 || span.expiresAtEpochMs <= start) return null;
  const expiresAtEpochMs = span.expiresAtEpochMs + gained;
  const since = span.activeSinceEpochMs;
  const activeSinceEpochMs = since !== undefined && since >= start
    ? since + gained : since;
  if (!Number.isSafeInteger(expiresAtEpochMs)) {
    throw new Error("Entitlement expiry overflow");
  }
  return {
    expiresAtEpochMs,
    ...(activeSinceEpochMs === undefined ? {} : { activeSinceEpochMs }),
    // Moved by an exact length: the run is no longer on its month schedule.
    ...(span.monthAnchorDay === undefined ? {} : { monthAnchorDay: span.monthAnchorDay }),
  };
}
