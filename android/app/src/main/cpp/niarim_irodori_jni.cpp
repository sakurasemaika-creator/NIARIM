#include <jni.h>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cerrno>
#include <cstdlib>
#include <cstring>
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
jstring modelInfo(JNIEnv* env, jobject, jstring modelArg) {
    const std::string modelPath = fromJava(env, modelArg);
    if (modelPath.empty()) {
        return toJava(env, "invalid_argument: model path is required");
    }
    speech_model_info* info = nullptr;
    const speech_status status = speech_model_info_open(modelPath.c_str(), &info);
    if (status != SPEECH_OK || !info) {
        const std::string error = errorText(status);
        speech_model_info_free(info);
        return toJava(env, error);
    }
    const char* json = speech_model_info_json(info);
    const std::string result = json ? json : "";
    speech_model_info_free(info);
    if (result.empty()) {
        return toJava(env, "model_info_unavailable");
    }
    return toJava(env, result);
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
struct RequestOption {
    std::string name;
    int type = -1;
    std::string value;
};

struct WavAudio {
    std::vector<float> samples;
    int sampleRate = 0;
};

uint16_t readLe16(const uint8_t* p) {
    return static_cast<uint16_t>(p[0]) |
        (static_cast<uint16_t>(p[1]) << 8);
}
uint32_t readLe32(const uint8_t* p) {
    return static_cast<uint32_t>(p[0]) |
        (static_cast<uint32_t>(p[1]) << 8) |
        (static_cast<uint32_t>(p[2]) << 16) |
        (static_cast<uint32_t>(p[3]) << 24);
}

// speech_request_set_audio() takes mono float samples. Accept the same common
// PCM/IEEE-float WAV formats as the voice-profile reference importer and keep
// the most recent 60 seconds, which is the maximum context v5 uses.
bool readWavMono(const std::string& path, WavAudio* result) {
    if (!result) return false;
    std::ifstream input(path, std::ios::binary);
    if (!input) return false;
    input.seekg(0, std::ios::end);
    const std::streamoff fileBytes = input.tellg();
    if (fileBytes < 44 || fileBytes > 256LL * 1024LL * 1024LL) return false;
    input.seekg(0, std::ios::beg);
    std::vector<uint8_t> bytes(static_cast<size_t>(fileBytes));
    if (!input.read(reinterpret_cast<char*>(bytes.data()), fileBytes)) return false;
    if (std::memcmp(bytes.data(), "RIFF", 4) != 0 ||
        std::memcmp(bytes.data() + 8, "WAVE", 4) != 0) return false;

    uint16_t format = 0, channels = 0, bits = 0, blockAlign = 0;
    uint32_t sampleRate = 0;
    size_t dataOffset = 0, dataBytes = 0;
    size_t offset = 12;
    while (offset + 8 <= bytes.size()) {
        const uint8_t* chunk = bytes.data() + offset;
        const uint32_t size = readLe32(chunk + 4);
        const size_t body = offset + 8;
        if (body > bytes.size() || size > bytes.size() - body) return false;
        if (std::memcmp(chunk, "fmt ", 4) == 0) {
            if (size < 16) return false;
            format = readLe16(bytes.data() + body);
            channels = readLe16(bytes.data() + body + 2);
            sampleRate = readLe32(bytes.data() + body + 4);
            blockAlign = readLe16(bytes.data() + body + 12);
            bits = readLe16(bytes.data() + body + 14);
        } else if (std::memcmp(chunk, "data", 4) == 0) {
            dataOffset = body;
            dataBytes = size;
        }
        const size_t advance = static_cast<size_t>(size) + (size & 1u);
        if (advance > bytes.size() - body) break;
        offset = body + advance;
    }

    if ((format != 1 && format != 3) || (channels != 1 && channels != 2) ||
        sampleRate < 8000 || sampleRate > 192000 ||
        (bits != 16 && bits != 24 && bits != 32) ||
        (format == 3 && bits != 32)) return false;
    const uint16_t bytesPerSample = static_cast<uint16_t>(bits / 8);
    if (blockAlign < channels * bytesPerSample || dataOffset == 0 ||
        dataBytes < blockAlign || dataBytes % blockAlign != 0) return false;

    const size_t totalFrames = dataBytes / blockAlign;
    const size_t keepFrames = std::min(
        totalFrames, static_cast<size_t>(sampleRate) * 60u);
    const size_t firstFrame = totalFrames - keepFrames;
    try {
        result->samples.clear();
        result->samples.reserve(keepFrames);
        for (size_t frame = firstFrame; frame < totalFrames; ++frame) {
            const uint8_t* row = bytes.data() + dataOffset + frame * blockAlign;
            float mono = 0.0f;
            for (uint16_t channel = 0; channel < channels; ++channel) {
                const uint8_t* p = row + channel * bytesPerSample;
                float sample = 0.0f;
                if (format == 3) {
                    std::memcpy(&sample, p, sizeof(float));
                    if (!std::isfinite(sample)) return false;
                } else if (bits == 16) {
                    const int16_t value = static_cast<int16_t>(readLe16(p));
                    sample = static_cast<float>(value) / 32768.0f;
                } else if (bits == 24) {
                    int32_t value = static_cast<int32_t>(p[0]) |
                        (static_cast<int32_t>(p[1]) << 8) |
                        (static_cast<int32_t>(p[2]) << 16);
                    if ((value & 0x00800000) != 0) value |= static_cast<int32_t>(0xff000000);
                    sample = static_cast<float>(value) / 8388608.0f;
                } else {
                    const int32_t value = static_cast<int32_t>(readLe32(p));
                    sample = static_cast<float>(
                        static_cast<double>(value) / 2147483648.0);
                }
                mono += sample;
            }
            result->samples.push_back(mono / static_cast<float>(channels));
        }
    } catch (...) {
        result->samples.clear();
        return false;
    }
    result->sampleRate = static_cast<int>(sampleRate);
    return !result->samples.empty();
}

std::vector<std::string> splitJapaneseText(
    const std::string& text, bool v5Model, double speed) {
    std::vector<std::string> chunks;
    std::string current;
    size_t characters = 0;
    const size_t maximumV5Chunk =
        static_cast<size_t>(260.0 * std::clamp(speed, 0.5, 1.25));
    const size_t preferredV5Boundary = maximumV5Chunk * 2 / 3;
    int scopedTagDepth = 0;
    bool insideSquareTag = false;

    for (size_t offset = 0; offset < text.size();) {
        // Keep scoped v5 tags intact. The model must never receive a chunk
        // ending between <whisper> and </whisper>, for example.
        if (v5Model && text[offset] == '<') {
            const size_t close = text.find('>', offset);
            if (close != std::string::npos) {
                const std::string tag = text.substr(offset, close - offset + 1);
                current += tag;
                if (tag.size() > 2 && tag[1] == '/') {
                    if (scopedTagDepth > 0) --scopedTagDepth;
                } else if (tag.size() > 2 && tag[1] != '!' &&
                           tag[tag.size() - 2] != '/') {
                    ++scopedTagDepth;
                }
                offset = close + 1;
                continue;
            }
        }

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

        if (v5Model && codepoint == "[") insideSquareTag = true;
        if (v5Model && codepoint == "]") insideSquareTag = false;

        const bool sentenceBoundary =
            codepoint == "。" || codepoint == "！" || codepoint == "？" ||
            codepoint == "!" || codepoint == "?" || codepoint == "、" ||
            codepoint == "，" || codepoint == "," || codepoint == "；" ||
            codepoint == ";" || codepoint == "\n" || codepoint == "\r";
        const bool safeV5Boundary = !insideSquareTag && scopedTagDepth == 0;
        const bool shouldSplit = v5Model
            ? (safeV5Boundary &&
               ((characters >= preferredV5Boundary && sentenceBoundary) ||
                characters >= maximumV5Chunk))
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

speech_status setRequestOption(
    speech_request* request, const RequestOption& item) {
    speech_option option;
    speech_status status = speech_option_from_name(item.name.c_str(), &option);
    if (status != SPEECH_OK) return status;
    if (static_cast<int>(speech_option_type(option)) != item.type) {
        return SPEECH_ERROR_INVALID_ARGUMENT;
    }

    char* end = nullptr;
    errno = 0;
    switch (item.type) {
        case SPEECH_TYPE_STRING:
            return speech_request_set_string(request, option, item.value.c_str());
        case SPEECH_TYPE_INT: {
            const long long value = std::strtoll(item.value.c_str(), &end, 10);
            if (errno != 0 || end == item.value.c_str() || *end != '\0') {
                return SPEECH_ERROR_INVALID_ARGUMENT;
            }
            return speech_request_set_int(request, option, static_cast<int64_t>(value));
        }
        case SPEECH_TYPE_FLOAT: {
            const double value = std::strtod(item.value.c_str(), &end);
            if (errno != 0 || end == item.value.c_str() || *end != '\0' ||
                !std::isfinite(value)) {
                return SPEECH_ERROR_INVALID_ARGUMENT;
            }
            return speech_request_set_float(request, option, value);
        }
        case SPEECH_TYPE_BOOL:
            if (item.value == "true" || item.value == "1") {
                return speech_request_set_bool(request, option, 1);
            }
            if (item.value == "false" || item.value == "0") {
                return speech_request_set_bool(request, option, 0);
            }
            return SPEECH_ERROR_INVALID_ARGUMENT;
        default:
            return SPEECH_ERROR_INVALID_ARGUMENT;
    }
}

jstring synthesize(
    JNIEnv* env, jobject, jstring textArg, jstring outputArg,
    jstring originalAudioArg, jobjectArray namesArg, jintArray typesArg,
    jobjectArray valuesArg) {
    const std::string text = fromJava(env, textArg);
    const std::string output = fromJava(env, outputArg);
    const std::string originalAudioPath = fromJava(env, originalAudioArg);
    if (text.empty() || output.empty() || !namesArg || !typesArg || !valuesArg) {
        return toJava(env, "invalid_argument: text, output path and typed options are required");
    }

    const jsize optionCount = env->GetArrayLength(namesArg);
    if (optionCount < 1 || optionCount > 64 ||
        env->GetArrayLength(typesArg) != optionCount ||
        env->GetArrayLength(valuesArg) != optionCount) {
        return toJava(env, "invalid_argument: Irodori options must have matching arrays (1..64)");
    }

    std::vector<RequestOption> options;
    try {
        options.reserve(static_cast<size_t>(optionCount));
        std::vector<jint> types(static_cast<size_t>(optionCount));
        env->GetIntArrayRegion(typesArg, 0, optionCount, types.data());
        if (env->ExceptionCheck()) {
            env->ExceptionClear();
            return toJava(env, "invalid_argument: could not read Irodori option types");
        }
        for (jsize index = 0; index < optionCount; ++index) {
            jstring nameValue = static_cast<jstring>(
                env->GetObjectArrayElement(namesArg, index));
            jstring textValue = static_cast<jstring>(
                env->GetObjectArrayElement(valuesArg, index));
            if (!nameValue || !textValue) {
                if (nameValue) env->DeleteLocalRef(nameValue);
                if (textValue) env->DeleteLocalRef(textValue);
                return toJava(env, "invalid_argument: Irodori option name or value is null");
            }
            RequestOption item;
            item.name = fromJava(env, nameValue);
            item.type = static_cast<int>(types[static_cast<size_t>(index)]);
            item.value = fromJava(env, textValue);
            env->DeleteLocalRef(nameValue);
            env->DeleteLocalRef(textValue);
            if (item.name.empty() || item.value.size() > 4096 ||
                item.type < SPEECH_TYPE_STRING || item.type > SPEECH_TYPE_BOOL) {
                return toJava(env, "invalid_argument: an Irodori option is outside its safe bounds");
            }
            options.push_back(std::move(item));
        }
    } catch (...) {
        return toJava(env, "out_of_memory: could not prepare Irodori option values");
    }

    WavAudio userOriginalAudio;
    if (!originalAudioPath.empty() &&
        !readWavMono(originalAudioPath, &userOriginalAudio)) {
        return toJava(env, "invalid_argument: continuation audio must be a valid PCM/IEEE-float WAV");
    }

    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_model) return toJava(env, "model_not_loaded");

    const bool useV5 = g_is_v5_model;
    if (!useV5 && !originalAudioPath.empty()) {
        return toJava(env, "unsupported: audio continuation is only available in Irodori-TTS v5");
    }

    double speed = 1.0;
    for (const auto& option : options) {
        if (option.name == "speed" && option.type == SPEECH_TYPE_FLOAT) {
            char* end = nullptr;
            const double parsed = std::strtod(option.value.c_str(), &end);
            if (end != option.value.c_str() && *end == '\0' && std::isfinite(parsed)) {
                speed = parsed;
            }
            break;
        }
    }
    const std::vector<std::string> chunks = splitJapaneseText(text, useV5, speed);
    if (chunks.empty()) return toJava(env, "invalid_argument: no speech text remains after splitting");

    Audio combined;
    Audio previousSegment;
    std::string previousSegmentText;
    const size_t silenceSamples = static_cast<size_t>(g_sample_rate * 0.12);
    for (size_t index = 0; index < chunks.size(); ++index) {
        speech_request* request = nullptr;
        speech_status status = speech_request_new(g_model, &request);
        if (status == SPEECH_OK && !request) status = SPEECH_ERROR_OUT_OF_MEMORY;
        if (status != SPEECH_OK) {
            if (request) speech_request_free(request);
            return toJava(env, errorText(status));
        }

        status = speech_request_set_text(request, chunks[index].c_str());
        if (status == SPEECH_OK && index == 0 && !originalAudioPath.empty()) {
            status = speech_request_set_audio(
                request,
                userOriginalAudio.samples.data(),
                userOriginalAudio.samples.size(),
                userOriginalAudio.sampleRate);
        } else if (status == SPEECH_OK && index > 0 && !previousSegment.samples.empty()) {
            // v5 continuation keeps the same performance across long text that
            // must be split into requests. Later chunks continue the immediately
            // preceding generated segment, rather than starting a fresh voice.
            status = speech_request_set_audio(
                request,
                previousSegment.samples.data(),
                previousSegment.samples.size(),
                g_sample_rate);
        }

        for (const auto& option : options) {
            if (status != SPEECH_OK) break;
            if (index > 0 && option.name == "original_text") continue;
            status = setRequestOption(request, option);
        }
        if (status == SPEECH_OK && index > 0 && !previousSegment.samples.empty()) {
            status = speech_request_set_string(
                request, SPEECH_OPT_ORIGINAL_TEXT, previousSegmentText.c_str());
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
            previousSegment = piece;
            previousSegmentText = chunks[index];
            if (!combined.samples.empty()) {
                combined.samples.insert(combined.samples.end(), silenceSamples, 0.0f);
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
        {const_cast<char*>("nativeModelInfo"), const_cast<char*>("(Ljava/lang/String;)Ljava/lang/String;"), reinterpret_cast<void*>(modelInfo)},
        {const_cast<char*>("nativeLoadModel"), const_cast<char*>("(Ljava/lang/String;Ljava/lang/String;I)Ljava/lang/String;"), reinterpret_cast<void*>(loadModel)},
        {const_cast<char*>("nativeCreateVoiceProfile"), const_cast<char*>("(Ljava/lang/String;[Ljava/lang/String;Ljava/lang/String;I)Ljava/lang/String;"), reinterpret_cast<void*>(makeVoice)},
        {const_cast<char*>("nativeSynthesizeToFile"), const_cast<char*>("(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;[Ljava/lang/String;[I[Ljava/lang/String;)Ljava/lang/String;"), reinterpret_cast<void*>(synthesize)},
        {const_cast<char*>("nativeUnloadModel"), const_cast<char*>("()V"), reinterpret_cast<void*>(unload)},
    };
    const jint status = env->RegisterNatives(klass, methods, sizeof(methods) / sizeof(methods[0]));
    env->DeleteLocalRef(klass);
    return status == JNI_OK ? JNI_VERSION_1_6 : JNI_ERR;
}
