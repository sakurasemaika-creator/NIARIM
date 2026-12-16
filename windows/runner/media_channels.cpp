#include "media_channels.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <mutex>
#include <queue>
#include <string>
#include <thread>
#include <utility>
#include <vector>

#include "mf_video_encoder.h"

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;
using flutter::MethodChannel;
using flutter::MethodResult;

struct PendingResult {
  std::shared_ptr<MethodResult<EncodableValue>> result;
  bool is_error = false;
  bool not_implemented = false;
  std::string error_code;
  EncodableValue value;
};

std::mutex g_pending_mutex;
std::queue<PendingResult> g_pending;
HWND g_window = nullptr;
// Channels must outlive the engine; they are kept for the process lifetime,
// like the generated plugin registrant's channels.
std::vector<std::unique_ptr<MethodChannel<EncodableValue>>> g_channels;

void PostResult(PendingResult pending) {
  {
    std::lock_guard<std::mutex> lock(g_pending_mutex);
    g_pending.push(std::move(pending));
  }
  if (g_window != nullptr) {
    PostMessageW(g_window, kMediaChannelsResultMessage, 0, 0);
  }
}

void PostSuccess(std::shared_ptr<MethodResult<EncodableValue>> result,
                 EncodableValue value) {
  PendingResult pending;
  pending.result = std::move(result);
  pending.value = std::move(value);
  PostResult(std::move(pending));
}

void PostError(std::shared_ptr<MethodResult<EncodableValue>> result,
               const std::string& code, const std::string& message) {
  PendingResult pending;
  pending.result = std::move(result);
  pending.is_error = true;
  pending.error_code = code;
  pending.value = EncodableValue(message);
  PostResult(std::move(pending));
}

std::wstring Utf8ToWide(const std::string& text) {
  // Paths and IDs crossing this channel are short; refuse anything that
  // cannot be represented safely instead of truncating the length cast.
  if (text.empty() || text.size() > 32768) {
    return std::wstring();
  }
  const int length = MultiByteToWideChar(
      CP_UTF8, MB_ERR_INVALID_CHARS, text.data(),
      static_cast<int>(text.size()), nullptr, 0);
  if (length <= 0) {
    return std::wstring();
  }
  std::wstring wide(static_cast<size_t>(length), L'\0');
  if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(),
                          static_cast<int>(text.size()), wide.data(),
                          length) != length) {
    return std::wstring();
  }
  return wide;
}

std::string WideToUtf8(const std::wstring& text) {
  if (text.empty() || text.size() > 32768) {
    return std::string();
  }
  const int length = WideCharToMultiByte(
      CP_UTF8, WC_ERR_INVALID_CHARS, text.data(),
      static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
  if (length <= 0) {
    return std::string();
  }
  std::string utf8(static_cast<size_t>(length), '\0');
  if (WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, text.data(),
                          static_cast<int>(text.size()), utf8.data(), length,
                          nullptr, nullptr) != length) {
    return std::string();
  }
  return utf8;
}

const EncodableValue* FindArg(const EncodableMap& args, const char* key) {
  auto it = args.find(EncodableValue(key));
  return it == args.end() ? nullptr : &it->second;
}

std::string StringArg(const EncodableMap& args, const char* key) {
  const EncodableValue* value = FindArg(args, key);
  if (value == nullptr || !std::holds_alternative<std::string>(*value)) {
    return std::string();
  }
  return std::get<std::string>(*value);
}

int64_t IntArg(const EncodableMap& args, const char* key, int64_t fallback) {
  const EncodableValue* value = FindArg(args, key);
  if (value == nullptr) {
    return fallback;
  }
  if (std::holds_alternative<int32_t>(*value)) {
    return std::get<int32_t>(*value);
  }
  if (std::holds_alternative<int64_t>(*value)) {
    return std::get<int64_t>(*value);
  }
  return fallback;
}

double DoubleArg(const EncodableMap& args, const char* key, double fallback) {
  const EncodableValue* value = FindArg(args, key);
  if (value != nullptr && std::holds_alternative<double>(*value)) {
    return std::get<double>(*value);
  }
  return fallback;
}

void HandleEncodeMp4(const EncodableMap& args,
                     std::shared_ptr<MethodResult<EncodableValue>> result) {
  Mp4EncodeRequest request;
  const EncodableValue* frames = FindArg(args, "framePaths");
  if (frames != nullptr &&
      std::holds_alternative<EncodableList>(*frames)) {
    for (const EncodableValue& frame : std::get<EncodableList>(*frames)) {
      if (std::holds_alternative<std::string>(frame)) {
        request.frame_paths.push_back(
            Utf8ToWide(std::get<std::string>(frame)));
      }
    }
  }
  request.fps = static_cast<int>(IntArg(args, "fps", 0));
  request.width = static_cast<int>(IntArg(args, "width", 0));
  request.height = static_cast<int>(IntArg(args, "height", 0));
  request.output_path = Utf8ToWide(StringArg(args, "outputPath"));
  request.audio_path = Utf8ToWide(StringArg(args, "audioPath"));
  request.bits_per_pixel = DoubleArg(args, "bitsPerPixel", 0.1);
  if (request.frame_paths.empty() || request.fps <= 0 ||
      request.width <= 0 || request.height <= 0 ||
      request.output_path.empty()) {
    PostError(std::move(result), "INVALID_ARGS",
              "framePaths/fps/width/height/outputPathが不足しています");
    return;
  }
  // Encoding blocks for as long as the export takes, so it runs off the
  // platform thread exactly like Android's encoder thread; the result is
  // posted back to the window for delivery.
  std::thread([request = std::move(request),
               result = std::move(result)]() mutable {
    bool audio_included = false;
    std::wstring error;
    if (EncodeMp4WithMediaFoundation(request, &audio_included, &error)) {
      PostSuccess(std::move(result), EncodableValue(audio_included));
    } else {
      PostError(std::move(result), "ENCODE_FAILED", WideToUtf8(error));
    }
  }).detach();
}

