import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { QueryCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName } from "../../lib/dynamo";
import { ok, badRequest } from "../../lib/response";
import { requestedPageSize } from "../../lib/pagination";
import { currentWindowId } from "../../lib/ranking";
import { isBookmarkPeriod } from "../../lib/periodBookmarkRanking";
import type { BookmarkPeriod } from "../../lib/periodBookmarkRanking";
import { periodRankingEntries, publicWorksById, TOP_LIMIT } from "../../lib/rankingReads";
import type { WorkItem } from "../../lib/types";
import { blockedFromViewer } from "./blocks";
import { withAuthors } from "../../lib/authorProfiles";
import { toPublicWork } from "./_publicWork";

/**
 * All-time: total ACTIVE NIARIM bookmarks.
 * Daily/weekly/monthly/yearly: ACTIVE NEW bookmarks made in that JST calendar
 * window. No YouTube views/likes/comments are used as ranking signals.
 *
 * Period scores are updated in the very same transaction as bookmark toggles,
 * and queried from independent partitions on the existing GSI2. This avoids
 * four new GSI capacities and never returns synthetic ranking data.
 */
export async function getRanking(event: APIGatewayProxyEventV2, period: string) {
  const qp = event.queryStringParameters ?? {};
  const limit = requestedPageSize(qp.limit);
  const ascending = qp.ascending === "true";
  if (period === "all" || period === "bookmarks") {
    const { offset } = rankingCursor(qp.cursor, limit);
    const blocked = await blockedFromViewer(event);
    return getBookmarkRanking(offset, limit, ascending, blocked);
  }
  if (isBookmarkPeriod(period)) {
    const { offset, windowId } = rankingCursor(qp.cursor, limit, period);
    const blocked = await blockedFromViewer(event);
    return getPeriodBookmarkRanking(period, windowId, offset, limit, ascending, blocked);
  }
  badRequest("ランキング期間が不正です", "INVALID_RANKING_PERIOD");
}

const WINDOW_ID_FORMAT: Record<BookmarkPeriod, RegExp> = {
  daily: /^\d{8}$/, weekly: /^\d{4}W\d{2}$/, monthly: /^\d{6}$/, yearly: /^\d{4}$/,
};

/**
 * A page cursor is the offset into the Top 50, and for a calendar period also
 * the window the first page was read from ("25.20261227"). A second page read
 * after JST midnight (or a Monday, the 1st, New Year) continues the list the
 * reader is looking at instead of starting the next window's list half way.
 * A plain number (the cursor of older servers) reads the current window.
 */
function rankingCursor(raw: string | undefined, limit: number, period?: BookmarkPeriod) {
  const current = period ? currentWindowId(period, new Date()) : undefined;
  if (raw === undefined) return { offset: 0, windowId: current };
  const match = /^(\d{1,2})(?:\.([0-9W]{4,8}))?$/.exec(raw);
  const offset = match ? Number(match[1]) : NaN;
  const windowId = match?.[2] ?? current;
  if (!match || offset > TOP_LIMIT || offset % limit !== 0 ||
      (match[2] !== undefined && (!period || !WINDOW_ID_FORMAT[period].test(match[2]) ||
        match[2] > current!))) {
    badRequest("ランキングのページカーソルが不正です", "INVALID_PAGE_CURSOR");
  }
  return { offset, windowId };
}

/**
 * How many public works a page needs: the page and one more (to know whether
 * another page follows). Smallest-first reverses the whole Top 50, so it reads
 * all of it. Each work is a strongly consistent read, so a short page (the
 * website asks for 9) no longer reads all 50.
 */
function worksNeeded(offset: number, limit: number, ascending: boolean): number {
  return ascending ? TOP_LIMIT : Math.min(TOP_LIMIT, offset + limit + 1);
}

async function getPeriodBookmarkRanking(
  period: BookmarkPeriod, windowId: string | undefined, offset: number, limit: number,
  ascending: boolean, blocked: Set<string>,
) {
  const window=windowId ?? currentWindowId(period,new Date());
  const collected=(await periodRankingEntries(
    period,window,worksNeeded(offset,limit,ascending),blocked,
  )).map(({work,score})=>({...toPublicWork(work),periodBookmarkCount:score}));
  const ordered = ascending ? [...collected].reverse() : collected;
  return ok({
    period,metric:"periodBookmarks",windowId:window,
    works:await withAuthors(ordered.slice(offset,offset+limit)),
    nextCursor:offset+limit<ordered.length?`${offset+limit}.${window}`:null,
  });
}

/** Visibility-only bulk check for an ALREADY displayed ranking snapshot.
 * Missing/private/deleted all return false. No hidden title or existence leak.
 * The browser/app keeps the original slot number, but redacts it immediately.
 */
export async function getRankingVisibility(event: APIGatewayProxyEventV2) {
  const input = event.queryStringParameters?.ids;
  if (typeof input !== "string" || input.length > 600) {
    badRequest("作品ID一覧が不正です", "INVALID_RANKING_VISIBILITY_IDS");
  }
  const ids = input.split(",");
  if (ids.length < 1 || ids.length > 50 ||
      ids.some(id => !/^[A-Za-z0-9_-]{11}$/.test(id)) ||
      new Set(ids).size !== ids.length) {
    badRequest("作品ID一覧が不正です", "INVALID_RANKING_VISIBILITY_IDS");
  }
  const works = await publicWorksById(ids);
  const blocked = await blockedFromViewer(event);
  return ok({visibility: Object.fromEntries(ids.map(id => {
    const work = works.get(id);
    return [id, !!work && !blocked.has(work.authorId)];
  }))});
}

export async function getAllTimePublicWorks(
  blocked = new Set<string>(), needed = TOP_LIMIT,
): Promise<WorkItem[]> {
  const collected: WorkItem[] = [];
  let nextKey: Record<string,string|number>|undefined;
  // GSI2 can lag publication changes. NEVER expose cached GSI metadata
  // without a strongly consistent Work META read. Fill hidden gaps only
  // when building a NEW ranking response; never mutate a client's snapshot.
  for (let page=0; page<20 && collected.length<needed; page++) {
    const result=await ddb.send(new QueryCommand({
      TableName:tableName(),
      IndexName:"GSI2",
      KeyConditionExpression:"gsi2pk = :pk",
      ExpressionAttributeValues:{":pk":"BOOKMARK_RANKING"},
      ScanIndexForward:false,
      Limit:needed-collected.length,
      ...(nextKey?{ExclusiveStartKey:nextKey}:{}),
    }));
    const candidates=(result.Items??[]) as WorkItem[];
    const byId=await publicWorksById([...new Set(candidates.map(x=>x.workId)
      .filter((id):id is string => typeof id==="string" &&
          /^[A-Za-z0-9_-]{11}$/.test(id)))]);
    for(const candidate of candidates) {
      const actual=byId.get(candidate.workId);
      if(actual && !blocked.has(actual.authorId))collected.push(actual);
      if(collected.length>=needed)break;
    }
    nextKey=result.LastEvaluatedKey as Record<string,string|number>|undefined;
    if(!nextKey)break;
  }
  return collected;
}

async function getBookmarkRanking(offset:number,limit:number,ascending:boolean,blocked:Set<string>) {
  const ordered = await getAllTimePublicWorks(blocked, worksNeeded(offset, limit, ascending));
  const sorted = ascending ? [...ordered].reverse() : ordered;
  const page = sorted.slice(offset, offset+limit);
  return ok({
    period:"bookmarks",metric:"bookmarks",
    works:await withAuthors(page.map(toPublicWork)),
    nextCursor:offset+limit<sorted.length?String(offset+limit):null,
  });
}
