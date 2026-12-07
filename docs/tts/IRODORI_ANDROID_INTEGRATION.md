# Irodori-TTS Android integration

This branch now contains a native integration foundation. It is not yet the
finished end-user feature: a fixed voice profile and physical-device test are
still required.

## Pinned model
- Irodori-TTS v4.1 Small-MF, 4 MeanFlow steps.
- speech.cpp revision `2897aa2b9726ac4a63d78e24ea4e89faa0e556a5` (0.12.0, MIT).
- Q8_0 model size: 1,207,133,984 bytes.
- SHA-256: `2d161b0bbcd74f906f6b07e03d031075f8ae916db1b8bd4daf16cb37b451086a`.
- Source: https://huggingface.co/sakasegawa/Irodori-TTS-v4.1-Small-MF-GGUF

The model is streamed to app-private storage and hash-verified before use.
Weights and generated audio are never committed to Git.

## Native path
- speech.cpp is a pinned recursive submodule at `android/third_party/speech.cpp`.
- CMake builds CPU-only `arm64-v8a` native code as `libniarim_irodori.so`.
- Other ABIs package a small unsupported-backend JNI stub, so the app remains
  installable and uses the existing Android system TTS fallback there.
- JNI loads the GGUF, adds one fixed voice profile, requests Japanese (`ja`),
  and writes 48 kHz mono PCM16 WAV.
- The debug-only profile creator accepts 1–32 reference WAVs. JNI uses
  `speech_voice_params_add_reference()` and `speech_voice_make_from()` so each
  short recording is encoded independently into one fixed profile. The app
  copies selected source WAVs into app-private storage and removes those copies
  after provisioning; original files are not modified.
- The Android system TTS channel remains the fallback on devices without a
  ready Irodori profile, and on non-arm64 ABIs.
- A debug-only provisioning method is intended only for the app owner's own
  reference WAVs. It is unavailable in release builds; ordinary users cannot
  record or register voices. The current helper accepts 1–32 reference files;
  curate clean clips from one speaker rather than importing an entire corpus.
- The debug build exposes a Settings entry for selecting WAVs, showing first-time
  model-download progress, and creating the fixed profile. Before replacing an
  existing profile, the service unloads the native model so the next synthesis
  picks up the new voice. This page is hidden in release builds.

## Fixed voice profile still required
The owner's reference WAVs have not been supplied to this branch. Therefore
`niarim_fixed_voice.voice.gguf` is intentionally not committed. The debug
service helper can create it inside app-private storage from 1–32 owner WAVs.
For Irodori, use several clean clips from the same speaker with roughly 30
seconds of combined speech as a practical starting point; keep the total within
the model's 120-second reference limit. Avoid silence, clipping, music and
other speakers. No transcript mapping is needed for this reference-based
Irodori voice path.

The release build still needs a private profile-delivery process. The current
source tree deliberately contains no `assets/tts/niarim_fixed_voice.voice.gguf`,
so a fresh release install without a provisioned profile continues to use
Android system TTS. Neither original WAVs nor the generated profile should be
uploaded to the public repository.

## Build
```sh
git clone --recurse-submodules https://github.com/sakurasemaika-creator/NIARIM.git
git submodule update --init --recursive
```

## Verification boundary
- [x] speech.cpp/ggml ARM64 CPU cross-compile passed in Actions.
- [x] App-native CMake and JNI load/profile/synthesis/unload methods added.
- [x] Model URL, size and SHA-256 pinned; streamed download verification added.
- [x] Irodori, speech.cpp, ggml and the codec base-model licenses are registered
  in the app's standard open-source license page.
- [ ] Gradle app build with the recursive submodule and current multi-reference JNI bridge.
- [ ] JNI smoke test on a physical Android device.
- [ ] Provision the fixed profile from the owner's recording.
- [ ] Measure load, generation, RAM, heat and long-session stability.
- [x] Connect to the timeline dialog and keep system-TTS fallback for missing profiles / unsupported devices.
- [x] Add a debug-only Settings screen for selecting the owner's reference WAVs and creating the fixed profile.
- [ ] Test project save/reopen, playback and export.
