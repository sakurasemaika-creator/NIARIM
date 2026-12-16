// CI check harness for the Windows MP4 encoder (stage 4). Not part of the
// app: the windows-build-check workflow compiles this together with
// windows/runner/mf_video_encoder.cpp and runs it on the Windows runner, so
// a real encode through Media Foundation is verified on every change.
//
// It writes a few PNG frames and a short WAV, encodes an MP4 with sound and
// one without (odd size, to cover the even-size rounding), then reads the
// results back: duration, displayed size, and a JPEG frame extraction. It
// also encodes a free export's shape -- a short body followed by about
// five seconds of one repeated end-card frame -- and checks the result
// really lasts body + end card and shows the end card near the end, so a
// trailing-frame loss in the encoder cannot silently drop the end card.

#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

#include <wincodec.h>
#include <wrl/client.h>

#include <cmath>
#include <cstdio>
#include <fstream>
#include <string>
#include <vector>

#include "../runner/mf_video_encoder.h"

using Microsoft::WRL::ComPtr;

namespace {

int g_failures = 0;

void Check(bool ok, const char* what) {
  printf("%s %s\n", ok ? "PASS" : "FAIL", what);
  if (!ok) {
    g_failures++;
  }
}

bool WritePngFrame(IWICImagingFactory* factory, const std::wstring& path,
                   int width, int height, int frame_index) {
  std::vector<uint8_t> bgra(static_cast<size_t>(width) * height * 4);
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      uint8_t* pixel = bgra.data() + (static_cast<size_t>(y) * width + x) * 4;
      if (frame_index < 0) {
        // The end-card stand-in: one solid colour (the NIARIM badge
        // pink, RGB 255/92/122) no body frame has at its centre.
        pixel[0] = 122;
        pixel[1] = 92;
        pixel[2] = 255;
        pixel[3] = 255;
        continue;
      }
      // A moving bright box on a gradient, so the encoder has real motion.
      const bool in_box = x >= frame_index * 16 && x < frame_index * 16 + 64 &&
                          y >= 80 && y < 160;
      pixel[0] = in_box ? 255 : static_cast<uint8_t>(x * 255 / width);
      pixel[1] = in_box ? 255 : static_cast<uint8_t>(y * 255 / height);
      pixel[2] = in_box ? 255 : 128;
      pixel[3] = 255;
    }
  }
  ComPtr<IWICStream> stream;
  HRESULT hr = factory->CreateStream(&stream);
  if (SUCCEEDED(hr)) {
    hr = stream->InitializeFromFilename(path.c_str(), GENERIC_WRITE);
  }
  ComPtr<IWICBitmapEncoder> encoder;
  if (SUCCEEDED(hr)) {
    hr = factory->CreateEncoder(GUID_ContainerFormatPng, nullptr, &encoder);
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
  WICPixelFormatGUID format = GUID_WICPixelFormat32bppBGRA;
  if (SUCCEEDED(hr)) hr = frame->SetPixelFormat(&format);
  if (SUCCEEDED(hr)) {
    hr = frame->WritePixels(static_cast<UINT>(height),
                            static_cast<UINT>(width * 4),
                            static_cast<UINT>(bgra.size()), bgra.data());
  }
  if (SUCCEEDED(hr)) hr = frame->Commit();
  if (SUCCEEDED(hr)) hr = encoder->Commit();
  return SUCCEEDED(hr);
}

bool WriteWav(const std::wstring& path, int sample_rate, int channels,
              double seconds) {
  const int frames = static_cast<int>(sample_rate * seconds);
  const int data_size = frames * channels * 2;
  std::ofstream out(path, std::ios::binary);
  if (!out) {
    return false;
  }
  auto write_u32 = [&out](uint32_t value) {
    const char bytes[4] = {static_cast<char>(value & 0xFF),
                           static_cast<char>((value >> 8) & 0xFF),
                           static_cast<char>((value >> 16) & 0xFF),
                           static_cast<char>((value >> 24) & 0xFF)};
    out.write(bytes, 4);
  };
  auto write_u16 = [&out](uint16_t value) {
    const char bytes[2] = {static_cast<char>(value & 0xFF),
                           static_cast<char>((value >> 8) & 0xFF)};
    out.write(bytes, 2);
  };
  out.write("RIFF", 4);
  write_u32(static_cast<uint32_t>(36 + data_size));
  out.write("WAVE", 4);
  out.write("fmt ", 4);
  write_u32(16);
  write_u16(1);  // PCM
  write_u16(static_cast<uint16_t>(channels));
  write_u32(static_cast<uint32_t>(sample_rate));
  write_u32(static_cast<uint32_t>(sample_rate * channels * 2));
  write_u16(static_cast<uint16_t>(channels * 2));
  write_u16(16);
  out.write("data", 4);
  write_u32(static_cast<uint32_t>(data_size));
  for (int i = 0; i < frames; i++) {
    const double t = static_cast<double>(i) / sample_rate;
    const int16_t sample =
        static_cast<int16_t>(std::sin(2 * 3.14159265358979 * 440 * t) * 8000);
    for (int channel = 0; channel < channels; channel++) {
      write_u16(static_cast<uint16_t>(sample));
    }
  }
  return out.good();
}

