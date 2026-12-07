import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { ok } from "../../lib/response";

/**
 * リリース記念キャンペーン（所有者の決定、2026-12-07）。
 * 2026年内はプレミアムを全員無料で使える。2027-01-01 00:00 JSTに
 * 自動で終わる。オン・オフはサーバー側の環境変数
 * RELEASE_CAMPAIGN_ENABLED で切り替える（既定OFF。Playの審査中はOFF
 * のままにし、承認された直後に cdk.json の releaseCampaignEnabled を
 * "true" にしてデプロイすることでオンにする）。
 * 認証なしで読める公開の答え。端末の時計ではなくサーバーの時刻で
 * 判定するので、端末の時計のズレでは開かない。
 */

/** 2027-01-01 00:00 JST。 */
export const RELEASE_CAMPAIGN_ENDS_AT_MS = Date.parse(
  "2026-12-31T15:00:00.000Z",
);

export function releaseCampaignEnabled(): boolean {
  return process.env.RELEASE_CAMPAIGN_ENABLED === "true";
}

/** 時刻の判定だけを切り出した純粋関数（テスト用）。 */
export function isCampaignActiveAt(enabled: boolean, nowMs: number): boolean {
  return enabled && nowMs < RELEASE_CAMPAIGN_ENDS_AT_MS;
}

export async function getReleaseCampaign(
  _event: APIGatewayProxyEventV2,
) {
  const now = Date.now();
  return ok({
    campaignActive: isCampaignActiveAt(releaseCampaignEnabled(), now),
    serverTimeEpochMs: now,
    endsAtEpochMs: RELEASE_CAMPAIGN_ENDS_AT_MS,
  });
}
