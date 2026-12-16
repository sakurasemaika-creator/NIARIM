#include "mf_video_encoder.h"

#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

#include <codecapi.h>
#include <icodecapi.h>
#include <mfapi.h>
#include <mferror.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <propvarutil.h>
#include <wincodec.h>
#include <wrl/client.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <iterator>
#include <memory>
#include <utility>

using Microsoft::WRL::ComPtr;

namespace {

// The runner is built with _HAS_EXCEPTIONS=0, so this file reports failures
// with return values and HRESULTs only, never exceptions.

constexpr int64_t kHnsPerSecond = 10000000;  // 100-nanosecond units.
constexpr uint32_t kAacBitRate = 192000;     // Same as Android.

struct MfSession {
  bool com_initialized = false;
  bool mf_started = false;
  ~MfSession() {
    if (mf_started) {
      MFShutdown();
    }
    if (com_initialized) {
      CoUninitialize();
    }
  }
};

bool StartMediaFoundation(MfSession* session, std::wstring* error) {
  HRESULT hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  if (SUCCEEDED(hr)) {
    session->com_initialized = true;
  } else if (hr != RPC_E_CHANGED_MODE) {
    *error = L"COMを初期化できませんでした";
    return false;
  }
  hr = MFStartup(MF_VERSION);
  if (FAILED(hr)) {
    *error = L"Media Foundationを初期化できませんでした";
    return false;
  }
  session->mf_started = true;
  return true;
}

std::wstring HresultText(const wchar_t* what, HRESULT hr) {
  wchar_t buffer[256];
  swprintf_s(buffer, L"%s (HRESULT 0x%08X)", what,
             static_cast<unsigned int>(hr));
  return buffer;
}

uint32_t EstimateBitRate(int width, int height, int fps,
                         double bits_per_pixel) {
  const double rate =
      (std::isfinite(bits_per_pixel) && bits_per_pixel > 0) ? bits_per_pixel
                                                            : 0.1;
  const double pixels_per_second =
      static_cast<double>(width) * height * fps;
  const double bit_rate = pixels_per_second * rate;
  if (bit_rate < 1000000.0) {
    return 1000000;
  }
  if (bit_rate > 0xFFFFFFFFu) {
    return 0xFFFFFFFFu;
  }
  return static_cast<uint32_t>(bit_rate);
}

// Decodes one frame image to 32bpp BGRA at |width| x |height|, padding with
// black at the top-left when the image is smaller (or cropping when larger),
// the same treatment Android gives a frame that does not match the encode
// size. |bgra| is resized to width * height * 4.
bool DecodeFrameBgra(IWICImagingFactory* factory, const std::wstring& path,
                     int width, int height, std::vector<uint8_t>* bgra,
                     std::wstring* error) {
  ComPtr<IWICBitmapDecoder> decoder;
  HRESULT hr = factory->CreateDecoderFromFilename(
      path.c_str(), nullptr, GENERIC_READ, WICDecodeMetadataCacheOnDemand,
      &decoder);
  if (FAILED(hr)) {
    *error = L"フレーム画像を読み込めません: " + path;
    return false;
  }
  ComPtr<IWICBitmapFrameDecode> frame;
  hr = decoder->GetFrame(0, &frame);
  if (FAILED(hr)) {
    *error = L"フレーム画像を読み込めません: " + path;
    return false;
  }
  ComPtr<IWICFormatConverter> converter;
  hr = factory->CreateFormatConverter(&converter);
  if (SUCCEEDED(hr)) {
    hr = converter->Initialize(frame.Get(), GUID_WICPixelFormat32bppBGRA,
                               WICBitmapDitherTypeNone, nullptr, 0.0,
                               WICBitmapPaletteTypeCustom);
  }
  if (FAILED(hr)) {
    *error = L"フレーム画像を変換できません: " + path;
    return false;
  }
  UINT image_width = 0;
  UINT image_height = 0;
  converter->GetSize(&image_width, &image_height);
  if (image_width > 16384 || image_height > 16384 ||
      static_cast<uint64_t>(image_width) * image_height > 64ull * 1024 * 1024) {
    *error = L"フレーム画像が大きすぎます: " + path;
    return false;
  }
  bgra->assign(static_cast<size_t>(width) * height * 4, 0);
  // Alpha is ignored by the encoder input; make the padding opaque black.
  for (size_t i = 3; i < bgra->size(); i += 4) {
    (*bgra)[i] = 255;
  }
  const int copy_width = std::min(width, static_cast<int>(image_width));
  const int copy_height = std::min(height, static_cast<int>(image_height));
  if (copy_width <= 0 || copy_height <= 0) {
    *error = L"フレーム画像の大きさを読めません: " + path;
    return false;
  }
  WICRect rect = {0, 0, copy_width, copy_height};
  std::vector<uint8_t> rows(static_cast<size_t>(copy_width) * copy_height * 4);
  hr = converter->CopyPixels(&rect, static_cast<UINT>(copy_width * 4),
                             static_cast<UINT>(rows.size()), rows.data());
  if (FAILED(hr)) {
    *error = L"フレーム画像を読み込めません: " + path;
    return false;
  }
  for (int y = 0; y < copy_height; y++) {
    memcpy(bgra->data() + static_cast<size_t>(y) * width * 4,
           rows.data() + static_cast<size_t>(y) * copy_width * 4,
           static_cast<size_t>(copy_width) * 4);
  }
  return true;
}

// BT.601 limited-range conversion, the same coefficients Android uses, into
// an NV12 buffer (Y plane, then interleaved U/V at half resolution).
void BgraToNv12(const uint8_t* bgra, int width, int height, uint8_t* nv12) {
  uint8_t* y_plane = nv12;
  uint8_t* uv_plane = nv12 + static_cast<size_t>(width) * height;
  for (int row = 0; row < height; row++) {
    const uint8_t* src = bgra + static_cast<size_t>(row) * width * 4;
    uint8_t* dst = y_plane + static_cast<size_t>(row) * width;
    for (int col = 0; col < width; col++) {
      const int b = src[col * 4 + 0];
      const int g = src[col * 4 + 1];
      const int r = src[col * 4 + 2];
      const int y = ((66 * r + 129 * g + 25 * b + 128) >> 8) + 16;
      dst[col] = static_cast<uint8_t>(std::clamp(y, 0, 255));
    }
  }
  for (int row = 0; row < height / 2; row++) {
    const uint8_t* src = bgra + static_cast<size_t>(row * 2) * width * 4;
    uint8_t* dst = uv_plane + static_cast<size_t>(row) * width;
    for (int col = 0; col < width / 2; col++) {
      const uint8_t* pixel = src + static_cast<size_t>(col * 2) * 4;
      const int b = pixel[0];
      const int g = pixel[1];
      const int r = pixel[2];
      const int u = ((-38 * r - 74 * g + 112 * b + 128) >> 8) + 128;
      const int v = ((112 * r - 94 * g - 18 * b + 128) >> 8) + 128;
      dst[col * 2 + 0] = static_cast<uint8_t>(std::clamp(u, 0, 255));
      dst[col * 2 + 1] = static_cast<uint8_t>(std::clamp(v, 0, 255));
    }
  }
}

struct WavInfo {
  int channels = 0;
  int sample_rate = 0;
  int64_t data_offset = 0;
  int64_t data_size = 0;
};

uint16_t ReadU16(const uint8_t* p) {
  return static_cast<uint16_t>(p[0] | (p[1] << 8));
}
uint32_t ReadU32(const uint8_t* p) {
  return static_cast<uint32_t>(p[0]) | (static_cast<uint32_t>(p[1]) << 8) |
         (static_cast<uint32_t>(p[2]) << 16) |
         (static_cast<uint32_t>(p[3]) << 24);
}

// Parses a 16-bit PCM WAV header the same way Android does (PCM or the
// extensible wrapper around it, 1-2 channels). Returns false when the file
// is not usable sound; the caller then writes the video without it.
bool ParseWav(const std::wstring& path, WavInfo* info) {
  std::ifstream in(path, std::ios::binary);
  if (!in) {
    return false;
  }
  in.seekg(0, std::ios::end);
  const int64_t file_size = in.tellg();
  in.seekg(0, std::ios::beg);
  uint8_t riff[12];
  if (!in.read(reinterpret_cast<char*>(riff), sizeof(riff)) ||
      memcmp(riff, "RIFF", 4) != 0 || memcmp(riff + 8, "WAVE", 4) != 0) {
    return false;
  }
  int bits = 0;
  bool have_fmt = false;
  while (in) {
    uint8_t header[8];
    if (!in.read(reinterpret_cast<char*>(header), sizeof(header))) {
      return false;
    }
    const uint32_t chunk_size = ReadU32(header + 4);
    const int64_t chunk_start = in.tellg();
    if (memcmp(header, "fmt ", 4) == 0) {
      if (chunk_size < 16) {
        return false;
      }
      uint8_t fmt[16];
      if (!in.read(reinterpret_cast<char*>(fmt), sizeof(fmt))) {
        return false;
      }
      const uint16_t tag = ReadU16(fmt);
      if (tag != 1 && tag != 0xFFFE) {
        return false;
      }
      info->channels = ReadU16(fmt + 2);
      info->sample_rate = static_cast<int>(ReadU32(fmt + 4));
      bits = ReadU16(fmt + 14);
      have_fmt = true;
    } else if (memcmp(header, "data", 4) == 0) {
      info->data_offset = chunk_start;
      // Some writers leave the size unwritten; stop at the end of the file.
      info->data_size = std::min<int64_t>(
          chunk_size, std::max<int64_t>(0, file_size - chunk_start));
      break;
    }
    in.seekg(chunk_start + chunk_size + (chunk_size % 2), std::ios::beg);
  }
  if (!have_fmt || bits != 16 || info->channels < 1 || info->channels > 2 ||
      info->sample_rate <= 0 || info->data_size <= 0) {
    return false;
  }
  // The Microsoft AAC encoder only takes these sample rates. Anything else
  // is written without sound rather than failing the export, as on Android.
  static const int kAacSampleRates[] = {8000,  11025, 12000, 16000, 22050,
                                        24000, 32000, 44100, 48000};
  for (int rate : kAacSampleRates) {
    if (rate == info->sample_rate) {
      return true;
    }
  }
  return false;
}

HRESULT MakeVideoType(IMFMediaType** type, const GUID& subtype, int width,
                      int height, int fps, uint32_t bit_rate) {
  ComPtr<IMFMediaType> media_type;
  HRESULT hr = MFCreateMediaType(&media_type);
  if (FAILED(hr)) {
    return hr;
  }
  hr = media_type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
  if (SUCCEEDED(hr)) hr = media_type->SetGUID(MF_MT_SUBTYPE, subtype);
  if (SUCCEEDED(hr)) {
    hr = MFSetAttributeSize(media_type.Get(), MF_MT_FRAME_SIZE,
                            static_cast<UINT32>(width),
                            static_cast<UINT32>(height));
  }
  if (SUCCEEDED(hr)) {
    hr = MFSetAttributeRatio(media_type.Get(), MF_MT_FRAME_RATE,
                             static_cast<UINT32>(fps), 1);
  }
  if (SUCCEEDED(hr)) {
    hr = MFSetAttributeRatio(media_type.Get(), MF_MT_PIXEL_ASPECT_RATIO, 1, 1);
  }
  if (SUCCEEDED(hr)) {
    hr = media_type->SetUINT32(MF_MT_INTERLACE_MODE,
                               MFVideoInterlace_Progressive);
  }
  if (SUCCEEDED(hr) && bit_rate > 0) {
    hr = media_type->SetUINT32(MF_MT_AVG_BITRATE, bit_rate);
  }
  if (SUCCEEDED(hr)) {
    *type = media_type.Detach();
  }
  return hr;
}

HRESULT WriteSample(IMFSinkWriter* writer, DWORD stream, const uint8_t* data,
                    size_t size, int64_t time_hns, int64_t duration_hns) {
  ComPtr<IMFMediaBuffer> buffer;
  HRESULT hr = MFCreateMemoryBuffer(static_cast<DWORD>(size), &buffer);
  if (FAILED(hr)) {
    return hr;
  }
  BYTE* locked = nullptr;
  hr = buffer->Lock(&locked, nullptr, nullptr);
  if (FAILED(hr)) {
    return hr;
  }
  memcpy(locked, data, size);
  buffer->Unlock();
  hr = buffer->SetCurrentLength(static_cast<DWORD>(size));
  if (FAILED(hr)) {
    return hr;
  }
  ComPtr<IMFSample> sample;
  hr = MFCreateSample(&sample);
  if (SUCCEEDED(hr)) hr = sample->AddBuffer(buffer.Get());
  if (SUCCEEDED(hr)) hr = sample->SetSampleTime(time_hns);
  if (SUCCEEDED(hr)) hr = sample->SetSampleDuration(duration_hns);
  if (SUCCEEDED(hr)) hr = writer->WriteSample(stream, sample.Get());
  return hr;
}

bool CheckPlayable(const std::wstring& path, std::wstring* error,
                   int64_t* duration_hns_out = nullptr) {
  ComPtr<IMFSourceReader> reader;
  HRESULT hr =
      MFCreateSourceReaderFromURL(path.c_str(), nullptr, &reader);
  if (FAILED(hr)) {
    *error = HresultText(L"書き出したMP4を開けません", hr);
    return false;
  }
  PROPVARIANT duration;
  PropVariantInit(&duration);
  hr = reader->GetPresentationAttribute(
      static_cast<DWORD>(MF_SOURCE_READER_MEDIASOURCE),
                                        MF_PD_DURATION, &duration);
  const int64_t duration_hns =
      (SUCCEEDED(hr) && duration.vt == VT_UI8)
          ? static_cast<int64_t>(duration.uhVal.QuadPart)
          : 0;
  PropVariantClear(&duration);
  if (duration_hns <= 0) {
    *error = L"書き出したMP4の長さを読めません";
    return false;
  }
  if (duration_hns_out != nullptr) {
    *duration_hns_out = duration_hns;
  }
  return true;
}

struct EncodeAttempt {
  bool ok = false;
  bool audio_included = false;
  // True when the failure happened while setting the sound up, before any
  // frame was written, so retrying without sound can still succeed.
  bool audio_setup_failed = false;
  // True when the finished file is shorter than the frames handed over:
  // the trailing frames never made it into the MP4. A free export ends
  // with about five seconds of repeated end-card frames, so losing the
  // tail silently drops the end card; the caller retries with the
  // software encoder instead of delivering the short file.
  bool duration_short = false;
  std::wstring error;
};

EncodeAttempt EncodeOnce(const Mp4EncodeRequest& request, bool use_audio,
                         const WavInfo& wav,
                         bool use_hardware_transforms) {
  EncodeAttempt result;
  const int enc_width = (request.width + 1) / 2 * 2;
  const int enc_height = (request.height + 1) / 2 * 2;

  ComPtr<IWICImagingFactory> wic;
  HRESULT hr = CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                                CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&wic));
  if (FAILED(hr)) {
    result.error = HresultText(L"画像の読み込みを初期化できませんでした", hr);
    return result;
  }

  ComPtr<IMFAttributes> attributes;
  hr = MFCreateAttributes(&attributes, 2);
  if (SUCCEEDED(hr)) {
    // Use a hardware encoder when the PC has one; Media Foundation falls
    // back to Microsoft's software encoder otherwise. The retry after a
    // short file (see EncodeAttempt::duration_short) turns hardware
    // transforms off so Microsoft's software encoder does the work.
    attributes->SetUINT32(MF_READWRITE_ENABLE_HARDWARE_TRANSFORMS,
                          use_hardware_transforms ? TRUE : FALSE);
    // An export feeds frames as fast as they decode, not in real time:
    // the sink writer must not throttle the input to playback speed or
    // hold one stream back for the other (the sound is already
    // interleaved with the frames below).
    attributes->SetUINT32(MF_SINK_WRITER_DISABLE_THROTTLING, TRUE);
    ComPtr<IMFSinkWriter> writer;
    hr = MFCreateSinkWriterFromURL(request.output_path.c_str(), nullptr,
                                   attributes.Get(), &writer);
    if (FAILED(hr)) {
      result.error = HresultText(L"MP4の書き出しを始められませんでした", hr);
      return result;
    }

    DWORD video_stream = 0;
    {
      ComPtr<IMFMediaType> out_type;
      hr = MakeVideoType(
          &out_type, MFVideoFormat_H264, enc_width, enc_height, request.fps,
          EstimateBitRate(enc_width, enc_height, request.fps,
                          request.bits_per_pixel));
      if (SUCCEEDED(hr)) {
        hr = writer->AddStream(out_type.Get(), &video_stream);
      }
      if (SUCCEEDED(hr)) {
        ComPtr<IMFMediaType> in_type;
        hr = MakeVideoType(&in_type, MFVideoFormat_NV12, enc_width, enc_height,
                           request.fps, 0);
        if (SUCCEEDED(hr)) {
          hr = writer->SetInputMediaType(video_stream, in_type.Get(), nullptr);
        }
      }
      if (FAILED(hr)) {
        result.error = HresultText(L"映像の形式を設定できませんでした", hr);
        return result;
      }
    }

    // Keyframe every two seconds, as on Android. Best effort: not every
    // encoder exposes the setting.
    {
      ComPtr<ICodecAPI> codec;
      if (SUCCEEDED(writer->GetServiceForStream(video_stream, GUID_NULL,
                                                IID_PPV_ARGS(&codec)))) {
        VARIANT value;
        VariantInit(&value);
        value.vt = VT_UI4;
        value.ulVal = static_cast<ULONG>(request.fps * 2);
        codec->SetValue(&CODECAPI_AVEncMPVGOPSize, &value);
        VariantClear(&value);
      }
    }

    DWORD audio_stream = 0;
    std::ifstream audio_in;
    int64_t audio_frames_written = 0;
    int64_t audio_bytes_left = 0;
    if (use_audio) {
      ComPtr<IMFMediaType> out_type;
      hr = MFCreateMediaType(&out_type);
      if (SUCCEEDED(hr)) {
        hr = out_type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio);
      }
      if (SUCCEEDED(hr)) {
        hr = out_type->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_AAC);
      }
      if (SUCCEEDED(hr)) {
        hr = out_type->SetUINT32(MF_MT_AUDIO_NUM_CHANNELS,
                                 static_cast<UINT32>(wav.channels));
      }
      if (SUCCEEDED(hr)) {
        hr = out_type->SetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND,
                                 static_cast<UINT32>(wav.sample_rate));
      }
      if (SUCCEEDED(hr)) {
        hr = out_type->SetUINT32(MF_MT_AUDIO_AVG_BYTES_PER_SECOND,
                                 kAacBitRate / 8);
      }
      if (SUCCEEDED(hr)) {
        // Raw AAC frames in the MP4 (no ADTS headers), AAC-LC profile.
        hr = out_type->SetUINT32(MF_MT_AAC_PAYLOAD_TYPE, 0);
      }
      if (SUCCEEDED(hr)) {
        hr = out_type->SetUINT32(MF_MT_AAC_AUDIO_PROFILE_LEVEL_INDICATION,
                                 0x29);
      }
      if (SUCCEEDED(hr)) {
        hr = writer->AddStream(out_type.Get(), &audio_stream);
      }
      if (SUCCEEDED(hr)) {
        ComPtr<IMFMediaType> in_type;
        hr = MFCreateMediaType(&in_type);
        if (SUCCEEDED(hr)) {
          hr = in_type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio);
        }
        if (SUCCEEDED(hr)) {
          hr = in_type->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_PCM);
        }
        if (SUCCEEDED(hr)) {
          hr = in_type->SetUINT32(MF_MT_AUDIO_NUM_CHANNELS,
                                  static_cast<UINT32>(wav.channels));
        }
        if (SUCCEEDED(hr)) {
          hr = in_type->SetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND,
                                  static_cast<UINT32>(wav.sample_rate));
        }
        if (SUCCEEDED(hr)) {
          hr = in_type->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16);
        }
        if (SUCCEEDED(hr)) {
          hr = in_type->SetUINT32(
              MF_MT_AUDIO_BLOCK_ALIGNMENT,
              static_cast<UINT32>(wav.channels * 2));
        }
        if (SUCCEEDED(hr)) {
          hr = in_type->SetUINT32(
              MF_MT_AUDIO_AVG_BYTES_PER_SECOND,
              static_cast<UINT32>(wav.sample_rate * wav.channels * 2));
        }
        if (SUCCEEDED(hr)) {
          hr = writer->SetInputMediaType(audio_stream, in_type.Get(), nullptr);
        }
      }
      if (SUCCEEDED(hr)) {
        audio_in.open(request.audio_path, std::ios::binary);
        if (!audio_in) {
          hr = E_FAIL;
        } else {
          audio_in.seekg(wav.data_offset, std::ios::beg);
          audio_bytes_left = wav.data_size;
        }
      }
      if (FAILED(hr)) {
        result.audio_setup_failed = true;
        result.error = HresultText(L"音声の形式を設定できませんでした", hr);
        return result;
      }
    }

    hr = writer->BeginWriting();
    if (FAILED(hr)) {
      result.audio_setup_failed = use_audio;
      result.error = HresultText(L"MP4の書き出しを始められませんでした", hr);
      return result;
    }

    const int frame_bytes_audio = wav.channels * 2;
    // A tenth of a second of sound per sample, interleaved with the frames
    // so neither stream runs far ahead of the other.
    const int64_t audio_chunk_frames =
        use_audio ? std::max(1, wav.sample_rate / 10) : 0;
    std::vector<uint8_t> audio_chunk;
    auto write_audio_until = [&](int64_t until_hns) -> HRESULT {
      while (use_audio && audio_bytes_left > 0 &&
             audio_frames_written * kHnsPerSecond / wav.sample_rate <
                 until_hns) {
        const int64_t frames = std::min<int64_t>(
            audio_chunk_frames, audio_bytes_left / frame_bytes_audio);
        if (frames <= 0) {
          break;
        }
        const size_t bytes = static_cast<size_t>(frames) * frame_bytes_audio;
        audio_chunk.resize(bytes);
        if (!audio_in.read(reinterpret_cast<char*>(audio_chunk.data()),
                           static_cast<std::streamsize>(bytes))) {
          audio_bytes_left = 0;
          break;
        }
        const int64_t time_hns =
            audio_frames_written * kHnsPerSecond / wav.sample_rate;
        const int64_t duration_hns = frames * kHnsPerSecond / wav.sample_rate;
        HRESULT write_hr = WriteSample(writer.Get(), audio_stream,
                                       audio_chunk.data(), bytes, time_hns,
                                       duration_hns);
        if (FAILED(write_hr)) {
          return write_hr;
        }
        audio_frames_written += frames;
        audio_bytes_left -= static_cast<int64_t>(bytes);
      }
      return S_OK;
    };

    const size_t nv12_size =
        static_cast<size_t>(enc_width) * enc_height * 3 / 2;
    std::vector<uint8_t> nv12(nv12_size);
    std::vector<uint8_t> bgra;
    std::wstring cached_path;
    const int64_t frame_count =
        static_cast<int64_t>(request.frame_paths.size());
    for (int64_t i = 0; i < frame_count; i++) {
      const int64_t time_hns = i * kHnsPerSecond / request.fps;
      const int64_t duration_hns =
          (i + 1) * kHnsPerSecond / request.fps - time_hns;
      hr = write_audio_until(time_hns + duration_hns);
      if (FAILED(hr)) {
        result.error = HresultText(L"音声を書き出せませんでした", hr);
        return result;
      }
      const std::wstring& path = request.frame_paths[static_cast<size_t>(i)];
      if (path != cached_path || bgra.empty()) {
        if (!DecodeFrameBgra(wic.Get(), path, enc_width, enc_height, &bgra,
                             &result.error)) {
          return result;
        }
        cached_path = path;
      }
      BgraToNv12(bgra.data(), enc_width, enc_height, nv12.data());
      hr = WriteSample(writer.Get(), video_stream, nv12.data(), nv12_size,
                       time_hns, duration_hns);
      if (FAILED(hr)) {
        result.error = HresultText(L"映像を書き出せませんでした", hr);
        return result;
      }
    }
    hr = write_audio_until(INT64_MAX);
    if (FAILED(hr)) {
      result.error = HresultText(L"音声を書き出せませんでした", hr);
      return result;
    }
    hr = writer->Finalize();
    if (FAILED(hr)) {
      result.error = HresultText(L"MP4を仕上げられませんでした", hr);
      return result;
    }
  } else {
    result.error = HresultText(L"MP4の書き出しを始められませんでした", hr);
    return result;
  }

  int64_t duration_hns = 0;
  if (!CheckPlayable(request.output_path, &result.error, &duration_hns)) {
    return result;
  }
  // Every frame handed over must be in the file: the presentation has to
  // last (about) frame_count / fps. Allow half a second plus one frame
  // for container rounding (a muxer may report the last sample's start
  // rather than its end); anything shorter means the tail was lost,
  // which for a free export is the end card.
  const int64_t expected_hns =
      static_cast<int64_t>(request.frame_paths.size()) * kHnsPerSecond /
      request.fps;
  const int64_t tolerance_hns =
      kHnsPerSecond / 2 + kHnsPerSecond / request.fps;
  if (duration_hns < expected_hns - tolerance_hns) {
    result.duration_short = true;
    result.error = L"書き出したMP4が途中で終わっています";
    return result;
  }
  result.ok = true;
  result.audio_included = use_audio;
  return result;
}

