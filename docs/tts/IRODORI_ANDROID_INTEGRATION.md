# Irodori-TTS Android integration

The native integration and release-profile handoff are implemented on
`dev_branch`. The only owner-specific binary input still missing is the
fixed voice profile generated from the owner's reference recordings. A
physical Galaxy smoke test remains necessary before public release.

## Pinned models

- **Standard (temporary MF):** Irodori-TTS v4.1 Small-MF, MeanFlow 4-step, Q5_K.
  - File: `Irodori-TTS-866M-MF-v4.1-Q5_K.gguf`
  - Size: 949,728,032 bytes.
  - SHA-256: `9f5516a00afc6411d5e9cd825fccc8cf00ce4157f973f6657ebb2f9e04eacf60`
  - Immutable source: `sakasegawa/Irodori-TTS-v4.1-Small-MF-GGUF`, revision `9db7da1bec3d1069ef8e29732e0497be60c7b047`.
  - v5-Small-MF is not yet available in the pinned catalog; keep this fallback until its release is verified.
- **High Quality:** Irodori-TTS v5-Small, 40-step baseline, Q5_K.
  - File: `Irodori-TTS-1.3B-v5-Q5_K.gguf`
  - Size: 1,250,495,200 bytes.
  - SHA-256: `69bda22a917dad8bae66084643f444329b1d4d67e5c28e3069efaf2f0cf407aa`
  - Immutable source: `sakasegawa/Irodori-TTS-v5-Small-GGUF`, revision `2ee8d8a2446038ea34ef09d55f5c0ad51251af33`.
- speech.cpp revision `13bb86b506776965308efc64808303d2fdc37cb7` (v0.15.0, MIT).
- v4.1 and v5 share the same reference codec; one developer-owned voice profile is reused by both models.
- Q5_K makes the v5 file about 24.6% smaller than Q8_0. Models are downloaded on demand, stored privately and SHA-256 checked. They are never resident in memory together.

## Model-specific memory guard

- Standard MF: at least 6 GiB total RAM and 2 GiB currently available.
- High Quality v5-Small: at least 8 GiB total RAM and 3 GiB currently available.
- Dart checks before download/load, and Android checks again before native loading. Only one model is resident at a time. Devices below the selected mode's threshold must use Standard or Android system TTS.

## Native path
- speech.cpp is a pinned recursive submodule at `android/third_party/speech.cpp`.
- CMake builds CPU-only `arm64-v8a` native code as `libniarim_irodori.so`.
- Other ABIs package a small unsupported-backend JNI stub, so the app remains
  installable and uses the existing Android system TTS fallback there.
- JNI loads the selected GGUF, adds the same fixed voice profile, requests Japanese (`ja`),
  and writes 48 kHz mono PCM16 WAV. The timeline selector chooses Standard (4-step)
  or High Quality v5 (40-step); switching quality unloads the previous model before
  loading the selected one. The model remains loaded while the
  read-aloud dialog stays open (so a retry is responsive) and is unloaded
  after the dialog closes to release its large native memory footprint.
- The debug-only profile creator accepts 1–32 reference WAVs. JNI uses
  `speech_voice_params_add_reference()` and `speech_voice_make_from()` so each
  short recording is encoded independently into one fixed profile. The app
  copies selected source WAVs into app-private storage and removes those copies
  after provisioning; original files are not modified. RIFF/WAVE headers are parsed and the combined duration is capped at 120 seconds before model download.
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

## Private release-profile handoff
The debug-only setup screen now includes **Export fixed voice profile**. It
opens Android's system document picker and streams the generated GGUF profile
to a location chosen by the owner. It verifies the GGUF header and exported
byte count; no WAV or profile is uploaded anywhere by NIARIM.

To intentionally distribute the fixed voice profile in a local release build, place it on the build
machine and run this from the repository root. This step is optional; without it the release uses
Android system TTS and does not contain the developer's private voice profile:

```sh
dart run tool/prepare_irodori_release_profile.dart /path/to/niarim_fixed_voice.voice.gguf
```

