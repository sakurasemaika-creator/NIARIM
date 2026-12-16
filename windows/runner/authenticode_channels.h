#ifndef RUNNER_AUTHENTICODE_CHANNELS_H_
#define RUNNER_AUTHENTICODE_CHANNELS_H_

#include <windows.h>

#include <flutter/flutter_engine.h>

// Registers the Authenticode verification MethodChannel for the Windows
// build:
//   com.niarim.niarim/authenticode
//     verifyMicrosoftSignature({path}) -> bool
// The bundled WebView2 Evergreen Bootstrapper is executed from the
// application directory, which a user-writable install location could
// have tampered with. Before running it, Dart asks this channel to
// verify the file's Authenticode signature (WinVerifyTrust chain and
// timestamp validation) and that the signer certificate's common name
// and organization are both "Microsoft Corporation". The channel only
// ever answers for the bootstrapper file name next to the running
// executable; every other path, and every failure, answers false so
// the caller fails closed and never executes an unverified binary.
void RegisterAuthenticodeChannels(flutter::FlutterEngine* engine);

#endif  // RUNNER_AUTHENTICODE_CHANNELS_H_
