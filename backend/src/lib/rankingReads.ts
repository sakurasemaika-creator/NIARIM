import {
  BatchGetCommand, QueryCommand,
  type BatchGetCommandInput,
  type BatchGetCommandOutput,
} from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "./dynamo";
import { bookmarkPeriodPartitionOf, type BookmarkPeriod } from "./periodBookmarkRanking";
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
 * hidden by moderation and public on YouTube (unlisted works are not). */
export function isRankingVisible(work: WorkItem | undefined): work is WorkItem {
  return Boolean(work &&
    work.itemType === TABLE_ITEM_TYPE.Work &&
    work.isNiarimPublished && !work.moderationHidden &&
    work.youtubePrivacyStatus === "public");
}

/** Strongly consistent primary-key reads are required to avoid leaking titles
 * of works that have just become private. A GSI alone is insufficient. */
export async function publicWorksById(workIds: string[]): Promise<Map<string,WorkItem>> {
  if (!workIds.length) return new Map();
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

/**
 * The first `needed` ranked works of a daily/weekly/monthly/yearly window, in
 * ranking order, with their bookmarks in the window. Hidden, private and
 * deleted works are skipped (their titles are never read into the result),
 * and so are works by authors in `blocked`.
 */
export async function periodRankingEntries(
  period: BookmarkPeriod, windowId: string, needed: number,
  blocked: ReadonlySet<string> = new Set(),
): Promise<Array<{work: WorkItem; score: number}>> {
  const partition=bookmarkPeriodPartitionOf(period,windowId);
  const collected: Array<{work: WorkItem; score: number}> = [];
  let nextKey: Record<string,string|number>|undefined;
  // Bounded by the public Top 50. Continue past hidden/deleted works; do NOT
  // leak their titles or accidentally let them occupy ranked slots.
  for (let page=0; page<20 && collected.length<needed; page++) {
    const reply=await ddb.send(new QueryCommand({
      TableName:tableName(),IndexName:"GSI2",
      KeyConditionExpression:"gsi2pk = :pk AND gsi2sk > :zero",
      ExpressionAttributeValues:{":pk":partition,":zero":0},
      // Rank the highest-scoring 50 first, also for the ascending UI mode.
      ScanIndexForward:false,
      Limit:needed-collected.length,
      ...(nextKey?{ExclusiveStartKey:nextKey}:{}),
    }));
    const entries=(reply.Items??[]) as Array<{
      itemType:string;workId:string;score:number;
    }>;
    const valid=entries.filter(x=>x.itemType==="BOOKMARK_PERIOD_SCORE" &&
      typeof x.workId==="string" && Number.isSafeInteger(x.score) && x.score>0);
    const byId=await publicWorksById([...new Set(valid.map(x=>x.workId))]);
    for(const entry of valid) {
      const work=byId.get(entry.workId);
      if(!work || blocked.has(work.authorId))continue;
      collected.push({work,score:entry.score});
      if(collected.length>=needed)break;
    }
    nextKey=reply.LastEvaluatedKey as Record<string,string|number>|undefined;
    if(!nextKey)break;
  }
  return collected;
}
