// Reads the production table, Lambda environments and stream filters from the
// CDK stack itself, so the local plaza runs on the same definitions as AWS.
// Synth only: no AWS call, no asset bundling (`aws:cdk:bundling-stacks: []`).
import { App } from "aws-cdk-lib";
import { Template } from "aws-cdk-lib/assertions";
import cdkJson from "../../cdk.json";
import { NiarimBackendStack } from "../../lib/niarim-backend-stack";

/** What a Lambda gets from its DynamoDB stream event source mapping. */
export interface StreamConsumer {
  /** `FunctionName` of the Lambda, or its logical id when it has none. */
  functionName: string;
  batchSize: number;
  /** EventBridge-style patterns; a record is delivered when any matches. */
  filters: unknown[];
}

export interface StackDefinitions {
  table: {
    keySchema: { AttributeName: string; KeyType: string }[];
    attributeDefinitions: { AttributeName: string; AttributeType: string }[];
    globalSecondaryIndexes: {
      IndexName: string;
      KeySchema: { AttributeName: string; KeyType: string }[];
      Projection: { ProjectionType: string; NonKeyAttributes?: string[] };
    }[];
    streamViewType: string;
    ttlAttribute?: string;
    /** Provisioned read/write units of the table ("table") and each index. */
    provisioned: Record<string, { read: number; write: number }>;
  };
  /** Lambda environment by `FunctionName` (logical id when unnamed). */
  environments: Record<string, Record<string, unknown>>;
  streamConsumers: StreamConsumer[];
}

const cached = new Map<string, StackDefinitions>();

/**
 * Synthesises the stack with the context `cdk deploy` uses (cdk.json). [stage]
 * (or NIARIM_PLAZA_INDEX_STAGE) runs the plaza on another step of the index
 * migration (lib/plazaIndexLayout.ts) than the one cdk.json deploys.
 */
export function stackDefinitions(stage?: number): StackDefinitions {
  const chosen = stage ?? (process.env.NIARIM_PLAZA_INDEX_STAGE
    ? Number(process.env.NIARIM_PLAZA_INDEX_STAGE) : undefined);
  const cacheKey = String(chosen ?? "cdk.json");
  const known = cached.get(cacheKey);
  if (known) return known;
  const app = new App({
    context: {
      ...cdkJson.context, "aws:cdk:bundling-stacks": [],
      ...(chosen !== undefined ? { plazaIndexStage: chosen } : {}),
    },
  });
  const template = Template.fromStack(new NiarimBackendStack(app, "LocalPlaza")).toJSON() as {
    Resources: Record<string, { Type: string; Properties?: Record<string, any> }>;
  };
  const resources = Object.entries(template.Resources);
  const tables = resources.filter(([, r]) => r.Type === "AWS::DynamoDB::Table");
  if (tables.length !== 1) throw new Error(`expected one table, found ${tables.length}`);
  const [tableId, table] = tables[0];
  const p = table.Properties!;

  const functionNames = new Map<string, string>();
  const environments: Record<string, Record<string, unknown>> = {};
  for (const [id, r] of resources) {
    if (r.Type !== "AWS::Lambda::Function") continue;
    const name = typeof r.Properties?.FunctionName === "string" ? r.Properties.FunctionName : id;
    functionNames.set(id, name);
    environments[name] = r.Properties?.Environment?.Variables ?? {};
  }

  const streamConsumers: StreamConsumer[] = [];
  for (const [, r] of resources) {
    if (r.Type !== "AWS::Lambda::EventSourceMapping") continue;
    const props = r.Properties!;
    const source = JSON.stringify(props.EventSourceArn ?? "");
    if (!source.includes(tableId)) continue;
    const ref = props.FunctionName?.Ref as string | undefined;
    const name = (ref && functionNames.get(ref)) ?? String(props.FunctionName);
    streamConsumers.push({
      functionName: name,
      batchSize: props.BatchSize ?? 100,
      filters: (props.FilterCriteria?.Filters ?? []).map(
        (f: { Pattern: string }) => JSON.parse(f.Pattern),
      ),
    });
  }

  const definitions: StackDefinitions = {
    table: {
      keySchema: p.KeySchema,
      attributeDefinitions: p.AttributeDefinitions,
      globalSecondaryIndexes: (p.GlobalSecondaryIndexes ?? []).map((g: any) => ({
        IndexName: g.IndexName,
        KeySchema: g.KeySchema,
        Projection: g.Projection,
      })),
      streamViewType: p.StreamSpecification?.StreamViewType,
      ttlAttribute: p.TimeToLiveSpecification?.Enabled
        ? p.TimeToLiveSpecification.AttributeName : undefined,
      provisioned: Object.fromEntries([
        ["table", p.ProvisionedThroughput],
        ...(p.GlobalSecondaryIndexes ?? []).map((g: any) => [g.IndexName, g.ProvisionedThroughput]),
      ].map(([name, t]: any) => [name, { read: t.ReadCapacityUnits, write: t.WriteCapacityUnits }])),
    },
    environments,
    streamConsumers,
  };
  cached.set(cacheKey, definitions);
  return definitions;
}

/**
 * Lambda event filtering (the EventBridge pattern subset the stack uses:
 * value lists, `{exists}`, nested objects). Patterns are matched against the
 * stream record exactly as AWS does (`dynamodb.NewImage.itemType.S`, ...).
 */
export function matchesPattern(pattern: unknown, value: unknown): boolean {
  if (Array.isArray(pattern)) {
    return pattern.some((option) => {
      if (option && typeof option === "object" && "exists" in (option as object)) {
        return (option as { exists: boolean }).exists === (value !== undefined);
      }
      return value === option;
    });
  }
  if (pattern && typeof pattern === "object") {
    if (value === undefined || value === null || typeof value !== "object") {
      // `{ field: [{exists: false}] }` may still match an absent object.
      return Object.values(pattern as object).every((inner) =>
        matchesPattern(inner, undefined));
    }
    return Object.entries(pattern as object).every(([key, inner]) =>
      matchesPattern(inner, (value as Record<string, unknown>)[key]));
  }
  return false;
}
