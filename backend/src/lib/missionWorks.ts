import type { WorkItem } from "./types";

/**
 * Whether a work counts toward the creator missions (the per-work bookmark,
 * repost and ranking missions, the work-count missions and the Home drawer's
 * attention marker): the author's own work, published on NIARIM, not hidden
 * by moderation and not private or deleted on YouTube.
 *
 * This is the rule the public bookmark and repost routes use to accept a
 * bookmark or a repost (unlisted works included), so a work earns only from
 * bookmarks and reposts people can add. A hidden work earns nothing while it
 * is hidden; when a moderator shows it again it counts from its numbers at
 * that time. Other people cannot bookmark or repost a hidden work, so those
 * numbers hold nothing from the hidden period beyond the author's own
 * bookmark, which the author may also add while it is shown.
 */
export function countsForCreatorMissions(
  work: unknown, ownerId: string,
): work is WorkItem {
  return isOwnPostedWork(work, ownerId) && !(work as WorkItem).moderationHidden;
}

/**
 * The author's own work posted on NIARIM and not private or deleted on
 * YouTube, hidden by moderation or not. The mission list uses it to keep
 * showing a hidden work's settled ranking places as not claimable; anything
 * that counts or pays uses [countsForCreatorMissions].
 */
export function isOwnPostedWork(work: unknown, ownerId: string): work is WorkItem {
  const w = work as Partial<WorkItem> | undefined;
  return w?.itemType === "WORK" &&
    w.authorId === ownerId &&
    w.isNiarimPublished === true &&
    w.youtubePrivacyStatus !== "private" &&
    w.youtubePrivacyStatus !== "deleted" &&
    w.gsi2pk === "BOOKMARK_RANKING";
}

/**
 * [countsForCreatorMissions] as a DynamoDB condition on the work item, for
 * the claim transaction (so a hide or an unpublish that races the claim
 * cancels the payout). Use with [creatorMissionWorkConditionValues].
 */
export const CREATOR_MISSION_WORK_CONDITION =
  "itemType = :workType AND authorId = :author " +
  "AND isNiarimPublished = :published " +
  "AND (attribute_not_exists(moderationHidden) OR moderationHidden = :notHidden) " +
  "AND youtubePrivacyStatus <> :private " +
  "AND youtubePrivacyStatus <> :deleted " +
  "AND gsi2pk = :bookmarkRank";

export function creatorMissionWorkConditionValues(ownerId: string) {
  return {
    ":workType": "WORK",
    ":author": ownerId,
    ":published": true,
    ":notHidden": false,
    ":private": "private",
    ":deleted": "deleted",
    ":bookmarkRank": "BOOKMARK_RANKING",
  };
}
