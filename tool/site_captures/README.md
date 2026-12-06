# 公式サイトのアプリの画面（撮り直しの道具）

公式サイト（`niarim-web`）に載せているアプリの画面は、ここのtestで本物の画面を
組み立てて撮る（テストスイートには入れていない）。どれも`flutter test`で1言語ずつ
流し、`CAP_LANG`（ja/en/es/fr/ko/zh/zh_Hant）で言語、`CAP_OUT`でPNGを置くフォルダを
選ぶ。重いので同時に流すのは2〜3本まで。

| 道具                         | 撮るもの                                                                | サイトのファイル                                                                                                             |
| ---------------------------- | ----------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `gallery_capture_test.dart`  | 9画面×4色、スマホ（320×569、2倍）とPC（1440×900）                       | `app-captures/[pc-]<画面>[-v2〜v4]-<言語>.webp/.avif`                                                                        |
| `autofill_capture_test.dart` | 自動塗りの前後のキャンバス・作品の画面・自動塗り設定のパーツ            | `app-captures/autofill-before/result-<言語>.webp`、`engine/share-project-detail-v2-*`、`engine/autofill-settings-parts-v2-*` |
| `plaza_capture_test.dart`    | 作品広場（偽のサーバーが見本の9作品を返す。`CAP_THUMBS`に1.png〜9.png） | `app-captures/plaza-v7-<言語>.webp`                                                                                          |
| `screens_capture_test.dart`  | `CAP_MODE`＝widgets・themes・saves・speech                              | `engine/widget-*-v3-*`・`engine/theme-*-v2-*`・`engine/save-*-v2-*`・`engine/timeline-speech-timestamps-v3-*`                |

サイトの言語の名前は、zh→zh-Hans、zh_Hant→zh-Hant、jaは`app-captures`では付けない。

## 2026-12-06の撮り直し（dev_branch `292c1289`）で使った値

同じ日に、キャンバスの上部バーの出る画面だけを dev_branch `0a172adb` で撮り直した
（`0aecff26`で上下反転が上部バーから設定/編集メニューの「表示」へ移ったため）：gallery は
`--plain-name "canvas, layers, onion skin"`（canvas・layers・onion-skin、スマホとPC）、
autofill は前後のキャンバス（`autofill-before/result-<言語>.webp`）。値は下と同じ。
キャンバスの上部バー・下の段を変えたら、この2つを撮り直すこと。

さらに同じ日に、ツールバーの既定の並び・ブラシ設定のボタンの削除・スマホの上部バーの小さく詰めた印（`647a6df7`）と、
タイムラインのコマのサムネイルをキャンバス全体が収まる見え方にしたこと（`3a245fc3`）に合わせて、dev_branch `cc954e40` で
撮り直した：gallery は `--name "canvas, layers, onion skin|timeline and sound clip"`（canvas・layers・onion-skin・timeline・
audio-editor、スマホとPC）、autofill は全部。差し替えたのは canvas・layers・onion-skin・timeline（スマホとPC）と前後の
キャンバス。audio-editor（シートがタイムラインを覆う）と、同じ回で撮った共有の作品の画面・自動塗り設定のパーツ（`engine/`）は
前の画像と見た目が同じだったので差し替えていない。読み上げのタイムライン（`engine/timeline-speech-timestamps-v3-*`）は、
撮った絵（36コマの`CAP_ART`）・言語ごとの声のWAV・セリフ・タイムスタンプの値が残っていないので撮り直していない（コマの
サムネイルの上下に約2pxの帯が付くだけの違い）。タイムラインのプレビュー・コマのサムネイルを変えたら timeline も撮り直すこと。

- gallery：画面の名前の対応は`01_canvas_default`→canvas、`02_canvas_layer_panel`→layers、
  `03_canvas_onion_skin`→onion-skin、`04_timeline_default`→timeline、
  `05_timeline_audio_editor`→audio-editor、`06_save_tree`→save-tree、`07_export`→export、
  `08_workspace`→workspace、`09_widget`→widget。webpは品質80、avifは品質66・速さ4。
- autofill：作品の画面は`crop.txt`（プレビューの上端と操作の列の下端、画素）から
  (0, 上端−4, 720, 下端+24)を切り、サイトの`img.share-project-detail.h`をその高さにする。
  パーツは上の600×800。前後のキャンバスは640×1138をwebp品質80。
- plaza：360×760の2倍、webp品質82。
- widgets：`CAP_WIDGETS="create-theme:create:square;create-blue:create:square:FF3E7CD5:FFFFFFFF;plaza-theme:plaza:square;plaza-green:plaza:square:FF3E9E7B:FFFFFFFF;plaza-wide-navy:plaza:wide:FF293E67:FFFFFFFF"`。
- themes：`CAP_SIZE=360x720@2`、`CAP_ART`（512×512の絵）、`CAP_ART_FRAMES=1`、
  `CAP_THEMES="default_light,blue_dark,dusty_green_light,purple_dark"`（default_lightは
  サイトのred-light）。作品の画面は上の720×850、テーマ・外観は(0, 590, 720, 1440)。
- saves：`CAP_SIZE=360x720@3`、`CAP_STAGE_DIR`（ラフ・線画・色・色トレス・別案の512×512）、
  `CAP_SAVES`と`CAP_SLOTS`は各言語の保存の名前、`CAP_SLOT_MAX=5`。スロットは
  (0, 336, 1080, 1875)、ツリーは(0, 621, 1080, 2160)。幅360・720の写しも作る。
- speech：`CAP_PC=1`・`CAP_SIZE=1280x800@2`・`CAP_ART`（36コマ）・`CAP_FPS=12`、
  読み上げのWAV（`CAP_WAV`）の声の区切りから口あけ・口とじのタイムスタンプを置く
  （サイトの文の時刻と同じになる）。(0, 981, 2560, 1306)を切り、幅1024・1536・2048の写しも作る。
  engineの画像はwebp品質88。

`engine/`の画像はブラウザに30日覚えられるので、差し替えるときは名前を変え、
`public/features/index.html`と`public/js/i18n-dict-showcase.js`の参照を新しい名前にして、
前のファイルを消す。`app-captures/`は覚えられないので同じ名前でよい。
