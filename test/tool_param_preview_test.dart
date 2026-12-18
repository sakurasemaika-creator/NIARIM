import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/brush_size_slider.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpToolbar(
    WidgetTester tester, {
    required bool selectionLayerActive,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    await settings.init();
    addTearDown(settings.dispose);
    final themes = ThemeService();
    await themes.init();
    addTearDown(themes.dispose);
    final tones = ToneService();
    addTearDown(tones.dispose);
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
            body: SizedBox(
              width: 900,
              height: 120,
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
                selectionLayerActive: selectionLayerActive,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('selection layer hides tools that cannot draw the selection', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpToolbar(tester, selectionLayerActive: false);
    expect(find.byIcon(Icons.text_fields), findsOneWidget);
    expect(find.byIcon(Icons.category), findsOneWidget);
    expect(find.byIcon(Icons.pan_tool_alt), findsOneWidget);

    await pumpToolbar(tester, selectionLayerActive: true);
    // 指・テキスト・図形は消え、ペン・バケツ・選択は残る。
    expect(find.byIcon(Icons.text_fields), findsNothing);
    expect(find.byIcon(Icons.category), findsNothing);
    expect(find.byIcon(Icons.pan_tool_alt), findsNothing);
    expect(find.byIcon(Icons.brush), findsOneWidget);
    expect(find.byIcon(Icons.format_color_fill), findsOneWidget);
  });

  testWidgets('brush size slider reports adjusting while dragged', (
    tester,
  ) async {
    final adjusting = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BrushSizeSlider(
            brushSize: 20,
            opacity: 80,
            initiallyExpanded: true,
            onSizeChanged: (_) {},
            onOpacityChanged: (_) {},
            onAdjustingChanged: adjusting.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final slider = find.byKey(const Key('brushSizeSliderSize'));
    expect(slider, findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(slider));
    await tester.pump();
    expect(adjusting, [true]);
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    expect(adjusting, [true]);
    await gesture.up();
    await tester.pump();
    expect(adjusting, [true, false]);
  });
}
