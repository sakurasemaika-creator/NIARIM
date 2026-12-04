import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { authenticate } from "../../lib/auth";
import { newestFirst, ownListRecords } from "../../lib/ownLists";
import { ok } from "../../lib/response";

/**
 * `GET /me/social`: which works the signed-in account bookmarked and
 * reposted and which accounts it follows, as IDs only, so the app can mark
 * every card it shows without reading the works or the accounts. The lists
 * with names and works are read page by page from `/users/{id}/bookmarks`,
 * `/reposts`, `/following` and `/followers`.
 *
 * The records are read strongly (three Queries under the account's own
 * partition key, about 250 bytes a record, 16 to 4 KB): the bookmark, repost
 * and follow toggles flip the stored record, so the app must not start from
 * a copy older than the last toggle it made.
 */
export async function getMySocialState(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const pk = `USER#${auth.niarimUserId}`;
  const [bookmarks, reposts, following] = await Promise.all([
    ownListRecords(pk, "BOOKMARK#", { projection: "workId, bookmarkedAt", consistent: true }),
    ownListRecords(pk, "REPOST#", { projection: "workId, repostedAt", consistent: true }),
    ownListRecords(pk, "FOLLOWING#", { projection: "targetId", consistent: true }),
  ]);
  const timed = (records: Record<string, unknown>[], at: string) =>
    newestFirst(records.flatMap((record) => typeof record.workId === "string"
      ? [{ workId: record.workId, at: typeof record[at] === "string" ? record[at] as string : "" }]
      : []));
  return ok({
    userId: auth.niarimUserId,
    bookmarks: timed(bookmarks, "bookmarkedAt").map((entry) => entry.workId),
    reposts: timed(reposts, "repostedAt").map((entry) => ({ workId: entry.workId, repostedAt: entry.at })),
    following: following.flatMap((record) => typeof record.targetId === "string" ? [record.targetId] : []),
  });
}