The helper validates the GGUF magic, copies it to
`android/app/src/main/assets/tts/niarim_fixed_voice.voice.gguf`, and prints
its size and SHA-256. This asset path is explicitly ignored by Git. The
release Gradle task accepts an absent profile because the app checks for it
before selecting Irodori and deliberately falls back to Android system TTS. If a profile
is supplied, the build still validates its GGUF header and fails closed for a corrupt file.
This keeps the public Play build independent of personal voice data; adding the profile is
an explicit distribution decision because recipients can extract it from the APK/AAB.

**Important voice-privacy boundary:** Git-ignore only prevents accidental
source-control commits. When this profile is bundled into a public APK/AAB,
the binary is part of the downloadable app package and can be extracted by
recipients. Treat the voice profile as publicly distributed with the app.
Only bundle the owner's voice after explicitly deciding that their cloned
voice may be distributed to every app user. If it must remain personal, do
not place it in a public store release; keep it only in a private local build
or use a per-device provisioning design. The original WAV recordings are
never required in the release package and must not be committed.

After the owner supplies the recordings, the final data workflow is: select
WAVs in the debug app -> create the fixed profile -> export it -> run the
helper -> build the signed release. The selected 0.95–1.25 GB inference model remains a
first-run download, not part of the APK.

For a Google Play App Bundle, run the following from the repository root after
placing the exported profile and the existing Play upload keystore on the build
machine. The keystore alias must be `niarim_upload`, and this Gradle setup uses
the store password as the key password as well:

```sh
dart run tool/prepare_irodori_release_profile.dart /secure/path/niarim_fixed_voice.voice.gguf
git check-ignore android/app/src/main/assets/tts/niarim_fixed_voice.voice.gguf
export NIARIM_UPLOAD_KEYSTORE_PATH="/secure/path/niarim-upload.jks"
read -rsp "Play upload keystore password: " NIARIM_UPLOAD_STORE_PASSWORD
echo
export NIARIM_UPLOAD_STORE_PASSWORD
flutter build appbundle --release
unset NIARIM_UPLOAD_STORE_PASSWORD NIARIM_UPLOAD_KEYSTORE_PATH
```

Keep the exported profile, keystore, and password out of Git and CI logs. The
resulting bundle is `build/app/outputs/bundle/release/app-release.aab`. The
release/R8 smoke workflow uses a throwaway header-only profile and temporary
key only to test packaging; that APK is never a real release candidate.

## Build
```sh
git clone --recurse-submodules https://github.com/sakurasemaika-creator/NIARIM.git
git submodule update --init --recursive
```

## Verification boundary
- [x] speech.cpp/ggml ARM64 CPU cross-compile passed in Actions.
- [x] App-native CMake and JNI load/profile/synthesis/unload methods added.
- [x] Standard 4-step and High Quality 40-step model URLs, sizes and SHA-256 hashes pinned; separate streamed download verification added.
- [x] Irodori, speech.cpp, ggml and the codec base-model licenses are registered
  in the app's standard open-source license page.
- [x] Gradle Android debug APK build with JNI/CMake, both quality paths, and APK artifact upload passed in Actions run `47759751138`.
- [ ] JNI smoke test on a physical Android device.
- [x] Add debug-only SAF export of the generated private GGUF voice profile.
- [x] Warn before exporting the profile that it is extractable from a public APK/AAB; a widget regression test verifies that cancel does not invoke native export.
- [x] Add local optional release asset installer; public builds may omit the private profile and fall back to Android system TTS, while a supplied corrupt GGUF is rejected by Gradle.
- [x] Add an Actions smoke workflow for the public no-profile release, malformed-profile rejection, and optional-profile R8 package build using an ephemeral signing key; latest run is pending and smoke APKs/keys are not retained.
- [ ] Provision the fixed profile from the owner's recording.
- [ ] Measure load, generation, RAM, heat and long-session stability.
- [x] Connect to the timeline dialog and keep system-TTS fallback for missing profiles / unsupported devices.
- [x] Add a debug-only Settings screen for selecting the owner's reference WAVs and creating the fixed profile.
- [x] Add and pass the AI-only `irodori_audio_project_roundtrip_test.dart`: synthetic WAV material manifest survives a MaterialService reopen, the `isReadAloud` clip survives `.niapro` save/reopen, and preview/export planning resolves the same source.
- [ ] Verify actual generated voice playback, project save/reopen and final audio/video export on a physical Galaxy device.
