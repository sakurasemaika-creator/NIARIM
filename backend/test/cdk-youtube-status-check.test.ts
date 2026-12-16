import { App } from "aws-cdk-lib";
import { Template } from "aws-cdk-lib/assertions";
import { beforeAll, describe, expect, it } from "vitest";
import { NiarimBackendStack } from "../lib/niarim-backend-stack";

// The daily YouTube status check runs on the existing minute function: no
// new function (the deploy role is limited to named functions), no new
// index, and the table stays inside the free 25 RCU / 25 WCU.
let template: Template;
beforeAll(() => {
  const app = new App({ context: { youtubeStatusCanaryVideoId: "abcdefghijk" } });
  template = Template.fromStack(new NiarimBackendStack(app, "YoutubeStatus", {
    env: { account: "123456789012", region: "ap-northeast-1" },
  }));
}, 120_000);

type Index = {
  IndexName: string;
  ProvisionedThroughput: { ReadCapacityUnits: number; WriteCapacityUnits: number };
};

describe("YouTube status check infrastructure", () => {
  it("runs on the existing minute function with time for both jobs", () => {
    template.hasResourceProperties("AWS::Lambda::Function", {
      FunctionName: "niarim-scheduled-release",
      Timeout: 60,
      MemorySize: 128,
      Environment: { Variables: { YOUTUBE_STATUS_CANARY_VIDEO_ID: "abcdefghijk" } },
    });
    template.hasResourceProperties("AWS::Events::Rule", { ScheduleExpression: "rate(1 minute)" });
    const names = Object.values(template.findResources("AWS::Lambda::Function"))
      .map((fn) => (fn as { Properties: { FunctionName?: string } }).Properties.FunctionName)
      .filter(Boolean);
    expect(names.filter((name) => /status/i.test(String(name)))).toEqual([]);
  });

  it("passes the reference video to the playback check too", () => {
    template.hasResourceProperties("AWS::Lambda::Function", {
      FunctionName: "niarim-api",
      Environment: { Variables: { YOUTUBE_STATUS_CANARY_VIDEO_ID: "abcdefghijk" } },
    });
  });

  it("passes the reference video to the statistics sweep, which checks works off the plaza", () => {
    template.hasResourceProperties("AWS::Lambda::Function", {
      FunctionName: "niarim-stats-sweep",
      Environment: { Variables: { YOUTUBE_STATUS_CANARY_VIDEO_ID: "abcdefghijk" } },
    });
  });

  it("keeps the YouTube API key in SSM, never in an environment variable", () => {
    for (const functionName of [
      "niarim-api", "niarim-scheduled-release", "niarim-stats-sweep",
    ]) {
      template.hasResourceProperties("AWS::Lambda::Function", {
        FunctionName: functionName,
        Environment: {
          Variables: {
            YOUTUBE_API_KEY_PARAMETER: "/niarim/youtube/api-key",
          },
        },
      });
    }
    const functions = Object.values(
      template.findResources("AWS::Lambda::Function")) as Array<{
        Properties: {
          Environment?: { Variables?: Record<string, string> };
        };
      }>;
    for (const fn of functions) {
      expect(fn.Properties.Environment?.Variables ?? {})
        .not.toHaveProperty("YOUTUBE_API_KEY");
    }
    // Each of the three functions may read exactly that parameter.
    const policies = JSON.stringify(
      template.findResources("AWS::IAM::Policy"));
    expect(policies.split("parameter/niarim/youtube/api-key").length - 1)
      .toBeGreaterThanOrEqual(3);
  });

  it("adds no index and stays within the free capacity", () => {
    const [table] = Object.values(template.findResources("AWS::DynamoDB::Table")) as Array<{
      Properties: {
        ProvisionedThroughput: { ReadCapacityUnits: number; WriteCapacityUnits: number };
        GlobalSecondaryIndexes: Index[];
      };
    }>;
    const indexes = table.Properties.GlobalSecondaryIndexes;
    expect(indexes.map((index) => index.IndexName))
      .toEqual(["GSI2", "GSI3", "GSI3AllStates", "GSI4", "GSI6Scheduled", "GSI7"]);
    const read = table.Properties.ProvisionedThroughput.ReadCapacityUnits +
      indexes.reduce((sum, index) => sum + index.ProvisionedThroughput.ReadCapacityUnits, 0);
    const write = table.Properties.ProvisionedThroughput.WriteCapacityUnits +
      indexes.reduce((sum, index) => sum + index.ProvisionedThroughput.WriteCapacityUnits, 0);
    expect(read).toBeLessThanOrEqual(25);
    expect(write).toBeLessThanOrEqual(25);
  });

  it("rejects a reference video that is not a YouTube video id", () => {
    const app = new App({ context: { youtubeStatusCanaryVideoId: "not a video" } });
    expect(() => new NiarimBackendStack(app, "BadCanary", {
      env: { account: "123456789012", region: "ap-northeast-1" },
    })).toThrow(/youtubeStatusCanaryVideoId/);
  });
});
