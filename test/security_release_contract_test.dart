import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Security contracts that are cheap to lock in as source checks:
/// release-log hygiene, token-storage defaults, and backup exclusion.
/// These guard decisions verified against the platform/plugin behaviour;
/// they do not replace device or merged-manifest checks.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('release builds silence debugPrint before initialization', () {
    final main = read('lib/main.dart');
    final silence = main.indexOf('if (kReleaseMode)');
    expect(silence, greaterThanOrEqualTo(0));
    expect(
      main,
      contains('debugPrint = (String? message, {int? wrapWidth}) {};'),
    );
    // Silencing must happen before binding/Firebase/app startup logging.
    expect(silence, lessThan(main.indexOf('WidgetsFlutterBinding')));
    expect(silence, lessThan(main.indexOf('Firebase.initializeApp')));
  });

  test('no bare print() calls in lib (release log hygiene)', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      for (final line in entity.readAsLinesSync()) {
        if (RegExp(r'^\s*print\(').hasMatch(line)) {
          offenders.add(entity.path);
          break;
        }
      }
    }
    expect(offenders, isEmpty, reason: 'use debugPrint, silenced in release');
  });

  test(
    'secure storage does not opt into deprecated EncryptedSharedPreferences',
    () {
      // flutter_secure_storage 10.x defaults encryptedSharedPreferences to
      // false (RSA OAEP + AES-GCM via Keystore) and migrates old data by
      // default. Jetpack Security's EncryptedSharedPreferences is deprecated
      // upstream, so NIARIM must never turn it back on.
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = entity.readAsStringSync();
        if (source.contains('encryptedSharedPreferences: true') ||
            source.contains('encryptedSharedPreferences:true')) {
          offenders.add(entity.path);
        }
      }
      expect(offenders, isEmpty);
    },
  );

  test('backup rules exclude every domain incl. sharedpref (tokens)', () {
    final backup = read('android/app/src/main/res/xml/backup_rules.xml');
    final extraction = read(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    );
    for (final domain in [
      'root',
      'file',
      'database',
      'sharedpref',
      'external',
    ]) {
      expect(
        backup,
        contains('<exclude domain="$domain" path="." />'),
        reason: 'fullBackupContent must exclude $domain',
      );
    }
    // Both cloud backup and device transfer must exclude credential stores.
    expect('<cloud-backup>'.allMatches(extraction), hasLength(1));
    expect('<device-transfer>'.allMatches(extraction), hasLength(1));
    expect(
      '<exclude domain="sharedpref" path="." />'.allMatches(extraction),
      hasLength(2),
    );
    expect(
      '<exclude domain="device_sharedpref" path="." />'.allMatches(extraction),
      hasLength(2),
    );
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:dataExtractionRules='));
    expect(manifest, contains('android:fullBackupContent='));
  });

  test('App Check is observe-only and fail-open', () {
    final service = read('lib/services/app_check_service.dart');
    expect(service, contains('AndroidPlayIntegrityProvider'));
    expect(service, contains('AndroidDebugProvider'));
    expect(service, contains('catch'));
    final client = read('lib/services/api/niarim_api_client.dart');
    expect(client, contains("headers['x-firebase-appcheck']"));
    // Attestation must never fail an API request.
    expect(client, contains('Fail open by design'));
  });

  test('release builds are obfuscated and symbols are not uploaded', () {
    for (final path in [
      '.github/workflows/build-apk.yml',
      '.github/workflows/final-release-gate.yml',
      '.github/workflows/windows-build-check.yml',
      '.github/workflows/build-msix.yml',
    ]) {
      final workflow = read(path);
      expect(workflow, contains('--obfuscate'), reason: path);
      expect(workflow, contains('--split-debug-info='), reason: path);
      expect(workflow, contains('RUNNER_TEMP'), reason: path);
    }
    final buildApk = read('.github/workflows/build-apk.yml');
    // R8 mapping/seeds would deobfuscate the release from a public repo.
    expect(buildApk, isNot(contains('mapping/release/mapping.txt')));
    expect(buildApk, isNot(contains('mapping/release/seeds.txt')));
  });
}
