import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/home_widget_service.dart';
import 'package:niarim/services/shortcut_widget_renderer.dart';

/// #750 の回帰テスト。テストの tearDown で一時ディレクトリごと消された
/// 後にホーム画面ウィジェットの画像を焼き直すと、以前は
/// `PathNotFoundException`（`home_widget_shortcut_*.png` を書けない）で
/// 落ちた。書き込み前に親ディレクトリを作り直すので、消された後でも
/// 書けることを見張る。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('一時ディレクトリを消した後でもウィジェット画像を焼き直せる', (tester) async {
    final tempDir = Directory.systemTemp.createTempSync(
      'niarim_widget_rewrite_',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    messenger.setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(pathChannel, null);
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    Future<String?> saveShortcut(String label) => tester.runAsync<String?>(
      () => saveShortcutWidgetImage(
        kind: HomeWidgetKind.create,
        icon: Icons.brush_outlined,
        label: label,
        colors: const [Color(0xFF112233), Color(0xFF445566)],
        foreground: const Color(0xFFFFFFFF),
      ),
    );

    final first = await saveShortcut('つくる');
    expect(first, isNotNull);
    expect(File(first!).existsSync(), isTrue);

    // ほかのテストの tearDown と同じく、一時ディレクトリごと消す。
    tempDir.deleteSync(recursive: true);

    final second = await saveShortcut('つくる2');
    expect(second, isNotNull);
    expect(File(second!).existsSync(), isTrue);

    // 作品のフレームの画像も同じ。
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 10, 10),
      ui.Paint()..color = const Color(0xFFFF0000),
    );
    final frame = await recorder.endRecording().toImage(10, 10);
    addTearDown(frame.dispose);
    final artwork = await tester.runAsync(
      () => saveArtworkWidgetImage(
        kind: HomeWidgetKind.artwork,
        frame: frame,
        caption: 'artwork',
        colors: const [Color(0xFF112233), Color(0xFF445566)],
        foreground: const Color(0xFFFFFFFF),
        shadow: const Color(0xFF000000),
      ),
    );
    expect(artwork, isNotNull);
    expect(File(artwork!).existsSync(), isTrue);
    expect(tester.takeException(), isNull);
  });
}
