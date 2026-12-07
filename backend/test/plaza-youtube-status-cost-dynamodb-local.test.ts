// What the daily YouTube status pass costs on DynamoDB Local with the stack's
// own table: 1,000 and 10,000 plaza works (1% of their videos deleted on
// YouTube), the pass that hides and stamps them, the next day's pass that
// rereads them (less than 24 hours after the stamp: nothing changes) and the
// pass the day after that removes them, counted in YouTube Data API units,
// oEmbed questions, minute ticks and the read and write capacity each table
// and index used.
// NIARIM_PLAZA_STATUS_COST_REPORT=<file> writes the numbers as JSON. Runs only
// with NIARIM_PLAZA_E2E_DYNAMODB set.
import { writeFileSync } from "node:fs";
import { BatchWriteCommand } from "@aws-sdk/lib-dynamodb";
import { afterAll, describe, expect, it } from "vitest";
import { CapacityMeter, type CapacityTally } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { getItem } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const AUTHOR = "N" + "e".repeat(32);
const POSTED = "2026-10-01T00:00:00.000Z";

/** 04:00 JST [days] JST days from today (the status check's window). */
function morning(days: number): Date {
  const today = new Date(Date.now() + 9 * 3_600_000);
  const day = Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), today.getUTCDate());
  return new Date(day + days * 86_400_000 - 5 * 3_600_000);
}

interface Pass {
  ticks: number;
  youtubeUnits: number;
  oembed: number;
  capacity: CapacityTally;
}
const report: Record<string, { works: number; deleted: number; first: Pass; second: Pass; third: Pass }> = {};

