import { TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import { TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "./dynamo";
import {
  BOOKMARK_PERIODS, bookmarkWindowEndMs, type BookmarkPeriod,
} from "./periodBookmarkRanking";
import type { PlazaSide } from "./plazaSide";
import { TABLE_ITEM_TYPE } from "./types";

/**
 * The notice an author gets when a closed bookmark ranking settles with their
 * work placed in it ("your work placed 10th in the weekly ranking").
 *
 * - One notice per work and window: the row's key is made from the window's
 *   end and an event id of the period, window and work, and it is written
 *   only when it does not exist, so a window settled again (overlapping
 *   ticks, a retry after a failure) adds nothing and pushes nothing.
 * - The row is the plaza's in-app activity (`COMMUNITY_ACTIVITY_V1`, shown
 *   in the notifications screen). With `pushPending` the table stream hands
 *   it to the API function, which sends the push (communityNotifications.ts
 *   `deliver`); the settlement's own function has no push credentials.
 * - A window settled more than a day after it closed (catching up after the
 *   job was stopped) is noted in the app only: a push about an old ranking
 *   is not news, and a catch-up would send many at once.
 * - An account being erased (or erased) gets no notice.
 */
export const RANKING_NOTICE_KIND = "rankingPlaced";
/** The plaza activity row type (communityNotifications.ts `communityActivityType`).
 * Written here as a value so the settlement's function does not load the
 * push sender. */
export const RANKING_NOTICE_ITEM_TYPE = "COMMUNITY_ACTIVITY_V1";
export const RANKING_NOTICE_TTL_DAYS = 30;
export const RANKING_NOTICE_PUSH_WITHIN_MS = 86_400_000;
const DAY_MS = 86_400_000;

export interface RankingNotice {
  owner: string;
  workId: string;
  workTitle?: string;
  period: BookmarkPeriod;
  windowId: string;
  /** The work's place within its side (ties share the better place). */
  place: number;
  side: PlazaSide;
  periodBookmarks: number;
}

export type RankingNoticeOutcome = "stored" | "known" | "accountGone";

export function rankingNoticeEventId(period: BookmarkPeriod, windowId: string, workId: string): string {
  return `ranking_${period}_${windowId}_${workId}`;
}

export async function storeRankingNotice(
  notice: RankingNotice, now = Date.now(),
): Promise<RankingNoticeOutcome> {
  const when = bookmarkWindowEndMs(notice.period, notice.windowId);
  const eventId = rankingNoticeEventId(notice.period, notice.windowId, notice.workId);
  const title = typeof notice.workTitle === "string" ? notice.workTitle.trim() : "";
  try {
    await ddb.send(new TransactWriteCommand({ TransactItems: [
      { Put: {
        TableName: tableName(),
        Item: {
          ...Keys.missionActivity(notice.owner, when, eventId),
          itemType: RANKING_NOTICE_ITEM_TYPE,
          kind: RANKING_NOTICE_KIND,
          eventId,
          occurredAt: new Date(when).toISOString(),
          displayKey: eventId,
          workId: notice.workId,
          ...(title ? { workTitle: title } : {}),
          rankPeriod: notice.period,
          rankWindowId: notice.windowId,
          rankPlace: notice.place,
          rankSide: notice.side,
          periodBookmarks: notice.periodBookmarks,
          ttl: Math.ceil((Math.max(when, now) + RANKING_NOTICE_TTL_DAYS * DAY_MS) / 1000),
          ...(now - when <= RANKING_NOTICE_PUSH_WITHIN_MS ? { pushPending: true } : {}),
        },
        ConditionExpression: "attribute_not_exists(pk)",
      } },
      { ConditionCheck: {
        TableName: tableName(), Key: Keys.user(notice.owner),
        ConditionExpression: "itemType = :user AND attribute_not_exists(erasureReceipt)",
        ExpressionAttributeValues: { ":user": TABLE_ITEM_TYPE.User },
      } },
    ] }));
    return "stored";
  } catch (error) {
    if (error instanceof TransactionCanceledException) {
      const reasons = error.CancellationReasons ?? [];
      if (reasons[1]?.Code === "ConditionalCheckFailed") return "accountGone";
      if (reasons[0]?.Code === "ConditionalCheckFailed") return "known";
    }
    throw error;
  }
}

const PERIODS = new Set<string>(BOOKMARK_PERIODS);

/**
 * The ranking fields of a stored ranking notice: the period, its window, the
 * work's place within its side (1-50) and the side. Undefined when a field
 * is not valid, so the app falls back to a text without them.
 */
export function rankingNoticeFields(row: Record<string, unknown>): {
  period: BookmarkPeriod; windowId: string; place: number; side: PlazaSide;
} | undefined {
  const { rankPeriod, rankWindowId, rankPlace, rankSide } = row;
  if (typeof rankPeriod !== "string" || !PERIODS.has(rankPeriod)) return undefined;
  if (typeof rankWindowId !== "string" ||
      !/^[0-9]{4}(W[0-9]{2}|[0-9]{2}|[0-9]{4})?$/.test(rankWindowId)) return undefined;
  if (typeof rankPlace !== "number" || !Number.isSafeInteger(rankPlace) ||
      rankPlace < 1 || rankPlace > 50) return undefined;
  if (rankSide !== "landscape" && rankSide !== "portrait") return undefined;
  return { period: rankPeriod as BookmarkPeriod, windowId: rankWindowId, place: rankPlace, side: rankSide };
}
