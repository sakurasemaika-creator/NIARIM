# 作品広場をこのコンテナの中だけで動かす（ローカルの作品広場）

本物のサーバーのコード（`backend/src`の Lambda の handler）を、DynamoDB Local の上で
HTTP の小さな包み（`localPlaza.ts`）の後ろに置き、作品広場を丸ごと手元で動かす。
費用はかからない（AWS・Google・YouTube・FCM・Resend を一度も呼ばない）。

- 表・GSI・Lambda の環境変数・DynamoDB Streams の絞り込みは、CDK のスタック
  （`lib/niarim-backend-stack.ts`）を手元で合成して読む（`stack.ts`。AWS は呼ばない）。
  手で写していないので、本番の表と同じ形になる。環境変数も`cdk.json`の context ごと
  本番と同じ（GoogleのクライアントIDとYouTubeのAPIキーだけ手元の値）。
- 外のサービスだけを、このプロセスの中で置き換える（本番のコードには手を入れていない）：
  - Google の ID トークン：`LocalGoogleIdentity`が自分の鍵で署名し、google-auth-library の
    証明書の取得だけをその公開鍵に向ける（署名・audience・発行者・期限の確かめは本物のまま）。
  - YouTube Data API・FCM・Resend：本番のコードの`fetch`を`FakeYouTube`・`FcmCapture`・
    `MailCapture`へ回す。それ以外の外への通信はすべて失敗させる（本番へ届くことは無い）。
  - SSM Parameter Store：手元の小さな口（`AWS_ENDPOINT_URL_SSM`）。
  - DynamoDB Streams：手元の stream を読み、スタックのイベントソースと同じ絞り込みで
    同じ handler（通知・ミッション、通報の worker）を呼ぶ（`drain()`）。
  - EventBridge の毎分の処理：`runScheduledRelease()`・`runAccountErasure()`で呼ぶ。毎分の関数の中のランキングの
    ミッションの確定（`src/batch/rankingSettlement.ts`）は`rankingSettlementTick(now)`で1分ずつ呼ぶ。

## サーバーのテスト（vitest）

```bash
docker run -d --rm --network host --name niarim-ddb amazon/dynamodb-local:latest \
  -jar DynamoDBLocal.jar -inMemory -sharedDb -port 8701
cd backend
NIARIM_PLAZA_E2E_DYNAMODB=http://127.0.0.1:8701 npx vitest run test/plaza-e2e-
docker stop niarim-ddb
```

`NIARIM_PLAZA_E2E_DYNAMODB`が無い（または`127.0.0.1`・`localhost`以外の）ときは
`plaza-e2e-*-dynamodb-local.test.ts`・`plaza-ranking-*-dynamodb-local.test.ts`は飛ばす。
通常の`npm test`・Push/PRのBackend CIでは動かない。テストごとに新しい表を作り、終わったら消す。

GitHub ActionsのBackend CIでは、手動実行（Actions → Backend CI → Run workflow）で
`run_plaza_e2e`を有効にしたときだけ、別ジョブでDynamoDB Localを起動して両方のテスト群を実行する。
既定値はOFF。通常のCIの時間と料金には影響しない。AWS/GCPの認証情報は使わない。

見る場所は`plazaActors.ts`の`presence()`：新着・題の検索・タグの検索・投稿者のページ・
ランキング（総合・ブックマーク・日・週・月・年）・ランキングの表示の確かめ・概要欄・
再生の確かめを、ログインしていない人・ほかの人・本人のそれぞれで読む。

## アプリの実画面のテスト（Linux の integration_test）

`serve.ts`がサーバーを HTTPS（テスト用の CA、`<dir>/ca.pem`）で開き、YouTube への
アップロード・サムネイルのための口（www.googleapis.com・i.ytimg.com・yt3.ggpht.com を
名乗る）と、そこへ回す HTTP の CONNECT の口を開く。アプリはテストの中だけで
`HttpOverrides`（その CA を信じ、googleapis 等だけを CONNECT の口へ回す。ほかは外へ出ない）と
GoogleSignIn のテスト用の実装（`integration_test/plaza_e2e_test.dart`）を使う。
本番のアプリのコードに試験用の切り替えは足していない。

```bash
# 1回だけ：path_provider が書類の場所を取れるように、作業用の HOME を作る
H=/tmp/plaza-e2e/home
mkdir -p $H/.config $H/Documents
printf 'XDG_DOCUMENTS_DIR="%s/Documents"\nXDG_DOWNLOAD_DIR="%s/Documents"\nXDG_PICTURES_DIR="%s/Documents"\n' $H $H $H \
  > $H/.config/user-dirs.dirs

# 毎回：新しいサーバー（作品・アカウントは空）とアプリのデータ
rm -rf /tmp/plaza-e2e/run $H/.local/share/com.niarim.niarim
cd backend
NIARIM_PLAZA_E2E_DYNAMODB=http://127.0.0.1:8701 NIARIM_PLAZA_E2E_DIR=/tmp/plaza-e2e/run \
  npx ts-node --transpile-only test/e2e/serve.ts &      # 8710〜8714 を使う。用意ができると run/plaza.json を書く
cd ..
Xvfb :91 -screen 0 1280x900x24 &
DISPLAY=:91 HOME=$H XDG_DATA_HOME=$H/.local/share \
  flutter test integration_test/plaza_e2e_test.dart -d linux \
  --dart-define=NIARIM_API_BASE_URL=https://127.0.0.1:8711 \
  --dart-define=NIARIM_GOOGLE_CLIENT_ID=niarim-local-e2e.apps.googleusercontent.com \
  --dart-define=NIARIM_PLAZA_E2E_DIR=/tmp/plaza-e2e/run
```

テストは1回ごとに新しいサーバーとアプリのデータで流す（同じサーバーで2回流すと、1日の投稿枠を
使い切っていて投稿で止まる）。撮った画像は`run/captures/`、サーバーが受けた通信・送った通知と
メール・YouTube への呼び出しは、サーバーを止めたときの`run/captures.json`。
Linux では FCM の端末の登録が無いので、通知は作品広場の通知の一覧で確かめる。

## 本番での確かめ（所有者が用意したときだけ）

`plaza-production-run.mjs`は既定では何もしない。所有者の手順と、必ず片付ける作りは
`PRODUCTION_RUN.md`。
