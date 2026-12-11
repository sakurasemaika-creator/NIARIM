import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AndroidManifest removes unused biometric permissions', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    // NIARIM never prompts for biometric/fingerprint authentication;
    // these arrive transitively via androidx.biometric and must stay
    // removed so the store listing does not imply biometric use.
    for (final permission in <String>[
      'android.permission.USE_BIOMETRIC',
      'android.permission.USE_FINGERPRINT',
    ]) {
      final entry = RegExp(
        '<uses-permission[^>]*android:name="${RegExp.escape(permission)}"[^>]*'
        'tools:node="remove"',
        dotAll: true,
      );
      expect(
        entry.hasMatch(manifest),
        isTrue,
        reason: '$permission must be removed with tools:node="remove"',
      );
    }
  });
}
