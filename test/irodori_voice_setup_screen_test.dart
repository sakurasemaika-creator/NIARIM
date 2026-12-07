import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/settings/irodori_voice_setup_screen.dart';

const _irodori = MethodChannel('com.niarim.niarim/irodori_tts');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory storage;
  late File profile;
  var exportCalls = 0;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('irodori-profile-export-');
    storage = Directory('${root.path}/niarim_tts')..createSync();
    profile = File('${storage.path}/niarim_fixed_voice.voice.gguf');
    await profile.writeAsString('GGUF-owner-profile', flush: true);
    exportCalls = 0;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_irodori, (call) async {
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
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_irodori, null);
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<void> openScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: IrodoriVoiceSetupScreen()),
    );
    await tester.pumpAndSettle();
    // initState starts native capability and filesystem checks asynchronously;
    // pump frames until the private profile probe has updated the UI.
    for (var attempt = 0;
        attempt < 30 &&
            find.text('作成済み。タイムラインの読み上げで利用できます。')
                .evaluate()
                .isEmpty;
        attempt++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      find.text('作成済み。タイムラインの読み上げで利用できます。'),
      findsOneWidget,
    );
    // The export control can be below the first viewport in this ListView.
    // Scroll it into the built viewport before looking it up or tapping it.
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
