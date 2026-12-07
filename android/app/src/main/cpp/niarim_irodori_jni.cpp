#include <jni.h>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <mutex>
#include <string>
#include <vector>
#include "speech.h"

namespace {
std::mutex g_mutex;
speech_model* g_model = nullptr;
int g_sample_rate = 48000;
constexpr const char* kVoiceName = "niarim_fixed_voice";

std::string errorText(speech_status status) {
    const char* name = speech_status_name(status);
    const char* detail = speech_last_error();
    std::string text = name ? name : "unknown_error";
    if (detail && detail[0]) text += std::string(": ") + detail;
    return text;
}
std::string fromJava(JNIEnv* env, jstring value) {
    if (!value) return {};
    const char* chars = env->GetStringUTFChars(value, nullptr);
    if (!chars) return {};
    std::string result(chars);
    env->ReleaseStringUTFChars(value, chars);
    return result;
}
jstring toJava(JNIEnv* env, const std::string& value) { return env->NewStringUTF(value.c_str()); }
void le16(std::ofstream& out, uint16_t v) {
    const char b[2] = {static_cast<char>(v & 255), static_cast<char>((v >> 8) & 255)};
    out.write(b, 2);
}
void le32(std::ofstream& out, uint32_t v) {
    const char b[4] = {static_cast<char>(v & 255), static_cast<char>((v >> 8) & 255),
        static_cast<char>((v >> 16) & 255), static_cast<char>((v >> 24) & 255)};
    out.write(b, 4);
}
bool writeWav(const std::string& path, const std::vector<float>& samples, int rate) {
    if (samples.empty() || rate <= 0) return false;
    const uint64_t data64 = samples.size() * 2ULL;
    if (data64 > 0xffffffffu - 36u) return false;
    const uint32_t dataSize = static_cast<uint32_t>(data64);
    std::ofstream out(path, std::ios::binary | std::ios::trunc);
    if (!out) return false;
    out.write("RIFF", 4); le32(out, dataSize + 36); out.write("WAVE", 4);
    out.write("fmt ", 4); le32(out, 16); le16(out, 1); le16(out, 1);
    le32(out, static_cast<uint32_t>(rate)); le32(out, static_cast<uint32_t>(rate * 2));
    le16(out, 2); le16(out, 16); out.write("data", 4); le32(out, dataSize);
    for (float sample : samples) {
        if (!std::isfinite(sample)) return false;
        const float v = std::max(-1.0f, std::min(1.0f, sample));
        const int16_t pcm = static_cast<int16_t>(std::lrint(v < 0 ? v * 32768.0f : v * 32767.0f));
        le16(out, static_cast<uint16_t>(pcm));
    }
    out.flush();
    return out.good();
}
struct Audio { std::vector<float> samples; bool oom = false; };
int onAudio(const float* samples, size_t count, void* user) {
    auto* audio = static_cast<Audio*>(user);
    if (!audio || !samples || count == 0) return 1;
    try { audio->samples.insert(audio->samples.end(), samples, samples + count); return 0; }
    catch (...) { audio->oom = true; return 1; }
}
jstring runtimeInfo(JNIEnv* env, jobject) {
    const char* v = speech_version();
    return toJava(env, std::string("speech.cpp ") + (v ? v : "unknown") +
        " / C API " + std::to_string(speech_api_version_major()) + "." +
        std::to_string(speech_api_version_minor()) + " / devices " + std::to_string(speech_device_count()));
}
jstring loadModel(JNIEnv* env, jobject, jstring modelArg, jstring voiceArg, jint threads) {
    const std::string modelPath = fromJava(env, modelArg), voicePath = fromJava(env, voiceArg);
    if (modelPath.empty() || voicePath.empty() || threads < 1 || threads > 16)
        return toJava(env, "invalid_argument: model, voice profile and threads (1..16) are required");
    std::lock_guard<std::mutex> lock(g_mutex);
    speech_load_params* params = nullptr;
    speech_status s = speech_load_params_new(&params);
    if (s != SPEECH_OK || !params) return toJava(env, errorText(s));
    s = speech_load_params_set_device(params, "cpu");
    if (s == SPEECH_OK) s = speech_load_params_set_threads(params, threads);
    if (s == SPEECH_OK) s = speech_load_params_set_warmup(params, 1);
    speech_model* candidate = nullptr;
    if (s == SPEECH_OK) s = speech_model_load(modelPath.c_str(), params, &candidate);
    speech_load_params_free(params);
    if (s != SPEECH_OK || !candidate) {
        speech_model_free(candidate);
        return toJava(env, errorText(s));
    }
    s = speech_voice_add(candidate, kVoiceName, voicePath.c_str());
    if (s != SPEECH_OK) {
        const std::string error = errorText(s);
        speech_model_free(candidate);
        return toJava(env, error);
    }
    speech_model_info* info = nullptr;
    s = speech_model_get_info(candidate, &info);
    if (s == SPEECH_OK && info) {
        const int sampleRate = speech_model_info_sample_rate(info);
        if (sampleRate > 0) g_sample_rate = sampleRate;
    }
    speech_model_info_free(info);
    speech_model_free(g_model);
    g_model = candidate;
    return toJava(env, "");
}
jstring makeVoice(JNIEnv* env, jobject, jstring modelArg, jstring refArg, jstring voiceArg, jint threads) {
    const std::string modelPath = fromJava(env, modelArg), refPath = fromJava(env, refArg), voicePath = fromJava(env, voiceArg);
    if (modelPath.empty() || refPath.empty() || voicePath.empty() || threads < 1 || threads > 16)
        return toJava(env, "invalid_argument: model, reference WAV, profile output and threads are required");
    std::lock_guard<std::mutex> lock(g_mutex);
    speech_load_params* params = nullptr;
    speech_status s = speech_load_params_new(&params);
    if (s != SPEECH_OK || !params) return toJava(env, errorText(s));
    s = speech_load_params_set_device(params, "cpu");
    if (s == SPEECH_OK) s = speech_load_params_set_threads(params, threads);
    if (s == SPEECH_OK) s = speech_voice_make(modelPath.c_str(), refPath.c_str(), voicePath.c_str(), params);
    speech_load_params_free(params);
    return toJava(env, s == SPEECH_OK ? "" : errorText(s));
}
std::vector<std::string> splitJapaneseText(const std::string& text) {
    std::vector<std::string> chunks;
    std::string current;
    size_t characters = 0;

    for (size_t offset = 0; offset < text.size();) {
        const unsigned char lead = static_cast<unsigned char>(text[offset]);
        size_t width = 1;
        if ((lead & 0xe0) == 0xc0) width = 2;
        else if ((lead & 0xf0) == 0xe0) width = 3;
        else if ((lead & 0xf8) == 0xf0) width = 4;
        if (offset + width > text.size()) width = 1;

        const std::string codepoint = text.substr(offset, width);
        current += codepoint;
        ++characters;
        offset += width;

        const bool sentenceBoundary =
            codepoint == "。" || codepoint == "！" || codepoint == "？" ||
            codepoint == "!" || codepoint == "?" || codepoint == "、" ||
            codepoint == "，" || codepoint == "," || codepoint == "；" ||
            codepoint == ";" || codepoint == "\n" || codepoint == "\r";
        // Small-MF can lose clarity in long unpunctuated clauses. Keep chunks
        // comfortably below the model's 256-token / roughly 100-char region.
        if (sentenceBoundary || characters >= 80) {
            if (!current.empty()) chunks.push_back(current);
            current.clear();
            characters = 0;
        }
    }
    if (!current.empty()) chunks.push_back(current);
    return chunks;
}

jstring synthesize(JNIEnv* env, jobject, jstring textArg, jstring outputArg, jdouble speed, jint steps) {
    const std::string text = fromJava(env, textArg), output = fromJava(env, outputArg);
    if (text.empty() || output.empty() || !std::isfinite(speed) ||
        speed < 0.25 || speed > 4.0 || steps < 1 || steps > 16) {
        return toJava(env, "invalid_argument: text, output, speed or steps are invalid");
    }

    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_model) return toJava(env, "model_not_loaded");

