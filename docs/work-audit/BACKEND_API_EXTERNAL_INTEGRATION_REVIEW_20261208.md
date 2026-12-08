# NIARIM Backend/API・外部連携コード監査メモ（2026-12-08）

> この文書は、依頼されたBackend/APIおよび外部連携コードの追加確認結果を記録した補助レポートです。NIARIM全面監査のBaseline/Delta/Stateを完了に変更するものではありません。実機、審査、本番ユーザーによる購入・広告視聴・通知・メールの実動作を確認したという意味でもありません。

## 対象Revision

- NIARIM `dev_branch`: `925972431101b9609eec9a16061d95bd01e9e463`
- NIARIM-web `dev_branch`: `ade6e3c54900609168e3750b04085773430bb1a2`
- API route dispatcher: `backend/src/api/handler.ts` (415e97d16103d67c1f918576028a90ebf10681ec)
- Rate-limit policy: `backend/src/lib/rateLimit.ts` (0dbc115649c46845e5e4e484723b529385a2882f)
- Rate-limit coverage tests: `backend/test/rate-limit.test.ts` (036e368e7fb809a161c8194d2b1dc23fa2af38cd)
- 調査日: 2026-12-08 (JST)

## 1. 現行API inventory

現行handlerから抽出した定義は **99 HTTP routes、46 route-module files**。管理APIは 26 routes、サーバー間または外部サービスcallbackの4 routesは次のとおりです。

- `GET /admob/ssv`
- `POST /inquiries`
- `GET /triage-bot/reports`
- `POST /triage-bot/reports/{id}/triage`

旧 `BACKEND_API_AUDIT_CHECKLIST.md` の49 routes / 32 modulesは2026-11-10時点の歴史的snapshotであり、現行inventoryではありません。今回の報告では古い行を現行実装へ誤ってPASSに書き換えず、route tableから99件を再抽出しています。

### 1.1 現行route一覧（method + normalized path）

- `GET /campaign`
- `GET /ranking/visibility`
- `GET /ranking/{period}`
- `GET /works/latest`
- `GET /works/{id}/playback-status`
- `GET /works/{id}/metadata`
- `PATCH /works/{id}/metadata`
- `GET /works/{id}/youtube-comments`
- `GET /users/{id}/works`
- `GET /users/{id}/social-counts`
- `GET /users/{id}/following`
- `GET /users/{id}/followers`
- `GET /users/{id}/reposts`
- `GET /me/works`
- `GET /me/social`
- `GET /me/bookmarks`
- `GET /me/feed-changes`
- `POST /account-deletion/verify`
- `POST /account-deletion/submit`
- `POST /account-deletion/status`
- `GET /me/works/{id}`
- `POST /me/works/{id}/youtube-edit`
- `POST /me/works/{id}/youtube-sync`
- `GET /me/post-quota`
- `POST /me/post-reservations`
- `DELETE /me/post-reservations/{id}`
- `POST /me/youtube-channel/refresh`
- `GET /me/rewards`
- `POST /me/premium/play/verify`
- `POST /me/premium/play/cancel`
- `GET /me/premium/play/availability`
- `GET /me/rewards/history`
- `POST /me/rewards/ad-session`
- `GET /me/rewards/ad-status`
- `GET /me/rewards/quote`
- `POST /me/rewards/redeem`
- `GET /admob/ssv`
- `GET /me/gifts`
- `POST /me/gifts/presents/{id}/claim`
- `POST /me/gifts/coupons/redeem`
- `POST /me/login-bonus/visit`
- `GET /me/login-bonus`
- `POST /me/login-bonus/claim`
- `POST /me/login-bonus/ad-session`
- `GET /me/missions/recurring`
- `GET /me/missions/plaza`
- `POST /me/missions/plaza/pulse`
- `POST /me/missions/plaza/claim`
- `POST /me/missions/recurring/claim`
- `GET /me/missions`
- `GET /me/missions/grid`
- `GET /me/missions/attention`
- `GET /me/missions/activity`
- `POST /me/missions/activity/sync`
- `GET /me/missions/work-achievements`
- `POST /me/missions/claim`
- `POST /me/missions/qualified-works/scan`
- `POST /me/missions/edit-session`
- `POST /works`
- `PATCH /works/{id}`
- `DELETE /works/{id}`
- `PATCH /works/{id}/tags`
- `POST /reports`
- `GET /me/blocks`
- `POST /blocks`
- `DELETE /blocks/{id}`
- `POST /works/{id}/bookmark`
- `POST /works/{id}/repost`
- `POST /users/{id}/follow`
- `PUT /users/{id}/push-token`
- `GET /admin/me`
- `GET /admin/reports`
- `GET /admin/reports/{id}`
- `POST /admin/reports/{id}/review`
- `POST /admin/reports/{id}/dismiss`
- `POST /admin/reports/{id}/hide`
- `POST /admin/works/{id}/unhide`
- `GET /admin/users/{id}`
- `POST /admin/users/{id}/suspend`
- `POST /admin/users/{id}/unsuspend`
- `POST /admin/users/{id}/message`
- `GET /admin/users/{id}/messages`
- `GET /admin/gifts/coupons`
- `POST /admin/gifts/coupons`
- `POST /admin/gifts/coupons/{code}/deactivate`
- `GET /admin/gifts/presents`
- `POST /admin/gifts/presents`
- `POST /admin/gifts/presents/{id}/deactivate`
- `GET /admin/inquiries`
- `GET /admin/inquiries/{id}`
- `POST /admin/inquiries/{id}/resolve`
- `POST /admin/inquiries/{id}/reopen`
- `POST /admin/inquiries/{id}/reply`
- `POST /admin/triage/token`
- `POST /admin/triage/token/revoke`
- `GET /admin/triage/prompt`
- `POST /inquiries`
- `GET /triage-bot/reports`
- `POST /triage-bot/reports/{id}/triage`

