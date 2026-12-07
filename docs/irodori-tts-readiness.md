# Irodori-TTS integration readiness

Reviewed: 2026-12-07

## Implementation status

- Android on-device inference is integrated through the pinned `speech.cpp` C API and JNI. The supported native backend is Android `arm64-v8a`; other ABIs retain Android system TTS fallback.
- Japanese synthesis is local. Model downloads and generated audio/voice-profile files are stored in the app-private `filesDir/niarim_tts` directory. No per-request cloud inference service or per-use API charge is used.
- Two Q8_0 model choices are supported: standard Irodori-TTS v4.1 Small-MF (4 steps; 1,207,133,984 bytes) and high-quality Small (40 steps; 1,199,474,528 bytes). Both downloads are SHA-256 verified before use.
- The app uses one developer-owned fixed speaker profile shared by the two model variants. Ordinary users cannot record, upload, or replace speaker profiles.
- The profile-generation path is a local speaker-profile extraction (`speech_voice_make_from`), not fine-tuning or retraining the base model weights.
- The app checks device ABI and memory before provisioning/inference. Devices classified as low-RAM, below 6 GiB total memory, or below 2 GiB currently available memory use Android system TTS instead.

## Reference WAV input

Before downloading the approximately 1.2 GB model, NIARIM validates the selected recordings:

- 1–32 RIFF/WAVE files, combined duration no longer than 120 seconds.
- PCM 16-bit, 24-bit, or 32-bit; or IEEE float 32-bit. Any sample rate is accepted by the pinned `speech.cpp` voice encoder.
- The WAV format tag, channel count, sample rate, byte rate, block alignment, chunk bounds, and complete sample-frame length must be internally consistent.
- No transcript is required. The original files are left untouched; temporary copies are removed after profile generation.

The reference-WAV validator is covered by tests for the 120-second boundary, 24-bit PCM, 32-bit float, invalid encodings, inconsistent headers, truncated frames, non-WAV input, and the 32-file limit.

## Model and runtime licensing

The pinned model cards identify Irodori-TTS v4.1 Small-MF and Small as MIT-licensed. The bundled notice includes the MIT texts for Irodori-TTS, `speech.cpp`, and `ggml`, plus the Apache-2.0 text for the Meta DACVAE base-model lineage. The model/runtime source revisions are pinned in the repository. The model author's ethical-use guidance says not to impersonate a person without explicit consent and not to create deceptive deepfakes or misinformation; NIARIM's fixed profile is intended to be derived from the developer's own voice.

Sources:

- https://huggingface.co/sakasegawa/Irodori-TTS-v4.1-Small-MF-GGUF
- https://huggingface.co/sakasegawa/Irodori-TTS-v4.1-Small-GGUF
- https://github.com/nyosegawa/speech.cpp/tree/2897aa2b9726ac4a63d78e24ea4e89faa0e556a5

## Release privacy behavior

- Public Release builds do not require or bundle the developer's personal voice profile by default; the normal path falls back to Android system TTS.
- The private profile is gitignored. The debug-only export flow requires an explicit warning confirmation. A local release build only packages a profile when the owner deliberately supplies it.
- Release CI verifies both that the public APK excludes the absent private profile and that an intentionally supplied GGUF-header fixture is packaged. It also rejects a malformed profile. The fixture is not a real voice profile and is not retained.

## Automated verification

- `Irodori Flutter and Android app verification`: Flutter analysis, WAV/profile manifest tests, timeline read-aloud regression tests, audio project persistence/export tests, export-consent tests, and Android debug JNI/CMake build.
- `Irodori Android release/R8 smoke build`: public Release APK without a profile, malformed-profile rejection, and signed ARM64 Release/R8 packaging with a temporary fixture.
- The workflows run on pushes to `dev_branch` when their relevant source, tests, or workflow files change.

## Final owner-input-dependent step

The only required source input not present in the repository is the owner's actual reference recording. Once that recording is supplied, generate the fixed profile on a supported ARM64 Galaxy device, then perform the final real-profile synthesis check and assess voice similarity, intelligibility, latency, memory use, and thermal behavior on that device. CI's dummy GGUF fixture validates packaging only; it does not prove real voice quality or device performance.

Qwen3-TTS is not the current NIARIM integration. The implementation documented here is Irodori-TTS v4.1.