void DeleteFileQuietly(const std::wstring& path) {
  if (!path.empty()) {
    DeleteFileW(path.c_str());
  }
}

}  // namespace

bool EncodeMp4WithMediaFoundation(const Mp4EncodeRequest& request,
                                  bool* audio_included, std::wstring* error) {
  *audio_included = false;
  if (request.frame_paths.empty()) {
    *error = L"framePaths is empty";
    return false;
  }
  if (request.fps <= 0 || request.width <= 0 || request.height <= 0) {
    *error = L"fps/width/height must be positive";
    return false;
  }
  // Allocation guard: frame buffers are width*height*4 bytes, so an
  // unbounded size from a corrupt project would exhaust memory (or wrap
  // the int arithmetic in the NV12 conversion) instead of failing cleanly.
  // The caps sit far above any real canvas/export size.
  if (request.fps > 240 || request.width > 16384 || request.height > 16384 ||
      static_cast<int64_t>(request.width) * request.height > 64 * 1024 * 1024 ||
      request.frame_paths.size() > 1000000) {
    *error = L"fps/width/height/frame count is over the export limit";
    return false;
  }
  MfSession session;
  if (!StartMediaFoundation(&session, error)) {
    return false;
  }

  WavInfo wav;
  bool use_audio =
      !request.audio_path.empty() && ParseWav(request.audio_path, &wav);
  EncodeAttempt attempt = EncodeOnce(request, use_audio, wav, true);
  if (!attempt.ok && use_audio && attempt.audio_setup_failed) {
    // The sound could not be set up on this PC. The video is still written
    // without it, and the caller is told the sound was left out.
    DeleteFileQuietly(request.output_path);
    use_audio = false;
    attempt = EncodeOnce(request, use_audio, wav, true);
  }
  if (!attempt.ok && attempt.duration_short) {
    // The encoder lost the trailing frames (for a free export, the
    // end card). Encode again with Microsoft's software encoder rather
    // than deliver a video that ends early.
    DeleteFileQuietly(request.output_path);
    attempt = EncodeOnce(request, use_audio, wav, false);
    if (!attempt.ok && use_audio && attempt.audio_setup_failed) {
      DeleteFileQuietly(request.output_path);
      use_audio = false;
      attempt = EncodeOnce(request, use_audio, wav, false);
    }
  }
  if (!attempt.ok) {
    // No half-written MP4 is left behind, as on Android.
    DeleteFileQuietly(request.output_path);
    *error = attempt.error;
    return false;
  }
  *audio_included = attempt.audio_included;
  return true;
}