## 2. 認証・権限・公開範囲の確認

ソース照合で確認した方針・実装：

- **一般ログイン**: `backend/src/lib/auth.ts` のGoogle ID token verifierがBearer token、サイズ、Google署名・audienceを検証し、Google `sub` から永続NIARIM user IDを引きます。新規アカウント作成は条件付きtransactionで、競合時に既存IDへ合流。削除処理中のアカウントと、削除前に発行されたtokenによる再作成を拒否します。
- **本人限定**: `/me/**` は認証後のIDから対象を決定。following / followersは対象IDが認証ユーザー本人である場合のみ一覧取得。ブックマーク一覧は `GET /me/bookmarks` のみで、他人のブックマークを読むrouteはありません。公開social-countsは数値のみです。
- **公開・任意認証**: 公開作品・ランキングのreadは匿名利用可能。必要なreadでは任意Bearerを検証してowner-onlyデータまたはブロック判定を加えます。公開一覧でもhidden/private作品は再読み込み時に除外する実装があります。
- **管理者**: `authenticateAdmin` はGoogle ID tokenとverified emailを確認し、SSM SecureString allowlistを照合。認証失敗時はSSMを読む前に拒否。管理26 routesは専用admin token bucket対象です。
- **機械連携**: `POST /inquiries` はshared-secret、`/triage-bot/**` は別発行のbearer token、`GET /admob/ssv` はAdMob ECDSA署名とone-time session検証を使用。一般ユーザーのBearerを代用しません。
- **アカウント削除**: 新鮮なGoogle identity token、nonce一致、iat age上限、verified emailを確認して、erasure receipt/jobをtransactionalに作成。status照会は推測困難なreceiptで識別します。
- **削除API**: `DELETE /works/{id}` は互換用の拒否routeで、常にWORK_DELETION_DISABLEDを返し、作品データを削除しません。非公開化は別のowner-checked update routeです。
- **入力境界**: routerはbody 64KiB、path 2048文字、path parameter 256文字に制限。Base64・URL decodeを検証し、管理画面のCORSはallowlist originのみ。
- **関連transaction**: bookmarks / reposts / follows / blocks / coin wallet / rewarded-ad receiptは条件付きtransactionを使い、二重操作・並行更新時にcounterや報酬が二重化しない設計。account erasure / tombstone / hidden workのテストも存在します。

### 2.1 Rate-limit coverage

