# NIARIM作品広場バックエンド

`docs/AI設計書/29_動画投稿・ランキング機能仕様.md`（特に16章）に基づく、
NIARIM作品広場のバックエンド実装。

**2026-11-06に東京リージョンへ初回デプロイ済みです。** NIARIM開発用AWSアカウント
（`368601349794`）の`NiarimBackendStack`は`CREATE_COMPLETE`、
Lambda `niarim-api`は`Active`、DynamoDB `niarim-table`と6つのGSIは
`ACTIVE`を確認済みです。GitHub Actionsの初回デプロイと
`GET /works/latest` のスモークテスト（HTTP 200）が成功しました。
[GitHub Actions実行結果](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/42163616025)。

現行のFunction URL:
`https://ibjfhyoqvfanle62ltokgz6sry0fjqfh.lambda-url.ap-northeast-1.on.aws/`

**アプリ側は別途接続設定が必要です。** Flutterの
`lib/services/api/niarim_api_config.dart` は
`--dart-define=NIARIM_API_BASE_URL=<Function URL>` を渡したビルドに限り、
作品広場の実APIを使用します。未指定のAPKはダミーデータのままです。
機能の一般公開・認証済みE2E・全APIの実環境検証は未完了です。

## 依存ライブラリ更新（2026-12-08）

- `aws-cdk-lib`を`2.278.0`に固定。Moderate以上のnpm audit指摘を解消し、Lowの指摘2件は残存として記録。
- 更新候補で型チェック・全Vitest・CDK synthを実行。1,107件成功、117件スキップ。
- 更新前後のCloudFormationテンプレートは、CDK分析メタデータ（`CDKMetadata.Properties.Analytics`）以外に差分がないことを確認。
- この更新を本番へ反映する際も、既存のBackend CI/CDの事前検査とデプロイ後の`GET /works/latest`スモークテストを通す。

## Gitブランチ運用

長期ブランチは **`main` と `dev_branch` の2本だけ**にする。`dev_branch`が
既定の開発・統合先で、変更は一時ブランチからPRで取り込み、マージ後は
一時ブランチを残さない。`.github/workflows/keep-only-main-and-dev-branch.yml`は
`dev_branch`へのpushごとに動き、`main`・`dev_branch`以外のブランチを削除する。
そのため、一時ブランチを使ったPRは、次の`dev_branch`更新より前にマージする。

## 技術スタック・採用理由

- **AWS Lambda Function URL + DynamoDB**（API Gatewayは使わない、16章）
- **AWS CDK（TypeScript）**でIaC化
- **DynamoDBはProvisioned（25 RCU / 25 WCU）でAlways Free枠に収める**
  設計（PAY_PER_REQUESTは最初のリクエストから課金されるため不採用。
  詳細は`lib/niarim-backend-stack.ts`と`lib/plazaIndexLayout.ts`のコメント参照）
- Node.js 22.xランタイム

Cloudflare Workers（公式サイト`NIARIM-web`で既に採用）ではなくAWSを
選んだ理由は、8.1節の統計更新バッチ（DynamoDBの自己再帰ページング処理）
がCPU時間に余裕のあるLambda（最大15分）に向いており、Cloudflare
Workers無料プランのCPU時間上限（1リクエストあたり10ms）とは相性が
悪いため。詳細はセッションのやり取り、および仕様書側の議論を参照。

## デプロイ手順（以後の更新用。初回デプロイは完了）

### 前提条件

1. **AWSアカウント**（新規登録でも既存でも可。DynamoDB Always Free枠は
   アカウント単位で永続的に無料）
2. **AWS CLIの認証情報設定**（`aws configure`または環境変数）
3. **Node.js 20以上**
4. **Google Cloud プロジェクト＋OAuthクライアントID**（15章のOAuth審査
   はアプリを一般公開する前に必要。開発中はテストユーザー登録のみでも
   動作確認できる）
5. **YouTube Data APIキー**（Google Cloud Consoleで「認証情報」→「APIキー」から
   発行し、YouTube Data API v3に制限しておくことを推奨）。キーはLambdaの環境変数や
   CDKコンテキストには平文で入れず、SSM Parameter StoreのSecureString
   `/niarim/youtube/api-key`に置く（環境変数にはパラメータ名
   `YOUTUBE_API_KEY_PARAMETER`だけが入る）。旧環境変数`YOUTUBE_API_KEY`しか無い
   本番への初回デプロイでは、Backend CIがデプロイ前にその値をSecureStringへ移し、
   移せなければデプロイを止める（本番はそのまま）。手で作る場合はAWSコンソールの
   Systems Manager → パラメータストアで、名前`/niarim/youtube/api-key`・種類
   SecureString・値にキーを入れて作成する。パラメータが無い間はYouTubeの確かめ
   （再生の確かめ・コメント・予約公開・毎日の状態確認・統計の掃引）が止まるだけで、
   作れば数分以内に自動で戻る。キーの差し替えはパラメータの値を更新するだけ
   （動いているLambdaは最長5分で新しい値を読む）。差し替え後は古いキーを
   Google Cloud側で削除すること（旧キーは過去のCloudFormationテンプレート等に
   残りうるため、移行と合わせて一度ローテーションするのが確実）。

### 手順

```bash
cd backend
npm install

# 初回bootstrapは既に東京リージョンで完了済み。再実行不要。
# backend/配下を変更したPRをdev_branchへマージすると、
# GitHub ActionsのBackend CIが型チェック・テスト・cdk synthを実行し、
# すべて成功した場合はOIDCで自動的にAWSへデプロイする。
# 手動確認したい場合のみworkflow_dispatchを使う。
# APIキーをコマンドライン・シェル履歴・Git履歴に直接書かないこと。
# FCM秘密鍵JSONはCDKコンテキストに渡さず、安全な実行時取得方式が
# 実装されるまでプッシュ通知を無効に保つ。
```

デプロイが完了すると、`ApiFunctionUrl`（アプリから叩くLambda Function
URL）と`TableName`が出力されます。

`bin/app.ts`の`env`をコメントアウトしたままだと、CLIのデフォルト
認証情報（`aws configure`で設定したアカウント・リージョン）が使われ
ます。特定のアカウント・リージョンへ固定したい場合はコメントを外して
指定してください。

### デプロイ後の確認

```bash
# 読み取りのみの疎通確認（デプロイやDB変更は行わない）
curl --fail-with-body --show-error \
  "https://ibjfhyoqvfanle62ltokgz6sry0fjqfh.lambda-url.ap-northeast-1.on.aws/works/latest"
```

## ディレクトリ構成

```
backend/
├── bin/app.ts                    CDKアプリのエントリポイント
├── lib/niarim-backend-stack.ts   DynamoDBテーブル+GSI・Lambda・EventBridgeのIaC
├── lib/plazaIndexLayout.ts       表・GSIの割り当てと射影の段階（「作品広場の索引の作り直し」）
├── src/
│   ├── api/
│   │   ├── handler.ts            Lambda Function URLのルーター（16章）
│   │   └── routes/                各エンドポイントの実装
│   ├── batch/statsSweep.ts       高評価数・コメント数・再生数の29日の取り直しと期限での削除（毎時。期限の来た作品だけ）
│   ├── batch/minuteJobs.ts       毎分の関数の入口（予約公開＋YouTubeの公開状態の確認を1ページ）
│   ├── batch/scheduledRelease.ts 予約公開（YouTubeで公開を確かめてから作品広場に出す）
│   ├── batch/youtubeStatusCheck.ts 毎日のYouTubeの公開状態の確認（下の節）
│   └── lib/                       DynamoDB・認証・YouTube APIラッパー・共通処理
└── test/                          vitestによる単体テスト（純粋関数のみ、AWS接続不要）
```

## 実装したAPIエンドポイント

| メソッド | パス                            | 対応する仕様書の節                                                                                                      | 認証                                             |
| -------- | ------------------------------- | ----------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------ |
| GET      | `/ranking/{period}`             | 8.2節（`period=all`／`yearly`／`monthly`／`weekly`／`daily`）／`period=bookmarks`は8.5節／`period=reposts`は累計リポスト数 | 不要                                             |
| GET      | `/works/latest`                 | 8.3節・8.6節（`q`で検索）                                                                                               | 不要                                             |
| GET      | `/users/{id}/works`             | 8.4節                                                                                                                   | 任意（本人なら非公開作品も含む）                 |
| POST     | `/works`                        | 6章・12章・17章                                                                                                         | 必須                                             |
| GET      | `/me/post-quota`                | 11章：今日あといくつ投稿できるか（読むだけ。アプリがYouTubeへ上げる前に見る）                                           | 必須                                             |
| POST     | `/me/post-reservations`         | 12.2節：YouTubeへ上げる前に投稿を予約し、その日の投稿枠を取る（下の「投稿の予約」）                                     | 必須                                             |
| DELETE   | `/me/post-reservations/{id}`    | 12.2節：上げるのをやめた予約を取り消し、投稿枠を戻す                                                                    | 必須（本人のみ）                                 |
| PATCH    | `/works/{id}`                   | 13章                                                                                                                    | 必須（投稿者本人）                               |
| DELETE   | `/works/{id}`                   | 受け付けない（作品は削除できない。403 `WORK_DELETION_DISABLED`。13章）                                                  | 必須ではない（認証を読まずに断る）               |
| PATCH    | `/works/{id}/tags`              | 8.7節                                                                                                                   | 必須（追加/削除は誰でも、ロックは投稿者本人）    |
| POST     | `/reports`                      | 9章                                                                                                                     | 必須                                             |
| POST     | `/blocks`                       | 9章                                                                                                                     | 必須                                             |
| POST     | `/works/{id}/bookmark`          | 8.5節                                                                                                                   | 必須                                             |
| GET      | `/me/bookmarks`                 | 8.5節（認証中の本人のブックマークを新しい順に25件ずつ。次のページは`cursor`）                                      | 必須（本人のみ。User IDはトークンから決定）       |
| POST     | `/works/{id}/repost`            | 8.5bis節                                                                                                                | 必須                                             |
| POST     | `/users/{id}/follow`            | 22.5節                                                                                                                  | 必須                                             |
| GET      | `/users/{id}/following`         | 22.5節（アカウントIDの順に25件ずつ。次のページは`cursor`）                                                              | 必須（本人のみ）                                 |
| GET      | `/users/{id}/followers`         | フォロワー一覧（アカウントIDの順に25件ずつ。次のページは`cursor`）                                                      | 必須（本人のみ）                                 |
| GET      | `/me/social`                    | アプリがカードに付ける印のための、ブックマーク・リポスト・フォロー中のIDだけ                                            | 必須                                             |
| GET      | `/me/feed-changes`              | フォロー中のフィードで、前に読んだ時刻（`since`）から変わったページ（ハッシュだけ。下の「フォロー中のフィードの変化」） | 必須                                             |
| POST     | `/auth/session`                 | ログインセッションの発行（GoogleのIDトークンで本人確認できたときだけ。下の「ログインセッション」）                                               | 必須（GoogleのIDトークン）                       |
| DELETE   | `/auth/session`                 | ログインセッションの失効（明示的なログアウト。冪等）                                                                                            | 必須（セッショントークン）                       |
| GET      | `/users/{id}/reposts`           | 8.5bis節（リポストした新しい順に25件ずつ。次のページは`cursor`。フォロー中タブで使う）                                  | 不要（リポストは公開。非公開化された作品は除外） |
| PUT      | `/users/{id}/push-token`        | 22.7節（FCM端末トークン登録／解除）                                                                                     | 必須（本人のみ）                                 |
| GET      | `/me/gifts`                     | 運営からのプレゼントの一覧と、アカウントを作ってからの秒数（下の「オパールのクーポン・プレゼント」）                    | 必須                                             |
| POST     | `/me/gifts/presents/{id}/claim` | プレゼントを受け取る（1アカウント1回）                                                                                  | 必須                                             |
| POST     | `/me/gifts/coupons/redeem`      | クーポンコードでオパールを受け取る（1アカウント1回）                                                                    | 必須                                             |
| POST     | `/me/login-bonus/ad-session`    | ログインボーナスの後の2倍報酬の広告を始める（下の「ログインボーナスの後の2倍報酬の広告」）                              | 必須                                             |
| GET/POST | `/admin/...`                    | 通報の管理API（下の「作品広場の通報対応」）                                                                             | 必須（GoogleのIDトークン＋SSMの管理者リスト）    |
| GET/POST | `/triage-bot/...`               | 通報の判定ボット（下の「Museでの判定」）                                                                                | 必須（管理ページで作る判定用のトークン）         |

`/ranking/{period}`・`/works/latest`の`side`（横画面・縦画面）と`rankingPlace`は下の「作品広場の横画面・縦画面」。

`period=reposts`は累計リポスト数のランキング。日・週・月・年のリポスト順位は別途期間集計を実装するまで提供しない。既存作品の初期スコアは`npm run backfill:repost-ranking`（dry-run）で確認し、`npm run backfill:repost-ranking -- --apply`で作成する。バックフィルは欠けているスコア行だけを条件付きPutで作るため、同時に利用者がリポストしても新しいスコアを上書きしない。

投稿枠（`/me/post-quota`・`POST /works`）の1日は、YouTubeのクォータの1日（米国太平洋時間の0時で切り替わる。
日本時間では冬は17時、米国の夏時間の間は16時）。`GET /me/post-quota`の`resetsAt`と、枠が尽きたときの409
（`POST_QUOTA_EXCEEDED`）の`resetsAt`は、枠が戻る時刻（ISO 8601のUTC）。

`PATCH /works/{id}`で投稿者が変えられるのは、作品広場での公開（`isNiarimPublished`）・AI画像・AI動画の申告
（`containsGenerativeAiImageOrVideo`）・題（`title`）・横画面/縦画面の側（`isShort`、2026-12-01）。`isShort`は
どの索引のキーでもないので、変えても公開状態・順位の索引は書き換えない（一覧は作品の項目から側を読む）。

YouTube側の設定（YouTubeのタイトル・説明・公開範囲〔限定公開・公開・非公開・日時を指定して公開〕・改変・合成の申告・
子ども向けの申告・サムネイル）は、投稿者がアプリの作品管理の「YouTubeの動画の設定」で変える（所有者の判断、2026-12-06
「権限を広げて全部変更可」）。YouTubeへの変更はアプリが投稿者のログイン（`youtube.force-ssl`）で自分で呼ぶ
（`videos.list`→`videos.update`、新しいサムネイルなら`thumbnails.set`）。サーバーはその前後の2つだけを受け持つ：

- `POST /me/works/{id}/youtube-edit`（`{"thumbnail": bool}`）：自分の作品か・墓標でないかを確かめ、YouTubeの割り当ての
  `edit`の分（`videos.list`と`videos.update`の51単位、サムネイルも変えるなら＋50）を取る。尽きていたら429
  `YOUTUBE_CHECK_PAUSED`で、アプリはYouTubeを呼ばない。返事は204。
- `POST /me/works/{id}/youtube-sync`（`{"youtubeAccessToken": …}`）：変えた後、投稿者のトークンで`videos.list`
  （1単位、`account`の分）を読み直し、YouTubeの公開範囲に合う区画（作品広場・`YOUTUBE_HIDDEN`・`SCHEDULED`・
  `YOUTUBE_UNPUBLISHED`）へ作品をファイルし直す（作品広場から外すときは`markRecentlyHidden`の後、フォロー中のページは
  `noteFeedChanges`）。作品広場の題・説明はNIARIMの作品の情報（`PATCH /works/{id}`）なので写さない。返事は投稿者の作品
  （`toOwnerWork`）。投稿者のトークンは投稿者の非公開の動画も見えるので、答えをそのまま使う（猶予・参照の動画は要らない）。
  見えない動画（404`VIDEO_NOT_FOUND`）・別のチャンネル（403`CHANNEL_MISMATCH`）・つながらない（502）ときは何も変えず、
  アプリは「作品広場には1日以内に反映されます」と出す（毎日の公開状態の確認が後で直す。削除の判断は今までどおり
  毎日の確認のoEmbedの2回だけ）。トークンは保存しない。
- どちらも書き込みの上限の`posting`（下の表）。この2つの道が無い前の版のサーバーでは、アプリは`youtube-edit`の404
  （`code`の無い返事）を見てそのままYouTubeを変える（割り当ての数えは毎日の確認の前に戻る）。

## ログインセッション（2026-12-08）

所有者の決定（2026-12-08）：最後にログインしたアカウントを、明示的にログアウトするまで
再起動をまたいでログイン状態のまま保持する。起動時にGoogleの軽量認証を呼ぶと複数
アカウントの端末で選択画面が出るため、代わりに長寿命のNIARIMセッションを使う。

- `POST /auth/session`：GoogleのIDトークンで本人確認できたときだけ
  `ns1.{niarimUserId}.{secret}`（secretは32バイトの乱数）を発行する。サーバーに保存するのは
  secretのSHA-256ハッシュだけ（`USER#{niarimUserId}` / `AUTH_SESSION#{hash}`、
  `itemType: "AUTH_SESSION"`）。アプリはトークンを端末の安全な保存領域
  （Android Keystore）に保持し、起動時にそこから復元する。
- 認証（`src/lib/auth.ts`の`authenticate`）はGoogleのIDトークンとセッショントークンの
  両方を受け付ける。セッションの有効期限は発行（または最後の延長）から90日で、残り45日を
  切った状態で使われると90日に延長される（スライディング。延長に失敗してもその要求は通す）。
  ただし発行から365日が絶対の上限で、どれだけ使われてもそれを超えて延長されない
  （盗まれたトークンを使い続けて無期限に保つことができない。上限に達したらアプリは
  既存の復旧経路で、Googleアカウントが生きていれば新しいセッションを黙って発行し、
  そうでなければ再ログインを求める。年1回まで）。90日使われなかった端末のセッションも
  切れる。期限切れのセッション行は`ttl`で自動削除される。
- `DELETE /auth/session`：明示的なログアウトで失効させる。既に無いセッションの失効も
  成功として返す（冪等）。
- アカウント削除と管理APIはセッショントークンでは通らない（GoogleのIDトークンを
  直接確かめる）。アカウントを削除するとセッション行も本人の区画ごと削除され、
  残ったトークンで呼ぶと410 `ACCOUNT_ERASED`を返すので、アプリは保存セッションを捨てる。
- 操作の上限は、セッション認証ではsecretのハッシュごとに数える（表を読む前）。
  書き込みの上限の種類は`account`。

## アカウントごとの操作の上限（2026-12-04）

所有者の判断（2026-12-04「入れる」）。1つのアカウントから短い時間に大量の操作が来ても、DynamoDBの無料の容量を
使い切ってほかの人の操作が失敗しないように、ログインしたアカウント（GoogleのIDトークンの`sub`）ごとに数える
（`src/lib/rateLimit.ts`）。

- 数えるのはLambdaのインスタンスのメモリの中だけで、DynamoDBは読み書きしない（費用0）。IDトークンの署名を
  確かめた直後、表を読む前に数える（`verifyGoogleIdentity`）ので、断った操作は読み取り・書き込みの容量を使わない。
- インスタンスごとに数えるので、上限はおおよそ。同時に動くインスタンスの数（アカウントのLambdaの同時実行の上限は
  今10）の分だけ多く通りうる。インスタンスが新しく起動すると数え直す。
- 上限を超えると429・`Retry-After`（秒）・`{"code": "RATE_LIMITED", "error": "操作が多すぎます。少し待ってからもう一度お試しください。", "retryAfterSeconds": N}`。
  アプリは7言語の自分の文（`apiErrorTooManyActions`）を出し、書き込みは投げ直さない。断った操作は何も変えていない。
- 種類ごとの上限（一度にできる回数・1分に戻る回数）：

  | 種類         | 対象                                                                                  | 一度に | 1分に |
  | ------------ | ------------------------------------------------------------------------------------- | ------ | ----- |
  | `social`     | ブックマーク・リポスト・フォローの切り替え、ブロック・解除                            | 60     | 30    |
  | `workEdit`   | 作品の変更（`PATCH /works/{id}`・タグ・題の情報）・削除                               | 60     | 30    |
  | `posting`    | 投稿の予約・取り消し・登録（`POST /works`）、チャンネル名の更新、YouTubeの動画の設定の変更（`youtube-edit`・`youtube-sync`） | 30 | 10 |
  | `report`     | 通報（DynamoDBの通報の上限〔10分に5件・1日20件〕はそのまま）                         | 10     | 6     |
  | `claims`     | ミッション・ログインボーナス・プレゼントの受け取り（「まとめて受取」は1件ずつ送る） | 300    | 30    |
  | `purchases`  | オパールの交換・クーポン・報酬広告の開始（2倍報酬の広告も）・Playの購入の確かめ       | 60     | 20    |
  | `background` | アプリが自分で送るもの（訪問・作品広場の時間・ミッションの同期と調べ・制作時間・プッシュの宛先） | 120 | 30 |
  | `account`    | ログインセッションの発行・失効、アカウント削除の確かめ・依頼・状態（Webは状態を10秒ごとに読む）                       | 30     | 10    |
  | `search`     | ログインしている人の検索（`GET /works/latest?q=`。`q`の無い新着は数えない）           | 60     | 30    |
  | `publicRead` | ログインしなくても読める公開の読み取り（新着・ランキング・作者ページ・再生の確かめ・コメント等11ルート）。アカウントではなく送信元アドレスごとに数える（ログインしていても同じ。アカウントを作れば回避できる形にしない） | 1200 | 1200 |

- 公開の読み取りは、携帯回線で大勢が同じアドレスになることと、Web作品広場がサーバー側から
  まとめて読むことを考え、通常の共有アドレスの利用では届かない上限（1アドレスあたり
  持続20回/秒）にしてある。1つのアドレスからの洪水だけを、表の読み取り容量とYouTubeの
  割り当てを使う前に429で止める。アドレスはハッシュにしてメモリの中だけに持つ
  （`x-forwarded-for`は直接の呼び出しで偽れるため見ない）。
- 数えないもの：判定ボット（`/triage-bot/...`）・お問い合わせの取り込み（`POST /inquiries`）・
  AdMobのSSV（`GET /admob/ssv`）・バッチとストリームの処理。管理APIは上の表に無いが
  アカウントごとの`admin`（30・10）で数える。
- 新しい書き込みのAPIを足したら、`RATE_LIMITED_ROUTES`にその種類を足すこと（`test/rate-limit.test.ts`が全部のルートを見る）。
- 上限のゆとり：ローカルの作品広場の通しのtest（DynamoDB Localの19本）と8日分の早送りの試験
  （`NIARIM_PLAZA_SIM_SCALE=ci`、60人・185作品・ブックマーク1,592回など）で、429は1回も出なかった。

### 作品を開いたときのYouTubeの確かめ（`GET /works/{id}/playback-status`）

ログインしなくても開けるのでアカウントの上限は効かず、上の`publicRead`（アドレスごと）だけが
効く（その日の閲覧の分が尽きたら確かめずに答える。「YouTube Data APIの
1日の割り当て」）。YouTubeの答えを動画ごとに5分、インスタンスのメモリに覚える
（同じときに来た開く操作も1回の問い合わせにまとめる）。1つの動画は、どれだけ開かれてもインスタンスあたり1時間に
12ユニット（1日288ユニット）まで。NIARIMの中の変更（公開をやめる・運営の非表示・削除）は表を先に読むのですぐ効く。
YouTubeで所有者が非公開にした動画は、最長5分「再生できる」と答えうる（プレーヤーがYouTubeのエラーを出す。確かめと
プレーヤーの読み込みの間に変わったときと同じ）。失敗した答えは覚えない。コメント（`/works/{id}/youtube-comments`）は
今までどおりページごとに45秒覚える。

## お問い合わせの保存期間（受け取ってから1年、2026-12-04）

所有者の判断（2026-12-04）。Webのお問い合わせフォームは、Resendでsupport@へ送れた後にだけ、同じ内容（添付は
名前・種類・大きさだけ）を`POST /inquiries`で送る。サーバーの写しは、受け取った時刻（`receivedAt`）から365日後に
DynamoDBのTTL（属性`ttl`、表に設定済み）で消える。メールボックスのメールは消えない。

- フォームとメール（`source`の`form`・`mail`）のどちらも同じ。対応済みにする・未対応に戻すは`UpdateItem`で
  `ttl`に触れないので、期限は変わらない。受け取った時刻が未来なら、今から数える。
- DynamoDBは期限の後、数日のうちに消す。管理APIは期限を過ぎた行を一覧・詳細に出さない。詳細の`deleteAt`が消える日時。
- TTLでの削除は書き込みの容量を使わない（無料）。消したときのストリームの記録は、どのLambdaの絞り込みにも当たらない。
- **2026-12-04より前に保存した行にも`ttl`を足す（必須）**。プライバシーポリシーの第9条4項は「サーバーに保存した
  お問い合わせは、受け取ってから1年が過ぎたら自動で消す」と書いている。`ttl`の無い行はいつまでも消えないので、
  デプロイの後に1回、`scripts/backfill-inquiry-ttl.mjs`で足す（下の手順）。

### 前からある行に`ttl`を足す（デプロイの後に1回、必須）

スクリプトは何も付けなければ一覧を出すだけで、何も書かない。`--write`を付けたときだけ、`ttl`の無いお問い合わせの行に
`ttl`＝受け取った時刻＋365日（UNIX秒。受け取った時刻が未来なら今から）を足す。新しい行に付ける値と同じ式
（`inquiryDeleteAtEpochSeconds`）。npmのスクリプト・CI・デプロイからは呼ばない。

- 1行ずつ`UpdateItem`の`SET ttl`だけを書き、条件（行がまだある・`itemType`が`INQUIRY`・`receivedAt`が一覧で読んだ
  値のまま・`ttl`がまだ無い）が合わない行は書かずに「skipped」と出す。ほかの項目は変えない。
- 出すのは行のキー（`INQUIRY#<id>`）・受け取った時刻・消える日時・見込みのWCUだけ。名前・メールアドレス・本文は出さない。
- `receivedAt`が日時として読めない行は変えずに「not changed」と出す（その行は手で確かめる）。
- 使う容量：一覧は強整合性のQuery（`pk = INQUIRY`）1回分（4KBごとに1 RCU）。書き込みは1行ごとに、行の大きさ1KBごとに
  1 WCUを表に、同じだけをGSI7に使う（GSI7は全部の項目を写すので、`ttl`を足すとGSI7の写しも書き直す）。行の大きさは
  ほぼ本文で決まり、日本語1,000字の本文で約4 WCU、上限（本文10,000字・件名500字・添付10件）でも約45 WCU。GSI7の
  割り当ては1 WCUなので、スクリプトは1行書くたびに見込みのWCUの数だけ1秒ずつ待つ（`--pause-ms-per-wcu`、既定1000）。
  割り当ての容量の中で使うだけなので料金はかからない（割り当ての合計は「作品広場の索引の作り直し」のどの段階でも
  無料枠の25以下）。

手順（`ap-northeast-1`、`niarim-table`に`dynamodb:Query`と`dynamodb:UpdateItem`ができる認証情報で。AWS CloudShellなら
Node.jsが入っている）：

1. `git clone`したリポジトリの`backend/`で`npm ci`。
2. 一覧を出す（何も書かない）：

   ```sh
   node scripts/backfill-inquiry-ttl.mjs --table niarim-table
   ```

   1行目が`DRY RUN: niarim-table (ap-northeast-1)`、2行目の`to set:`が`ttl`を足す行の数、`write cost:`が使う容量と
   かかる秒数。行ごとに`delete at`（消える日時）が出る。受け取ってからもう1年過ぎた行は`(past: …)`と出て、書いた後
   数日のうちにDynamoDBが消す（本番の行は2026-11以降の所有者のテストのデータなので、ふつうは出ない）。
   `unreadable receivedAt`が0でなければ、その行をDynamoDBのコンソールで確かめる（`ttl`を手で足すか消す）。
3. 一覧と容量を確かめてから書く：

   ```sh
   node scripts/backfill-inquiry-ttl.mjs --table niarim-table --write
   ```

   最後の行が`done: set <数>, skipped <数>.`。`skipped`は、一覧の後に変わった行かすでに`ttl`のある行（書かない）。
4. もう一度`--write`を付けずに流し、`to set: 0`を確かめる（`already have ttl:`がお問い合わせの数と同じ）。
   途中で止まっても、もう一度流せば残りの行だけを書く。

## メールで届いたお問い合わせ（`source: "mail"`、2026-12-04）

