import { App } from "aws-cdk-lib";
import { Match, Template } from "aws-cdk-lib/assertions";
import { expect, it } from "vitest";
import { NiarimBackendStack } from "../lib/niarim-backend-stack";

// Each synth bundles every Lambda with esbuild; the 5 s default is too tight.
const SYNTH_TIMEOUT_MS = 60_000;

it("applies 30-day retention to the API and scheduled Lambda log groups", () => {
  const app = new App({
    context: {
      admobReportOAuthSecretArn: "arn:aws:secretsmanager:ap-northeast-1:123456789012:secret:niarim-test-abcdef",
      rewardedAdCountryLayerArn: "arn:aws:lambda:ap-northeast-1:123456789012:layer:country-test:1",
    },
  });
  const template = Template.fromStack(new NiarimBackendStack(app, "Retention"));
  for (const functionName of [
    "niarim-api",
    "niarim-scheduled-release",
    "niarim-reward-ad-revenue",
    "niarim-moderation-worker",
  ]) {
    const functionId = template.getResourceId("AWS::Lambda::Function", {
      Properties: { FunctionName: functionName },
    });
    template.hasResourceProperties("Custom::LogRetention", {
      LogGroupName: { "Fn::Join": ["", ["/aws/lambda/", { Ref: functionId }]] },
      RetentionInDays: 30,
    });
  }
}, SYNTH_TIMEOUT_MS);

it("retains discarded notification records with scoped access and expiry", () => {
  const app = new App();
  const template = Template.fromStack(new NiarimBackendStack(app, "Test", {
    env: { account: "123456789012", region: "ap-northeast-1" },
  }));
  const bucketProperties = {
    BucketEncryption: {
      ServerSideEncryptionConfiguration: [{
        ServerSideEncryptionByDefault: { SSEAlgorithm: "AES256" },
      }],
    },
    LifecycleConfiguration: { Rules: [{ ExpirationInDays: 7, Status: "Enabled" }] },
    PublicAccessBlockConfiguration: {
      BlockPublicAcls: true,
      BlockPublicPolicy: true,
      IgnorePublicAcls: true,
      RestrictPublicBuckets: true,
    },
  };
  const bucketId = template.getResourceId("AWS::S3::Bucket", {
    Properties: bucketProperties,
    DeletionPolicy: "Retain",
  });
  const bucketArn = { "Fn::GetAtt": [bucketId, "Arn"] };
  template.hasResourceProperties("AWS::Lambda::EventSourceMapping", {
    DestinationConfig: { OnFailure: { Destination: bucketArn } },
    MaximumRetryAttempts: 4,
    MaximumRecordAgeInSeconds: 900,
    FunctionResponseTypes: ["ReportBatchItemFailures"],
  });
  const mappings = template.findResources("AWS::Lambda::EventSourceMapping");
  const filters = JSON.stringify(mappings);
  expect(filters).toContain("COMMUNITY_ACTIVITY_V1");
  expect(filters).not.toMatch(/FOLLOWER_RECORD|BOOKMARK|REPOST/);
  template.hasResourceProperties("AWS::IAM::Policy", {
    PolicyDocument: {
      Statement: Match.arrayWith([
        {
          Action: "s3:ListBucket",
          Condition: { StringEquals: { "s3:ResourceAccount": "123456789012" } },
          Effect: "Allow",
          Resource: bucketArn,
        },
        {
          Action: "s3:PutObject",
          Condition: { StringEquals: { "s3:ResourceAccount": "123456789012" } },
          Effect: "Allow",
          Resource: { "Fn::Join": ["", [bucketArn, "/*"]] },
        },
      ]),
    },
  });
  expect(template.findOutputs("NotificationStreamFailureBucket", {
    Value: { Ref: bucketId },
  })).toHaveProperty("NotificationStreamFailureBucket");
}, SYNTH_TIMEOUT_MS);

it("uses a scoped SSM GetParameter grant for AdMob reporting OAuth", () => {
  const app = new App({
    context: {
      admobReportOAuthParameterName: "/niarim/admob/report-oauth",
      rewardedAdCountryLayerArn:
        "arn:aws:lambda:ap-northeast-1:123456789012:layer:country-test:1",
    },
  });
  const template = Template.fromStack(new NiarimBackendStack(app, "SsmAdMob"));
  const functions = template.findResources("AWS::Lambda::Function") as Record<string, any>;
  const reportFunction = Object.values(functions).find(
    (resource) => resource.Properties?.FunctionName === "niarim-reward-ad-revenue",
  );
  expect(reportFunction).toBeDefined();
  const variables = reportFunction.Properties.Environment.Variables;
  expect(variables.ADMOB_REPORT_OAUTH_PARAMETER_NAME)
    .toBe("/niarim/admob/report-oauth");
  expect(variables.ADMOB_REPORT_OAUTH_SECRET_ARN).toBeUndefined();

  const policies = JSON.stringify(template.findResources("AWS::IAM::Policy"));
  expect(policies).toContain("ssm:GetParameter");
  expect(policies).toContain("parameter/niarim/admob/report-oauth");
}, SYNTH_TIMEOUT_MS);
