// The day's YouTube Data API quota is shared by every server caller: viewer
// reads stop at 80% and fall back, the status sync and the scheduled release
// keep the rest, and the day changes at Pacific midnight. Each instance counts
// in memory and adds its count to one item per day.
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { GetCommand, UpdateCommand } from "@aws-sdk/lib-dynamodb";
const { send } = vi.hoisted(() => ({ send: vi.fn() }));
vi.mock("../src/lib/dynamo", async (original) => ({
  ...(await original<typeof import("../src/lib/dynamo")>()),
  ddb: { send },
}));
import {
  ACCOUNT_SHARE_UNITS,
  ACCOUNT_STOP_UNITS,
  EDIT_SHARE_UNITS,
  YOUTUBE_EDIT_UNITS,
  APP_THUMBNAIL_UNITS,
  SYSTEM_STOP_UNITS,
  VIEWER_STOP_UNITS,
  chargeYoutubeQuota,
  resetYoutubeQuotaBudgetForTest,
  takeYoutubeQuota,
  youtubeQuotaAllows,
  youtubeQuotaEstimate,
} from "../src/lib/youtubeQuotaBudget";

type Day = { units: number; viewerUnits: number; accountUnits: number; systemUnits: number;
  appUnits: number; editUnits: number; ttl?: number; itemType?: string; quotaDay?: string };
/** The table's day items, by pk. */
const table = new Map<string, Day>();
let writes: { pk: string; units: number }[] = [];
let reads: string[] = [];
let failing = false;

const blank = (): Day =>
  ({ units: 0, viewerUnits: 0, accountUnits: 0, systemUnits: 0, appUnits: 0, editUnits: 0 });
/** What other instances already added to [day] (yyyymmdd, Pacific). */
const elsewhere = (day: string, counts: Partial<Day>) =>
  table.set(`YOUTUBE_QUOTA#${day}`, { ...blank(), ...counts });

beforeEach(() => {
  resetYoutubeQuotaBudgetForTest();
  table.clear();
  writes = [];
  reads = [];
  failing = false;
  process.env.TABLE_NAME = "test";
  send.mockReset();
  send.mockImplementation(async (command: unknown) => {
    if (failing) throw Object.assign(new Error("down"), { name: "ProvisionedThroughputExceededException" });
    if (command instanceof GetCommand) {
      const pk = String((command.input.Key as { pk: string }).pk);
      reads.push(pk);
      return { Item: table.get(pk) };
    }
    if (command instanceof UpdateCommand) {
      const input = command.input;
      const pk = String((input.Key as { pk: string }).pk);
      expect(input.Key).toEqual({ pk, sk: "DAY" });
      const v = input.ExpressionAttributeValues as Record<string, number | string>;
      const day = table.get(pk) ?? blank();
      day.units += v[":units"] as number;
      day.viewerUnits += v[":viewer"] as number;
      day.accountUnits += v[":account"] as number;
      day.systemUnits += v[":system"] as number;
      day.appUnits += v[":app"] as number;
      day.editUnits += v[":edit"] as number;
      day.ttl ??= v[":ttl"] as number;
      day.itemType = v[":type"] as string;
      day.quotaDay = v[":day"] as string;
      table.set(pk, day);
      writes.push({ pk, units: v[":units"] as number });
      return input.ReturnValues === "ALL_NEW" ? { Attributes: { ...day } } : {};
    }
    throw new Error("unexpected command");
  });
  vi.useFakeTimers({ toFake: ["Date"] });
  // 10:00 in Tokyo, 17:00 the day before in California (PST).
  vi.setSystemTime(new Date("2026-12-04T01:00:00Z"));
});

afterEach(() => {
  vi.useRealTimers();
});

const at = (iso: string) => new Date(iso);
const tick = (ms: number) => vi.setSystemTime(new Date(Date.now() + ms));

