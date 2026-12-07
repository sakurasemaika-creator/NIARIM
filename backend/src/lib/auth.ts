import { randomUUID } from "node:crypto";
import { OAuth2Client, type TokenPayload } from "google-auth-library";
import { TransactionCanceledException } from "@aws-sdk/client-dynamodb";
import {
  GetCommand,
  TransactWriteCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import { ddb, tableName, Keys } from "./dynamo";
import { forgetAuthorProfile } from "./authorProfiles";
import type { GoogleSubLookupItem, MembershipTier, UserItem } from "./types";
import { TABLE_ITEM_TYPE } from "./types";
import { ApiError, conflict, unauthorized } from "./response";
import { chargeRateLimit } from "./rateLimit";
import { noteFeedChanges } from "./feedChanges";

/**
 * Google IDトークンの検証＋NIARIM User IDの発行・再利用（4章）。
 *
 * 書き込み系エンドポイント（投稿・通報・ブロック・ブックマーク・
 * フォロー等）はすべてこの関数を通し、`Authorization: Bearer <IDトークン>`
 * ヘッダーからGoogleの`sub`を取り出してNIARIM User IDへ変換する。
 *
 * NIARIM_GOOGLE_CLIENT_ID環境変数は、15章のOAuth審査で確定するWebまたは
 * モバイル向けOAuthクライアントIDを設定する（audience検証に使う）。
 */
const oauthClient = new OAuth2Client();

export interface AuthenticatedUser {
  niarimUserId: string;
  googleSub: string;
  membershipTier: MembershipTier;
  /** Server time the NIARIM account was created (first authenticated call). */
  accountCreatedAt?: string;
}

export async function authenticate(
  authorizationHeader: string | undefined,
): Promise<AuthenticatedUser> {
  const { sub, iat, email, email_verified } = await verifyGoogleIdentity(authorizationHeader);
  const contactEmail = email_verified === true && typeof email === "string" && email.includes("@")
    ? email.trim().toLowerCase()
    : undefined;
  const user = await findOrCreateUser(sub, iat, contactEmail);
  return {
    niarimUserId: user.niarimUserId,
    googleSub: sub,
    accountCreatedAt: typeof user.createdAt === "string" ? user.createdAt : undefined,
    membershipTier:
      (typeof user.playPremiumExpiresAtEpochMs === "number" &&
       typeof user.playPremiumVerifiedUntilEpochMs === "number" &&
       user.playPremiumExpiresAtEpochMs > Date.now() &&
       user.playPremiumVerifiedUntilEpochMs > Date.now()) ||
      (typeof user.coinPremiumExpiresAtEpochMs === "number" &&
       user.coinPremiumExpiresAtEpochMs > Date.now())
        ? "premium" : user.membershipTier,
  };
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

  let payload: TokenPayload | undefined;
  try {
    const ticket = await oauthClient.verifyIdToken({
      idToken,
      audience: clientId,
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
        ":name": info.channelName,
        ":avatar": info.channelAvatarUrl,
        ":now": new Date().toISOString(),
      },
      ReturnValues: "UPDATED_OLD",
    }),
  );
  forgetAuthorProfile(niarimUserId);
  // The name and icon show on the account's pages and on its works elsewhere.
  const before = result?.Attributes;
  if (before?.channelName !== info.channelName || before?.channelAvatarUrl !== info.channelAvatarUrl) {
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
