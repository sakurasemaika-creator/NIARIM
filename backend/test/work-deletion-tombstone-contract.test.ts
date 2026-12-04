import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";

const deleteSource = readFileSync(
  resolve(__dirname, "../src/api/routes/worksDelete.ts"),
  "utf8",
);
const erasureSource = readFileSync(
  resolve(__dirname, "../src/batch/accountErasure.ts"),
  "utf8",
);
const createSource = readFileSync(
  resolve(__dirname, "../src/api/routes/worksCreate.ts"),
  "utf8",
);
const statsSource = readFileSync(
  resolve(__dirname, "../src/batch/statsSweep.ts"),
  "utf8",
);

describe("work deletion tombstone contract", () => {
  it("the owner-facing DELETE /works/{id} refuses and writes nothing", () => {
    expect(deleteSource).toContain('"WORK_DELETION_DISABLED"');
    expect(deleteSource).not.toMatch(/ddb|TransactWriteCommand|DeleteCommand|deleteVideo/);
  });

  it("account erasure replaces an erased account's work with an ID-only tombstone on the same WORK key", () => {
    expect(erasureSource).toContain('itemType: "WORK_TOMBSTONE", workId: row.workId');
    expect(erasureSource).toContain(
      'ConditionExpression: "itemType = :work AND authorId = :owner"',
    );
    expect(erasureSource).toContain("{ Delete: { TableName, Key: Keys.workDetail(row.workId) } }");
  });

  it("never allows a deleted YouTube video id to become a new NIARIM work again", () => {
    expect(createSource).toContain(
      'existingRaw?.itemType === "WORK_TOMBSTONE"',
    );
    expect(createSource).toContain('"WORK_DELETED"');
  });

  it("keeps tombstones out of the stats scan and retry path", () => {
    expect(statsSource).toContain(
      'ExpressionAttributeValues: { ":type": TABLE_ITEM_TYPE.Work }',
    );
    expect(statsSource).toContain(
      "latestRaw?.itemType === TABLE_ITEM_TYPE.Work",
    );
  });
});
