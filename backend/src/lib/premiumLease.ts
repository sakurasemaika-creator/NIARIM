/**
 * How long a recorded store subscription may premium-enable the account
 * without the selling store being asked again.
 *
 * The selling platform re-verifies every ~15 minutes while its app runs
 * (the `*PremiumVerifiedUntilEpochMs` lease the verify routes return),
 * and an inactive answer there clears the record at once. The OTHER
 * platform cannot re-verify: the Play purchase token and the Microsoft
 * Store ID key are never stored, so the unified read (GET /me/premium)
 * and the server-side membership tier can only trust the record the
 * selling platform last wrote. Trusting it to the paid-through date
 * meant a refund/revocation on one store kept premium on the other
 * until the term's end (up to a year) if the selling app never ran
 * again. This lease bounds that: premium stands for at most
 * PREMIUM_RECORD_LEASE_MS after the last store verification
 * (`*PremiumCheckedAtMs`), and never past the paid-through date.
 * Opening the selling platform's app re-verifies and renews the lease;
 * a refunded term is cleared there immediately, and everywhere else
 * within the lease.
 */
export const PREMIUM_RECORD_LEASE_MS = 7 * 24 * 60 * 60 * 1000;

export interface PremiumRecordTimes {
  expiresAtEpochMs: unknown;
  verifiedUntilEpochMs: unknown;
  checkedAtMs: unknown;
}

/**
 * The moment until which this record may be trusted, or null when it
 * carries no usable paid term. Rows written before `checkedAtMs` was
 * recorded fall back to their short verification lease, which was
 * itself at most 15 minutes past the check that wrote it.
 */
export function premiumRecordLeaseUntil(
  record: PremiumRecordTimes,
): number | null {
  const expiresAt = record.expiresAtEpochMs;
  if (!Number.isSafeInteger(expiresAt)) return null;
  const checkedAt = record.checkedAtMs;
  if (Number.isSafeInteger(checkedAt) && (checkedAt as number) > 0) {
    return Math.min(
      expiresAt as number,
      (checkedAt as number) + PREMIUM_RECORD_LEASE_MS,
    );
  }
  const verifiedUntil = record.verifiedUntilEpochMs;
  if (!Number.isSafeInteger(verifiedUntil)) return null;
  return Math.min(expiresAt as number, verifiedUntil as number);
}

/** Whether the record premium-enables the account at `now`. */
export function premiumRecordActive(
  record: PremiumRecordTimes,
  now: number,
): boolean {
  const until = premiumRecordLeaseUntil(record);
  return until !== null && until > now;
}
