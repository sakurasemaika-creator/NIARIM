# Google Play 審査担当者向け案内（提出前テンプレート）

アプリ: NIARIM  
Package: `com.niarim.niarim`

> 角括弧内は実値を入力する欄です。公開資料・Issue・READMEへ、実際の審査用パスワードや所有者アカウントの認証情報をコミットしないでください。

## 審査用ログイン

- 審査用Googleアカウント: `[専用テストアカウントのメール]`
- 初期パスワード / ログイン手順: `[Play ConsoleのApp access欄に安全に入力]`
- 2段階認証・追加確認: `[審査担当者が追加操作なしでログインできる手順]`
- 利用可能な環境: `[release candidateのversionCode / versionName]`
- アカウント有効期限: `[審査期間を含む有効期限]`

## 作品広場（UGC）確認手順

1. 審査用アカウントでログインする。
2. 作品広場を開き、公開作品の詳細画面を表示する。
3. 作品詳細の「通報」から通報理由を入力し、送信できることを確認する。
4. クリエイターのページから「ユーザーを通報」を選択できることを確認する。
5. クリエイターのブロック操作と、設定・ブロック管理から解除できることを確認する。
6. 規約・プライバシーポリシーへの同意を拒否した場合、保護対象の投稿・ログイン等へ進めないことを確認する。

※審査前に、審査用アカウントで公開可能なテスト作品・テスト投稿を用意する。実在する第三者の不適切なコンテンツを審査デモに使わない。

## プレミアム / IAP

- 購入画面への経路: `[実機 release buildで確認して記載]`
- 商品ID・プラン: `[Play Consoleの現行商品IDと基準プラン]`
- テスターが利用する購入方法: `[ライセンステスター / 内部テスト設定]`
- 年末キャンペーン等の審査時フラグ: `[OFFであることを提出直前に確認]`

## YouTube API / 投稿時の注意

YouTube OAuth verification (`youtube.force-ssl`) が未完了の場合、審査用アカウントでの投稿にユーザー上限や非公開化の制約が出る可能性がある。審査担当者が投稿を確認する必要がある場合は、実際に許可されたデモアカウント・デモ動画で再現し、審査ノートに制約と確認手順を正確に記載する。未確認の成功を保証しない。

## 審査担当者向けURL

- Privacy policy: https://niarim.miranima-studio.com/privacy/
- Account deletion: https://niarim.miranima-studio.com/account-deletion/
- Child Safety Standards: https://niarim.miranima-studio.com/child-safety/
- Terms of Service: https://niarim.miranima-studio.com/terms/

## 提出前に必ず実値へ置き換える項目

- [ ] 専用審査アカウントの認証情報、期限、追加認証の有無
- [ ] 審査対象AABのversionCode / versionName
- [ ] デモ作品が審査アカウントから表示されること
- [ ] Premium購入導線と実際の商品ID
- [ ] 審査時に制限される機能と回避・確認手順
- [ ] Child Safety Point of ContactとしてPlay Consoleに登録した担当個人
