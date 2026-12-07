# 本番の作品広場で1回だけ投稿して、必ず消して確かめる（所有者の準備）

所有者の判断（2026-12-02）：「開発用サーバ立てるとお金かかるなら本番用サーバでテストしてテスト終わったら
当該動画消す感じでいいと思います。消すところまで含めてテストということで」

`backend/scripts/plaza-production-run.mjs`が、テスト用のGoogleアカウントで本番の作品広場に1作品を投稿し、
最後にYouTubeの動画を消して、動画が消え、作品がどの公開の場所にも無いことまで確かめる。作品広場の作品は
NIARIMの中では削除できない（所有者の判断 2026-12-04「NIARIM内ではそもそも作品を消せないようにしたほうが
いいと思います。できるのは非公開くらいで」。サーバーは`DELETE /works/{id}`を断る）ので、作品はテスト用
アカウントの非公開の作品として残る（見えるのはそのアカウントの「自分の投稿」だけ）。残した作品も消すときは、
テスト用アカウントを公式サイトのアカウント削除のページで削除する。既定では何もしない
（`NIARIM_PROD_E2E_CONFIRM=post-and-delete-one-test-work`のときだけ動く）。費用はかからない
（AWSの資源を足さず、デプロイもせず、有料のAPIを使わない）。

## 何をするか

1. テスト用アカウントのrefresh tokenから、NIARIMのWeb OAuthクライアント宛てのIDトークンとYouTubeの
   アクセストークンを作る（どちらも1時間で切れる。保存も表示もしない）。IDトークンのメールアドレスが
   `NIARIM_PROD_E2E_EXPECTED_EMAIL`と違えば、何も変えずに止まる。
2. 本番の`GET /me/works`・`GET /me/post-quota`（その日の投稿が残っていなければ止まる）。
3. `POST /me/post-reservations` → YouTubeへ3秒のテスト動画を**限定公開**で上げる →
   `POST /works`（**作品広場では非公開**で登録）→ 自分の一覧にだけ出ることを確かめる。
4. タグを付けて作品広場に公開し、新着（ログインなし）・題の検索・タグの検索・投稿者のページ・
   ランキングの表示の確かめ・概要欄を確かめる（公開している時間は1分ほど）。
5. 題・概要欄・縦横を変えて確かめ、作品広場で非公開に戻す。投稿のミッション（`work_posted`）が
   記録されたかも見る。
6. 後片付け（途中で失敗しても必ず行う）：作品を作品広場で非公開にしたまま（`PATCH /works/{id}`）、
   YouTubeの動画を`videos.delete`で消し、使わなかった予約を取り消す。
7. 確かめ：`DELETE /works/{id}`が403 `WORK_DELETION_DISABLED`、`/me/works/{id}`が非公開の作品、
   新着・概要欄・ランキングに無い、YouTubeの`videos.list`に動画が無い。結果は`plaza-production-run.json`
   （トークンは入れない）に書き、どれかが違えば終了コード1。

触るのはテスト用アカウントがこの実行で作った作品と予約だけ（ほかの人のデータには触らない）。

## 本番がどう本人を確かめているか（準備の前提）

- サーバー（`backend/src/lib/auth.ts`）：`Authorization: Bearer <GoogleのIDトークン>`を
  google-auth-libraryで確かめる。audienceはLambdaの`GOOGLE_CLIENT_ID`（Backend CIがGitHubの
  Secrets `GOOGLE_CLIENT_ID`から渡すWeb OAuthクライアントID）。アプリも同じWebクライアントを
  `serverClientId`にしてIDトークンを取る（`NIARIM_GOOGLE_CLIENT_ID`）。なので**同じWebクライアントで
  作ったIDトークン**でなければ通らない（OAuth Playgroundの既定のクライアントのトークンは401になる）。
- YouTubeへのアップロードはアプリから直接（`videos.insert`の再開可能アップロード、アクセストークンの
  scopeは`youtube.upload`と`youtube.readonly`）。動画の削除（`videos.delete`）は`youtube.force-ssl`
  が要る（`youtube.upload`では消せない）。アプリは削除のscopeを持たず、作品広場の作品も消せない
  （動画はYouTube Studioで消す案内がある）。このスクリプトは動画の削除まで行うため
  `youtube.force-ssl`も付けたrefresh tokenを使う。

## 所有者の作業（1回だけ）

チャットにトークン・パスワード・メールアドレスを貼らないこと。リポジトリにも書かない。

1. **テスト用のGoogleアカウント**を新しく作る（個人の情報を入れない）。そのアカウントでYouTubeを開き、
   **チャンネルを作る**（無いとアップロードできない）。
2. **Google Cloud Console**（本番のWeb OAuthクライアントがあるプロジェクト）：
   - 「OAuth同意画面」の公開ステータスが「テスト」なら、テスト用アカウントを「テストユーザー」に足す
     （「テスト」の間はrefresh tokenが7日で切れる。「本番環境」なら足す必要は無く、未確認のscopeの
     警告画面が出たら「詳細」→「（安全ではないページ）に移動」で進む）。
   - 「認証情報」→ GitHubのSecrets `GOOGLE_CLIENT_ID`と同じ**Webクライアント**→「承認済みの
     リダイレクトURI」に`https://developers.google.com/oauthplayground`を一時的に足す。
