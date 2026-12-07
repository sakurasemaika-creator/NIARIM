# Irodori Android native compile probe

This isolated Rust crate checks whether the existing Irodori v4.1-Small-MF
ONNX Runtime implementation can be cross-compiled for Android ARM64 with the
Android NDK. It is **not** yet linked into NIARIM and does not generate speech.

## Pinned upstream implementation

- Repository: https://github.com/utyujinn/irodori-onnx
- Revision: `386eaf48a3b482b8f8bd509b6c65b904a0a512df`
- Crate: `irodori-tts`
- Scope: Irodori-TTS v4.1-Small-MF, MeanFlow, 4-step inference.

The upstream crate uses ONNX Runtime with dynamic loading. Its current
`EngineConfig.cuda_device = None` path selects CPU inference. The crate
currently implements the Small-MF path; it does **not** implement the
Small RF 40-step + CFG path.

## Build locally

Install Rust, Android NDK and cargo-ndk, then run:

```sh
rustup target add aarch64-linux-android
cargo install cargo-ndk
cargo ndk -t arm64-v8a --platform 24 build --release \
  --manifest-path android/irodori_poc/Cargo.toml
```

Expected output:

```text
target/aarch64-linux-android/release/libniarim_irodori_android_poc.so
```

## What this probe proves

A successful build proves only that this revision and its Rust dependencies
compile for the Android ARM64 target. It does not prove that the resulting
library loads on a phone, that ONNX Runtime 1.23.x can be dynamically loaded,
that a model can be synthesized, or that performance/memory are acceptable.

The next step after a successful CI build is a tiny JNI load/version smoke test
using the ONNX Runtime Android AAR. No production MethodChannel, read-aloud UI,
or existing Android TTS implementation is changed by this probe.

No ONNX weights, tokenizer files, reference recordings or generated audio are
stored in this directory or Git.
