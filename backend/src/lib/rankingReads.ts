import {
  BatchGetCommand,
  type BatchGetCommandInput,
  type BatchGetCommandOutput,
} from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "./dynamo";
import {
  periodPartitionOf, type BookmarkPeriod, type PeriodMetric,
} from "./periodBookmarkRanking";
import { queryPlazaIndex, readWorksById } from "./plazaIndexes";
import type { WorkItem } from "./types";
import { TABLE_ITEM_TYPE } from "./types";

/**
 * Reads shared by the ranking pages and the ranking missions. Kept free of
 * the API's auth and block helpers so the scheduled job that settles the
 * missions bundles only DynamoDB.
 */

/** The rankings show the public Top 50. */
export const TOP_LIMIT = 50;

/** Whether a work may appear in a ranking: published to the plaza, not
 * hidden by moderation and public or unlisted on YouTube (private and
 * scheduled works are not; the ranking is NIARIM's own, so plaza-only
 * works rank too, decided 2026-12-12). */
export function isRankingVisible(work: WorkItem | undefined): work is WorkItem {
  return Boolean(work &&
    work.itemType === TABLE_ITEM_TYPE.Work &&
    work.isNiarimPublished && !work.moderationHidden &&
    (work.youtubePrivacyStatus === "public" ||
     work.youtubePrivacyStatus === "unlisted"));
}

/** Primary-key reads are required to avoid leaking titles of works that
 * have just become private. A GSI alone is insufficient. Strongly
 * consistent by default; `"list"` reads eventually consistently with the
 * works hidden in the last minutes read again strongly (readWorksById), so
 * a hidden work never comes back either. */
export async function publicWorksById(
  workIds: string[], consistent: true | "list" = true,
): Promise<Map<string,WorkItem>> {
  if (!workIds.length) return new Map();
  if (consistent === "list") {
    const found = new Map<string,WorkItem>();
    for (const item of (await readWorksById(workIds, { consistent: "list" })).values()) {
      const work = item as WorkItem;
      if (isRankingVisible(work)) found.set(work.workId, work);
    }
    return found;
  }
  const table = tableName();
  let requests: BatchGetCommandInput["RequestItems"] = {
    [table]: {Keys: workIds.map(Keys.work), ConsistentRead: true},
  };
  const found = new Map<string,WorkItem>();
  for (let retry=0; retry<4 && requests && Object.keys(requests).length; retry++) {
    const result: BatchGetCommandOutput = await ddb.send(new BatchGetCommand({RequestItems:requests}));
    for (const item of result.Responses?.[table] ?? []) {
      const work=item as WorkItem;
      if (isRankingVisible(work)) found.set(work.workId,work);
    }
    requests=result.UnprocessedKeys;
  }
  if (requests && Object.keys(requests).length) {
    throw new Error("Ranking BatchGet did not complete; retry the request");
  }
  return found;
}

/** A work of a ranking and its score (period bookmarks, all-time bookmarks,
 * or all-time reposts). */
export interface RankingEntry { work: WorkItem; score: number }

/** Where a ranking is read from: all-time bookmarks, all-time reposts, or a calendar window. */
export type RankingSource =
  | { kind: "all" }
  | { kind: "reposts" }
  | { kind: "period"; period: BookmarkPeriod; windowId: string;
      metric?: PeriodMetric };

/**
 * Walks a ranking from the top and returns its public Top 50 (or the start
 * of it) in ranking order. Each candidate of the index is read again from
 * the table (`consistent`, see publicWorksById; the ranking pages read as a
 * list); hidden, private and deleted works are skipped and do not take a
 * place (their titles are never read into the result).
 *
 * `more(entries)` says how many more works the caller still wants (0 when
 * it has enough). It never asks for more than the Top 50 holds.
 */
export async function readRankingTop(
  source: RankingSource,
  more: (entries: readonly RankingEntry[]) => number,
  consistent: true | "list" = "list",
): Promise<RankingEntry[]> {
  const collected: RankingEntry[] = [];
  const seen = new Set<string>();
  let nextKey: Record<string,string|number>|undefined;
  // Bounded by the public Top 50. Continue past hidden/deleted works; do NOT
  // leak their titles or accidentally let them occupy ranked slots.
  for (let page=0; page<20 && collected.length<TOP_LIMIT; page++) {
    const wanted=Math.min(more(collected),TOP_LIMIT-collected.length);
    if (wanted<=0) break;
    // The ranking index carries the entry's type, work and score.
    const reply=await queryPlazaIndex("ranking",source.kind==="all" ? {
      KeyConditionExpression:"gsi2pk = :pk",
      ExpressionAttributeValues:{":pk":"BOOKMARK_RANKING"},
      ScanIndexForward:false,Limit:wanted,
      ...(nextKey?{ExclusiveStartKey:nextKey}:{}),
    } : source.kind==="reposts" ? {
      KeyConditionExpression:"gsi2pk = :pk AND gsi2sk > :zero",
      ExpressionAttributeValues:{":pk":"REPOST_RANKING",":zero":0},
      ScanIndexForward:false,Limit:wanted,
      ...(nextKey?{ExclusiveStartKey:nextKey}:{}),
    } : {
      KeyConditionExpression:"gsi2pk = :pk AND gsi2sk > :zero",
      ExpressionAttributeValues:{
        ":pk":periodPartitionOf(source.metric ?? "bookmarks",source.period,source.windowId),
        ":zero":0,
      },
      // Rank the highest-scoring 50 first, also for the ascending UI mode.
      ScanIndexForward:false,Limit:wanted,
      ...(nextKey?{ExclusiveStartKey:nextKey}:{}),
    });
    // The all-time bookmark index holds WORK items. Period bookmarks and
    // repost rankings hold compact score items; every candidate is re-read
    // from the table before it can be shown.
    const candidates=source.kind==="all"
      ? reply.items.flatMap(x=>typeof x.workId==="string"
        ? [{workId:x.workId,score:undefined as number|undefined}] : [])
      : reply.items.flatMap(x=>(x.itemType==="BOOKMARK_PERIOD_SCORE" ||
          x.itemType==="REPOST_PERIOD_SCORE" ||
          x.itemType==="REPOST_RANKING_SCORE") &&
          typeof x.workId==="string" && Number.isSafeInteger(x.score) && x.score!>0
        ? [{workId:x.workId,score:x.score as number|undefined}] : []);
    const byId=await publicWorksById([...new Set(candidates.map(x=>x.workId)
      .filter(id=>/^[A-Za-z0-9_-]{11}$/.test(id)))],consistent);
    for(const candidate of candidates) {
      const work=byId.get(candidate.workId);
      // A work moved between two pages of the index is taken once.
      if(!work || seen.has(work.workId))continue;
      seen.add(work.workId);
      const score=candidate.score ?? (Number.isFinite(work.bookmarkCount)
        ? Math.max(0,Math.floor(work.bookmarkCount)) : 0);
      collected.push({work,score});
      if(collected.length>=TOP_LIMIT)break;
    }
    nextKey=reply.lastEvaluatedKey as Record<string,string|number>|undefined;
    if(!nextKey)break;
  }
  return collected;
}

/**
 * The first `needed` ranked works of a daily/weekly/monthly/yearly window, in
 * ranking order, with their bookmarks in the window (what the ranking
 * missions settle on). Read strongly: it decides rewards, and it runs only
 * a few times a day.
 */
export async function periodRankingEntries(
  period: BookmarkPeriod, windowId: string, needed: number,
): Promise<RankingEntry[]> {
  return readRankingTop({kind:"period",period,windowId},
    (entries)=>needed-entries.length,true);
}
