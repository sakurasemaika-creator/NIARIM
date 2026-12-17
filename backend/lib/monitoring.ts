import { Duration } from "aws-cdk-lib";
import { Construct } from "constructs";
import * as cloudwatch from "aws-cdk-lib/aws-cloudwatch";
import * as cloudwatchActions from "aws-cdk-lib/aws-cloudwatch-actions";
import * as dynamodb from "aws-cdk-lib/aws-dynamodb";
import * as lambda from "aws-cdk-lib/aws-lambda";
import * as sns from "aws-cdk-lib/aws-sns";
import * as subscriptions from "aws-cdk-lib/aws-sns-subscriptions";

/**
 * 監視アラーム（無料枠を守るため、作るのは 1 個だけ）。
 *
 * CloudWatch の Always Free は標準解像度アラーム 10 個までで、11 個目
 * から 1 個あたり月 $0.10 かかる。2026-12-17 に所有者がコンソール
 * （ap-northeast-1）で既存アラームを確認したところ 9 個
 * （DynamoDB 関連 7 個、広告収益 Lambda 関連 2 個）で、追加できる
 * のはあと 1 個だけだった。そのため、ここでは最も影響の大きい
 * 公開 API のエラーアラーム（5 分で 3 件以上）1 個と SNS メール
 * 通知だけを作る。合計 10 個で無料枠の上限内。
 *
 * SNS のメール配信は月 1,000 通まで無料枠。アラーム通知は状態が
 * 変わったときだけ送られるため、通常は枠に遠く届かない。
 *
 * 有効化は CDK context `monitoringAlarmsEnabled=true` のときだけ
 * （backend/cdk.json で有効化済み）。既存アラームが増えた場合は、
 * 合計が 10 個を超えないよう context を外すこと。
 *
 * 将来枠が空いたら足す候補（優先順。追加前に既存アラームと
 * 重複しないか必ず確認する。特に DynamoDB 系は既存 7 個に
 * 含まれている可能性が高い）:
 * 1. API スロットル（同時実行上限 10 による拒否、5 分で 1 件以上）
 *    — 利用者への直接影響が大きく、エラーアラームでは拾えない。
 * 2. 通報処理（moderation）エラー（5 分で 1 件以上）
 *    — 止まると不適切コンテンツの処理が滞る。
 * 3. 分ごと処理（scheduled release）エラー（5 分で 3 件以上）
 *    — 予約公開・ランキング集計等が止まる合図。
 * 4. メール取得（inquiry mail poll）エラー（5 分で 1 件以上）
 *    — 問い合わせ取りこぼしの早期発見。
 * 5. 統計掃引（stats sweep）エラー（5 分で 1 件以上）
 *    — YouTube 統計の期限切れ削除が止まる合図。
 * 6. DynamoDB 読みスロットル（5 分で 1 件以上）
 *    — 無料枠 25/25 の内側で詰まっている合図。既存と要照合。
 * 7. DynamoDB 書きスロットル（5 分で 1 件以上）— 同上。
 */

export const MONITORING_ALARM_COUNT = 1;

export interface MonitoringTargets {
  apiFunction: lambda.Function;
  moderationFunction: lambda.Function;
  releaseFunction: lambda.Function;
  inquiryMailPollFunction: lambda.Function;
  statsSweepFunction: lambda.Function;
  table: dynamodb.Table;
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

  // 公開 API のエラー（5 分で 3 件以上）。無料枠の残り 1 個を
  // ここに使う。残りの候補は冒頭コメント参照。
  const alarm = new cloudwatch.Alarm(scope, "ApiErrorsAlarm", {
    alarmName: "niarim-api-errors",
    metric: targets.apiFunction.metricErrors({
      period: Duration.minutes(5),
      statistic: "Sum",
    }),
    threshold: 3,
    evaluationPeriods: 1,
    comparisonOperator:
      cloudwatch.ComparisonOperator.GREATER_THAN_OR_EQUAL_TO_THRESHOLD,
    treatMissingData: cloudwatch.TreatMissingData.NOT_BREACHING,
    alarmDescription:
      "NIARIM backend Lambda errors. See backend/README.md monitoring section.",
  });
  alarm.addAlarmAction(action);
  alarm.addOkAction(action);
}
