import {
  ConditionalCheckFailedException,
  TransactionCanceledException,
} from "@aws-sdk/client-dynamodb";
import {
  BatchGetCommand,
  DeleteCommand,
  GetCommand,
  PutCommand,
  QueryCommand,
  ScanCommand,
  TransactWriteCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";

/**
 * A tiny in-memory stand-in for the DynamoDB document client, enough for the
 * moderation code paths: Get, Put, Update (SET / REMOVE / ADD), Delete, Query
 * (base table and GSIs by partition attribute), Scan (base table, in key order;
 * `Limit` counts the items read before the filter, as in DynamoDB), BatchGet
 * and TransactWrite
 * (SET also takes `if_not_exists(path, :value)`), with
 * the condition expressions those paths use (=, <>, <, <=, >, >=, BETWEEN, IN, AND,
 * OR, NOT, parentheses, attribute_exists, attribute_not_exists, begins_with,
 * and dotted map paths such as `aiTriage.#status` in conditions).
 * Not a general DynamoDB emulator.
 */
type Item = Record<string, unknown>;
type Names = Record<string, string> | undefined;
type Values = Record<string, unknown> | undefined;

const GSI_KEYS: Record<string, [string, string]> = {
  GSI7: ["gsi7pk", "gsi7sk"],
  GSI3AllStates: ["gsi3AllPk", "gsi3AllSk"],
  GSI2: ["gsi2pk", "gsi2sk"],
  GSI3: ["gsi3pk", "gsi3sk"],
  GSI4: ["gsi4pk", "gsi4sk"],
  GSI6Scheduled: ["gsi6pk", "gsi6sk"],
  // The lean listing indexes (src/lib/plazaIndexes.ts) use the same keys.
  GSI2Lean: ["gsi2pk", "gsi2sk"],
  GSI3Lean: ["gsi3pk", "gsi3sk"],
  GSI3AllStatesLean: ["gsi3AllPk", "gsi3AllSk"],
  GSI4Lean: ["gsi4pk", "gsi4sk"],
};

/** Key order of a query: numbers by value, strings by code unit, then the table key. */
function compareKeyValues(a: unknown, b: unknown): number {
  if (typeof a === "number" && typeof b === "number") return a - b;
  const x = String(a);
  const y = String(b);
  return x < y ? -1 : x > y ? 1 : 0;
}

function tokenize(expression: string): string[] {
  return expression.match(
    /<>|<=|>=|[()=<>,]|[#:]?[A-Za-z_][A-Za-z0-9_]*(?:\.#?[A-Za-z_][A-Za-z0-9_]*)*/g,
  ) ?? [];
}

class Evaluator {
  private i = 0;
  constructor(
    private tokens: string[],
    private item: Item | undefined,
    private names: Names,
    private values: Values,
  ) {}

  static check(expression: string | undefined, item: Item | undefined, names: Names, values: Values) {
    if (!expression) return true;
    const ev = new Evaluator(tokenize(expression), item, names, values);
    const result = ev.or();
    if (ev.i !== ev.tokens.length) throw new Error(`Unparsed condition: ${expression}`);
    return result;
  }

  private peek() { return this.tokens[this.i]; }
  private next() { return this.tokens[this.i++]; }
  private expect(token: string) {
    const got = this.next();
    if (got !== token) throw new Error(`Expected ${token}, got ${got}`);
  }

  private name(token: string): string {
    if (token.startsWith("#")) {
      const resolved = this.names?.[token];
      if (!resolved) throw new Error(`Missing name ${token}`);
      return resolved;
    }
    return token;
  }

  /** Value at an attribute path (`a`, `#a`, `a.#b.c`), undefined when absent. */
  private lookup(token: string): unknown {
    let value: unknown = this.item;
    for (const part of token.split(".")) {
      if (value === null || typeof value !== "object") return undefined;
      value = (value as Item)[this.name(part)];
    }
    return value;
  }

  private operand(token: string): unknown {
    if (token.startsWith(":")) {
      if (!this.values || !(token in this.values)) throw new Error(`Missing value ${token}`);
      return this.values[token];
    }
    return this.lookup(token);
  }

  or(): boolean {
    let value = this.and();
    while (this.peek() === "OR") { this.next(); const right = this.and(); value = value || right; }
    return value;
  }

  private and(): boolean {
    let value = this.unary();
    while (this.peek() === "AND") { this.next(); const right = this.unary(); value = value && right; }
    return value;
  }

  private unary(): boolean {
    if (this.peek() === "NOT") { this.next(); return !this.unary(); }
    return this.primary();
  }

  private primary(): boolean {
    const token = this.next();
    if (token === "(") { const value = this.or(); this.expect(")"); return value; }
    if (token === "attribute_exists" || token === "attribute_not_exists") {
      this.expect("(");
      const exists = this.lookup(this.next()) !== undefined;
      this.expect(")");
      return token === "attribute_exists" ? exists : !exists;
    }
    if (token === "contains") {
      this.expect("(");
      const container = this.operand(this.next());
      this.expect(",");
      const needle = this.operand(this.next());
      this.expect(")");
      if (container instanceof Set) return container.has(needle);
      if (Array.isArray(container)) return container.includes(needle);
      if (typeof container === "string" && typeof needle === "string") {
        return container.includes(needle);
      }
      return false;
    }
    if (token === "begins_with") {
      this.expect("(");
      const left = this.operand(this.next());
      this.expect(",");
      const right = this.operand(this.next());
      this.expect(")");
      return typeof left === "string" && typeof right === "string" && left.startsWith(right);
    }
    const left = this.operand(token);
    const op = this.next();
    if (op === "BETWEEN") {
      const low = this.operand(this.next());
      this.expect("AND");
      const high = this.operand(this.next());
      return left !== undefined &&
        (left as number) >= (low as number) && (left as number) <= (high as number);
    }
    if (op === "IN") {
      this.expect("(");
      const options: unknown[] = [this.operand(this.next())];
      while (this.peek() === ",") { this.next(); options.push(this.operand(this.next())); }
      this.expect(")");
      return options.some((option) => option === left);
    }
    const right = this.operand(this.next());
    switch (op) {
      case "=": return left !== undefined && left === right;
      case "<>": return left !== right;
      case "<": return left !== undefined && (left as number) < (right as number);
      case "<=": return left !== undefined && (left as number) <= (right as number);
      case ">": return left !== undefined && (left as number) > (right as number);
      case ">=": return left !== undefined && (left as number) >= (right as number);
      default: throw new Error(`Unknown operator ${op}`);
    }
  }
}

/** Splits on the commas that are not inside parentheses. */
function splitTopLevel(text: string): string[] {
  const parts: string[] = [];
  let depth = 0;
  let start = 0;
  for (let i = 0; i < text.length; i++) {
    if (text[i] === "(") depth++;
    else if (text[i] === ")") depth--;
    else if (text[i] === "," && depth === 0) {
      parts.push(text.slice(start, i));
      start = i + 1;
    }
  }
  parts.push(text.slice(start));
  return parts;
}

function applyUpdate(item: Item, expression: string, names: Names, values: Values): Item {
  const result: Item = { ...item };
  const sections = expression.split(/\b(SET|REMOVE|ADD)\b/).map((s) => s.trim()).filter(Boolean);
  const resolve = (name: string) => name.startsWith("#") ? names![name] : name;
  for (let i = 0; i < sections.length; i += 2) {
    const kind = sections[i];
    const parts = splitTopLevel(sections[i + 1]).map((p) => p.trim()).filter(Boolean);
    for (const part of parts) {
      if (kind === "SET") {
        const [left, right] = part.split(/=(.*)/s).map((p) => p.trim());
        const ifNotExists = /^if_not_exists\(\s*(#?[A-Za-z_][A-Za-z0-9_]*)\s*,\s*(:[A-Za-z0-9_]+)\s*\)$/
          .exec(right);
        if (ifNotExists) {
          const current = item[resolve(ifNotExists[1])];
          result[resolve(left)] = current !== undefined ? current : values![ifNotExists[2]];
          continue;
        }
        const listAppend =
          /^list_append\(\s*if_not_exists\(\s*(#?[A-Za-z_][A-Za-z0-9_]*)\s*,\s*(:[A-Za-z0-9_]+)\s*\)\s*,\s*(:[A-Za-z0-9_]+)\s*\)$/
            .exec(right);
        if (listAppend) {
          const current = item[resolve(listAppend[1])];
          const base = Array.isArray(current)
            ? current
            : (values![listAppend[2]] as unknown[]);
          result[resolve(left)] = [
            ...base,
            ...(values![listAppend[3]] as unknown[]),
          ];
          continue;
        }
        if (!right.startsWith(":")) throw new Error(`Unsupported SET ${part}`);
        result[resolve(left)] = values![right];
      } else if (kind === "REMOVE") {
        delete result[resolve(part)];
      } else {
        const [left, right] = part.split(/\s+/);
        const name = resolve(left);
        const added = values![right];
        if (added instanceof Set) {
          const current = result[name];
          result[name] = new Set([
            ...(current instanceof Set ? current : []),
            ...added,
          ]);
        } else {
          result[name] = ((result[name] as number | undefined) ?? 0) + (added as number);
        }
      }
    }
  }
  return result;
}

export class FakeDynamo {
  items = new Map<string, Item>();
  calls: unknown[] = [];

  private key(key: { pk: unknown; sk: unknown }) {
    return `${String(key.pk)}\u0000${String(key.sk)}`;
  }

  put(item: Item) {
    this.items.set(this.key(item as { pk: unknown; sk: unknown }), structuredClone(item));
  }

  get(pk: string, sk: string): Item | undefined {
    return this.items.get(this.key({ pk, sk }));
  }

  private conditionFailed() {
    return new ConditionalCheckFailedException({ message: "The conditional request failed", $metadata: {} });
  }

  private update(input: Record<string, any>, write = true): Item {
    const id = this.key(input.Key);
    const before = this.items.get(id);
    if (!Evaluator.check(input.ConditionExpression, before, input.ExpressionAttributeNames,
      input.ExpressionAttributeValues)) throw this.conditionFailed();
    const after = applyUpdate(before ?? { ...input.Key }, input.UpdateExpression,
      input.ExpressionAttributeNames, input.ExpressionAttributeValues);
    if (write) this.items.set(id, after);
    return after;
  }

  send = async (command: unknown): Promise<any> => {
    this.calls.push(command);
    const input = (command as { input: Record<string, any> }).input;
    if (command instanceof GetCommand) {
      const item = this.items.get(this.key(input.Key));
      return { Item: item ? structuredClone(item) : undefined };
    }
    if (command instanceof PutCommand) {
      const id = this.key(input.Item);
      if (!Evaluator.check(input.ConditionExpression, this.items.get(id),
        input.ExpressionAttributeNames, input.ExpressionAttributeValues)) throw this.conditionFailed();
      this.items.set(id, structuredClone(input.Item));
      return {};
    }
    if (command instanceof UpdateCommand) {
      const after = this.update(input);
      return input.ReturnValues === "ALL_NEW" ? { Attributes: structuredClone(after) } : {};
    }
    if (command instanceof DeleteCommand) {
      const id = this.key(input.Key);
      if (!Evaluator.check(input.ConditionExpression, this.items.get(id),
        input.ExpressionAttributeNames, input.ExpressionAttributeValues)) throw this.conditionFailed();
      this.items.delete(id);
      return {};
    }
    if (command instanceof BatchGetCommand) {
      const responses: Record<string, Item[]> = {};
      for (const [table, request] of Object.entries(input.RequestItems as Record<string, { Keys: Item[] }>)) {
        responses[table] = request.Keys.flatMap((key) => {
          const item = this.items.get(this.key(key as { pk: unknown; sk: unknown }));
          return item ? [structuredClone(item)] : [];
        });
      }
      return { Responses: responses, UnprocessedKeys: {} };
    }
    if (command instanceof QueryCommand) {
      const [hashKey, rangeKey] = input.IndexName ? GSI_KEYS[input.IndexName] : ["pk", "sk"];
      let matches = [...this.items.values()].filter((item) =>
        item[hashKey] !== undefined &&
        Evaluator.check(input.KeyConditionExpression, item, input.ExpressionAttributeNames,
          input.ExpressionAttributeValues) &&
        Evaluator.check(input.FilterExpression, item, input.ExpressionAttributeNames,
          input.ExpressionAttributeValues));
      const order = (a: Item, b: Item) =>
        compareKeyValues(a[rangeKey], b[rangeKey]) ||
        compareKeyValues(a.pk, b.pk) || compareKeyValues(a.sk, b.sk);
      const direction = input.ScanIndexForward === false ? -1 : 1;
      matches.sort((a, b) => direction * order(a, b));
      if (input.ExclusiveStartKey) {
        // Like DynamoDB, continue after the key's position even when the
        // item it names has since left the index.
        const start = input.ExclusiveStartKey as Item;
        matches = matches.filter((item) => direction * order(item, start) > 0);
      }
      const limited = input.Limit ? matches.slice(0, input.Limit) : matches;
      const last = input.Limit && matches.length > input.Limit ? limited.at(-1) : undefined;
      return {
        Items: input.Select === "COUNT" ? undefined : limited.map((item) => structuredClone(item)),
        Count: limited.length,
        LastEvaluatedKey: last ? {
          pk: last.pk, sk: last.sk,
          ...(input.IndexName ? { [hashKey]: last[hashKey], [rangeKey]: last[rangeKey] } : {}),
        } : undefined,
      };
    }
    if (command instanceof ScanCommand) {
      if (input.IndexName) throw new Error("FakeDynamo scans only the base table");
      const order = (a: Item, b: Item) =>
        compareKeyValues(a.pk, b.pk) || compareKeyValues(a.sk, b.sk);
      let all = [...this.items.values()].sort(order);
      if (input.ExclusiveStartKey) {
        const start = input.ExclusiveStartKey as Item;
        all = all.filter((item) => order(item, start) > 0);
      }
      const read = input.Limit ? all.slice(0, input.Limit) : all;
      const last = input.Limit && all.length > input.Limit ? read.at(-1) : undefined;
      const kept = read.filter((item) => Evaluator.check(input.FilterExpression, item,
        input.ExpressionAttributeNames, input.ExpressionAttributeValues));
      return {
        Items: kept.map((item) => structuredClone(item)),
        Count: kept.length,
        ScannedCount: read.length,
        LastEvaluatedKey: last ? { pk: last.pk, sk: last.sk } : undefined,
      };
    }
    if (command instanceof TransactWriteCommand) {
      const staged = new Map<string, Item | undefined>();
      const reasons: { Code: string }[] = [];
      for (const entry of input.TransactItems as Record<string, any>[]) {
        try {
          if (entry.ConditionCheck) {
            const c = entry.ConditionCheck;
            if (!Evaluator.check(c.ConditionExpression, this.items.get(this.key(c.Key)),
              c.ExpressionAttributeNames, c.ExpressionAttributeValues)) throw this.conditionFailed();
          } else if (entry.Update) {
            staged.set(this.key(entry.Update.Key), this.update(entry.Update, false));
          } else if (entry.Delete) {
            const d = entry.Delete;
            if (!Evaluator.check(d.ConditionExpression, this.items.get(this.key(d.Key)),
              d.ExpressionAttributeNames, d.ExpressionAttributeValues)) throw this.conditionFailed();
            staged.set(this.key(d.Key), undefined);
          } else if (entry.Put) {
            const p = entry.Put;
            if (!Evaluator.check(p.ConditionExpression, this.items.get(this.key(p.Item)),
              p.ExpressionAttributeNames, p.ExpressionAttributeValues)) throw this.conditionFailed();
            staged.set(this.key(p.Item), structuredClone(p.Item));
          }
          reasons.push({ Code: "None" });
        } catch (error) {
          if (!(error instanceof ConditionalCheckFailedException)) throw error;
          reasons.push({ Code: "ConditionalCheckFailed" });
        }
      }
      if (reasons.some((r) => r.Code !== "None")) {
        throw new TransactionCanceledException({
          message: "Transaction cancelled", $metadata: {}, CancellationReasons: reasons,
        });
      }
      for (const [id, item] of staged) {
        if (item === undefined) this.items.delete(id);
        else this.items.set(id, item);
      }
      return {};
    }
    throw new Error(`FakeDynamo does not support ${(command as object).constructor.name}`);
  };
}
