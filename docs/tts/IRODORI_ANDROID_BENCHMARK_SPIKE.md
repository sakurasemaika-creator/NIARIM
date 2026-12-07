# Irodori-TTS Android benchmark spike

作成日: 2026-12-07  
基点: `dev_branch` / `9dddb4ce3b38be6a685412554a28dc477a6a1fb9`  
目的: Irodori-TTS v4.1 Small-MF (4-step) と Small (40-step) を、同じAndroid端末・同じ参照音声・同じ文章で比較し、NIARIMの「標準品質 / 高品質」の採否を判断する。

## 現在の結論

- 比較対象は、第三者配布の `david419kr/Irodori-TTS-v4.1-Mobile-MNN` にある `small-mf-w8` と `small-w8`。W8を先に比較し、W4はメモリ不足・容量削減の代替候補として別試験にする。
- 配布READMEはSmall-MFをMeanFlow 4ステップ、SmallをRectified Flow 40ステップと説明している。W8/W4はDiT重みの保存精度を意味し、全パイプラインが整数演算になるわけではない。codec decoderはW8 CPU、reference encoderは非量子化、condition encoderはFP32 ONNXである。
- この配布物はモデルデータのみで、README内にAndroid推論エンジンのソースコードや、NIARIMに直接取り込めるFlutter APIは含まれていない。さらに公開manifestでは `quality_validated: false`、decoderの検証状態も `candidate_not_phone_validated` とされている。したがって、モデルを取得しただけでは音声生成できず、まず推論パイプラインの実装・検証が必要。
- `mnn_engine` Flutter packageはMNNのLLMをロードしOpenAI互換チャットAPIとして提供する独立プラグインであり、このTTSモデルの複数のMNN/ONNXコンポーネントを実行するIrodori推論パイプラインの代替にはならない。現時点では依存追加しない。
- よって、この最初のコミットはベンチマークの条件・合否基準・統合境界を固定するための調査記録。未検証のランタイムを仮定した実装や、動作していないUIを「実装済み」とは扱わない。

## 比較対象

| NIARIM上の候補 | 配布variant | 推論方式 | step数 | 初期方針 |
|---|---|---:|---:|---|
| 標準品質 | `small-mf-w8` | MeanFlow | 4 | 第一候補 |
| 高品質 | `small-w8` | Rectified Flow / Euler + CFG | 40 | 実機の速度・品質を確認して採否 |

モデル配布元: https://huggingface.co/david419kr/Irodori-TTS-v4.1-Mobile-MNN  
上流Small: https://huggingface.co/Aratako/Irodori-TTS-v4.1-Small  
上流Small-MF: https://huggingface.co/Aratako/Irodori-TTS-v4.1-Small-MF  
MNN: https://github.com/alibaba/MNN  
関連Flutterプラグイン（TTS用ではないため採用保留）: https://github.com/ArkaneFans/mnn_engine

配布元のREADME / model catalog / 各pack manifestはモデル取得時に再確認し、revisionと各ファイルのSHA-256を固定する。ブランチに巨大なモデルファイルはコミットしない。

## 既存NIARIMコードとの接続点

- 現行のAndroid標準TTS: `lib/services/android_tts_service.dart`
- 既存のAndroid MethodChannelとTTS実装: `android/app/src/main/kotlin/com/niarim/niarim/MainActivity.kt`
- 読み上げダイアログと音声素材・タイムライン登録: `lib/screens/timeline/timeline_screen.dart`
- 既存UI失敗ケースのテスト: `test/timeline_read_aloud_dialog_test.dart`

既存 `com.niarim.niarim/text_to_speech` チャネルは維持する。新エンジンは別チャネル（仮名 `com.niarim.niarim/irodori_tts`）と独立サービスに分け、従来Android TTSをフォールバックとして残す。検証段階では既存の読み上げダイアログを置換せず、検証専用画面またはdebug-only入口から呼び出す。正常なWAVが生成できることを確認してから既存の素材追加処理へ接続する。

### 推論エンジン統合の前提

モデルパックには、MNNファイル、ONNXファイル、重みデータ、tokenizer等が混在する。必要な処理（tokenizer、duration予測、テキスト/字幕条件付け、参照音声・話者特徴抽出、DiTサンプリング、codecデコード、48kHz mono PCM生成）を一貫して呼び出すAndroid実装が必要。単にMNN Interpreterを生成するだけでは完成しない。

実装前に、配布者が参照している「Irodori Android engine」のソース/APIが別途公開されていないか確認する。利用可能な再利用コードが見つからない場合は、次の選択肢を比較する。
1. 配布者の推論コード/API提供を確認する。
2. MNN + ONNX Runtimeを用いてKotlin/JNIでパイプラインを移植する。
3. 既存のAndroid実績があるONNX INT8版を標準品質用の暫定候補として維持し、40-step Smallの移植は別途実施する。

MNNモデルの変換バージョン（manifest記載）と、採用するAndroidネイティブライブラリのバージョンを一致させること。MNN 3.6.1向けに変換されたモデルを、別バージョンのruntimeで動かす場合は互換性試験を先に実施する。