describe.skipIf(!endpoint)("the daily YouTube status pass at 1,000 and 10,000 works (local stack)", () => {
  const meter = new CapacityMeter();
  let attached = false;

  afterAll(() => {
    const file = process.env.NIARIM_PLAZA_STATUS_COST_REPORT;
    if (file) writeFileSync(file, JSON.stringify(report, null, 2));
  });

  for (const count of [1_000, 10_000]) {
    it(`${count} works`, async () => {
      const plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
      try {
        const { ddb, tableName } = await import("../src/lib/dynamo");
        if (!attached) {
          meter.attach(ddb);
          attached = true;
        }
        const id = (n: number) => `c${String(n).padStart(10, "0")}`;
        const items = [];
        for (let n = 0; n < count; n++) {
          plaza.youtube.addVideo({ id: id(n), channelId: "UC_cost", privacyStatus: "public" });
          items.push({
            itemType: "WORK", pk: `WORK#${id(n)}`, sk: "META", workId: id(n), youtubeVideoId: id(n),
            authorId: AUTHOR, title: `Status cost ${n}`, description: "A short description of the work.",
            tags: ["animation", "loop"], lockedTags: [], isNiarimPublished: true,
            youtubePrivacyStatus: "public", isShort: n % 3 === 0, containsGenerativeAiImageOrVideo: false,
            postedAt: POSTED, createdAt: POSTED, bookmarkCount: n % 7, repostCount: 0,
            viewCount: 100 + n, likeCount: n % 50, commentCount: n % 9,
            projectFps: 12, projectFrameCount: 24, projectWorkSeconds: 600,
            projectCanvasWidth: 1920, projectCanvasHeight: 1080,
            gsi2pk: "BOOKMARK_RANKING", gsi2sk: n % 7,
            gsi3pk: `AUTHOR#${AUTHOR}`, gsi3sk: POSTED,
            gsi3AllPk: `AUTHOR_ALL#${AUTHOR}`, gsi3AllSk: POSTED,
            gsi4pk: "LATEST", gsi4sk: POSTED,
          });
        }
        for (let i = 0; i < items.length; i += 25) {
          let request: Record<string, any> | undefined = {
            [tableName()]: items.slice(i, i + 25).map((Item) => ({ PutRequest: { Item } })),
          };
          while (request && Object.keys(request).length) {
            const result = await ddb.send(new BatchWriteCommand({ RequestItems: request }));
            request = result.UnprocessedItems as Record<string, any> | undefined;
          }
        }
        const deleted = Math.floor(count / 100);
        const gone = Array.from({ length: deleted }, (_, n) => id(n * 100 + 7));
        for (const video of gone) plaza.youtube.videos.get(video)!.deleted = true;
        // The removal deletes each gone work's detail too.
        for (let i = 0; i < gone.length; i += 25) {
          await ddb.send(new BatchWriteCommand({ RequestItems: {
            [tableName()]: gone.slice(i, i + 25).map((workId) => ({ PutRequest: { Item: {
              pk: `WORK#${workId}`, sk: "DETAIL", itemType: "WORK_DETAIL", workId,
              description: "A longer description of the work, with the making notes.",
            } } })),
          } }));
        }

        const pass = async (label: string, at: Date): Promise<Pass> => {
          const units = plaza.youtube.standardQuotaUnits();
          const oembed = plaza.youtube.count("oembed");
          meter.byLabel.delete(label);
          const outcomes = await meter.measure(label, () => plaza.runYoutubeStatusCheck(at, 400));
          expect(outcomes.every((o) => o === "checked")).toBe(true);
          // The pass went through every page (the hidden works, then the
          // plaza's): every work once.
          expect(await getItem(plaza, { pk: "BATCHSTATE#YOUTUBE_STATUS", sk: "META" }))
            .toMatchObject({ stage: "done", checkedWorks: count });
          return {
            ticks: outcomes.length,
            youtubeUnits: plaza.youtube.standardQuotaUnits() - units,
            oembed: plaza.youtube.count("oembed") - oembed,
            capacity: meter.byLabel.get(label)!,
          };
        };
        const first = await pass(`${count}-first`, morning(50));
        const second = await pass(`${count}-second`, morning(51));
        const third = await pass(`${count}-third`, morning(52));
        report[String(count)] = { works: count, deleted, first, second, third };

        // One videos.list call per page of 49: the plaza's pages, and the next
        // day the hidden works' page first.
        const pages = Math.ceil(count / 49);
        expect(first.youtubeUnits).toBe(pages);
        expect(second.youtubeUnits).toBe(Math.ceil((count - deleted) / 49) + Math.ceil(deleted / 49));
        expect(third.youtubeUnits).toBe(second.youtubeUnits);
        // oEmbed is asked only for the videos missing from videos.list (and
        // the reference video once per page that has any).
        for (const each of [first, second, third]) {
          expect(each.oembed).toBeGreaterThanOrEqual(deleted);
          expect(each.oembed).toBeLessThanOrEqual(deleted + pages);
        }
        expect(plaza.youtube.calls.filter((c) => c.method === "oembed" && c.auth !== "none")).toEqual([]);
        // Stamped on the first pass, kept on the second, removed on the third.
        // The second pass changes no work: it writes no index, and its table
        // writes are only the pass's progress (one a tick) and the day's
        // YouTube quota count (at most one a minute).
        for (const [name, used] of Object.entries(second.capacity)) {
          if (name !== "table") expect(used.write, name).toBe(0);
        }
        expect(second.capacity.table?.write ?? 0).toBeLessThanOrEqual(2 * second.ticks);
        expect(await getItem(plaza, { pk: `WORK#${id(7)}`, sk: "META" }))
          .toEqual({ pk: `WORK#${id(7)}`, sk: "META", itemType: "WORK_TOMBSTONE", workId: id(7) });
        expect(await getItem(plaza, { pk: `WORK#${id(7)}`, sk: "DETAIL" })).toBeUndefined();
        expect((await getItem(plaza, { pk: `WORK#${id(8)}`, sk: "META" })).itemType).toBe("WORK");
      } finally {
        await plaza.stop();
      }
    }, 1_800_000);
  }
});