support@・contact@ に届いたメールを管理画面（`/admin/`）の「support@」「contact@」のタブに出す。所有者の判断
（2026-12-04「控え用の箱を読む」）で、さくらのメールサーバーがメールを support@・contact@ のメールボックスに残したまま
控えのメールボックス（1つ）へ転送し、Lambdaの`niarim-inquiry-mail-poll`（`src/batch/inquiryMailPoll.ts`）が5分ごとに
控えのメールボックスをIMAP（TLS）で読んで保存し、保存した控えを消す。メールそのものは support@・contact@ のメールボックスに
残り、ここに置くのは写しだけ。DNS（MX）は変えない。NIARIM-webのEmail Worker（`email()`）は使わない（外した）。

- **動き方**：EventBridgeの規則`InquiryMailPollRule`（`rate(5 minutes)`）が呼ぶ。ターゲット配信に失敗した場合は最大2回、
  最長15分まで再試行する。これはLambda実行前の配信再試行で、関数の非同期実行設定（`AWS::Lambda::EventInvokeConfig`）は
  追加しない。関数はエラーを投げずにログへ書く設計で、同時に2つ動かないよう表の1項目
  （`BATCHSTATE#INQUIRY_MAIL_POLL`/`LOCK`、最長4分）を条件付きのPutで取る。1回に読むのは古い順に20通まで、書き込みの
  見込みは60 WCUまで、関数の残り時間が30秒を切ったら止める。残りは次の回。
  （`BATCHSTATE#INQUIRY_MAIL_POLL`/`LOCK`、最長4分）を条件付きのPutで取る。1回に読むのは古い順に20通まで、書き込みの
  見込みは60 WCUまで、関数の残り時間が30秒を切ったら止める。残りは次の回。
- **読むもの**：ヘッダーの部分・BODYSTRUCTURE・本文のテキストの部分（`text/plain`、無ければ`text/html`を文に直す。
  合わせて512KBまで）だけ。添付ファイルは名前・種類・大きさをBODYSTRUCTUREから取るだけで、中身はダウンロードしない。
  文字コード・転送の符号化（ISO-2022-JP、quoted-printable、base64）はIMAPのライブラリ（`imapflow`、MIT）が戻す。
- **どのタブか**：`X-Original-To`、`Delivered-To`（控えのメールボックスのアドレスは飛ばす）、`To`、`Cc`の順に、
  support@・contact@ のどちらかが書かれた最初の行で決める。Bccで届いたメールは、メールサーバーが付ける
  `X-Original-To`・`Delivered-To`で見つかる。どれにも無ければ support@ にして、ログに`toaddress-fallback`を出す。
- **差出人の認証（SPF・DKIM・DMARC）**：受信サーバー（さくら）が付けた`ARC-Authentication-Results`（または
  `Authentication-Results`）のうち、authserv-idが`sakura.ne.jp`かそのサブドメインで、最後の`Received`より上にある
  ものだけを読み（送り主が自分で書いた偽の結果は最後の`Received`より下に来るので数えない）、`senderAuth`
  （`spf`・`dkim`・`dmarc`・`verdict`）として保存して管理画面に出す。`verdict`が`pass`なのはDMARCが成功したか、
  Fromのドメインと合うSPF・DKIMが成功したときだけ。失敗・未確認でもメールは取り込む（管理画面で
  「なりすましの可能性」「未確認」と出し、差出人を信用しない）。成功しても証明できるのは送信ドメインだけで、本人ではない。
  `POST /inquiries`では`senderAuth`を受け付けない（送り主が成功を名乗れない）。
- **取り込まないメール**（控えは消す。ログに`skipped:<理由>`）：Fromが自ドメインで`X-Niarim-Origin`のあるメール
  （`own-service`。フォームの送信は`contact-form`、通報のお知らせは`moderation-notice`、管理画面からの返信は
  `inquiry-reply`。外の送り主がこの行を付けても取り込みをやめない）、Fromが
  miranima-studio.com とそのサブドメイン（`own-domain`）、MAILER-DAEMON・postmaster・`multipart/report`（`bounce`）、
  送り主が付けた`Auto-Submitted`が`no`・`auto-forwarded`以外（`auto-submitted`）、`Precedence: bulk/junk/list`・
  `List-Id`（`bulk`）、Fromの読めないメール（`invalid-sender`）。転送されたこと自体では取り込みをやめない：転送の
  エンベロープの送り主・控えのアドレス・転送で付く行（最後の`Received`より上の行）は見ず、Fromと送り主の書いた
  ヘッダーで決める。本文の文は見ないので、こちらのアドレスを引用した返事も取り込む。
- **同じメールを二度保存しない**：idを宛先とMessage-IDから作り（`mailInquiryId`。SHA-256から作るUUIDの版8）、条件付きの
  Put（`attribute_not_exists(pk)`）で一度だけ書く。保存したのに控えを消せなかったときは、次の回に`duplicate`として
  控えを消す（前の行は対応済みでもそのまま）。Message-IDの無いメールはメールボックスのUIDVALIDITYとUIDから作る。
  同じメールを support@ と contact@ の両方へ送ると、控えは2通届く。転送で`X-Original-To`・`Delivered-To`が付けば
  それぞれのタブに1件ずつ、付かなければ`To`・`Cc`の最初の宛先のタブに1件になる。
- **読めないメール**：ヘッダー・構造・本文を読めなかったメールは控えを残し、UIDVALIDITYとUIDごとに回数を数える
  （`BATCHSTATE#INQUIRY_MAIL_POLL`/`ATTEMPT#…`、7日で消える）。3回続けて読めなければ控えを消し、ログに
  `parse-failed-deleted:<理由>`を出す（メールは support@・contact@ のメールボックスに残っている）。
- **控えを残すとき**：書き込みが絞られた（`throttled`）、DynamoDBに書けない（`store-failed:…`）、つながらない・
  切れた（`connect-failed:…`・`connection-lost:…`）、ログインできない（`auth-failed`）ときは控えを消さず、次の回に
  読み直す。
- **メールの行に保存する項目**：`id`、`name`（送り主の名前、200字まで）、`email`、`subject`（500字まで）、`message`
  （本文のテキスト、10,000字まで。切ったときは末尾に印）、`attachments`（名前・種類・大きさ、10件まで）、
  `source: "mail"`、`toAddress`、`status`、`receivedAt`（メールボックスが受け取った時刻）、`createdAt`、`ttl`（受け取って
  から365日、上の「お問い合わせの保存期間」）、`truncated`（一部だけを保存したときだけ）、`senderAuth`（上の差出人の
  認証）、対応したら`resolvedAt`・
  `resolvedBy`。Message-ID・HTML・添付の中身・ほかのヘッダーは保存しない。
- **ログ**：1通ごとに`{"event":"inquiry-mail","code":…}`（`stored`・`duplicate`〔`toAddress`と、宛先を見つけた行
  `via`〕、`skipped:<理由>`、`parse-failed:<理由>`、`delete-failed:<エラー名>`、`toaddress-fallback`）、1回ごとに
  `{"event":"inquiry-mail-poll","code":…,"counts":…}`（`done`・`not-configured`・`config-invalid`・`locked`・`auth-failed`・
  `run-cap`・`time-up`・`write-budget`・`throttled`など）。アドレス・件名・本文・メールの番号は書かない。
- **設定**：SSMの3つのパラメーター（下の表）。Lambdaには名前だけを渡し（`INQUIRY_IMAP_HOST_PARAMETER`・
  `INQUIRY_IMAP_USER_PARAMETER`・`INQUIRY_IMAP_PASSWORD_PARAMETER`）、値は動いているLambdaが最長15分覚える。どれかが
  無ければ何もせず`not-configured`で終わる（作れば次の回から動く）。IAMはその3つの`ssm:GetParameter`だけ（`kms`の
  許可は足さない。既定の`alias/aws/ssm`で暗号化する）。

  | 名前                            | タイプ       | 入れる値                                                                             |
  | ------------------------------- | ------------ | ------------------------------------------------------------------------------------ |
  | `/niarim/inquiry/imap-host`     | String       | さくらの受信サーバー（IMAP）のホスト名。ポートが993でなければ`ホスト名:ポート`       |
  | `/niarim/inquiry/imap-user`     | String       | 控えのメールボックスのユーザー名（コントロールパネルのメールソフトの設定に出るもの） |
  | `/niarim/inquiry/imap-password` | SecureString | 控えのメールボックスのパスワード                                                     |

- **フォームの口**：`POST /inquiries`（`X-Inquiry-Secret`）は今までどおり`source: "mail"`も受け付ける（`messageId`・
  `truncated`はメールだけ。同じ`mailInquiryId`で同じメールを一度だけ書く）。Workerからは送らなくなった。
- **容量**（GSI・割り当ては足していない。`assertCapacityWithinFreeTier`はそのまま通る）：書き込みは行の大きさ1KBごとに
  1 WCUを表に、同じだけをGSI7（割り当て1 WCU、全部の項目を写す）に使う。見本のメールで表4・GSI7 4、上限いっぱいの行で
  表39・GSI7 39（DynamoDB Localで測った）。1回の見込みを60 WCUまでにして、GSI7の1 WCUを超える分はバーストの容量
  （使っていない分を最大300秒ためる）で受ける。絞られたらその回は止め、残りは5分後。ほかの書き込みは1回に数件
  （ロックの取り外し・読めないメールの回数）。
- **一覧**：管理画面は宛先ごとのタブで`toAddress`を付けて一覧を読む。絞り込みは読んだ後にするので、合う行が`limit`件
  そろうか最後まで読むまで、1回の呼び出しでGSI7を最大5ページ読む（`MAX_LIST_READS`）。未対応の件数は出していない。
- **返信**：管理画面の詳細の返信（`POST /admin/inquiries/{id}/reply`）は、送信元の既定がその行の宛先（contact@ の
  メールは contact@）。Resendで送るメールには`X-Niarim-Origin: inquiry-reply`を付ける。署名は support@ が「NIARIM運営」と
  https://niarim.miranima-studio.com/ 、contact@ が「MIRANIMA」と https://miranima-studio.com/ （表示名も同じ）。
  送り主の名前が空なら「〇〇 様」の行を出さず「お問い合わせありがとうございます。」から始める。

### 所有者の手順（メールの取り込みを始める）

控えのメールボックスのアドレス・パスワードは、リポジトリ・チャット・コミットに書かないこと。

1. **控えのメールボックスを作る**：さくらのコントロールパネルのメールの設定で、メールアドレスを1つ足す。アドレスの
   @の前は推測されにくいランダムな文字列にし（このメールボックスに届いたメールはすべて取り込まれる）、パスワードも
   長いランダムな値にする。容量は小さくてよい（保存した控えはLambdaが消す）。
2. **転送を設定する**：support@ と contact@ のそれぞれで、転送先に1のアドレスを入れ、メールボックスにも残す設定
   （転送したメールを support@・contact@ にも保存する）にする。残さない設定にすると、元のメールが消える。
3. **SSMのパラメーターを3つ作る**：AWSコンソール → **Systems Manager** → **パラメータストア** → **パラメータの作成**、
   リージョンは**アジアパシフィック（東京）ap-northeast-1**、利用枠は「標準」。上の表の名前・タイプで作る
   （パスワードは**SecureString**、KMSのキーは既定の`alias/aws/ssm`）。ホスト名とユーザー名は、コントロールパネルの
   メールソフトの設定（受信サーバー・IMAP・SSL/TLS）に出るもの。値をコマンドの引数に書かない（シェルの履歴に残る）。
4. **デプロイする**：新しいLambda`niarim-inquiry-mail-poll`を足すデプロイなので、先にCDKの実行ロール
   `cdk-hnb659fds-cfn-exec-role-368601349794-ap-northeast-1`のLambdaの許可に
   `arn:aws:lambda:ap-northeast-1:368601349794:function:niarim-inquiry-mail-poll`を足す（「未実装・既知の制約」の7）。
   この関数は`AWS::Lambda::EventInvokeConfig`を持たないので、版の付いたARN（`:*`）は要らない。
   その後、backend/の変更を`dev_branch`へマージする。Backend CIが成功すると自動デプロイされる。
5. **確かめる**：miranima-studio.com 以外の自分のアドレス（Gmailなど）から送る（miranima-studio.com から送ったメールは
   取り込まない）。
   - support@ へ直接、contact@ へ直接、support@ を宛先にして contact@ をCc、別の宛先にして contact@ をBccの4通。
   - 5〜10分後に管理画面の「support@」「contact@」のタブに出ること（Bccのメールは`X-Original-To`・`Delivered-To`が
     付いていれば contact@、付いていなければ support@ に出る。ログに`toaddress-fallback`が出たかで分かる）。
   - 控えのメールボックスが空になっていること、support@・contact@ のメールボックスに元のメールが残っていること。
   - CloudWatch Logsの`/aws/lambda/niarim-inquiry-mail-poll`に`"code":"done"`が出ていること。`auth-failed`が続くときは
     3のユーザー名・パスワードを直す（失敗が続くとメールサーバーがログインを止めることがある）。
6. **止める・戻す**：support@・contact@ の転送を外す（控えのメールボックスに新しいメールが届かなくなる）か、SSMの
   `/niarim/inquiry/imap-password`を消す（最長15分で`not-configured`になり、控えのメールボックスを読まなくなる）。
   保存済みのお問い合わせは管理画面に残る（受け取ってから1年で消える）。

### 確かめ方（テスト）

- `test/mail-inquiry.test.ts`（メールの判定・宛先・行の作り方）、`test/inquiry-mail-poll.test.ts`（偽のメールボックスで、
  消す・残す・読めないメール・上限・ロック・絞られたとき・設定が無いとき）、`test/cdk-inquiry-mail-poll.test.ts`（関数・
  5分ごとの規則・再試行0回・SSMの3つだけの許可・GSIが増えていないこと）。
- 本物のIMAPのサーバー（GreenMail）とDynamoDB Localで通す試験は`test/inquiry-mail-poll-dynamodb-local.test.ts`
  （`NIARIM_PLAZA_E2E_DYNAMODB`と`NIARIM_INQUIRY_IMAP_E2E`があるときだけ動く）。テスト用の認証局（`test-ca.pem`）で
  `127.0.0.1`の証明書を作り、鍵と一緒にPKCS12（`greenmail.p12`、パスワード`changeit`）にして渡す。コンテナの中で
  読めるよう、ファイルは誰でも読める権限（644）にする。`GREENMAIL_OPTS`は全部書く（イメージの既定は認証を外す
  `auth.disabled`を足すため）。

  ```bash
  docker run -d --name inquiry-greenmail --network host -e JAVA_OPTS= \
    -v "$PWD/greenmail.p12:/home/greenmail/test.p12:ro" \
    -e GREENMAIL_OPTS='-Dgreenmail.imaps.hostname=127.0.0.1 -Dgreenmail.imaps.port=3993 -Dgreenmail.users=copybox:test-copy-pass@example.com -Dgreenmail.users.login=email -Dgreenmail.tls.keystore.file=/home/greenmail/test.p12 -Dgreenmail.tls.keystore.password=changeit -Dgreenmail.tls.key.password=changeit' \
    greenmail/standalone:2.1.3
  NODE_EXTRA_CA_CERTS="$PWD/test-ca.pem" NIARIM_PLAZA_E2E_DYNAMODB=http://127.0.0.1:8701 \
    NIARIM_INQUIRY_IMAP_E2E=127.0.0.1:3993 npx vitest run test/inquiry-mail-poll-dynamodb-local.test.ts
  ```

## 投稿の予約（アップロードの前に投稿枠を取る）

- **予約**：`POST /me/post-reservations`、本文は任意で`{ "requestId": "…" }`（英数字とハイフン
  8〜64字。同じ利用者が同じ`requestId`で送り直すと同じ予約を返し、投稿枠を2回取らない）。投稿を
  停止しているアカウントは403 `POSTING_SUSPENDED`。予約の記録を`reservePostQuota`の2つの
  カウンターと同じトランザクションで書く（日は上のYouTubeのクォータの1日）。応答は201
  `{ reservationId, createdAt, expiresAt, resetsAt }`（`reservationId`は16進32字、使えるのは
  24時間）。投稿枠が無ければ409 `POST_QUOTA_EXCEEDED`（`resetsAt`つき）。取り消し済み・使用済みの
  予約の`requestId`を送り直すと409 `RESERVATION_INVALID`、期限切れなら409 `RESERVATION_EXPIRED`。
- **登録**：`POST /works`に`reservationId`を添える。利用者自身の、使っていない期限内の予約で
  なければ409 `RESERVATION_INVALID`／`RESERVATION_EXPIRED`（形式が違えば400
  `INVALID_RESERVATION_ID`）。予約があれば投稿枠をもう一度は取らず、動画は「YouTubeの
  `publishedAt`が予約した時刻の5分前（時計のずれ）より後」なら、アップロードにどれだけ
  かかっても受け付ける（予約より前の動画は今までどおり403 `VIDEO_NOT_RECENT`）。予約は作品の
  行と同じトランザクションで`used`になる（1つの予約で登録できる作品は1つ）。登録した後の再送は
  今までどおり同じ作品を返す。`reservationId`を送らない登録（以前の版のアプリ）は今までどおり
  登録のときに投稿枠を取り、15分以内の動画だけを受け付ける。
- **取り消し**：`DELETE /me/post-reservations/{reservationId}`。使っていない予約を`cancelled`に
  し、予約した日（`quotaDay`）の投稿枠を1つ戻す。無い・使用済み・取り消し済みの予約でも204
  （戻すのは1回だけ）。期限を過ぎて使わなかった予約は、取り消さなければ投稿枠を戻さない。
- 予約の記録：`pk=USER#{id}`, `sk=POST_RESERVATION#{reservationId}`、`itemType=POST_RESERVATION`、
  `status`（`open`／`used`／`cancelled`）、`quotaDay`（投稿枠を取ったYouTubeのクォータの1日、
  `reservePostQuota`の`day`）、`createdAt`・`expiresAt`（とミリ秒の値）、`requestId`、使ったら
  `workId`・`usedAt`、取り消したら`cancelledAt`、`ttl`（作ってから3日で消える）。GSIは使わず、
  容量も変えていない。アカウントの削除では利用者のパーティションの記録として一緒に消える。

## YouTubeの公開状態の確認（作品広場から外す・戻す）

利用規約の「YouTube側で動画が非公開または削除された場合、当該作品は作品広場上でも表示されなくなります」を、
次の2か所で守る（共通の処理は`src/lib/youtubeStatus.ts`）。

- **毎日の確認**（`src/batch/youtubeStatusCheck.ts`）：今までの毎分の関数`niarim-scheduled-release`（入口は
  `src/batch/minuteJobs.ts`。予約公開の後に動く）が、日本時間の毎日4時以降に1回の確認を始め、1分に1ページずつ進める。
  1. 前にこの確認で外した作品（GSI6の区画`YOUTUBE_HIDDEN`）を読み、YouTubeで公開・限定公開に戻った動画の作品を戻す。
     YouTubeで削除されたと1日あけて2回確かめた動画の作品は消す（下の「YouTubeで削除された動画の作品を消す」）。
  2. 作品広場に出ている作品（GSI4の`LATEST`）を読み、YouTubeで見つからない（削除か非公開。APIキーでは区別できない）か、
     非公開と答えた動画の作品を外す。
  3. 作者が非公開にした作品（GSI6の区画`YOUTUBE_UNPUBLISHED`）を読み、YouTubeで削除されたと確かめた動画の作品だけを
     外して`YOUTUBE_HIDDEN`へ移し、1回目の「無い」の印を書く。非公開の動画は削除ではないので記録は残す。2回目の確かめと
     消すのは1番の外した作品と同じ。

  1ページは49作品で、`videos.list?part=status`を1回（クォータ1単位）呼ぶ。再生数・統計は取らない。作品広場の作品が
  N件なら1日に約N÷49単位（1万件で約205単位）、回り終えるまで約N÷49分（1万件で約3時間半）。

- **作品を開いたとき**（`GET /works/{id}/playback-status`）：同じ答えでその場で外す・戻す。開くたびに
  `videos.list`を1回（1単位）呼ぶのは今までと同じで、この確認で外した作品も開けば1単位で確かめる（以前は呼ばなかった）。

外し方：作品の項目は消さない。`youtubePrivacyStatus`を`private`にし、一覧のキー（GSI2・GSI3・GSI4）を消し、GSI6の
`YOUTUBE_HIDDEN`に入れ、`youtubeHiddenReason`（`unavailable`＝見つからない、`private`＝非公開と答えた）と
`youtubeHiddenAt`を書く。公開の読み取りはどれも`private`を出さないので、新着・検索・投稿者のページ・ランキング（期間別・
表示中の順位の確かめも）・ブックマーク・作品の詳細から消える。アプリの「自分の投稿」は今までの「作品広場で公開中 •
YouTubeが非公開のため一時的に非表示」を出す（`deleted`は書かない。見つからないだけでは削除と言えない。oEmbedで削除と
2回確かめた作品は、下の「YouTubeで削除された動画の作品を消す」で作品ごと消す）。再生の確認は
理由に合わせて`unavailable`か`private`を返す。

戻し方：`youtubePrivacyStatus`をYouTubeの答え（`public`／`unlisted`）に戻し、`YOUTUBE_HIDDEN`と理由を消す。一覧のキーは、
所有者が作品広場で公開にしているときだけ、その時のブックマーク数で書き直す。通報で非表示にした作品（`moderationHidden`）は
そのフラグで今までどおり出さない（非表示を解けば出る）。

守り：

- YouTubeの答えが無いとき（HTTPの失敗・クォータ切れ・ネットワーク・形の違う答え）は何も変えない。
- 見つからない動画を「無い」と数えるのは、同じ答えに、いつも公開の参照の動画（既定はYouTubeで最初の動画`jNQXAC9IVRw`。
  `-c youtubeStatusCanaryVideoId=…`で変えられる）が入っていたときだけ。入っていなければ、そのページは何も変えない。
- 答えの無いページは15分後にやり直し、4回続けて答えが無ければその日の確認をやめ、翌日は最初からやり直す。
- 登録から1時間以内の作品は外さない（上げた直後はAPIキーから見えないことがある）。
- 予約公開を待つ作品（GSI6の`SCHEDULED`）には触れない。
- 進み具合は`BATCHSTATE#YOUTUBE_STATUS`の1項目（続きの位置・数・最後のエラー）に置き、版の番号で書き換える。

容量：GSIは足していない（GSI6に区画を1つ足しただけで、割り当ても変えていない）。毎分の読み取りは新着の索引
（`GSI4`、作り直しの後は`GSI4Lean`。「作品広場の索引の作り直し」）の49作品（`GSI4`は作品の大きさで数RCU〜十数RCU、
`GSI4Lean`は写す項目が少なく1 RCU前後。どちらも割り当てのバーストで足りる）と進み具合の1項目で、書くのは外す・戻すときと
進み具合だけ。関数の名前は変えていないので、デプロイ用のロールの変更は要らない（dev_branchへ反映後、Backend CIが成功すると自動デプロイ）。

### YouTubeで削除された動画の作品を消す（2026-12-04）

所有者の判断（2026-12-04「youtube側で消したらいいだけじゃないですかこれ？」）。NIARIMの中では作品を消せない
（403 `WORK_DELETION_DISABLED`）ので、投稿者はYouTube Studioで動画を削除する。毎日の確認は、`videos.list`に無い動画
（削除か非公開か区別できない）を、YouTubeのoEmbed（`https://www.youtube.com/oembed?format=json&url=…`。APIキー・
クォータを使わない）にも聞く。404なら動画が無い（削除）、200（公開・限定公開）・401（非公開）・403（埋め込み不可）なら
ある、それ以外・つながらない・答えが遅いときは分からない。

1. 作品広場に出ている作品を外すとき、oEmbedも「無い」と答えたら、外すのと同じ書き込みで`youtubeGoneAt`（1回目の
   「無い」の時刻）を書く。外した作品（`YOUTUBE_HIDDEN`）を回るときも、印の無い作品に「無い」なら印を書く。
2. 外した作品を回るとき、印のある作品にまた「無い」と答え、印から24時間以上たっていれば、作品を作品IDだけの墓標
   （`WORK_TOMBSTONE`。アカウントを削除したときと同じ形）に置き換え、詳細（`WORK#{id}/DETAIL`）を消す（1つの
   トランザクション。外したままで、同じ動画と同じ印のときだけ）。墓標は一覧のキー（GSI2・GSI3・GSI3AllStates・GSI4・
   GSI6）を持たないので、自分の投稿を含むどの一覧にも出ない。再生の確認は`deleted`、作品の情報は404を返す。ブックマーク
   した人の一覧には、アカウントを削除した作品と同じく中身の無い行（`isUnavailable`）が残り、外せる。元に戻せない。
3. 途中で動画がまたあると答えたら（`videos.list`に戻った・oEmbedが「ある」・非公開と答えた）、印を消す（戻った作品は
   今までどおり作品広場に戻る）。

守り：oEmbedの答えは、同じ回でいつも公開の参照の動画（`videos.list`と同じ`jNQXAC9IVRw`）が200を返したときだけ使う
（oEmbedが止まっている・断られているときに「無い」と読まない）。1ページの質問は同時に8つ、全部で8秒まで（参照の動画を
含む。1回は4秒まで）で、間に合わなかった動画は翌日また聞く。`videos.list`の答えが無い・その日の割り当てが無い・参照の
動画が無いページは、今までどおり何も変えない。作品広場に公開していない作品（`isNiarimPublished`がfalseの作品）は、
GSI6の区画`YOUTUBE_UNPUBLISHED`にファイルされ、毎日の確認の3番で同じ決まりで消す（下の「作品広場にない作品」）。
この区画ができる前に非公開にした作品はファイルされていないので毎日の確認は回らず、毎時の統計の掃引が同じ決まりで消す
（下の「作品広場にない作品」の最後）。
1回目と2回目は別の日の確認なので、動画を消してから作品が消えるまで2〜3日。
日が抜けても、次に回った日に24時間以上たっていれば消す。同じ日に2回動いても、2回目は`idle`で何もしない。

容量（`test/plaza-youtube-status-cost-dynamodb-local.test.ts`、スタックと同じ表のDynamoDB Localの数え方。作品広場の
作品の1%の動画をYouTubeで削除し、1回目＝外して印を書く日、2回目＝印から24時間たたない翌日、3回目＝消す日）：

作品広場に1,000作品（10件を削除）：

| 1回の確認                      | 1回目                                       | 2回目              | 3回目                       |
| ------------------------------ | ------------------------------------------- | ------------------ | --------------------------- |
| かかった分・単位・oEmbedの回数 | 22分・21単位・18回                          | 22分・22単位・11回 | 22分・22単位・11回          |
| 表のRCU／WCU                   | 33／53                                      | 22.5／43           | 22.5／84                    |
| GSI4のRCU                      | 102                                         | 101                | 101                         |
| GSIへの書き込み（WCU）         | GSI2・GSI3・GSI3AllStates・GSI4・GSI6に各10 | 0                  | GSI6に20、GSI3AllStatesに20 |

作品広場に10,000作品（100件を削除）：

| 1回の確認                      | 1回目                                        | 2回目                 | 3回目                         |
| ------------------------------ | -------------------------------------------- | --------------------- | ----------------------------- |
| かかった分・単位・oEmbedの回数 | 206分・205単位・180回                        | 206分・206単位・103回 | 206分・206単位・103回         |
| 表のRCU／WCU                   | 309／511                                     | 206.5／411            | 206.5／812                    |
| GSI4のRCU                      | 1,020.5                                      | 1,010.5               | 1,010.5                       |
| GSIへの書き込み（WCU）         | GSI2・GSI3・GSI3AllStates・GSI4・GSI6に各100 | 0                     | GSI6に200、GSI3AllStatesに200 |

- 1回目の印は外す書き込みと同じ1回の書き込みなので、外すだけの頃と書き込みの数は変わらない。oEmbedは、`videos.list`に
  無い動画1本に1回と、そういう動画のあるページごとに参照の動画を1回（クォータを使わない）。
- 2回目のように何も変わらない回は、作品にもGSIにも書かない。表に書くのは、1分に1回の進み具合
  （`BATCHSTATE#YOUTUBE_STATUS`）と、その日のYouTubeの割り当ての数（`YOUTUBE_QUOTA#…`への`ADD`。1分に1回まで）だけ。
