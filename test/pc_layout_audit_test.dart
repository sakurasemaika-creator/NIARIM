import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/help/help_screen.dart';
import 'package:niarim/screens/premium/premium_screen.dart';
import 'package:niarim/screens/project/new_project_screen.dart';
import 'package:niarim/screens/settings/performance_settings_screen.dart';
import 'package:niarim/screens/settings/settings_screen.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/pc_layout.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

/// PC幅のレイアウト（左常設ナビレール・2カラム・マスター・ディテール）の
/// 監査修正の回帰テスト。スマホ幅では従来どおりであることも確かめる。
void main() {
  useTemporaryProjectStorage();
  const locale = Locale('ja');
  final l10n = lookupAppLocalizations(locale);

  Future<void> pumpAt(
    WidgetTester tester,
    Size size,
    Widget home, {
    bool withProviders = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );
    if (!withProviders) {
      await tester.pumpWidget(app);
    } else {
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
              home: home,
            ),
          ),
        ),
      );
    }
    await tester.pumpAndSettle();
  }

  testWidgets('PC幅では左レールが出て、スマホ幅では出ない', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const PcRailShell(
            current: PcDestination.home,
            child: Scaffold(body: Text('home-body')),
          ),
        ),
        GoRoute(
          path: '/settings',
          builder: (_, _) => const Scaffold(body: Text('settings-body')),
        ),
      ],
    );
    addTearDown(router.dispose);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp.router(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pcNavRail')), findsOneWidget);
    // 本文はレールの右にある。
    expect(
      tester.getRect(find.text('home-body')).left,
      greaterThanOrEqualTo(72),
    );
    await tester.tap(find.byKey(const Key('pcNavRail-settings')));
    await tester.pumpAndSettle();
    expect(find.text('settings-body'), findsOneWidget);

    tester.view.physicalSize = const Size(390, 844);
    router.go('/');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pcNavRail')), findsNothing);
  });

  testWidgets('PcTwoColumnはPCで左右、スマホで上下に並ぶ', (tester) async {
    const child = PcTwoColumn(
      left: [Text('left-item')],
      right: [Text('right-item')],
    );
    await pumpAt(tester, const Size(1280, 800), const Scaffold(body: child));
    final left = tester.getRect(find.text('left-item'));
    final right = tester.getRect(find.text('right-item'));
    expect(right.left, greaterThan(left.right));
    expect(right.top, closeTo(left.top, 1));

    await pumpAt(tester, const Size(390, 844), const Scaffold(body: child));
    final leftSp = tester.getRect(find.text('left-item'));
    final rightSp = tester.getRect(find.text('right-item'));
    expect(rightSp.top, greaterThan(leftSp.bottom));
  });

  testWidgets('ヘルプはPCでマスター・ディテールになる', (tester) async {
    await pumpAt(tester, const Size(1280, 800), const HelpScreen());
    expect(find.byKey(const Key('helpDetailPane')), findsOneWidget);
    // 右側に最初の項目の説明全文が出る。
    // PCではマウス・ペン・キーボードの説明が先に来る形で出る。
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && (w.data?.contains('マウス') ?? false),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);

    await pumpAt(tester, const Size(390, 844), const HelpScreen());
    expect(find.byKey(const Key('helpDetailPane')), findsNothing);
    expect(find.byType(ExpansionTile), findsWidgets);
  });

  testWidgets('設定はPCで検索欄常設＋マスター・ディテールになる', (tester) async {
    await pumpAt(
      tester,
      const Size(1280, 800),
      const SettingsScreen(),
      withProviders: true,
    );
    expect(find.byKey(const Key('pcNavRail')), findsOneWidget);
    expect(find.byKey(const Key('settingsSearchInput')), findsOneWidget);
    // パフォーマンスを選ぶと画面遷移せず右側に子画面が出る。
    await tester.tap(find.text(l10n.settingsPerformanceTitle).first);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(PerformanceSettingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('プレミアムはPCで比較表が右カラムに出る', (tester) async {
    await pumpAt(
      tester,
      const Size(1280, 800),
      const PremiumScreen(),
      withProviders: true,
    );
    expect(find.byKey(const Key('pcNavRail')), findsOneWidget);
    final hero = tester.getRect(find.byKey(const Key('premiumSeePlansButton')));
    final vs = tester.getRect(find.text(l10n.premiumVsTitle).first);
    expect(vs.left, greaterThan(hero.left + 200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('新規プロジェクトはPCで2カラムになる', (tester) async {
    await pumpAt(
      tester,
      const Size(1280, 800),
      const NewProjectScreen(),
      withProviders: true,
    );
    expect(find.byKey(const Key('pcNavRail')), findsOneWidget);
    final name = tester.getRect(
      find.widgetWithText(TextField, l10n.newProjectDefaultName),
    );
    final duration = tester.getRect(
      find.byKey(const ValueKey('new-project-duration')),
    );
    expect(duration.left, greaterThan(name.left + 200));
    expect(tester.takeException(), isNull);
  });
}
