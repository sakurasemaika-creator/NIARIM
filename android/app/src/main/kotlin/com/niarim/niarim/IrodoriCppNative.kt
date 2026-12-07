package com.niarim.niarim

/**
 * Diagnostic bridge for the isolated speech.cpp Android compile probe.
 *
 * This is not loaded by the production app yet. The native library is only
 * packaged by the dedicated NDK probe workflow until its full TTS path passes
 * device tests.
 */
internal object IrodoriCppNative {
    init {
        System.loadLibrary("niarim_irodori_cpp_poc")
    }

    external fun nativeRuntimeInfo(): String
}
