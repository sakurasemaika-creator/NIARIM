// The Work Plaza over weeks of simulated time on LocalPlaza (the real API
// handler, scheduled-release worker and stream consumers on DynamoDB Local,
// with the table from the CDK stack and local Google/YouTube), the clock
// fast-forwarded minute by minute. An independent model predicts every
// ranking, search and list; any difference fails the test. It also reports
// the DynamoDB capacity each kind of request used.
//
// Runs only with NIARIM_PLAZA_E2E_DYNAMODB set (see backend/README.md
// 「作品広場をローカルで動かして確かめる」). Nothing reaches AWS, Google or YouTube.
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { CapacityMeter } from "./e2e/capacityMeter";
import { LocalPlaza, localDynamoEndpoint } from "./e2e/localPlaza";
import { PlazaRankingSim, SCALES } from "./e2e/rankingSim";
import { stackDefinitions } from "./e2e/stack";

const endpoint = localDynamoEndpoint();
const scale = SCALES[process.env.NIARIM_PLAZA_SIM_SCALE ?? "ci"];
const seed = Number(process.env.NIARIM_PLAZA_SIM_SEED ?? 20261202);
const reportPath = process.env.NIARIM_PLAZA_SIM_REPORT;

describe.skipIf(!endpoint)("Work Plaza over simulated weeks (DynamoDB Local)", () => {
  let plaza: LocalPlaza;
  const meter = new CapacityMeter();

  beforeAll(async () => {
    if (!scale) throw new Error(`unknown NIARIM_PLAZA_SIM_SCALE ${process.env.NIARIM_PLAZA_SIM_SCALE}`);
    plaza = await new LocalPlaza({
      dynamoEndpoint: endpoint!,
      tableName: `niarim-plaza-sim-${Date.now()}`,
      environment: {
        MODERATION_REPORT_HIDE_THRESHOLD: "3",
        MODERATION_STRIKE_SUSPEND_THRESHOLD: "3",
      },
    }).start();
    meter.attach((await import("../src/lib/dynamo")).ddb);
    vi.useFakeTimers({ toFake: ["Date"] });
  }, 120_000);

  afterAll(async () => {
    vi.useRealTimers();
    await plaza?.stop();
  });

  it(`keeps every ranking, search and list right over ${scale?.days} days (${scale?.name})`, async () => {
    const sim = new PlazaRankingSim({
      plaza, meter, scale, seed,
      log: process.env.NIARIM_PLAZA_SIM_VERBOSE === "1" ? (line) => console.log(line) : undefined,
    });
    const startedAt = performance.now();
    await sim.setup();
    await sim.run();
    const summary = sim.summary();
    const capacity = Object.fromEntries([...meter.byLabel.keys()].sort().map((label) => [label, {
      calls: meter.callsByLabel.get(label) ?? 0,
      total: meter.byLabel.get(label),
      perCall: meter.perCall(label),
    }]));
    const itemSizes = await sim.itemSizes();
    const report = {
      ...summary,
      itemSizes,
      wallSeconds: Math.round((performance.now() - startedAt) / 1000),
      provisioned: stackDefinitions().table.provisioned,
      capacity,
    };
    if (reportPath) {
      mkdirSync(dirname(reportPath), { recursive: true });
      writeFileSync(reportPath, JSON.stringify(report, null, 2));
    }
    console.log(JSON.stringify({ ...report, capacity: undefined, findings: summary.findings.slice(0, 30) }, null, 2));
    // The run must have exercised what it claims to check.
    expect(summary.counts["check:midnight"]).toBeGreaterThanOrEqual(scale.days - 1);
    expect(summary.counts["check:rankings"]).toBeGreaterThan(scale.days * 4);
    expect(summary.counts["released"] ?? 0).toBeGreaterThan(0);
    expect(summary.counts["auto-hidden"] ?? 0).toBeGreaterThan(0);
    // Signed-in rankings met both kinds of redacted slot: works of an author
    // the viewer blocked (marked) and of an author who blocked the viewer.
    expect(summary.counts["check:viewer-marked"] ?? 0).toBeGreaterThan(0);
    expect(summary.counts["check:viewer-hidden"] ?? 0).toBeGreaterThan(0);
    expect(summary.counts["check:viewer-visibility"] ?? 0).toBeGreaterThan(0);
    expect(summary.counts["playback"] ?? 0).toBeGreaterThan(0);
    expect(summary.findings).toEqual([]);
  }, 3 * 60 * 60_000);
});
