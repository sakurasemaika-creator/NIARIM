import { App } from "aws-cdk-lib";
import { Template } from "aws-cdk-lib/assertions";
import { describe, expect, it } from "vitest";
import { NiarimBackendStack } from "../lib/niarim-backend-stack";
import { MONITORING_ALARM_COUNT } from "../lib/monitoring";

/**
 * 監視アラームと App Check の既定値。
 * 既定の synth ではアラームも SNS も作らず（課金・本番変化なし）、
 * App Check は観測のみで強制対象ルートは空。明示的に有効化した
 * ときだけ、既存 9 個＋1 個で無料枠 10 個に収まる API エラー
 * アラーム 1 個と SNS メール通知を作る（2026-12-17 所有者確認）。
 */

// Each synth of the full stack takes several seconds (6-9s observed in
// CI), so the default 5000ms test timeout is too tight and flakes.
const SYNTH_TIMEOUT_MS = 60_000;

function synth(context: Record<string, string> = {}): Template {
  const app = new App({ context });
  return Template.fromStack(new NiarimBackendStack(app, "Monitoring", {
    env: { account: "123456789012", region: "ap-northeast-1" },
  }));
}

describe("monitoring alarms (opt-in)", () => {
  it("creates no alarms or SNS topics by default", () => {
    const template = synth();
    expect(
      Object.keys(template.findResources("AWS::CloudWatch::Alarm")),
    ).toHaveLength(0);
    expect(
      Object.keys(template.findResources("AWS::SNS::Topic")),
    ).toHaveLength(0);
  }, SYNTH_TIMEOUT_MS);

  it("creates 1 single-metric alarm and one email topic when enabled", () => {
    const template = synth({ monitoringAlarmsEnabled: "true" });
    const alarms = Object.values(
      template.findResources("AWS::CloudWatch::Alarm"),
    ) as { Properties: Record<string, unknown> }[];
    expect(alarms).toHaveLength(MONITORING_ALARM_COUNT);
    expect(MONITORING_ALARM_COUNT).toBe(1);
    for (const alarm of alarms) {
      // Single plain metric only: metric-math alarms do not count
      // toward the 10-alarm Always Free allowance.
      expect(alarm.Properties.MetricName).toBeDefined();
      expect(alarm.Properties.Metrics).toBeUndefined();
      expect(alarm.Properties.AlarmActions).toBeDefined();
    }
    const subscriptions = Object.values(
      template.findResources("AWS::SNS::Subscription"),
    ) as { Properties: { Protocol?: string; Endpoint?: string } }[];
    expect(subscriptions).toHaveLength(1);
    expect(subscriptions[0].Properties.Protocol).toBe("email");
    expect(subscriptions[0].Properties.Endpoint).toBe(
      "support@miranima-studio.com",
    );
  }, SYNTH_TIMEOUT_MS);
});

describe("App Check environment defaults", () => {
  it("observes only, with no enforced routes, by default", () => {
    const template = synth();
    const functions = Object.values(
      template.findResources("AWS::Lambda::Function"),
    ) as {
      Properties: {
        FunctionName?: string;
        Environment?: { Variables?: Record<string, string> };
      };
    }[];
    const api = functions.find(
      (fn) => fn.Properties.FunctionName === "niarim-api",
    );
    const variables = api?.Properties.Environment?.Variables ?? {};
    expect(variables.APP_CHECK_MODE).toBe("observe");
    expect(variables.APP_CHECK_ENFORCE_ROUTES).toBe("");
    expect(variables.APP_CHECK_ALLOWED_APP_IDS).toBe("");
  }, SYNTH_TIMEOUT_MS);
});
