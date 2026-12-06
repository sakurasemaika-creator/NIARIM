// ペン入力設定の筆圧カーブの点と試し書きの紙は、上下になぞっても画面を
// スクロールさせない（実際に使う大きさの画面で見つけた、2026-12-06）。
//
// 筆圧カーブのグラフはふつうのドラッグ（タッチスロップの2倍動くまで勝たない）、
// 試し書きの紙はListener（ジェスチャーの取り合いに入らない）だったので、
// どちらも縦のスクロール（スロップ1倍で勝つ）に取られた：点を上下に動かすと
// 画面がスクロールして点は動かず、紙に縦の線を描くと紙が指の下で動いた。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/settings/pen_settings_screen.dart';
import 'package:niarim/screens/settings/widgets/pressure_curve_graph.dart';
import 'package:niarim/screens/settings/widgets/pressure_curve_try_draw.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SettingsService> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    await tester.runAsync(settings.init);
    await tester.runAsync(
      () => settings.setPenPressureCurve(PenPressureCurve.custom),
    );
    await tester.runAsync(() async => settings.addCustomPressurePoint(.5, .5));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsService>.value(
        value: settings,
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PenSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return settings;
  }

  ScrollPosition pagePosition(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(PenSettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  /// A finger moving straight up in small steps, as on a phone.
  Future<void> dragUp(WidgetTester tester, Offset from, double by) async {
    final gesture = await tester.startGesture(from);
    for (var i = 1; i <= 12; i++) {
      await gesture.moveTo(from - Offset(0, by * i / 12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump();
  }

  testWidgets('dragging a curve point up moves the point, not the page', (
    tester,
  ) async {
    final settings = await open(tester);
    final graph = find.byType(PressureCurveGraph);
    // Bring the graph into the middle of the screen with room to scroll
    // both ways.
    pagePosition(tester).jumpTo(200);
    await tester.pump();
    final box = tester.getRect(graph);
    final scrollBefore = pagePosition(tester).pixels;
    expect(scrollBefore, greaterThan(0));
    final middle = settings.customPressurePoints[1];
    final point = Offset(
      box.left + middle.$1 * box.width,
      box.top + (1 - middle.$2) * box.height,
    );
    await dragUp(tester, point, 48);

    expect(
      pagePosition(tester).pixels,
      scrollBefore,
      reason: 'the page scrolled instead of the point moving',
    );
    expect(
      settings.customPressurePoints[1].$2,
      greaterThan(middle.$2 + .1),
      reason: 'the point did not follow the finger',
    );
  });

  testWidgets('dragging on the graph away from a point still scrolls', (
    tester,
  ) async {
    await open(tester);
    pagePosition(tester).jumpTo(200);
    await tester.pump();
    final box = tester.getRect(find.byType(PressureCurveGraph));
    final scrollBefore = pagePosition(tester).pixels;
    // The top-left corner of the graph: no point is there.
    await dragUp(tester, box.topLeft + const Offset(20, 20), 60);
    expect(pagePosition(tester).pixels, greaterThan(scrollBefore));
  });

  testWidgets('drawing up and down on the try pad does not scroll the page', (
    tester,
  ) async {
    await open(tester);
    final pad = find
        .descendant(
          of: find.byType(PressureCurveTryDraw),
          matching: find.byType(CustomPaint),
        )
        .last;
    await tester.ensureVisible(pad);
    await tester.pumpAndSettle();
    pagePosition(tester).jumpTo(pagePosition(tester).pixels - 120);
    await tester.pump();
    final box = tester.getRect(pad);
    final scrollBefore = pagePosition(tester).pixels;
    await dragUp(tester, box.bottomCenter - const Offset(0, 10), 90);
    expect(
      pagePosition(tester).pixels,
      scrollBefore,
      reason: 'a vertical stroke on the try pad scrolled the page',
    );
  });
}
