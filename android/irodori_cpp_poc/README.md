# Irodori Android C++ / JNI compile probe

This isolated probe checks whether the `speech.cpp` C API can be built as
Android ARM64 native libraries and loaded through JNI. It does not yet load
GGUF weights or synthesize speech, and it does not modify the production
Android TTS channel.

## Pinned upstream

- Repository: https://github.com/nyosegawa/speech.cpp
- Revision: `2897aa2b9726ac4a63d78e24ea4e89faa0e556a5`
- Version: `0.12.0`
- License: MIT (retain license notice; also retain the ggml and other bundled
  third-party notices when distributing the resulting library).

The upstream C API already supports both:
- `irodori-tts-mf`: v4.1-Small-MF, MeanFlow, default 4 steps.
- `irodori-tts`: v4.1-Small, Rectified Flow + CFG, default 40 steps.

It can create a reusable voice file from one or more reference WAV recordings,
load that same codec-compatible voice file into either model, generate audio
at 48 kHz, and expose progress/cancellation. This avoids writing a separate
RF/CFG sampler inside NIARIM.

## Local build prerequisites

- Android NDK with CMake toolchain
- CMake 3.22+
- Ninja
- A checkout of the pinned speech.cpp revision with submodules initialized

Example:

```sh
git clone --recurse-submodules https://github.com/nyosegawa/speech.cpp.git
git -C speech.cpp checkout 2897aa2b9726ac4a63d78e24ea4e89faa0e556a5
git -C speech.cpp submodule update --init --recursive

cmake -S android/irodori_cpp_poc -B build/irodori-android \
  -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake" \
  -DANDROID_ABI=arm64-v8a \
  -DANDROID_PLATFORM=android-24 \
  -DSPEECH_CPP_SOURCE_DIR="$PWD/speech.cpp" \
  -DCMAKE_BUILD_TYPE=Release

cmake --build build/irodori-android --target niarim_irodori_cpp_poc --parallel 4
```

Expected outputs include `libspeech.so` and
`libniarim_irodori_cpp_poc.so`.

## What this probe proves

A successful CI build proves that the upstream C++ runtime and its C API can
be cross-compiled for Android ARM64 and linked into a JNI shared library.
A successful JNI runtime smoke test on an actual Android phone is still
required. It does not prove that either model fits the phone's RAM, that
generation speed is acceptable, or that audio quality is unchanged.

The JNI probe reports the runtime and C API version. A later step will add
model download/verification, voice registration, model load/unload and WAV
synthesis behind a separate MethodChannel. Existing Android system TTS remains
the fallback.

No model weights, user recordings or generated audio are committed to Git.
