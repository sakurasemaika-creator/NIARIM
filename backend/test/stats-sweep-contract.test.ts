import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";

const read = (path: string) => readFileSync(resolve(__dirname, path), "utf8");
const source = read("../src/batch/statsSweep.ts");
const markers = read("../src/lib/statsDue.ts");

describe("statistics sweep DynamoDB contract", () => {
  it("defines every public GSI placeholder used to restore a visible work's keys", () => {
    expect(source).toContain('"gsi2pk = :bmPk"');
    expect(source).toContain('":bmPk": "BOOKMARK_RANKING"');
    expect(source).toContain('"gsi3pk = :authorPk"');
    expect(source).toContain('":authorPk": `AUTHOR#${work.authorId}`');
    expect(source).toContain('"gsi4pk = :latestPk"');
    expect(source).toContain('":latestPk": "LATEST"');
  });

  it("never removes public GSI keys or hides a work (the status check owns that)", () => {
    for (const removal of source.matchAll(/REMOVE [^"`]*/g)) {
      expect(removal[0]).not.toMatch(/gsi/);
    }
    expect(source).not.toContain("youtubePrivacyStatus = :private");
    expect(source).not.toContain("gsi6pk = ");
    expect(source).not.toContain("WORK_TOMBSTONE");
  });

  it("does not let a stale read overwrite a concurrent change", () => {
    expect(source).toContain('"isNiarimPublished = :expectedPublished"');
    expect(source).toContain('"attribute_not_exists(gsi6pk)"');
    expect(source).toContain('"bookmarkCount = :expectedBookmarkCount"');
    expect(source).toContain('"lastFetchedAt = :seenFetchedAt"');
    expect(source).toContain("ConditionalCheckFailedException");
    expect(source).toContain("MAX_CONFLICT_RETRIES = 2");
    expect(source).toContain("ConsistentRead: true");
  });

  it("does not handle scheduled releases (the minute worker owns them)", () => {
    expect(source).not.toContain("newlyReleased");
    expect(source).not.toContain("scheduledReleaseConfirmedAt");
    expect(source).not.toContain("postedAt = :actualPostedAt");
    expect(source).not.toContain("gsi6sk");
    expect(source).toContain('work.gsi6pk === "SCHEDULED"');
  });

  it("reads only due markers each hour and walks the table every 28 days", () => {
    expect(source).toContain('KeyConditionExpression: "pk = :pk AND sk < :until"');
    expect(source.match(/new ScanCommand/g)).toHaveLength(1);
    expect(source).toContain("const PASS_EVERY_MS = 28 * DAY_MS;");
    // A marker writes no index entry.
    expect(markers).not.toMatch(/gsi\w*:/);
  });

  it("refreshes due works and deletes expired counts including view counts", () => {
    expect(markers).toContain("STALE_AFTER_MS");
    expect(source).toContain("forceDeleteDeadlineMs");
    expect(source).toContain("REMOVE viewCount, likeCount, commentCount");
  });
});
