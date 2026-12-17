import { Duration } from "aws-cdk-lib";
import { Construct } from "constructs";
import * as cloudwatch from "aws-cdk-lib/aws-cloudwatch";
import * as cloudwatchActions from "aws-cdk-lib/aws-cloudwatch-actions";
import * as dynamodb from "aws-cdk-lib/aws-dynamodb";
import * as lambda from "aws-cdk-lib/aws-lambda";
import * as sns from "aws-cdk-lib/aws-sns";
import * as subscriptions from "aws-cdk-lib/aws-sns-subscriptions";

/**
 * 監視アラーム（既定オフ、明示的に有効化したときだけ作る）。
 *
 * CloudWatch の Always Free は標準解像度アラーム 10 個までで、11 個目
 * から 1 個あたり月 $0.10 かかる。ここでは単一メトリクスのアラームを
 * 8 個に絞り（メトリクス数式のアラームは無料枠の数え方に入らないため
 * 使わない）、既存のアラームが 2 個以下なら合計 10 個以内に収まる。
 * 有効化前にコンソールで既存アラーム数を確認すること
 * （backend/README.md「監視アラームと復旧」）。
 *
 * SNS のメール配信は月 1,000 通まで無料枠。アラーム通知は状態が
 * 変わったときだけ送られるため、通常は枠に遠く届かない。
 *
 * 有効化は CDK context `monitoringAlarmsEnabled=true` のときだけ。
 * 既定の synth・デプロイでは何も作らないので、このコードを入れた
 * だけでは課金も本番変化も起きない。
 */

export const MONITORING_ALARM_COUNT = 8;

export interface MonitoringTargets {
  apiFunction: lambda.Function;
  moderationFunction: lambda.Function;
  releaseFunction: lambda.Function;
  inquiryMailPollFunction: lambda.Function;
  statsSweepFunction: lambda.Function;
  table: dynamodb.Table;
}

function errorAlarm(
  scope: Construct,
  id: string,
  fn: lambda.Function,
  action: cloudwatch.IAlarmAction,
  threshold: number,
): cloudwatch.Alarm {
  const alarm = new cloudwatch.Alarm(scope, id, {
    metric: fn.metricErrors({
      period: Duration.minutes(5),
      statistic: "Sum",
    }),
    threshold,
    evaluationPeriods: 1,
    comparisonOperator:
      cloudwatch.ComparisonOperator.GREATER_THAN_OR_EQUAL_TO_THRESHOLD,
    treatMissingData: cloudwatch.TreatMissingData.NOT_BREACHING,
    alarmDescription:
      "NIARIM backend Lambda errors. See backend/README.md monitoring section.",
  });
  alarm.addAlarmAction(action);
  alarm.addOkAction(action);
  return alarm;
}

export function addMonitoringAlarms(
  scope: Construct,
  targets: MonitoringTargets,
  alertEmail: string,
): void {
  const topic = new sns.Topic(scope, "MonitoringAlertTopic", {
    topicName: "niarim-monitoring-alerts",
    displayName: "NIARIM monitoring alerts",
  });
  topic.addSubscription(
    new subscriptions.EmailSubscription(alertEmail),
  );
  const action = new cloudwatchActions.SnsAction(topic);

  // 1-2: 公開 API のエラーと同時実行上限（10）によるスロットル。
  errorAlarm(scope, "ApiErrorsAlarm", targets.apiFunction, action, 3);
  const apiThrottles = new cloudwatch.Alarm(scope, "ApiThrottlesAlarm", {
    metric: targets.apiFunction.metricThrottles({
      period: Duration.minutes(5),
      statistic: "Sum",
    }),
    threshold: 1,
    evaluationPeriods: 1,
    comparisonOperator:
      cloudwatch.ComparisonOperator.GREATER_THAN_OR_EQUAL_TO_THRESHOLD,
    treatMissingData: cloudwatch.TreatMissingData.NOT_BREACHING,
    alarmDescription:
      "NIARIM API throttled by the reserved-concurrency cap (10).",
  });
  apiThrottles.addAlarmAction(action);
  apiThrottles.addOkAction(action);

  // 3-4: DynamoDB の容量不足（無料枠 25/25 の内側で詰まっている合図）。
  for (const [id, metricName] of [
    ["TableReadThrottleAlarm", "ReadThrottleEvents"],
    ["TableWriteThrottleAlarm", "WriteThrottleEvents"],
  ] as const) {
    const alarm = new cloudwatch.Alarm(scope, id, {
      metric: new cloudwatch.Metric({
        namespace: "AWS/DynamoDB",
        metricName,
        dimensionsMap: { TableName: targets.table.tableName },
        period: Duration.minutes(5),
        statistic: "Sum",
      }),
      threshold: 1,
      evaluationPeriods: 1,
      comparisonOperator:
        cloudwatch.ComparisonOperator.GREATER_THAN_OR_EQUAL_TO_THRESHOLD,
      treatMissingData: cloudwatch.TreatMissingData.NOT_BREACHING,
      alarmDescription:
        "NIARIM DynamoDB throttling. Check consumed capacity before raising provisioned capacity (free tier is 25/25).",
    });
    alarm.addAlarmAction(action);
    alarm.addOkAction(action);
  }

  // 5-8: 定期・非同期の関数のエラー。アカウント削除スイープは
  // 分ごとの実行で失敗が続くと利用者の削除が止まるため、次に枠が
  // 空いたら足す候補として README に残す（無料枠 10 個を守るため
  // ここでは 8 個まで）。
  errorAlarm(
    scope, "ModerationErrorsAlarm", targets.moderationFunction, action, 1,
  );
  errorAlarm(
    scope, "ScheduledReleaseErrorsAlarm", targets.releaseFunction, action, 3,
  );
  errorAlarm(
    scope, "InquiryMailPollErrorsAlarm",
    targets.inquiryMailPollFunction, action, 1,
  );
  errorAlarm(
    scope, "StatsSweepErrorsAlarm", targets.statsSweepFunction, action, 1,
  );
}
