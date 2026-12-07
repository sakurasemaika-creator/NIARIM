import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/settings/irodori_voice_setup_screen.dart';
import 'package:niarim/services/irodori_tts_service.dart';

const _irodori = MethodChannel('com.niarim.niarim/irodori_tts');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory storage;
  late File profile;
  var exportCalls = 0;
  final methodCalls = <String>[];

  setUp(() async {
    root = await Directory.systemTemp.createTemp('irodori-profile-export-');
    storage = Directory('${root.path}/niarim_tts')..createSync();
    exportCalls = 0;
    methodCalls.clear();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_irodori, (call) async {
          methodCalls.add(call.method);
          switch (call.method) {
            case 'runtimeInfo':
              return 'speech.cpp 0.12.0 / C API 0.12 / devices 1';
            case 'deviceMemoryInfo':
              return {
                'lowRam': false,
                'totalMemoryBytes': 8 * 1024 * 1024 * 1024,
                'availableMemoryBytes': 3 * 1024 * 1024 * 1024,
              };
            case 'getStorageDirectory':
              return storage.path;
            case 'exportVoiceProfile':
              exportCalls++;
              return {'bytes': await profile.length()};
            default:
              throw MissingPluginException(
                'Unexpected Irodori method: ${call.method}',
              );
          }
        });

    // Resolve the profile through the same service getter used by the screen,
    // so the fixture always matches the singleton's effective private path.
    profile = await IrodoriTtsService.instance.voiceProfileFile;
    await profile.parent.create(recursive: true);
    await profile.writeAsString('GGUF-owner-profile', flush: true);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_irodori, null);
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<void> openScreen(WidgetTester tester) async {
    // Prove the mocked native capability and the actual singleton's private
    // profile path both work before the widget starts its readiness probe.
    final capability = await tester.runAsync(
      () => IrodoriTtsService.instance.isRuntimeSupported(),
    );
    final storedProfileReady = await tester.runAsync(
      () => IrodoriTtsService.instance.hasStoredFixedVoiceProfile(),
    );
    expect(capability, isTrue);
    expect(storedProfileReady, isTrue);

    final callsBeforeScreen = methodCalls.length;
    await tester.pumpWidget(
      const MaterialApp(home: IrodoriVoiceSetupScreen()),
    );

    // Let the real event loop deliver the platform-channel and file-I/O
    // completions, then record which steps the screen actually requested.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    debugPrint(
      'Irodori screen method calls: ${methodCalls.skip(callsBeforeScreen).join(' -> ')}',
    );

    expect(
      methodCalls.skip(callsBeforeScreen),
      containsAll(<String>['runtimeInfo', 'deviceMemoryInfo', 'getStorageDirectory']),
    );
    expect(
      find.text('作成済み。タイムラインの読み上げで利用できます。'),
      findsOneWidget,
    );
    // The export control can be below the first viewport in this ListView.
    await tester.scrollUntilVisible(
      find.byKey(const Key('irodoriProfileExportButton')),
      240,
      scrollable: find.byType(Scrollable),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('irodoriProfileExportButton')), findsOneWidget);
  }

  testWidgets('cancelling the public-distribution warning does not export', (
    tester,
  ) async {
    await openScreen(tester);

    await tester.tap(find.byKey(const Key('irodoriProfileExportButton')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('irodoriProfileExportWarningDialog')),
      findsOneWidget,
    );
    expect(find.textContaining('公開版APK/AAB'), findsOneWidget);
    expect(find.textContaining('すべての利用者'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('irodoriProfileExportCancelButton')),
    );
    await tester.pumpAndSettle();

    expect(exportCalls, 0);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('profile export starts only after explicit confirmation', (
    tester,
  ) async {
    await openScreen(tester);

    await tester.tap(find.byKey(const Key('irodoriProfileExportButton')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('irodoriProfileExportConfirmButton')),
    );
    await tester.pumpAndSettle();

    expect(exportCalls, 1);
    expect(
      find.textContaining('音声プロファイルを書き出しました'),
      findsOneWidget,
    );
  });
}