- bucketは social / workEdit / posting / report / claims / purchases / background / account / search / admin。
- 明示的route mappingは 36 entries。加えてGET/POST `/admin/**` はadmin bucket、`GET /works/latest` は検索queryが非空のときsearch bucketです。
- `backend/test/rate-limit.test.ts` はroute tableにあるwrite routeが明示bucketまたは意図したmachine exemptionに分類されること、bucket名のrouteが実在すること、admin endpointが認証前にSSMへアクセスしないことを確認します。
- bucket mapping（一部）:
- `POST /works/{id}/bookmark → social`
- `POST /works/{id}/repost → social`
- `POST /users/{id}/follow → social`
- `POST /blocks → social`
- `DELETE /blocks/{id} → social`
- `PATCH /works/{id} → workEdit`
- `DELETE /works/{id} → workEdit`
- `PATCH /works/{id}/tags → workEdit`
- `PATCH /works/{id}/metadata → workEdit`
- `POST /works → posting`
- `POST /me/post-reservations → posting`
- `DELETE /me/post-reservations/{id} → posting`
- `POST /me/youtube-channel/refresh → posting`
- `POST /me/works/{id}/youtube-edit → posting`
- `POST /me/works/{id}/youtube-sync → posting`
- `POST /reports → report`
- `POST /me/missions/claim → claims`
- `POST /me/missions/plaza/claim → claims`
- `POST /me/missions/recurring/claim → claims`
- `POST /me/login-bonus/claim → claims`
- `POST /me/gifts/presents/{id}/claim → claims`
- `POST /me/rewards/redeem → purchases`
- `POST /me/rewards/ad-session → purchases`
- `POST /me/login-bonus/ad-session → purchases`
- `POST /me/gifts/coupons/redeem → purchases`
- `POST /me/premium/play/verify → purchases`
- `POST /me/premium/play/cancel → purchases`
- `POST /me/login-bonus/visit → background`
- `POST /me/missions/plaza/pulse → background`
- `POST /me/missions/activity/sync → background`
- `POST /me/missions/qualified-works/scan → background`
- `POST /me/missions/edit-session → background`
- `PUT /users/{id}/push-token → background`
- `POST /account-deletion/verify → account`
- `POST /account-deletion/submit → account`
- `POST /account-deletion/status → account`

### 2.2 設計上の制約として残る点

- user rate-limitはDynamoDB共通counterではなくLambda warm instance内のtoken bucketです。instance/cold startをまたぐ厳密なglobal quotaではなく、文書・コメントにも近似制限と記載されています。匿名GETはCGNAT誤遮断を避けるためIP単位の一般制限を設けず、YouTube quota等の機能別上限で保護します。これは今回新たに導入した欠陥ではなく、現行設計の限界として記録します。
- 99 routeすべてを実データ・認証済み実ユーザーで一件ずつlive-callしたわけではありません。下記CI/既存個別testはコード契約の証拠であり、全routeの本番E2Eを意味しません。


### 2.3 アカウント削除中の競合・遅延書き込み

- `POST /account-deletion/submit` はGoogle-sub lookupとUSER itemへ `erasureReceipt` をtransactionで設定し、以後の `authenticate()` は強整合性lookupで削除処理中のアカウントを拒否します。
- `backend/src/batch/accountErasure.ts` は `drainMs = 45_000` の猶予後に全テーブル走査を開始します。実稼働 `niarim-api` のLambda timeoutは10秒なので、通常の認証済みAPI mutationは削除走査開始前に完了する設計です。
- 実稼働は `NOTIFICATION_STREAM_ENABLED=true`。community notification streamとmission achievementの記録処理は、USER rowが存在し `erasureReceipt` が無いことを `ConditionCheck` してから非同期通知データを作成します。
- `POST /inquiries` のshared-secret比較は `timingSafeEqual` を使い、単純な文字列比較ではありません。
- 以上から、単純にbookmark/repost transaction内にUSER行のConditionCheckがないことだけで削除競合と判定しません。drain windowと、通知側の削除受付ConditionCheckが対策として存在します。今回のソース確認では、削除完了後に本人データを復活させる確実な経路は確認できませんでした。

## 3. Backendテスト・デプロイ証拠

最新HEADに対する既存Backend CI run:

- [Backend CI run 47986182085](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/47986182085)
- 型チェック、`npm test`、CDK synthが成功。
- deploy jobも成功。OIDC、live Lambda config drift guard、CDK deploy、`GET /works/latest` smoke test HTTP 200を確認。
- WorkflowのDynamoDB Local Plaza E2E jobはmanual-onlyのためこのrunではskip。追加のintegration E2Eと本番の実課金・広告・FCMは別扱い。

既存の対象テスト群：
- 認証・削除: `auth-identity.test.ts`, `auth-security.test.ts`, `account-erasure-dynamodb-local.test.ts`
- route/rate: `rate-limit.test.ts`, `handler-security.test.ts`
- private/social: `bookmark-owner-list-contract.test.ts`, `followers.test.ts`, `blocked-author-read-only.test.ts`, `block-ends-follows.test.ts`, `user-reposts.test.ts`, `repost-ranking-dynamodb-local.test.ts`
- YouTube/visibility: `work-metadata-and-youtube-comments.test.ts`, `works-playback-status.test.ts`, `work-youtube-settings.test.ts`, `youtube-status-check.test.ts`
- Play: `play-verification.test.ts`, `play-cancel.test.ts`, `play-shift-dynamodb-local.test.ts`
- AdMob: `admob-ssv-verifier.test.ts`, `admob-ssv-signed-flow.test.ts`, `admob-ssv-dynamodb-local.test.ts`
- FCM: `push.test.ts`