- 3回目は、消す作品1件にトランザクション（墓標のPutと詳細のDelete）で表に4 WCU、GSI6とGSI3AllStatesに2 WCUずつ。
  1ページで49件を消すと、その1分に表へ約196 WCU、GSI6とGSI3AllStatesへ約98 WCUずつ書く（割り当てを超える分はバーストで
  受ける。断られたら、そのページの残りを15分後にやり直す〔消した分はそのまま。消す処理は何度送っても同じ結果〕。続けて
  4回断られたらその日はやめ、翌日に最初から回る）。GSI4の読み取りは1分に1ページ（49作品で約5 RCU）で、今までと同じ。
  GSI・`CAPACITY_PLAN`・IAMは変えていない。

運用：oEmbedの答え方はYouTubeが決めている。本番で使う前と、作品が思わず消えたと言われたときは、手元から確かめる
（非公開にした自分の動画で401、削除した動画で404、参照の動画で200が出ること）：

```bash
for v in <非公開の動画ID> <削除した動画ID> jNQXAC9IVRw; do
  curl -s -o /dev/null -w "$v %{http_code}\n" "https://www.youtube.com/oembed?format=json&url=https://www.youtube.com/watch?v=$v"
done
```

非公開の動画が404を返すようになっていたら、`src/lib/youtubeStatus.ts`の`youtubeVideoExistence`の読み方を直して
デプロイする（直すまでに2回「無い」と読まれた作品は消える。消えた作品は戻せない）。毎日の確認の終わりのログ
（`YouTube status check finished`）に`goneMarked`（1回目の印）・`goneCleared`（印を消した）・`removedWorks`（消した作品）が出る。

#### 作品広場にない作品（2026-12-04）

所有者の判断（2026-12-04「サーバーも直して書く（おすすめ）」）。プライバシーポリシー第7条6項は、YouTubeで動画が削除された
ことを確かめた作品の記録を、作品広場に出ているかどうかに関係なく消すと書いている。作者が非公開にした作品・非公開で投稿した
作品・予約公開の後に非公開になった作品は、GSI6の区画`YOUTUBE_UNPUBLISHED`にファイルされ（`POST /works`で非公開のまま
作ったとき、`PATCH /works/{id}`で非公開にしたとき、予約公開で非公開のまま出したとき。公開に戻すと区画から外れる）、毎日の
確認の3番で同じ決まりで消す。

- 毎日の確認は`YOUTUBE_UNPUBLISHED`を49件ずつ`videos.list`（`part=status,contentDetails`）に聞く。同じ呼び出しに参照の
  動画（`jNQXAC9IVRw`）を足し、参照の動画が公開と答えたときだけ「答えに無い動画」を信じる。足しても1回1単位のままで、
  そのために1回に聞く作品を50件から49件にした。
- 答えに無く、投稿から1時間を過ぎた作品だけを、毎日の確認と同じoEmbedに聞く（参照の動画が200を返したときだけ使う。同時に
  8つ、全部で8秒まで）。404なら動画が無い（削除）ので、`YOUTUBE_HIDDEN`へ移して1回目の「無い」の印（`youtubeGoneAt`）を
  書く。401・200・403ならあるので何も変えない。分からないとき（oEmbedが止まっている・遅い・参照の動画の答えが無い・
  `videos.list`の答えを信じられない）は何も変えない。
- `YOUTUBE_HIDDEN`へ移った作品は、翌日以降の1番の外した作品と同じ決まりで消す。印から24時間以上たってまた「無い」と答えれば、
  毎日の確認と同じ墓標に置き換えて詳細を消す。途中で動画がまたあると答えたら印を消し、公開・限定公開に戻っていれば
  `YOUTUBE_UNPUBLISHED`へ戻す（作者が非公開のままなら、広場には出さない）。
- 作品広場にない間に付けた印は、毎日の確認の24時間の数えに使う。作品広場に戻したとき（`PATCH /works/{id}`で公開）、
  28日ごとの表の一巡が索引のキーを直したとき、毎日の確認が「無い」以外の理由で外したときに消す。
- 作品広場に出ている作品・運営が外した作品・外した作品（`YOUTUBE_HIDDEN`）・予約公開を待っている作品（`SCHEDULED`）は、
  この3番では扱わない（今までどおり）。予約公開を待っている間に動画が削除された作品は、予約公開が5分ごとにやり直し続け、
  消えない。
- 容量：GSIは足していない（GSI6に区画を1つ足しただけで、割り当ても変えていない）。1ページは49作品で`videos.list`を1回
  （1単位）、書くのは削除と分かった作品を移すときと進み具合だけ。
- 毎日の確認の終わりのログ（`YouTube status check finished`）に`goneMarked`（1回目の印）・`goneCleared`（印を消した）・
  `removedWorks`（消した作品）が出る。非公開の作品を移した分も`goneMarked`に入る。
- `YOUTUBE_UNPUBLISHED`の区画ができる前に非公開にした作品は、どのGSI6の区画にも入っていない（`gsi4pk`も`gsi6pk`も無い）
  ので、毎日の確認は回らない。こうした作品は毎時の統計の掃引（`niarim-stats-sweep`）が、作品の統計の印の時刻が来たときに
  同じ決まりで消す（`src/lib/youtubeStatus.ts`の「offPlaza」）：掃引の`videos.list`（公開状態）に参照の動画を足し、答えに無い
  動画をoEmbedに聞き、1回目の「無い」で`youtubeGoneAt`を書いて次に見る時刻を25時間後へ早め、24時間以上あけた2回目の
  「無い」で墓標に置き換える。動画があると答えたら印を消す。分からないときは何も変えない。掃引のログ
  （`{"statsSweep":…}`）に`goneAsked`（oEmbedに聞いた数）・`goneMarked`・`goneCleared`・`removedWorks`が出る。
  新しく非公開にした作品は区画にファイルされるので、こちらでは扱わない。

## YouTube Data APIの1日の割り当て（サーバー全体で共有、2026-12-04）

所有者の判断（2026-12-04）「1日の上限を付ける」「割り当て使い切られないように対策入れましょう」。通常の1日の割り当て
（10,000単位。太平洋時間の0時に戻る。`videos.insert`の専用の枠と`videos.batchGetStats`の統計は別の枠なので数えない）を、
サーバーのどの呼び出しも`src/lib/youtubeQuotaBudget.ts`の予算から取ってから呼ぶ（`takeYoutubeQuota`）。呼び出しの種類ごとに
止まる所が違う。止まる所はどれもその日の合計（全部の種類の和）で決める。

| 種類      | 呼び出し                                                                                                              | 止まる所                               | 止まったとき                                                                                                                         |
| --------- | --------------------------------------------------------------------------------------------------------------------- | -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `viewer`  | 作品を開いたときの確かめ（`GET /works/{id}/playback-status`、1単位）・コメント（`/youtube-comments`、1単位）          | 合計8,000（80%）                       | 開く確かめは`unknown`（毎日の確認で外した作品はその状態）、コメントは前に読んだ分か「表示できない」。エラーにしない                  |
| `account` | 投稿の確かめ（`POST /works`、1単位、最初の投稿は2単位）・チャンネル名の更新（1単位）                                  | 合計9,300、またはこの種類だけで3,000   | 429 `YOUTUBE_CHECK_PAUSED`（何も変えない。アプリは「しばらく待ってから」と出し、登録をやり直せる）                                   |
| `system`  | 毎日の公開状態の確認（1ページ1単位）・予約公開（1分に最大1単位）・統計の29日の取り直しの公開状態（49作品ごとに1単位） | 合計9,800                              | その回は何もしない（確認は進み具合を保存せず次の分に同じページから。予約公開は次の分。統計は時計を進めない）                         |
| `app`     | アプリが投稿者のログインで自分で呼ぶサムネイルの設定（`thumbnails.set` 50単位＋処理の待ち最大12単位）                 | 止めない（サーバーからは止められない） | 予約（`POST /me/post-reservations`、`customThumbnail`が`false`でないとき）で62単位を数える。予約の無い古いアプリは登録のときに数える |
| `edit`    | 投稿者が作品管理で変えるYouTubeの動画の設定（アプリが呼ぶ`videos.list`＋`videos.update`の51単位、サムネイルも変えるなら`thumbnails.set`の50単位） | 合計9,300、またはこの種類だけで1,500 | 429 `YOUTUBE_CHECK_PAUSED`（アプリはYouTubeを呼ばず、次に変えられる時刻を出す）。変えた後の読み直し（`youtube-sync`、1単位）は`account`の分 |

閲覧が80%で止まるので、毎日の確認と予約公開には少なくとも1,800単位（投稿の確かめ・動画の設定の変更が合計9,300まで使っても500単位）が残る。
動画の設定の変更は自分の分だけで1,500単位（サムネイルなしで約29回、ありで約14回）で止まるので、投稿の確かめの3,000単位を食わない。
作品広場の作品がN件なら確認の1回は約⌈N÷49⌉単位（100件で3、1,000件で21、1万件で205）と、前に外した作品の⌈件数÷49⌉単位。
日本時間4時から1分に1ページずつ進む（1万件で約3時間半）。

数え方（費用はほぼ0）：Lambdaのインスタンスごとにメモリで数え、その日の1項目（pk`YOUTUBE_QUOTA#{太平洋時間のyyyymmdd}`・
sk`DAY`、属性は`itemType`・`quotaDay`・`units`・`viewerUnits`・`accountUnits`・`systemUnits`・`appUnits`・`editUnits`・`ttl`。GSIの属性は
持たないのでどのGSIにも入らず、ストリームの絞り込みにも当たらない）へ`ADD`で足す（1 WCU）。足すのは自分の分が25単位に
なったときか、前に足してから1分たって次に呼ぶとき。同じ書き込みでその日の合計を知る。足す分が無ければ項目を読む
（結果的整合性で0.5 RCU、1分に1回まで）。止まる所の300単位手前からは5単位・10秒ごと。止まる所に届いたら読まない
（合計は増えるだけ）。項目はその日が終わって3日後にTTLで消える。書き込みは1日約400回（25単位ごと）＋インスタンスごとに
1分に1回まで＋止まる所の手前で最大60回で、`CAPACITY_PLAN`（表15 WCU）は変えていない。読み書きに失敗しても呼び出しは
失敗させず、そのインスタンスが知っている数で決め、5秒待ってから表を読み直す。

合計はおおよそ：ほかのインスタンスがまだ足していない分（1つにつき25単位未満、止まる所の手前では5単位か10秒分）は入らない。
止まる所の差（8,000・9,300・9,800・10,000）がその遅れを吸収する。閲覧が止まった後に1日で使いうる閲覧の分は、8,000を
越える分がインスタンスの数×（4単位＋10秒分の閲覧）程度（例：10インスタンス・毎秒10回の閲覧で約140単位）。
インスタンスが入れ替わると、足していない25単位未満の数は消える。

運用：

- その日の数はDynamoDBの項目`YOUTUBE_QUOTA#yyyymmdd`/`DAY`で見られる（太平洋時間の日付）。Google Cloudのコンソールの
  割り当ての数と比べ、差が大きければ止まる所を下げる（`youtubeQuotaBudget.ts`の定数）。
- 割り当ての上限を引き上げたら（Googleの審査）、`YOUTUBE_DAILY_QUOTA_UNITS`と止まる所を同じ割合で上げる。
- サーバーの呼び出しを足すときは、呼ぶ前に`takeYoutubeQuota`（人が待つ要求は`takeYoutubeQuotaOrPause`）を通す
  （`test/youtube-quota-budget-callers.test.ts`がsrc配下の呼び出しを走査する）。
- 新しいLambda・表・GSI・IAM・SSM・`cdk.json`は無い。dev_branchへの反映後、Backend CIの成功により自動デプロイ。

## 未実装・既知の制約（デプロイ前に把握しておくべきこと）

1. **初回デプロイ済み・総合検証は未完了**：東京リージョンへの
   CloudFormation作成、Lambda/DynamoDBの稼働、公開作品一覧のHTTP 200を
   確認済み。ただしGoogleログインを伴う書き込み、動画投稿、各種通知、
   有料機能の実機E2Eは別途検証が必要。
2. **全文検索基盤は無し**：8.6節の検索は現状Lambda側での部分一致
   フィルタのみ（小〜中規模向け）。大規模化した場合はOpenSearch等への
   移行が必要（20章）。
3. **ランキングは操作時更新**：ブックマークランキングは累計および
   `yearly`/`monthly`/`weekly`/`daily`をブックマーク登録・解除と
   同じDynamoDBトランザクションで更新する。期間別は日本時間の暦期間内に
   記録されたブックマークを数える。リポストランキングは累計のみで、
   `repostCount`と同じトランザクションでGSI2の専用スコア行を更新する。
   追加GSIは作らず、既存GSI2（作り直しの後は`GSI2Lean`）を共有する。
   初期データは上記のバックフィルを実行する。閲覧時は上位50件を読み、
   実際のWORKの公開状態を強整合性で確認して非公開・削除済みを除外し、
   順位を詰めて表示する。定期統計バッチによる集計ではないが、GSIの結果整合性による
   短時間の反映遅延はあり得る。1ページに要る作品（ページの件数＋1件、
   小さい順は上位50件）だけを強整合性で読む。期間別の次のページの
   `nextCursor`は読んだ期間を持つ（`"25.20261227"`）ので、日本時間の0時・
   月曜・月初・元日をまたいで次のページを読んでも同じ期間の続きになる
   （数字だけのカーソルは今の期間）。非公開の間も、索引に残る作品の
   並びの値（`gsi2sk`）はブックマーク数と同じに保つ。
4. **FCMはWorkload Identity Federationで実装済み・統合検証は別途必要**：
   `src/lib/push.ts`はAWSの短期認証情報からGoogle WIFで
   `niarim-fcm-sender`を権限借用する。秘密鍵JSONは不要。
   `FCM_PROJECT_ID`/`FCM_WIF_AUDIENCE`/
   `FCM_SENDER_SERVICE_ACCOUNT`とGoogle側の権限が未設定なら
   送信しない。通知履歴は独立して保存される。
5. **Google Play購入検証APIは実装済み・本番接続未確認**：
   `/me/premium/play/verify`でPlayの購入状態をサーバー確認するが、
   `PLAY_PURCHASE_VERIFICATION_ENABLED`、パッケージ名、
   `PLAY_WIF_AUDIENCE`、`PLAY_VERIFIER_SERVICE_ACCOUNT`が
   正しく設定されるまでは購入を許可しない。実運用前に次を完了する。
   - Google Cloudプロジェクト`niarim-513201`でAndroid Publisher APIを有効化する。
   - FCM送信用とは別の、購入確認専用サービスアカウントを作る。サービスアカウント鍵JSONは発行・保存しない。
   - AWS Lambda実行ロール`niarim-api`だけを許可するWorkload Identity FederationのPool/Providerを設定し、
     専用サービスアカウントへの`roles/iam.workloadIdentityUser`を付与する。
   - Google Play Consoleで同サービスアカウントに対象アプリ`com.niarim.niarim`の購入・定期購入確認権限を付与する。
     アプリ内の「定期購入を解約」（`POST /me/premium/play/cancel`、Play Developer APIのcancel）を使うので、
     「注文と定期購入の管理」の権限も付ける（無いとGoogleが解約を断り、アプリは「解約できませんでした」を出す）。
   - その後に限り、公開識別子の`playPurchaseVerificationEnabled`、`playWifAudience`、
     `playVerifierServiceAccount`を`backend/cdk.json`へ設定する。
   - Playのライセンステスターで月額・年額をそれぞれ購入し、Premium付与、解約・返金後の権利失効を実機確認する。
   商品IDは`niarim_premium_monthly`（月額550円）・`niarim_premium_yearly`（年額5,500円）から変更しない。
   FCMのWorkload Identityや送信サービスアカウントを購入確認に流用しない。
   購入はアカウントに束縛する：アプリは購入画面を開く前に
   `/me/premium/play/availability`が返す`obfuscatedAccountId`（アカウントIDの
   ハッシュ。個人情報ではない）をBillingの`applicationUserName`
   （obfuscatedAccountId）として渡し、サーバーは別アカウントの値を持つ購入を
   確かめ・解約のどちらでも断る。値を持たない購入（束縛前の購入・旧アプリ）は
   既存の加入者を切らないため受け付け、購入トークンのハッシュ行で最初に
   確かめたアカウントに束縛する。Microsoft Store側は`publisherUserId`で同じ
   束縛を既に行っている。
   Real-time Developer Notifications（RTDN）は`POST /play/rtdn`で受ける
   （既定オフ）。有効化は所有者の作業：Google CloudでPub/Subトピックと
   pushサブスクリプション（送信先はAPIのFunction URL＋`play/rtdn`、OIDC
   トークン用のサービスアカウント付き）を作り、Play Consoleの
   「収益化のセットアップ」でそのトピックをRTDNに設定し、
   `backend/cdk.json`のcontextに`playRtdnAudience`（push送信先URL）と
   `playRtdnServiceAccountEmail`（OIDC用サービスアカウント）を入れて
   デプロイする。設定が無い間、エンドポイントは全配信を断る。通知本文は
   ヒントとしてだけ扱い、定期購入の変更はsubscriptionsv2でGoogleへ
   照会し直して記録し、返金（voided）通知はvoidedpurchases一覧と
   照合してからプレミアムを即時に外す。
6. **通報レート制限の窓は固定境界**：`src/lib/reportQuota.ts`は10分窓と
   1日窓の2段構えで、いずれも固定境界（スライディングウィンドウではない）。
   窓の境目では短時間に最大2倍まで通り得るが、1回のUpdateItemで判定できる
   ぶん安価という割り切り。
7. **CI/CDはGitHub OIDCで自動稼働**：
   `.github/workflows/backend-ci.yml`は、`dev_branch`へのバックエンド変更のpush
   （PRマージを含む）で型チェック・テスト・`cdk synth`を実行し、成功した場合だけ
   `deploy`ジョブでCDKデプロイを行う。PRの検証中と`main`へのpushではデプロイしない。
   `workflow_dispatch`からの手動デプロイも可能。OIDCの信頼ポリシーは`dev_branch`だけを許可し、
   AWSの長期アクセスキーは使わない。
   `deploy`ジョブは`cdk deploy`の前に既存Lambdaの環境変数を読み、
   オパール・報酬の設定を`cdk.json`で上書きしないか確かめる
   （`scripts/assert-live-coin-config.mjs`）。フラグをオフからオンにするデプロイは、
   `backend/deploy-activations.json`にその名前を書く（「本番のフラグを入れる・戻す」）。読むのはデプロイ用のロール
   （`NIARIM-GitHub-Deploy-dev`）自身なので、そのロールに次の権限が要る
   （CDKのlookup roleは`kms:Decrypt`を禁じているので環境変数を読めない）：

   ```json
   {
     "Version": "2012-10-17",
     "Statement": [
       {
         "Sid": "ReadLiveLambdaConfigForDeployGuard",
         "Effect": "Allow",
         "Action": "lambda:GetFunctionConfiguration",
         "Resource": [
           "arn:aws:lambda:ap-northeast-1:368601349794:function:niarim-api",
           "arn:aws:lambda:ap-northeast-1:368601349794:function:niarim-reward-ad-revenue"
         ]
       },
       {
         "Sid": "VerifyAdmobReportOAuthParameterType",
         "Effect": "Allow",
         "Action": "ssm:GetParameter",
         "Resource": "arn:aws:ssm:ap-northeast-1:368601349794:parameter/niarim/admob/report-oauth"
       },
       {
         "Sid": "MoveYoutubeApiKeyToSsmOnFirstDeploy",
         "Effect": "Allow",
         "Action": ["ssm:GetParameter", "ssm:PutParameter"],
         "Resource": "arn:aws:ssm:ap-northeast-1:368601349794:parameter/niarim/youtube/api-key"
       }
     ]
   }
   ```

   YouTubeキーのSSM移行（`/niarim/youtube/api-key`）も同じロールが行う。
   初回デプロイで既存Lambda環境の平文キーをSecureStringへ移すため、
   上記のとおりこの1パラメーターだけに`ssm:GetParameter`（型の確認）と
   `ssm:PutParameter`（移行）が要る。この権限が無いと、デプロイ前ガードが
   「Could not create /niarim/youtube/api-key」で止まり、CDKデプロイへ進めない
   （2026-12-17に実際に発生。E2Eまで通ってもデプロイだけが止まる）。
   移行が済んだ後は型の確認だけになるので、`ssm:PutParameter`は外してよい。
   キーの値そのものはログ・GitHub・CDKコンテキストのどこにも出さない。

   AdMobレポート用OAuthの切替後は、Parameter Storeの型（SecureString）を確認するため、
   `ssm:GetParameter`を次の1パラメーターARNだけに許可する。GitHub Actionsロールは値を復号せず、
   `kms:Decrypt`も付けない（値の取得・復号は`niarim-reward-ad-revenue`の実行ロールだけ）。
   ```json
   {
     "Version": "2012-10-17",
     "Statement": [{
       "Sid": "VerifyAdmobReportOAuthParameterType",
       "Effect": "Allow",
       "Action": "ssm:GetParameter",
       "Resource": "arn:aws:ssm:ap-northeast-1:368601349794:parameter/niarim/admob/report-oauth"
     }]
   }
   ```

   読めなければデプロイの前に止まり、ログに足りない権限を出す。

   CloudFormationが実際にAWSを操作するCDKの実行ロール
   （`cdk-hnb659fds-cfn-exec-role-368601349794-ap-northeast-1`）は、NIARIMのLambda
   ごとに許す絞った権限で動いている。**新しい名前のLambda（`functionName`）を足したら、
   その関数のARNを実行ロールのLambdaの許可（イベントソースマッピングの
   `lambda:FunctionArn`の条件があればそこも）に足してからデプロイすること**。足さないと
   `cfn-exec-role … is not authorized to perform: lambda:GetFunction`で作成に失敗し、
   スタックは元に戻る（2026-11-25の`niarim-moderation-worker`で実際に起きた）。
   関数そのものに`retryAttempts`・`maxEventAge`を付けたLambdaは、CloudFormationが`AWS::Lambda::EventInvokeConfig`を
   作り、版の付いたARN（`…:function:<名前>:$LATEST`）に`lambda:PutFunctionEventInvokeConfig`を呼ぶので、
   `…:function:<名前>`だけでなく`…:function:<名前>:*`も許す必要がある（2026-12-04の`niarim-inquiry-mail-poll`の
   デプロイは、関数は作れたのにここで断られて元に戻った）。今のスタックにそういう関数は無い（その関数からも外した。
   イベントソースマッピング・EventBridgeの規則のターゲットの`retryAttempts`は`EventInvokeConfig`を作らない）。
   関数に付けるときは、実行ロールの`:*`の許可を先に足すこと。

## Google/YouTube側で別途必要な準備

15章（YouTube OAuth審査）に記載のとおり、次はこのリポジトリの外側の
作業です。

1. Google Cloudプロジェクト作成・YouTube Data API有効化
2. OAuth同意画面の設定・OAuthクライアントの作成
3. OAuth 同意画面に `youtube.upload`（動画・サムネイルの投稿）と `youtube.readonly`（本人のチャンネル情報と投稿動画の所有・公開状態の確認）を登録し、それぞれの利用理由を添えて Google のアプリ確認審査を申請する。チャンネル情報の手動更新では読み取り権限のみを要求する。

審査完了前でも、テストユーザーとして自分のGoogleアカウントを登録すれば
動作確認は可能です。

## $0運用の内訳（実測ではなく設計上の見積もり）

| リソース              | Always Free枠               | このスタックでの使用量                                                                                                                                                                                                                                                                                                                                                   |
| --------------------- | --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| DynamoDB              | 25 GB・25 RCU・25 WCU       | 割り当ての合計は「作品広場の索引の作り直し」のどの段階でも25以下（段階0は23/23、段階9は25/25、段階10はテーブルの書きを15→9へ下げて25/19）。段階10はAlways Freeの書き6 WCU/秒を将来用に残す。ストレージは5章の見積もりで50万作品時約1GB                                                                                                                                                                |
| Lambda                | 月100万リクエスト＋40万GB秒 | APIリクエスト数・バッチ実行頻度に依存。毎分の2つ（予約公開・アカウント削除）で月約8.6万回。1日に使う人1,000人のモデルでは、API・表の変更の流れ・毎分の処理で月約120万回になり、無料枠を少し超える。毎時の統計の掃引（`niarim-stats-sweep`）は1時間に1回（月約720回）で、28日ごとの表の一巡を足しても1年後の表（約59万項目）で月約790回（「表の中身の手入れ」の見積もり） |
| EventBridge Scheduler | 低頻度実行はごく低コスト    | EventBridgeのルールの定期実行：毎分2つ・毎時1つ（統計の掃引）・毎日1つ（報酬広告の売上の取り込み。AdMobの報告の秘密を設定したときだけ）                                                                                                                                                                                                                                  |
| Lambda Function URL   | 追加費用なし                | -                                                                                                                                                                                                                                                                                                                                                                        |

将来的にAlways Free枠を超えた場合の対応は`29_動画投稿・ランキング機能
仕様.md` 11.2節の段階的引き上げ方針を参照してください。

## クリエイターミッションとコイン

- `GET /me/missions`（認証必須）: カタログ78件（アカウント共通27〔制作時間15・フォロワー12〕、作品ごと51〔投稿1・ブックマーク23・
  リポスト23・ランキング4〕）と本人の状態を返す。`?workId=動画ID`を付けると、本人の指定作品の達成も返す。数えるのはNIARIMの
  ブックマーク・リポスト・フォロワー・作品の公開状態だけで、YouTubeの再生回数・高評価・チャンネル登録は使わない。
- `POST /me/missions/claim`（認証必須）: `{"missionId":"followers_10"}`、作品ごとのミッションは
  `{"missionId":"work_bookmarks_10","workId":"YouTube動画ID"}`／`{"missionId":"bookmark_rank_1","workId":"YouTube動画ID"}`。
  アカウント共通は各段階を1回、作品ごとは同じ段階を**作品ごとに1回**。受け取ったときにカタログの額をウォレットへ重複なく
  付与する（以前の受け取りの流れで額を固定した段階が残っていれば、その額）。2回目の受け取りは`awardedCoins: 0`で何も足さない。
- 作品の数のミッション（`works_{作品数}_x_{ブックマーク数}`、`GET /me/missions/grid`、受け取りは同じ`/me/missions/claim`に
  `missionId`だけ）は別の表（`src/lib/workCountMissionGrid.ts`）。ホームの引き出しの印は`GET /me/missions/attention`。
- **フラグ（`cdk.json`）**：`creatorMissionClaimsEnabled`・`creatorMissionClaimsReviewApproved`（Lambdaの
  `CREATOR_MISSION_CLAIMS_ENABLED`・`CREATOR_MISSION_CLAIMS_REVIEW_APPROVED`）が両方`"true"`で、受け取りは有効。作品の数の
  ミッションはさらに`creatorGridPayoutsEnabled`・`creatorGridRewardsReviewApproved`、ランキングのミッションは
  `creatorRankingRewardsReviewApproved`（下の節）が要る。止めるときは「本番のフラグを入れる・戻す」の戻し方
  （先にLambdaの環境変数、次に`cdk.json`）。フラグが切れている間は、新しいコインを払わない。
- **制作時間のミッション（`edit_*`）は払わない**：端末が送る制作時間は創作の証拠にならないので、進み具合は常に
  「確かめられない」になり（`editTimeVerificationEnabled()`は`false`）、フラグに関係なく受け取りは
  `MISSION_VERIFICATION_PENDING`で断る。アプリはこの行を出さない。
- **運営が非表示にした作品（`moderationHidden`）は数えない**（`src/lib/missionWorks.ts`。公開のブックマーク・リポストの
  ルートと同じ決まり）：ブックマーク・リポスト・投稿・作品の数のミッションと引き出しの印に入れず、受け取りのトランザクションも
  非表示になった作品なら取り消す。非表示の間はほかの人がブックマーク・リポストできないので、非表示を戻すとその時点の数から
  数え、非表示の間の分をさかのぼって払うことはない。
- 既存の`USER#{id}/COIN_WALLET`にコインを保存。アカウント共通の履歴は`USER#{id}/MISSION_STATE_V1`のビットマスク1件、作品ごとは
  **報酬を得た作品だけ**`USER#{id}/MISSION_WORK#{workId}`を1件ずつ保存。新しいDynamoDBテーブル・GSIは使わない。アカウントの
  引き継ぎで保持する。額と段階の決まりは`docs/AI設計書/13B_クリエイターミッション・コイン報酬仕様.md`。