namespace {

bool OpenVideoReader(const std::wstring& path, IMFSourceReader** reader,
                     std::wstring* error) {
  ComPtr<IMFAttributes> attributes;
  HRESULT hr = MFCreateAttributes(&attributes, 1);
  if (SUCCEEDED(hr)) {
    attributes->SetUINT32(MF_SOURCE_READER_ENABLE_VIDEO_PROCESSING, TRUE);
    hr = MFCreateSourceReaderFromURL(path.c_str(), attributes.Get(), reader);
  }
  if (FAILED(hr)) {
    *error = HresultText(L"動画を開けません", hr);
    return false;
  }
  return true;
}

bool NativeVideoSize(IMFSourceReader* reader, int* width, int* height) {
  ComPtr<IMFMediaType> type;
  HRESULT hr = reader->GetNativeMediaType(
      static_cast<DWORD>(MF_SOURCE_READER_FIRST_VIDEO_STREAM), 0, &type);
  if (FAILED(hr)) {
    return false;
  }
  UINT32 w = 0;
  UINT32 h = 0;
  if (FAILED(MFGetAttributeSize(type.Get(), MF_MT_FRAME_SIZE, &w, &h))) {
    return false;
  }
  const UINT32 rotation = MFGetAttributeUINT32(type.Get(), MF_MT_VIDEO_ROTATION, 0);
  if (rotation % 180 != 0) {
    std::swap(w, h);
  }
  // A crafted container can claim absurd dimensions; never let them reach
  // an int cast or a frame allocation.
  if (w == 0 || h == 0 || w > 16384 || h > 16384) {
    return false;
  }
  *width = static_cast<int>(w);
  *height = static_cast<int>(h);
  return true;
}

}  // namespace

