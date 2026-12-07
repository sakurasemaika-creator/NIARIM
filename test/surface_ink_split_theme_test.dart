import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/surface_ink_contrast.dart';

/// 本文とメニューの文字色が違う自作テーマで、どの画面の文字・印も、その下の
/// 面の文字色で描かれる（DISC193〜199）。
///
/// 用紙（パネルの背景色）の上は本文の文字色、メニューの背景色の面（カード・
/// シート・ダイアログ・入力欄・メニュー）の上はメニューの文字色。テーマは
/// 2つ：メニューが暗く用紙が明るい・その逆。どちらも、ほかの面の文字色で
/// 描くと面とほとんど同じ色になり読めない（|Lc|が一桁）。正しい色なら|Lc|は
/// 90前後。
///
/// 全部の画面（Routerのルート）をスマホ360px・PC1280pxで開き（スマホの
/// キャンバスはブラシとレイヤーの浮かぶパネルも開いて）、画面に見える全部の
/// 文字と印を、その下の面の色と比べる。選んだ行（選択色）の上と、キャンバスに
/// 浮かぶボタンは数えない（[surfaceInkProblems]）。
const _routes = [
  '/',
  '/home',
  '/shared',
  '/trash',
  '/community',
  '/new-project',
  '/project/:id',
  '/canvas/:id',
  '/timeline/:id',
  '/export/:id',
  '/settings',
  '/settings/gestures',
  '/settings/shortcuts',
  '/settings/performance',
  '/settings/pen',
  '/settings/bucket',
  '/settings/workspace',
  '/settings/transfer',
  '/settings/widget',
  '/settings/theme',
  '/settings/watermark',
  '/help',
  '/tips',
  '/premium',
  '/rewards',
  '/earn-coins',
  '/membership',
  '/creator-missions',
  '/autofill-presets',
  '/save-tree/:id',
  '/materials/:id',
  '/settings/fonts',
  '/settings/error-log',
  '/settings/license',
  '/settings/privacy-policy',
  '/storage',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');

  for (final (name, theme) in [
    ('dark menu, light paper', darkMenuTheme),
    ('light menu, dark paper', lightMenuTheme),
  ]) {
    testWidgets('$name: every screen draws each word in its surface\'s text '
        'colour', (tester) async {
      await _sweep(tester, theme, pathChannel);
    }, timeout: const Timeout(Duration(minutes: 20)));
  }
}

Future<void> _sweep(
  WidgetTester tester,
  AppThemePreset theme,
  MethodChannel pathChannel,
) async {
  SharedPreferences.setMockInitialValues({
    'first_launch': false,
    'language': 'ja',
    firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
  });
  final temp = Directory.systemTemp.createTempSync('niarim-surface-ink-');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    pathChannel,
    (_) async => temp.path,
  );
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      pathChannel,
      null,
    );
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 780);
  addTearDown(tester.view.reset);
  await loadAppFonts(tester);

  Future<void> settle([int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pump();
  }

  appRouter.go('/home');
  final providers = await tester.runAsync(buildAppProviders);
  await tester.pumpWidget(
    MultiProvider(providers: providers!, child: const NiarimApp()),
  );
  await settle();
  final context = tester.element(find.byType(Scaffold).first);
  context.read<ThemeService>().previewCurrent(theme);
  final projects = context.read<ProjectService>();
  final settings = context.read<SettingsService>();
  final project = (await tester.runAsync(
    () => projects.createProject(
      name: 'Surface',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 320,
      exportHeight: 180,
    ),
  ))!;
  await tester.runAsync(() => projects.createFolder('Folder'));

  final problems = <String>[];
  for (final pc in [false, true]) {
    await tester.runAsync(() => settings.setForcePcMode(pc));
    tester.view.physicalSize = pc
        ? const Size(1280, 800)
        : const Size(360, 780);
    for (final route in _routes) {
      appRouter.go(route.replaceAll(':id', project.id));
      await settle(8);
      for (final problem in surfaceInkProblems(
        tester,
        ignoreBackgrounds: {theme.selectionColor},
      )) {
        problems.add('${pc ? 'PC' : 'SP'} $route: $problem');
      }
      tester.takeException();
    }
  }
  // The phone canvas's floating panels (a card of the menu background).
  await tester.runAsync(() => settings.setForcePcMode(false));
  tester.view.physicalSize = const Size(360, 780);
  // The brush window opens with a long press on the pen.
  for (final (name, icon, panel, long) in [
    ('brushes', Icons.brush, PenSubToolPanel, true),
    ('layers', Icons.layers, LayerPanel, false),
  ]) {
    // A fresh canvas: the previous panel closed.
    appRouter.go('/home');
    await settle(4);
    appRouter.go('/canvas/${project.id}');
    await settle(8);
    final button = find.byIcon(icon);
    expect(button, findsWidgets, reason: name);
    // The phone's toolbar scrolls sideways.
    await tester.ensureVisible(button.first);
    await settle(2);
    if (long) {
      await tester.longPress(button.first);
    } else {
      await tester.tap(button.first);
    }
    await settle(6);
    expect(find.byType(panel), findsOneWidget, reason: name);
    for (final problem in surfaceInkProblems(
      tester,
      ignoreBackgrounds: {theme.selectionColor},
    )) {
      problems.add('SP canvas $name panel: $problem');
    }
    tester.takeException();
  }
  await tester.runAsync(() => settings.setForcePcMode(null));
  appRouter.go('/');
  await settle(2);
  expect(problems, isEmpty, reason: problems.join('\n'));
}