    const std::vector<std::string> chunks = splitJapaneseText(text);
    if (chunks.empty()) return toJava(env, "invalid_argument: no speech text remains after splitting");

    Audio combined;
    const size_t silenceSamples = static_cast<size_t>(g_sample_rate * 0.12);
    for (size_t index = 0; index < chunks.size(); ++index) {
        speech_request* request = nullptr;
        speech_status status = speech_request_new(g_model, &request);
        if (status != SPEECH_OK || !request) return toJava(env, errorText(status));

        status = speech_request_set_text(request, chunks[index].c_str());
        if (status == SPEECH_OK) {
            status = speech_request_set_string(request, SPEECH_OPT_VOICE, kVoiceName);
        }
        if (status == SPEECH_OK) {
            status = speech_request_set_string(request, SPEECH_OPT_LANGUAGE, "ja");
        }
        if (status == SPEECH_OK) {
            status = speech_request_set_int(request, SPEECH_OPT_STEPS, steps);
        }
        if (status == SPEECH_OK) {
            status = speech_request_set_float(request, SPEECH_OPT_SPEED, speed);
        }

        Audio piece;
        if (status == SPEECH_OK) status = speech_synthesize(request, onAudio, &piece);
        const std::string failure = status == SPEECH_OK
            ? std::string()
            : (piece.oom ? "out_of_memory: audio buffer allocation failed" : errorText(status));
        speech_request_free(request);
        if (status != SPEECH_OK) return toJava(env, failure);
        if (piece.samples.empty()) return toJava(env, "empty_audio: Irodori returned no samples");

        try {
            if (!combined.samples.empty()) {
                combined.samples.insert(
                    combined.samples.end(), silenceSamples, 0.0f);
            }
            combined.samples.insert(
                combined.samples.end(), piece.samples.begin(), piece.samples.end());
        } catch (...) {
            return toJava(env, "out_of_memory: could not join speech segments");
        }
    }

