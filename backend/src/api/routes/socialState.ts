import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { authenticate } from "../../lib/auth";
import { ownListRecords, ownListTimedRecords, ownListTimeKeysReady } from "../../lib/ownLists";
import { ok } from "../../lib/response";

/**
 * `GET /me/social`: which works the signed-in account bookmarked and
 * reposted and which accounts it follows, as IDs only, so the app can mark
 * every card it shows without reading the works or the accounts. The lists
 * with names and works are read page by page from `/me/bookmarks`,
 * `/reposts`, `/following` and `/followers`.
 *
 * The read is strongly consistent. Once the one-off time-key backfill is
 * complete, bookmarks and reposts use the compact 120-byte time keys rather
 * than the larger reaction records; before then, it falls back to the records.
 * Following IDs are read from their own records.
 */
export async function getMySocialState(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const pk = `USER#${auth.niarimUserId}`;
  // Check once, then share the result with both concurrent list reads.
  const timeKeysReady = await ownListTimeKeysReady();
  const [bookmarks, reposts, following] = await Promise.all([
    ownListTimedRecords({
      scope: `bookmarks:${auth.niarimUserId}`,
      pk, prefix: "BOOKMARK#", timePrefix: "BOOKMARK_TIME#", at: "bookmarkedAt",
    }, timeKeysReady),
    ownListTimedRecords({
      scope: `reposts:${auth.niarimUserId}`,
      pk, prefix: "REPOST#", timePrefix: "REPOST_TIME#", at: "repostedAt",
    }, timeKeysReady),
    ownListRecords(pk, "FOLLOWING#", { projection: "targetId", consistent: true }),
  ]);
  return ok({
    userId: auth.niarimUserId,
    bookmarks: bookmarks.map((entry) => entry.workId),
    reposts: reposts.map((entry) => ({ workId: entry.workId, repostedAt: entry.at })),
    following: following.flatMap((record) => typeof record.targetId === "string" ? [record.targetId] : []),
  });
}
