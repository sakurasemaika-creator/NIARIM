import { PLAZA_INDEXES, type PlazaIndex } from "../src/lib/plazaIndexes";

/**
 * The DynamoDB table's indexes and provisioned capacity, step by step.
 *
 * The four listing indexes are being replaced by lean ones that project only
 * what the code reads from them (src/lib/plazaIndexes.ts). CloudFormation
 * can create or delete only one global secondary index per table update and
 * cannot change a projection in place, and the provisioned capacity must stay
 * within the Always Free tier (25 RCU / 25 WCU in total) at every moment,
 * so production moves one step per deploy: `plazaIndexStage` in cdk.json
 * names the step the stack builds (backend/README.md「作品広場の索引の作り直し」).
 * Each index migration is one step per deploy. The final capacity-only step
 * trims unused write headroom after the 10x workload model is met; no feature
 * or index is removed. The code works in every step.
 */

export interface Capacity { read: number; write: number }

export interface IndexDefinition {
  name: string;
  partitionKey: string;
  sortKey: string;
  sortKeyType: "S" | "N";
  /** ALL, or INCLUDE these non-key attributes. */
  projection: "ALL" | { include: readonly string[] };
  capacity: Capacity;
}

export interface TableLayout {
  table: Capacity;
  indexes: IndexDefinition[];
}

type Step =
  | { add: PlazaIndex; capacity: Capacity }
  | { removeLegacy: PlazaIndex }
  | { raise: Record<string, Partial<Capacity>> }
  | { resize: Record<string, Partial<Capacity>> };

function legacyIndex(index: PlazaIndex, capacity: Capacity): IndexDefinition {
  const spec = PLAZA_INDEXES[index];
  return {
    name: spec.legacy, partitionKey: spec.partitionKey, sortKey: spec.sortKey,
    sortKeyType: spec.sortKeyType, projection: "ALL", capacity,
  };
}

function leanIndex(index: PlazaIndex, capacity: Capacity): IndexDefinition {
  const spec = PLAZA_INDEXES[index];
  return {
    name: spec.lean, partitionKey: spec.partitionKey, sortKey: spec.sortKey,
    sortKeyType: spec.sortKeyType, projection: { include: spec.attributes },
    // A copy: a later step raises it in place.
    capacity: { ...capacity },
  };
}

/** The table as the stack defined it before the change (dev_branch, 2026-12-04). */
const STAGE_0: TableLayout = {
  table: { read: 15, write: 15 },
  indexes: [
    legacyIndex("ranking", { read: 2, write: 2 }),
    legacyIndex("author", { read: 1, write: 1 }),
    legacyIndex("authorAll", { read: 1, write: 1 }),
    legacyIndex("latest", { read: 2, write: 2 }),
    // Sparse lists of scheduled releases and YouTube-hidden works: a handful
    // of items that rarely change, read whole by the minute job. Kept ALL.
    {
      name: "GSI6Scheduled", partitionKey: "gsi6pk", sortKey: "gsi6sk", sortKeyType: "S",
      projection: "ALL", capacity: { read: 1, write: 1 },
    },
    // Reports and inquiries by status: rare writes, read whole by the admin
    // page and the triage. Kept ALL.
    {
      name: "GSI7", partitionKey: "gsi7pk", sortKey: "gsi7sk", sortKeyType: "S",
      projection: "ALL", capacity: { read: 1, write: 1 },
    },
  ],
};

/** One step per deploy, in this order (stage N = STAGE_0 + the first N steps). */
// Totals (read / write) after each step: 24/25, 22/23, 23/24, 21/22, 22/23,
// 21/22, 22/23, 21/22, 25/25, 25/19. The ranking index starts with 2 write units:
// its backfill and every bookmark write there while the legacy one is gone
// only at the next step.
const STEPS: readonly Step[] = [
  { add: "ranking", capacity: { read: 1, write: 2 } },
  { removeLegacy: "ranking" },
  { add: "latest", capacity: { read: 1, write: 1 } },
  { removeLegacy: "latest" },
  { add: "author", capacity: { read: 1, write: 1 } },
  { removeLegacy: "author" },
  { add: "authorAll", capacity: { read: 1, write: 1 } },
  { removeLegacy: "authorAll" },
  // Only increases, into the units the narrow projections freed. Measured
  // with the Work Plaza simulation (backend/README.md「作品広場の索引の作り直し」):
  // reads are limited by the table (the listings re-read each work with
  // strong consistency), writes by the table and the ranking index (a
  // bookmark writes the work and its period scores there).
  { raise: { table: { read: 19 }, [PLAZA_INDEXES.ranking.lean]: { write: 5 } } },
  // 10x workload modelling needs at most 7 table WCU/s. Keep 2 units of
  // table headroom; retain 5 WCU on GSI2Lean because one bookmark transaction
  // can consume about 4.5 WCU there. This leaves 6 WCU of Always Free reserve.
  { resize: { table: { write: 9 } } },
];

/** The last stage: every listing index lean, capacity rebalanced. */
export const FINAL_PLAZA_INDEX_STAGE = STEPS.length;

/** DynamoDB Always Free tier (per account, permanent). */
export const FREE_TIER_CAPACITY = 25;

export function plazaIndexLayout(stage: number): TableLayout {
  if (!Number.isInteger(stage) || stage < 0 || stage > FINAL_PLAZA_INDEX_STAGE) {
    throw new Error(
      `plazaIndexStage must be an integer from 0 to ${FINAL_PLAZA_INDEX_STAGE} (got ${stage})`,
    );
  }
  const layout: TableLayout = structuredClone(STAGE_0);
  for (const step of STEPS.slice(0, stage)) {
    if ("add" in step) {
      layout.indexes.push(leanIndex(step.add, step.capacity));
    } else if ("removeLegacy" in step) {
      const name = PLAZA_INDEXES[step.removeLegacy].legacy;
      layout.indexes = layout.indexes.filter((index) => index.name !== name);
    } else {
      const changes = "raise" in step ? step.raise : step.resize;
      for (const [name, change] of Object.entries(changes)) {
        const target = name === "table"
          ? layout.table : layout.indexes.find((index) => index.name === name)?.capacity;
        if (!target) throw new Error(`no index or table ${name} to resize at stage ${stage}`);
        Object.assign(target, change);
      }
    }
  }
  return layout;
}

/** Total provisioned read and write units of a layout. */
export function totalCapacity(layout: TableLayout): Capacity {
  return layout.indexes.reduce(
    (sum, index) => ({ read: sum.read + index.capacity.read, write: sum.write + index.capacity.write }),
    { ...layout.table },
  );
}

/**
 * Stops synth (and so `cdk deploy` and CI) when a layout would provision
 * more than the free tier: the excess would be billed.
 */
export function assertCapacityWithinFreeTier(layout: TableLayout): void {
  const { read, write } = totalCapacity(layout);
  if (read > FREE_TIER_CAPACITY || write > FREE_TIER_CAPACITY) {
    throw new Error(
      `DynamoDBの割り当て（lib/plazaIndexLayout.ts）の合計がAlways Free枠（${FREE_TIER_CAPACITY}）を超えています：` +
        `read=${read} / write=${write}。GSIを追加した場合は他の割り当てを減らしてください。`,
    );
  }
}

/** The stage the stack builds: cdk.json `plazaIndexStage` (0 when absent). */
export function plazaIndexStageFrom(value: unknown): number {
  if (value === undefined || value === null || value === "") return 0;
  const stage = typeof value === "number" ? value : Number(String(value).trim());
  plazaIndexLayout(stage);
  return stage;
}
