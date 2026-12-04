import { ConditionalCheckFailedException } from "@aws-sdk/client-dynamodb";
import { ScanCommand, UpdateCommand, type ScanCommandOutput } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName } from "../src/lib/dynamo";

/**
 * Finds WORK items whose bookmark-ranking sort key (`gsi2sk`) disagrees with
 * the rest of the item, and (with `--apply`) repairs them. Dry run by default:
 * nothing is written unless `--apply` is given.
 *
 * - `strayRankingSort`: `gsi2sk` without `gsi2pk`. Older servers could leave
 *   it when a bookmark raced a change to private; account erasure then fails
 *   on such a work every minute ("attribute_not_exists(gsi2sk)"). Repair:
 *   remove `gsi2sk`.
 * - `staleRankingSort`: in the ranking (`gsi2pk`), but `gsi2sk` is not the
 *   bookmark count (older servers did not count bookmarks removed while a
 *   work was hidden). The work ranks on a wrong count. Repair: set `gsi2sk`
 *   to `bookmarkCount`.
 * - `missingRankingSort`: `gsi2pk` without `gsi2sk`, so the work is missing
 *   from the ranking although it is visible. Repair: set `gsi2sk` to
 *   `bookmarkCount`.
 * - `partialIndexKeys` (reported only): one key of a listing index without
 *   the other, or the work is in some listing indexes and not the others.
 *   These need a look at the work; nothing is changed automatically.
 *
 * Every repair is a conditional update on the values that were read, so a
 * work that changed meanwhile is skipped (and reported), never overwritten.
 *
 *   AWS_PROFILE=<operator> AWS_REGION=ap-northeast-1 TABLE_NAME=niarim-table \
 *     npx ts-node scripts/repair-work-index-keys.ts            # report only
 *   ... npx ts-node scripts/repair-work-index-keys.ts --apply  # repair
 *
 * The scan reads every item once (a few RCU per 100 items) and paces itself
 * to `--read-units` RCU per second (default 5) so it never takes the
 * provisioned capacity from the app.
 */

export type RepairKind = "strayRankingSort" | "staleRankingSort" | "missingRankingSort";

export interface WorkIndexFinding {
  pk: string;
  kind: RepairKind | "partialIndexKeys";
  detail: string;
  /** The conditional update that repairs it (absent: report only). */
  repair?: {
    UpdateExpression: string;
    ConditionExpression: string;
    ExpressionAttributeValues: Record<string, unknown>;
  };
}

const LISTING_KEYS: ReadonlyArray<[string, string]> = [
  ["gsi2pk", "gsi2sk"], ["gsi3pk", "gsi3sk"], ["gsi3AllPk", "gsi3AllSk"],
  ["gsi4pk", "gsi4sk"], ["gsi6pk", "gsi6sk"],
];

/** What is wrong with one table item's index keys (empty when nothing). */
export function inspectWorkIndexKeys(item: Record<string, unknown>): WorkIndexFinding[] {
  if (item.itemType !== "WORK" || typeof item.pk !== "string") return [];
  const pk = item.pk;
  const findings: WorkIndexFinding[] = [];
  const count = item.bookmarkCount;
  const sort = item.gsi2sk;
  const ranked = item.gsi2pk === "BOOKMARK_RANKING";
  if (item.gsi2pk === undefined && typeof sort === "number") {
    findings.push({
      pk, kind: "strayRankingSort", detail: `gsi2sk ${sort} without gsi2pk`,
      repair: {
        UpdateExpression: "REMOVE gsi2sk",
        ConditionExpression: "itemType = :work AND attribute_not_exists(gsi2pk) AND gsi2sk = :seen",
        ExpressionAttributeValues: { ":work": "WORK", ":seen": sort },
      },
    });
  } else if (ranked && typeof count === "number" && typeof sort === "number" && sort !== count) {
    findings.push({
      pk, kind: "staleRankingSort", detail: `gsi2sk ${sort}, bookmarkCount ${count}`,
      repair: {
        UpdateExpression: "SET gsi2sk = :count",
        ConditionExpression:
          "itemType = :work AND gsi2pk = :rank AND bookmarkCount = :count AND gsi2sk = :seen",
        ExpressionAttributeValues: { ":work": "WORK", ":rank": "BOOKMARK_RANKING", ":count": count, ":seen": sort },
      },
    });
  } else if (ranked && typeof count === "number" && sort === undefined) {
    findings.push({
      pk, kind: "missingRankingSort", detail: `gsi2pk without gsi2sk, bookmarkCount ${count}`,
      repair: {
        UpdateExpression: "SET gsi2sk = :count",
        ConditionExpression:
          "itemType = :work AND gsi2pk = :rank AND bookmarkCount = :count AND attribute_not_exists(gsi2sk)",
        ExpressionAttributeValues: { ":work": "WORK", ":rank": "BOOKMARK_RANKING", ":count": count },
      },
    });
  }
  // The ranking pair is covered by the repairs above when one applies.
  const rankingRepaired = findings.length > 0;
  const partial = LISTING_KEYS
    .filter(([p]) => !(rankingRepaired && p === "gsi2pk"))
    .filter(([p, s]) => (item[p] === undefined) !== (item[s] === undefined))
    .map(([p, s]) => `${item[p] === undefined ? s : p} alone`);
  // A visible work is in the ranking, the author page and the latest list.
  const listed = ["gsi2pk", "gsi3pk", "gsi4pk"].filter((key) => item[key] !== undefined);
  if (listed.length !== 0 && listed.length !== 3) partial.push(`only ${listed.join(", ")}`);
  // Every work is on its author's own list, whatever its state.
  if (item.gsi3AllPk === undefined && item.gsi3AllSk === undefined) partial.push("not on the author's own list");
  if (partial.length) findings.push({ pk, kind: "partialIndexKeys", detail: partial.join("; ") });
  return findings;
}