## 4. 外部連携のコードと実環境設定

### 4.1 Google OAuth / YouTube

- App separates NIARIM backend ID token and YouTube access token. YouTube readonly / upload / management scopes are requested only at the relevant feature entry, not all at sign-in.
- Backend validates Google ID token audience and resolves identity server-side; channel/video ownership validation uses YouTube OAuth from the current account.
- Video uploads use resumable direct device-to-YouTube transfer (8 MiB chunks, resumable probes/retries); the API key is kept server-side for status/statistics checks, not embedded in the app.
- Google Android OAuth preflight verifies Web client ID fingerprint and fixed debug cert SHA-1. It explicitly does **not** verify real Android OAuth client registration, interactive device sign-in or authenticated live API calls.

### 4.2 FCM push

- Backend uses AWS->Google Workload Identity Federation; no long-lived Firebase private key is embedded in source or Lambda.
- Device token key is hashed; a reverse-owner marker suppresses stale records after token/account reassignment. FCM failures are best-effort and do not roll back in-app notices.
- Expired token deletion checks typed FCM error details rather than deleting on a generic payload error.
- Existing tests cover token hashing, invalid-registration classification, payload versions and Flutter message handling.

### 4.3 Google Play Billing

- Backend uses keyless Play Workload Identity configuration; subscription expiry and state come from Google Play Developer API, purchase token is stored as SHA-256 only, and restore/cancel routes re-read server state.
- Production `niarim-api` currently has Play purchase verification enabled and WIF settings present. This is configuration evidence only; no real purchase/restore/cancel was performed in this audit.

### 4.4 AdMob rewarded SSV

- ECDSA raw-query signature is validated using AdMob rotating public keys. Offer/ad-unit/reward/time/custom_data is verified against a server-issued nonce session.
- The session, receipt, wallet and coin history settle in a single DynamoDB transaction, with duplicate callback handling and daily limit controls.
- Production `niarim-api` currently has rewarded SSV enabled, review-approved flag true, and daily limit set to `unlimited`. This makes the production endpoint configured to issue rewards without a configured daily cap. It was not altered by this audit. Confirm that this is the intended operating setting before relying on it.

### 4.5 Cloudflare Worker / Resend / inquiry ingest

- `NIARIM-web` `src/contact.js` checks method/origin, multipart content type, streamed body limit, field limits/newlines, honeypot, attachments count/size/file signatures, filename sanitization and per-IP Durable Object reservation before sending.
- After operator mail succeeds, inquiry metadata is posted to `POST /inquiries` with a shared secret. File content is not copied into backend records; only attachment metadata is ingested.
- Live Cloudflare account contains Worker `niarim-web`; its secret bindings list includes `RESEND_API_KEY` and `INQUIRY_INGEST_SECRET` (secret values were not read).
- Live AWS SSM Parameter Store contains `/niarim/moderation/admin-emails` and `/niarim/inquiry/ingest-secret` as SecureString, and `/niarim/moderation/resend-api-key` as SecureString. Only parameter names/type were inspected; values were not read.
- The Cloudflare Worker API inventory did not return an explicit observability configuration (logs/traces); the Worker uses compatibility date `2026-08-25`. Adding observability or advancing compatibility date was not done because it can change runtime behavior, data handling or account cost and requires separate review.

## 5. 実環境で未確認の項目（人間または隔離テストアカウントが必要）

1. Google Cloud ConsoleでのAndroid OAuth package/SHA-1登録確認と、実機Googleログイン。
2. 実端末へのFCM配信（許可・アカウント切替・通知OFF・deep-link遷移）。
3. Google Play internal testing trackでの実購入、restore、cancel、refund/revoke後の状態反映。
4. AdMob test adでのreal callback、production ad unitのreview statusとreward settlementを隔離アカウントで検証。現在のproduction daily limitがunlimitedであることの運用判断。
5. Contact formからの実メール送受信・迷惑メール/ドメイン認証・返信到達確認。
6. Cloudflare Worker logs/tracesの有効化要否、互換日付更新の承認。

これらはソース・unit/contract testだけでは代替できず、今回の監査で本番の副作用を発生させていません。

## 6. 結論

- **コード側の対象範囲**: 現行route inventory、認証境界、所有者データ境界、rate-limit mapping、主な外部連携実装と既存テスト、AWS/Cloudflare上の設定存在まで確認。
- **静的確認で修正必須の不具合**: 今回の対象範囲では新しい修正必須バグを特定していません。rate-limit admin bucketは現行実装・テストの両方で存在するため問題なし。
- **未完了の意味**: 99 routesの実ユーザーlive E2E、実購入・実広告・実通知・実メールは未確認。NIARIM全体の全面監査や法令・ストア審査もこの報告のPASS対象ではありません。


