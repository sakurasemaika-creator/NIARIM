// Windows版UI監査（ホーム＋作品広場、2026-12-21）の修正の回帰テスト。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/screens/rewards/login_bonus_sign_in_banner.dart';
import 'package:niarim/services/ad_placement_policy.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/widgets/ad_banner_mock_widget.dart';
import 'package:niarim/widgets/collection_tile_layout.dart';
import 'package:niarim/widgets/pc_layout.dart';
import 'package:provider/provider.dart';

void main() {
  test('左レールを持つ画面のルート判定', () {
    for (final path in [
      '/home',
      '/community',
      '/help',
      '/tips',
      '/premium',
      '/new-project',
      '/settings',
      '/rewards',
      '/project/abc',
    ]) {
      expect(isPcRailRoute(path), isTrue, reason: path);
    }
    for (final path in [
      '/canvas/abc',
      '/timeline/abc',
      '/community/work/abc',
      '/settings/license',
      '/',
      null,
    ]) {
      expect(isPcRailRoute(path), isFalse, reason: '$path');
    }
  });

  test('PC幅のタイル列数は大5・中7・小10（窓1280px相当）', () {
    // 一覧の幅は窓1280 − レール92 − 区切り1 − 左右余白16。
    const listWidth = 1280 - 92 - 1 - 16.0;
    expect(
      collectionTileColumnCount(CollectionViewSize.large.tileExtent, listWidth),
      5,
    );
    expect(
      collectionTileColumnCount(
        CollectionViewSize.medium.tileExtent,
        listWidth,
      ),
      7,
    );
    expect(
      collectionTileColumnCount(CollectionViewSize.small.tileExtent, listWidth),
      10,
    );
  });

  testWidgets('横長カードはPC幅で2カラム、狭い幅で1カラム', (tester) async {
    Future<List<Offset>> positions(double width) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: communityCardRows([
                for (var i = 0; i < 3; i++)
                  SizedBox(
                    key: ValueKey('card$i'),
                    height: 100,
                    child: ColoredBox(color: Colors.grey.shade300),
                  ),
              ]),
            ),
          ),
        ),
      );
      return [
        for (var i = 0; i < 3; i++)
          tester.getTopLeft(find.byKey(ValueKey('card$i'))),
      ];
    }

    final wide = await positions(1280);
    expect(wide[1].dx, greaterThan(wide[0].dx));
    expect(wide[1].dy, wide[0].dy);
    expect(wide[2].dy, greaterThan(wide[0].dy));

    final narrow = await positions(800);
    expect(narrow[1].dx, narrow[0].dx);
    expect(narrow[1].dy, greaterThan(narrow[0].dy));
  });

  testWidgets('ログイン案内は閉じると消える', (tester) async {
    LoginBonusSignInBanner.dismissed.value = false;
    addTearDown(() => LoginBonusSignInBanner.dismissed.value = false);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: LoginBonusSignInBanner()),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('loginBonusSignInBanner')), findsOneWidget);
    await tester.tap(find.byKey(const Key('loginBonusSignInBannerClose')));
    await tester.pump();
    expect(find.byKey(const Key('loginBonusSignInBanner')), findsNothing);
  });

  testWidgets('Android版PC幅でもバナーはレール右の本文側枠に入る', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    Future<void> pump({required bool allow}) => tester.pumpWidget(
      ChangeNotifierProvider<PremiumService>(
        create: (_) => PremiumService(),
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AdPersistentRootFrame(
            route: '/home',
            allowBanner: allow,
            child: const PcRailShell(
              current: PcDestination.home,
              child: Scaffold(body: Text('page')),
            ),
          ),
        ),
      ),
    );
    await pump(allow: true);
    await tester.pump();
    final slot = find.byKey(const Key('persistent-horizontal-ad-mock'));
    expect(slot, findsOneWidget);
    // レール（92px＋区切り1px）の右から始まり、レールは画面最上部から。
    expect(tester.getRect(slot).left, greaterThanOrEqualTo(93));
    expect(tester.getRect(find.byType(PcNavRail)).top, 0);
    // 空画面などでルート側が不可としたら枠も出ない（AdMobの空画面禁止）。
    await pump(allow: false);
    await tester.pump();
    expect(slot, findsNothing);
  });

  test('検索未実行の案内文が7言語そろっている', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = lookupAppLocalizations(locale);
      expect(l10n.communitySearchPendingHint, isNotEmpty, reason: '$locale');
    }
  });
}
