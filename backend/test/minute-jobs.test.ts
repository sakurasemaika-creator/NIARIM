// The minute tick runs the scheduled release and one step of the YouTube
// status check; neither job can stop the other.
import { beforeEach, describe, expect, it, vi } from "vitest";

const mocks = vi.hoisted(() => ({
  release: vi.fn(async () => {}),
  statusStep: vi.fn(async () => "checked"),
}));
vi.mock("../src/batch/scheduledRelease", () => ({ handler: mocks.release }));
vi.mock("../src/batch/youtubeStatusCheck", () => ({ runYoutubeStatusCheckStep: mocks.statusStep }));

import { handler } from "../src/batch/minuteJobs";

beforeEach(() => {
  mocks.release.mockReset().mockResolvedValue(undefined);
  mocks.statusStep.mockReset().mockResolvedValue("checked");
});

describe("minute jobs", () => {
  it("runs both jobs", async () => {
    await handler({}, { getRemainingTimeInMillis: () => 59_000 });
    expect(mocks.release).toHaveBeenCalledTimes(1);
    expect(mocks.statusStep).toHaveBeenCalledTimes(1);
  });

  it("still runs the status check when the release fails, then reports the release failure", async () => {
    mocks.release.mockRejectedValue(new Error("Scheduled YouTube status query returned 500"));
    await expect(handler({}, { getRemainingTimeInMillis: () => 50_000 })).rejects.toThrow("returned 500");
    expect(mocks.statusStep).toHaveBeenCalledTimes(1);
  });

  it("does not fail the tick when the status check fails", async () => {
    mocks.statusStep.mockRejectedValue(new Error("throttled"));
    await expect(handler({}, { getRemainingTimeInMillis: () => 50_000 })).resolves.toBeUndefined();
  });

  it("leaves the status check for the next tick when little time remains", async () => {
    await handler({}, { getRemainingTimeInMillis: () => 10_000 });
    expect(mocks.release).toHaveBeenCalledTimes(1);
    expect(mocks.statusStep).not.toHaveBeenCalled();
  });
});
