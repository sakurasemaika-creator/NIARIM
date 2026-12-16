import { createHash } from "node:crypto";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { GetCommand } from "@aws-sdk/lib-dynamodb";
import { ddb, Keys, tableName } from "../../lib/dynamo";
import { ApiError, forbidden, ok } from "../../lib/response";
import { parseJsonObject } from "../../lib/request";
import {
  PLAY_PACKAGE_NAME, PLAY_SUBSCRIPTION_PRODUCTS,
  playRtdnConfig, queryGooglePlayVoidedPurchaseTokens,
  verifyPlayRtdnDelivery, type PlayProductId,
} from "../../lib/playVerification";
import {
  expireVoidedPlayPremium, playVerificationEnabled,
  resyncPlayPremiumFromNotification,
} from "./playPremium";

/**
 * Real-time Developer Notifications (RTDN), delivered by Pub/Sub push
 * to `POST /play/rtdn`.
 *
 * The delivery is trusted only with the Pub/Sub OIDC token for the
 * configured service account (playVerification.ts); with RTDN
 * unconfigured every delivery is refused. Even then the notification
 * body is only a hint: subscription changes are re-queried at Google
 * (subscriptionsv2) and recorded through the verify path, and a
 * voided-purchase notice is cross-checked against
 * purchases.voidedpurchases.list before Premium is ended early. The
 * raw purchase token from the notification is never stored or logged;
 * only its hash is looked up, exactly as at verify time.
 *
 * Answers: 2xx acknowledges the delivery (including notices for
 * purchases this server never bound, and test notifications, so
 * Pub/Sub does not retry them forever). A failure to re-query Google
 * answers 503 so Pub/Sub redelivers instead of the change being lost.
 */

interface DeveloperNotification {
  packageName?: unknown;
  subscriptionNotification?: {
    notificationType?: unknown;
    purchaseToken?: unknown;
    subscriptionId?: unknown;
  };
  voidedPurchaseNotification?: {
    purchaseToken?: unknown;
    productType?: unknown;
    refundType?: unknown;
  };
  testNotification?: unknown;
}

function decodeNotification(event: APIGatewayProxyEventV2):
    DeveloperNotification | null {
  let body: Record<string, unknown>;
  try {
    body = parseJsonObject(event.body);
  } catch {
    return null;
  }
  const message = body.message;
  if (!message || typeof message !== "object" || Array.isArray(message)) {
    return null;
  }
  const data = (message as { data?: unknown }).data;
  if (typeof data !== "string" || data.length === 0 || data.length > 16384) {
    return null;
  }
  try {
    const parsed: unknown = JSON.parse(
      Buffer.from(data, "base64").toString("utf8"));
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
      return null;
    }
    return parsed as DeveloperNotification;
  } catch {
    return null;
  }
}

function validToken(value: unknown): value is string {
  return typeof value === "string" && value.length >= 16 &&
    value.length <= 2048 && /^[A-Za-z0-9._:=-]+$/.test(value);
}

/** The account this purchase token was bound to at verify time, if any. */
async function boundAccount(purchaseToken: string): Promise<string | null> {
  const hash = createHash("sha256").update(purchaseToken, "utf8")
    .digest("hex");
  const row = await ddb.send(new GetCommand({
    TableName: tableName(), Key: Keys.playPurchaseToken(hash),
    ConsistentRead: true,
  }));
  const owner = row.Item?.niarimUserId;
  return row.Item?.itemType === "PLAY_PURCHASE_TOKEN" &&
      typeof owner === "string" && owner.length > 0
    ? owner : null;
}

export async function receivePlayRtdn(event: APIGatewayProxyEventV2) {
  if (!playRtdnConfig() || !playVerificationEnabled()) {
    // Off by default: an unconfigured endpoint processes nothing, and
    // says so instead of acknowledging deliveries it ignored.
    forbidden("RTDNは設定されていません", "PLAY_RTDN_DISABLED");
  }
  const trusted = await verifyPlayRtdnDelivery(
    event.headers["authorization"] ?? event.headers["Authorization"]);
  if (!trusted) {
    throw new ApiError(401, "RTDNの送信元を確認できません",
      "PLAY_RTDN_UNAUTHENTICATED");
  }
  const notification = decodeNotification(event);
  if (!notification || notification.packageName !== PLAY_PACKAGE_NAME) {
    // Authenticated but not ours / not readable: acknowledge so the
    // poison delivery is not retried until it expires.
    return ok({ received: true, ignored: true });
  }
  if (notification.testNotification !== undefined) {
    return ok({ received: true, test: true });
  }

  const subscription = notification.subscriptionNotification;
  if (subscription && validToken(subscription.purchaseToken) &&
      typeof subscription.subscriptionId === "string" &&
      PLAY_SUBSCRIPTION_PRODUCTS.includes(
        subscription.subscriptionId as PlayProductId)) {
    const owner = await boundAccount(subscription.purchaseToken);
    if (owner === null) {
      // Never verified here (or already erased): the next app verify
      // re-queries Google anyway, so there is nothing to record.
      return ok({ received: true, bound: false });
    }
    try {
      const recorded = await resyncPlayPremiumFromNotification(
        owner, subscription.subscriptionId as PlayProductId,
        subscription.purchaseToken);
      return ok({ received: true, bound: true, recorded });
    } catch {
      throw new ApiError(503, "Google Playで購入状態を確認できません",
        "PLAY_RTDN_REQUERY_UNAVAILABLE");
    }
  }

  const voided = notification.voidedPurchaseNotification;
  if (voided && validToken(voided.purchaseToken)) {
    const owner = await boundAccount(voided.purchaseToken);
    if (owner === null) return ok({ received: true, bound: false });
    try {
      // Cross-check the notice against Google's voided list (last 30
      // days, the window the list API serves by default) before ending
      // a paid term early on a notification alone. A token Google does
      // not list as voided keeps its record; the subscription re-query
      // on the next verify/RTDN still decides its state.
      const voidedTokens = await queryGooglePlayVoidedPurchaseTokens(
        PLAY_PACKAGE_NAME, Date.now() - 30 * 24 * 60 * 60 * 1000);
      if (!voidedTokens.includes(voided.purchaseToken)) {
        return ok({ received: true, bound: true, voided: false });
      }
      const cleared = await expireVoidedPlayPremium(
        owner, voided.purchaseToken);
      return ok({ received: true, bound: true, voided: true, cleared });
    } catch {
      throw new ApiError(503, "Google Playで購入状態を確認できません",
        "PLAY_RTDN_REQUERY_UNAVAILABLE");
    }
  }

  return ok({ received: true, ignored: true });
}
