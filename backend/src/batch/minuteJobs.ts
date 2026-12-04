import { handler as releaseScheduledWorks } from "./scheduledRelease";
import { runYoutubeStatusCheckStep } from "./youtubeStatusCheck";

/** Leave the status check out when less time than this remains. */
const STATUS_CHECK_MIN_REMAINING_MS = 25_000;

/**
 * EventBridge minute tick of the scheduled-release function: releases due
 * scheduled works, then runs one page of the daily YouTube status check.
 * The two are independent; a failure of one never stops the other, and a
 * release failure is still reported so the tick shows as failed.
 */
export async function handler(
  _event?: unknown,
  context?: { getRemainingTimeInMillis?: () => number },
): Promise<void> {
  let releaseError: unknown;
  try {
    await releaseScheduledWorks();
  } catch (error) {
    releaseError = error;
  }
  const remaining = context?.getRemainingTimeInMillis?.();
  if (remaining === undefined || remaining > STATUS_CHECK_MIN_REMAINING_MS) {
    try {
      await runYoutubeStatusCheckStep();
    } catch (error) {
      console.error("YouTube status check step failed",
        error instanceof Error ? error.message : String(error));
    }
  }
  if (releaseError) throw releaseError;
}
