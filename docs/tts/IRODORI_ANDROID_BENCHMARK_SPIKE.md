# Irodori-TTS Android benchmark spike

作成日: 2026-12-07  
対象ブランチ: `dev_branch`  
基点: `dev_branch` / `9dddb4ce3b38be6a685412554a28dc477a6a1fb9`

## 目的

Irodori-TTS v4.1 Small-MF（4-step）とSmall（40-step）をAndroid端末で同じ条件で実行し、NIARIMの「標準品質 / 高品質」として採用できるかを判断する。本人が利用を許可した参照音声だけを端末内で処理し、入力文・録音音声を外部送信しない。

## 実装方式の再選定（2026-12-07）

### 現在の第一候補: speech.cpp C API + Android NDK + JNI

リポジトリ: https://github.com/nyosegawa/speech.cpp  
固定revision: `2897aa2b9726ac4a63d78e24ea4e89faa0e556a5`  
version: `0.12.0`  
ライセンス: MIT

確認できた機能:
- `irodori-tts-mf`: Irodori-TTS v4.1-Small-MF、MeanFlow 4-step。
- `irodori-tts`: Irodori-TTS v4.1-Small、Rectified Flow + CFG、既定40-step。
- 同じC APIで両モデルをロード・実行できる。
- 1つ以上の参照WAVから `speech_voice_params_add_reference()` と `speech_voice_make_from()` で再利用可能な声プロファイル（voice GGUF）を一度作成し、`speech_voice_add()` でモデルへ追加できる。現在のNIARIM JNIは1〜32個の参照WAVを順番に受け取る。
- 両モデルのcodecが同じため、同じcodecのvoice fileを両モデルで再利用できる。
- `speech_request_set_text()` と `speech_request_set_int(SPEECH_OPT_STEPS, ...)` 等で読み上げを指定し、`speech_synthesize()` のcallbackから48kHz mono float PCMを受け取れる。
- CPUデバイスを明示し、使用スレッド数を設定できる。処理進捗とキャンセルのC APIもある。
- ライブラリ自身はネットワークにアクセスせず、モデルファイルのパスを受け取る設計。モデルダウンロードはNIARIM側で管理する。

この経路ならRF/CFGのsamplerをNIARIM側で新規実装する必要がなく、2種類の品質を同じエンジンで比較できる。C APIは公開されており、JNIから呼び出すための薄いブリッジを作ればよい。

### まだ未確認のこと

- speech.cppは公式配布のAndroidバイナリ・Android対応保証を提供していない。今回はAndroid NDKでARM64 CPU版を自前クロスビルドできるか試す。
- CIでのcross compile成功は、Galaxy実機でライブラリをロードできることや、モデルがRAMに収まることを証明しない。
- Android CPU実行の速度・電力・発熱・メモリ使用量は未測定。Apple M5 MetalやRTX 2080 Vulkanの公表値をAndroidへ当てはめない。
- JNIのモデルロード・声プロファイル生成・日本語音声合成・WAV書き出しのコードは実装済み。標準4-stepと高品質40-stepの選択、両モデル別のダウンロード・SHA-256検証も実装済み。ARM64 JNIのCIクロスビルドに加え、2026-12-07のActions run `47759751138` でFlutter経由のdebug APKビルドと成果物アップロードまで成功した。Galaxy実機でのロード・生成・速度・メモリ・発熱は未検証。

## 比較対象と初期モデル候補

実装済みのタイムラインUIでは、標準品質（Small-MF 4-step）と高品質（Small 40-step）を選択できる。両モデルは同じ固定voice profileを共有し、品質選択時には前のモデルをunloadしてから選択モデルをロードする。

| NIARIM品質 | speech.cpp model ID | 上流モデル | 既定step |
|---|---|---|---:|
| 標準品質 | `irodori-tts-mf` | v4.1-Small-MF | 4 |
| 高品質 | `irodori-tts` | v4.1-Small | 40 |

speech.cppのモデルカードにあるファイルサイズ:

| モデル | F16 | Q8_0 | Q6_K | Q5_K | Q4_K |
|---|---:|---:|---:|---:|---:|
| Small-MF | 1.92GB | 1.21GB | 1.04GB | 0.95GB | 0.86GB |
| Small | 1.91GB | 1.20GB | 1.03GB | 0.94GB | 0.86GB |