describe("the stops", () => {
  it("viewer reads stop once the day's total reaches 80%, and the sync and posting go on", async () => {
    elsewhere("20261203", { units: VIEWER_STOP_UNITS - 2, viewerUnits: VIEWER_STOP_UNITS - 2 });
    expect(await takeYoutubeQuota("viewer")).toBe(true);
    expect(await takeYoutubeQuota("viewer")).toBe(true);
    expect(await takeYoutubeQuota("viewer")).toBe(false);
    expect(await youtubeQuotaAllows("viewer")).toBe(false);
    expect(await takeYoutubeQuota("system")).toBe(true);
    expect(await takeYoutubeQuota("account", 2)).toBe(true);
    // A refused take spends nothing.
    expect((await youtubeQuotaEstimate()).viewer).toBe(VIEWER_STOP_UNITS);
  });

  it("once a stop is reached the instance stops reading the table for that caller", async () => {
    elsewhere("20261203", { units: VIEWER_STOP_UNITS });
    expect(await takeYoutubeQuota("viewer")).toBe(false);
    const before = reads.length;
    for (let i = 0; i < 50; i++) {
      tick(61_000);
      expect(await takeYoutubeQuota("viewer")).toBe(false);
    }
    expect(reads.length).toBe(before);
  });

  it("the sync and the scheduled release stop just below the day's quota", async () => {
    elsewhere("20261203", { units: SYSTEM_STOP_UNITS - 1 });
    expect(await takeYoutubeQuota("system")).toBe(true);
    expect(await takeYoutubeQuota("system")).toBe(false);
  });

  it("posting checks and channel refreshes have a share of their own", async () => {
    elsewhere("20261203", { units: ACCOUNT_SHARE_UNITS - 1, accountUnits: ACCOUNT_SHARE_UNITS - 1 });
    expect(await takeYoutubeQuota("account", 2)).toBe(false);
    expect(await takeYoutubeQuota("account", 1)).toBe(true);
    expect(await takeYoutubeQuota("account", 1)).toBe(false);
    // Viewers and the sync are not held back by it.
    expect(await takeYoutubeQuota("viewer")).toBe(true);
    expect(await takeYoutubeQuota("system")).toBe(true);
  });

  it("owners' edits of their videos have a share of their own and stop with the posting checks", async () => {
    elsewhere("20261203", { units: EDIT_SHARE_UNITS - 1, editUnits: EDIT_SHARE_UNITS - 1 });
    expect(await takeYoutubeQuota("edit", YOUTUBE_EDIT_UNITS)).toBe(false);
    expect(await takeYoutubeQuota("edit", 1)).toBe(true);
    // The posting checks keep their room.
    expect(await takeYoutubeQuota("account", 1)).toBe(true);
    elsewhere("20261203", { units: ACCOUNT_STOP_UNITS - 10, editUnits: 0 });
    tick(61_000);
    expect(await takeYoutubeQuota("edit", YOUTUBE_EDIT_UNITS)).toBe(false);
    expect(await takeYoutubeQuota("system")).toBe(true);
  });

  it("what the app spends itself is counted, never refused, and makes viewers stop sooner", async () => {
    elsewhere("20261203", { units: VIEWER_STOP_UNITS - APP_THUMBNAIL_UNITS });
    await chargeYoutubeQuota("app", APP_THUMBNAIL_UNITS);
    expect(await takeYoutubeQuota("viewer")).toBe(false);
    elsewhere("20261203", { units: 20_000 });
    tick(61_000);
    await chargeYoutubeQuota("app", APP_THUMBNAIL_UNITS);
    expect((await youtubeQuotaEstimate()).app).toBeGreaterThanOrEqual(APP_THUMBNAIL_UNITS);
  });
});

describe("the day", () => {
  it("changes at midnight in California, not in Tokyo or UTC", async () => {
    // December: Pacific Standard Time, midnight is 08:00 UTC (17:00 in Tokyo).
    vi.setSystemTime(at("2026-12-04T07:59:59Z"));
    elsewhere("20261203", { units: VIEWER_STOP_UNITS });
    expect(await takeYoutubeQuota("viewer")).toBe(false);
    vi.setSystemTime(at("2026-12-04T08:00:00Z"));
    expect(await takeYoutubeQuota("viewer")).toBe(true);
    expect(reads).toContain("YOUTUBE_QUOTA#20261204");
    // In summer (PDT) midnight is 07:00 UTC.
    resetYoutubeQuotaBudgetForTest();
    elsewhere("20260704", { units: VIEWER_STOP_UNITS });
    vi.setSystemTime(at("2026-07-05T06:59:59Z"));
    expect(await takeYoutubeQuota("viewer")).toBe(false);
    vi.setSystemTime(at("2026-07-05T07:00:00Z"));
    expect(await takeYoutubeQuota("viewer")).toBe(true);
  });

  it("units counted before midnight are added to the day they were spent on", async () => {
    vi.setSystemTime(at("2026-12-04T07:59:00Z"));
    for (let i = 0; i < 3; i++) expect(await takeYoutubeQuota("viewer")).toBe(true);
    vi.setSystemTime(at("2026-12-04T08:00:30Z"));
    expect(await takeYoutubeQuota("viewer")).toBe(true);
    expect(table.get("YOUTUBE_QUOTA#20261203")?.units).toBe(3);
    expect((await youtubeQuotaEstimate()).units).toBe(1);
  });

  it("each day's item is deleted by TTL three days after that day ends", async () => {
    for (let i = 0; i < 25; i++) await takeYoutubeQuota("viewer");
    const day = table.get("YOUTUBE_QUOTA#20261203");
    expect(day).toMatchObject({ itemType: "YOUTUBE_QUOTA_DAY", quotaDay: "20261203", units: 25 });
    // 2026-12-04 00:00 PST = 08:00 UTC, plus three days.
    expect(day?.ttl).toBe(Date.parse("2026-12-07T08:00:00Z") / 1000);
  });
});

