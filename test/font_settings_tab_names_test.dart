// フォント管理のタブは、名前の幅の和が欄に入るなら名前で出す。空の一覧の
// 案内が挙げるタブへは、案内の下のボタンで移れる（実際に使う大きさの画面で
// 見つけた、2026-12-06）。
//
// タブを同じ幅に分けていたので、390pxのスマホでも「ダウンロード済み」が
// 3分の1の欄に入らず、どのタブもアイコンだけになった。空の一覧は
// 「「探してDL」または「読み込み」タブから追加できます」と名前で案内するのに、
// どのアイコンがどのタブか分からなかった。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/settings/font_settings_screen.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/project_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();
  var fontsLoaded = false;

  tearDown(() {
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.views.first
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
    binding.platformDispatcher.clearTextScaleFactorTestValue();
  });

  Future<void> open(WidgetTester tester, Locale locale, double width) async {
    if (!fontsLoaded) {
      await loadAppFonts(tester);
      fontsLoaded = true;
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            theme: context.watch<ThemeService>().themeDataFor(locale),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const FontSettingsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inTabBar(Finder finder) =>
      find.descendant(of: find.byType(TabBar), matching: finder);

  for (final width in [360.0, 390.0]) {
    testWidgets('the tabs show their names on a ${width.toInt()}px phone', (
      tester,
    ) async {
      const locale = Locale('ja');
      await open(tester, locale, width);
      final l10n = lookupAppLocalizations(locale);
      for (final name in [
        l10n.fontSettingsTabDownloaded,
        l10n.fontSettingsTabSearch,
        l10n.fontSettingsTabImport,
      ]) {
        expect(inTabBar(find.text(name)), findsOneWidget, reason: name);
        final rect = tester.getRect(inTabBar(find.text(name)));
        expect(rect.left, greaterThanOrEqualTo(0), reason: name);
        expect(rect.right, lessThanOrEqualTo(width), reason: name);
      }
      expect(inTabBar(find.byType(Icon)), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the empty list leads to the tabs its hint names', (
    tester,
  ) async {
    const locale = Locale('ja');
    await open(tester, locale, 390);
    final controller = DefaultTabController.of(
      tester.element(find.byType(TabBar)),
    );
    expect(controller.index, 0);
    await tester.tap(find.byKey(const ValueKey('fontEmptyGoSearch')));
    await tester.pumpAndSettle();
    expect(controller.index, 1);

    controller.animateTo(0);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('fontEmptyGoImport')));
    await tester.pumpAndSettle();
    expect(controller.index, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('names that do not fit side by side still fall back to icons', (
    tester,
  ) async {
    const locale = Locale('fr');
    await open(tester, locale, 320);
    final l10n = lookupAppLocalizations(locale);
    expect(
      inTabBar(find.text(l10n.fontSettingsTabSearch)),
      findsNothing,
      reason: 'the French names are wider than a 320px phone',
    );
    expect(inTabBar(find.byType(Icon)), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