初期のAndroid PoCは両方Q8_0で比較する。まず同等の量子化精度で速度と音質差を測る。容量が問題になる端末ではQ5_K / Q4_Kも別に比較する。公表CERはseedによって1〜2ポイント程度変動し、MFではさらに変わるため、一つのseedの数値だけで量子化形式を決めない。codecはどのweight typeでもF32で保持される。

モデル配布・ライセンス:
- Small-MF: https://huggingface.co/sakasegawa/Irodori-TTS-v4.1-Small-MF-GGUF
- Small: https://huggingface.co/sakasegawa/Irodori-TTS-v4.1-Small-GGUF
- speech.cpp model docs: https://github.com/nyosegawa/speech.cpp/blob/main/docs/models/irodori-tts.md

モデルはアプリへ同梱せず、初回利用時にprivate filesへダウンロードする。revision、ファイルサイズ、SHA-256を固定・検証する。2種類は同時にRAMへロードせず、品質を切り替えるときは現在のmodelをunloadしてから次のmodelをloadする。ダウンロード済みファイルはストレージ容量の範囲で保持し、ユーザーが削除できるようにする。

## 速度・品質に関する既存ベンチマーク

speech.cppの公開ベンチマークはApple M5 Metal / RTX 2080 Vulkanであり、Android CPUの値ではない。参考情報としてのみ使う。

- Small-MF Q8_0: Apple M5 MetalのRTFx 9.7、20文ベンチCER 9.0%。
- Small Q8_0: Apple M5 MetalのRTFx 5.2、20文ベンチCER 3.5%。
- Small 40-step F16のApple M5 Metal RTFxは2.9。Q8_0の40-step・Android CPUのRTFxは公開値なし。
- Smallの16-stepモードは40-stepより速く、Apple M5 MetalでRTFx 4.9。ただしNIARIMの初期「高品質」は40-stepを基準とし、16-stepは後日追加候補として別評価する。
- これらのRTFxは生成音声の秒数 ÷ 処理時間。RTFxが1を超えると、生成処理が実時間より速い。GPUでの値であり、スマホの実測値ではない。

MFは短文で速度面の利点が大きい一方、100文字前後・18秒以上の長い一文で読みが乱れることがある。句読点で短い文に分割して生成する。各requestは最大30秒・256 tokensであるため、NIARIM側でも文単位に分割し、voice profileを各チャンクで指定する。

voice fileは同一codecのSmall-MF / Small間で共有可能。参照音声は本人の許可を得た自分の録音だけを使い、端末外へ送信しない。speech.cppのIrodori実装はwatermarkをサポートしないため、NIARIMは合成音声であることをUI・素材情報等で明示する。

## Androidへの統合設計

1. Android NDKでspeech.cppのCPU backendを `arm64-v8a` 向けにビルドする。
2. `libspeech.so` と、JNI APIを呼ぶ `libniarim_irodori` をAndroid appに組み込む。
3. 新しいMethodChannel `com.niarim.niarim/irodori_tts` を作る。既存 `com.niarim.niarim/text_to_speech` は維持する。
4. voice file作成、選択した品質モデルのロード、voice登録、WAV生成、model unloadをKotlin/JNI側へ実装する。参照WAVはアプリ内の一時領域へコピーし、生成後に削除する。モデルダウンロードには進捗表示を付ける。
5. 出力は48kHz mono WAVとして既存の素材登録フローへ渡す。タイムラインの読み上げダイアログと素材登録経路への接続、およびプロファイル不在時・非対応ABI・低メモリ時のAndroidシステムTTSへのフォールバックを実装済み。
6. 端末のRAM、空き容量、ABI、model load実績、thermal status、ウォームアップ実績を使うTTS専用利用可否判定を用意する。既存PerformanceServiceのCPUコア数プリセットだけで判定しない。
7. 低メモリ・非対応ABI・固定プロファイル未設定時は、既存AndroidシステムTTSへ切り替える。モデルのダウンロード・ロード・生成に失敗した場合は読み上げダイアログ内にエラーを表示して再試行できるが、現状は自動でシステムTTSへ切り替えない。
8. R8有効release build、JNI load、model load/unload、連続生成、OOM・クラッシュを確認する。