export interface RepairSummary {
  scannedItems: number;
  works: number;
  findings: Record<string, number>;
  repaired: number;
  changedMeanwhile: number;
  readUnits: number;
}

/**
 * Scans the whole table once. With [apply], runs each repair as a
 * conditional update. [log] receives one JSON line per finding.
 */
export async function repairWorkIndexKeys(options: {
  apply: boolean;
  readUnitsPerSecond?: number;
  log?: (line: string) => void;
  pageSize?: number;
}): Promise<RepairSummary> {
  const log = options.log ?? ((line: string) => console.log(line));
  const pace = Math.max(0.5, options.readUnitsPerSecond ?? 5);
  const summary: RepairSummary = {
    scannedItems: 0, works: 0, findings: {}, repaired: 0, changedMeanwhile: 0, readUnits: 0,
  };
  let start: Record<string, unknown> | undefined;
  do {
    const page: ScanCommandOutput = await ddb.send(new ScanCommand({
      TableName: tableName(),
      Limit: options.pageSize ?? 100,
      ReturnConsumedCapacity: "TOTAL",
      ...(start ? { ExclusiveStartKey: start } : {}),
    }));
    const units = page.ConsumedCapacity?.CapacityUnits ?? 0;
    summary.readUnits += units;
    for (const item of page.Items ?? []) {
      summary.scannedItems++;
      if (item.itemType === "WORK") summary.works++;
      for (const finding of inspectWorkIndexKeys(item)) {
        summary.findings[finding.kind] = (summary.findings[finding.kind] ?? 0) + 1;
        let outcome = finding.repair ? (options.apply ? "repaired" : "would repair") : "report only";
        if (finding.repair && options.apply) {
          try {
            await ddb.send(new UpdateCommand({
              TableName: tableName(), Key: { pk: finding.pk, sk: "META" }, ...finding.repair,
            }));
            summary.repaired++;
          } catch (error) {
            if (!(error instanceof ConditionalCheckFailedException)) throw error;
            summary.changedMeanwhile++;
            outcome = "changed meanwhile, skipped";
          }
        }
        log(JSON.stringify({ pk: finding.pk, kind: finding.kind, detail: finding.detail, outcome }));
      }
    }
    start = page.LastEvaluatedKey;
    if (start && units > 0) await new Promise((r) => setTimeout(r, (units / pace) * 1000));
  } while (start);
  return summary;
}

if (require.main === module) {
  const args = process.argv.slice(2);
  const unknown = args.filter((a) => a !== "--apply" && !/^--read-units=\d+(\.\d+)?$/.test(a));
  if (unknown.length) {
    console.error(`Unknown arguments: ${unknown.join(" ")}\n` +
      "Usage: TABLE_NAME=<table> npx ts-node scripts/repair-work-index-keys.ts [--apply] [--read-units=5]");
    process.exit(2);
  }
  const apply = args.includes("--apply");
  const readUnits = Number(args.find((a) => a.startsWith("--read-units="))?.split("=")[1] ?? 5);
  console.error(`${apply ? "REPAIR" : "DRY RUN (nothing is written; add --apply to repair)"} on ${tableName()}`);
  repairWorkIndexKeys({ apply, readUnitsPerSecond: readUnits })
    .then((summary) => console.error(JSON.stringify(summary)))
    .catch((error) => { console.error(error); process.exit(1); });
}