    return toJava(env, writeWav(output, combined.samples, g_sample_rate)
        ? "" : "io: WAV output failed");
}

void unload(JNIEnv*, jobject) {
    std::lock_guard<std::mutex> lock(g_mutex);
    speech_model_free(g_model);
    g_model = nullptr;
}
}  // namespace

JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM* vm, void*) {
    JNIEnv* env = nullptr;
    if (!vm || vm->GetEnv(reinterpret_cast<void**>(&env), JNI_VERSION_1_6) != JNI_OK || !env) return JNI_ERR;
    jclass klass = env->FindClass("com/niarim/niarim/IrodoriTtsNative");
    if (!klass) { env->ExceptionClear(); return JNI_ERR; }
    const JNINativeMethod methods[] = {
        {const_cast<char*>("nativeRuntimeInfo"), const_cast<char*>("()Ljava/lang/String;"), reinterpret_cast<void*>(runtimeInfo)},
        {const_cast<char*>("nativeLoadModel"), const_cast<char*>("(Ljava/lang/String;Ljava/lang/String;I)Ljava/lang/String;"), reinterpret_cast<void*>(loadModel)},
        {const_cast<char*>("nativeCreateVoiceProfile"), const_cast<char*>("(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;I)Ljava/lang/String;"), reinterpret_cast<void*>(makeVoice)},
        {const_cast<char*>("nativeSynthesizeToFile"), const_cast<char*>("(Ljava/lang/String;Ljava/lang/String;DI)Ljava/lang/String;"), reinterpret_cast<void*>(synthesize)},
        {const_cast<char*>("nativeUnloadModel"), const_cast<char*>("()V"), reinterpret_cast<void*>(unload)},
    };
    const jint status = env->RegisterNatives(klass, methods, sizeof(methods) / sizeof(methods[0]));
    env->DeleteLocalRef(klass);
    return status == JNI_OK ? JNI_VERSION_1_6 : JNI_ERR;
}
