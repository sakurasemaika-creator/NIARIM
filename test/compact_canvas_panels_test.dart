// キャンバスまわりの窓をコンパクトにする（2026-12-07）：
// ・カラーサークルは 236px から 200px に小さくする。
// ・ブラシ・スタンプ・トーンの一覧の行は、線の見本 38px→30px・名前の下の
//   余白 6px→4px・行の上下の余白 2px→1px で詰める（1行 96px→84px）。
// ・ブラシ・スタンプ・トーンの一覧パネルは既定の高さ 460px→420px
//   （外枠込み 468px→428px）。
// タップできる範囲が小さくなりすぎないよう、行の操作（お気に入り・
// メニュー・並べ替え）はそのままにする。
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/stamp.dart';
import 'package:niarim/screens/canvas/widgets/brush_panel.dart';
import 'package:niarim/screens/canvas/widgets/color_picker_panel.dart';
import 'package:niarim/screens/canvas/widgets/hsv_color_wheel.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/preset_stroke_row.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

void main() {
  useTemporaryProjectStorage();

  testWidgets('カラーピッカーの円は 200px（以前は 236px）', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    var colour = const Color(0xFF3366CC);
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => ColorPickerPanel(
                currentColor: colour,
                onColorChanged: (c) => setState(() => colour = c),
                onClose: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final ring = tester.getRect(
      find.byKey(const ValueKey('color-picker-hue-ring')),
    );
    expect(ring.width, 200, reason: 'カラーサークルは 200px まで小さくする');
    expect(tester.takeException(), isNull);
  });

  testWidgets('200px の円でも隅の操作が色相リングと重ならない', (tester) async {
    final theme = ThemeService();
    addTearDown(theme.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeService>.value(
        value: theme,
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: HsvColorWheel(
                size: 200,
                controlsWidth: 264,
                hue: 0,
                saturation: 0.6,
                value: 0.8,
                onHueChanged: (_) {},
                onSvChanged: (_, _) {},
                onEyedropperTap: () {},
                onToggleTransparent: () {},
                onSliderModeChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    final ring = tester.getRect(
      find.byKey(const ValueKey('color-picker-hue-ring')),
    );
    final radius = ring.width / 2;
    final center = ring.center;
    for (final name in [
      'color-picker-transparent-toggle',
      'color-picker-eyedropper',
      'color-slider-mode-hsv',
      'color-slider-mode-rgb',
    ]) {
      final key = find.byKey(ValueKey(name));
      expect(key, findsOneWidget, reason: name);
      expect(key.hitTestable(), findsOneWidget, reason: name);
      final rect = tester.getRect(key);
      final nearest = Offset(
        math.max(rect.left, math.min(center.dx, rect.right)),
        math.max(rect.top, math.min(center.dy, rect.bottom)),
      );
      expect(
        (nearest - center).distance,
        greaterThanOrEqualTo(radius - 0.5),
        reason: '$name がリングと重なった',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('ブラシ一覧の1行はスマホ2行構成で 92px 以下', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: ThemeService().themeDataFor(const Locale('ja')),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 280,
              child: PresetStrokeRow(
                name: 'ペン',
                color: Colors.black,
                selected: false,
                onTap: () {},
                stamp: const Stamp(id: 's', name: 'ペン'),
                favoriteAction: const SizedBox(width: 48, height: 48),
                deleteAction: const SizedBox(width: 48, height: 48),
                menuAction: const SizedBox(width: 48, height: 48),
                dragAction: const SizedBox(width: 48, height: 48),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final row = tester.getRect(find.byType(PresetStrokeRow));
    // スマホは2行：名前＋操作44px／見本＋操作44px＋上下余白4px。
    expect(row.height, lessThanOrEqualTo(92));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ブラシ一覧パネルの既定の高さは 428px（以前は 468px）', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: BrushPanel(onClose: _noop)),
        ),
      ),
    );
    await tester.pump();
    final panel = tester.getRect(find.byType(BrushPanel));
    // PanelSurface の高さ 420px＋浮かぶカードの外枠 4px×2。
    // 以前は 468px（460px＋同じ外枠）。
    expect(panel.height, 428, reason: '一覧パネルは 428px まで低くする');
    expect(tester.takeException(), isNull);
  });
}

void _noop() {}
