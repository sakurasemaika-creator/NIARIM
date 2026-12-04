// The daily YouTube status check on DynamoDB Local with the stack's own
// table and indexes: paging through more works than one request holds, the
// progress item, and the hidden list in GSI6. Run with
// NIARIM_PLAZA_E2E_DYNAMODB set to a local DynamoDB (for example
// http://127.0.0.1:8000, like the plaza-e2e tests); skipped otherwise.
import { PutCommand } from "@aws-sdk/lib-dynamodb";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { getItem, queryPartition } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const AUTHOR = "N" + "f".repeat(32);
const POSTED = "2026-10-01T00:00:00.000Z";

function videoId(n: number): string {
  return `p${String(n).padStart(10, "0")}`;
}

describe.skipIf(!endpoint)("YouTube status check (local stack)", () => {
  let plaza: LocalPlaza;

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
  }, 120_000);
  afterAll(async () => { await plaza?.stop(); });

  it("pages through 110 plaza works, hides the removed ones and brings back the returned one", async () => {
    // Loaded after start(): the client reads the local endpoint at load.
    const { ddb, tableName } = await import("../src/lib/dynamo");
    for (let n = 1; n <= 110; n++) {
      const id = videoId(n);
      plaza.youtube.addVideo({ id, channelId: "UC_paging", privacyStatus: "public" });
      await ddb.send(new PutCommand({
        TableName: tableName(),
        Item: {
          itemType: "WORK", pk: `WORK#${id}`, sk: "META", workId: id, youtubeVideoId: id,
          authorId: AUTHOR, title: `Paging ${n}`, tags: [], lockedTags: [], channelName: "Paging",
          isNiarimPublished: true, youtubePrivacyStatus: "public", isShort: false,
          postedAt: POSTED, createdAt: POSTED, bookmarkCount: n % 4, repostCount: 0,
          gsi2pk: "BOOKMARK_RANKING", gsi2sk: n % 4,
          gsi3pk: `AUTHOR#${AUTHOR}`, gsi3sk: POSTED,
          gsi3AllPk: `AUTHOR_ALL#${AUTHOR}`, gsi3AllSk: POSTED,
          gsi4pk: "LATEST", gsi4sk: POSTED,
        },
      }));
    }
    plaza.youtube.videos.get(videoId(3))!.deleted = true;
    plaza.youtube.videos.get(videoId(60))!.privacyStatus = "private";
    plaza.youtube.videos.get(videoId(108))!.deleted = true;

    const before = plaza.youtube.count("videos.list");
    const outcomes = await plaza.runYoutubeStatusCheck();
    expect(outcomes.every((o) => o === "checked")).toBe(true);
    // 110 works: 3 pages of at most 49, one call each.
    expect(plaza.youtube.count("videos.list") - before).toBe(3);
    const progress = (await queryPartition(plaza, "BATCHSTATE#YOUTUBE_STATUS"))[0];
    expect(progress).toMatchObject({ stage: "done", checkedWorks: 110, hiddenWorks: 3 });

    for (const n of [3, 60, 108]) {
      const item = await getItem(plaza, { pk: `WORK#${videoId(n)}`, sk: "META" });
      expect(item).toMatchObject({ youtubePrivacyStatus: "private", youtubeHiddenReason: "unavailable" });
      expect(item.gsi4pk).toBeUndefined();
      expect(item.gsi2pk).toBeUndefined();
    }
    expect((await plaza.call("GET", `/works/${videoId(60)}/metadata`)).status).toBe(404);
    expect((await plaza.call("GET", `/works/${videoId(61)}/metadata`)).status).toBe(200);

    plaza.youtube.videos.get(videoId(60))!.privacyStatus = "public";
    await plaza.runYoutubeStatusCheck();
    expect(await getItem(plaza, { pk: `WORK#${videoId(60)}`, sk: "META" })).toMatchObject({
      youtubePrivacyStatus: "public", gsi4pk: "LATEST", gsi2sk: 0, gsi3pk: `AUTHOR#${AUTHOR}`,
    });
    expect((await plaza.call("GET", `/works/${videoId(60)}/metadata`)).status).toBe(200);
    for (const n of [3, 108]) {
      expect(await getItem(plaza, { pk: `WORK#${videoId(n)}`, sk: "META" }))
        .toMatchObject({ youtubePrivacyStatus: "private", gsi6pk: "YOUTUBE_HIDDEN" });
    }
    expect((await queryPartition(plaza, "BATCHSTATE#YOUTUBE_STATUS"))[0])
      .toMatchObject({ stage: "done", restoredWorks: 1, hiddenWorks: 0 });
  });
});
