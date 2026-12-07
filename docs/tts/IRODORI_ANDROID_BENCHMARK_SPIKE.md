# Irodori-TTS Android benchmark spike

作成日: 2026-12-07  
対象ブランチ: `feature/irodori-tts-android-benchmark`  
基点: `dev_branch` / `9dddb4ce3b38be6a685412554a28dc477a6a1fb9`

## 目的

Irodori-TTS v4.1 Small-MF（4-step）とSmall（40-step）をAndroid端末で同じ条件で実行し、NIARIMの「標準品質 / 高品質」として採用できるかを判断する。本人が利用を許可した参照音声だけを端末内で処理し、入力文・録音音声を外部へ送信しない。

## 重要な方針変更（2026-12-07）

初期案では第三者配布のMNNモデルパックを比較対象にしたが、配布物にはAndroid推論エンジン本体が含まれず、公開manifestでも音質・スマホ検証が未完了だった。そのため**MNNパックを現時点の主経路にはしない**。参考候補として記録に残す。

現在の主経路は **ONNX Runtime Android（まずCPU）** とする。

理由:
- Irodori v4.1 Small-MFとSmallの両方をONNX化した公開モデルが存在する。
- 別のRust実装 `utyujinn/irodori-onnx` はv4.1-Small-MFの推論パイプラインをONNX Runtimeで実装し、CPU上のPyTorchとの一致試験を公開している。Android対応は未検証だが、既存のRustパイプラインをARM64 Android向けに移植する出発点がある。
- MicrosoftはAndroid向けONNX Runtime AARとC/C++共有ライブラリの利用方法を公式に案内しており、Maven Centralに1.23.2がある。Rust側の `ort 2.0.0-rc.11` はONNX Runtime 1.23を対象にしているため、まずAPI/ABIの整合を確認する。

ただし、**ONNX化済みモデルがあることはAndroid CPUで快適に動く証明ではない**。公開WebGPU実装者の日本語TTSツールは、計算時に約3GBのメモリを使用し、AndroidではGPUメモリを確保できない端末が多いため日本語TTSを停止している。これはWebGPU経路の制限であり、ONNX Runtime CPU経路の実測結果ではないが、Androidメモリ検証が最重要であることを示す。よって、WebGPUをそのままWebViewへ埋め込む案は採用しない。

## 比較対象モデル

### ONNXモデル一式（Small-MF / Small共通）

配布元: https://huggingface.co/ryusei-46/Irodori-TTS-v4.1-ONNX-WebGPU

| ファイル群 | 用途 | 公開サイズ |
|---|---|---:|
| `shared/encoder.onnx` | テキスト / キャプション符号化 | 644 MB |
| `shared/duration.onnx` | 発話長予測 | 44 MB |
| `shared/decoder.onnx` | 潜在表現から48kHz波形へ | 167 MB |
| `shared/dac_encoder.onnx` | 参照音声符号化 | 56 MB |
| `shared/speaker.onnx` | 話者表現生成 | 122 MB |
| `dit-meanflow/dit.onnx` | Small-MF DiT | 749 MB |
| `dit-rf/dit.onnx` | Small DiT | 734 MB |
| `tokenizer/` | tokenizer / 分割表など | 約7 MB |

※各ONNXグラフの重みは外部データファイルに分離されている。重みはFP16保存だが、公開READMEでは計算はFP32と記載されている。W8/W4 INT8/INT4モデルと同じものではない。

| NIARIM上の候補 | モデル | サンプラー | 既定ステップ |
|---|---|---|---:|
| 標準品質 | v4.1-Small-MF | MeanFlow | 4 |
| 高品質 | v4.1-Small | Rectified Flow + CFG | 40 |

README記載の推論アルゴリズム:
- MeanFlow: 4回のDiT推論。時刻1→0を等間隔に進める。
- RF: 40回のDiT推論。所定の時刻以降はCFG分岐をバッチ処理する。
- 参照音声を使う場合、48kHz monoへ前処理し、DAC encoder→speaker encoder→duration/DiT conditioningへ渡す。
- どちらもデコーダからmono 48kHz PCMを生成する。

