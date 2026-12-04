import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { isBlockedForViewer } from "./blocks";
import { GetCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { TABLE_ITEM_TYPE, type WorkItem, type YoutubeHiddenReason } from "../../lib/types";
import { ok } from "../../lib/response";
import {
  fetchYoutubeStatuses,
  hiddenPlaybackStatus,
  hideWorkForYoutube,
  isHiddenForYoutube,
  pastYoutubeHideGrace,
  restoreWorkFromYoutube,
  youtubeVerdict,
  type YoutubeVerdict,
} from "../../lib/youtubeStatus";

/**
 * Cheap, metadata-free preflight before opening a video. Public YouTube API
 * cannot reliably distinguish a deleted video from a private one: when the
 * ID disappears from videos.list, say unavailable rather than guessing.
 * Network/quota failures are unknown, NEVER "deleted".
 *
 * A definite answer also updates the work the same way the daily YouTube
 * status check does: a plaza work whose video YouTube no longer shows is
 * hidden at once, and a work that check hid comes back once YouTube shows
 * the video again. Both writes are conditional and repeat harmlessly.
 */
export async function getPlaybackStatus(workId: string, event?: APIGatewayProxyEventV2) {
  if (!/^[a-zA-Z0-9_-]{1,64}$/.test(workId)) {
    return ok({ status: "unavailable" });
  }
  const result = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.work(workId), ConsistentRead: true,
  }));
  const raw = result.Item;
  if (raw?.itemType === "WORK_TOMBSTONE") {
    return ok({ status: "deleted" });
  }
  if (raw?.itemType !== TABLE_ITEM_TYPE.Work) {
    return ok({ status: "unavailable" });
  }
  const work = raw as WorkItem;
  if (event && await isBlockedForViewer(event, work.authorId)) return ok({ status: "unavailable" });
  if (work.youtubePrivacyStatus === "deleted") return ok({ status: "deleted" });
  if (work.moderationHidden || !work.isNiarimPublished) return ok({ status: "private" });
  const hiddenByCheck = isHiddenForYoutube(work);
  if (work.youtubePrivacyStatus === "private" && !hiddenByCheck) {
    return ok({ status: "private" });
  }

  // A stale cached 'public' flag is insufficient: check YouTube on opening,
  // so removals between ranking fetches do not lead into a player error.
  const apiKey = process.env.YOUTUBE_API_KEY;
  if (!apiKey || apiKey === "REPLACE_ME") {
    return ok({ status: hiddenByCheck ? hiddenPlaybackStatus(work) : "unknown" });
  }
  let verdict: YoutubeVerdict;
  try {
    verdict = youtubeVerdict(
      work.youtubeVideoId,
      await fetchYoutubeStatuses([work.youtubeVideoId], apiKey, 8000),
    );
  } catch {
    return ok({ status: hiddenByCheck ? hiddenPlaybackStatus(work) : "unknown" });
  }

  if (hiddenByCheck) {
    if (verdict.kind === "visible" &&
        await settle(() => restoreWorkFromYoutube(work.workId, verdict.status))) {
      return ok({ status: verdict.embeddable ? "available" : "unavailable" });
    }
    return ok({ status: hiddenPlaybackStatus(work) });
  }
  switch (verdict.kind) {
    case "visible":
      // Embedding-disabled videos are still shown on YouTube, yet the
      // embedded player fails with error 101: unplayable here, not hidden.
      return ok({ status: verdict.embeddable ? "available" : "unavailable" });
    case "private":
      await hideOnAnswer(work, "private");
      return ok({ status: "private" });
    case "unavailable":
      await hideOnAnswer(work, "unavailable");
      return ok({ status: "unavailable" });
    case "missing":
      // Not trusted enough to hide anything, but the player would fail.
      return ok({ status: "unavailable" });
    default:
      return ok({ status: "unknown" });
  }
}

async function hideOnAnswer(work: WorkItem, reason: YoutubeHiddenReason): Promise<void> {
  if (!pastYoutubeHideGrace(work, new Date())) return;
  await settle(() => hideWorkForYoutube(work, reason));
}

/** The viewer's answer never depends on whether the follow-up write worked. */
async function settle(write: () => Promise<boolean>): Promise<boolean> {
  try {
    return await write();
  } catch (error) {
    console.error("playback-status: YouTube visibility write failed",
      error instanceof Error ? error.name : "unknown");
    return false;
  }
}