## ログインボーナスの後の2倍報酬の広告（2026-12-04）

所有者の依頼（2026-12-04「ログインボーナスでは〇オパール獲得しました。のようなポップアップ…ここから再生する広告限定で通常の
リワード広告の2倍もらえるようにしてほしいです」「2倍報酬のこのループは一日最大15回までできるようにしてください」）。

- 毎日のログインボーナスの受け取り（`POST /me/login-bonus/claim`の`kind: "daily"`）は、同じトランザクションで1回だけ使える
  番号（チケット）を書き、返事の`adDouble`で返す：`{ticket, rewardCoins, offerVersion, remaining, limit, expiresAtEpochMs}`。
  `rewardCoins`は、その人に今出す普通の報酬広告の額（地域の額を含む）のちょうど2倍。額はサーバーが決め、アプリは数を持たない。
  出すのはログインボーナスの受け取りと報酬広告の両方が有効なときだけ（新しいフラグは無い）。普通の報酬広告の1日の上限
  （`rewardedAdDailyLimit`。本番は無制限）を使い切っているときと、節目の受け取りでは出さない（`adDouble: null`）。
- `POST /me/login-bonus/ad-session`（本文`{ticket, rewardCoins, offerVersion}`）は、番号を新しい報酬広告のセッションに結び付ける。
  返事は`POST /me/rewards/ad-session`と同じ形で、`rewardCoins`は2倍の額。同じ番号でもう一度始めると結び付けが新しいセッションへ
  移るので、読み込めなかった・途中で閉じた広告は15回に数えず、番号もそのまま使える。断るとき：番号が使用済み・置き換わった・
  その日が終わった・その日に15回受け取った（409 `LOGIN_AD_DOUBLE_ENDED`）、額が今の額と違う（409
  `REWARDED_AD_OFFER_CHANGED`。今の2倍の額と版を`rewardCoins`・`offerVersion`で返す）、どちらかの受け取りが止まっている（403）、
  普通の報酬広告の1日の上限（403 `REWARDED_AD_DAILY_LIMIT`）。回数の上限は`purchases`。
- AdMobのSSVは、普通の報酬広告と同じ確かめ（署名・`reward_amount`と広告ユニットの基本の額の比べ・セッション・受領・地域・
  1日の上限）を全部通す。そのうえで、番号がまだその日の今の番号で、このセッションに結び付き、その日の数が15未満のときだけ、
  同じトランザクションで基本の額の2倍を入れる：受領に`bonusMultiplier: 2`、履歴に`source: "rewarded-ad-double"`、その日の数を
  1つ増やす（条件`granted = 前の数 AND granted < 15`）、まだ15未満なら次の番号を書く。条件に合わないとき（次の日の受け取りの
  後に届いた、別のセッションへ結び付け直された）は、普通の報酬広告として1回だけ払う。2倍の広告も普通の報酬広告の1日の上限に
  数える。同じ通知の再送は受領で見分け、二度は払わない。
- `GET /me/rewards/ad-status`は、2倍の広告のセッションなら`creditedCoins`（入れた額）・`doubled`・`adDouble`（次の番号と額。
  15回に達した・その日が終わった・受け取りが止まったときは`null`）も返す。普通の報酬広告の返事は今までどおり。
- 記録は1アカウント1行（`USER#{id}`/`LOGIN_AD_DOUBLE`、`itemType: "LOGIN_AD_DOUBLE_V1"`：番号・日本時間の日・その日の数・
  期限）。期限は日本時間の翌日0時、`ttl`はその2日後。新しいテーブル・GSI・Lambdaは無い。増える読み書き：毎日の受け取りで
  トランザクションの書き1行、2倍の広告を始めるときに読み1回（強整合性）とトランザクションの書き2行（普通の広告は1行）、SSVで
  読み1回とトランザクションの書き1行。アカウント削除はその人の行と一緒にこの行を消し、受領の`bonusMultiplier`も外す。
- テスト：`test/login-ad-double.test.ts`、`test/login-ad-double-dynamodb-local.test.ts`（`NIARIM_DYNAMODB_LOCAL_TESTS=1`。
  15回・16回目の拒否・使わなかったセッション・再送・次の日）、`plaza-e2e-erasure-dynamodb-local.test.ts`。

## 作品広場の横画面・縦画面（`side`）とランキングの順位（`rankingPlace`、2026-12-04）

作品広場は横画面の作品と縦画面の作品（`isShort`）に分かれている（所有者の判断、2026-12-01）。所有者の判断
（2026-12-04「サイトも縦・横で分ける」）で、サイトもアプリと同じ分け方・同じ順位で出せるようにAPIに足した。

- **`side`**：`GET /ranking/{period}`・`GET /works/latest`に`side=landscape`（横画面）か`side=portrait`
  （縦画面）を付けると、その側の作品だけを返す。省くと今までどおり両方。それ以外の値は400
  `INVALID_PLAZA_SIDE`。ランキングの返事には`side`も入る。新着のカーソルは側ごと（別の側のカーソルは400）。
  新着は索引の写しと読み直した作品の両方で側を確かめる（向きを変えたばかりの作品を前の側に出さない）。
- **`rankingPlace`**：ランキングの各作品に付く番号。公開されている上位50件（ランキングのミッションと同じ
  `src/lib/rankingReads.ts`の`readRankingTop`）を横画面と縦画面で別々に数え、スコア（期間のブックマーク数、
  累計はブックマーク数）が同じ作品は同じ（良い方の）番号（`src/lib/rankingMissions.ts`の`sidePlaces`）。
  閉じた期間の確定が記録する順位と同じ数になる（`test/plaza-ranking-sides-dynamodb-local.test.ts`）。
  `side`を付けても付けなくても、ページを送っても、小さい順（`ascending=true`）でも同じ番号。
- **ブロック**：ブロックしても上位50件の枠・番号・ページは誰にも同じ（作品ミュートと同じく詰めない。所有者の
  依頼、2026-12-04「作者をブロックした時も作品ミュートみたいな感じでランキングは詰めずに専用表示するようにして
  一時表示などの選択もできるようにしてくださいね」）。見る人がブロックした投稿者の作品は中身ごと返し、
  `authorBlockedByViewer: true`を付ける（アプリは同じ枠に順位の印と「ブロックしたユーザーの作品です」の代わりの
  カードを出し、押すと「一時的に表示する」「ブロックを解除」を選べる）。
  見る人をブロックした投稿者の作品は、枠の番号（`ranking-hidden-<位置>`）・`rankingPlace`・`isShort`だけの
  中身の無い枠（`isUnavailable: true`）にする（`src/api/routes/_publicWork.ts`の`toHiddenRankingSlot`）。
  `GET /ranking/visibility`も同じ決まりで、前者は見える・`authorBlockedByViewer`の一覧に入り、後者は見えない。
  新着・検索・投稿者のページ・作品の詳細などほかの道は今までどおりどちら向きのブロックも出さない（404・403）。
- **見るだけで開く**（所有者の判断、2026-12-04「見るだけ開ける（おすすめ）」）：アプリは一時的に表示した作品を
  見るだけの詳細で開き、`?blockedAuthor=view`を付けて`GET /works/{id}/metadata`・`/playback-status`・
  `/youtube-comments`を読む。見る人が投稿者をブロックし、投稿者は見る人をブロックしていないときだけ、
  ふだんと同じ答えに`authorBlockedByViewer: true`を付けて返す（`src/api/routes/blocks.ts`の`blockedReadAccess`。
  コメントの共有のキャッシュには印を残さない）。印の無い読み、ほかの値の印、投稿者にブロックされた人には
  今までどおり404・`{"status":"unavailable"}`。書き込み（ブックマーク・リポスト・フォロー・タグ）は
  印があっても今までどおり断る。通報はブロックを見ない（`test/blocked-author-read-only.test.ts`・
  `plaza-e2e-social`のS5）。
- **容量**：GSI・容量は増やしていない。`side`を付けたページは、その側の作品が足りるまで上位50件を10件以上
  ずつ読む（GSI2のクエリ。上位50件より先は読まない）。DynamoDB Localで測った縦画面の9件のページ（作品6件）：
  表6 RCU・GSI2 0.5 RCU。`side`の無いページの読む量は変わらない。

## ランキングのミッション（閉じた期間のブックマークランキングで判定、2026-12-04）

所有者の判断（2026-12-04「２は案A：今の期間別のブックマーク数で判定するように作り直して、ミッションを出して」）。

- **判定**：作品ごとのミッション`bookmark_rank_50`・`_10`・`_3`・`_1`は、日本時間で区切ったデイリー・週間（ISOの週、
  月曜から）・月間・年間のブックマークランキングが**閉じたとき**の順位で決まる。累計のランキングと、期間の途中の
  順位は使わない（`src/lib/rankingMissions.ts`）。
- **順位**：ランキングのページと同じ上位50件（`src/lib/rankingReads.ts`の`periodRankingEntries`。非公開・YouTubeで
  全体公開でない・通報で隠した作品は入らない）を、横画面と縦画面で別々に数える（アプリのランキングの番号と同じ）。
  その期間のブックマークの数が同じ作品は同じ（良い方の）順位。
  ランキングのページの各作品の`rankingPlace`は、この順位と同じ数え方の番号（下の「作品広場の横画面・縦画面」）。
- **件数の下限**：その期間に付いたブックマークが、50位以内は5件・10位以内は15件・3位以内は30件・1位は50件以上
  （`RANKING_MIN_BOOKMARKS`）。報酬は35・80・130・205（`missionCatalog.ts`）。
- **確定**：期間が終わって10分（`RANKING_SETTLEMENT_GRACE_MS`。ブックマークを期間に数える時計のずれより長い）たつと、
  前からある毎分の関数`niarim-scheduled-release`（`src/batch/minuteJobs.ts`→`src/batch/rankingSettlement.ts`）が、
  1分に1つの期間ずつ確定する。作品の持ち主の`USER#{id}/MISSION_WORK#{workId}`に、届いた段階（ビット13〜16）と
  その期間・順位・期間のブックマーク数を書く。進み具合は1件（`BATCHSTATE#RANKING_SETTLEMENT`/`META`、版の番号つきで
  置き換える）。同じ期間を2回確定しても（毎分の処理が重なる・失敗の後のやり直し）、結果は1回分だけ残る。
  削除中・削除済みのアカウントには書かない。
- **初めて動いたとき**：その時点で閉じていた期間は確定しない。デプロイの後に閉じる期間から確定する（デイリーは
  デプロイの次の日本時間0時10分から）。デプロイの前に付いたブックマークも、まだ閉じていない期間の分は数える。
- **止まっていた時**：毎分の処理が抜けた分は、古い期間から1分に1つずつ取り戻す。期間別のスコアはTTL（日3日・週14日・
  月62日・年400日、`PERIOD_SCORE_TTL_DAYS`）で消えるので、期間の始まり＋TTL−6時間を過ぎた期間は確定せずに飛ばす
  （ログ`Ranking settlement skipped an expired window`、状態の`skipped`に最新20件）。毎分の関数が約2.75日止まると
  デイリーの期間を落とす。
- **受け取り**：`POST /me/missions/claim`の`{"missionId":"bookmark_rank_10","workId":"YouTube動画ID"}`。確定で
  記録した段階だけを、作品がランキングに出ている間（作品広場で公開中・YouTubeで全体公開・隠されていない）に、
  作品・段階ごとに1回だけ払う。同時に何回送っても付与は1回（`test/plaza-ranking-missions-dynamodb-local.test.ts`）。
  いつ受け取っても額は同じ。
- **フラグ**：`CREATOR_MISSION_CLAIMS_ENABLED`・`CREATOR_MISSION_CLAIMS_REVIEW_APPROVED`・
  `CREATOR_RANKING_REWARDS_REVIEW_APPROVED`（`cdk.json`の`creatorRankingRewardsReviewApproved`）が3つとも`"true"`の
  ときだけ払う（`rankingRewardsEnabled()`）。最後の1つが`"false"`の間は、`GET /me/missions`のランキングの行と
  `GET /me/missions/work-achievements`のランキングの項目が`rewardEnabled: false`、`GET /me/missions/attention`は
  ランキングを知らせず、`POST /me/missions/claim`はDynamoDBを読む前に403（`RANKING_REWARD_REVIEW_PENDING`）。
  確定は止めないので、後で`"true"`にすると、それまでに記録した順位も受け取れる。アプリは`rewardEnabled`が`true`でない
  ランキングの行を出さない。
- **容量・費用**：新しいLambda・表・GSI・IAM・SSMは無い（`niarim-scheduled-release`は前から表を読み書きできる。
  128MB・60秒のまま）。DynamoDB Localで測った1分の処理：何も無い1分は読み取り1・書き込み0、デイリーを1つ確定する
  1分は読み取り8・書き込み9＋GSI2の読み取り0.5、6期間を取り戻す間は1分あたり最大で読み取り19・書き込み8、同じ作品への
  6件同時の受け取りは合わせて読み取り24・書き込み2（ほかは条件で断られる）。Always Freeの割り当て（`lib/plazaIndexLayout.ts`）は
  変わらない（「作品広場の索引の作り直し」の後はGSI2の読み取りが`GSI2Lean`になり、1期間の上位50件で1 RCU未満）。

### 本番へ入れる手順（所有者・所有者のAIが上から順に行う。AWSの操作が要る）

1. **アプリ**：このミッションの表示が入ったアプリ（2026-12-04以降の`dev_branch`のビルド）を先に入れる。前の版の
   アプリ（所有者のテスト端末）は、フラグを入れるとランキングの行を前の決まりの説明（上位の割合・48時間）で出す。
2. **デプロイ**：「リリース前の本番手順」の2のとおりBackend CIでデプロイする。この変更は`cdk.json`の
   `creatorRankingRewardsReviewApproved`を`"true"`にし、同じコミットで`deploy-activations.json`の`activate`に
   `CREATOR_RANKING_REWARDS_REVIEW_APPROVED`を書いてある。**デプロイはこの一覧に頼る**：デプロイの前の確かめ
   （`scripts/assert-live-coin-config.mjs`）は本番のオフ（`"false"`か無い）から`cdk.json`のオンへの違いを一覧にある
   ときだけ通し、ログに`ACTIVATING (off -> on, listed in deploy-activations.json): CREATOR_RANKING_REWARDS_REVIEW_APPROVED`と
   出す。一覧から消すと`BLOCKED: CDK would overwrite current production coin/reward settings`で止まる（本番の環境変数を
   写した入力で手元で確かめた）。IAM・CDKの実行ロールに足す権限は無い（新しい`functionName`は無い）。
3. **デプロイの後の確かめ（読み取りだけ）**：
   - 所有者のテスト用のアカウントで`GET /me/missions`のランキングの4行が`rewardEnabled: true`。
   - CloudWatch Logsの`niarim-scheduled-release`に`Ranking settlement step failed`が出ていない。最初の1分で
     DynamoDBの`BATCHSTATE#RANKING_SETTLEMENT`/`META`ができ、`settled`に4つの期間の最後に閉じた期間が入る。
   - 次の日本時間0時10分（UTCの15時10分）ごろ`Ranking window settled {"period":"daily",…}`が出る。上位に入った作品が
     あれば、持ち主の`MISSION_WORK#{workId}`に`rankAchievements`が書かれ、アプリのミッションの画面に「達成した順位」が出る。
   - 成功した後、`deploy-activations.json`から名前を外すのは任意（残っていても`NOTE: … already on`と出るだけ）。
4. **戻すとき**：
   1. AWSのLambdaのコンソールで`niarim-api`の環境変数`CREATOR_RANKING_REWARDS_REVIEW_APPROVED`を`false`にする
      （すぐ効く：受け取りは403、アプリの行は出なくなる）。
   2. `cdk.json`の`creatorRankingRewardsReviewApproved`を`"false"`に戻し、`deploy-activations.json`から名前を外して
      コミットする（「本番のフラグを入れる・戻す」）。確定は続けて順位を記録するので、もう一度`"true"`にすれば払える。
   3. 確定の処理そのものを止めるときは、そのコミットを`git revert`してデプロイする。記録した順位と
      `BATCHSTATE#RANKING_SETTLEMENT`は残ってよい（払わない）。もう一度入れると、状態の続きから取り戻す
      （スコアが消えた期間は飛ばす）。払ったオパールは戻らない。

## ランキングに入った知らせ（アプリ内のお知らせとプッシュ通知、2026-12-04）

所有者の判断（2026-12-04「アプリ内のお知らせとプッシュ通知 (Recommended)」）。上の確定が作品の順位を記録するとき、
その作品の持ち主に「作品が週間ランキングの10位に入りました」のような知らせを、作品広場のお知らせとプッシュ通知で出す。

- **対象**：確定が記録する作品だけ（上位50件のうち、横画面・縦画面それぞれの順位で、その期間のブックマークが下限
  〔50位以内は5件〕以上の作品）。報酬のフラグ（`creatorRankingRewardsReviewApproved`）とは関係なく出す（順位の知らせで、
  報酬の知らせではない）。削除中・削除済みのアカウントには書かない。
- **1つの作品の1つの期間に1回**：`src/lib/rankingNotices.ts`の`storeRankingNotice`が、持ち主の行
  `USER#{id}/MISSION_ACTIVITY#{期間の終わりの時刻}#ranking_{period}_{windowId}_{workId}`（`itemType`
  `COMMUNITY_ACTIVITY_V1`、`kind` `rankingPlaced`、`rankPeriod`・`rankWindowId`・`rankPlace`・`rankSide`、
  `ttl`は書いた時刻から30日）を、無いときだけ書く（アカウントの行の確かめと同じトランザクション）。同じ期間を
  確定し直しても（重なった毎分の処理・失敗の後のやり直し）何も足さず、プッシュも送らない。
- **プッシュ**：期間が終わってから1日以内に確定したときだけ`pushPending`を付ける。表のストリームがAPIの関数へ渡し、
  前からある`communityNotifications.ts`の`deliver`が、作品がまだ公開されていれば1回だけ（`pushPending`の条件つきの
  取り消し）FCMのデータのメッセージを送る（`type: "rankingPlaced"`・`rankPeriod`・`rankPlace`・`rankSide`・
  `targetRoute: /community/work/{workId}`）。止まっていた後に取り戻した古い期間はアプリのお知らせにだけ出す
  （古い順位の通知を一度にたくさん送らない）。毎分の処理の関数はプッシュの送り方を読み込まない（束の大きさは
  約31KBのまま）。
- **端末**：文は端末が7言語で作る（Androidは`CommunityNotices.kt`の`rankingPlaced`、アプリは
  `communityNoticeRankingPlaced`）。アプリの「作品広場の通知」の「ランキング」（`push_notice_ranking`）と、
  通知全体のスイッチを切った端末には出さない。この種類を知らない前のアプリには送らない（`deviceHandledNotices`の
  端末だけ。前のアプリの端末は知らない種類を捨てる）。
- **容量・費用**：新しいLambda・表・GSI・IAM・SSMは無い。DynamoDB Localで測った量
  （`test/plaza-ranking-notices-dynamodb-local.test.ts`）：知らせ1つの書き込みは2（トランザクションの書き込みは
  1KBごとに2。本番の計算でアカウントの確かめも数えると最大4）、プッシュ1つはAPIの関数で読み取り約2・書き込み1
  （作品の読み直しと端末の一覧、送る前の取り消し）。4作品が入ったデイリーを確定した1分は読み取り7・書き込み17
  （順位の記録を含む）＋GSI2の読み取り0.5、その4件の配信は合わせて読み取り8.5・書き込み4。確定し直しは書き込み0。
  1つの期間で多くて100作品（横・縦50件ずつ）なので、その1分の書き込みは多くて約400〜600。表の割り当て（15）を
  超える分はDynamoDBのバースト（使わなかった5分ぶん）で受け、断られた書き込みは次の1分に同じ期間をやり直す
  （書いた知らせは足さない）。Always Free（`CAPACITY_PLAN`）は変わらない。
- **本番へ入れる手順**：Backend CIでデプロイするだけ（フラグ・権限の追加は無い）。この種類を表示できるアプリ
  （2026-12-04以降の`dev_branch`のビルド）を先に入れておくと、最初の確定から通知が出る。デプロイの後、
  日本時間0時10分ごろの`Ranking window settled`のログの`notifiedWorks`が、知らせを書いた作品の数。
- **戻すとき**：そのコミットを`git revert`してデプロイする。書いた知らせは30日で消える。

## オパールのクーポン・プレゼント（運営が配る）

運営がオパールを配る仕組み。どちらもサーバーだけが付与し、アプリは金額を送らない。
付与は1つのDynamoDBトランザクション（定義の条件の確認・アカウントごとの受け取りの印・
`USER#{id}/COIN_WALLET`の加算・`COIN_HISTORY`）で、印があるので再送・同時の押下でも二重に
付与しない。GSIと容量は増やしていない（定義は固定のパーティション、印はアカウントの
パーティションにあり、アカウントの削除で一緒に消える）。

- **クーポン**（`pk=OPAL_COUPON`, `sk=CODE#<コード>`）：SNS等で配るコードをアプリで入力する。
  コードは全角を半角に・大文字に・空白とハイフンを除いて比べる（`normalizeCouponCode`）。
  コードを指定しなければ、紛らわしい字（0/O・1/I/L）を除いた12文字を作る（表示は`ABCD-EFGH-JKMN`）。
  有効期間（`validFrom`〜`validUntil`、366日以内）、配布数の上限（`maxRedemptions`、任意）、
  1アカウント1回（`USER#{id}/OPAL_COUPON_REDEEMED#<コード>`）、対象（`eligibility`）、止める
  （`active`）、運営のメモ（`note`）。同じ`requestId`の再送は最初の結果を返し、別の`requestId`は
  `COUPON_ALREADY_REDEEMED`。入力は1アカウント1時間に10回まで（`COUPON_RATE_LIMITED`、
  `USER#{id}/OPAL_COUPON_ATTEMPTS#H<時>`、TTLで消える）。
- **プレゼント**（`pk=OPAL_PRESENT`, `sk=PRESENT#<id>`）：アプリの「プレゼントボックス」に届く。
  題・本文（運営が書いたまま。`translations`で言語ごとの題・本文も渡せる）、オパール、表示の開始
  （`visibleFrom`）、受け取りの期限（`claimUntil`、過ぎたら一覧に出ず受け取れない）、対象
  （`eligibility`。`accountIds`で最大100アカウントを指定できる）、1アカウント1回
  （`USER#{id}/OPAL_PRESENT_CLAIM#<id>`）。アプリの一覧は`OPAL_PRESENT/ACTIVE`の小さな一覧
  （期限前で止めていないプレゼントのid・期間・対象だけ、最大20件）を1回読み、対象のプレゼントと
  受け取りの印をBatchGetで読む（作る・止めるときに一覧を版の条件つきで書き直す）。
- **新しいアカウントかどうか**は、サーバーがアカウントを作った時刻（`USER#{id}/META`の`createdAt`＝
  最初に認証つきで呼んだとき）で決める。`eligibility`は次の組み合わせ（すべて任意、ANDで効く）：
  `newAccountWithinDays`（受け取る時点で作ってからN日以内、1〜365）・`accountCreatedFrom`（この時刻
  以降に作ったアカウント）・`accountCreatedUntil`（この時刻までに作ったアカウント。お詫び向け）・
  `accountIds`（プレゼントだけ）。
- 履歴（`/me/rewards/history`）の`source`は`coupon`・`present`、ウォレットの集計は`giftEarnedCoins`。

### アプリの側

「オパール・特典」の画面の残高の欄（貯める・特典交換のタブ）に、クーポンコードの入力とプレゼントボックス
（受け取っていない数の印）がある。作品広場の「自分の投稿」からGoogleアカウントでログインした直後、作ってから1時間以内のアカウントには
1度だけクーポンコードの入力を案内する（端末に`opal.couponOffer.v1.<NIARIM User ID>`を保存）。

### 運営の操作（管理API）

管理ページと同じ認証（GoogleのIDトークン＋`/niarim/moderation/admin-emails`）・CORS。日時はタイムゾーン
付きのISO 8601（`2026-12-01T00:00:00+09:00`）かエポックミリ秒。

| メソッド | パス                                     | 本文（JSON）                                                                                                                      | 返すもの                                        |
| -------- | ---------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------- |
| GET      | `/admin/gifts/coupons?limit=&cursor=`    | -                                                                                                                                 | `{coupons: [Coupon], nextCursor}`               |
| POST     | `/admin/gifts/coupons`                   | `{code?, coins, validFrom?, validUntil, maxRedemptions?, eligibility?, note?}`                                                    | `{ok, coupon: Coupon}`                          |
| POST     | `/admin/gifts/coupons/{code}/deactivate` | -                                                                                                                                 | `{ok, coupon}`                                  |
| GET      | `/admin/gifts/presents?limit=&cursor=`   | -                                                                                                                                 | `{presents: [Present], nextCursor}`（新しい順） |
| POST     | `/admin/gifts/presents`                  | `{coins, title, body?, translations?: {ja/en/es/fr/ko/zh/zh_Hant: {title, body}}, visibleFrom?, claimUntil, eligibility?, note?}` | `{ok, present: Present}`                        |
| POST     | `/admin/gifts/presents/{id}/deactivate`  | -                                                                                                                                 | `{ok, present}`                                 |

`Coupon`は`{code, displayCode, coins, active, validFrom, validUntil, maxRedemptions, redeemedCount,
eligibility, note, createdAt, createdBy, deactivatedAt, deactivatedBy}`、`Present`は`{id, coins, title, body,
translations, active, visibleFrom, claimUntil, eligibility, note, …}`。`coins`は1〜1,000,000。
誤りは`GIFT_INVALID_COINS`・`GIFT_INVALID_TIME`・`GIFT_INVALID_WINDOW`・`GIFT_INVALID_ELIGIBILITY`・
`GIFT_INVALID_TEXT`・`GIFT_INVALID_LIMIT`・`COUPON_INVALID_CODE`・`COUPON_CODE_TAKEN`・
`PRESENT_LIMIT_REACHED`（同時に20件まで）。例：

```sh
# 登録して7日以内のアカウント向け、先着1000人、500オパール
curl -X POST "$API/admin/gifts/coupons" -H "Authorization: Bearer $ID_TOKEN" -H 'content-type: application/json' \
  -d '{"code":"WELCOME2027","coins":500,"validUntil":"2027-01-31T23:59:59+09:00","maxRedemptions":1000,"eligibility":{"newAccountWithinDays":7},"note":"X告知"}'
# 12月1日までに作ったアカウントへのお詫び、12月15日まで
curl -X POST "$API/admin/gifts/presents" -H "Authorization: Bearer $ID_TOKEN" -H 'content-type: application/json' \
  -d '{"coins":300,"title":"メンテナンスのお詫び","body":"ご不便をおかけしました。","claimUntil":"2026-12-15T23:59:59+09:00","eligibility":{"accountCreatedUntil":"2026-12-01T00:00:00+09:00"}}'
```

利用者からの答えの`code`：`COUPON_NOT_FOUND`(404)・`COUPON_ENDED`・`COUPON_EXPIRED`・`COUPON_NOT_YET_VALID`・
`COUPON_LIMIT_REACHED`・`COUPON_ALREADY_REDEEMED`（409）・`COUPON_NEW_ACCOUNTS_ONLY`・`COUPON_NOT_ELIGIBLE`（403）・
`COUPON_RATE_LIMITED`(429)・`COUPON_INVALID_CODE`(400)、`PRESENT_NOT_FOUND`(404)・`PRESENT_EXPIRED`・
`PRESENT_ENDED`（409）。アカウントを削除して作り直すと別のアカウントになるので、新しいアカウント向けの
クーポンはもう一度使える（削除で残高も消える）。

## オパールの権利の重なり（2026-12-01）

権利が重なったときは、覆われている間の残りを後ろへ移す（`src/lib/entitlementSchedule.ts`。決まりの全文は
`docs/AI設計書/13A_リワード広告・コイン期間限定解放仕様.md`の3章「実装」）。

- 覆う関係：オパールのプレミアム ⊃ 個別の特典、全広告なし ⊃ 4つの場所の広告なし、Google Playのプレミアム ⊃ オパールの全部。
- 交換（`POST /me/rewards/redeem`）は1つのトランザクションで、買った権利・後ろへ移す権利（期限が読んだ値のままのときだけ）・
  覆う権利（読んだ値のまま）・ウォレット・受領・履歴を書く。要求の`utcOffsetMinutes`（-720〜840、無ければ0）で月を数える。
