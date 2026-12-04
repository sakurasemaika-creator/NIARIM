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

      // スマホの横のツールバーは高さ44px（キャンバスを広く取るため、所有者の
      // 依頼、2026-12-04「各要素は全て距離を縮めて」）。PCの縦のツールバーは、全部のボタンが
      // 窓の高さに入るよう間隔を44pxから36pxまで詰める（PCは液タブ・大きな
      // モニターで使うので小さくてよい、所有者の判断）。高い窓では44、低い
      // 窓では36。
      for (final (vertical, barHeight, minSide) in [
        (false, 120.0, 44.0),
        (true, 900.0, 44.0),
        (true, 420.0, 36.0),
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
                        onBrushTap: () {},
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
              greaterThanOrEqualTo(minSide),
              reason: '$scope: $size',
            );
            expect(
              size.height,
              greaterThanOrEqualTo(minSide),
              reason: '$scope: $size',
            );
          }

          final swatch = find.byKey(const ValueKey('canvasColorSwatch'));
          expect(
            tester.getSize(swatch).width,
            greaterThanOrEqualTo(minSide),
            reason: scope,
          );
          expect(
            tester.getSize(swatch).height,
            greaterThanOrEqualTo(minSide),
            reason: scope,
          );
          expect(tester.takeException(), isNull, reason: scope);
        }
      }
    },
  );
}