int64_t FileSize(const std::wstring& path) {
  WIN32_FILE_ATTRIBUTE_DATA data;
  if (!GetFileAttributesExW(path.c_str(), GetFileExInfoStandard, &data)) {
    return -1;
  }
  return (static_cast<int64_t>(data.nFileSizeHigh) << 32) |
         data.nFileSizeLow;
}

// The centre pixel of an image file as RGB, or false when it cannot be
// read. Used to prove the frame near the end of the end-card encode is
// the end card, not the last body frame.
bool CentrePixel(IWICImagingFactory* factory, const std::wstring& path,
                 int* red, int* green, int* blue) {
  ComPtr<IWICBitmapDecoder> decoder;
  HRESULT hr = factory->CreateDecoderFromFilename(
      path.c_str(), nullptr, GENERIC_READ, WICDecodeMetadataCacheOnDemand,
      &decoder);
  ComPtr<IWICBitmapFrameDecode> frame;
  if (SUCCEEDED(hr)) hr = decoder->GetFrame(0, &frame);
  ComPtr<IWICFormatConverter> converter;
  if (SUCCEEDED(hr)) hr = factory->CreateFormatConverter(&converter);
  if (SUCCEEDED(hr)) {
    hr = converter->Initialize(frame.Get(), GUID_WICPixelFormat32bppBGRA,
                               WICBitmapDitherTypeNone, nullptr, 0.0,
                               WICBitmapPaletteTypeCustom);
  }
  UINT width = 0;
  UINT height = 0;
  if (SUCCEEDED(hr)) hr = converter->GetSize(&width, &height);
  if (FAILED(hr) || width == 0 || height == 0) {
    return false;
  }
  WICRect rect = {static_cast<INT>(width / 2), static_cast<INT>(height / 2),
                  1, 1};
  uint8_t bgra[4] = {0, 0, 0, 0};
  hr = converter->CopyPixels(&rect, 4, sizeof(bgra), bgra);
  if (FAILED(hr)) {
    return false;
  }
  *blue = bgra[0];
  *green = bgra[1];
  *red = bgra[2];
  return true;
}

}  // namespace

