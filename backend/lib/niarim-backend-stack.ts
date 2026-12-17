import {
  ArnFormat,
  Duration,
  RemovalPolicy,
  Stack,
  StackProps,
  CfnOutput,
} from "aws-cdk-lib";
import { Construct } from "constructs";
import * as dynamodb from "aws-cdk-lib/aws-dynamodb";
import * as lambda from "aws-cdk-lib/aws-lambda";
import * as iam from "aws-cdk-lib/aws-iam";
import * as secretsmanager from "aws-cdk-lib/aws-secretsmanager";
import * as events from "aws-cdk-lib/aws-events";
import * as targets from "aws-cdk-lib/aws-events-targets";
import * as s3 from "aws-cdk-lib/aws-s3";
import * as logs from "aws-cdk-lib/aws-logs";
import { DynamoEventSource } from "aws-cdk-lib/aws-lambda-event-sources";
import { NodejsFunction } from "aws-cdk-lib/aws-lambda-nodejs";
import * as path from "path";
import {
  COIN_BENEFIT_PRICE_VERSION,
  FINAL_PREMIUM_MONTHLY_COINS,
  FINAL_PREMIUM_YEARLY_COINS,
} from "../src/lib/coinBenefitProposal";
import {
  assertCapacityWithinFreeTier, plazaIndexLayout, plazaIndexStageFrom,
} from "./plazaIndexLayout";
import { addMonitoringAlarms } from "./monitoring";

/**
 * NIARIM作品広場バックエンド（`29_動画投稿・ランキング機能仕様.md` 16章）。
 *
 * ## $0運用の設計方針
 *
 * DynamoDBのAlways Free枠（25 GBストレージ・25 RCU・25 WCU、アカウント
 * 単位で永続的に無料。12ヶ月限定の新規アカウント特典とは別枠）に収まる
 * よう、テーブル本体とGSI合計であらかじめ容量を割り振っている
 * （`lib/plazaIndexLayout.ts`参照）。オンデマンド課金（PAY_PER_REQUEST）は
 * Always Free枠の対象外で最初のリクエストから課金が発生するため
 * 採用しない。
 *
 * Lambda・EventBridge SchedulerもAlways Free枠（Lambda：月100万
 * リクエスト＋40万GB秒、EventBridge Scheduler：低頻度実行なら
 * ほぼ無視できるコスト）に収まる想定。
 */

/**
 * DynamoDBの容量配分（Always Free枠 25 RCU / 25 WCU に収める）とGSIは
 * `lib/plazaIndexLayout.ts`の段階（cdk.jsonの`plazaIndexStage`）で決まる。
 * どの段階も合計25以下で、`assertCapacityWithinFreeTier()`が合成時に確かめる
 * （超過分はProvisioned Throughputの課金対象になる）。
 */
const FUNCTION_LOG_RETENTION = logs.RetentionDays.ONE_MONTH;

/**
 * SSM Parameter Store SecureString names for Work Plaza moderation. Only the
 * NAMES are in the repository; the owner creates the values in the AWS
 * console (backend/README.md「作品広場の通報対応」). A missing parameter
 * turns the matching feature off (admin API → 403, mail skipped). There is
 * no AI provider API key: Muse judges reports in the owner's own chat.
 */
/**
 * SSM parameters of the inquiry copy mailbox (backend/README.md「メールで
 * 届いたお問い合わせ」). The owner creates them in the AWS console; only the
 * NAMES are here. A missing one turns the mailbox poller off.
 */
export const INQUIRY_MAILBOX_PARAMETERS = {
  host: "/niarim/inquiry/imap-host",
  user: "/niarim/inquiry/imap-user",
  password: "/niarim/inquiry/imap-password",
} as const;

/**
 * SSM SecureString holding the YouTube Data API key. Only the NAME is in
 * the repository/template/environment; the owner creates the value in
 * the AWS console before deploying (backend/README.md). A missing
 * parameter disables the YouTube checks, as a missing key did before.
 * The key must never go back into a Lambda environment variable or a
 * CDK context value, where it would sit in plaintext in the template.
 */
export const YOUTUBE_API_KEY_PARAMETER = "/niarim/youtube/api-key";

export const MODERATION_PARAMETERS = {
  adminEmails: "/niarim/moderation/admin-emails",
  resendApiKey: "/niarim/moderation/resend-api-key",
} as const;

