import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { GetCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "../../lib/dynamo";
import { ok, notFound } from "../../lib/response";
import { decodePageCursor, encodePageCursor, requestedPageSize } from "../../lib/pagination";
import { authenticate, getUser, tryAuthenticate } from "../../lib/auth";
import type { WorkItem } from "../../lib/types";
import { TABLE_ITEM_TYPE } from "../../lib/types";
import { withAuthor, withAuthors } from "../../lib/authorProfiles";
import { isBlockedBetween } from "./blocks";
import { toPublicWork } from "./_publicWork";
import { queryAuthorWorks, queryPlazaIndex, readWorksById } from "../../lib/plazaIndexes";

/** The author's own works in every state, newest first. The index gives the
 * order; each work is read from the table (owner-only data such as the
 * YouTube privacy state is not on the index). */
async function allWorksForAuthor(authorId: string, event: APIGatewayProxyEventV2) {
  const qp = event.queryStringParameters ?? {};
  const scope = `author|${authorId}|owner`;
  const result = await queryAuthorWorks("authorAll", authorId, {
    limit: requestedPageSize(qp.limit),
    exclusiveStartKey: decodePageCursor(qp.cursor, scope),
    newestFirst: true,
  });
  return {
    works: result.Items.filter((item) =>
      item.itemType === TABLE_ITEM_TYPE.Work && item.authorId === authorId) as WorkItem[],
    nextCursor: encodePageCursor(result.LastEvaluatedKey, scope),
  };
}

/**
 * Owner-only representation. The YouTube privacy state is intentionally exposed
 * only on owner list responses so the app can explain why a NIARIM-published work
 * is temporarily hidden when YouTube is private/deleted.
 */
export function toOwnerWork(work: WorkItem) {
  return {
    ...toPublicWork(work),
    youtubePrivacyStatus: work.youtubePrivacyStatus,
    scheduledPublishAt: work.scheduledPublishAt,
    // Set while the YouTube status check keeps the work off the plaza.
    youtubeHiddenReason: work.youtubeHiddenReason,
    youtubeHiddenAt: work.youtubeHiddenAt,
    // Set when YouTube's oEmbed first said the video does not exist; the
    // daily check removes the work a day or more later (lib/youtubeStatus.ts),
    // so the app can say so in the owner's list.
    youtubeGoneAt: work.youtubeGoneAt,
  };
}

/** Exact owner-only lookup, including private and scheduled videos.
 * Used when a local notification deep-links into a cold app session.
 * Never expose the returned private thumbnail/title to other accounts.
 */
export async function getMyWork(
  event: APIGatewayProxyEventV2,
  workId: string,
) {
  const caller = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const item = await ddb.send(new GetCommand({
    TableName: tableName(),
    Key: Keys.work(workId),
    ConsistentRead: true,
  }));
  const work = item.Item as WorkItem | undefined;
  if (!work || work.itemType !== TABLE_ITEM_TYPE.Work ||
      work.authorId !== caller.niarimUserId) {
    notFound("作品が見つかりません");
  }
  return ok({ work: await withAuthor(toOwnerWork(work)) });
}

/** GET /me/works. Authentication selects the NIARIM user id server-side. */
export async function getMyWorks(event: APIGatewayProxyEventV2) {
  const caller = await authenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  const page = await allWorksForAuthor(caller.niarimUserId, event);
  return ok({
    authorId: caller.niarimUserId,
    works: await withAuthors(page.works.map(toOwnerWork)),
    nextCursor: page.nextCursor,
  });
}

/**
 * GET /users/{id}/works. Public callers only see discoverable works; the owner
 * receives hidden works too when a valid Authorization header belongs to {id}.
 */
export async function getAuthorWorks(
  event: APIGatewayProxyEventV2,
  authorId: string,
) {
  const caller = await tryAuthenticate(
    event.headers["authorization"] ?? event.headers["Authorization"],
  );
  if (caller && await isBlockedBetween(caller.niarimUserId, authorId)) {
    return ok({ authorId, works: [], nextCursor: null });
  }
  const includeHidden = caller?.niarimUserId === authorId && event.queryStringParameters?.public !== "true";

  const qp = event.queryStringParameters ?? {};
  const scope = `author|${authorId}|public`;
  const result = includeHidden
    ? await allWorksForAuthor(authorId, event)
    : await queryPlazaIndex("author", {
        KeyConditionExpression: "gsi3pk = :pk",
        ExpressionAttributeValues: { ":pk": `AUTHOR#${authorId}` },
        ScanIndexForward: false,
        Limit: requestedPageSize(qp.limit),
        ExclusiveStartKey: decodePageCursor(qp.cursor, scope),
      });
  const hints = includeHidden ? [] : (result as { items: { workId?: string }[] }).items
    .flatMap((hint) => typeof hint.workId === "string" ? [hint.workId] : []);
  let works = includeHidden ? (result as { works: WorkItem[] }).works : [];
  // Read as a list (readWorksById "list"): a work hidden before this read
  // started is never shown, other fields can be a moment old.
  const read = includeHidden ? new Map() : await readWorksById(hints, { consistent: "list" });
  const publicWorks = hints.map((workId) => {
    const work = read.get(workId) as WorkItem | undefined;
    return work?.itemType === TABLE_ITEM_TYPE.Work && work.authorId === authorId && work.isNiarimPublished && !work.moderationHidden &&
      (work.youtubePrivacyStatus === "public" || work.youtubePrivacyStatus === "unlisted") ? work : null;
  });
  if (!includeHidden) works = publicWorks.filter((work): work is WorkItem => work !== null);
  const profile = await getUser(authorId);
  return ok({
    authorId,
    bookmarksPublic: profile?.bookmarksPublic === true,
    works: await withAuthors(
      includeHidden ? works.map(toOwnerWork) : works.map(toPublicWork),
    ),
    nextCursor: includeHidden
      ? (result as { nextCursor: string | null }).nextCursor
      : encodePageCursor((result as { lastEvaluatedKey?: Record<string, unknown> }).lastEvaluatedKey, scope),
  });
}
