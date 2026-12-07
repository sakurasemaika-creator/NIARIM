// The minute tick runs the scheduled release, one step of the ranking
// mission settlement and one step of the YouTube status check; no job can
// stop another.
import { beforeEach, describe, expect, it, vi } from "vitest";

const mocks = vi.hoisted(() => ({
  release: vi.fn(async () => {}),
  statusStep: vi.fn(async () => "checked"),
  settlementStep: vi.fn(async () => "idle"),
  order: [] as string[],
}));
vi.mock("../src/batch/scheduledRelease", () => ({ handler: mocks.release }));
vi.mock("../src/batch/youtubeStatusCheck", () => ({ runYoutubeStatusCheckStep: mocks.statusStep }));
vi.mock("../src/batch/rankingSettlement", () => ({ runRankingSettlementStep: mocks.settlementStep }));

import { handler } from "../src/batch/minuteJobs";

beforeEach(() => {
  mocks.release.mockReset().mockResolvedValue(undefined);
  mocks.statusStep.mockReset().mockResolvedValue("checked");
  mocks.settlementStep.mockReset().mockResolvedValue("idle");
  mocks.order.length = 0;
  vi.spyOn(console, "error").mockImplementation(() => {});
});

describe("minute jobs", () => {
  it("runs every job, the release first", async () => {
    mocks.release.mockImplementation(async () => { mocks.order.push("release"); });
    mocks.settlementStep.mockImplementation(async () => { mocks.order.push("settle"); return "settled"; });
    mocks.statusStep.mockImplementation(async () => { mocks.order.push("status"); return "checked"; });
    await handler({}, { getRemainingTimeInMillis: () => 59_000 });
    expect(mocks.order).toEqual(["release", "settle", "status"]);
  });

  it("keeps going when the settlement step fails", async () => {
    mocks.settlementStep.mockRejectedValue(new Error("Ranking BatchGet did not complete"));
    await expect(handler({}, { getRemainingTimeInMillis: () => 50_000 })).resolves.toBeUndefined();
    expect(mocks.statusStep).toHaveBeenCalledTimes(1);
    expect(console.error).toHaveBeenCalledWith(
      "Ranking settlement step failed", "Ranking BatchGet did not complete");
  });

  it("still runs the status check when the release fails, then reports the release failure", async () => {
    mocks.release.mockRejectedValue(new Error("Scheduled YouTube status query returned 500"));
    await expect(handler({}, { getRemainingTimeInMillis: () => 50_000 })).rejects.toThrow("returned 500");
    expect(mocks.settlementStep).toHaveBeenCalledTimes(1);
    expect(mocks.statusStep).toHaveBeenCalledTimes(1);
  });

  it("does not fail the tick when the status check fails", async () => {
    mocks.statusStep.mockRejectedValue(new Error("throttled"));
    await expect(handler({}, { getRemainingTimeInMillis: () => 50_000 })).resolves.toBeUndefined();
  });

  it("leaves the status check for the next tick when little time remains", async () => {
    await handler({}, { getRemainingTimeInMillis: () => 10_000 });
    expect(mocks.release).toHaveBeenCalledTimes(1);
    expect(mocks.settlementStep).not.toHaveBeenCalled();
    expect(mocks.statusStep).not.toHaveBeenCalled();
  });

  it("leaves the status check when the settlement used up the time", async () => {
    let remaining = 50_000;
    mocks.settlementStep.mockImplementation(async () => { remaining = 20_000; return "settled"; });
    await handler({}, { getRemainingTimeInMillis: () => remaining });
    expect(mocks.settlementStep).toHaveBeenCalledTimes(1);
    expect(mocks.statusStep).not.toHaveBeenCalled();
  });
});
