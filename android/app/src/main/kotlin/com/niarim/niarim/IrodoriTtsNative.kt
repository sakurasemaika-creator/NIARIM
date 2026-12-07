package com.niarim.niarim

/** JNI bridge to the pinned speech.cpp C API. */
internal object IrodoriTtsNative {
    init { System.loadLibrary("niarim_irodori") }
    external fun nativeRuntimeInfo(): String
    external fun nativeLoadModel(modelPath: String, voicePath: String, threads: Int): String
    external fun nativeCreateVoiceProfile(modelPath: String, referenceWavPaths: Array<String>, voicePath: String, threads: Int): String
    external fun nativeSynthesizeToFile(text: String, outputPath: String, speed: Double, steps: Int): String
    external fun nativeUnloadModel()
}