void HandleVideoFrame(const std::string& method, const EncodableMap& args,
                      std::shared_ptr<MethodResult<EncodableValue>> result) {
  const std::wstring path = Utf8ToWide(StringArg(args, "path"));
  if (path.empty()) {
    PostError(std::move(result), "INVALID_PATH", "動画が指定されていません");
    return;
  }
  const int64_t time_ms = IntArg(args, "timeMs", 0);
  std::thread([method, path, time_ms,
               result = std::move(result)]() mutable {
    std::wstring error;
    if (method == "getVideoDuration") {
      int64_t duration_ms = 0;
      if (ReadVideoInfo(path, &duration_ms, nullptr, nullptr, &error)) {
        const int64_t capped =
            duration_ms > INT32_MAX ? INT32_MAX : duration_ms;
        PostSuccess(std::move(result),
                    EncodableValue(static_cast<int32_t>(capped)));
      } else {
        PostError(std::move(result), "FRAME_READ_FAILED",
                  WideToUtf8(error));
      }
    } else if (method == "getVideoSize") {
      int width = 0;
      int height = 0;
      if (ReadVideoInfo(path, nullptr, &width, &height, &error)) {
        EncodableMap size;
        size[EncodableValue("width")] = EncodableValue(width);
        size[EncodableValue("height")] = EncodableValue(height);
        PostSuccess(std::move(result), EncodableValue(size));
      } else {
        PostError(std::move(result), "FRAME_READ_FAILED",
                  WideToUtf8(error));
      }
    } else if (method == "extractFrame") {
      std::wstring jpeg_path;
      if (ExtractVideoFrameJpeg(path, time_ms, &jpeg_path, &error)) {
        PostSuccess(std::move(result),
                    EncodableValue(WideToUtf8(jpeg_path)));
      } else {
        PostError(std::move(result), "FRAME_READ_FAILED",
                  WideToUtf8(error));
      }
    } else {
      PendingResult pending;
      pending.result = std::move(result);
      pending.not_implemented = true;
      PostResult(std::move(pending));
    }
  }).detach();
}

using MethodCallHandler =
    void (*)(const std::string&, const EncodableMap&,
             std::shared_ptr<MethodResult<EncodableValue>>);

void RegisterChannel(flutter::FlutterEngine* engine, const char* name,
                     MethodCallHandler handler) {
  auto channel = std::make_unique<MethodChannel<EncodableValue>>(
      engine->messenger(), name,
      &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [handler](const flutter::MethodCall<EncodableValue>& call,
                std::unique_ptr<MethodResult<EncodableValue>> result) {
        std::shared_ptr<MethodResult<EncodableValue>> shared_result(
            std::move(result));
        EncodableMap args;
        if (call.arguments() != nullptr &&
            std::holds_alternative<EncodableMap>(*call.arguments())) {
          args = std::get<EncodableMap>(*call.arguments());
        }
        handler(call.method_name(), args, std::move(shared_result));
      });
  g_channels.push_back(std::move(channel));
}

}  // namespace

void RegisterMediaChannels(flutter::FlutterEngine* engine, HWND window) {
  g_window = window;
  RegisterChannel(
      engine, "com.niarim.niarim/hw_video_encoder",
      [](const std::string& method, const EncodableMap& args,
         std::shared_ptr<MethodResult<EncodableValue>> result) {
        if (method == "encodeMp4") {
          HandleEncodeMp4(args, std::move(result));
        } else {
          PendingResult pending;
          pending.result = std::move(result);
          pending.not_implemented = true;
          PostResult(std::move(pending));
        }
      });
  RegisterChannel(engine, "com.niarim.niarim/video_frame",
                  [](const std::string& method, const EncodableMap& args,
                     std::shared_ptr<MethodResult<EncodableValue>> result) {
                    HandleVideoFrame(method, args, std::move(result));
                  });
}

void DispatchMediaChannelResults() {
  std::queue<PendingResult> ready;
  {
    std::lock_guard<std::mutex> lock(g_pending_mutex);
    ready.swap(g_pending);
  }
  while (!ready.empty()) {
    PendingResult pending = std::move(ready.front());
    ready.pop();
    if (pending.not_implemented) {
      pending.result->NotImplemented();
    } else if (pending.is_error) {
      pending.result->Error(pending.error_code,
                            std::get<std::string>(pending.value));
    } else {
      pending.result->Success(pending.value);
    }
  }
}
