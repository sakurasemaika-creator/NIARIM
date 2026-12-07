#include <jni.h>
#include <string>

#include "speech.h"

namespace {

jstring runtimeInfo(JNIEnv* env, jclass) {
    const char* version = speech_version();
    const int apiMajor = speech_api_version_major();
    const int apiMinor = speech_api_version_minor();
    const size_t deviceCount = speech_device_count();

    const std::string info =
        std::string("speech.cpp ") + (version != nullptr ? version : "unknown") +
        " / C API " + std::to_string(apiMajor) + "." + std::to_string(apiMinor) +
        " / devices " + std::to_string(deviceCount);

    return env->NewStringUTF(info.c_str());
}

}  // namespace

JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM* vm, void*) {
    JNIEnv* env = nullptr;
    if (vm == nullptr || vm->GetEnv(reinterpret_cast<void**>(&env), JNI_VERSION_1_6) != JNI_OK ||
        env == nullptr) {
        return JNI_ERR;
    }

    jclass bridge = env->FindClass("com/niarim/niarim/IrodoriCppNative");
    if (bridge == nullptr) {
        env->ExceptionClear();
        return JNI_ERR;
    }

    const JNINativeMethod methods[] = {
        {
            const_cast<char*>("nativeRuntimeInfo"),
            const_cast<char*>("()Ljava/lang/String;"),
            reinterpret_cast<void*>(runtimeInfo),
        },
    };

    if (env->RegisterNatives(bridge, methods, 1) != JNI_OK) {
        env->DeleteLocalRef(bridge);
        return JNI_ERR;
    }

    env->DeleteLocalRef(bridge);
    return JNI_VERSION_1_6;
}
