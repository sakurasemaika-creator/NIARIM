// アプリ内全てのトースト（SnackBar）は、「YouTubeでみる」ボタン
// （FilledButton）と同じカラーリング：下地はテーマの差し色
// （colorScheme.primary）、文・操作ボタン・閉じるボタンはボタンの文字色
// （colorScheme.onPrimary）。固定のピンクは直書きしない（所有者の指定、
// 2026-12-14）。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/app_toast_messenger.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every built-in and custom theme colours toasts like the '
      'YouTube button', () async {
    SharedPreferences.setMockInitialValues({});
    final service = ThemeService();
    addTearDown(service.dispose);
    await service.init();
    final customBlue = AppThemePreset.defaultLight.copyWith(
      id: 'custom_blue',
      accentColor: const Color(0xFF2E9CF5),
      buttonTextColor: const Color(0xFF102030),
    );
    final translucent = AppThemePreset.defaultDark.copyWith(
      id: 'translucent_accent',
      accentColor: const Color(0x6600AAFF),
    );
    for (final preset in [...service.presets, customBlue, translucent]) {
      service.previewCurrent(preset);
      final theme = service.themeData;
      final snackBar = theme.snackBarTheme;
      expect(
        snackBar.backgroundColor,
        theme.colorScheme.primary,
        reason: '${preset.id}: toast background = FilledButton background',
      );
      expect(snackBar.backgroundColor!.a, 1.0, reason: preset.id);
      expect(
        snackBar.contentTextStyle?.color,
        theme.colorScheme.onPrimary,
        reason: '${preset.id}: toast text = FilledButton text',
      );
      expect(snackBar.actionTextColor, theme.colorScheme.onPrimary);
      expect(snackBar.closeIconColor, theme.colorScheme.onPrimary);
    }
  });

  // ライト・ダーク・カスタム（ブルー）で、通常のトースト、操作ボタン付き、
  // 閉じるボタン付きを実際に順に出し、「YouTubeでみる」ボタンと並べて撮る。
  // フェードインの中間フレームも撮る。
  for (final (name, preset) in [
    ('light', AppThemePreset.defaultLight),
    ('dark', AppThemePreset.defaultDark),
    (
      'custom-blue',
      AppThemePreset.defaultLight.copyWith(
        id: 'custom_blue',
        accentColor: const Color(0xFF2E9CF5),
        buttonTextColor: const Color(0xFFFFFFFF),
        selectionColor: const Color(0xFF2E9CF5),
      ),
    ),
  ]) {
    testWidgets('toasts match the YouTube button on screen ($name)', (
      tester,
    ) async {
      await loadAppFonts(tester);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final service = ThemeService();
      addTearDown(service.dispose);
      await tester.runAsync(service.init);
      service.previewCurrent(preset);
      final theme = service.themeData;
      final boundary = GlobalKey();
      final messengerKey = GlobalKey<AppToastMessengerState>();

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            theme: theme,
            builder: (context, child) =>
                AppToastMessenger(key: messengerKey, child: child!),
            home: Scaffold(
              body: Center(
                child: FilledButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.smart_display_outlined),
                  label: const Text('YouTubeでみる'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final captureDir = Directory('build/toast-color-captures')
        ..createSync(recursive: true);
      Future<void> capture(String suffix) async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final bytes = await tester.runAsync(() async {
          final image = await render.toImage(pixelRatio: 1);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          return data!.buffer.asUint8List();
        });
        await tester.runAsync(
          () => File(
            '${captureDir.path}/toast_${name}_$suffix.png',
          ).writeAsBytes(bytes!),
        );
      }

      void expectToastColours(String what) {
        final material = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(SnackBar),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(
          material.color,
          theme.colorScheme.primary,
          reason: '$what: background',
        );
        final text = tester.widget<Text>(
          find
              .descendant(
                of: find.byType(SnackBar),
                matching: find.bySubtype<Text>(),
              )
              .first,
        );
        expect(
          text.style?.color ?? theme.snackBarTheme.contentTextStyle?.color,
          theme.colorScheme.onPrimary,
          reason: '$what: text',
        );
      }

      final messenger = messengerKey.currentState!;

      // 通常のトースト（ブックマーク完了など）。フェードイン途中も撮る。
      messenger.showSnackBar(const SnackBar(content: Text('この作品をブックマークしました')));
      await tester.pump(const Duration(milliseconds: 150));
      await capture('fade_in');
      await tester.pump(const Duration(milliseconds: 300));
      expectToastColours('plain toast');
      await capture('plain');

      // 操作ボタン付き（「元に戻す」など）。入れ替えのフェードも通る。
      messenger.showSnackBar(
        SnackBar(
          content: const Text('ゴミ箱へ移しました'),
          action: SnackBarAction(label: '元に戻す', onPressed: () {}),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expectToastColours('toast with action');
      final actionContext = tester.element(find.text('元に戻す'));
      expect(
        DefaultTextStyle.of(actionContext).style.color,
        theme.colorScheme.onPrimary,
        reason: 'action text',
      );
      await capture('action');

      // 閉じるボタン付き。
      messenger.showSnackBar(
        const SnackBar(content: Text('保存しました'), showCloseIcon: true),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expectToastColours('toast with close icon');
      final closeFinder = find.descendant(
        of: find.byType(SnackBar),
        matching: find.byType(Icon),
      );
      expect(closeFinder, findsWidgets);
      final closeContext = tester.element(closeFinder.first);
      final closeIcon = tester.widget<Icon>(closeFinder.first);
      expect(
        closeIcon.color ?? IconTheme.of(closeContext).color,
        theme.colorScheme.onPrimary,
        reason: 'close icon',
      );
      await capture('close');

      // フェードアウト途中。
      messenger.hideCurrentSnackBar();
      await tester.pump(const Duration(milliseconds: 200));
      await capture('fade_out');
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