export class NiarimBackendStack extends Stack {
  constructor(scope: Construct, id: string, props?: StackProps) {
    super(scope, id, props);

    const indexLayout = plazaIndexLayout(
      plazaIndexStageFrom(this.node.tryGetContext("plazaIndexStage")),
    );
    assertCapacityWithinFreeTier(indexLayout);

    const table = new dynamodb.Table(this, "NiarimTable", {
      tableName: "niarim-table",
      partitionKey: { name: "pk", type: dynamodb.AttributeType.STRING },
      sortKey: { name: "sk", type: dynamodb.AttributeType.STRING },
      billingMode: dynamodb.BillingMode.PROVISIONED,
      readCapacity: indexLayout.table.read,
      writeCapacity: indexLayout.table.write,
      timeToLiveAttribute: "ttl",
      stream: dynamodb.StreamViewType.NEW_AND_OLD_IMAGES,
      removalPolicy: RemovalPolicy.RETAIN, // 誤ってスタックを消しても作品データを失わない
      deletionProtection: true, // API/Consoleからの誤削除を防止（追加の継続料金なし）
      pointInTimeRecoverySpecification: { pointInTimeRecoveryEnabled: false }, // 追加コスト回避（$0方針）
    });

    // GSI2/GSI2Lean：ブックマーク数ランキング（8.5節）と期間別のスコア。
    // GSI3/GSI3Lean：作者別作品一覧（可視のみ、8.4節）・クリエイターミッション。
    // GSI3AllStates/GSI3AllStatesLean：投稿者本人が自分の非公開作品も含めて見るための全件版。
    // GSI4/GSI4Lean：新着表示・検索（可視のみ、8.3節）・毎日のYouTubeの公開状態の確認。
    // GSI6Scheduled：予約公開（SCHEDULED）とYouTubeで消えた作品（YOUTUBE_HIDDEN）の小さな一覧。
    // GSI7：通報・問い合わせの対応状況一覧（9章・20章）。
    for (const index of indexLayout.indexes) {
      table.addGlobalSecondaryIndex({
        indexName: index.name,
        partitionKey: { name: index.partitionKey, type: dynamodb.AttributeType.STRING },
        sortKey: {
          name: index.sortKey,
          type: index.sortKeyType === "N" ? dynamodb.AttributeType.NUMBER : dynamodb.AttributeType.STRING,
        },
        ...(index.projection === "ALL"
          ? { projectionType: dynamodb.ProjectionType.ALL }
          : { projectionType: dynamodb.ProjectionType.INCLUDE, nonKeyAttributes: [...index.projection.include] }),
        readCapacity: index.capacity.read,
        writeCapacity: index.capacity.write,
      });
    }

    // Least-privilege table access per function, instead of
    // table.grantReadWriteData() everywhere (which also grants Scan and
    // BatchGet to functions whose code never issues them). Each action
    // set below is the DynamoDB commands in that function's import
    // graph, plus ConditionCheckItem where it sends TransactWrite
    // condition checks. Only the two sweeps that really scan the table
    // (account erasure, statistics sweep) keep dynamodb:Scan; the
    // public API, moderation worker, minute jobs and mail poller
    // cannot scan the table even if their code is compromised.
    const tableResources = [table.tableArn, `${table.tableArn}/index/*`];
    const grantTableActions = (
      fn: lambda.Function, actions: readonly string[],
    ) => {
      fn.addToRolePolicy(new iam.PolicyStatement({
        actions: actions.map((action) => `dynamodb:${action}`),
        resources: tableResources,
      }));
    };
    // Get/Put/Update/Delete/Query/BatchGet/BatchWrite/TransactWrite, no Scan.
    const tableActionsNoScan = [
      "BatchGetItem", "GetItem", "Query",
      "BatchWriteItem", "PutItem", "UpdateItem", "DeleteItem",
      "ConditionCheckItem",
    ] as const;

    const commonEnvironment = {
      TABLE_NAME: table.tableName,
      // 【要設定】15章のOAuth審査で確定するOAuthクライアントID。
      // cdk.context.jsonまたは `-c googleClientId=...` で上書きする。
      GOOGLE_CLIENT_ID:
        this.node.tryGetContext("googleClientId") ?? "REPLACE_ME",
      // Windows版（デスクトップOAuth）のIDトークンaudience。同じ
      // Google Cloudプロジェクトのデスクトップ用クライアントIDを
      // cdk.context.jsonまたは `-c googleDesktopClientId=...` で渡す。
      // 未設定なら環境変数自体を付けず、従来の検証のままにする。
      ...(this.node.tryGetContext("googleDesktopClientId")
        ? {
            GOOGLE_DESKTOP_CLIENT_ID: String(
              this.node.tryGetContext("googleDesktopClientId"),
            ),
          }
        : {}),
      // 2026-11: Keyless AWS -> Google Cloud Workload Identity Federation.
      // All three values are identifiers, NOT service account private keys.
      // Provider's CEL condition must restrict requests to this Lambda role.
      FCM_PROJECT_ID: "niarim-513201",
      FCM_WIF_AUDIENCE:
        "//iam.googleapis.com/projects/673224289740/locations/global/workloadIdentityPools/niarim-aws-fcm/providers/niarim-aws-lambda",
      FCM_SENDER_SERVICE_ACCOUNT:
        "niarim-fcm-sender@niarim-513201.iam.gserviceaccount.com",
    };

    // Reference video sent with every YouTube status request; a missing work
    // video counts only when this one comes back. Optional override
    // (`-c youtubeStatusCanaryVideoId=...`); the code default is used otherwise.
    const youtubeStatusCanary =
      String(this.node.tryGetContext("youtubeStatusCanaryVideoId") ?? "").trim();
    if (youtubeStatusCanary && !/^[A-Za-z0-9_-]{11}$/.test(youtubeStatusCanary)) {
      throw new Error("youtubeStatusCanaryVideoId must be an 11-character YouTube video id");
    }
    const youtubeStatusCanaryEnvironment: Record<string, string> = youtubeStatusCanary
      ? { YOUTUBE_STATUS_CANARY_VIDEO_ID: youtubeStatusCanary } : {};

    // Moderation thresholds (cdk.json context or `-c`).
    const moderationContext = (name: string, fallback: string) =>
      String(this.node.tryGetContext(name) ?? fallback).trim();
    const moderationNumbers = {
      MODERATION_REPORT_HIDE_THRESHOLD: moderationContext("moderationReportHideThreshold", "3"),
      MODERATION_STRIKE_SUSPEND_THRESHOLD: moderationContext("moderationStrikeSuspendThreshold", "3"),
      MODERATION_MAIL_DAILY_CAP: moderationContext("moderationMailDailyCap", "30"),
    };
    for (const [name, value] of Object.entries(moderationNumbers)) {
      if (!/^[0-9]{1,5}$/.test(value)) throw new Error(`${name} must be a whole number`);
    }
    const moderationEnvironment = {
      ...moderationNumbers,
      MODERATION_ADMIN_PAGE_URL: "https://niarim.miranima-studio.com/admin/",
      MODERATION_NOTIFY_TO: "support@miranima-studio.com",
      MODERATION_NOTIFY_FROM: "NIARIM <support@miranima-studio.com>",
    };
    const inquiryIngestSecretParameter = "/niarim/inquiry/ingest-secret";
    const parameterArn = (name: string) => this.formatArn({
      service: "ssm",
      resource: "parameter",
      resourceName: name.replace(/^\//, ""),
      arnFormat: ArnFormat.SLASH_RESOURCE_NAME,
    });

    const reportSecretArn = String(this.node.tryGetContext("admobReportOAuthSecretArn") ?? "").trim() || undefined;
    const reportSecretParameterName =
      String(this.node.tryGetContext("admobReportOAuthParameterName") ?? "").trim() || undefined;
    const reportingEnabled = Boolean(reportSecretArn || reportSecretParameterName);
    const countryLayerArn = this.node.tryGetContext("rewardedAdCountryLayerArn") as string | undefined;
    const countryDataDirectory = this.node.tryGetContext("rewardedAdCountryDataDirectory") as string | undefined;
    const autoRewardRates = this.node.tryGetContext("rewardedAdAutoRatesEnabled") === "true";
    const rewardedUnitTiers = String(this.node.tryGetContext("rewardedAdUnitTiers") ?? "");
    const rewardedBaseUnit = String(this.node.tryGetContext("admobRewardedAdUnitId") ?? "");
    if (reportSecretArn && reportSecretParameterName) {
      throw new Error("Choose one AdMob reporting OAuth credential source");
    }
    if (countryLayerArn && countryDataDirectory) {
      throw new Error("Choose one country database layer source");
    }
    if ((reportingEnabled && !countryLayerArn && !countryDataDirectory) ||
        (autoRewardRates && !reportingEnabled)) {
      throw new Error("Regional rewarded ads require the country database layer and AdMob reporting OAuth credential");
    }
    const rewardCountryLayer = countryDataDirectory
      ? new lambda.LayerVersion(this, "RewardAdCountryData", {
        code: lambda.Code.fromAsset(path.resolve(countryDataDirectory)),
        description: "IP to Country Lite by DB-IP, CC BY 4.0",
        compatibleRuntimes: [lambda.Runtime.NODEJS_22_X],
      }) : countryLayerArn
        ? lambda.LayerVersion.fromLayerVersionArn(this, "RewardAdCountryLayer", countryLayerArn)
        : undefined;
    const usesCountryLite = countryDataDirectory ||
      /:layer:niarim-reward-country-data:[0-9]+$/.test(countryLayerArn ?? "");

    const apiFunction = new NodejsFunction(this, "ApiFunction", {
      functionName: "niarim-api",
      // Apply retention to the existing default group, including old logs.
      logRetention: FUNCTION_LOG_RETENTION,
      entry: path.join(__dirname, "../src/api/handler.ts"),
      handler: "handler",
      runtime: lambda.Runtime.NODEJS_22_X,
      memorySize: 256,
      ...(rewardCountryLayer ? { layers: [rewardCountryLayer] } : {}),
      timeout: Duration.seconds(10),
      // Explicitly cap the public API at 10 concurrent executions. Requests
      // above this limit are throttled rather than allowing unlimited scale-out.
      // This function also consumes the DynamoDB stream, so stream work shares
      // the same cap and may be delayed during a request burst.
      reservedConcurrentExecutions: 10,
      environment: {
        ...commonEnvironment,
        ...moderationEnvironment,
        MODERATION_ADMIN_EMAILS_PARAMETER: MODERATION_PARAMETERS.adminEmails,
        INQUIRY_INGEST_SECRET_PARAMETER: inquiryIngestSecretParameter,
        ADMIN_ALLOWED_ORIGINS: "https://niarim.miranima-studio.com",
        NOTIFICATION_STREAM_ENABLED: "true",
        // Default-off. ADC must be provisioned using a Google-to-AWS
        // workload identity federation or equivalent secure credential source.
        PLAY_PURCHASE_VERIFICATION_ENABLED:
          this.node.tryGetContext("playPurchaseVerificationEnabled") === "true"
            ? "true" : "false",
        // Independent, non-secret GCP Workload Identity Federation for the
        // Android Publisher API. Do NOT reuse the FCM sender service account.
        // Actual Billing remains OFF until the service account has explicit
        // Play Console API permission and an end-to-end purchase is tested.
        PLAY_WIF_AUDIENCE:
          String(this.node.tryGetContext("playWifAudience") ?? ""),
        PLAY_VERIFIER_SERVICE_ACCOUNT:
          String(this.node.tryGetContext("playVerifierServiceAccount") ?? ""),
        // Real-time Developer Notifications (POST /play/rtdn, Pub/Sub
        // push). Default-off: both identifiers must be set (the push
        // endpoint URL as OIDC audience and the push subscription's
        // service account email) before any delivery is processed;
        // unset, the endpoint refuses everything.
        PLAY_RTDN_AUDIENCE:
          String(this.node.tryGetContext("playRtdnAudience") ?? ""),
        PLAY_RTDN_SERVICE_ACCOUNT_EMAIL:
          String(this.node.tryGetContext("playRtdnServiceAccountEmail") ?? ""),
        // Payout economics and wallet/moderation signoff are independent.
        // Early community policy permits multiple accounts and reciprocal
        // bookmarks; exactly-once credits are still mandatory.
        CREATOR_MISSION_CLAIMS_ENABLED:
          this.node.tryGetContext("creatorMissionClaimsEnabled") === "true"
            ? "true" : "false",
        // Demand-driven 10,000-work candidate scanner; read budget is bounded.
        // Does not mint coins and defaults OFF to protect free-tier capacity.
        CREATOR_QUALIFIED_WORK_SCAN_ENABLED:
          this.node.tryGetContext("creatorQualifiedWorkScanEnabled") === "true"
            ? "true" : "false",
        CREATOR_MISSION_CLAIMS_REVIEW_APPROVED:
          this.node.tryGetContext("creatorMissionClaimsReviewApproved") === "true"
            ? "true" : "false",
        // Ranked placements and social bookmarks need independent
        // anti-sybil review before they can credit coins (default OFF).
        CREATOR_RANKING_REWARDS_REVIEW_APPROVED:
          this.node.tryGetContext("creatorRankingRewardsReviewApproved")==="true"
            ? "true":"false",
        // Authenticated server-clock pilot is candidate-only. No env or
        // CDK context can upgrade device-reported edits to coin-bearing time.
        CREATOR_EDIT_SESSION_PILOT_ENABLED:
          this.node.tryGetContext("creatorEditSessionPilotEnabled")==="true"
            ? "true":"false",
        // All 480-stage grid rewards are owner-approved FINAL amounts.
        // Independent anti-abuse / cross-work consistency review gates
        // still default OFF; economic approval is NOT operational approval.
        // Cumulative login visit tracking is available without payouts.
        // New daily/milestone coin grants require independent human review.
        LOGIN_BONUS_CLAIMS_ENABLED:
          this.node.tryGetContext("loginBonusClaimsEnabled") === "true"
            ? "true" : "false",
        LOGIN_BONUS_REWARDS_REVIEW_APPROVED:
          this.node.tryGetContext("loginBonusRewardsReviewApproved") === "true"
            ? "true" : "false",
        CREATOR_GRID_PAYOUTS_ENABLED:
          this.node.tryGetContext("creatorGridPayoutsEnabled") === "true"
            ? "true" : "false",
        CREATOR_GRID_REWARDS_REVIEW_APPROVED:
          this.node.tryGetContext("creatorGridRewardsReviewApproved") === "true"
            ? "true" : "false",
        // Retain independently authorized recurring/plaza mission settings.
        // Omitting them from CDK would silently revoke current live payouts
        // during a future unrelated infrastructure deployment.
        RECURRING_MISSION_PAYOUTS_ENABLED:
          this.node.tryGetContext("recurringMissionPayoutsEnabled") === "true"
            ? "true" : "false",
        PLAZA_MISSION_PAYOUTS_ENABLED:
          this.node.tryGetContext("plazaMissionPayoutsEnabled") === "true"
            ? "true" : "false",
        PLAY_ANDROID_PACKAGE_NAME: "com.niarim.niarim",
        // Firebase App Check staged enforcement (src/lib/appCheck.ts).
        // Observe-only by default: tokens are verified and counted in
        // an aggregated log line, nothing is blocked. Enforcement is
        // opt-in per route via cdk context, and the Lambda environment
        // can be edited directly for an instant kill switch
        // (APP_CHECK_MODE=off) without a deployment.
        APP_CHECK_MODE:
          this.node.tryGetContext("appCheckMode") === "enforce"
            ? "enforce"
            : this.node.tryGetContext("appCheckMode") === "off"
              ? "off"
              : "observe",
        APP_CHECK_ENFORCE_ROUTES:
          String(this.node.tryGetContext("appCheckEnforceRoutes") ?? ""),
        APP_CHECK_ALLOWED_APP_IDS:
          String(this.node.tryGetContext("appCheckAllowedAppIds") ?? ""),
        // Microsoft Store premium (Windows版). Default-off like Play:
        // verification stays disabled until the Partner Center add-ons
        // and the Entra application exist and their IDs are passed via
        // cdk.context.json or `-c msStoreTenantId=...` etc. The Entra
        // client secret itself lives in SSM Parameter Store
        // (/niarim/msstore/client-secret); only the name is here.
        MSSTORE_PURCHASE_VERIFICATION_ENABLED:
          this.node.tryGetContext("msStorePurchaseVerificationEnabled") === "true"
            ? "true" : "false",
        MSSTORE_TENANT_ID:
          String(this.node.tryGetContext("msStoreTenantId") ?? ""),
        MSSTORE_CLIENT_ID:
          String(this.node.tryGetContext("msStoreClientId") ?? ""),
        MSSTORE_MONTHLY_STORE_ID:
          String(this.node.tryGetContext("msStoreMonthlyStoreId") ?? ""),
        MSSTORE_YEARLY_STORE_ID:
          String(this.node.tryGetContext("msStoreYearlyStoreId") ?? ""),
        MSSTORE_CLIENT_SECRET_PARAMETER: "/niarim/msstore/client-secret",
        // YouTube由来のランキングは追加指標利用の承認があるまで非公開。
        // Playback preflight reads the public YouTube video status server-side.
        // The API key itself lives in SSM (YOUTUBE_API_KEY_PARAMETER above);
        // never ship it in the Flutter binary or an API response.
        YOUTUBE_API_KEY_PARAMETER: YOUTUBE_API_KEY_PARAMETER,
        ...youtubeStatusCanaryEnvironment,
        // All reward issuance remains OFF until real AdMob verification,
        // economics review and explicit human production approval.
        ADMOB_REWARDED_AD_UNIT_ID:
          rewardedBaseUnit,
        ...(rewardCountryLayer ? {
          REWARDED_AD_COUNTRY_DB: usesCountryLite ? "/opt/country.mmdb" : "/opt/GeoLite2-Country.mmdb",
        } : {}),
        ...(reportingEnabled ? { REWARDED_AD_REPORTING_ENABLED: "true" } : {}),
        ...(autoRewardRates ? { REWARDED_AD_AUTO_RATES_ENABLED: "true" } : {}),
        ...(rewardedUnitTiers ? { REWARDED_AD_UNIT_TIERS: rewardedUnitTiers } : {}),
        REWARDED_AD_SSV_ENABLED:
          this.node.tryGetContext("rewardedAdSsvEnabled") === "true"
            ? "true" : "false",
        REWARDED_AD_REVIEW_APPROVED:
          this.node.tryGetContext("rewardedAdReviewApproved") === "true"
            ? "true" : "false",
        // Set a numeric UTC-day grant cap or explicitly select "unlimited".
        REWARDED_AD_DAILY_LIMIT:
          String(this.node.tryGetContext("rewardedAdDailyLimit") ?? ""),
        // Coin exchange development toggles. All amounts are computed again
        // by the backend from the approved fixed catalog before debiting.
        COIN_REDEMPTION_ENABLED:
          this.node.tryGetContext("coinRedemptionEnabled") === "true"
            ? "true" : "false",
        // Financial activation additionally requires independent security
        // approval; prerelease CDK context must never grant entitlements.
        COIN_REDEMPTION_REVIEW_APPROVED:
          this.node.tryGetContext("coinRedemptionReviewApproved") === "true"
            ? "true" : "false",
        COIN_INDIVIDUAL_REDEMPTION_REVIEW_APPROVED:
          this.node.tryGetContext("coinIndividualRedemptionReviewApproved") === "true"
            ? "true" : "false",
        COIN_INDIVIDUAL_RIGHTS_CONSUMERS_APPROVED:
          this.node.tryGetContext("coinIndividualRightsConsumersApproved") === "true"
            ? "true" : "false",
        COIN_PREMIUM_ANNUAL_REDEMPTION_ENABLED:
          this.node.tryGetContext("coinPremiumAnnualRedemptionEnabled") === "true"
            ? "true" : "false",
        COIN_INDIVIDUAL_REDEMPTION_ENABLED:
          this.node.tryGetContext("coinIndividualRedemptionEnabled") === "true"
            ? "true" : "false",
        COIN_FULL_PREMIUM_MONTH_COINS:
          String(this.node.tryGetContext("coinFullPremiumMonthCoins") ?? FINAL_PREMIUM_MONTHLY_COINS),
        COIN_FULL_PREMIUM_YEAR_COINS:
          String(this.node.tryGetContext("coinFullPremiumYearCoins") ?? FINAL_PREMIUM_YEARLY_COINS),
        COIN_PRICE_VERSION:
          String(this.node.tryGetContext("coinPriceVersion") ??
            COIN_BENEFIT_PRICE_VERSION),
      },
      bundling: { minify: true, sourceMap: false },
    });
    grantTableActions(apiFunction, tableActionsNoScan);
    // The API reads only the moderator allowlist and the inquiry ingest secret.
    // SecureStrings use the AWS managed key aws/ssm, whose key policy already
    // allows decryption through SSM for this account (a customer managed key
    // needs kms:Decrypt).
    apiFunction.addToRolePolicy(new iam.PolicyStatement({
      actions: ["ssm:GetParameter"],
      resources: [
        parameterArn(MODERATION_PARAMETERS.adminEmails),
        parameterArn(inquiryIngestSecretParameter),
        // Microsoft Store (Windows) Entra client secret; the parameter
        // is created by the owner when the feature is configured, and
        // a missing parameter simply keeps verification disabled.
        parameterArn("/niarim/msstore/client-secret"),
        parameterArn(YOUTUBE_API_KEY_PARAMETER),
      ],
    }));

    const notificationFailures = new s3.Bucket(this, "NotificationStreamFailures", {
      blockPublicAccess: s3.BlockPublicAccess.BLOCK_ALL,
      encryption: s3.BucketEncryption.S3_MANAGED,
      enforceSSL: true,
      removalPolicy: RemovalPolicy.RETAIN,
      lifecycleRules: [{ expiration: Duration.days(7) }],
    });
    new CfnOutput(this, "NotificationStreamFailureBucket", {
      value: notificationFailures.bucketName,
    });

    // Reuse the already federated API role for FCM. The worker receives only
    // committed DynamoDB changes; an HTTP client cannot trigger this handler.
    apiFunction.addEventSource(new DynamoEventSource(table, {
      startingPosition: lambda.StartingPosition.TRIM_HORIZON,
      batchSize: 1,
      maxRecordAge: Duration.minutes(15),
      retryAttempts: 4,
      reportBatchItemFailures: true,
      onFailure: {
        bind: (mapping, handler) => {
          // Lambda writes the original stream payload to S3. Limit the role to
          // the actions it needs and to buckets owned by this account.
          const conditions = { StringEquals: { "s3:ResourceAccount": this.account } };
          iam.Grant.addToPrincipal({
            grantee: handler,
            actions: ["s3:ListBucket"],
            resourceArns: [notificationFailures.bucketArn],
            conditions,
          }).applyBefore(mapping);
          // Lambda validates PutObject at the destination bucket scope.
          iam.Grant.addToPrincipal({
            grantee: handler,
            actions: ["s3:PutObject"],
            resourceArns: [notificationFailures.arnForObjects("*")],
            conditions,
          }).applyBefore(mapping);
          return { destination: notificationFailures.bucketArn };
        },
      },
      filters: [
        lambda.FilterCriteria.filter({ dynamodb: {
          OldImage: { youtubePrivacyStatus: { S: ["private"] } },
          NewImage: {
            itemType: { S: ["WORK"] },
            youtubePrivacyStatus: { S: ["public"] },
            scheduledReleaseConfirmedAt: { S: [{ exists: true }] },
          },
        } }),
        lambda.FilterCriteria.filter({ eventName: ["INSERT"], dynamodb: {
          NewImage: { itemType: { S: ["WORK"] } },
        } }),
        lambda.FilterCriteria.filter({ dynamodb: {
          OldImage: { isNiarimPublished: { BOOL: [false] } },
          NewImage: {
            itemType: { S: ["WORK"] }, isNiarimPublished: { BOOL: [true] },
            plazaPublicationConfirmedAt: { S: [{ exists: true }] },
          },
        } }),
        // Updated aggregate counts are authoritative, including concurrent writes.
        lambda.FilterCriteria.filter({ eventName: ["MODIFY"], dynamodb: {
          NewImage: { itemType: { S: ["USER", "WORK"] } },
        } }),
        lambda.FilterCriteria.filter({ dynamodb: { NewImage: {
          itemType: { S: ["MISSION_ACTIVITY_V1", "COMMUNITY_ACTIVITY_V1"] },
          pushPending: { BOOL: [true] },
        } } }),
      ],
    }));

    // Moderation worker: a second, separate consumer of the table stream that
    // sees only newly inserted reports. It checks the reporter threshold and
    // mails the support address (it calls no AI). One batch
    // at a time per shard, so a report flood cannot use up the account's
    // Lambda concurrency; POST /reports never waits for it.
    const moderationFunction = new NodejsFunction(this, "ModerationWorkerFunction", {
      functionName: "niarim-moderation-worker",
      logRetention: FUNCTION_LOG_RETENTION,
      entry: path.join(__dirname, "../src/batch/moderationWorker.ts"),
      handler: "handler",
      runtime: lambda.Runtime.NODEJS_22_X,
      memorySize: 256,
      timeout: Duration.seconds(90),
      // Reports are processed one at a time; a burst waits in the DynamoDB stream.
      reservedConcurrentExecutions: 1,
      environment: {
        TABLE_NAME: table.tableName,
        ...moderationEnvironment,
        MODERATION_RESEND_API_KEY_PARAMETER: MODERATION_PARAMETERS.resendApiKey,
      },
      bundling: { minify: true, sourceMap: false },
    });
    grantTableActions(moderationFunction, tableActionsNoScan);
    moderationFunction.addToRolePolicy(new iam.PolicyStatement({
      actions: ["ssm:GetParameter"],
      resources: [parameterArn(MODERATION_PARAMETERS.resendApiKey)],
    }));
    moderationFunction.addEventSource(new DynamoEventSource(table, {
      startingPosition: lambda.StartingPosition.TRIM_HORIZON,
      batchSize: 1,
      // Older reports are still on the admin page; only fresh ones mail.
      maxRecordAge: Duration.hours(1),
      retryAttempts: 2,
      reportBatchItemFailures: true,
      filters: [
        lambda.FilterCriteria.filter({ eventName: ["INSERT"], dynamodb: {
          NewImage: { itemType: { S: ["REPORT"] } },
        } }),
      ],
    }));

    // Lambda Function URL（AuthType: NONE、16章）。
    const functionUrl = apiFunction.addFunctionUrl({
      authType: lambda.FunctionUrlAuthType.NONE,
    });

    // This is not the retired video-statistics batch. A low-cost minute
    // rule (1) queries only scheduled work IDs and confirms YouTube is
    // PUBLIC before inserting a release into NIARIM's discovery indexes, and
    // (2) runs one page of the daily YouTube status check (privacy status
    // only, 49 works per videos.list call; see src/batch/youtubeStatusCheck.ts).
    // The function name stays the same so the deploy role needs no change.
    const releaseFunction = new NodejsFunction(this, "ScheduledReleaseFunction", {
      functionName: "niarim-scheduled-release",
      logRetention: FUNCTION_LOG_RETENTION,
      entry: path.join(__dirname, "../src/batch/minuteJobs.ts"),
      handler: "handler",
      runtime: lambda.Runtime.NODEJS_22_X,
      memorySize: 128,
      timeout: Duration.seconds(60),
      // Scheduled work should not overlap; a busy invocation throttles the next tick.
      reservedConcurrentExecutions: 1,
      environment: {
        TABLE_NAME: table.tableName,
        YOUTUBE_API_KEY_PARAMETER: YOUTUBE_API_KEY_PARAMETER,
        ...youtubeStatusCanaryEnvironment,
      },
      bundling: { minify: true, sourceMap: false },
    });
    grantTableActions(releaseFunction, tableActionsNoScan);
    releaseFunction.addToRolePolicy(new iam.PolicyStatement({
      actions: ["ssm:GetParameter"],
      resources: [parameterArn(YOUTUBE_API_KEY_PARAMETER)],
    }));
    new events.Rule(this, "ScheduledReleaseMinuteRule", {
      schedule: events.Schedule.rate(Duration.minutes(1)),
      targets: [new targets.LambdaFunction(releaseFunction)],
    });

    const accountErasureFunction = new NodejsFunction(this, "AccountErasureFunction", {
      entry: path.join(__dirname, "../src/batch/accountErasure.ts"),
      logRetention: FUNCTION_LOG_RETENTION,
      handler: "handler",
      runtime: lambda.Runtime.NODEJS_22_X,
      memorySize: 256,
      timeout: Duration.seconds(40),
      // A single deletion sweep is enough; the scheduled rule runs every minute.
      reservedConcurrentExecutions: 1,
      environment: { TABLE_NAME: table.tableName },
      bundling: { minify: true, sourceMap: false },
    });
    grantTableActions(accountErasureFunction, [
      "GetItem", "Query", "Scan",
      "BatchWriteItem", "PutItem", "UpdateItem", "DeleteItem",
      "ConditionCheckItem",
    ]);
    new events.Rule(this, "AccountErasureMinuteRule", {
      schedule: events.Schedule.rate(Duration.minutes(1)),
      targets: [new targets.LambdaFunction(accountErasureFunction)],
    });

    if (reportingEnabled) {
      const reportSecret = reportSecretArn
        ? secretsmanager.Secret.fromSecretCompleteArn(
          this, "AdmobReportOAuthSecret", reportSecretArn,
        )
        : undefined;
      const reportFunction = new NodejsFunction(this, "RewardAdRevenueFunction", {
        functionName: "niarim-reward-ad-revenue",
        logRetention: FUNCTION_LOG_RETENTION,
        entry: path.join(__dirname, "../src/batch/rewardAdRevenue.ts"),
        handler: "handler",
        runtime: lambda.Runtime.NODEJS_22_X,
        memorySize: 256,
        timeout: Duration.seconds(60),
        reservedConcurrentExecutions: 1,
        environment: {
          TABLE_NAME: table.tableName,
          ADMOB_REWARDED_AD_UNIT_ID: rewardedBaseUnit,
          ...(reportSecret ? { ADMOB_REPORT_OAUTH_SECRET_ARN: reportSecret.secretArn } : {}),
          ...(reportSecretParameterName
            ? { ADMOB_REPORT_OAUTH_PARAMETER_NAME: reportSecretParameterName } : {}),
          REWARDED_AD_UNIT_TIERS: rewardedUnitTiers,
        },
      });
      reportSecret?.grantRead(reportFunction);
      if (reportSecretParameterName) {
        reportFunction.addToRolePolicy(new iam.PolicyStatement({
          actions: ["ssm:GetParameter"],
          resources: [parameterArn(reportSecretParameterName)],
        }));
      }
      reportFunction.addToRolePolicy(new iam.PolicyStatement({
        actions: ["dynamodb:Query", "dynamodb:PutItem"],
        resources: [table.tableArn],
        conditions: {
          "ForAllValues:StringEquals": { "dynamodb:LeadingKeys": ["REWARDED_AD_OPTIMIZATION"] },
        },
      }));
      new events.Rule(this, "RewardAdRevenueDailyRule", {
        schedule: events.Schedule.cron({ minute: "15", hour: "20" }),
        targets: [new targets.LambdaFunction(reportFunction, {
          retryAttempts: 2, maxEventAge: Duration.hours(3),
        })],
      });
    }

    // YouTube再生数の定期取得は採用しない。再生数の統計バッチは作成しない。
    // （毎日の公開状態の確認は上の分ごとの関数が行い、再生数は取得しない。）
    // ランキングはNIARIM独自ブックマークのGSI2から取得する。
    // 再生回数・高評価数・コメント数の29日掃引（YouTube API開発者ポリシー
    // III.E.4、src/batch/statsSweep.ts）。開かれたときの更新
    // （playback-status）と合わせ、APIキーで取った数を30日以内に取り直すか
    // 消す。作品ごとの小さな印（STATS_DUE、GSIの属性なし）に次に見る時刻を
    // 持ち、1時間ごとの実行は期限の来た印だけを読む（表全体は読まない）。
    // 取り直せないまま期限（29日経過日の23時・日本時間）を過ぎた数は消す。
    // 28日ごとに表を一巡して印を書き直し、公開中の作品の欠けた索引のキーを
    // 直す。読み書きは一定の速さに抑え、実行は重ならない（表のリース）。
    const statsSweepFunction = new NodejsFunction(this, "StatsSweepFunction", {
      functionName: "niarim-stats-sweep",
      logRetention: FUNCTION_LOG_RETENTION,
      entry: path.join(__dirname, "../src/batch/statsSweep.ts"),
      handler: "handler",
      runtime: lambda.Runtime.NODEJS_22_X,
      memorySize: 256,
      timeout: Duration.minutes(5),
      // Prevent overlapping page sweeps; continuation is async and retries after this run.
      reservedConcurrentExecutions: 1,
      environment: {
        TABLE_NAME: table.tableName,
        YOUTUBE_API_KEY_PARAMETER: YOUTUBE_API_KEY_PARAMETER,
        SELF_FUNCTION_NAME: "niarim-stats-sweep",
        // 作品広場にない作品の「YouTubeで削除」の判定に使う公開状態の
        // 取得でも、毎日の確認と同じ参照の動画で答えを確かめる。
        ...youtubeStatusCanaryEnvironment,
      },
      bundling: { minify: true, sourceMap: false },
    });
    grantTableActions(statsSweepFunction, [
      ...tableActionsNoScan, "Scan",
    ]);
    statsSweepFunction.addToRolePolicy(new iam.PolicyStatement({
      actions: ["ssm:GetParameter"],
      resources: [parameterArn(YOUTUBE_API_KEY_PARAMETER)],
    }));
    // 残りがある実行が続きを始める自己呼び出しに必要。grantInvoke（ロールへの
    // ポリシー追加）では関数とロールの依存が循環するため、関数の
    // リソースポリシーで自分のロールの呼び出しを許可する。
    const sweepRole = statsSweepFunction.role;
    if (!sweepRole) throw new Error("StatsSweepFunction role is missing");
    statsSweepFunction.addPermission("AllowSelfInvoke", {
      principal: new iam.ArnPrincipal(sweepRole.roleArn),
      action: "lambda:InvokeFunction",
    });
    new events.Rule(this, "StatsSweepHourlyRule", {
      schedule: events.Schedule.rate(Duration.hours(1)),
      targets: [new targets.LambdaFunction(statsSweepFunction)],
    });

    // Mail to support@ and contact@: the mail server keeps it and forwards a
    // copy to one copy mailbox; this job reads that mailbox over IMAP every
    // five minutes, stores each mail as an inquiry and deletes the copy
    // (src/batch/inquiryMailPoll.ts). Runs never overlap (a lease item in
    // the table). The rule target is not retried; the function keeps Lambda's
    // default async retries because the handler never throws, and a retry
    // after a crash or timeout is harmless (the lease and a conditional Put
    // keyed on the mail stop double work). Setting retryAttempts here would
    // add an AWS::Lambda::EventInvokeConfig, which the deploy role may not
    // create.
    const inquiryMailPollFunction = new NodejsFunction(this, "InquiryMailPollFunction", {
      functionName: "niarim-inquiry-mail-poll",
      logRetention: FUNCTION_LOG_RETENTION,
      entry: path.join(__dirname, "../src/batch/inquiryMailPoll.ts"),
      handler: "handler",
      runtime: lambda.Runtime.NODEJS_22_X,
      memorySize: 256,
      timeout: Duration.seconds(120),
      // The poller has a DynamoDB lease and must not run overlapping sessions.
      reservedConcurrentExecutions: 1,
      environment: {
        TABLE_NAME: table.tableName,
        INQUIRY_IMAP_HOST_PARAMETER: INQUIRY_MAILBOX_PARAMETERS.host,
        INQUIRY_IMAP_USER_PARAMETER: INQUIRY_MAILBOX_PARAMETERS.user,
        INQUIRY_IMAP_PASSWORD_PARAMETER: INQUIRY_MAILBOX_PARAMETERS.password,
      },
      bundling: { minify: true, sourceMap: false },
    });
    grantTableActions(inquiryMailPollFunction, [
      "PutItem", "UpdateItem", "DeleteItem",
    ]);
    // SecureString values use the AWS-managed aws/ssm key, which the SSM
    // service decrypts for callers allowed ssm:GetParameter.
    inquiryMailPollFunction.addToRolePolicy(new iam.PolicyStatement({
      actions: ["ssm:GetParameter"],
      resources: Object.values(INQUIRY_MAILBOX_PARAMETERS).map(parameterArn),
    }));
    new events.Rule(this, "InquiryMailPollRule", {
      schedule: events.Schedule.rate(Duration.minutes(5)),
      targets: [new targets.LambdaFunction(inquiryMailPollFunction, {
        retryAttempts: 2,
        maxEventAge: Duration.minutes(15),
      })],
    });

    // Monitoring alarms are opt-in (lib/monitoring.ts): the default
    // synth creates none, so merging this code changes nothing in
    // production and cannot bill. Enable with
    // `-c monitoringAlarmsEnabled=true` only after confirming the
    // account's existing CloudWatch alarm count keeps the total
    // within the 10-alarm Always Free allowance.
    if (this.node.tryGetContext("monitoringAlarmsEnabled") === "true") {
      const alertEmail =
        String(this.node.tryGetContext("monitoringAlertEmail") ?? "").trim() ||
        "support@miranima-studio.com";
      if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(alertEmail)) {
        throw new Error("monitoringAlertEmail must be an email address");
      }
      addMonitoringAlarms(this, {
        apiFunction,
        moderationFunction,
        releaseFunction,
        inquiryMailPollFunction,
        statsSweepFunction,
        table,
      }, alertEmail);
    }

    new CfnOutput(this, "ApiFunctionUrl", { value: functionUrl.url });
    new CfnOutput(this, "AdmobSsvCallbackUrl", {
      value: `${functionUrl.url}admob/ssv`,
      description: "Configure this URL ONLY in the AdMob rewarded-ad SSV setting",
    });
    new CfnOutput(this, "TableName", { value: table.tableName });
  }
}
