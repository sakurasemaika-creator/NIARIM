import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_icon_button.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'canvas toolbar keeps its hit targets at every icon size and orientation',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(640, 1000);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final settings = SettingsService();
      await settings.init();
      addTearDown(settings.dispose);
      final themes = ThemeService();
      await themes.init();
      addTearDown(themes.dispose);
      // バケツの印はトーンで塗る間トーンの印になる（ToneServiceを見る）。
      final tones = ToneService();
      addTearDown(tones.dispose);

      // The phone keeps 44px touch targets. The PC rail is 32px wide
      // with a 24–26px pitch (38px/26–30px before) so more tools
      // remain visible at once; the glyphs shrink to 15px at the
      // default size level while the hit area stays 32×24px or more.
      expect(ToolbarWidget.verticalRailWidth, 32);
      expect(ToolbarWidget.verticalItemExtentMax, 26);
      expect(ToolbarWidget.verticalItemExtentMin, 24);
      expect(ToolbarWidget.verticalIconFactor, 0.75);
      for (final (vertical, barHeight, minWidth, minHeight) in [
        (false, 120.0, 44.0, 44.0),
        (true, 900.0, 32.0, 26.0),
        (true, 380.0, 32.0, 24.0),
      ]) {
        for (var level = 1; level <= 5; level++) {
          await settings.setToolbarSizeLevel(level);
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider<SettingsService>.value(value: settings),
                ChangeNotifierProvider<ThemeService>.value(value: themes),
                ChangeNotifierProvider<ToneService>.value(value: tones),
              ],
              child: MaterialApp(
                locale: const Locale('ja'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                theme: themes.themeDataFor(const Locale('ja')),
                home: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: vertical ? 120 : 640,
                      height: barHeight,
                      child: ToolbarWidget(
                        currentTool: DrawingTool.pen,
                        currentColor: Colors.black,
                        onToolSelected: (_) {},
                        onColorTap: () {},
                        onLayerTap: () {},
                        onPenLongPress: () {},
                        onFingerLongPress: () {},
                        onTextTap: () {},
                        onShapeTap: () {},
                        onQuickToolTap: () {},
                        onQuickToolLongPress: () {},
                        onSaveTap: () {},
                        onLassoFillSelected: () {},
                        onRulerTap: () {},
                        vertical: vertical,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final scope =
              '${vertical ? 'vertical' : 'horizontal'} toolbar $barHeight, '
              'level $level';
          final buttons = find.descendant(
            of: find.byType(ToolbarWidget),
            matching: find.byType(CanvasIconButton),
          );
          expect(buttons, findsWidgets, reason: scope);
          for (final button in buttons.evaluate()) {
            final ink = find
                .descendant(
                  of: find.byWidget(button.widget),
                  matching: find.byType(InkResponse),
                )
                .first;
            final size = tester.getSize(ink);
            expect(
              size.width,
              greaterThanOrEqualTo(minWidth),
              reason: '$scope: $size',
            );
            expect(
              size.height,
              greaterThanOrEqualTo(minHeight),
              reason: '$scope: $size',
            );
          }

          final swatch = find.byKey(const ValueKey('canvasColorSwatch'));
          expect(
            tester.getSize(swatch).width,
            greaterThanOrEqualTo(minWidth),
            reason: scope,
          );
          expect(
            tester.getSize(swatch).height,
            greaterThanOrEqualTo(minHeight),
            reason: scope,
          );
          expect(tester.takeException(), isNull, reason: scope);
        }
      }
    },
  );
}
