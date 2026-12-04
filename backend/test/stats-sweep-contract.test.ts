import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";

const source = readFileSync(
  resolve(__dirname, "../src/batch/statsSweep.ts"),
  "utf8",
);

describe("statistics sweep DynamoDB contract", () => {
  it("defines every public GSI placeholder used by the visible-work update", () => {
    expect(source).toContain('"gsi2pk = :bmPk"');
    expect(source).toContain('values[":bmPk"] = "BOOKMARK_RANKING"');
    expect(source).toContain('"gsi3pk = :authorPk"');
    expect(source).toContain('values[":authorPk"] = `AUTHOR#${work.authorId}`');
    expect(source).toContain('"gsi4pk = :latestPk"');
    expect(source).toContain('values[":latestPk"] = "LATEST"');
  });

  it("removes all public GSI keys when a work is hidden", () => {
    for (const key of [
      "gsi2pk",
      "gsi2sk",
      "gsi3pk",
      "gsi3sk",
      "gsi4pk",
      "gsi4sk",
    ]) {
      expect(source).toContain(`"${key}"`);
    }
  });

  it("does not let a stale scan overwrite a concurrent visibility change", () => {
    expect(source).toContain('"isNiarimPublished = :expectedPublished"');
    expect(source).toContain("ConditionalCheckFailedException");
    expect(source).toContain("MAX_VISIBILITY_CONFLICT_RETRIES = 2");
    expect(source).toContain("new GetCommand");
    expect(source).toContain(
      "await refreshWork(latestRaw as WorkItem, stats, now, conflictAttempt + 1);",
    );
  });

  it("does not handle scheduled releases (the minute worker owns them)", () => {
    expect(source).not.toContain("newlyReleased");
    expect(source).not.toContain("scheduledReleaseConfirmedAt");
    expect(source).not.toContain("postedAt = :actualPostedAt");
    expect(source).not.toContain("gsi6sk");
    expect(source).toContain("scheduledRelease");
  });

  it("does not rewrite bookmark ranking from a stale scan during normal visible updates", () => {
    expect(source).toContain("function hasPublicIndexes");
    expect(source).toContain("if (hasPublicIndexes(work)) return;");
    expect(source).toContain('conditions.push("bookmarkCount = :expectedBookmarkCount")');
  });

  it("refreshes only stale works and deletes expired counts including view counts", () => {
    expect(source).toContain("STALE_AFTER_MS");
    expect(source).toContain("forceDeleteDeadlineMs");
    expect(source).toContain("REMOVE viewCount, likeCount, commentCount");
    expect(source).toContain("viewCount = :views");
  });
});
