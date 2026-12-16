import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Firebase App Check (Play Integrity on Android), observe-only.
///
/// The token is attached to NIARIM API requests so the backend can
/// observe attestation coverage before any enforcement is considered.
/// Nothing in the app may depend on it: activation or token failures
/// (App Check not yet registered in the Firebase console, Play
/// Integrity unavailable, offline, non-Android) must never block
/// startup, sign-in, posting, or purchases. Enforcement, if ever
/// enabled, is a separate backend decision after observing real
/// traffic; until then the backend ignores the header.
class AppCheckService {
  const AppCheckService._();

  static bool _activated = false;

  /// Activate after Firebase.initializeApp succeeds. Android only;
  /// Windows/Linux/web keep working without attestation.
  static Future<void> activate() async {
    if (_activated || kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await FirebaseAppCheck.instance
          .activate(
            providerAndroid: kReleaseMode
                ? const AndroidPlayIntegrityProvider()
                : const AndroidDebugProvider(),
          )
          .timeout(const Duration(seconds: 5));
      await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);
      _activated = true;
    } catch (error) {
      // Observe-only: a missing console registration must not break
      // the app. The header simply stays absent.
      debugPrint('App Check activation unavailable: $error');
    }
  }

  /// Current token, or null when unavailable. Fail-open with a short
  /// timeout so API requests are never held up by attestation.
  static Future<String?> token() async {
    if (!_activated) return null;
    try {
      final value = await FirebaseAppCheck.instance.getToken().timeout(
        const Duration(seconds: 2),
      );
      return (value == null || value.isEmpty) ? null : value;
    } catch (_) {
      return null;
    }
  }
}
