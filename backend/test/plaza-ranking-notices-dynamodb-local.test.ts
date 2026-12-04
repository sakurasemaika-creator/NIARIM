// The ranking notices on LocalPlaza (the real API on DynamoDB Local with the
// table from the CDK stack): works bookmarked through the API, the JST day
// closed by the minute ticks' settlement, and the notice each placed work's
// author gets — one row in the app's activity list and one push through the
// table stream and the API function, with the period, the place within the
// work's side and the side. Settling the same day again, and the stream
// delivering the same record again, add nothing. Also what a settled day and
// its pushes cost. Runs only with NIARIM_PLAZA_E2E_DYNAMODB set.
import { writeFileSync } from "node:fs";
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from "vitest";
import { CapacityMeter } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { type Actor, post, queryPartition, signIn } from "./e2e/plazaActors";

const endpoint = localDynamoEndpoint();
const TEST_TIMEOUT = 300_000;

describe.skipIf(!endpoint)("ranking placement notices (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  const meter = new CapacityMeter();
  let settlement: typeof import("../src/batch/rankingSettlement");

  beforeAll(async () => {
    plaza = await new LocalPlaza({ dynamoEndpoint: endpoint! }).start();
    const { ddb } = await import("../src/lib/dynamo");
    settlement = await import("../src/batch/rankingSettlement");
    meter.attach(ddb);
  }, 120_000);

  afterEach(() => {
    vi.useRealTimers();
  });

  afterAll(async () => {
    await plaza?.stop();
  });

  const at = (iso: string) => vi.setSystemTime(new Date(iso));
  const people = async (prefix: string, n: number): Promise<Actor[]> => {
    const out: Actor[] = [];
    for (let i = 0; i < n; i++) out.push(await signIn(plaza, `${prefix}${i}`));
    return out;
  };
  const pushesTo = (token: string) =>
    plaza.fcm.messages.filter((m) => m.message.token === token).map((m) => m.message);
  const noticeRows = async (owner: Actor) =>
    (await queryPartition(plaza, `USER#${owner.id}`)).filter((row) => row.kind === "rankingPlaced");

  it("tells each placed work's author once, in the app and by push", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    at("2027-06-07T11:00:00+09:00");
    // 0 and 1 lead the landscape side, 2 has too few bookmarks to place,
    // 3 leads the portrait side, 4 places but turned notifications off.
    const authors = await people("rnotice", 5);
    const readers = await people("rnoticer", 8);
    for (const [i, author] of authors.entries()) {
      const reply = await author.put(`/users/${author.id}/push-token`, {
        token: `fcm-rank-${i}`, platform: "android", enabled: true,
        localizedNotifications: true, deviceHandledNotices: true,
      });
      expect(reply.status, reply.text).toBe(200);
    }
    expect((await authors[4].put(`/users/${authors[4].id}/push-token`, {
      token: "fcm-rank-4", platform: "android", enabled: false,
    })).status).toBe(200);
    const works: string[] = [];
    let minute = 0;
    for (const [i, author] of authors.entries()) {
      at(`2027-06-07T12:${String(minute++).padStart(2, "0")}:00+09:00`);
      const result = await post(author, {
        title: `Ranked ${i}`, privacyStatus: "public", isShort: i === 3,
      });
      expect(result.register.status, result.register.text).toBe(201);
      works.push(result.workId);
    }
    await plaza.drain();
    const before = plaza.fcm.messages.length;

    // The settlement starts before the day it settles.
    at("2027-06-08T00:30:00+09:00");
    expect(await plaza.rankingSettlementTick(new Date())).toBe("started");

    at("2027-06-08T12:00:00+09:00");
    const counts = [8, 6, 3, 5, 7];
    for (const [i, workId] of works.entries()) {
      for (const reader of readers.slice(0, counts[i])) {
        const reply = await reader.post(`/works/${workId}/bookmark`);
        expect(reply.status, reply.text).toBe(200);
      }
    }
    await plaza.drain();

    // The day closes; one tick settles it and writes the notices.
    at("2027-06-09T00:11:00+09:00");
    const outcomes = await meter.measure("settle:day", () =>
      plaza.runRankingSettlement(new Date("2027-06-09T00:11:00+09:00")));
    expect(outcomes).toContain("settled");
    const delivered = await meter.measure("deliver:notices", () => plaza.drain());
    expect(delivered).toBeGreaterThan(0);
    expect(plaza.streamFailures).toEqual([]);

    // Landscape: 8 (1st), 7 (2nd), 6 (3rd); portrait: 5 (1st). 3 bookmarks
    // do not place.
    const expected: Array<[number, number, string]> = [[0, 1, "landscape"], [1, 3, "landscape"], [3, 1, "portrait"]];
    for (const [i, place, side] of expected) {
      const sent = plaza.fcm.messages.slice(before).filter((m) => m.message.token === `fcm-rank-${i}` &&
        m.message.data?.type === "rankingPlaced");
      expect(sent, `author ${i}`).toHaveLength(1);
      const data = sent[0].message.data;
      expect(data).toMatchObject({
        type: "rankingPlaced", owner: authors[i].id, rankPeriod: "daily",
        rankPlace: String(place), rankSide: side,
        targetRoute: `/community/work/${works[i]}`, niarimNoticeVersion: "1",
        eventId: `ranking_daily_20270608_${works[i]}`,
      });
      expect(data.displayKey).toBe(data.eventId);
      expect(data.occurredAt).toBe(new Date("2027-06-09T00:00:00+09:00").toISOString());
      // A data message the app turns into its own text; no server text.
      expect(sent[0].message.notification).toBeUndefined();

      const activity = await authors[i].get("/me/missions/activity?includeCommunity=true");
      expect(activity.status, activity.text).toBe(200);
      const shown = activity.json.events.filter((e: any) => e.kind === "rankingPlaced");
      expect(shown).toEqual([expect.objectContaining({
        workId: works[i], workTitle: `Ranked ${i}`, rankPeriod: "daily", rankWindowId: "20270608",
        rankPlace: place, rankSide: side, targetRoute: `/community/work/${works[i]}`,
      })]);
    }
    expect(pushesTo("fcm-rank-2").filter((m) => m.data?.type === "rankingPlaced")).toEqual([]);
    expect(await noticeRows(authors[2])).toEqual([]);
    // Notifications off: no push, the in-app notice is still there.
    expect(pushesTo("fcm-rank-4").filter((m) => m.data?.type === "rankingPlaced")).toEqual([]);
    expect(await noticeRows(authors[4])).toHaveLength(1);
    expect((await noticeRows(authors[4]))[0]).toMatchObject({ rankPlace: 2, rankSide: "landscape" });

    // Settling the same day again (a retry) and the stream handing the same
    // records again add no notice and send no push.
    const pushed = plaza.fcm.messages.length;
    const again = await meter.measure("settle:again", () => settlement.settleRankingWindow("daily", "20270608"));
    expect(again.notifiedWorks).toBe(0);
    await plaza.drain();
    expect(plaza.fcm.messages.length).toBe(pushed);
    for (const author of authors) {
      expect((await noticeRows(author)).length).toBeLessThanOrEqual(1);
      for (const row of await noticeRows(author)) expect(row.pushPending).toBeUndefined();
    }

    // One notice on its own: a window caught up on long after it closed is
    // noted in the app only (no push), and writing it again adds nothing.
    const { storeRankingNotice } = await import("../src/lib/rankingNotices");
    const late = {
      owner: authors[2].id, workId: works[2], workTitle: "Ranked 2", period: "monthly" as const,
      windowId: "202705", place: 7, side: "landscape" as const, periodBookmarks: 9,
    };
    expect(await meter.measure("notice:one", () => storeRankingNotice(late))).toBe("stored");
    expect(await meter.measure("notice:again", () => storeRankingNotice(late))).toBe("known");
    const lateRow = (await noticeRows(authors[2]))[0];
    expect(lateRow).toMatchObject({ rankPeriod: "monthly", rankWindowId: "202705", rankPlace: 7 });
    expect(lateRow.pushPending).toBeUndefined();
    await plaza.drain();
    expect(plaza.fcm.messages.length).toBe(pushed);

    // What the settled day and its pushes cost.
    const report = {
      settledDay: meter.byLabel.get("settle:day"),
      deliveredNotices: meter.byLabel.get("deliver:notices"),
      settledAgain: meter.byLabel.get("settle:again"),
      oneNotice: meter.byLabel.get("notice:one"),
      oneNoticeAgain: meter.byLabel.get("notice:again"),
      notices: 4,
    };
    const out = process.env.NIARIM_PLAZA_NOTICE_REPORT;
    if (out) writeFileSync(out, JSON.stringify(report, null, 2));
    console.log(JSON.stringify(report));
    // Four notices: each is a conditional put with a check of the account
    // (2 + 2 units in a transaction) and, when pushed, one claim.
    const settleWrites = report.settledDay?.table?.write ?? 0;
    expect(settleWrites).toBeLessThan(60);
    expect(report.deliveredNotices?.table?.write ?? 0).toBeLessThan(20);
  }, TEST_TIMEOUT);
});
