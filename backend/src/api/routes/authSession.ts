import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { createAuthSession, revokeAuthSession } from "../../lib/auth";
import { ok } from "../../lib/response";

/**
 * ログインセッション（アプリが再起動をまたいでログイン状態を保つため）。
 *
 * POST /auth/session はGoogleのIDトークンで本人確認できたときにだけ
 * 長寿命のNIARIMセッショントークンを発行する。アプリはそれを端末の
 * 安全な保存領域に保持し、起動時にGoogleのアカウント選択画面を出さずに
 * ログイン状態を復元する（複数アカウントの端末でも最後のアカウントの
 * まま）。DELETE /auth/session は明示的なログアウトでセッションを
 * 失効させる。どちらも書き込みの上限の`account`（rateLimit.ts）。
 */

function authorizationOf(event: APIGatewayProxyEventV2): string | undefined {
  return event.headers["authorization"] ?? event.headers["Authorization"];
}

export async function postAuthSession(event: APIGatewayProxyEventV2) {
  return ok(await createAuthSession(authorizationOf(event)));
}

export async function deleteAuthSession(event: APIGatewayProxyEventV2) {
  return ok(await revokeAuthSession(authorizationOf(event)));
}
