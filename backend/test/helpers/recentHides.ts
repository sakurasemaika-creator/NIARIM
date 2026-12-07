import { QueryCommand } from "@aws-sdk/lib-dynamodb";

/**
 * The reply to the strong Query of one hour's recent-hide marks
 * (src/lib/recentHides.ts) that the plaza lists make after reading their
 * works eventually consistently, for tests that answer `ddb.send` by hand.
 * [hidden] are the works marked as just hidden. Returns undefined for any
 * other command, so a mock can fall through.
 */
export function recentHidesReply(
  command: unknown,
  hidden: readonly string[] = [],
): { Items: Record<string, unknown>[] } | undefined {
  if (!(command instanceof QueryCommand)) return undefined;
  const pk = command.input.ExpressionAttributeValues?.[":pk"];
  if (typeof pk !== "string" || !pk.startsWith("RECENT_HIDES#")) return undefined;
  return { Items: hidden.map((id) => ({ sk: `WORK#${id}` })) };
}

/** Whether [command] is that Query (to leave it out of counted queries). */
export const isRecentHidesQuery = (command: unknown) => recentHidesReply(command) !== undefined;
