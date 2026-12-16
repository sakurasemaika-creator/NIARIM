#ifndef RUNNER_MF_VIDEO_ENCODER_H_
#define RUNNER_MF_VIDEO_ENCODER_H_

#include <cstdint>
#include <string>
#include <vector>

// Windows counterpart of the Android hardware encoder
// (android/.../HardwareVideoEncoder.kt). MP4 export uses the operating
// system's Media Foundation H.264 + AAC encoders instead of FFmpeg/libx264,
// keeping the GPL and H.264 patent position the same as on Android: the
// encoder is Microsoft's, not one bundled with the app.
//
// This header has no Flutter dependency so the CI check harness
// (windows/tools/mp4_encode_check.cpp) can compile and run the real encoder
// on a Windows runner.

struct Mp4EncodeRequest {
  // Frame image files (PNG or JPEG) in display order. Repeating a path
  // repeats the picture (end cards and the like).
  std::vector<std::wstring> frame_paths;
  int fps = 0;
  int width = 0;
  int height = 0;
  std::wstring output_path;
  // The export's sound as a 16-bit PCM WAV, or empty for no sound.
  std::wstring audio_path;
  double bits_per_pixel = 0.1;
};

// Encodes the request to an MP4 file. On success returns true and sets
// |audio_included| to whether the sound track is in the file (false when
// there was no sound or it could not be encoded; the video is written
// either way, matching Android). On failure returns false, sets |error|,
// and leaves no partial output file behind.
bool EncodeMp4WithMediaFoundation(const Mp4EncodeRequest& request,
                                  bool* audio_included,
                                  std::wstring* error);

// Reads a video file's length and displayed size (rotation applied), the
// Windows counterpart of the Android video_frame channel. Any of the output
// pointers may be null. Returns false with |error| set when the file cannot
// be opened as a video.
bool ReadVideoInfo(const std::wstring& path, int64_t* duration_ms, int* width,
                   int* height, std::wstring* error);

// Writes a JPEG of the frame at |time_ms| (at most 1280 pixels on the long
// side) to a temporary file and returns its path in |jpeg_path|.
bool ExtractVideoFrameJpeg(const std::wstring& path, int64_t time_ms,
                           std::wstring* jpeg_path, std::wstring* error);

#endif  // RUNNER_MF_VIDEO_ENCODER_H_
