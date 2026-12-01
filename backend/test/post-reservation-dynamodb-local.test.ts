// The post reservation writes its record and both daily post counters in one
// DynamoDB transaction, tells a repeated requestId apart from a full day by the
// transaction's cancellation reasons, and is used by POST /works in the same
// transaction as the work row. Checked against DynamoDB Local (run with
// NIARIM_DYNAMODB_LOCAL_TESTS=1 and DynamoDB Local on 127.0.0.1:8000).
import {
  CreateTableCommand,
  DeleteTableCommand,
  DynamoDBClient,
  TransactionCanceledException,
  waitUntilTableExists,
} from "@aws-sdk/client-dynamodb";
import { GetCommand, TransactWriteCommand } from "@aws-sdk/lib-dynamodb";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";

vi.mock("../src/lib/dynamo", async (original) => {
  const source = await original<typeof import("../src/lib/dynamo")>();
  const { DynamoDBClient: Client } = await import("@aws-sdk/client-dynamodb");
  const { DynamoDBDocumentClient: Doc } = await import("@aws-sdk/lib-dynamodb");
  return {
    ...source,
    ddb: Doc.from(
      new Client({
        endpoint: "http://127.0.0.1:8000",
        region: "ap-northeast-1",
        credentials: { accessKeyId: "localonly", secretAccessKey: "localonly" },
      }),
      { marshallOptions: { removeUndefinedValues: true } },
    ),
  };
});

import { ddb, GLOBAL_COUNTER_USER_ID, Keys } from "../src/lib/dynamo";
import { youtubeQuotaDay } from "../src/lib/youtubeQuotaDay";
import {
  cancelPostReservation,
  consumePostReservation,
  createPostReservation,
} from "../src/lib/postReservation";

const local = new DynamoDBClient({
  endpoint: "http://127.0.0.1:8000",
  region: "ap-northeast-1",
  credentials: { accessKeyId: "localonly", secretAccessKey: "localonly" },
});
const TableName = "niarim-post-reservation-local-" + Date.now();

const read = async (key: { pk: string; sk: string }) =>
  (await ddb.send(new GetCommand({ TableName, Key: key, ConsistentRead: true })))
    .Item;
const count = async (user: string, day: string) =>
  (await read(Keys.dailyCounter(user, day)))?.count ?? 0;

describe.skipIf(process.env.NIARIM_DYNAMODB_LOCAL_TESTS !== "1")(
  "post reservations in DynamoDB Local",
  () => {
    beforeAll(async () => {
      vi.stubEnv("TABLE_NAME", TableName);
      await local.send(
        new CreateTableCommand({
          TableName,
          BillingMode: "PAY_PER_REQUEST",
          AttributeDefinitions: [
            { AttributeName: "pk", AttributeType: "S" },
            { AttributeName: "sk", AttributeType: "S" },
          ],
          KeySchema: [
            { AttributeName: "pk", KeyType: "HASH" },
            { AttributeName: "sk", KeyType: "RANGE" },
          ],
        }),
      );
      await waitUntilTableExists(
        { client: local, maxWaitTime: 30, minDelay: 1 },
        { TableName },
      );
    });
    afterAll(async () => {
      vi.unstubAllEnvs();
      await local
        .send(new DeleteTableCommand({ TableName }))
        .catch(() => undefined);
    });

    it("takes the quota once per requestId, refuses a full day, is used once and gives the quota back once", async () => {
      const user = "N" + "e".repeat(32);
      const now = new Date();
      const day = youtubeQuotaDay(now);
      const globalBefore = await count(GLOBAL_COUNTER_USER_ID, day);

      const { reservation: first, resetsAt } = await createPostReservation(
        user, "free", "upload-0001", now,
      );
      expect(resetsAt).toBeInstanceOf(Date);
      expect(await read(Keys.postReservation(user, first.reservationId)))
        .toMatchObject({ status: "open", quotaDay: day, ttl: expect.any(Number) });
      expect(await count(user, day)).toBe(1);

      // Same requestId on a full day: both the counter and the record refuse.
      expect((await createPostReservation(user, "free", "upload-0001", now)).reservation)
        .toMatchObject({ reservationId: first.reservationId });
      // Same requestId with room left: only the record refuses.
      expect((await createPostReservation(user, "premium", "upload-0001", now)).reservation)
        .toMatchObject({ reservationId: first.reservationId });
      expect(await count(user, day)).toBe(1);
      expect(await count(GLOBAL_COUNTER_USER_ID, day)).toBe(globalBefore + 1);

      await expect(
        createPostReservation(user, "free", "upload-0002", now),
      ).rejects.toMatchObject({
        statusCode: 409,
        code: "POST_QUOTA_EXCEEDED",
        details: { resetsAt: expect.any(String) },
      });

      const { reservation: second } = await createPostReservation(
        user, "premium", "upload-0003", now,
      );
      expect(await count(user, day)).toBe(2);

      const useFor = (workId: string) =>
        ddb.send(
          new TransactWriteCommand({
            TransactItems: [
              {
                Put: {
                  TableName,
                  Item: { ...Keys.work(workId), itemType: "WORK", workId },
                  ConditionExpression: "attribute_not_exists(pk)",
                },
              },
              consumePostReservation(user, first.reservationId, workId, new Date()),
            ],
          }),
        );
      await useFor("abcdefghijk");
      expect(await read(Keys.postReservation(user, first.reservationId)))
        .toMatchObject({ status: "used", workId: "abcdefghijk" });
      await expect(useFor("bcdefghijkl")).rejects.toBeInstanceOf(
        TransactionCanceledException,
      );
      expect(await read(Keys.work("bcdefghijkl"))).toBeUndefined();

      // A used reservation keeps its quota; an open one gives it back once.
      expect(await cancelPostReservation(user, first.reservationId)).toBe(false);
      expect(await cancelPostReservation(user, second.reservationId)).toBe(true);
      expect(await cancelPostReservation(user, second.reservationId)).toBe(false);
      expect(await count(user, day)).toBe(1);
      expect(await read(Keys.postReservation(user, second.reservationId)))
        .toMatchObject({ status: "cancelled" });
      expect(await cancelPostReservation(user, "0".repeat(32))).toBe(false);
      expect(await read(Keys.postReservation(user, "0".repeat(32)))).toBeUndefined();
    });
  },
);