describe("counting", () => {
  it("adds to the table every 25 units, and reads only when it has nothing to add", async () => {
    for (let i = 0; i < 24; i++) await takeYoutubeQuota("viewer");
    expect(writes).toEqual([]);
    expect(reads).toEqual(["YOUTUBE_QUOTA#20261203"]);
    await takeYoutubeQuota("viewer");
    expect(writes).toEqual([{ pk: "YOUTUBE_QUOTA#20261203", units: 25 }]);
    expect(reads.length).toBe(1);
  });

  it("adds a smaller count a minute after the last addition", async () => {
    await takeYoutubeQuota("system");
    await takeYoutubeQuota("system");
    expect(writes).toEqual([]);
    tick(60_000);
    await takeYoutubeQuota("system");
    // The minute-old count is added before the new unit is taken.
    expect(writes).toEqual([{ pk: "YOUTUBE_QUOTA#20261203", units: 2 }]);
    expect((await youtubeQuotaEstimate()).system).toBe(3);
  });

  it("learns other instances' use from its own addition, or a minute's read", async () => {
    await takeYoutubeQuota("viewer");
    elsewhere("20261203", { units: 5_000 });
    tick(30_000);
    expect((await youtubeQuotaEstimate()).units).toBe(1);
    await takeYoutubeQuota("viewer");
    expect(reads.length).toBe(1);
    tick(31_000);
    await takeYoutubeQuota("viewer");
    // It had units to add, so it added them and learnt the total at once.
    expect(reads.length).toBe(1);
    expect((await youtubeQuotaEstimate()).units).toBe(5_003);
  });

  it("near a stop adds every 5 units instead of every 25", async () => {
    elsewhere("20261203", { units: VIEWER_STOP_UNITS - 200 });
    for (let i = 0; i < 4; i++) await takeYoutubeQuota("viewer");
    expect(writes).toEqual([]);
    await takeYoutubeQuota("viewer");
    expect(writes).toEqual([{ pk: "YOUTUBE_QUOTA#20261203", units: 5 }]);
  });

  it("reads every 10 seconds near a stop instead of every minute", async () => {
    elsewhere("20261203", { units: VIEWER_STOP_UNITS - 200 });
    await youtubeQuotaAllows("viewer");
    tick(10_000);
    await youtubeQuotaAllows("viewer");
    expect(reads.length).toBe(2);
  });

  it("a table that cannot be read or written never fails the caller and loses no count", async () => {
    failing = true;
    for (let i = 0; i < 30; i++) expect(await takeYoutubeQuota("viewer")).toBe(true);
    expect((await youtubeQuotaEstimate()).viewer).toBe(30);
    failing = false;
    tick(5_000);
    await takeYoutubeQuota("viewer");
    expect(table.get("YOUTUBE_QUOTA#20261203")?.viewerUnits).toBe(30);
    expect((await youtubeQuotaEstimate()).viewer).toBe(31);
  });

  it("while the table is down it waits before trying again", async () => {
    failing = true;
    await takeYoutubeQuota("viewer");
    const tried = send.mock.calls.length;
    for (let i = 0; i < 40; i++) await takeYoutubeQuota("viewer");
    expect(send.mock.calls.length).toBe(tried);
  });

  it("takes arriving together add each unit once and read the table once", async () => {
    await Promise.all(Array.from({ length: 100 }, () => takeYoutubeQuota("viewer")));
    expect(reads.length).toBe(1);
    tick(60_000);
    await takeYoutubeQuota("viewer");
    expect(table.get("YOUTUBE_QUOTA#20261203")?.units).toBe(100);
    expect((await youtubeQuotaEstimate()).units).toBe(101);
  });
});
