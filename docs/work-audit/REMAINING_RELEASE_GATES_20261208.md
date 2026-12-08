# NIARIM 残タスク・リリースゲート状況（2026-12-08）

この記録は2026-12-08 JST時点のAWS実設定、GitHub Actions、NIARIM / NIARIM-webのソース確認を分離して記載する。静的検査やCI成功を、実機・Play Console・本番ユーザーによる動作確認の代用として扱わない。

## 1. 今回までに完了した作業

- [x] EventBridge `InquiryMailPollRule` のLambdaターゲットに再試行を設定。実AWSの `ListTargetsByRule` で `MaximumRetryAttempts=2`、`MaximumEventAgeInSeconds=900` を確認。
- [x] `NiarimBackendStack` は `UPDATE_COMPLETE`。`niarim-inquiry-mail-poll` は `Active` / `LastUpdateStatus=Successful`。
- [x] 直近2時間のCloudWatchデータ：EventBridge Invocations 24、Lambda Invocations 24、Lambda Errors 0、Throttles 0。FailedInvocationsは該当データなし（0と断定しない）。
- [x] Backend CI run [48019022319](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48019022319)：型チェック、テスト、CDK synth、AWS deploy、公開API smoke testが成功。
- [x] Google Play compliance run [48020070287](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48020070287) 成功。最新のAudit policy guard [48020070219](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48020070219) 成功。Flutter regression suiteの静的解析成功。
- [x] 既存の容量・報酬広告アラーム9件とSNS通知先をAWS実機で確認。全アラームの現在状態はOK。
- [x] 2026-12-05のPlay license-testerテスト（毎月/毎年購入・付与、解約/期限、開発者返金・取消）は既存記録で完了を確認。

## 2. AWSバックアップ：現状と費用判断

実AWSで確認した状態：

- DynamoDB `niarim-table`：66 items、`TableSizeBytes=21822`（約21.3 KiB）、削除保護有効。
- PITR：`PointInTimeRecoveryStatus=DISABLED`。
- AWS Backup：バックアッププラン0件、バックアップボールト0件。
- CDKソースはPITRを明示的にfalseとしており、追加料金を避ける方針がコメントに記録されている。

PITRは現状の表サイズならごく小さい試算になる一方、料金はテーブルサイズに比例して継続発生し、表が成長すれば増える。AWS公式料金説明ではPITRはテーブルサイズに基づき、回復期間を短縮しても料金は下がらない。オンデマンドバックアップも保存サイズに応じて保管中の料金が発生する。

したがって、今回の「残タスクを進める」作業では、継続課金を新たに有効化していない。PITR/AWS Backupの有効化は、$0運用方針からの変更となるため、費用上限・保持期間の明示承認が必要。自動スケーリング・自動容量拡張は導入しない。

## 3. WAF：現在の構成上の制約

- `niarim-api` はLambda Function URLで公開され、実設定は `AuthType=NONE`。
- AWS WAF Regional Web ACLは東京リージョンに0件。
- AWS公式Lambda Web Functions資料では、Lambda Function URLへのAWS WAF直接関連付けはサポートされず、WAFを使う場合はCloudFrontを前段に置く構成が必要。
- 現在のCloudflareゾーン `miranima-studio.com` はFree Websiteで、Cloudflare Managed Free Rulesetは存在する。ただし、アプリが直接呼び出すAWS Lambda Function URLの通信は、そのCloudflareゾーンを通らないため保護されない。

CloudFront導入は継続料金・API URL移行・オリジン直アクセス防止を伴うため、今回追加していない。WAF未設定は「対応済み」ではなく、費用と構成変更を伴う未解決ゲートとして扱う。

## 4. Cloudflare Worker observability

実アカウントの `niarim-web` は `observability=null`、`logpush=false`。Workerコードには問い合わせ処理のエラー詳細やバックエンド応答本文をログへ渡す箇所があり、ログ保存を有効化する前に個人情報・応答本文・例外詳細の出力をサニタイズする必要がある。

2026-12-01開始のCloudflare Observability料金ではFreeプランに日次0.5GBの取り込み枠と7日保持が含まれ、上限到達時は追加取り込みが停止する。Paidプランでは超過課金がある。アカウントのWorkers契約・Billable Usageを最終確認せずにログ永続化を有効化していない。現状の設定変更はなし。

## 5. Play Console / 実機 / 外部サービスの残ゲート

以下はリポジトリやAWSの読み取り権限だけでは完了扱いにできない。

