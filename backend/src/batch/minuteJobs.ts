import { handler as releaseScheduledWorks } from "./scheduledRelease";
import { runRankingSettlementStep } from "./rankingSettlement";
import { runYoutubeStatusCheckStep } from "./youtubeStatusCheck";

/** Leave a step for the next tick when less time than this remains. */
const STEP_MIN_REMAINING_MS = 25_000;

/**
 * EventBridge minute tick of the scheduled-release function: releases due
 * scheduled works, then runs one step of the ranking mission settlement
 * (one closed period window, see rankingSettlement.ts) and one page of the
 * daily YouTube status check. The jobs are independent; a failure of one
 * never stops the others, and a release failure is still reported so the
 * tick shows as failed.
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
  const timeLeft = () => {
    const remaining = context?.getRemainingTimeInMillis?.();
    return remaining === undefined || remaining > STEP_MIN_REMAINING_MS;
  };
  if (timeLeft()) {
    try {
      await runRankingSettlementStep();
    } catch (error) {
      console.error("Ranking settlement step failed",
        error instanceof Error ? error.message : String(error));
    }
  }
  if (timeLeft()) {
    try {
      await runYoutubeStatusCheckStep();
    } catch (error) {
      console.error("YouTube status check step failed",
        error instanceof Error ? error.message : String(error));
    }
  }
  if (releaseError) throw releaseError;
}