## Rust / ONNX Runtimeは代替候補として保持

リポジトリ: https://github.com/utyujinn/irodori-onnx  
revision: `386eaf48a3b482b8f8bd509b6c65b904a0a512df`

このRustクレートはSmall-MF（4-step）用のONNX Runtime CPU推論パイプラインと参照音声登録を実装しているが、確認できたのはMFのみ。Smallの40-step RF + CFGは別途実装が必要で、speech.cppより実装が分かれる。このため現在は第二候補とし、ARM64ビルド検証の結果やspeech.cppのNDK互換性によって再評価する。Rust用compile probeも検証ブランチに残してあるが、初回ビルドはAndroid SDKセットアップ段階で止まっており、Rustのコンパイルエラーではない。

## 既存NIARIMコードの接続点

- 現行Android標準TTS: `lib/services/android_tts_service.dart`
- 既存Android MethodChannel / system TTS: `android/app/src/main/kotlin/com/niarim/niarim/MainActivity.kt`
- 読み上げダイアログと素材・タイムライン登録: `lib/screens/timeline/timeline_screen.dart`
- UI失敗テスト: `test/timeline_read_aloud_dialog_test.dart`
- 現行パフォーマンス判定: `lib/services/performance_service.dart`
- R8設定: `android/app/proguard-rules.pro`
- Android C++ compile probe: `android/irodori_cpp_poc/`
- Android Rust compile probe（代替候補）: `android/irodori_poc/`

## ベンチマーク仕様

### 固定条件

- 同一Android端末、OS、app build、電源/省電力設定。
- 同一の本人の参照音声。同じファイルを各モデルに使う。
- 同じテキスト、同じ声プロファイル、同じcaption/style、同じ音量正規化、48kHz mono WAV。
- CPU 4スレッドを最初の条件にし、必要に応じて1/2/4スレッドを比較。
- Small-MFは4-step、Smallは40-stepのdefaultを使う。16-stepは別条件として記録。
- モデルロード時間と生成時間を分ける。

### 固定テスト文

1. 短文: 「こんにちは。これはNIARIMの音声合成テストです。」
2. 日常文: 「今日は新しいアニメーションを作ります。完成したら、音声と映像を合わせて確認しましょう。」
3. 読み分け: 「明日は一日中晴れる予定です。六月一日に、二十人で会場へ行きます。」
4. 英数字: 「NIARIM v4.1、48 kHz、Android、MNN、ONNX Runtimeの動作を確認します。」
5. 長文: 200〜250文字の固定文。MFの長文読み乱れを避けるため、句読点で分割した複数のチャンクも測る。

### 記録項目

| 指標 | 記録方法 |
|---|---|
| モデル取得 | バイト数、所要時間、再開・再試行、SHA-256 |
| cold / warm load | モデルロード所要時間、voice file登録所要時間 |
| voice作成 | 参照音声からvoice GGUFの初回作成時間、profileサイズ |
| 生成時間 | wall time、音声長、初回とwarm後5回の中央値・最小・最大 |
| RTF | wall time ÷ 生成音声の長さ |
| メモリ | PSS / native heap / Java heap / 最大値 |
| 安定性 | OOM、クラッシュ、ハング、WAV破損、連続生成の劣化 |
| 熱 | Thermal statusと生成時間の変動 |
| 音質 | 同音量A/B試聴、読み誤り、声質類似、自然さ、ノイズ |
| 互換性 | Android版、端末型番、ABI、CPUスレッド、speech.cpp revision、GGUF type |

### 暫定合格条件

- 5つの文章すべてでクラッシュ・OOM・空WAVがない。
- 同じ端末で複数回生成しても音質・速度が大きく劣化しない。
- 高品質版は標準版より自然さ・読み精度・話者類似のいずれかで明確な改善があり、待ち時間との釣り合いが取れる。
- 端末要件（ABI/RAM/空き容量/最低OS）を実測に基づき説明できる。
- エラー時に既存の読み上げ機能が使える。
- 端末メモリに応じて片方ずつロードし、model切替後に不要なnative memoryを解放できる。

## 作業状況（2026-12-07時点）

