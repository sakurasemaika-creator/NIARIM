# Google Playのストア掲載情報の電話用スクリーンショット（候補）

> **2026-12-06から、ストアに載せる画像は`tool/store_listing/`で作る**：見出しの文と端末の枠を付けた電話・7インチと
> 10インチのタブレット・Chromebookのスクリーンショット、フィーチャーグラフィック、紹介動画を7言語で
> `store/aso/assets/`へ置く（使い方は`store/aso/assets/README.md`）。このフォルダの道具は見出しの無いそのままの
> 画面を撮るもので、`store/aso/assets/screenshots/`は置き換えて消した。撮った画面を使うときは`build/`に置く。

`store_screenshot_test.dart`は、アプリの本物の画面を既定の配色で組み立てて撮る（テストスイートには入れていない）。
画面は360×640（論理）を3倍で、1080×1920（9:16）。Google Playの電話用スクリーンショットの決まり（各辺320〜3840px、
長い辺は短い辺の2倍まで、24bitのPNGかJPEG）に合い、おすすめに載る条件（各辺1080px以上・4枚以上）も満たす。

```bash
CAP_LANG=ja flutter test tool/store_screenshots/store_screenshot_test.dart
```

`CAP_LANG`は ja/en/es/fr/ko/zh/zh_Hant、`CAP_OUT`でPNGを置くフォルダ（既定は`build/store-screenshots/<言語>`）。
撮ったPNGは透明度の情報を持つので、`flatten.py`で24bit（RGB）に直して`store/aso/assets/screenshots/<ストアの言語>/`へ置く
（ja→ja-JP、en→en-US、es→es-ES、fr→fr-FR、ko→ko-KR、zh→zh-CN、zh_Hant→zh-TW。フィーチャーグラフィックと同じ名前）。

撮る画面（作品は公式サイトと同じ5コマのボールのバウンドと、枝分かれした保存。広告は出さない＝プレミアム会員の画面）：

1. `01_canvas_onion_skin`：キャンバス（つぶれたコマ、前後のコマのオニオンスキン）
2. `02_canvas_layers`：レイヤーのパネル
3. `03_timeline`：タイムライン
4. `04_save_tree`：セーブツリー
5. `05_export`：書き出し
6. `06_home`：プロジェクト一覧

プレミアムの画面は撮らない（価格はGoogle Playから端末で読むので、テストでは出ない）。