- `POST /me/premium/play/verify`は、前に覆った所（`playShiftedUntilEpochMs`）から今の期間の終わりまでの分だけオパールの
  権利を移す。応答の`serverTimeEpochMs`（アプリは確かめの期限をこの時刻から測る）と`autoRenewing`（解約済みならfalse）。
- 権利の行の`activeSinceEpochMs`（今の期間の始まり）を`GET /me/rewards/state`が返す。
- DynamoDB Localのtest：`test/coin-redemption-dynamodb-local.test.ts`・`test/play-shift-dynamodb-local.test.ts`
  （CIは`coin-redemption-dynamodb-local.yml`）。

## ストア購入プレミアムの記録リース（クロスプラットフォーム）

Play（Android）とMicrosoft Store（Windows）の定期購入はアカウントに記録され、
`GET /me/premium`とサーバー側の会員種別を通してどちらのプラットフォームでも
プレミアムになる。買った側のアプリは動いている間15分ごとの検証で記録を更新し、
返金・取消が分かればその場で記録を消す。もう一方のプラットフォームは購入トークン／
Store IDキーを保存していないためストアへ問い直せず、記録を信じるしかない。
そのため記録がプレミアムとして効くのは、最後のストア検証
（`*PremiumCheckedAtMs`）から7日間まで（支払い済み期間の終わりが上限。
`src/lib/premiumLease.ts`）。返金後に買った側のアプリを開かなくても、他方では
最大7日でプレミアムが切れる。買った側のアプリを開けば検証でリースは延びる
（逆に、買った側を7日以上開かないと他方では一時的に切れ、開き直せば戻る）。

## Firebase Cloud Messaging（AWSからの鍵なし送信）

FCMはFirestoreとは無関係です。Flutter端末がFCMトークンを取得し、認証済み
`PUT /users/{id}/push-token` でDynamoDBに保存します。ミッション達成時の
永続通知と、投稿・公開（予約公開を含む）の通知をFCM HTTP v1で本人に送ります。
投稿・公開とミッションの通知はDynamoDB Streamsで処理します。通知条件と実機確認は [FCM運用手順](../docs/FCM_プッシュ通知_導入・実機確認.md) を参照してください。

AWS Lambdaでは長期秘密鍵を発行しません。Google Cloud
`niarim-513201` の WIF `niarim-aws-fcm/niarim-aws-lambda` を使用し、
`niarim-fcm-sender` を権限借用します。CDKの環境変数
`FCM_PROJECT_ID` / `FCM_WIF_AUDIENCE` / `FCM_SENDER_SERVICE_ACCOUNT`
には公開可能な識別子だけを設定します。GCPのWorkload Identity User権限と
`roles/firebasecloudmessaging.admin` はGoogle Cloud管理画面で設定が必要です。
AWSロール名が変更されると、WIFプロバイダの属性条件も更新が必要です。

これはAWSのLambda実行環境での認証と、Android端末のバックグラウンド受信を
含めた統合テストが必要な実装です。プッシュが送れなくてもDynamoDBの
通知履歴は保存されます。サービスアカウントのJSON秘密鍵をGitHub Secretsや
CDK contextへ登録しないでください。

### ストリーム処理の失敗を確認・再処理する

API・予約公開・広告収益集計のLambdaは、既存のCloudWatchロググループに30日の保持期間を適用します。

通知ストリームで最大4回の再試行または15分の最大経過時間に達したレコードは、
CloudFormation出力 `NotificationStreamFailureBucket` に示すS3バケットへ保存されます。
`aws/lambda/` 配下のJSONには失敗理由と元のDynamoDBイベントが含まれます。
バケットは非公開で、保存から7日を過ぎたオブジェクトはS3のライフサイクルで削除されます。
レコードには利用者の情報が含まれるため、確認時はアクセス権限のある運用環境で扱います。

1. JSONの `requestContext` と `payload` を確認し、CloudWatchの関数ログと照合します。
2. 原因を解消した後、対象レコードを再処理できる場合は `payload` のJSON文字列を展開し、元の `Records` を持つイベントとして対象のLambdaを同期呼び出しします。関数エラーがなく、レスポンスの `batchItemFailures` が空であることを確認します。
3. FCM送信が既に試行された通知は、重複防止のため同じレコードを再処理しても再送されません。通知履歴と送信状況を確認し、再処理の結果を記録します。

### 作品広場の通報対応

通報は作品またはアカウントを対象とし、ログインした利用者から `POST /reports` で受け付ける。通報理由の先頭（前後の空白を除く）に `[CSAE]` がある場合、`category: "child_safety"` を保存し、管理画面のカードに「児童安全・優先」ラベルを出す。通常の自由記述理由や、文中に「児童安全」とだけ書かれた場合は自動分類しない。
通報の内容は公開APIからは取り出せない。運営はブラウザーの管理ページ（Webサイトのリポジトリで作る
`https://niarim.miranima-studio.com/admin/`）から、下の管理APIで確認・対応する。
仕組みはすべて既存のテーブルとキー（通報は `WORK#{id}` / `USER#{id}` の下、状態の一覧はGSI7）の上にあり、
GSI・テーブルは増やしていない（`lib/plazaIndexLayout.ts`の割り当ては変わらない）。

#### 自動の一時非掲載・投稿の停止

- **一時非掲載**：1つの作品に、未対応（pending・reviewing）の通報をした**別々のアカウントが3人**に達すると、
  確認が終わるまで作品を非掲載にする（`moderationHidden: true` と `moderationAutoHidden: true`）。
  Museの判定（下の「Museでの判定」）が「重大（critical）」のときも同じく一時非掲載にする（`moderationAutoHiddenReason: "ai"`）。
  非掲載は既存の `moderationHidden` なので、公開の一覧・検索・ランキング・詳細・通報の対象からは今までどおり外れる。
- **「対応不要（dismiss）」**にすると、その作品の未対応の通報をすべて完了にし、自動で隠した作品は掲載に戻す
  （運営が自分で非掲載にした作品は戻さない）。
- **「非掲載（hide）」**にすると、作品を非掲載のままにし、投稿者に**違反1回（strike）**を数える
  （同じ作品で2回は数えない）。違反が**3回**になると、その投稿者の作品広場への投稿を自動で停止する
  （ユーザーの `postingSuspended: true`、`postingSuspendedBy: "auto"`）。
- 停止中のアカウントは `POST /works`（新しい投稿）と `PATCH /works/{id}` で非公開→公開に戻す操作が
  **403・`code: "POSTING_SUSPENDED"`** になる（アプリは7言語で、異議はお問い合わせフォームかメールで、と出す）。
  非公開にする・メタデータを直すことはできる。
- 異議（お問い合わせフォーム・メール）を認めたときは、管理APIの `unhide`（作品を戻し、その作品の違反を取り消す。
  自動の停止は違反が3回未満に戻れば一緒に解除）や `unsuspend`（手動で解除、`resetStrikes` で違反の回数も0に）を使う。

数値は `cdk.json` の `context`（または `cdk deploy -c 名前=値`）で変え、デプロイし直すと反映される。0にするとその仕組みを止める。

| context名                          | 既定 | 意味                                                     |
| ---------------------------------- | ---- | -------------------------------------------------------- |
| `moderationReportHideThreshold`    | `3`  | 一時非掲載にする、未対応の通報をした別々のアカウントの数 |
| `moderationStrikeSuspendThreshold` | `3`  | 投稿を自動で停止する違反の回数                           |
| `moderationMailDailyCap`           | `30` | 通報のお知らせメールの1日（日本時間）の上限              |

#### お知らせメール（通報の後で動く）

通報が保存されると、テーブルのDynamoDB Streamsの2つ目の読み手 `niarim-moderation-worker`
（`src/batch/moderationWorker.ts`、通報の追加だけを受け取る）が、通報者の数の確認とメールを行う。
`POST /reports` はこれを待たず、メールが失敗しても通報は失敗しない。Streamsは1つずつ順に処理されるので、
通報が集中してもアカウントの小さな同時実行枠（10）をAPIから奪わない。このワーカーはAIを呼ばない。

- **メール**：`support@miranima-studio.com` へ、件名の先頭が **`[NIARIM通報]`** のメールを送る
  （Resendを使い、差出人は `NIARIM <support@miranima-studio.com>`）。メールソフトでこの件名で振り分けられる。
  本文は日本語で、理由・作品名・YouTubeのリンク・通報した人数・状態・管理ページのURL。
  通報者のIDは書かない。**同じ作品（アカウント）について1時間に1通**、**1日30通まで**。上限を越えたら
  その日に1度だけ「`[NIARIM通報]多数の通報があります`」を送り、以降はメールせずに通報だけ保存する。
- **児童安全の優先メール**：理由の先頭に `[CSAE]` がある通報は件名が `[NIARIM通報][児童安全・優先]` となり、通常通報とは別の対象別1時間枠と日次カウンターを使う。通常通報の30通/日枠は消費せず、児童安全通知は**1対象1時間に1通・1日100通（日本時間）**。専用上限に達した場合は、その日に1度だけ `[NIARIM通報][児童安全・優先]優先通知の上限に達しました` を送る。上限超過後も通報自体は保存されるため、通知を受けた担当者は管理画面の未対応キュー全体を確認する。
  このメールはDynamoDB Streamsから非同期に送られる。24時間監視・即時到達・対応時間を保証する仕組みではない。
  Resendは既存のWebサイトのアカウントを使う。

#### Museでの判定（APIキーなし）

AI事業者のAPIキーは使わない（所有者の判断、2026-11-25。2026-12-03にClaudeからMuseへ切り替え）。
通報の判定は、所有者がMuseとのチャットで行う。判定は同じ決まり（`src/lib/moderationAi.ts` の
`TRIAGE_GUIDELINES`）・同じ形の `aiTriage` を通報に保存し、`source` で出どころを見分ける
（`subscription`＝判定ボット、`chat`＝チャットから貼り付け）。

- **自動の下見（判定ボット）**：決まった時刻に動くClaude Codeのセッションは廃止した。Museには
  プログラムから呼び出す口も、製品としての定例セッションもないため、自動の下見の代わりは現在ない。
  `/triage-bot/...` のAPIと判定用のトークンは残してあるが、何も動かしていない。所有者自身の定例の
  MuseタスクでこのAPIを呼ぶことはできるが、それは製品の仕組みではなく、ここでは設定していない。
  トークンは管理ページで作る（`nrtb_` で始まる。**作ったときに1度だけ表示**され、保存されるのは
  SHA-256のハッシュだけ）。作り直すと前のトークンは使えなくなり、取り消しもできる（ほかのLambdaの
  コンテナは最長30秒前の設定を覚えている）。最後に使った時刻（10分ごと）は管理ページに出る。
- **チャットで判定（ボタン）**：管理ページの `GET /admin/triage/prompt` が、決まり・通報・答えの形を1つにまとめた
  文を作る。Museとのチャットに貼り、返ってきた ` ```json ` のコードブロックを `POST /admin/triage/results` で
  貼り戻す（1件ずつ反映し、失敗した通報だけ理由のコードを返す）。

判定ボットができるのは、**未対応（pending・reviewing）で、まだ判定の無い通報を
読むことと、参考の判定を書くことだけ**。通報者・投稿者のNIARIMのIDは渡さない（渡すのは理由・作品の公開情報・
チャンネル名・通報した人数）。判定は参考で、決めるのは運営。ただし作品への判定が **重大（critical）** のときは、
確認が終わるまで一時非掲載にする（`moderationAutoHiddenReason: "ai"`。すでに非掲載の作品は
そのまま）。対応済みの通報・判定済みの通報には書けない（`REPORT_RESOLVED`・`ALREADY_TRIAGED`。同時に2つ書いても
1つ目だけが残る）。お知らせメールは送らない（判定は管理ページの通報に出る）。

| メソッド | パス                                    | 認証                                       | 本文（JSON）                                                                           | 返すもの                                                                                                                                                                                                                         |
| -------- | --------------------------------------- | ------------------------------------------ | -------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| GET      | `/triage-bot/reports?limit=`            | `Authorization: Bearer <判定用のトークン>` | -                                                                                      | `{guidelines, outputFormat, reports: [TriageReport]}`。未判定の通報を古い順に、`limit`は1〜50（既定20）。`guidelines`は判定の決まり、`outputFormat`は1件の判定のJSON Schema                                                      |
| POST     | `/triage-bot/reports/{reportId}/triage` | `Authorization: Bearer <判定用のトークン>` | `{severity, category, recommendedAction, rationale}`                                   | `{ok: true, autoHidden}`（`autoHidden`＝この判定で一時非掲載にしたか）。保存する判定の`model`は`muse-scheduled`、`source`は`subscription`                                                                                   |
| POST     | `/admin/triage/token`                   | 管理API                                    | -                                                                                      | `{token, createdAt, settings}`（トークンを作る・作り直す。トークンが返るのはここだけ）                                                                                                                                           |
| POST     | `/admin/triage/token/revoke`            | 管理API                                    | -                                                                                      | `{ok: true, settings}`                                                                                                                                                                                                           |
| GET      | `/admin/triage/prompt?limit=`           | 管理API                                    | -                                                                                      | `{prompt, reportCount, reportIds}`（チャットに貼る文。通報が無ければ`prompt`は空の文字列）                                                                                                                                       |
| POST     | `/admin/triage/results`                 | 管理API                                    | `{results: [{reportId, severity, category, recommendedAction, rationale}]}`（1〜50件） | `{results: [{reportId, ok: true, autoHidden} \| {reportId, ok: false, code}]}`（いつも200。`code`は`INVALID_TRIAGE`・`NOT_FOUND`・`REPORT_RESOLVED`・`ALREADY_TRIAGED`）。保存する判定の`model`は`muse-chat`、`source`は`chat` |

- `TriageReport`：`reportId`・`targetType`（`work`/`account`）・`reason`・`createdAt`・`reporterCount`（未対応の通報を
  した別々のアカウントの数）・`work`（`{available, title, description, tags, thumbnailUrl, youtubeUrl}`、
  アカウントへの通報はnull）・`authorName`（チャンネル名かnull）。
- 判定の値：`severity`は`critical`・`high`・`medium`・`low`・`none`、`category`は`child_safety`・`sexual`・
  `violence`・`hate_harassment`・`self_harm`・`illegal`・`privacy`・`copyright`・`spam_scam`・`other`・`none`、
  `recommendedAction`は`hide`・`keep`・`review`、`rationale`は日本語で1〜300文字（前後の空白は除く）。
  違えば400 `INVALID_TRIAGE`。
- 判定ボットの認証：トークンを作っていない → 403 `TRIAGE_BOT_DISABLED`、トークンが無い・違う → 401 `UNAUTHORIZED`。
  CORSは付けない（サーバーからの呼び出し）。GoogleのIDトークンでは呼べない。

#### 所有者が作るSSMのパラメーター（値はリポジトリ・CloudFormationに置かない）

お問い合わせ取り込み用シークレットは、Cloudflare Workerの `INQUIRY_INGEST_SECRET` と
同じ値をSecureStringへ登録する。Lambdaには `INQUIRY_INGEST_SECRET_PARAMETER` として
パラメーター名だけを渡し、値は `readSecureParameter` で取得する。値をソース・設定ファイル・
ログ・チャットに転記しない。

AWSコンソール → **Systems Manager** → **パラメータストア** → **パラメータの作成**で、リージョンは
**アジアパシフィック（東京）ap-northeast-1**、利用枠は「標準」、タイプは **SecureString**、
KMSのキーは既定の **`alias/aws/ssm`**（自分のKMSキーにする場合はLambdaのロールに `kms:Decrypt` を足す）。
作った・変えた値は、Lambdaが最長5分覚えているので、遅くとも5分ほどで効く。デプロイし直す必要はない。

| 名前                                | 入れる値                                                               | 無いとき                     |
| ----------------------------------- | ---------------------------------------------------------------------- | ---------------------------- |
| `/niarim/moderation/admin-emails`   | 管理ページを使うGoogleアカウントのメールアドレス（複数はカンマ区切り） | 管理APIはすべて403           |
| `/niarim/moderation/resend-api-key` | ResendのAPIキー（`re_`で始まる。送信だけの権限のキーを作る）           | メールを送らない（ログだけ） |
| `/niarim/inquiry/ingest-secret` | Cloudflare Worker `niarim-web` のSecret `INQUIRY_INGEST_SECRET` と同じランダム値 | `POST /inquiries` は403 |
| `/niarim/admob/report-oauth` | AdMobレポートAPI用OAuth JSON（`client_id`・`client_secret`・`refresh_token`）。Standard SecureString、`alias/aws/ssm`。値はログ・Git・CloudFormationへ出さない | 日次の地域別売上集計が失敗し、報酬額は既定値のまま |

あわせて、Google Cloud ConsoleでアプリのOAuthクライアント（`GOOGLE_CLIENT_ID`と同じWebクライアント）の
「承認済みのJavaScript生成元」に `https://niarim.miranima-studio.com` を足す（管理ページのGoogleログインのため）。

#### 管理API（`/admin/...`）

- **認証**：`Authorization: Bearer <GoogleのIDトークン>`。IDトークンの対象（aud）はほかのAPIと同じ
  `GOOGLE_CLIENT_ID`、メールアドレスが確認済み（`email_verified`）で、`/niarim/moderation/admin-emails` に
  載っていること。管理者のNIARIMアカウントは作らない。
  - パラメーターが無い・空 → 403 `ADMIN_DISABLED`（トークンも見ない）
  - トークンが無い・無効 → 401 `UNAUTHORIZED`
  - 載っていない・確認されていないメール → 403 `ADMIN_FORBIDDEN`
- **CORS**：`/admin/` のパスだけ、Origin が `https://niarim.miranima-studio.com` のときに
  `access-control-allow-origin` を返す（`OPTIONS` の事前確認は204）。ほかのAPIはこれまでどおりCORSなし。
- エラーはどれも `{"error": "日本語の文", "code": "機械向けの識別子"}`。

| メソッド | パス                                           | 本文（JSON）                                     | 返すもの                                                                                                                                                                         |
| -------- | ---------------------------------------------- | ------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| GET      | `/admin/me`                                    | -                                                | `{email, settings:{reportHideThreshold, strikeSuspendThreshold, mailDailyCap, triageBot:{configured, createdAt, createdBy, lastUsedAt}}}`（`triageBot`は判定用のトークンの状態） |
| GET      | `/admin/reports?status=&order=&limit=&cursor=` | -                                                | `{status, order, reports:[Report], nextCursor}`。`status`は`pending`（既定）・`reviewing`・`resolved`、`order`は`oldest`（既定、resolvedは`newest`）、`limit`は1〜50（既定20）   |
| GET      | `/admin/reports/{reportId}`                    | -                                                | `{report: Report, relatedReports: [ReportSummary]}`（同じ作品・アカウントへの通報すべて、新しい順）                                                                              |
| POST     | `/admin/reports/{reportId}/review`             | -                                                | `{ok, report}`（確認中にする）                                                                                                                                                   |
| POST     | `/admin/reports/{reportId}/dismiss`            | `{note?}`                                        | `{ok, resolved, unhidden, report}`                                                                                                                                               |
| POST     | `/admin/reports/{reportId}/hide`               | `{workId?（アカウントへの通報では必須）, note?}` | `{ok, workId, resolved, strikeAdded, strikeCount, postingSuspended, suspendedNow, report}`                                                                                       |
| POST     | `/admin/works/{workId}/unhide`                 | `{keepStrike?: boolean, note?}`                  | `{ok, unhidden, strikeRemoved, strikeCount?, suspensionLifted, resolved, work: Work}`                                                                                            |
| GET      | `/admin/users/{userId}`                        | -                                                | `{user: User}`                                                                                                                                                                   |
| POST     | `/admin/users/{userId}/suspend`                | `{reason}`（1〜500文字）                         | `{ok, user}`                                                                                                                                                                     |
| POST     | `/admin/users/{userId}/unsuspend`              | `{resetStrikes?: boolean}`                       | `{ok, user}`                                                                                                                                                                     |

- `ReportSummary`：`reportId`（URLにそのまま使える不透明なID）・`status`・`createdAt`・`reason`・`reporterId`・
  `decision`（`dismiss`/`hide`/`unhide`/null）・`reviewedAt`・`reviewedBy`・`reviewNote`・`aiTriage`
  （`{status: "ok"|"refused"|"failed", severity?, category?, recommendedAction?, rationale?, model?, refusalCategory?, source?: "api"|"subscription"|"chat", triagedAt}` か null）。
- `Report`：`ReportSummary` に加えて `targetType`（`work`/`account`）・`workId`・`targetUserId`・
  `reporterCount`（未対応の通報をした別々のアカウントの数）・`openReportCount`・`totalReportCount`・`work`・`author`。
- `Work`：`workId`・`available`（false＝消えた作品、`deleted`も）・`title`・`description`・`tags`・`youtubeVideoId`・
  `youtubeUrl`・`thumbnailUrl`・`authorId`・`channelName`・`postedAt`・`isNiarimPublished`・`youtubePrivacyStatus`・
  `moderationHidden`・`autoHidden`・`autoHiddenReason`・`autoHiddenAt`・`hiddenAt`・`hiddenBy`・`strikeRecorded`。
- `User`：`userId`・`available`・`displayName`（YouTubeのチャンネル名）・`avatarUrl`・`youtubeChannelId`・
  `strikeCount`・`lastStrikeAt`・`postingSuspended`・`postingSuspendedAt`・`postingSuspendedReason`・
  `postingSuspendedBy`（`auto` か管理者のメール）。
- 主なエラーの `code`：`REPORT_RESOLVED`（対応済み）・`REPORT_CHANGED`・`WORK_ID_REQUIRED`・
  `WORK_AUTHOR_MISMATCH`・`MODERATION_CHANGED`（同時に変わった。読み直してやり直す）・`INVALID_STATUS`・
  `INVALID_PAGE_SIZE`・`INVALID_PAGE_CURSOR`・`INVALID_NOTE`・`INVALID_REASON`・`NOT_FOUND`、
  判定の貼り戻しでは `INVALID_RESULTS`・`INVALID_TRIAGE`・`ALREADY_TRIAGED`。
- 「対応不要」「非掲載」「戻す」は、その作品（アカウントへの通報はそのアカウント）の未対応の通報をまとめて完了にする。

#### コマンドラインからの対応（管理ページが無いとき）

運営担当者のAWSプロファイルと対象テーブルを明示して、backend ディレクトリで実行する。管理APIと同じ処理を使う。

```sh
AWS_PROFILE=<運営用プロファイル> TABLE_NAME=<対象テーブル> npx ts-node scripts/review-reports.ts pending
```

最後の引数を `reviewing` にすると確認中の通報を一覧表示する。通報行に記載された
`pk` と `sk` を引用符で囲み、`review 'pk' 'sk'` で確認中、`dismiss 'pk' 'sk'` で対応不要、
`hide 'pk' 'sk'` で非掲載（違反を1回数える）にする。アカウントへの通報では、確認した対象作品の動画IDを最後に指定する。
`unhide <動画ID>` で非掲載を取り消す。動画本体はYouTubeに残る。
運営用プロファイルには対象テーブルの取得・該当インデックスの検索・通報処理の更新に必要な権限を付与する。
通報の一覧には個人情報が含まれるため、運営担当者の閲覧に限る。

#### デプロイ

ここに書いた変更を `dev_branch` にマージすると、GitHub Actions の **Backend CI** が型チェック・テスト・
`cdk synth`を行い、成功後に自動デプロイする。PRの検証中や`main`へのpushではデプロイしない。デプロイしてもSSMのパラメーターを作るまでは、管理APIは403、
メールとAIは動かない（通報の保存・自動の一時非掲載・違反の回数と投稿の停止は動く）。
判定ボットは、管理ページで判定用のトークンを作るまで403（`TRIAGE_BOT_DISABLED`）。

## 本番のフラグを入れる・戻す（`deploy-activations.json`、2026-12-04）

所有者の判断（2026-12-04「一覧ファイルを置く」）。デプロイの前の確かめ（`scripts/assert-live-coin-config.mjs`）は、
本番の`niarim-api`の環境変数と`cdk.json`を比べ、違えばどちら向きでも止める。今回オンにするフラグだけを
`backend/deploy-activations.json`に書くと、そのフラグだけオフからオンへの変更を通す。ワークフローは変えていない。
確かめは`cdk.json`をデプロイの作業フォルダから読むので、一覧も同じフォルダ（`backend/`）から読む。

```json
{
  "activate": ["PLAY_PURCHASE_VERIFICATION_ENABLED"]
}
```

- 書けるのは、確かめのスクリプトの`booleanFlags`にあるLambdaの環境変数の名前だけ（例：
  `PLAY_PURCHASE_VERIFICATION_ENABLED`・`CREATOR_RANKING_REWARDS_REVIEW_APPROVED`）。`cdk.json`の`context`の名前ではない。
- 入れるとき：`cdk.json`でそのフラグを`"true"`にし、同じコミットで一覧に名前を足す。Backend CIでデプロイすると、
  確かめは`ACTIVATING (off -> on, listed in deploy-activations.json): <名前>`と出して通す（値は出さない）。
- 通すのは、本番が`"false"`か無く、`cdk.json`が`"true"`のときだけ。ほかの違い（一覧に無いフラグ、オンからオフ、
  数の値）は今までどおり止める。知らない名前・`cdk.json`が`"true"`でない名前・形の違うファイルは`BLOCKED`で止める。
- デプロイが成功した後、一覧から名前を外すのは任意。本番がもうオンなら、残っていても
  `NOTE: <名前> is already on in production; it can be removed …`と出るだけで止めない。
- 戻すとき（一覧はオンからオフを通さない）：
  1. AWSのLambdaのコンソールで`niarim-api`の環境変数のそのフラグを`false`にする（すぐ効く。所有者のAWSの操作）。
  2. `cdk.json`のそのフラグを`"false"`に戻し、一覧から名前を外してコミットする。次のデプロイは本番と一致して通る。
  先に`cdk.json`だけを戻すと、確かめは本番（`true`）との違いとして止める。
- オパールの交換の切り替え（`NIARIM_ACTIVATE_OPAL_REDEMPTION=true`）は今までどおり使える。

## リリース前の本番手順（2026-12-04の監査の分）

この節の変更は、AWS・Google・YouTubeを一度も呼ばずに手元（DynamoDB Localの作品広場）で確かめた。本番へ
入れる操作は、所有者（または所有者のAI）が上から順に行う。

### 1. サーバーで変わったもの

| コミット                                                                                   | 変わったもの                                                                                                                                                                                                                                                                                                                                                      | 本番の資源                                                                                                                                                                                                                      |
| ------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `e24aedf2`                                                                                 | サーバーのエラー文から「準備中」「未対応」をなくし、止めている機能は「一時的に停止しています」と書く（`test/live-service-wording.test.ts`が見張る）                                                                                                                                                                                                               | Lambdaのコードだけ                                                                                                                                                                                                              |
| `a17f0c08`                                                                                 | アカウント削除が、宛先つきのプレゼントの`eligibility.accountIds`からそのアカウントを外し、通報メールの間隔の記録（`MODERATION_NOTICE#USER#<id>…`）も消す                                                                                                                                                                                                          | Lambdaのコードだけ（`AccountErasureFunction`）。表・GSI・容量・IAMは変えない                                                                                                                                                    |
| `4894ed6b`                                                                                 | `GET /users/{id}/reposts`の1ページは、そのページの作品だけを読む（リポスト60件で25件のページを読むと、作品の読み取りが60回→25回）                                                                                                                                                                                                                                 | Lambdaのコードだけ（`niarim-api`）                                                                                                                                                                                              |
| `e1695d04`・`e48a8540`                                                                     | 作品広場の一覧の索引を、写す項目を絞った新しい索引へ移せるようにする（新しい索引を読み、まだ無ければ古い索引を読む）。`gsi2sk`の食い違いを直すスクリプト。2つ目は、毎日のYouTubeの確認が比べるキッズ向け・年齢制限の旗を新着の索引に写す（1つ目だけでは旗が読めず、外れた旗が残る。2つは一緒にデプロイする）                                                      | Lambdaのコード（`niarim-api`・`niarim-scheduled-release`）と`cdk.json`の`plazaIndexStage: 0`。段階0の表は今の本番と同じ（表・GSI・容量・IAMは変えない）。表を変えるのは「作品広場の索引の作り直し」の段階1〜9（別々のデプロイ） |
| `9b4227c3`                                                                                 | 作品を開いたときの再生数の保存（`GET /works/{id}/playback-status`）を、数が変わったときと、同じ作品で前の保存から10分たったときだけにする。YouTubeが数を返したのに作品に数が無いときも書く。作品広場の早送りの試験で、作品を1回開くたびの書き込みが表1.94→1.19 WCU、段階0の4本のGSIはそれぞれ1.00→0.26 WCU                                                        | Lambdaのコードだけ（`niarim-api`）                                                                                                                                                                                              |
| `448a2148`                                                                                 | 作品広場の一覧（新着・ランキング・検索・投稿者のページ・ブックマーク）は作品を結果的整合性で読み、外したばかりの作品（外す前に書く印`RECENT_HIDES#{時}`/`WORK#{id}`、TTLで約1日）だけを強整合性で読み直す。1ページの表の読み：新着22.9→11.7 RCU、ランキング（全期間）39.3→20.3、週間43.2→23.9、デイリー31.2→19.1                                                  | Lambdaのコード（`niarim-api`・`niarim-scheduled-release`・`AccountErasureFunction`）。印は`ttl`の付いた小さな新しい種類の項目で、表・GSI・容量・IAMは変えない                                                                   |
| 自分の一覧のページ送り（`4894ed6b`の後。題「サーバーとアプリ：自分の一覧をページで返す」） | `GET /me/bookmarks`・`/reposts`・`/following`・`/followers`を25件ずつのページ（`limit`は1〜25、続きは`cursor`）にし、そのページの作品・アカウントだけを読む。ブックマーク一覧は認証トークンから本人のUser IDを決め、他人のIDを指定して取得するAPIは設けない。アプリが作品のカードに付ける印のためのIDだけの`GET /me/social`を足す。下の「自分の一覧のページ送り」 | Lambdaのコードだけ（`niarim-api`）。表・GSI・容量・IAM・`cdk.json`は変えない                                                                                                                                                    |