- [x] `dev_branch` の基点を確認
- [x] 既存TTSサービス・MethodChannel・タイムライン素材追加経路を確認
- [x] 専用検証ブランチを作成
- [x] MNNモデルパックが推論エンジンを含まない点を確認し、主経路から外した
- [x] 両品質を単一のC APIで扱えるspeech.cppを確認
- [x] 参照音声voice fileの作成・Small/MF間共有・48kHz出力APIを確認
- [x] CMake / JNI compile probeを追加
- [x] Android ARM64 compile workflowを追加
- [x] Android SDK / NDKセットアップをCI runnerで成功させる
- [x] speech.cppのAndroid ARM64 CPU buildをCIで成功させる（複数参照WAV対応JNIを含む）
- [ ] Android実機でJNI library load / API version smoke test
- [x] GGUFをダウンロードしSHA-256検証する処理を実装
- [x] Small-MF / Smallの両モデルをロード・unloadし、step数を切り替えて48kHz WAVを出力するJNI実装を追加
- [x] 本人の参照音声からvoice fileを作成するdebug-only helperを追加（1〜32 WAV、端末内コピーを作成後削除）
- [x] タイムライン読み上げダイアログ・素材登録・AndroidシステムTTSフォールバックへ接続
- [x] メモリ/ABI判定とモデルダウンロード進捗表示を追加
- [x] 参照WAVのRIFF/WAVEヘッダー解析と合計120秒上限の事前検証、境界テストを追加
- [x] Flutter解析・Irodoriモデル設定テスト・タイムライン読み上げ回帰テストをCIで通過
- [x] ARM64 JNI本体とx86_64フォールバックJNIのAndroid NDKビルドをCIで通過
- [x] GradleのCMake targetをJNI共有ライブラリに限定し、host CLI / checksのビルドを回避する設定を追加
- [x] 参照音声から作成したGGUF固定プロファイルのSAF書き出しを追加
- [x] ローカル非公開assetへのprofile配置スクリプトとrelease時のGGUF検証を追加
- [x] Gradle経由のAndroid debug APKビルドと成果物アップロードをCIで確認（過去run `47759751138`。現在の最新変更を含む再ビルドはrun `47774261448` 系列で再確認中）
- [x] 公開Releaseでは個人音声プロファイルを任意にし、未同梱ならAndroidシステムTTSへフォールバックする仕様へ統一
- [x] 任意同梱時はGGUFヘッダーをGradleで検証し、破損プロファイルを拒否
- [x] profile export前に公開配布範囲・音声なりすましリスクを説明する確認画面を追加。キャンセル時はnative exportを呼ばないwidget testも追加（`test/irodori_voice_setup_screen_test.dart`）
- [x] Small-MF / Small両モデルのMIT表記・モデル情報・倫理的利用指針をアプリのOpen-source licenses一覧へ登録
- [x] AI-only synthetic-WAV regression verifies the material manifest after reopen, `.niapro` read-aloud clip round trip, and preview/export audio plan (`test/irodori_audio_project_roundtrip_test.dart`).
- [x] ARM64 JNI本体とx86_64非対応ABIフォールバックJNIのCIビルド（run `47773598208`）
- [ ] profile export consent warning test、全Irodori回帰テスト、Debug APK再ビルドを含む最新CIを完了（run `47774261448` 系列）
- [ ] 公開プロファイル未同梱Release、壊れたGGUFの拒否、任意profile同梱R8 ReleaseのCI検証を完了（run `47774270885` 系列）
- [ ] 本人の参照録音から固定voice profileを作成（元録音はbranchに未提供）
- [ ] Galaxy実機でJNI load、実際の音声生成、プロジェクト保存/再読込、再生、最終音声/動画書き出しを確認
- [ ] 同一端末で標準/高品質の速度・RAM・発熱・音質を測定

## 現段階の結論

Small-MF（標準4-step）とSmall（高品質40-step）のAndroid実装、WAV検証、タイムライン素材追加、プロジェクト保存/再読込・preview/export計画テスト、voice profile exportのプライバシー確認UI、ライセンス表示、ARM64/非対応ABIのnative cross-buildは実装済み。公開配布では個人音声データを必須にせず、システムTTSへフォールバックする。AI側の残る作業は上記最新CIゲートの完了確認と、失敗があった場合の修正。実機音声推論と本人の録音/profile作成、速度・RAM・発熱・音質の実測はAI単独では確定できない。
