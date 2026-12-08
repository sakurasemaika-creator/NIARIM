import { App } from "aws-cdk-lib";
import { Template } from "aws-cdk-lib/assertions";
import { beforeAll, describe, expect, it } from "vitest";
import { NiarimBackendStack } from "../lib/niarim-backend-stack";

// Synthesizing bundles every Lambda with esbuild, which takes several seconds.
let template: Template;
beforeAll(() => {
  template = Template.fromStack(new NiarimBackendStack(new App(), "StatsSweep", {
    env: { account: "123456789012", region: "ap-northeast-1" },
  }));
}, 120_000);

describe("statistics sweep infrastructure", () => {
  it("wires the 29-day sweep as an hourly rule, not a daily full sync", () => {
    template.hasResourceProperties("AWS::Lambda::Function", {
      FunctionName: "niarim-stats-sweep",
      Timeout: 300,
      Environment: {
        Variables: {
          SELF_FUNCTION_NAME: "niarim-stats-sweep",
        },
      },
    });
    template.hasResourceProperties("AWS::Events::Rule", {
      ScheduleExpression: "rate(1 hour)",
    });
    // The retired daily full-sync batch must not exist.
    const functions = JSON.stringify(
      Object.values(template.findResources("AWS::Lambda::Function")),
    );
    expect(functions).not.toContain("niarim-stats-update");
    expect(functions).not.toContain("statsUpdate");
  });

  it("caps NIARIM Lambda concurrency to contain sudden traffic spikes", () => {
    // Public traffic is deliberately bounded. Excess requests are throttled
    // rather than allowing the functions to scale out without an application cap.
    template.hasResourceProperties("AWS::Lambda::Function", {
      FunctionName: "niarim-api",
      ReservedConcurrentExecutions: 10,
    });
    for (const functionName of [
      "niarim-moderation-worker",
      "niarim-scheduled-release",
      "niarim-stats-sweep",
      "niarim-inquiry-mail-poll",
    ]) {
      template.hasResourceProperties("AWS::Lambda::Function", {
        FunctionName: functionName,
        ReservedConcurrentExecutions: 1,
      });
    }
    const functions = template.findResources("AWS::Lambda::Function") as Record<
      string, { Properties: { Timeout?: number; ReservedConcurrentExecutions?: number } }
    >;
    const accountErasure = Object.entries(functions).find(([logicalId]) =>
      logicalId.startsWith("AccountErasureFunction"),
    );
    expect(accountErasure?.[1].Properties.ReservedConcurrentExecutions).toBe(1);
  });

  it("lets the sweep invoke itself for page-by-page scanning", () => {
    // リソースポリシー（AWS::Lambda::Permission）で自分のロールからの
    // 呼び出しを許可する。ロールへのポリシー追加だと依存が循環する。
    const permissions = Object.values(
      template.findResources("AWS::Lambda::Permission"),
    ) as { Properties: { Action: string; FunctionName: unknown; Principal: unknown } }[];
    const selfInvoke = permissions.find(
      (p) =>
        p.Properties.Action === "lambda:InvokeFunction" &&
        JSON.stringify(p.Properties.FunctionName).includes("StatsSweepFunction") &&
        JSON.stringify(p.Properties.Principal).includes("StatsSweepFunctionServiceRole"),
    );
    expect(selfInvoke).toBeDefined();
  });
});
