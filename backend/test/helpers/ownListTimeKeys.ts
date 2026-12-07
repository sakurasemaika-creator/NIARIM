import { GetCommand } from "@aws-sdk/lib-dynamodb";

/**
 * The reply to the read of the marker that says every bookmark and repost
 * has its time-ordered key (src/lib/ownLists.ts), for tests that answer
 * `ddb.send` by hand. Not [ready] (the default), the list pages read every
 * record as before the backfill. Returns undefined for any other command, so
 * a mock can fall through.
 */
export function ownListTimeKeysReply(
  command: unknown,
  ready = false,
): { Item?: Record<string, unknown> } | undefined {
  if (!(command instanceof GetCommand)) return undefined;
  const key = command.input.Key;
  if (key?.pk !== "OWN_LIST_TIME_KEYS" || key?.sk !== "META") return undefined;
  return ready ? { Item: { itemType: "OWN_LIST_TIME_KEYS_READY" } } : {};
}