## 公平な端末比較手順

### 固定条件

- 同じGalaxy端末、同じAndroid OS、同じアプリbuild、同じ電源/省電力状態。
- 画面録画・ゲームモード・省電力モード等、負荷に影響する条件を記録。
- 同じ本人の参照音声を使う。本人が録音・利用を明示的に許可した音声のみ。
- 参照音声は同じ内容・同じ前処理・同じ長さに固定（まず30秒程度の明瞭な日本語音声を候補とする）。端末内に保持し、外部送信しない。
- 同じテキスト、同じcaption/style、同じ出力形式（mono 48kHz PCM/WAV）を使う。
- まずW8同士を比較する。W4を混ぜて「品質差がステップ数による」と誤認しない。

### 試験用文章（すべて両モデルで同一）

1. 短文: 「こんにちは。これはNIARIMの音声合成テストです。」
2. 日常文: 「今日は新しいアニメーションを作ります。完成したら、音声と映像を合わせて確認しましょう。」
3. 読み分け: 「明日は一日中晴れる予定です。六月一日に、二十人で会場へ行きます。」
4. 英数字・専門語: 「NIARIM v4.1、48 kHz、Android、MNN、ONNX Runtimeの動作を確認します。」
5. 長文: 200〜250文字程度の固定文章（モデルmanifestの最大テキスト長以内）。

実装したら試験文章を固定fixtureとして保存し、モデル間で文章を変えない。

### 記録する指標

| 指標 | 記録方法 |
|---|---|
| 初回モデル読み込み時間 | 起動からモデルreadyまで |
| 参照音声の特徴抽出時間 | reference conditioningの完了まで |
| 初回生成時間 | ボタン押下からWAV確定まで |
| 暖機後生成時間 | 同一文を最低5回生成し中央値・最小・最大を記録 |
| 音声実時間比 (RTF) | 生成時間 ÷ 生成された音声の長さ |
| メモリ | Android Debug.MemoryInfoのPSS、Java heap、native heap、ピーク値 |
| 空き容量 | ダウンロード前・後、モデル削除後 |
| 温度/スロットリング | 試験前後の端末温度・thermal status（取得可能な範囲） |
| 実行環境 | CPU/GPU backend、thread数、ABI、OS、端末型番 |
| 音質 | 同じ音量に正規化したA/B試聴。読み間違い、声質類似、自然さ、ノイズ、途切れを評価 |
| 安定性 | OOM、クラッシュ、長時間停止、WAV破損、2回目以降の劣化 |

モデル読み込み時間と音声生成時間は分けて報告する。測定は各文章につき初回1回 + 暖機後5回を基本とし、モデルごとの実行順序は交互にして熱やキャッシュの偏りを減らす。

## 暫定合格基準（実測値で調整）

- 5試験文すべてでクラッシュ・OOM・空WAVがない。
- 連続試験後も生成時間と音質が大きく悪化しない。
- 参照音声を変えずに、文章を変えても同一話者として聞こえる。
- 速度は短文だけでなく長文でも実用範囲であること。最終判定は単一文のRTFだけでしない。
- 高品質版が標準版より遅い場合でも、その遅さに見合う音質差をブラインド試聴で確認できること。
- モデル利用可能容量、RAM、対応ABI、OS条件を明示できること。CPUコア数だけで対応可否を決めない。
- R8有効のreleaseビルドでも動作すること。既存のproguard設定は、実際にネイティブ/JNIライブラリを導入した段階で必要なkeepルールを追加して検証する。

## 参考ベースライン（別実装のため直接比較不可）

以前確認したONNX INT8版では、Galaxy Z Fold6で約4.9秒の文を4ステップ生成するのに8.2秒、ピークRSS約1.32GBという第三者計測がある。これはMNN版・40-step版の性能予測には使用しない。あくまで「Androidで4-step版をローカル生成した際の既存の参考値」として扱う。

## 現在の作業状態

- [x] `dev_branch` の現行HEADを確認
- [x] 既存TTSチャネル・Flutterサービス・タイムライン追加経路を確認
- [x] 比較用の独立ブランチを作成
- [x] MNN配布物のモデル構成と検証状態を整理
- [ ] Irodori Android engineの実行ソース/APIを特定
- [ ] 推論エンジンとライセンスの再確認
- [ ] モデルをアプリ外部から取得する仕組み（revision固定・再開・SHA-256検証）を実装
- [ ] Androidネイティブ推論アダプターを実装
- [ ] debug-only比較画面と測定ログを実装
- [ ] 同一端末でSmall-MF W8 / Small W8を測定
- [ ] A/B音質試聴と結果記録
- [ ] R8有効ビルド、既存TTS回帰テスト、クラッシュ/OOM試験

## 注意

このブランチの現コミットは、調査とベンチマーク設計を固定する最初のスパイクであり、まだ音声を生成する実装やAPKではない。推論エンジンが確認できるまで既存アプリのTTS動作を変更しない。