## 7. 2026-12-08 追加作業（外部連携CIの監視漏れを修正）

- 最新 `dev_branch` HEAD: `adfbdccab673cc8f661d660eb2398b8db90efc52`。
- 監査対象のAPI handler・route module・認証・rate-limit・外部連携本体は、監査時点の `925972431101b9609eec9a16061d95bd01e9e463` からこのHEADまで変更されていない（GitHub compareで差分はworkflowと監査文書のみ）。したがって99-routeのソース所見は継続して有効。
- 外部連携workflowに監視漏れがあった。従来は `google_auth_service.dart` と `youtube_video_edit_service.dart` の変更がpush path filterに含まれず、YouTube設定画面の契約テストもworkflowの対象外だった。
- `.github/workflows/external-integration-contracts.yml` を修正し、次を追加した。
  - Google OAuthサービスとYouTube動画編集サービスをpush path filterに追加。
  - `google_auth_init_once_test.dart` と `community_work_youtube_settings_test.dart` をpath filter、静的解析、テスト実行に追加。
  - workflow step名をGoogle OAuth/YouTube editを含む説明に更新。
- この変更で起動したActions: [External integration contract checks #47988249930](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/47988249930)。記録時点ではFlutter setup中で、依存解決・解析・テストはまだ未完了。成功判定はrun完了後に行う。
- API監査の残りは「全99 routeに対する実ユーザー/本番環境live E2E」ではなく、隔離環境での追加検証と運用設定判断である。今回の静的ソース確認では修正必須のAPI実装バグを新規特定していない。
- AdMob本番の `REWARDED_AD_DAILY_LIMIT=unlimited` は前節のとおり現行設定の事実として残す。広告収益・報酬上限の運用判断に関わるため、AI側で数値を推測して変更していない。

## 8. 2026-12-08 follow-up — latest HEAD and repost concurrency

- Follow-up HEAD: `e302782a83f41789261cebdeec14c5110db003fc` (NIARIM `dev_branch`).
- The backend/API route inventory remains 99 HTTP routes / 46 route modules. Between the earlier API audit baseline `925972431101b9609eec9a16061d95bd01e9e463` and this follow-up, the backend route changes are limited to the repost concurrency hardening recorded below; the other intervening changes are Flutter/UI/tests, workflow configuration, and audit documentation.
- Repost remains server-managed. Each record uses `USER#{niarimUserId}` + `REPOST#{workId}`; creation uses a conditional Put, and the repost record, `repostCount`, and ranking score are in one DynamoDB transaction. Flutter's in-memory toggle is an optimistic UI copy only; `POST /works/{id}/repost` is the persistence path, and the server response is reconciled back into that copy.
- A code review found a transaction-time visibility race: the initial read rejected already-hidden works, but the add transaction did not recheck publication/visibility. It could therefore race with unpublishing/moderation hiding; the old condition could also update a non-WORK tombstone if its count attribute was absent. The removal path similarly lacked an explicit item-type condition.
- Fixed in `backend/src/api/routes/reposts.ts`: the add transaction now requires `itemType=WORK`, `isNiarimPublished=true`, `moderationHidden` absent/false, and YouTube privacy status absent or neither private nor deleted. The decrement transaction also requires `itemType=WORK`. On a transaction conflict, the handler now performs a strongly consistent read of the account's repost record and returns the committed state instead of the stale pre-transaction read.
- Added source-contract assertions in `backend/test/repost-visibility-contract.test.ts` for the transaction-time visibility/type guards and strong-read conflict result.
- Commits: `3b74b57d32d9a1f7c102171537b6ebff7bbe8a9c` (backend fix), `e302782a83f41789261cebdeec14c5110db003fc` (contract assertions).
- Backend CI run [47989957087](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/47989957087) was queued for the latest follow-up commit at the time this note was written; this report does not claim its result before it finishes.
- The expanded External integration contract checks [47988249930](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/47988249930) completed successfully on `adfbdccab673cc8f661d660eb2398b8db90efc52`. The Google OAuth / YouTube integration files covered by that workflow were not changed between that commit and this follow-up HEAD.
- No additional full Flutter suite or APK gate was started by this follow-up. Real device behavior, Google Play transactions, AdMob live callbacks, FCM delivery, and real email delivery remain outside source/contract validation and require the human/isolated-account steps in section 5.