- [ ] Play ConsoleのData safetyフォームを、最終AABのSDK inventoryと `docs/google-play-data-safety-inventory.md` に照合して保存。
- [ ] Play Consoleで組織アカウント表示を確認し、審査担当者用アカウント、コンテンツレーティング、対象年齢、広告申告、ストア掲載文・各言語画像を確認。
- [ ] 最終リリース候補で購入復元（再インストール後・アカウント切替後）、ログアウト状態からの購入導線、アプリ内解約を確認。
- [ ] Settingsと外部URLの両方から、隔離したテストアカウントの削除を最後まで実行し、サーバー側消去を照合。
- [ ] UMP同意・プライバシー設定、広告リクエスト許可前の抑止、通知許可/拒否、`.niashare`正常/不正/過大ファイルを実機で確認。
- [ ] リリース署名APK/AABを対応Android端末・タブレットで検証し、Play pre-launch reportを確認。
- [ ] Google OAuth Android package/SHA-1登録と実機ログイン、FCM実配信・アカウント切替・通知OFF・deep link、YouTubeアップロード/再生、AdMob test ad callback、実メール送受信を隔離環境で確認。
- [ ] YouTube OAuth verification（`youtube.force-ssl`）を完了。審査時の投稿機能制限について reviewer notes と demo video を準備。
- [ ] Year-end campaign flagを審査中OFFにすることを提出直前に確認。最終利用規約・プライバシー表示、リンク、同意拒否時の動作もリリース候補で確認。
- [ ] Child Safety Standards：Play Consoleのアプリカテゴリと宣言要否、CSAE対応責任者の実名・連絡先、子どもの安全窓口/モデレーションキューの監視担当・代替担当・休暇時の引継ぎを決める。
- [ ] Child Safetyページの第二地域からの到達性と、アプリ内通報/ブロック/解除/基準ページの実機到達性を確認。
- [x] 手動専用のDynamoDB Local Plaza E2Eを実行。run [48034919046](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48034919046)：DynamoDB Local + FFmpeg環境で17ファイル / 64テストすべて成功。8日間・60ユーザー・162作品のシミュレーションで `findings: []`。本番AWS・実機確認の代替ではない。
- [x] backend依存監査 run [48036265925](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48036265925) でnpm auditを再現・詳細化。Moderate 2件はいずれも `minimatch` の脆弱性が原因で、直接依存 `aws-cdk-lib@2.275.0` の依存経路に存在。`aws-cdk-lib@2.278.0` へのSemVer非major更新で修正可能とnpmが報告。該当アドバイザリ： [GHSA-g3hv-75wg-m249](https://github.com/advisories/GHSA-g3hv-75wg-m249)、[GHSA-c859-jr93-m5j4](https://github.com/advisories/GHSA-c859-jr93-m5j4)。

## 6. Work Plaza E2E結果（2026-12-08追記）

- 専用workflow [plaza-e2e-local.yml](../../.github/workflows/plaza-e2e-local.yml) を `dev_branch` 上で実行。AWSへのデプロイは発生しない。
- DynamoDB Localの起動、FFmpeg導入、Work Plaza E2E + ranking tests がすべて成功。
- Vitest結果：17 test files passed、64 tests passed、0 failed。長時間シミュレーションは60ユーザー・8日間・162作品、ランキング/検索/一覧の継続確認で `findings: []`。
- npm auditでmoderate 2件を確認。`aws-cdk-lib@2.275.0` の推移依存 `minimatch` によるもので、npmは `aws-cdk-lib@2.278.0` を修正版として提示。CDKライブラリ更新はCDK synth / diffを経てAWSデプロイへ影響し得るため、今回の作業では依存更新・自動デプロイを実行していない。修正対象と修正版は特定済みで、CDK差分をレビューした上で次に更新する。

## 7. 現時点の結論

ソース/CI/AWSのうち、EventBridgeの配信再試行は実装・デプロイ・実設定確認まで完了。Backend CIとPlay静的preflightも成功。新たな修正必須のBackend/API実装バグは、今回の再確認範囲では特定していない。

一方、バックアップ/WAF/Workerログは構成・料金・プライバシー判断を伴うため未有効化。Play Console、実機、隔離アカウント、責任者指名、監視体制、手動E2Eは未完了のまま保持する。これらをCI成功や静的検査成功でPASSへ変更しない。

## 参考資料

- [AWS DynamoDB pricing](https://aws.amazon.com/dynamodb/pricing/)
- [AWS Lambda Web Functions networking / WAF front door](https://docs.aws.amazon.com/lambda/latest/dg/web-functions-networking.html)
- [Cloudflare Observability pricing](https://developers.cloudflare.com/observability/pricing/)
- [Google Play submission readiness](../google-play-submission-readiness.md)
- [Backend/API external integration review](BACKEND_API_EXTERNAL_INTEGRATION_REVIEW_20261208.md)
