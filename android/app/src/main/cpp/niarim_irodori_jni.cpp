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
bool g_is_v5_model = false;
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
    if (s == SPEECH_OK && !params) s = SPEECH_ERROR_OUT_OF_MEMORY;
    if (s != SPEECH_OK) {
        speech_load_params_free(params);
        return toJava(env, errorText(s));
    }
    s = speech_load_params_set_device(params, "cpu");
    if (s == SPEECH_OK) s = speech_load_params_set_threads(params, threads);
    if (s == SPEECH_OK) s = speech_load_params_set_warmup(params, 1);
    speech_model* candidate = nullptr;
    if (s == SPEECH_OK) s = speech_model_load(modelPath.c_str(), params, &candidate);
    speech_load_params_free(params);
    if (s == SPEECH_OK && !candidate) s = SPEECH_ERROR_OUT_OF_MEMORY;
    if (s != SPEECH_OK) {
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
    bool candidateIsV5 = false;
    if (s == SPEECH_OK && info) {
        const int sampleRate = speech_model_info_sample_rate(info);
        if (sampleRate > 0) g_sample_rate = sampleRate;
        const char* version = speech_model_info_version(info);
        candidateIsV5 = version && std::string(version) == "v5";
    }
    speech_model_info_free(info);
    speech_model_free(g_model);
    g_model = candidate;
    g_is_v5_model = candidateIsV5;
    return toJava(env, "");
}
jstring makeVoice(JNIEnv* env, jobject, jstring modelArg, jobjectArray refsArg, jstring voiceArg, jint threads) {
    const std::string modelPath = fromJava(env, modelArg), voicePath = fromJava(env, voiceArg);
    if (modelPath.empty() || voicePath.empty() || !refsArg || threads < 1 || threads > 16)
        return toJava(env, "invalid_argument: model, reference WAVs, profile output and threads are required");

    const jsize referenceCount = env->GetArrayLength(refsArg);
    if (referenceCount < 1 || referenceCount > 32)
        return toJava(env, "invalid_argument: choose between 1 and 32 reference WAV files");

    std::lock_guard<std::mutex> lock(g_mutex);
    speech_load_params* loadParams = nullptr;
    speech_voice_params* voiceParams = nullptr;
    speech_status status = speech_load_params_new(&loadParams);
    if (status == SPEECH_OK && !loadParams) status = SPEECH_ERROR_OUT_OF_MEMORY;
    if (status == SPEECH_OK) status = speech_load_params_set_device(loadParams, "cpu");
    if (status == SPEECH_OK) status = speech_load_params_set_threads(loadParams, threads);
    if (status == SPEECH_OK) {
        status = speech_voice_params_new(&voiceParams);
        if (status == SPEECH_OK && !voiceParams) status = SPEECH_ERROR_OUT_OF_MEMORY;
    }

    // Keep every path alive until speech_voice_make_from() has consumed the
    // ordered references; the C API encodes each reference separately.
    std::vector<std::string> referencePaths;
    if (status == SPEECH_OK) {
        try {
            referencePaths.reserve(static_cast<size_t>(referenceCount));
            for (jsize index = 0; index < referenceCount && status == SPEECH_OK; ++index) {
                jstring item = static_cast<jstring>(env->GetObjectArrayElement(refsArg, index));
                if (!item) {
                    status = SPEECH_ERROR_INVALID_ARGUMENT;
                    break;
                }
                std::string path = fromJava(env, item);
                env->DeleteLocalRef(item);
                if (path.empty()) {
                    status = SPEECH_ERROR_INVALID_ARGUMENT;
                    break;
                }
                referencePaths.push_back(std::move(path));
                status = speech_voice_params_add_reference(
                    voiceParams, referencePaths.back().c_str());
            }
        } catch (...) {
            status = SPEECH_ERROR_OUT_OF_MEMORY;
        }
    }

    if (status == SPEECH_OK) {
        status = speech_voice_make_from(
            modelPath.c_str(), voiceParams, voicePath.c_str(), loadParams);
    }
    const std::string error = status == SPEECH_OK ? std::string() : errorText(status);
    speech_voice_params_free(voiceParams);
    speech_load_params_free(loadParams);
    return toJava(env, error);
}
std::vector<std::string> splitJapaneseText(
    const std::string& text, bool v5Model, double speed) {
    std::vector<std::string> chunks;
    std::string current;
    size_t characters = 0;
    const size_t maximumV5Chunk =
        static_cast<size_t>(260.0 * std::clamp(speed, 0.5, 1.25));
    const size_t preferredV5Boundary = maximumV5Chunk * 2 / 3;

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
        // MF v4.1 benefits from short clauses. v5 can synthesize a paragraph
        // in one request, so it keeps sentences together until a later
        // punctuation boundary. Lower playback speed reduces the chunk limit.
        const bool shouldSplit = v5Model
            ? ((characters >= preferredV5Boundary && sentenceBoundary) ||
               characters >= maximumV5Chunk)
            : (sentenceBoundary || characters >= 80);
        if (shouldSplit) {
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
        speed < 0.25 || speed > 4.0 || steps < 1 || steps > 40) {
        return toJava(env, "invalid_argument: text, output, speed or steps are invalid");
    }

    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_model) return toJava(env, "model_not_loaded");

    const bool useV5 = g_is_v5_model;
    const std::vector<std::string> chunks = splitJapaneseText(text, useV5, speed);
    if (chunks.empty()) return toJava(env, "invalid_argument: no speech text remains after splitting");

    Audio combined;
    const size_t silenceSamples = static_cast<size_t>(g_sample_rate * 0.12);
    for (size_t index = 0; index < chunks.size(); ++index) {
        speech_request* request = nullptr;
        speech_status status = speech_request_new(g_model, &request);
        if (status == SPEECH_OK && !request) status = SPEECH_ERROR_OUT_OF_MEMORY;
        if (status != SPEECH_OK) {
            if (request) speech_request_free(request);
            return toJava(env, errorText(status));
        }

        // v5 training text is tag-conditioned. Prefix a neutral narration tag
        // instead of passing a voice caption, which conflicts with reference voices.
        const std::string requestText = useV5
            ? "[natural, clear Japanese narration] " + chunks[index]
            : chunks[index];
        status = speech_request_set_text(request, requestText.c_str());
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
    g_is_v5_model = false;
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
        {const_cast<char*>("nativeCreateVoiceProfile"), const_cast<char*>("(Ljava/lang/String;[Ljava/lang/String;Ljava/lang/String;I)Ljava/lang/String;"), reinterpret_cast<void*>(makeVoice)},
        {const_cast<char*>("nativeSynthesizeToFile"), const_cast<char*>("(Ljava/lang/String;Ljava/lang/String;DI)Ljava/lang/String;"), reinterpret_cast<void*>(synthesize)},
        {const_cast<char*>("nativeUnloadModel"), const_cast<char*>("()V"), reinterpret_cast<void*>(unload)},
    };
    const jint status = env->RegisterNatives(klass, methods, sizeof(methods) / sizeof(methods[0]));
    env->DeleteLocalRef(klass);
    return status == JNI_OK ? JNI_VERSION_1_6 : JNI_ERR;
}