int wmain(int argc, wchar_t** argv) {
  // Unbuffered output, so the CI log shows exactly which check failed
  // even when stdout is redirected to a pipe.
  setvbuf(stdout, nullptr, _IONBF, 0);
  if (argc < 2) {
    printf("usage: mp4_encode_check <output-dir>\n");
    return 2;
  }
  const std::wstring dir = argv[1];
  CreateDirectoryW(dir.c_str(), nullptr);

  HRESULT hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  ComPtr<IWICImagingFactory> factory;
  if (SUCCEEDED(hr)) {
    hr = CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                          CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&factory));
  }
  Check(SUCCEEDED(hr), "WIC factory");
  if (FAILED(hr)) {
    return 1;
  }

  // With sound: 12 frames at 12 fps (one second) plus a one-second WAV.
  std::vector<std::wstring> frames;
  bool frames_ok = true;
  for (int i = 0; i < 12; i++) {
    wchar_t name[64];
    swprintf_s(name, L"\\frame_%02d.png", i);
    const std::wstring path = dir + name;
    frames_ok = WritePngFrame(factory.Get(), path, 320, 240, i) && frames_ok;
    frames.push_back(path);
  }
  Check(frames_ok, "write PNG frames");
  const std::wstring wav_path = dir + L"\\sound.wav";
  Check(WriteWav(wav_path, 44100, 2, 1.0), "write WAV");

  Mp4EncodeRequest request;
  request.frame_paths = frames;
  request.fps = 12;
  request.width = 320;
  request.height = 240;
  request.output_path = dir + L"\\with_sound.mp4";
  request.audio_path = wav_path;
  bool audio_included = false;
  std::wstring error;
  const bool encoded =
      EncodeMp4WithMediaFoundation(request, &audio_included, &error);
  if (!encoded) {
    printf("encode error: %ls\n", error.c_str());
  }
  Check(encoded, "encode MP4 with sound");
  Check(audio_included, "sound track included");
  Check(FileSize(request.output_path) > 0, "MP4 file written");

  int64_t duration_ms = 0;
  int width = 0;
  int height = 0;
  const bool info_ok = ReadVideoInfo(request.output_path, &duration_ms,
                                     &width, &height, &error);
  if (!info_ok) {
    printf("info error: %ls\n", error.c_str());
  }
  Check(info_ok, "read MP4 info");
  printf("duration_ms=%lld size=%dx%d\n",
         static_cast<long long>(duration_ms), width, height);
  Check(duration_ms >= 800 && duration_ms <= 1300, "duration about 1s");
  Check(width == 320 && height == 240, "size 320x240");

  std::wstring jpeg_path;
  const bool frame_ok =
      ExtractVideoFrameJpeg(request.output_path, 500, &jpeg_path, &error);
  if (!frame_ok) {
    printf("frame error: %ls\n", error.c_str());
  }
  Check(frame_ok, "extract JPEG frame");
  Check(FileSize(jpeg_path) > 0, "JPEG frame written");

  // Without sound, odd size (rounded up to even, as on Android), and a
  // repeated frame path (a still picture shown again).
  std::vector<std::wstring> odd_frames;
  bool odd_ok = true;
  for (int i = 0; i < 6; i++) {
    wchar_t name[64];
    swprintf_s(name, L"\\odd_%02d.png", i);
    const std::wstring path = dir + name;
    odd_ok = WritePngFrame(factory.Get(), path, 321, 241, i) && odd_ok;
    odd_frames.push_back(path);
  }
  odd_frames.push_back(odd_frames.back());
  Check(odd_ok, "write odd-size PNG frames");

  Mp4EncodeRequest silent;
  silent.frame_paths = odd_frames;
  silent.fps = 7;
  silent.width = 321;
  silent.height = 241;
  silent.output_path = dir + L"\\silent.mp4";
  audio_included = true;
  const bool silent_encoded =
      EncodeMp4WithMediaFoundation(silent, &audio_included, &error);
  if (!silent_encoded) {
    printf("silent encode error: %ls\n", error.c_str());
  }
  Check(silent_encoded, "encode MP4 without sound");
  Check(!audio_included, "no sound track reported");
  duration_ms = 0;
  width = 0;
  height = 0;
  Check(ReadVideoInfo(silent.output_path, &duration_ms, &width, &height,
                      &error),
        "read silent MP4 info");
  printf("silent duration_ms=%lld size=%dx%d\n",
         static_cast<long long>(duration_ms), width, height);
  Check(width == 322 && height == 242, "odd size rounded up to even");

  // A free export's shape: one second of body (the frames above) plus
  // about five seconds of one repeated end-card frame, exactly as the
  // Dart export hands them over (the same path again and again). The
  // result must last about six seconds and show the end card near the
  // end; a shorter file means the encoder lost the trailing frames.
  const std::wstring endcard_path = dir + L"\\endcard.png";
  Check(WritePngFrame(factory.Get(), endcard_path, 320, 240, -1),
        "write end-card PNG frame");
  Mp4EncodeRequest with_endcard;
  with_endcard.frame_paths = frames;
  for (int i = 0; i < 12 * 5; i++) {
    with_endcard.frame_paths.push_back(endcard_path);
  }
  with_endcard.fps = 12;
  with_endcard.width = 320;
  with_endcard.height = 240;
  with_endcard.output_path = dir + L"\\with_endcard.mp4";
  const bool endcard_encoded =
      EncodeMp4WithMediaFoundation(with_endcard, &audio_included, &error);
  if (!endcard_encoded) {
    printf("endcard encode error: %ls\n", error.c_str());
  }
  Check(endcard_encoded, "encode MP4 with end card");
  duration_ms = 0;
  width = 0;
  height = 0;
  Check(ReadVideoInfo(with_endcard.output_path, &duration_ms, &width,
                      &height, &error),
        "read end-card MP4 info");
  printf("endcard duration_ms=%lld size=%dx%d\n",
         static_cast<long long>(duration_ms), width, height);
  Check(duration_ms >= 5700 && duration_ms <= 6400,
        "duration about 6s (body + end card)");
  std::wstring endcard_jpeg;
  const bool endcard_frame_ok = ExtractVideoFrameJpeg(
      with_endcard.output_path, 5500, &endcard_jpeg, &error);
  if (!endcard_frame_ok) {
    printf("endcard frame error: %ls\n", error.c_str());
  }
  Check(endcard_frame_ok, "extract frame inside the end card");
  int red = 0;
  int green = 0;
  int blue = 0;
  const bool centre_ok = endcard_frame_ok &&
                         CentrePixel(factory.Get(), endcard_jpeg, &red,
                                     &green, &blue);
  printf("endcard centre RGB=%d/%d/%d\n", red, green, blue);
  Check(centre_ok && red > 200 && green > 40 && green < 150 && blue > 70 &&
            blue < 180,
        "frame near the end is the end card");

  // A missing frame must fail and leave no partial MP4 behind.
  Mp4EncodeRequest broken = silent;
  broken.frame_paths = {dir + L"\\does_not_exist.png"};
  broken.output_path = dir + L"\\broken.mp4";
  const bool broken_encoded =
      EncodeMp4WithMediaFoundation(broken, &audio_included, &error);
  Check(!broken_encoded, "missing frame fails");
  Check(FileSize(broken.output_path) < 0, "no partial MP4 left behind");

  // Release the WIC factory before CoUninitialize: letting its destructor
  // run after COM is shut down crashes the process on exit, which made
  // this harness report failure even when every check passed.
  factory.Reset();
  CoUninitialize();
  printf(g_failures == 0 ? "ALL PASS\n" : "%d FAILURES\n", g_failures);
  return g_failures == 0 ? 0 : 1;
}
