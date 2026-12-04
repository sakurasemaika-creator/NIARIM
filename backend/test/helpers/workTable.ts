import { BatchGetCommand } from "@aws-sdk/lib-dynamodb";

/**
 * WORK items for unit tests that mock `ddb.send`. The listing indexes hand
 * back only keys and a few attributes (src/lib/plazaIndexes.ts) and the code
 * reads each work again from the table by id, so a mocked Query returns the
 * works from [add] and a mocked BatchGet is answered by [answer].
 */
export class FakeWorkTable {
  private readonly byPk = new Map<string, Record<string, unknown>>();
  private next = 0;

  /** [works] as the table holds them: each gets a work id (when it has none)
   * and its table key. Return the result from the mocked Query. */
  add<T extends Record<string, unknown>>(works: T[]): (T & { workId: string; pk: string; sk: string })[] {
    return works.map((work) => {
      const workId = typeof work.workId === "string"
        ? work.workId : `w${String(this.next++).padStart(10, "0")}`;
      const item = { ...work, workId, pk: `WORK#${workId}`, sk: "META" };
      this.byPk.set(item.pk, item);
      return item;
    });
  }

  /** The reply to a BatchGet of WORK#…/META keys, or undefined for any other
   * command (including a BatchGet of other items). */
  answer(command: unknown): { Responses: Record<string, Record<string, unknown>[]> } | undefined {
    if (!(command instanceof BatchGetCommand)) return undefined;
    const requests = Object.entries(command.input.RequestItems ?? {});
    if (requests.length !== 1) return undefined;
    const [[table, request]] = requests;
    const keys = request.Keys ?? [];
    const isWork = (key: Record<string, unknown>) =>
      typeof key.pk === "string" && key.pk.startsWith("WORK#") && key.sk === "META";
    if (!keys.length || !keys.every(isWork)) return undefined;
    return {
      Responses: {
        [table]: keys.flatMap((key) => {
          const item = this.byPk.get(key.pk as string);
          return item ? [item] : [];
        }),
      },
    };
  }
}
