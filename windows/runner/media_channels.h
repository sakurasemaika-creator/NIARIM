#ifndef RUNNER_MEDIA_CHANNELS_H_
#define RUNNER_MEDIA_CHANNELS_H_

#include <windows.h>

#include <flutter/flutter_engine.h>

// Registers the MethodChannels Android implements in MainActivity.kt that
// Windows can serve with Media Foundation:
//   com.niarim.niarim/hw_video_encoder  (MP4 export)
//   com.niarim.niarim/video_frame       (post screen duration/size/frame)
// Work runs on a background thread; results are posted back to |window| and
// delivered when FlutterWindow forwards kMediaChannelsResultMessage to
// DispatchMediaChannelResults on the platform thread.
constexpr UINT kMediaChannelsResultMessage = WM_APP + 0x4E49;

void RegisterMediaChannels(flutter::FlutterEngine* engine, HWND window);
void DispatchMediaChannelResults();

#endif  // RUNNER_MEDIA_CHANNELS_H_
