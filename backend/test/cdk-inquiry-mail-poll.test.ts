import { App } from "aws-cdk-lib";
import { Match, Template } from "aws-cdk-lib/assertions";
import { beforeAll, describe, expect, it } from "vitest";
import { NiarimBackendStack } from "../lib/niarim-backend-stack";

// Synthesizing bundles every Lambda with esbuild, which takes several seconds.
let template: Template;
beforeAll(() => {
  template = Template.fromStack(new NiarimBackendStack(new App(), "InquiryMailPoll", {
    env: { account: "123456789012", region: "ap-northeast-1" },
  }));
}, 120_000);

const PARAMETERS = [
  "/niarim/inquiry/imap-host",
  "/niarim/inquiry/imap-user",
  "/niarim/inquiry/imap-password",
];

function pollFunction(): [string, { Properties: Record<string, any> }] {
  const found = Object.entries(template.findResources("AWS::Lambda::Function", {
    Properties: { FunctionName: "niarim-inquiry-mail-poll" },
  }));
  expect(found).toHaveLength(1);
  return found[0] as [string, { Properties: Record<string, any> }];
}

describe("inquiry mailbox poller", () => {
  it("is one named function with the parameter names (never values) in its environment", () => {
    const [, fn] = pollFunction();
    expect(fn.Properties.Timeout).toBe(120);
    expect(fn.Properties.MemorySize).toBe(256);
    expect(fn.Properties.Runtime).toBe("nodejs22.x");
    expect(fn.Properties.Environment.Variables).toMatchObject({
      INQUIRY_IMAP_HOST_PARAMETER: PARAMETERS[0],
      INQUIRY_IMAP_USER_PARAMETER: PARAMETERS[1],
      INQUIRY_IMAP_PASSWORD_PARAMETER: PARAMETERS[2],
    });
    expect(Object.keys(fn.Properties.Environment.Variables).sort()).toEqual([
      "INQUIRY_IMAP_HOST_PARAMETER",
      "INQUIRY_IMAP_PASSWORD_PARAMETER",
      "INQUIRY_IMAP_USER_PARAMETER",
      "TABLE_NAME",
    ]);
  });

  it("runs every five minutes and retries transient target delivery failures within 15 minutes", () => {
    const [logicalId] = pollFunction();
    template.hasResourceProperties("AWS::Events::Rule", {
      ScheduleExpression: "rate(5 minutes)",
      Targets: [Match.objectLike({
        Arn: { "Fn::GetAtt": [logicalId, "Arn"] },
        RetryPolicy: { MaximumRetryAttempts: 2, MaximumEventAgeInSeconds: 900 },
      })],
    });
  });

  it("adds no async invoke config, which the deploy role may not create", () => {
    const [logicalId] = pollFunction();
    const configs = Object.values(template.findResources("AWS::Lambda::EventInvokeConfig"))
      .filter((config) => JSON.stringify((config as any).Properties.FunctionName).includes(logicalId));
    expect(configs).toEqual([]);
  });

  it("may read exactly the three mailbox parameters and nothing else from SSM", () => {
    const [logicalId] = pollFunction();
    const roleId = (pollFunction()[1].Properties.Role as { "Fn::GetAtt": string[] })["Fn::GetAtt"][0];
    const policies = Object.values(template.findResources("AWS::IAM::Policy"))
      .filter((policy) => JSON.stringify((policy as any).Properties.Roles).includes(roleId));
    const statements = policies.flatMap((policy) =>
      (policy as any).Properties.PolicyDocument.Statement as Record<string, unknown>[]);
    const ssm = statements.filter((s) => JSON.stringify(s.Action).includes("ssm"));
    expect(ssm).toHaveLength(1);
    expect(ssm[0].Action).toBe("ssm:GetParameter");
    const resources = JSON.stringify(ssm[0].Resource);
    for (const name of PARAMETERS) expect(resources).toContain(`:parameter${name}`);
    expect((ssm[0].Resource as unknown[])).toHaveLength(3);
    expect(resources).not.toContain("*");
    expect(JSON.stringify(statements)).not.toContain("kms:");
    expect(logicalId).toBeTruthy();
  });

  it("adds no index and keeps the capacity plan", () => {
    const [table] = Object.values(template.findResources("AWS::DynamoDB::Table"));
    const indexes = (table as { Properties: { GlobalSecondaryIndexes: { IndexName: string }[] } })
      .Properties.GlobalSecondaryIndexes.map((index) => index.IndexName);
    expect(indexes).toEqual(["GSI2", "GSI3", "GSI3AllStates", "GSI4", "GSI6Scheduled", "GSI7"]);
  });
});
