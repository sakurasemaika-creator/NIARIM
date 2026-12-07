import {
  TransactionCanceledException,
  DynamoDBClient,
} from "@aws-sdk/client-dynamodb";
import {
  DynamoDBDocumentClient,
  GetCommand,
  ScanCommand,
  TransactWriteCommand,
} from "@aws-sdk/lib-dynamodb";

async function main() {
  const tableName = process.env.TABLE_NAME;
  if (!tableName) throw new Error("TABLE_NAME is required");

  const apply = process.argv.includes("--apply");
  const client = DynamoDBDocumentClient.from(new DynamoDBClient({}), {
    marshallOptions: { removeUndefinedValues: true },
  });

  type WorkRow = {
    workId?: string;
    repostCount?: number;
  };

  let lastKey: Record<string, string | number> | undefined;
  let scanned = 0;
  let candidates = 0;
  let missing = 0;
  let created = 0;
  let alreadyPresent = 0;
  let skippedConcurrent = 0;

  do {
    const page = await client.send(
      new ScanCommand({
        TableName: tableName,
        // Keep the scan small; the table shares a 25 RCU/WCU budget.
        Limit: 5,
        ProjectionExpression: "pk, sk, itemType, workId, repostCount",
        FilterExpression: "#type = :work",
        ExpressionAttributeNames: { "#type": "itemType" },
        ExpressionAttributeValues: { ":work": "WORK" },
        ...(lastKey ? { ExclusiveStartKey: lastKey } : {}),
      }),
    );

    for (const raw of page.Items ?? []) {
      scanned++;
      const work = raw as WorkRow;
      const count = Number.isSafeInteger(work.repostCount)
        ? Math.max(0, work.repostCount as number)
        : 0;
      if (!work.workId || count <= 0) continue;
      candidates++;

      const scoreKey = {
        pk: `REPOST_RANKING#${work.workId}`,
        sk: "META",
      };
      const existing = await client.send(
        new GetCommand({
          TableName: tableName,
          Key: scoreKey,
          ConsistentRead: true,
          ProjectionExpression: "pk",
        }),
      );
      if (existing.Item) {
        alreadyPresent++;
        continue;
      }
      missing++;
      if (!apply) continue;

      try {
        await client.send(
          new TransactWriteCommand({
            TransactItems: [
              {
                ConditionCheck: {
                  TableName: tableName,
                  Key: { pk: `WORK#${work.workId}`, sk: "META" },
                  ConditionExpression:
                    "itemType = :work AND repostCount = :score",
                  ExpressionAttributeValues: {
                    ":work": "WORK",
                    ":score": count,
                  },
                },
              },
              {
                Put: {
                  TableName: tableName,
                  Item: {
                    ...scoreKey,
                    itemType: "REPOST_RANKING_SCORE",
                    workId: work.workId,
                    score: count,
                    gsi2pk: "REPOST_RANKING",
                    gsi2sk: count,
                  },
                  // Never overwrite a row created by a concurrent repost.
                  ConditionExpression: "attribute_not_exists(pk)",
                },
              },
            ],
          }),
        );
        created++;
      } catch (error) {
        if (!(error instanceof TransactionCanceledException)) throw error;
        const afterCancel = await client.send(
          new GetCommand({
            TableName: tableName,
            Key: scoreKey,
            ConsistentRead: true,
            ProjectionExpression: "pk",
          }),
        );
        if (afterCancel.Item) alreadyPresent++;
        else skippedConcurrent++;
      }
    }

    lastKey = page.LastEvaluatedKey as
      | Record<string, string | number>
      | undefined;
    console.log(
      JSON.stringify({
        scanned,
        candidates,
        missing,
        created,
        alreadyPresent,
        skippedConcurrent,
      }),
    );
    if (lastKey) await new Promise((resolve) => setTimeout(resolve, 1000));
  } while (lastKey);

  console.log(
    apply
      ? "Repost ranking backfill completed."
      : "Dry run only. No records were written; re-run with --apply to create missing score rows.",
  );
}

void main().catch((error) => {
  console.error("Repost ranking backfill failed.", error);
  process.exitCode = 1;
});