上の表のコミットで、新しいLambda（`functionName`）・SSMのパラメーター・IAMは増えない。`cdk.json`は`plazaIndexStage: 0`が
増えるだけ（段階0は今の本番の表をそのまま定義する）。これらのためにCDKの実行ロールへ権限を足す必要はない。

**ただし`36ad1360`（再生回数のランキングをやめ、再生回数の表示を戻す）で、毎時の統計の掃引の関数`niarim-stats-sweep`と
その毎時のEventBridgeのルールが増えた**。前回のデプロイがこのコミットより前なら、デプロイの前に
`arn:aws:lambda:ap-northeast-1:368601349794:function:niarim-stats-sweep`を実行ロールのLambdaの許可に足す
（関数の作成・設定のほか、自分を呼ぶ許可を付ける`lambda:AddPermission`も。2の2で`functionName:`の増えたものとして
見つかる）。足さないと作成に失敗し、スタックは元に戻る（費用はかからない）。この関数の費用は「$0運用の内訳」のLambdaの行。

ランキングのミッション（所有者の判断 2026-12-04、「ランキングのミッション」の節）は、Lambdaのコード（`niarim-api`と
前からある`niarim-scheduled-release`）に加えて、`cdk.json`の`creatorRankingRewardsReviewApproved`を`"true"`にし、同じコミットで
`deploy-activations.json`に`CREATOR_RANKING_REWARDS_REVIEW_APPROVED`を書いた。新しいLambda・表・GSI・容量・IAM・SSMは無い。

所有者の判断（2026-12-04）の3つも、Lambdaのコード（`niarim-api`）と確かめのスクリプトだけで、表・GSI・容量・IAM・SSM・
`cdk.json`は変えない（`ttl`は前から表のTTLの属性）：アカウントごとの操作の上限と作品を開いたときのYouTubeの確かめの
5分の覚え（「アカウントごとの操作の上限」）、お問い合わせを受け取ってから1年で消す（「お問い合わせの保存期間」。デプロイの後に、前からある行へ`ttl`を足す
手順が要る：2の5）、
デプロイの前の確かめが一覧（`deploy-activations.json`）のフラグだけオンにするのを通す（「本番のフラグを入れる・戻す」）。

作品広場の投稿者名・アイコンを投稿者のアカウントの行だけから出す（`cc88e2bb`）と、YouTube Data APIの1日の割り当ての予算
（「YouTube Data APIの1日の割り当て」）も、Lambdaのコード（`niarim-api`・`niarim-scheduled-release`・`niarim-stats-sweep`）だけ。
表・GSI・容量・IAM・SSM・`cdk.json`は変えない（予算の数は表の1項目で、3つの関数は前から表の読み書きの権限を持つ。`ttl`は前から
表のTTLの属性）。

YouTubeで削除された動画の作品を消す（所有者の判断 2026-12-04、「YouTubeで削除された動画の作品を消す」）も、Lambdaのコードだけ：
毎日の確認は`niarim-scheduled-release`（毎分の処理）、作品を開いたときの確かめ（`GET /works/{id}/playback-status`。戻すときに
`youtubeGoneAt`も消す）は`niarim-api`。表・GSI・容量・IAM・SSM・`cdk.json`は変えない（墓標と印は作品の項目の書き換えで、
`niarim-scheduled-release`は前から作品の項目を書く権限を持つ。oEmbedは公開のURLでキーを使わない）。

毎時の統計の掃引の作り直し（「表の中身の手入れ」の「毎時の統計の掃引」）も、Lambdaのコードだけ：`niarim-stats-sweep`（時刻の
来た印だけを読む掃引と28日ごとの表の一巡）、`niarim-api`（投稿が作品より先に印を書く。作品を開いたときの数の保存で、YouTubeが
返さなかった数を前の数のまま新しい時刻で残さない）、`niarim-scheduled-release`（毎日の確認がYouTubeで削除された動画の作品を
墓標にする前に`lib/recentHides.ts`へ印を付ける）。表・GSI・容量・IAM・SSM・`cdk.json`は変えない（印は表の項目で、3つの関数は
前から表の読み書きの権限を持つ。`niarim-stats-sweep`の関数とルールは`36ad1360`のまま。前回のデプロイが`36ad1360`より前なら、
上の段落のとおり先に実行ロールへ足す）。移行の作業は要らない：デプロイの後の最初の実行が表を一巡して、前からある作品に印を
付ける。終わったことはCloudWatch Logsの`niarim-stats-sweep`の`{"statsSweep":…}`の行で確かめる（`passCompleted: true`の行が出る。
それまでの行は`passPending: true`で、`passMarkers`が付けた印の数）。1年後の大きさ（約59万項目）で約4時間、10,000作品なら約1時間半、1,000作品なら約8分。

作品広場にない作品の「YouTubeで削除」（「YouTubeで削除された動画の作品を消す」の「作品広場にない作品」）も、Lambdaのコードだけ：
`niarim-stats-sweep`（印と墓標。oEmbedへの通信が増える。公開のURLでキーは使わない）、`niarim-api`（作品広場へ戻すときに印を
消す）、`niarim-scheduled-release`（毎日の確認が「無い」以外の理由で外すときに印を消す）。表・GSI・容量・IAM・SSM・`cdk.json`は
変えない（`niarim-stats-sweep`は前から表の読み書きの権限を持つ）。`cdk.json`か`-c`で`youtubeStatusCanaryVideoId`を渡したときは、
`niarim-stats-sweep`にも同じ参照の動画が渡る（今は渡していないので、3つの関数ともコードの既定の`jNQXAC9IVRw`）。

作品広場の一覧の作品を30秒覚える（題「サーバー：作品広場の一覧が読み直す作品を、Lambdaのメモリに30秒覚える」、「作品広場の索引の作り直し」の「測った値」）と、ブックマーク・リポストの
時刻の順のキー（題「サーバー：ブックマーク・リポストの一覧を時刻の順のキーで1ページずつ読む」、「自分の一覧のページ送り」の
「時刻の順のキー」）も、Lambdaのコード（`niarim-api`・`niarim-scheduled-release`・`AccountErasureFunction`）だけ。表・GSI・
容量・IAM・SSM・`cdk.json`は変えない（覚えはLambdaのメモリ、キーと印は表の項目で、3つの関数は前から表の読み書きの権限を
持つ）。時刻の順のキーは、デプロイの後に前からある記録へキーを足すまで使われない（2の6）。

フォロー中のフィードを変わった投稿者のページだけ読み直す（題「作品広場：フォロー中のフィードは、変わった投稿者のページだけを
読み直す」、「自分の一覧のページ送り」の「フォロー中のフィードの変化」）も、Lambdaのコード（`niarim-api`・
`niarim-scheduled-release`・`AccountErasureFunction`）だけ。表・GSI・容量・IAM・SSM・`cdk.json`は変えない（変化の記録は
`ttl`で1日後に消える小さな項目で、3つの関数は前から表の読み書きの権限を持つ）。移行の作業は要らない：前の版のアプリは
`GET /me/feed-changes`を呼ばず、新しいアプリは前のサーバー（404）では今までどおり全部のページを読む。

### 2. サーバーをデプロイする

1. 最後にデプロイが成功したコミットを確かめる。GitHub Actionsの **Backend CI** の
   `deploy`ジョブが成功した最後の実行のコミット（以下`<前回>`）。
2. その後に入ったサーバーの資源の変更を見る：
   `git diff <前回> origin/dev_branch -- backend/lib backend/bin backend/cdk.json`
   - `functionName:`が増えていれば、そのLambdaのARNをCDKの実行ロール
     `cdk-hnb659fds-cfn-exec-role-368601349794-ap-northeast-1`のLambdaの許可に**先に**足す
     （「未実装・既知の制約」の7）。これはコードではできない（IAMの操作）。
   - `backend/cdk.json`の`plazaIndexStage`が前回のデプロイの段階より進んでいれば（無かった項目が`0`で増えただけなら
     段階0のままで、表は変わらない）、「作品広場の索引の作り直し」の手順に従う（DynamoDBは1回の表の更新でGSIを1つしか
     足せない・消せないので、1段階ずつ別のデプロイにする）。`lib/plazaIndexLayout.ts`の段階の中身を変えたときも同じ。
   - 1の表のコミット・ランキングのミッション・所有者の判断の3つはどれにも当たらない（このうち`cdk.json`を変える
     のは、ランキングのミッションのフラグ1つと`plazaIndexStage: 0`だけ。`niarim-stats-sweep`は1つ目に当たる）。
3. この変更を単独コミットとして`dev_branch`へpushする。Backend CI（型チェック・テスト・
   `cdk synth`）が成功すると`deploy`ジョブが自動で動く。`deploy`はまず現在のLambdaの環境変数を`cdk.json`と比べ
   （`scripts/assert-live-coin-config.mjs`）、食い違えば止まる。
   ランキングのミッションのフラグは`deploy-activations.json`にあるので、ログに
   `ACTIVATING (off -> on, listed in deploy-activations.json): CREATOR_RANKING_REWARDS_REVIEW_APPROVED`と出して通る
   （一覧に頼る。「ランキングのミッション」の「本番へ入れる手順」の2）。
4. デプロイの後に確かめる（読み取りだけ）：
   - `curl --fail-with-body "<ApiFunctionUrl>/works/latest"`が200。
   - リポストのある利用者で`curl --fail-with-body "<ApiFunctionUrl>/users/<NIARIM User ID>/reposts?limit=25"`が200、
     `reposts`が25件以下、続きがあるときだけ`nextCursor`（中身を読まない文字列）があり、それを`cursor=`に付けた次のページが
     前のページと重ならない。ログインして`curl --fail-with-body -H "Authorization: Bearer <IDトークン>" "<ApiFunctionUrl>/me/social"`が200で、
     `bookmarks`・`reposts`・`following`がIDだけの一覧。
   - CloudWatch Logsの`niarim-api`と`AccountErasureFunction`のロググループに、デプロイの前に無かったエラーが出ていない。
   - ランキングのミッション：「ランキングのミッション」の「本番へ入れる手順」の3。
   - アカウント削除を確かめるときは、所有者の**テスト用の**アカウントだけを使う（Webの`/account-deletion/`か
     アプリの設定から削除→数分後に状態が`complete`）。DynamoDBのコンソールで、そのNIARIM User IDを含む項目が無いこと、
     宛先つきのプレゼントの`eligibility.accountIds`からそのIDが消えていることを見る（本番はテストデータだけなので、
     表全体のスキャンも割り当ての読み取り容量の中で終わる）。
   - 作品広場の索引の作り直しは、このデプロイの後に「作品広場の索引の作り直し」の「本番の手順」で1段階ずつ進める
     （このデプロイ〔段階0〕では表は変わらない）。
5. **お問い合わせの前からある行に`ttl`を足す（必須）**：デプロイが済んだ後に1回、「お問い合わせの保存期間」の
   「前からある行に`ttl`を足す」の手順（一覧→`--write`→もう一度一覧で`to set: 0`）。プライバシーポリシーの第9条4項
   （受け取ってから1年で自動で消す）のために要る。デプロイの前に流すと、デプロイまでに届いた行に`ttl`が付かないので、
   必ずデプロイの後に流す。
6. **前からあるブックマーク・リポストに時刻の順のキーを足す**（デプロイが済んだ後に1回。流さなくても一覧は今までどおり
   全部の記録を読んで正しく出るが、記録の多い人ほど1ページの読みが増えたまま）。`backend/`で、所有者のAWSの資格情報で：
   ```bash
   # 1回目は数えるだけ（何も書かない）。足りないキー・余ったキーの数と、書く量の見込みを出す
   node scripts/backfill-own-list-time-keys.mjs --table niarim-table
   # 書く。足した後にもう一度表を読み、足りない・余ったものが0なら印（OWN_LIST_TIME_KEYS/META）を書く
   node scripts/backfill-own-list-time-keys.mjs --table niarim-table --apply
   ```
   表全体を結果整合性で一巡して読み（既定で5 RCU/秒まで）、キーは記録がまだ同じ時刻であることを確かめる
   トランザクションで1件ずつ書く（1件4 WCU、既定で4 WCU/秒まで。`--rcu-per-second`・`--wcu-per-second`で変えられる。
   割り当ての枠を超えて読み書きしない）。最後に`done:`と出れば終わり。`Something changed meanwhile`（流している間に
   切り替えがあった）なら、もう一度`--apply`で流す。何度流しても同じ結果になる。アカウントIDや作品IDは出さない。
   要る権限は表の`Scan`・`TransactWriteItems`（`ConditionCheck`・`Put`・`Delete`）・`PutItem`だけ（新しいIAMは無い。
   ローカルで流す所有者の資格情報が表を読み書きできればよい）。印が書かれると、動いているLambdaは60秒以内に
   キーで読むようになる。必ずデプロイの後に流す（前の版のLambdaがキーなしで記録を足すと、また足りなくなる。
   そのときは印が書かれず、もう一度流せばよい）。
7. 戻すとき：1のコミットはデータの形を変えないので、戻したいコミットを新しい順に`git revert`して`dev_branch`へpushし、
   Backend CIでもう一度デプロイする。削除し終えたアカウントの記録は戻らない（戻す必要もない）。足した`ttl`は
   戻さない（ポリシーの約束どおり1年で消える）。お問い合わせの保存期間のコミットを戻すと、新しいお問い合わせに`ttl`が
   付かなくなるので、戻した後は5のスクリプトを流して足す（ポリシーの約束を守るため）。
   ランキングのミッションは`git revert`の前にフラグを戻す（「ランキングのミッション」の「本番へ入れる手順」の4。
   `cdk.json`だけを先に戻すと、デプロイの前の確かめが本番の`true`との違いとして止める）。
   時刻の順のキーのコミットを戻したときは、DynamoDBのコンソールで印の項目（`pk`＝`OWN_LIST_TIME_KEYS`、`sk`＝`META`）を
   消す（戻した版はキーを書かないので、後でまた入れたとき、印が残っていると戻していた間の記録が一覧から抜ける。印を
   消しておけば全部の記録を読む作りに戻り、入れ直した後に6をもう一度流せばよい）。残ったキーは読まれないだけで害はない。

### 3. この修正より前に削除したアカウントの残り

`a17f0c08`より前に本番でアカウントを削除していたら、宛先つきのプレゼントの`eligibility.accountIds`にそのIDが、
`MODERATION_NOTICE#USER#<id>`で始まる行が残っていることがある。本番にあるのは所有者のテストデータだけなので、
利用者の情報ではない。消すときはDynamoDBのコンソールで、その行を消す（プレゼントは`accountIds`からそのIDだけを
外す）。削除の処理は、削除を頼まれたアカウントの分だけを動かすので、前の残りは自動では消えない。

### 4. アプリ（Android）

- `d431dc73`で、サーバーが送る運営からの知らせ（作品の自動の一時非表示・AIの判定での一時非表示・投稿の停止・
  運営からのお知らせ）のプッシュ通知をAndroidが表示するようになった（以前は`CommunityNotices.kt`が知らない種類として
  捨てていた）。`test/android_push_notice_kinds_test.dart`がサーバーの種類の一覧とKotlinの表を比べる。Kotlinは
  このリポジトリの作業環境では構文だけを確かめた（Android SDKが無い）。次のリリースのビルド
  （`build-apk.yml`、`build-type: release`）でコンパイルとR8が通ることを確かめる。
- 2026-11-24のリリースのAPKの後に足したAndroidのプラグインは無い（`font_awesome_flutter`を外し、
  `integration_test`はdev_dependencies）。足したKotlinはどれも`com.niarim.niarim`の中で、`proguard-rules.pro`の
  `-keep class com.niarim.niarim.** { *; }`が守る。
- 確かめ方（FCMを有効にしているとき）：テスト用のアカウントでログインした端末へ、管理ページからメッセージを送る
  （`POST /admin/users/{id}/message`）→「運営からのお知らせがあります」の通知が出て、押すと作品広場の「自分の投稿」が開く。
- 戻すとき：Play Consoleで段階的な公開を止め、前の版を公開し直す。

### 5. Google Playの購入の確かめを有効にする（所有者のアカウントの作業が要る。コードだけではできない）

本番の`niarim-api`は`PLAY_PURCHASE_VERIFICATION_ENABLED=false`で、`/me/premium/play/verify`は購入を確かめない
（Google Playで買ってもプレミアムにならず、アプリには「Google Playでの購入確認は一時的に停止しています」と出る）。
**有効にするまで、プレミアム（月額¥550・年額¥5,500、税込）は買えない**（アプリは購入の画面を開く前に
`/me/premium/play/availability`で確かめ、止まっていれば開かないので、払ったのにプレミアムにならないことは無い）。

1. Google Cloud・Play Consoleの作業（「未実装・既知の制約」の5）：Android Publisher APIを有効にし、購入確認だけの
   サービスアカウントを作り（鍵のJSONは作らない）、AWSの`niarim-api`のロールだけを許すWorkload Identity Federationの
   Pool/Providerを作って`roles/iam.workloadIdentityUser`を付け、Play Consoleでそのサービスアカウントに`com.niarim.niarim`の
   注文・定期購入の確認の権限と、アプリ内の解約のための「注文と定期購入の管理」の権限を付ける。AWS側のIAMは変えない（FCMと同じく、Lambdaのロールの短期の認証情報で
   Googleの短期のトークンを受け取る）。
2. `backend/cdk.json`の`context`に`playPurchaseVerificationEnabled: "true"`・`playWifAudience`・
   `playVerifierServiceAccount`を入れ、同じコミットで`backend/deploy-activations.json`の`activate`に
   `PLAY_PURCHASE_VERIFICATION_ENABLED`を足す。
3. Backend CIでデプロイする。デプロイの前の確かめは、一覧にある`PLAY_PURCHASE_VERIFICATION_ENABLED`だけオフからオンへの
   変更を通し、ログに`ACTIVATING (off -> on, listed in deploy-activations.json): PLAY_PURCHASE_VERIFICATION_ENABLED`と出す
   （「本番のフラグを入れる・戻す」）。成功した後、一覧から外すのは任意。
4. デプロイの後、Playのライセンステスターで月額・年額をそれぞれ買い、プレミアムになること、解約・払い戻しの後に
   外れることを実機で確かめる。
5. 戻すとき：Lambdaのコンソールで`niarim-api`の`PLAY_PURCHASE_VERIFICATION_ENABLED`を`false`にしてから、
   `playPurchaseVerificationEnabled`を`"false"`に戻してコミットする（「本番のフラグを入れる・戻す」）。止めている間、
   アプリは購入の画面を開かない。

## 作品広場の索引の作り直し（2026-12-04）

### 何が変わるか

作品の行は、作品広場の一覧の4つの索引（GSI2・GSI3・GSI3AllStates・GSI4）に全部の項目を写していた（射影`ALL`）。
DynamoDBは、索引に写した項目が1つでも変わるとその索引の行を書き直す。そのため、ブックマーク1回（作品の
`bookmarkCount`が変わる）で4つの索引すべてに書いていた。新しい索引はキーが同じで、コードが索引から読む項目だけを
写す（`INCLUDE`）。ほかの項目は今までどおり表から読み直す（一覧はもともと、出す作品を表から強整合性で読み直している）。

| 役目                                           | 今の索引（`ALL`） | 新しい索引          | キーのほかに写す項目                                                                                                                                              |
| ---------------------------------------------- | ----------------- | ------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| ランキング（累計・期間別、横画面・縦画面）     | `GSI2`            | `GSI2Lean`          | `itemType`・`workId`・`score`                                                                                                                                     |
| 投稿者のページ・ミッション                     | `GSI3`            | `GSI3Lean`          | `workId`                                                                                                                                                          |
| 本人の作品の一覧（状態を問わない）             | `GSI3AllStates`   | `GSI3AllStatesLean` | `workId`                                                                                                                                                          |
| 新着・検索・横画面/縦画面の新着・YouTubeの確認 | `GSI4`            | `GSI4Lean`          | `itemType`・`workId`・`authorId`・`isShort`・`youtubeVideoId`・`title`・`tags`・`youtubePrivacyStatus`・`createdAt`・`youtubeMadeForKids`・`youtubeAgeRestricted` |

`GSI6Scheduled`・`GSI7`は件数が少なく、ほとんど変わらないので`ALL`のまま。
新着の索引は投稿者名を写さず`authorId`を写す。投稿者名・アイコンは投稿者のアカウントの行だけが持ち（`cc88e2bb`）、
名前での検索は索引の`authorId`で今の名前を読む。`authorId`は作品の行で変わらないので、写しても索引への書き込みは増えない。
横画面・縦画面の新着（`side`、`bae4c45f`）は索引の`isShort`でその側の作品だけを読み直す（写さないと縦画面の新着が
いつも空になる。`test/plaza-ranking-sides-dynamodb-local.test.ts`を段階9で流すと落ちることを確かめた）。`isShort`は
投稿者が作品を直したときだけ変わる。ランキングの横画面・縦画面と順位は、読み直した作品の`isShort`で決めるので、
`GSI2Lean`に写す項目は増えない。
毎日のYouTubeの確認（`b696814c`）は、新着の索引から読んだ作品のキッズ向け・年齢制限の旗（`youtubeMadeForKids`・
`youtubeAgeRestricted`）をYouTubeの答えと比べ、変わったときだけ書く。写さないと旗はいつも「無い」と読まれ、YouTubeが
外した旗が残り、旗のある作品を毎日書き直す（`test/youtube-status-check.test.ts`が見張る）。旗は投稿とYouTubeが変えた
ときだけ変わる。

- 一覧の索引を読むのは`src/lib/plazaIndexes.ts`の`queryPlazaIndex`だけ（`test/plaza-indexes.test.ts`がソースを走査して見張る）。
  新しい索引をまず読み、まだ無い・作っている途中（backfill）なら同じキーの古い索引を読む（無かったことを60秒覚える）。
  どちらの索引からも上の表の項目だけを使うので、作り直しのどの段階でも同じ答えを返す。
- 表・索引・割り当ては`lib/plazaIndexLayout.ts`の段階（`backend/cdk.json`の`plazaIndexStage`）で決まる。段階0は今の本番と
  同じ表（合成したテンプレートを今の`dev_branch`と比べ、Lambdaのコードのほかは1字も違わないことを確かめた）。
- 写さない項目：`bookmarkCount`・`repostCount`・`reportCount`・`viewCount`・`likeCount`・`commentCount`・`lastFetchedAt`
  など、ブックマーク・リポスト・通報・作品を開くたびに変わる数（`test/plaza-indexes.test.ts`が見張る）。作品の行に
  一覧で使う項目を足すときは、`PLAZA_INDEXES`の`attributes`に足し、新しい名前の索引をもう一度この手順で作ること
  （射影は作った後に変えられない）。その索引を作る段階をまだデプロイしていなければ、`attributes`に足すだけでよい
  （本番は2026-12-04の時点で段階0）。

### 測った値

作品広場の早送りの試験（`test/plaza-ranking-sim-dynamodb-local.test.ts`、`NIARIM_PLAZA_SIM_SCALE=ci`、同じ乱数の種）を
段階0と段階9（段階10と索引構成は同じ）で流し、DynamoDB Localが答えた消費キャパシティを要求1回あたりで比べた（2026-12-04、`448a2148`・
`9b4227c3`・自分の一覧のページ送りの後と、一覧の作品の30秒の覚え・時刻の順のキー・フォロー中のフィードの変化の後に
測り直した）。

| 要求                                 | 段階0（索引作り直し前）                                                               | 段階9/10（同じ索引構成）                  |
| ------------------------------------ | ------------------------------------------------------------------------------- | ----------------------------------------- |
| ブックマーク（登録・解除）           | 表 6.3 WCU、索引に計13.9 WCU（GSI2 8.0・GSI3AllStates 2.0・GSI4 2.0・GSI3 2.0） | 表 4.5 WCU、索引は`GSI2Lean`の4.5 WCUだけ |
| リポスト                             | 表 5.0、4つの索引に2.0ずつ                                                      | 表 3.0、索引には書かない                  |
| 作品を開く（再生の確かめが数を保存） | 表 1.2、4つの索引に0.25ずつ                                                     | 表 1.2、索引には書かない                  |
| 公開・非公開の切り替え               | 4つの索引に1.0ずつ                                                              | 3つの索引に1.0ずつ                        |
| タグの変更                           | 4つの索引に0.9ずつ                                                              | `GSI4Lean`に0.9                           |
| 縦横・AIの申告など                   | 4つの索引に0.8〜1.0                                                             | `GSI4Lean`に0.45                          |
| 通報                                 | `GSI7`に2.0、4つの索引に0.1ずつ                                                 | `GSI7`に2.0                               |
| 投稿                                 | 表 8.4、4つの索引に1.8〜2.0                                                     | 同じ                                      |
| 新着の1ページ（読み）                | `GSI4` 2.8 RCU（ほかに表 10.8）                                                 | `GSI4Lean` 1.0 RCU（表は同じ）            |
| 検索の1回                            | `GSI4` 7.6 RCU（ほかに表 3.4）                                                  | `GSI4Lean` 2.8 RCU（表は同じ）            |
| 累計ランキングの1ページ              | `GSI2` 4.8 RCU（ほかに表 2.2）                                                  | `GSI2Lean` 1.3 RCU（表は同じ）            |
| 週間ランキングの1ページ              | `GSI2` 1.9 RCU（ほかに表 11.4）                                                 | `GSI2Lean` 1.5 RCU（表は同じ）            |
| 日間ランキングの1ページ              | `GSI2` 1.1 RCU（ほかに表 15.0）                                                 | `GSI2Lean` 0.8 RCU（表は同じ）            |
| 投稿者のページ                       | `GSI3` 0.42 RCU（ほかに表 1.0）                                                 | `GSI3Lean` 0.42 RCU（表は同じ）           |

一覧の「ほかに表」は一覧の作品の覚えが効いた値で、同じページを何度も読む累計ランキングがいちばん下がる（覚えの前は新着11.8・
累計20.8・週間24.3・日間19.1・投稿者のページ1.1）。リポスト・投稿の表の書き込みは、変化の記録の分などで増えた（時刻の
順のキーの分はDynamoDB Localの答えに出ない。下の段落）。
段階0は新しく起動したDynamoDB Localで167秒、段階9は158秒で、どちらも見込みの計算と全部の一覧が一致した（DynamoDB Localは
同じプロセスで大きな試験を続けると1回の呼び出しが5〜6倍遅くなるので、段階を比べるときは段階ごとに起動し直すこと）。
ブックマーク・リポスト（トランザクション）の表の書き込みが段階9で減るのはDynamoDB Localの答えのままで、本番でも同じだけ
減るとは限らない。時刻の順のキーをトランザクションに足した分（計算では切り替え1回に約2 WCU）も、DynamoDB Localの答えには
出ない（下の見積もりは測った値で計算した。段階0の値で計算しても、時刻の順のキーの分を足しても、段階10の10倍の書き需要15 WCU/秒は
テーブル9・GSI2Lean5・ほかの索引各1の合計19 WCU/秒に入る）。新着の索引のキッズ向け・年齢制限の旗は、写した後に測り直した（新着の1ページ1.02→1.03 RCU、検索2.92→2.96 RCUで、
ほかは同じ）。

