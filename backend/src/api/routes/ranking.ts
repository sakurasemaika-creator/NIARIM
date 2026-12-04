import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { ok, badRequest } from "../../lib/response";
import { requestedPageSize } from "../../lib/pagination";
import { currentWindowId } from "../../lib/ranking";
import { isBookmarkPeriod } from "../../lib/periodBookmarkRanking";
import type { BookmarkPeriod } from "../../lib/periodBookmarkRanking";
import {
  publicWorksById, readRankingTop, TOP_LIMIT, type RankingEntry, type RankingSource,
} from "../../lib/rankingReads";
import { sidePlaces } from "../../lib/rankingMissions";
import { isOnSide, plazaSideParam, type PlazaSide } from "../../lib/plazaSide";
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
 *
 * Each work carries `rankingPlace`: its place among the works of its side
 * (landscape or portrait) in the public Top 50, works with the same score
 * sharing the better place. This is the place the ranking missions settle a
 * closed window on (rankingSettlement.ts), so the app, the website and the
 * missions show the same number. Works by authors the viewer blocked are
 * left out of the list but keep their places. `side=landscape|portrait`
 * returns only that side's works (pages and cursors count that side).
 */
export async function getRanking(event: APIGatewayProxyEventV2, period: string) {
  const qp = event.queryStringParameters ?? {};
  const limit = requestedPageSize(qp.limit);
  const ascending = qp.ascending === "true";
  const side = plazaSideParam(qp.side);
  if (period === "all" || period === "bookmarks") {
    const { offset } = rankingCursor(qp.cursor, limit);
    const blocked = await blockedFromViewer(event);
    const shown = await rankingList({ kind: "all" }, offset, limit, ascending, side, blocked);
    return ok({
      period: "bookmarks", metric: "bookmarks",
      ...(side ? { side } : {}),
      works: await withAuthors(shown.page.map(({ work, place }) =>
        ({ ...toPublicWork(work), rankingPlace: place }))),
      nextCursor: shown.more ? String(offset + limit) : null,
    });
  }
  if (isBookmarkPeriod(period)) {
    const { offset, windowId } = rankingCursor(qp.cursor, limit, period);
    const blocked = await blockedFromViewer(event);
    const window = windowId ?? currentWindowId(period, new Date());
    const shown = await rankingList(
      { kind: "period", period, windowId: window }, offset, limit, ascending, side, blocked);
    return ok({
      period, metric: "periodBookmarks", windowId: window,
      ...(side ? { side } : {}),
      works: await withAuthors(shown.page.map(({ work, score, place }) =>
        ({ ...toPublicWork(work), periodBookmarkCount: score, rankingPlace: place }))),
      nextCursor: shown.more ? `${offset + limit}.${window}` : null,
    });
  }
  badRequest("ランキング期間が不正です", "INVALID_RANKING_PERIOD");
}

/**
 * One page of a ranking for a viewer. Reads the Top 50 only as far as the
 * page needs: the page and one more work (to know whether another page
 * follows). Smallest-first reverses the whole list, so it reads all of it.
 * Every work is a strongly consistent read, so a short page (the website
 * asks for 9) does not read all 50. A side list reads at least 10 works at
 * a time, as the other side's works in between are not shown.
 */
async function rankingList(
  source: RankingSource, offset: number, limit: number, ascending: boolean,
  side: PlazaSide | undefined, blocked: ReadonlySet<string>,
) {
  const shows = ({ work }: RankingEntry) => !blocked.has(work.authorId) && isOnSide(work, side);
  const needed = ascending ? TOP_LIMIT : Math.min(TOP_LIMIT, offset + limit + 1);
  const entries = await readRankingTop(source, (got) => {
    const rest = needed - got.filter(shows).length;
    return rest <= 0 ? 0 : side ? Math.max(rest, 10) : rest;
  });
  const placed = sidePlaces(entries.map((entry) => ({
    ...entry, workId: entry.work.workId, authorId: entry.work.authorId,
    isShort: entry.work.isShort === true,
  }))).filter(shows);
  const ordered = ascending ? [...placed].reverse() : placed;
  return {
    page: ordered.slice(offset, offset + limit),
    more: offset + limit < ordered.length,
  };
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
