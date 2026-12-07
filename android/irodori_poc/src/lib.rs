//! Android ARM64 cross-compile probe for the Irodori v4.1-Small-MF Rust runtime.
//!
//! This intentionally exposes only diagnostic C ABI symbols. It does not load
//! model files, invoke ONNX Runtime, or change the production Android app.
//! The next milestone adds JNI methods after the NDK build and runtime ABI have
//! both been verified on a real Android device.

use irodori_tts::{EngineConfig, SynthOptions, Voice, VoiceRegistrar};
use std::mem::size_of;

/// ABI marker that a later Kotlin/JNI smoke test can query.
#[no_mangle]
pub extern "C" fn niarim_irodori_android_poc_abi_version() -> u32 {
    1
}

/// Forces the upstream public runtime types to be compiled into this target.
#[no_mangle]
pub extern "C" fn niarim_irodori_android_poc_runtime_type_sizes() -> usize {
    size_of::<EngineConfig>()
        + size_of::<SynthOptions>()
        + size_of::<Voice>()
        + size_of::<VoiceRegistrar>()
}

/// The upstream MeanFlow checkpoint's default sampling-step count.
#[no_mangle]
pub extern "C" fn niarim_irodori_android_poc_default_steps() -> usize {
    SynthOptions::default().steps
}