段階10の書き容量だけを減らす理由：10倍モデルの混む時間に必要な書き込みはテーブル7 WCU/秒・`GSI2Lean`3 WCU/秒で、ほかの5本の索引は各1 WCU/秒、合計15 WCU/秒。段階10はテーブル9・`GSI2Lean`5・ほか5本各1の合計19 WCU/秒なので、モデル上4 WCU/秒の余裕がある。ランキング索引の5 WCUは、ブックマーク1回あたり約4.5 WCUの測定値を維持する。読み容量はこの変更では下げない。フォロー中のフィードを開いたときの集中アクセスを含む読みの余裕は、別途維持するため。

これを1日のモデル（1日に使う人1,000人、1人1日3回開く、1回に新着1・ランキング2〔累計1.5・週間0.5〕・検索0.3・投稿者のページ0.5・
自分の投稿0.2・作品を開く3、Webの一覧1日1,500、1日にブックマーク2,000・リポスト100・フォロー80・タグ100・投稿80ほか。
いちばん混む時間は1日の平均の2.2倍）に当てはめた。

|                                                            | 段階0（索引作り直し前）                                                                                     | 段階10                                                                                                         |
| ---------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------- |
| 割り当て                                                   | 表 15/15、GSI2 2/2、GSI3・GSI3AllStates 1/1、GSI4 2/2、GSI6Scheduled・GSI7 1/1                              | 表 19/9、`GSI2Lean` 1/5、ほかの索引 1/1                                                                        |
| 割り当ての合計（読み/書き）                                | 23/23                                                                                                       | 25/19                                                                                                          |
| 1,000人の混む時間に要る量                                  | 読み10・書き7（足りる）                                                                                     | 読み10・書き7（足りる）                                                                                        |
| 10倍（1万人）の混む時間に要る量                            | 読み46（表31・GSI2 7・GSI4 4）・書き21（表8・GSI2 5・GSI3・GSI3AllStates・GSI4 2ずつ） → どちらも25を超える | 読み40（表31・`GSI2Lean` 3・`GSI4Lean` 2）・書き15（表7・`GSI2Lean` 3） → 書きは19に入る、読みは表が19を超える |
| この割り当てで足りる上限                                   | 1,000人の約3.0倍（GSI2の読みで決まる。表の読みは約4.9倍、書きはGSI2で約4倍）                                | 1,000人の約4.1倍（`GSI2Lean`の読みで決まる。表の読みは約6倍）。10倍モデルに対して書きは全体19/15で約1.27倍の余裕 |
| 一覧を、多くの人が同じ上のページを読む形で測った値にすると | （段階9だけ測った）                                                                                         | 約5.4倍（下の「一覧の作品の30秒の覚え」）                                                                      |
| 投稿者名を覚えていないLambdaのとき                         | 約2.3倍                                                                                                     | 約3.0倍                                                                                                        |
| アプリの起動の`/me/social`も見込むと                       | 約3.0倍（旧方式の見積もり）                                                                                 | **再測定が必要**（2026-12-08にブックマーク・リポストをコンパクトな時系列キーから読む方式へ変更）                 |
| さらに起動のフォロー中のフィードの読み直しも見込むと       | 約1.9倍（旧方式の見積もり）                                                                                 | **適用外**（2026-12-08にログイン時の先読みをやめ、フォロー中タブを開いたときだけ取得）                            |

一覧の作品の30秒の覚えの前は、10倍で読み67（表58）、足りる上限は段階0で約2.6倍・段階9で約3.3倍だった。
`448a2148`（一覧の作品を結果的整合性で読む）と`9b4227c3`（作品を開いたときの数の保存）の前は、1,000人の混む時間に読み16、
10倍で読み110（表95）・段階0の書き30で、足りる上限は段階0で約1.6倍・段階9で約2倍だった。

「投稿者名を覚えていないLambda」は、作品ごとに投稿者の行を読み直す場合（新着の1ページで表 12.5→25 RCU、名前での検索の
1回で表 4→16.5 RCU。`test/plaza-author-name-cost-dynamodb-local.test.ts`で測った）。投稿者名を投稿者の行だけに持つ
（`cc88e2bb`）ため、Lambdaが起き直した直後はこちらに近い。

「アプリの起動の`/me/social`」の旧見積もりは、ブックマーク・リポストの本体レコード（各約250バイト）を全件読む前提だった。2026-12-08以降は、移行マーカーがある利用者では約120バイトの時系列キーだけを読むため、旧見積もりの約0.9 RCU/秒は現行方式の測定値として使わない。`test/own-social-lists.test.ts`とDynamoDB Localの容量測定で、新しい読み方の消費量を再計測する必要がある。

「起動のフォロー中のフィードの読み直し」の旧見積もりは、ログイン時にフォロー中の投稿者ごとに作品とリポストの1ページ目を読む
前提だった。2026-12-08以降はこの読みをタブ表示まで遅延し、起動時には発生しない。利用者がフォロー中タブを開く回数・フォロー
人数に応じた負荷は残るため、実際のタブ表示頻度を含めた負荷試験で再計測する。

### 一覧の作品の30秒の覚え

作品広場の一覧（新着・ランキング・検索・投稿者のページ・自分の一覧）が表から読み直す作品を、Lambdaのメモリに30秒覚える
（`src/lib/listWorkCache.ts`）。覚えるのは最大2,000件で、使っていない順に捨てる（1件はメモリで数KB、256 MBの
Lambdaで数MBまで）。外したばかりの作品の印（`recentHides`）は覚えより先に効き、印のある作品は覚えていても強整合性で読み直す
（非公開・止めた作品を覚えから出さない）。このLambdaのクライアントで作品の行を書くと（ブックマーク・編集・非公開など）、その
作品はすぐ忘れる。一覧に出す数（ブックマーク・リポスト・再生）・題は、ほかのLambdaが書いた分だけ最大30秒前の値になりうる。
作品の詳細の画面と書き込みは今までどおり毎回表を読む。

`test/plaza-list-cache-cost-dynamodb-local.test.ts`で、混む時間の一覧の要求を、多くの人が同じ上のページ（新着・ランキングの
1ページ目、よく探される言葉、人気の投稿者）を読む形でLambdaの数（I）に分けて流し、覚えたときと毎回忘れたときの表の読みを
段階9で測った（シナリオの名前は「負荷の倍率-I」）。

| シナリオ | 一覧1回の表の読み（覚えあり、RCU） | 覚えなし |
| -------- | ---------------------------------- | -------- |
| 1x-1     | 5.55                               | 14.00    |
| 1x-2     | 7.16                               | 14.16    |
| 10x-2    | 3.27                               | 13.42    |
| 10x-4    | 4.16                               | 13.67    |
| 10x-8    | 5.14                               | 13.92    |
| 10x-16   | 6.70                               | 14.74    |

1倍は1x-1、10倍は10x-4の値で段階9の見積もりの一覧を置き換えると、混む時間の表の読みは1倍で3.5 RCU/秒（覚えなし5.8）、
10倍で32.0 RCU/秒（覚えなし57.1）、足りる上限は約5.4倍（覚えなし約3.3倍）。10倍の表の読みの内訳は累計ランキング8.0・
作品を開く6.9・新着6.2・週間ランキング2.3・投稿者のページ2.3・ブックマーク2.3・検索2.2・Web 0.6。10倍（表で約33が要る）は
まだ表の読みの19に入らない。残りは一覧の作品ではなく、要求ごとのログインの確かめ（1回約2 RCU）・外した作品の印とブロックの
読み・作品を開く読みで、減らすには、GETのログインの確かめを短く覚える（10倍で約8.6 RCU/秒減る見込み。止めた・消した
アカウントが覚えの間だけ通るので所有者が決める）、覚えを60秒にする、外した作品の印を1つのパーティションにまとめる、などが
残っている。どれか1つだけでは10倍は入らない。

### 段階

| 段階 | `plazaIndexStage` | このデプロイで表に起きること                           | 合計（読み/書き） |
| ---- | ----------------- | ------------------------------------------------------ | ----------------- |
| 0    | `0`               | 何も変わらない（今の本番と同じ。コードだけ新しくなる） | 23/23             |
| 1    | `1`               | `GSI2Lean`を作る（読み1・書き2）                       | 24/25             |
| 2    | `2`               | `GSI2`を消す                                           | 22/23             |
| 3    | `3`               | `GSI4Lean`を作る（1/1）                                | 23/24             |
| 4    | `4`               | `GSI4`を消す                                           | 21/22             |
| 5    | `5`               | `GSI3Lean`を作る（1/1）                                | 22/23             |
| 6    | `6`               | `GSI3`を消す                                           | 21/22             |
| 7    | `7`               | `GSI3AllStatesLean`を作る（1/1）                       | 22/23             |
| 8    | `8`               | `GSI3AllStates`を消す                                  | 21/22             |
| 9    | `9`               | 表の読み15→19、`GSI2Lean`の書き2→5（増やすだけ）       | 25/25             |
| 10   | `10`              | テーブルの書きを15→9へ減らす（索引・読み容量は変更しない） | 25/19             |

どの段階も合計は25以下（`assertCapacityWithinFreeTier`が`cdk synth`で、`test/plaza-indexes.test.ts`が全段階で確かめる）。
段階1〜9は索引を1つずつ作成・削除し、段階10は容量だけを再配分する。CloudFormationは1回の表の更新で索引を1つしか作れず・消せず、
射影も作った後に変えられないので、**段階1〜10はそれぞれ別のデプロイ（10回のCloudFormation更新）**にする。段階10は索引を変更せず、テーブルの書き容量だけを減らす。
2つ以上の段階を1回のデプロイで進めることはできない（試みるとCloudFormationが表の更新で失敗し、スタックを自動で
元に戻す。費用はかからないが何も進まない）。

`GSI2Lean`の書きを最初から2にしてあるのは、段階1の間はブックマークのたびに`GSI2`と`GSI2Lean`の両方へ書き、作るときの
読み込み（backfill）も`GSI2Lean`の書きの割り当てを使うから。本番は所有者のテストデータだけなので、どの段階も数分で
終わる。段階1・3・5・7（同じ役目の索引が2つある間）は書く量が少し増えるので、リリースの前に段階10まで進めておくとよい。

### 初回リリース後の容量監視と拡張方針

2026-12-08の本番確認時点では、東京リージョンのDynamoDBテーブルは`niarim-table`の1つだけ。Provisioned Capacityで、Application Auto ScalingのScalable Target・Scaling Policyは未設定。

- 現在の割り当て：テーブル19 RCU / 9 WCU、6本のGSI合計6 RCU / 10 WCU（`GSI2Lean`が1/5、残り5本は各1/1）。リージョン合計25 RCU / 19 WCU。
- DynamoDBのAlways FreeはStandardテーブルのプロビジョニング済み容量25 RCU・25 WCU/月（リージョン・支払者アカウント単位）。31日間ずっと25 RCUを確保すると18,600 RCU-Hoursで読み込み枠を使い切る。19 WCUは同じ月で14,136 WCU-Hours（76%）。ほかのDynamoDBテーブルを同じリージョンに追加した場合も枠を共有する。
- 2026-12-08 06:03 UTCのFree Tier API値：読み込み実績3,904 / 18,600 RCU-Hours、AWS予測15,128（81.3%）。書き込み実績3,915 / 18,600 WCU-Hours、AWS予測15,170.625（81.6%）。これは12月中に段階的に容量を変更した結果を含む予測で、翌月以降も25 RCUを維持する場合の余裕を示す数字ではない。
- 現在の読み込み合計は無料枠上限いっぱい。索引を削らずに読み込みをさらに増やす場合は、クエリ最適化・読み込み遅延・キャッシュを先に行う。Always Freeの25 RCUを超える必要が出たら、有料Provisioned Capacityへの変更を所有者が承認してから、詰まっているテーブルまたはGSIだけを増やす。
- 既存の負荷モデルでは、10倍シナリオの読み込みは表31 RCUを含む合計40 RCUで、現状の表19 RCUを超える。一方、同じ10倍モデルの書き込み需要15 WCUに対し、現在の19 WCUは4 WCUの余裕がある。10倍まで無料で処理できるという意味ではない。2026-12-08に`/me/social`をコンパクトキー参照へ、フォロー中フィードをタブ表示時取得へ変更したため、その変更を含む最新版の負荷測定で読み込み倍率を更新する。

**容量を増やす判断基準（運用ルール）**：テーブルまたはいずれかのGSIの`ConsumedReadCapacityUnits` / `ConsumedWriteCapacityUnits`が、そのリソースのProvisioned Capacityの70%以上で5分続く、または`ReadThrottleEvents` / `WriteThrottleEvents`が繰り返し1以上になったら、まず該当アクセスパターンを調査し、必要ならそのリソースだけ容量を上げる。70%は早めに見直すための運用目安で、自動拡張の設定ではない。CloudWatchの1分`Sum`で見る場合、現容量での目安は表の読み798・書き378、`GSI2Lean`の読み42・書き210、ほかの各GSIの読み42・書き42。

**費用の境界**：このスタックの`assertCapacityWithinFreeTier()`は合計25 RCU / 25 WCU超を`cdk synth`時点で止める。無料枠を超えて増やすときは、容量上限のガードを意図的に変更し、AWS料金を確認してからデプロイする。On-Demandはこのプロビジョニング済み容量の無料枠対象外なので、予測しにくい急なピークに対する選択肢ではあるが、無料を維持したまま切り替える方法ではない。

### 本番の手順（所有者のAIが上から順に行う）

前提：作品広場の索引の作り直しのコード（`src/lib/plazaIndexes.ts`ほか）を含む`dev_branch`を、段階0のまま
「リリース前の本番手順」の2のとおりにデプロイし終えていること。段階0のデプロイはLambdaのコードだけを変え、表は変えない
（このコードは古い索引しか無い表でも動く）。

**段階1の前に一度だけ**、本番の表が段階0と同じことを確かめる（読み取りだけ）：DynamoDBのコンソールの`niarim-table`
（または`aws dynamodb describe-table --table-name niarim-table`）で、表の割り当てが読み15・書き15、索引が`GSI2`（2/2）・
`GSI3`（1/1）・`GSI3AllStates`（1/1）・`GSI4`（2/2）・`GSI6Scheduled`（1/1）・`GSI7`（1/1）の6つで、どれも射影が`ALL`。
違うときは進めずに所有者へ知らせる（`lib/plazaIndexLayout.ts`の段階0を本番に合わせる必要がある）。
続けて、比べるための答えを保存する（読み取りだけ）。`<URL>`は`ApiFunctionUrl`、`<ID>`は作品のある
投稿者のNIARIM User ID、`<語>`は作品名の一部。

```sh
for p in "works/latest" "works/latest?q=<語>" "ranking/all" "ranking/weekly" "users/<ID>/works"; do
  curl --fail-with-body -s "<URL>/$p" | jq -c '[.works[].workId]'
done > plaza-before.txt
```

段階N（1〜9）ごとに：

1. `backend/cdk.json`の`"plazaIndexStage": N−1`を`N`に変えるだけのコミットを`dev_branch`へpushする（ほかの変更と混ぜない）。
   コミットメッセージは「作品広場の索引の作り直し：段階Nへ進める（上の表のその段階の行）」とし、確かめた結果を書く。
2. この段階だけの変更を`dev_branch`へpushする。Backend CIが成功すると自動デプロイされる。
3. 確かめる（読み取りだけ）：
   - CloudFormationのスタックが`UPDATE_COMPLETE`（`UPDATE_ROLLBACK_COMPLETE`なら下の「失敗したとき」）。
   - DynamoDBのコンソールの`niarim-table`の「インデックス」（または`aws dynamodb describe-table --table-name niarim-table`）で、
     作った索引が`ACTIVE`（`Backfilling`・`CREATING`ではない）、射影が「含める」（`INCLUDE`）で上の表の項目、割り当てが
     上の段階の表のとおり。消した段階では、その索引が一覧から無くなっている（`DELETING`のうちは次の段階へ進まない。
     DynamoDBは同時に1つしか索引を作れず・消せない）。段階9では表の読み19・`GSI2Lean`の書き5。段階10では表の書き9（読み19）・`GSI2Lean`の書き5。
   - 保存した答えと比べる：上の`for`を`> plaza-after-N.txt`で流し、`diff plaza-before.txt plaza-after-N.txt`が空
     （その間にブックマーク・投稿で変わった分だけは違ってよい）。どれも200。
   - CloudWatch Logsの`niarim-api`と`niarim-scheduled-release`に、デプロイの前に無かったエラーが出ていない。
4. 次の段階へは、前の段階を確かめてから進む。段階の間は何日空けてもよい（アプリはどの段階でもそのまま動く）。

段階10では、`backend/cdk.json`の`plazaIndexStage`を`9`から`10`へ進めてデプロイする。表の読み19・書き9、`GSI2Lean`の読み1・書き5、ほかの索引は1/1のままになる。CloudFormationが`UPDATE_COMPLETE`になり、`DescribeTable`で全索引が`ACTIVE`、合計25 RCU / 19 WCUであることを読み取り確認する。書き込み容量は10倍モデルの最大見込み（テーブル7 WCU・GSI2Lean3 WCU・他索引分）15 WCUに対して19 WCUを確保し、4 WCUの余裕を残す。

最後（段階10）の後、下の「`gsi2sk`の食い違いを直すスクリプト」を空回しして、直すものが無いことを確かめる。

**失敗したとき**：CloudFormationは表の更新が失敗するとスタックを自動で前の段階へ戻す（表は変わらず、費用もかからない。
コードは前の段階でも動く）。そのときは`cdk.json`が実際より1つ先の段階を指しているので、原因を直して同じBackend CIを
もう一度流すか、そのコミットを`git revert`してpushする。

- `is not authorized to perform: dynamodb:UpdateTable`など：CDKの実行ロール
  （`cdk-hnb659fds-cfn-exec-role-368601349794-ap-northeast-1`）にDynamoDBの権限が足りない。このリポジトリにはその
  ロールのDynamoDBの権限の記録が無い（Lambdaのように名前ごとに絞っているかは分からない）。エラーに出た操作を
  `arn:aws:dynamodb:ap-northeast-1:368601349794:table/niarim-table`と`…/table/niarim-table/index/*`に許してから
  流し直す。新しいLambda・SSM・IAMはこの作り直しでは増えないので、それ以外の権限は要らない。
- `LimitExceededException`（同時に作れる・消せる索引は1つ）：前の段階の索引がまだ`CREATING`・`DELETING`。
  `ACTIVE`になる・無くなるのを待って流し直す。

**戻すとき**：`plazaIndexStage`を1つ前の段階へ戻すコミットをpushしてデプロイする（戻すのも1回に1段階）。消した段階から
戻すと古い`ALL`の索引を作り直す（作り直しの書き込みはその索引の割り当ての中で、費用はかからない）。段階10から9へ戻すと
テーブルの書き容量が9から15へ戻る。段階9から8へ戻すと割り当てを減らす（DynamoDBは1日に27回まで減らせる）。**コードそのものを前へ戻す（このコードのコミットを`git revert`する）
ときは、先に段階0まで1段階ずつ戻すこと**：前のコードは古い索引の名前しか読まない。

**費用**：0円。索引の作成の読み込みと、2つの索引がある間の書き込みは、その索引の割り当て（25の中）で行う。索引の
保存の量は25 GBの枠に比べてわずか。割り当ての合計はどの段階も25以下。

### 確かめたこと（2026-12-04、AWSは呼んでいない）

- `test/plaza-indexes.test.ts`：全段階の合計が25以下で、どの割り当ても1以上。段階0が今の本番の索引と割り当て、最後が
  測った割り当て。1つの段階で変わるのは索引1つか増やすことだけ。最後の段階の索引が`PLAZA_INDEXES`の項目をそのまま写し、
  ブックマーク等で変わる数を写さない。索引から読んだ項目は`PlazaIndexEntry`の型で写した項目に限られる
  （`youtubeStatusCheck.ts`のように`WorkItem`として扱う所は型で守られないので、試験で見張る）。`queryPlazaIndex`が新しい索引の無い間・作っている間は古い索引を読み、古い索引が
  無くなった後は新しい索引だけを読むこと。
- `test/plaza-index-move-dynamodb-local.test.ts`（DynamoDB Local）：作品を入れた表で、段階1から最後までDynamoDBの
  表の更新を1つずつ行い（索引の作成・削除・割り当ての変更）、各段階で新着・検索・ランキング・投稿者のページ・本人の一覧が
  段階0と同じ答えを返すこと。
- 作品広場の早送りの試験（ローカルの作品広場、`NIARIM_PLAZA_INDEX_STAGE=0`と`9`）：どちらも見込みの計算と全部の
  ランキング・検索・新着・投稿者のページが一致した。
- DynamoDB Localのほかの通しの試験（投稿・ブックマーク・通報・非表示・アカウント削除・投稿者名・横画面/縦画面・
  YouTubeの確認と割り当て・ミッション）を段階0と9の両方で流した。縦画面の新着は、新着の索引から`isShort`を外すと
  段階9で`test/plaza-ranking-sides-dynamodb-local.test.ts`が落ちる（写す項目の見落としはこの試験で見つかる）。
- `test/youtube-status-check.test.ts`：毎日のYouTubeの確認が、旗の変わらない作品に旗を書かず、外れた旗を外すこと
  （`queryPlazaIndex`はどの段階でも写した項目しか返さないので、旗を写さないと3件が落ちる）。
- 合成したテンプレート：段階0は今の`dev_branch`と同じ、段階Nは段階N−1と表の1か所だけが違う。

## 表の中身の手入れ（2026-12-04の監査）

**消える期限（TTL）**：表の`ttl`属性（秒、CDKの`timeToLiveAttribute: "ttl"`）。期限の過ぎた項目はDynamoDBが
数日以内に消す（消すのに容量は使わない）。期限で消えるのは次の項目で、どれも書くときに`ttl`を付けている
（作品広場の早送りの試験の`itemSizes`が、種類ごとに`ttl`の付いた数を数える）。

| 項目                                                                    | 消えるまで                              | 書く所                                                                                                 |
| ----------------------------------------------------------------------- | --------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| 期間別のブックマークの数（`BOOKMARK_PERIOD_SCORE`）                     | 日3日・週14日・月62日・年400日          | `src/lib/periodBookmarkRanking.ts`                                                                     |
| 投稿の予約（`POST_RESERVATION`）・1日の投稿数・通報の数                 | 3日・その日の終わりの後・数える期間の後 | `postReservation.ts`・`quota.ts`・`reportQuota.ts`                                                     |
| 作品広場の通知（重複よけ・お知らせ）・運営からのお知らせ                | 1日・30日・30日                         | `communityNotifications.ts`・`moderationNotices.ts`                                                    |
| 通報メールの間隔・運営の1日の数                                         | 間隔＋1時間・その日の後                 | `src/lib/moderationNotify.ts`                                                                          |
| 端末の通知のトークンと持ち主                                            | 180日（使うたびに延びる）               | `src/lib/push.ts`                                                                                      |
| 報酬広告のセッション・受け取りの記録・1日の数・国ごとの1日の数          | 期限＋8日・受け取りの記録の期間・40日   | `src/api/routes/rewardedAd.ts`ほか                                                                     |
| オパールのクーポンの入力回数                                            | 2時間                                   | `src/api/routes/opalGifts.ts`                                                                          |
| お問い合わせ（`INQUIRY`。フォームとメールの写し〔`source: "mail"`〕）   | 受け取ってから365日                     | `src/api/routes/inquiries.ts`（前からある行は「お問い合わせの保存期間」の手順で足す）                  |
| YouTube Data APIの1日の使った量（`YOUTUBE_QUOTA_DAY`）                  | その日（太平洋時間）の終わりの3日後     | `src/lib/youtubeQuotaBudget.ts`                                                                        |
| アカウント削除の作業・境目・終わった印                                  | 2時間・2時間・24時間                    | `src/batch/accountErasure.ts`                                                                          |
| 外したばかりの作品の印（`RECENT_HIDES#{時}`、作品広場の一覧の読み直し） | その時間の終わりの1日後                 | `src/lib/recentHides.ts`（書くのは`niarim-api`・`niarim-scheduled-release`・`AccountErasureFunction`） |
| フォロー中のフィードの変化（`FEED_CHANGES#{日}`）                       | 書いてから1日                           | `src/lib/feedChanges.ts`（書くのは`niarim-api`・`niarim-scheduled-release`・`AccountErasureFunction`） |

**期限を付けずに残すもの**（わざと）：作品（`WORK`）・作品の墓標（`WORK_TOMBSTONE`、消した動画をもう一度
登録させないため）・ブックマーク・リポスト・フォロー・ブロックの記録（利用者が消すかアカウントの削除で消える）・
ミッションの記録（`MISSION_ACTIVITY_V1`・`MISSION_NOTICE_DEDUPE_V1`、段の数で上限がある）・オパールの履歴
（`COIN_HISTORY`、読むのは1回50件まで）。

**自分の一覧のページ送り**（`GET /me/bookmarks`・`/reposts`・`/following`・`/followers`と`GET /me/social`、
2026-12-04）：以前は前の3つが一覧を全部返し、作品・相手を1件ずつ強整合性で読んでいた（ブックマーク300件で1回約300 RCU、
1 MBを超える分は黙って切れた）。今はどれも`limit`（1〜25、既定25。範囲の外は400 `INVALID_PAGE_SIZE`）と`cursor`
（前のページの`nextCursor`。最後のページは`null`）で1ページずつ返す。

- ブックマーク・リポストは新しい順（同じ時刻は作品IDの逆順）。カーソルは前のページの最後の記録（時刻と作品ID）で、位置では
  ないので、ページの間に足した記録は先頭に入り、外した記録は抜けるだけで、残った記録は重ならず飛ばない。別の一覧・別の人の
  一覧のカーソルは400 `INVALID_PAGE_CURSOR`。記録のキーは作品IDの順（`BOOKMARK#{workId}`・`REPOST#{workId}`）なので、
  1ページごとに本人の記録を全部結果整合性で読み（1件約250バイト、4 KBに16件で0.5 RCU。1 MBごとに読み続ける）、並べてから、
  そのページの作品（25件まで）と投稿者だけを読む。リポストのページは、リポストした人の今の名前（`channelName`）も返す。
- フォロー中・フォロワーはアカウントIDの順で、カーソルは前のページの最後のアカウントID。1回のQuery（`Limit` 26）で
  そのページの記録だけを読み、相手のアカウントを1回のBatchGetで読む。フォロー中は強整合性（外した直後の一覧に残さない）、
  フォロワーは結果整合性。
- `GET /me/social`は、アプリがカードに付ける印（ブックマーク済み・リポスト済み・フォロー中）のためのIDだけを返す
  （`{userId, bookmarks: [作品ID], reposts: [{workId, repostedAt}], following: [アカウントID]}`。作品もアカウントも読まない）。
  3つの一覧の記録を強整合性で読む（切り替えた直後に起動し直したアプリが古い印から始めないため）。アプリは起動とログインの
  後にこれを1回読み、名前や作品の要る一覧の画面だけが上のページを読む。

測った値（`test/plaza-social-lists-cost-dynamodb-local.test.ts`、ブックマーク60・リポスト60・フォロー中40・フォロワー40、
投稿者名を覚えていないLambda、表のRCU）：

| 読むもの                 | 以前                                                | 今（1ページずつ） |
| ------------------------ | --------------------------------------------------- | ----------------- |
| ブックマーク             | 1回で全部：42                                       | 24.5・24.5・16    |
| リポスト                 | 1回で全部：37.5                                     | 20.5・20.5・12    |
| フォロー中               | 1回で全部：25                                       | 16.5・10.5        |
| フォロワー               | 28・17.5（前からページ送り）                        | 15.5・10          |
| アプリの起動（印のため） | 上のブックマーク・リポスト・フォロー中を全部：104.5 | `/me/social`で12  |

