// The Work Plaza end-to-end run on the Linux desktop
// (integration_test/plaza_e2e_test.dart) points the app at the local backend
// only through test code: HttpOverrides, a GoogleSignIn platform, a file
// picker and the existing player stand-in. These checks keep every one of
// those hooks out of the app itself, so a release build has no way to use
// them.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/api/niarim_api_config.dart';

void main() {
  final sources = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('the app never imports the end-to-end test hooks', () {
    for (final file in sources) {
      final text = file.readAsStringSync();
      for (final banned in [
        'integration_test',
        'plaza_e2e_support',
        'LocalGoogleSignIn',
        'LocalPlazaHttpOverrides',
        'NIARIM_PLAZA_E2E',
        'HttpOverrides.global',
        'GoogleSignInPlatform.instance =',
      ]) {
        expect(text.contains(banned), isFalse, reason: '${file.path}: $banned');
      }
    }
  });

  test('the player stand-in is only ever assigned by tests', () {
    for (final file in sources) {
      final text = file.readAsStringSync();
      expect(
        RegExp(r'debugPlayerBuilder\s*=[^=]').hasMatch(text),
        isFalse,
        reason: file.path,
      );
    }
  });

  test('a plain-HTTP or empty API URL never turns the backend on', () {
    // Built without NIARIM_API_BASE_URL (the default for these tests).
    expect(NiarimApiConfig.baseUrl, isEmpty);
    expect(NiarimApiConfig.isConfigured, isFalse);
    expect(NiarimApiConfig.createApi(), isNull);
  });
}
