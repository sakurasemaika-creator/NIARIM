import { App } from "aws-cdk-lib";
import { Template } from "aws-cdk-lib/assertions";
import { beforeAll, describe, expect, it } from "vitest";
import { NiarimBackendStack } from "../lib/niarim-backend-stack";

/**
 * Lambda execution roles and concurrency caps, synthesized.
 *
 * Every function must carry an explicit reserved-concurrency cap, and
 * its DynamoDB actions must be the ones its code issues: only the two
 * sweeps that really scan may Scan, the mail poller may only
 * Put/Update/Delete its inquiry and lease rows, and no policy may use
 * a wildcard action. (grantReadWriteData everywhere granted Scan and
 * BatchGet to functions that never issue them.)
 */

interface Statement {
  Action?: string | string[];
  Resource?: unknown;
}
interface Policy {
  Properties: {
    PolicyDocument: { Statement: Statement[] };
    Roles?: { Ref?: string }[];
  };
}
interface Fn {
  Properties: {
    FunctionName?: string;
    ReservedConcurrentExecutions?: number;
    Role?: { "Fn::GetAtt"?: [string, string] };
  };
}

let template: Template;
let functions: Record<string, Fn>;
let policies: Policy[];

beforeAll(() => {
  template = Template.fromStack(new NiarimBackendStack(new App(), "LeastPrivilege", {
    env: { account: "123456789012", region: "ap-northeast-1" },
  }));
  functions = template.findResources("AWS::Lambda::Function") as
    Record<string, Fn>;
  policies = Object.values(
    template.findResources("AWS::IAM::Policy")) as Policy[];
}, 120_000);

/** The DynamoDB actions granted to one function's role. */
function dynamoActionsOf(functionName: string): Set<string> {
  const entry = Object.values(functions).find(
    (fn) => fn.Properties.FunctionName === functionName);
  expect(entry, functionName).toBeDefined();
  const roleId = entry!.Properties.Role?.["Fn::GetAtt"]?.[0];
  expect(roleId, functionName).toBeDefined();
  const actions = new Set<string>();
  for (const policy of policies) {
    if (!policy.Properties.Roles?.some((role) => role.Ref === roleId)) {
      continue;
    }
    for (const statement of policy.Properties.PolicyDocument.Statement) {
      for (const action of [statement.Action ?? []].flat()) {
        if (action.startsWith("dynamodb:")) actions.add(action);
      }
    }
  }
  return actions;
}

describe("Lambda concurrency caps", () => {
  it("every function has an explicit reserved-concurrency cap", () => {
    const entries = Object.entries(functions);
    expect(entries.length).toBeGreaterThanOrEqual(6);
    for (const [logicalId, fn] of entries) {
      // The log-retention helper is CDK's own singleton, not NIARIM's.
      if (logicalId.startsWith("LogRetention")) continue;
      expect(
        fn.Properties.ReservedConcurrentExecutions,
        fn.Properties.FunctionName ?? logicalId,
      ).toBeGreaterThanOrEqual(1);
    }
    const api = Object.values(functions).find(
      (fn) => fn.Properties.FunctionName === "niarim-api");
    expect(api?.Properties.ReservedConcurrentExecutions).toBe(10);
  });
});

describe("Lambda DynamoDB least privilege", () => {
  it("no policy grants a wildcard action", () => {
    for (const policy of policies) {
      for (const statement of policy.Properties.PolicyDocument.Statement) {
        for (const action of [statement.Action ?? []].flat()) {
          expect(action).not.toBe("*");
          expect(action.endsWith(":*"), action).toBe(false);
        }
      }
    }
  });

  it("only the two scanning sweeps may Scan the table", () => {
    for (const name of [
      "niarim-api", "niarim-moderation-worker",
      "niarim-scheduled-release", "niarim-inquiry-mail-poll",
    ]) {
      expect(dynamoActionsOf(name).has("dynamodb:Scan"), name).toBe(false);
    }
    for (const name of ["niarim-stats-sweep"]) {
      expect(dynamoActionsOf(name).has("dynamodb:Scan"), name).toBe(true);
    }
    // Account erasure has no fixed function name; find it by logical id.
    const erasure = Object.entries(functions).find(([logicalId]) =>
      logicalId.startsWith("AccountErasureFunction"));
    expect(erasure).toBeDefined();
    const roleId = erasure![1].Properties.Role?.["Fn::GetAtt"]?.[0];
    const actions = new Set<string>();
    for (const policy of policies) {
      if (!policy.Properties.Roles?.some((role) => role.Ref === roleId)) {
        continue;
      }
      for (const statement of policy.Properties.PolicyDocument.Statement) {
        for (const action of [statement.Action ?? []].flat()) {
          if (action.startsWith("dynamodb:")) actions.add(action);
        }
      }
    }
    expect(actions.has("dynamodb:Scan")).toBe(true);
    expect(actions.has("dynamodb:BatchGetItem")).toBe(false);
  });

  it("the mail poller can only write its inquiry and lease rows", () => {
    expect([...dynamoActionsOf("niarim-inquiry-mail-poll")].sort()).toEqual([
      "dynamodb:DeleteItem", "dynamodb:PutItem", "dynamodb:UpdateItem",
    ]);
  });

  it("the API keeps the commands it issues, minus Scan", () => {
    const actions = dynamoActionsOf("niarim-api");
    for (const needed of [
      "dynamodb:GetItem", "dynamodb:Query", "dynamodb:BatchGetItem",
      "dynamodb:PutItem", "dynamodb:UpdateItem", "dynamodb:DeleteItem",
      "dynamodb:BatchWriteItem", "dynamodb:ConditionCheckItem",
    ]) {
      expect(actions.has(needed), needed).toBe(true);
    }
  });
});
