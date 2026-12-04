// DynamoDB capacity of the local plaza's requests: every call the backend
// makes through its document client asks DynamoDB Local for the consumed
// capacity (ReturnConsumedCapacity=INDEXES) and adds it to the current label.
// DynamoDB Local applies the AWS rules (1 KB per write unit, 4 KB per read
// unit, half for eventually consistent reads, twice for transactions, two
// index writes when an index key changes), so the numbers are the ones the
// provisioned table would be charged.
import type { DynamoDBDocumentClient } from "@aws-sdk/lib-dynamodb";

interface ConsumedCapacityShape {
  TableName?: string;
  CapacityUnits?: number;
  Table?: { CapacityUnits?: number };
  GlobalSecondaryIndexes?: Record<string, { CapacityUnits?: number }>;
}

// The document client hands the low-level command to the middleware stack.
const READ_COMMANDS = new Set([
  "GetItemCommand", "QueryCommand", "ScanCommand", "BatchGetItemCommand", "TransactGetItemsCommand",
]);
const CAPACITY_COMMANDS = new Set([
  ...READ_COMMANDS, "PutItemCommand", "UpdateItemCommand", "DeleteItemCommand",
  "BatchWriteItemCommand", "TransactWriteItemsCommand",
]);

/** Capacity units by table/index, split into reads and writes. */
export type CapacityTally = Record<string, { read: number; write: number }>;

/** Asks DynamoDB Local for the consumed capacity of every call made through
 * [client] and adds it to the tally of the current label. */
export class CapacityMeter {
  private label = "other";
  readonly byLabel = new Map<string, CapacityTally>();
  readonly callsByLabel = new Map<string, number>();

  attach(client: DynamoDBDocumentClient): void {
    client.middlewareStack.add(
      (next, context) => async (args) => {
        const command = String((context as { commandName?: string }).commandName ?? "");
        const input = (args as { input: Record<string, unknown> }).input;
        const metered = CAPACITY_COMMANDS.has(command);
        if (metered && input.ReturnConsumedCapacity === undefined) {
          input.ReturnConsumedCapacity = "INDEXES";
        }
        const result = await next(args);
        if (metered) {
          const consumed = (result.output as { ConsumedCapacity?: ConsumedCapacityShape | ConsumedCapacityShape[] })
            .ConsumedCapacity;
          this.add(consumed, READ_COMMANDS.has(command) ? "read" : "write");
        }
        return result;
      },
      { step: "initialize", name: "localCapacityMeter" },
    );
  }

  /** Runs [work] with its DynamoDB use counted under [label]. Not for
   * overlapping work with different labels. */
  async measure<T>(label: string, work: () => Promise<T>): Promise<T> {
    const previous = this.label;
    this.label = label;
    this.callsByLabel.set(label, (this.callsByLabel.get(label) ?? 0) + 1);
    try {
      return await work();
    } finally {
      this.label = previous;
    }
  }

  private add(consumed: ConsumedCapacityShape | ConsumedCapacityShape[] | undefined, kind: "read" | "write"): void {
    if (!consumed) return;
    const tally = this.byLabel.get(this.label) ?? {};
    this.byLabel.set(this.label, tally);
    const bump = (name: string, units: number | undefined) => {
      if (!units) return;
      const entry = tally[name] ?? { read: 0, write: 0 };
      entry[kind] += units;
      tally[name] = entry;
    };
    for (const item of Array.isArray(consumed) ? consumed : [consumed]) {
      // DynamoDB Local reports the table part only when indexes are touched.
      const tablePart = item.Table?.CapacityUnits ??
        (item.GlobalSecondaryIndexes ? 0 : item.CapacityUnits);
      bump("table", tablePart);
      for (const [index, value] of Object.entries(item.GlobalSecondaryIndexes ?? {})) {
        bump(index, value.CapacityUnits);
      }
    }
  }

  /** Capacity per call of [label] (averaged over the calls measured). */
  perCall(label: string): CapacityTally {
    const tally = this.byLabel.get(label) ?? {};
    const calls = this.callsByLabel.get(label) ?? 1;
    return Object.fromEntries(Object.entries(tally).map(([name, value]) => [
      name, { read: value.read / calls, write: value.write / calls },
    ]));
  }
}