**時刻の順のキー**（2026-12-04）：ブックマーク・リポストの記録ごとに、同じ本人の区画へ時刻の順のキー
（`BOOKMARK_TIME#{時刻}#{workId}`・`REPOST_TIME#{時刻}#{workId}`、約120バイト、GSIの属性なし）を、記録と同じトランザクションで
書き・消す（記録は時刻を持つので、外すときにキーが分かる。記録の削除は記録した時刻が同じときだけ）。ページは新しい順のキーを
1回のQuery（`Limit` 26、結果整合性）で読み、そのページの作品と投稿者だけを読むので、記録の数によらない。記録そのものは残す
（切り替えと`/me/social`は作品IDで探す）。キーを持たない以前の記録があるうちは、表の印（`OWN_LIST_TIME_KEYS`/`META`、
下の「リリース前の本番手順」の2の6で`scripts/backfill-own-list-time-keys.mjs`が書く）が無いので、今までどおり全部の記録を
読む（何も抜けない。印が無いことは60秒覚え、有ることはLambdaが動いている間覚える）。アカウント削除はキーも消す。
ブックマーク・リポストの切り替えは、トランザクションの項目が1つ増えるので表の書きが約2 WCU増える（1 KB以下の項目は
トランザクションで2 WCU。DynamoDB Localの答えるトランザクションの量は項目の数どおりではないので、ここは計算の値）。
索引には書かないので`GSI2Lean`は変わらない。

1ページの表の読み（`test/own-list-time-keys-dynamodb-local.test.ts`、段階9/10と同じ索引構成、作品を覚えていないLambda、25件のページ）：

| 記録の数                                    | キーを使う前（全部の記録を読む） | キーを使った後 |
| ------------------------------------------- | -------------------------------- | -------------- |
| ブックマーク60件                            | 18.5・18・10.5                   | 18・17・9.5    |
| リポスト60件                                | 16.5・16・8.5                    | 15.5・15・7.5  |
| ブックマーク1,000件（1ページ目・2ページ目） | 38・38                           | 17・17         |
| リポスト1,000件                             | 36・35.5                         | 15.5・15       |

`/me/social`は起動・ログイン後に1回読む。2026-12-08の最適化後は、ブックマーク・リポストの状態IDを、移行済みの`BOOKMARK_TIME#`・`REPOST_TIME#`キーから強整合性で読む（各キー約120バイト）。時系列キーの移行マーカーが無い場合は、従来どおり本体レコードを強整合性で読むため、旧データを欠落させない。フォロー中IDは引き続き本人の`FOLLOWING#`レコードから読む。アプリはSNS状態の同期に成功した後、フォロー中フィードを自動では読まず、利用者がフォロー中タブを開いたときだけ取得する。作品広場のタブ・ブックマーク一覧は、未読・失敗時だけ同期を再試行する（`test/community_social_once_per_session_test.dart`）。

**フォロー中のフィードの変化**（`GET /me/feed-changes`、2026-12-04）：アプリのフォロー中のタブは、フォロー中の投稿者ごとに
作品の1ページ（`/users/{id}/works`）とリポストの1ページ（`/users/{id}/reposts`）を読んで並べる。以前は読み直すたびに全部の
ページを読んでいた（フォロー50人で100要求）。今は、フォロー中のページを変える書き込みの後に`noteFeedChanges`
（`src/lib/feedChanges.ts`）が小さな行（`FEED_CHANGES#{UTCの日}`/`{時刻}#{乱数}`、約150バイト・1 WCU・GSIの属性なし・
`ttl`で書いてから1日）を書き、アプリはセッションの2回目からの読み直しで、前に読んだ時刻からの変化だけを聞いて、変わった
ページだけを読む。

- 変化として書くもの：作品が投稿者のページに載る（投稿・予約公開・公開に戻す・隠した作品を戻す）・題・タグ・縦横や
  キッズ向け・年齢制限の旗・リポストの付け外し・名前やアイコンの変更・アカウント削除（そのアカウントのリポスト）。
  作品を隠す・外すのは前からの`RECENT_HIDES`の印（`src/lib/recentHides.ts`）を読む。ブロックは行にせず、見る人の
  まわりのブロック（両向き）の要約を返して比べる。書けなくても元の要求は失敗させない（次のセッションの最初の読みで拾う）。
  フォロー中のページを変える書き込みを足すときは、その後に`noteFeedChanges`を呼ぶ（`test/feed-changes.test.ts`がソースを
  走査する。統計の掃引の索引の修復だけは除く）。
- 返事：`{asOf, complete, blocks, authors, reposters, renamed, works}`。アカウントと作品はSHA-256の先頭16桁のハッシュだけで、
  フォローしていない人のIDは返さない。`since`の60秒前から読む（一覧の作品の覚え〔30秒〕と結果整合性の遅れより長い）。
  `since`が無い・形が違う・6時間より古い・5分より先、または変化が2,000件を超えるときは`complete: false`で、アプリは
  全部を読む。404・5xx・形の違う返事・ブロックの要約が変わったときも全部を読む（前の版のサーバーでも動く）。
- アプリ（`CommunityService.refreshFollowingFeed`）はセッションの間だけ投稿者ごとの1ページ目を覚える。2026-12-08以降は、ログイン時の`loadSocial`ではフィードを読まず、利用者がフォロー中タブを開いた時点で最初のページを読む。以後は変化したページだけを読む。フィードの中身と順は全部を読んだときと同じ
  （`test/community_following_feed_changes_test.dart`）。フィードにしか出ていない作品の数（ブックマーク・リポスト・再生）は、
  そのページを最後に読んだときのままのことがある（ほかの一覧・作品の詳細は今の数）。
- アカウント削除は、そのアカウントを名指す変化の行（`feedUserId`）も消す（`plaza-e2e-erasure`）。

1回の読み直しの読み（`test/plaza-feed-changes-cost-dynamodb-local.test.ts`、段階0と9で同じ値（段階10はテーブル書き容量だけ変更）。表＋索引＋空の読みの最低額
〔DynamoDB Localは何も返さないQuery・GetItemを0と答えるので、AWSの最低額0.5・1を足した〕、書き込み0）：

| フォロー中 | 新しい投稿 | 以前（全部のページ） | 今（2回目から） |
| ---------- | ---------- | -------------------- | --------------- |
| 50人       | 0件        | 492.5（100要求）     | 5.5（1要求）    |
| 50人       | 1件        | 492.5                | 12.5（2要求）   |
| 50人       | 10件       | 493.5                | 74.5（11要求）  |
| 300人      | 0件        | 2,961.5（600要求）   | 4.5（1要求）    |
| 300人      | 1件        | 2,961.5              | 11.5（2要求）   |
| 300人      | 10件       | 2,962.5              | 74.5（11要求）  |

セッションの最初の読みは全部を読むので、以前より変化の1要求分（3 RCU）多い。関係の無い変化が500件あると今の読みは
11.5（1件約0.015 RCU。上限の2,000件で約30 RCU）。変化の書き込みは1件約1 WCU（1日に使う人1,000人のモデルで混む時間に
約0.02 WCU/秒）。全部のページを読むのは投稿者1人あたり約9.9 RCU（2要求。ほとんどがログインの確かめ・外した作品の印・
空の読み）で、セッションの最初の読みは容量のモデルに入っていない（「作品広場の索引の作り直し」の「測った値」の見積もり）。

**期間別のブックマークの区画**（`BOOKMARK_PERIOD#DAILY#<日>`など）：表のキーは作品・期間・窓ごとなので
表に熱い区画は無い。GSI2の区画はその日（週・月・年）の全部のブックマークが1つの区画に集まるが、
1区画の上限（1,000 WCU/秒）に対して10倍の利用でも1秒に1回足らず。気にしなくてよい。

**毎時の統計の掃引（`niarim-stats-sweep`、`src/batch/statsSweep.ts`）**：YouTube APIの開発者ポリシー（III.E.4）で、
APIキーで取った再生回数・高評価数・コメント数は30日以内に取り直すか消す。作品を開いたときの取り直し（`playback-status`）で
足りない分を、この掃引が受け持つ。

- 作品ごとに小さな印（`STATS_DUE`／`<次に見る時刻>#<作品ID>`、GSIの属性なし、約100バイト。`src/lib/statsDue.ts`）を持ち、
  1時間ごとの実行は時刻の来た印だけを`Query`で読む（表全体は読まない）。次に見る時刻は、数を取った時刻の29日後と、
  数を消す期限（29日目の23時・日本時間）の6時間前の早い方。数の無い作品は1週間ごと。
- 時刻の来た作品は49件ずつYouTubeに聞き（公開状態の呼び出しには参照の動画も足す）、数と時刻を書いて印を次の時刻へ移す。
  取り直せないまま期限を過ぎた数は消す。
  作品詳細を開いたときは、再生可否確認と同じYouTube応答の統計を使う（追加ユニットなし）。数値が変わっていれば10分待たずに保存し、変化した項目だけを書き換える。数値が同じ場合は数値を再保存せず、30日以内の保持を守るための取得日時（lastFetchedAt）だけを24時間ごとに更新する。5分キャッシュにはYouTube応答の取得完了時刻を保持し、別Lambdaが保存した新しい結果を古いキャッシュで上書きしない。
  作品を開いたときに取り直していれば、YouTubeには聞かずに印を移すだけ（開いたときの取り直しは印を動かさない）。
  予約公開を待っている作品は聞かない（期限を過ぎた数だけ消す）。
- 公開状態は公開と限定公開の間でだけ写す（非公開にする・戻すのは毎日の確認と予約公開）。限定公開の作品はランキングに
  出ないので、限定公開に変える前に`lib/recentHides.ts`へ印を付ける（一覧の結果整合性の読みに残らないように）。
- 時刻の来た印が無い実行だけ、28日ごとに表を`Scan`で一巡し、どの作品にも印を書き直し（無い・壊れた印も直る）、公開中の
  作品の欠けた索引のキーを直す。一巡は何回かの実行に分かれ、続きの位置を表に残す。印が2つある作品は、次に見たときに
  1つにする。
- 読み書きは一定の速さ（表の読み2 RCU/秒・書き2 WCU/秒・索引1つに0.5 WCU/秒、10秒分まで貯める）に抑え、1回の実行は
  240秒まで。残りがあれば続きの実行を始める（12回まで。それ以上は次の時間）。実行は表の借り
  （`BATCHSTATE#STATS_SWEEP`／`STATE`）で重ならない。失敗した作品の印は時刻の来たまま残り、次の実行がやり直す。
- 投稿（`POST /works`）は作品より先に印を書く（作品の書き込みが失敗して残った印は、掃引が見つけて消す）。
- 作品広場になく、どのGSI6の区画にも入っていない作品（`YOUTUBE_UNPUBLISHED`の区画ができる前に非公開にした作品）の動画が
  YouTubeで削除されていれば、毎日の確認と同じ決まりで消す（「YouTubeで削除された動画の作品を消す」の「作品広場にない作品」）。

**量**（`test/stats-sweep-cost-dynamodb-local.test.ts`でDynamoDB Localに作った表で測った。作品1件に約250バイトのほかの
項目20件、数は過去29日に散らばって取った状態から、最初の実行と28日分の毎時の実行。「前」は同じ表を印の前の掃引
〔表全体を25件ずつ`Scan`し、1ページごとに自分を呼ぶ〕で1時間読んだ値。10,000作品と1年後は、1,000作品で測った
1件あたりの量からの見積もり）：

| 表                                         | 前：読み（RCU/秒） | 前：掃引の呼び出し/月 | 後：読み（RCU/秒） | 後：書き（WCU/秒） | 後：掃引の呼び出し/月 |
| ------------------------------------------ | ------------------ | --------------------- | ------------------ | ------------------ | --------------------- |
| 1,000作品（約2.1万項目、測った）           | 0.25               | 約61万                | 0.0006             | 0.0022             | 約730                 |
| 10,000作品（約21万項目、見積もり）         | 2.5                | 約600万               | 0.0063             | 0.017              | 約750                 |
| 1年後（約2.9万作品・約59万項目、見積もり） | 6.5                | 約1,700万             | 0.017              | 0.047              | 約790                 |

- 1作品あたり：取り直し1回で表の読み約0.75 RCU・書き3 WCU（作品・印を消す・印を書く）・一覧の索引1つに1 WCU（段階0。
  数だけが変わる書き込みは、段階9の写す項目を絞った索引には書かない）、一巡で表の読み1項目あたり約0.038 RCU・作品1件に約1 WCU。何もしない実行は
  借りの2 WCUだけ。
- 1年後の見積もり（1日に使う人1,000人のモデル。作品は1日約80件ずつ増える）：取り直しは月約3万件、表の読みは月約4.5万 RCU
  （0.017 RCU/秒）、書きは月約12万 WCU（0.047 WCU/秒）、索引1つに約0.012 WCU/秒。1時間の取り直し（約42件）は約74秒。
  一巡は約4時間（約61回の実行）。Lambdaは月約1.7万GB秒。
- 表の変更の流れ（DynamoDB Streams）のLambdaは、数を書くたびに1回呼ばれる（作品の`MODIFY`は全部通す絞り込みのため。
  1年後で月約3万回）。印の前の掃引も同じだけ数を書いていたので、ここは変わらない。
- 上限：取り直しは1時間に段階0で約1,440件（作品の数で約100万）、段階9で約1,920件（約130万）まで（索引の書きの速さで
  決まる）。一巡は時刻の来た印が無い実行でだけ進むので、取り直しが期限に遅れることはない。
- 測り直し方：
  `NIARIM_PLAZA_E2E_DYNAMODB=http://127.0.0.1:8000 NIARIM_STATS_SWEEP_COST=1 NIARIM_STATS_SWEEP_COST_WORKS=1000,10000 NIARIM_STATS_SWEEP_COST_REPORT=/tmp/sweep-cost.jsonl npx vitest run test/stats-sweep-cost-dynamodb-local.test.ts --testTimeout=14400000`
  （`NIARIM_PLAZA_INDEX_STAGE`で索引の段階を選ぶ。1,000作品で数分。10,000作品は約21万項目を表に書くだけで1時間を超える）。

**`gsi2sk`の食い違いを直すスクリプト**：`scripts/repair-work-index-keys.ts`（既定は何も書かず数えるだけ）。
古いサーバーが残しうる3つ（`gsi2pk`の無い`gsi2sk`〔アカウント削除がその作品で毎分失敗する〕・ランキングに
いるのにブックマーク数と違う`gsi2sk`・`gsi2pk`があるのに`gsi2sk`が無い）を、読んだ値を条件にした更新で直す
（途中で変わった作品は飛ばして報告する）。索引のキーが片方だけの作品は報告だけ。表を1回だけ読み、
既定で1秒5 RCUまでに抑える（`--read-units=N`）。

## 作品広場をローカルで動かして確かめる（時間を早送りするランキングの試験）

AWS・Google・YouTubeに一切つながずに、本物のhandlerをDynamoDB Localで動かす試験。表・GSI・環境変数・
Streamsの絞り込みはCDKのスタックを手元で合成して読む（`test/e2e/stack.ts`、AWSは呼ばない）。Googleの
IDトークンは手元の鍵で署名し、YouTube・FCM・Resendはプロセスの中の偽物が答える（`test/e2e/localPlaza.ts`）。
`NIARIM_PLAZA_E2E_DYNAMODB`が無いときは飛ぶ（CIの`npm test`では動かない）。

```sh
docker run -d --rm --network host --name plaza-ddb amazon/dynamodb-local:latest \
  -jar DynamoDBLocal.jar -inMemory -sharedDb -port 8701
cd backend
NIARIM_PLAZA_E2E_DYNAMODB=http://127.0.0.1:8701 npx vitest run test/plaza-ranking-boundaries-dynamodb-local.test.ts
# 何週間分を早送りする作品広場（NIARIM_PLAZA_SIM_SCALE=smoke|ci|realistic、既定ci＝8日で約5分）
NIARIM_PLAZA_E2E_DYNAMODB=http://127.0.0.1:8701 NIARIM_PLAZA_SIM_SCALE=ci \
  NIARIM_PLAZA_SIM_REPORT=/tmp/plaza-sim.json npx vitest run test/plaza-ranking-sim-dynamodb-local.test.ts
docker stop plaza-ddb
```

- `plaza-ranking-sim-dynamodb-local.test.ts`（`test/e2e/rankingSim.ts`）：時計を1分ずつ進め、利用者が投稿
  （予約→アップロード→登録、予約公開・限定公開・非公開も）・ブックマークと解除・リポスト・フォロー・タグの
  追加/削除/名前の変更/ロック・公開/非公開の切り替え・縦横とAIの申告と題の変更・通報（3人で一時非掲載）・
  管理の対応不要/非掲載/戻す（3回で投稿停止）・削除・ブロックをする。1分ごとの予約公開の処理（ときどき
  抜ける・2回同時に届く）とStreamsの処理も本番と同じに動かす。別に作った見込みの計算と、全部のランキング
  （日・週・月・年・累計、ログインした人と、投稿者をブロックした人・投稿者にブロックされた人。この2人は
  `GET /ranking/visibility`も比べる）・タグと題の検索・新着・投稿者のページ・本人の
  一覧を3時間ごとと日本時間の0時の前後で比べ、1つでも違えば落ちる。DynamoDB Localが答える消費キャパシティを
  要求の種類ごとに`NIARIM_PLAZA_SIM_REPORT`へ書く。
- `plaza-ranking-boundaries-dynamodb-local.test.ts`：0時をまたぐ次のページ、時計が少し遅れたサーバーでの
  ブックマークの解除、非公開にする操作と同時のブックマーク、通報から戻った作品の並び、短いページの読む量、
  同時のミッションの受け取り。
- `plaza-ranking-missions-dynamodb-local.test.ts`：ランキングのミッション（「ランキングのミッション」の節）。APIで付けた
  ブックマークから、毎分の処理と同じ確定（`LocalPlaza.rankingSettlementTick`）で日本時間の日・週・月の期間を閉じ、HTTPで
  受け取る。期間の最後の瞬間・時計の遅れ・初めて動いたとき・抜けた／重なった毎分の処理・ランキングに出ない作品・削除中の
  アカウント・同時の受け取り・フラグが`"false"`の間を確かめ、1分の処理の読み書きの量を測る（`test/e2e/COVERAGE.md`のK1・K2）。
- `plaza-ranking-notices-dynamodb-local.test.ts`：横画面・縦画面の作品をAPIでブックマークし、日が閉じた後の確定で
  順位に入った作品の持ち主だけに、アプリのお知らせ1つとプッシュ1つ（期間・その側の順位・側・作品へのリンク）が届く
  こと、通知を切った端末・下限に届かない作品・確定し直し・ストリームの渡し直しで増えないことを確かめ、書き込みの量を測る。
- `plaza-ranking-sides-dynamodb-local.test.ts`：横画面・縦画面の作品をAPIでブックマークし、`side`で分けたランキングと
  新着、各作品の`rankingPlace`（同じ数は同じ番号、ブロックしても詰めない）が、日が閉じた後の確定の順位と同じことを
  確かめ、縦画面の短いページの読む量を測る。


## Lambdaの急増時上限（課金暴走の抑制）

- 公開API（niarim-api）は予約同時実行数10。上限を超える同期リクエストはスロットリングされる。API本体とDynamoDB Streamsの処理は同じ関数なので、急増時はStreamsの処理も遅れる場合がある。
- 通報処理・予約公開・アカウント削除・統計掃引・問い合わせメール取得・広告売上集計は、それぞれ予約同時実行数1。定期実行やStreams処理が重複して同時に増えることを防ぐ。
- これはLambdaの同時実行数を抑える安全弁であり、月額料金のハード上限ではない。実行回数が長期間増え続ければ従量料金は発生し得る。AWS SettingsのSpend limit（プロジェクトの支出上限）も別途有効化すること。Spend limitはAWS側でプロジェクト全体を一時停止する制御で、最小設定額や対象プロジェクトの条件がある。
- 上限を上げる際は、AWSの実測メトリクス（ConcurrentExecutions、Throttles、Duration）とDynamoDBのスロットリングを確認し、所有者の費用承認を得てから変更する。CDK側の値も必ず同時に更新する。

## 監視アラームと復旧（2026-12-17）

現状（コードで確認した範囲）:

- CloudWatch アラームは既存 9 個（下記）で、SNS 通知は無かった。ログ保持は全 Lambda で
  1 か月（`FUNCTION_LOG_RETENTION`）。同時実行上限は API 10・他 1。
  公開読み取り等のレート制限は `src/lib/rateLimit.ts`。
- DynamoDB は削除保護あり・スタック削除時 RETAIN。ただし
  ポイントインタイム復旧（PITR）は無効で、オンデマンドバックアップも
  無い。PITR は保存量に応じて月 $0.20/GB 程度、オンデマンド
  バックアップも保存量課金のため、$0 方針では有効化しない
  （有効化は所有者の費用判断。表が小さい間は月数セント〜数十セント
  程度の見込みだが、将来の保存量で増える）。
- 通知ストリーム失敗用 S3 バケットは 7 日で失効、バージョニング無し。

アラームの有効化（コードは `lib/monitoring.ts`）:

2026-12-17 に所有者がコンソール（ap-northeast-1）で既存アラームを
確認したところ 9 個（DynamoDB 関連 7 個、広告収益 Lambda 関連 2 個）
だった。Always Free は標準アラーム 10 個まで（11 個目から
月 $0.10/個）のため、追加は 1 個だけとし、公開 API のエラー
アラーム（5 分で 3 件以上）＋ SNS メール通知
（support@miranima-studio.com）を `cdk.json` の context
`monitoringAlarmsEnabled=true` で有効化済み。合計 10 個で無料枠内。

- デプロイには CDK の CloudFormation 実行ロール
  `cdk-hnb659fds-cfn-exec-role-368601349794-ap-northeast-1` へ、
  SNS トピック `niarim-monitoring-alerts` とアラーム
  `niarim-api-errors` だけを対象にした次のインラインポリシーが必要
  （2026-12-17 の初回デプロイは `SNS:GetTopicAttributes` の
  AccessDenied で失敗し、スタックはロールバックした。アラーム
  アクション用の `AWS::SNS::TopicPolicy`（CloudWatch への Publish
  許可）も同じデプロイで作られるため、`AddPermission` /
  `RemovePermission` も含めている）:

  ```json
  {
    "Version": "2012-10-17",
    "Statement": [
      {
        "Sid": "MonitoringSnsTopic",
        "Effect": "Allow",
        "Action": [
          "sns:CreateTopic", "sns:DeleteTopic",
          "sns:GetTopicAttributes", "sns:SetTopicAttributes",
          "sns:Subscribe", "sns:Unsubscribe",
          "sns:GetSubscriptionAttributes", "sns:SetSubscriptionAttributes",
          "sns:ListSubscriptionsByTopic",
          "sns:AddPermission", "sns:RemovePermission",
          "sns:TagResource", "sns:UntagResource", "sns:ListTagsForResource"
        ],
        "Resource": [
          "arn:aws:sns:ap-northeast-1:368601349794:niarim-monitoring-alerts",
          "arn:aws:sns:ap-northeast-1:368601349794:niarim-monitoring-alerts:*"
        ]
      },
      {
        "Sid": "MonitoringApiErrorsAlarm",
        "Effect": "Allow",
        "Action": [
          "cloudwatch:PutMetricAlarm", "cloudwatch:DeleteAlarms",
          "cloudwatch:DescribeAlarms",
          "cloudwatch:TagResource", "cloudwatch:UntagResource",
          "cloudwatch:ListTagsForResource"
        ],
        "Resource": "arn:aws:cloudwatch:ap-northeast-1:368601349794:alarm:niarim-api-errors"
      }
    ]
  }
  ```

- SNS のメール購読確認メールが support@ へ届くので、リンクを開いて
  確認する。確認しないと通知は届かない。
- テスト通知は SNS トピック `niarim-monitoring-alerts` から
  「メッセージの発行」で 1 通送り、受信を確認する。
- 既存アラームが増えて合計が 10 個を超える場合は、context を
  外して再デプロイする（アラームとトピックが消える）。
- 将来枠が空いたら足す候補（優先順。追加前に既存と重複しないか
  確認。DynamoDB 系は既存 7 個に含まれる可能性が高い）:
  API スロットル、通報処理エラー、分ごと処理エラー、メール取得
  エラー、統計掃引エラー、表の読みスロットル、表の書きスロットル。
  理由の詳細は `lib/monitoring.ts` 冒頭コメント。

復旧手順（無料でできる範囲）:

- コード起因の障害: 問題のコミットを `git revert` して dev_branch へ
  push し、Backend CI のデプロイで戻す。Lambda のバージョン発行は
  していないため、コンソールからの即時ロールバックはできない。
- 誤ってスタックを消した場合: 表と失敗用バケットは RETAIN で残る。
  CDK を再デプロイし、表名 `niarim-table` が既存と衝突する場合は
  既存表を import するか、表名を合わせてから進める。SSM パラメータ
  （モデレーション・問い合わせ・YouTube キー等）はスタック外で
  所有者が作ったものなので残る。値の一覧はこの README の各節参照。
- データ自体の破損・誤削除: バックアップが無いため現状は復旧
  できない。これが最大の残リスク。無料の代替は、表の Scan エクス
  ポートを定期実行して保管することだが、読み容量（無料枠 25 RCU）を
  圧迫し、保管先の費用・個人情報の扱いも決める必要があるため未実装。
  利用者が増えたら PITR の有効化を費用承認のうえで検討する。
- 復旧訓練（無料）: 四半期に 1 回、(1) アラームのテスト通知、
  (2) revert による戻し手順の机上確認、(3) SSM パラメータ名と
  担当アカウントの一覧が README と一致するか、を確かめる。

## App Check の段階強制（2026-12-17）

アプリ（Android）は Play Integrity のトークンを
`x-firebase-appcheck` ヘッダーで送る。バックエンド
（`src/lib/appCheck.ts`）は既定で観測のみ: 署名・発行元・宛先・
期限を検証し、ルート署名×結果（valid / missing / invalid /
unavailable）を 60 秒に 1 行の集計ログ
`{"appCheck": {"POST /reports|valid|observed": 12, ...}}` に出す。
遮断はしない。トークン自体はログに出さない。

観測データの見方:

- CloudWatch Logs（`/aws/lambda/niarim-api`）で `"appCheck"` を検索し、
  ルートごとに valid の割合を見る。missing が多いルートは、古い
  アプリ・Windows・Web・スクリプトからの呼び出しが混ざっている。
- Firebase コンソール（App Check）の指標でも、検証済み/未検証の
  リクエスト割合を確認できる（ただし自前バックエンドへの分は
  上のログが正）。

強制を始める条件（すべて満たしてから、1 ルートずつ）:

1. 対象ルートで、直近 14 日以上の観測で valid が 99% 以上
   （missing / invalid は合わせて 1% 未満）で安定している。
2. Windows 版・Web の扱いが決まっている。現時点でトークンを
   付けられるのは Android アプリだけなので、共有ルートを強制すると
   Windows 利用者を遮断する。Windows 側の attestation 手段を用意
   するか、そのルートを Android 専用にするか、遮断を許容するかを
   先に決める。
3. 誤遮断時の即時無効化（下記）を一度試してある。

最初の候補は、濫用されやすく、正規利用がアプリ中心の書き込み
（例: `POST /reports`、コイン交換系）。公開読み取りやログイン
（`POST /auth/session`）は影響が大きいので後回しにする。
管理画面・サーバー間コールバック（`/admin/*`、`/triage-bot/*`、
`POST /inquiries`、`GET /admob/ssv`、`POST /play/rtdn`）は設定に
書かれても常に除外される。JWKS 取得障害時は fail-open で通す。

切り替え（デプロイ不要、Lambda の環境変数更新だけ）:

- 強制開始: `APP_CHECK_MODE=enforce` と
  `APP_CHECK_ENFORCE_ROUTES=POST /reports`（カンマ区切り、末尾
  `/*` で前方一致）。恒常化したら cdk context
  `appCheckMode` / `appCheckEnforceRoutes` にも同じ値を入れて
  次回デプロイで上書きされないようにする。
- 即時無効化: `APP_CHECK_MODE=off`（検証も遮断も止まる）。
  対象を絞るだけなら `APP_CHECK_ENFORCE_ROUTES` を空にする。
- 任意で `APP_CHECK_ALLOWED_APP_IDS` に Firebase App ID を入れると
  そのアプリのトークンだけを valid とする。
