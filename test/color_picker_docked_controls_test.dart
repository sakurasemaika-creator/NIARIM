import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/canvas_dock_panel.dart';
import 'package:niarim/screens/canvas/widgets/color_picker_panel.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';
import 'package:niarim/widgets/pc_density.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

void main() {
  useTemporaryProjectStorage();

  testWidgets('PC colour window uses compact pointer controls', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;

    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: DockedPanelScope(
                child: SizedBox(
                  width: 280,
                  height: 760,
                  child: ColorPickerPanel(
                    currentColor: Colors.red,
                    onColorChanged: (_) {},
                    onClose: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // PC密度（2026-12-17）：サークルは120px（176→144→120px）。窓を
    // 広げても伸びない。窓の既定の高さは244px（環の下に履歴とパレット1行が見える）（保存済みの高さは
    // 変えない）。タブ切り替えは文字なしアイコンだけで、サークルの
    // 左上（右上のスポイトと対になる位置）にある。
    expect(
      SettingsService.defaultDesktopDockHeight(CanvasDockPanel.colorPicker),
      244,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('color-picker-hue-ring'))),
      const Size(120, 120),
    );
    final toggle = find.byKey(const ValueKey('color-picker-tab-toggle'));
    expect(tester.getSize(toggle), const Size(24, 24));
    expect(
      find.descendant(of: toggle, matching: find.bySubtype<Text>()),
      findsNothing,
    );
    expect(
      tester.getTopLeft(toggle).dx,
      lessThan(
        tester
            .getCenter(find.byKey(const ValueKey('color-picker-hue-ring')))
            .dx,
      ),
    );

    // PCドックはタブ切り替え（2026-12-16）：最初はカラーサークル側で、
    // カラーコード（コピー・貼り付け）はスライダー側にだけある。
    // 色履歴とカラーパレットは両タブの下に共通で出る。
    expect(find.byIcon(Icons.copy), findsNothing);
    expect(find.text('最近使った色'), findsOneWidget);
    await tester.ensureVisible(find.text('パレット'));
    expect(find.text('パレット'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('color-picker-tab-toggle')),
    );
    await tester.tap(find.byKey(const ValueKey('color-picker-tab-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('color-picker-hue-ring')), findsNothing);
    expect(find.byIcon(Icons.copy), findsOneWidget);
    await tester.ensureVisible(find.text('最近使った色'));
    expect(find.text('最近使った色'), findsOneWidget);
    await tester.ensureVisible(find.text('パレット'));
    expect(find.text('パレット'), findsOneWidget);

    for (final icon in [
      Icons.copy,
      Icons.paste,
      Icons.add,
      Icons.download_outlined,
      Icons.more_horiz,
    ]) {
      final button = find.ancestor(
        of: find.byIcon(icon),
        matching: find.byType(IconButton),
      );
      expect(button, findsOneWidget, reason: icon.toString());
      await tester.ensureVisible(button);
      expect(
        tester.getSize(button),
        Size(PcDensity.controlExtent, PcDensity.controlExtent),
        reason: 'PC colour palette control $icon',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('floating colour window keeps phone-sized controls', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;

    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ColorPickerPanel(
                currentColor: Colors.red,
                onColorChanged: (_) {},
                onClose: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The floating phone panel retains the established 200px hue ring.
    expect(
      tester.getSize(find.byKey(const ValueKey('color-picker-hue-ring'))),
      const Size(200, 200),
    );

    final copy = find.ancestor(
      of: find.byIcon(Icons.copy),
      matching: find.byType(IconButton),
    );
    expect(copy, findsOneWidget);
    await tester.ensureVisible(copy);
    expect(tester.getSize(copy), const Size(48, 48));
    expect(tester.takeException(), isNull);
  });
}
