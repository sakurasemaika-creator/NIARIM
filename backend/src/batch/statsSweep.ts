import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { LambdaClient, InvokeCommand } from "@aws-sdk/client-lambda";
import {
  GetCommand,
  ScanCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "../lib/dynamo";
import { batchGetVideoStats, type YoutubeVideoStats } from "../lib/youtube";
import { takeYoutubeQuota } from "../lib/youtubeQuotaBudget";
import type { WorkItem } from "../lib/types";
import { TABLE_ITEM_TYPE } from "../lib/types";

/**
 * 再生回数・高評価数・コメント数の29日掃引（YouTube API開発者ポリシー III.E.4）。
 *
 * APIキーで取った統計は30日以内に削除するか取り直さなければならない。
 * そのため作品は、開かれたときの更新（worksPlaybackStatus）と、この掃引
 * のどちらかで、必ず30日以内に取り直される。
 *
 * - 掃引は1時間ごとに走り、テーブルを25件ずつ自己再帰で巡回する
 *   （statsUpdate の全件同期と同じページング方式。読み取りコストを
 *   抑えるため1ページずつ処理する）。
 * - `lastFetchedAt` が29日以上前の作品だけ取り直す。29日で動かすのは、
 *   30日の期限まで1日の余裕を持たせるため。1時間ごとの実行なら、29日を
 *   迎えた作品は遅くとも1時間後には取り直される（1日1回では、29日を迎えた
 *   直後の作品が次の実行までに30日を超える恐れがあるため不十分）。
 * - 取り直しに失敗しても時計はリセットしない（`lastFetchedAt` は成功時
 *   にだけ更新する）。失敗した作品は次の1時間ごとの掃引で再試行する。
 *   同じ呼び出しの中でも、短い間隔で数回やり直す。
 * - それでも取り直せず、期限（最終更新から29日経過した日の23時・
 *   日本時間）を過ぎた作品は、保存されている再生回数・高評価数・
 *   コメント数を属性ごと削除する。期限切れのデータを残さないため。
 *   23時59分では、削除の実行が少し遅れただけで30日の期限を超える
 *   恐れがあるため（最終更新が0時ちょうどの場合、30日の期限は30日目
 *   の0時ちょうど）、1時間の余裕を持たせて23時にする。1日1回の固定
 *   時刻の実行だけには頼らず、1時間ごとの掃引がそのたびに期限を過ぎた
 *   データを消す。消したあとは、次に作品が開かれたときの更新で取り直す。
 * - 再生数のランキング計算（RANKINGSNAPSHOT）はここでは扱わない。
 *   あれは誰も読んでいないため削除したままで、表示する数だけを取り直す。
 *
 * 旧 statsUpdate（毎日全作品を更新する全件同期）はこの掃引に置き換えた。
 * 旧バッチが担っていた他の仕事の行き先：
 * - 予約公開の検知：毎分の scheduledRelease バッチが担っている
 *   （GSI6Scheduled から期限到来の作品だけ確認する）。掃引は予約公開
 *   には触らない。公開状態の更新も、予約公開待ちの作品は対象外とする
 *   （毎分のバッチが `youtubePrivacyStatus === "private"` を条件に
 *   しているため、掃引が先に "public" へ書き換えると公開処理が
 *   動かなくなる）。
 * - 公開 GSI（GSI2/3/4）の補完：掃引が担い続ける。公開中の作品で索引が
 *   欠けているものは、巡回のついでに復旧する（作成時は worksCreate、
 *   公開切替時は worksUpdate、モデレーションの隠し・解除は索引に触らず
 *   読み取り時に弾くため、ここが唯一の修復経路である）。
 */
const PAGE_SIZE = 25;

/**
 * 無限ループ事故を防ぐガード。50万作品 ÷ PAGE_SIZE(25) =
 * 20,000ページ相当を上限の目安とし、余裕を持たせて設定している。
 */
const MAX_PAGES = 25_000;
const MAX_VISIBILITY_CONFLICT_RETRIES = 2;

/** 取り直しの対象になる age：最終更新から29日。 */
export const STALE_AFTER_MS = 29 * 24 * 60 * 60 * 1000;

const JST_OFFSET_MS = 9 * 60 * 60 * 1000;

/**
 * 強制削除の期限：最終更新日の日本時間カレンダーで29日後の日の23時。
 * 例：最終更新が11月1日10時なら、期限は11月30日23時。30日の期限は
 * 12月1日10時なので、それより前に消える。最終更新が11月1日0時ちょうど
 * の場合、30日の期限は12月1日0時ちょうどで、23時なら1時間の余裕がある。
 * 記録なし・不正な日付は期限切れとみなす（期限を過ぎたものとして扱う）。
 */
export function forceDeleteDeadlineMs(
  lastFetchedAt: string | undefined,
): number {
  if (!lastFetchedAt) return 0;
  const fetched = Date.parse(lastFetchedAt);
  if (Number.isNaN(fetched)) return 0;
  const jst = new Date(fetched + JST_OFFSET_MS);
  const deadlineUtcMs = Date.UTC(
    jst.getUTCFullYear(),
    jst.getUTCMonth(),
    jst.getUTCDate() + 29,
    23, 0, 0, 0,
  );
  return deadlineUtcMs - JST_OFFSET_MS;
}
/** 1チャンクの取り直しの試行回数（初回＋リトライ）。 */
export const FETCH_ATTEMPTS = 3;
/** リトライの間隔。テストでは STATS_SWEEP_RETRY_DELAY_MS=0 にする。 */
export function retryDelayMs(): number {
  const raw = Number(process.env.STATS_SWEEP_RETRY_DELAY_MS ?? "60000");
  return Number.isSafeInteger(raw) && raw >= 0 ? raw : 60_000;
}

interface SweepPayload {
  lastEvaluatedKey?: Record<string, unknown>;
  pageIndex?: number;
}

const sleep = (ms: number) =>
  new Promise((resolve) => setTimeout(resolve, ms));

export async function handler(
  event: SweepPayload = {},
  now: Date = new Date(),
): Promise<void> {
  const pageIndex = event.pageIndex ?? 0;
  if (pageIndex >= MAX_PAGES) {
    console.error(
      `統計掃引が最大反復回数（${MAX_PAGES}）に達したため中断します。`,
    );
    return;
  }

  const apiKey = requireEnv("YOUTUBE_API_KEY");

  const scanResult = await ddb.send(
    new ScanCommand({
      TableName: tableName(),
      FilterExpression: "itemType = :type",
      ExpressionAttributeValues: { ":type": TABLE_ITEM_TYPE.Work },
      Limit: PAGE_SIZE,
      ExclusiveStartKey: event.lastEvaluatedKey as never,
    }),
  );

  const works = (scanResult.Items ?? []) as WorkItem[];
  await processPage(works, apiKey, now);

  if (scanResult.LastEvaluatedKey) {
    await invokeSelfAsync({
      lastEvaluatedKey: scanResult.LastEvaluatedKey,
      pageIndex: pageIndex + 1,
    });
    return;
  }

  await ddb.send(
    new UpdateCommand({
      TableName: tableName(),
      Key: Keys.batchState(),
      UpdateExpression:
        "SET itemType = :type, lastCompletedAt = :now, inProgress = :false",
      ExpressionAttributeValues: {
        ":type": "BATCH_STATE",
        ":now": now.toISOString(),
        ":false": false,
      },
    }),
  );
}

async function processPage(
  works: WorkItem[],
  apiKey: string,
  now: Date,
): Promise<void> {
  if (works.length === 0) return;

  const stale = works.filter((work) => isStale(work, now));
  const fresh = works.filter((work) => !isStale(work, now));
  // 取り直しが不要な作品でも、公開中の索引欠けだけは修復する。
  await Promise.all(fresh.map((work) => backfillPublicIndexes(work)));
  if (stale.length === 0) return;

  const chunks = chunk(stale, 50);
  for (const workChunk of chunks) {
    const stats = await fetchStatsWithRetries(
      workChunk.map((w) => w.youtubeVideoId),
      apiKey,
    );
    await Promise.all(
      workChunk.map((work) =>
        refreshWork(work, stats?.get(work.youtubeVideoId), now),
      ),
    );
  }
}

/** 最終更新から29日以上経過（または記録なし）なら取り直しの対象。 */
export function isStale(work: WorkItem, now: Date): boolean {
  return ageMs(work, now) >= STALE_AFTER_MS;
}

/** 期限切れとして数を消す対象かどうか。記録なしは期限切れとみなす。 */
export function isExpired(work: WorkItem, now: Date): boolean {
  return now.getTime() > forceDeleteDeadlineMs(work.lastFetchedAt);
}

function ageMs(work: WorkItem, now: Date): number {
  if (!work.lastFetchedAt) return Number.POSITIVE_INFINITY;
  const fetchedAt = Date.parse(work.lastFetchedAt);
  if (Number.isNaN(fetchedAt)) return Number.POSITIVE_INFINITY;
  return now.getTime() - fetchedAt;
}

/**
 * 1チャンクの統計取得。失敗したら短い間隔でやり直す（初回＋リトライ）。
 * すべて失敗したら undefined を返し、呼び出し元は時計を進めない。
 */
async function fetchStatsWithRetries(
  videoIds: string[],
  apiKey: string,
): Promise<Map<string, YoutubeVideoStats> | undefined> {
  let lastError: unknown;
  for (let attempt = 0; attempt < FETCH_ATTEMPTS; attempt++) {
    // batchGetVideoStatsは統計（専用の枠）に加えて公開状態をvideos.list（通常の
    // 1日の割り当ての1単位）で読む。割り当ての残りが無ければ取り直さない
    // （時計は進めず、期限を過ぎた数は今までどおり消す）。
    if (!await takeYoutubeQuota("system")) return undefined;
    try {
      return await batchGetVideoStats(videoIds, apiKey);
    } catch (error) {
      lastError = error;
      if (attempt + 1 < FETCH_ATTEMPTS) await sleep(retryDelayMs());
    }
  }
  console.warn(
    `統計の取り直しに${FETCH_ATTEMPTS}回失敗しました（${videoIds.length}件）:`,
    lastError,
  );
  return undefined;
}

async function refreshWork(
  work: WorkItem,
  stats: YoutubeVideoStats | undefined,
  now: Date,
  conflictAttempt = 0,
): Promise<void> {
  // 取得できなかった作品（通信失敗・非公開・削除など）は、時計を進めず
  // 数も消さない。ただし期限を超えている場合は数を消す。
  if (!stats ||
    (stats.viewCount === undefined && stats.likeCount === undefined && stats.commentCount === undefined)) {
    if (isExpired(work, now)) await expireCounts(work);
    return;
  }
  const nowIso = now.toISOString();

  // 予約公開待ちの作品の公開状態は毎分の scheduledRelease バッチが
  // 扱うため、掃引では書き換えない（先に "public" にすると公開処理が
  // 動かなくなる）。それ以外の作品は、観測できた公開状態を保存する。
  // "unknown"（APIキーでは見えない非公開・削除）のときは保存値を維持する。
  const pendingScheduledRelease = work.gsi6pk === "SCHEDULED";
  const youtubePrivacyStatus = pendingScheduledRelease ||
      stats.privacyStatus === "unknown"
    ? work.youtubePrivacyStatus
    : stats.privacyStatus;
  const likeCount = stats.likeCount ?? work.likeCount;
  const commentCount = stats.commentCount ?? work.commentCount;
  const viewCount = stats.viewCount ?? work.viewCount;

  // 取れた数だけ書く（片方だけ欠けているとき、もう片方の保存値もなければ
  // その項目は SET に含めない。未定義の値を渡すと更新が失敗するため）。
  const setParts = ["lastFetchedAt = :now", "youtubePrivacyStatus = :status"];
  const values: Record<string, unknown> = {
    ":now": nowIso,
    ":status": youtubePrivacyStatus,
    ":expectedType": TABLE_ITEM_TYPE.Work,
    ":expectedPublished": work.isNiarimPublished,
  };
  if (viewCount !== undefined) {
    setParts.push("viewCount = :views");
    values[":views"] = viewCount;
  }
  if (likeCount !== undefined) {
    setParts.push("likeCount = :likes");
    values[":likes"] = likeCount;
  }
  if (commentCount !== undefined) {
    setParts.push("commentCount = :comments");
    values[":comments"] = commentCount;
  }
  const removes: string[] = [];
  const conditions = [
    "itemType = :expectedType",
    "isNiarimPublished = :expectedPublished",
  ];

  const forcedHidden = youtubePrivacyStatus === "private" ||
    youtubePrivacyStatus === "deleted";
  const isVisible = work.isNiarimPublished && !forcedHidden;
  if (isVisible) {
    appendBackfill(work, setParts, values, conditions);
  } else {
    removes.push(
      "gsi2pk",
      "gsi2sk",
      "gsi3pk",
      "gsi3sk",
      "gsi4pk",
      "gsi4sk",
    );
  }

  const updateExpression =
    `SET ${setParts.join(", ")}` +
    (removes.length ? ` REMOVE ${removes.join(", ")}` : "");

  try {
    await ddb.send(
      new UpdateCommand({
        TableName: tableName(),
        Key: Keys.work(work.workId),
        UpdateExpression: updateExpression,
        ConditionExpression: conditions.join(" AND "),
        ExpressionAttributeValues: values,
      }),
    );
  } catch (error) {
    if (
      error instanceof ConditionalCheckFailedException &&
      conflictAttempt < MAX_VISIBILITY_CONFLICT_RETRIES
    ) {
      const latestResult = await ddb.send(
        new GetCommand({
          TableName: tableName(),
          Key: Keys.work(work.workId),
          ConsistentRead: true,
        }),
      );
      const latestRaw = latestResult.Item;
      // Scan後に作品が削除され墓標へ置換された場合は、墓標をWorkItemとして
      // 再試行しない。統計掃引から完全に除外し、次サイクルのScanにも載らない。
      if (latestRaw?.itemType === TABLE_ITEM_TYPE.Work) {
        await refreshWork(latestRaw as WorkItem, stats, now, conflictAttempt + 1);
      }
      return;
    }
    if (error instanceof ConditionalCheckFailedException) {
      console.warn(
        `作品${work.workId}の統計更新を公開設定競合のためスキップしました`,
      );
      return;
    }
    throw error;
  }
}

/**
 * 期限切れの数を消す。時計（lastFetchedAt）は進めないため、次回の掃引
 * でも取り直しを試みる。開かれたときの更新でも取り直される。
 */
async function expireCounts(work: WorkItem): Promise<void> {
  try {
    await ddb.send(
      new UpdateCommand({
        TableName: tableName(),
        Key: Keys.work(work.workId),
        UpdateExpression: "REMOVE viewCount, likeCount, commentCount",
        ConditionExpression: "itemType = :type",
        ExpressionAttributeValues: { ":type": TABLE_ITEM_TYPE.Work },
      }),
    );
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return;
    throw error;
  }
}

/**
 * 公開中の作品で公開索引（GSI2/3/4）が欠けている場合に復旧する。
 * 取り直しが不要な作品の巡回ついでにも行う。
 */
async function backfillPublicIndexes(work: WorkItem): Promise<void> {
  const isVisible = work.isNiarimPublished &&
    work.youtubePrivacyStatus !== "private" &&
    work.youtubePrivacyStatus !== "deleted";
  if (!isVisible) return;
  if (hasPublicIndexes(work)) return;
  const setParts: string[] = [];
  const values: Record<string, unknown> = {
    ":expectedType": TABLE_ITEM_TYPE.Work,
    ":expectedPublished": work.isNiarimPublished,
  };
  const conditions = [
    "itemType = :expectedType",
    "isNiarimPublished = :expectedPublished",
  ];
  appendBackfill(work, setParts, values, conditions);
  try {
    await ddb.send(
      new UpdateCommand({
        TableName: tableName(),
        Key: Keys.work(work.workId),
        UpdateExpression: `SET ${setParts.join(", ")}`,
        ConditionExpression: conditions.join(" AND "),
        ExpressionAttributeValues: values,
      }),
    );
  } catch (error) {
    if (error instanceof ConditionalCheckFailedException) return;
    throw error;
  }
}

function hasPublicIndexes(work: WorkItem): boolean {
  return work.gsi2pk != null &&
    work.gsi2sk != null &&
    work.gsi3pk != null &&
    work.gsi3sk != null &&
    work.gsi4pk != null &&
    work.gsi4sk != null;
}

function appendBackfill(
  work: WorkItem,
  setParts: string[],
  values: Record<string, unknown>,
  conditions: string[],
): void {
  if (hasPublicIndexes(work)) return;
  setParts.push(
    "gsi2pk = :bmPk",
    "gsi2sk = :bm",
    "gsi3pk = :authorPk",
    "gsi3sk = :postedAt",
    "gsi4pk = :latestPk",
    "gsi4sk = :postedAt",
  );
  values[":bmPk"] = "BOOKMARK_RANKING";
  values[":bm"] = work.bookmarkCount;
  values[":authorPk"] = `AUTHOR#${work.authorId}`;
  values[":postedAt"] = work.postedAt;
  values[":latestPk"] = "LATEST";
  values[":expectedBookmarkCount"] = work.bookmarkCount;
  conditions.push("bookmarkCount = :expectedBookmarkCount");
}

async function invokeSelfAsync(payload: SweepPayload): Promise<void> {
  const functionName = requireEnv("SELF_FUNCTION_NAME");
  const client = new LambdaClient({});
  await client.send(
    new InvokeCommand({
      FunctionName: functionName,
      InvocationType: "Event",
      Payload: Buffer.from(JSON.stringify(payload)),
    }),
  );
}

function chunk<T>(items: T[], size: number): T[][] {
  const result: T[][] = [];
  for (let i = 0; i < items.length; i += size)
    result.push(items.slice(i, i + size));
  return result;
}

function requireEnv(name: string): string {
  const value = process.env[name];
  if (!value) throw new Error(`${name}環境変数が設定されていません`);
  return value;
}
