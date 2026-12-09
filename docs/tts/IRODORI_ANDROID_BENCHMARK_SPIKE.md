# Irodori-TTS Android integration and benchmark plan

更新日: 2026-12-09  
対象ブランチ: `dev_branch`

## NIARIMの音声仕様

NIARIMは開発者本人の固定話者プロファイルを1つだけ使用する。利用者は文章を入力して読み上げるだけで、録音、ユーザー別プロファイル生成、モデル学習、話者切り替え、音声アップロード機能は提供しない。

モデルは標準・高品質のどちらか1つだけを端末メモリにロードする。音声合成、プロファイル生成、生成WAVの保存は端末内で行う。

## 現在のモデル構成

| 品質 | モデル | 推論 | 量子化 | ファイル容量 |
|---|---|---:|---|---:|
| 標準（暫定） | Irodori-TTS v4.1 Small-MF | MeanFlow 4-step | Q5_K | 949,728,032 bytes |
| 高品質 | Irodori-TTS v5-Small | 40-step baseline | Q5_K | 1,250,495,200 bytes |

- Standard SHA-256: `9f5516a00afc6411d5e9cd825fccc8cf00ce4157f973f6657ebb2f9e04eacf60`
- High Quality SHA-256: `69bda22a917dad8bae66084643f444329b1d4d67e5c28e3069efaf2f0cf407aa`
- speech.cpp: v0.15.0, commit `13bb86b506776965308efc64808303d2fdc37cb7`, MIT.
- GGUF URLs are pinned to immutable model repository revisions recorded in `irodori_tts_service.dart`.
- v5-Small-MF has not yet appeared in the pinned upstream catalog. When published, compare Android speed, memory and voice quality before replacing Standard.
- Q5_K saves about 24.6% on v5-Small versus Q8_0. Q4_K is smaller, but Q5_K is the chosen quality/storage compromise because voice similarity is a priority.

## Fixed speaker profile

The developer-only debug setup creates one GGUF voice profile from 1–32 WAV files (120 seconds combined maximum). It uses the speech.cpp voice API, not base-model fine-tuning.

v4.1 and v5 use the same reference codec. The same fixed voice profile is therefore reusable across the temporary v4.1 MF model and v5-Small; do not create one profile per quality or per user. The profile stays in app-private storage unless the developer explicitly exports it. Public Release builds do not include it by default.

## Android native integration

- Runtime: speech.cpp C API + Android NDK + JNI.
- Native inference: CPU, Android `arm64-v8a`; other ABIs retain the system-TTS fallback.
- Output: local 48 kHz mono PCM WAV, passed to the existing timeline/material pipeline.
- The native bridge reads `speech_model_info_version()` after model load. v4.1 MF keeps short-clause splitting; v5 groups sentences into paragraph-sized requests and prefixes a neutral style tag because its training data is tag-conditioned.
- v5 uses the reference voice for speaker identity. NIARIM does not send `voice_caption`, which is intended for voice-description synthesis without a reference voice.
- A model switch unloads the current model before loading the next one.

## Memory guard

- Standard MF: non-low-RAM ARM64, at least 6 GiB total RAM and 2 GiB currently available.
- High Quality v5-Small: non-low-RAM ARM64, at least 8 GiB total RAM and 3 GiB currently available.
- Dart checks before download and load. Android rechecks the selected thresholds immediately before native model loading.
- If a selected quality does not meet its threshold, synthesis is rejected before native weights load; users can select Standard or use the existing Android system-TTS path.

These are initial safety thresholds, not measured guarantees. Device-specific memory, heat and latency still need physical Galaxy validation.

## Benchmarks: interpretation

The previously recorded speech.cpp v4.1 benchmark figures (Apple M5 Metal / RTX 2080 Vulkan) are historical upstream results only. They are not Android CPU measurements and do not establish v5-Small Q5_K performance.

Required physical-device comparisons:

1. Same Galaxy device, OS, power mode and thread count.
2. Same owner voice profile, pronunciation script, playback speed and WAV output format.
3. Record model download size, cold load time, warm load time, synthesis time, real-time factor, peak PSS/native heap, thermal status and repeat-run stability.
4. Blind A/B review for voice similarity, pronunciation, naturalness, pacing and artifacts.
5. Compare Standard MF and v5-Small Q5_K. Do not label v5 as faster or more natural until this test is completed.

## Verification status

- [x] v5-Small Q5_K and Standard MF Q5_K file manifests pinned by size and SHA-256.
- [x] speech.cpp v0.15.0 selected for v5 support.
- [x] Single developer voice profile reused across v4.1/v5 through the shared reference codec.
- [x] Native model-version detection and v5 tag handling added.
- [x] Mode-specific RAM checks added in Dart and Android.
- [ ] CI Flutter analyze, model-manifest tests, timeline regressions and Android debug APK build.
- [ ] Physical Galaxy load/synthesis/unload, playback and long-session tests.
- [ ] Real voice A/B comparison and thermal/memory measurements.
