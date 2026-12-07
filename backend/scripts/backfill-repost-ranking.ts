import { TransactionCanceledException, DynamoDBClient } from "@aws-sdk/client-dynamodb";
import { DynamoDBDocumentClient, ScanCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";

async function main() {
const tableName = process.env.TABLE_NAME;
if (!tableName) throw new Error("TABLE_NAME is required");

const apply = process.argv.includes("--apply");
const client = DynamoDBDocumentClient.from(new DynamoDBClient({}), {
  marshallOptions: { removeUndefinedValues: true },
});

type WorkRow = {
  itemType?: string;
  workId?: string;
  repostCount?: number;
};

let lastKey: Record<string, string | number> | undefined;
let scanned = 0;
let candidates = 0;
let created = 0;
let alreadyPresent = 0;

do {
  const page = await client.send(new ScanCommand({
    TableName: tableName,
    // The table is provisioned at 25 RCU/WCU. Keep the scan and at most
    // five two-item transactions per second below that shared budget.
    Limit: 5,
    ProjectionExpression: "pk, sk, itemType, workId, repostCount",
    FilterExpression: "#type = :work",
    ExpressionAttributeNames: { "#type": "itemType" },
    ExpressionAttributeValues: { ":work": "WORK" },
    ...(lastKey ? { ExclusiveStartKey: lastKey } : {}),
  }));
  for (const raw of page.Items ?? []) {
    scanned++;
    const work = raw as WorkRow;
    const count = Number.isSafeInteger(work.repostCount)
      ? Math.max(0, work.repostCount as number)
      : 0;
    if (!work.workId || count <= 0) continue;
    candidates++;
    if (!apply) continue;
    try {
      await client.send(new TransactWriteCommand({
        TransactItems: [
          {
            ConditionCheck: {
              TableName: tableName,
              Key: { pk: `WORK#${work.workId}`, sk: "META" },
              ConditionExpression: "itemType = :work AND repostCount = :score",
              ExpressionAttributeValues: { ":work": "WORK", ":score": count },
            },
          },
          {
            Put: {
              TableName: tableName,
              Item: {
                pk: `REPOST_RANKING#${work.workId}`,
                sk: "META",
                itemType: "REPOST_RANKING_SCORE",
                workId: work.workId,
                score: count,
                gsi2pk: "REPOST_RANKING",
                gsi2sk: count,
              },
              // A live repost toggle may already have created and updated
              // this row. Never overwrite its newer score.
              ConditionExpression: "attribute_not_exists(pk)",
            },
          },
        ],
      }));
      created++;
    } catch (error) {
      if (error instanceof TransactionCanceledException) {
        alreadyPresent++;
      } else {
        throw error;
      }
    }
  }
  lastKey = page.LastEvaluatedKey as Record<string, string | number> | undefined;
  console.log(JSON.stringify({ scanned, candidates, created, alreadyPresent }));
  if (lastKey) await new Promise((resolve) => setTimeout(resolve, 1000));
} while (lastKey);

console.log(apply
  ? "Repost ranking backfill completed."
  : "Dry run only. Re-run with --apply to create missing score rows.");

}

void main().catch((error) => {
  console.error("Repost ranking backfill failed.", error);
  process.exitCode = 1;
});