標準のみを入れる場合も約1.7GBの初回取得が必要。標準と高品質のDiTを両方保存すると、共通ファイルを共有して合計約2.5GBになる。巨大ファイルはNIARIM Gitにコミットせず、revision固定・再開可能ダウンロード・SHA-256検証・ライセンス同梱を前提にする。

## Androidで再利用できる推論コード

### Rust / ONNX Runtime

リポジトリ: https://github.com/utyujinn/irodori-onnx  
固定する参照revision: `386eaf48a3b482b8f8bd509b6c65b904a0a512df`

確認済み内容:
- v4.1-Small-MF（MeanFlow 4-step）に対するRust推論クレート `irodori-tts`。
- ONNX Runtimeを使用し、テキスト正規化、tokenizer、duration予測、DiTサンプリング、codec decode、参照音声登録を含む。
- `EngineConfig.cuda_device = None` でCPU推論を選べる。
- 参照音声から `VoiceRegistrar` で話者状態を作り、`Voice` として保存・再利用できる。
- 公開READMEではONNX Runtime CPUとPyTorchの比較において、合成latent相対誤差4.2e-6、波形相関1.000000を報告。
- MITライセンス。モデル重みのライセンスと倫理制限は別途遵守する。

未確認:
- Android NDK ARM64でのクロスコンパイル。
- Android同梱ONNX Runtime 1.23.xとの動的ロード。
- Android端末での演算子互換性、RAM、速度、熱、長時間安定性。
- このRust実装のONNXファイル構成は上記RyuseiのWebGPU用ファイル構成と同一と仮定しない。モデルファイルを混ぜず、まずどちらか一方のexport/graph名/入出力shapeに揃える。

### 40-stepモデルについて

現状のRustクレートはMeanFlow用であり、`steps=40` と指定するだけでSmallのRFモデルへ切り替わるわけではない。RFは別のDiTとCFG計算を必要とする。40-stepを高品質モードとして実装するには、Small用DiTグラフの入力・出力と条件分岐を確認し、RF Euler + CFGを別経路として実装する必要がある。

## Android統合方針

- 推論ランタイム: ONNX Runtime Android 1.23.x（最初はCPU Execution Provider）。
- 言語: 既存Flutter UIからMethodChannelを介してKotlinへ、モデル推論はRust JNIブリッジで実行する案を第一候補とする。
- ABI: まず `arm64-v8a`。非対応ABIは既存AndroidシステムTTSへフォールバック。
- 既存の `com.niarim.niarim/text_to_speech` と `AndroidTtsService` は変更・削除しない。専用チャネル `com.niarim.niarim/irodori_tts` に分離する。
- 既存の読み上げUIと素材・タイムライン登録処理は、ネイティブ生成した正常なWAVを渡せる段階で再利用する。
- モデルはアプリのprivate files領域へ取得する。モデルの版・ファイルサイズ・SHA-256をマニフェストで検証し、破損時は当該ファイルを破棄して再取得する。
- 参照音声はユーザーが選んだ自分の音声のみ。話者プロファイルは端末内に保存し、アカウント同期やクラウド送信はしない。
- メモリ・空き容量・ABI・初回ロード・ウォームアップ実績を用いるTTS専用利用可否判定を追加する。既存PerformanceServiceのCPUコア数プリセットだけで判定しない。
- 低メモリ・非対応端末でアプリ全体を落とさない。TTS機能のみ利用不可として既存システムTTSへ戻す。
- R8を有効にしたreleaseビルドも確認する。ONNX Runtime Java APIを直接使う場合は公式指定のkeepルールが必要か確認する。

## ベンチマーク仕様

### 固定条件

- 同一Android端末、OS、アプリbuild、電源/省電力設定。
- 同一の本人の参照音声（まず30秒程度の明瞭な日本語録音を候補とし、同じファイルを再利用）。
- 同じテキスト、caption/style、音量正規化、出力フォーマット（mono 48kHz PCM/WAV）。
- 最初はCPU 4スレッドで測り、その後1/2/4スレッドを比較する。CPU・GPU実行経路の数値を混ぜない。
- 4-stepと40-stepは、それぞれ正しい対応グラフを使用する。MeanFlowモデルへ40ステップを設定して高品質と呼ばない。

