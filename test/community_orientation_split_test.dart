// 作品広場は横画面と縦画面に分かれていて、タブのすぐ下の切り替えで1回押して
// 移る（所有者の判断、2026-12-01「横画面のみと縦画面のみを完全に分けちゃう」
// 「切り替えられることに気が付かないと…それはちゃんとわかりやすくして」）。
// どの一覧も出しているのは一方の側の作品だけ、切り替えは起動し直しても残り、
// 一覧の終わり・空の一覧にはもう一方の側へ移るボタンを出す。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/community_orientation.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/services/community_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    appRouter.go('/');
  });

  Future<CommunityService> openPlaza(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byIcon(Icons.movie_filter_outlined));
    await tester.pumpAndSettle();
    return tester
        .element(find.byKey(const Key('communityOrientationSwitch')))
        .read<CommunityService>();
  }

  List<CommunityWork> shownWorks(WidgetTester tester) => tester
      .widgetList<CommunityWorkCard>(find.byType(CommunityWorkCard))
      .map((card) => card.work)
      .toList();

  testWidgets('each side lists only its own works; the choice is kept', (
    tester,
  ) async {
    final service = await openPlaza(tester);
    // 初めは横画面の側。
    expect(service.plazaOrientation, CommunityOrientation.landscape);
    var shown = shownWorks(tester);
    expect(shown, isNotEmpty);
    expect(shown.every((w) => !w.isShort), isTrue);

    await tester.tap(find.byKey(const Key('communityOrientation-portrait')));
    await tester.pumpAndSettle();
    expect(service.plazaOrientation, CommunityOrientation.portrait);
    shown = shownWorks(tester);
    expect(shown, isNotEmpty);
    expect(shown.every((w) => w.isShort), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('community.plazaOrientation.v1'), 'portrait');

    // ほかのタブも同じ側。
    await tester.tap(find.byKey(const Key('communityTab1')));
    await tester.pumpAndSettle();
    expect(shownWorks(tester).every((w) => w.isShort), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the switch sits on the paper colour, not the top bar colour', (
    tester,
  ) async {
    await openPlaza(tester);
    final theme = Theme.of(
      tester.element(find.byKey(const Key('communityOrientationSwitch'))),
    );
    // 既定のテーマでは上部バー（メニューの背景色）と用紙の色が違う。
    expect(
      theme.appBarTheme.backgroundColor,
      isNot(theme.scaffoldBackgroundColor),
    );
    final band = tester.widget<ColoredBox>(
      find.byKey(const Key('communityOrientationBand')),
    );
    expect(band.color, theme.scaffoldBackgroundColor.withAlpha(255));
    expect(
      find.descendant(
        of: find.byKey(const Key('communityOrientationBand')),
        matching: find.byKey(const Key('communityOrientationSwitch')),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the end of a side offers the other side', (tester) async {
    await openPlaza(tester);
    final other = find.byKey(const Key('communityShowOtherOrientation'));
    await tester.scrollUntilVisible(
      other,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(other);
    await tester.pumpAndSettle();
    final service = tester
        .element(find.byKey(const Key('communityOrientationSwitch')))
        .read<CommunityService>();
    expect(service.plazaOrientation, CommunityOrientation.portrait);
    expect(shownWorks(tester).every((w) => w.isShort), isTrue);
    expect(tester.takeException(), isNull);
  });

  test('the saved side is restored, but an earlier choice wins', () async {
    SharedPreferences.setMockInitialValues({
      'community.plazaOrientation.v1': 'portrait',
    });
    final restored = CommunityService();
    await restored.contentFiltersReady;
    expect(restored.plazaOrientation, CommunityOrientation.portrait);
    restored.dispose();

    SharedPreferences.setMockInitialValues({
      'community.plazaOrientation.v1': 'portrait',
    });
    final chosen = CommunityService();
    await chosen.setPlazaOrientation(CommunityOrientation.landscape);
    await chosen.contentFiltersReady;
    expect(chosen.plazaOrientation, CommunityOrientation.landscape);
    chosen.dispose();

    SharedPreferences.setMockInitialValues({
      'community.plazaOrientation.v1': 42,
    });
    final unreadable = CommunityService();
    await unreadable.contentFiltersReady;
    expect(unreadable.plazaOrientation, CommunityOrientation.landscape);
    unreadable.dispose();
  });
}
