# CLAUDE.md

このファイルは、次にこのリポジトリで作業するAIセッション（Claude Code等）が
最初に読む前提で書かれている。プロジェクトの基礎知識は`docs/AI設計書/`配下の
番号付き仕様書（特に`00_AIへの指示.md`・`01_プロジェクト概要.md`）にあるため、
先にそちらを読むこと。このファイルは、それらの仕様書には書かれていない
「実際に開発する中で踏んだ地雷・気をつけるべき癖・現在の未完了事項」を
まとめた実践的な引き継ぎメモであり、内容が古くなったら都度このファイル自体を
更新すること（他のドキュメントと同様、削除・書き換えを恐れず現状に合わせる）。

**作業の進め方そのもの**（環境構築・検証手順・レビューの通し方・コードの地図）は
`docs/AI設計書/31_引き継ぎガイド（AI開発者向け）.md`にまとめてある。
このリポジトリを初めて触るなら、まずそちらを読むこと。実操作＋スクショによる
自律動作確認の手順は`docs/AI設計書/30_AI自律動作確認プロンプト.md`。

## NIARIM全面監査

ユーザーが全面監査の実行・再開を明示した場合は、`AGENTS.md` と[全面監査の開始入口](docs/work-audit/FULL_AUDIT_ENTRYPOINT.md)に従う。**Claudeは各巡の判定・記録に加えて、要修正・DISCの製品修正も担当する（2026-11-23のユーザー指定「次からは修正もClaudeにお願いします」）。全面監査はAIだけで可能な範囲を書くもので、実機確認と法務確認は除く。**進行中は安全なチェックポイントで進捗と差分を保存し、最新Policyを読み直して続ける。 Claudeのサブエージェントやワークフローにも同じ監査範囲を適用する。

## リポジトリの基礎情報

- アプリ名：NIARIM（手書きアニメ制作Androidアプリ、Flutter/Dart）
- GitHubリポジトリ：`sakurasemaika-creator/MIRANIMA`（git remote名）。GitHub側の
  表示名は`NIARIM`へ変更済みで、`git push`時に「This repository moved. Please
  use the new location: https://github.com/sakurasemaika-creator/NIARIM.git」と
  出ることがあるが、現状のremote URL（MIRANIMA）のままでも自動リダイレクトされ
  push自体は成功する。GitHub操作系のツール（Actions一覧取得等）を呼ぶ際は
  owner/repoとして`sakurasemaika-creator`/`miranima`（小文字）を使うこと。
- 開発方針・禁止事項・命名規則は`docs/AI設計書/00_AIへの指示.md`が正。
- 実装の詳細な変更履歴（誰が何をなぜ直したか、時系列の全記録）は
  `docs/AI設計書/12_実装チェックリスト.md`にある。非常に長いファイルなので、
  末尾から遡って直近の作業内容を把握するのが早い。新しく大きめの作業を
  終えたら、このファイルの末尾に同じ書式（依頼の引用→原因→対応内容→
  検証結果）で追記する慣行になっている。
- 未着手・要再検証タスクの一覧は`docs/AI設計書/28_継続タスク（未着手一覧）.md`。
  着手前に必ず現状のコードを確認すること（記載後に状況が変わっている
  可能性がある）。

## 開発ワークフロー（毎回のセッションで踏襲する）

1. `export PATH="$PATH:/opt/flutter-sdk/bin"`（このリモート実行環境では
   flutterがデフォルトPATHに無い。`/opt/flutter-sdk/bin`に入っている）。
   コンテナが新しく作り直されて`/opt/flutter-sdk`自体が無い場合は、CIと
   同じstableを`https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_<版>-stable.tar.xz`
   から取って`/opt/flutter-sdk`へ展開する（2026-10-10時点は3.47.7）。
   **実画面で操作して確かめるとき**は、Linuxデスクトップのデバッグビルド
   （`flutter build linux --debug`。`libgtk-3-dev`・`libgstreamer1.0-dev`・
   `libgstreamer-plugins-base1.0-dev`・`libjson-glib-dev`が要る）を
   Xvfb＋openbox（ウィンドウの大きさを`wmctrl`で変えるため）で起動し、
   `xdotool`でクリック・キー入力、`import -window`で撮る。HOMEを作業用の
   ディレクトリにして`~/.config/user-dirs.dirs`を置くこと（無いと
   path_providerの書類フォルダが取れない。製品はAndroidのみなので製品の
   不具合ではない）。設定は`$XDG_DATA_HOME/com.niarim.niarim/shared_preferences.json`
   （キーに`flutter.`が付く）を書けば任意の状態から始められる。タッチ・
   マルチタッチ・筆圧はこの方法では出せない。
2. コード変更後は必ず`flutter analyze`（ベースライン：**0 issues**。
   info１件も出ていない状態が正なので、**1件でも増えたらそれは自分が
   足したもの**として必ず直すこと。2026-11-16（`cb9644f0`・`ccaf6500`）に
   リポジトリ全体で0件へ戻った（その前は他のセッションの分で105件出ていた）。
   他のセッションが足すこともあるので、手を入れる前の件数を先に取り、
   自分が触ったファイルに0件であることを確かめること。`Color.red/green/blue`は非推奨なので、
   テストでピクセル値と突き合わせるときは
   `test/helpers/color_channels.dart`の`.red8`/`.green8`/`.blue8`/
   `.alpha8`を使う。テスト内のデバッグ出力は`print`ではなく
   `debugPrint`を使う。以前はdev_branchの
   `lib/screens/settings/theme_preview_gallery_screen.dart`に7件あったが、
   2026-10-30にdev_branch `4751cbe`を取り込んだ時点で無くなり、例外なしの0件）
3. `flutter test`（ベースライン：2026-12-05、dev_branch `34c6ae5d`で
   **成功約8117・スキップ45・失敗3**（1265ファイル、`-j 3`で約2時間30分。`b959c461`で流して
   成功8109・失敗11、うち8件は`a7346e63`・`660ef655`・`34c6ae5d`でtest・文言を直してファイルごとに
   流し直した）。失敗の3件は書き込みを権限（chmod）で
   断るtest（`project_favorite_delete_guard_test`の2件・
   `storage_cache_isolation_test`の1件）で、rootで流すと権限が効かず落ちる
   （このリモート実行環境はroot。CIは一般ユーザーで流す）。この2ファイルは
   一般ユーザーで流すと通る：Flutter SDK・pubのキャッシュ・作業ツリーを
   `nobody`が書ける場所へ写し、`runuser -u nobody -- env HOME=<書ける場所>
   PUB_CACHE=<写したキャッシュ> PATH=<写したSDK>/bin:/usr/bin:/bin flutter test …`
   （2026-12-02に17件とも成功）。
   スキップのうち3件は
   `test/google_auth_init_once_test.dart`で、
   `--dart-define=NIARIM_GOOGLE_CLIENT_ID=test`を付けたときだけ動く。
   全件は`-j 4`で約2時間かかり、バックグラウンドの2時間の上限を越える。
   ファイルの一覧を分け、`setsid nohup`で切り離して順に流し、
   `--file-reporter json:<ファイル>`で結果を残すこと（コンパクトな表示は
   流れている最中のtestしか出ない）。コンテナが途中で作り直されることが
   あるので、60ファイルずつの束にして束ごとに結果と終わった印を残すと、
   作り直された後も終わった束を飛ばして続けられる。変更に関係するテストを先に流し、
   最後に全件を流す）
4. **コード変更後は`dart format lib test tool`をかける**。
   リポジトリ全体を一度フォーマッタに通してあるので（コミット
   `0319d57`）、整形済みの状態が正。手で字下げを合わせようとしないこと。
   なお整形すると`curly_braces_in_flow_control_structures`が出ることが
   ある（このlintは「if文が1行に収まっていれば波括弧を省略してよい」
   という例外を持ち、tall styleが長い1行ifを2行へ折ると例外から外れる）。
   出たら`dart fix --apply --code=curly_braces_in_flow_control_structures`
   で消す。
5. ARBファイル（`lib/l10n/app_*.arb`）を編集したら`flutter gen-l10n`を
   必ず実行し直す（対応7言語：ja/en/es/fr/ko/zh/zh_Hant、jaがテンプレート）。
   機械的な文字列置換だとES/FR等で訳が崩れることがあるため、ロケールごとに
   手で訳すこと。
6. コミットメッセージは日本語で、「ユーザーの依頼引用→調査で分かった原因→
   対応内容→検証結果（analyze/testの件数）」の構成にするのがこのリポジトリの
   慣行。ソースコード中のコメントには仕様書番号・Task番号は書かない
   （コードの技術的な説明のみ）が、`12_実装チェックリスト.md`への追記や
   コミットメッセージには経緯を書いてよい。
7. 大きめの作業が終わったら`docs/AI設計書/12_実装チェックリスト.md`へ
   追記し、必要ならこのファイルや`28_継続タスク（未着手一覧）.md`も更新する。

### 書式チェック（フォーマッターの設定に癖があるので注意）

リポジトリ全体を各種フォーマッターに通してある。**呼び出し方を間違えると
「整形されていない」と誤検知して、全ファイルを別の流儀へ書き換えてしまう**
ので、必ず次の指定で使うこと。

- Dart：`dart format lib test tool`
- Markdown・YAML・JSON・HTML：Prettier 3.8.1（設定ファイルは置いていない
  ので既定のまま）
- **ARB（`lib/l10n/*.arb`）：Prettierに`--parser json`を渡す**。
  拡張子から推論できず「No parser could be inferred」になる。
- **XML・plist：`@prettier/plugin-xml` 3.4.2**を`--plugin`で明示的に渡す。
- Python：Ruff（`ruff format` / `ruff check`）
- **Kotlin：ktfmt 0.64の`--kotlinlang-style`**。既定（Facebookスタイル）や
  `--google-style`を使うと既存ファイルが全部書き換わる。
- **C/C++：clang-formatの`--style=Google`**。既定のLLVMスタイルだと
  `windows/runner/`配下に差分が出る。

なお`dart fix --apply --code=curly_braces_in_flow_control_structures`と
`dart format`は、**入れ子のforに対しては互いに打ち消し合って収束しない**
（fixが波括弧を足す→formatが1行へ畳む→lintが再発）。入れ子forの外側は
手で波括弧を付けること。

### APKビルド（GitHub Actions）

- `.github/workflows/build-apk.yml`は**手動実行のみ**（`workflow_dispatch`）で、
  位置づけは**最終確認用**。細かな修正ごとに起動せず、対象テスト・
  `flutter analyze`・必要な実キャプチャを先に済ませ、一連の追加修正が
  すべて揃った最後に1回だけ起動すること。同一ブランチで多重起動すると
  `concurrency`（`cancel-in-progress: true`）で古い実行が打ち切られる。
  APIやツール経由で`run_workflow`する場合、`build-type`の入力を省略すると
  既定値の**`debug`**になる（`release`ではない）点に注意。
- 生成物はActions Artifacts（保持1日）に加え、GitHub Releaseへも上書き
  公開される。タグは**ビルド種別ごとに固定**：`build-debug-latest`／
  `build-release-latest`。debugビルドをトリガーしたのに`build-release-latest`
  を確認してしまうと古い内容のままに見える、という事故が起きやすいので、
  自分がどちらのビルド種別を起動したか必ず把握しておくこと。
- リリースの`body`にビルド元コミットSHAが書かれているので、最新の変更が
  含まれているかはそこで確認できる。
- **releaseのビルドではAAB（Google Playへ上げる形式）も作る**（2026-11-25）：
  `build/app/outputs/bundle/release/app-release.aab`。APKと同じコミット・同じ
  `--dart-define`・同じupload鍵で作り、upload鍵の証明書で署名されていることを
  指紋で確かめる。ArtifactはAPKと別の`niarim-release-aab`、手動実行では
  `build-release-latest`のReleaseにも添付する。R8の`mapping.txt`はAABのもの。
  Play Consoleへ上げるたびに`pubspec.yaml`の`version`の`+`の後ろ（versionCode）を
  上げること（同じ番号は上げられない）。

## 繰り返し踏んだ地雷・気をつけるべきクセ（重要）

このセクションは実際にバグとして踏んだ／踏みかけた事例。同じパターンの
新規コードを書く・レビューする際は必ず確認すること。

- **軽く・速く動くことを最優先にする（所有者の方針、`00_AIへの指示.md`の「低価格帯Androidでもサクサク動く」。
  2026-11-27に改めて「このNIARIMプロジェクトはアプリもwebもとにかく軽量に動作を軽くすることに重きを置いて
  機能を保ったままいかに軽くするか最高にサクサク動くようにするかというところを工夫するように言いましたよね」）**：
  機能を足す・直すたびに、描く・書き出す・フィルター・画面の切り替え・Webの読み込みの速さとメモリを前の版と
  比べて測り（デバッグ実行は一度空回ししてから、できればAOTで）、遅く・重くなったら機能を保ったまま軽くしてから
  pushする。「速くするかどうか」を所有者に聞かない（聞かずに工夫する）。結果を変えずに速くするのが基本で、
  見た目が変わる工夫だけは所有者に見せて決めてもらう。
- **配信中・すべてのサービスが提供されている前提で書く（所有者の指定、2026-11-25
  「予定とかも全部なくして、アプリ配信中ですべてのサービスが問題なく提供されている
  前提の表現にしてください」）**：画面の文（ARB・Webの辞書・HTML）に「準備中」「予定」
  「近日」「未完成」「開発ビルド」「公開後に」を書かない。サーバーが機能を止めているとき
  だけの文は「一時的に停止しています」。達成できない・押しても何も起きないもの（制作
  時間のミッション、報酬が有効になっていないランキングのミッション、動かないボタン）は
  出さない（`creator_missions_hidden_rows_test`）。リリースのビルドで作品広場の見本
  データは作らない（`kReleaseMode`）。アプリが出しうるサーバーのエラー文（`backend/src`の
  文字列）も同じで、「準備中」「未対応です」等を書かない（`backend/test/live-service-wording.test.ts`
  がコメントを除いた全部の文字列を走査する。2026-12-04）。
- **`context.go()` と `context.push()`（go_router）の混同**：`go()`は
  ナビゲーション履歴を丸ごと置き換える。画面の奥深く（キャンバス編集中等）
  から`go()`で遷移すると、戻る手段が無くストランドする。新しい遷移コードは
  基本`push()`を使い、`go()`は「一連の操作フローを完了して意図的に履歴を
  リセットしたい場面」（書き出し完了後・プロジェクト作成完了後等）に限定
  して使う。実際に`premium_lock_widget.dart`と`community_work_detail_screen.dart`
  の2箇所でこの誤用によるバグを発見・修正した。新規に`go()`を追加する際は
  「この画面から戻れなくなって困る人がいないか」を必ず自問すること。
- **go_router 13.2.5では、戻れる画面が無いと`PopScope`は呼ばれない**：
  `GoRouterDelegate.popRoute`は`NavigatorState.canPop()`がfalseだと
  `maybePop`を呼ばずにfalseを返し、アプリが閉じる。キャンバスや書き出しから
  `go('/home')`で戻ったホームがこの状態（履歴がホーム1枚）。ホームは
  `BackButtonListener`（`_handleLocalBack`）で先に受け、引き出し・検索・選択・
  フォルダを閉じてから`go('/')`している。ダイアログが上にあるときは
  `ModalRoute.isCurrent`がfalseなので横取りしない。さらにホームは
  **いつも`PopScope(canPop: false)`**にする（`canPop`を「閉じるものがあるか」で
  切り替えると、何も開いていないとき・引き出しだけのとき・他のタブで、
  Android 16の予測型「戻る」がOSへ渡りアプリが閉じる。
  `test/home_navigation_state_test.dart`が`setFrameworkHandlesBack`で見張る）。
  あわせて、**`PopScope(canPop: false)`の画面では、Navigatorは引き出し
  （ドロワー）等のLocalHistoryEntryを自分では閉じない**（`popDisposition`が
  `doNotPop`になり、`onPopInvokedWithResult`だけが呼ばれる）。戻る処理の
  先頭で`willHandlePopInternally`なら`Navigator.pop()`で閉じること
  （ホームでは引き出しを開いたまま裏で選択が解除されていた）。
- **画面全体のキーボードショートカットは`TypingAwareShortcuts`で、入力が
  終わったらフォーカスを画面へ戻す**：`CallbackShortcuts`で画面を包むと
  入力欄より先にキーを取る（検索欄のCtrl+Aが作品の全選択になり、検索で
  隠れた作品まで選ばれていた）。`TypingAwareShortcuts`は入力欄にフォーカスが
  ある間は何もしない。その代わり、入力欄からEnterや欄の外のクリックで抜けると
  Flutterはフォーカスを画面のスコープそのもの（ショートカットより上）へ
  落とすので、画面の`Focus`に`FocusNode`を持たせ、それを
  `TypingAwareShortcuts(screenFocus:)`にも渡すこと（フォーカスがスコープへ
  落ちたら画面へ戻す。キャンバスの色コード欄・レイヤーの検索欄でEnterを
  押すと、画面を一度押すまでショートカットが効かなかった）。ホームの
  `onEditingComplete`・`onTapOutside`とキャンバスへの押下（マイクロタスクで
  遅らせる。入力欄自身のフォーカス解除が同じ押下の処理の後で動くため）でも
  戻している。マウス・ペンでは**入力欄の隣のボタンも「欄の外」**になるので、
  押した後も打ち続けるボタン（ホームの検索欄の「タグ／名前」の切り替え）は
  押したら欄へフォーカスを戻すこと（戻さないと続けて打った文字がどこにも
  入らず、Androidのペンでは押すたびにキーボードが閉じた）。なおホームは、検索中と「プロジェクト」以外のタブでは
  全選択・コピー等のショートカットを一切効かせない（検索で隠れた作品や
  見えていないタブの作品を操作しないため）。引き出しが開いている間も同じ
  （裏の一覧へ貼り付けて見えない複製ができた）で、効くのはEscだけ（引き出し→
  選択→検索の順に閉じる。作品一覧・共有・ゴミ箱のタブでも同じ順で、選んで
  いる間の「戻る」も選ぶのを終えるだけ〔以前は起動画面へ戻った〕。Escは
  `includeRepeats: false`：押し続けると引き出しを閉じた後に検索まで閉じて
  打った文字を消した）。ホーム・キャンバス・
  タイムラインの3画面がこの形（2026-11-06の統合mergeで3画面とも
  `CallbackShortcuts`へ戻っていたのを2026-11-10に戻した。
  `test/typing_aware_shortcuts_test.dart`はソースの走査なので、振る舞いは
  `home_navigation_state_test`・`canvas_typing_aware_keys_test`・
  `timeline_focus_return_test`が見張る）。
  キーを押し続けたときの繰り返しは`ShortcutBinding.repeatableCommands`
  （取り消し・やり直し・コマ送り）だけ。貼り付け等を繰り返すと、Ctrl+Vを
  押し続けただけで作品の複製が次々にできた。
- **Material3のTheme個別スタイル未設定でフォントが化ける**：
  `ListTileThemeData.titleTextStyle`・`DialogThemeData.titleTextStyle`・
  `AppBarTheme.titleTextStyle`は、`textTheme`から自動継承されず、明示的に
  設定しないと見出し用フォント（Kuramubon）ではなく本文フォント
  （HakkouMincho）にフォールバックする。
  **`XxxButton.styleFrom(textStyle:)`はさらに悪く、素の`TextStyle()`を
  渡すとそれがラベル書式を丸ごと決めてしまい、`ThemeData.fontFamily`すら
  継承されない**（＝端末標準のRobotoで描かれ、同梱フォントの周囲から
  明確に浮く）。`filledButtonTheme`が実際にこれで、
  `TextStyle(fontWeight: w700)`とだけ書かれていたためアプリ内の
  **全FilledButtonのラベル**が端末標準フォントになっていた。太さ等を
  変えたいときは`textTheme.labelLarge?.copyWith(...)`のように
  **textThemeを土台にして上書き**すること。
  `SnackBarThemeData.contentTextStyle`もまったく同じ罠で、素の
  `TextStyle(color: ...)`が入っていたため**アプリ中のSnackBarの文字が
  すべて端末標準フォント**だった（テーマ一覧の操作をPNGへ焼いて目視した
  ところ豆腐＝フォント未指定と分かり発覚）。
  `test/theme_button_font_test.dart`がボタン系4テーマ＋snackBarThemeを
  機械的に見張っている（文字つきの浮かぶボタンのラベルも同じ罠で、
  `floatingActionButtonTheme.extendedTextStyle`が無く本文の書体だった。
  DISC224で足し、同じtestが見張る）。`theme_service.dart`の
  `listTileTheme`・`dialogTheme`は既に修正済みだが、新しくMaterialの
  テーマ系クラス（`XxxThemeData`）を触る／新設する際は同じ罠が無いか
  必ず確認すること。
- **`FloatingActionButtonThemeData(shape: CircleBorder())`のグローバル
  設定**：`theme_service.dart`で丸FAB用に設定されているが、
  `FloatingActionButton.extended`（アイコン+ラベル）にもそのまま適用され、
  ラベルがクリップ／オーバーフローする。`extended`なFABを新設する際は
  必ず`shape: const StadiumBorder()`を個別指定すること。
  なお`FloatingActionButton`には`shadowColor`という引数は無い（渡すと
  コンパイルできずアプリ全体が動かない。影を消すのは`elevation`系を0に
  するだけで足りる）。ホームは左下・右下にFABが浮くので、タブの一覧の
  下端へ`_fabClearance`（FAB＋余白＋ナビゲーションバー）を足してある。
  一覧を新しく足すときも同じ余白を渡すこと（8pxだけだと最後の行の名前と
  メニューがFABに隠れたままになる）。
- **`Navigator`/`Overlay`の外側にいるウィジェットへの`tooltip:`指定は
  クラッシュする**：`MaterialApp.router`の`builder`層（画面遷移をまたいで
  常駐する`CommunityFloatingPreview`等）は`Overlay`の外側にいるため、
  子の`IconButton`に非nullの`tooltip:`を渡すと`RawTooltip`が
  「No Overlay widget found」で例外を投げる。この例外はビルド時に
  ウィジェットツリーを壊し、原因と無関係に見える巨大な
  `RenderFlex overflowed by 200000+ pixels`のような誤誘導的なテスト失敗を
  引き起こす（実際に発生し、原因特定に時間がかかった）。この層に新しい
  `IconButton`を追加する場合は`tooltip:`を使わず、
  `Semantics(label: ..., button: true, child: IconButton(...))`で代替する。
- **ダイアログ内`TextEditingController`を`showDialog().then()`で破棄すると
  クラッシュしうる**：ダイアログの閉じるトランジション中にまだ`TextField`が
  controllerを参照しているタイミングと競合し、「used after being disposed」
  で落ちる。`lib/widgets/dispose_on_unmount.dart`の`DisposeOnUnmount`
  ラッパー（`State.dispose()`まで破棄を遅延させる）を必ず使うこと。24箇所で
  実際に発生した既知のバグパターンで、新しいダイアログ入力欄を追加する際は
  最初からこのパターンで書くこと。
- **書体の決まり（ユーザー指定、2026-10-23）**：見出し・タイトル・ボタンは
  くらむぼん、説明文・本文・エラー文・注釈は白光明朝。テーマでは
  `theme_service.dart`の`buttonLabelStyle`（塗り・枠・文字・浮き・
  セグメントの各ボタンのラベル）とSnackBarの本文（`bodyMedium`）に反映して
  ある。ただしSnackBarの操作ボタン（「元に戻す」等）は小さく、くらむぼんの
  太字だと潰れるので白光明朝のまま（ユーザー指定。`labelLarge`を
  くらむぼんにしないのはこのため）。画面側で`fontFamily:`を直接書くときも
  この決まりに従うこと（ボタンのラベルを白光明朝にしない、説明文を
  くらむぼんにしない）。
  `test/theme_button_font_test.dart`が実際に描かれた書体で見張る。
  **中国語（簡体字・繁体字）の表示では、本文の主フォントはNoto Serif SC**
  （`font_fallback.dart`の`bodyFontFamilyFor`・`bodyFontFallbackFor`、テーマは
  `ThemeService.themeDataFor(locale)`。白光明朝の漢字とNoto Serif SCの漢字が
  1語の中で混ざり、字幅・字形がそろわなかった。DISC132）。本文の書体を
  `fontFamily: 'HakkouMincho'`と直に書くと中国語でまた混ざるので、テーマの
  書式を使うか、言語で`bodyFontFamilyFor`を引くこと。
  **1つの文は1つの書体で描く（所有者の依頼、2026-11-22、DISC150）**：白光明朝は
  太さ600の1書体だけで、太字にしても太くならない。中国語・韓国語の Noto Serif
  SC/KR（部分フォント）は400で、太字では太さを足して描く。2つが1つの文の中で
  混ざると、太字の文で字によって太さが違う（「存储槽2」の「储」だけが太かった）。
  各言語のUIの字は、その言語の主の書体（ja/en/es/fr＝白光明朝、zh/zh_Hant＝
  Noto Serif SC、ko＝Noto Serif KR）だけで描けること（`font_coverage_test`が
  見張る。ARBに字を足したらサブセットを作り直す）。他の言語の文字（設定の
  言語の一覧の名前）はその言語の本文の書体で描く。選んでいる印を太字だけで
  表さない（白光明朝の画面では太くならない）。なお`flutter test`（`FontLoader`で
  読む書体）では白光明朝も太字で太く描かれ、実画面（Linuxで測った）と違うので、
  太さの食い違いは画素のテストでは見つからない。混ざらないこと（字の収録）で
  見張ること。
  **中国語・韓国語の見出しは太字で本文と分ける（所有者の判断、2026-12-02「太さが
  混ざるのは避けましょう。対応している字が多いフォントを探すか単純にboldとかで区別に
  対応してください」）**：くらむぼんにハングル・漢字が無いので、ko・zh・zh_Hantの見出しは
  本文と同じNoto Serif KR/SCで描かれ、見出しと本文を見分けられなかった。
  `font_fallback.dart`の`headingWeightFor`が見出し（テーマのdisplay・headline・title、
  `headingStyleFor`・`localizedHeadingStyle`）をw700以上にする（UIの字はどれも太さ400の
  部分フォントにあるので、どの字も同じだけ太く描かれる）。見出しの代替列
  （`headingFontFallbackFor`）は、もう一方の言語の400の部分フォントを白光明朝（600で
  太くならない）より前に置く（利用者が付けた名前の中で太さが混ざりにくい）。字の多い
  別の書体（Noto Serif JP等）は、起動のたびに読む大きさのため採らなかった。
  `test/heading_weight_cjk_test.dart`が見張る。
- **ボタンのラベルが折り返したときの上下の余白はテーマが取る**
  （`lib/widgets/button_label_room.dart`の`buttonLabelRoomBuilder`、塗り・枠・
  文字・浮きのボタンの`foregroundBuilder`。DISC128〜135、2026-11-15）：1行の
  ラベルでは何もせず高さも変わらない。くらむぼんの字は行の外へはみ出すので、
  字の描かれる所から8px（文字が2倍より大きければ広げる）を上下に取る。
  **ボタンの子に自分で上下の`Padding`を足さないこと**（二重になり、ゴミ箱の
  確認のボタンが12px高くなっていた）。自分で余白を決めるボタン（容量削減の
  「全データを削除」の確認）は`foregroundBuilder: (c, s, child) => child ??
  const SizedBox.shrink()`でテーマの余白を外す（`button_label_room_test`）。
- **ボタン・チップの上下を切らない（所有者の依頼、2026-11-27「こういうことはどの画面でも
  起きないようにしてください」）**：チップの縁取り線はテーマで箱の外側に描く
  （`chipTheme.side`、`strokeAlignOutside`）ので、箱が絵と同じ高さになる所（押せる所を
  縮めたチップ）では、横スクロールの欄・`ClipRect`が線ごと上下を切る。テーマで押せる所
  （padded）と密度（standard）をどの端末でもスマホと同じにしてある（Flutterの既定では
  デスクトップだけ縮み、Linuxの実画面で素材の編集のチップが切れた）。高さを固定した帯に
  チップ・ボタンを並べるときは文字の倍率で広げること（タイムラインのシーンの帯は文字2倍で
  切れた）。`test/helpers/cut_controls.dart`の`cutControls`が、今の画面のチップ・ボタンの
  見える形が切る欄に一部だけ切られていないかを調べる（全画面・ダイアログ・文字1.3/2倍・
  幅のマトリクスの巡回に入れてある）。画面を巡るtestを足すときもこれを呼ぶこと。
- **面の色の決まり（所有者の依頼、2026-11-24「配色の意図が感じられないばらばら感」
  「AI Slopと呼ばれるような出来になるのだけは回避」「見た目や構成をガラッと作り直しちゃってOK」）**：
  画面の地はどの画面もパネルの背景色（用紙）、まとまった行・操作を載せる面はメニューの
  背景色（`cardTheme.color`）の1種類だけで、細い線で縁取り影は付けない。影で浮かせるのは
  ダイアログ・メニュー・知らせ・浮かぶボタン・ドラッグ中の物と、作品の一覧のカード
  （下の段落）だけ。キャンバスの上に浮かぶ窓・ボタン（フォーカスの窓・パネル・
  「操作記録停止」）には影を付けない（所有者の依頼、2026-12-04「黒くて太い縁取りは
  消してください」。testの画像では影が黒い太い縁に描かれる、`automation_recording_pill_flat_test`）。差し色は「赤鉛筆」：
  主な操作・選んでいる状態・リンク・意味のある小さな印にだけ使い、飾りの下地・帯・
  グラデーション・淡い四角のアイコン台・行ごとの色の枠に使わない（色そのものが中身の
  所〔作品・テーマの見本・色の見本・キャンバス〕は別）。設定のような項目の一覧は
  `lib/widgets/grouped_sheet.dart`の`GroupedSheet`（まとまりの名前・補足・行の間の線）と
  `SheetRow`（先頭の印は補助の文字色・名前・補足・末尾・矢印）で作る。行ごとに影の
  ついた角丸カードを並べて隙間で分ける作りに戻さないこと（設定のトップが以前その形で、
  どの行も同じ重さの箱に見え、全部の行にピンクの四角があった）。設定のトップは意味で
  4つのまとまり（全般・描く・操作・見た目・画面・データ・サポート）に分けてある。
- **作品の一覧のカードは薄い影で統一（所有者の判断、2026-12-02「これは逆に薄い影で
  統一しましょう」）**：ホームの作品・フォルダ・書き出した作品・共有のカード、作品広場の
  作品のカード、自分の投稿のカードは、`collection_tile_layout.dart`の
  `collectionTileShadow`（文字色12%・ぼかし8・下へ3px）と角の丸み
  `collectionTileRadius`（14px）。細い線の縁にも、縁も影も無いカードにもしない（以前は
  作品広場だけ細い線、自分の投稿は平らだった）。設定のような行（`GroupedSheet`・
  `SheetRow`）には影を付けない（上の段落の決まりのまま）。
- **行を1つずつ作る一覧（`ListView.builder`）を1枚の面にするときは
  `lib/widgets/sheet_list_segment.dart`の`SheetListSegment`**（2026-11-24）：各行が自分の分の
  面を描き、先頭の行は上の角と縁、最後の行は下の角と縁、2行目からは行の上に字の始まり
  （`dividerIndent`）からの細い線（1px）を置く。面の上下の空きは外の`Padding`で取る
  （面の大きさ＝見えている面にしないと、名前の右のボタンが面の真ん中からずれる）。ヘルプ・
  フォント・ゴミ箱・ミッションの一覧がこの形。行の真ん中を測るテストは、線の1pxを除いた
  行の中身（押せる所の`InkWell`）で測ること。新規プロジェクトの大きさは
  `CanvasSizeOptionRow`（丸い印で選ぶ行。選んだ行を差し色で塗りつぶさない）。
- **面（`GroupedSheet`）の中の行の寸法（2026-12-02）**：`SheetRow`は印24pxの枠＋16pxで
  名前を56px（行の左端から）、名前15px・行間1.4（`kHeadingLineHeight`、下の「くらむぼんの行の高さ」）、補足13px・行間1.45、左右16px。面の中の
  ListTile（スイッチ・チェック・ラジオ・開閉）には`GroupedSheet`が同じ行間・補足・左右の
  余白を`ListTileTheme`で渡す（名前の字は14pxのまま。テーマの名前の書式は大きさも行間も
  持たず、2行に折れると行が接していた）。スイッチの行は`SheetSwitchRow`（名前か補足の
  いちばん広い語〔日本語の表示では日本語の語と後ろに付く句読点まで、描くときにつなぐ
  かたまり〕がスイッチの横に入らない幅ではスイッチを下へ回す。いつもは
  `SwitchListTile`で、キーは`tileKey`）。面のまとまりの名前・補足と`SheetRow`の名前・補足、
  `SheetSwitchRow`の名前・補足は日本語の表示で日本語の語をつなぐ（`japaneseWords`／`wordsText`、
  2026-12-02。筆圧カーブ・手ぶれ補正の画面の補足が「ジェスチャーは引き続 / き使用できます。」と
  折れた）。区切りの線は名前の書き始めから：SheetRowは
  印を外す幅で行の余白から、自前の行は`SheetDividerStart`か`dividerIndent`で
  （テーマの色の行は見本28px＋12px＝56px）。印を外したSheetRowは、長い語が矢印の横に
  入らなければ矢印を外す（語の途中で折らない）。
- **設定を並べて最後に1つの操作で決める画面は、決める操作を画面の下の段に置く（2026-12-02）**：
  書き出し・設定の引き継ぎ・新規プロジェクトは`lib/widgets/bottom_action_bar.dart`の`BottomActionBar`
  （`Scaffold.bottomNavigationBar`、上の線・SafeArea・幅720px）。本文の最後に置くと、スマホでは一番下まで
  スクロールしないと押せず、浮かぶ知らせが重なった。用紙の上の見出しは面のまとまりの名前と同じ書式・位置
  （13px・補助の文字色・面の文字の始まり）、チップは面の上に並べる（書き出し・新規プロジェクト）。
- **図・絵・バッジは、見てすぐ何を示すか言え、決める・分かる助けになるものだけ
  （所有者の依頼、2026-11-24「ここの図って何の意味があるんですか？本当に必要ですか？」）**：
  そうでない飾りは置かない。本物の画面・本物の作品の絵・ただの文の方が良い。空の表示は
  その一覧の物の印（`EmptyStateIcon`、補助の文字色・台や枠なし・40px／低い画面28px）＋題＋
  補足＋次の操作で、点線の枠・差し色の丸い台は付けない（印はどの一覧が空なのかを文より先に
  伝え、文だけだと読み込みに失敗したように見える）。自分で並べる空の表示
  （作品広場のフォロー・ブックマーク・通知）も`EmptyStateIcon`。作品広場の絵の無い作品の
  表紙は`CommunityThumbnailPlaceholder`（用紙＋小さな再生の印。見せかけの絵〔差し色の
  グラデーション・動きのコマの下書き〕を描かない）。題の前の印（ミッションの欄の見出し・
  オパールの残高・契約状態）は文を繰り返すだけなので置かない。設定のような一覧の
  `SheetRow`の印（行を探す目印）と、状態を示す印（受け取れる「！」・鍵）は残す。
- **上部バーの画面名は`FitOrHideTitle`**（判断4をアプリ全体へ、`9a653575`）：
  入らなければ出さない（省略記号で切らない）。データの題（作者名・作品名・
  プリセット名・プロジェクト名）は隠さず1行で「…」。作品広場は題を3行まで
  折る作り。容量削減の画面名もこの形（DISC122。`app_bar_title_fit_or_hide_test`の
  ソースの走査が全画面を見張る）。**スマホのタイムラインの上部バーは例外で、作品名も
  入らなければ出さない**（所有者の判断、2026-12-04「1行にまとめて、作品名が入らない場合は
  無理に表示しなくていいとおもいます。作品名は出せる余裕がある時だけで」）：どの幅・文字の
  大きさでも1行（キャンバスへ戻る・取り消し・やり直し・作品名・ホーム・︙・ヘルプ）、作品名は
  `FitOrHideTitle`（読み上げは見出しの作品名）、ボタンが入らない320px未満の窓ではヘルプを︙の
  最後へ移す。以前の2行目（48px）は縦向きのプレビューへ渡す（`_phonePreviewBonus`。下の段は
  動かない。つまみで決めた高さはこの分を除いた割合で保存する。`timeline_phone_header_one_row_test`）。
  新しい画面を足すときも
  画面名はこれで包むこと。タブは`lib/widgets/fit_or_icon_tab_bar.dart`の
  `FitOrIconTabBar`（名前が全部入るときだけ名前、1つでも入らなければどのタブも
  アイコン。名前は吹き出しと読み上げ）、並べたボタンは
  `lib/widgets/button_row_or_stack.dart`の`ButtonRowOrStack`（1行に入らなければ
  1つずつの行）、項目名と値の行は`lib/widgets/label_value_row.dart`の
  `LabelValueRow`（並べると語の途中で折れるときは値を下へ）。
- **中国語・日本語を含む文の「いちばん広い語」はFlutterの最小の固有幅を信じない**：
  SkParagraphは文全体の幅を答えることがあり、逆に1pxの幅で並べ直すと語結合子
  （U+2060）でつないだ字の間でも折る。`action_beside_or_below.dart`の
  `widestUnbreakableWidth`（1pxで並べ直し、つないだ字の続きは足して1つの
  かたまりとして数える）を使うこと。自分で測り直した幅を答える描画
  （`KeepTogetherText`の`_RenderKeepTogether`）は`ReportsWidestWord`を実装し、
  `ActionBesideOrBelow`はその中を測り直さない（測り直すと`KeepTogetherText`の
  描き直しが3400回に増えた）。行の始めに来てはいけない字（長音符・小さいかな・
  閉じ括弧・句読点）の続きをその前の字とつなぐ部分は`line_break.dart`の
  `lineStartKeepParts`（ブラシ・トーン・スタンプの名前で「ー」が行頭に来ていた）。
  日本語の題（特典の名前など）を語の途中で折らないときは`line_break.dart`の`japaneseWordParts`
  （漢字・カタカナ・英数字の続きに、すぐ後のひらがなを足した語）を`keep`に渡す
  （`keepTogetherWords(japaneseWords: true)`。日本語の表示のときだけ。中国語では漢字の続きが文全体に
  なる）。特典の名前が360pxで「メイキング動 / 画を含む」と折れた（2026-11-27、
  `test/reward_perk_name_word_breaks_test.dart`）。`japaneseWordParts`は漢字の語の前の「お」「ご」、
  漢字の間に連用形の終わりが1字挟まる複合語（読み込み・書き出し・切り替え）、「気に入」、数のすぐ後の
  漢字の語（「20件表示します」）も1語にする（助詞を挟んだ漢字は別の語）。**画面の言語で決めるときは
  `keep_together_text.dart`の`wordsText(context, …)`**（日本語の表示のときに日本語の語と行頭の禁則を
  足した`messageText`）。空の表示の見出し・案内は`empty_state_placeholder.dart`の`emptyStateText`
  （`wordsText`を中央にそろえたもの。前に印を並べる`Text.rich`は`emptyStateLineText`）。`EmptyStatePlaceholder`・
  保存ツリー・作品広場・プレゼント・メイキングの空の表示がこれで、保存したサイズの空の表示が
  「「このサイズを保存す / る」」と折れていた（2026-12-02、`test/empty_state_word_breaks_test.dart`が
  7言語×320/360/390px×文字1/1.3/2倍で見張る）。キャンバスの設定/編集メニュー・色選択のパレット・
  早替えツールの題・フィルターの設定の保存のボタン・選択ツールのボタン・アイコンの説明の知らせ
  （`showIconActionDescription`）も`wordsText`（`test/canvas_panel_japanese_words_test.dart`）。
  レイヤーのパネルのシート・ダイアログの名前と補足（レイヤーの詳細・素材のメニュー・追加・変換）、
  タイムラインのキャンバスサイズ変更、書き出しの画面の形式の説明と注意、プレミアムの案内
  （`premium_lock_widget.dart`）、筆圧の試し書きの案内も`wordsText`／`japaneseWords`（2026-12-02、
  同じtestがキャンバスとタイムラインから開くシート・ダイアログ・画面をスクロールして見る。直す前は
  「アニメーション（キーフレー / ム）」「色 / はそのまま」「コマを繰り返した / り」「四隅をドラッグし /
  て」と折れた）。レイヤーの詳細の「明度で透過」は、説明の欄が12字分より狭くなるとボタンを説明の下へ
  回す（`ActionBesideOrBelow`。横に並べると説明が64〜130pxの欄で細切れに折れた）。資料ウィンドウの
  名前は入らなければ出さない（`FitOrHideTitle`。「資料ウィン…」と切れた）。
  **欄の1行に入らない語は、字の間より先に文節の切れ目に近い所で折る**（2026-12-02）：
  `japaneseWordPieces`が語を、前の漢字・カタカナ・英数字の続きのすぐ後の助詞の後
  （「色が / まだありません」。「でき」「です」「でし」は助詞にしない）、2字以上の漢字だけ・カタカナだけの
  続きと後のひらがなの間（「表示 / します」「ブロック / した」）、ひらがなの始めの副詞の後（「まだ / ありません」）で分け、
  `japaneseKeepParts`（語＋かたまり）を`keep`に渡すと、語が入らないときはかたまりの間で、
  かたまりも入らないときだけ字の間で折る（PCの幅600の窓・文字2倍の色選択のパネルで
  「色がまだありませ / ん。」と折れた）。`KeepTogetherText`は入れ子のかたまりを何段でも
  持つ。語の幅を測る所（いちばん広い語）は今までどおり`japaneseWordParts`
  （`test/japanese_word_pieces_test.dart`）。
- **確認・知らせの文は`messageText`、打つ欄のあるダイアログは`typingDialogInsetPadding`**
  （DISC171・172、2026-11-15）：Flutterはハングルのどの字の間でも行を変えるので、
  韓国語の確認の文が「휴지통 / 으로」と語の途中で切れた。`keep_together_text.dart`の
  `messageText`は韓国語の語と「数＋単位」を`KeepTogetherText`でつなぐ（欄の1行に
  入らない語だけは字の間で折る、`Text.data`・読み上げは元の文。`keepLineStarts: true`で
  長音符・小さいかな・閉じ括弧でも行を始めない〔活用Tipsの題、DISC225〕）。ゴミ箱へ移す・
  削除する確認の文を手書きの`Text`で書くと`trash_confirm_korean_words_test`の
  走査が落ちる。`KoreanWordsText`は`LayoutBuilder`なので`AlertDialog`の
  `IntrinsicWidth`の中では使えない。320pxの画面では既定の左右の空き（40px）で
  ダイアログが最小の幅280pxより狭くなり、ボタン・題の1語が入らず折れるので、
  打つ欄のあるダイアログは`lib/widgets/typing_dialog_inset.dart`の
  `typingDialogInsetPadding`を`insetPadding`に渡す（キーボードが開いている間は
  上下の空きも取らない）。打つ欄の無い確認のダイアログは同じファイルの
  `dialogInsetPadding`（左右の空きの決め方は同じ、上下は既定のまま）。空きを
  渡していないダイアログも、画面から開けば`menu_surface.dart`の画面ごとの印が
  `NarrowDialogInset`で包み、360px未満ではテーマの`dialogTheme.insetPadding`に
  `dialogInsetPadding`を入れる（DISC211。360px以上と自分で空きを渡したものは
  そのまま。幅で包む・包まないを変えると開いているダイアログの中身が作り直され
  打った字が消えるので、いつも`Theme`で包む）。自分の`Theme`でダイアログを包む
  所（救済のダイアログ、DISC221）と`MaterialApp.router`の`builder`層から開く
  ダイアログには届かない。打つ欄のあるダイアログは、キーボードの間の上下の空きの
  ために`typingDialogInsetPadding`をやはり渡すこと（自分で空きを決めるダイアログは
  `usual:`にその空きを渡すとキーボードの間だけ上下を外す。`NameEntryDialog`は
  キーボードを取り除く前に決める。ホームの外は全部渡した〔DISC222〕、ホームの
  フォルダの編集のダイアログはDISC252）。
  メモの欄のような1行の`TextField`のヒントは
  `hintMaxLines`を付けないと1行で「…」と切れる（DISC192）。
- **フォントの代替列（fontFamilyFallback）は本文用と見出し用で別物**：
  `lib/config/font_fallback.dart`に`kBodyFontFallback`（明朝系）と
  `kHeadingFontFallback`（ゴシック系）の2本がある。**見出し用には明朝を
  絶対に入れないこと**。入れると「550엔」のように極太の数字と細い明朝の
  ハングルが同じ単語内に並んで明確に浮く。この不変条件は
  `test/font_coverage_test.dart`が機械的に守っている。
  併せて、コード中で`TextStyle(fontFamily: 'Kuramubon')`と直接指定すると、
  `TextStyle.merge`の仕様で**祖先の（＝本文用の）**代替列を継承してしまう。
  見出しフォントを直接指定する新しいコードを書くときは、必ず
  `fontFamilyFallback: kHeadingFontFallback`も併記すること
  （既存192箇所は対応済み）。
- **ARBへ文言を足したらサブセットフォントを作り直す**：韓国語・簡体字は
  `assets/fonts/Noto*Subset.ttf`（Noto Serif KR/SC・Noto Sans KR/SC Black
  から、UIに出る文字だけを抜いた改変版。元の約75MB→約3.6MB）で補完して
  いる。`lib/l10n/app_*.arb`に新しい文言を足すと、増えた文字がサブセットに
  入っていないためその字だけシステムフォントで表示され、見た目が崩れる。
  `python3 tool/build_fallback_fonts.py <元フォントのディレクトリ>`で
  作り直すこと。中国語の2つ（本文のNoto Serif SC・見出しのNoto Sans SC Black）には
  ARBの字に加えてlib配下の手書きの文字列の漢字・かな・全角の字（本文は空白も）、
  韓国語の2つにはlib配下の手書きの文字列のハングルも入れてあるので、lib配下に
  新しい漢字・かな・ハングルの文字列を足したときも作り直すこと（2026-12-04、
  言語ごとの文をDartに手で書いた`community_notice.dart`の「팀」「团队」が抜けていた）。`test/font_coverage_test.dart`が取りこぼしを検出する
  （実際に「객」1字の欠落をこれで検出した）。
  ★フォントのcmapを自前で解析する処理を書く場合、**platformID 1
  （Macintosh）のサブテーブルは絶対にUnicodeとして数えないこと**。
  非Unicodeのマルチバイトコードなので、「収録していない字を収録済み」と
  誤判定する（サイト側でこれにより91字が欠落する不具合を起こした実績が
  ある）。読んでよいのはplatformID 0（Unicode）と3/1・3/10（Windows）だけ。
  また、カバー判定は**スタックごとに単独で**行うこと。本文用が持っていても
  見出し用の字抜けは埋まらない（和集合ではなく積集合で判定する）。
- **同梱フォントを増やしたらライセンス登録も3箇所必要**：`assets/fonts/`
  配下は`showLicensePage`に自動収集されない。`assets/licenses/
FONT_LICENSES.txt`への本文・著作権表示の追記、`license_screen.dart`の
  クレジット、`main.dart`の`_registerBundledFontLicenses()`の
  パッケージ名一覧、の3つを揃えること（`test/font_license_test.dart`が
  監視）。太さ固定やサブセット化はOFL上の「改変版」にあたるので、その旨と
  取得元も書く。Noto Sans KR/SCは予約フォント名（Reserved Font Name）
  `Source`を持つため、採用するファミリー名にこの語を含めてはならない。
  ツールバーの消しゴム・バケツ塗り・図形の印は同梱の`NiarimToolGlyphs`（`assets/fonts/NiarimToolGlyphs.otf`、
  Font Awesome Free 7 Solidの3字だけ、2.2KB。`lib/widgets/tool_glyph.dart`の`ToolGlyph`で描く）。
  font_awesome_flutterのパッケージは入れない（使わないBrands・Regularの書体約0.3MBもアプリに入っていた、
  2026-12-02）。印を足すときは`tool/build_tool_glyphs_font.py`の`CODEPOINTS`に足して作り直す
  （`test/tool_glyph_font_test.dart`）。
- **文字の縁取りは、縁取りの色の線（太さ＝縁取りの幅×2・角と端は丸）と塗りで描く（所有者の依頼、2026-12-06
  「テキストの縁取りを見ると文字の端がバサバサになっている」）**：`text_render.dart`の`_outlinePaints`・`_paintOutline`
  （横書き・ルビ・縦書き・縦中横の全部）。文字を8方向へずらして重ねる作りに戻さないこと（方向の間が欠け、細い線の周りに
  櫛の歯が並んだ）。半透明の縁取りは不透明で描いてから`saveLayer`で1回だけ透かす（線・塗り・隣の文字の縁取りの重なりで
  濃くならない）。`test/text_outline_smooth_test.dart`が距離変換で欠け・出っ張り・縁のずれを以前の描き方と比べる。
- **文字のフォントは`TextFontField`（`lib/widgets/text_font_picker.dart`）で選ぶ（所有者の依頼、2026-12-06）**：キャンバスの
  テキストツール・タイムラインの文字の素材・文字のウォーターマークの3か所。ダイアログの中で、同梱の書体（`kBundledFonts`：
  源ノ明朝・白光明朝・くらむぼん・Dela Gothic One）・ダウンロード済み・読み込んだ書体を選び、端末のTTF/OTFを読み込み、
  カタログ（約2100書体）を検索・文字・分類で絞ってダウンロードできる（終わったらその書体を選んで閉じる）。カタログは
  起動では読まず、一覧を初めて開いたときに`FontService.loadCatalog`で読む（それまで`catalog`は空。testは
  `await fonts.loadCatalog()`）。`rootBundle.loadString`は50KBを超えるアセットを別のisolateで直し、widgetのtestの偽の
  時計では終わらないので、`load`して自分で直す。ダウンロードの途中は`FontService.isDownloading`（設定と文字の入力の
  両方から押しても1回だけ取る）。カタログを作り直すときは`scripts/build_font_catalog.py`（全部のURLをHEADで確かめ、
  `subsets`・`sizeBytes`を付ける。Noto Sans/Serif JPの太さ違いはnotofonts/noto-cjkの配布物で、ライセンス文は
  `licenseUrl`）、整形はPrettier。
- **SVGレンダリングエンジンごとの`<mask>`対応差**：`cairosvg`（Python）は
  `assets/logo/app_logo.svg`が使う`<mask>`要素（ペンとフィルムコマ交差部の
  斜め切り欠き等）を正しく解釈できず、切り欠きが消えて塗りつぶし帯になる
  不具合があった。アプリ内（`flutter_svg`）とChromium（Blink）は仕様通りに
  描画できる。`tool/gen_app_icon.py`はこの理由でChromium
  （Playwright経由、`_find_chromium_executable()`でプリインストール済み
  バイナリを自動検出）を使っている。今後SVGから画像を生成するツールを
  増やす場合もcairosvgは避けること。
- **`ExportEngine`は`Theme`/`BuildContext`にアクセスできない**：
  ウィジェットツリー外の純粋な描画エンジンのため、エンドカード
  （`_renderEndCardPng`）とGIFの隅のロゴのバッジの色は既定テーマのアクセント
  カラー（`0xFFFF5C7A`、`lib/engine/corner_logo.dart`の`niarimBadgeColor`）を
  直接ハードコードしている。この値は
  `tool/gen_app_icon.py`・`pubspec.yaml`の`adaptive_icon_background`と
  合わせて**3箇所を同期**する必要がある。既定テーマの配色を変更したら
  3箇所とも更新すること。
- **R8（コード圧縮）を疑う前に本当にR8が原因か切り分けること**：過去に
  実機起動直後クラッシュの原因をffmpeg関連ライブラリの切替と誤って
  結び付け一度全面revertしたが、真因はリリースビルドのR8
  （`isMinifyEnabled`）が2つの異なるクラスを誤除去していたことだった
  （1. 自作の`HardwareVideoEncoder`〔Kotlinの`object`〕のシングルトン
  インスタンスフィールド、2. `google_mobile_ads`が内部で使う
  WorkManager/RoomのWorkDatabase実装クラス。後者は
  `androidx.startup.InitializationProvider`というContentProvider経由で
  `Application.onCreate()`より前に初期化されるため、通常の未捕捉例外
  ハンドラーでは原理的に捕捉できないタイミングで落ちており、原因特定に
  最も時間がかかった）。`android/app/proguard-rules.pro`へのkeepルール
  追加（自作コード一式・`androidx.work`/`androidx.room`/
  `androidx.startup`）で両方修正し、**この修正込みのR8有効ビルド
  （`isMinifyEnabled = true`）をユーザーが実機に再インストールし、
  起動・書き出しとも正常に動作することを確認済み**（詳細は
  `docs/AI設計書/12_実装チェックリスト.md`「R8起動時クラッシュの真の
  原因を実機バグレポートで特定」の節）。この経緯があるため、実機での
  原因不明のクラッシュ（特に例外ハンドラーでも捕捉できないもの）に
  遭遇したら、まずR8のusage.txt（GitHub ActionsのArtifactに残る）や
  ユーザーに取得してもらうAndroidの「バグレポート」機能でのログ確認を
  早い段階で検討すること。
- **表示言語を選んでいないときは端末の言語で始まる（テストは日本語の端末）**：
  `SettingsService.init`は保存された`language`が無ければ
  `appLanguageCodeFor(端末の言語の並び)`（`lib/utils/app_locale.dart`）で
  7言語のどれかに決める（優先順に最初に対応する言語、台湾・香港・マカオの
  中国語は繁体字、どれも対応していなければ英語〔ユーザー指定〕。保存は
  しない。起動に失敗した画面も同じ決まり）。以前は
  端末の言語に関係なく日本語で始まっていた。flutter_testの端末は英語
  （en_US）なので、`test/flutter_test_config.dart`が全テストを日本語の
  端末（`SettingsService.deviceLocales`）として動かす。英語の端末を試す
  テストはその中で`deviceLocales`を差し替え、`tearDown`で戻すこと
  （`test/initial_language_test.dart`が実例）。
- **アプリで起きたエラーは設定の「エラーの記録」で見てコピーできる**
  （`/settings/error-log`、`lib/screens/settings/error_log_screen.dart`）：
  `AppErrorReporter.recentErrors`（新しい順に最大20件、先頭に時刻）を出す。
  アプリを閉じるまでの分だけで保存はしない（エラーの中から設定を書くと
  失敗の連鎖が起きうるうえ、設定の引き継ぎに混ざるため）。記録する前に
  `maskPersonalDetails`でメールアドレス・IDトークン・Bearer・URLの
  `token=`/`key=`等を伏せる。新しく例外の文にログインの情報が入る処理を
  書くときは、伏せ方の規則に足すこと（`test/error_log_screen_test.dart`）。
- **保存済み設定は`prefs.getInt`等で読まず、`prefs.readInt`等で読むこと**：
  SharedPreferencesの`getInt`/`getBool`/`getDouble`/`getString`/
  `getStringList`は`as int?`でキャストするため、同じキーに別の型の値が
  入っていると例外を投げる。起動処理（各Serviceの`init`）でこれが起きると
  **起動失敗画面から何度やり直しても同じ所で止まり、二度と起動できない**
  （版の間でキーの型を変えた・設定ファイルが壊れた場合。実際に再現した）。
  `lib/utils/tolerant_preferences.dart`の`readInt`等は型が違えばnull
  （＝未設定）を返し、値は書き換えずに`AppErrorReporter`へ記録する。
  `test/startup_failure_recovery_test.dart`が、lib配下の全リテラルキーへ
  別の型の値を入れて起動できること・`prefs.getXxx(`が残っていないことを
  見張っている。
- **起動処理（`buildAppProviders`）へServiceを足すときは`enter`と`own`を通す**：
  途中の初期化が失敗すると、それまでに作ったServiceを逆順に破棄してから
  `AppStartupException`を投げ、`main.dart`が起動失敗画面
  （`lib/widgets/startup_failure_app.dart`、7言語・「もう一度試す」）を出す。
  `own(...)`を通さないServiceは破棄されず、やり直しで購読やリスナーが
  二重になる（課金の購入通知を二度処理する等）。**プロセスに1つしか無い
  ものを握るService**はやり直しで作り直されても壊れないようにすること：
  GoogleSignInの`initialize`は1プロセス1回しか呼べないので
  `GoogleAuthService`が`Expando`で使い回し、共有チャンネルのハンドラーは
  持ち主だけが外す（`ShareIntentService`）。実画面で確かめるときは
  デバッグビルドを`--dart-define=NIARIM_DEBUG_FAIL_STARTUP_STEP=brush`
  （処理名は`enter`の引数）で起動すると、最初の1回だけその処理の直前で
  失敗する。
- **作品の保存先を読めないときは起動を止めず、知らせて「再試行」で読み直す（DISC082）**：
  `SaveTreeService.init`（＝`loadUnread`）と`ProjectService`の読み込みは、
  `projects`フォルダを一覧できなくても例外にしない（以前は`listSync()`がtryの
  外にあり、権限・一時的な不調で起動が失敗した）。読めなかったことは
  `ProjectService.projectsLoadFailed`で覚え、`ProjectsLoadFailureNotice`
  （`lib/widgets/projects_load_failure_notice.dart`）がホームのプロジェクト・
  共有の「受け取ったもの」・ゴミ箱・設定の引き継ぎに出す。「再試行」
  （`retryLoadProjects`）は走っている読み直しに合流し、終わると
  `onProjectsReloaded`（`app_bootstrap.dart`で`saveTreeService.loadUnread`）で
  手動の保存も読む。決まり：（1）読めていない`SaveTree/index.json`は表示にも
  上書きにも使わない（確かに無いときだけ新しく書く。壊れたUTF-8は「読めない」
  ではなく壊れた一覧として保存のファイルから拾い直す）、（2）フォルダが
  `existsSync`で偽でも、`listSync`が`PathNotFoundException`を投げたときだけ
  「作品なし」と見なす、（3）読めていない間は「ありません」の文を出さない、
  （4）知らせが消えるときはフォーカスを画面（`screenFocus`、無ければその
  画面のスコープ）へ戻す（戻さないと、キーボードの次のEnterが前の部品を
  動かす）。実画面で確かめるときは一般ユーザー（`runuser -u nobody`）で
  動かすこと（rootは`chmod 000`を無視する）。見張りは
  `test/startup_unreadable_projects_folder_test.dart`（`IOOverrides`）。
  読めない作品を含むゴミ箱のフォルダは理由を出し、完全削除・空にする・自動削除を
  しない（`trashedFolderHasUnreadWorks`。復元・コピーはできる）。作品を読めない間も
  フォルダはゴミ箱へ移せ、そのとき読めなかった中の作品（`TrashedFolder.unreadProjectIds`）
  だけが、読めたときにゴミ箱のそのフォルダへ入る（読めた後にフォルダを指した作品・
  お気に入りは入れない。入れると手動の保存の読み込みで戻った作品が期限で消えた）。
  そのフォルダも、移したときに読めなかった作品が読めるまでは同じく残し、行は
  「中身なし」・少ない件数を出さず理由だけ（`trashedFolderMayGainWorks`）。
  自動削除を止めるのは保存先を一覧できないときだけ。保存の一覧を読めない間のメモ・
  保存は読めたときに重ねて残し、何も消さない（DISC083〜086、2026-11-13）。
  保存の画面（スロット・ツリー・保存の管理）は一覧を読めないとき「保存データなし」
  「＋」を出さず、知らせと「再試行」（`SaveTreeService.retryReadList`、その作品の
  一覧だけ）を出す（`saveListUnreadable`）。読めない間の保存は保存ごとに控え
  `{id}.pending.json`（`SaveTreeService.pendingSuffix`）を残し、次に読めたとき
  （次の起動を含む）スロット・コメント・メモごと重ねる。控えを消すのは一覧を
  書けた後か、その保存を消した・上書きしたときだけ（読めない控えは消さない）。
  **保存は「保存」を押したときに見せていたスロットの中身で行うこと**
  （`beginSlotSave(…, replacing:)`→`saveToSlot(intent:)`）：書き終える時点の
  一覧で置き換える保存を決めると、保存中の読み直しで入った、利用者に見せて
  いない前の保存を消した（DISC094〜096、2026-11-13）。
  保存の失敗は黙らない（DISC101〜104、2026-11-13）：削除できなければ一覧に残して
  「保存データを削除できませんでした」（`deleteSaveWithFeedback`）、一覧を書けなければ
  メモ・名前の変更は`false`を返して知らせる（`saveListUnwritten`・`saveListProblemText`）、
  前の保存の後片付け（サムネイル・控え）を消せないだけなら記録して保存は成功のまま。
  保存の画面の上部バーは`save_screen_app_bar.dart`（入らない画面名は出さない・「保存」は
  入らなければアイコンだけ。判断4がアプリ全体に入ったら共通の部品へ置き換える）。
  ツリーは`ListView.builder(reverse: true)`で下から伸びる作り（所有者の依頼）なので、
  保存が1つでも根は一番下に出る。
- **設定の引き継ぎ（.niatra）の読み込みは「この端末の内容を失わない・読み直しても変わらない」（DISC062）**：
  受け取った一覧の項目は各サービスの`mergeTransferred`が`lib/utils/transfer_merge.dart`の
  `mergeTransferredItems`で取り込む（IDは元のまま、同じ中身は同じ項目として整理〔お気に入り・
  タグ〕だけを合わせ、食い違った物は「名前 (コピー)」として足して知らせる。足した複製・つないだ
  項目は`TransferCopyRecord`〔保存キー`transfer_copies.*`〕に残し、読み直しで同じ項目を選ぶ）。
  ブラシの太さ・不透明度はキャンバスで描くだけで変わるので比べない。「端末保存データ」は保存を
  生のまま書き換えないこと（動いているサービスが次の保存で戻し、起動し直すとこの端末の物が
  消えた）。**新しい保存キーを足したら`lib/engine/niatra_serializer.dart`で、設定として移すか
  この端末の記録（`deviceRecordKeys`：作品・ファイルの場所・購入・知らせ等）かを決めること**
  （`test/niatra_transfer_saved_keys_test.dart`がlib配下の全キーの分類を見張り、決めないと落ちる）。
  Linuxの実画面では共有に対応していないので、書き出しの中身はデバッグのVM serviceで取り出し、
  読み込みのファイル選択はD-Busのportal（`dbus-run-session`＋xdg-desktop-portal-gtk）の中で
  動かす（無いと「読み込み」が何も起こさず、例外はログにだけ出る）。
- **自動塗り設定は作品と一緒にIDのまま行き来する（分担作業。所有者の依頼、2026-12-01「分担作業を行き来
  できるようにしてください。自動塗り設定を含めるかどうかはチェックボックスで任意で選べるようにしてください。」）**：
  レイヤーはパーツをIDだけで指し（`Layer.partId`）、作品の絞り込み（`enabledAutofillPresetIds`）は設定のIDなので、
  設定のIDを変えて受け取ると作品のレイヤーは前の設定のパーツを指したままになる（以前の.niafillの読み込みは
  いつも新しいIDで足し、色を決める人が直した設定を返しても線画のレイヤーを割り当て直す必要があった）。
  .niashareを作るときの確認（`showMaterialIncludeDialog`）に「自動塗り設定を含める」（作品が使う設定があるときだけ
  出し、既定はオン）。入れるのは`AutofillPresetService.presetsUsedBy`（レイヤーが割り当てたパーツを持つ設定と、
  絞り込んだ設定）を`toSharedJson`（画像の場所・お気に入りは入れない）で`Autofill/presets.json`
  （`NiaproSerializer.autofillPresetsEntry`、`NiaproData.autofillPresets`）。受け取るとき（.niashareは
  `received_work_import.dart`の`importReceivedWork`、.niafill・設定のカードは自動塗り設定の画面の読み込み）は
  `placeReceivedAutofillPresets`→`AutofillPresetService.placeShared`：この端末に無い設定はIDのまま足す、受け取った
  中身をもう持っている設定（設定そのものの項目と、受け取ったパーツだけを比べる。この端末だけのパーツは比べない、
  `AutofillPreset.holdsSharedContentOf`）は聞かずにそのまま使う、中身の違う設定は1つずつ「上書きして更新」（IDは
  そのまま。受け取った設定に無いこの端末だけのパーツは、使っている作品が無くても**どれも消さずに**後ろへ残す〔作品
  だけでなく手動の保存・自動保存のレイヤーもパーツをIDで指し、後で読み込んだ保存が無いパーツを指すことになるため。
  「この端末の内容を失わない」〕。お気に入り・画像はこの端末のまま。中身の変わったパーツの塗りに更新マーク）か
  「別の設定として追加」（新しいID。受け取った作品のレイヤーと
  絞り込みは`withPlacedAutofillPresets`で足した設定へ付け替え、前からある設定を指さない）かを聞き、取り消したら設定も
  作品も変えない。受け取ったパーツのIDがこの端末のほかの設定のパーツと同じなら新しいIDにして付け替える。
  **.niatra（設定の引き継ぎ）はこの確認を出さない別の決まり**：自分の端末どうしの丸ごとの移し替えで、読み直しても
  変わらないこと・この端末の内容を失わないことが先（同じIDで中身が違えば今までどおり複製を足し、移す作品はその複製を
  指す＝「別の設定として追加」と同じ結果）。`autofill_share_round_trip_test`（2台の行き来）・
  `autofill_preset_share_placement_test`・`autofill_niafill_import_conflict_test`が見張る。
- **作品広場はこのコンテナの中だけで通して確かめられる（ローカルの作品広場、2026-12-04）**：
  `backend/test/e2e/`の`LocalPlaza`が本物のhandlerをHTTPの包みの後ろに置き、DynamoDB Local（Docker）の上で
  動かす。表・GSI・Lambdaの環境変数・Streamsの絞り込みはCDKのスタックを手元で合成して読む（`stack.ts`。
  手で写さない）。外のサービスはテストのプロセスの中だけで置き換える（GoogleのIDトークンは手元の鍵で署名、
  YouTube・FCM・Resend・Googleのトークンの口は`fetch`を偽物へ、ほかの外への通信は失敗させる）。**本番の
  コード（`backend/src`・`lib`）に試験用の切り替えを足さないこと**（`plaza-e2e-isolation.test.ts`・
  `test/plaza_e2e_app_seams_test.dart`が見張る）。サーバーの通しのtestは`NIARIM_PLAZA_E2E_DYNAMODB`が
  あるときだけ動く（`backend/test/plaza-e2e-*-dynamodb-local.test.ts`）。アプリの実画面は
  `integration_test/plaza_e2e_test.dart`（Linux・Xvfb、`serve.ts`のHTTPSとCONNECTの口、テストの中だけの
  `HttpOverrides`とGoogleSignInの実装）。何をどこで確かめたかは`backend/test/e2e/COVERAGE.md`、走らせ方は
  `README.md`。作品広場のサーバーかアプリの画面を変えたら、関係する通しのtestを流すこと。本番で1回
  投稿して消すまでの確かめは`backend/scripts/plaza-production-run.mjs`（既定では何もしない。所有者の準備は
  `backend/test/e2e/PRODUCTION_RUN.md`、同じスクリプトを手元で空回しする
  `plaza-e2e-production-run-dynamodb-local.test.ts`）。
  **アカウントを名指す記録の種類を足したら、アカウント削除（`src/batch/accountErasure.ts`）で消すか、
  プライバシーポリシーの第7条6項の残すものに当たるかを決め、`plaza-e2e-erasure-dynamodb-local.test.ts`の
  作る記録と種類の一覧にも足すこと**（2026-12-04）：このtestはAPIで全部の種類の記録を作ってから削除し、
  表のどの行にもID・Googleの識別子・メールアドレスが残らないこと、残すもの（2時間の識別子のハッシュ・24時間の
  受付・中身を除いた報酬広告の受領・作品IDだけの墓標）がその形であることを見張る。宛先つきのプレゼントの
  `eligibility.accountIds`と通報メールの間隔の記録（`MODERATION_NOTICE#USER#…`）が残っていた。
  あわせて、サーバーが端末で表示させるプッシュ通知の種類（`communityKinds`）を足したら、Androidの
  `CommunityNotices.kt`の表と7言語の文字列にも足すこと（知らない種類は端末で捨てられる。運営からの知らせ4種類が
  出ていなかった。`test/android_push_notice_kinds_test.dart`が見張る）。一覧をページで返すAPIは、そのページに
  要る行だけを読む（リポストの一覧は全部の作品を読んでから切っていた。`user-reposts.test.ts`が読む回数を見張る）。
  **利用者ごとに数が限りなく増える一覧（ブックマーク・リポスト・フォロー中・フォロワー）は1ページ25件（`limit`は
  1〜25、外は400`INVALID_PAGE_SIZE`）で、続きは`cursor`**（2026-12-04）：ブックマーク・リポストは新しい順で、
  カーソルは最後の行の時刻と作品ID（`src/lib/ownLists.ts`の`timedPage`。間に足した・外した行があっても
  重ならず飛ばさない。別の一覧のカーソルは400`INVALID_PAGE_CURSOR`）。記録（`BOOKMARK#{作品ID}`・`REPOST#…`）は
  作品IDのキーで、見つけるためにそのまま残し、同じトランザクションで時刻の順のキー（`BOOKMARK_TIME#{時刻}#{作品ID}`・
  `REPOST_TIME#…`、記録が時刻を持つので外すときも見つかる）を書き・消す。1ページはそのキーの1回のQuery（Limit）で読み、
  作品と投稿者はそのページの分だけ読む（`src/lib/ownLists.ts`、2026-12-04）。前からある記録にキーを足すまで（本番は
  デプロイの後に`backend/scripts/backfill-own-list-time-keys.mjs --apply`、README「作品広場の索引の作り直し」の2の6。
  終わると印`OWN_LIST_TIME_KEYS/META`を書く）は、今までどおり記録を全部読んで選ぶ。ブックマーク・リポストを書く・
  消す処理を足すときは、時刻の順のキーも同じトランザクションで書き・消すこと（アカウント削除もキーを消す、
  `plaza-e2e-erasure`・`own-list-time-keys`）。フォロー中・フォロワーはアカウントIDの順で、
  カーソルは最後のID（1回のQueryで26件、アカウントはBatchGet）。フォロー中だけ強整合性（自分の操作の直後に読む）。
  アプリが作品のカードに付ける印（ブックマーク済み・リポスト済み・フォロー中）はIDだけの`GET /me/social`
  （記録だけを強整合性で読む。作品・アカウントは読まない）で、一覧の画面は`CommunityService`の
  `loadMoreBookmarks`・`loadMoreOwnFollowing`等で次のページを読む（読み込み中・失敗・再試行は作品広場の
  ほかの一覧と同じ。フォロワーの一覧は画面が自分でページを持つ）。
  キーを足した後は1ページの読みは記録の数で変わらない（1,000件で約17・15.5 RCU）。記録を全部読む`/me/social`は
  今も記録が千件増えるごとに約63 RCU増える（`backend/README.md`の「自分の一覧のページ送り」）。アプリは`/me/social`を
  起動（セッションの始め）とログインの後に1回だけ読み、画面ごとに読まない（`community_social_once_per_session_test`）。
  **フォロー中のフィードは、変わった投稿者のページだけを読み直す**（2026-12-04、`src/lib/feedChanges.ts`）：
  フォロー中のページ（作品・リポスト・名前とアイコン）を変える書き込みは、書いた後に`noteFeedChanges`で小さな行
  （`FEED_CHANGES#{UTCの日}`、1 WCU、GSIの属性なし、1日で消える）を書き、アプリは`GET /me/feed-changes?since=`で
  前に読んだ時刻からの変化（ハッシュだけ）を聞いて、変わったページだけを読む。**そういう書き込みを足したら、書いた後に
  `noteFeedChanges`を呼ぶこと**（`backend/test/feed-changes.test.ts`がソースを走査する。統計の掃引の索引の修復
  〔`statsSweep.ts`〕だけは除く）。作品を外す書き込みは`markRecentlyHidden`の印を読むので行は要らない。セッションの
  最初の読みは今までどおり全部のページを読む（1人約9.9 RCU、README「測った値」の見積もり）。
- **作品広場の投稿者名・アイコンは投稿者のアカウントの行（`USER#{id}/META`）だけが元（所有者の判断、2026-12-04
  「作品広場内で使われる投稿者名やアイコンはすべて管理画面に出る内容で統一してください」）**：作品の行に名前を
  写さない（`toPublicWork`は名前を入れず、返す前に`backend/src/lib/authorProfiles.ts`の`withAuthors`／`withAuthor`が
  その返事に出る投稿者を1回のBatchGet〔最大100件ずつ・読み残しは読み直す・結果的整合性で1人0.5 RCU〕で足す。
  動いているLambdaは60秒覚える、名前を更新したLambdaはその人を忘れる）。以前の版が作品の行に残した写しは読まない。
  作品を返す道を足すときは`withAuthors`を通すこと（`author-profile-single-source.test.ts`がソースを走査する）。
  名前での検索（`worksLatest.ts`）は今の名前で探す：1回の返事で読む名前は25人（12.5 RCU）までで、名前の要る作品の
  手前で止めてそこからの続きのカーソルを返す（作品を飛ばさない）。名前の多い検索は「もっと見る」で何回かに分かれる
  （100人が1作品ずつで、1人の名前を最後まで探すのに4回・表51 RCU・GSI4 21 RCU。測り方は
  `plaza-author-name-cost-dynamodb-local.test.ts`）。どの画面でも今の名前が出ることは
  `plaza-e2e-author-names-dynamodb-local.test.ts`。
- **サーバーのYouTube Data APIの呼び出しは、1日の割り当て（通常の10,000単位）の共有の予算から取る（所有者の判断、
  2026-12-04「1日の上限を付ける」「割り当て使い切られないように対策入れましょう」）**：呼ぶ前に
  `backend/src/lib/youtubeQuotaBudget.ts`の`takeYoutubeQuota`（人が待つ要求は`takeYoutubeQuotaOrPause`＝429
  `YOUTUBE_CHECK_PAUSED`）を通す（`youtube-quota-budget-callers.test.ts`がsrc配下の呼び出しを走査する）。閲覧（作品を
  開いたときの確かめ・コメント）はその日の合計8,000で止まり、`unknown`・前に読んだコメント・「表示できない」に落とす
  （エラーにしない）。投稿の確かめ・チャンネル名の更新は合計9,300かこの種類だけで3,000、毎日の公開状態の確認・予約公開・
  統計の取り直しの公開状態は9,800まで。アプリが自分で呼ぶサムネイルの設定（62単位）は予約（`customThumbnail`）で数える。
  投稿者が作品管理で変えるYouTubeの動画の設定（下の段落）は`edit`の分（1回51単位、新しいサムネイルなら＋50）で、合計9,300か
  この種類だけで1,500で止まる。
  日は太平洋時間の0時で替わる。数は日ごとの1項目（`YOUTUBE_QUOTA#yyyymmdd`/`DAY`、GSIの属性なし、TTLで消える）へ、
  インスタンスが25単位か1分ごとに`ADD`する（backend/README.mdの「YouTube Data APIの1日の割り当て」）。
- **YouTubeで動画を削除した作品は、毎日の公開状態の確認が作品IDだけの墓標に置き換える（所有者の判断、2026-12-04
  「youtube側で消したらいいだけじゃないですかこれ？」）**：NIARIMの中では作品を消せない（403 `WORK_DELETION_DISABLED`）ので、
  投稿者はYouTube Studioで動画を削除する。毎日の確認（`backend/src/batch/youtubeStatusCheck.ts`）は、`videos.list`に無い動画
  （削除か非公開か区別できない）をYouTubeのoEmbed（APIキー・割り当てを使わない。404＝無い、200・401・403＝ある）にも聞き、
  「無い」なら`youtubeGoneAt`を書き、24時間以上あけた後の回にまた「無い」なら作品を墓標（`WORK_TOMBSTONE`、アカウント削除と
  同じ形）に置き換えて詳細を消す（`removeGoneWork`、1つのトランザクション。動画を消してから2〜3日）。動画が戻った・oEmbedが
  「ある」・非公開と答えたら印を消す。oEmbedの答えは、同じ回に参照の動画（`jNQXAC9IVRw`）が200を返したときだけ使い、
  つながらない・遅い・5xx・割り当て切れでは何も変えない。**消した作品は戻せないので、確かめ方を変えるときもこの2つの守り
  （2回・24時間と参照の動画）を外さないこと**（`plaza-e2e-youtube-gone-dynamodb-local.test.ts`・`youtube-status-check.test.ts`。
  oEmbedの答え方を手元で確かめる手順はbackend/README.mdの「YouTubeで削除された動画の作品を消す」）。
  NIARIMで非公開にした作品はGSI6の区画`YOUTUBE_UNPUBLISHED`にファイルされ、毎日の確認の3番が同じ決まりで消す（動画が
  無いと答えたら`YOUTUBE_HIDDEN`へ移して印を書き、外した作品と同じく24時間以上あけて消す）。この区画ができる前に非公開に
  した作品（`gsi4pk`も`gsi6pk`も無い）は毎日の確認が回らないので、毎時の統計の
  掃引が同じ決まり（oEmbed・2回・24時間・参照の動画）で消す（プライバシーポリシー第7条6項。所有者の判断、2026-12-04
  「サーバーも直して書く（おすすめ）」）。参照の動画は掃引の`videos.list`の公開状態の呼び出しに足すので、割り当ては
  増えない（1回に聞く作品は49件）。1回目の「無い」で印を25時間後へ早める。作品広場にない間に付けた印は、作品広場へ
  戻す・28日ごとの一巡が索引を直す・毎日の確認が「無い」以外で外すときに消す（毎日の確認の24時間に数えない）。
  予約公開を待つ作品（`SCHEDULED`）はどちらでも消さない。
  **1回目の「無い」から消すまでの間、作品管理はその作品に「YouTubeで見つかりません • 数日で作品広場から消えます」と出す**
  （所有者の判断、2026-12-06「「見つかりません」と出す」）：投稿者の一覧の返事（`toOwnerWork`、`/me/works`・`/me/works/{id}`・
  自分の`/users/{id}/works`）に`youtubeGoneAt`を入れ、アプリはその作品のカードと作品ごとの設定（`communityWorkSettingsGoneOnYoutube`の
  知らせ）に出し、作品広場で公開し直す操作を止める（以前は「YouTubeが非公開のため一時的に非表示」と出て、数日後に何も知らせず
  消えた。`test/community_youtube_gone_notice_test.dart`・`plaza-e2e-youtube-gone-dynamodb-local.test.ts`）。
- **投稿した作品のYouTube側の設定は、作品管理の「YouTubeの動画の設定」で投稿者が変える（所有者の判断、2026-12-06
  「権限を広げて全部変更可」）**：投稿のときに決めたもの（YouTubeのタイトル・説明・公開範囲〔限定公開・公開・非公開・
  日時を指定して公開〕・改変・合成の申告・子ども向けの申告・サムネイル）を後から変えられる
  （`lib/screens/community/community_work_youtube_settings_screen.dart`、作品ごとの設定の行
  `communityWorkSettingsYoutubeSettings`から開く）。YouTubeはアプリが投稿者のログインで自分で呼ぶ
  （`GoogleAuthService.youtubeManageAccessToken`＝`youtube.force-ssl`、初めて開いたときにGoogleの画面で許可を聞く。
  `lib/services/youtube_video_edit_service.dart`）。**`videos.update`は`snippet`・`status`を丸ごと置き換える**ので、先に
  `videos.list`で読んだ書き込める項目（タグ・カテゴリ・言語・埋め込み・ライセンス・統計の公開）をそのまま送り返し、
  変えた項目だけを差し替える（`YoutubeVideoSettings.updateBody`。送らない項目はYouTubeで消える）。公開日時は「日時を
  指定して公開」のときだけ送る（送らないと予約が消える）。YouTubeは一度も公開していない非公開の動画にしか公開日時を
  付けられないので、今の公開範囲が非公開のときだけ「日時を指定して公開」を出す。保存の順：サーバーの`youtube-edit`で
  割り当てを取る（尽きていたら429`YOUTUBE_CHECK_PAUSED`で、YouTubeを呼ばずに次に変えられる時刻を出す。道の無い前の
  版のサーバー〔`code`の無い404〕ならそのまま進む）→`videos.update`→新しいサムネイルなら`thumbnails.set`（失敗しても
  ほかの変更は残し、そう知らせる）→サーバーの`youtube-sync`で作品を公開範囲に合う区画へ移す（失敗しても変更は
  済んでいるので「作品広場には1日以内に反映されます」）。作品広場の題・説明はNIARIMの作品の情報で、ここでは変えない。
  YouTube Studioのボタンは動画の削除とそのほかの設定のために残す。サーバーの道は`backend/README.md`の「`PATCH
  /works/{id}`」の下。`test/community_work_youtube_settings_test.dart`・`backend/test/work-youtube-settings.test.ts`が見張る。
  プライバシーポリシーの第3条（YouTube）に、この画面で動画の設定を読み取り・変更することと、サーバーがその許可で公開
  状態を1回読み取る（許可の情報は保存しない）ことを書いてある（所有者の承認、2026-12-06。同意の版`2026-12-06`）。
  YouTubeの権限の使い方を変えたら、この条とサイトの`/privacy/`も直すこと。
- **毎時の統計の掃引は作品ごとの印で動く（2026-12-04）**：YouTube APIの開発者ポリシー（III.E.4）で、APIキーで取った
  再生回数・高評価数・コメント数は30日以内に取り直すか消す。`niarim-stats-sweep`（`backend/src/batch/statsSweep.ts`）は
  作品ごとの印（`STATS_DUE`／`<次に見る時刻>#<作品ID>`、GSIの属性なし、`src/lib/statsDue.ts`）の時刻が来た作品だけを
  1時間に1回の`Query`で読み、29日で取り直すか期限（29日目の23時・日本時間）で消す（予約公開を待つ作品は取り直さない）。
  表全体は28日ごとの一巡（時刻の来た印が無い実行だけ）で読み、印と公開中の作品の欠けた索引のキーを直す。読み書きは
  一定の速さ（表の読み2 RCU/秒・書き2 WCU/秒・索引1つに0.5 WCU/秒）に抑え、実行は表の借りで重ならない。以前は表全体を
  毎時25件ずつ`Scan`し、1年で表の読み約6.5 RCU/秒・Lambda月約1,700万回の見込みだった（今は約0.017 RCU/秒・月約790回。
  README「表の中身の手入れ」）。決まり：（1）作品の行を作る処理を足すときは、`worksCreate.ts`と同じく作品より先に
  `statsDueMarkerFor`の印を書く（書かないと次の一巡まで最大28日、その作品は掃引に見られない）。数を書くほかの処理
  （作品を開いたときの取り直し）は印を動かさなくてよい（掃引が時刻の来た印を見て、29日たっていなければ印を移すだけ）。
  （2）YouTubeが返さなかった数を、前の数のまま新しい`lastFetchedAt`で残さない（期限が延びて30日を過ぎても消えない）。
  （3）作品を一覧から外す書き込み（非公開・墓標・ランキングから外れる公開→限定公開）の前に`markRecentlyHidden`
  （`lib/recentHides.ts`）を呼び、失敗したら書かない（`test/recent-hides.test.ts`がソースを走査する）。見張りは
  `stats-sweep.test.ts`・`stats-sweep-contract.test.ts`・`plaza-e2e-stats-sweep-dynamodb-local.test.ts`（取り直しと削除の
  期限・予約公開・索引の修復・限定公開の印）。量は`stats-sweep-cost-dynamodb-local.test.ts`で測る（README）。
- **`backend/`のDynamoDB容量はAlways Free枠（25 RCU/25 WCU）の中**：
  表・索引・割り当ては`lib/plazaIndexLayout.ts`の段階（`backend/cdk.json`の
  `plazaIndexStage`、0〜9）で決まる。段階0は2026-12-04までの本番と同じ（テーブル
  本体15＋GSI 6本 合計8＝23）、最後の段階9は表 読み19/書き15・`GSI2Lean` 1/5・
  ほかの索引1/1（合計25/25。作品広場の早送りの試験で測った量から配った）。
  CloudFormationは1回の更新で索引を1つしか作れず・消せず、射影も作った後に
  変えられないので、本番は所有者のAIが`backend/README.md`の「作品広場の索引の
  作り直し」の手順で1段階ずつデプロイして進める。GSIを足す・割り当てを変える
  ときは段階を1つ足し、どの段階も25を超えないこと（超えるとProvisioned
  Throughputの課金が発生する。`assertCapacityWithinFreeTier()`が`cdk synth`
  ＝CIの`backend-ci.yml`で、`test/plaza-indexes.test.ts`が全段階で見張る）。
  **GSIを4本足すような機能（期間別ランキング等）は枠に入らない**ため、期間別の
  ブックマークランキングは既存のGSI2のキー（段階1で作る`GSI2Lean`も同じキー）に
  期間ごとのパーティション（`BOOKMARK_PERIOD#DAILY#20261227`）を作り、ブックマークの
  登録・解除と同じトランザクションで数える（`src/lib/periodBookmarkRanking.ts`）。
  読むときは上位の作品を結果的整合性で読み（外したばかりの作品だけ強整合性で読み直す、
  下の段落）非公開を除き、1ページに要る作品だけを読み、
  次のページのカーソルは読んだ期間を持つ（`"25.20261227"`、0時をまたいでも
  同じ期間の続き）。再生数のランキング（`RANKINGSNAPSHOT`）と毎日の全件同期
  （`statsUpdate`）は廃止された（`36ad1360`）。代わりに1時間ごとの`niarim-stats-sweep`
  （`src/batch/statsSweep.ts`）が、作品ごとの印（`STATS_DUE`、`src/lib/statsDue.ts`）の
  時刻が来た作品だけ、YouTubeの数を29日で取り直すか期限で消し、28日ごとに表を一巡して印と
  公開中の作品の欠けた索引のキーを直す（下の「毎時の統計の掃引」の段落）。同種の機能を足すときも、
  まずGSIを使わずに済ませられないか検討すること。
  **作品広場の一覧の索引は、コードが読む項目だけを写す（`INCLUDE`）**：
  DynamoDBは索引に写した項目が変わったときだけ索引の行を書き直すので、
  `src/lib/plazaIndexes.ts`の`PLAZA_INDEXES`が役目（ranking・author・authorAll・
  latest）ごとにキーと少しの項目だけを写し、`bookmarkCount`・`repostCount`・
  再生数などの数は写さない（`test/plaza-indexes.test.ts`が見張る）。新着の索引は
  `authorId`（名前での検索で投稿者の行を読む）と`isShort`（横画面・縦画面の新着。
  写さないと縦画面の新着が空になる）、毎日のYouTubeの確認が比べるキッズ向け・
  年齢制限の旗も写す（写さないと外れた旗が残り、旗のある作品を毎日書き直す。
  `queryPlazaIndex`はどの段階でも写した項目しか返さないので、索引から読んだ
  作品の項目を新しく使うときは`attributes`に足すこと）。一覧の索引は
  `queryPlazaIndex`だけで読み（索引の名前をほかの所に直に書かない。同じtestが
  ソースを走査する。新しい索引が無い・作っている途中なら同じキーの古い索引を
  読む）、出す作品の項目は表から読み直す。早送りの試験で測ると、
  ブックマーク1回の索引への書き込みは段階0（`ALL`）の計13.9 WCU（GSI2 8.0）から
  段階9の`GSI2Lean` 4.5 WCUだけになり、リポスト・作品を開いたときの数の保存・
  統計の掃引の数の更新は索引に書かない。
  作品の行に一覧で使う項目を足すときは`attributes`に足し、新しい名前の索引を
  作る段階を足すこと（その索引を作る段階をまだデプロイしていなければ、
  `attributes`に足すだけでよい）。頻繁に変わる項目は写さない。
  容量は`test/plaza-ranking-sim-dynamodb-local.test.ts`（ローカルの作品広場を
  何日分も早送りする試験、動かし方は`backend/README.md`の「作品広場をローカルで
  動かして確かめる」。`NIARIM_PLAZA_INDEX_STAGE`で段階を選ぶ）の
  `NIARIM_PLAZA_SIM_REPORT`で要求ごとに測れる。1日に使う人1,000人のモデルで、
  段階9の割り当ては混む時間の約4.1倍まで足りる（`GSI2Lean`の読みで決まる。一覧を
  多くの人が同じ上のページを読む形で測ると約5.4倍。投稿者名を覚えていないLambdaでは
  約3.0倍。段階0は約3.0倍・2.3倍。2026-12-04の一覧の作品の30秒の覚え・時刻の順のキー・
  フォロー中のフィードの変化の後。アプリの起動の`/me/social`も見込むと段階9で約4.1倍、
  さらに起動のフォロー中のフィードの読み直し〔1人10人をフォロー中〕も見込むと約2.5倍）。
  **作品広場の一覧（新着・ランキング・検索・投稿者のページ・ブックマーク・リポスト）は、
  出す作品を表から結果的整合性で読み、外したばかりの作品だけを強整合性で読み直す**
  （`448a2148`、`src/lib/recentHides.ts`）：作品を一覧から外す処理（非公開・止める・
  削除・アカウント削除・YouTubeの非公開）は、外す前に`markRecentlyHidden`で印
  （`RECENT_HIDES#{時}`/`WORK#{id}`、TTLでその時間の終わりの1日後に消える）を書くこと
  （書かないと、外した直後の一覧に結果的整合性の古い作品が出うる）。一覧で作品を読むときは
  `readWorksById(…, {consistent: "list"})`を使う。一覧が読み直す作品はLambdaのメモリに
  30秒・最大2,000件覚える（`src/lib/listWorkCache.ts`。印のある作品は覚えていても
  強整合性で読み直し、このLambdaのクライアントで書いた作品はすぐ忘れる。一覧の数・題は
  最大30秒前の値になりうる。作品の詳細は毎回読む）。印の読む期間は覚えの時間より長くしておくこと。
  それでも段階9の10倍は表の読み（約33、割り当て19）で入らない。残りは要求ごとのログインの
  確かめ・外した作品の印とブロックの読み・作品を開く読みで、減らす手（GETのログインの確かめを
  短く覚える等）は止めた・消したアカウントの見え方が変わるので所有者が決める（README
  「一覧の作品の30秒の覚え」）。
- **サーバーの書き込みのAPIはアカウントごとの回数の上限を通る（所有者の判断、2026-12-04）**：
  `backend/src/lib/rateLimit.ts`がログインした利用者ごと・種類ごとにLambdaのメモリで数え（表は使わない）、
  超えたら429・`Retry-After`・`code: "RATE_LIMITED"`。**書き込みのルートを足したら`RATE_LIMITED_ROUTES`に種類を
  書くこと**（管理・下見のボット・お問い合わせの受付・AdMobのSSVだけは数えない。`backend/test/rate-limit.test.ts`が
  全ルートを見張る）。アプリは`RATE_LIMITED`を`apiErrorTooManyActions`（`community_error_text.dart`の
  `tooManyActionsText`）で出す。作品を開いたときのYouTubeの確かめは動画ごとに5分覚える（`worksPlaybackStatus.ts`）。
  サーバーに保存したお問い合わせは`ttl`＝受け取った時刻＋365日で消える（プライバシーポリシー第9条4項。前からある
  本番の行はデプロイの後に`backend/scripts/backfill-inquiry-ttl.mjs`で足す、`backend/README.md`）。本番のフラグを
  オフからオンにするときは、`cdk.json`と同じコミットで`backend/deploy-activations.json`の`activate`に名前を足す
  （デプロイの前の確かめが一覧のフラグだけを通す。README「本番のフラグを入れる・戻す」）。
- **ランキングのミッションは、閉じた期間のブックマークランキングの順位で判定する（所有者の判断、2026-12-04
  「２は案A：今の期間別のブックマーク数で判定するように作り直して、ミッションを出して」）**：日本時間の
  デイリー・週間・月間・年間の期間が終わって約10分後に、毎分の処理（`minuteJobs.ts`）の1手順
  （`src/batch/rankingSettlement.ts`）が上位50件を横画面・縦画面で別々に順位付けし（同じ数は同じ順位）、
  期間中のブックマークの下限（`RANKING_MIN_BOOKMARKS`）を満たす作品の記録（`MISSION_WORK#…`の
  `rankAchievements`）に残す。受け取りはこの記録だけを見る（今の順位・上位の割合・48時間の保留は使わない）。
  確定は期間の集計（GSI2の`BOOKMARK_PERIOD#…`）の`ttl`の6時間前までで、止まっていて過ぎた期間は記録だけ残して
  飛ばす。報酬は`creatorRankingRewardsReviewApproved`（cdk.json）が入っているときだけで、切っている間も確定は
  続き、アプリはランキングの行を出さない（`rewardEnabled`）。確定は順位を記録した作品の持ち主へ、作品・期間ごとに
  1回だけ知らせる（`src/lib/rankingNotices.ts`、作品広場のお知らせ`rankingPlaced`と、閉じて1日以内ならプッシュ。
  所有者の判断、2026-12-04「アプリ内のお知らせとプッシュ通知 (Recommended)」。通知の設定は`push_notice_ranking`）。
  作品広場のランキング・新着は`side=landscape|portrait`で分けて読み、各作品の`rankingPlace`はこの確定と同じ
  側ごとの順位（サイトも縦・横で分ける）。期間の区切り・TTL・順位の数え方を変えたら、
  `rankingSettlement.ts`の締め切りとアプリの`lib/utils/ranking_window.dart`も合わせること
  （`backend/test/ranking-settlement.test.ts`・`ranking-missions.test.ts`・
  `plaza-ranking-missions-dynamodb-local.test.ts`、手順はREADME「ランキングのミッション」）。
- **依存パッケージのバージョン固定には必ず理由がある**：`pubspec.yaml`の
  `file_picker: 10.3.10`・`share_plus: ^12.0.2`・
  `ffmpeg_kit_flutter_new_video`等は、AARメタデータ不整合やAndroidビルド
  破壊を避けるために意図的にピン留めされている。コメントを読まずに
  `flutter pub upgrade`等で無条件に上げないこと。
- **OSの文字サイズ設定（textScaler）を前提に置いていないレイアウト**：
  Androidの「フォントサイズ」「表示サイズ」を大きくしている端末では、
  固定幅・固定高のRow/Column/ListTileのleadingが簡単に破綻する。実際に
  「昇順降順ボタンでflowed byのエラーが出る」というユーザー報告の真因が
  これで、既定の1.0倍では再現せず1.3倍以上で確実に再現した。さらに
  ListTileのleadingが幅を専有するケースでは、オーバーフロー警告ではなく
  レイアウト自体が失敗し**実機では画面が真っ白になる**。新しくRow/Column
  へ固定サイズのテキストを並べる際は、Flexible＋`overflow: ellipsis`か
  Wrapを使うこと。`test/text_scale_layout_test.dart`が1.3倍・2.0倍で
  全ルートを巡回して監視しているので、レイアウトを触ったらこのテストが
  通ることを確認する。
- **子から親へ「状態が変わった」を知らせるコールバックは、
  `didUpdateWidget`から呼ばれる経路が無いか確認すること**：
  `CanvasArea`は「全選択」「全解除」「選択範囲を反転」をトークン方式
  （親が`int`をインクリメント→子の`didUpdateWidget`で検知）で受け取る。
  この経路は**ビルド中に走る**ため、その中から
  `widget.onSelectionActiveChanged?.call(...)`のように親の`setState`を
  直接呼ぶと`setState() called during build`で例外になり、
  **通知そのものが親へ届かない**。実際に「全選択」を押しても
  全解除ボタンもモードボタンも出ない不具合になっていた
  （例外はコンソールに出るだけなので、テストが無いと気付けない）。
  `canvas_area.dart`の`_notifySelectionActive()`のように、
  `SchedulerBinding.instance.schedulerPhase`を見てビルド中なら
  `addPostFrameCallback`へ回すこと。テスト側も、この経路の反映には
  **pumpが2回**要る点に注意。
- **選択範囲の変形ハンドルは「画面px基準」で大きさを決め、位置の計算と
  当たり判定に同じ値を使うこと**：`canvas_area.dart`の
  `kSelectionHandleScreenRadius`（四隅の拡大縮小＝7px）と
  `kSelectionRotateHandleScreenRadius`（回転＝11px）は**画面px**での半径で、
  キャンバスpxへは描画エリアの拡大率（ピンチズームぶんを含む）で割り戻す。
  キャンバスpx基準にすると、高解像度プロジェクトではハンドルが極端に小さく、
  低解像度では巨大になる（指の大きさは画面基準なので掴みやすさも画面基準が
  正しい）。また、**位置の計算だけに下限を効かせて当たり判定には効かせない**
  ようなことをすると、小さいキャンバスで回転ハンドルと四隅のハンドルが
  当たり判定上重なり、角を掴んだのに回転してしまう。
  回転ハンドルは`kSelectionRotateHandleGap`ぶん角から離し、全選択のように
  選択範囲がキャンバス端まで届いている場合も**必ず選択範囲の外側**へ置く。
  **寄せる基準は「キャンバスの端」ではなく「CanvasAreaウィジェットの端」**
  （`reachableCanvasRectFor`）にすること。描画エリアはアスペクト比フィットで
  置かれるので外側にレターボックス／ピラーボックスの余白があり、そこは
  キャンバス外でもタップが届く。キャンバス基準で寄せると、余白があるのに
  ハンドルが選択範囲へ食い込む。逆に**寄せる際に確保する余白は四隅の半径
  ではなく回転ハンドル自身の半径**で測ること（四隅の方が小さいので、
  四隅ぶんで測ると差分だけ円が画面外で欠ける。実際に欠けていた）。
- **選択範囲は中身と一緒に動き、適用しても残る（所有者の依頼、2026-12-02「選択範囲を動かすと選択した範囲ごと
  動くはずですが」。2026-12-02の「適用したら選択を解除しましょう」は、2026-12-06の「範囲選択したあと変形適用しても
  選択範囲は消えずに保持しておいて下さい」で取り消した）**：
  選択範囲は描く・塗る所を内側に限る（DISC284）が、移動・拡大縮小・回転・自由変形・
  メッシュ変形では、元の選択範囲の外へ出た絵も切らずに描き、選択範囲（マスクと表示）も
  動かした形へ移る（`_commitSelectionTransform`は書き込みの範囲に選択範囲を渡さない
  〔`_CommitTarget.selection: null`〕、`_showSelectionMask`で移した形を出す。取り消すと
  選択範囲も前の形へ戻る）。以前は元の選択範囲の窓で切っていた（ほかのお絵かきアプリでは
  選択範囲は中身と一緒に動く）。画面の外へ出した中身も、同じ変形の中で戻せば消えない
  （`SelectionTransformRaster`が元の絵から通しで描く）。選択範囲を終えるのは、選択レイヤーの︙の
  「選択範囲をリセット」・選択ツールの「全解除」・窓の×だけ（下の段落）。選択ツールの「変形適用」は数値の
  変形を確定してペンへ戻り、選択範囲は残す（ペンはその中だけに描く）。自由変形・メッシュ変形の「適用」は
  動かした選択範囲を残して選択ツールへ戻り（`_applyMeshTransform`、選択ツールから開いていなければペン）、
  「キャンセル」も選択範囲を残したまま選択ツールへ戻る（`_toolBeforeMesh`）。フォーカスの窓（`FocusModeMenu`）は、最小化のために覚えた大きさを
  中身が替わったとき（メッシュ変形→選択ツール）に捨てる（持ち越すと選択ツールの
  「変形適用」が窓の下に隠れた。利用者がつまみで決めた大きさは残す）。
  **選択ツールの窓は小さく始まり、下へ引くと低くなる・しまえる**（所有者の指摘、2026-12-06「メニューが
  大きすぎてキャンバスのプレビューが見えない」「しまおうとスワイプするとキャンバスから範囲選択が消える」）：
  `FocusModeMenu.initialHeightFraction`（選択ツールは0.42）で、大きさを決めるまでキャンバスの高さのその割合までに
  し中身はスクロールする（`showBodyEndFirst`で下の端の操作のボタンから見せ、数値のスライダーは上へスクロール。
  ボタンを上へ並べ替えると、選択範囲ができてスライダーが出たときにボタンが動く〔`selection_tool_bar_test`〕）。取っ手を下の端で下へ引くと低くなり、さらに
  引いて離すと最小化、上へ引くと元の高さに戻ってから上へ動く。窓の上端の上16px（`_edgeGrab`）も窓をつかむ
  （少し上から始めたスワイプがキャンバスに届いて新しい選択を始め、前の選択範囲を消していた）。`AnimatedSize`の
  長さを0にしないこと（大きさが変わると組み立ての中で例外になる。1マイクロ秒にしてある）。
  `selection_window_gestures_test`が見張る。
  `selection_transform_commit_test`・`functional_audit_batch20/30_test`・
  `selection_tool_walkthrough_test`・操作の組の`selFreeTransform`/`selectRectMove`が見張る。
- **レイヤーパレットの一番上にいつも「選択レイヤー」の行（所有者の依頼、2026-12-06「レイヤーパレットではデフォルトで
  1番上に固定で選択レイヤーを表示しておいてください。各レイヤーの3点メニューの中に描画内容をクリア、リセットのような
  項目を作ることで選択レイヤーでリセットをすることにより範囲選択を終了します」。ほかのお絵かきアプリの選択レイヤーと
  同じ働き。見た目・印・文は写さず、NIARIMの部品とテーマの色で作る）**：`LayerPanel`の見出しの下、スクロールする一覧の
  外に固定した行（`layerPanelSelectionLayer`、`_selectionLayerRow`。印・選択範囲の小さな絵・名前・︙。目・不透明度・
  合成・結合・削除・並べ替えは無い）。選ぶと`CanvasScreen._editingSelection`（`CanvasArea.editsSelection`）で、ペン（と
  定規）は線の通った所を選択範囲に足し、消しゴムと透明色のペンは削り、バケツは塗りつぶす範囲を足す（それぞれ1手の
  取り消し〔`_changeSelection`〕。絵は書き換えない）。ほかのツール・フィルター・色調整・メッシュ変形は絵を書き換えずに
  知らせる（`canvasSelectionLayerNotice`、`_refuseWith(_LayerRefusal.selectionLayer)`。開いているドックのフィルター・
  色調整には`layerId: null`を渡す）。選択ツール・スポイト・手のひら・定規のハンドルはそのまま使える。描くレイヤーの行を
  押すと選択レイヤーから出る（選択範囲は残す。レイヤーを替えただけでは選択範囲を消さない）。選択レイヤーの︙は
  「選択範囲をリセット」（範囲選択を終える）と「選択範囲を反転」。描くレイヤー（`canFlipLayerPixels`の種類と、
  タイムラインの共通・線画のレイヤー）の︙には「描画内容をクリア」（`ProjectService.clearLayerPixels`：選択範囲があれば
  その中だけ、無ければ今のコマのそのレイヤーを全部、1手、ロック・不透明度ロックは断って知らせる）。キャンバスの
  選択範囲は薄い色（`kSelectionTint`）と縁で出す。`test/selection_layer_test.dart`が見張る。
- **レイヤーパネルの「画像読み込み」は、適用するまで動かせる「画像の配置」（所有者の依頼、2026-12-06「一旦集中モードで
  適用ボタンとキャンセルボタンを置き、キャンセルボタンをタップしたら画像を選び治せるように」「適用ボタンを押すまでは
  範囲選択中と同じく拡大縮小回転移動など調整できる状態に」）**：選んだ画像はすぐには書かず、`lib/screens/canvas/
  image_placement.dart`の`ImagePlacement`（画像と、画像の画素→キャンバスの画素の行列）として`CanvasArea.imagePlacement`に
  渡し、集中モードの窓`image-placement-focus-menu`（先頭に「キャンセル」「適用」、案内、選択範囲と同じ4本のスライダー）を
  出す。置いている間はフィルターの調整中と同じく上部バー・ドック・ツールバー・フレーム一覧を畳み（`immersiveAdjusting`）、
  `lockToolInput`でどのツールも描かない。画像の上・ハンドルの押下は選択範囲と同じ決まり（`_transformHitAt`を共有、画面px
  基準のハンドル）で行列を変える。「適用」は`writePlacedImage`（新しいレイヤーは`editTimeline`の1手、差し替えは
  `replaceLayerPixels(honorLayerLocks: true)`）、「キャンセル」は同じ置き方で選び直し（やめたら読み込む前のまま）、窓の×・
  「戻る」・Escは選び直さずにやめる。置いている間は取り消し・やり直し・ショートカット・2本指のタップの割り当てを
  働かせない（`_undo`・`_redo`・`_handleGesture`）。プレビューは書き込んだときと同じ見え方（新しいレイヤーはいちばん上、
  差し替えは今のレイヤーの所に不透明度・合成モード・選択範囲・不透明度ロックを当てる。サンプリングは選択範囲の変形と同じ
  `FilterQuality.none`）で、ペインターは`repaint`で受ける。この間に効いてはいけない操作の入口を足したら、置いている間は
  止めること（`test/canvas_image_placement_test.dart`）。置き始めたとき、画像と四隅・回すハンドルが画面か集中モードの窓に
  隠れるなら、表示を縮めて窓の外へ寄せる（`_fitPlacementInView`。適用・やめたときは、利用者がその後に表示を動かして
  いなければ元の表示へ戻す）。表示の倍率は`canvasViewScaleOf`で読むこと（`Matrix4.getMaxScaleOnAxis`はZ軸の1も
  数えるので、縮めた表示でも1を返し、ハンドル・定規・メッシュの当たり判定が縮めた表示で大きすぎた）。
- **保持セル数は時間の枠（保持セル）として持つ（所有者の依頼、2026-12-02「保持セル数は
  ちゃんと設定した分保存・反映されるようにしましょう」「上書きかずらすかユーザーが選べる
  ようにしましょう。保持セルを選択するポップアップの中でラジオボタンを1つ追加するイメージで」）**：
  以前は`Frame.hold`の数を覚えるだけで、保存にも再生・書き出しにも入っていなかった。今は
  保持したセルを1コマの枠として持ち（`Frame.held`、frames.jsonの`"held": true`）、絵は持たずに
  前の絵を見せる（`drawnFrameIndexIn`・`holdLengthIn`、`scene.dart`）。タイムラインの時間・
  音・範囲・キーフレームはコマの番号のままなので、どれも作り直さずに保持が反映される。
  **絵を読む所は保持セルを通すこと**：レイヤーは`resolveFrameLayers`（保持セルは保持している
  絵のレイヤー＋自分の範囲レイヤー）、タイルのキーは`resolveTileKey(drawnFrame:)`
  （`ProjectService.tileKeyFor`・書き出し・タイムラインのプレビュー・保存のサムネイルが渡す）。
  保持セル数のダイアログ（`_showHoldDialog`）は「後ろのコマをずらす」（`FrameHoldChange.shift`：
  保持セルを足す・消す、作品の長さが変わる。無料の長さの上限を見る）と「後ろのコマを上書き
  する」（`overwrite`：後ろのコマを保持セルにして絵を消す、長さは変わらない、減らした分は
  空のコマ。後ろの絵がその先まで保持されていたら、その先のセルがその絵を受け継ぐ）を選ぶ
  （アプリを閉じるまで前の選択を覚える）。フレームの操作は保持した絵を保つ：コマを消すと
  後ろの保持セルが絵を受け継ぐ（`removeFrame`。1セル短くなる）、フレーム一覧の「削除」は
  保持セルごと（`removeFrameWithHold`）、複製は保持ごと後ろへ（`duplicateFrame`。タイムラインで
  選んだセルの複製はセルごとに1セル足す`duplicateCell`：保持セルは保持を1セル延ばし、保持している絵は
  保持セルの後ろに写しを置く）、保持セルの
  コピー・貼り付けは見えている絵の新しいコマ、保持の途中へ貼る・並べ替えるとその後の保持
  セルが元の絵を受け継ぐ（`_giveHeldCellDrawing`・`_keepHeldDrawings`）。キャンバスは保持セル
  の上に乗らない（フレーム一覧で保持セルを押すと保持している絵、次のコマは次の絵、
  オニオンスキンの前後も絵の前後。複数選択は絵だけ。タイムラインで保持セルからキャンバスを開いたら、
  キャンバスがその絵にいる間は戻るときもその保持セルへ戻る〔`_frameForTimeline`〕）。タイムラインの自動塗りの一括も
  保持している絵を1回だけ塗る。`frame_hold_cells_test`・操作の組の`holdFrame`が見張る。
- **縁取りペン（`outlineEnabled`）の筆圧・入り抜きは「全体の形」だけを変える**：
  ユーザー指定の仕様で、プリセットに限らず縁取りオプション全体に適用される。
  筆圧・入り抜きは縁取りを含む断面全体（外径＝倍率×（太さ/2＋縁取り幅））を
  縮め、**縁取り線の太さは一定**、**透明度は一切変えない**（抜き0%の所は
  何も描かない）。断面より縁取りが太くなる先端だけは塗りが無くなり、縁取り色の
  尖った先端になる。この断面は`brush_render_plan.dart`の
  `outlinedStrokeRadii()`ただ1か所で決めていて、通常のスタンプ描画と
  折り畳みモード（`HairFoldRaster`）の両方がこれを使う。片方だけ別の式に
  すると、折り畳みON/OFFで先端の形が食い違う（ONとOFFが同じ見た目に
  なることは`test/engine/hair_fold_line_alignment_test.dart`が見張っている）。
  `HairRibbonPoint`は「倍率適用後の幅」と「倍率」を持ち、塗り半径・外径は
  **画素ごとに補間した幅と倍率から求める**（どちらも線形なので、入力点が
  まばらでも正確）。点ごとに塗り幅・縁取り幅を計算してから補間すると、
  抜きの最後の長い区間で縁取りが細り、ONだけ終点が薄く見えた（レビューで
  実測）。`width`を塗り幅に変えると横方向反復の間隔や折り返し線の長さまで
  縮むので、`width`の意味は変えないこと。
  縁取りオプションの「重なりを維持する」（`outlineKeepOverlap`、既定オン＝
  後から描いた線の縁取りが前の線の上にも描かれる）をオフにすると、
  縁取りと**折り返し線**は**そのストローク開始前のレイヤーの絵の下へ回る**
  （スタンプ描画はタイルごとに開始前の不透明度を保持、`HairFoldRaster`は
  `_before`の画素を見る）。塗りは上に描くので、重なった所の古い縁取りは
  塗りで消え、全体の周りだけが縁取られる。折り返し線だけ上に残すと、
  髪を何度も重ね描きしたとき縁取りの消えた塊の中に折り返し線だけが無数に
  浮く（ユーザー指摘）。1本のストローク内の重なり（折り畳み）には影響しない。
  **下へ回して隠れた分の扱いは2通りある**：シルエットの外周（塗りの外側）
  が隠れた所は前の絵を見せるが、折り返し線や区間の縁のように**自分の塗りの
  上**にある線が隠れた所は**自分の塗り色**で埋めること。両方とも被覆から
  差し引くと、白い髪の上で折れの内側が削れて下の白が見える（ユーザー指摘、
  `test/engine/outline_keep_overlap_test.dart`の`holesInZigzag`が見張る）。
  縁取りを入り抜きに合わせて比例で細くすると先端が灰色の細線になり
  「終点だけ色が薄い」と言われる。一定のまま外側を残すと先端に丸い点が残る。
  どちらも実際に踏んだ。
- **折り畳み（`HairFoldRaster`）の描画を速くするときは、出力を1ビットも変えない
  こと**：描きかけの区間は点が増えるたびに描き直されるので、1画素ごとの処理
  （`_ribbonSegment`・`_segment`・`_composite`・最後の書き込み）は局所変数と
  手書きの比較にしてあるが、式と計算の順序は元のまま（`x * (1 / s)`のような
  書き換えは最後の桁が変わる）。書き直す範囲を絞るのは、その区間の描かれた
  タイルの中だけにすること（はみ出すと、インクの無い空のタイルが増える）。
  マスクのタイルは使い回している（`_spareMasks`）ので、マスクへ書くときは必ず
  `include`で範囲を広げること（範囲外に書くと次に使うとき消えずに残る）。
  `hair_fold_raster_test`の「1点ずつ描いた結果が一度に描いた結果と一致する」が
  見張っている。速さを確かめるときは同じ処理を一度空回ししてから計ること
  （デバッグ実行は初回にコンパイルが入り、最初の折り返しが10倍近く重く見える）。
  `_texturedSegment`は、すでに塗り・外径とも1でこの点以上の不透明度の画素を
  計算しない（どの被覆も1を超えない前提。超える被覆を足すなら外すこと）。
- **スタンプの近道（`DrawingEngine._renderCircleStamp`、2026-11-27）は出力を変えない
  前提の上にある**：（1）ペン先の画像の透明な外側・不透明な内側は画像を引かずに0・1
  （`_TipSupport`。`_sampleTipAlpha`が読む画素は落ちる所から縦横1.5画素以内、が
  `texelReach`の前提）、（2）行ごとに画像が届く所だけを回る（傾けたペンの楕円も。
  縁のぶれが画像の上の位置を動かすときは絞らない）、（3）この線がすでに`alpha`以上覆った画素は
  計算しない（どの画素の値も`alpha`を超えない前提。油彩風は除く。縁のぶれ・紙の目・
  毛のすじとかすれは画素の位置だけで決まり1を超えないので、近道を使う）、（4）ぼかしのある
  ペン先（エアブラシ・ぼかし）は、中心から1/4画素ごとに「その距離で置きうるいちばん多い量」
  （縁のなめらかな落ちとガウスの同じ式に、丸めの分の余裕を足したもの、`_softDabBound`）を表にし、
  この線がもうそれだけ覆った画素は画像も紙の目も引かない（落ちが中心から離れるほど弱まり、
  画像・紙の目・毛のすじ・傾けたペンの濃さ・入り抜きがどれも1を超えない前提。油彩風・
  ピクセルモード・ペン先の画像の形の縁取り・四角・鎖・六角形のペン先は使わない）。
  `_sampleTipAlpha`の読み方を変える・画素に1より大きい倍率を掛ける・ぼかしの落ち方の式を
  変える・画素ごとに乱数を引く処理を足すときは、ここも直すこと。`DrawingEngine.debugEveryDabPixel`で
  近道を外した結果と1バイトも違わないことを`test/engine/dab_shortcuts_identity_test.dart`が
  見張る。画素ごとの処理では`double.round()`（1回ごとにCの関数を呼ぶ）・汎用の
  `clamp`・`math.max`を使わず、`tile_manager.dart`の`roundHalfAway`（同じ値）と
  比べるだけの形にする（`test/engine/tile_pixel_rounding_test.dart`）。
- **カスタムの入り抜きは直線ではなく`_taperShoulder`の曲線**
  （`drawing_engine.dart`、`p + p²(1 − p)`）：直線だと抜きの始まる所で
  輪郭が角を作った（髪の毛プリセットの抜き80pxで目視）。先端の傾きは直線と
  同じ（同じだけ尖る）で、全幅とは水平につながる。折り畳みの描画
  （`HairFoldRaster`）は点の間の太さを直線で補間するので、`_rebuildHairFold`は
  入り抜きの範囲の長い区間（速いはらい）に2pxごとの点を足してから渡す
  （足さないと折り畳みON/OFFで先端の形が食い違う）。
- **縁取りの「強弱」（`outlineAccentEnabled`）はストローク全体の形で決まる**：
  カーブごとに「曲がり始め（全体の曲がりの5%）・頂点（50%）・曲がり終わり
  （95%）」を求め、縁取り幅→「頂点の縁取り幅」へsmoothstepで太くする
  （`lib/engine/outline_accent.dart`）。カーブの終わりは描き終えるまで
  分からないので、通常の描画では**ペンを離した後の描き直し**
  （`needsFinalFadeReplay`、カスタムの入り抜きと同じ仕組み）で反映する。
  折り畳みモードは毎回全体を描き直すので、描いている途中も描いた所までの
  カーブで太らせる。`HairRibbonPoint.outline`が点ごとの縁取り幅で、
  `HairFoldRaster`の「一直線に並んだ点を1区間にまとめる」処理は縁取り幅も
  同じときだけまとめること（まとめると区間の端から端まで縁取り幅が直線で
  補間され、角の太りが辺全体に広がった。実際に踏んだ）。
- **折り返し線は手前側の内側縁取り線の「延長」として1本に見せる**：
  手前側の縁取りは、奥側の上では折り返し線の始点まで隠す
  （`_composite`の`hidden`）。折れ点からの固定半径で隠していた頃は、
  鋭い折れで縁取りの直線が始点の先まで残り、カーブする折り返し線と
  二股（「線が2本あって枝分かれ」）に見えた。
- **折り畳み線の始点は「内側の縁取り線どうしが交わる点」を幾何で求める**：
  `_foldLineStart`は、手前側の区間の内側縁取り線（各サンプル自身の幅で
  オフセット）を折り目から外へたどり、奥側の区間の内側縁取り線を越える点を
  探す。頂点サンプルからの二等分線で出す式は、角が入力サンプル上に
  無い場合・手描きの丸い角・筆圧で左右の幅が違う場合に2〜6pxずれた
  （レビューで実測）。「最も鋭いサンプルへ頂点を寄せる」方式は手ぶれに
  引っ張られて頂点が最大25px動いたので撤回した。
- **なめらかな曲がり（内側の縁取り線が交わらない）の折り畳み線は
  「カーブの内側の縁取り線をそのまま延長した直線」を基準にする**
  （2026-11-17 ユーザー指定の黄色線・緑線）：手前側の内側縁取り線が最も
  まっすぐな所（波なら変曲点、まっすぐな脚なら曲がり始め）から、その向きの
  まま延長し（`_smoothFoldLead`。縁取りと角度0でつながる）、頂点のあたりから
  ストロークの曲がりへ曲げる。曲げる向きは必ず内側なので、**延長線より外
  （奥）へは出ない**。外へ出ると「折り畳まれた部分が急に細くなったように
  見える」とユーザーに指摘された。頂点の接線のまま出す（縁取りに沿って
  浮く）、頂点から角度を付けて潜らせる（縁取りとの境に角）、ストロークに
  沿って一定の深さへ沈める（延長線より外へ出る）は、どれも実際に指摘されて
  やめた。カーブ開始位置＝延長線をどこまでまっすぐ進むか（0%で頂点までの
  半分）、折り返し角度＝曲がる強さ、折り返し長さ＝頂点の先の長さ。鋭い折れ
  （縁取り線が交わる）は交点から手前側の縁を延長する従来の作りで、同じ考え方。
  `test/engine/hair_fold_smooth_bend_dive_test.dart`が、どの設定でも延長線より
  外へ出ないことを見張る。
- **三日月カールの書き終わりは書き始めと対称に、通常の線へ戻す**：
  ペンを離した後、最後の「本物の三日月」（深さが三日月化の基準を満たす区間）
  の頂点から終わりまでの曲がりで三日月を通常の線へ戻す。最初・最後の浅い
  かけら（波の途中から書き始めた所、C字を半周少し過ぎた所）は三日月にせず
  通常の線のまま。かけらを三日月にすると、書き始めはこぶ、書き終わりは
  細い糸＋四角い塊（リボン）・縁取りだけの毛（髪）になった。あわせて、
  書き始めの「頭」の調整（`leadIndex`〜）は頂点までに限ること（頂点の先に
  効かせると、C字の下側で通常の線の幅を弦の向きに消してしまう）。
  `test/engine/hair_fold_crescent_end_test.dart`が見張る。
  **戻す（頭は三日月へ変える）曲がりは、頂点から区間の端までの曲がり全体に広げる**
  （以前は60°で頭打ちにしていて、「し」のように頂点が区間の端から遠いと、三日月の
  弓が先に尽きて細いくびれになり、そこから通常の線の太さへ戻る所で内側の縁取り線が
  カーブと逆へ膨らんだ。所有者の指摘、2026-11-25）。さらに`_keepInnerEdgeWithCurve`が、
  内側の縁取り線が膨らみの中でカーブと逆へ曲がる所だけを、曲率で許される曲がり
  （h'' ≥ −k(1−hk)）まで中心線の側へ下げる（太いブラシ・筆圧の強弱でも逆へ膨らま
  せない。先細りだけの所と、すでにカーブと同じ向きの縁は変えない）。三日月の区間の
  後の通常の線も縁から描く（スタンプにすると速い抜きで縁より広く、継ぎ目に段が
  出た。最後の点には元どおり丸い端を付ける）。
  **くびれとその先のふくらみ（折り畳まれた三日月）は、線の外側に沿う三日月の形で
  描き、その内側の縁取り線がそのまま線の内側の縁になる**（所有者の指定、
  2026-11-25「折り畳みの三日月が消えちゃっているのでそれは直してください」、
  水色の線の絵、「三日月の部分はあくまでもそこが縁取り線でアウトラインになるので、
  水色で塗った領域は何も塗られていない状態が正しいです」「今アウトラインが２重に
  なっているように見えて変なんですよ」）：内側の元の帯は描かない（線の中に2本目の
  縁取りを引くと二重に見えた）。**内側の縁は、残す割合（`shares`）をなめらかに
  変えて作らず、曲線そのものを作り、各断面との交点から割合を求める**（所有者の指摘、
  2026-11-25、黄緑の線「内側の縁取りがあまりきれいな曲線に見えない」・赤丸「三日月の
  結合部が閉じ切れていない」）。割合をなめらかに変えても、線の帯（三日月の外側の弓・
  内側の形・幅）が曲がりに沿って変わるので、縁は直線に近い所ときつく曲がる所が交互に
  出て、折れ線に見えた（`_keepInnerEdgeWithCurve`で下げた所も画面で直線になる）。
  入力のストロークのせいではない（サイトの見本の入力は2.4°ごとの正確な円弧で、
  `_keepInnerEdgeWithCurve`を2回とも外しても同じ折れ方だった。折り畳みカスタムの
  設定は三日月では使っていない）。今の作り：
  くびれまでは、線の内側の縁から接して出て外側の縁のくびれに届く**円弧**（外側の縁と
  合わせて三日月の形）で、くびれで外側の縁に届いて閉じる。出る所は、くびれの手前で
  線が1/4周曲がる所。太い線で外側の縁へ25°より急に当たるならもっと手前、細い線で
  10°より浅く当たるならもっと奥にする（2本の縁取りが角で会ってすぐ離れる。浅すぎると
  長く重なって太い1本に見える）。外側の縁の曲がりが強い所で円弧がくびれより手前で
  線の外へ出る（そこが縁取りだけになる）出し方は選ばない。くびれから先は、毛先で終わるなら外側の縁をくびれ〜
  毛先の弦へ押しつけた曲線（外側の縁と同じ向きに少し弱く曲がり、両端で細る。幅は
  くびれでのペンの幅の半分まで、外側の縁の曲がりの半分以上は曲がる幅まで、線の外へは
  出さない）、線が先へ続くなら外側の縁から内側の縁へ接して戻る3次曲線。どちらも
  カーブと同じ向きにしか曲がらない。くびれが線の幅の半分より浅いとき、またはカーブ
  （曲がり始め〜ふくらみの終わり）が半周に満たないときは浅くし（1/4〜1/2、120°〜
  180°の間）、くびれが1/2以上か、カーブが120°以下なら三日月にしない（まっすぐな線の
  手ぶれでも帯は細るので、そこを折り畳まない）。浅い折り畳みは閉じず、くびれの角を
  放物線で丸める（放物線が線の外へ出るなら丸める長さを縮める。外へ出ると、浅い
  折り畳みで長い区間が縁取りだけになった）。`_keepInnerEdgeWithCurve`は下げた区間どうしが会う角を放物線で
  丸める（下げた区間が描いた縁から出る所の角は丸めていない。描いた縁の側の点に引きを
  付けると、その区間がスタンプから縁の描画に切り替わり、欠けが出た）。
  `test/engine/hair_fold_crescent_inner_edge_test.dart`が「し」・C字・2倍/4倍・
  筆圧の有無で、内側の縁取り線がカーブと逆へ曲がらないこと・内側に何も描かれず
  線の中に2本目の縁取りが無いこと、「し」でくびれで閉じること・2本の縁取りが長く
  重ならないこと・角が無いこと・直線にならないこと（中心まわりの円の0.3以上曲がる）を
  見張る。
  **三日月が通常の線へ移る所（書き始め・書き終わり・下の「通常の線の半周」との境）では、
  外側の縁はペンの太さ（筆圧・入り抜き込み）のまま中心線から離す**（所有者の指摘、
  2026-11-25「筆圧検知なしなのにどうしていきなり細くなるんですか？…カールの外側は
  ブラシの太さや筆圧、入り抜きに合わせて大きく膨らんでもいいんですよ」）：三日月の弓は
  区間の弦をまたいで弦の端で細るので、移る所で外側の縁まで弓に合わせて内へ引き込み、
  筆圧なしの4倍の「し」でカールの底の外側が半幅の3分の2ほどまで細っていた（`penOuter`。
  きついカールで内側に入らない分の三日月の太さだけは、弓のある所で外へ足す）。内側の縁は
  今までどおりカーブと逆へ膨らまない。折り畳みの三日月のくびれの位置と幅（`foldWidths`）は
  元の弓（`edgeAt`の`bowed`）で測る（外側を広げた幅で測ると、どこもくびれず折り畳みが
  消える）。くびれへ向かって細るのは折り畳みのくびれ（閉じる所）で、外側の縁ではない。
  **同じ向きに回り続けるカールの三日月は1つ**（所有者の指定、2026-11-25「一度に同じ向きの
  カールをする中では三日月を作るのは1回に制限しましょう」）：半周を超えるカールは、弦を
  持たせるために半周ごとの区間に分けるが（`_crescentTurnBoundaries`）、以前はその区間ごとに
  三日月になり、次の三日月が半周の境で細い糸から始まった（カール300〜360°で、三日月の
  手前に縁取りだけの極細の三日月が出た）。今は、向きの変わり目（`crescentReversals`）で
  区切ったカールごとに、いちばん深い半周（同じなら先の方）だけを三日月に残し、ほかの半周は
  通常の線にする（`demoted`）。三日月はそこへ書き始め・書き終わりと同じく移り、カールの
  先の通常の線へ移るときは描いている途中でも移る（`tailGives`）。2つの三日月の間に通常の
  半周が入るときは、前の三日月は頂点から区間の端まで、後の三日月は区間の始めから頂点まで
  で移る（`gaps`）。いちばん深い半周を残すので、カールの角度を少しずつ変えても形は
  つながる（終わりの半周を残すと、2つ目の半周が深さの基準を越えた所で形が入れ替わる）。
  そのかわり、くびれから先のふくらみは長いカールほど長くなるので、線が先へ続くとき
  （リボン・カールの後まっすぐ）はくびれから1/3周以内で内側の縁へ戻し、毛先へ押しつける
  ふくらみがくびれから半周を超えるときも、同じく1/3周以内で戻してそこから先はペンの
  入り抜きで細らせる（`rejoin`。半周を超える弦へ押しつけると押しつけ方が弱く、くびれの
  先が縁取りだけの糸のまま長く続いた。1回転近いカールで45px）。
  **リボン（塗りつぶした長方形の先端の画像）の三日月カールは、帯を縁から描き、両端は先端の
  画像の直線の切り口**（`solidTip`。所有者の指摘、2026-11-25「リボンはブラシ自体の画像を
  極端な縦長にしたはずですよね。どうして始点と終点が丸くなっているんですか？」）：以前は
  帯（縁）と、先端の画像を押した跡の小さい方を描いていたので、画像の無い見本では丸い端、
  画像を読んだアプリでは、通常の線の所が立てた画像の細い帯になり、三日月へ移る所が
  こぶ・段になり、端は立てた画像の塊と段だった。今は帯をペンの太さ全部で縁から描き
  （画像は帯に向き合う）、端には画像の長方形を、長い辺を帯の縁から縁まで、短い辺の半分を
  端の先へ置く（`_tipCut`。縁取りも帯と同じ太さで回る）。まっすぐな線（三日月にならない
  線）は今までどおりスタンプで、立てた画像の向きの幅（縦の線は細い）なので、縦の線から
  描き始めたカールは、三日月に変わった時に全体が帯の太さで描き直される（**所有者の判断、
  2026-11-25「リボンは今の仕様のままでOKです」**：カールしないリボンの線は立てた画像の
  向きの幅のまま。帯の太さにそろえないこと）。丸い先端の画像
  （髪）は今までどおり丸い端。**見本や撮影のtestでは`preloadBrushTextures`で先端の画像を
  読むこと**（読まないとアプリと違う丸い先端で描かれる。2026-11-25の見本は読まずに作って
  いて、リボンの端が丸く見えた）。
  `test/engine/hair_fold_crescent_curl_test.dart`が、外側の縁がペンの太さのまま
  （2倍・4倍の「し」、先端の入り抜きの手前まで）・カール300/330/360°で閉じる所は1か所で
  縁取りだけの糸が続かない・リボンの帯がペンの太さで両端が直線の切り口・髪の書き始めは
  丸いまま、を見張る。
  **残りの手直し（所有者の依頼、2026-11-25「残件も…直してください」）**：
  （1）くびれから毛先まで半周近い長いふくらみ（カール270〜300°）は、くびれの近くでは弦へ
  ではなく帯を横切る向きに押しつける（`nearKeep`、ふくらみの一番広い所までで弦への押しつけに
  移る）。弦の法線はくびれの近くでは帯に沿う向きになり、くびれから1〜2°でしか離れず、2本の
  縁取りが約14px並んでいた（216°は約14°で離れる）。（2）押しつけて下げた内側の縁は、
  中心線の曲がりの3割はカーブと同じ向きに曲がる（`_keptBend`。0にすると直線になり、太い線の
  入り抜きが始まる所で点の間がわずかにカーブと逆へ曲がった）。下げる範囲はカーブしている所
  だけ（曲率1e-4以上。まっすぐな脚が先細る所まで直線に下げると、区間の境で角が出た。ヘアピンの
  毛先側）。丸める放物線は両端の点を動かさない。（3）画素より細い先端は、中心線からの距離で
  広げて描く（`_segment`の`spreadThin`、テントの広がり）。ペン先の画像は2px未満では縁の
  被覆をそのまま通す（画素の中心だけで拾うと点線に切れた）。普通の線の所の丸いペン先の画像も
  縁をなめらかにする（逆向きの「し」でカールが縦の線へ入る外側が1画素ずつの段だった）。
  （4）**1回転を超えて自分の線に重なる所は、後から描いた部分が上**（髪が重なるのと同じ）：
  マスクに画素ごとのストロークに沿った位置（`_MaskTile.along`）を持ち、`_composite`で
  ペン幅×2より離れた部分どうしの重なりは後の部分の縁取りを上に描き、前の部分の縁取りは
  その塗りで隠す（`crossing`）。近い部分どうし（区間の継ぎ目・きついカールの内側）は今までどおり
  1つの面。重なりの判定は線の一番太い所で決まるので、それが変わった手では全部のタイルを合成し直す
  （`_crossingApart`）。**画素ごとの位置は、それだけ離れた部分どうしが重なりうるようになってから
  持つ**（`_mayOverlapApart`・`_crosses`、2026-11-27）：それまでは重なる所が無く、位置を持っても
  出力は同じなので、ほとんどの三日月の線はマスクに位置の配列を持たず、太さが変わる手のたびの全部の
  タイルの合成し直しもしない。重なりうるようになった手で、それまでの区間のマスクを作り直す
  （位置を持たないまま使い回すと、1点ずつ描いた結果と一度に描いた結果が食い違う）。
  **塗りの無い毛先（縁取りだけの髪の毛ほどの線）は、毛先の最後の塗りがすでに前の部分の上に
  あるときだけ上に重なり、そうでなければ前の部分につながる**（`bareJoins`・`_joinsAlong`、
  所有者の指摘、2026-11-27）：カール300°で毛先がちょうど縦の線に届くとき、毛先の細い線だけが
  縦の線の上に乗り、縦の線の中へ暗い欠片として突き出ていた（e2d7fba2の重なりで出た）。
  （5）手ぶれで一瞬向きが変わっただけの所は向きの変わり目にしない（`_withoutWiggles`：
  前後が反対向きにそれぞれ0.25rad以上曲がり、同じ向きに曲がる2つの所の間で浅く〔三日月の深さに
  届かず〕戻るだけではないときだけ残す）。残すと1本のカールが別々の三日月に
  割れ、先で点になって線が切れた（1倍の手ぶれ）。折り畳みのふくらみも向きの変わり目で止める
  （先の反対向きの所へ幅を写して段が出た）。
  **内側の縁は、描いた縁そのものでもカーブと逆へ曲がらない**（所有者の指摘、2026-11-27、
  輪郭の急なへこみ2か所。どちらも筆圧や線の形ではなくブラシの作りが原因）：
  `_keepInnerEdgeWithCurve`は中心線からの深さで測るので、描いた縁では次の3つが残っていた。
  （a）太いペンがきついカールに入る付け根（2倍で半径30px・4倍で半径50px）：法線を幅の3割に
  わたってならしているので、中心線がまだまっすぐな所で法線が先に回り、三日月の内側の弓は弦の
  法線（帯に斜め）の向きに押すので、縦の線の上で内側の縁が1〜2px内へ寄ってから曲がった（段）。
  （b）太いヘアピン（4倍・半径60px）の内側の底：三日月の内側の縁は弦の法線の向き（真上）に
  押され、毛先側で普通の線へ移る所では、移る間に縁が線に沿って先へ進んでから脚の縁まで戻った
  （鉤、約10px）。（c）`_keepInnerEdgeWithCurve`が下げた区間が描いた縁から出る所の角（ヘアピンの
  底の左）。`_keepInnerEdgeConvex`は、描いた内側の縁がカーブと逆へ曲がる所のうち、ペン自身の
  内側の縁（中心線から筆圧込みのペンの幅の半分。向きは線の幅の0.15倍〔4px以上〕にわたって
  測る。点ごとの向きでは、手の線の多角形の角ごとに太いペンの縁が戻った）より多く逆へ曲がる所
  だけを直す（筆圧の揺れ・入り抜きでペン自身が細る所はそのまま）。その手前と先の縁の向きが
  交わる角の中に収まる3次曲線（円弧と同じ持ち手）で置き換え、曲がりは線の幅の0.15倍の円より
  きつくしない。置き換えられないとき（鉤のように縁が先へ進んでから戻る所）は、手前と先で
  ペン自身の縁と1.5px以内に重なる所から、その間をペン自身の縁に渡す（端は線の幅の0.15倍で
  なめらかに移る）。カーブと同じ向きでも、ペン自身の縁より・線の幅の0.15倍の円よりきつく
  曲がる角は同じ曲線で丸める（線の幅の半分より細い所〔くびれ・先端の角〕は作りどおりなので
  丸めない）。動かした点は`innerMoves`として区間の形（キャッシュの照合）に入れる。
  `test/engine/hair_fold_crescent_finish_test.dart`が、270/300°のくびれ（216°と同じほどで
  離れる）・4倍の戻すカールの内側・細い先端・1回転を超えた重なり・手ぶれ・ヘアピン・逆向きの
  「し」の外側・太くなりながら重なるカールの1点ずつの一致・縦の線にちょうど届く毛先が縦の線の
  中に縁取りを残さない（2倍・4倍）・きついカールの目とヘアピンの底の紙の輪郭にへこみが無い
  （凸包からの深さ0.5px未満、2倍・4倍）を見張る。
- **キャンバスモードのバー（上部バー・太さ/不透明度スライダー・
  ツールバー・折りたたみハンドル）へ背景色を塗らないこと**：これらは
  「アイコンだけがキャンバスの上に浮かぶ」意匠。スマホでは**キャンバス
  （`canvasView`＝`Listener`＋`CanvasArea`）を画面いっぱい（広告のバナーの
  下〜画面の下端）の一番下の層**に置き、バーの`Column`をその上に重ねる
  （所有者の指定、2026-11-27「キャンバスはデフォルトでは画面いっぱいに表示
  （画面からははみ出さない）」「広告バナーだけ重ならないように」。広告は
  `AdPersistentRootFrame`が画面の外〔上〕に置くので重ならない）。バーの段が
  出入りしても紙は動かず、バーの何も無い所の押下はキャンバスへ届く。PC/DeXでは
  今までどおりドックの間に置く（同じ`canvasView`、`_canvasAreaKey`で状態を保つ）。
  バーは透明のままにし、`Scaffold`の`backgroundColor: kCanvasOutsideColor`も
  外さないこと（過去に2度、バー側へ色を塗る／塗り直しが剥がれる形で再発している）。
  `test/canvas_bar_transparency_test.dart`・`canvas_background_layer_architecture_test`・
  `canvas_owner_decisions_20261127_test`が見張っている。
  （PC/DeXモードの作業画面の上部バー・ドック・ステータスバーは、面を持つ別の作り。）
  **スマホのキャンバスはパネルを何も開かずに始まる**（所有者の依頼、2026-12-04「スマホでは
  デフォルトで何も開かないようにしてください」）：初めて開いたときもブラシ・色のパネルを
  開かず、ブラシと色の選び方の案内（`canvasFirstPanelsHint`）だけを1回出す。スマホの
  浮かぶパネルは1枚ずつ（`_setDesktopPanelVisible`が開く前にほかを閉じる。ショートカットの
  道も同じ）。PC/DeXのドックは今までどおりワークスペースの設定で開く。下の段の開閉の矢印
  （太さ・不透明度の「詳細」・ツールバー・フレーム一覧）と集中モードの窓の最小化は、開く・
  閉じる向きを指す（閉じている間は上、開いている間は下。`canvas_phone_opens_bare_test`）。
  **スマホの上下の段は低く詰め、紙は上部バーと下の段の間の真ん中に置く**（所有者の依頼、
  2026-12-04「全体的に無駄なスペースが多くてキャンバスの拡大縮小やドラックが思うようにできなかった
  ので、キャンバスモードの各要素は全て距離を縮めて可能な限りキャンバスの表示サイズ、作業領域を
  広く取るようにしてください」）：上部バー44px（`_phoneTopBarHeight`。印22px・押せる所は横40・
  縦44、上下に余白を足さない。取り消し・やり直しを左、左右反転・設定/編集・ホーム・タイムラインへを右に隙間なく
  並べる。所有者の依頼、2026-12-06「それぞれのアイコンをもっと小さくして詰めてください」）、太さ・不透明度の行40px（`BrushSizeSlider.summaryHeight`）、
  ツールバー44px（`ToolbarWidget.horizontalItemExtent`）、フレーム一覧56px
  （`FrameStripWidget.height`、50pxのコマ＋上下3px）。ツールバー・フレーム一覧の開閉の矢印は
  それぞれの段の右端、太さ・不透明度の行の「詳細」と同じ列（幅40px、右の余白13px）に置き、
  別の段を作らない（`_barWithToggle`。所有者の依頼、2026-12-06「ペンの太さと同じくツールバーと
  フレーム一覧も開閉ボタンをうえのれつではなく同じ列に追加できませんか？」。以前は各段の上に
  24pxの開閉の段があった）。畳んだ段は高さ40pxで矢印だけが残る。下の段は全部出して140px
  （以前は188px、その前は上部バー52px・下の段212px）。紙は画面いっぱいに収めた大きさのまま、上部バーと下の段の
  間の真ん中に置く：キャンバス（`CanvasArea`）は画面いっぱいのまま小さくせず、紙だけを
  （下の段の140px−組み立てた後に測った上部バーの高さ）の半分だけ上げる（`_phonePaperLift`→
  `CanvasArea.paperLift`→`canvasDrawingRectFor(lift:)`。紙の上の空きより多くは上げないので、
  紙は小さくならない。拡大・回転・全体表示の中心も紙の真ん中の高さ〔`_viewCentre`〕。以前は
  画面の真ん中に置いていて、紙の上に広い空きが残り、下の端が下の段に隠れた）。キャンバスの
  下を空けて紙を動かす作りにしないこと（2d16299aでそうしたら、段の何も無い所と段を畳んだ
  後の帯を押しても何も起きなかった）。紙の位置を測るtestは`test/helpers/canvas_paper.dart`の
  `canvasPaperLift`を`canvasDrawingRectFor(lift:)`へ渡すこと（キャンバスの真ん中に紙を
  置いて点を決めるtestは、同じファイルの`canvasPaperBox`の矩形を使う）。段の出し入れ・ツールの切り替えでは
  紙を動かさない（いつも全部出したときの高さで決める）。段の何も無い所（フレーム一覧の最初の
  コマの前・最後のコマの後〔一覧は`hitTestBehavior: deferToChild`、コマは上下の余白ごと
  押せる〕、太さ・不透明度の行の左右の余白と「詳細」の項目名と値の間、畳んだ段の矢印の左）を
  押した指はキャンバスへ届く（2本指で拡大・移動できる）。透明な色でも`Container(color:)`で
  塗ると塗った所全部が指を止めるので、キャンバスの上に浮かぶ段の地は塗らないこと。
  「詳細」の太さ・不透明度のスライダーの行は±が48×48の決まり（下の`SteppedSlider`の段落）
  なので詰めていない。どの段のボタンも押せる高さは40px以上（`canvas_phone_opens_bare_test`が
  スマホ320/430px×文字1/2倍の段の高さと、段の何も無い所の指がキャンバスへ届くことを、
  `canvas_owner_decisions_20261127_test`が紙の置き場を見張る）。
- **キャンバスの表示だけの左右・上下の反転と、レイヤーの絵の反転（所有者の依頼、2026-12-04「キャンバスモードで
  左右反転と上下反転を実装してほしいです。表示のみ反転と実際に反転両方ほしいですね」「実際に反転するのはレイヤー
  パレット内とかでいい」）**：表示の左右反転はスマホの上部バー（取り消し・やり直し｜左右反転・設定/編集・ホーム・
  タイムラインへ。押せる所は横40px×縦は上部バーの44px、320pxでも1行）とPCの上部バー
  （`pcCanvasViewFlipHorizontal`）の切り替え、上下反転は設定/編集メニューの「表示」のスイッチ
  （`canvasEditMenuViewFlipVertical`。スマホ・PC共通。所有者の判断、2026-12-06「キャンバスモード上部の上下反転は
  不要かもしれませんね」→設定/編集メニューへ移す。切り替えてもメニューは閉じない。行は`SheetSwitchRow`）で、キャンバスの画面を開いている間だけ（保存しない。作品の絵・
  書き出し・サムネイル・フレーム一覧・ナビゲーターの小さな絵は反転しない）。反転は`CanvasArea`の1か所：画面に出す行列
  `_shownView()`は、ズーム・移動・回転の`_transformController.value`の後ろに、紙の真ん中（`_viewCentre`。スマホでは紙を
  上げているのでウィジェットの真ん中より上）で鏡に映す行列を掛けたもの（`canvasViewWithFlip(centre:)`。ウィジェットの
  真ん中を軸にすると、上下の反転で上げた紙が下の段の下へ下がる）。描く絵（`Transform`・`_CanvasPainter`・ピクセルのグリッド）、画面→キャンバスの座標
  （`_toCanvasPoint`・`_canvasPosition`。ペンの傾きの向きも反転）、ハンドルを寄せる範囲（`_reachableCanvasRect`）、
  フィルターのつまみ、ナビゲーターの見えている範囲と選んだ所を真ん中へ、はどれもこの行列で決める。ピンチ・回転・
  手のひら・Ctrl＋ホイールは画面の座標の動きを`_transformController`の前から掛けるので、反転したままでも指の下で動く。
  切り替えたときは、紙の真ん中に見えていた所がそこに残るよう`_transformController`を合わせる（`_syncViewFlip`、
  次のフレームで）。**画面とキャンバスの座標を行き来する処理を足すときは`_transformController.value`を直に使わず
  `_shownView()`を使うこと**（直に使うと、反転した表示で線が鏡の位置に描かれる。`test/canvas_view_flip_test.dart`が
  直に使う版で落ちることを確かめてある）。ハンドルの印は鏡に映さない。画面の端のダブルタップ（前/次のコマ）は画面の
  左右のまま。ショートカットは`canvasFlipHorizontal`・`canvasFlipVertical`（既定のキーなし、設定で割り当てる）。
  レイヤーの絵の反転はレイヤーの︙のシートの「左右反転」「上下反転」（`ProjectService.flipLayerPixels`：今のコマの
  そのレイヤーの絵をキャンバスの真ん中で鏡に映し、`replaceLayerPixels`で1手の取り消し・キャンバスの描き直し・
  メイキングと自動保存の変わったタイルの印まで済ませる）。選択範囲があってもレイヤー全体。ロックは断って知らせ、
  不透明度ロックは移動と同じく掛けない（描いた形ごと動かす操作のため）。文字・タイムラインの素材・ウォーターマーク・
  フォルダには出さない（`canFlipLayerPixels`。自分のデータから絵を作り直すレイヤー）。`test/layer_flip_test.dart`、
  操作の組の`viewFlipH`・`viewFlipV`・`layerFlipH`・`layerFlipV`が見張る。
- **キャンバスのツールバーの既定の並びは、よく使うものほど左（所有者の依頼、2026-12-06「ペン、消しゴム、色、レイヤーは
  トップクラスで使う」）**：`kDefaultToolbarOrder`（`lib/models/toolbar_item.dart`）＝ペン・消しゴム・色・レイヤー・スポイト・
  バケツ・選択・指・図形・テキスト・手のひら。色（`ToolbarItemId.color`、押すとカラーピッカー）とレイヤーも並べ替えられるが
  隠せない（`alwaysShown`）。保存した並び・ワークスペースのプリセットに無い項目は`completeToolbarOrder`で後ろへ足す
  （`SettingsService`の読み込み・`setToolbarOrder`・`applyToolbarPreset`。`ToolbarItemId`を足したら`kDefaultToolbarOrder`
  にも足すこと）。早替え・保存・定規・ヘルプは並びの後ろに常設。ブラシ設定のボタンは置かない（ペンの長押しと同じ
  `penSubTool`の窓を開くだけだった）。testでブラシの窓を開くときはペン（`Icons.brush`）を長押しする
  （`canvas_toolbar_default_order_test`）。定規のハンドルは移動＝十字の矢印・大きさ＝両向きの矢印・回す＝カーブした
  両向きの矢印で、画面の上でいつも同じ大きさ（`_paintRuler`。楕円の回すハンドルの位置は`ellipseRulerRotateGap`で、
  描く所と当たり判定の`_rulerHandlePositions`が同じ値を使う）。
- **所有者の判断（2026-11-27、キャンバスの4点）**：（1）フレーム一覧のコマを長押しすると、
  そのコマを今のコマにして「複製・削除・保持セル数」のメニュー（`frame_strip_widget.dart`の
  `_showFrameMenu`。複製したら写したコマへ移る。並べ替えはタイムラインだけ）。（2）オニオン
  スキンは前のコマも後のコマも、紙のすぐ上・今のコマのすべてのレイヤーの下に透かして出す
  （前後は色で見分ける。所有者の指定「後のコマが上に来るのは醜いのでどちらも下に」「今の
  レイヤーの下ではなくて、現在フレームのすべてのレイヤーの下に」）。オニオンスキンは表示だけ
  （所有者「あくまでも表示だけであって実際のレイヤーには一切干渉しませんよね？」）：下の
  レイヤーの絵を作るとき、紙のすぐ上・レイヤーより前に`CanvasArea._paintOnionUnderlay`が
  遠いコマから順に描く（`LayerCompositor.composite(underlay:)`、自動塗りの確認の表示も同じ）。
  紙は合成に入れたままなので、紙の上での合成モードの見え方はオニオンスキンを切ったときと
  同じ（下のレイヤーの合成から紙を外す作りにしないこと）。影にするのは今までどおり
  全レイヤーの合成。描くのはラフ→下書き→
  線画を全部のコマで進めてから色を塗る流れなので、影が色の塊になることは少ない、という判断。
  `functional_audit_batch37_test`が見張る）。
  （3）自作のブラシは設定のシートの一番上の欄で名前を変えられる（組み込みは変えない）。手ぶれ
  補正はブラシごとではなくアプリの設定（`SettingsService.strokeStabilization`、0〜100、既定0、
  ペン入力設定の「手ぶれ補正」。キャンバスの設定/編集メニューの「筆圧カーブ・手ぶれ補正」から
  開く）で、`DrawingEngine.stabilizationStrength`が全ブラシに同じ強さで効く（ブラシの
  `stabilization`・`stabilizationStrength`は保存・引き継ぎのために残すが描画には使わない）。
  テキストツールは、既にある文字を押すと編集、つかんで動かすと移動（`CanvasArea`は離したときに
  決める。動かす間は行き先の枠を描き、離したら1回描き直して1手で取り消せる）、新しい文字は
  最後に確定した文字の書式で始まる（アプリを閉じるまで覚える）。（4）上部バーのテキストの
  ヒントは出さず、投げ縄塗りの「囲って塗る」はバケツの長押し→「投げ縄塗り」のシートの
  スイッチ（`ToneService.lassoEnclosed`）。
- **所有者の判断（2026-11-27、全部入りの作品づくりの判断カード20件）**：作品づくりで出た使いにくさを
  所有者がカードで決めた（J1〜J20）。2026-11-27に全部作り終えた（記録は`12_実装チェックリスト.md`の
  「判断カード」の各項、決まりはこのファイルの該当の段落）。「今のまま」と決まったもの：選択範囲の変形
  パネルの位置（窓を最小化・拡大縮小・移動できる）、横長の窓のキャンバスの大きさ、フレーム一覧の
  「削除」の確かめ（無しのまま）。
- **所有者の判断（2026-11-30、利用者の動きで見つかった判断カード9件）**：（1）ゴミ箱の「復元」は確かめずに
  戻し、戻した知らせ（`homeRestoredFromTrashNotice`）の「元に戻す」でまたゴミ箱へ移す（移すときと同じ形。
  `_announceRestoredFromTrash`・`_moveRestoredBackToTrash`。testで「元に戻す」を押すときは、知らせが出切って
  `hitTestable`になってから）。ゴミ箱から別の場所へ貼り付けるときの確かめ（`homeRestoreFromTrashTitle`）は別の物で
  残す。（2）「お気に入りだけ」に絞っても、お気に入りが中に（下の階層も）あるフォルダは残す
  （`ProjectListWidget._visibleEntries`）。（3）複製の印（「(コピー 2)」）はカードの名前の上限に数えず、元の名前と
  同じ所まで出して印を後ろに付ける（`collectionTileDisplayName`）。（4）キャンバス・タイムラインの「保存して戻る」
  から開いた保存の画面（`/save-tree/:id?then=back`、`SaveThenReturnScope`）では、保存のダイアログに「保存」と
  「保存して戻る」（保存したら一覧へ）を並べる。（5）活用Tipsの図`endCardWatermark.webp`は今の画面から撮る
  （タイムラインのウォーターマークとエンドマークのトラック、`763330ca`）。（6）作品広場（新着・フォロー中・検索・ランキング・
  ブックマーク・投稿者のページ）の縦画面の側では、作品を押すとその作品から縦画面モードで開き、
  上下に送るとその一覧の前後の作品へ移る（`openCommunityVerticalMode`、`CommunityShortsScreen.initialWorkId`）。
  「縦画面モードで見る」の別のボタン・メニューの項目は置かない（2026-12-01に作品広場は横画面と縦画面の側に
  分かれた。下の「作品広場は横画面と縦画面に分かれる」の段落）。（7）オパールの釣り合いは今のまま（クーポン・
  プレゼントの配布で補う）。（8）投稿はYouTubeへのアップロードの前に予約し（投稿枠もそこで取る。
  `POST /me/post-reservations`は`requestId`で何度送っても同じ予約、`POST /works`の`reservationId`で登録し、予約より後に
  上げた動画ならアップロードの長さを問わない。アップロードの失敗・取りやめ・保留の破棄で`DELETE`して枠を返す。アプリは
  予約の番号と`requestId`を`community.pendingUpload.`の保存に持ち、予約の道が無いサーバー〔404〕では今までどおり）、
  （9）1日の投稿枠はYouTubeの1日の上限と同じ太平洋時間の0時で切り替え、文もその時刻にする（`5fc70176`、
  サーバーの`youtubeQuotaDay`・アプリの`lib/utils/youtube_quota_day.dart`）。
- **`shouldRepaint`を1行で無効化しないこと**：`_CanvasPainter.shouldRepaint`は
  30項目を比較しているが、`build()`側で`Map.unmodifiable(...)`のように
  **毎回新しいオブジェクト**を作って渡すと、その1項目が常に不一致になり
  他の29項目に関係なく必ず再描画される（実際にオニオンスキン画像で
  これが起きていて、ストローク1点ごとにキャンバス全体が描き直されていた）。
  ペインターへコレクションを渡すときは、中身が変わったときだけ作り直す
  フィールド（`_onionImagesView`のような形）を経由して**同一インスタンス**を
  渡すこと。
  **逆に、中身を変えたのに同じインスタンスのまま渡すと一度も再描画されない**。
  投げ縄の`_lassoPoints.add(...)`がこれで、ドラッグ中の投げ縄の線が
  キャンバスに出ていなかった（`test/lasso_snap_canvas_test.dart`が、
  ドラッグ途中の画面に線が描かれていることを見張る）。中身が変わったら
  新しいリストを代入すること。
- **キャンバスの外からレイヤーの画素を丸ごと書き換えるときは
  `ProjectService.replaceLayerPixels`を使うこと**：描画フィルターの適用・
  自動操作の手順など、`CanvasArea`の外で`TileManager.replaceLayerPixels`を
  直接呼ぶと、（1）Undoに何も積まれず元に戻せない、（2）`CanvasArea`は
  自分の操作以外では現在レイヤーを合成し直さないため、**画面には古い絵が
  出たまま**になる、の2つが同時に起きる（実際に、フィルターを「適用」しても
  キャンバスが変わらず、取り消しもできなかった）。`ProjectService.
replaceLayerPixels`はタイル差分のUndo（プリズムの合成モード変更も含めて
  1手）を積み、`TileManager.addLayerContentListener`経由で`CanvasArea`が
  そのレイヤーを描き直す。自動操作のようにレイヤーを作ってから加工する
  一連の処理は`runWithGroupedUndo`の中で行うこと（その中で作ったレイヤーの
  画素は個別に記録せず、レイヤー追加のUndo/Redoが最終状態ごと戻す。部分的な
  タイル差分を再生すると、途中の結合結果を古いタイルで上書きしてしまう）。
  検証は`test/layer_pixels_replace_test.dart`。
- **レイヤーの画素は「乗算済み（premultiplied）」RGBAである**：タイルは
  `toByteData(format: ImageByteFormat.rawRgba)`（乗算済み）で読み、
  `ImageDescriptor.raw`（乗算済みとして解釈）で描くため、描画フィルター等が
  受け取る`Uint8List`のRGBは**既に不透明度が掛かっている**（不透明度50%の
  黄色は`[128, 128, 0, 128]`）。不透明度を変える処理（ドット絵の縁を
  不透明にする等）でRGBをそのまま書き戻すと、縁だけ暗い色になり、
  パレットへ寄せると別の色（黄色の縁が赤）になる（ドット絵で実際に踏んだ）。
  色を判定するときは`RGB×255÷α`で戻し、書き戻すときは新しいαを掛けること
  （`pixel_art_engine.dart`が実例）。テストの入力画素も乗算済みで作ること。
  色を変える処理は`lib/engine/premultiplied.dart`の`onStraightColour`
  （戻す→処理→掛け直す）か`applyStraightChannelLuts`を通し、輪郭強調の
  ように画素をまたぐ処理は最後に`clampChannelsToAlpha`で抑えること。
  トーンカーブ・レベル補正・ノイズ・2値化・アニメ調など9種がこの誤りで
  透明部分に色を出し（反転で透明部分が白くなる等）、縁を光らせていた。
  `test/engine/filter_premultiplied_validity_test.dart`が全描画フィルターの
  出力を「どのチャンネルもα以下」で見張っている。
  **ブラシの書き込みも乗算済み**：`TileManager.blendPixel`（色は乗算前で
  渡す）・`erasePixel`（色も不透明度と同じ割合で薄くする）・折り畳み
  （`HairFoldRaster`）・水彩風（`WatercolorStroke`は塗る前のタイルを
  割り戻した色で計算し、書くときに掛ける）。以前はここだけ乗算前の色を
  書いていて、黒い紙の上の不透明度50%の赤が真っ赤に見えた（白い紙の上
  では計算の上限で偶然ほぼ同じ見た目になるので気づかれなかった）。
  乗算済みの色を重ねるときは`blendPremultipliedPixel`、タイルの色を読む
  ときは`getPixelColorAt`（割り戻した色を返す）を使う。
  `test/stroke_premultiplied_test.dart`がデジタル・油彩風・水彩風の線と
  柔らかい消しゴムの後のタイルを見張る。この修正より前に保存した絵の
  半透明の所は乗算前の値のまま残る（どちらの値か区別できないので変換
  しない）。
- **レイヤーの「ロック」「不透明度ロック」はキャンバスの入口とタイル管理で
  効かせている**（レイヤー仕様：ロックは移動・描画・編集を禁止、不透明度
  ロックは透明な所へ描かない。以前はスイッチと印だけで何も止めていなかった）：
  ロックは`CanvasArea._onPointerDown`の`_refuseLockedLayer`で、絵を書き換える
  ツール（ペン・消しゴム・バケツ・投げ縄塗り・トーン・スタンプ・図形・指・
  ぼかし・モザイク・移動・メッシュ・選択範囲の変形・スライダーの変形）を
  止め、`onLockedLayerEdit`でSnackBarを出す（範囲を選ぶ・スポイト・手のひら・
  定規のハンドルは使える）。断った指は`_toolHandledPointers`から外すこと
  （外さないと、ペンは動きだけで線を描き始め、ぼかしは動いた所をぼかす）。
  不透明度ロックは`TileManager.beginUndoRecording(lockOpacity: true)`で、
  記録中の合成は`opacityLocked`をかけた見え方、記録の終わりに触れたタイルへ
  実際にかける（`a0·P1 + (1−a1)·P0`：不透明度は前のまま、普通に塗った所は
  source-atop、消しゴムは何も変えない。描いている途中も確定後と同じ見え方）。
  移動・変形（`_beginTileUndo(paints: false)`）にはかけない。
  **フィルター・色調整・明度で透過・画像の差し替えもロックを守る**（2026-12-02）：
  絵を利用者が書き換える所は`ProjectService.replaceLayerPixels(honorLayerLocks: true)`
  で書く（ロックなら書かずにfalse、不透明度ロックなら`TileManager.replaceLayerPixels(
  lockOpacity: true)`が同じ`opacityLocked`をかける）。フィルターのパネル（プレビューも
  不透明度ロックをかけた見え方）・色調整・記録したフィルターの再生
  （`RecordedFilterApplyService`）・自動操作（`CustomAutomationFilterRunner`・
  `CustomAutomationExecutor`の色トレースの調整）・レイヤーの画像の差し替えがこの形。
  文字のレイヤー・タイムラインの素材・ウォーターマークのように自分のデータから描き
  直すレイヤーは渡さない（不透明度ロックで切ると文字と絵が食い違う）。明度で透過は
  不透明度だけを変える操作なので、ロックでも不透明度ロックでも断る
  （`applyBrightnessToAlpha`が`LayerLockedException`、知らせは
  `showLayerLockedNotice(opacity:)`の`layerPanelBrightnessToAlphaOpacityLocked`）。
  自動操作の再生は手順の例外を`CustomAutomationExecutionException.cause`に持ち、
  ロックなら汎用の失敗ではなくロックの知らせを出す。
  `test/layer_lock_canvas_test.dart`・`layer_lock_filters_test`・`layer_lock_filters_canvas_test`。
- **制作時間（`ProjectService.beginWorkTracking`・`endWorkTracking`）は画面の
  initState・disposeから呼ばれる**：キャンバスからタイムラインへ移ると、
  タイムラインのinitStateが前の画面の分を締めて`notifyListeners`する。
  組み立ての最中に知らせると「組み立て中のsetState」の例外になったので、
  `_notifyOutsideBuild`がそのときはフレームの後へ回す（dev_branchの
  リースつきの制作時間、2026-11-04取り込み。`timeline_pc_workspace_test`で
  発見）。
- **保存した一覧は`readSavedJsonList`で1件ずつ読み、読めない保存を起動で
  書き換えない**（`lib/utils/saved_list_reader.dart`）：一覧を1度に
  `map(fromJson)`すると、壊れた1件で初期化全体が失敗して起動できなくなる
  （起動失敗画面でやり直しても同じ。ブラシで踏み、2026-11-10にトーン・
  スタンプ・パレット・ショートカットなど13の保存でも同じだったのを直した）。
  決まりは3つ：（1）読めない1件は`AppErrorReporter`へ記録して飛ばす、
  （2）保存はあるが型が違って読めないとき（`prefs.holdsUnreadableStringList`、
  `raw == null`でも`prefs.containsKey`が真）は既定の内容で動かすだけで
  **既定を書き込まない**（「保存が無い＝初回起動」と同じに扱うと自作の内容を
  消す）、（3）読めない項目があった一覧は起動では保存し直さない
  （`onSkipped`で`intact = false`にし、足りない組み込みの足し直し・移行の
  `_persist()`を止める。その一覧を次に変えたときに読めた分だけで保存し直す）。
  ブラシだけは読めない項目をそのまま持って保存の末尾へ残す
  （`_unreadableEntries`。キャンバスで太さを変えるだけでも一覧を保存し直す
  ので、読めた分だけを書くとその場で消える）。利用者の内容を持たない記録
  （組み込みテーマを戻した印・渡した公式プリセットの記録・端末の性能の判定・
  組み込みの自動線画の入り抜きを切った印）は
  読めなければ起動が書き直してよい（書き直さないと移行が毎回走る）。
  **型が合っていても範囲の外の数は起動を止める**：日時は
  `dateTimeFromSavedMillis`（`tolerant_preferences.dart`）、件数で回す所は
  上限で抑える、負の数を上限に使わない。JSONの整数を`as int`で読むと
  同じ値の小数（80.0）で例外になる（ブラシは`_wholeNumber`）。`cast<String>()`
  は使うときまで確かめないので、保存の読み込みには`List<String>.from`。
  見張りは`test/startup_unreadable_saved_lists_test.dart`（壊れた1件・型違いを
  1キーずつ・先頭と末尾の読めない1件）・`startup_saved_number_range_test.dart`
  （数で読む全キーへ範囲外の値）・`brush_saved_number_types_test.dart`。
  どれもlib配下の`prefs.readXxx(`を走査してキーを集めるので、保存の読み出しは
  この形で書くこと。終わらない起動はテストの中から止められないので、
  とても大きな数は「大きいが有限の数で時間を測る」→速いときだけ試す。
  使っているブラシを消したら隣のブラシへ移ること、複製の名前は
  `numberedCopyName`（言語と番号）、削除は確かめてから、は
  `test/brush_management_test.dart`が見張る。
- **容量削減の画面は欄ごとに読み込む**（`storage_screen.dart`）：内訳・端末・
  整理するの3つが別々に読み込み中・失敗・一部だけ・やり直しを持つ（1つの
  読み込み中の印で全体を待つと、作品の多い端末で本文が20秒出ず、1つの失敗で
  いつまでも出なかった）。前の結果を覚えて再訪ではすぐ出すので、ファイルを
  消す処理（削除・ゴミ箱を空にする・素材・保存ツリー・フォント等）を足したら
  `StorageInfoService().invalidate()`を呼ぶこと。覚えた結果は同じゴミ箱の
  中身で集計したものだけを使う（ゴミ箱へ移す・戻すはファイルの大きさを
  変えないが区分を変える。確かめないと「ゴミ箱を空にする 0B」が押せないまま
  出た）。集計中の欄は結果と同じ高さにし、開いている間は取った高さを
  縮めない（集計が届く・区分が消えるたびに下の一覧が動き、指の下の項目が
  「全データを削除」に替わる）。押せなくなる行・消えるボタンがフォーカスを
  持っているときは、フォーカスを欄の見出しへ移す（放っておくと前に通った
  ヘルプのボタンへ移り、次のEnterでヘルプが開く）。確認のダイアログを開く直前に画面をsetStateで
  作り直さないこと（開いたダイアログがキーボードのフォーカスを受け取らず、
  Enterが後ろのボタンへ届いた）。グラフの配色・棒は他のセッションの作り
  （`storage_chart_colors_test`ほか）が正。棒の本数の見込み（中身のあった分類）は
  保存して次の起動でも使い、何も覚えていない端末（入れたばかり等）では起動処理が
  `probeLayoutIfUnknown`で中身のある分類だけを軽く調べる（大きさは数えない。
  調べないと初めて開いた画面だけ6本ぶんの高さを取り、2回目と行の位置が違った、
  DISC097）。集計の数え方・振り分けを変えたら、この調べも同じにすること。
- **「全データを削除」は出荷時の状態に戻す（所有者の判断、2026-11-24「念のため単語を入力する
  必要があるようにしましょうか。削除後は出荷時の状態に戻るイメージで。」）**：確かめは
  `lib/screens/settings/widgets/erase_all_dialog.dart`の`EraseAllDataDialog`（消えるもの・残るものを
  並べ、言語ごとの言葉`storageEraseAllConfirmWord`を打つまで押せない。前後の空白・大文字小文字・
  全角半角は問わない`eraseConfirmWordMatches`）。欄の予測・自動修正は切らない（Androidの日本語のキーボードは、欄が候補を切ると
  打った字をそのまま決め、漢字の「削除」へ変換できなかった。2026-12-06。`enableSuggestions: false`は英字のキーボードにする
  コードの欄〔クーポンコード〕だけ、`storage_erase_all_confirm_test`がlib配下を走査する）。押すと`AppRunner.resetToFactory`
  （`lib/app_runner.dart`、`main`が`AppRunner.current`に入れる）が、進んでいる画面へ差し替え→
  Googleからログアウト→Serviceを止める（並んでいる保存を書き終えてから破棄。止める前に消すと
  後から書き終えた保存・設定が戻る）→`StorageInfoService.eraseAllData`→履歴を起動画面だけにして
  `buildAppProviders`からやり直す（初回の案内もまた出る）。オパール・ミッション・プレミアムは
  Googleアカウント（サーバー・Google Play）に残るので消えない（ダイアログに書いてある）。
  **新しい保存場所（書類・アプリの領域のフォルダ、共有のために書く形式）やメモリの覚え（削除した物を
  書き戻しうるもの）を足したら、`eraseAllData`にも足すこと**：`test/factory_reset_test.dart`が、
  使い込んだアプリを消した後のキー・値・ファイルが入れたばかりのアプリと同じかを見張る（以前の
  共有の`exports/`とほかのアプリの書類は消さない）。
- **ペンの線は、押して線を始めた指（`_strokePointer`）だけが描く**：
  `DrawingEngine.continueStroke`は線が無ければ新しく始めるので、押した時点で
  描かなかった指（手のひら除外・フィルターの調整中・ペンのボタン・ロック）の
  動きを渡すと、取り消しの記録も無いまま線が描かれた。OSが指を取り上げた
  （PointerCancel：システムのジェスチャー・手のひらの判定）ときは
  `_cancelToolPointer`で描きかけを丸ごと戻す（以前は残り、次の線の記録に
  混ざって取り消せなかった）。`test/stroke_pointer_lifecycle_test.dart`。
- **キャンバスで変えた太さ・不透明度はブラシごとに覚える（ユーザー指定、2026-11-10）**：
  `BrushService.updateCurrentBrushSize/Opacity`は一覧のブラシへも書き、操作の
  終わり（`BrushSizeSlider.onChangeEnd`→`commitRememberedValues`。スライダーを
  離す・±・数字の確定）に保存する。動かしている間は保存しない（全ブラシの
  保存が1秒に数十回走る）。タイマーで遅らせて保存する作りにしないこと
  （テストの終わりに残ったタイマーが、次のテストの保存を書き換えた）。
  ブラシの切り替え・アプリが裏へ回るとき・破棄でも保存するので、太さを変える
  入口を足したら`commitRememberedValues`を呼ぶか、この3つに任せる。
  組み込みブラシは起動のたびに定義で作り直すので、利用者が変えた値だけを
  別のキー（`brush_builtin_working_values`）に持つ（触っていないブラシは後の
  版の既定に従う。既定と同じ値へ戻した項目は覚えから外す）。早替えツール・
  自動操作の再生のように一時的に当てる太さは`remember: false`。使っている
  ブラシの写し（`_currentBrush`）を一覧へ丸ごと書き戻さないこと（一覧の側で
  変えたお気に入り・タグ・フォルダを古い値で上書きする）。覚えるのは
  **ブラシで描いているとき（ペンのブラシ）だけ**（`_remembersBrushValues`）：
  消しゴム・ぼかし・指先・トーン・スタンプ等も同じ欄を使うが、そこで変えた
  太さはその場だけ（消すために太くしただけでペンが太いまま覚えられない）。
  組み込みブラシは一覧のメニュー「既定の太さ・不透明度に戻す」
  （`resetRememberedBuiltInValues`）で戻せる。キャンバス画面は`build`の
  `context.select<BrushService, …>`の**戻り値で**太さ・不透明度の欄を合わせる。
  `didChangeDependencies`に頼らないこと：selectだけで見ている画面が同じ
  フレームでsetState済み（サブツールの一覧を閉じる・早替えツール）だと、
  providerは`didChangeDependencies`を呼ばず、欄が前のブラシの値のまま残った
  （そこから±を押すと別のブラシの値として覚えた。レビューで発見）。
  `test/brush_size_memory_test.dart`・`brush_size_memory_canvas_test.dart`。
- **トーン・スタンプはペンと同じく描いている間からタイルへ描く／指先・ぼかし・モザイクの下の行は「範囲」と「度合い」
  （所有者の依頼、2026-12-06「スタンプやトーンを描画する時謎の茶色い線を出すのをやめてください」「歪み、ガウスぼかし、
  モザイクなどはツール使用中に画面下にスライダーを表示して範囲や度合いを調整できるように」）**：トーン・スタンプは押した所から
  `lib/engine/live_sub_tool_stroke.dart`の`LiveToneStroke`・`LiveStampStroke`が動いた分だけタイルへ描く（取り消しの記録は
  押したときに開き、離したら1手。以前の差し色の仮の線と、離してからキャンバス全体を描き直す`_commitToneStroke`等は無い）。
  描いた画素は`ToneEngine.drawToneStroke`・`StampEngine.stampAlongPath`を最後に1回かけた結果と1バイトも同じ
  （`test/engine/live_sub_tool_stroke_test.dart`。スタンプの置き場所は`StampPathPlacer`、描き方は`PreparedStamp`）。絵の素材は
  `SubToolTextures`が覚え、まだ無いときは読み込む間の点をためて、読み込めたらまとめて描く（`_SubToolStrokeJob`。前の描き込みと
  描いている線の終わりを待つ）。指先・ぼかし・モザイクの間は`BrushSizeSlider`の`strength`で、行が「範囲」（太さ。効く円の半径は
  その1.5倍）と「度合い」（1〜100、`FingerToolStrength`：指先は指に付いてくる割合〔既定100＝以前と同じ〕、ぼかしは強さ＝度合い÷4
  〔既定25〕、モザイクは粒2〜40px〔既定25で11px〕）になる。度合いはツールごとに`tool_strength_<ツール名>`（この端末の記録）。
  処理は`lib/engine/finger_tool_strokes.dart`（以前のキャンバスのコードと同じ結果、`test/engine/finger_tool_strokes_test.dart`）。
- **書き出した作品の共有は`ExportShareService`と`lib/widgets/export_share_feedback.dart`を通す**：
  `SharePlus.instance.share`を結果を待たずに呼ぶと、共有の仕組みが無い端末
  （Linuxは`UnimplementedError`）や失敗が未処理の例外になり、利用者には何も
  出ない（作品一覧の行・プレビュー・書き出し完了のダイアログで起きていた）。
  できなかったときは`exportShareFailureText`の文（この端末で使えない／それ
  以外の失敗。OSの例外の文は出さない）で知らせる。ダイアログの中から共有
  するときは**その中に**文を出す（SnackBarはダイアログの幕の下に隠れる）。
  知らせる文の色は`colorScheme.error`にしない（差し色から作られる色で、
  テーマ・外観で選ぶ色ではない）。その面の文字色（行・プレビューは
  `popupMenuTheme.textStyle.color`＝メニュー文字色）にし、色ではなく先頭の
  印（`Icons.error_outline`）と文で知らせる。lib配下で`share_plus`を
  importするのは`export_share_service.dart`だけ（ブラシ・トーン・スタンプ・
  テーマ・自動塗り・パレット・ワークスペース・.niashare・引き継ぎも
  2026-11-10にこの入口へそろえた。`test/share_call_site_contract_test.dart`が
  直接の呼び出しを見張る）。決まり：書き出し・作成の失敗と共有の問題は
  catchを分け、前者は`fileFailureReason`、後者は`exportShareFailureText`。共有シートを
  閉じただけ（dismissed）では何も出さず、「書き出しました」は結果が
  success／unavailableのときだけ。バイト列を渡すときは`fileNameOverrides`で
  名前を渡す（cross_fileはWeb以外で`name`を使わず、渡した先で.niatraに
  ならなかった）。同じ項目の書き出し〜共有は`ExportShareService.runExclusive`で
  一度に1つにし、ボタン・メニューは**自分のフラグではなく
  `isRunning`／`ExportShareService.running`を見て**押せない・進行中にする
  （作成は始めた画面より長く続くので、画面を離れて戻ると押せる見た目のまま
  何も起きなかった）。作成の後で共有するときは、通知先を先に
  `ExportShareHandles.of(context)`で取っておく（終わったときには画面が
  無いことがある。黙って捨てない）。.niashareの作成〜共有は`runNiashareFlow`。
  テストは`test/helpers/fake_share_channel.dart`（共有の失敗・保留・
  `breakWrites`で書き込みの失敗）で、押せないこと・知らせが1つだけ・
  待ち行列が空であることまで確かめる（共有の呼び出し回数だけだと、
  守りを外しても通った）。`home_export_share_failure_test`・
  `export_share_notice_test`・`share_sites_failure_notice_test`・
  `saved_niashare_share_notice_test`・`pixel_palette_footer_layout_test`。
  書き出し・作成・読み込みの失敗の文は`lib/utils/file_failure_reason.dart`の
  `fileFailureReason`（読み書きできない／形式が違う・壊れている／この端末で使えない／
  それ以外）で画面の言語の理由を書き、例外の文はエラーの記録（伏せた形）にだけ残す
  （DISC069。自動塗り設定の読み込みとレイヤーの全画面のプレビューが最後まで例外の文を
  出していた。`failure_messages_localized_test`がlib配下の失敗の文の呼び出しと、
  `Text(error.toString())`の形を走査して見張る）。
- **動画の書き出しにはタイムラインの音が入る（所有者の判断、2026-11-23「音を入れる」、DISC611）**：
  `lib/engine/export_audio.dart`の`buildExportAudioPlan`が、音声クリップと動画素材の音を
  タイムラインの再生と同じ決まりで並べる（シーンは前のシーンの後、クリップはそのシーンの
  間だけ、90秒の書き出しはそこまで、音量・フェード）。FFmpegで1つのWAV（48kHz・ステレオ、
  エンドマークの間は無音）にまぜ、WebMはFFmpeg自身のOpus（アプリのFFmpegにlibopusは無い）、
  AVIはPCM、MP4は端末のAACエンコーダー（`HardwareVideoEncoder.kt`の`encodeAac`、MP4は
  FFmpegで音を作らない）。音の無い動画素材・無い素材は入れずに映像は書き、完了の画面で
  件数を知らせる（`audioLeftOut`）。GIFは音なし。MP4の音は実機でしか確かめられない。
  `test/export_audio_test.dart`が本物のffmpegで音の位置まで見張る。
- **書き出しのコマを軽く作る（2026-11-27）**：MP4・WebM・AVIはコマをPNGのファイルにして符号化に渡す。
  そのPNGは`lib/engine/frame_png.dart`の`encodeFramePng`（8bitのRGBA、上の行を引くフィルターを8バイトずつ、
  端末のzlibの段階1）で作る。image packageの`encodePng`（DartのPaethとDartの圧縮）は1920×1080の1コマに
  0.2〜1秒以上かかった。符号化に渡すだけのファイルなので、展開した画素が同じならよい（ファイルは1〜3割
  大きい。ffmpegで符号化したAVI・WebMは1バイトも変わらない）。作品として保存するPNG
  （`exportFrameImage`）はimage packageのまま。出力のfpsが元より高く同じ元のコマが続くとき、MP4は同じ
  ファイルの道をもう一度渡し、WebM・AVIは連番のそのコマを前に書いたファイルへのシンボリックリンクにし
  （`ExportEngine._putSequenceFrame`、エンドマークの5秒分も。リンクを作れなければ書く。5秒の作品で書く
  バイトが36→9MiB、2026-12-02。メイキングの書き出しも同じくリンク）、GIFは前のコマのバイト列とウォーター
  マークの重なりを使い回す（描くたびに違う模様になる「ノイズ」の演出がある場面だけは毎回描く、
  `_drawsAnewEachTime`）。
  `TimelineFrameRenderer.compose`は、出力が描画の全体で、カメラが動かさず、背景が不透明か透明のときは、
  合成した絵をそのまま渡す（出力の枠へもう1回描き写さない。`debugAlwaysDrawViewport`で比べる
  `test/engine/timeline_viewport_copy_test.dart`）。演出に新しく乱数を使うときは、種を決めるか
  `_drawsAnewEachTime`に足すこと。
- **書き出しの範囲・大きさ・画質（所有者の判断、2026-11-27、判断カードJ20）**：書き出す範囲は
  `ExportWindow`（`lib/engine/export_window.dart`、シーン1つとその中のフレームの位置、nullは全部）で、
  `ExportTiming(window:)`・MP4/WebM/AVI/GIFの書き出し・`buildExportAudioPlan(window:)`・連番の
  `exportFrameSequence`に同じものを渡す（音だけ・映像だけに渡すと音がずれる）。90秒の判断も範囲で数える。
  画質（`ExportQuality`）の「標準」は以前の書き出しと1バイトも同じにしてある（WebMはlibvpx-vp9の既定＝
  CRF 32、AVIは`-q:v 3`、MP4は0.1bit/画素）。標準の値を変えないこと。連番の画像はPNGの圧縮を`compute`で
  行い、作品一覧のフォルダへは`WorkFolderService.moveFilesToFolder`で1回の保存で入れる
  （`test/export_card_j20_test.dart`）。
- **描画フィルターの一覧の並べ替え・タグ・フォルダ（所有者の判断、2026-11-27、判断カードJ19）**：
  `FilterDef.tags`・`folderId`はブラシ・トーン・スタンプと同じく利用者の分け方で、設定ではない
  （設定の見本の絵のキー・引き継ぎの中身の比べ・開く前の設定へ戻す`_restoreBeforeEdit`では数えず残す）。
  フィルターに新しい「分け方」の項目を足すときも同じ所に足すこと。一覧の順は`galleryFilters`：利用者が
  動かすまではおすすめ（`signatureFilterIds`）が先、動かした後（`moveInGallery`、保存キー
  `draw_filters_user_order`）は`_filters`の並び。フォルダは`draw_filter_folders`（引き継ぎで移る）。
  `test/filter_organising_j19_test.dart`。
- **タイムラインのプレビューの演出フィルターは`compute`でかける（2026-11-27、U66）**：
  `TimelineFrameRenderer.renderImage`は、今のフレームにかかる演出フィルターが無ければ合成した絵をそのまま返し、
  あれば裏のisolateでかける（墨溜まり・VHS等で値を変えるたびに入力が数秒止まった）。書き出し（`renderRgba`）と
  同じ絵（`test/engine/timeline_preview_effects_apart_test.dart`）。演出フィルターに、isolateへ送れない物
  （`ui.Image`等）や画面のisolateの状態を使う処理を足さないこと。
- **描画・演出フィルターの重い所を、結果を1バイトも変えずに軽くした（2026-11-27）**：ガウスぼかし
  （`_convolveH`・`_convolveV`：重みを`Float64List`で持ち、行の中は端の判定をせず、窓の中が全部同じ画素の
  所は値ごとに1回求めた表を引く）、大きいぼかし・σのぼかし（`_boxPass`：整数の和を列ごとに並べて行の順に
  読み、平均は表）、縁取り（行ごとに一番近い形の画素までの距離を数え、円の中に形があるかを行ごとの幅と
  比べる）、レンズぼかし、背景馴染ませのぼかし・水彩境界のぼかしと距離（縦の向きも行の順に読む）、
  細線化（`lib/engine/thinning.dart`の`thinTwoPass`：前に見てから周りの3×3が変わった画素だけを見直す。
  墨溜まり・自動線画のZhang–SuenとGuo–Hall）、レトロアニメのエッジ（灰色は画素ごとに1回）、色ずれ、
  アニメ調の境界線（`anime_border_lines.dart`：同じ色と不透明度が隣り合う組は境目を探さない、CIELABは
  前の画素と同じなら写し、白い紙の上の色ごとに4096まで覚える。縦の組も行の順に読む）、魚眼（中心の列を
  はさんで同じ距離の画素は累乗を使い回す）、`round().clamp(0, 255)`は`_byteOf`（`roundHalfAway`と同じ
  整数）。1080pでガウスぼかし約8倍、縁取り約10倍、背景馴染ませ約3倍、墨溜まり・自動線画（色のある絵）
  約2.5倍、水彩境界約1.6〜2倍。**浮動小数の和は
  項を足す順を変えないこと**（列を並べて回すのはよいが、和を組み替えると最後の桁が変わる）。
  `.clamp`を3項の比較に置き換えるのは、値が-0.0・NaNになり得ない所だけ（`num.clamp`は`compareTo`で
  比べ、-0.0を0.0に、NaNを上限にする）。見張りは`gaussian_blur_identity_test`・`outline_ring_test`・
  `lens_blur_identity_test`・`background_blur_identity_test`・`thinning_test`・
  `anime_border_lines_identity_test`・`fisheye_identity_test`（どれも元の書き方を参照に持って突き合わせる）。
- **メイキング動画の書き出しにも公式エンドマーク（NIARIMのロゴ、5秒）を付ける（所有者の依頼、
  2026-11-27「メイキング動画の出力時も無料会員はNIARIMロゴをつけるようにしましょう。プレミアム会員と
  特典にこのメイキングのロゴ削除も追加してください」）**：付けるかどうかは作品の書き出しと同じ決まり
  （`PremiumService.shouldAppendOfficialEndCard`＝プレミアム会員・エンドマーク編集・削除の特典
  〔`endCardEdit`〕を使っている間は作品の設定〔`hideEndCard`〕と既定の設定に従い、それ以外は付ける。
  GIFには付けない〔`MakingExport.carriesOfficialEndCard`〕）。絵も同じ（`ExportEngine.
  renderOfficialEndCardPng`、長さは`ExportEngine.officialEndCardSeconds`）。書き出しは
  `lib/engine/making_export.dart`の`MakingExport.export`（MP4は端末のエンコーダーへ記録のJPEGの後に
  エンドマークのPNGを、WebM・AVIはFFmpegの連番へJPEGにして足す）。特典は新しく作らず、今の
  `endCardEdit`がメイキング動画も外す（価格・サーバーの特典の種類は変えていない）。利用者に見える
  所：特典の名前「エンドマーク編集・削除（メイキング動画を含む）」、プレミアムの比較表の行
  「メイキング動画の公式エンドマーク」（`premiumFeatureMakingEndLogo`）、案内の文
  （`premiumBannerEndCardBody`・`helpEndCardDesc`）、メイキングの画面の「本編 … + NIARIMエンド
  マーク（5秒）」（作品の書き出しの画面と同じ文）。`test/making_export_end_card_test.dart`が見張る。
  **GIFにはエンドマークの代わりに、隅へ半透明のNIARIMのロゴを入れる**（所有者の依頼、2026-11-27
  「gifにはエンドマークではなくウォーターマーク的な感じでNIARIMのロゴを隅に透かしておくのはありですよね」）：
  付けるかどうかはエンドマークと同じ`shouldAppendOfficialEndCard`（作品の書き出しは
  `ExportEngine.exportGif(cornerLogo:)`、メイキングは`MakingExport.export(officialMark:)`。決まりを
  画面で書き直さない）。絵は`lib/engine/corner_logo.dart`：エンドマークと同じバッジ
  （`paintNiarimBadge`）の右に、エンドマークと同じアプリ名の書き文字（`paintNiarimWordmark`、
  `assets/logo/title_logo.svg`）を白で、半透明の暗い下地（黒60%）に並べる（所有者の依頼、2026-11-27
  「gifで出す透かしはアプリアイコンだけでなくアプリ名も出しておいてほしいです。じゃないと宣伝に
  ならないので。」）。バッジは短辺の10%（24px以上。小さい絵では短辺の1/4まで）、書き文字の高さは
  バッジの半分、余白は短辺の3%（4px以上）、全体を不透明度85%で重ねる（`CornerLogoStamp`）。
  バッジが22px（`minBadgeForName`）より小さい絵（短辺88px未満）と、ロゴが幅の半分を超える細い絵は
  バッジだけ。ロゴは書き出しの始めに1回だけ描き、コマごとには覆う画素だけを整数の計算で重ねる
  （`stampOntoBytes`）。重ねた色は8段ごとに丸めて、細かい絵の上でもGIFの256色のパレットへ足す色を
  少なくする。隅は右下→左下→右上→左上の順で、利用者のウォーターマーク（`LayerType.watermark`）が
  ロゴ全体（名前を含む`clearArea`）に無い最初の隅（作品の書き出しはウォーターマークのレイヤーだけを
  コマごとに同じ置き方で描いて測る、メイキングはレイヤーの描かれた範囲`contentBounds`をキャンバスに
  対する割合で渡す）。利用者に見える所：書き出し・メイキングの画面の「本編 …（隅にNIARIMのロゴ）」
  （`exportOutputWithCornerLogo`）、比較表の「GIFの隅のNIARIMロゴ」（`premiumFeatureGifCornerLogo`）、
  特典の名前「エンドマークとGIFロゴの編集・削除（メイキング動画を含む）」、`premiumBannerEndCardBody`・
  `helpEndCardDesc`・`tipsEndCardWatermarkDesc`（「隅へ小さくNIARIMのアイコンとアプリ名が入ります」）・
  `workspaceEndCardHint`。`test/gif_corner_logo_test.dart`が見張る（名前が明るい・暗い・紺のコマで
  読める、ロゴの外の画素が付けないときと同じ、名前の所だけにあるウォーターマークも避ける、小さい絵は
  バッジだけ）。
  あわせて、**GIFのコマは`lib/engine/gif_palette.dart`の`GifPaletteMapper`で自分でパレットの絵に
  してから渡す**（`newExportGifEncoder`）：image 4.3.0のoctreeの色の引き当て（`getColorIndex`）は、
  256色より多いコマで畳んだ色を違うパレットの色へ送り、グラデーションの空が暗い縞になっていた
  （ロゴと関係なく以前から）。そのうえoctreeを画素ごとに組むので遅かった（1920×1080で1コマ約75ms）。
  `GifPaletteMapper`は同じoctreeの方法（7bitの色・画素の少ない節から親へ畳む、最大255色）を、色ごとの
  数を数えた後の異なる色だけで組み、各画素は表を1回引くだけ（1コマ約20ms。表と作業の領域は1回の
  書き出しで使い回す。同じ色が続く所はまとめて数える）。255色以下のコマの色は今までと同じ。
  ファイルは`lib/engine/gif_writer.dart`の`ExportGifWriter`が書く（2026-11-27）：image 4.3.0の`GifEncoder`
  （octree・ディザなし）にそのパレットの絵を渡したときと1バイトも同じファイル（見出し・ループ・コマごとの
  記録・256色に埋めた局所パレット・同じLZWの符号・254バイトの塊）を、1画素ずつ`Pixel`を作らずに
  パレットの番号のバイト列から書く（1920×1080の1コマの色の引き当てと符号化で約37→15ms）。パレットの絵を
  渡したときは、image packageと同じく書く時点で読む。image packageを上げるときは
  `test/engine/gif_writer_identity_test.dart`（そのパッケージの`GifEncoder`と突き合わせる）を流すこと。
- **メイキングは取り消しの履歴の変化ごとに、変わったタイルだけを記録し、古い所は動画の方が軽いときだけ1080pの動画にする（所有者の依頼、2026-11-27
  「取り消した部分も入れておいてほしいです。メイキングの記録方法は最も軽量になる方法を模索してください」、
  「とにかく、最もアプリが軽量になる方法で実装してくれたら問題ないです」「解像度は1080pで」）**：
  `lib/services/making_recorder.dart`の`MakingRecorder`が`UndoManager`を聞き、操作・取り消し・やり直しの
  1回ずつ（同じ流れの中のまとまりは1回）を1コマにする。描いている間に絵は作らない：変わったタイル
  （`TileManager.consumeMakingDirtyTiles`、消えたタイルも入る）を写し、そのコマのレイヤーの並び（JSON）と
  一緒に`lib/engine/making_log.dart`の`MakingLogWriter`（裏のisolate）へ渡す。裏で同じ中身（CRC-32＋FNV）の
  タイルは1回だけzlibで`Making/log/blobs.bin`へ足し、`steps.jsonl`に1行ずつ書く（取り消し・やり直しは前に
  保存したタイルを指すだけ）。作品を開いた後・記録を入れ直した後に初めて出るレイヤーは、作品ファイルの
  CRC-32（`TileManager.storedCrc`、`loadTilesSync(crcs:)`）で記録と同じか確かめ、違うタイルだけ写す
  （記録を切っていた間の変化はここで入る）。記録に残る履歴（最後に見えていないタイルと行）が16MBを超えると、
  `lib/services/making_compactor.dart`の`MakingCompactor`が、何もしていない間（画面に触れず・キーも押さず
  4秒、アプリが前にある間）だけ、先頭から動画にした方が軽くなるステップ（`MakingLogWriter.plan`：消せる
  タイル＋行−見込みの動画の大きさが最大になる数。見込みはその作品の区切りの1コマの平均、無ければ端末の
  エンコーダーに渡すビットレート〔0.1bit/画素・1Mbit/s以上〕）を1コマずつ描き（1920×1080〔縦は1080×1920〕に
  収め、拡大しない、偶数の辺。`MakingLog.frameSize`）、端末のH.264エンコーダーで120コマまでの区切り
  （`Making/segments/seg_NNNNNN.mp4`、8fps）にして、コマの数と最後のコマの絵を確かめてから、記録を「その時の
  全部のタイル〔キーフレーム。保存済みのタイルを指す〕＋後のステップ」に書き直す（`log.next/`に全部書いてから
  名前を替える。途中で落ちても古いか新しいかのどちらかで、記録に無い区切りは次に読むとき消す）。線画のように
  記録の方が軽いときは動画にしない。作れない・確かめに通らない端末では記録をそのまま残す（その起動では
  もう試さない）。止まる上限は端末の容量を守るための2GB（絵の記録・記録・動画の合計）だけ。絵は再生・
  書き出しのときに`lib/engine/making_player.dart`の`MakingPlayer`が作る（以前の版の絵の記録`Making/making_*.jpg`
  →動画の区切り〔`FfmpegVideoFrameDecoder`で8コマずつ読み、次を先に読む〕→記録のステップ〔キーフレームから、
  前のコマと違うタイルだけ読んで展開〕。紙は作品の背景色、透明なら白）。書き出し（`MakingExport.export(frames:)`）は
  メイキングの大きさ（区切りの大きさ）で、MP4は区切りをエンコードし直さずにFFmpegのconcat（`-c copy`）でつなぎ、
  残りの記録とエンドマークだけを240コマずつエンコードする。WebM・AVI・GIFは区切りのコマをFFmpegで読む。
  メイキングの画面（再生・書き出し）が開いている間は記録を入れ替えない（`MakingPlayer.isOpen`）。履歴の削除は
  動画にしている途中なら止めてから消す（`MakingRecorder.forget`→`MakingCompactor.cancel`）。動画のツールは
  `MakingVideoTools.instance`（端末：`HardwareVideoEncoder`とFFmpegKit）で、testはシステムのffmpegで代える
  （`test/helpers/system_video_tools.dart`、`test/making_compaction_test.dart`）。**レイヤーのタイルを丸ごと捨てる・付け
  替える処理を足したら、メイキングにも消えたと伝えること**（`_markMakingRemoved`。`removeLayer`・
  `removeSceneTiles`・`renameKey`・`importAll`が実例）。記録を切っても前の記録は消えず、入れ直すと続きに
  足す。作品詳細では記録の入切を編集の操作より下の「メイキング」の欄に置き、その下に「メイキング再生」
  （`/making/:id?play=1`、開いたらすぐ再生。記録を切っている間は薄く押せない）。メイキングの画面の書き出し
  ボタンは「メイキングを書き出す」。キャンバスの設定/編集メニューの「自動化と入力」にも同じ入切のスイッチ。
  **メイキングの長さは操作の数で決まる（1回の操作が1コマ、1秒8コマ）。書き出しのときだけ、それより短い長さを選べる**
  （所有者の判断、2026-11-28「基本は今の仕様のままで、メイキング書き出し時にだけ現在よりも短い長さに限って動画の長さを
  選べるようにしましょう。長くはできません」、2026-11-28「メイキングの書き出しの長さはスライダーと数値入力できるように
  してもいいかもしれませんね。もちろん時間伸ばせないという制限付きはそのままで」）：書き出しの画面の「動画の長さ」
  （`makingExportLength`、`LabeledSlider`）は1秒（`MakingExport.shortestSeconds`）から元の長さ（`lengthLimitSeconds`＝
  記録の枚数÷8、切り捨て）までを1秒ごとに選び、右端は「元の長さ（00:16）」で元のまま書き出す。値を押すと秒で打て、
  元の長さより長い数は範囲の文を出して受け付けない（`exportedCount`も上限以上は元の枚数）。目盛りは120秒以下の間だけ。
  GIFはもともと約50コマに間引くので出さず、元の長さが1秒以下でも出さない。**スライダーの下に倍速の選択肢**
  （等倍・2倍速・4倍速・8倍速・16倍速・32倍速を1つ選ぶChoiceChip。所有者の判断、2026-12-01「倍速の選択肢＋スライダー」）：
  倍速は秒ではなく記録の枚数をその分の1にする（`MakingExport.exportedCount(speedTimes:)`・`speedFrames`。秒で丸めると
  44枚の4倍速が1秒＝約5.5倍速になり名前と合わなかった）。1秒（8枚）に満たない・元より短くならない倍速は出さない。選ぶと
  スライダーはいちばん近い秒へ動き、値は「00:04（約4倍速）」、スライダーで選んだ長さは元と比べた速さを小数1桁で添える
  （`makingExportLengthWithSpeed`）。選ぶと`MakingFrameSelection.evenly`が
  最初と最後のコマを含めて均等にコマを選び、
  1秒8コマのまま書き出す（1コマを長く見せて伸ばすことはしない）。動画の区切りはそのまま写せないので選んだコマを
  エンコードし直し、区切りから選ぶコマは`MakingPlayer.writePickedFrames`がFFmpegの`select`で区切りごとにまとめて読む。
  再生は今までどおり全部のコマ。エンドマーク・GIFの隅のロゴの決まりは変えない。
  `test/making_recorder_test.dart`・`test/making_controls_test.dart`・`test/making_compaction_test.dart`・`test/making_export_end_card_test.dart`が見張る。
- **数と単位をコードでつなげない（ARBのICU pluralにする）**：特典交換の期間は
  `'${amount}$unit'`でつないでいて、英語「1hours」・スペイン語「1horas」・
  フランス語「1heures」と出ていた。`rewardDurationHours`等（`{count, plural,
  one{…} other{…}}`）と`lib/utils/coin_duration_label.dart`を通す。フランス語は
  0と1が単数なので、`n == 1`を自分で書かずCLDRの決まりに任せる。日本語の
  期間は「2日間」（「2日」は日付に読める）。報酬・ミッション・作品広場の
  `lib/l10n/*_labels.dart`はARBへ移してあり（classは受け渡しだけ）、
  `font_coverage_test`はlib配下の手書きの文字列も見る。画面の文は新しく
  手書きの表へ足さずARBへ足すこと。数＋単位を行の途中で折りたくない所は
  `KeepTogetherText`（`lib/widgets/keep_together_text.dart`）：かたまりの
  字の間へ語結合子を入れるだけで、普通の`Text`と同じ1段落として折り返す
  （`WidgetSpan`にすると閉じ括弧・読点だけが次の行へ落ちた）。
  どのかたまりをつなぐかは**欄の幅を受け取ってから**決める（自前の描画の部品、
  2026-11-15、DISC130）：全部つないで1行に入る欄はそのまま、入らない欄では
  2行にまたがったかたまり（1行より広い語）をつながず普通の`Text`と同じに
  折る（無理につなぐと字の途中で折れた）。閉じ括弧・読点が行の頭に来るときは
  前の1字と一緒に次の行へ送る（U+200B）。かたまりは字（書記素）の境目まで
  広げる。数の前の記号（通貨・＋・−・±・№・\）は後ろの数と離さない。
  ファイルの大きさは`fileSizeLabel`（`lib/utils/file_size_label.dart`、
  言語の書き方：en「1.4 KB」・fr「1,4 Ko」、改行しない空白）を使うこと。
  描き直しの回数は`KeepTogetherText.debugLayoutCount`で見張る
  （`keep_together_text_relayout_cost_test`）。部品の外で同じ折り方の幅を
  測るときは`joinedSpan`（描く部品が全部つないで並べる文）と`keptParts`
  （描く部品が「欄の1行に入らなければつながない」と決める範囲）を使う。
- **2026-11-06の統合merge（eb92cc3c）が、監査済みの修正を画面ごと落としている
  （DISC074）**：mergeはホーム・作品一覧・引き出し・プロジェクト詳細・キャンバス・
  タイムライン・設定等15ファイルをdev_branch側の版で丸ごと採り、サービス・部品・
  ARBキー・testは残したため、呼び出す画面だけが消えた（落ちているtestの多くは
  これが原因）。棚卸しは`docs/work-audit/MERGE_LOSS_EB92CC3C_20261110.md`。
  2026-11-10〜13に戻したもの：起動時の端末の言語（DISC001）、ホームの検索・
  戻る・ショートカット・Escで選択を終える（A003）、切り取り/コピー/貼り付けの
  知らせ・`NameEntryDialog`での名前の変更（A005）、プロジェクト詳細（A009）、
  キャンバス（A010・A012・A011のスマホ表示）、タイムラインの「保存して戻る」、
  フォルダを中身ごとゴミ箱へ（A006。所有者の判断2で、フォルダのメニューの
  「削除」も中身ごとゴミ箱へ移すことに決まった。2026-11-13に実装：フォルダの
  メニューの項目は「ゴミ箱へ移動」で、選んで移すときと同じ確認・「元に戻す」）、
  並び順の保存・`name_collation`・表示サイズの列数・検索・空の表示（A004、
  2026-11-13）。
  残りも決着した（全面監査の締め、2026-11-24）：ホームの一覧の末尾の余白は
  `_fabClearance`ではなく浮かぶボタンの並び（`_floatingActionsKey`）から測る
  `_floatingActionsClearance`、PCのドックの幅は`DesktopDockColumnFit`（下限200px）、
  PCの作業画面は所有者の判断（2026-11-20、`a9a9450a`、DISC066：メニューバーは
  出さず、表示の操作は上部バーとショートカット〔全体表示はCtrl+0〕）、案Aの文字色は
  所有者の判断（2026-11-23「全部に案Aの色を効かせる」）で全画面。
- **この実行環境の癖（2026-11-10）**：CIが固定しているFlutterは3.47.2
  （`.github/workflows`）。整形は`/opt/flutter-3.47.2/bin/dart format`のように
  その版のdartで行う（ビルド・テストは3.47.7でも結果は同じだった）。実画面の
  操作には`xdg-user-dirs`も要る（無いと保存先を取れず「プロジェクトを保存
  できませんでした」になる）。キー入力は`xdotool windowfocus`してから送る
  （`--window`指定だと届かない）。Xvfbでは操作の直後の画面がまだ古いことが
  あるので、1秒ほど待って撮る。**dev_branchへは他のセッションも頻繁にpush
  する**ので、pushの直前に`git fetch`→`git rebase origin/dev_branch`
  （forceは使わない）。監査の途中の成果がDriveのZIPにあるときは、復元は
  サブエージェントに任せると本体の文脈を使わずに済む。
  `test/flutter_test_config.dart`は2026-11-11に戻した（全テストを日本語の
  端末として動かす）。**他のセッションが同じ画面を作り直している最中は、
  検証を重ねて抱え込まず、済んだ単位ごとに小さくpushする**（第2陣のホーム分は
  レビューを重ねる間にdev_branchが140commit進み、移し直しになった）。
- **一覧の行（`ListTile`）の先頭のアイコンへ差し色を直接渡さない**：選んだ行は
  テーマの`selectedColor`（選択色の上の文字色）で描かれる。
  `isSelected ? AccentTextTheme.of(context) : null`と書くと、選択色と差し色が
  同じテーマ（既定）で選んだ行のアイコンが見えなくなった（ブラシ・トーン・
  スタンプの一覧）。色は渡さず`ListTile`に任せる。
- **ペンは選んだ色の不透明度を線に掛け、透明色のペンは消しゴム**：以前は色の
  不透明度を無視し、透明色を選ぶと隠れた色を不透明に塗った。消しゴムかどうかは
  `CanvasArea._erasing`（消しゴムのツール、または透明色のペン）で、線の始めと
  画面の更新で同じ決まりを使う（片方だけ`widget.isEraser`に戻すと線の途中で
  消しゴムでなくなる）。マウスの筆圧は`InputHandler`で常に1.0（Linuxの
  デスクトップは0を渡し、筆圧で太さが変わるブラシが2割の太さになった）。
  `test/eraser_transparent_colour_test.dart`・`input_handler_pressure_test.dart`。
- **作品の絵（タイル）は、その作品を初めて使うときに読む（DISC612、2026-11-24）**：
  起動のとき（`_loadProjectsFromDisk`）は`NiaproSerializer.listWorkFile`（下の段落）で
  作品の情報とシーンだけを読み、絵はファイルに残す（`_tilesLeftInFile`）。以前は全部の
  作品の絵を画素のままメモリへ読んでいて、1920×1080の作品は1コマ1レイヤーで最大約8MB、
  長い作品が数本ある端末では起動の途中でメモリが尽きうった。`ProjectService`の中で
  タイルを読むときは`_tileManagers[id]`ではなく`_tilesOf(id)`（外からは
  `tileManagerOf`）を通すこと（読んでいない作品は空の`TileManager`なので、コマの挿入・
  削除・保存が空の絵で動く）。開いていない作品を保存し直すとき（名前の変更・ゴミ箱へ
  移す前）は`save(keepStoredTiles: true)`でファイルの絵をそのまま残す。開いたときに絵を
  読めなかった作品（`tilesUnreadable`）は保存・自動保存をしない（空の絵でファイルや
  良い自動保存を上書きしない）。`test/project_tiles_on_open_test.dart`が見張る。
- **起動の一覧づくりは作品ファイルの目次と作品・シーンだけを読み、絵（タイル）が申告どおりに展開できるかは一覧を
  出した後に確かめる（2026-11-28）**：以前は一覧づくりで全部の作品の全部のタイルを展開して大きさを確かめていて
  （`ArchiveSecurity.decodeZip`）、200作品・タイル1万6千枚（96.8MB）で`ProjectService.init()`が約2.5秒（JIT。
  AOTで確かめだけ約1.8秒）起動を待たせた（今は約80ms）。今は`NiaproSerializer.listWorkFile`が`ArchiveSecurity.decodeZipFileEntries`で、終わりの記録・中央
  ディレクトリと、一覧に要る項目（manifest・`Scene/*/frames.json`・Materials・Fonts）だけを読む（約60ms、読むのは
  ファイルの約2%）。タイルの項目は名前・暗号化・リンク・申告の大きさ・圧縮の方式を目次で確かめるだけで、中身も
  項目の前の見出しも読まない。読めない形（終わりの記録が末尾の64KBに無い・目次がファイルの外など）は今までどおり
  ファイル全体を`decodeZip`で読む。タイルの確かめ（`NiaproSerializer.checkListedTiles`＝ファイル全体の
  `decodeZip`）は、最初の画面を描いた後に裏のisolateで1作品ずつ（`checkListedTilesInBackground`、
  `app_bootstrap.dart`）。作品のタイルを使う前にもその作品を確かめる：`_tilesOf`（タイルを読むことが確かめ）と
  `_queueProjectSave`に並ぶ処理（名前の変更・お気に入り・フォルダ・ゴミ箱へ移す・戻す・完全削除。完全削除も待つのは、
  確かめが戻した作品のファイルの作り直しが、消した後に書き戻さないため）。開く画面（詳細・キャンバス・タイムライン）は`initState`の最初に`readTilesNow`を呼び、
  画面が作品を読む前に確かめる。**作品のファイルを読む・写す処理を足すときは、`_tilesOf`か`_queueProjectSave`を
  通すこと**（通さないと、確かめていないファイルの壊れたタイルをそのまま写す・読めずに失敗する）。絵だけが壊れて
  いた作品は、一覧に出したときのままのファイル（大きさと更新日時が同じ、`UncheckedWorkFile.sameAs`）なら、起動時に
  見つけたときと同じく最新の読める自動保存から戻し（`_restoreDamagedListedWork`：作品は自動保存の作品と時刻、
  ファイルは作り直す、開いた画面が`takeAutosaveRecovery`でダイアログを出す）、一覧に出した後に変えた名前・フォルダ・
  タグなどは残す（`carryEditsSinceListing`）。読める自動保存が無ければ、起動時と同じく一覧から外して
  `projectsLoadFailed`（ファイルはそのまま。再試行ではそのファイルを全体で読む、`_damagedWhenChecked`）。一覧に
  出した後にアプリの外でファイルが変わった作品は、開いたときに今までどおり読めない作品（`tilesUnreadable`）。
  受け取ったファイル（.niashare・.niatra・カード）は今までどおり`decodeZip`で全部を確かめる。全データの削除
  （`settleWrites`）は確かめを止め、走っている確かめと作り直しを待つ。`isolate`の`Future`を
  `whenComplete(() => map.remove(key))`のように消す書き方をしないこと（消した値＝その`Future`自身を待って止まる）。
  見張りは`test/startup_deferred_tile_check_test.dart`（ファイルを400通り壊して、一覧づくりが全体の読みより厳しく
  ならないこと・全体の読みが断るものは確かめが見つけること、開く前・後・ゴミ箱から戻す・名前を変えた後・自動保存の
  無いとき・爆弾の大きさ・ダイアログ）。
  あわせて、自分の作品のファイルの項目（`ArchiveLimits.ownWork`は大きさの上限なし）は、端末のzlibで申告どおりに
  展開できないとき、Dartの展開器でも申告の大きさ＋1バイトで数えるのをやめる（`_PastLimit`。壊れた流れが終わりなく
  1バイトずつ展開し続け、起動・作品を開くのが止まった。上のtestの壊し方で見つけた）。受け取ったファイルの数え方・
  断る文は変えていない。
- **アプリが自分で書いた作品のファイルは`ArchiveLimits.ownWork`で読む（2026-11-27、B30）**：
  `ArchiveSecurity`の既定（`ArchiveLimits.received`：128 MiB・展開後256 MiB・20000項目）は外から受け取る
  .niashare・.niatra・カードのためのもの。作品・自動保存・手動の保存にこれを当てると、大きな作品（1080×1080で
  約40コマ）は保存できるのに起動し直すと一覧から消えた。作品のファイルを読む所を足すときは
  `limits: ArchiveLimits.ownWork`を渡し、受け取ったファイルには渡さないこと（`large_work_reopen_test`。
  作品との比べ〔`workFileContentSignature`〕も同じで、受け取る上限で読むと大きな作品はいつも「違う」に
  なり、何も変えていなくても自動保存を書いて前の自動保存を押し出した）。**受け取った作品**（.niashare・
  .niatraとその中の作品）は`ArchiveLimits.receivedWork`：取り込むと作品を丸ごとメモリに持つので、展開後の
  上限をこの端末のメモリの4分の1（`/proc/meminfo`の`MemTotal`、256 MiB〜4 GiB、読めなければ256 MiB。
  `ArchiveSecurity.receivedWorkBudget`）にしてある。固定の上限より狭くはならず、断る文も同じ。爆弾は
  それを超えて断られる（`large_work_storage_test`）。**ほかのアプリの共有・ファイラーから開く.niashareも同じ
  上限**（`maxShareIntentBytes()`＝`ArchiveLimits.receivedWork.compressedBytes`、2026-11-28。以前は128 MBで、
  ファイルを丸ごとメモリに読んでKotlin・チャンネル・Dartで何重にも持っていた）：Android側
  （`SharedFileIntake.kt`、MainActivityの`copyUri`）がcontent://のファイルをアプリのキャッシュの
  `shared_intake/`へ256KBずつ写し、Dartはその写しから作品を読む（バイト列をチャンネルで渡さない）。
  大きさが分かれば読む前に、分からなければ写しながら上限で断る。空き容量はファイルの2倍（写しと取り込んだ
  作品）＋32MBが要り、足りなければ足りない量を知らせる（`homeSharedFileNoSpace`）。上限の文
  （`homeSharedFileTooLarge`）はこの端末の上限を出す。写しは読み終えたら消し、落ちて残った写しは次の
  起動で消す（`ShareIntentService.init`）。全データの削除はキャッシュごと消す（`share_intent_intake_test`・
  `home_share_intent_feedback_test`）。.niatraは設定の引き継ぎのファイル選択から読む（共有のメニューからは
  開かない）。
- **作品の保存と自動保存は、変わった印の付いたタイルだけを圧縮し、ほかは前の保存から圧縮されたまま写す
  （実際に使ってみて発見、2026-11-27）**：以前の自動保存（描くのを止めて5秒後）は画面の処理と同じ所で
  「前回の自動保存を全部展開して比べる→全部のタイルを圧縮し直す」をしていて、描き込んだタイル200枚で約4秒
  画面が止まり、止まっている間のペンの点が落ちた（Linuxでは円の後半が直線になった）。今は、作品ファイルの
  保存（`_writeArchiveDiff`）は印（`TileManager`の`_dirtyTiles`）の無いタイルを前のファイルの項目のまま写し
  （`_storedAsIs`）、自動保存（`saveAutosaveFrom`）はこの起動で前に書いた自動保存（印は`_autosaveDirtyTiles`）か
  作品ファイル（印は`_dirtyTiles`）から同じように写す。作品を開いたとき（`_tilesOf`）は作品ファイルのタイルを
  `importStoredTiles`（`importAll(asStoredInWorkFile: true)`と同じ扱い）で読み、印を付けない。**タイルの画素を書き換える処理は必ず
  `getOrCreateTile`・`invalidateTile`/`markDirty`・`replaceLayerPixels`等の印を付ける入口を通すこと**
  （`getTile`で受け取ったバッファを直に書き換えて印を付けないと、その変更は保存されない。共有している
  タイルでは別のコマの絵まで変わるので、書き換えは`getOrCreateTile`のバッファに行う。下の段落）。明示的に呼ぶ
  `AutosaveService.save`（`skipUnchanged: false`）は今までどおり全部のタイルを書く。見張りは
  `test/autosave_incremental_test.dart`（元のファイルの1タイルを無圧縮にしておき、保存後も無圧縮のまま
  残る＝写したことを確かめる）。
- **作品を開くとき、同じ画素のタイルは1回だけ展開して1つのバッファで持つ（2026-11-27）**：コマ・シーンを
  複製して一部を描き直す作品は同じタイルを何百枚も持つ（1080×1080・12コマでコマを複製して2割を描き直した
  作品はタイル556枚のうち453枚）。`_tilesOf`の`NiaproSerializer.loadTilesSync`は、CRC-32と保存された
  バイト列が前の項目と同じ項目は展開せずにそのバッファを使い、CRC-32だけが同じ項目は展開して画素を比べて
  から使う（`shareIdenticalTiles`）。`importAll(asStoredInWorkFile: true)`・`importStoredTiles`は2つ以上の
  キーにあるタイルを共有（Copy-on-Write、`StoredTile._shared`。以前の`_sharedTiles`）にし、`getOrCreateTile`が
  書く前に写す。`ArchiveSecurity.decodeZip`の大きさの
  確かめも、申告どおりに展開できた圧縮のバイト列と同じ項目は展開しない（一覧に出した後の確かめも速くなる）。
  開いたときのタイルのメモリは139→26MiB、読む時間は690→140ms（JIT）。**`getTile`のバッファに書き込まない
  こと**：アサーションの入ったビルド（デバッグ・test）では共有しているタイルは読み取り専用のビューで返り、
  書き込むと`UnsupportedError`になる（リリースでは黙ってほかのコマの絵が変わる）。共有のバッファを返す
  読み込みは`loadTilesSync`と`loadStoredTilesSync`（`_tilesOf`が使う、下の段落）と、`storeTiles: true`の読み込み
  （自動保存・手動の保存・受け取った作品。下の段落の（6）。作品へ入れるときにどのタイルも共有にする）。
  `test/work_open_shared_tiles_test.dart`が、描く・取り消す・コマの複製と削除・保存・自動保存・書き出し・
  .niashareの結果が1枚ずつ持ったとき（`NiaproSerializer.debugShareIdenticalTiles = false`）と1バイトも
  変わらないことを見張る。
- **大きな作品は、しばらく使っていないタイルを圧縮したまま持ち、使うときに展開する（2026-11-28）**：
  `TileManager`のタイルは`StoredTile`（展開した画素、または生のDEFLATEの圧縮だけ）で持つ。展開して持つ
  枚数は全部の`TileManager`を合わせて`TileManager.expandedTileBudget()`（`/proc/meminfo`の`MemTotal`の8分の1、
  256MiB〜2GiB分。4GBの端末で約1800枚、16GBで8192枚。testでは`debugExpandedTileBudget`）までで、越えると
  マイクロタスクの`_trim`が、長く使っていないタイルから予算の9割まで圧縮して持つ（前に圧縮した・作品ファイルの
  圧縮が残っているタイルは画素を捨てるだけ）。**取り消しを記録している（描いている）レイヤーのタイルは圧縮しない**
  （線は点の間もタイルのバッファを持つ：`_PixelLog`・`_paintedPixels`）。同じ処理の中で読んだバッファを
  捨てないよう、圧縮はその処理が終わった後（マイクロタスク）だけ。作品を開くとき（`_tilesOf`）は
  `NiaproSerializer.loadStoredTilesSync`→`importStoredTiles`で、予算に入る分だけ展開して持ち、残りは作品
  ファイルの項目の圧縮のバイト列を写して持つ（直す・同じ画素を見つけるための展開は今までどおり、1枚の
  使い回しのバッファで）。**予算に収まる作品（ほとんどの作品）は何も圧縮しない**（読み込み・描く・合成は
  今までと同じ道）。決まり：（1）タイルの画素は`_pixelsOf`（展開して持つ。描く・合成・`getTile`）か
  `_peek`（その場で展開するだけ。`exportAll`・`layerTiles`・保存・比べ）で読む。`exportAll()`・`layerTiles()`の
  値は、圧縮して持つタイルでは読むたびに別のバッファ（書き込まないこと）。（2）画素を書く入口
  （`getOrCreateTile`・`markDirty`/`invalidateTile`・`restoreRecordedCells`）は残っている圧縮のバイト列を捨てる。
  `getTile`のバッファに書いて印を付けないと、圧縮し直すときにその変更が消える。（3）保存は`layerKeys`・
  `tileKeysOf`・`deflatedTile`で1枚ずつ書く（全部を展開しない。自分で圧縮したタイルは`TileManager.tileCodec`
  ＝保存と同じ段階6の端末のzlibなので、そのバイト列をそのまま書く。作品ファイルから写したバイト列は別の
  圧縮のことがあるので、書くときは展開して圧縮し直す）。（4）レイヤーの写し（`structuralSnapshot`・
  `protectHistoryTiles`・`restoreStructuralLayers`）は`StoredTile`を持つので、取り消しの履歴に残るタイルも
  圧縮される。（5）作品の複製は`importAllFrom`（圧縮のバイト列を分け合う。`importAll(exportAll())`にしない）。
  （6）自動保存・手動の保存からの復元・受け取った作品（.niashare・.niatraの中の作品）は
  `NiaproSerializer.load`/`loadFromBytes`の`storeTiles: true`（`loadAutosave`・`loadSaveTreeNode`・`loadShare`・
  `AutosaveService.latestReadableNow`・.niatraの`_loadProject`）で読む：`NiaproData.tileData`が`StoredTileData`
  （予算に入る分だけ展開して持ち、残りは項目の圧縮のまま、同じ画素は1つ）になり、`importAll`はそのタイルを写さずに
  共有（Copy-on-Write）で受け取る（2026-12-02。以前は全部を展開して読み、作品へ入れるときにさらに全部を写していて、
  1920×1080で2400枚の作品の自動保存・手動の保存を戻すと約1.7GB、受け取ると約1.3GBを一度に使った。今は約0.5GB）。
  作品へまだ入れていない`StoredTileData`のタイルも予算に数える（`_readData`。戻す間に作品自身のタイルも読むので、
  数えないと予算の2倍まで展開した）。**作品のファイル・保存を丸ごと読んで作品へ入れる処理を足すときも
  `storeTiles: true`で読むこと**。ゴミ箱から戻した作品は`load(withTiles: false)`で全部の項目を確かめるだけで、絵は
  一覧の作品と同じく開くまでファイルに残す（`_tilesLeftInFile`。以前は全部を展開して写した）。
  **`load(storeTiles: true)`（自動保存・手動の保存・.niashareの読み込み）は裏のisolateで読む**（2026-12-02。
  2400枚の保存で画面が約2秒止まっていた。今は止まるのは最長でも約0.2秒）：展開して持てる数は画面のisolateで
  `TileManager.expandedTileRoom()`から決めて渡し、読んだタイルは`TileManager.adoptReadTiles`で画面のisolateの数に
  入れる（読んだ順のまま一番新しく使ったものにする）。読む間に`AppErrorReporter`へ記録したエラーも画面のisolateの
  記録へ移す（`addRecorded`）。予算はisolateごとの数なので、裏で数えた分を移さないと予算を越えて展開する。
  同期の`loadFromBytes(storeTiles: true)`（`latestReadableNow`・.niatra）はそのまま。
  `test/work_restore_stored_tiles_test.dart`が、予算3枚と以前の読み方で、戻す・描く・取り消す・保存・自動保存・
  書き出し・.niashare・取り込み・ゴミ箱から戻すの結果が1バイトも変わらないこと、描いても読んだ保存が変わらない
  こと、作品へ入れる前の保存のタイルを数えることを見張る。大きな作品の、圧縮していたコマを初めて開く・
  書き出すときはタイルを展開する分だけ遅い（1920×1080の1コマ40枚で約10〜20ms、JIT）。予算を越えた分は
  作品ファイルの項目の圧縮を写してメモリに持つ（作品ファイルから読み直す作りにはしていない）。持つ量は作品ファイルの
  タイルの大きさを越えない（測った1枚：線画約3KB・ベタ塗り約0.3KB・粒の多い水彩約60KB。2400枚の線画の作品で
  7.5MB）。展開して持つ予算（256MiB〜2GiB）より1桁以上小さく、ファイルから読み直す作りは、保存のたびに
  作品ファイルが新しいファイルへ置き換わる（項目の位置が変わる）ので、前のファイルを開いたまま持つ（その分の
  ディスクを作品を閉じるまで使い、空きの少ない端末では次の保存が失敗しうる）か、保存のたびに新しいファイルの
  位置へつなぎ直す（取り消しの履歴にだけあるタイルは移せない）必要があり、描く・合成するたびの展開に読み込みの
  失敗が入る。軽くなる量に比べて危ないので採らなかった（2026-12-02）。
  `test/work_open_compressed_tiles_test.dart`が、予算3枚で開く・描く（ブラシの線も）・取り消す・コマの
  複製と削除・自動保存・保存・書き出し・.niashare・メイキング・作品の複製・開き直しの結果が全部を展開して
  持ったときと1バイトも変わらないことを、`test/engine/tile_compressed_budget_test.dart`が書いた画素が
  圧縮し直しても残る・描いているレイヤーは圧縮しない・共有のタイル・写しを見張る。
- **ZIPの項目の大きさを確かめる展開は端末のzlibで行う（2026-11-27）**：`ArchiveSecurity.decodeZip`は、
  作品を読むたび（作品を開くとき・一覧に出した後の確かめ・自動保存の比べ）に全部の項目を展開して申告の大きさと
  比べる。以前はpackage:archiveのDartの展開器（1バイトずつ書く`_LimitedOutputStream`）で数えていて、
  200作品・タイル約4GB分で起動に73秒（AOT）、タイル480枚の作品を開くのに2.3秒かかった。今は端末の
  zlib（`RawZLibFilter`。中身を読む`ZipFile.content`も同じzlib）で数え、申告どおりの大きさに展開できた
  項目だけそれを使い、できなかった項目は元のDartの展開器で調べ直す（拒む理由の文も元のまま。
  `debugDartInflateOnly`で両方を比べる`test/archive_security_native_inflate_test.dart`）。ZIPを読む処理を
  足すときもDartの展開器で全部を展開しないこと。新しい形式のタイルは展開したバイトをそのまま
  タイルにする（`_readTilePixels`の`onlyUse`。写すと開く間だけ絵の2倍のメモリを使った）。
  展開後の上限は、自分の作品ファイルには掛けない（下の`ArchiveLimits.ownWork`。2026-11-27に直した。
  それまでは描いたタイルが1024枚を超える作品が次の起動で一覧から消えた）。
  書く側も同じで、作品のファイル・自動保存のタイルの項目は`NiaproSerializer._tileEntry`が端末のzlib
  （`ZLibCodec(raw: true, level: 6)`、Dartの圧縮と同じ段階）で圧縮し、`crc32Of`（`lib/engine/fast_crc32.dart`、
  8バイトずつ読む）のチェックサムを付けて渡す（package:archiveは圧縮済みでチェックサムのある項目をそのまま
  書く。チェックサムを付けないと、書くときに展開して数え直す）。Dartの圧縮とチェックサムは1タイル約7msで、
  描いた後の自動保存・作品の保存が画面の処理を止めていた。展開した画素とチェックサムは前と同じで、
  ファイルのバイト列（圧縮の中身）だけが前の版と違う（`test/niapro_tile_entries_test.dart`）。
- **本文の代替フォント列にNoto Serif JPを入れない（2026-11-27）**：書体の代替列に名前がある書体は、
  その書式で最初に文を並べたときに全部読み込まれ、アプリを閉じるまでメモリに残る（Androidでは
  APKの中の圧縮を展開する）。白光明朝はNoto Serif JPと収録文字が同じなので、白光明朝が主の文
  （`bodyFontFallbackFor`）ではNoto Serif JPが描く字は無い。この列から外して起動のたびの13.6MBを
  読まないようにした（描いた画素が同じことは`test/font_fallback_memory_test.dart`）。本文の書式を受け
  継いで主フォントだけを別の書体にする文は`fallbackUnderOtherFamily`で元の列に戻す（エラー表示の
  monospaceが実例。ドロップダウン・一覧の行は見出しの列を受け継ぐので要らない）。
- **くらむぼん（`assets/fonts/Kuramubon.otf`）は字形のデータを詰め直した改変版（2026-11-28）**：見出しの
  書体なので起動のたびに読まれ、Androidでは`AAsset_getBuffer`がAPKの中の圧縮を展開してファイル全部を
  メモリに置き、アプリを閉じるまで残す。配布されている版（Version 1.02、15.6MB）はCFFの字形にサブルーチンが
  無いので、`tool/build_kuramubon_font.py`（`pip install fonttools cffsubr freetype-py`。cffsubrに同梱のAFDKOの
  txがサブルーチンを付ける）で11.1MBにした（APKの中の圧縮後は7.63→8.01MB）。輪郭の点・字の幅・ほかの表は
  元のまま（スクリプトが表のバイト・全部の字形の輪郭・FreeTypeで読んだ点を確かめ、
  `tool/compare_kuramubon_render_test.dart`がエンジンで描いた画素と行の大きさを元の版と突き合わせる。元の版は
  `git show 367d8b07:assets/fonts/Kuramubon.otf`）。TrueType（glyf）へ変えると16.0MBで軽くならず、輪郭を
  2次曲線へ近似するので描く画素も変わる。**くらむぼんを入れ替えるときは、このスクリプトを通してから置くこと**
  （`font_fallback_memory_test`が12MB未満を見張る）。改変版であることと作り方は`FONT_LICENSES.txt`に書いてある
  （予約フォント名は無いので名前は元のまま）。
- **くらむぼんの文が2行以上に折れるときの行の高さは1.4倍（`font_fallback.dart`の`kHeadingLineHeight`、
  2026-12-06）**：くらむぼんの1行の高さ（ascender 880・descender 120）は文字の大きさちょうどなのに、アクセントの
  付いた字は上に0.92（è）〜1.11（Ó）、下に伸びる字は0.26（g）〜0.28（ç）まで出る。行の高さの無い書式では行と
  行が文字の大きさで並び、仏語の「Changer / l’arrière-plan」の è が上の行の g に重なった（キャンバスの設定/編集
  メニューの題など）。`ListTile`・`AlertDialog`はテーマの題の書式で`DefaultTextStyle`を置き換える（画面の字の
  大きさ・行の高さを足さない）ので、テーマの`listTileTheme.titleTextStyle`に行の高さを入れてある。テーマの
  display・headline・titleLarge（Material 3の行の高さ1.12〜1.33）も1.4、titleMedium（1.5）・titleSmall（1.43）は
  そのまま。`SheetRow`の名前・`GroupedSheet`のまとまりの名前・詳細表示の名前（`kWrappedNameLineHeight`）・
  ボタンのラベル・書き出しの形式の名前・プレミアムの案内の題も同じ値。**くらむぼんの文に1.4より小さい行の
  高さを渡さない・行の高さを指定しない書式をテーマの部品の題に置かないこと**。`test/helpers/heading_line_room.dart`の
  `headingInkCollisions`が、画面のくらむぼんの文の上下の行の字が字形の上端・下端（元の書体から測った表）で
  重なる所を探す（`test/heading_line_room_test.dart`が仏・西・英・日の320px文字2倍などで主な画面とキャンバスの
  設定/編集メニューを巡る。全ルートの24幅の`all_routes_cell_matrix_test`にも入れてある）。
- **作品・フォルダの名前は日本語の語の途中で折り返さない（2026-12-06）**：ホームのカードの名前が
  「ボールのバウン / ド」と折れた。日本語の名前（日本語の表示か、かなを含む名前。`line_break.dart`の
  `isJapaneseName`）は`keepJapaneseWordsWhere`で、行に入る語（`japaneseWordParts`）をつなぎ、入らない語は
  語の中の折ってよい所（`japaneseWordPieces`）でつなぐ。入るかは、つないだ後に折れなくなる字の続き全体で測る
  （行頭の禁則の語結合子ですでにつないだ字と合わさって1行より長い続きになると、行の途中の思わぬ所で折れた）。
  英数字だけの語と、1行に入る名前はつながない（`Text`のまま）。カードの名前（`collectionTileCaption`の
  `_keepJapaneseWordsWithin`）は2行に入る長さまで出す決まり（所有者の判断、2026-11-11）なので、語をつなぐと
  2行に入らない名前は語の中の折ってよい所だけで、それでも入らなければ今までどおり字の間で折る（出す字を
  減らさない）。詳細表示の行の名前は`KoreanWordsText`の`keepJapaneseLineStarts`で同じくつなぐ
  （`test/collection_tile_japanese_words_test.dart`）。中国語の表示の漢字だけの名前はつながない。
- **トーンのタイルは模様の間隔で割り切れる大きさ（所有者の依頼、2026-11-25「ストッキング以外もテクスチャ系やトーンは
  つなぎ目がきれいにループするように」）**：トーンは1枚のタイルを縦横に繰り返して貼る。64pxのタイルに間隔6pxの
  ライン・7pxのクロスハッチ・3〜10pxの網目を並べると、継ぎ目だけ間隔が狭くなって64pxごとに筋が出た（タイツは
  さらに網目の片方の斜線を`abs`で対角線に折り返していた）。タイルの大きさは`toneTileSize(tone)`
  （`procedural_texture.dart`：組み込みの画像は`builtInToneTileSizes`〔66〜128px〕、名前から作る模様は
  `toneTileSizeForPattern`＝64以上で間隔の倍数、利用者の画像は64）。トーンを貼る所は`const toneSize = 64`と
  書かず、この値を`ensureToneTextureLoaded`・`generateBuiltInToneTexture`・描く処理の幅に渡すこと（`size`を
  省けばこの値）。模様を足す・間隔を変えるときは`_tonePatternFor`の`period`も変え、`assets/tones`の画像を
  同じ大きさで作り直す（`test/tone_seamless_tiling_test.dart`が全組み込みのトーンの継ぎ目と、画像と名前から
  作る模様が同じことを見張る。以前は20デニールの画像だけが手でぼかした別の模様で、この見張りから外して
  いた。2026-11-28に糸の縁をなめらかに描く模様にしてからは、20デニールも名前から作る）。
  組み込みのトーン・スタンプの画像は手で描かず、`flutter test tool/build_builtin_tone_images_test.dart`・
  `tool/build_builtin_stamp_images_test.dart`で模様・形から作る（違う画像だけ書き直す）。**組み込みのスタンプを
  足したら`builtInStampShapes`（`procedural_texture.dart`）にも足すこと**：大きく描くときは画像を読まず形から
  描き直すので、足さないと128pxの画像を引き伸ばした段が出る（`stamp_filtered_sampling_test`が見張る）。
  組み込みの日本語の名前（保存する名前）の字も中国語の本文のサブセットフォントに要る（`font_coverage_test`。
  2026-11-27は七・宝・鱗・千・鳥・汗・怒・雪・桜・ギが無く、「輪つなぎ」「しずく」などで付けた）。
- **ストッキング・タイツは同じ網目の間隔で、デニールが上がるほど糸だけが太い（所有者の依頼、2026-11-28
  「タイツってデニール数が上がるほど濃く黒く見えるはずなのですが現状そうでもありませんよね？」「デニールが
  上がるほど網目の間隔広げてたんですか？逆じゃないですか？」）**：デニールは糸の太さで、編み目の間隔は
  編み機で決まる。網目の間隔は`_hosieryMeshPitch`（4px。所有者の判断、2026-12-01「タイツは2枚目の画像のほうだと
  きれいにテクスチャがループせず継ぎ目が見えてしまっているので１枚目のままでいいです」で6px案は採らない。
  タイルの64pxを割り切れない間隔にすると継ぎ目が出る）で全部同じ、糸は画素の中の覆う割合で描く小数の
  太さで、インクの割合が`_hosieryInkShare`（10・20・30・40・60・80デニールで15・25・38・50・72・85%）に
  なる太さを二分法で求める（`procedural_texture.dart`の`_fillHosieryMeshPattern`。縦横に点を並べて数えると
  45度の糸と点の並びがそろって割合が段になるので、縦の向きは糸の区間を正確に測る）。以前は間隔を3〜10pxへ
  広げて糸は1〜3pxの整数で、インクは56・44・36・56・44・51%と上下し、10デニールがいちばん濃かった。
  80デニールはどの画素にも少し糸がかかる（全面ベタではない）ので、「全面ベタ」を見張るtestは全部の画素が
  255かで見る。**名前は日本の呼び方で30デニール未満がストッキング、30以上がタイツ**（所有者の判断、
  2026-11-28「日本では30デニール未満をストッキング、30以上をタイツと呼ぶ→これ採用して翻訳版ではここの基準も
  それそれの国に合わせてほしいで」。保存した名前の「ストッキング 30デニール」は`ToneService`の
  `_formerBuiltInNames`で直す）。ほかの言語は`creative_preset_labels.dart`の`_hosieryNames`が国の呼び方と
  境目で出す（en：Pantyhose／Tights 40〜、es：Medias／Medias opacas 40〜、fr：Collant voile／semi-opaque 25〜
  ／opaque 50〜、ko：스타킹／타이츠 50〜、zh：丝袜／打底袜 50〜、zh_Hant：絲襪／褲襪 30〜。出典はコメント）。
  `procedural_texture.dart`は保存した名前の「ストッキング」「タイツ」の両方を読む（前の版の複製の
  `patternName`のため）。見張りは`builtin_presets_test`・`hosiery_tone_names_test`。
- **網点の濃さは名前の割合（所有者の判断、2026-11-28「網点の濃さは名前の通りにして」）**：`_dotRadiusFor`は
  セルの中心の円とセルが重なる面積が名前の割合になる半径（二分法）。約78.5%を超えると円はセルの縁で切れ、
  隣の点とつながって白い穴が残る。以前は以前の2値の点と同じインクにしていて、50%は約35%、90%は約58%
  だった（`builtin_presets_test`・`tone_antialiased_patterns_test`が±1ポイントで見張る）。
- **`TileManager`のタイル画像のキャッシュは複製（clone）を返す**：本体を
  返すと、受け取ってから描くまで（awaitの続き）の間に同時に走る別の合成が
  追い出して破棄し、破棄済みの画像を描いた（小さいキャンバスで油彩風の
  ストローク中に実際に起きた）。受け取った側が描いた後にdisposeする。
  覚える枚数の既定は、少なくともレイヤー1枚の全部のタイル＋8枚（7680×4320の510枚まで）。128枚で
  頭打ちだった頃は、3840×2160（135枚）のレイヤーが合成のたびに古い順に追い出し合い、ペンを動かす
  たびに全部のタイルをデコードし直していた（`test/engine/tile_image_cache_test.dart`が
  `debugTileImageDecodes`で見張る）。タイルを画像にするときは`ImmutableBuffer`・`ImageDescriptor`も
  すぐdisposeする（dart:uiの`decodeImageFromPixels`と同じ。ガベージコレクションまで1枚256KBの写しが残った）。
- **合成画像（`LayerCompositor.composite`）には背景が入っていない**：
  レイヤーだけを重ねた透明な画像なので、プレビュー・サムネイルにそのまま
  出すと、透明な所に**パネルの色**が透けて見え、キャンバスと見え方が
  食い違う（フレーム一覧がテーマ色、タイムラインのプレビューがテーマの
  文字色になっていて、黒やベージュの背景が反映されていなかった）。
  背景を描き込むのはキャンバス（`_paintBackground`）と書き出し
  （`ExportEngine.renderFrame`）だけ。プレビューを新しく作るときは
  `lib/widgets/frame_preview_background.dart`の`FramePreviewBackground`で
  **プロジェクトごとの背景色**（`Project.backgroundColor`、作成時・編集時に
  選ぶもの）を絵の矩形の後ろへ敷くこと（透明なら市松模様）。画像へ
  焼き込むと背景色の変更で作り直しが要るが、ウィジェットで敷けば
  ProjectServiceの通知だけで即座に追従する。
  **ただし合成モードは用紙（背景色）にも効く**：加算（発光）・スクリーン等の
  レイヤーは用紙を明るくする（プリズムの光が暗い色のまま見えていた）。
  `composite(paperColor:)`へ不透明な背景色を渡すと用紙を一番下に敷いてから
  合成する。キャンバス（背景表示中）と書き出しは常に渡し、プレビューは
  `LayerCompositor.paperForBlendModes(layers, 背景色)`（通常以外の合成モードの
  レイヤーがあるときだけ背景色、無ければnull＝従来どおりウィジェットで敷く）
  を渡して、背景色が変わったら作り直すこと。
  キャンバスは現在レイヤーより**上のレイヤーを`compositeToPicture`の
  Picture**で描く（画像にすると下の絵と合成されず、乗算レイヤーが
  下を暗くしなかった）。GPUに無い合成モード（減算・リニアライト等）は
  ライブ表示では`displayBlendMode`の近似、確定後は`blendOnto`の正確な
  CPU合成に差し替える（`test/canvas_blend_mode_display_test.dart`）。
- **アイコンの縁取りに`Icon`を8個重ねない**：`CanvasIconButton`は
  `Icon.shadows`（ぼかし半径0のShadow×8）で1ウィジェットにしてある。
  `Positioned`で重ねる方式に戻すと、1ボタン9ウィジェット×常時20個前後＝
  ツールバーだけで180個のRenderObjectになる。テスト側でも`find.byIcon`が
  1ボタンにつき9件ヒットして`findsOneWidget`が使えなくなる。
  同様に、`CustomPainter`で同じ字形を何度も描くときは`TextPainter`を
  1回だけ`layout()`して使い回すこと（`layout()`はテキストシェーピングを
  伴う重い処理。縁取りなら、1回`layout()`した`TextPainter`をオフセットだけ
  変えて8回`paint()`する）。
- **`TransformationController`にblanketなリスナーを張らない**：
  `addListener(() => setState(() {}))`にすると、パン・ピンチのたびに
  `CanvasArea`全体（build()は150行超）が再ビルドされる。変換値に依存するのは
  `Transform`以下だけなので`AnimatedBuilder`で囲うこと。あわせて
  `_transformController.value = ...`を`setState()`で包まないこと
  （コントローラ自身が通知するため、1フレームに2回ビルドが走る）。
- **`MediaQuery.of(context)`ではなく`sizeOf`/`paddingOf`/`orientationOf`**：
  前者はMediaQueryのあらゆる変化（キーボード開閉・文字サイズ変更等）で
  再ビルドを起こす。
- **画面全体を組み立て直す引き金を作らない（2026-11-27に測って直した3つ）**：
  （1）テーマ（`ThemeData`）は`ThemeService.themeDataFor`が色（`current`）と言語ごとに
  同じ物を返す。作り直した`ThemeData`は中身が同じでも等しくならず（拡張の比べは同じ物
  かどうか）、`MaterialApp`はテーマが変わるたびに約200msかけて移るので、`NiarimApp`を
  組み立て直すだけで全部の画面（下に残るホームも）を毎フレーム組み立て直していた
  （設定を1つ変えるたびに約4万の部品）。`NiarimApp`は設定を`select`で言語だけ読む。
  アプリの一番上でサービス全体を`watch`しないこと（`test/theme_data_reuse_test.dart`）。
  （2）キャンバス・タイムラインの下に残るホーム・作品詳細は、ルートで
  `HiddenRouteProjectGate`（`lib/widgets/hidden_route_project_gate.dart`）に包み、覆われて
  いる間（`TickerMode`が切れている間）は作品の変更を届けず、戻る動きの最初のフレームで
  1回だけ届ける（キャンバスで1回変えるごとに見えないホームを約2400の部品組み立て直して
  いた）。ダイアログの下は見えているので今までどおり届く。積んで開く画面で
  `ProjectService`を`watch`する画面を足したら同じく包むこと
  （`test/hidden_route_project_gate_test.dart`）。（3）スクロールで変わる小さな表示（ホーム・
  作品広場の「↑」）は`ValueNotifier`と`ValueListenableBuilder`で、画面の`setState`にしない
  （一番上から送り出すたびにホームは約2600、作品広場は約3700の部品を作り直していた。
  `test/scroll_to_top_rebuild_scope_test.dart`）。（4）キャンバスのツールバーは、設定（今のツール・色・
  サブツール・向き等）が前と同じなら前に作った`ToolbarWidget`をそのまま使う（`canvas_screen.dart`の
  `_buildToolbarWidget`・`ToolbarWidget.sameSettingsAs`。フレーム一覧を送ってコマが替わるたびに、
  ツールバーの中の約310の部品を毎回作り直していた）。**`ToolbarWidget`にコールバック以外の項目を足したら
  `sameSettingsAs`でも比べること**（比べないと古い表示が残る。`test/canvas_frame_scrub_rebuild_test.dart`が
  ソースを走査して見張る）。数は`debugOnRebuildDirtyWidget`で数える
  （`builtOnce`は`debugPrintRebuildDirtyWidgets`を入れないと常にfalse）。
- **キャンバス周りの実描画テストは`tester.runAsync`が要る（最重要）**：
  `flutter_test`は既定でFakeAsync（偽装時間）の下で走るため、次のような
  **本物の非同期処理は`tester.pump(Duration)`を何回回しても完了しない**。
  - `picture.toImage()` / `compositeLayerToImage()` / `toByteData()`
  - `ui.decodeImageFromPixels()`のコールバック
  - `ImageDescriptor`→`instantiateCodec`→`getNextFrame`（PNGエンコード）
  - `File`の読み書き
    症状は「何も起きない」か「10分のタイムアウトでハング」で、原因が
    分かりにくい。実際に`functional_audit_batch20_test.dart`が
    **追加以来一度も通っていなかった**（PNG保存でハング＋選択範囲の切り取りが
    完了しない）。待つ側は`await tester.runAsync(() => Future.delayed(d));`
    してから`await tester.pump();`する形にすること。ジェスチャー自体は
    runAsyncの外で駆動する（runAsyncはネストできない）。
- **`CanvasArea`をテストへ直接載せるときは、Providerを8つ揃える**：
  `ProjectService`・`UndoManager`に加えて`SettingsService`・`ThemeService`・
  `BrushService`・`ToneService`・`StampService`・`PerformanceService`を
  `context.read/watch`する。1つでも欠けると
  `ProviderNotFoundException`でビルドに失敗する。`app_bootstrap.dart`の
  `buildAppProviders()`を使うのが早い（非同期なので`tester.runAsync`で呼ぶ）。
- **キャンバス左右端32pxは「画面端ダブルタップ（前/次フレーム）」専用ゾーン**：
  touch/stylusのポインターは、このゾーンだと`_onPointerDown`へ渡らず
  描画・選択が始まらない。ゾーンは**幅が32\*3 = 96px未満のときだけ**無効化
  される（96ちょうどは有効）ので、幅96pxのキャンバスでは左右32pxずつ＝
  **幅の3分の2が描画不能**になる。実端末の全画面ではまず起きないが、
  PC/DeXでドッキングパネルを極端に狭くした場合と、テストで小さい
  `SizedBox`にCanvasAreaを載せた場合に踏む。テストではキャンバスを
  十分広く（例：エクスポート幅の3倍）取るか、`PointerDeviceKind.mouse`を
  使ってこの分岐を回避する。
- **`Tooltip`で包んだボタンに外側から`onLongPress`を足しても発火しない**：
  Materialの`Tooltip`は既定でタッチの長押しに反応する
  （`TooltipTriggerMode.longPress`）。`Tooltip`を含むボタンを
  `GestureDetector(onLongPress: ...)`で包むと、ジェスチャーアリーナで
  **内側のTooltipが勝つ**ため、外側の長押しは一度も呼ばれずツールチップ
  だけが出る。実際にこれで、キャンバスのツールバーの**長押しメニュー5つが
  全て無反応**になっていた（ペンのサブツール・バケツのベタ/トーン・
  指ツール・クイックツールパネル・選択ツールのメニュー）。
  `CanvasIconButton`に`longPressTooltip`を追加し、外側で長押しを扱う
  ボタンでは`TooltipTriggerMode.manual`にして長押しを譲っている。
  新しく長押しメニューを足すときは必ず`longPressTooltip: false`を付ける
  こと（falseでもマウスホバーのツールチップは出るのでPC/DeXでは困らない）。
  なお、この不具合はウィジェットテストでも再現する
  （`test/canvas_panel_screenshot_audit_test.dart`が実例）。
- **狭い画面のテストではツールバー・シートを必ずスクロールしてからタップ
  する**：キャンバスのツールバーは横スクロール、設定シートは縦スクロール
  なので、論理320px幅の端末ではボタンが表示領域の外に出る。座標が外だと
  タップはヒットテストに当たらず、例外も出ないまま「押したのに何も
  起きない」形の失敗になる。`tester.ensureVisible()`を挟むこと。
  併せて、キャンバスのオーバーレイパネルは画面左側へ縦いっぱいに開いて
  **ツールバーを覆う**ため、次のツールバー操作の前に閉じる必要がある。
- **`FirstUseTooltip`の説明カードは専用の画面（`RawDialogRoute`）として積む**：
  カードの外側はルートのバリア（幕）で、どこをタップしても閉じる。そのため、
  カードが出た直後の操作はバリアに吸われて何も起きない。ツールバーを操作する
  テストでは`SharedPreferences.setMockInitialValues({firstUseTooltipsSeenKey:
kAllFirstUseTooltipKeys})`で全キーを表示済みにしておくこと（一覧は
  `test/helpers/first_use_tooltips.dart`。lib配下の実際の`tooltipKey:`と
  一致していることを`test/first_use_tooltip_keys_test.dart`が見張っている
  ので、吹き出しを増やしたらこのファイルにも足す）。
  以前は`OverlayEntry`で画面の上へ重ねていたが、（1）戻る操作は下の画面
  （`PopScope`で戻る操作を受けるホーム等）や同じタップで開いたダイアログへ
  届いてカードが残る、（2）画面側が既にフォーカスを持っているので
  `autofocus`が効かずEscも効かない・背面の画面のCtrl+Z等が動く、
  （3）Android 16の予測型「戻る」はNavigatorが戻れないとOSへ渡すので
  アプリごと閉じる、の3つを同時に踏んでいた。画面の上に重ねて「読んだら
  閉じる」ものはOverlayではなくルートにすること（戻る・Esc・フォーカス・
  予測型「戻る」がすべて標準の仕組みで揃う）。カードは次のフレームで積む
  （同じタップで子がダイアログを開いた場合もその上に出る）。積むのに要る
  もの（Navigator・色・文言）は**押した時点で取っておく**こと：押すと画面ごと
  作り変わるボタン（タイムラインの全画面表示）では、次のフレームには説明の
  ウィジェットが無く、カードが一度も出ていなかった。位置を画面の座標で
  決める吹き出し（`InfoIconTooltip`）は`RawDialogRoute`ではなく`PopupRoute`
  にする（`RawDialogRoute`は折りたたみ端末のヒンジで画面を分けて片側に
  置くため、もう片側のアイコンの吹き出しが切れる）。
- **初回起動のホームでは図つきの6ページの使い方（`lib/widgets/app_tutorial.dart`の
  `AppTutorial`、1ページ目に「手描きアニメーションを制作できます」）が出る
  （所有者の指定、2026-11-22「初回の案内で図付きの6ページ出してください」）**：
  `AppTutorial.show(context, onFinish: settings.markFirstLaunchDone)`。「スキップ」と
  最後のページの「はじめる」は**見たことを保存できてから**閉じ、保存できなければ
  閉じずに「はじめる」のある最後のページで知らせる（もう一度押せばやり直す。
  保存を待つ間はボタンを押せない）。戻る操作は前のページへ戻るだけで閉じない
  （1ページ目と保存を待つ間は何もしない）。外側を押す・Escは何もしない。開いたら
  「次へ」にフォーカスがあり、Enterでめくって最後の「はじめる」まで押せる。
  ページとボタンの部分は`GlobalKey`で持ち、窓の大きさでスマホの全画面とPCの枠が
  切り替わっても作り直さない（作り直すと見えるページだけ1ページ目へ戻った）。
  `first_launch`を保存していないテストでホームを開くと使い方が上に積まれて後の
  操作を吸うので、`tutorialSkip`で閉じること（以前の一文だけのダイアログ
  `_FirstLaunchDialog`は無くなった）。ヘルプの先頭からも同じ使い方を開ける
  （`onFinish`なし。スキップ・はじめる・戻る操作でそのまま閉じる）。設定の
  「機能の説明をもう一度表示」が
  `FirstUseTooltipService.resetAll`を呼ぶ。図はアプリの部品で描いた模式図で、
  操作する場所の囲み（`_Marked`）は**相手の部品に付けて**描くこと（図の座標に
  置くと、言語で文字の幅が変わったとき作成ボタン等から外れた）。ページや手順を
  足したら`test/app_tutorial_test.dart`の7言語×4画面×文字2倍の巡回と
  `home_first_launch_states_capture_test`（7言語×8画面×文字1・2倍、保存の成功・
  拒否・例外・待ち）に通し、文言を足したらサブセットフォントを作り直す。
- **`Table`のセルは既定（`top`）だと自分の中身ぶんの高さしか持たない**：
  1つのセルが2行に折り返すと行だけが高くなり、他の列の
  `Container(color: ...)`は**行の下端まで届かず背景に白い帯が残る**
  （プレミアム比較表で実際に発生）。`defaultVerticalAlignment:
TableCellVerticalAlignment.intrinsicHeight`を指定すること。
  `fill`は「**全セルがfillだと行の高さが0になる**」ため使わない。
- **スクリーンショットを撮るテストは`theme:`とフォント読み込みを必ず
  入れる**：`MaterialApp`に`theme:`を書き忘れるとFlutter既定
  （Roboto・M3既定配色）で描かれ、`flutter test`は既定でフォントを
  読み込まないためアイコンも文字も豆腐（□）になる。**本番と違う画面を
  撮って「問題なし」と判断する**事故になるので、
  `test/helpers/load_app_fonts.dart`の`loadAppFonts(tester)`を呼び、
  テーマは`context.watch<ThemeService>().themeData`を渡すこと。
- **`AlertDialog`の`icon:`スロットを「右上の×」置き場に使わない**：
  `icon`が非nullだと、Flutterは**タイトルを強制的に中央寄せ**にする
  （`dialog.dart`の
  `textAlign: icon == null ? TextAlign.start : TextAlign.center`）。
  ×だけのつもりで入れると、そのダイアログだけタイトルが中央寄せになり
  他と不揃いになる。×は`title: Row(children: [Expanded(child: ...),
IconButton(...)])`のようにタイトル行の右端へ置くこと。
  あわせて、閉じるボタンを取り除いた跡の**空の`actions: []`は必ず消す**
  （`AlertDialog`は空でもアクション領域ぶんの余白を描くため、下部に
  無駄な空白が出る）。どちらも`test/popup_close_affordance_test.dart`が
  ソースを走査して見張っている。
  **画像の上に重なる×**（プレミアム誘導バナー等）は、絵柄しだいで
  ほとんど見えなくなるため、`surface`/`onSurface`の組み合わせの下地を
  必ず敷くこと。
- **タップを観測したいだけの親を`GestureDetector`で作らない（アリーナに
  参加してしまう）**：`GestureDetector`のタップ認識はジェスチャーアリーナへ
  参加するため、タップを扱う相手とは必ずどちらか一方しか勝てない。
  アリーナは「ヒットテスト経路の内側から順に追加され、先に入った方が
  勝つ」ので、
  **子がタップを扱う場合は子が勝ち（＝親の`onTap`が一度も呼ばれない）**、
  **親がタップを扱う場合は自分が勝つ（＝親の機能が動かなくなる）**。
  `FirstUseTooltip`が実際にこれで、`GestureDetector(behavior: translucent,
onTap: ...)`だったために
  （1）lib配下8箇所の初回吹き出しが**一度も表示されていなかった**、
  （2）`TabBar`が各タブを自前の`InkWell`で包む＝親側なので、ペンサブ
  ツールパネルの**トーン・スタンプのタブがタップで切り替わらなかった**、
  という二通りの壊れ方を同時に起こしていた。子の邪魔をせずタップを
  観測したいときは、アリーナに参加しない`Listener`でポインターを見て、
  「移動量が`kTouchSlop`以内」「離すまでに`kLongPressTimeout`が経過して
  いない」で判定すること。なお**長押しの判定に
  `PointerEvent.timeStamp`を使ってはいけない**：ウィジェットテストでは
  常に0のまま（`TestGesture.up`の既定値）なので、テスト上は必ず
  「短いタップ」に見えて検証できない。`Timer`なら実機では実時間、
  テストではFakeAsyncの時計に従うので両方で正しく判定できる。
  検証は`test/first_use_tooltip_gesture_test.dart`。
- **スクロールする領域の中で「点をつかんでドラッグする」部品は、つかんだら
  アリーナを取ること**：`GestureDetector`の`onPan*`は**タッチスロップの2倍**
  動くまで勝たないが、縦スクロールは**スロップ1倍**で勝つため、点を上下に
  ドラッグすると周りのパネルがスクロールして点は動かない（フィルターパネルの
  トーンカーブで実際に起きていた）。`Listener`で点を動かす作りは
  アリーナに参加しないので、**点が動きながらパネルもスクロールする**
  （自動線画の制御点で実際に起きていた）。どちらも
  `lib/widgets/grab_pan_gesture_recognizer.dart`の`GrabPanGestureRecognizer`
  （`grabs`が真の位置で押されたら、少し動いた時点＝または押した時点で
  勝つ）で直してある。新しく同種の部品を足すときもこれを使い、
  `test/filter_edit_undo_group_test.dart`のように「スクロール位置が
  変わらないこと」まで確かめること（既に最大までスクロールしていると
  上向きのドラッグでは差が出ないので、戻る向きに動かす）。
- **`ListView(children: [...])`は「遅延している」ように見えて半分しか遅延
  していない**：`SliverChildListDelegate`はElementの生成（＝実際の
  レイアウト・描画・`Image`のデコード）は画面内ぶんだけに絞るが、
  **子のWidgetオブジェクト自体は毎回のbuildで全件作られる**。一覧が
  数十件を超える画面で`ListView(children: ...)`を使うと、1件チェックを
  付け外しするたびに全行のListTile・Checkbox・PopupMenuButton・
  CustomPaintを作って捨てることになる。行数が可変の一覧は
  `ListView.builder`にすること（セーブツリー一覧の2箇所をこれで直した）。
  なお、この違いは**Element数を数えるテストでは検出できない**（どちらも
  画面内ぶんしかmountしないため、`find.byType(ListTile)`の件数は同じに
  なる）。実際に「全件生成へ戻すと落ちるはずのテスト」を書いたつもりで
  両方通ってしまう事故を起こしたので、検証したい場合は
  `ListView.childrenDelegate`が`SliverChildBuilderDelegate`であることを
  直接assertすること（`test/save_tree_lazy_list_test.dart`が実例）。
- **ローカルファイルのサムネイルを`Image.file`で並べるときは
  `cacheWidth`を必ず指定する**：指定しないと保存されている解像度のまま
  デコードされて画像キャッシュに載る。セーブノードのサムネイルは長辺
  200pxで保存しているが、一覧での表示は40〜58px。`cacheWidth:
(size * MediaQuery.devicePixelRatioOf(context)).round()`のように
  表示画素数へ落とすこと。**起動画面の先読み（`_preloadHomeData`）は一覧と同じ
  画像のキー**で読む（作品は`projectListThumbnailImage`〔カードは保存の大きさ、詳細の行は
  行の絵×画面の倍率〕、共有は`kSharedCoverCacheWidth`）。一覧の`cacheWidth`を変えたら
  ここも変えること（キーが違うと先読みは使われずにメモリに残り、一覧は絵が後から出る。
  `test/splash_thumbnail_precache_test.dart`）。
  また**画像はパスごとにキャッシュされる**ので、作り直す画像を同じファイル名へ
  上書きすると、一覧には古い絵が出続ける（作品一覧のサムネイルが実際にそう
  だった）。作るたびに別の名前で保存し、前のファイルは保存し終えてから、
  ほかから参照されていなければ消すこと（`generateAndSaveThumbnail`が実例。
  以前の版で複製した作品は複製元とサムネイルのファイルを共有している。
  今の`duplicateProject`は素材（`Materials/`）とサムネイルを複製先のフォルダへ
  写し終えてから一覧に出し、`permanentDelete`は消す前に、共有している作品へ
  サムネイルを写す）。
- **ホームの一覧の表紙は枠の中に絵の全体を出す（所有者の判断、2026-12-02
  「そのサムネイルを表示する範囲内にサムネイルとなる画像の全体が表示されるように
  してください」）**：作品一覧（書き出した作品・動画の最初のコマ・作品のフォルダ）・
  プロジェクト・共有・ゴミ箱の行とタイル、フォルダの表紙は`BoxFit.cover`で枠を
  埋めない（横長の絵の左右・縦長の絵の上下が切れていた）。枠の余りはカードの面の
  まま（飾りを足さない）。作品の用紙を敷く表紙（プロジェクト・ゴミ箱）は
  `lib/widgets/whole_picture.dart`の`WholePicture`：用紙は絵の矩形の後ろにだけ、
  読み終えるまでは作品の描く範囲の形。渡す`ImageProvider`は先読みと同じキー
  （`ResizeImage.resizeIfNeeded(幅, null, FileImage(...))`＝`Image.file`の
  `cacheWidth`と同じ）にすること。書き出した作品の表紙は`FolderCoverMedia`
  （既定が`contain`、読めないときは`placeholder`）。フォルダの表紙を選ぶ
  ダイアログの候補だけは選んだ色で塗る枠なので`cover`のまま
  （`test/visual/home_thumbnail_contain_capture_test.dart`・`whole_picture_test`）。
- **手動の保存（セーブスロット・セーブツリー）の一覧は`SaveTree/index.json`に
  残す**：以前は一覧をメモリにしか持たず、保存のファイルは残るのに起動し直すと
  どのスロットも「保存データなし」になった（A010の実操作で発見）。
  `SaveTreeService`は保存・削除・方式の変更・退避からの復元のたびに一覧を書き
  （`_persist`。同期の書き込み。非同期にするとテストの偽の時計の下で保存が
  終わらない）、起動処理の`save_tree`の段で`init`が読む。一覧に無い保存の
  ファイルは古い順に空きスロットへ戻し、余りは退避する。保存の一覧を変える
  処理を足すときは`_persist`を呼ぶこと（`test/save_tree_persistence_test.dart`）。
  「保存して戻る」は、最新の保存（`latestSaveOf`）が変わったときだけ一覧へ
  移る（保存せずに戻ったらその画面に残る）。キャンバスとタイムラインの両方が
  この形（2026-11-06の統合mergeで落ち、2026-11-10に戻した。タイムラインは
  `savedSince`で見る）。
- **前回の起動で残った、作品ファイルより新しく内容の違う自動保存があれば、作品を開いたときに確かめも
  知らせもせずにその内容で開く（DISC574、所有者の判断 2026-11-27「こんなポップアップは出さないで
  自動で最新の内容を読み込むようにしたら」「その通知もいらないです。ユーザーからしたら最新の内容で
  読み込まれるのが当たり前」）**：作品を最初に開いた画面（詳細・キャンバス・タイムライン）が
  `lib/widgets/project_autosave_notice.dart`の`settleOpenedWork`を呼ぶ。`AutosaveService.
  newerThanWorkFile`（起動時に読んだ＝前回の起動の自動保存で、時刻が作品の`updatedAt`より後で、内容が
  違うときだけ。起動ごとに1回。この起動の中で書いた自動保存は、取り消した前の状態のこともあるので
  使わない）があれば`useSavedVersion`で入れ替える（知らせは出さない。取り消すと作品ファイルの内容に
  戻る）。読み比べている間に描いた作品は入れ替えない。以前は「この作品と内容が異なる自動保存が
  あります。」の確認で、何のことか分からなかった（所有者の指摘）。
  **作品ファイルが壊れていた・見つからなかったため起動時に最新の自動保存から復元した作品**は、同じ
  `settleOpenedWork`がダイアログで理由と自動保存の日時を説明し、「キャンセル」（作品を開いた元の画面へ
  戻る。戻る画面が無ければ一覧。「プロジェクト一覧に戻る」は作品詳細から開いたとき合わなかった、所有者の
  指摘）「読み込むデータを選ぶ」（保存の画面を自動保存の一覧で開く、`/save-tree/:id?source=autosave`）
  「この内容で続ける」を選ばせる（以前は短い知らせだけ）。`canvas_open_exit_audit_test`・
  `autosave_recovered_dialog_test`が見張る。
- **`TileManager.importAll`（自動保存からの復元）はレイヤーの内容の変更を
  知らせる**：以前は知らせず、自動保存から戻した絵がデータには入っているのに
  キャンバスには前の絵が出たままだった（強制終了→起動し直しの実操作で発見）。
  タイルをまとめて入れ替える処理を新しく書くときも、
  `addLayerContentListener`の聞き手へ知らせること（`layer_pixels_replace_test`）。
  手動の保存のダイアログ（スロット・ツリー）は失敗しても閉じず、打った
  コメントを残して失敗の文を中に出す（`save_dialog_failure_test`）。
- **キャンバスの「設定/編集」メニューは全項目を`canvas_edit_menu_walkthrough_test`
  が開いて撮る**（`build/canvas-edit-menu/`、仏語・文字2倍・320pxも）。
  メニューは別のルートなので、メニューの中で値を選ぶ部品はキャンバスの
  setStateでは作り直されない（`StatefulBuilder`で包む）。ListTileの
  `trailing`に長い選択肢を置くと、長い言語・大きな文字で行が描けずメニュー
  全体が出なくなるので、入らないときは項目名の下の行へ移すこと（自動塗り
  確認表示は、入らないときは選択肢を項目名の下にラジオボタンの行で並べる。
  下の行へ移したドロップダウンでも、仏語・文字2倍・320pxでは選択肢が
  切れた）。
- **PC/DeXのドックの窓の高さは列を使い切る（2026-11-24）**：
  `DesktopDockColumnFit.bodyHeights`は、好みの高さの合計が列に入るとき、余った
  高さを好みの高さの比で配る（比は利用者がつまみで決めたまま。足りないときの縮め方・
  最小80pxは変えない）。好みの高さのまま並べていた頃は1080pxで列の下6割が空いた。
  窓を高くすると、それまで窓の外で確かめられていなかった項目が見えるようになる
  （スタンプ名の「…」が見つかった）ので、ドックの中身を変えたら
  `canvas_pc_dock_labels_fit_test`を流すこと。`PresetStrokeRow`はドックで操作を
  横に並べる最小の幅を「72px（文字の倍率込み）と名前のいちばん広い語の大きい方」にする。
- **カラーピッカー（`ColorPickerPanel`）の閉じるボタンと見出しはスクロールの外に固定**
  （2026-11-24）：その下だけがスクロールし、スクロールの中の押した色は`clipListInk`で
  中に限る。`header:`を渡すと「色選択」の行の代わりにその部品を出す（テーマ・外観の
  色選びは`_ThemeColorRoleSample`：選んでいる色の役目を画面の見本で囲む。色は
  `ThemeService.current`から直接読む〔ダイアログは開いた時点の`Theme`を写すので、
  `Theme.of`ではドラッグ中の色が見本に届かない〕）。
- **PC/DeXモードのドックの幅は`DesktopDockColumnFit`で窓の幅から決める**：保存した
  幅のまま並べると、窓を狭めたときキャンバスが細い帯になり、さらに狭めると
  行がはみ出してキャンバスが消えた。キャンバスに幅800px以上の窓では240px、
  それより狭い窓では160pxを残し（`minimumCanvasWidth`）、足りなければ窓を
  最小の高さまで縮めてから一時的にたたむ。ドックの幅は200〜480px
  （`SettingsService.setDesktopPanelWidth`・`setDesktopToolPanelWidth`）で、
  PCの作業画面そのものが幅600px以上の窓だけ（下の段落）。左利きモードでは色・
  レイヤーのドックも左端へ鏡映しにする（つまみの向きはこの配置を前提にしている）。
  向きが変わってスマホ表示へ移るときはドックのパネルを閉じ、戻ったら開き直す
  （`_panelsBeforePhoneLayout`）。左右の列を両方開くとどちらかが200pxより狭くなる
  窓（幅600pxのPC等。以前は両方が約167pxに詰められ中身がはみ出した）では、最近
  使っていない方の列（同じならツールの設定の列。左利きでは右）を帯（52px）にたたみ、もう片方を
  その幅で開く（`DesktopDockColumnFit.columnToFoldForWidth`・
  `_dockColumnFoldedForWidth`、2026-12-02）。帯の窓を広げるとその列が最近使った
  列になり、反対側がたたまれる。`test/canvas_dock_fit_test.dart`が見張る。
- **PC/DeXモードのキャンバス・タイムラインはPC専用の作業画面（ユーザー指定、
  2026-10-30）。ただしボタンはNIARIMのスマホ版と同じ（ユーザー指定、
  2026-11-04「スマホ版UIでボタンごとに機能を分けているのにファイル・編集・
  選択範囲…に分ける必要はありますか？完全にパクリはやめてくださいね」
  「あくまでもNIARIMのPC版UIであることを念頭に」）**：他のソフトのメニュー
  バー（ファイル・編集・選択範囲・レイヤー・表示・ウィンドウ…）や呼び名
  （ツールプロパティ・プログラムモニター・インスペクター等）を持ち込まない。
  スマホの浮かぶパネルの代わりに、`lib/widgets/pc_workspace.dart`の部品
  （`PcCommandBar`＝上部バー・`PcDockColumn`の窓・`PcStatusBar`・つまみ）で
  画面を区切る。キャンバスは`_buildPcWorkspace`：上部バー（`_buildPcTopBar`、
  タイムラインと同じ`PcCommandBar`・`PcToolButton`の形〔18pxの印・区切り〕。
  2026-12-02まではスマホの26pxの浮かぶ印のままだった。スマホの上部
  バーと同じ取り消し・やり直し・設定/編集メニュー・ホーム・タイムラインへ
  に、指の操作の代わりの拡大・縮小・全体表示・回転と、窓の一覧
  `desktopWindowVisibilityMenu`を足したもの）・ツールバー（スマホの
  ツールバーと同じボタンを縦に。パネルのボタンはドックの窓を開閉）・
  ツールの列（先頭に「ツールの設定」）・キャンバス・反対側の列・フレーム
  一覧・ステータスバー。タイムラインは`_buildPcTimelineWorkspace`：上部バー
  （スマホの上部バーとツールバーのボタン〔キャンバスへ・作品名・素材を追加・
  演出フィルター・カメラ・タイムスタンプ・重なり順・ホーム・取り消し・
  やり直し・三点メニュー・ヘルプ・書き出し〕を1段に、拡大・縮小と区画の
  表示を足す）・［シーン・素材｜プレビュー｜詳細］・全幅のタイムライン。
  スマホの画面は別の枝で変えていない。守ること：
  - ドックの窓はdev_branchのPCレイアウト設定と同じ設定で並べる（左右どちらの
    列か＝`toolOptionDockOrder`/`rightDockOrder`、開く窓＝
    `defaultDockedPanels`、高さ＝`desktopDockHeight`、幅＝列で一番広い
    `desktopDockWidth`）。窓ごとに1つのペインで、見出しをつかんで別の窓の
    上へ落とすと並べ替え・反対側の列へ移る（`moveDesktopDockPanel`）。
    開閉は`_setDesktopPanelVisible`で保存する（ツールバー・設定/編集メニュー
    から開いても同じ）。一番下の窓は列の残りの高さを使う。
  - パネルをドックへ入れるときは`DockedPanelScope`（`lib/widgets/
    docked_panel_scope.dart`）の中で描く。パネルの下地は`PanelSurface`
    （スマホでは浮かぶカード〔影は付けない〕、ドックではペインいっぱい）、
    閉じるボタンは`PanelCenterCloseBar`（ドックでは出さない。窓の見出しの×で
    閉じる）。新しいパネルを足すときもこの2つを使うこと。
  - 窓のたたみ（見出しの矢印）はPCレイアウト設定と同じ設定
    （`SettingsService.isDesktopDockCollapsed`・`setDesktopDockCollapsed`、
    保存キー`desktop_collapsed_docks`）に残す（`PcPane.collapsed`・
    `onCollapsedChanged`）。列の窓がすべてたたまれると、列は外側の細い帯
    （`PcDockColumn.foldedWidth`＝52px、窓ごとに広げるボタン
    `pcPaneExpand.<id>`）になってキャンバスへ場所を返す（dev_branchの
    「窓を横へたたむ」）。「ツールの設定」のたたみは画面の中だけで覚える。
    `_fitDockWidths`は帯の列を下限まで広げないこと。
  - 窓の見出しにダブルクリック（`GestureDetector(onDoubleTap)`）を付けない。
    クリックがダブルクリックの判定時間（300ms）だけ遅れた。見出しは空いた所
    までつかめるようにしてある（文字の所だけだと、つかみ損ねた）。
  - ペインの中身は`PcPane.minLayoutHeight`（既定240）より低いと、その高さで
    並べてペインの中でスクロールする（パネルの見出し・ボタンの段がはみ出さ
    ないように）。自分で大きさを合わせる・スクロールする中身は0にする。
  - ドックの開閉やスマホ⇔PCの切り替えでキャンバスの親が変わるので、
    `CanvasArea`には`_canvasAreaKey`（GlobalKey）を付けてある（外すと表示の
    倍率・描きかけが毎回失われる）。表示の操作は`CanvasViewRequest`
    （serialが変わったら次のフレームで行う。ビルド中に変換を変えると、変換を
    描くAnimatedBuilderとステータスバーの作り直しがビルド中に起きる）、
    倍率・回転は`CanvasViewInfo`（ValueNotifier）で受ける。
  - マウスのホイール（ユーザー指定）：キャンバスはホイールで上下、Shift＋
    ホイールで左右に動かし、Ctrl（⌘）＋ホイールでカーソルの位置を中心に
    拡大・縮小する（`CanvasArea._handlePointerSignal`）。タイムラインは
    ホイール・Shift＋ホイールがそのままスクロール（FlutterのScrollable）、
    Ctrl＋ホイールでフレームの幅を拡大・縮小する
    （`_onTimelinePointerSignal`）。Ctrl＋ホイールは縦のスクロールより内側の
    `Listener`で`pointerSignalResolver`に登録すること（ホイールは内側で
    受けた方が使うので、外側で受けると一覧が縦にスクロールする）。
  - タイムラインの素材の編集パネル・重なり順は、PCでは右の「詳細」に出す
    （スマホのようにタイムラインの場所と入れ替えない）。
  `test/canvas_pc_workspace_test.dart`・`test/timeline_pc_workspace_test.dart`が
  配置・スマホと同じボタン・窓の移動・ホイール・各窓の大きさ・仏語・左利きを
  見張り、`build/canvas-pc-workspace/`・`build/timeline-pc-workspace/`へ撮る。
- **PCの作業画面は幅600px以上の窓だけ（DISC613、2026-11-24）**：`isWideScreen`
  （`lib/widgets/responsive.dart`）は、窓の幅が`kMinPcWorkspaceWidth`（600）より
  狭いと、PCモードに固定していても・自動でPCと判定しても`false`を返す（スマホの
  画面になる）。キャンバスの両側のドックは最小200pxで、それより狭い窓では
  ドックが約50〜130pxに詰められ中身がはみ出していた（全部の画面×24の幅×
  スマホ/PC×7言語の`test/visual/all_routes_cell_matrix_test.dart`で発見）。
  ワークスペースの設定の説明（`workspacePcModeHint`）にも書いてある。PCの
  画面を確かめるテストは幅600以上の窓で動かすこと。
- **見つからない作品の画面は`ProjectNotFoundView`**
  （`lib/widgets/project_not_found_view.dart`）：古いリンク・ゴミ箱へ移した後に
  プロジェクト詳細・キャンバスを開くと、空の画面を出さずに一覧へ戻す道を出す。
  作品IDを受け取る画面を新しく足すときもこれを使うこと。
- **ホームの4つの一覧の並び順・絞り込みは起動し直しても残す（所有者の判断、2026-11-14）**：
  プロジェクト・作品一覧・共有・ゴミ箱の並び順と向き・お気に入りだけ・ゴミ箱の種類の
  絞り込みは`SettingsService.homeListFilters`（`lib/models/home_list_filters.dart`）に持ち、
  一覧のStateの`setState`で変わった項目だけをすぐ保存する（`dispose`では保存しない。
  強制終了で失われる）。最初のフレームから保存した値で出すため、読み込みは`init`で
  同期に済ませる。作品一覧のフォルダの中で選んだ並び順は作品一覧の並び順、受け取った
  フォルダの中は共有の並び順。検索・選択・開いているフォルダは残さない。設定の引き継ぎ
  （.niatra）にも入り、読み込むと開いている一覧へすぐ当てる（`reloadHomeListFilters`）。
  絞り込みを足すときは`HomeListFilters`・設定のキー・`niatra_serializer`の分類に足すこと
  （`test/home_list_filters_persist_test.dart`）。
- **ホームのキーボードの順・空の表示（DISC138〜140・175〜177・179、2026-11-15）**：
  `_HomeTraversalPolicy`は一覧（`_listAreaKey`）の中と外を**別々に**読む順に並べる
  （まとめると浮かぶボタンの高さの帯が行を割り、同じ︙に2回止まった）。Tabで進んだ
  一覧の部品は浮かぶボタンの並び（`_floatingActionsKey`）の16px上まで送る。マウス・
  指でタブを替えたら、一覧にあったフォーカスを選んだタブへ移す（隠れたページは
  フォーカスがある間残り、次のTabで前のタブへ戻った）。浮かぶボタンのフォーカスは
  外側の輪（`_HomeFloatingAction`、キーボード操作中だけ）。作品一覧・共有・ゴミ箱の
  タブも検索・絞り込みで全部隠れたときは「ありません」と言わず外す道を出す
  （`_filteredLibraryEmptyState`、ゴミ箱は種類のチップも）。パンくずは本当に探して
  いる間だけ消す（`ProjectListWidget.searchesEverywhere`）。ゴミ箱の読み込み中の印は
  動かない砂時計の行（回る印は偽の時計で止まらず、`pumpAndSettle`のtestが終わらない）。
  見張りは`home_tab_order_once_test`・`home_focus_above_fabs_test`・
  `home_tab_switch_focus_test`・`home_fab_focus_ring_test`・
  `home_tab_filtered_empty_states_test`ほか。2026-11-16（DISC142・143・154・200〜202・
  204・205・257）：一覧の外からTabで入るときは先に端までスクロールしてからフォーカスを
  移す（作られていない行にも止まる）。見えない間も残す作品一覧のページは`ExcludeFocus`で
  Tabの順に入れない（入ると`ensureVisible`が例外）。カードはTab・Enter（開く）・Space
  （選ぶ）、印の輪はキーボードのときだけ（`lib/widgets/collection_card_keys.dart`）。
  フォルダの中の画面も絞り込みで全部隠れたら外す道を出し、受け取ったフォルダの中にも
  並び順。上部バーの吹き出しはタブの列の下（`.tooltipsBelowTabs()`）。引き出しの幅は
  `min(304, 画面の幅 − 56)`。**検索欄のヒントはタブごとの文で、いつもの大きさで1行に
  入るときだけ字、入らなければ探す物の印（読み上げはヒントの文）。字を縮めない・
  折り返さない（所有者の判断、2026-11-16）**。
- **ホームのカードの丸い操作・画面の帯・動きを減らす設定（DISC181・212〜219、
  2026-11-16）**：星・︙の丸は描く大きさ40のまま、押せる所と読み上げは48×48
  （`collection_action_controls.dart`の`_ActionTarget`。丸の外を押すと丸の中心へ
  届ける）。丸を並べるときは`Row`ではなく`CollectionActionRow`（隙間を分け合い
  隣と重ならない）、`ListTile`の`trailing`に置くときは行を
  `.withCollectionActionReach()`で包む（包まないと︙の右の余白を押しても届かない）。
  丸はカードの端から4px以上離し、丸の外側に`Semantics`・`SizedBox`等の箱を置かない
  （親の箱の外は押せない。縦に積むときは`CollectionActionRow(direction:
  Axis.vertical)`、作品広場もこの形、DISC240）。丸の外側の1pxの輪
  （`CollectionActionFrame.haloColor`、縁と反対のテーマの色）は、作品の用紙の
  上でも丸を見分けるためのもの（DISC241）。**丸を載せたカードにダブルタップを
  付けるときは`CollectionCardDoubleTapRecognizer`**（`RawGestureDetector`で、
  `GestureDetector(onDoubleTap:)`にしない）：ダブルタップの認識は1回目のタップの後
  `kDoubleTapTimeout`（300ms）までジェスチャーの決着を止めるので、カードの中の星・︙が
  離してから約0.3秒後に働いていた。丸は押された指を`CollectionActionFrame.isPressing`で
  覚え、この認識はその指に加わらない（2026-11-27、`test/home_card_actions_immediate_test.dart`）。
  一覧の末尾の余白には下の
  帯（`MediaQuery.paddingOf(context).bottom`）を足し、横向きの左右の切り欠き・帯は
  本文を`insideSideSafeArea()`で避ける（Scaffoldは浮かぶボタンの所の余白を外すので、
  浮かぶボタンの行と引き出しの見出しは左右の値を自分で足す）。動きを減らす設定
  （`MediaQuery.disableAnimationsOf`）ではタブを`_HomeTabController`がその場で替え、
  閉じた引き出しは1フレーム外して幕を消す（Flutterのばねは設定で200倍速くなり、
  値が0でも約0.4秒「閉じる途中」のまま全面の幕を残す）。絵の無い表紙の印は作品の
  用紙の上なので`paperMarkColor`（テーマの色にしない）。**起動画面へ戻る
  矢印は上のバーの左上**（`homeBackToSplashButton`、どのタブでも・選んでいる間も
  同じ所。所有者の指定、2026-11-22「端末の版の並びに戻す」。11-17に左下の浮かぶ
  ボタンへ移したのを戻した）。幅400px未満で検索していないときは題の左の余白を0に
  する（矢印と右のボタンの間に題を残す。入らなければ出さない）。**左下は一覧の
  一番上へ戻る「↑」**（`homeScrollToTopFab`、一覧を上へ戻せるときだけ、
  `_projectsCanGoUp`）、右下は＋。一覧の途中で左下の名前に重なるのは
  そのまま、どのカードも浮かぶボタンに重ならない所まで送れるようにする
  （所有者の判断、2026-11-16、DISC242。末尾の余白は浮かぶボタンの並びから測る、
  別のセッションの`7afefd06`）。
- **作品・フォルダの名前で並べる・探すときは`lib/utils/name_collation.dart`**：
  `String.compareTo`だと「作品10」が「作品2」より前、大文字が小文字より前、
  全角英字・半角カナが最後になる。並べるときは`NameSortKey`で名前ごとに
  1回だけそろえてから`compareNameKeys`で比べ（比べるたびにそろえると数百件で
  数十ミリ秒かかり、一覧の再描画のたびに走る）、探すときは`nameMatches`
  （全角/半角・カタカナ/ひらがな・大文字/小文字を区別しない）を使う。
- **所有者の判断（2026-11-11、ホーム・トースト・多言語の10件）**：監査で挙げた
  判断待ちに所有者が回答した。原文と実装単位は
  `docs/work-audit/state/AUDIT_DELTA_ROUTE.md`のD001.64。要点：（1）ゴミ箱の
  カードの操作は広い画面で名前の右、（2）フォルダのメニューの「削除」も中身ごと
  ゴミ箱へ、（3）共有の切り替えは入らない幅ではアイコンだけにして長押しで名前
  （文字を縮めない）、（4）画面名は入らないときは出さない（省略記号で切らない）、
  （5）作品名は決めた最大の文字数まで最大2行で出し超えた分だけ…、（6）貼り付けの
  結果は件数の内訳を出す、（7）**トーストは基本的に5秒以内に消え、消えるときは
  徐々に薄くなる**（操作ボタンつきも同じ）、（8）簡体字の括弧は“ ”へ全部そろえる、
  （9）詳細表示の行に更新の日時を出す、（10）日本語・英語だけの文はすべて7言語に
  する。あわせて品質の方針：「世界で賞をとれるレベルに。今できる機能を削る行為で
  なければ、いくらでもブラッシュアップしてよい（便利に・見やすく・おしゃれに）」。
  実装が済んだ項目から、このファイルの該当の決まりを書き直すこと。
  実装済み（2026-11-13）：（1）（2）は「フォルダのゴミ箱は中身ごと」の段落、
  （3）共有の切り替えは文字が入る幅では文字、入らなければアイコン（名前は長押し・
  ホバーの吹き出しと読み上げ）、（4）ホームの画面名は入らなければ出さない、（5）
  カードの名前は最大2行・全角16文字（半角32文字）分まで、（6）貼り付けの結果は
  貼り付けた件数と理由ごとの件数を出して途中で止めない、（9）詳細表示の行に
  最終保存の日時（フォルダは作った日時）、（7）は下の「知らせ（SnackBar）は5秒以内に…」、
  （8）・（10）は多言語の見張り（`l10n_quote_marks_test`＝簡体字は“ ”‘ ’・
  繁体字は「」、`home_no_cjk_literals_test`・`home_l10n_locales_test`・
  `dialog_l10n_locales_test`・`settings_l10n_locales_test`＝画面の手書きの
  日本語と`ja ? '…' : '…'`の表、`l10n_review_wording_test`＝訳の文法〔仏の冠詞の
  省略・西の性・韓の助詞・en/es/frの大文字小文字のそろい〕）。画面の文を新しく
  書くときは手書きの表にせず7言語のARBへ足し、サブセットフォントを作り直す。
  テーマの見本一覧（DISC106、模型の文は本物の画面と同じキー）・共有カードの
  画像（DISC108、作ったときの言語で焼く）・複製の名前（DISC105）も7言語に
  なった（2026-11-13〜14。`l10n_hardcoded_text_guard_test`が見本一覧の手書きの
  表を見張る）。組み込みのブラシ・トーン・自動塗りの名前も表示の言語へ訳す
  （`creativePresetLabel`、DISC107。利用者が付けた名前はそのまま）。**仏語の記号**：アポストロフィは’、「:」の前と« »の内側は
  改行しない空白（U+00A0）、「? ! ;」の前は細い改行しない空白（U+202F）
  （`l10n_french_typography_test`が仏語の全値と、同梱の書体で記号だけが行頭へ
  落ちないことを見張る。仏語を足すときもこの形で書く）。入らない幅で形を
  切り替える部品は`lib/widgets/first_that_fits.dart`の`FirstThatFits`（入る
  最初の形だけを描く。隠れた形はフォーカスを持たない。ブラシ・トーン・
  スタンプの見出しの行と自動塗りの選択中の行が使う）。
- **ポップアップメニューの項目名はメニューの文字色で描く**：Material 3の
  `PopupMenuItem`は既定で本文の文字色（`textTheme`）を使うので、メニューの
  背景だけ暗い自作テーマでは項目が見えなかった（A003の締め）。
  `theme_service.dart`の`popupMenuTheme.labelTextStyle`を`labelLarge`＋メニュー
  文字色にしてある。メニューの項目に色を直接渡すときも、本文の色ではなく
  メニュー文字色を使うこと。
- **ダイアログ・シート・知らせ・入力欄の中身もメニューの文字色（DISC173・174、
  2026-11-15）**：下地はどれもメニューの背景色。本文とメニューの文字色が違う
  自作テーマでは、`ThemeService`がメニューの面のテーマ（`MenuSurfaceTheme`、
  `lib/widgets/menu_surface.dart`。組み込みの28テーマではnull）を作り、
  `ThemeData.pageTransitionsTheme`が画面ごとに置く印（`InheritedTheme`）を
  `showDialog`・`showModalBottomSheet`が写して中身を包む。呼び出し側は何も
  しなくてよい（画面より上の`MaterialApp.router`の`builder`層から開くと包まれ
  ない。ページを`MaterialPage`以外で作るときも印が入らない）。ポップアップ
  メニュー・ドロップダウンは包まない。入力欄の打った字は`textTheme.bodyLarge`
  （メニューの文字色）なので、**画面（用紙）の色で塗った入力欄は本文の文字色を
  自分で渡す**（ヘルプ・活用Tips・フォントの検索欄は今はカードの色で塗るので、
  逆にメニューの文字色〔`menuSurfaceScheme`〕を渡している）。危ない操作のメニューの
  項目は`MenuActionLabel`（`lib/widgets/menu_action_label.dart`、印のアイコン＋
  メニューの文字色。取り消せない項目だけ`destructive: true`で警告色）。メニューの項目を`Text`として読むテストは
  `MenuActionLabel`も読むこと。**どの字・印も、その下の面の文字色で描く**
  （DISC193〜199、2026-12-02に全画面で閉じた）：面（カード・`GroupedSheet`・
  `MenuCard`・`SheetListSegment`・チップ）の外の`context`で面の上の色を決めるときは
  `menuSurfaceScheme(context)`（書式ごとなら`menuSurfaceThemeData`）。静的な
  `ThemeService.activeColorScheme`は用紙の配色なので、カード・シート・パネルの上の
  字・印に使わない（ブラシ・トーン・スタンプの一覧の星・並べ替えの印が実例）。
  ドックのパネル（`PanelSurface`）は用紙の面なのに`MenuSurfaceTheme`を持ったままの
  テーマの中にあるので、パネルの中では`menuSurfaceScheme`ではなく行の`context`の
  `Theme.of`（スマホの浮かぶパネルではメニューの面、ドックでは用紙）を使う。
  メニューを開くボタン（`PopupMenuButton`）の印はテーマでメニューの文字色
  （`popupMenuTheme.iconColor`：上部バー・カードの丸・行の上のボタンの色）なので、
  **用紙の上に置くボタンは`iconColor: paperMenuButtonInk(context)`を渡す**（作品広場の
  並び順・表示・ブックマークの見出し、スマホのタイムラインの︙・素材を追加・選ぶ、
  PCのキャンバスの上部バーと窓の見出しの︙）。浮いた名前・ドロップダウンの値・
  メニューの中のアイコン・タブ（DISC194〜197）・ほかの画面の危ない操作
  （`no_error_colour_notices_test`）・救済ボタンの判定（メニューの文字色×メニューの
  背景色も`readabilityCriticalPairs`に入っている）は前に済んでいた。
  `test/surface_ink_split_theme_test.dart`が、本文とメニューの文字色を入れ替えた
  2つの自作テーマ（暗いメニュー＋明るい用紙・その逆）×スマホ360・PC1280×全ルート
  （スマホのキャンバスはブラシ・レイヤーのパネルも開く）で、見えている全部の字・
  印をその下の面の色と比べる（APCAの|Lc|30未満で落ちる。正しい色は90前後、
  もう一方の面の色は0〜10。道具は`test/helpers/surface_ink_contrast.dart`）。
  数えないのは、選んだ行（選択色）の上の印とキャンバスに浮かぶボタン。**選んだ行の
  ☆・︙・並べ替えのつまみ・押せない印は、行の名前と同じ選択色の上の文字色**
  （`lib/widgets/selected_row_ink.dart`の`selectedRowInk`、2026-12-02。面の補助の文字色の
  ままでは組み込みのダークのテーマで|Lc|19〜27、お気に入りの星〔`tertiary`＝選択色から作る色〕は
  既定のライトでも25だった。テーマの色の値は変えていない）。ブラシ・トーン・スタンプの一覧と
  レイヤーのパネルがこの形で、選んだ行に印を置くときは色を直に渡さず`selectedRowInk`を通すこと
  （`test/selected_row_ink_test.dart`が組み込みの28テーマと2つの自作テーマで、スマホの4つの
  パネルとPCのキャンバスの選んだ行の字・印を地と比べる）。
  入力欄の浮いた名前は欄の上の縁にまたがり（上の半分は欄の外の用紙）、2つの文字色が
  違うテーマでは外の半分が読めなかったので、そのテーマだけ名前を欄の色で縁取る
  （`theme_service.dart`の`fieldLabelHalo`、`floatingLabelStyle`の`shadows`。2026-12-02。
  組み込みの28テーマは2つの文字色が同じなので付けず、見た目は変わらない）。欄ごとに
  `floatingLabelStyle`を渡すときは、本文とメニューの文字色が違うテーマで同じ縁取りを
  付けること（`test/floating_label_halo_test.dart`）。
- **support@・contact@ のメールはバックエンドがIMAPで控えのメールボックスから取り込む（所有者の判断、2026-12-04
  「控え用の箱を読む」）**：さくらのメールサーバーが support@・contact@ のメールをメールボックスに残したまま控えの
  メールボックスへ転送し、Lambda`niarim-inquiry-mail-poll`（`backend/src/batch/inquiryMailPoll.ts`、5分ごと）が読んで
  `source: "mail"`の行にし、控えを消す（判定は`src/lib/mailInquiry.ts`、行は`src/lib/inquiryRecord.ts`の`putInquiry`。
  宛先とMessage-IDから作るidと条件付きのPutで同じメールを二度保存しない）。控えのアドレス・パスワード・所有者の
  メールボックスのアドレスはSSM（`/niarim/inquiry/imap-*`）だけに置き、コード・テスト・文書・コミットに書かない
  （テストは example.com の作ったアドレス）。NIARIM-webのEmail Workerは外した。サービスから support@・contact@ へ
  送るメールには`X-Niarim-Origin`を付ける（フォーム`contact-form`、通報のお知らせ`moderation-notice`、管理画面からの
  返信`inquiry-reply`。`moderationNotify.ts`。付けないと取り込まれる）。返信の署名は support@ が「NIARIM運営」、
  contact@ が「MIRANIMA」と https://miranima-studio.com/ 。所有者の手順は`backend/README.md`「メールで届いたお問い合わせ」。
- **購入・Googleログイン・作品広場への投稿の前は`ensureLegalConsent`（所有者の判断、2026-11-23、DISC489）**：
  `lib/widgets/legal_consent.dart`。絵を描くだけなら聞かない。同意した版（`kLegalDocumentsVersion`）と
  日時をこの端末に保存し（`legal.consent.`、設定の引き継ぎでは移さない）、版が変わったら次の購入・
  ログイン・投稿でもう一度聞く。**規約・ポリシーの文を変えて同意を取り直すときは版を上げる**。
  `signInInteractively()`・`premium.buy(`を新しく呼ぶ所は、同じ関数の中で先に`ensureLegalConsent`を
  呼ぶこと（`test/legal_consent_test.dart`がlib配下のソースを走査して見張る）。
- **運営がオパールを配る仕組み（クーポンコード・プレゼント、所有者の依頼、2026-11-27）**：
  付与はサーバーだけ（`backend/src/api/routes/opalGifts.ts`・`opalGiftsAdmin.ts`、`src/lib/opalGifts.ts`）。
  1回の受け取りは1つのトランザクション（定義の条件・アカウントごとの印・`COIN_WALLET`・`COIN_HISTORY`）で、
  再送・二度押しでも二重に付与しない。クーポンは`OPAL_COUPON/CODE#<コード>`（全角・大文字小文字・空白・
  ハイフンを問わない、作るコードは0/O・1/I/Lを除いた12文字、有効期間・配布数の上限・1アカウント1回・
  対象・止める・メモ、入力は1時間に10回まで、同じ`requestId`の再送は最初の結果）。プレゼントは
  `OPAL_PRESENT/PRESENT#<id>`（題・本文は運営が書いたまま〔言語ごとの`translations`も可〕、表示の開始・
  受け取りの期限、期限を過ぎたら一覧に出ない）。**新しいアカウントかどうかはサーバーがアカウントを作った
  時刻**（`USER#{id}/META`の`createdAt`、`authenticate`が`accountCreatedAt`で返す）で、`eligibility`の
  `newAccountWithinDays`・`accountCreatedFrom`・`accountCreatedUntil`（お詫び向け）・`accountIds`
  （プレゼントだけ）。GSI・容量は増やしていない（アプリの一覧は`OPAL_PRESENT/ACTIVE`の小さな一覧を
  1回読む。同時に配れるプレゼントは20件まで）。API：`GET /me/gifts`・`POST /me/gifts/presents/{id}/claim`・
  `POST /me/gifts/coupons/redeem`、運営は`/admin/gifts/coupons`・`/admin/gifts/presents`（作る・一覧・
  `…/deactivate`、管理ページと同じ認証。使い方と`curl`の例は`backend/README.md`の「オパールのクーポン・
  プレゼント」）。Webの管理ページ（`niarim-web`の`/admin/`）の「クーポン」「プレゼント」のタブで作る・一覧・止めるができる（作った後に中身は変えられない）。アプリは「オパール・特典」の
  残高の欄（貯める・特典交換のタブ）に、残高の更新・履歴と並べてクーポンコードの入力とプレゼントボックス
  （受け取っていない数の印）を置き（`OpalGiftActions`、`lib/screens/rewards/opal_gifts.dart`。上部バーに置くと
  画面名が入らなくなる〔`reward_opal_titles_layout_test`〕）、受け取ったら`opalWalletRevision`で残高を読み直す。作品広場の
  「自分の投稿」からログインした直後、作って1時間以内のアカウントには1度だけクーポンの入力を案内する
  （この端末の記録`opal.couponOffer.v1.<NIARIM User ID>`、引き継ぎでは移さない）。`test/opal_gifts_test.dart`・
  `backend/test/opal-gifts.test.ts`が見張る。
- **ログインボーナスの後の報酬が2倍の広告（所有者の依頼、2026-12-04「ここから再生する広告限定で通常のリワード広告の
  2倍もらえるようにしてほしいです」「2倍報酬のこのループは一日最大15回までできるようにしてください」）**：毎日のログイン
  ボーナスの受け取りの返事の`adDouble`（1回だけ使える番号・額・残り回数）と、2倍の広告の後の`GET /me/rewards/ad-status`の
  `adDouble`だけが案内の元で、額はサーバーが決める（普通の報酬広告の額のちょうど2倍。アプリに数を書かない）。アプリは
  オパールを獲得したポップアップ（下の段落の`showOpalEarnedDialog`）に`offer`を渡し、「〇オパールを獲得しました」の下に
  案内と「広告を見る」を出す（ログインボーナスの欄の「受け取る」〔毎日の分〕と「まとめて受取」の後）。広告の後は
  同じダイアログの額と案内が替わり、その日の15回目の後は閉じるだけ。閉じたら次の日の受け取りまで出す手段は無い（端末に
  何も覚えない）。広告が出なかった・途中で閉じた・つながらない・確認待ちはダイアログの中で知らせ（`IconNotice`）、番号は
  そのまま使える。サーバーの決まり（番号・1日15回・SSVの確かめ・回数の上限）は`backend/README.md`の「ログインボーナスの
  後の2倍報酬の広告」。新しいテーブル・GSI・フラグは無い。`test/opal_earned_dialog_test.dart`・
  `test/visual/login_ad_double_capture_test.dart`（`build/login-ad-double/`）・`backend/test/login-ad-double*.test.ts`が見張る。
- **オパールが増えたら必ずポップアップ「〇オパールを獲得しました」と理由を出す（所有者の依頼、2026-12-04「今ミッションでも
  リワード広告でもぬるっと合計オパール数が増えるだけでよく分からないので、ちゃんとプレゼントだろうがクーポンだろうがどんな
  経路であれオパールGETのポップアップは出すようにしてください。こんな理由でこれだけ増えたと分かればわかりやすいはずです」）**：
  `lib/screens/rewards/opal_earned_dialog.dart`の`showOpalEarnedDialog(credits:)`がただ1つのポップアップで、題に合計、下に
  理由（`OpalCreditReasons`：今日のログイン報酬・累計ログイン{N}日の達成ボーナス・ミッション達成：{目標}・作品広場の
  ミッションは期間つき・広告視聴／広告視聴（2倍）・プレゼント：{題}・クーポン：{コード}）を出す。いくつも同時に受け取った
  とき（「まとめて受取」・履歴から見つけた分）は1つのポップアップに理由ごとの行（左に理由・右に額。理由の欄が8字分より狭くなる
  大きな文字では、どの行も額を理由の下の右端へ回す）。クーポンのコードは行の途中で折らない（`OpalCredit.keep`）。出すのはサーバーが
  この要求で払ったと答えた額だけ（`newlyPaidCoins`：`duplicate`・`alreadyClaimed`・`alreadyRedeemed`・保留・0は出さない。
  アプリで額を計算しない）で、成功の知らせ（SnackBar）は出さない（失敗・注意の知らせは残す）。使ったとき（交換）は出さない。
  **オパールを払うAPIを足したら**：（1）呼び出しを`OpalCreditJournal.instance.claim(アカウント, 履歴のsource, 要求, 控え)`で
  包む（答えを待つ間はその種類の履歴を発表しない・払った分を控える）、（2）払った分を`showOpalEarnedDialog`で理由つきで出し
  `opalWalletRevision`を進める、（3）サーバーの履歴のsourceを`OpalCreditSource`と`OpalCreditReasons.fromHistory`に足す。
  アプリがその場で答えを出せなかった分（画面を離れた後にGoogleが確かめた報酬広告・答えが失われた受け取り・別の端末）は、
  オパール・特典の画面（`CoinBenefitsScreen`）の`OpalCreditCatchUp`が、開いたとき・残高が変わったとき・アプリが前に戻った
  とき・上のダイアログ／画面が閉じたときにコインの履歴を読み、履歴の理由で出す。同じ履歴を2回出さないよう、発表した履歴を
  アカウントごとにこの端末に覚える（`lib/services/opal_credit_journal.dart`、キー`opal.creditsSeen.v1.<アカウント>`、引き継ぎでは
  移さない。この端末で初めて見たときは、それまでの履歴を覚えるだけで出さない）。報酬広告の確かめは画面・ダイアログを閉じても
  続ける（`watchRewardedAdSettlement`）。`test/opal_earned_popup_paths_test.dart`・`opal_earned_dialog_test`・`opal_gifts_test`・
  `test/visual/opal_earned_capture_test.dart`（ja/fr/ko/zh×360/320px×文字1/2倍）が見張る。
- **プレミアムの年額プランのカードに、1か月あたりの額と、月額プランの12か月分より安い額を出す
  （所有者の依頼、2026-12-02「月あたりの額とお得になる額を出してください」）**：
  `lib/utils/yearly_plan_value.dart`の`YearlyPlanValue.of`が店（Google Play）の価格
  （`rawPrice`・`currencyCode`）から計算し、表示言語の通貨の書き方（記号の位置・桁区切り・
  その通貨の小数の桁）で、記号は店の価格の文と同じもの（「US$」「￥」）で書く。価格を
  読めていない・月額と通貨が違う・安くならないときはその行を出さない（数を作らない、
  額を手で書かない）。価格がカードの題の横に入らない幅・大きな文字では、価格を題の下へ
  回す（`ActionBesideOrBelow`。半分ずつの列では「₩48,00 / 0」と数の途中で折れた）。
  通貨の記号（¢£¤¥€₩₫￥￡￠）は中国語・韓国語の部分フォントにも入れてある
  （`tool/build_fallback_fonts.py`。白光明朝と同じ記号）。`test/premium_yearly_value_test.dart`。
- **有料の権利（Google Playのプレミアム・オパールの権利）は、最後にサーバーで確かめた結果を期限まで端末に残す（所有者の判断、2026-12-01「期限まで使える…常に最後にネットにつないだ時の最新の契約情報を端末に保持しておく」）**：
  `PremiumService`は確かめた結果を`premium.verifiedRights.v1`（この端末の記録。引き継ぎでは移さない）に残し、起動の
  ときに戻す。Google Playの15分の確かめの期限（`verifiedUntilEpochMs`）は確かめ直す時刻にだけ使い、プレミアムは
  支払った期間の終わりまで（オフラインでも）続く。期間・期限はサーバーの時刻（`serverTimeEpochMs`）から測る（端末の
  時計が数分ずれていても払った人が会員になる）。Google Playが購入なしと答えたら（払い戻し・取り消し・期限切れ）その時点で
  外す。**自分でログアウトした（`GoogleAuthService.signedOutByUser`）・別のアカウントに替わったときだけ消し、オフラインで
  ログインの更新に失敗しただけでは消さない**（以前は、つながらないまま約1時間で「ログアウト扱い」になり特典が外れた）。
  オパールの権利の重なり（覆われている間の残りを後ろへ移す・Playの間は止めて後で戻す）はサーバーの
  `backend/src/lib/entitlementSchedule.ts`と仕様書13Aの3章「実装」。アプリの見込みの計算（`reward_unlock_screen.dart`の
  `_projection`、`CoinUnlockDuration.addMonthsOnClock`）は同じ決まりなので、片方を変えたらもう片方も変えること。
- **定期購入はアプリの中から解約できる（所有者の判断、2026-12-05「Playのページへ出ていくのではなく、アプリ内のボタンから
  サーバー経由で」、`09aaa3f1`）**：プレミアムの画面の加入中のカードの「定期購入を解約」（自動更新が有効なときだけ）→確かめの
  ダイアログ（期限まで使える・次から請求されない・払った期間は返金しない）→`POST /me/premium/play/cancel`。サーバーは購入
  トークンのsha256が本人の記録（`playPremiumTokenHash`・商品ID）と同じときだけ、購入確認と同じWIFの身元でPlay Developer APIの
  cancelを呼び、subscriptionsv2で状態を読み直して記録を合わせる（期限は動かないのでオパールの権利は移さない。すでに解約済みで
  断られても、読み直した状態がCANCELEDなら成功）。購入トークンは端末に保存せず、確かめられたときにメモリにだけ持つ（無ければ
  購入の復元で取り直す）。**Play Consoleでサービスアカウントに「注文と定期購入の管理」の権限が要る**（確認の権限だけでは
  Googleが断り、アプリは「解約できませんでした」）。失敗の識別子`PremiumService.cancelFailed`は日本語の文字列の許可リスト
  （`lib_japanese_literals_test`）にあり、画面では`premiumErrorCancelFailed`の文になる。`test/premium_cancel_test.dart`・
  `backend/test/play-cancel.test.ts`。ホームの引き出しには「契約状態」とは別に「プレミアム」（`homePremiumMenuItem`、`/premium`、
  印は`workspace_premium_outlined`。「契約状態」は`card_membership_outlined`。所有者の依頼、2026-12-04、`b4d0086f`）。
- **書き出し・処理中も無料会員には広告を出す（所有者の依頼、2026-12-06「無料プランでも処理中や書き出し中に
  バナー広告が表示されていないので修正して。」）**：以前はリリースのビルドだけ、（1）どのダイアログが出ていても
  画面の上のバナーを隠し（`app.dart`）、（2）進み具合のダイアログ（`ProgressDialog`）の300×250の広告を出さなかった
  （`kReleaseMode`で空。デバッグとtestでは出るので気づかれなかった）。今は、長い処理を見せる部品を
  `lib/widgets/ad_processing_scope.dart`の`AdProcessingScope`で包む：ダイアログの中なら、そのダイアログは
  上のバナーを隠さない（`AdModalVisibilityObserver.hidesBanner`はそれ以外のダイアログだけ）、画面の中なら
  （メイキングの書き出し）その画面にいる間はふだんバナーの無い画面でも上のバナーを出す（`pageTaskRunning`）。
  決まりは`ad_placement_policy.dart`の`topBannerAllowed`。`ProgressDialog`（作品の書き出し・連番・GIF・WebM、
  フィルターのコマの一括、タイムラインの自動塗り）とキャンバスの自動操作のダイアログが包んである。**新しく
  進み具合のダイアログ・画面を足すときは`ProgressDialog`を使うか`AdProcessingScope`で包むこと**
  （`test/ad_processing_banner_test.dart`がソースも走査する）。会員・広告を外す特典は今までどおりバナーの枠が
  決める。広告の番号が渡されていないビルド・広告が埋まらなかったときは空の枠を残さない
  （`AdMobLiveSlot(collapseWhenUnfilled: true)`）。本番の広告が出ることは実機でしか確かめられない。
  **進み具合のダイアログの中の300×250の広告は所有者の判断で出す**（2026-12-06「このまま出す」）：AdMobの
  「パブリッシャーのコンテンツの無い画面（知らせ・操作だけの画面）に広告を出さない」決まりに当たると判定される
  おそれは伝えたうえでの判断（ダイアログには活用Tipsの文もあり、広告とキャンセルの間は20px以上空ける）。AdMobの
  ポリシーセンターに注意が来たら、ダイアログの中の広告を外して上のバナーだけにする（`ProgressDialog`の
  `AdMediumRectangleMockWidget`の1か所）。
- **警告色・注意色はちゃんと見てほしい所だけ（所有者の判断、2026-11-25「基本となるベースカラー系や
  文字色系と、注意色・警告色は用途をしっかり使い分けることで普段は世界観を壊さず、ちゃんと見て
  ほしいところだけ目立たせる」「注意色はベースカラーなど注意や更新と無縁の部分には使わない」）**：
  **警告色**（テーマ・外観の「警告色」、`AppThemePreset.warningColor`）は取り消せない操作と作品が
  保存できない失敗だけ：削除・完全削除・ゴミ箱を空にする・上書き・保存からの読み込み・全データの
  削除・色を戻すの確かめのボタン（`warningFilledButtonStyle`、`confirmDelete`・
  `ProjectTrashDialog(destructive: true)`・`EraseAllDataDialog`）、メニューの取り消せない項目
  （`MenuActionLabel(destructive: true)`。ゴミ箱へ移す〔戻せる〕は付けない）、手動の保存の失敗
  （`IconNotice.warning`、印と文を警告色）。**注意色＝更新マーク色**は更新の印と、何も失われない
  が気をつけてほしい知らせだけ：読み込めない・つながらない・作れない（やり直せる）・上限・入れられ
  なかった音等（`IconNotice.caution`、印だけ注意色で文は面の文字色）、書き出されない範囲の枠、
  通知の数（`badgeTheme`）、起動失敗画面の印。**それ以外はいつもの色**（`IconNotice`の既定＝面の
  文字色＋印：説明・入力の誤り。選択の縁・コマの長さの数・枠は差し色・文字色）。色だけで伝えず
  印と文を添える。色は`SignalColors`（`lib/config/signal_colors.dart`の`ThemeExtension`、
  警告色の上の文字`onWarning`はテーマ自身の文字色・背景色から選ぶ）を上の部品から通し、画面で
  `colorScheme.error`・`Colors.red`等・`updateMarkColor`・`warningColor`を直接使わない
  （`test/no_error_colour_notices_test.dart`が使う所と数を一覧で見張る。新しく使うときは警告・
  注意に当たるかを確かめて一覧に足す。`colorScheme.error`は警告色で、残るのは入力欄の誤りの状態・
  タイムラインの今のコマの赤枠〔目立たせたいので警告色のまま。所有者の判断、2026-11-25〕・フェードの色の見本）。
  薄いテーマで注意色の印が見えにくいこと・ダークのテーマの警告色がサーモン色寄りなこと・ゴミ箱のカードの
  「完全削除」がいつもの色（確かめのダイアログだけ警告色）なことも、所有者が今の作りで確定した（2026-11-25）。
  **確かめのダイアログを開く前に押す削除のボタン・行の印（タイムラインのクリップのシートの「削除」、
  レイヤー・マーカー・演出フィルター・カメラの行の🗑、キャンバスのコマの複数選択の削除、フレーム一覧の長押しの
  「削除」）もいつもの色**（所有者の再確認、2026-12-04「11/25の決まりに戻す」。57338eb・0736b21が「削除は
  警告色で統一」と赤くしたのを戻した。タイムライン・キャンバスの削除は取り消せるので、メニューの項目にも
  `destructive: true`を付けない）。
  スライダーを置く`AlertDialog`は`SizedBox(width: 480)`（`slider_dialog_width_test`が
  lib配下の全ダイアログを走査する）。
- **知らせ（SnackBar）は5秒以内に、少しずつ薄くなって消える（所有者の判断7、
  2026-11-11）**：アプリの知らせはすべて`lib/widgets/app_toast_messenger.dart`の
  `AppToastMessenger`（`MaterialApp.router`の`builder`と起動失敗画面で、画面を包む
  位置に置いたScaffoldMessengerの置き換え）が受ける。出切ってから最長
  `kToastLongestShown`（4250ms）で自分で消え、消えるときは`kToastFadeOut`（400ms）で
  薄くなる（操作ボタン付き・`persist: true`・長い`duration`でも同じ。短い指定は
  そのまま）。出てくる前・途中に裏へ回っても見ないうちには消さない。例外は読み上げ・
  スイッチ操作の使用中の操作ボタン付き（`persist`の指定なし）で、押すまで残す。
  **触れている間は消さない**（所有者の判断、2026-11-22、DISC125）：マウスを載せて
  いる・指やペンで押さえている・キーボードのフォーカスが知らせの中（「元に戻す」等）に
  ある間は期限を数えず、薄くなり始めていても元の濃さに戻す。離したら残りの時間
  （短くても`kToastResumeAfterHold`＝1秒）で消える。触れているかは、知らせの中身を
  包む`_ToastProbe`（知らせのカードの`Material`の面）と全体のポインターの経路・
  `FocusManager`で見る。期限は自分のタイマー（50msごと）だけで決め、基底クラスの
  時間切れは使わない。知らせの中身を`SnackBar.content as Text`で読むテストは
  `toastContentOf`を通すこと（包んだ部品が入る）。ホームの取り消し（Ctrl+Z）は、
  最後にゴミ箱へ移したもの（1つの知らせにまとめたもの）のうち、まだゴミ箱にあるものを
  知らせが消えた後でも戻す（`undoLastTrashMove`、どのタブでも・検索中も。戻すのは
  最後の1回だけ。`home_trash_undo_shortcut_test`）。最後の貼り付けの方が新しければ、
  先にその貼り付けを取り消す（`_PasteUndo`。どのタブへの貼り付けも、ゴミ箱への・
  ゴミ箱からの貼り付けも覚える。所有者の依頼、2026-12-02。切り取ったものを同じ
  タブへ貼り付けたときは何も動かないので覚えない。貼り付けを足すときは、変えた所で
  `_PasteUndo.steps`に取り消しの手順を足すこと。`home_library_paste_undo_test`）。
  **新しい知らせは前の知らせを待たずにすぐ出す**（所有者の判断、2026-12-02「お知らせとか
  トーストは前のものを消えるまで待たないで最新のやつ表示しちゃっていいですよ。」。以前は
  1つずつ順に出し、ホームでコピーした直後にゴミ箱へ移すと「元に戻す」が4〜5秒遅れた）：
  出ている知らせは`kToastFadeOutWhenReplaced`（300ms）で薄くして下げ（閉じた理由はhide、
  まだ見えていなければその場で）、待っていた古い知らせは出さずに下げる（remove）。
  例外は、知らせを指・ペン・マウスで押さえている間とキーボードのフォーカスが中にある間で、
  入れ替えず、離した・フォーカスが出たらすぐ入れ替える（その間に来た最後の知らせだけ。
  「元に戻す」を押して離したならその知らせの理由はaction）。マウスを載せているだけでは
  待たない。入れ替えで薄くなる途中に押さえると元の濃さに戻す。下げた知らせの`closed`は
  どれも終わる（`clearSnackBars`・`withdrawSnackBars`でも）。部品の組み立て中（画面を積む
  ときのNavigatorの組み立ての中の聞き手等）に、その場で下げる知らせ（まだ見えていない・
  動きを減らす設定）を取り下げると、フレームの終わりに下げる（`_removeSoon`。組み立て中の
  setStateは例外）。2つの知らせを続けて出して両方を読ませる作りにしないこと（後の方だけが
  出る。1つの知らせに2行で書く）。見張りは`app_toast_messenger_test`の
  「the newest toast is shown at once」と`app_toast_hold_test`の「a newer toast waits only
  while …」。
  `test/toast_contract_test.dart`が、lib配下の`SnackBar`の`duration`（5秒以下の
  定数、`c ? a : b`は長い方で判定）・`Timer`/`Future.delayed`/`Stream.periodic`を
  使うファイルの一覧・`MaterialApp.new`/`ScaffoldMessenger.new`が無いことを見張る。
  ファイルにタイマーを足したら、その一覧（`timerUsers`）にも足すこと。
  **操作ボタン（`action:`）の付いた`SnackBar`は、素のScaffoldMessengerでは時間で
  消えない**（`SnackBar.persist`の既定値が`action != null`。消えないSnackBarは
  次の画面まで付いてきて下のツールバーに重なり、後の知らせが待ち続けた）。アプリは
  上のメッセンジャーが抑えるが、部品だけのテストや画面の外の素の
  ScaffoldMessengerのために`persist: false`も付けておくこと（ゴミ箱へ移した通知は
  `lib/widgets/moved_to_trash_snack_bar.dart`、キャンバスの「不足素材」も同じ）。
- **知らせ（SnackBar）を閉じるときは、自分が出した知らせだけを閉じる**：
  `removeCurrentSnackBar()`・`clearSnackBars()`は、そのとき出ている**他の機能の**知らせ
  （ゴミ箱へ移した知らせの「元に戻す」等）まで消す。ホームのクリップボードを空にしたとき
  これで「元に戻す」が消えていた（DISC092。今はlib配下で呼ぶのはメッセンジャー自身だけで、
  `own_snack_bar_test`が全ファイルを走査して見張る）。ホームは出した知らせを
  `SnackBar.onVisible`で覚え、空にしたときはそれだけを閉じる（`_closeClipboardNotice`。
  コントローラーの`close()`は今出ている知らせにしか使えない。待っている知らせは出た時点で
  自分で閉じる）。新しく書くときは`AppToastMessengerState.withdrawSnackBars(test)`で
  自分の知らせだけを取り下げる（出ているものは薄くして閉じ、待っているものは出さずに
  下げる。知らせに印のキーを付けて`test`で見分ける。`runProjectAction`の前の失敗の
  知らせが実例：以前は`hideCurrentSnackBar()`で、ゴミ箱へ移した直後に別の作品の星を
  押すと「元に戻す」が消えた。素のScaffoldMessengerの`clearSnackBars`で下げられた
  知らせは`closed`が終わらないので、知らせを一覧で覚えると残り続ける。`AppToastMessenger`
  では終わる）。同じ自分の知らせを出し直すだけなら
  `showOwnSnackBar(context, SnackBar(key: ValueKey('…'), …))`（設定・エラーの記録・
  起動失敗の画面）。`SnackBarAction`は押された後に自分で`hideCurrentSnackBar`するので、
  `onPressed`の中で同じ知らせを閉じないこと（読み上げ使用中は閉じた知らせがすぐ取り除かれ、
  後ろで待っている別の知らせまで閉じた）。
- **名前を1つ入力するダイアログは`lib/widgets/name_entry_dialog.dart`の
  `NameEntryDialog`**：空白だけの名前を確定させない・前後の空白を除く・
  Enterで確定・二度押しで2回動かない・失敗したら開いたまま・確定中は閉じない、
  をまとめて持つ（ホームのフォルダ作成で二度押しすると2つでき、名前の変更で
  空の名前にできた）。コントローラーもダイアログ自身が持って破棄する。
  **Enterで確定・追加する欄には`onEditingComplete: () {}`を付けること**：
  付けないとEnterで欄からフォーカスが外れ、空のまま押して確定できなかった
  とき、続けて打った字がどこにも入らない（実画面で踏んだ）。タグのように
  Enterで1つずつ足す欄も、付ければキーボードを閉じずに続けて打てる。
- **作品の「容量」（`sizeBytes`）と「最終保存」（`updatedAt`）は保存のたびに
  `saveProject`が合わせる**：以前は起動時にファイルから読むときだけ設定して
  いたので、作ったばかりの作品は0B、描いても再起動まで古い値だった（ホームの
  「更新日時」順も同じ値）。保存は描いている間にも走るので通知はせず、
  次に画面を作るときに使われる値だけを変える。
- **作成・保存の「処理中」フラグは、成功して画面を移るときは戻さないこと**：
  新規プロジェクトは作成に成功した後`finally`で`_creating = false`に戻して
  いたため、キャンバスを描く前に届いたダブルクリックの2回目（描くのが遅い
  端末では、ボタンが押せる見た目のまま残る）で作品が2つできた。成功したら
  処理中のまま画面を移り、失敗したときだけ戻す
  （`test/new_project_inputs_test.dart`は、次のフレームを描かずに2回押して
  見張る。間にpumpを挟むと再現しない）。
- **数字を打つ欄は、範囲に収めた値を欄へ書き戻すこと**：範囲外の値を黙って
  収めて使い、欄に打った値を残すと、見えている値と作られる値が食い違う
  （新規プロジェクトの幅5000が1920で作られた）。範囲の文を出し、欄から出た
  とき・Enter・確定の前に書き戻す（`new_project_screen.dart`の
  `_commitNumberFields`）。
- **ホームの選択中の操作バーは1行（ユーザー指定）**：全選択・全解除・件数は
  幅が足りなければ省略して（長押し・ホバーで全文）、切り取り・コピー・
  ゴミ箱を1行に並べる。お気に入りの一括の付け外しは置かない（各項目の
  メニューから）。2行に分ける案は採らない。
  全選択・全解除の文字が欄に収まらないときは、2つとも省略せずアイコン
  （select_all／deselect）にする（ユーザー指定。仏語の「Tout
  sélectionner」「Tout désélectionner」がどちらも「Tou…」になるなど、
  省略すると見分けられない言語がある）。収まるかは文字のボタンと同じ書式・
  文字の大きさの設定で測る。`home_display_matrix_test`が全幅・全言語で
  「全選択・全解除の文字が省略されていない」ことを見張る。
- **作品広場でミュートした作品はカードの位置と順位を保つ**。カードに
  「この作品は非表示対象です」と表示し、作品の内容は隠す。
  **隠したカードの大きさは同じ一覧・同じ表示の作品のカードと同じ**（所有者の依頼、2026-12-04
  「非表示状態だとしてもタイルのサイズは揃えてほしいです」）：ミュート・ブロックした作者の代わりのカード・
  表示できない枠（削除・非公開・`ranking-hidden`・ブックマークの伏せた作品）・一時的に表示した作品のどれも。
  大きさは中身ではなく一覧の作りで決める：タイルは題・作者と数・操作の帯の高さをそのまま使い
  （`community-veil-words-<id>`の欄。操作の無い表示できない枠は操作の帯も文の欄）、横長の行（ランキングの
  横長・大きな絵、作品広場の詳細の一覧）は`LayoutRoom`（`lib/widgets/layout_room.dart`、見えない・押せない・
  読み上げない・テストのfinderにも出ない）で作品の情報の場所（題2行・作者・数〔`CommunityWorkCounts(room: true)`：
  どの数も「取得中」と大きな数の広い方〕・リポストの行・操作）を取り、`Stack`で中身と重ねる（作品のカードも
  同じ場所を取るので、題が1行・数が少ない作品の行もそろう）。一覧のどれかの作品が出す期間の数・リポストの行は
  全部の行で取る（`reservePeriodBookmarks`・`reserveRepostLine`）。隠したカードの文は欄の中で真ん中に、
  `FirstBlockThatFits`（`lib/widgets/first_block_that_fits.dart`）が入る中でいちばん大きい字を選ぶ
  （スクロール・切れ・語の途中の折れを出さない。320px・文字2倍の仏語でも入る）。絵の欄・順位の印・︙の位置も
  作品のカードと同じ（出さないブックマークの場所は`CollectionActionGap`で空けておく）。自分の投稿の表示できない
  作品も数の行の場所を取る。`community_hidden_card_size_test`（全部の一覧と表示×320/390/PC×文字1/1.3/2倍×
  ja/fr）が見張る。順位の印（`CommunityRankBadge`）は文字の大きさで円を大きくせず、数字の方を円の中に収めて
  字の描かれる所を円の真ん中に置く（`_RankDigits`。数字の`Text`をそのまま円に入れると、文字2倍で円の下へ
  はみ出した。`community_rank_badge_digits_test`が1・3・10・50位×文字1/1.3/2倍×ja/zh/koで画素を見張る）。
- **作品広場のランキングでは、ブロックしても枠と順位を詰めない（所有者の依頼、2026-12-04「作者をブロックした時も
  作品ミュートみたいな感じでランキングは詰めずに専用表示するようにして一時表示などの選択もできるようにしてくださいね」）**：
  上位50件の枠・`rankingPlace`・ページは誰が見ても同じ（`backend/src/api/routes/ranking.ts`の`rankingSlots`）。
  見る人がブロックした投稿者の作品は中身ごと`authorBlockedByViewer: true`で届き、アプリは同じ枠に順位の印と
  「ブロックしたユーザーの作品です」のカードを出す（`CommunityCardVeil`）。押すと「一時的に表示する」（ミュートの
  一時表示と同じく、タブを替える・投稿者のページや自分の投稿を開く・作品広場を出るまで）・「ブロックを解除」（いつもの確かめ）・キャンセル
  （`showBlockedCommunityWorkChoices`）。一時的に表示した作品を押すと、見るだけの作品の詳細で開く（所有者の判断、
  2026-12-04「見るだけ開ける（おすすめ）」。`CommunityService.opensBlockedAuthorWorkReadOnly`→`/community/work/:id`、
  `CommunityWorkDetailScreen`の`readOnlyBlocked`）：動画・概要・タグ・YouTubeのコメント（読むだけ）・通報・YouTubeで見るは
  出し、ブックマーク・リポスト・フォロー・タグの追加と編集・ミュート・ブロック・投稿者のページへのリンク・小窓への
  スワイプは出さない。上に「ブロックしたユーザーの作品です。ブロックを解除するまで、見ることだけできます。」と
  「ブロックを解除」（いつもの確かめ。解除するとその場で普通の詳細になる）。サーバーは、見る人が投稿者をブロックし、
  投稿者は見る人をブロックしていないときだけ、アプリが`?blockedAuthor=view`を付けて読む作品の情報・再生の状態・
  YouTubeのコメントに`authorBlockedByViewer: true`を付けて答える（`backend/src/api/routes/blocks.ts`の
  `blockedReadAccess`）。印の無い読み・投稿者にブロックされた人には今までどおり404・「表示できない」、書き込み
  （ブックマーク・リポスト・フォロー・タグ）は今までどおり断る（`blocked-author-read-only.test.ts`）。
  見る人をブロックした投稿者の作品は`ranking-hidden-<位置>`の中身の無い枠（順位・縦横だけ）。
  **表示できない作品の枠の文はどれも同じ**（所有者の判断、2026-12-04「この作品は表示できませんと書いて、注釈で…
  原因としてはこのどれかだよって分かるように」）：削除・非公開の作品、`ranking-hidden`の枠、ブックマークの伏せた作品は
  「この作品は表示できません」と、その下に注釈「削除・非公開・ブロックのいずれかが原因です」
  （`CommunityUnavailableSlotText`、キー`communityUnavailableNote`）。再生の欄の「この動画を利用できません」の本文も
  同じ注釈。ブロックした枠をほかの枠と見分けられる文にしないこと。原因が確かで作品の投稿者だけが見る文（自分の
  投稿の「YouTubeで削除済み」等）と、YouTubeが答えた削除・非公開の再生の欄はそのまま。新着・検索・
  投稿者のページ・作品の詳細などほかの一覧は今までどおりどちら向きのブロックも出さない（アプリの
  `discoverableWorks`等もブロックした投稿者を外す）。ランキングから知ったブロックは足すだけ
  （`_blockEdits`・`_accountRevision`より古い読みで、解除したばかりのブロックを戻さない）。
  `community_ranking_blocked_author_test`・`visual/community_ranking_blocked_capture_test`（スマホ390/320・PC×ja/fr×文字1/2倍、見るだけの詳細と解除まで）・
  サーバーの`plaza-sides.test.ts`・`plaza-e2e-social`のS5・作品広場のシミュレーション（両向きのブロックの人の
  ランキングを、未ログインの同じ時点の並びと枠ごとに比べる）が見張る。
- **画面の余白は最新（`e4d3c5b7`・`191ae39b`以降）が正**（所有者の判断、
  2026-11-20「余白は最新に揃えてください」）：古い余白の値を見張るtestと
  この文書の記述を最新に合わせ、製品の余白は戻さない（ホームの上部バーの
  始まりは`home_small_fixes_test`が見張る）。はみ出し・画面の動き・語の
  途中の折れは余白の判断に含めず、最新の余白のまま直す。
- **作品広場の上部（検索・絞り込み・タブ）と浮かぶプレビューの大きさは
  dev_branchの作りが正**：dev_branchが2026-10-28〜30に、段に分けたヘッダー・
  検索のタブ・保存した検索条件・ミュート等へ作り直した（見張りは
  `test/community_header_*`ほか）。Opusのブランチの2段のツールバー
  （2026-10-24、ユーザー指定）と、プレビューの`sizeFor`・`show(top:)`は
  2026-10-30の取り込みでdev_branchのもの（YouTubeの要件の200、プレーヤーを置けない
  幅・高さでは操作と「詳細へ」だけを出す。今の大きさの決め方は`CommunityPreviewService.minSide`・
  `smallestPlayerFor`・`scale`、上の「浮かぶ窓の見出し」の段落）に置き換えた。作品広場を触るときはdev_branchの
  最新を先に確かめること。
- **ホームの表示サイズ（大・中・小）はどの幅でも列数を変えること**：
  基準の幅（`maxCrossAxisExtent`）だけで列数を決めると、スマホの幅では
  近い2つのサイズが同じ列数になり、選んでも何も変わらない（360pxで大と中、
  390〜430pxで中と小が同じだった）。`ProjectListWidget.gridColumnsFor`が
  小を基準に、中・大を少なくとも1列ずつ減らす（スマホは1・2・3列）。
  カードにはメニュー（32px）と星が載るので、スマホで4列にはしない。
  `test/project_grid_view_size_test.dart`が見張る。
  表示サイズを選んだことが無ければ、画面の幅で決める（dev_branch
  2026-11-04：幅600未満は小・1000未満は中・それ以上は大、
  `lib/utils/responsive_tile_defaults.dart`）。選んだ表示サイズは設定
  （`home_view_mode`、並び順と同じ所で設定の引き継ぎにも入る）と
  dev_branchのキー（`home.projectViewMode.v1`）の両方へ保存する。
  低スペック端末で小にする決まりはdev_branchが外した。
  **表示は「表示形式（タイル・詳細）×大きさ（大・中・小）」（所有者の指定、
  2026-11-17）**：`ProjectViewMode`は`large`/`medium`/`small`（タイル）と
  `detailLarge`/`detail`（詳細の中、以前からの保存値）/`detailSmall`。
  `isDetail`・`size`で読み、`viewMode == ProjectViewMode.detail`と書かない。
  メニュー（`ProjectViewModeMenu`、作品一覧・共有のフォルダの画面も同じ部品）は
  表示形式と大きさの2つの見出しに分かれ、表示形式を替えるとその形式の既定の
  大きさ（タイルは画面の幅で決まる大きさ、詳細は中）から始まる。メニューの
  項目を位置（`.at(mode.index)`）で押すテストは書かず、`HomeMatrix.chooseViewMode`
  を使う。タイルの基準の幅は画面の幅ごと（`collection_tile_layout.dart`の
  `_tileExtentsFor`：スマホ130/170/240、タブレット120/200/300、PC142/212/322。
  800pxで3・4・7列、1280pxで4・6・9列）。詳細の行の絵は
  `collectionDetailThumbExtent`（`CollectionDetailSizeScope`の大きさと画面の幅、
  スマホの中が今までの48/56px）と`collectionDetailMinRowHeight`（ListTileは
  先頭の部品で行の高さを決めないので、絵が大きいときは`minTileHeight`を渡す）。
- **`SliverMultiBoxAdaptorElement`の「見えている子」は描画範囲ぶんだけ**：
  `ListView.builder`はcacheExtent（既定250px）ぶん先の子も**生成・レイアウト
  する**が、`debugVisitOnstageChildren`が返すのは**実際に描画される範囲の
  子だけ**。つまりキャッシュ範囲にあるだけの行は、既定の`find.byKey`
  （`skipOffstage: true`）から**見つからない**。症状は「確かに作ったはずの
  Keyが`findsNothing`」で、原因が分かりにくい。テストでは一覧を十分広い
  ビューポートへ載せるか、`skipOffstage: false`で探して
  `scrollUntilVisible`で画面内へ持ってくること
  （`test/frame_strip_gesture_test.dart`が実例）。
- **`MultiProvider`自身のElementは、それが差し込むProviderより上にいる**：
  `tester.element(find.byType(MultiProvider)).read<T>()`は必ず
  `ProviderNotFoundException`で落ちる。`MaterialApp`と
  `AppLocalizations.of()`の関係（後者がnullになる）とまったく同じ罠で、
  **必ず子孫のcontext**（`find.byType(Scaffold)`や対象ウィジェット自身）
  から読むこと。
- **ポストフレームコールバックで始まるアニメーションは、pumpを1回
  挟んでも進まない**：`didUpdateWidget`→`addPostFrameCallback`→
  `animateTo`という定番の流れだと、次の`tester.pump(Duration)`は
  Tickerの**開始時刻を決めるだけ**で値が動かない（＝アニメーション前の
  値のまま止まって見える）。`pumpAndSettle()`を使うか、pumpを2回以上
  重ねること。
- **`tester.drag`はタッチスロップぶん短く動く／手動ジェスチャーは
  まったく動かない**：Scrollableの`DragStartBehavior.start`は「スロップを
  超えた地点」を起点に取り直すため、超えるまでの移動量はスクロールに
  効かない。`tester.drag(finder, offset)`は既定で`kDragSlopDefault`(20px)を
  内部で足して辻褄を合わせているので**実際に動くのは offset − 20px**。
  `startGesture`＋`moveBy`を自分で書く場合はスロップぶんが丸ごと捨てられ、
  **1回のmoveByだけだとスクロール量が0になる**。スロップ用と本番用の
  2回に分けること。
- **画像を焼くマトリクステストでは影を本物にする**：`flutter test`は既定で
  `debugDisableShadows = true`（影が黒い縁取りで描かれ、FABが黒い輪に見える）。
  `test/home_display_matrix_test.dart`のように`false`にして撮り、**テスト本体の
  最後で`true`へ戻す**こと（`addTearDown`では終了時の検査の後になり
  「debug variable was changed」で落ちる）。
- **ホームの表示マトリクスは直していない不具合を見込みの表で持つ**
  （`test/helpers/home_matrix2_known_problems.dart`、番号は台帳のDISC番号）：
  続きのマトリクス（`test/home_matrix2_*_test.dart`、道具は
  `test/helpers/home_matrix_harness.dart`・`home_matrix_checks.dart`）は、
  各セルで文の切れ・語の途中の折れ・読める色・押せる大きさ48×48・浮かぶ
  ボタンの下・安全な領域・Tabの順を確かめ、表の不具合だけを見込む。
  **見込んだのに一度も出なかった不具合はそのファイルの最後に失敗になる**
  ので、ホームの不具合を直したら表とテストの`homeMatrix2Known([...])`から
  その番号を外し、そのマトリクスを流し直すこと。1本10〜14分（`-j 1`）。
  DISC181・212〜219（2026-11-16）で表は空になった。新しく見つけた不具合は台帳に
  番号を取ってから表へ足す。
- **`flutter test`環境での既知の制約**：
  - `path_provider`はデフォルトで未登録。ディスクI/Oを伴うテストは
    `test/app_smoke_test.dart`の`mockPathProvider`ヘルパーを使うこと。
  - `file_picker`も未登録で、呼び出すと`tester.takeException()`を経由
    しない捕捉不能な例外になる。`FilePicker.platform`をフェイクへ
    差し替えて回避する既存パターンがある。
  - `GoRouter.push()`は前の画面をツリーに残したまま
    （`ModalRoute.isCurrent`はfalse）にする。全ツリーを無条件に操作対象に
    すると隠れた前画面の要素を誤ってタップする。`probeAllControls`／
    `visitRoutesAndPop`（`app_smoke_test.dart`）は`ModalRoute`の同一性で
    正しく絞り込む実装になっているので、新しい自律テストもこのヘルパーに
    乗せること。
- **実機（Android端末）が無い環境での限界**：この開発環境には物理Android
  端末が無く、`flutter test`と静的なコードレビューでしか検証できない。
  タップ位置・ジェスチャー・実際の描画速度・動画コンテナの再生互換性
  （AVI等）・新しいブラシの描き味・ランチャーアイコンの実機での見え方
  などは、コードレビューだけで「直った」と断定せず「直っている可能性が
  高いが実機要確認」と正直に報告すること。

- **`ReorderableListView`の並び替えは、newIndexの意味がコールバックで
  違う**：非推奨の`onReorder`は「移動元をまだ取り除いていないリスト上の
  挿入位置」、後継の`onReorderItem`は「取り除いた後のリスト上の最終位置」を
  渡す。下方向へ動かしたときだけ1ずれる。
  このアプリの各サービスの並び替えメソッド（`reorderBrush`・`reorderLayer`・
  `reorderTone`・`reorderStamp`・`reorderEffectFilters`・
  `QuickToolService.reorder`・`ThemeService.reorder`・
  `reorderCustomSizePresets`）は**全て前者（取り除く前）の規約**で書かれて
  いて、内部に`if (newIndex > oldIndex) newIndex--;`を持っている。
  しかもドラッグ以外の呼び出し元がある（`AutofillBatchRunner`は自動塗り
  レイヤーを線画の上へ、`FilterPanel`は縁取りレイヤーを、どちらも
  `indexWhere(...) + 1`という「取り除く前」の位置を自分で計算して
  `reorderLayer`を呼ぶ。`reorderBrush`と`QuickToolService.reorder`は
  テストからも呼ばれる）。**サービス側の`-1`を消すとこれらが黙って壊れる**。
  UI側は`lib/utils/reorder_index.dart`の`preRemovalIndex(old, new)`で
  `onReorderItem`の添字を元の規約へ戻してからサービスへ渡す形に統一して
  あるので、新しく`ReorderableListView`を足すときもこの形に乗せること
  （`onReorder`は使わない）。正しさは`test/reorder_index_test.dart`が
  総当たりで検証している。

- **`http.Response.body`を使わないこと（日本語が化ける・例外になる）**：
  `body`はContent-Typeの`charset`を見て復号し、**charsetの指定が無ければ
  RFC通りlatin1へ倒す**。バックエンドは`charset=utf-8`を付けているが、
  途中のプロキシやエラーページはその限りではなく、日本語のエラー文が
  返ると文字化けするか「Contains invalid characters」で例外になる
  （実際に踏んだ）。JSONはRFC 8259でUTF-8と決まっているので、
  `utf8.decode(response.bodyBytes, allowMalformed: true)`で読むこと
  （`niarim_api_client.dart`の`_decode`が実例）。
  なお**テスト側の`http.Response('日本語...', 400)`も同じ理由で落ちる**
  （こちらはエンコード時）。MockClientの応答には必ず
  `headers: {'content-type': 'application/json; charset=utf-8'}`を付ける。
- **通信の再試行はGETだけにすること**：POST/PATCH/PUT/DELETEは、サーバーへ
  届いたあとで応答が失われた場合に二重投稿・二重通報を起こしうる。
  投稿APIはworkId=youtubeVideoIdの冪等キーで守られているが、通報のように
  冪等でないものもあるため、層としては一律で投げ直さない方針にしてある
  （`_sendWithRetry`の`retries`引数）。GETでも4xxは投げ直さない
  （何度やっても同じため）。
- **ダイアログ・ボトムシートは「開いた状態」を撮って目視すること**：
  ルート単位のスクショ監査は1ルート1状態しか撮らないため、
  `showDialog`／`showModalBottomSheet`／`showMenu`（lib配下に204箇所）で
  開く画面はほぼ検証されない。`test/dialog_screenshot_audit_test.dart`が
  26ルートを巡回してモーダルを1枚ずつ`build/dialog-screenshots/`へ焼く
  （中身はタップせず必ずpopで閉じるので、確認ダイアログでデータは壊れない）。
  **テストが緑でも見た目の不具合は残る**：この監査で
  「ジェスチャー選択シートが77pxオーバーフローして下の選択肢を選べない」
  「FilledButtonのラベルが端末標準フォント」の2件が実際に見つかった。
  なお`showModalBottomSheet`は既定で画面高の9/16（360x760で約427dp）までしか
  取らない。**件数が可変の一覧を出すシートは必ず
  `lib/widgets/scrollable_sheet_body.dart`の`ScrollableSheetBody`で包むこと**
  （SafeArea＋SingleChildScrollView）。包み忘れると下の項目が縞模様で潰れて
  選べなくなる。クイックツールの「追加」がブラシ15件で**654px**
  オーバーフローし、登録できるブラシが数件に限られていた。
  `test/bottom_sheet_scrollable_test.dart`がソースを走査して再発を防ぐ。
  「今は入りきる」は保証にならない（組み込みブラシは実際に後から増えた）。
  この走査は`for (final … in …)`（分解する形も含む）と`...list.map(`を
  見る。以前は前者しか見ておらず、`...folders.map(`で並べていた
  「フォルダへ移動」のシート（プロジェクト詳細・キャンバス）の包み忘れを
  見逃していた（30件で1417pxはみ出した）。
- **作品の複製の名前・フォルダの行き先の一覧は共通の関数で作る**：複製の名前は
  `lib/utils/duplicate_name.dart`の`duplicateProjectName`（複製先のフォルダに
  同じ名前の複製があれば「(コピー 2)」…と番号を付ける。固定の
  「(コピー)」だと2回貼り付けたとき同じ名前が並んだ）。「フォルダへ移動」の
  行き先は`lib/utils/folder_tree.dart`の`folderTree`（親の下に子を名前順・
  字下げ、動かすフォルダとその中は出さない。平らに並べると同じ名前の
  フォルダを見分けられず、自分の中を選ぶと何も起きずに閉じた）。
  複製の複製は「印を1つ外した元の名前」に空いている番号を付ける（`numberedCopyName`、
  ブラシ・トーン・スタンプ・作品・フォルダ・テーマ・サイズ・自動塗り・設定の引き継ぎで
  同じ決まり。「名前 (コピー) (コピー)」にしない、DISC088）。「Sketch (copy 2019)」の
  ように番号の付いた印の形の名前は複製として読む（名前だけでは利用者の数字と区別
  できないため）。ホームの貼り付け（作品・フォルダ・作品一覧のフォルダ）も同じ決まり
  （DISC105。以前は日本語の印を手書きしていた。`home_paste_localized_copy_names_test`が仏語で見張る）。
- **キャンバスのパネルのスクロールする一覧は`.clipListInk()`で包む**
  （`lib/widgets/list_ink_clip.dart`、DISC087）：一覧の行の`ListTile`・`InkWell`の
  選んだ色・ホバーの色は、いちばん近い`Material`（パネルの面）へ描かれるので、
  スクロールで半分隠れた行の色がタブ・ボタン・余白の上にはみ出した（PCの作業画面で
  ブラシの一覧をスクロールすると「ブラシ」のタブが選んだ色で隠れた）。一覧ごとに
  透明な`Material`を1枚置き、行の色を一覧の中に限る（行ごとに置くと選んだ行の縁が
  0.5px薄くなった）。ブラシ・トーン・スタンプ・レイヤー・定規・オニオンスキン・
  フィルター・カラーピッカー・早替えツール・ツールバー（スマホの横・PCの縦）が
  この形（DISC117、2026-12-02：ツールバー・早替えツールの一覧・フィルターの
  「保存した設定」のダイアログの一覧が、画面・パネル・ダイアログの面へ色を描いて
  いたのを包んだ）。`test/helpers/list_ink_leaks.dart`の`listInkLeaks`が、行の色を
  描く`Material`がスクロールする一覧より軸の向きに長い所を構造から探し、
  `canvas_list_ink_clip_audit_test`（スマホ360×640・仏語・文字1.3倍とPC1280×500で、
  ツールバー・パネル・設定/編集メニューの項目・タイムラインを1つずつ開く）と
  `dialog_screenshot_audit_test`（全ルートのダイアログ・シート・メニュー）が呼ぶ。
  色は面の子より下に描かれるので、一覧の外でも不透明な面（画面の上部バー等）が
  上に重なる所は数えない（画面全体のスクロールは上部バーの下に隠れる）。
  画素の見張りは`test/canvas_panel_selected_row_clip_test.dart`。
- **キャンバスの浮かぶパネル・シートの形（2026-11-24）**：題のあるパネルの見出しは
  `panel_close_bar.dart`の`PanelHeaderRow`（題・操作・×を1行。×の押せる所は48×48。
  ドックでは×を出さず、題も窓の見出しと重なるので出さない〔入切の名前を兼ねる
  オニオンスキンだけ`showTitleWhenDocked`〕）。×だけの行を題の上に置かないこと。
  浮かぶパネルの面は`PanelSurface`のカード（定規・自由変形も同じ。灰色の
  `surfaceContainerHigh`の面を足さない）、レイヤーのパネルはスマホでメニューの
  背景色、ドックで用紙。一覧の行の印はテーマ（`listTileTheme.iconColor`＝補助の
  文字色）に任せ、画面ごとに色を渡さない（差し色は選んでいる行だけ。以前の
  `NeutralListIcons`はテーマが同じ色になったので外した。選んでいないチップの縁も
  テーマの`chipTheme.side`なので、チップに`side:`を渡さない）。設定/編集メニューは「表示・編集・自動化と入力」の3つのまとまりに
  見出し（項目名の始まりの56pxにそろえる）を付けてある。ブラシ・トーン・スタンプの
  名前の無い一覧（ペンのタブ・ドック）は、絞り込みと管理の操作を
  `AssetListHeaderRow(actions:)`で1行にまとめる。線の見本（`StrokeSamplePreview`）は
  描く色が面と見分けにくいときだけ`inverseSurface`を紙にする。ブラシの設定の
  シート（`brush_panel.dart`の`_BrushSettingsSheet`）は、題・保存・今の設定の線の
  見本をスクロールの外に固定し、まとまりを「描き味」→いま使っている方の筆圧→
  「縁取り・折り畳み・反復」→もう片方の筆圧（たたむ）→「ペン先・画像素材」（たたむ）の
  順に並べる（`brush_settings_sheet_layout_test`）。設定を足すときはこのどれかに入れ、
  1つから選ぶ物はラジオの行ではなくチップ（`_choices`）、行の文字は16pxから。
- **キャンバス・タイムラインのパネルの文字と印の大きさ（2026-12-02）**：スライダーの名前と値は
  `LabeledSlider`の既定（13px。色選択・オニオンスキン・色調整・選択範囲の変形・フィルターの値の行もこれにそろえた）、パネルの
  スイッチ・行の名前は13px、案内・補足は本文の12px・補助の文字色（線の色の`outline`を文字に使わない）、
  チップは12px、欄の名前（最近使った色・パレット）は見出しの書体の13px。ダイアログ・シートの一覧の行の
  補足は`ListTile`の既定のまま（11pxで上書きしない。設定/編集メニューと同じ）。12pxより小さい字は
  コマの番号11pxとPCのステータスバーだけ。タイムラインの詰まった行（共通レイヤー・カメラ・演出
  フィルター・エンドカード、`_denseRowHeight`）と素材の列（`_materialTrackHeight`）は文字の倍率で
  高くなり、クリップ・演出フィルター・共通レイヤーの名前は12px。ペンのパネルのタブは12pxで、名前の
  左右の余白を8px（`FitOrIconTabBar.labelPadding`。名前が入るかも同じ余白で測る）にして360pxでも
  名前で出す。浮かぶパネル（`PanelSurface`・レイヤー）の幅は`floatingPanelWidth`（`docked_panel_scope.dart`）：
  基準の幅（多くは280、定規200）を文字の倍率と画面の幅（360pxより広い分の4分の1、最大+120）で
  広げ、画面の幅−32pxまで（スマホ360pxの文字1倍は今までどおり。以前はタブレット・文字2倍でも280で
  名前が「…」になった）。レイヤーの行の目・三点・結合・削除・並べ替えの押せる所は40×40（以前は22×40）で、
  名前の欄が文字の倍率×96pxより狭くなる行の幅では結合・削除を三点のメニュー（名前の変更・複製の
  下）へ移す（`rowActionsInline`）。ブラシ・トーン・スタンプの行（`PresetStrokeRow`）はスマホでもドックと同じ形
  （操作は名前の右、入らなければ名前の下、線の見本は行の幅いっぱい。以前のスマホの形では文字2倍の
  320pxで「Calligraphi / e」と折れた）。ツールバーのボタン（`CanvasIconButton`）の押した色は
  `containedInkWell`＋`StadiumBorder`でボタンの形に限る（以前の輪はボタンより5px大きく、ツールバーの
  面で上下が平らに切れて四角く見えた）。ボタンの間隔はスマホの横のツールバーが44px（2026-12-04に48pxから詰めた）、PCの縦の
  ツールバーは全部のボタンが窓の高さに入る間隔を44pxから36pxの間で選ぶ（`ToolbarWidget.verticalItemExtentMax`・
  `verticalItemExtentMin`。36pxでも入らなければ送る。1280×800の窓で38px）。所有者の依頼・判断、2026-12-04
  「縦並びのツールバーの縦の余白も詰めて」「pcモードは正直スマホサイズではなく液タブや大きなモニターで操作すると
  思うので多少表示が小さくなってもOKです」：PCの画面はスマホの押せる大きさ（48px）に合わせなくてよい。
  ブラシの太さ・不透明度の行（`BrushSizeSlider`）は高さ40px（上下の余白なし。2026-12-04に44pxから詰めた）。48pxと74pxでは
  1280×800の窓で早替え・保存・定規・ヘルプのボタンが太さの行の下に隠れた（`canvas_toolbar_tap_target_test`）。
  同じ行の操作の印は20pxにそろえる（ブラシ・トーン・スタンプの星・検索・管理の操作、色選択のパレットの
  操作、レイヤーの追加の段）。PCのドックの窓の題は見出しの書体の13px（`_dockTitleStyle`、題が入るかも
  同じ書式で測る）、PCのタイムラインの上部バーの三点メニュー・ヘルプは他のボタンと同じ30px・18pxの印。
  押せない`CanvasIconButton`（取り消す物が無い取り消し等）は印を縁取りの色へ6割寄せた不透明な色で描く。
  選択ツールの窓は窓の幅を3列に分けた格子で、1段目の4列目の「選択範囲を反転」は選択範囲が無い間も
  押せない形で出す（`selectionInvertKey`。以前は空いた枠だった。選択範囲があるかをテストで見るときは
  反転の`InkWell.onTap`で見る。出たときに他のボタンが縮んで下の段が動かない。`selection_tool_bar_test`が見張る）、
  「変形適用」はその列まで広げる。参照するレイヤーの切り替えは窓の幅いっぱい（`expandedInsets`。上下の
  ボタンの格子と左右の端をそろえる）で、2つの名前が半分ずつの幅に1行で並ばない幅では印だけ（名前は
  吹き出しと読み上げ）。ボタンの名前のいちばん広い語がボタンの中に入る列の数だけを使う（3列→2列→1列。
  決まった幅だけで決めると、PCの幅600pxの窓のキャンバスで仏語の「Tout désélection…」と切れた）。
  窓に入らない高さでは窓の中でスクロールする。フィルターの一覧は、
  名前の欄が12pxの7.5文字分より狭くなる列の数を使わない（大きな文字では1列）。浮かぶパネルの見出し
  （`PanelHeaderRow`）は、題が操作の横で語の途中で折れる幅では、操作と×を上の行の右端に回して題を
  その下に出す（`ActionBesideOrBelow(actionAboveAtEnd:)`。題は`wordsText`で渡す。「オニオンス / キン」）。
  色選択の「パレット」の欄の名前と操作が1行に入らなければ操作を名前の下へ（`FirstThatFits`）、フィルター
  の設定の保存の2つのボタンは名前の1語が半分の幅に入らなければ1つずつの行、ドックの窓のフィルターの
  一覧の操作・レイヤーの追加の段は窓の幅に入らなければ折り返す・等しく分ける（PCの幅600pxの窓で
  54px・6pxはみ出していた）。
- **ゴミ箱へ移して戻しても、書き出したファイル・共有ファイルの更新日時は変えない**：
  `LocalFileTrashService`はゴミ箱へ写すときと戻すときに元の更新日時を付け直す
  （`_keepModifiedTime`。付けないと戻した時刻になり、更新日時の並びで位置が変わった）。
  書き出した作品がゴミ箱へ出入りしたら`ExportStorage.invalidate`で一覧の覚えを捨てること
  （捨てないと、ゴミ箱のタブから戻したフォルダが起動し直すまで空に見えた）。
  複製の名前（「名前 (コピー 2).mp4」）は印・番号・拡張子を1つのかたまりにして折り、
  日本語の名前は「ー」・小さいかなで行を始めない（`collection_tile_layout.dart`の
  `copyMarkLineText`、`KoreanWordsText(keepJapaneseLineStarts:)`）。
  ゴミ箱の控えの一覧（`LocalFileTrashService.list`）は記録を`Isolate.run`の中で同期に読む
  （画面のisolateで1件ずつ非同期に読むと2万件で十数秒かかった）。同じファイルを移している間は
  `_movingPaths`で2回目を断る（`move`・`moveWorkFolder`・`restore`・`restoreWorkFolder`の全部が
  `_claiming`で同じ印を取る。戻す処理が印を取らなかった頃は、元の場所が同じ2つの項目〔消して、同じ名前で
  作り直して、また消した〕を同時に戻すと、どちらも空いていると見て同じ場所へ写し、後の写しが先の写しを
  消して両方ともゴミ箱から消えた。`local_file_trash_double_move_test`）。
  容量削減の「ゴミ箱」はゴミ箱の作品と、ゴミ箱に出る控えだけ（`listedSize`）を数え、空にすれば0
  （所有者の判断、2026-11-16。写しの途中・記録の読めないフォルダは数えない）。共有で作った
  ファイルは「書き出し済みファイル」。
- **フォルダのゴミ箱は中身ごと（ユーザー指定）**：フォルダをゴミ箱へ移すと
  下の階層のフォルダ・作品も一緒に移り（`ProjectService.moveFolderToTrash`、
  記録は`TrashedFolder`で保存キー`trashed_project_folders`）、ゴミ箱でフォルダを
  戻すと中身もすべて元の場所へ戻る（`restoreTrashedFolder`。親のフォルダが
  無ければ一番上へ）。`trash`はフォルダと一緒に移した作品も含むので、ゴミ箱の
  一覧は`trashedFolders`と`looseTrash`（1件ずつ移した作品）で出し、空にするのは
  `emptyTrash`。フォルダと一緒に移した作品を1件ずつ戻す・消すUIは作らないこと
  （フォルダの記録と食い違う）。古い`deleteFolder`（中身を一番上へ出して
  フォルダだけ消す）は画面からは使っていない。フォルダの複製は
  `duplicateFolder`（中身ごと、名前は`duplicateFolderName`）。
  フォルダの作成・名前の変更は、同じ階層に同じ名前があれば「名前 (2)」…と
  番号を付ける（`uniqueFolderName`、ユーザー指定）。
  フォルダの保存はdev_branchの仕組みに乗せてある：`_queueFolder`で1つずつ
  順に、`_commitFolders`で**保存してから**一覧を変え、失敗は
  `FolderSaveException`。画面は入力を残したまま失敗を出す
  （`FolderDeleteDialog`・`showCreateFolderNameDialog`／
  `showRenameFolderNameDialog`・`ProjectFolderEditDialog`・
  `WorkFolderMoveSheet`）。ゴミ箱へ移すときは先にゴミ箱の記録、次にフォルダの
  一覧を保存し、どちらかが失敗すれば何も変えない（途中で終わって記録だけ
  残ったときは、起動時にフォルダがまだあれば記録を捨てる）。`_queueFolder`の
  中から別の`_queueFolder`の処理を待つと止まる。dev_branchのゴミ箱（2026-10-30
  取り込み）で`restoreProject`・`permanentDelete`もフォルダの列に並ぶように
  なったので、フォルダの処理の中からは`_queueProjectSave(id, () =>
  _restoreProjectNow(id))`のように、列に並ばない中身（`_restoreProjectNow`・
  `_permanentDeleteNow`）を作品の保存の列だけを通して呼ぶこと。お気に入りの
  作品は一括の削除でもフォルダごとでもゴミ箱へ移さない
  （`FavoriteProjectDeleteException`、dev_branchの決まり）。共有タブのフォルダの
  削除（中身は一番上へ）はdev_branchのまま。
  ゴミ箱のカード（作品・フォルダ・書き出したファイル）は、幅が600×文字の倍率より
  狭いと「コピー」「復元」「完全削除」を名前の下の右端（所有者の判断1）、広いと
  名前の右の上下の真ん中に置く。ただし名前の欄が名前の文字15字分×文字の倍率より
  狭くなる幅では名前の下に回す（`ActionBesideOrBelow`の`minTextWidth`、名前に
  よらず決めるのでカードの種類で置き場所がずれない）。折り返した「完全削除」の
  文字も右へそろえる（`TextAlign.end`・`TextWidthBasis.longestLine`）。
- **アプリ内の文言に絵文字を混ぜない（アイコンで表す）**：意味を表す記号は
  すべてMaterialアイコン（`Icon(Icons.xxx)`）を使う。絵文字は端末・OS
  バージョン・フォント設定で字形も色も変わり、同梱フォント
  （Kuramubon・HakkouMincho・Notoサブセット）にも入っていないため、
  周囲の文字から明らかに浮く。過去に素材一覧の「⚠ 不足」とヘルプ本文の
  「更新マーク（❗）」が混ざっていて、前者は`Icons.warning_amber_rounded`
  へ、後者は記号を落として文章だけにした。`test/no_emoji_in_ui_test.dart`が
  7言語のARBを走査して再発を防いでいる（ソースコードのコメント中の
  「→」等は画面に出ないので対象外）。
- **ホーム画面ウィジェットは3種類とも同じ3つの見た目から選ぶ（所有者の依頼、2026-12-02「作品をつくるウィジェットにも
  起動画面のように作品を選ぶという選択肢を追加して、あとは作品広場と起動画面のウィジェットも…全くおなじ選択肢を
  揃えて」「起動画面の色指定のみの時の絵柄はアプリアイコンと同じでOK」）**：`HomeWidgetLook`（テーマに合わせる・
  色を選ぶ・作品を選ぶ）。作品のフレームは種類ごとに選び（`HomeWidgetService.artworkOf`、見た目を色へ戻しても
  覚えておく）、ネイティブへは種類ごとに`look_<種類>`（`artwork`／`design`）と、作品のフレームも意匠と同じ角丸の
  タイルいっぱいに敷き（縦横比のまま、はみ出す所は切る）、下の左右の真ん中に影を付けた文〔起動画面はアプリ名の
  書き文字、ほかはタップで開くものの印と名前〕を置いて焼いた画像（`renderArtworkWidgetImage`、`artworkImage…_<種類>`、
  縦横比ごとに3通り）を渡す（所有者の依頼、2026-12-02「…他の選択肢と同じく角丸に」「ウィジェットの領域いっぱいに
  その画像を表示…文字は左右中央下側に縁取り付きで…起動画面のウィジェットは…NIARIMという文字を下側に」。
  `RemoteViews`ではテーマの色の角丸を作れない）。文の影はくっきりした縁取りにしない（所有者の依頼、2026-12-04
  「縁取りはくっきりさせるんじゃなくてキャンバスモードに表示されているツールアイコンのように影をつける感じに」）：
  色はツールアイコンの縁取りと同じ決め方（`ArtworkWidgetDesign.shadowColorFor`＝`CanvasIconButton.outlineColor`）、
  形は周りの薄くぼかした影と少し下へずらした影（`shadowsOf`。書き文字はぼかした絵を敷く）。設定の画面の見本も同じ。フレームを焼けない種類（作品がゴミ箱にある等）は
  選んだ作品を覚えたまま色の意匠で表示する。起動画面ウィジェットの意匠はアイコンと文言の代わりにアプリアイコンの
  モノグラムとアプリ名の書き文字（`ShortcutWidgetLogo`、起動画面のロゴと同じ絵）。3種類とも`NiarimWidgetProvider`
  （`NiarimWidgetProviders.kt`）が見た目でレイアウトを選ぶ。意匠の画像はこの起動の中で同じ中身なら焼き直さず
  （`_bakedSignatures`）、フレームを表示している種類の意匠は焼かない。作品・フレームを選ぶ画面は`?kind=`で種類を
  受け取る。`home_widget_service_test`・`home_widget_artwork_picker_test`・`home_widget_artwork_tile_test`が見張る。
- **`RemoteViews`ではグラデーション背景も同梱フォントも使えない**：
  ホーム画面ウィジェットの「作品をつくる」「作品広場」は、起動画面の
  2つの導線ボタンと同じ意匠（角丸＋2色グラデーション＋影＋Materialアイコン
  ＋見出しフォントKuramubon）にしてあるが、これは**アプリ側が1枚のPNGへ
  焼いて渡している**（`lib/services/shortcut_widget_renderer.dart`）。
  `RemoteViews.setInt(..., "setBackgroundColor", ...)`は単色しか受け付けず、
  `GradientDrawable`はリソースに静的に書いた色しか使えず、`setTypeface`は
  assetのフォントを読めないため、ネイティブ側だけでは再現できない。
  ネイティブ（`widget_shortcut.xml`）は受け取った画像を`fitCenter`で出す
  だけで、画像が無いときだけアイコン＋ラベルの簡易表示へ倒す。
  意匠は**正方形・横長・縦長の3通り**を焼いてあり、Kotlin側の
  `imageKeyFor()`が`getAppWidgetOptions()`から読んだマスの縦横比で
  選ぶ（横長だけアイコンと文字が横並び）。**`onUpdate`はリサイズでは
  呼ばれない**ので、`onAppWidgetOptionsChanged`を実装しないと横長へ
  広げても正方形の画像が中央に残ったままになる。判定のしきい値はDart側の
  `shortcutWidgetShapeFor()`と二重管理になるが、
  `test/home_widget_cell_size_test.dart`がKotlinのソースから実際に値を
  読んで一致を検証しているので、片方だけ変えると落ちる。
  **起動画面のボタンのデザインを変えたら、レンダラー側の定数
  （`ShortcutWidgetDesign`）も必ず一緒に変えること**。一致は
  `test/home_widget_shortcut_design_test.dart`が、本物の起動画面を
  レンダリングした画素と焼いたPNGの画素を突き合わせて守っている。
  なお文言もこの画像に焼き込まれるため、Androidの文字列リソースではなく
  **アプリ内の表示言語設定に追従する**（`app.dart`の`_syncHomeWidgets`が
  テーマ色と言語の両方をキーにして焼き直す）。
  起動画面の釣り合いはユーザー指定：**どの画面比率でも導線のボタンを
  アプリアイコン・アプリ名より大きく**（モノグラムはボタンの基準幅の0.6倍、
  PC・タブレットは0.55倍、アプリ名は0.9倍）、PC（DeX）とタブレット（短辺
  600dp以上）は並び全体を画面幅の約8割まで拡大、スマホはボタン150pxのまま
  間隔を最大64px。`test/splash_layout_test.dart`が336通りの全セルで見張る。
- **ポップアップ・トーストの下地は必ず不透明にする**：テーマの色は
  カラーピッカーで透明度まで選べるため、メニュー背景色をそのまま
  ダイアログ等の下地に使うと後ろの画面が透ける。`theme_service.dart`は
  ダイアログ・ボトムシート・SnackBar・カード（カラーピッカーのダイアログの
  本体）の下地を`opaqueOver()`（`color_contrast.dart`）でパネル背景色の
  上へ平たくした不透明色にし、吹き出しの下地になるアクセント色も同様に
  している。Flutter既定のツールチップは**90%の不透明度**なので
  `tooltipTheme`で不透明にしてある。ポップアップへ個別に
  `backgroundColor:`を渡すときも半透明の色を使わないこと
  （`test/popup_opaque_background_test.dart`が、全組み込みテーマと
  わざと半透明にしたテーマで、赤い画面の上に出したポップアップの色を
  画素で見張る）。なおボトムシートの中身に幅の無い`SizedBox(height:)`
  だけを入れるとシートの幅が0になり何も描かれない（テストで踏んだ）。
- **パネル表示中の「外側タップで閉じる」透明バリアは、キャンバスへの
  タッチを全部吸う**：スマホでは`_anyToolPanelOpen`の間、
  `canvas_screen.dart`がキャンバスの上へ全面の`GestureDetector`を敷く。
  そのためパネルからキャンバスを使う機能（フィルターのキャンバス上の
  つまみ、フィルターパネルの「キャンバスから色を取る」）はタッチが
  キャンバスへ届かず、押すとパネルが閉じるだけだった。
  `_filterPanelUsesCanvas()`の間はバリアを`IgnorePointer`で素通しにして
  ある。**バリアを`if`で外すのは不可**：Stackの子の並びがずれて
  パネルのElementが作り直され、編集中のフィルターが一覧へ戻る（実際に
  踏んだ）。同種の機能を足すときはこの判定に足すこと
  （`test/sphere_shading_canvas_e2e_test.dart`が見張る）。あわせて、
  PC/DeXの横に出す編集中のフィルターパネルは`Material(type: transparency)`＋
  `hitTestBehavior: deferToChild`のスクロールで、**何も無い所のタッチは
  下のキャンバスへ通す**（`Card`や既定のScrollableは全面で吸う）。
- **フィルターの調整中は「調整モード」：キャンバスモードの表示を
  隠し、プレビューはキャンバスへ直接出す**：`canvas_screen.dart`の
  `filterAdjusting`（`filter_immersive_policy.dart`の
  `shouldUseImmersiveFilterUi`＝パネルが開いていて、スマホなら常に、PC/DeXなら
  フィルターを1つ選んで調整している間。組み込み・複製・自作のどのフィルターも
  同じ）の間は、上部バー
  （独自のUndo/Redoを持つ）・太さ/不透明度スライダー・ツールバー・
  フレーム一覧を出さず、`FilterPanel(bottomBar: true)`をキャンバスの上の
  フォーカスの窓（`lib/screens/canvas/widgets/focus_mode_menu.dart`の`FocusModeMenu`、
  キー`filter-focus-menu`。下から始まり、動かす・最小化・大きさを変えられる）に入れる
  （Undo/Redoボタンを2か所に出さない、というユーザー指定）。窓の閉じるは
  `focus-mode-menu-close`、一覧の検索・お気に入り・読み込み・フォルダ・並べ替えと
  「一覧へ戻る」は窓の見出しのメニュー（`filter-focus-menu-actions`）にある。選択範囲・
  メッシュ変形（`selection-focus-menu`）・色調整も同じ窓で、窓が開いている間は
  フレーム一覧を隠す（状態は残す）。testでフィルターの閉じる・検索・一覧へ戻るを押すときは
  `test/helpers/filter_focus_window.dart`を使い、窓の下のキャンバスを押す・色を読む所は
  窓の外を選ぶこと。プレビューは別枠ではなく、`FilterPanel.onCanvasPreviewChanged`
  で受けた縮小画像を`CanvasArea.currentLayerPreview`へ渡し、**編集中の
  レイヤーの合成画像だけを差し替えて**描く（レイヤーの画素は適用まで
  変えない）。この間`CanvasArea.lockToolInput`で描画を止め、つまみ以外は
  反応しない。プレビュー計算は`lib/engine/filter_preview.dart`の
  `runFilterPreview`を`compute`で回す純関数で、パネル側は実行中に来た
  要求を1つに畳んで最新だけ描く。調整モードの出入りで画像を破棄し忘れる
  と`ui.Image`がリークするので、`onClose`と`dispose`の両方で捨てている。
  **キャンバスの選択範囲は描画フィルターを内側に限る**：`CanvasArea.
onSelectionMaskChanged`→`canvas_screen`→`FilterPanel.selectionMask`と渡り、
  プレビューは`runFilterPreviewInSelection`、適用は`restrictToSelection`
  （新規レイヤーを作る種類は`clearOutsideSelection`）で外側を元のまま残す
  （`lib/engine/filter_selection.dart`）。眼鏡断層だけは自分の「レンズの範囲」
  （`FilterLensMask`、`canvas_screen`が持ちCanvasAreaとFilterPanelへ渡す）を
  使い、調整中のタッチはつまみより後・描画ロックより前に
  `_beginLensMaskEdit`がペン・消しゴム・バケツとして受ける。範囲の変更は
  `FilterLensMask.edit`でフィルター編集のUndoへ1手ずつ積むこと
  （`test/filter_selection_lens_mask_e2e_test.dart`）。
- **プリズムの「ぼかし量」はガウスぼかしの標準偏差（σ）**：一般的な
  ペイントアプリのガウスぼかしと同じ尺度（ユーザーの参考手順は「ぼかし17」）。
  `applyGaussianBlur`の強さはσの3倍（半径）なので、プリズムは
  `applyGaussianBlurSigma`を使う。半径のまま渡していた頃は同じ17でもぼかしが
  3分の1で、6色の帯が混ざらず縞のまま残った。虹の6色は**形ごと**（つながった
  不透明部分ごと）に割り振るので、1枚のレイヤーに小さな光の筋を何本描いても
  それぞれが虹全体になる。見本は「暗い赤の細い葉の形」を絵の上で使う
  （キャラクター全体にかけると帯が大きな旗のようになり、参考と違って見えた）。
- **フィルターが作る新規レイヤーは`generatedLayerFitted`を通すこと**：縁取り・
  墨溜まり（元の直下）・自動線画（元の直上）の新規レイヤーをそのまま挿入すると、
  クリッピングしている元レイヤーのクリッピング先が新規レイヤーに変わる
  （元が自分の縁取りに切り抜かれる）。`filter_def.dart`の
  `generatedLayerFitted`が元のフォルダを引き継ぎ、直上がクリッピングなら
  自分もクリッピングにする。作る場所はFilterPanel・記録再生・自動操作の
  3か所（`test/generated_layer_clipping_test.dart`）。
  同じ理由で、キャンバスの「現在レイヤーより上」は**全レイヤーの一覧を
  `shouldRender`で絞って**合成すること（部分リストにすると、現在レイヤーへ
  クリッピングしたレイヤーのクリッピング先が見つからず、全面に描かれる）。
- **公式の自動操作プリセットは端末に保存されたコピーが動く**：
  `CustomAutomationService.init`の`_refreshBuiltins`が、編集されていない
  （`updatedAt`が配布時のエポックのままの）公式プリセットを最新の手順に
  置き換え、配布をやめたものを消し、新しいものを1回だけ足す。手順を変えた
  公式プリセットは`updatedAt`をエポックのままにすること（変えると更新が
  届かない）。
  公式プリセットの名前・手順名は保存データでは日本語のままで、**表示時に**
  `lib/utils/custom_automation_labels.dart`が訳す（名前は配布時の日本語名と
  一致したときだけ訳すので、配布名を変えるならそこの対応表も直すこと）。
  手順名は保存された`label`ではなく手順の種類と設定から作るため、テストで
  `find.text(step.label)`を探しても見つからない。`customAutomationStepLabel`
  で表示名を求めること。
- **縦スクロールのスクロールバーはアプリ全体で常時表示（個別に`Scrollbar`で
  包まない）**：`app.dart`の`scrollBehavior: const AppScrollBehavior()`
  （`lib/widgets/app_scroll_behavior.dart`）が、縦スクロールすべての右端に
  つまみを出す（ユーザー指定）。画面側でさらに`Scrollbar`で包むと二重に出る。
  スマホでは表示だけの`AlwaysShownScrollIndicator`を使っていて、Flutterの
  `Scrollbar(thumbVisibility: true)`は使っていない。後者はコントローラーが
  1つのスクロールにだけ付いていることを要求するが、スマホではコントローラーを
  渡していない縦スクロールが画面ごとの`PrimaryScrollController`を共有するため、
  同じ画面に2つあるだけで例外になる。テストで自前の`MaterialApp`を組むと
  この振る舞いが入らないので、本番と同じ見た目を撮るときは
  `scrollBehavior: const AppScrollBehavior()`を渡すこと
  （`test/app_scroll_behavior_test.dart`が見張る）。
- **フィルターでブレンドモードを使うときは`lib/engine/blend_math.dart`**：
  レイヤー合成（GPUの`BlendMode`と一部CPU）と同じ式を純Dartで持つ。
  25種すべてが実際の合成結果と一致することを
  `test/engine/blend_math_test.dart`が照合している。自前で式を書くと、
  同じ「乗算」でもレイヤーで重ねたときと見え方が食い違う。
  不透明度（重み）を掛けて重ねるときは`blendRgbOver`を使うこと。加算だけは
  GPUのPlus（上の色×重みを足す）で、他のモードの「混ぜた色へ重みの割合だけ
  寄せる」とは違う（半透明で加算の方が明るい）。手で`b + (blend − b) × w`と
  書くと加算だけ合成と食い違う。50%でも25種すべて照合している。
- **背景馴染ませのブレンドモードは段ごとに決めてある（ユーザー指定）**：
  光と影はハードライト（「ハードライトにしてください」の指定）、それ以外は
  ユーザーから渡された「背景と人物の馴染ませ方」のチュートリアルどおりに、
  周りの色（環境光）はオーバーレイ、照り返し・色移りはスクリーン、ネオンの
  ような強い有色光（`isGlowingLight`）は加算・発光。影の色は黒や灰色ではなく
  背景の暗い3分の1の平均色を暗くしたもの（`_shadowColour`。ハードライトで
  暗くなるよう明るさ25%以下）。「明るさ・色みを背景に合わせる」
  （`bgBlendToneMatch`、`_matchTones`）は背景より明るすぎ・鮮やかすぎる所を
  背景の範囲へ寄せ、明るさごとに背景の色みへ寄せる（線画の黒は触らない）。
  加算の光を体全体にかけると全身が光るので、強い光は輪郭寄りにだけ当てる。
  **作り直し（所有者の依頼、2026-12-06「背景馴染ませももしもっとクオリティアップ
  出来そうだったら作り直して」）**：（1）光の色は、その方向の標本を明るさの4乗で
  重みを付けた平均の色を、色相を保って明るさ0.62まで（その方向でいちばん明るい
  標本の明るさまで）持ち上げたもの（`_lightColour`。全体の平均や明るい4分の1の
  平均だと暗い壁の中のネオンが暗い青緑になり、暗い紺の方向は持ち上げると偽の
  明るい光になった）。（2）体への光は光源側の半分だけ（`_bodyLight`・`_litFrom`。
  体全体に重ねると白い膜をかぶったように色がくすんだ）、影は今までどおり影側から
  体全体。（3）「素材の保護」が75%（既定）以上なら、暗い線（明るさ0.1以下、0.45まで
  なめらかに）は光・照り返し・回り込みで持ち上げない（`_lineGuard`。線が紫・茶色に
  浮いた）。（4）反対の色みの光で色が灰色にならないよう、元の色の鮮やかさ（明るさに
  対する割合）を保護の平方根×0.9まで残す（`_keepColourfulness`）。（5）以前の
  「色移り」は、輪郭から絵の大きさの4.5%（「影響範囲」まで）の内側に、輪郭の外の
  背景だけを平均した色をスクリーン（強い有色光は加算）で回り込ませるライトラップ
  （外の背景の和は整数のまま行の順に足すので、背景の無い所に丸めの点が出ない）。
  速さ：輪郭の法線は影響範囲の中だけで求め、色だけで決まる値（明るさ・色みを
  合わせた色・保護の係数）は色ごとに1回だけ求めて覚える（ほとんどの色が1回しか
  出ない絵では覚えるのをやめる）。1920×1080で前の版より約1割速い（JITで測った、
  すべての画素が違う色の絵ではほぼ同じ）。見張りは
  `test/engine/background_blend_quality_test.dart`。
  形の内側の向きは距離の傾きを5×5画素で取る（3×3だと扇状の筋が出て、加算の光が
  放射状に見えた）。
  「ぼかし具合」（`bgBlendBlur`）は以前どこでも使われていない飾りのスライダー
  だった（今は色を拾う背景のぼかし）。`test/engine/background_blend_tutorial_test.dart`。
- **テーマ一覧の「使用中」は色で決める（2026-11-24）**：カードのタップは配色だけを
  現在の色へ写す（idは`ThemeService.customCurrentId`）ので、いまの配色と全ての色
  （`_samePalette`：9色＋アクセントの文字・アイコン色）が同じテーマの行に「使用中」
  （`themePresetInUse`。取り込みは丸いチェック、編集中は鉛筆で、鉛筆のキーは従来の
  `themePresetEditingCheck`）と縁を付ける。取り込んだ知らせの「元に戻す」は押す前の
  `current`を`restoreCurrent`で戻す（編集の状態ごと。`theme_adopt_undo_test`）。
- **テーマの文字色と背景色を同じ色にすると詰む（対策済み・壊さないこと）**：
  テーマ・外観設定は文字色・背景色・ボタン文字色・メニュー文字色・選択色等を
  自由に選べ、**ユーザーの色選択は拒否も自動の差し替えもしない**
  （`color_contrast.dart`の方針）。その代わり、読めない組み合わせ
  （`readabilityCriticalPairs`の各組〔警告色×パネル・メニューの背景、警告色の上の文字×警告色も〕がAPCAで|Lc|10未満、1・2・3型色覚の
  模擬でも判定する`isEssentialTextNearlyInvisible`）になったときだけ、
  起動画面の右上へ**テーマ色を一切使わない固定色**のリセットボタン
  （`lib/widgets/theme_rescue_button.dart`）を出す
  （`ThemeService`が判定結果を覚えておく）。判定は救済ボタンを出す目安で、
  文字が読めることの保証ではない。組み込みテーマで救済ボタンが出ないことは
  `test/theme_contrast_rescue_test.dart`が見張っている。
  画面側で`contrastingForeground`を使い、差し色を読みやすさのために黒・白へ
  差し替えることもしない（ユーザー指定、2026-10-23）。ホームのタブの選択中の
  文字とブクマ済みのボタン・読み込み中の表示が差し替えていて、ライトでは
  黒になり、同じ画面の他の差し色（下線・アイコン・他のボタン）と揃って
  いなかったので差し色へ戻した。作品広場のダイアログのボタンと作品カードの
  文字（本文の文字色を差し替えていた）も外した。作品広場の色の役目は
  dev_branchの作り（2026-10-26〜29）が正。
  その代わり、差し色は**「塗り」と「背景の上の文字・アイコン」で別の色**に
  なっている（ユーザー指定の案A）：テーマ・外観の「アクセントの文字・アイコン
  色」（`AppThemePreset.accentTextColor`、未指定なら差し色と同じ）。背景の
  上に差し色で文字・アイコンを描くときは`AccentTextTheme.of(context)`
  （`lib/config/accent_text_theme.dart`）を使い、`colorScheme.primary`は
  下線・FAB・塗りのボタン・進捗表示などの塗りにだけ使うこと。文字・枠・
  浮きのボタン、タブの文字、SnackBarの操作ボタンはテーマで既にこの色。
  画面側で`colorScheme.primary`を文字・アイコンへ直接使っていた約120か所
  （40ファイル）もこの色へ移した（2026-10-24）。`BuildContext`の無い描画
  クラス等では`ThemeService.activeAccentText`を読む。いま`primary`のまま
  なのは塗り（FAB・下線・スイッチ・グラデーション・タイムラインのクリップ・
  円グラフ・進捗表示・フォルダの既定色）と、キャンバスの上に浮かぶアイコン
  （背景がパネルではなく絵なので、塗りと同じ差し色のままにしてある）、
  起動画面・テーマのプレビュー一覧のアプリ名のロゴ（アプリアイコンの下地と
  同じ色にそろえる、ユーザー指定）。オンのスイッチは差し色の通り道に塗りの
  ボタンの文字色のつまみ（塗りのボタンと同じ組み合わせ）。
  新しく文字・アイコンを差し色で描くときも`primary`を直接使わないこと。
  dev_branchは、文字・枠のボタン、ホームのタブ・引き出しのアイコン、作品広場
  などを差し色そのもの（`scheme.primary`）で描き、下地とほとんど同じ色の
  ときだけテーマの色から作った縁取り（`CanvasIconButton.actionShadows`）を
  付ける（2026-10-26〜28）。案Aの色は未指定なら差し色と同じなので両立する。
  dev_branchが作り直した画面（作品広場・テーマの見本一覧・引き出し）も
  背景の上の文字・アイコンは案Aの色にした（ユーザー指定「使われているのなら
  作品広場など他の画面でも使う方向に」、2026-10-30）。縁取りを付けるときは
  `actionShadows`へ渡す前景色も案Aの色にすること（文字は案Aの色なのに差し色で
  測ると、縁取りの要る・要らないを取り違える）。テーマの見本一覧の模型は
  `_ThemeSampleScreen.accentText`で受け取る（模型の中の塗りは`c.primary`）。
  **所有者の判断（2026-11-23）「全部に案Aの色を効かせる」**：背景の上に差し色で
  描く文字・アイコンはどの画面でも案Aの色（ホームの選択中のタブ・引き出しの
  アイコン・お気に入りの星・選択中のゴミ箱の操作・作品広場の検索の切り替えと
  通知のアイコン・報酬/ミッションのアイコン・タイムラインの「移動中」・
  フォントの絞り込み・レイヤーのフォルダ）。塗り（下線・FAB・塗りのボタン・
  進捗・枠・選択の縁・チェック/ラジオ・タイムラインのクリップ・マーカーの色・
  キャンバスや絵の上に浮かぶアイコン）は差し色のまま。
  `test/accent_text_screens_test.dart`が、差し色と別の色を選んだテーマで
  引き出し・ホームのタブ・お気に入りの星・見本一覧・プロジェクト詳細の
  ループを見張る。
  **組み込みテーマ28種は元の配色が正**（所有者の判断、2026-11-24「組み込み28テーマの
  配色は今のままでいいです」で再確認：ライトのテーマで差し色の文字がパネルの背景に
  対してWCAGで1.6〜3.8:1になることを示したうえでの判断。dev_branch、2026-10-28。
  `test/built_in_theme_original_palette_test.dart`が全9色を固定で見張る）。
  Opusのブランチで2026-10-24に見直した配色（塗りのボタンの白抜き・Lcの
  基準・`previous_theme_presets.dart`での版の引き上げ）は、2026-10-30の
  取り込みで取り下げた。保存済みの組み込みテーマはdev_branchの一度だけの
  戻し（`_originalBuiltInPaletteRestoreKey`）で元の配色になる。組み込み
  テーマ・`AppThemePreset.defaultLight`/`defaultDark`には「アクセントの
  文字・アイコン色」を付けない（未指定＝差し色）。
  **テーマ・外観の色は1つ変えたらその役目のところだけが変わる**（ユーザー
  指定「差し色だけ設定変えたら差し色だけ変わるように」、2026-10-24）：
  `ColorScheme.fromSeed`は差し色から面（`surface`・`surfaceContainer*`）・線
  （`outline*`）・反転色・選択色の淡い色・3つ目の色（`tertiary`）まで作るので、
  `_buildTheme`で面と線はパネル背景色と文字色、選択色の淡い色と`tertiary`は
  選択色から作り直し、`surfaceTint`は透明にしてある。差し色から作ってよいのは
  `primary`・`primaryContainer`・`primaryFixed*`・`inversePrimary`だけ
  （`test/theme_accent_only_test.dart`）。`fromSeed`の別の色を新しく使うときは
  どの設定から作るべきかを決めて、このテストの役目の一覧にも足すこと。
  誤りの色（`error`・`errorContainer`）は警告色から、数の印（`badgeTheme`）は更新マーク色から作る。
  **警告色は後から足した10番目の役目**：組み込み28テーマの値は`lib/utils/warning_color.dart`の
  `defaultWarningColorFor`（OKLCHの色相29°の赤、パネル・メニューの背景から離れる向きに明るさを
  たどり、両方の背景と上の文字で|Lc|60以上かつWCAGの比4.5以上・差し色と更新マーク色からΔE*ab 20
  以上になる最初の色）で決めた定数（`test/theme_warning_color_test.dart`が計算し直す）。警告色を
  持たない古い保存・引き継ぎ・書き出したテーマは読むときに同じ決め方で決め、`copyWith`・`toJson`が
  写すのでサービスの上ではほかの色を変えても動かない。テーマ・外観の画面だけは、警告色が決め方
  どおり（`warningFollowsRule`、利用者が選んでいない）ならほかの色を変えたときに決め直す（選択色が
  差し色に付いていくのと同じ。背景を暗くしても読める赤のまま）。元の9色は変えていない
  （`built_in_theme_original_palette_test`）。
  起動画面の導線ボタンのグラデーションは`splashGradientColors`
  （`lib/utils/splash_gradient.dart`）で、ボタンの文字が読めなくなる手前
  （Lc 45）で淡い終点を止める（白抜きの文字が右下で溶けた）。ホーム画面の
  ショートカットウィジェットも同じ関数を通す（テーマの見本一覧は
  dev_branchの作りで、この関数を通していない）。
- **ホーム画面ウィジェットのPendingIntentは`requestCode`を必ず変えること**：
  `NiarimWidgetProviders.kt`の3種のウィジェット（作品／作品をつくる／
  作品広場）は同じ`MainActivity`を起動するIntentを使うため、
  `PendingIntent.getActivity()`の`requestCode`が同じだと**後から作った
  Intentのextraで既存のPendingIntentが上書きされ、3つとも同じ画面へ飛ぶ**
  （AndroidはIntentのextraをPendingIntentの同一性判定に含めない）。
  ルートごとに異なる`requestCode`を渡し、あわせて`niarim://widget<route>`の
  data URIも設定してある。ウィジェットを増やす際は必ず両方を新しい値にすること。
  なお`RemoteViews`は動画再生もWebViewもできない（ImageView/TextView等の
  限られた部品のみ）ので、ウィジェットへ出せるのは静止画だけ。
  タップ後の遷移は`go()`ではなく`push()`（上記のgo/push地雷と同じ理由）。
  ただし作品ウィジェットの行き先は起動画面（`'/'`）＝Routerの初期位置な
  ので、冷たい起動ではそのままpushすると**起動画面が二重に積まれる**。
  `lib/app.dart`側で「今いる場所と同じルートなら何もしない」ガードを
  入れてあるので、新しい行き先を足すときもこの判定を通すこと。
  設定は**アプリ内の設定画面**（`/settings/widget`）に置いている。
  Androidの設定用Activity（`android:configure`）は配置時に一度開くだけで
  **後から設定を変え直せず**、しかも終了時に`RESULT_OK`＋
  `EXTRA_APPWIDGET_ID`を返し損ねると**ウィジェットの配置自体が
  キャンセルされて何も出ない**ため採っていない。
- **一連の操作でしか現れない画面は、操作ウォークスルーのPNGで確認する**：
  ルート単位・ダイアログ単位のスクショ監査は1画面1状態しか撮らないため、
  「ツールを切り替えて→範囲を囲んで→モードを選んで→ドラッグする」のような
  途中経過は一切検証されない。`test/selection_tool_walkthrough_test.dart`・
  `test/theme_settings_walkthrough_test.dart`が本番画面を実タップ・実ドラッグで
  通して各段階を`build/selection-walkthrough/`・`build/theme-walkthrough/`へ
  焼くので、同種の機能を足したらこの形で1本足すこと。実際にこの監査で
  「SnackBarの文字だけ端末標準フォント」を見つけている。
  手順そのものは`docs/AI設計書/30_AI自律動作確認プロンプト.md`に、
  他のモデルへそのまま渡せる形でまとめてある。
  なお**ドラッグ位置はウィジェットの割合ではなくプロジェクトのピクセル座標**
  で指定すること（描画エリアはCanvasAreaの中央へアスペクト比フィットで
  置かれるため割合指定だとずれる）。スマホのキャンバスは画面いっぱいの層で、
  ツールバー・フレーム一覧が畳まれても矩形は変わらない（2026-11-27）が、PC/DeXの
  ドックの開閉では変わるので、座標の基準は操作のたびに取り直すこと。
  バーの下になる所（画面の上下の端）を押すとバーに当たるので、描く位置は紙の
  真ん中寄りにすること。
  ストロークの実画素化も本物の非同期処理なので、1点動かすごとに
  `tester.runAsync`で実時間を進めないと最初の点しか描かれない。

- **投げ縄の「線に吸着」は「領域を選ぶ」方式（経路を寄せる方式ではない）**：
  `lib/engine/lasso_region_snap_engine.dart`の`LassoRegionSnap.select`が、
  バケツ塗りと同じ考え方で絵を領域に分け（紙＝透明か白い所を線で区切った所、
  線より太い同じ色の塗り）、投げ縄の内側に半分以上入る領域を選ぶ。
  **キャンバスの端まで続く領域（絵の周りの紙）は9割以上囲んだときだけ**
  （投げ縄をキャンバスいっぱいに描いても周りの紙は選ばない）。線は選んだ
  領域から線の太さぶんだけ**外側の縁まで**取り込む（ユーザー指定「1個の線画に
  投げ縄がぴったり沿う」）。輪郭から外へ伸びる線は輪郭の所で切れ、投げ縄を
  横切るだけの線は入らない。以前は線を最寄りの領域へ割り振って縁＝線の中央
  にしていたうえ、色を塗った面まで「線」と見なしていたため、塗りのある
  レイヤーでは選べる領域が無く囲んだ形のまま選択され「不安定」に見えた
  （ユーザー指摘）。角まで取り込むため、線への取り込みは斜めの隣も1歩と
  数える。**線の途切れは「途切れた線をつないで塗る」と同じつなぎ方で閉じる**
  （所有者の依頼、2026-12-01「投げ縄選択で線が繋がってないところも凹まないように
  吸着する仕組み…新しく作ったとぎれた線をつないで塗る機能の仕組みを流用してより
  精度高くできませんか？」）：`LassoRegionSnap.joinsFor`が描いてある画素全部を
  インクとして`openStrokeJoins`でつなぎ（線の角度・曲がりのまま延ばす。参照が
  見えているレイヤー全部のときはレイヤーごと、`BucketLayerPixels`）、つないだ所は
  線として扱う（選択は線と同じく外側の縁まで取るので、途切れた所で凹まない）。
  線そのものは太らせない（以前は線を許容幅の半分だけ太らせていて、許容より広い
  途切れは閉じず、線と線の間の細い所〔5pxの帯〕が埋まって選べず、途切れた所が
  弦の内側へ凹んでいた）。「線画の隙間許容」は、つなぎが閉じなかった線の端
  （`openStrokeJoins`の`looseEndsLeft`）のうち、同じレイヤーの別の線が許容幅以内に
  ある端だけを、端の周りの円で閉じる（`LassoLooseEnd.gap`、別のレイヤーの線へは
  閉じない）。0なら何も閉じない。つなぎは絵だけで決まるので、投げ縄を描き始めて
  参照の絵を読んだ時点で裏で求め（`lassoSnapJoinsInIsolate`、`_LassoSnapReference.joins`）、
  離したときの待ち時間は以前と同じ（1080pでAOT約190〜220ms、つなぎは描いている間に
  約90〜230ms）。囲む領域が無いときは`null`＝囲んだ形のまま。`compute`で回すので
  テストは`tester.runAsync`で待つこと（`test/lasso_snap_canvas_test.dart`）。
  ユーザー指定で、旧方式（指の軌跡を線へ寄せる`lasso_line_snap_engine`）は
  削除済み。戻さないこと。
  投げ縄塗りの「囲って塗る」（`LassoFillEngine.fillEnclosed`）も同じ考え方で、
  囲んだ中の**線で閉じた透明な領域だけ**をいくつでも一括で塗る（半分以上
  囲んだ領域を丸ごと。キャンバスの端まで続く領域は9割以上）。投げ縄と絵の
  間の余白は塗らない（以前は投げ縄の内側の透明部分をすべて塗っていた）。
- **「途切れた線をつないで塗る」は塗る範囲を決めるときだけ線をつなぎ、レイヤーごとに判定する
  （所有者の依頼・指定、2026-12-01「トグルでストロークの始点と終点がつながっていないときは自動で繋げて
  塗ることも可能に」「全レイヤー統合ではなくレイヤーごとに判定してください」、つなぎ方は「直線ではなく
  対象のストロークを分析して同じ角度・カーブ度合いでそのまま終点と始点の先をそれぞれ延長して交点まで
  予想して塗る」「重くならないならデフォルトでこうしてください」、半円は「いや、やっぱり半円は円にしなくて
  いいです元に戻してください」）**：
  `lib/engine/open_stroke_join.dart`の`openStrokeJoins`（1枚のレイヤーの線の画素→つなぐ線の画素の
  マスク）。線を細線化（`thinning.dart`の`thinZhangSuen`→`thinGuoHall`、`auto_lineart_engine`と共通）し、
  線の太さほどのひげを外す。線の端ごとに、端から（太さ×10＋10px、24〜72px）の中心線を3つに分けた
  それぞれの真ん中の点を通る円で、終わりの向きと曲がり（ラジアン/px）を読む（画素の段と手ぶれを均す。
  真ん中の点が線から0.35px未満ならまっすぐ、`_endsWith`）。その角度・曲がりのまま先を延ばし（`_Run`）、
  （1）線の端の先（60°以内・線の太さ×3＋4px以内）にある線へ：それがほかの線の端なら両方を延ばして
  出会う所まで（2本の直線は角で出会う）、線の途中なら延ばしてぶつかる所まで、（2）どちらの端もつながな
  かった、端が2つの線のうち、端の間を囲む線（端の間の長さの2乗の0.25以上の面積。半円は入り、まっすぐな
  線・浅い弧・S字は入らない）の両端を延ばして出会う所まで（C字は描いた円のまま閉じる。両方が先に
  キャンバスの外へ出るなら、端まで延ばしてキャンバスの端に沿って閉じる）つなぐ。延ばすのは端の間の
  長さ＋線の太さまで、曲げるのは60°（`_maxTurn`）まで。出会わない・ほかの線の上を通るときは、以前と
  同じくまっすぐつなぐ。**半円は円にせず、まっすぐ閉じる**（両端を半周延ばさないと出会わない。所有者の
  判断で、一度入れた「半円も円に閉じる」〔c990eac2〕を戻した）。ほかの線の上を通るかは、延ばす線自身の
  先（端から線の太さの半分＋6pxまでのつながった画素）を除いて見る（太い線では細線化の端が先より数px
  手前で、自分の先を「ほかの線」と数えて直線に戻っていた）。出会う所は、2本の延ばした線が交わる所、
  交わらなければ延ばした長さに応じて許す距離まで近づいた所（1つの円から読んだ2つの曲がりは少しずれる）。つなぐ線の太さは
  端の線の太さ。点・小さな塗り（線より長くない）・幅32pxより太い面の角はつながない。
  `debugStraightOpenStrokeJoins`でまっすぐのつなぎだけにできる（見本と比べるtest用）。つないだ所は塗りを止め、
  塗った所に接する分は塗る（`joinPixelsReached`。線の無い所に塗り残しの筋を作らない）。絵・線画は
  変えない。自動塗りはパーツの`AutofillPart.joinOpenStrokes`（線画レイヤー1枚ずつ）、投げ縄塗りの
  「囲って塗る」は今のレイヤー（`SettingsService.lassoFillJoinOpenStrokes`と、線とみなす濃さの
  `lassoFillLineGap`〔既定0＝以前の「少しでも色があれば線」〕）、バケツは見えているレイヤー1枚ずつを
  描いた絵（`CanvasArea._visibleLayerPixels`→`BucketFillEngine.joinsForLayers`。レイヤーの画素を押した所の
  色に重ねて許容誤差を超えて変わる所がそのレイヤーの線）で求めてから合わせる。**重ねた絵（`_flattenVisibleLayers`）で
  つなぎを求めないこと**（別のレイヤーの線どうしがつながる）。オフ（既定）は以前と1バイトも同じ
  （`test/engine/fill_join_open_strokes_test.dart`が以前の版で作った塗りのハッシュと突き合わせる）。
  1080pで1枚あたり約0.1秒（AOT、弧300本）・約0.27秒（弧1500本）で、まっすぐのつなぎとほぼ同じ〜+3%
  （離れたC字800個がどれも曲がりで閉じる絵では+16%、約16ms）。設定にせずこのつなぎ方だけにしている。
  2枚のレイヤーで互いにつながらないことの見張りは、1枚ずつでは閉じない2本のL字（2つの角に隙間のある
  四角）で行う。
- **細線化（Zhang-Suen）の結果を数えるときは「隣の画素の数」でなく「隣の線の
  塊の数」で分岐を判定すること**：斜めの線の階段の角の画素は隣が3つあるが
  1本の線。画素数で数えると階段の全部が分岐になり、自動線画の線が細切れに
  なって捨てられた（「とぎれとぎれ」の原因）。`auto_lineart_engine.dart`の
  `_lineDegree`（塊の数、2×2の結び目は分岐）と`_removeRedundantSteps`が実例。
  Zhang-Suenは2×2の塊や小さな点を**丸ごと消す**ので、点（目）は
  `_keepVanishedDots`で残している。
  **素のZhang-Suenは斜めの線を丸ごと消すことがある**：斜め線を2px幅の階段まで
  削ると端の画素は隣が2つになり、それを毎回取り除くので端から線全体を食べる
  （Xの交差で片方の線が消え、45°の線が短くなった）。自動線画はLü-Wangの補正
  （隣3つ以上だけ消す）→残る2pxの階段をGuo-Hallで1pxに、の2段にしてある。
  Guo-Hallを最初から使うと交差・重なりの中心線の位置が変わり、後段の判定が
  崩れた（髪と頭の輪郭の重なりで折れが出た）。`_removeRedundantSteps`は
  上下と左右の両方に隣がある「段の角」だけを消す（線の端を消すと階段の端から
  縮む）。墨溜まり（`ink_pool_engine.dart`）は素のZhang-Suenのまま
  （2段に替えると`ink_pool_sweep_test`の角の形が崩れた）で、線が消えたときだけ
  `_restoreVanished`がその部分の中心線を2段の細線化から補う（インクが中心線から
  線幅より遠い所があるときだけ働くので、普段の結果は変わらない）。直角のX交差は
  細線化で「どの画素も分岐3本にならない小さな結び目」になることもあり、
  `_addKnotJunctions`が周囲2pxの枠を3本以上の線が横切る所を交点にする
  （`test/engine/ink_pool_x_crossing_test.dart`）。浅い角度で交わる細い線は
  細線化で「分かれ目＋短い橋＋分かれ目」になり、遠い方の分かれ目のすぐ先では
  2本がまだくっついている。線を数える輪（`ringDistance`）は**最後の分かれ目
  から**測ること（交点からの距離で測ると2本を1本と数え、片側の狭い角に
  溜まらなかった。線3〜8px・25〜50°の288通り中25通り）。
  逆に、**階段の余分な角を取り除いた後**（`_removeRedundantSteps`の後）は、
  隣が3画素以上なら分岐として扱うこと（`_branchDegree`）。2本の線が浅い角度で
  合流する所は「互いに隣り合う3画素の三角形」になり、塊で数えるとどの画素も
  1本の線に見えて分岐を見落とす。見落とすと分岐の無い線として扱われ、
  内側の線が2画素ずつの断片に切れて点線になった（頭の輪郭と生え際で実際に
  踏んだ）。
- **自動線画は「紙が見えている所は別の線」**（ユーザー指定）：近くに並んだ
  2本の線を1本にまとめない。埋めるのは線の中の小さな白い点（ラフ線幅の
  半分以下の大きさ・3分の1四方以下の面積で、四方を線に囲まれたもの）だけ
  （`_fillPinholes`）。以前は線から「ラフ線幅の半分」以内の囲まれた隙間を
  すべて埋めていたため、頭の輪郭と生え際・首と襟のように近い線が1本に
  なっていた。`test/engine/auto_lineart_continuity_test.dart`が見張る。
  あわせて、Catmull-Romの接線は**その区間の長さの割合**で縮めること
  （`_curveThrough`）。両隣の区間の長さが大きく違う所（閉じた輪の継ぎ目等）で
  弦の半分をそのまま使うと、短い区間が10px近く外へはみ出した。
- **自動線画で2本の線が合流する所は`_separateMerges`が2本に戻す**：細線化だと
  合流した所がY字になり、2本の線が交点へ折れ曲がって真ん中に1本の線が続く
  （ユーザー指摘「ラフのように2本の線が徐々にくっついていくように」）。
  距離変換（`_distanceToPaper`、Felzenszwalbの厳密なユークリッド距離）で各点の
  インクの幅を測り、「3本が出会い、うち2本が75°未満の鋭角で同じ側から来て、
  交点のインクが1本の幅の1.4倍以上」の所だけ、残りの1本に沿って両側へ
  （幅−1本の幅）/2ずらした2本に置き換える（幅が1本分まで細ったら1本に戻る）。
  普通の分かれ道・T字は対象外。生成AIは使っていない（ユーザー指定）。
  ただし、**合流した線が次の交点まで2本分の太さのまま**続く所（頭の丸い下端が
  襟の線の下へ重なる所。2本は交差して一瞬1本になるだけ）は`_overlapping`で
  見分けて対象外にし、`_resolveJunctions`に任せる。ここで2本へ割ると、襟が
  波打ち頭の下端が消えた。
- **自動線画の交点は`_resolveJunctions`がラフの描き方どおりにつなぎ直す**
  （ユーザー指定「イメージそのまま線画の細さを整えるくらい」）：細線化は交点で
  各線を交点へ折り曲げ、重なった2本を真ん中の1本にする。各線を交点の曲げが
  始まる所まで戻し、最もなめらかに続く組（曲がり110°まで・インクの内側を
  通る）から順に3次曲線でつなぐ（Xは2本の直線のまま、襟は直線、頭の下端は
  円のまま襟の下を通る）。重なりの真ん中の線は、つないだ線が8割以上覆うとき
  だけ捨てる。その後`_evenOut`（線幅の半分のσでならし、40°以上の角は固定）と
  `_keepShape`（Douglas–Peucker）で手ぶれのぐにゃぐにゃを消す。
  太い線の角は細線化で平らに削れるので、`_restoreCorners`は**角から離れた
  まっすぐな腕どうしの向き**で曲がりを測る（角の近くで測ると平らな底のぶん
  緩く見え、98°のV字が直されず2.5px浅くなった）。目のような点は
  `AutoLineartPath.dotRadius`でラフの点の大きさのまま塗りつぶす。
  `test/engine/auto_lineart_fidelity_test.dart`がキャラクターのラフで
  （頭が丸いまま・襟が直線・目が塗りつぶし・線がラフのインクの外へ出ない・
  Xの交差がどの画素の並びでも2本の直線）を見張る。
- **自動線画で2本の線が1本のインクの帯になって並ぶ所（頭のすぐ外側を沿う
  髪の輪郭）は、帯を左右の「辺の線」に分ける**（ユーザー指摘「ラフでは髪の
  右側が頭より外側に飛び出しているのに一体化している」）：`_resolveJunctions`は
  帯の両側のインクの縁から線幅の半分内側に2本の線を引き、帯の両端に入る線を
  **両端まとめて**割り当てる（入る線＋辺の線＋出る線が一番なめらかな曲線に
  なる組、`_smoothFitError`）。端の線の向きで1つずつ選ぶと、2本が1〜3pxまで
  近づく髪の先端で決まらず、髪と頭が帯の中で入れ替わった。帯の端は前髪など
  他の線のインクで太るので、辺の線は「2本だけが並ぶ最長の区間」に限り、
  2つの帯が出会う所（口が襟に触れて帯が途中で切れる所）は帯ごとに決めない
  （`contested`）。
- **自動線画の斜めの交差の真ん中は「2本が重なった線」として扱う**：浅い角度の
  Xは細線化で「交点＋短い線＋交点」になり、各交点で2本が鋭角に合流するので
  `_separateMerges`が合流と見なして割り、4本の腕が切れていた（15°〜60°の
  すべて、以前から）。両端で他の2本が外向きに離れていく短い線
  （`_crossingArms`）は割らずに重なりとして扱い、帯の辺の線にもしない（間隔が
  真ん中で最小になり両側で開く、短い帯なら向こう側の線へ続く方がまっすぐ）。
  つなぐ組の費用は交点での向き（`mismatch`）＋その先6線幅のなめらかさ
  （`runsOn`の15倍）：交点だけでは、触れ合うだけの2本（髪の輪郭が頭に触れる
  所）と交差する2本がどちらも同じようになめらかに続いて見分けられない。
  `mismatch`は曲率つきとまっすぐの延長の近い方（画素の階段で出た曲率を広い
  交点の先まで延ばすと、まっすぐな線が別の線へ曲がった）。線の端の向き
  （`_headingAtCut`）は、6線幅で見てまっすぐなら直線の当てはめ（2次曲線の
  端での傾きは階段で最大20°ぶれる）、¾px以上曲がって見えるときだけ3線幅の
  2次曲線。交点どうしをつなぐ線幅0.7倍以下のくびれ（口の下が襟に触れた所）は
  線ではないので描かない。**交差のテストは端の距離でなく全点が自分の
  ストロークの上にあるかを見ること**（V字2本に折れても端の距離はほぼ同じで、
  実際に見逃した）。`auto_lineart_fidelity_test`が髪と頭・前髪の先端・
  15°〜60°の交差を見張る。
- **自動線画の太いペン（線幅10px前後）で踏んだ3つ**：(1) 2本の線の間に細い
  紙の隙間が残ると、その内側の線は両端が太い交点の短い線になり、両端から
  「曲げが始まる所」まで戻すと線が残らない。戻し幅は両端の比で分け合って
  両端ともつなぐこと（片方の端を捨てると線が途切れ、隙間の端に「く」の字の
  フックが出た）。(2) `_separateMerges`は、合流して見える2本の一方がすでに
  2本分の太さ（髪と頭が並ぶ帯）なら割らない（割ると帯が辺の線に分けられず、
  髪と頭が真ん中の1本になった）。(3) 口の底が襟に押し付けられると、線1本より
  太いインクの短い線が口から襟へ渡る。両端で残りの2本がそのまま通り抜けて
  いて、この線が真横に渡るだけなら線にしない（`_bridgesAcross`）。円を並べて
  描くテストのラフでは(1)が再現しなかった（キャンバスと同じアンチエイリアスの
  線で初めて出た）ので、太いペンのテストは`_penRough`で描くこと。
- **太いペン（ラフ線幅と同じ12px前後）が口のような線の折り返しを別の線（襟）に
  押し付けた所は`_unpressTurns`が丸い曲がりに戻す（2026-12-04）**：細線化は押し付けた
  曲がりの両側をV字にし、その先から押し付けた線へ短い線（茎）を出す。`_resolveJunctions`は
  茎で2つの交点を1つにまとめ、両側を交点から戻しきって何も残らず、口がV字のまま襟へ
  つながり、襟の帯もそこで2つに切れて襟の右半分が消えた。線幅より短い線で結ばれた交点の
  場所で、ほぼ反対向きに通り抜ける2本（cos < −0.7）の片側へ2本がはっきり離れていくとき、
  その2本の間の紙（口の内側）から距離変換を取り、紙から(線幅+1)/2の等高線をたどって曲がりの
  道にする（インクに残る曲がりの縁は内側だけなので、そこから線の半分内側）。紙が尖っている
  （角を押し付けた）・道が遠回り・インクの外へ出るときは何もしない。茎は消し、2つに分かれた
  通り抜ける線は1本に戻して（茎へ曲げられた所は真っすぐつなぎ直す）`_RawPath.pressedBy`を
  持たせ、帯の辺の線を作るときは曲がりのインクが重なる側の縁を測らず、両側の測れた所の間を
  直線で補う。働かない絵は1ビットも変えない（`auto_lineart_speedup_identity_test`、変えたのは
  12pxの人物の2件だけ）。見張りは`auto_lineart_fidelity_test`の10〜13pxのペンの口・襟・頭の底。
  16px以上では頭の底がまだ消える。
- **自動線画のプレビューはキャンバスの大きさで解析し、適用はプレビューの線を描く
  （2026-12-04）**：以前はプレビューだけ長辺150pxに縮めて解析していて、手で
  動かした点はその粗い線のまま適用され、動かさなければ適用だけ別に解析し直した。
  今は`filter_panel.dart`がレイヤーをキャンバスの大きさで1回読み
  （`_autoLineartSource`）、ラフ線幅ごとに裏のisolateで解析する
  （`analyzeAutoLineartInIsolate`、`_analyseAutoLineart`）。プレビューと適用は同じ
  解析を待ち合わせ、待つ間に別のラフ線幅を選んだ解析はプレビューに使わない
  （最新だけ）。解析中はプレビューの右上に小さな印（`auto-lineart-analysing`）。
  適用は、読み直したレイヤーの画素が解析したものと同じなら、その線（手で動かした
  点もそのまま）を`renderAutoLineartInIsolate`で描く（違えば今までどおり解析し直す）。
  制御点はキャンバスの画素の座標なので、オーバーレイ・点の編集はグラフの大きさ
  （`graph.width`）で写すこと（決まった大きさで割らない）。エンジンを速くするときは
  結果を1ビットも変えない（`test/engine/auto_lineart_speedup_identity_test.dart`が
  元の書き方と解析の指紋で見張る）。見張りは`test/auto_lineart_full_size_preview_test.dart`。
- **自動線画の角は、インクの外側の縁から測って角のまま描く（所有者の指摘、2026-12-04「ブラシが太いと
  角があるストロークでも丸みを帯びたカーブになっている」、方針「アウトラインから角度がある程度求められる
  はず」）**：細線化は太い線の角を内側で平らに・丸く削る。以前の`_restoreCorners`は細線化の中心線の
  腕を延ばして角を戻していたが、約69°より緩い角は戻さず、腕の長さと動かせる量をラフ線幅で決めていて、
  戻した角も後の`_evenOut`（線全体のならし）がまた丸めた（ペン6〜24pxで角の点から1〜4px、ラフ線幅12pxに
  太いペンでは最大16px外れ、150°では2本に割れた）。今は`_findCorners`が、腕を細線化の中心線で測った後、
  角のそばでは**インクの外側の縁**（まっすぐなまま角まで続く）で測り直し、2本の外側の縁が交わる所から
  線の半分内側を角の点にする。角とみなすのは、腕がまっすぐ・外側の縁が28°（`_cornerMinTurn`）以上同じ
  向きに曲がる・インクがその角の点まで腕の半分の深さで届くときだけ。曲線（腕がまっすぐでなく、遠くで
  測るほど曲がりが増える）と、丸く曲げて描いた線（インクが角の点まで届かない）は丸いまま。角の点は
  `AutoLineartPath.corners`に残し、ならし（`_evenOut`・`_keepShape`）は角と角の間ごとに行い、描く
  （`_curveThrough(corners:)`）ときも角で曲線を切る。手で点を足す・消すときは`corners`の番号もずらす
  （`auto_lineart_control_overlay.dart`）。鋭いV（細線化で2本の腕が先端で合流する）は`_findMerge`が先端の
  丸い端の真ん中を通る1本につなぎ、先端を角にする（`_RawPath.tips`）。角を探す走査は、両側の腕の向きの
  差が28°の3/4に届かない点を三角関数なしで先に外す（外さなかった点の結果は同じ。1080pの解析は前と同じ
  速さ）。この変更で`auto_lineart_speedup_identity_test`の指紋は15件とも変えた（髪のジグザグ・襟の角が
  角まで届き、落書きの先が線のインクの外へ7〜44px出ていたのが0になった。撮った絵で確かめた）。見張りは
  `test/engine/auto_lineart_corners_test.dart`（30〜150°×ペン6〜24px×ラフ線幅2通り×手ぶれの有無で、
  角の点を1px以内で通る・2.5pxより外へふくらまない・1本の線で両方の腕へ続く。円・弧・S字・丸く曲げた
  線は角を作らず描いた線から外れない。絵は`build/auto-lineart-corners/`）と`auto_lineart_fidelity_test`。
  **鋭いVの先端と手ぶれの角（2026-12-04、残りの手直し）**：（1）150°をペン20pxの手ぶれで描くと、先端の
  約5px下の交点のインクが線1本の1.39倍で合流の基準（1.4倍）に届かず、片方の腕がY字につながっていた。
  交点の先が線の端で、長さが線の幅の2倍以下（細線化が先端へ伸ばす線）なら1.3倍で合流とする
  （`_findMerge`、1.3倍に届かない組はそれまでどおり先に外すので速さは同じ）。（2）ラフ線幅12pxにペン6pxの
  鋭いVは、細線化が先端へ伸ばす短い線を`_pruneBranches`がこぶとして刈り、先が外れていた。交点の反対側へ
  2本の線が75°以内でそろって離れていく線（`_intoPointOfV`）は刈らない。ただし解析する範囲の端（＝キャンバスの
  端。範囲はそれ以外では余白を取る）に触れる線は刈る（インクが端で切れているだけで先端ではない。刈らないと
  落書きの下の端で線が絡まり、所有者に「微妙」と指摘された）。（3）手ぶれの円で両側の腕の曲がりが逆向きに
  打ち消し合い、角になっていたので、腕の曲がりの大きさの和が曲がりの0.4倍を超えたら角にしない。
  `auto_lineart_speedup_identity_test`の指紋は落書き2の1件だけ変えた（2本の線が両方の端の近くで交わる所で、
  2本を1つの角へ曲げていたのが、それぞれ自分の端まで続く）。`auto_lineart_corners_test`は例外を外し、
  ペン6〜24px×ラフ線幅2通り×手ぶれの有無の全部で角の点を通ることを見張る。
- **自動線画の入り抜きは既定で切る（所有者の依頼、2026-12-04「自動線画フィルターはデフォルトでは
  入り抜きオフにしてください。任意で切り替えられる状態にはしてほしいですが」）**：`FilterDef.autoLineartTaper`の
  既定は`false`（フィルターのパネルのスイッチ「入り抜き」で入れると長さのスライダーが出る。長さの既定8pxは
  残す）。公式の自動操作の自動線画の手順も同じく入り抜きなし。前の版が保存した組み込みの自動線画
  （`FilterService.autoLineartFilterId`）は起動のとき1回だけ入り抜きを切り、印
  `draw_filter_auto_lineart_taper_off_v1`（この端末の記録。読めなければ起動が書き直してよい印）を残す。
  その後に利用者が入れた入り抜き・利用者の複製・保存した設定は変えない。スイッチの無かった頃の保存
  （キーが無い）は今までどおり入り抜きあり（`test/auto_lineart_taper_default_test.dart`）。
- **自動線画の線はラフの線の真ん中を通り、自由な端はラフのインクの輪郭まで届く（所有者の依頼、2026-12-04
  「自動線画はラフの線のセンターラインを通るようにしてほしい…アウトラインはあくまでもストロークの流れを見るための
  補助です」「ストロークの始点終点はブラシの太さに合わせた中央位置で線画を切るのではなくラフの線のアウトラインまで
  伸ばすようにしてください」「場所によってセンターととおったり通らなかったりしてるのは」）**：真ん中から外れる
  原因は3つあった。（1）細線化は偶数の太さの線で真ん中の2画素の上・左を残すので、線が半画素上・左へずれ、斜めの
  線は左右に揺れた。（2）`_evenOut`（ガウスでならす）は小さな口のようなきついカーブを内側へ縮め、プレビューの
  なめらかさ（`_smoothPath`）は点の少ない多角形をならすので内側へ寄った。（3）細線化はペンの丸い先の真ん中で
  止まり、端の向きを最後の数画素の弦で読むと、カーブの端は外へ向いた。今は、角を戻した後に`_recentred`が
  点ごとに線を横切ってインクの両側の輪郭（深さ0.5）の真ん中を測り（`_offCentre`。1本の線のインクの所だけ：
  横にもっと深いインク〔交わる・並ぶ線〕がある所、幅が深さと合わない所は測らない）、測った点の間は線に沿って
  補う。測れない長い区間（線が合流・交差する所。線は輪郭から置いている）へは線の幅の半分までしか広げず、
  線の幅で0になる。交点・角・Vの先は動かさない。`_evenOut`は1回ならした線に「ならした線ともう1回ならした線の
  差」を足し戻す（2G−G∘G、カーブが縮まない）が、足し戻す量は1本の線を通る割合（`single`、ぼかしの届く範囲で
  一番小さい値）を掛けるので、合流・交差の所は今までどおり。`_smoothPath`は線の点を通る曲線に沿って並べ直し、
  Taubinのλ|μ（縮めて同じだけ広げる）でならす。自由な端は`_reachOutline`が、端の近くを真ん中へ寄せてから
  3点を通る円の接線（弦ではない）の向きへ、インクの真ん中を保ちながら深さ0.5の輪郭まで延ばす（深さの2倍＋2px
  以内でインクが終わらない端・点は延ばさない）。描くとき（`render`）は自由な端を丸い端の半径（入り抜きのときは
  細い先端の太さ）だけ戻し、描いた線がちょうど輪郭で終わる。あわせて`_pruneBranches`は深さ（`paper`）を
  受け取り、交点から先へ自分の幅の半分より多く出る短い線（交点の先まで描き足した線）は刈らない（太いペンの
  角の先へ伸びる細線化の線は`_spurIsCorner`が見分けて刈る）。速さ：`_resolveJunctions`の「余った線の端を
  まっすぐ延ばして他の線に当たるか」と「重なりの真ん中の線を消すか」は全部の点と比べていたのを、`_PointGrid`
  （4pxのマスに分けた点）で近くの点だけと比べる（結果は1ビットも変わらない）。1080pのAOTで前の版より
  落書き120本で約45%、400本で約75%、人物で0〜6%速い。`auto_lineart_speedup_identity_test`の指紋は15件とも
  変えた。見張りは`auto_lineart_continuity_test`の「a line's free ends reach the outline」（太さ6〜20px×0〜90°で、
  解析の線の端と描いた線の端〔入り抜きの入切とも〕がインクの輪郭から1〜1.5px以内）と`auto_lineart_fidelity_test`。
  **重なる所の真ん中（同日の2回目）**：（1）太さが1.4倍以上違う2本が合流する所（太いペンの線に細いペンの線が
  入る）は、以前は合流と見なさず、細線化の1本（2本の間）のままだった。今は合流した先のインクが太い方の線の0.85倍
  以上の幅で続けば合流として2本に戻し、2本はそれぞれ自分の太さの半分だけインクの自分の側の縁から内側を通る
  （`_findMerge`の`sideOffsets`）。合流の先が細い（帯が線の先に当たる所）ときは今までどおり合流にしない。
  （2）2本が1本のインクの帯になって並ぶ所の辺の線（`_resolveJunctions`）は、帯の両端で帯から出る線の太さを
  左右別々に測り（`sideWidths`）、それぞれ自分の太さの半分だけ縁から内側に置く。**どの帯を2本に分けるかは
  今までどおり絵全体の線の太さで決めること**（左右の太さで決めると、線がこみ合った所で帯を余分に分けて線を
  落とした）。（3）`_findMerge`はまとめるたびに全部の交点を調べ直すので、「まとめられない」と決めた交点は、
  その答えを決めた線（交点の3本と、その先の交点にある線、同じ物かで比べる）と一緒に覚えて使い回す
  （`misses`。`_crossingArms`が全部の線を見るので、使い回さないと落書き400本で約1.5倍遅くなった）。
  `_findMerge`が新しく別の線を読むようにしたら、覚える線にも足すこと。落書きの試験の絵で、真ん中から2px以上
  離れた所は重なり13.6→12.7%・端10.5→10.1%・画面の端6.9→6.8%・自分に重なる所6.4→6.3%、人物の絵の出力は
  変わらない。
  **きつい折り返し（ヘアピン）の先（同日の3回目）**：ストロークが自分の上へ折り返す所では、両側のインクが
  曲がり目でつながり、細線化は曲がり目をインクの塊の真ん中（ペンが回った所より内側）で回る。`_reachTurns`
  （`_recentred`の後）が、線の幅の1.5倍前後の向きが100°以下で、その範囲でいちばん鋭い点を、外向きにインクの縁
  から線の太さ（1本の所のインクの幅の中央値）の半分の所まで動かし、前後の線の太さの1.5倍の範囲をなだらかに
  寄せる。動かすのは1px以上・線の太さ以下のときだけで、外向きにもっと深いインク（ほかの線）があれば動かさない。
  角・交点の点は動かさない。向きは、ほとんどの点で100°よりはっきり広いので逆余弦を求めずに飛ばす（結果は同じ）。
  あわせて`_keepVanishedDots`（細線化で消えた点を戻す）を型付きの配列の1回の塗りつぶしにし、出力を変えずに
  約2倍速くした（新しい手順の時間を差し引いても全体で速い）。**この塗りつぶしの8方向を1つずつ書き並べると、
  Dart VMのJIT（`flutter test`・`dart run`）が落ちた**（segmentation fault。AOTでは動く）。ループのまま書くこと。
  落書きの試験の絵で真ん中から2px以上離れた所は1本だけの所0.7→0.2%・端10.1→9.8%・画面の端6.8→6.4%・重なり
  12.7→12.4%、人物の絵の出力は変わらない。
  **残りの外れ（同日の4回目。調べただけで、コードは変えていない）**：落書きの試験の絵に残る外れは、（1）太さが
  最大3倍違う2本が1つのインクの帯に溶け合った所（インクからは細い2本か太い1本か決まらない）、（2）帯の先が
  画面の端・3本目の線との交点・Vの先で終わる所、（3）細いヘアピンが別の線と交わる所。帯を帯の線の太さで2本に
  分ける版を2通り試した（帯から出る線の太さを、帯と同じほど太い線を除いて測る／2本かどうかの判定に帯の線の
  太さを使う）。どちらも重なりの外れが12.4→13.6%に増えた（分けた後の交点で、つなぐ相手を取り違える所が増える）
  ので、上の「絵全体の線の太さで決める」を変えないこと。
- **ドット絵の色の限り方（`pixel_art_engine.dart`）**：色を限るとき、フィルター
  （描画・演出・プレビュー＝`applyPixelate`の既定`dither: true`）は**規則的な
  ディザリング**（4×4のBayer、Yliluoma式で最大3色）で元の色に近づける。誤差拡散に
  しないこと（アニメーションのフレームごとに模様が動いてちらつく）。2色だけでは
  作れない色が多い（6色の原色で明るい肌色は白・黄・赤の3色が要る）。混ぜ方の数は
  色の差（CIELAB）を最小にして決め、点どうしの明るさ・色みのばらつきの手間は
  「どの組を使うか」の比較にだけ足すこと（数の決定に混ぜると、全部の混ぜ方が
  目立たない側へ1段ずれた）。1色で差10以内なら混ぜず、それ以上も1色の差の
  5〜8割まで縮むときだけ混ぜる（明るい空が白黒の市松、顔にそばかすになった）。
  3色の割合は線形光の最小二乗を起点に、1点ずつ移す山登りで決める（最小二乗の
  周り±1だけだと良い組が選ばれず、紫の服が赤・青・緑の点になった）。
  隣と色がはっきり違うドット（輪郭）は「輪郭でない最も似た隣」の混ぜ方を使い、
  無ければ1色（混ぜると輪郭沿いに第3の色の点が散った）。ブラシのピクセルモードと
  スタンプは`dither: false`で従来どおり1色。ドット絵フィルターには入切の
  スイッチがある（ユーザー指定）：描画フィルターは`FilterDef.pixelDither`、
  演出フィルターは`EffectFilterInstance.pixelDither`（.niaproの`pixelDither`）。
  どちらも既定はオンで、項目の無い古い保存データもオンとして読む。色を限らない
  （`PixelColorMode.none`）ときはスイッチを出さない。演出フィルターの複製
  （`timeline_screen.dart`の`_duplicate`）は項目を1つずつ写すので、項目を
  足したらそこにも足すこと。色数指定の色は「最も離れた色から
  順に」ではなく、そこから重み付きk-means（見た目の差）で絵の多くを占める色へ
  寄せ、最後に実在の色へ合わせる（最遠点だけだと肌色の顔が端の色でベタ塗り
  になった）。`test/engine/pixel_art_dither_test.dart`が見張る。
  **ドットの色はブロックの単純平均にしないこと**：目・口のような小さな暗い
  特徴は、8pxのブロックの4分の1程度しかなく、平均は肌色よりわずかに暗い
  だけになる。見た目の近さ（CIELAB）で色を選ぶと肌色になり、顔が
  のっぺらぼうになった（ユーザー指摘。RGB距離だった頃は偶然ピンク等に
  なって残っていた）。`_keepDetails`（Weber et al. 2016の詳細保持縮小）で、
  各画素を「そのドットと周り8ドットの平均色」からの距離で重み付けして
  ドットの色を決める（指数1。0.5では口が消えた）。広い面の色は周りと同じ
  なので軽く、浮いている特徴が重くなる。`test/engine/pixel_art_details_test.dart`
  が4通り（パレット／色数×ディザリング入切）で目と口が残ることを見張る。
  **細い線（変換後に2.5ドット未満）は中心線から描き直す（所有者の依頼、2026-11-25
  「ドット絵フィルターも直してください」）**：`lib/engine/pixel_art_lines.dart`の
  `PixelArtLines`。ブロックの色で描くと、細い線は真ん中を通るドットが濃く2つにまたがる
  所が中間の色（数珠つなぎのまだら）、少しかかるだけのドットが薄い色で残り（斜めの段
  ごとのL字の点。斜めの2×2に中間の色を足す`_middleColor`も1ドットの斜めの線の横に
  点を足した）、太さが位置で1〜2ドットに変わった。今は、細い形をトップハット（白い紙の
  上の明るさの「閉じる」と透明なレイヤーの不透明度の「開く」、窓は2.5ドット）で取り出し、
  細線化して分かれ目と端の間の線に分け、各画素で線を横切る断面（インクの重心と合計）で
  中心と幅を測る（画素を最寄りの中心線へ割り当てた重心は斜めの段ごとに1画素ずれ、線が
  ジグザグになった）。太さは線ごとに1つ（幅÷ドットを丸めた1か2。太さの近い線は
  まとめて同じドット数：1本ずつ丸めると1.5ドット付近で1と2に分かれた）、色も線ごとに
  1つ（芯の画素の色。そのドットは混ぜずに最も近い1色、`_middleColor`もかけない）。
  中心線は1/16画素に丸めてからドットへ写し（偶数の太さは格子の交点）、L字の角は
  「中心線が通る長さの短い方」を取る（たどる向きによらない）。1ドットの間に60°より
  大きく曲がる所（四角の角）は手前と先の延長の交点へ戻し、L字でも残す。分かれ目の
  位置は集まる線の中心線の交点（細線化の分かれ目の画素だと半画素ずれ、境目で交わりの
  ドットが抜けた）。描き直した線のインクと線から（幅の半分＋1.5画素）以内はほかの
  ドットの色から外す（塗りの縁を囲む線の紙側のぼけはインクとして測れないことがある）。
  **今まで通りのドットにするもの**：線とほぼ同じ暗さ（不透明さ）の塗りに触れる線
  （塗った形のとがり・つなぎ目、同じ色の塗りへ続く線）、根元が1.5ドット以上ある短い
  とがり（分かれ目の側は塊で広く測れるので外して測る）、分かれ目から突き出た太さほどの
  長さの枝、どこかがそれらの小さなまとまり（アイコン）、形の一部にしかつながらない短い線
  （矢印の軸）、両側や端の先が地でない線、1ドットより密な模様（周り7×7ドットの半分超が
  線、その端の線も）、分かれ目に7本以上集まる網、線の形が絵の4分の1を超える絵。
  形の判定を線画の分かれ目に広げると、回転するアニメーションのコマによって分かれ目の
  周りだけ今まで通りのまだらに戻った（実際に踏んだ）ので、分かれ目にほかの描き直す線が
  あれば広げない。細い線の無い絵では、線の描き直しは何も変えない（`find`がnullを返し、
  描き直さない道筋だけを通る）。ブラシの
  ピクセルモード（`squareBlocks: false`）と1画素のドットは描き直さない。スタンプは
  塗った形の絵なので描き直さない（`applyPixelate(redrawLines: false)`）。8px以上の
  ドットは縦横1/⌊ドット÷4⌋（最大1/4）に縮めた絵で解析し（1080pで2〜4倍速い）、
  線の色は元の絵の芯の画素から取る。`test/engine/pixel_art_lines_test.dart`が1色・
  L字なし・太さ・分かれ目・角・アニメーションと、塗り・グラデーション・ディザ模様・
  密な斜線で`find`がnullになることを見張る。
  **線の描き直しの速さ（所有者の方針「機能を保ったまま軽く」、2026-11-27）**：描き直しを入れた版
  （`aa362e4f`）は4pxのドット・1080pの線画で約5倍遅くなったので、出力を1ビットも変えずに速くした。
  モルフォロジー（`_Morph`）は縦横それぞれ、窓の長さを倍々にした最大・最小を重ねて求め、8画素ずつ
  64ビットの整数にまとめてバイトごとに比べる（絵の端で切れる窓の画素だけ1つずつ。van Herkの処理より
  命令数で約3分の1。乱数の絵12000通りをvan Herkの版と突き合わせた〔作業用のtestで、コミットしていない〕）。元の絵を縮める所と
  明るさを求める所は4バイトずつ読み、欠けていないブロックの平均は表で引く。透明なレイヤーの不透明度の
  「開く」は不透明でない画素の外接矩形を4窓分広げた範囲だけ。インクの割合は表引き（`_ratio`）。
  線の形が絵の4分の1を超える絵はインクを数えた所で打ち切る。細線化は、その段で前に確かめてから
  周りが変わった画素だけを確かめ直す（取り除く画素を決めてから取り除くので結果は同じ）。丸ごと消えた
  形は「取り除いたとき周りが空だった画素」から探す。ドットごとのインクの量は線のインクの画素だけで
  数える。速くするときは`aa362e4f`の版（を名前を変えて写したもの）と、試験の絵・キャラクターの線画・
  塗り・グラデーション・ディザ入切・色数／パレット・ドット2〜16・720p/1080p・アニメーションのコマの
  2092通りで出力を1バイトずつ突き合わせ、AOT（`dart compile exe`）で測ること。
  **色を指定しない（元の色のまま）では、ドットの色は絵に実際にある色（所有者の指摘、2026-11-27
  「ドット数を指定のほうのドット絵、グレーのドットが多くてなんだかぼやけたような違和感がありませんか？
  これってどうしたら解決できますかね？」）**：ドットの画素の（細部の重みの）平均は、2つの面にまたがる
  ドットで絵に無い中間の色（髪と紙の境目の灰色、髪と線の境目のくすんだ茶色、肌と線の境目のくすんだ
  ピンク）になり、少ないドット数でぼやけた縮小写真のようになった。今は`_keepDetails`が、ほとんど1色の
  ドット（乗算済みの値と不透明度のばらつきが`_evenSpread`以下）は平均のまま、ほかは`_CellPaint`で
  画素を同じ色（各色4段・不透明度16段）のまとまりに分け、広い色を種に最大3つの面に分ける。2つの面の
  色を結ぶ線の上の面（アンチエイリアス）は近い方の面へ入れる。面どうしの色が近い（RGBで32未満）・
  面の色の画素がドットの半分に満たない・隣の画素どうしの色がほとんど違う（質感・ざらつき・
  グラデーション）ときは、平均に最も近い実際の画素の色。面に分けたときは、どの面の色も隣のドット
  （決め直す前）へ続くなら広い方の面（細部の重みで選ぶと四角の角が1ドット外へ出た）、隣に無い色
  （目・口・ドットを通る線）があれば細部の重みの2乗の合計が大きい面（1乗だと24ドットで頬の線が
  切れた）で、色はその面でいちばん広い色（なるべく不透明な画素の）。あわせて、色を指定しないときは
  斜めの境目に中間の色（`_middleColor`）を作らない。描き直した線の横の地の無いドットは、近くの
  ドットの色を混ぜずにいちばん多い色にする（`_settleBorrowed`）。描き直した線のドットは線で埋まった
  ドットとして`_blockAlphas`に渡す（線のインクを外した残りで測ると、線の外の縁のわずかなインクが
  頂として残り、48ドットの髪の上・24ドットの襟の角に1ドット飛び出した）。線の中心が境目に沿って
  揺れて隣の行（列）へ1/4ドット未満しか入らない所も前後にそろえる（`_flattenBumps`の`shallow`）。
  色を限るとき（色数・パレット）も、限る前の色が絵にある色になるので、色数の枠が中間の色に
  使われない。`test/engine/pixel_art_existing_colours_test.dart`が、紙の上・透明なレイヤーの上で
  どのドットの色もそのドットの画素の色からΔE 2未満であることを見張る。
  **描き直した線にだま・途切れを作らない（所有者の指摘、2026-11-27「線がだまになっていたり逆に
  途切れたりしている部分って改善できませんか？」）**：サイトの見本（透明なレイヤーのキャラクター・色を
  指定しない・48/24ドット）で、顔の横・あご・襟の線が切れ、髪の縁・肩に2×2の塊とL字の二重のドットが
  出ていた。原因は4つ：（1）線より明るく地より暗い平らな塗り（髪・服の影）が線のそばでインク半分ほどに
  測れて線の形に入り、線と塗りが1つの太い形になって中心線が塗りの中を通った、（2）線と同じ暗さの細い
  縁取りに触れるだけの線を「塗った形の一部」として描き直さなかった、（3）線の横の塗りが線より明るくても
  「地」と見なさず、2つの塗りの間の線（肌と服の間のあご）を描き直さなかった、（4）線のインクを外した
  残りが少ないドットが消え、線と塗りの間に穴が開いた。今は：線の形（`lineShape`）はインクが芯ほど濃い
  （`_fullInk`以上）画素と、周り3×3と明るさ・不透明度が`_minDark`以上違う画素（線の縁のアンチ
  エイリアス）だけ。断面（`_section`）は線の形の外の画素を半分未満のインクとして数え、ほぼ平らな
  インクが3画素続いたら止める（影の塗りの中へ伸ばさない）。暗い線か不透明な線かは芯の画素の多数決。
  「塗りに触れる」は、触れた所のさらに先（線の幅＋1）も同じ暗さで、その周り8方向の5つ以上も同じ暗さの
  広い面のときだけ（`_touches`・`_wideBody`）。地には、芯よりはっきり明るい（`_sideContrast`）線の形
  でない塗りも入れる。中心が芯より明るい線（影の塗りの中を通る中心線）は、そばに描き直す暗い線があれば
  描かない（`pale`）。同じ2つの分かれ目をつなぐ2本の線（二重に測れた襟）は短い方だけをほかの線と
  つなぐ。線と塗りの間で消えたドット（線のインクも含めて半分以上不透明）は塗りの側の隣と同じにし
  （`_fillBesideLines`）、線の向こう側の色がこちら側へ漏れたドットは反対側の色にする
  （`_closeHolesBesideLines`）。見本・図形・2コマの64/48/32/24ドットの合計で、2×2の塊135→30、
  L字・横の余分なドット1770→690、線のまとまりの数268→170。`test/engine/pixel_art_outline_test.dart`が、
  顔の線があごまで閉じている・肩のほかに2×2の塊が無い・目と口が残る（48・24ドット、紙・透明）、
  円の線がドット4〜16で1ドットの閉じた輪であることを見張る（`3f06ffc2`ではこのうち6件が落ちる）。
  4〜7pxのドットでも縦横半分に縮めて解析する`PixelArtEngine(halfResolutionLines: true)`を入れて
  あるが、切のまま使わない（所有者の判断、2026-11-27「縮めて解析する案は切のままでいいですよ」。速くなるが、
  密な線画の4pxで1ドットの線のいくつかが2ドットになる）。
- **ピクセルモードの線は、ペン先の通る格子点をたどった1画素の線を元に、格子に置いた形で描く
  （所有者の依頼、2026-11-25「ドットがダマにならない、なめらかなピクセル線が描けるように
  してください」「残っている点も全て対応して」）**：以前は普通のブラシと同じく1pxごとに小数の
  位置へ円を置き`dist <= 半径`で塗っていたので、ドットの形が位置で変わり、太さ1は点線、斜め・
  曲線にL字の二重の画素・こぶ、ゆっくり描いた所に震えのジグザグが出た。今の作り
  （`lib/engine/pixel_line_path.dart`と`DrawingEngine`の`_beginPixelStroke`以下）：
  （1）たどり方：`PixelLineWalker`は格子の境目を0.35px越えたときだけ隣へ移り
  （`kPixelLineHysteresis`）、同じ軸で直前と逆へ戻るときだけ0.65px（`kPixelLineReverseHysteresis`、
  ±0.5pxの震えで行き来しない）。`PixelPerfectPath`がL字の角・後戻り・とがりを取り、
  `PixelRunRegularizer`がペン先から16点（`kPixelRunWindow`）の中で、両隣より2以上短い・長い
  ラン（「3・1・3」）を、同じ向きの横の1歩と斜めの1歩を入れ替えてならす（L字を作る入れ替えは
  しない）。それより前の点は確定していて変わらない。点を1つずつ足しても、まとめて足しても同じ
  結果になるように、確定の進め方は点の並びだけで決める（`resolve`は`finish`と同じ手順を写しで
  行う）。輪を閉じて書き始めに沿って同じ向きに進む終わり（はみ出し）は確定させずに待ち、ペンを
  離したら落とす（逆向きに沿う往復の塗りは落とさない）。（2）ペン先：描いている途中は、ペンの
  下の格子点まで必ず描く（`resolve`の`live`。1画素遅れない）。ペンを離すと、進んでいた向きにだけ
  ペンの下まで進む（境目を少し越えて止めた線が1画素短くならず、横の震えで鉤が付かない）。
  まだ変わりうる点は描く前の画素を`_PixelLog`に覚え、次の描き直しでは形が変わった点から先だけ戻して
  描き直す（タイルの色・その線の覆い・`markPaintedPixel`の印・水彩の状態・油彩の絵の具まで戻す。
  取り消しと色の後処理は確定した線と同じ）。（3）太さ2以上の線は、1画素の線を前後3点でならした
  中心線から、線に直角に太さの半分より近い画素を塗る帯（`pixelLineMask`）。どの角度・曲線でも太さが
  そろい（太さ2〜8で±11%以内。以前の十字は45°で0.71倍）、縁にドットを並べたときの段ごとのこぶが出ない。
  45°の線は格子で1列の画素の数が奇数か偶数に決まるので、太さ×√2に近い方へ、45°の近くだけ中心を
  進む向きの左へ0.35px寄せる（閉じた形が崩れない）。両端はその太さのドット（`pixelDotCovers`：
  1＝1画素・2＝2×2・3＝十字・4以上＝円）。（4）偶数の太さは画素の角を格子点にして、ペンに
  いちばん近い角を中心にする（以前は半画素左上）。（5）図形：遊び0でランも整えない。四角形は角の
  画素を残し、角を四角く埋める（中心線もならさない）。楕円は`commitShapePath(ellipse:)`で中点法の
  画素の楕円（`pixelEllipse`、Zingl）を閉じた線として描く（48角形の平らな面が出ない。L字の整えは
  4分の1ずつ同じ向きに行い、対称を崩さない）。（6）縁取りは塗りの形を縁取りの幅だけ広げた形
  （`PixelMask.dilate`、幅1なら縦横の隣の1画素の輪）、横方向の反復はそれぞれの線をペンの道から直角に
  ずらした道でたどる、カリグラフィーは角度と太さごとに決まった平たいペン先の形（`pixelTipMask`）を
  たどった点ごとに置く、ペン先の画像は太さごとに画像を格子に写した形を線の長さで間隔を空けて
  置く（何番目かで画像を選ぶので描き直しで変わらない）、散布はドットを1つずつ格子に寄せる。
  折り畳みの髪のブラシ（縁取り＋折り畳み）と、六角形・鎖などのペン先の形は格子に置かない
  （`_onPixelGrid`）。ピクセルモードでないブラシと、格子に置かないピクセルモードのブラシの線は
  前と1ビットも変わらない（`test/engine/pixel_line_test.dart`・`pixel_line_path_test.dart`が見張る）。
  （7）軽さ（2026-11-27、出力は1ビットも変えずに、1回の動きがAOTで太さ1は約32→5µs、太さ4は約48→10µs、
  反復は約262→75µs）：描き直す点は、前に描いた並び（`_PixelTrace.drawn`）と位置・値を直接比べて決める。
  点ごとに「形が後の何点目の位置まで見たか」（`_PixelLog.spanAt`：太さ2以上の帯は4、回転するペン先は2、
  ほかは0）を覚え、最初に位置の変わった点へ届かない点は残す。値は描き方に効くものだけ比べる
  （`_samePixelDab`：線の長さは入り抜き・減衰・強弱のあるときだけ、筆圧は`resolveBrushPressure`の結果）。
  範囲の点が変わっても、作り直した形が前と同じ点は描き直さない（`_unchangedPixelShapes`）。形は点ごとに
  覚え、見る範囲の点が同じなら使い回す（`_PixelTrace.shapes`）。新しい格子点が無くペンの下の続きも同じ
  位置なら、並びを整え直さない（`PixelLineTracer.resolve`の`withTailData`）。**形の作り方で前後の点を
  見る範囲を広げたら`_PixelLog.maxSpan`と`_pixelSpan`を、`_stampBrush`が線の長さ・筆圧を新しく使ったら
  `_samePixelDab`を必ず直すこと**（直さないと、描き直すべき点が残って絵が変わる）。描き直さずに残す点の
  状態（油彩の筆の毛など）は点ごとに覚えて戻すこと。水彩風は乾かすときに最後に塗った画素の混色度合い・
  不透明度を使う（描いた順に左右される）ので、それが点ごとに変わりうるときは前と同じ決め方で描き直す
  （`_pixelRedrawsAllAffected`。描いた順に左右される状態を新しく持つ混色を足したら、ここにも足す）。描き直しの間は
  同じタイルを最初の1回だけ`getOrCreateTile`で引く（`_writableTile`。その間にタイルの記録を読む処理を
  入れないこと）。ランを整える処理は歩みを型付きの配列で1度だけ数え、2歩以上ない組・確定した点しか動かせ
  ない所は見ない（結果は前と同じ）。踏んだ罠：Dartの`List.clear()`は入れ物ごと捨てる（覚えの入れ物は数で
  管理して縮めない）、レコードを`Map`・`List`に入れると入れるたびの型の確かめが重い（形の覚えはクラスに
  した）、汎用の`clamp`は1画素ごとに呼ぶと重い（`_clampUnit`・`_byte`は同じ値を比べるだけで出す）。
  見張りは`pixel_line_test`・`pixel_line_path_test`。速さを変える直しは、直す前の版と1点ごとの画面・
  最後のタイル・取り消しの記録を突き合わせてからにすること。
  ペンの描き味（遊びの大きさ・ペン先が落ち着くまでの見え方）は実機ではまだ確かめていない。
- **アニメ風加工の境界線は「暗い側」へ引き、アンチエイリアスの中間色は
  境目の一部として扱う**（`lib/engine/anime_border_lines.dart`）：隣どうしの
  差（CIELABのΔE＋不透明度）が閾値以上の所に線を引くが、ペンの柔らかい縁
  （線画とその外側の中間色の画素）を「別の色の境目」として扱うと、中間色の
  画素が真っ黒になり線画が1pxずつ太る（実際に踏んだ）。中間色を最大2画素
  まで飛ばして両側の色を求め、混ざり具合が半々の所に境目を置き、中間色の
  画素は暗い色の分（`light`で残す明るい色の分を引いた残り）だけを暗くする。
  境目は白い紙の上での見え方で探すので、不透明度を4つ目の成分に入れないと
  白い形の縁に線が引かれない。
- **質感変更の「線画を残す」は、線を「段になった縁」で見分ける**
  （`filter_engine.dart`の`_lineArtShare`）：明るさだけで決めると、形の縁へ
  向かって暗くなる陰影（球の暗い側等）まで線として残り、縁に黒い斑点が出た。
  両側に明るい所があり、その明るさへ最後の2pxで上がること、片側は不透明な
  面であること、24画素以上つながっていることの3つで絞っている。明るさは千分の1の
  整数（`r*299+g*587+b*114`）で比べる（浮動小数の版と同じ結果で、約9ms速い）。
- **質感変更（`applyAuroraHologram`）は、元の絵の陰影に合わせた立体の質感（所有者の依頼、2026-12-06
  「ただマーブル模様にするのではなく、ちゃんと元絵の陰影に合わせた立体感で質感を表現してほしい」
  「グラデーションマップみたいな感じのイメージ」、判断カードで案A）**：色は元の絵の明るさで配色の帯を引く
  グラデーションマップのまま、そこへ形の起伏の光を足す。起伏は`lib/engine/texture_relief.dart`の
  `TextureRelief.of`：形の縁から内へ丸く盛り上がるドーム（不透明度の距離変換、`distance_field.dart`の
  `distanceToSeeds`）と線画の所の溝。1080pでも15万点以下の格子（`_workPixels`、1080pで4画素ごと）で作る。
  光の向きは絵の陰影から推す（`_shadingLight`：起伏の向きと明るさの最小二乗。分からなければ左上）。
  光は格子の点ごとに材質の数本の値（`_reliefLighting`：金属2・箔3・ほか4）にし、画素ごとには格子の値を
  行の写しで補間して読む（`_TextureShading`、材質ごとに別のループ。1つのループで材質を分けると約24ms
  遅かった）。決まり：（1）配色（`auroraHologramStops`）は変えない（testが固定）、（2）起伏は「線画を残す」の
  入切で変えない（線画の割合はいつも求め、線画の色を残すかだけを変える）、（3）金属の明るさは8bitの明るさで
  引く（グラデーションマップと同じ。浮動小数のままだと、明るさのほぼ同じ赤と緑が別の色になった）。
  1080pの速さ（JIT）：金・銀箔約83ms（前の版約100ms）、オーロラ約114ms（約630ms）、ホログラム約106ms
  （約107ms）、漆黒約117ms（約127ms）、パール約106ms（約102ms）。`filter_engine_aurora_hologram_test`・
  `texture_keep_lines_test`・`texture_filter_gold_palette_test`が見張る。
- **Dijkstra等で距離を`Float32List`に入れないこと**：√2を足していくと、
  格納時の丸めで「取り出した距離＞格納した距離」になり、まだ使う画素を
  読み飛ばす（墨溜まりの枝が途中で切れた）。距離は`Float64List`で持つ。
- **墨溜まりは「最大角度」以下の角の内側だけ**（ユーザー指定、0〜180°、
  初期値90°＝鋭角と直角）：`ink_pool_engine.dart`の`angleLimit`。手描きの
  ぶれを見込んで設定の1割（最大6°）の余裕を足し、170°で頭打ち（まっすぐな
  線の両側には溜めない）。初期値では96°未満の側だけ（T字・四角い角には出し、
  鈍角には出さない。オリンピックの輪の広い側＝106°は太い線だと99°前後に
  測れるので、余裕を増やすときは`ink_pool_taper_test`の輪のテストを見ること）。
  広い設定で踏んだこと：(a) 1本の線の曲がり角を見つける余裕（細線化で角が
  斜めに削れて広く測れる分）を初期値のまま使うと、角のすぐ先の線上の点が
  「曲がって見える」ので角と誤認され、外側に塊が出た→角が広いほど余裕を
  小さくする（`_slack`）。(b) 「ほぼ反対向きの2本は1本の直線」とまとめる
  規則（30°以内）が160°の角を180°にしてしまった→「180°−上限」より狭いとき
  だけまとめる。(c) 円などの曲線は近くより遠くで鋭く測れるので、広い設定では
  近くと遠くの差が15°を超える所は角としない。演出フィルターの墨溜まりは
  param3が既存データで2.0のため流用できず、初期値90°のまま。
  `test/engine/ink_pool_max_angle_test.dart`が0/30/90/120/150/180°で見張る。
  太さは**線の縁から**測り、出会う点で「中央の太さ」→範囲の端で**0px**
  （ユーザー指定。1pxで止めると先端に段が残ってひっかかって見えた。0pxなら
  アンチエイリアスでなめらかにとがる）。
  範囲の途中で線が途切れているときは、**その線だけ**途切れた所（細線化の
  端からインクの端まで延ばし、丸い端の半径ぶん戻した所＝線の側面が終わる所）を
  終点にして0pxまで細くする（ユーザー指定、`reachOf`）。別の交点へ続く線は
  途切れではない。出会う点から`near`（最大12px）より短い線は、そもそも線として
  数えない（ひげのような短い線で溜まらない）。
  **片方の線だけ短いとき、長い方を自分の長さどおりに細くしてはいけない**：
  長い方がまだ太い所で短い方が細り、角の中心が短い方へずれて長い方だけ
  膨らんで見える（ユーザー指摘）。`taperOf`／`_Taper`で、2つの墨溜まりの
  輪郭が**角の二等分線上で出会う**（そこでの線の縁からの太さが両方同じ）よう、
  長い方もそこまでは短い方と同じ傾きで細くし、そこから自分の端まで0pxへ
  細くする。`ink_pool_taper_test`の途切れのテストが、縦線の横（縦線自身の
  傾き）と横線の下（範囲の端で0）をそれぞれ直線で当てはめ、交点が45°±5°に
  あることを見張っている。
  **中央の太さを大きくしてもふくらませない**（ユーザー指定）：各線の溜まりは
  「2つの溜まりの端どうしを結ぶ直線」までで止める（`_Taper.flatSlope`、線の縁の
  出会う点から測る）。止めないと、範囲に比べて太さが大きいとき2本の輪郭が
  二等分線上で外へ尖ってふくらんだ。最大でも中央は平ら。
  `test/engine/ink_pool_sweep_test.dart`が中央の太さ×範囲の30通りを理想の形と
  画素で突き合わせている。角度・太さを狂わせた原因は全部実際に踏んだので、
  触るときは次を崩さないこと：(1) 線の向きは細線化の画素ではなく**線の
  インクの中心**へ寄せた点で測る（斜めの細線の中心画素は半画素片側へ
  寄り、鋭角では角の位置が1pxずれる）、(2) 交差は細線化で**2つの分岐**に
  なるので、その中点を交点にし、各線の測定は最後の分岐から始める、
  (3) 曲線（輪）は前半と後半の向きの差で曲がりを測り交点まで戻す
  （放物線の外挿は斜め線の1px段差を曲がりと誤認した）、(4) 交点間の短い線は
  交点の反対側の同じ線の向きを使う、(5) 線に沿った距離は画素の道のり
  （斜めで最大1割長い）ではなく直線距離、(6) 線の縁は「中心から外へ積分した
  インク量」で測り、隣の中心画素どうしでは距離でなく**縁の位置**を平均する、
  (7) 円（カプセル）で押すと太さの半分だけ線方向へ膨らむので、線に直角な
  帯（スライス）を並べ、帯の中でも太さを傾ける。
- **ブラシの混色は「デジタル／油彩風混色／水彩風混色」（ユーザー指定の名称と
  方針）**：`BrushMixingMode { off, oil, watercolor }`。保存値の`perceptual`
  （アナログ風）・`simple`は油彩風、`bleed`（にじみ、廃止）は水彩風として
  読む。ユーザーの基準は「実際に絵の具を混ぜた色合い。赤と青できれいな紫、
  青と黄色できれいな緑という常識的な範囲。突然明度や輝度が上がるデジタル
  特有の移り変わりはだめ」。`AnalogPaintMixer`（`perceptual_color_mixer.dart`）
  で踏んだこと：(a) HSLの色相を短い方の弧で回すと、黄と青はちょうど反対側
  なので橙寄りの黄＋青が赤紫を通り、純色の黄＋青はネオンのシアンを通って
  急に明るくなった。(b) Kubelka–Munk分光混色（spectral.js）の色相をそのまま
  使うと、暖色寄りの赤（DC2814）＋青が茶色・灰色になった（物理的には正しいが
  「常識的な紫」にならない）→色相は**画家の色相環（RYB）**の短い方を回り、
  KMは明度（絵の具らしく暗くなる分）にだけ使う。補色どうしの濁りは両方の
  彩度が0.08以上のときだけ（ほぼ黒の色相は1段で反転する）。(c) 混色率は
  KMの配合比のままだと「青に黄10%」で暗い青緑へ急変するので、2色を結ぶ
  経路のOKLabでの長さの割合で測る。(d) 経路の節点の間を色相環に沿って
  補間すると、灰色の近くを通る経路でどちら回りが短いかが1段の色の差で
  反転して跳んだ→色相差が大きい・彩度が低い節点の間は直線で補間。
  (e) 分光反射率の下限を機械イプシロンにすると、チャンネルがちょうど0の
  暗い色で1段の差が数十段に跳んだ（下限0.1%）。(f) sRGBに収まらない
  鮮やかさは暗くして保つが、明るくするのは直線補間の明度まで（それ以上
  明るくすると「急に明るくなる」）。下の色は1段違いで経路を共有し、
  差分を線形光で戻す（グラデーションの上で画素ごとに経路を作っていた）。
  ミキサーの`_encode`（線形光→sRGBの8bit）は表から引く（powで計算した値と
  1ビットも違わない。`_encodeByPower`を二分して各コードの境目を求めてある）。
  **油彩風（`lib/engine/oil_paint.dart`の`OilStroke`）は、絵の具を含んだ筆が下を覆い、
  引いた所だけ下の色を拾って混ぜる**（所有者の指摘、2026-11-27「油彩風混色でストロークの
  真ん中に濃い青が細い線のように残っている」「異なる色が重なるようにストロークをした時には
  色が引っ張られるはず」「最初に黄色に差し掛かるときに、青が最初に混ざるところに青が強く
  混ざっていないのが気になります」「最初に黄色に入るところだけその下に描画した領域の
  境界線が混ざらずくっきり残っちゃってる」「油彩の場合は水彩と違って色が透けないので
  不透明度100%で書いている場合は色が引っ張られて混ざっている部分以外は上に描画された色で
  上書きされるように」。95%にした後に「今透けすぎてるので100％にしてください」）。
  （1）覆う：画素は塗る前のタイル（`touchTile`で覚える）の上へ、そのストロークの覆いの
  割合で置く（何度覆っても1回覆ったのと同じ。真ん中の線・スタンプの弧が出ない）。不透明度
  100%の線は下の絵の具を全部覆う（`kOilPaintCover`＝1.0、`lay`。95%では下の形の縁が線の中に
  うっすら見えた）。不透明度を下げた線は今までどおり下に重なる。（2）拾う：筆の
  幅に並んだ毛（`OilBristles`、ブラシの太さの本数、2〜128）は筆の色で始まり、塗る前の絵の具の
  上を動くと少しずつ拾う（拾い切るまでの長さは`pickWidths`×√（幅×40）＝幅40pxで0.9幅。
  太い筆ほど長いが幅に比例するよりは短い）。毛が置く色は、筆の色と「筆の色に下の色を混色
  度合いで混ぜた色」（下の色ごとに覚える、`AnalogPaintMixer`）の間を、拾った量で線形光で
  寄せた色。だから黄色に入った所は青のまま（黄色は透けない）で、少しずつ筋に
  なって緑になる。止まったまま置いた所（1回のタップ）は何も拾わず筆の色で覆う。（3）引っ張る：
  拾った色は紙の上では「幅×6×色延び/100」で抜け、別の色の上ではその0.75倍の長さで次の色に
  入れ替わる（色延び0ならすぐ）。毛ごとに拾い方・抜け方が少し違うので、引っ張った色は線の
  向きの筋になる。毛に「今のタイル」の色を拾わせないこと（自分が置いた色を拾い直して引きずりが
  延び、灰色になった）。拾った色を量子化して混色し直す作りにしないこと（下の色が少しずつ変わる
  所で四角い段が出た）。画素は前の縁が覆ったときと、筆の中心が通り過ぎるとき（`passes`：直前の
  スタンプの直径の線より前で今の直径の線より後）に置くので、色の移り変わりは線に直角になる。
  1スタンプあたり、f8ca18c7より太さ10で約3分の2、30で約6割、80で約9割の時間（画素ごとの
  混色をやめた）。縁取り（`colorOverride`）は筆の色で覆い、「重なりを維持する」を切った縁取りは
  以前の重ね方のまま。ピクセルモードの描き直しは毛の状態も点ごとに戻す（`_PixelLog`）。
  テストは`engine/oil_paint_test`（真ん中の線・弧が無い〔太さ10・30・80×ぼかし0・1・10〕、
  覆う割合、黄色に入った所は青で縁が段にならない、次の色と紙の上へ引っ張る、1回で取り消せる）。
  **組み込みブラシで混色オンは、混色ブラシ・平筆（油彩風）・水彩（水彩風）・
  ガッシュ（不透明水彩、油彩風・混色度合い35・色延び15）だけ**（所有者の依頼、2026-11-27
  「プリセットのガッシュ系のブラシなど、混色すべきブラシは混色ONにしておいてください」）。
  マーカーペンは油性マーカーのように上から塗りつぶすので混色オフ（同「油性マーカーとか
  もっと上から塗りつぶす感じになるのでこんなに薄くなりませんよね？」）。パステル・チョーク・
  木炭（乾いた画材は重ねると粒が並んで見える。混色すると粒が絵の具の緑になる）・面相筆（線が
  下の色に染まる）はオンにした見本を見比べてオフのまま。筆圧オン・オフの両方を同じ設定にする
  （`test/builtin_brush_mixing_test.dart`が一覧と混色の種類を見張る）。組み込みブラシは起動の
  たびに定義から作り直し、利用者が変えられるのは太さ・不透明度だけ（`brush_builtin_working_values`）
  なので、定義を変えればそのまま全員に届く。水彩風（`WatercolorStroke`）は塗る前のタイルを覚えて
  そこへ重ね、`endStroke`で乾かす（にじみで広げるだけ。縁の溜まりは
  描画フィルター「水彩境界」で付ける、ユーザー指定）。これは
  canvas_areaのUndo記録が閉じる前なので1回のUndoで戻る。`cancel`では
  乾かさない。**油彩は引っ張り、水彩はにじんで混ざる**（所有者、2026-11-27
  「油彩は色を引っ張って混ざるイメージで水彩は色水が混ざり合うような感じでぼやっと
  広がるように混ざるイメージです」）：水彩は乾かすときに`_runTogether`が、濡れた
  所（にじみの範囲と、そこから少しだけ周りの絵の具へ染みた所。紙の上には広げない）
  で隣り合う違う色をぼかし合わせる（濡れた量で重みを付けたぼかし、水分量で距離〔幅40で
  水分量50なら約9px〕と強さが増え、混ざり方はノイズで少し不揃い）。色の違いが無い所
  （紙の目・むら）は変えないので、むらはくっきり残る。乾かすときだけ、線の範囲だけで、
  幅の3分の2ほどのマスで広げて濡れた所の画素だけで読み戻す（1画素ずつ4つのぼかしを
  かけると乾かす時が3倍になった）。紙の目の値は画素ごとに覚え（ぼかしのあるペン先は
  1画素を何度も覆い直す）、同じ色かの判定は下の色ごとに覚え、深い色は表で引くので、
  描く間は以前より速い。**既定の水分量・絵具量では白い紙の上は選んだ色**（所有者の指摘、
  2026-11-27「水彩混色でも水彩境界でも、描画するベースカラーはユーザーが指定した色
  であって極端に色を明るくするのはやめてください。テクスチャ表現のために濃い部分と
  薄い部分を作るのならまだ理解はできますが、全体が薄くて指定した色からは程遠い色に
  なるのは色を調整した意味がなくなってしまいますよね」）：濃さ（`_density`、既定で1）
  が1を超える所は同じ色の深い色（各チャンネルの累乗）、下回る所は覆う割合で塗り、
  紙の目とむらは選んだ色の前後に濃く・薄く振れる（以前は既定で不透明度が約半分の
  パステル色だった）。**水分量が塗り全体の水っぽさを決める**（所有者、2026-11-27
  「水彩混色はブラシカスタム側で水分量設定をしてわざと透けるような設定にしている
  ときには薄くなってもOKにします。ただHPでの紹介画像やプリセットはさすがにもう
  少し濃いほうがいいですね」「水分量を多くしたときは透明度が上がるだけでなくより
  ほかの色となじみやすく、色が広がってにじみやすくなるようにしてください。逆に
  水分量が少ないときは硬く広がらず混じりにくいようにしてください」）：既定（50）
  までは選んだ色（0で濃さ1.1）、多いほど薄く（100で0.4）、下の色となじみ（`_merge`
  ＝0.3+0.4×水分量。混色度合いはその上にウェットに混ぜる分を足す）、乾くときに
  筆の外へ広くにじみ（距離＝水分量^1.5×（0.3+1.4×にじみ）。水が無ければにじみを
  上げても広がらない）、縁が柔らかく（境界のぼかしに重ねる）、むらが出る。少ない
  ほどくっきりして広がらず、下の色の上でも自分の色に近い。どれも水分量に対して
  単調。絵具量は少ないほど薄い（既定60で1）。不透明度を下げた線は乾いても薄い
  まま（以前は乾かすときのにじみの計算が覆いを1へ戻し、50%の線も100%と同じ濃さに
  乾いた）。重ね塗りを**RGBの乗算にしないこと**（青の水彩を黄の上に
  塗るとオリーブ色になった）：色はミキサーで混ぜ、透明な層として少し
  深くするだけ。**不透明度100%で同じ色を重ねたときは濃くせず範囲だけ
  広げる**（ユーザー指定。複数ストロークのベタ塗りが縞にならないよう、
  紙の目とむらはキャンバスに固定した模様にして、重なりは濃い方を取る。深い色の
  所も同じ色として扱えるよう、`_joinShare`は最も吸収するチャンネルの対数から前の
  塗りの濃さを求め、その濃さの同じ色と比べる）。
  **水彩はぼかし（エアブラシのような縁）を使わず、まだらにしない**（所有者、2026-11-27「水彩ブラシって
  もしかして水彩のにじみや混色と別に単純なぼかしというかエアブラシみたいな効果付けてます？実際の水彩は
  そんなことにならないのでそれはやめてください。後、今まだらすぎませんか？実際の水彩画の風合いを検索して
  確認して調整してください。」。調べた水彩の特徴と出典は実装チェックリストの同じ日の項）：組み込みの
  水彩はぼかし・縁のぶれを切った。乾かすとき（`finish`）の縁は、筆の跡をぼかした`wet`を紙の目
  （`_paperGrain`、むらで強さが変わる）と水の届き方（水分量・にじみで大きくなる波）でしきい値にかけた所で、
  水が少なければ紙の目に沿ってくっきり（最低でも1.5pxだけ紙の目に沿う）、水分量が多い・境界のぼかしでは
  筆の跡の内外にわたって不揃いににじむ（`soft`、ガウスで均一に薄くする処理は無くした）。むらは広くかすかな
  濃淡（既定で±1割弱、幅は太さの1.6倍以上）と紙の目で、むらを既定より上げたときだけ斑が近く・強くなる
  （`watercolor_wash_test`の「むら100」）。
  不透明度を下げているとき・違う色のときだけ重ねた分深くなる・混ざる。テストは`perceptual_color_mixer_test`・
  `engine/watercolor_wash_test`・`engine/watercolor_wash_colour_test`（5色と組み込みの
  水彩のブラシで内側の平均がΔE2000 5未満・明度が上がらない、水分量5段階の傾向、
  水分量でにじみ合う幅が広がる）・
  `brush_mixing_mode_settings_test`、見本は`build/brush-mixing/`。
- **組み込みブラシの既定は選んだ色で描ける（所有者の指摘、2026-11-27「なんだか指定色よりも色が
  薄すぎるブラシがいくつかあると思うんですが、これはどういう意図ですか？例えば、油性マーカーとか
  もっと上から塗りつぶす感じになるのでこんなに薄くなりませんよね？」）**：不透明度は100。わざと
  透けるのは水彩（透け方は水分量で決める）・ぼかし（25、輪郭の無いにじみ）だけ。筆圧で不透明度を
  変えるブラシは弱い筆圧の端を45以上（鉛筆45・4B/木炭55・チョーク/パステル60・
  グリッター/ラメ80。エアブラシは吹き付ける濃さを筆圧で変える道具なので30のまま）にして、ペンの
  筆圧0.5〜0.7のいつもの線を淡い色にしない。Gペンは筆圧で太さだけを変える。平筆も筆圧で色を
  変えず太さだけ（75〜100%。離すときは毛のすじのかすれで抜ける、`bristle_marks.dart`）。インク切れの減衰
  （`strokeDecay`）は組み込みでは使わない。乾いた画材は紙の目（`grainStrength`）で粉の乗らない所を
  残すが、紙の目の計算（`alpha *= 1 − grit×(0.15+0.82×noise)`）はどの画素も薄くするので、強すぎると
  全体が淡い色の霞になる（木炭78→55・パステル70→45・4B 46→35、チョークは0→35を足した）。
  マーカーペンは不透明度100・混色オフ・インク切れの減衰なし。混色ブラシは不透明度80→100・
  ぼかし10→3。`test/builtin_brush_defaults_test.dart`が、定義（不透明度・弱い筆圧の端・減衰）と、
  マウス（筆圧1.0）とペン（0.6）で描いた線の真ん中の色が選んだ色に近いことを見張る。利用者が
  スライダーで変えて覚えている不透明度（`brush_builtin_working_values`）は、その時の既定と違う値
  だけが残る（既定と同じ値に戻すと消える）ので、触っていない人には新しい既定が届き、自分で変えた
  人の値は残す（ブラシ一覧のメニュー「既定の太さ・不透明度に戻す」で戻せる）。
- **平筆のペン先の向きは固定（所有者の判断、2026-11-28「平筆の向きはAでお願いします」）**：平筆
  （`Brush0009`）のペン先は線の向きに合わせて回さない（横へ引くと太く、縦へ引くと細い）。線の向きに
  沿って回す案は採らなかった。
- **線の画素の質感に乱数を使わない（2026-11-27）**：ふち滲みは以前、種の無い`math.Random()`で縁を
  動かしていて、同じ線を描き直すたび（ペンを離した後のフェード・入り抜きの描き直し、終わりだけの
  描き直し）に縁が変わり、重なったスタンプの最大値で縁が外へ太った（細い鉛筆のハッチングが1枚の塊に
  なった）。画素の質感は、キャンバスに固定した模様（紙の目`lib/engine/paper_tooth.dart`の`paperToothAt`・
  `paperToothCover`）か、線の上の位置（毛のすじ・かすれ`lib/engine/bristle_marks.dart`：線を横切る位置と
  線に沿った位置。スタンプの中心からの位置で決めるとスタンプの弧が出る）で決めること。どれも画素の
  値を1より大きくしないので、スタンプの近道（すでに覆った画素を飛ばす）が使える。紙目・粒子は画材が
  凸に乗る形（強く押すと凹みは少し薄いだけ、軽い筆圧と線の縁では紙のまま。全体を薄くしない）。毛の
  すじ・かすれのあるブラシは最初のスタンプを線の向きが分かってから置き（`needsDirection`）、入力の
  点の間で向きを前の区間からなめらかに回す（`_lastSegmentAngle`。回さないとナイフの刃の縁に点ごとの
  歯が立つ。testは先端の画像を読むために`TestWidgetsFlutterBinding.ensureInitialized()`が要る：
  無いと`preloadBrushTextures`が黙って失敗し、丸いペン先で描いて差が出ない）。ブラシの設定を足すときは`toJson`の最後に
  置く（QRコードはキーの順に値を並べるので、前の版のコードは手前で終わる。`brush_taper_migration_test`の
  前の版のQRコードの組み立てからもそのキーを外す）。筆を離すときのかすれ（抜き）は、その線で
  いちばん強く押した筆圧（`_firmestPressure`）との比で決めるので、この値は**終わりだけの描き直しで
  描かずに飛ばすスタンプでも**更新すること（`_stampBrush`の入り抜き・描き直しの判定より前。飛ばした
  スタンプで更新しないと、終わりだけ描き直した線と線全体を描き直した線で抜け方が変わる。
  `stroke_end_redraw_test`の「bristles and かすれ」）。毛のすじ・かすれの値で1にごく近いもの（0.998より上）は
  1にする（1よりわずかに小さい画素はこの線で覆い終わらず、重なる後のスタンプが毎回計算し直す。太い筆
  ほど重なるスタンプが多く、重くなる）。`test/engine/bristle_marks_test.dart`。
- **エアブラシとフェードの違い（所有者の定義、2026-11-27）**：エアブラシは「全体が透けているので
  はなく、ちゃんと色自体は100％で描かれるけれど濃いのはストロークの中央だけでふちがぼやける
  イメージ」「中央線だけくっきり見える形は絶対に避けてください。真ん中は100％だけど自然な形で
  滑らかに徐々に不透明度0%に向かうように薄くしていってほしい」。不透明度100（筆圧30〜100）で、
  線を横切る断面はぼかし（`blur`、エアブラシは50px）のなめらかなふち（`_renderCircleStamp`の
  classicとガウスを混ぜたもの）で真ん中は平らか丸い頂、ふちへはS字に下がって0で止まる。classicは
  ペン先の縁からぼかしの幅でsmoothstep（`1 − t²(3 − 2t)`）にしてある（以前の`1 − t²`はぼかしの端で
  傾いたまま0へ折れ、太さ80のエアブラシの断面がほぼ直線の円錐だった。ぼかしのある全部のブラシ
  〔ぼかし・パステル・混色ブラシ・ラメ〕の縁も同じ式）。同じストロークの画素は覆いの最大値だけを取るので、
  スタンプが重なっても真ん中に筋は立たない（`test/engine/airbrush_profile_test.dart`が太さ10・30・80、
  まっすぐ・ゆっくり・曲線で、真ん中が0.99以上・ふちへ増えずに0・頂がとがらない・1回置いた跡の
  断面と同じことを見張る）。**フェード**は「エアブラシが360度全体に向かって透けていくペンだと
  したら、フェードは始点と終点に向かって透けていくがそれ以外は不透明度100%になるペン」：
  始点から距離（px）の間は開始値から100%へ、終点までの距離の間は100%から終了値へ`_taperShoulder`の
  曲線でなめらかに変わり、その間はブラシの不透明度のまま（線の長さで薄れない）。弱・中・強は
  決まった両端の変わり方（弱：50%・40px、中：20%・80px、強：0%・150px）、カスタムは利用者の値。
  不透明度だけを変え、太さは変えない（`_FadeAlong`で画素ごとに、その画素が線に沿ってどこにあるかで
  決める。スタンプごとに決めると、重なったスタンプのうち先のものが線の真ん中ほど遠くまで届き、
  真ん中に濃い筋ができる）。縁取りペンにはフェードは無い（`Brush.colourFadeMode`はoff、設定のシートにも
  出さない）。2つの距離の和より短い線は、和を線の長さに合わせて縮め、100%で出会う（開始値・終了値
  より薄くならない。100%のままの端〔カスタムの触っていない端は100%・500px〕の距離は和に入れない）。
  筆圧の不透明度にフェードを掛ける。ピクセルモードはドットごと。以前の弱・中・強は線の長さで太さと
  不透明度を減らし（弱は1000pxで30%、強は200pxで消えた）、カスタムも太さを変えていた（太さは今は
  下の入り抜き）。`test/engine/fade_ends_test.dart`が4つのフェードの長い線の真ん中の値・線を横切る
  濃さのそろい・太さ・短い線・筆圧を見張る。
- **フェード＝透明度、入り抜き＝太さ（2つの別の設定。所有者の定義、2026-11-27「エアブラシが360度全体に
  向かって透けていくペンだとしたら、フェードは始点と終点に向かって透けていくがそれ以外は不透明度100%に
  なるペンと考えてください。」と、方針「今できる機能を削る行為でなければ、いくらでもブラッシュアップ
  してよい」）**：以前のカスタムのフェードは端の太さも細くしていて、マウスで入り抜き（細い始点・終点）を
  描くただ1つの方法だった。フェードを透け方だけにしたので、太さは**入り抜き**（`Brush.taperMode`・
  `taperIn`・`taperOut`、フェードと同じOFF・弱・中・強・カスタム、値は端での太さ%・距離px）として残した。
  入り抜きは太さだけを`_taperShoulder`の曲線で細くし、色・不透明度は変えない（その間はブラシの太さ、
  短い線は2つの変わり方を縮めて100%で出会う、筆圧の太さに掛ける）。縁取りペンでは縁取りを含む全体の
  形を細くし、縁取り線の太さと透明度は変えない（ユーザー指定の「全体の形だけ」）。描くときに読むのは
  `shapeTaperMode`・`shapeTaperIn`・`shapeTaperOut`（入り抜きが切りでフェードだけの縁取りペン＝コードで
  作った古い形のものは、フェードの値を形に使う）。折り畳み（`hair_fold_raster.dart`）は形をフェードの
  欄から読むので、`_foldViewOf`が入り抜きをフェードの欄へ写したブラシを渡す（同じブラシなら同じ
  オブジェクト。折り畳みの覚えを捨てない）。設定のシートでは「描き味」のフェードのすぐ下に入り抜き、
  縁取りペンでは入り抜きだけ（縁取りを入れたとき、入り抜きが切りでフェードがあれば入り抜きへ移す、
  `_withOutlineEnds`）。**保存の移し替え**：`BrushEnds.read`は`taperMode`の無い保存（入り抜きの前の版）
  だけを移す：縁取りの無いブラシのカスタムのフェード→同じ値の入り抜き（フェードは切り）、縁取りペンの
  フェード→どの設定も入り抜き。縁取りの無いブラシの弱・中・強はフェードのまま。保存し直すまでは古い
  形のまま、読むたびに同じに移す（保存のキー・版の印は足していない）。入り抜きの欄の型が違っても
  ブラシは読める（`FadeEndpointSettings.readOr`）。JSONの最後に置いたので、入り抜きの前のブラシの
  QRコード（キーの順に値を並べた形）も読める（`_unpackBrushQr(top: true)`は短い一覧を受ける）。
  組み込みのGペン・丸ペン・面相筆はフェードを切り、入り抜き（Gペン：入り20%/30px・抜き10%/60px、
  丸ペン：20%/20px・10%/40px、面相筆：0%/40px・0%/100px）で、端まで選んだ色。髪・リボンの組み込みは
  入り抜きの欄へ移した（線はc1100bdcと1ビットも変わらない。前髪は先端の画像を線ごとに選ぶので比べられない）。半画素の間隔
  （`_brushStampSpacing`）は、入り抜きで最も細くなる所（`_narrowestTaper`×筆圧の下限×太さ）が2px以下の
  ブラシだけ（入り抜きのある縁取りペンはいつも。弱い入り抜きを全部半画素にすると、描いている間が倍重かった）。
  **ペンを離した後の描き直しは終わりの所だけ**（`DrawingEngine.redrawStrokeEnd`）：描いている間の線は最後の
  形と終点の近くを除いて同じなので、描いている間に64pxのマスごとに届いたスタンプの線の長さ＋届く範囲
  （`_cellReach`）を覚え、終点の距離（フェード・入り抜きの長い方）から届いたマスだけを、取り消しの記録の
  「前」から戻して（届いたマスが全部そうならタイルごと`TileManager.restoreRecordedTiles`、そうでなければ
  `restoreRecordedCells`。記録は続けたまま）描き直す（`_redrawMasks`の外の画素・`_redrawCells`に届かない
  スタンプは描かない。散布・グリッターの粒・画像を選ぶペン先は乱数・順番を使うので、スタンプを飛ばさない）。
  スタンプの位置は太さに関係なく同じ間隔なので、変わるスタンプの跡は描いていたときより大きくならない。短い線
  （`_FadeRamp.shrunk`、始点も変わる）・縁取りペン・ピクセルモード・混色（毛・水が線に沿って絵の具を
  運ぶ）は今までどおり線全体を描き直す（`redrawStrokeEnd`がfalse→canvas_areaが全部のタイルを戻して
  `replayCurrentStrokeWithFinalFade`）。描き直しを呼ぶ所は`needsFinalFadeReplay`を見てから（始点だけが
  変わり、線が距離より長いときは描き直さない）。`test/engine/stroke_end_redraw_test.dart`が、17の
  ブラシ（散布・横の反復・平たいペン先・グリッターを含む）×5本の線（傾けたペンを含む）と下に絵のある所・
  消しゴムで、終わりだけの描き直しと線全体の描き直しのタイルと取り消しの
  記録が1バイトも違わないことを、`taper_ends_test`が入り抜きの太さ・色・短い線・筆圧を、
  `models/brush_taper_migration_test`が保存の移し替え・QRコードを見張る。
- **組み込みのスプレー（Brush0013）は外した（所有者の判断、2026-11-27「スプレーってブラシ使わないんで
  いらないですけしてください」）**：定義と並び・名前の訳を消し、`lib/models/brush.dart`の
  `retiredBuiltInBrushIds`に入れた。前の版の保存にこのIDが残っていても、`BrushService.init`がブラシの一覧から
  外し（利用者の作った複製は残す）、使っていたなら隣のブラシ（消したときと同じ後ろのブラシ）へ移って保存し直し、
  覚えた太さ・不透明度も保存し直す。早替えツール（`QuickToolService`の読み込み・引き継ぎ・ワークスペースの
  `replaceAll`）とショートカット（読み込み・引き継ぎ）からも外し、引き継ぎ（.niatra）で受け取っても足さない
  （`test/retired_spray_brush_test.dart`）。組み込みのブラシをまた外すときもこの一覧へ足すこと（消すだけだと
  前の保存の項目が利用者のブラシとして残る）。
- **スライダーは`LabeledSlider`（`lib/widgets/labeled_slider.dart`）で
  横幅いっぱいに出すこと（ユーザー指定・アプリ全体）**：1行目に項目名と値
  （タップで直接入力・鉛筆マーク）を同じ高さで並べ、2行目は－・スライダー・
  ＋だけにする。項目名や値をスライダーと同じ行に並べると、360dpの端末では
  スライダー本体が100px前後しか残らず「小さすぎる」と言われた。
  AlertDialogは既定で幅280dpしかないので、スライダーを置くダイアログは
  `insetPadding`と`SizedBox(width: 480)`で広げる。
  **アプリのスライダーはどれもこの形**（所有者の依頼、2026-12-04「プラスマイナス
  ボタンと数値入力を含むスライダーの幅は画面幅いっぱいにして、アプリ内の
  スライダーはすべてその幅、配置・デザインでそろえるようにしてほしいです。」）：
  キャンバスの太さ・不透明度・描画フィルター・自動塗り設定・作品広場の絞り込み・
  投稿のサムネイルの時刻・新規プロジェクトの長さ・メッシュ変形・ワークスペース・
  タイムラインのキャンバスサイズ・クリップの速さも含め、値を出し（`valueText`）、
  押して打てて（`editable: false`にしない）、－・＋がある。項目名と値を1つの
  文にしたARB（「縁取り太さ: {value}px」）は使わず、名前だけのキーと値に分ける。
  範囲（開始と終了の2つのつまみ）は`LabeledRangeSlider`（［－］［＋］は下の行に
  あるので、スライダーは左右の空きを取らず横幅いっぱい〔所有者の依頼、2026-12-04
  「その分スライダーの長さを広げてください」〕。スライダーの下に「開始 ［－］値✎［＋］」
  「終了 ［－］値✎［＋］」の行を置き、1つずつ動かす。開始と終了を打つダイアログは、［－］［＋］の
  間の値とペンの印（`EditableRangeValue`、押せる所は高さ48px）を押して開き、押した方の欄から
  打てる。1行目の範囲（「1〜8」）は見せるだけで押しても何も開かない〔所有者の依頼、2026-12-04
  「スライダーの下にあるプラスマイナスボタンの真ん中にある数字の右側にペンアイコンをつけてその
  数字とペンをボタンとして起動するようにしたほうがわかりやすい」〕。開始は終了を越えず、終了は
  開始より前へ行かない。入らない幅では2行に分け、名前と値の欄の幅をそろえる。
  値の文は`sideText:`〔書き出しの範囲・重なり順の範囲は「F3」〕。［－］［＋］の行は
  スライダーのすぐ下〔所有者の依頼、2026-12-04「もっと上に寄せてスライダーの近くに」〕：
  RangeSliderは自分の高さを部品の大きさで決め、外から高さを足しても通り道は上の20pxの
  所に描かれ、押せる所も20pxのまま下に空白が残るので、何も描かない高さ40pxの
  `overlayShape`（`_RangeTouchRoom`）で押せる所を取り、通り道をその真ん中に置く。所有者の判断、
  2026-12-04「それでいいです」。`range_slider_steppers_test`）。値の行の下の説明は`hint:`、端で反対の端へ回る角度は`wrap: true`、
  スライダーに付けるキーは`sliderKey:`。スライダーの位置と打つ値の尺度が違う
  とき（対数の目盛りの速さ）は`typedValue`・`typedMin`・`typedMax`・`onTyped`で
  打つ値を、`stepFrom`で－・＋の移る先（速さは0.5x・1x・2xのような区切りの
  よい値）を決める。ドラッグだけ0°へ寄せる角度も、打った値は`onTyped`でそのまま
  使う。打つ欄はコンマの小数（「0,5」）・全角も読む。例外は2つだけ：再生の
  シークバー（左右にコマ送り・時間の欄がある）と、シーンの長さのダイアログ
  （スライダーの下にフレーム数と秒の欄があり、スライダーより長い長さも打てる）。
  `test/slider_unified_layout_guard_test.dart`がlib配下を走査して、直にスライダーを
  置く所と、値・打つ・－＋の無い`LabeledSlider`を見張る。
  `test/labeled_slider_layout_test.dart`が配置を見張る。
  **スライダーの－・＋（`SteppedSlider`）は押せる所が48×48**（所有者の判断、
  2026-12-04「ボタンを大きくしてもスライダーは今のままの横幅のままで、
  スライダーとボタンの間の余白が少なくなる方向で」）：スライダーの左右には
  ボタンが40pxだった頃の40px（`SteppedSlider.sliderInset`）を空けたままにし、
  48pxのボタンはスライダーの端の、つまみの動かない余白に重ねる（つまみが
  動く範囲は以前と同じ）。つまみが端に来てボタンに重なった所は
  スライダーへ譲る（`_YieldToThumb`。重なった所から押してもつまみを
  動かせる）。行の高さは48px以上（以前は40px）。キャンバスの太さ・不透明度の
  2本の行も48pxずつ（以前は28px。隣の行のボタンと押せる所が重なるため）。
  ±を自前で並べず、この部品を使うこと（`test/stepped_slider_tap_target_test.dart`）。
- **水彩境界（`lib/engine/watercolor_border_engine.dart`）は「縁がくっきり
  した所ほど濃く溜める」**：縁は不透明度が0付近まで落ちる所（半分を
  またぐ所で取ると、紙の目のある薄いウォッシュの内側に斑点状の縁が
  無数にできた）、溜まる量は縁での不透明度の傾き（なめらかに薄れる縁＝
  境界のぼかしにはほとんど溜まらない）。縁の色は灰色ではなく同じ色を
  自分と掛け合わせた深い色（チャンネルごとの累乗）。色の境目を探す
  3×3の平均は不透明度で重み付けすること（不透明度半分未満の画素を
  黒として数え、薄い影の中に黒い筋の縁が出た。合計は行→列の順に整数で足す）。
  **縁にだけ色を溜め、縁より内側は1画素も変えない**（所有者の判断、2026-11-27
  「これ透けされるのはブラシ側でやるので水彩境界では透けさせないでそのままにして
  名前の通り縁の境界だけに色が溜まるように描画追加するだけでいいんですよね」）：
  以前は「透明度の影響」が内側の不透明度を最大90%（既定45で約40%）下げ、全体が
  薄くなっていた（「水彩境界では通常の水彩混色よりも色が薄くなっているのはなぜ
  ですか？」）。今は縁の濃さ（各チャンネルを1より大きい累乗、薄い所は少し不透明に）
  だけで、縁の帯（`rim`が0の所）の外は入力のまま返す。レイヤーと背景まで描いた
  フレーム（演出フィルター）で同じ。透明度の影響のスライダーは描画フィルターと
  演出フィルターから外し、ARBの`filterWatercolorBorderOpacity`も消した。保存の
  `FilterDef.watercolorBorderOpacity`と演出フィルターの`param3`は古い保存を読める
  よう残すが使わない（`watercolor_border_test`が、縁の外が入力と1ビットも違わない・
  保存した値が効かない・古い保存を読めることを見張る）。
- **モニター風（`lib/engine/monitor_screen_engine.dart`）は種類を分けず、「画素の大きさ」と「見る距離」で
  見え方が続けて変わる1つのフィルター**（所有者の判断、2026-11-30「ブラウン管テレビっぽい感じのフィルターって
  既にあるのでいらないと思います。…モニターフィルター自体は1つにして距離によって変わる見え方をスライダーで
  調整できるようにしてください。ledの粒の大きさもスライダーにしましょう」）：ブラウン管（走査線・湾曲）の種類は
  作らない（ブラウン管・VHS・レトロアニメが受け持つ）。画素の大きさは**キャンバスの短い辺に並ぶ画面の画素の数**
  （0で360、100で54）で決めるので、1080p・小さいキャンバス・縮めたプレビューで同じ見え方になる（プレビューに
  `scale`を掛けない）。小さいとLCDの赤・緑・青の縦じま、35〜80で丸いLEDの粒（3つの重なった円）・黒いすき間・
  8粒ごとのモジュールの継ぎ目とむらへ移る。**画面の画素はキャンバスの画素の整数倍、縦じまがあるうちは3の倍数**
  （所有者の指摘と判断、2026-12-01「画素が30の時虹色に見えて画素が大きいと暗く見える」・2026-12-02「案Bがちょうど
  よさそう」）：キャンバスの画素の端数の幅の縞はキャンバスの画素とうなって広い虹色の帯になり（サイトの見本の400pxの
  画素30、1080pの画素15〜30のシャツ）、1本の縞が画素の端数の幅だと、2本の縞にまたがる画素を明るい方の色で
  丸めて絵が緑・赤紫に寄った。そこで画面の画素の幅`pitch`は3画素以上で、LCDの縞がある間（`led < 1`）は3の倍数
  （縞1本が整数の画素）、LEDだけになったら整数にする（細かい設定は小さいキャンバスでは同じ見え方になる。1080pでは
  画素0〜21が3画素）。縞の色はどの距離でも出す（遠いほどぼけて混ざる。距離で色を薄める作りは、モニター感が
  消えると所有者に言われて外した）。**LCDとLEDが混ざる大きさ（35〜80）は、LCDの見え方とLEDの見え方をそれぞれ
  露出・丸め・グロー・周辺減光まで仕上げて1で切ってから混ぜる**（1つのマスクに重ねると、粒の中心が緑の縞に重なり、
  緑だけ多く丸められて・切られて赤紫に寄った）。LCDだけ・LEDだけの大きさの結果は混ぜる前の作りと同じ。混ざる
  大きさでは1画素に2回の計算になり、1080pで約15ms重い。LEDの3つの粒が分かれて見えるのは見る距離30未満
  （近いほどはっきり）だけで、それより遠くは1つの中心の丸い粒（`_dieCentre`、`split`。このときは1回の切り取りで
  3色に使う）。粒は画素の約4分の3の幅（ガウスのσ0.3を5分の1で切る）で、黒いすき間を残して元の絵の明るさを
  保つ（以前は約半分の幅で、白が0.57・絵が元の6割の明るさになった）。白い絵がどの大きさ・距離でも72画素の
  まとまりごとに色の偏り2.5%未満であることを`monitor_screen_filter_test`が見張る。見る距離は、遠いほど網目をぼかし（`blur`）、画素の間をなめらかに
  つなぎ（`sharpness`）、光のにじみ・黒の浮き・撮影の縞・モアレを強くする。網目は列と行の表の積（`_Profile`の
  平均で画素の面積とぼけを含める）なので、画素ごとの計算は表を引くだけにすること。画面の画素の色は先に
  画素ごと（セル）にまとめ、行ごとに上下の2行を混ぜてから横に混ぜる。乱数は使わず、演出フィルターの
  ちらつき（param5）はフレームの番号だけで決まる（同じフレームは同じ絵。書き出しのコマの使い回しも
  そのままでよい）。不透明度は変えない（透明な所は透明のまま、色は不透明度以下）。演出フィルターは
  param1〜5＝画素の大きさ・見る距離・光のにじみ・周辺減光・ちらつき。1920×1080でAOT約65〜90ms（LCDとLEDが混ざる大きさが重い方）。
  `test/engine/monitor_screen_filter_test.dart`が、近くで色が分かれる・LEDのすき間が暗い・遠くでなめらか・
  キャンバスの大きさによらず同じ数の画素・不透明度・各スライダーが効く・描画/プレビュー/演出が同じ・
  フレームごとに同じ・保存を見張る。
- **演出フィルターだけの動く効果（所有者の依頼、2026-12-02「今描画フィルターには無い演出フィルター独自の
  動くフィルターってノイズか雨しか無いですよね？ここのレパートリーを増やしてほしいです。ノイズの種類を増やしたり
  動く霧のエフェクトを作ったり。」）**：`lib/engine/motion_effects_engine.dart`の`MotionEffects`。動くノイズは
  `param4`で種類を選ぶ（`AnimatedNoiseKind`：フィルムの粒〔以前の`applyAnimatedNoise`のまま。保存の既定の0〕・
  砂嵐・カラーノイズ・古いフィルム・グリッチ。強さ・量・粒の大きさは共通）。新しい種類は霧（`fog`：濃さ・速さ・
  霧の大きさ・流れる向き・下に溜める、色は`fadeColor`）、雪・花びら（`snow`：降る量・速さ・サイズ・風向き、
  `param5`で雪・花びら・紙吹雪、色。紙吹雪は決まった色の組）、光の粒（`sparkle`：量・速さ・サイズ・きらめき・色）、
  陽炎（`heatHaze`：強度・速さ・揺れの細かさ・かかる高さ）。追加のダイアログが種類ごとの既定値を入れる
  （`_withMotionDefaults`。`param5`の既定は255なので、雪を既定のまま作ると紙吹雪になる。種類を足すときはここに足す）。
  決まり：（1）絵はフレームの番号と効果のIDから作る種（`VhsNoiseEngine.seedFromString(e.id)`）だけで決まり、
  乱数の状態を持たない（同じフレームは何度描いても同じ絵。プレビューの`compute`と書き出しが同じで、GIFのコマの
  使い回しもそのまま。`_drawsAnewEachTime`には足していない）。（2）大きさ・速さは絵の短い辺（1080pxで1）に
  対する割合（キャンバスの大きさ・縮めたプレビューで同じ見え方）。（3）乗算済みの色のまま、どのチャンネルも
  不透明度を超えない（霧・雪・光の粒は透明な所にも重ねて描く、ノイズは不透明度を変えない、陽炎は4つの
  チャンネルを一緒にずらして読む）。以前からの
  フィルムの粒（`applyAnimatedNoise`）も半透明の画素で不透明度を超えていたので抑えた（不透明な画素の結果は
  前と同じ）。（4）画素ごとに重い計算をしない：霧・陽炎・砂嵐の値は約8pxのマス（`_cellOf`＝短い辺÷135）で
  求めて間をつなぎ、粒は行ごとのxorshift、雪などは降るものの周りだけを描く。1920×1080でAOT約6〜46ms
  （陽炎が重い方。VHS約80ms・モニター風約95msより軽い）。新しい種類は`EffectFilterType`の`rain`の後に足した
  （保存は名前で読むので順は保存に関係ない）。追加のダイアログの一覧が長くなったので、下の方の種類を押す
  testは`ensureVisible`してから押すこと。`test/engine/motion_effects_test.dart`・
  `test/timeline_motion_effects_test.dart`が見張る。
- **タイムライン素材（テキスト・画像・動画）の前後はレイヤー一覧ではなく
  `Scene.stack`（重なり順）で決まる**：素材はホームのフレームのレイヤーとして
  持つが、合成はプレビュー・書き出し・キャンバスの表示とも
  `stackFrameLayers`（`lib/engine/timeline_stack.dart`）を通す。素材を含む
  フレームを新しく合成する処理を書くときは、`ProjectService.layersOf`
  （レイヤーパレットの並び＝並び替え・結合の添字の基準）ではなく
  `stackedLayersOf`（プレビュー・書き出し、フレームのマスク込み）か
  `displayLayersOf`（キャンバス、マスク無し）を使い、`maskGroups`も
  `LayerCompositor.composite`へ渡すこと。重なり順の単位は列なので、列を
  消して番号を詰めるときは重なり順の列番号も詰める
  （`ProjectService.removeTrackRow`の`_stackWithoutRow`）。
  素材の編集はプレビューの下にパネルを出す方式（モーダルのシートだと
  プレビューが隠れる）で、パネルを出している間はプレビューを
  `ConstrainedBox`で45%までに抑えてパネルを`Expanded`にしてある。
  プレビューは高さを使い切らない`Flexible(fit: loose)`なので、Flexの配分の
  ままだと余りが空白になりパネルが細い帯になった（実際に踏んだ）。
- **タイムラインのプレビューの操作（フレーム数・全画面）は欄の端に固定する**：
  `timeline_screen.dart`の`_buildPreviewBand`が、プレビュー欄
  （`timelinePreviewArea`）の中央に絵を置き、全画面を右上、フレーム数を左下に、
  同じ48pxの枠・同じ下地で、それぞれの角から同じ4pxに置く（点対称。所有者の
  指摘、2026-12-01「右上の全画面ボタンと左下のフレーム数が対照的ではなく
  ばらばらの余白」。部品は`lib/widgets/playback_controls.dart`の
  `PreviewFullscreenButton`・`PreviewFrameCountBadge`で、作品詳細のプレビューも
  同じ）。2026-11-11の`ddda945e`（別のセッション）から、絵の大きさは
  欄と縦横比だけで決め、操作のために絵を縮めない（大きい絵には操作が
  重なってよい）。欄の高さもつまみで決め、縦横比で上限を掛けない。
  それ以前の「絵に重ねない（ユーザー指定）」決まり（操作の場所を絵の左右か
  上下に空ける）を置き換えたが、所有者の指定かどうかはコミットに書かれて
  いなかった（DISC099）。所有者の判断（2026-11-22）で今の作り（欄の端に固定し、
  絵と重なってよい）に確定した。
  ループの切り替えは置かない（dev_branchが消した。再生はいつも先頭へ戻る）。
  プレビューに操作を足すときもこの欄の端へ置き、
  `test/timeline_preview_controls_test.dart`とdev_branchの
  `requested_ui_all_captures_test` に通すこと。
- **再生欄（シークバーと再生の操作の列）は`lib/widgets/playback_controls.dart`の
  `PlaybackSeekBar`・`PlaybackTransportBar`だけで作る**（所有者の依頼、2026-12-01
  「アプリ内全体でこういう余計な余白は縮めたりばらばらのデザインをそろえたり」）：
  タイムライン・作品詳細・作品広場の作品の詳細・サムネイルを選ぶ2つのダイアログ・
  ホーム画面ウィジェットの絵を選ぶ画面・メイキングの画面（記録を1つずつ送る、2026-12-01）が、以前は別々の作り（シークバーの高さ48px・
  線の始まり・再生ボタンの形が3通り）だった。シークバーは高さ36px・線は欄の端から
  端まで（外の余白は呼ぶ側）、再生ボタンだけ差し色で塗った丸（主な操作）。時間の
  欄が無いときは`Wrap`（ダイアログは中身の固有の大きさを測るので`LayoutBuilder`を
  使わない。使うと「LayoutBuilder does not support returning intrinsic dimensions」）。
  新しく再生欄を作るときもこの部品を使うこと。
- **作品広場の縦画面モード（`community_shorts_viewer.dart`）はYouTubeのプレーヤーの
  上に何も重ねない**（YouTube API ServicesのRequired Minimum Functionality：
  埋め込みのプレーヤーの前に重ねる表示は一時的なものも不可）。所有者の提案
  （2026-12-01）で、動画を左上に寄せ、右に操作の列（作者・フォロー・ブックマーク・
  リポスト・コメント・概要欄・その他）、下にタイトルと投稿者の2行が入る大きさに
  する（低い画面・横に余る画面はタイトル以下を列の右）。「縦画面モードだからと
  いって横画面の時よりも確認できる情報が減ったりできる操作が減ったりすることは
  避けたい」（所有者）ので、概要欄は作品の詳細の画面の中身をそのまま出す
  （`CommunityWorkDetailScreen.embedded`、プレーヤー・上部バーなし）。作品の詳細に
  情報・操作を足したら縦画面でも見られる。地はテーマ・外観のパネルの背景色
  （動画の枠だけYouTubeと同じ黒）。再生中の動画をぼかして背景に敷くことは
  できない（プレーヤーの絵は読めず、重ねることも決まりで不可）。入口は
  作品広場の縦画面の側で作品を押すこと（所有者の判断、2026-11-30。ボタンを2つにしない）。
  上の帯は置かない：閉じるは操作の列の一番上、何本目か（`communityShortsPosition`）は
  一番下（所有者の指定、2026-12-01「別でバーを作るのではなく右側のアイコン群の列に追加」）。
  再生が終わったときの動き（同じ動画をもう一度・次の作品へ）も列に置く（YouTubeの
  埋め込みのプレーヤーに繰り返しのボタンは無い）。フォロー・ブックマーク・リポストは
  もう一度押すと外れ、コメント・概要欄はもう一度押すと閉じる。スマホでは欄は下から
  画面の幅いっぱいに出し、動画と操作の列はそろって欄の上へ移る（欄に重ねない）。欄の
  一番上のつまみで大きさを変え、画面の下まで動かして離すと閉じる（動画はYouTubeの最小
  200×200を下回らない）。列が入らない高さでは、印を重ねずに全部を同じ割合で小さくする
  （`communityShortsRailItems`の`FittedBox`）。作品広場の作品の詳細の再生欄はYouTubeの
  プレーヤーだけ（再生・シークバー・全画面はプレーヤー自身の操作。NIARIMのシークバー・
  再生の列は重ねて出さない、所有者の判断、2026-12-01）。
- **作品広場は横画面と縦画面に分かれる（所有者の判断、2026-12-01「有名SNSに倣って横画面のみと
  縦画面のみを完全に分けちゃう」「切り替えられることに気が付かないと実際の動画数よりも少なく見えますし
  自分が投降したはずの動画が見えないということにもなりかねないのでそれはちゃんとわかりやすく」）**：
  新着・ランキング・フォロー中・検索・ブックマーク・投稿者のページは、どれも一方の側
  （`CommunityOrientation`、`lib/models/community_orientation.dart`、作品の`isShort`）の作品だけを出す。
  側は`CommunityService.plazaOrientation`の1つで、どの一覧も同じ側、起動し直しても残す（保存キー
  `community.plazaOrientation.v1`、設定の引き継ぎでも移す）。切り替えは`CommunityOrientationSwitch`
  （`widgets/community_orientation_switch.dart`、横画面・縦画面の2つを並べた切り替え）を作品広場ではタブの
  すぐ下（上部バーの中に固定）、投稿者のページでは並び替えの上（固定）に置く。作品の上に浮かべない
  （一覧を隠さない。画面の下の真ん中に浮かべる案は採らなかった：作品と、左下の「↑」・浮かぶプレビューに
  重なる）。名前は「横画面」「縦画面」（入らない幅では印だけ、名前は吹き出しと読み上げ）。
  「ショート」「Shorts」とは呼ばない（YouTubeの商標をNIARIMの機能の名前に使わない決まりがあり、YouTubeは
  3分以内の縦長・正方形の動画をショートにするので意味も合わない）。気づかずに見落とさないための道：
  一覧の終わり・空の一覧に、もう一方の側に作品があればそちらへ移るボタン
  （`CommunityOtherOrientationButton`、`communityShowOtherOrientation`）と「この一覧に縦画面の作品は
  ありません」の文、投稿を終えたら投稿した作品の側へ移す（`community_post_screen.dart`の
  `_finishRegistration`）。側は絞り込みではない（「絞り込みを解除」で戻さない）。自分の投稿の画面
  （作品の管理）だけは今までどおり両方を出し、「総合／縦画面のみ／横画面のみ」の絞り込み
  （`VideoTypeFilter`）を残す（自分の作品が見えなくならないように）。作品の側は投稿のときに動画の
  縦横比で決める（`getVideoSize`〔`MainActivity.kt`、回転を含めた見える向き〕で縦が横より長ければ縦画面）。
  これは初めの値で、投稿の画面の「画面の向き」（`CommunityOrientationSwitch`、`keyPrefix:
  'communityPostOrientation'`）に選ばれていて、投稿する人は選び直せる（所有者の判断、2026-12-01
  「自動判定した画面比率がデフォルトで選択されていると楽」「どうしても選びたいなら変えられます」。
  横画面・縦画面はNIARIMだけの選択で、YouTubeへは送らない）。読んでいる間は選べず、読めない動画は
  横画面から始める。読み終える前に投稿を押したときは、入力の誤りを先に出し、読み終えてから送り始める
  （`_orientationCheck`）。縦長の動画はどちらの側で投稿してもサムネイルの前にYouTubeの処理を待つ。
  間違えた側は作品の管理の作品ごとの設定（`communityWorkOrientationSwitch`）で選び直せる
  （`PATCH /works/{id}`の`isShort`。どの索引のキーでもないので索引は書き換えない。前の版のサーバーが
  側を変えずに返したときは`CommunityOrientationNotSavedException`で「画面の向きを変えられませんでした」）。
  見張りは`community_post_orientation_test`・`community_post_quota_test`の最後の2つ・
  `community_work_orientation_test`・`backend/test/works-update.test.ts`。作品広場の一覧（作品カード・
  ランキングの行）には横画面・縦画面の印を付けない（どの一覧も一方の側だけなので。所有者「印は外して
  いい」）。両方を出す自分の投稿の画面の行だけ印を残す（`CommunityWorkOrientation`）。
  見張りは`community_orientation_split_test`・`community_header_matrix_test`。
- **投稿する動画は作品一覧の動画から選べ、動画にしていないプロジェクトは投稿の画面から書き出せる（所有者の
  指摘、2026-12-04「今作品広場に投稿する作品のデータってどこから持ってくるようになってますか？…投稿画面に
  プロジェクト一覧から作品を書き出すボタンを設置しておくか」）**：以前の投稿の画面は端末のファイル選択だけで、
  書き出した動画はアプリの領域（`ExportStorage.managedDirectoryIn`）にあるのでファイル選択からは見えず、
  プロジェクトしか無い人は投稿の仕方が分からなかった。「動画を選ぶ」は`showCommunityPostVideoSheet`
  （`lib/screens/community/widgets/community_post_video_sheet.dart`）を開き、作品一覧の動画
  （`ExportEngine.listExportedFileMetadata`の新しい順、YouTubeへ上げられるmp4・webm・aviだけ。GIF・静止画は出さない）・
  「プロジェクトを動画に書き出す」（プロジェクトを選ぶシート→`ExportScreen(forPost: true)`を`Navigator.push`。
  書き出した動画の道を`pop<String>`で返して投稿に使う）・「端末のほかの動画から選ぶ」（今までのファイル選択）を
  並べる。動画を選ぶ前はボタンの下に案内（`communityPostVideoHint`）。投稿のための書き出し（`forPost`、
  `/export/:id?for=post`も同じ）はGIF・連番の画像・「この速さで見る」を出さず（どれも投稿に使えないか、
  投稿の画面を外す）、形式の欄の下にその理由（`exportForPostNote`）、完了のダイアログは「この動画で投稿する」
  （`ExportDestination.post`）と「もう一度書き出す」だけ（作品一覧・プロジェクト一覧・タイムラインへ戻るは
  投稿の画面を外すので出さない）。書き出した動画は作品一覧にも残る。投稿のtestで動画を選ぶときは、シートの
  `communityPostDeviceVideo`を押してからファイル選択の偽物が答える。見張りは
  `community_post_video_source_test`。
- **YouTubeで削除・非公開になった動画の作品は作品広場から外し、YouTubeで戻ったら出す（所有者の依頼、2026-12-04
  「アプリ内どこかに作品広場に公開されている作品をyoutube上で削除したら作品広場からも消えることを書いておいてください」）**：
  サーバーの`src/lib/youtubeStatus.ts`・`src/batch/youtubeStatusCheck.ts`（日本時間の毎日4時以降、毎分の関数で49作品ずつ
  `videos.list?part=status`を読む）と、作品を開いたときの`/works/{id}/playback-status`が同じ決まりで外す・戻す（投稿から
  1時間は外さない、答えが信用できない・失敗したときは何も変えない、埋め込みを切った動画は再生できないと答えるだけで外さない）。
  使い方と決まりは`backend/README.md`の「YouTubeの公開状態の確認」。アプリの文は作品の設定の
  `communityMyWorksYoutubeStudioHelp`とヘルプの`helpCommunityDesc`（「通常1日以内」）。確認の頻度・猶予を変えたら、この2つの
  文も直すこと。
- **横画面の作品の詳細の再生欄を下へ送ると浮かぶプレビューへ小さくなる（所有者の指定、2026-12-01）**：
  `CommunityWorkDetailScreen._swipeDownToMiniPlayer`が再生欄を縦の送りだけを受ける見えない受け口で包み
  （プレーヤーの上には何も重ねない。タップ・横の送りはプレーヤーへ届く。youtube_player_iframeの縦の送りで
  全画面にする作りと同じ形）、72px以上下へ送ると`CommunityPreviewService.show(work, startSeconds:, playing:)`
  （`CommunityPlayerHandle`で読んだ再生位置と再生中か）で浮かぶプレビューを開いて詳細の画面を閉じる。
  縦画面の作品（縦画面モードから開く）は対象外。`community_detail_swipe_to_mini_test`。
- **つまみ（ドラッグハンドル）は`lib/widgets/drag_handle_bar.dart`の`DragHandleBar`**
  （所有者の指定、2026-12-01「アプリ全体でドラッグハンドルの上下ちょっと余白とりすぎ」）：
  幅40・高さ4の棒、上下の空きはシート（中身のどこでも動かせる）が6px、つまみをつかんで
  大きさを変える所が8px（横いっぱいがつかめる）。`showModalBottomSheet(showDragHandle:
  true)`の既定のつまみ（上下48px）は使わず、中身の一番上にこの部品を置く。
- **画面の高さを超えうる長い一覧のシートは`lib/widgets/tall_sheet.dart`の`showTallSheet`**（所有者の依頼、
  2026-12-04「キャンバスの設定を開くと1番上がスマホの通知表示と被ってるので少し下げて欲しいのと、閉じるボタンや
  表示領域を広げたり縮めたりするようのハンドルがなくて困ったので追加してください。いちばんうえまでスクロールした
  先でさらにスクロールすると閉じるようにしてください」）：`showModalBottomSheet(isScrollControlled: true)`の中身を
  `SafeArea`で包むだけでは、シートの道が上の余白を外してから中身を作るので、項目が多いとシートが画面の上まで伸び、
  最初の見出しが通知の帯の下に描かれた（キャンバスの設定/編集・レイヤーの詳細）。`showTallSheet`は`useSafeArea`で
  通知の帯・切り欠きの下に出し、開いたときは帯の下の高さの3/4（中身が低ければ中身の高さ）、見出しの行（48px）の
  真ん中に題（入らなければ出さない）と`DragHandleBar`、右端に×（48×48）。見出しを上下に引くと高さが変わり（上は
  帯の8px下まで）、帯の下の1/4より低い所で離す・下へはじくと閉じる。一覧を一番上まで送った後さらに下へ引くと
  シートが指に付いて下がり、72px以上で離す（一番上から引き始めた指は、はじいても）と閉じる。一覧の中の普通の
  スクロール・マウスのホイールは今までどおり。中身は`Column(mainAxisSize: min)`を渡す（スクロールと`clipListInk`は
  シートが置く）。高さの決まった・半分ほどのシート（`DraggableScrollableSheet`の0.55〜0.9、`ScrollableSheetBody`の
  9/16まで）はそのまま。`test/tall_sheet_test.dart`・`test/visual/canvas_edit_sheet_capture_test.dart`が見張る。
- **浮かぶ窓の見出しは1行で、キャンバスの集中モードの窓と同じ並び（所有者の依頼、2026-12-02
  「閉じると大きさを入れ替えて、詳細への上にドラッグハンドルを付けるようにして欲しいです。
  行を増やすのではなく1行の中に立てに積んでおさめる」「可能な限りこういうUI、デザイン、操作は
  揃えておきたい」「右上に閉じるボタン左上にリサイズ中央にドラッグハンドル」）**：左上に大きさ
  （`lib/widgets/resize_corner_glyph.dart`の`ResizeCornerGlyph`、左・上へ引くと大きくなり、右下の
  角は動かない。つかんだ所から指に付いてくる`DragStartBehavior.down`）、真ん中に題と共通のつまみ
  （`DragHandleBar`、真ん中をつかんで動かす。カーソルは`grab`）、右上に閉じる（印は18px）。
  アプリの浮かぶ窓は4つで、どれもこの形：集中モードの窓（`FocusModeMenu`、最小化と見出しの
  メニューも持つ）、キャンバスの資料ウィンドウ（`ReferenceWindow`のスマホの形）とキャンバス
  プレビュー（`FloatingCanvasPreview`、160×140〜480×480）は共通の`lib/widgets/
  floating_window_header.dart`の`FloatingWindowHeader`（高さ48px）、作品広場の浮かぶプレビュー（つまみは窓の左右の真ん中のまま〔所有者の依頼、2026-12-04
  「ドラッグハンドルの位置は変えず左右中央のままにしてください」〕、「詳細へ」は閉じるの左。**窓の
  操作〔大きさ・たたむ〕は左、中身の操作〔集中モードの窓の見出しのメニュー・資料ウィンドウの画像の
  追加・プレビューの「詳細へ」〕は閉じるの左**〔所有者の依頼、2026-12-04「スマホだと画面が小さく操作
  難しいと思うので、詳細へボタンをリサイズの右か閉じるの左に移動しましょう。…集中モードとかだと
  ボタンって右か左どっちにおいてます？それに合わせてほしい」。以前は「詳細へ」の真上につまみを積んで
  いた〕。「詳細へ」はボタンに見えるよう枠で囲む〔`OutlinedButton`、テーマの角丸で低いと楕円、枠の色は
  メニューの背景色と文字色の55%の間。所有者の依頼、2026-12-04「「詳細へ」がボタンに見えないので
  このまわりを楕円か角丸の四角で囲んでボタンらしく」。押せる所は48×48〕。「詳細へ」と閉じるの間は8px
  空ける〔所有者の依頼、2026-12-04「小さな画面でも誤操作が極力なくなるつくりを心がけてください」：
  ボタンは小さな窓でも48×48のまま、隣のボタン・つまみと重ねない〕。つまみは両側に8pxを残して
  24pxまで短くし（`DragHandleBar.width`）。**「詳細へ」の文字は行の高さ48pxに入るいつもの文字の大きさで、
  真ん中のつまみの横に入るときだけ。それ以外（文字1.3倍・2倍、狭い窓）は「i」の丸いボタン**
  （`lib/widgets/info_glyph.dart`の`InfoGlyph`、枠は36pxの円、押せる所は48×48、名前は吹き出しと読み上げ。
  所有者の依頼、2026-12-04「まん丸のボタンでインフォメーションアイコンみたいなのつけたほうが操作しやすく
  ないですか？x1なら文字のほうがわかりやすくていいんですけどx2になると窮屈」。行はどの文字の大きさでも
  48px）。幅200px
  前後の窓（正方形・縦長の作品のいちばん小さい窓）は真ん中に置くと右の2つのボタンに届くので、つまみは
  大きさと「詳細へ」の間に置く。再生・一時停止は
  YouTubeのプレーヤーの操作で、上の行には置かない〔所有者の判断、2026-12-02〕。最初は右下の、
  作品広場の浮かぶボタンの16px上〔下から88px〕に開く。**窓は再生する動画と同じ形**〔所有者の依頼、
  2026-12-02「フローティングプレビューの縦横比は再生する動画に比例するようにしてほしい」〕：動画の形は
  作品を作ったキャンバスの大きさ〔`projectCanvasWidth/Height`〕、無ければ縦画面の作品は9:16・横画面は16:9
  〔`CommunityPreviewService.aspectOf`〕。大きさは「その形でいちばん小さい動画エリア〔短い辺がYouTubeの要件の
  200px、16:9は356×200・9:16は200×356、`smallestPlayerFor`〕」に対する倍率〔`scale`、最初は1＝いちばん小さい形。
  所有者の依頼「デフォルトサイズもっと小さく」〕で持ち、長い辺は640まで。形の違う動画へ移っても同じ倍率。
  画面にその形が入らないときは形を保って縮め、それでも200より短い辺ができるときだけ200にする〔その分は
  YouTubeが動画の上下・左右に帯を出す〕。窓は整数のpxにそろえる〔小数の位置だと48pxの操作が47.99pxに測れた〕）。PCのドックの窓（`PcPane`）は窓ではなく
  列の区画なので別の作り。**どの浮かぶ窓も見出しのボタンは小さな窓でも48×48のまま、中身の操作と
  閉じるの間は8px空ける**（所有者の依頼、2026-12-04「小さな画面でも誤操作が極力なくなるつくりを
  心がけてください」。以前は幅300px未満で42px、240px未満で36pxに縮めていた）：窓のいちばん小さい幅を
  ボタンが入る幅にする（集中モードの窓248px＝大きさ・たたむ・メニュー・閉じる＋8px×2＋つまみ40px、
  資料ウィンドウ192px〔`FloatingWindowHeader.minWidthFor`〕、最初の幅264px）。画面そのものがその幅より
  狭いときだけ36pxまで縮める。新しく浮かぶ窓を作るときは`FloatingWindowHeader`を使うこと
  （`floating_window_header_test`・`canvas_card_j16_test`・`community_preview_responsive_test`）。
- **`dart format lib test tool`は他セッションの未整形ファイルまで書き換える**：
  別セッションがGitHub API経由で未整形のまま入れたファイル
  （`brush_texture_selector.dart`等）があり、全体にかけると無関係なファイルが
  数十〜百件変わる
  （`frame_strip_square_ratio_test.dart`や監査担当の`app_web_reference_*`も
  含む）。**自分が触ったファイルだけ**を指定して整形すること。同じく、別
  セッションが生成ファイル（`app_localizations_*.dart`）だけを手で直して
  ARBと食い違っていることがある（簡体字に繁体字が入っていた）。ARBが正なので
  `flutter gen-l10n`で戻す。

- **2つの操作を続けたときだけ起きる不具合は、操作の組のtestで探す（所有者の依頼、2026-12-01「『文字を
  動かしてからペンで描くと線が消える』のように、2つの操作を続けたときだけ起きる不具合は、1画面ずつの
  確かめでは見つかりません」）**：`test/canvas_operation_pairs_test.dart`（36操作）・
  `test/timeline_operation_pairs_test.dart`（38操作）・`test/home_operation_pairs_test.dart`（29操作）、
  2026-12-02に足した`test/home_tabs_operation_pairs_test.dart`（作品一覧・共有・ゴミ箱、36操作）・
  `test/project_detail_operation_pairs_test.dart`（作品詳細、22操作）・`test/community_operation_pairs_test.dart`
  （作品広場、40操作）・`test/rewards_operation_pairs_test.dart`（オパール・特典・ミッション、18操作）・
  `test/export_save_operation_pairs_test.dart`（書き出し・保存・メイキング、24操作）・
  `test/settings_operation_pairs_test.dart`（設定・自動塗り設定、24操作）が、本物の
  画面で操作A→操作B→確かめ（例外・画面とデータの一致・取り消し/やり直し・残ったクリップボード・Aの結果が
  残るか）を流す（オパール・作品広場は`buildAppProviders`のテストだけの引数`debugGoogleAuth`・
  `debugCommunityApi`で偽のログインとサーバーをつなぐ）。何も指定しないと見張りの組（見つかった不具合の組と代表の組、`_guardPairs`）と追加のtest
  だけ（数分）。全部の組は`PAIRS_ALL=1`で、1つの処理で流すとメモリが増え続けるので`PAIRS_A`でAを分けて
  流す（キャンバスは約100分、タイムライン・ホームは1束約12分）。**画面に操作を足したら、その操作を`ops`に
  足して全部の組を流すこと**。直した組は`_guardPairs`へ足す（名前の誤りは読み込みで落ちる）。
  タイムラインのフレームは**番号ではなく`Frame.identity`で「どのコマか」を覚える**（`lib/models/scene.dart`、
  `copyWith`は受け継ぎ、コンストラクタで作ったコマ〔新しいコマ・複製・読み込んだコマ〕は別。保存しない）：
  番号で覚えると、コマの挿入・削除・並べ替えの後に別のコマを指す（フレームのクリップボードが古いコマを
  貼った・断りすぎた、素材の行が古い位置のままだった）。シーンのクリップボードはシーンのIDで覚え、貼るときに
  消えていれば断って知らせる（`timelineSceneClipboardGone`）。表示していたシーンが消えたら、今のコマ・選択・
  再生を別のシーンを選んだときと同じく戻す（`_leaveVanishedScene`）。再生を止めるときはタイマーも止める
  （`_haltPlayback`。印だけ外すと次の再生で2つ目のタイマーが走った）。
  ほかの指定（2026-12-02）：`PAIRS_SEQ=<数>`でランダムな操作の並び（既定6手、`PAIRS_SEQ_LEN`・`PAIRS_SEED`、
  落ちた並びは`PAIRS_CHAIN=a,b,c`）、`PAIRS_HELD=1`（タイムライン：保持セルのある作品）、`PAIRS_WIDTH`・
  `PAIRS_SCALE`（画面の幅・文字の倍率）、`PAIRS_LANG`（タイムライン・ホームの表示の言語。キャンバスは
  日本語の文で探すので日本語だけ）。並びのtestは前の手が書き留めたコマの番号・タイルのキーを`Frame.identity`で
  追う（コマの複製・保持で後ろがずれる）。**このコンテナのメモリは16GBで、`flutter test`は1回ごとに約1GBの
  コンパイラを持つ**：組・並びを何本も同時に流すとカーネルに落とされ、残りのtestが「did not complete」になる。
  同時に流すのは2〜3本までにし、落ちた束は残りのAだけを流し直すこと。
- **プレビュー・サムネイル・フレーム一覧はキャンバス全体が既定（所有者の依頼、2026-12-06「プレビューやサムネイル、
  フレーム一覧、メイキングなどプレビュー系は全てデフォルトでキャンバス全体が収まるようにしてください」）**：
  タイムラインとプロジェクトの詳細のプレビュー、フレーム一覧（キャンバス・タイムライン）、移動のサムネイル、
  `compositeFrameThumbnail`（既定`wholeCanvas: true`）は描画範囲全体を縦横比のまま収める（`BoxFit.cover`で切らない）。
  カメラの見え方（書き出す範囲で切り抜きカメラを当てる）はプレビューの右下のボタン（`lib/widgets/preview_view_mode.dart`の
  `previewShowsCameraView`。2つが違う作品だけ出す`cameraViewDiffers`、アプリを閉じるまで、保存しない）で切り替え、
  キャンバス全体の間は書き出す範囲を`PreviewCameraFrame`の線で囲む。素材の枠（ギズモ）もプレビューと同じ見え方で置く
  （キャンバス全体なら出力の大きさ・カメラを渡さない）。書き出しとホーム画面ウィジェット（`wholeCanvas: false`。
  タイルいっぱいに敷く決まり）は書き出す範囲のまま。新しいプレビューを足すときもこの見え方に従うこと
  （`test/preview_whole_canvas_test.dart`）。
- **タイムラインのプレビューの高さのつまみは見えている高さから動かす（2026-12-06）**：保存した割合の高さは置ける高さより
  大きいことが多く、そこから足し引きすると動かなかった。つまみで高さを決めた後（`timelinePreviewHeightChosen`）だけ
  トラックを1行残すまで広げられ、決めていないときは既定の並び（トラックに4分の1）のまま（`_PhoneTimelineLayout.userSized`）。
  作品詳細（作品広場）のつまみは`DragStartBehavior.down`。つまみのtestは本物の指で（`tester.startGesture`＋何回かの
  `moveBy`、`test/preview_resize_drag_test.dart`）。タイムスタンプは押すと移動だけで、長押し・右クリック・
  メニューキーで編集・削除のメニュー。分割モードのバーは、今「分割する」を押すと何が起きるかの文（再生位置に付いていく）・
  選び方・「選択を解除」「キャンセル」「分割する」と、素材の行の分かれる所の線。

## 人間の実操作が必要な項目（ストア公開前に必ず確認・最重要）

AIによるコード修正だけでは完結せず、所有者（事業者）のアカウントでの操作が要る
項目。2026-11-25時点で、CIの記録で確かめた状態を書く。一覧の正は
`docs/work-audit/state/ASTRA_AUDIT_STATE.md`の「人の作業の一覧」。

**済んでいるもの（コードとCIで確かめた）**：

- **リリースの署名**：`android/app/build.gradle.kts`は`NIARIM_UPLOAD_KEYSTORE_PATH`・
  `NIARIM_UPLOAD_STORE_PASSWORD`（別名`niarim_upload`）でupload鍵を読み、無ければ
  リリースのビルドを止める（デバッグ鍵へ逃げない）。CI（`build-apk.yml`）は
  Repository Secretsの`NIARIM_UPLOAD_KEYSTORE_BASE64`・`NIARIM_UPLOAD_STORE_PASSWORD`
  （CIのデバッグ鍵は`NIARIM_DEBUG_KEYSTORE_BASE64`・`NIARIM_DEBUG_STORE_PASSWORD`）から
  鍵を戻し、2026-11-24のrelease APK（run 87）は署名して成功している。鍵とパスワードは
  リポジトリに置かない（`android/.gitignore`が`key.properties`・`*.keystore`・`*.jks`を
  除く）。鍵をなくすと同じ`applicationId`で更新できないので、所有者が安全に保管する。
- **AdMob**：App IDは`AndroidManifest.xml`のNIARIMの物（`ca-app-pub-4380578821900659~…`）、
  バナー・正方形の広告ユニットは`build-apk.yml`がリリースのビルドへ`--dart-define`で渡す
  （`NIARIM_ADMOB_ANDROID_*_AD_UNIT_ID`、Repository Variablesで差し替えられる）。
  デバッグとtestはGoogleのテスト用IDで、リリースでテストIDは使わない
  （`admob_provider.dart`）。Webの`app-ads.txt`も置いてある。
- **バックエンド**：`backend-ci.yml`がAWSのOIDCのロール（`AWS_DEPLOY_ROLE_ARN`）で
  `cdk deploy`し、`GOOGLE_CLIENT_ID`・`YOUTUBE_API_KEY`はSecretsから渡す。APIは東京の
  Lambda Function URL（`build-apk.yml`の`NIARIM_API_BASE_URL`）。購入はGoogle Playの
  購入トークンをサーバーで確かめ（`backend/src/lib/playVerification.ts`）、報酬広告は
  AdMobのSSV（`admobSsv.ts`）で確かめる。
- **プライバシーポリシーの問い合わせ先**：`privacyPolicyArt9Body`（7言語）に
  サポートの窓口を書いてある。
- **特定商取引法に基づく表記**：Webの`/tokushoho/`（販売事業者MIRANIMA、代表者と
  電話番号は請求があれば遅滞なく開示）。アプリは設定の一番下の行から開く。

**所有者のアカウントでしかできないもの**：

1. **Google Play Console**：アプリの登録、サブスクリプション商品
   （`lib/services/premium_service.dart`の`niarim_premium_monthly`・
   `niarim_premium_yearly`と商品IDを完全に一致させる）、ストアの掲載情報
   （掲載文の案・512pxのアイコン・7言語のフィーチャーグラフィック、電話・7インチと10インチのタブレット・
   Chromebookのスクリーンショット、紹介動画〔YouTubeへ上げてURLを入れる〕は`store/aso/`。作り直し方は
   `store/aso/assets/README.md`）、
   コンテンツのレーティング・対象年齢・データセーフティのアンケート、
   Play App Signingの鍵の登録（Googleが配る鍵のSHA-1をGoogleログインのOAuth
   クライアントにも登録する）、ライセンステスターでのテスト購入。購入確認のサービスアカウントには、
   注文・定期購入の確認の権限に加えて、アプリ内の解約のための「注文と定期購入の管理」の権限も付ける。
2. **AdMob**：ストアに公開した後、AdMobのアプリをストアのアプリとつなぎ、
   審査（app-ads.txtの確認を含む）を通す。
3. **作品広場の通報の運用**（所有者が対応、目安は10営業日以内、2026-11-25）：
   仕組みは`backend/`にある（管理用API`/admin/…`、新しい通報を support@ へ件名
   「[NIARIM通報]」で知らせる、別々の3人以上の通報やAIが重大と判定した作品の自動の
   一時非表示、違反の記録3つで投稿停止。`backend/README.md`の通報の節）。管理画面はWebの
   `/admin/`。**AnthropicのAPIキーは使わない**（所有者の判断、2026-11-25「AnthropicのAPIキーは
   使わない方針に」。APIキーでの判定・管理画面の入切・`@anthropic-ai/sdk`・SSMの
   `anthropic-api-key`は外した。通報のワーカーはAIを呼ばない）。**AIの判定はMuseで行う**（2026-12-03にClaudeからMuseへ切り替え。手順は`backend/README.md`の「Museでの判定」）：管理画面の「AIに頼む文をコピー」→Museとのチャット→答えを`POST /admin/triage/results`で貼り戻す。`/triage-bot/...`のAPIと管理画面の「下見の鍵」（`nrtb_…`、サーバーにはハッシュだけ）は残してあるが、何も動かしていない。Claude Codeの定期実行の予定「NIARIM 通報の自動の下見」と「NIARIM 通報の下見を開始（2027-01-01）」は所有者の指定（2026-12-04「claudeの予定は消しちゃっていいです」）で消した。クラウドの「NIARIM」環境のネットワークの秘密（Lambdaのホストの`/triage-bot/`に`Authorization: Bearer`）と`i.ytimg.com`の許可は残っている（要らなければ所有者が環境の設定画面で外す）。所有者の作業：SSMの
   SecureString（`/niarim/moderation/admin-emails`・`resend-api-key`とも作成済み、
   2026-11-25）、Backend CIの手動のデプロイ（デプロイ用のロールに
   `lambda:GetFunctionConfiguration`が要る。`backend/README.md`のCI/CD）、GoogleのOAuth
   クライアント（Web）の承認済みのJavaScript生成元に公式サイト（済み）。アカウント・
   データ削除の依頼はWebの`/account-deletion/`（同じクライアントIDをWebの設定に入れる）。
4. **実機での確認**：`ASTRA_AUDIT_STATE.md`の「人の作業の一覧」の実機の表
   （タッチ・筆圧、共有、書き出した動画の再生と音、ウィジェット、R8のリリースビルドの
   起動、PC/DeX、課金・広告・コインの本番の流れ）。

## 現在の未完了事項（その他・概要）

- **全面監査は完了**（2026-11-24、`ASTRA_AUDIT_STATE.md`の「全面監査の締め」）。
  PR #16（タイムラインの編集・動画の実フレーム・音の高さ）は2026-11-25に
  dev_branchへマージした（`48f71f57`）。経緯と仕様は
  `docs/AI設計書/33_PR16引き継ぎ（タイムライン編集・動画フレーム）.md`。
- **利用規約・プライバシーポリシー**は7言語の文案を所有者が確認済みとして扱う
  （所有者の指定、2026-11-25「法務確認はOKとして作業進めてください」）。文を変えて
  同意を取り直すときは`kLegalDocumentsVersion`を上げる。
- **実機でしか真偽を確認できない懸念**：フレーム一覧のタップ・スワイプの吸着、
  AVI・MP4の音の実機での再生、PC/DeXの見え方、マーカーペンの描き味、
  R8有効ビルドの実機での起動（上記「繰り返し踏んだ地雷」参照）など。


## 日本語のユーザー向け文章と yomiyasu

- 上流 `nanaism/yomiyasu` の Agent Skill（SKILL.md記載のversion 3.4.1、上流commit `3979c750b5e1fe9892bd47bb354f0fb51d534ff2`）を `.claude/skills/yomiyasu/` と `.agents/skills/yomiyasu/` に導入している。両方の内容は同一に保ち、更新時は上流の参照元とライセンスを確認する。
- 日本語のユーザー向け文章を新規作成・推敲するタスクでは、草稿後の文章確認にこのスキルを使う。対象はアプリ内のラベル・説明・通知・エラー文、オンボーディング、ヘルプ／チュートリアル、ストア掲載文、サポート文面など。
- コード・設定・識別子・API仕様・テスト・技術的な値をスキルに通さない。Dart/ARBを編集するときもファイル全体を渡さず、日本語の値だけを推敲対象にする。ARBのキー・型・ICU構文・プレースホルダー・改行・書式は保持する。
- 適用対象は日本語だけとする。英語など他の6言語はこのスキルで書き換えず、各言語の翻訳と意味の一致は既存の多言語確認手順で別に検証する。
- スキルを導入しただけで既存文言を一括変更しない。所有者が確認済みの利用規約・プライバシーポリシーなどの法的文書は、明示的な変更依頼がない限り対象外とする。仕様上の定義・数値・条件・機能の制約も変えない。
- 意味・条件・否定・例外・断定の強さを維持する。検査スクリプトを実行できなかった場合は、実行済みと報告しない。
