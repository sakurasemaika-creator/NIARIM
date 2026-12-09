# Irodori-TTS integration readiness

Reviewed: 2026-12-09

## Product scope

NIARIM intentionally ships one fixed voice profile made from the app developer's own voice. App users do not record voices, create profiles, train models, upload voice data, select speakers, or manage model libraries. They enter text and generate speech in the developer's fixed voice.

The runtime keeps one model loaded at a time and uses local Android inference. There is no per-request cloud inference or voice-generation API charge.

## Model configuration

- **Standard (temporary MF model):** Irodori-TTS v4.1 Small-MF, MeanFlow 4-step, Q5_K, 949,728,032 bytes.
  - SHA-256: `9f5516a00afc6411d5e9cd825fccc8cf00ce4157f973f6657ebb2f9e04eacf60`
  - Immutable GGUF revision: `9db7da1bec3d1069ef8e29732e0497be60c7b047`
  - The v5-Small-MF checkpoint is not yet available in the pinned speech.cpp catalog. Replace this model only after that checkpoint is published and its Android speed/quality is measured.
- **High quality:** Irodori-TTS v5-Small, 40-step baseline, Q5_K, 1,250,495,200 bytes.
  - SHA-256: `69bda22a917dad8bae66084643f444329b1d4d67e5c28e3069efaf2f0cf407aa`
  - Immutable GGUF revision: `2ee8d8a2446038ea34ef09d55f5c0ad51251af33`
- **Runtime:** speech.cpp v0.15.0, commit `13bb86b506776965308efc64808303d2fdc37cb7`, MIT.
- Both models are downloaded on demand into app-private storage and SHA-256 verified. Only the selected model is loaded into native memory.
- Q5_K reduces v5-Small model download/storage by about 24.6% compared with its Q8_0 file. The Standard MF file is also reduced from Q8_0 to Q5_K.
- The model's reference codec is shared by v4.1 and v5. The single fixed GGUF voice profile is reused across both model variants; no user-specific profile or model management is added.
- v5 separates voice caption and speaking style. NIARIM supplies the fixed reference voice and a neutral text tag; it does not send a voice-caption prompt that would conflict with a reference voice.

## Device memory policy

- Standard: non-low-RAM ARM64 device, at least 6 GiB total RAM and 2 GiB currently available.
- High quality v5: non-low-RAM ARM64 device, at least 8 GiB total RAM and 3 GiB currently available.
- Dart checks these thresholds before downloading/loading; Android checks the selected thresholds again immediately before native model load.
- Only one model is resident at a time. Switching quality unloads the previous model first.
- Unsupported ABI or insufficient memory retains the existing Android system-TTS path.

These are initial safety guards, not measured guarantees. Real Galaxy testing remains necessary for load time, PSS/native heap, latency, thermal behavior and repeated synthesis.

## Reference WAV input

The developer-only debug setup accepts 1–32 RIFF/WAVE recordings, up to 120 seconds combined. It supports PCM 16/24/32-bit and IEEE float 32-bit WAV. The app validates headers and data lengths before model download, copies selected recordings into app-private temporary storage, and removes those copies after profile generation. Source recordings are not modified or uploaded.

The profile-generation feature is developer-only. It extracts one reusable voice profile; it does not fine-tune or retrain Irodori model weights.

## Android integration

- Native inference is built for `arm64-v8a` through speech.cpp C API and JNI.
- Other ABIs keep the small unavailable-backend stub and Android system-TTS fallback.
- Generated speech is written as local 48 kHz mono PCM WAV and handed to the existing NIARIM timeline/material pipeline.
- The JNI detects the loaded model version. v4.1 MF keeps short-clause chunking; v5 uses paragraph-sized chunks and a neutral narration tag because v5 is trained with text tags.
- Users cannot add speakers, upload models, train models or choose an alternate voice.

## Licensing and distribution

The v5-Small model, v4.1 Small-MF standard model, speech.cpp, ggml and codec lineage carry the notices recorded in `assets/licenses/IRODORI_TTS_LICENSES.txt`. Public builds do not bundle the private developer voice profile by default. A release that deliberately bundles it distributes an extractable copy of the developer's voice to every recipient; keep it out of public releases unless that distribution is explicitly intended.

## Verification status

- [x] Pinned Q5_K model manifests and SHA-256 values.
- [x] Model-specific memory thresholds checked in Dart and again in Android before native load.
- [x] One fixed developer profile retained; v4/v5 profile compatibility based on the shared codec.
- [x] Native version detection and v5 text-tag handling.
- [ ] Flutter formatting, static analysis, service tests, timeline regressions, and Android debug build in CI.
- [ ] Galaxy physical-device load, playback, load/unload, long-text generation, memory and thermal tests.
- [ ] Compare Standard MF and v5 high-quality A/B speech quality on the developer's actual voice profile.
