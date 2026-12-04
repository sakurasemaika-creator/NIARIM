import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { authenticate } from "../../lib/auth";
import { blocksDigest, readFeedChanges } from "../../lib/feedChanges";
import { ok } from "../../lib/response";
import { blocksAroundAccount } from "./blocks";

/**
 * `GET /me/feed-changes?since=<the last reply's asOf>`: what changed for the
 * following feed since the app last read it (lib/feedChanges.ts). Without
 * `since` (the first read of a session) it returns only `asOf` and the
 * digest of the viewer's blocks, read strongly from the viewer's own rows.
 */
export async function getMyFeedChanges(event: APIGatewayProxyEventV2) {
  const auth = await authenticate(event.headers["authorization"] ?? event.headers["Authorization"]);
  const nowMs = Date.now();
  const { byViewer, ofViewer } = await blocksAroundAccount(auth.niarimUserId);
  return ok(await readFeedChanges(event.queryStringParameters?.since, blocksDigest(byViewer, ofViewer), nowMs));
}