### 固定テスト文

1. 短文: 「こんにちは。これはNIARIMの音声合成テストです。」
2. 日常文: 「今日は新しいアニメーションを作ります。完成したら、音声と映像を合わせて確認しましょう。」
3. 読み分け: 「明日は一日中晴れる予定です。六月一日に、二十人で会場へ行きます。」
4. 英数字: 「NIARIM v4.1、48 kHz、Android、MNN、ONNX Runtimeの動作を確認します。」
5. 長文: 200〜250文字の固定文。モデルの最大トークン/秒数制約内に収める。

### 記録項目

| 指標 | 記録方法 |
|---|---|
| モデル取得 | 総バイト数、所要時間、再開・再試行の成功 |
| モデルロード | cold / warmの所要時間 |
| 参照音声登録 | 初回所要時間、保存profileのサイズ、再ロード時間 |
| 生成時間 | 生成音声の長さとwall time、初回とwarm後5回の中央値・最小・最大 |
| RTF | wall time ÷ 生成音声の長さ |
| メモリ | PSS / native heap / Java heap / 最大値 |
| 安定性 | OOM、クラッシュ、ハング、WAV破損、連続生成の劣化 |
| 熱 | Thermal statusと生成時間の変動 |
| 音質 | 同音量A/B試聴、読み誤り、声質類似、自然さ、ノイズ |
| 互換性 | Android版、端末型番、ABI、CPUスレッド数、ORT版 |

### 暫定合格条件

- 5つの文章すべてでクラッシュ・OOM・空WAVがない。
- 同じ端末で複数回生成しても音質・速度が大きく劣化しない。
- 高品質版は標準版より自然さ・読み精度・話者類似のいずれかで明確な改善があり、待ち時間との釣り合いが取れる。
- 端末要件（ABI/RAM/空き容量/最低OS）を実測に基づき説明できる。
- エラー時に既存の読み上げ機能が使える。

## 既存NIARIMコードの接続点

- 現行Android標準TTS: `lib/services/android_tts_service.dart`
- 既存Android MethodChannel: `android/app/src/main/kotlin/com/niarim/niarim/MainActivity.kt`
- 読み上げダイアログと素材・タイムライン登録: `lib/screens/timeline/timeline_screen.dart`
- UI失敗テスト: `test/timeline_read_aloud_dialog_test.dart`
- 現行パフォーマンス判定: `lib/services/performance_service.dart`
- R8設定: `android/app/proguard-rules.pro`

## 作業状況

- [x] `dev_branch` の基点を確認
- [x] 既存TTSサービス・MethodChannel・タイムライン素材追加経路を確認
- [x] 専用検証ブランチを作成
- [x] MNNモデルパックが推論エンジンを含まない点を確認し、主経路から外した
- [x] v4.1 Small-MF / Smallを両方含むONNXモデルパックを確認
- [x] Android WebGPUではメモリ制約があることを確認
- [x] CPU動作可能なRust/ONNX Runtime推論実装（Small-MF）の存在を確認
- [ ] RustクレートをAndroid NDK ARM64へクロスコンパイル
- [ ] Android ONNX Runtimeとの動的ロードを確認
- [ ] Small-MF（4-step）JNI PoCを実装
- [ ] Small（40-step RF + CFG）の推論経路を実装
- [ ] 同一モデル形式・tokenizer・graph namesの整合性を検証
- [ ] 同一端末で標準/高品質を比較
- [ ] 必要なTTS専用メモリ判定とダウンロード管理を実装
- [ ] Android release/R8ビルド、既存TTS回帰試験を実施

## 現段階の結論

ONNX Runtime Android + Rust JNIが最も再利用可能性の高い経路だが、まだAndroid端末で動作が確認されたわけではない。最初の実装マイルストーンは「ARM64 Android向けに推論クレートをコンパイルし、Android同梱ONNX Runtimeをロードできること」。これが通るまで既存UIや本番TTSサービスは変更しない。
