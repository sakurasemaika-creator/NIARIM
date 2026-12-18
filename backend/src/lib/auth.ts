import { createHash, randomBytes, randomUUID } from "node:crypto";
import { OAuth2Client, type TokenPayload } from "google-auth-library";
import { TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import {
  BatchWriteCommand,
  DeleteCommand,
  GetCommand,
  PutCommand,
  QueryCommand,
  TransactWriteCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "./dynamo";
import { forgetAuthorProfile } from "./authorProfiles";
import type {
  AuthSessionItem,
  GoogleSubLookupItem,
  MembershipTier,
  UserItem,
} from "./types";
import { TABLE_ITEM_TYPE } from "./types";
import { ApiError, conflict, unauthorized } from "./response";
import { chargeRateLimit } from "./rateLimit";
import { premiumRecordActive } from "./premiumLease";
import { noteFeedChanges } from "./feedChanges";
import { operatorNgCategory } from "./operatorNg";

/**
 * Google IDトークンの検証＋NIARIM User IDの発行・再利用（4章）と、
 * ログインセッション（再起動をまたいでログイン状態を保つための長寿命
 * トークン）。
 *
 * 書き込み系エンドポイント（投稿・通報・ブロック・ブックマーク・
 * フォロー等）はすべてこの関数を通す。`Authorization: Bearer ...` は
 * GoogleのIDトークンか、NIARIMセッショントークン
 * （`ns1.{niarimUserId}.{secret}`）のどちらか。セッションは、Googleの
 * IDトークンで本人確認できたときにだけ発行し（POST /auth/session）、
 * サーバーにはsecretのハッシュだけを保存する。アプリはセッション
 * トークンを端末の安全な保存領域に保持し、起動時にGoogleのアカウント
 * 選択画面を出さずにログイン状態を復元する。明示的なログアウトで
 * DELETE /auth/session により失効させる。
 *
 * アカウント削除と管理APIはセッショントークンでは通らない
 * （verifyGoogleIdentityでGoogleのIDトークンを直接確かめる）。
 *
 * GOOGLE_CLIENT_ID環境変数は、15章のOAuth審査で確定するWebまたは
 * モバイル向けOAuthクライアントIDを設定する（audience検証に使う）。
 * Windows版は同じGoogle Cloudプロジェクトのデスクトップ用OAuth
 * クライアントでログインするため、そのIDトークンのaudienceは
 * デスクトップ用クライアントIDになる。GOOGLE_DESKTOP_CLIENT_ID
 * 環境変数が設定されている場合に限り、そのaudienceも受け付ける
 * （未設定の環境では従来どおりWebクライアントのみ）。
 */
// gaxios (google-auth-library's transporter) has no timeout by default:
// a silent Google endpoint would hold the API Lambda until its 10 second
// limit kills it, instead of failing the sign-in with a shaped 401. The
// certificate fetch behind verifyIdToken gets 5 seconds.
const oauthClient = new OAuth2Client({
  transporterOptions: { timeout: 5_000 },
});

export type AuthPlatform = "windows" | "mobile";

export interface AuthenticatedUser {
  niarimUserId: string;
  googleSub: string;
  /**
   * Which app family this credential was issued to, derived server-side
   * from the verified Google ID token audience (desktop OAuth client =
   * Windows版, the web/mobile client = スマホ版) and carried on the
   * NIARIM session. Never client-reported. Undefined only for sessions
   * issued before the platform was recorded.
   */
  platform?: AuthPlatform;
  membershipTier: MembershipTier;
  /** Server time the NIARIM account was created (first authenticated call). */
  accountCreatedAt?: string;
}

export async function authenticate(
  authorizationHeader: string | undefined,
): Promise<AuthenticatedUser> {
  if (parseSessionToken(authorizationHeader) !== null) {
    return authenticateWithSessionToken(authorizationHeader);
  }
  return authenticateWithGoogleIdToken(authorizationHeader);
}

/** GoogleのIDトークンで本人確認し、NIARIM User IDへ変換する。 */
export async function authenticateWithGoogleIdToken(
  authorizationHeader: string | undefined,
): Promise<AuthenticatedUser> {
  const { sub, iat, email, email_verified, aud } = await verifyGoogleIdentity(authorizationHeader);
  const contactEmail = email_verified === true && typeof email === "string" && email.includes("@")
    ? email.trim().toLowerCase()
    : undefined;
  const user = await findOrCreateUser(sub, iat, contactEmail);
  return toAuthenticatedUser(user, sub, platformOfAudience(aud));
}

export function platformOfAudience(aud: unknown): AuthPlatform {
  const desktopClientId = process.env.GOOGLE_DESKTOP_CLIENT_ID?.trim();
  return desktopClientId && aud === desktopClientId ? "windows" : "mobile";
}

function toAuthenticatedUser(
  user: UserItem, googleSub: string, platform?: AuthPlatform,
): AuthenticatedUser {
  return {
    niarimUserId: user.niarimUserId,
    googleSub,
    platform,
    accountCreatedAt: typeof user.createdAt === "string" ? user.createdAt : undefined,
    membershipTier: membershipTierOf(user),
  };
}

function membershipTierOf(user: UserItem): MembershipTier {
  const now = Date.now();
  // A recorded store term premium-enables the account only within the
  // record lease (premiumLease.ts): the selling platform re-verifies
  // while its app runs, and a refund/revocation there clears the record
  // at once; without a fresh verification the record stops counting
  // after the lease instead of at the paid-through date, on every
  // platform. A Microsoft Store subscription is the same account
  // premium as a Play one (msStorePremium.ts) under the same lease.
  return premiumRecordActive({
      expiresAtEpochMs: user.playPremiumExpiresAtEpochMs,
      verifiedUntilEpochMs: user.playPremiumVerifiedUntilEpochMs,
      checkedAtMs: user.playPremiumCheckedAtMs,
    }, now) ||
    premiumRecordActive({
      expiresAtEpochMs: user.msStorePremiumExpiresAtEpochMs,
      verifiedUntilEpochMs: user.msStorePremiumVerifiedUntilEpochMs,
      checkedAtMs: user.msStorePremiumCheckedAtMs,
    }, now) ||
    (typeof user.coinPremiumExpiresAtEpochMs === "number" &&
     user.coinPremiumExpiresAtEpochMs > now)
      ? "premium" : user.membershipTier;
}

// --- ログインセッション -------------------------------------------------

const SESSION_TOKEN_PREFIX = "ns1.";
/**
 * A session's sliding lifetime: it expires this long after issue or its
 * last extension, so a device left unused (or a token copied off it)
 * stops working within a quarter instead of a year.
 */
const SESSION_LIFETIME_MS = 90 * 24 * 60 * 60 * 1000;
/** Using a session with less than this left extends it by a full lifetime. */
const SESSION_EXTEND_WITHIN_MS = 45 * 24 * 60 * 60 * 1000;
/**
 * Absolute cap from issue, however often the session is used: sliding
 * extension alone made a session effectively indefinite, so a stolen
 * token could be kept alive forever by using it. At the cap the app
 * falls back to its existing recovery (a fresh session from a live
 * Google account, else signing in again) — at most once a year.
 */
const SESSION_ABSOLUTE_LIFETIME_MS = 365 * 24 * 60 * 60 * 1000;
/**
 * Sessions one account may hold at once. Issuing used to be unbounded:
 * a Google ID token or device seen once could mint sessions for its
 * whole valid hour, each living 90 days to a year, and the owner had
 * no way to revoke sessions they did not know about. Beyond this many,
 * issuing revokes the oldest; `revokeAllAuthSessions` (a fresh Google
 * ID token) revokes every one.
 */
export const MAX_AUTH_SESSIONS_PER_USER = 10;
/** Rows one issue reads at most, however many sessions are stored. */
const MAX_SESSION_ROWS_READ = 100;
const NIARIM_USER_ID_PATTERN = /^N[0-9a-f]{32}$/;
/** 32 random bytes, base64url without padding. */
const SESSION_SECRET_PATTERN = /^[A-Za-z0-9_-]{43}$/;

interface ParsedSessionToken {
  niarimUserId: string;
  secret: string;
}

/**
 * The session token in the header, or null when the header does not carry
 * one (a Google ID token, or nothing). A header that starts with the
 * session prefix but is malformed is refused, never treated as a Google
 * token.
 */
function parseSessionToken(
  authorizationHeader: string | undefined,
): ParsedSessionToken | null {
  if (!authorizationHeader?.startsWith("Bearer ")) return null;
  const token = authorizationHeader.slice("Bearer ".length);
  if (!token.startsWith(SESSION_TOKEN_PREFIX)) return null;
  const parts = token.split(".");
  if (
    parts.length !== 3 ||
    !NIARIM_USER_ID_PATTERN.test(parts[1]) ||
    !SESSION_SECRET_PATTERN.test(parts[2])
  ) {
    unauthorized("Authorizationヘッダーが不正です");
  }
  return { niarimUserId: parts[1], secret: parts[2] };
}

function hashSessionSecret(secret: string): string {
  return createHash("sha256").update(secret).digest("hex");
}

export interface CreatedAuthSession {
  sessionToken: string;
  niarimUserId: string;
  expiresAtEpochMs: number;
}

/**
 * POST /auth/session: exchange a verified Google ID token for a
 * long-lived NIARIM session. Only the secret's hash is stored.
 */
export async function createAuthSession(
  authorizationHeader: string | undefined,
): Promise<CreatedAuthSession> {
  const user = await authenticateWithGoogleIdToken(authorizationHeader);
  const now = Date.now();
  const expiresAtEpochMs = now + SESSION_LIFETIME_MS;
  await pruneAuthSessions(user.niarimUserId, now);
  for (let attempt = 0; ; attempt++) {
    const secret = randomBytes(32).toString("base64url");
    const item: AuthSessionItem = {
      itemType: TABLE_ITEM_TYPE.AuthSession,
      ...Keys.authSession(user.niarimUserId, hashSessionSecret(secret)),
      niarimUserId: user.niarimUserId,
      googleSub: user.googleSub,
      platform: user.platform,
      createdAt: new Date(now).toISOString(),
      lastUsedAt: new Date(now).toISOString(),
      expiresAtEpochMs,
      ttl: Math.floor(expiresAtEpochMs / 1000),
    };
    try {
      await ddb.send(new PutCommand({
        TableName: tableName(),
        Item: item,
        ConditionExpression: "attribute_not_exists(pk)",
      }));
      return {
        sessionToken: `${SESSION_TOKEN_PREFIX}${user.niarimUserId}.${secret}`,
        niarimUserId: user.niarimUserId,
        expiresAtEpochMs,
      };
    } catch (error) {
      // A hash collision is practically impossible; retry with a fresh
      // secret rather than overwriting an existing session.
      const name = (error as { name?: string })?.name;
      if (name !== "ConditionalCheckFailedException" || attempt >= 2) throw error;
    }
  }
}

/**
 * The sessions to revoke so [items] plus a new one stays within [limit]:
 * expired ones first, then the oldest issued. Pure, for the cap's test.
 */
export function excessAuthSessions<
  T extends { sk: string; createdAt?: string; expiresAtEpochMs?: number },
>(items: T[], nowMs: number, limit: number = MAX_AUTH_SESSIONS_PER_USER): T[] {
  const excess = items.length + 1 - limit;
  if (excess <= 0) return [];
  const rank = (item: T) =>
    typeof item.expiresAtEpochMs === "number" && item.expiresAtEpochMs <= nowMs
      ? 0 : 1;
  return [...items]
    .sort((a, b) => rank(a) - rank(b) ||
      (a.createdAt ?? "").localeCompare(b.createdAt ?? ""))
    .slice(0, excess);
}

async function listAuthSessionRows(
  niarimUserId: string,
  limit: number,
  cursor?: Record<string, unknown>,
) {
  return ddb.send(new QueryCommand({
    TableName: tableName(),
    KeyConditionExpression: "pk = :pk AND begins_with(sk, :prefix)",
    ExpressionAttributeValues: {
      ":pk": Keys.user(niarimUserId).pk,
      ":prefix": "AUTH_SESSION#",
    },
    ProjectionExpression: "pk, sk, createdAt, expiresAtEpochMs",
    Limit: limit,
    ExclusiveStartKey: cursor,
  }));
}

async function deleteAuthSessionRows(
  rows: { pk: string; sk: string }[],
): Promise<void> {
  const table = tableName();
  for (let i = 0; i < rows.length; i += 25) {
    let writes: { DeleteRequest: { Key: { pk: string; sk: string } } }[] | undefined =
      rows.slice(i, i + 25).map((row) => ({
        DeleteRequest: { Key: { pk: row.pk, sk: row.sk } },
      }));
    for (let attempt = 0; writes?.length && attempt < 4; attempt++) {
      const result = await ddb.send(new BatchWriteCommand({
        RequestItems: { [table]: writes },
      }));
      writes = result?.UnprocessedItems?.[table] as typeof writes;
    }
    if (writes?.length) throw new Error("sessions could not be revoked");
  }
}

/** Revokes the oldest sessions so a new one stays within the cap. */
async function pruneAuthSessions(niarimUserId: string, nowMs: number) {
  // The read is capped like push registration: with a pre-cap flood
  // stored, each issue deletes the excess among the rows it read, so
  // the count shrinks back under the cap instead of one unbounded scan.
  const page = await listAuthSessionRows(niarimUserId, MAX_SESSION_ROWS_READ);
  const rows = (page.Items ?? []) as {
    pk: string; sk: string; createdAt?: string; expiresAtEpochMs?: number;
  }[];
  await deleteAuthSessionRows(excessAuthSessions(rows, nowMs));
}

/**
 * POST /auth/session/revoke-all: revoke every session of the account.
 * A fresh Google ID token is required (a session token cannot revoke
 * the others, so a stolen session cannot lock the owner out, and the
 * owner who still controls the Google account can always cut every
 * session off). The caller then signs in again for a new session.
 */
export async function revokeAllAuthSessions(
  authorizationHeader: string | undefined,
): Promise<{ revoked: number }> {
  const user = await authenticateWithGoogleIdToken(authorizationHeader);
  let revoked = 0;
  // Page through every stored session, however many a pre-cap flood
  // left: each page is bounded, and deleting as we go means the next
  // page starts from the beginning again.
  for (;;) {
    const page = await listAuthSessionRows(
      user.niarimUserId, MAX_SESSION_ROWS_READ);
    const rows = (page.Items ?? []) as { pk: string; sk: string }[];
    if (rows.length === 0) break;
    await deleteAuthSessionRows(rows);
    revoked += rows.length;
    if (!page.LastEvaluatedKey) break;
  }
  return { revoked };
}

/**
 * DELETE /auth/session: revoke the session the header carries. Idempotent:
 * revoking an already-gone session still succeeds, so logout never fails
 * because the session expired first.
 */
export async function revokeAuthSession(
  authorizationHeader: string | undefined,
): Promise<{ revoked: true }> {
  const parsed = parseSessionToken(authorizationHeader);
  if (parsed === null) unauthorized("Authorizationヘッダーが不正です");
  const secretHash = hashSessionSecret(parsed.secret);
  chargeRateLimit(`session:${secretHash}`);
  await ddb.send(new DeleteCommand({
    TableName: tableName(),
    Key: Keys.authSession(parsed.niarimUserId, secretHash),
  }));
  return { revoked: true };
}

async function authenticateWithSessionToken(
  authorizationHeader: string | undefined,
): Promise<AuthenticatedUser> {
  const parsed = parseSessionToken(authorizationHeader);
  if (parsed === null) unauthorized("Authorizationヘッダーが不正です");
  const secretHash = hashSessionSecret(parsed.secret);
  // Count the request against the session before any table read, like the
  // Google path counts by verified `sub`. The hash is not forgeable into
  // another account's counter.
  chargeRateLimit(`session:${secretHash}`);
  const result = await ddb.send(new GetCommand({
    TableName: tableName(),
    Key: Keys.authSession(parsed.niarimUserId, secretHash),
    ConsistentRead: true,
  }));
  const session = result.Item as AuthSessionItem | undefined;
  const now = Date.now();
  if (
    !session ||
    session.itemType !== TABLE_ITEM_TYPE.AuthSession ||
    session.niarimUserId !== parsed.niarimUserId ||
    typeof session.googleSub !== "string" ||
    typeof session.expiresAtEpochMs !== "number" ||
    session.expiresAtEpochMs <= now
  ) {
    unauthorized("セッションの有効期限が切れています");
  }
  const user = await getUser(parsed.niarimUserId);
  if (!user) {
    // The account is gone (erased). Tell the app so it drops the stored
    // session instead of retrying it forever.
    throw new ApiError(410, "アカウントが削除されました", "ACCOUNT_ERASED");
  }
  if (user.googleSub !== session.googleSub) {
    unauthorized("セッションの有効期限が切れています");
  }
  // The absolute cap runs from issue. A session whose issue time is
  // unreadable gets no extension beyond the expiry it already carries.
  const createdAtMs = typeof session.createdAt === "string"
    ? Date.parse(session.createdAt) : Number.NaN;
  const absoluteExpiryMs = Number.isFinite(createdAtMs)
    ? createdAtMs + SESSION_ABSOLUTE_LIFETIME_MS
    : session.expiresAtEpochMs;
  if (absoluteExpiryMs <= now) {
    unauthorized("セッションの有効期限が切れています");
  }
  if (session.expiresAtEpochMs - now < SESSION_EXTEND_WITHIN_MS &&
      session.expiresAtEpochMs < absoluteExpiryMs) {
    // Sliding expiry: an app in regular use never has its session expire
    // under it, but never past the absolute cap. Best effort; a failed
    // extension must not fail the request (the session is still valid
    // until its current expiry).
    const expiresAtEpochMs = Math.min(
      now + SESSION_LIFETIME_MS, absoluteExpiryMs);
    try {
      await ddb.send(new UpdateCommand({
        TableName: tableName(),
        Key: Keys.authSession(parsed.niarimUserId, secretHash),
        UpdateExpression:
          "SET expiresAtEpochMs = :expires, #ttl = :ttl, lastUsedAt = :now",
        ConditionExpression: "itemType = :type",
        ExpressionAttributeNames: { "#ttl": "ttl" },
        ExpressionAttributeValues: {
          ":expires": expiresAtEpochMs,
          ":ttl": Math.floor(expiresAtEpochMs / 1000),
          ":now": new Date(now).toISOString(),
          ":type": TABLE_ITEM_TYPE.AuthSession,
        },
      }));
    } catch {
      // The session may have been revoked concurrently; the next request
      // will see that. This request was already authenticated.
    }
  }
  return toAuthenticatedUser(
    user, session.googleSub,
    session.platform === "windows" || session.platform === "mobile"
      ? session.platform : undefined,
  );
}

export async function verifyGoogleIdentity(authorizationHeader: string | undefined) {
  if (!authorizationHeader?.startsWith("Bearer ")) {
    unauthorized("Authorizationヘッダーが不正です");
  }
  const idToken = authorizationHeader.slice("Bearer ".length);
  if (!idToken || idToken.length > 8192 || /[\r\n]/.test(idToken)) {
    unauthorized("Authorizationヘッダーが不正です");
  }

  const clientId = process.env.GOOGLE_CLIENT_ID;
  if (!clientId)
    throw new Error("GOOGLE_CLIENT_ID環境変数が設定されていません");
  // Windows版（デスクトップOAuth）のIDトークンだけ、追加のaudienceを
  // 受け付ける。環境変数が無ければ従来の単一audience検証のまま。
  const desktopClientId = process.env.GOOGLE_DESKTOP_CLIENT_ID?.trim();
  const audience = desktopClientId
    ? [clientId, desktopClientId]
    : clientId;

  let payload: TokenPayload | undefined;
  try {
    const ticket = await oauthClient.verifyIdToken({
      idToken,
      audience,
    });
    payload = ticket.getPayload();
  } catch {
    unauthorized("IDトークンの検証に失敗しました");
  }
  if (!payload?.sub) unauthorized("IDトークンの検証に失敗しました");
  // The account is known only now; count the request against its per-account
  // limit before any table read (in memory, no DynamoDB).
  chargeRateLimit(payload.sub);
  return payload;
}

/**
 * `sub`からNIARIM User IDを引く。未登録なら新規発行する
 * （4章の「初回投稿時：Google sub → 未登録 → NIARIM User ID発行」）。
 * 会員種別（membershipTier）は課金基盤（未実装）と連携するまでの間、
 * 既定で'free'とする。
 */
async function findOrCreateUser(sub: string, issuedAt: number, contactEmail?: string): Promise<UserItem> {
  const lookupKey = Keys.googleSubLookup(sub);
  // 競合後も強い整合性で読み直す。読み取りの遅延を「未登録」と扱って
  // lookupを上書きすると、同じGoogleアカウントの履歴が別IDへ分裂する。
  for (let attempt = 0; ; attempt++) {
    const lookup = await ddb.send(
      new GetCommand({
        TableName: tableName(),
        Key: lookupKey,
        ConsistentRead: true,
      }),
    );
    const existing = lookup.Item as (GoogleSubLookupItem & {
      erasureReceipt?: string;
      rejectIssuedAtOrBefore?: number;
    }) | undefined;
    if (existing?.erasureReceipt) {
      conflict("アカウントの削除を処理しています", "ACCOUNT_ERASURE_PENDING");
    }
    const boundary = existing ? undefined : await ddb.send(new GetCommand({
      TableName: tableName(), Key: Keys.accountErasureBoundary(sub), ConsistentRead: true,
    }));
    const rejectedBefore = existing?.rejectIssuedAtOrBefore ??
      boundary?.Item?.rejectIssuedAtOrBefore;
    if (typeof rejectedBefore === "number" && issuedAt <= rejectedBefore) {
      throw new ApiError(410, "アカウントが削除されました", "ACCOUNT_ERASED");
    }
    const niarimUserId = existing?.niarimUserId ?? generateNiarimUserId();
    if (existing) {
      const user = await getUser(niarimUserId);
      if (user) {
        // Keep the contact address fresh for moderation notices, without
        // ever failing sign-in when the best-effort write fails.
        if (contactEmail && user.contactEmail !== contactEmail) {
          try {
            await ddb.send(new UpdateCommand({
              TableName: tableName(),
              Key: Keys.user(niarimUserId),
              UpdateExpression: "SET contactEmail = :email",
              ConditionExpression: "itemType = :type",
              ExpressionAttributeValues: { ":email": contactEmail, ":type": TABLE_ITEM_TYPE.User },
            }));
            return { ...user, contactEmail };
          } catch {
            return user;
          }
        }
        return user;
      }
    }

    const newUser: UserItem = {
      itemType: TABLE_ITEM_TYPE.User,
      ...Keys.user(niarimUserId),
      niarimUserId,
      googleSub: sub,
      ...(contactEmail ? { contactEmail } : {}),
      membershipTier: "free",
      followerCount: 0,
      followingCount: 0,
      createdAt: new Date().toISOString(),
    };
    const newLookup = {
      itemType: TABLE_ITEM_TYPE.GoogleSubLookup,
      ...lookupKey,
      googleSub: sub,
      niarimUserId,
      ...(typeof rejectedBefore === "number" ? { rejectIssuedAtOrBefore: rejectedBefore } : {}),
    };

    try {
      await ddb.send(
        new TransactWriteCommand({
          TransactItems: [
            existing
              ? {
                  // 欠落したユーザーを修復するときも、元のIDを維持し、
                  // lookupの所有関係が変わっていないことを同時に確認する。
                  ConditionCheck: {
                    TableName: tableName(),
                    Key: lookupKey,
                    ConditionExpression: "niarimUserId = :uid AND attribute_not_exists(erasureReceipt)",
                    ExpressionAttributeValues: { ":uid": niarimUserId },
                  },
                }
              : {
                  Put: {
                    TableName: tableName(),
                    Item: newLookup,
                    ConditionExpression: "attribute_not_exists(pk)",
                  },
                },
            ...(existing ? [] : [{
              ConditionCheck: {
                TableName: tableName(),
                Key: Keys.accountErasureBoundary(sub),
                ConditionExpression: "attribute_not_exists(rejectIssuedAtOrBefore) OR rejectIssuedAtOrBefore < :iat",
                ExpressionAttributeValues: { ":iat": issuedAt },
              },
            }]),
            {
              Put: {
                TableName: tableName(),
                Item: newUser,
                ConditionExpression: "attribute_not_exists(pk)",
              },
            },
          ],
        }),
      );
      return newUser;
    } catch (error) {
      // 競合は再読込して既存IDへ合流する。繰り返し失敗する場合は
      // 障害を返し、無条件書込で既存アカウントを置き換えない。
      if (!(error instanceof TransactionCanceledException) || attempt >= 2) {
        throw error;
      }
    }
  }
}

function generateNiarimUserId(): string {
  return `N${randomUUID().replace(/-/g, "")}`;
}

/** 23章：投稿・連携時にYouTubeチャンネル情報をUserItemへキャッシュする。 */
export async function cacheChannelInfo(
  niarimUserId: string,
  info: {
    youtubeChannelId: string;
    channelName: string;
    channelAvatarUrl: string;
  },
): Promise<void> {
  // 運営・公式なりすまし等のチャンネル名は保存しない（投稿自体は止めず、
  // 名前だけ空にして表示側の既定名に落とす。手動更新ではエラーで知らせる）。
  const channelName = operatorNgCategory(info.channelName, "username")
    ? ""
    : info.channelName;
  const result = await ddb.send(
    new UpdateCommand({
      TableName: tableName(),
      Key: Keys.user(niarimUserId),
      UpdateExpression:
        "SET youtubeChannelId = :cid, channelName = :name, channelAvatarUrl = :avatar, channelInfoCachedAt = :now",
      ConditionExpression: "itemType = :type",
      ExpressionAttributeValues: {
        ":type": TABLE_ITEM_TYPE.User,
        ":cid": info.youtubeChannelId,
        ":name": channelName,
        ":avatar": info.channelAvatarUrl,
        ":now": new Date().toISOString(),
      },
      ReturnValues: "UPDATED_OLD",
    }),
  );
  forgetAuthorProfile(niarimUserId);
  // The name and icon show on the account's pages and on its works elsewhere.
  const before = result?.Attributes;
  if (before?.channelName !== channelName || before?.channelAvatarUrl !== info.channelAvatarUrl) {
    await noteFeedChanges([{ kind: "author", userId: niarimUserId }]);
  }
}

/**
 * 読み取り系エンドポイント用の任意認証。Authorizationヘッダーが無い、
 * または検証に失敗した場合はnullを返す（401にはしない。16章の
 * 「読み取り系は匿名利用を許可する」方針に従いつつ、ログイン済みなら
 * 本人限定の情報（例：自分の非公開作品）を追加で見せるために使う）。
 */
export async function tryAuthenticate(
  authorizationHeader: string | undefined,
): Promise<AuthenticatedUser | null> {
  if (!authorizationHeader) return null;
  try {
    return await authenticate(authorizationHeader);
  } catch (error) {
    // A limited account is told so, rather than read as signed out.
    if (error instanceof ApiError && error.code === "RATE_LIMITED") throw error;
    return null;
  }
}

export async function getUser(
  niarimUserId: string,
): Promise<UserItem | undefined> {
  const result = await ddb.send(
    new GetCommand({
      TableName: tableName(),
      Key: Keys.user(niarimUserId),
      ConsistentRead: true,
    }),
  );
  const item = result.Item as UserItem | undefined;
  return item?.erasureReceipt ? undefined : item;
}
