import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { authenticate } from "../../lib/auth";
import { ownListRecords, ownListTimedRecords } from "../../lib/ownLists";
import { ok } from "../../lib/response";

/**
 * `GET /me/social`: which works the signed-in account bookmarked and
 * reposted and which accounts it follows, as IDs only, so the app can mark
 * every card it shows without reading the works or the accounts. The lists
 * with names and works are read page by page from `/me/bookmarks`,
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
    ownListTimedRecords({
      scope: `bookmarks:${auth.niarimUserId}`,
      pk, prefix: "BOOKMARK#", timePrefix: "BOOKMARK_TIME#", at: "bookmarkedAt",
    }),
    ownListTimedRecords({
      scope: `reposts:${auth.niarimUserId}`,
      pk, prefix: "REPOST#", timePrefix: "REPOST_TIME#", at: "repostedAt",
    }),
    ownListRecords(pk, "FOLLOWING#", { projection: "targetId", consistent: true }),
  ]);
  return ok({
    userId: auth.niarimUserId,
    bookmarks: bookmarks.map((entry) => entry.workId),
    reposts: reposts.map((entry) => ({ workId: entry.workId, repostedAt: entry.at })),
    following: following.flatMap((record) => typeof record.targetId === "string" ? [record.targetId] : []),
  });
}
