# Irodori-TTS Android integration

Irodori-TTS voice creation and reading are designed to run locally on each
user's device. Users can create a voice profile from either an in-app
microphone recording or imported reference WAV files, then export/import the
profile as a portable .niavoice file.

**NIARIM does not upload or store recordings, source audio, generated voice
models, profile names, sharing history, or .niavoice files on its servers or
databases.** The voice data and profile list stay in app-private device storage.
The operating system's share sheet transfers the exported file directly to an
app or destination chosen by the user.

A physical Galaxy smoke test remains necessary before public release.

## Pinned inference models

- **Standard:** Irodori-TTS v4.1 Small-MF, MeanFlow 4-step, Q5_K.
  - File: Irodori-TTS-866M-MF-v4.1-Q5_K.gguf
  - Size: 949,728,032 bytes.
  - SHA-256: 9f5516a00afc6411d5e9cd825fccc8cf00ce4157f973f6657ebb2f9e04eacf60
  - Immutable source: sakasegawa/Irodori-TTS-v4.1-Small-MF-GGUF, revision 9db7da1bec3d1069ef8e29732e0497be60c7b047.
- **High Quality:** Irodori-TTS v5-Small, 40-step baseline, Q5_K.
  - File: Irodori-TTS-1.3B-v5-Q5_K.gguf
  - Size: 1,250,495,200 bytes.
  - SHA-256: 69bda22a917dad8bae66084643f444329b1d4d67e5c28e3069efaf2f0cf407aa
  - Immutable source: sakasegawa/Irodori-TTS-v5-Small-GGUF, revision 2ee8d8a2446038ea34ef09d55f5c0ad51251af33.
- speech.cpp revision 13bb86b506776965308efc64808303d2fdc37cb7 (v0.15.0, MIT).
- Both inference models use the same reference codec, so locally created voice
  profiles can be used with either supported quality.
- Inference weights are downloaded directly to each device on first use,
  SHA-256 checked, and cached locally. They are not bundled in the normal APK
  or AAB and are not downloaded from NIARIM's backend.

## Model-specific memory guard

- Standard MF: at least 6 GiB total RAM and 2 GiB currently available.
- High Quality v5-Small: at least 8 GiB total RAM and 3 GiB currently available.
- Dart checks before download/load, and Android checks again before native
  loading. Only one inference model is resident at a time. Devices below the
  selected mode's threshold must use Standard or Android system TTS.

## Native path

- speech.cpp is a pinned recursive submodule at android/third_party/speech.cpp.
- CMake builds CPU-only arm64-v8a native code as libniarim_irodori.so.
- Other ABIs package a small unsupported-backend JNI stub, so the app remains
  installable and uses the existing Android system TTS fallback there.
- JNI loads the selected GGUF, attaches the selected local voice profile,
  requests Japanese (ja), and writes 48 kHz mono PCM16 WAV.
- The timeline selector chooses Standard (4-step) or High Quality v5
  (40-step). Switching quality unloads the previous model before loading the
  selected one. The model remains loaded while the read-aloud dialog stays
  open and is unloaded after the dialog closes.

## Creating a voice profile on the device

The Settings screen exposes two ways to supply reference audio. Both can be
used in one profile:

1. **Record with microphone:** NIARIM requests microphone permission only when
   the user starts recording. Android records mono PCM16 and NIARIM finalizes
   a standard WAV file in app-private storage. The recording stops at the
   remaining duration limit or when the user presses Stop.
2. **Import audio file:** the file picker accepts WAV files. NIARIM does not
   accept an MP3/M4A file renamed to .wav; it checks the actual RIFF/WAVE
   header and audio format.

The accepted reference format is:

- Standard RIFF/WAVE.
- 16/24/32-bit PCM or 32-bit IEEE float.
- 8–192 kHz, mono or stereo.
- 5–120 seconds combined across up to 32 files.
- At most 256 MiB per file.
- About 30 seconds of clean speech from one speaker is recommended.

Validation checks the RIFF boundary, chunk structure, encoding, bit depth,
sample rate, channel count, byte rate, block alignment, data size and total
duration. Dart checks before the inference model is downloaded. Android
validates the copied private WAV files again before calling
speech_voice_params_add_reference() and speech_voice_make_from().
Invalid, truncated, unsupported or overlong files are rejected before voice
generation. Short takes can be accumulated; profile creation remains disabled
until the combined audio reaches five seconds.

The user must confirm that the voice is their own or that the speaker has
explicitly authorized its use. Reference files selected from external storage are copied into app-private
pending storage before model generation. Pending copies survive failed
provisioning, navigation and app restart so the user can retry. After successful
generation, the original WAVs are retained under the created voice profile;
pending copies are removed only after the model, retained source copies and
local profile manifest have all been committed. No transcript is required.

## Portable voice-profile sharing

- Export the selected local profile as a .niavoice file through Android's
  native share sheet.
- The file contains a small versioned JSON manifest and the GGUF payload.
  It does not contain a NIARIM account ID or server-side sharing metadata.
- Import a received .niavoice file from the app's file picker. The importer
  validates the file signature, metadata schema and length, GGUF header,
  payload size and SHA-256 checksum before registering it.
- Imported profiles are added to app-private storage as separate profiles;
  existing profiles are not overwritten.
- The package is streamed to/from local files in chunks. It is not uploaded
  to NIARIM, and NIARIM does not keep a copy or sharing history.
- After a file is shared, NIARIM cannot recall copies saved by recipient apps.
  The export confirmation explains that limitation and repeats the speaker
  consent requirement.

## Privacy and release packaging

- Recordings, pending references, retained original WAVs, voice profiles,
  and .niavoice files are handled locally. No Irodori audio or profile data is
  sent to NIARIM's API, database, S3 or moderation services.
- Original WAVs can be exported separately as a ZIP at profile creation or
  later from the voice setup screen. This is independent from the .niavoice
  export, which contains the generated GGUF voice profile only.
- Original audio and voice models are not included in .niatra device-transfer
  archives; users must export/import them through their dedicated local flows.
- The normal Play APK/AAB must not contain a user voice profile or reference
  audio. Each device creates or imports its own profile.
- The inference weights are a separate on-demand device download. They are
  not the user's voice data.
- Do not place personal GGUF voice profiles under
  android/app/src/main/assets/tts/ for a public release. Recipients can
  extract assets from an APK/AAB.

## Verification boundary

- [x] speech.cpp/ggml ARM64 CPU cross-compile passed in Actions.
- [x] App-native CMake and JNI load/profile/synthesis/unload methods added.
- [x] Standard 4-step and High Quality 40-step model URLs, sizes and SHA-256 hashes pinned.
- [x] Model downloads are on-demand and locally cached with SHA-256 verification.
- [x] Local voice-profile manifest and multiple-profile storage implemented.
- [x] .niavoice local export/import with metadata, GGUF and SHA-256 validation implemented.
- [x] In-app microphone recording and WAV file import controls implemented.
- [x] Dart and native WAV format/duration validation implemented.
- [x] Speaker-consent confirmation and local-only privacy-policy disclosure added.
- [ ] Run Flutter and Android CI verification for the current PR.
- [ ] Test microphone permission, recording start/stop, WAV finalization, and 120-second cap on a physical Android device.
- [ ] Test WAV import with valid and invalid sample rates, channel counts, encodings, truncated headers and duration boundaries.
- [ ] Test .niavoice sharing to/from another app on a physical Android device.
- [ ] Verify actual voice creation, playback, project save/reopen and final audio/video export on a physical Galaxy device.
- [ ] Measure load, generation, RAM, heat and long-session stability.