bool ReadVideoInfo(const std::wstring& path, int64_t* duration_ms, int* width,
                   int* height, std::wstring* error) {
  MfSession session;
  if (!StartMediaFoundation(&session, error)) {
    return false;
  }
  ComPtr<IMFSourceReader> reader;
  if (!OpenVideoReader(path, &reader, error)) {
    return false;
  }
  if (duration_ms != nullptr) {
    PROPVARIANT duration;
    PropVariantInit(&duration);
    HRESULT hr = reader->GetPresentationAttribute(
        static_cast<DWORD>(MF_SOURCE_READER_MEDIASOURCE), MF_PD_DURATION,
        &duration);
    *duration_ms = (SUCCEEDED(hr) && duration.vt == VT_UI8)
                       ? static_cast<int64_t>(duration.uhVal.QuadPart / 10000)
                       : 0;
    PropVariantClear(&duration);
  }
  if (width != nullptr || height != nullptr) {
    int w = 0;
    int h = 0;
    if (!NativeVideoSize(reader.Get(), &w, &h)) {
      *error = L"動画の大きさを読めません";
      return false;
    }
    if (width != nullptr) *width = w;
    if (height != nullptr) *height = h;
  }
  return true;
}

bool ExtractVideoFrameJpeg(const std::wstring& path, int64_t time_ms,
                           std::wstring* jpeg_path, std::wstring* error) {
  MfSession session;
  if (!StartMediaFoundation(&session, error)) {
    return false;
  }
  ComPtr<IMFSourceReader> reader;
  if (!OpenVideoReader(path, &reader, error)) {
    return false;
  }
  int native_width = 0;
  int native_height = 0;
  if (!NativeVideoSize(reader.Get(), &native_width, &native_height)) {
    *error = L"動画の大きさを読めません";
    return false;
  }
  // At most 1280 pixels on the long side, as on Android.
  const double scale =
      std::min(1.0, 1280.0 / std::max(native_width, native_height));
  const int width = std::max(1, static_cast<int>(native_width * scale));
  const int height = std::max(1, static_cast<int>(native_height * scale));

  reader->SetStreamSelection(
      static_cast<DWORD>(MF_SOURCE_READER_ALL_STREAMS), FALSE);
  reader->SetStreamSelection(
      static_cast<DWORD>(MF_SOURCE_READER_FIRST_VIDEO_STREAM), TRUE);
  // A partial media type (major type, subtype, frame size only): pinning
  // frame rate / aspect ratio / interlace to values that differ from the
  // file makes SetCurrentMediaType reject the type on some decoders.
  ComPtr<IMFMediaType> out_type;
  HRESULT hr = MFCreateMediaType(&out_type);
  if (SUCCEEDED(hr)) {
    hr = out_type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
  }
  if (SUCCEEDED(hr)) {
    hr = out_type->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_RGB32);
  }
  if (SUCCEEDED(hr)) {
    hr = MFSetAttributeSize(out_type.Get(), MF_MT_FRAME_SIZE,
                            static_cast<UINT32>(width),
                            static_cast<UINT32>(height));
  }
  if (SUCCEEDED(hr)) {
    hr = reader->SetCurrentMediaType(
        static_cast<DWORD>(MF_SOURCE_READER_FIRST_VIDEO_STREAM), nullptr,
        out_type.Get());
  }
  if (FAILED(hr)) {
    *error = HresultText(L"動画から画像を抽出できません", hr);
    return false;
  }
  PROPVARIANT position;
  PropVariantInit(&position);
  position.vt = VT_I8;
  // Clamp before scaling so a huge time_ms cannot overflow int64.
  position.hVal.QuadPart =
      std::clamp<int64_t>(time_ms, 0, 7LL * 24 * 60 * 60 * 1000) * 10000;
  reader->SetCurrentPosition(GUID_NULL, position);
  PropVariantClear(&position);

  ComPtr<IMFSample> sample;
  for (int attempts = 0; attempts < 100 && !sample; attempts++) {
    DWORD flags = 0;
    ComPtr<IMFSample> read;
    hr = reader->ReadSample(
        static_cast<DWORD>(MF_SOURCE_READER_FIRST_VIDEO_STREAM), 0, nullptr,
        &flags, nullptr, &read);
    if (FAILED(hr) || (flags & MF_SOURCE_READERF_ENDOFSTREAM) != 0) {
      break;
    }
    if (read) {
      sample = read;
    }
  }
  if (!sample) {
    *error = L"動画から画像を抽出できません";
    return false;
  }
  ComPtr<IMFMediaBuffer> buffer;
  hr = sample->ConvertToContiguousBuffer(&buffer);
  if (FAILED(hr)) {
    *error = HresultText(L"動画から画像を抽出できません", hr);
    return false;
  }
  // The reader's RGB32 rows may be bottom-up; the stride sign says which.
  LONG stride = width * 4;
  {
    ComPtr<IMFMediaType> current;
    if (SUCCEEDED(reader->GetCurrentMediaType(
            static_cast<DWORD>(MF_SOURCE_READER_FIRST_VIDEO_STREAM),
            &current))) {
      stride = static_cast<LONG>(
          MFGetAttributeUINT32(current.Get(), MF_MT_DEFAULT_STRIDE,
                               static_cast<UINT32>(width * 4)));
      if (stride == 0) {
        stride = width * 4;
      }
    }
  }
  BYTE* locked = nullptr;
  DWORD length = 0;
  hr = buffer->Lock(&locked, nullptr, &length);
  if (FAILED(hr)) {
    *error = HresultText(L"動画から画像を抽出できません", hr);
    return false;
  }
  const LONG row_bytes = stride < 0 ? -stride : stride;
  if (row_bytes < width * 4 ||
      static_cast<uint64_t>(row_bytes) * static_cast<uint64_t>(height - 1) +
              static_cast<uint64_t>(width) * 4 >
          length) {
    buffer->Unlock();
    *error = L"動画から画像を抽出できません";
    return false;
  }
  std::vector<uint8_t> bgr(static_cast<size_t>(width) * height * 3);
  for (int y = 0; y < height; y++) {
    const int src_y = stride < 0 ? y : (height - 1 - y);
    const uint8_t* src = locked + static_cast<size_t>(src_y) * row_bytes;
    uint8_t* dst = bgr.data() + static_cast<size_t>(y) * width * 3;
    if (static_cast<size_t>(src_y) * row_bytes + width * 4 > length) {
      break;
    }
    for (int x = 0; x < width; x++) {
      dst[x * 3 + 0] = src[x * 4 + 0];
      dst[x * 3 + 1] = src[x * 4 + 1];
      dst[x * 3 + 2] = src[x * 4 + 2];
    }
  }
  buffer->Unlock();

  wchar_t temp_dir[MAX_PATH];
  if (GetTempPathW(MAX_PATH, temp_dir) == 0) {
    *error = L"一時フォルダを使えません";
    return false;
  }
  // Unpredictable name: a tick+counter name in the shared temp folder can
  // be pre-planted (file or symlink) so the JPEG write truncates a file
  // the attacker chose.
  GUID guid{};
  wchar_t guid_text[64] = {};
  if (FAILED(CoCreateGuid(&guid)) ||
      StringFromGUID2(guid, guid_text,
                      static_cast<int>(std::size(guid_text))) == 0) {
    *error = L"一時ファイル名を作れません";
    return false;
  }
  *jpeg_path = std::wstring(temp_dir) + L"niarim_video_frame_" + guid_text +
               L".jpg";

  ComPtr<IWICImagingFactory> wic;
  hr = CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                        CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&wic));
  ComPtr<IWICStream> stream;
  if (SUCCEEDED(hr)) {
    hr = wic->CreateStream(&stream);
  }
  if (SUCCEEDED(hr)) {
    hr = stream->InitializeFromFilename(jpeg_path->c_str(), GENERIC_WRITE);
  }
  ComPtr<IWICBitmapEncoder> encoder;
  if (SUCCEEDED(hr)) {
    hr = wic->CreateEncoder(GUID_ContainerFormatJpeg, nullptr, &encoder);
  }
  if (SUCCEEDED(hr)) {
    hr = encoder->Initialize(stream.Get(), WICBitmapEncoderNoCache);
  }
  ComPtr<IWICBitmapFrameEncode> frame;
  if (SUCCEEDED(hr)) {
    hr = encoder->CreateNewFrame(&frame, nullptr);
  }
  if (SUCCEEDED(hr)) hr = frame->Initialize(nullptr);
  if (SUCCEEDED(hr)) {
    hr = frame->SetSize(static_cast<UINT>(width),
                        static_cast<UINT>(height));
  }
  WICPixelFormatGUID pixel_format = GUID_WICPixelFormat24bppBGR;
  if (SUCCEEDED(hr)) hr = frame->SetPixelFormat(&pixel_format);
  if (SUCCEEDED(hr)) {
    hr = frame->WritePixels(static_cast<UINT>(height),
                            static_cast<UINT>(width * 3),
                            static_cast<UINT>(bgr.size()), bgr.data());
  }
  if (SUCCEEDED(hr)) hr = frame->Commit();
  if (SUCCEEDED(hr)) hr = encoder->Commit();
  if (FAILED(hr)) {
    DeleteFileQuietly(*jpeg_path);
    *error = HresultText(L"サムネイルの生成に失敗しました", hr);
    return false;
  }
  return true;
}
