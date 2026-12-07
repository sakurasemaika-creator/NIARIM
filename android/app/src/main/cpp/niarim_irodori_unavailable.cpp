#include <jni.h>
#include <string>

namespace {
jstring unsupported(JNIEnv* env, const char* method) {
    const std::string message =
        std::string("unsupported_abi: Irodori-TTS local inference is not enabled for this ABI (") +
        method + "); use the existing Android system TTS fallback";
    return env->NewStringUTF(message.c_str());
}
jstring runtimeInfo(JNIEnv* env, jobject) { return unsupported(env, "runtimeInfo"); }
jstring loadModel(JNIEnv* env, jobject, jstring, jstring, jint) { return unsupported(env, "loadModel"); }
jstring createVoice(JNIEnv* env, jobject, jstring, jobjectArray, jstring, jint) {
    return unsupported(env, "prepareVoiceProfile");
}
jstring synthesize(JNIEnv* env, jobject, jstring, jstring, jdouble, jint) {
    return unsupported(env, "synthesizeToFile");
}
void unload(JNIEnv*, jobject) {}

}  // namespace

JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM* vm, void*) {
    JNIEnv* env = nullptr;
    if (vm == nullptr ||
        vm->GetEnv(reinterpret_cast<void**>(&env), JNI_VERSION_1_6) != JNI_OK ||
        env == nullptr) return JNI_ERR;
    jclass klass = env->FindClass("com/niarim/niarim/IrodoriTtsNative");
    if (klass == nullptr) { env->ExceptionClear(); return JNI_ERR; }
    const JNINativeMethod methods[] = {
        {const_cast<char*>("nativeRuntimeInfo"), const_cast<char*>("()Ljava/lang/String;"), reinterpret_cast<void*>(runtimeInfo)},
        {const_cast<char*>("nativeLoadModel"), const_cast<char*>("(Ljava/lang/String;Ljava/lang/String;I)Ljava/lang/String;"), reinterpret_cast<void*>(loadModel)},
        {const_cast<char*>("nativeCreateVoiceProfile"), const_cast<char*>("(Ljava/lang/String;[Ljava/lang/String;Ljava/lang/String;I)Ljava/lang/String;"), reinterpret_cast<void*>(createVoice)},
        {const_cast<char*>("nativeSynthesizeToFile"), const_cast<char*>("(Ljava/lang/String;Ljava/lang/String;DI)Ljava/lang/String;"), reinterpret_cast<void*>(synthesize)},
        {const_cast<char*>("nativeUnloadModel"), const_cast<char*>("()V"), reinterpret_cast<void*>(unload)},
    };
    const jint status = env->RegisterNatives(klass, methods, sizeof(methods) / sizeof(methods[0]));
    env->DeleteLocalRef(klass);
    return status == JNI_OK ? JNI_VERSION_1_6 : JNI_ERR;
}
