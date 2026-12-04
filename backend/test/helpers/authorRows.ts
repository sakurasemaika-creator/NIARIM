import { BatchGetCommand } from "@aws-sdk/lib-dynamodb";

export interface AuthorRow {
  channelName?: string;
  channelAvatarUrl?: string;
}

/**
 * The reply to the BatchGet that reads authors' USER rows
 * (src/lib/authorProfiles.ts), for tests that answer `ddb.send` by hand.
 * Returns undefined for any other command, so a mock can fall through.
 */
export function authorRowsReply(
  command: unknown,
  users: Record<string, AuthorRow>,
): { Responses: Record<string, Record<string, unknown>[]> } | undefined {
  if (!(command instanceof BatchGetCommand)) return undefined;
  const requests = command.input.RequestItems ?? {};
  const tables = Object.keys(requests);
  if (tables.length !== 1) return undefined;
  const keys = requests[tables[0]].Keys ?? [];
  if (!keys.length ||
      !keys.every((key) => String(key.pk).startsWith("USER#") && key.sk === "META")) {
    return undefined;
  }
  const rows = keys.flatMap((key) => {
    const id = String(key.pk).slice("USER#".length);
    const user = users[id];
    return user ? [{ pk: key.pk, sk: "META", itemType: "USER", ...user }] : [];
  });
  return { Responses: { [tables[0]]: rows } };
}