3. **OAuth 2.0 Playground**（`https://developers.google.com/oauthplayground`）を、テスト用アカウントで
   ログインしたプライベートウィンドウで開く：
   - 右上の歯車 →「Use your own OAuth credentials」にWebクライアントのIDとシークレット、
     「Access type」は「Offline」。
   - Step 1の欄に次の4つを空白区切りで入れて「Authorize APIs」→ テスト用アカウントで許可：
     `openid email https://www.googleapis.com/auth/youtube.upload https://www.googleapis.com/auth/youtube.force-ssl`
   - Step 2の「Exchange authorization code for tokens」→ 出てきた**Refresh token**を控える。
   - 終わったら2.で足したリダイレクトURIを消してよい（作ったrefresh tokenはそのまま使える）。
4. **流す場所を選ぶ**。refresh tokenはクライアントシークレットと合わせるとテスト用アカウントのYouTubeを
   操作できる秘密なので、**おすすめは所有者のパソコンで流す**（A）。クラウドの環境の「環境変数」は
   平文で保存され、その環境を編集できる人から見えるので、使うなら（B）の注意を守る。
   - **（A）所有者のパソコンで流す（おすすめ）**：Node.js 22とffmpegを入れ、このリポジトリの`backend`で
     `npm ci`。トークンはそのターミナルの中だけに置く（ファイル・履歴に残さない。例：`read -s`で読む）。
     ```bash
     cd backend
     read -s NIARIM_PROD_E2E_REFRESH_TOKEN; export NIARIM_PROD_E2E_REFRESH_TOKEN
     read -s NIARIM_PROD_E2E_CLIENT_SECRET; export NIARIM_PROD_E2E_CLIENT_SECRET
     export NIARIM_PROD_E2E_CLIENT_ID=<WebクライアントID>
     export NIARIM_PROD_E2E_EXPECTED_EMAIL=<テスト用アカウントのメールアドレス>
     export NIARIM_PROD_E2E_API=<本番のFunction URL、末尾の/なし>
     NIARIM_PROD_E2E_CONFIRM=post-and-delete-one-test-work node scripts/plaza-production-run.mjs
     ```
     ffmpegが無ければ、3秒ほどの手持ちのmp4を`NIARIM_PROD_E2E_VIDEO=<ファイル>`で渡す。結果は
     `plaza-production-run.json`（トークンは入らない）。終わったらターミナルを閉じる。
   - **（B）claude.aiのセッションで流す**（クラウドの環境「NIARIM」→ 編集）：
     - **ネットワークの秘密（Network secrets）**：ホスト`oauth2.googleapis.com`、パス`/token`、
       種類はBasic（ユーザー名＝WebクライアントID、パスワード＝クライアントシークレット）。
       プロキシがトークンの更新の要求にだけ`Authorization: Basic …`を付け、シークレットは
       セッションから見えない。
     - **環境変数**：`NIARIM_PROD_E2E_REFRESH_TOKEN`（3.のRefresh token。Googleのトークンの口は
       refresh tokenをHTTPの本文でしか受け取らないので、ヘッダーに入れるネットワークの秘密には
       入れられない）・`NIARIM_PROD_E2E_CLIENT_ID`・`NIARIM_PROD_E2E_EXPECTED_EMAIL`・
       `NIARIM_PROD_E2E_API`。**環境変数は平文で保存される**ので、流し終えたらすぐ
       `NIARIM_PROD_E2E_REFRESH_TOKEN`を消し、`https://myaccount.google.com/permissions`
       （テスト用アカウント）でアクセスを外してrefresh tokenを無効にする。組織で共有している
       環境には入れない。
     - **許可するホスト**：`oauth2.googleapis.com`・`www.googleapis.com`と、Function URLのホスト。
     - 新しいセッションで「本番の作品広場の確かめを流して」と頼む。セッションは次を流す：
       `cd backend && NIARIM_PROD_E2E_CONFIRM=post-and-delete-one-test-work node scripts/plaza-production-run.mjs`

## 有効期間

- IDトークン・YouTubeのアクセストークン：1時間。実行ごとにスクリプトが作り、保存しない。
- refresh token：OAuth同意画面が「本番環境」なら取り消すまで有効（6か月使わない・テスト用アカウントの
  パスワードを変える・`https://myaccount.google.com/permissions`でアクセスを外すと無効）。「テスト」なら7日。
  **流し終えたら外す**（上の`permissions`のページ）。

## 使う量（本番への影響）

- YouTube Data API（WebクライアントのGoogle Cloudプロジェクトの割り当て）：`videos.insert`1回
  （仕様書29の10章のアップロード専用の枠、1日100件のうち1件。アプリの利用者のアップロードと同じ
  プロジェクトの枠）、通常の枠は約60ユニット（`videos.list`・`channels.list`各1、`videos.delete`50）
  ／1日10,000ユニット。
- NIARIMの投稿枠：テスト用アカウントのその日（米国太平洋時間）の1件と、全体の1日100件のうち1件。
  作品を非公開にしても戻らない（作り）。
- DynamoDB：数十回の読み書き（プロビジョニング済みの容量の中、資源は増やさない）。テスト用アカウントの
  非公開の作品とアカウントの記録は残る（数KB）。
- Lambda：40回ほど（無料枠の中）。
- 本物の利用者から見えるのは、作品広場の新着に約1分（限定公開の動画）。

## 失敗したら

スクリプトは失敗しても後片付けを行い、できなかったときは手で行う手順（アプリの「自分の投稿」→
作品の設定→「NIARIM内で公開する」をオフ、YouTube Studioで動画を削除）を出して終了コード1で終わる。
