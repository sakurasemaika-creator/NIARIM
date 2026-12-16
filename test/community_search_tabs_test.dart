import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/widgets/collection_action_controls.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/widgets/spaced_segmented_button.dart';

void main() {
  Widget app({String? initialTag, Locale locale = const Locale('ja')}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CommunityService()),
        ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
        ChangeNotifierProvider(create: (_) => SettingsService()),
        ChangeNotifierProvider(create: (_) => GoogleAuthService()),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CommunityScreen(initialTagFilter: initialTag),
      ),
    );
  }

  Future<void> selectSearch(WidgetTester tester) async {
    tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(3);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'plaza cards place bookmark and context menu side by side below author',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      final card = tester.widget<CommunityWorkCard>(
        find.byType(CommunityWorkCard).first,
      );
      final menu = find.byKey(ValueKey('communityMuteMenu-${card.work.id}'));
      final bookmark = find.byKey(
        ValueKey('community-bookmark-${card.work.id}'),
      );
      expect(menu, findsOneWidget);
      expect(bookmark, findsOneWidget);
      final menuRect = tester.getRect(menu);
      final bookmarkRect = tester.getRect(bookmark);
      expect(bookmarkRect.right, lessThanOrEqualTo(menuRect.left + 1));
      expect((menuRect.center.dy - bookmarkRect.center.dy).abs(), lessThan(3));
      final titleRect = tester.getRect(find.text(card.work.title).first);
      final authorRect = tester.getRect(find.text(card.work.authorName).first);
      expect(titleRect.bottom, lessThanOrEqualTo(authorRect.top + 1));
      expect(authorRect.bottom, lessThanOrEqualTo(bookmarkRect.top + 1));
      expect(
        tester.widget<IconButton>(bookmark).iconSize,
        CollectionActionFrame.glyphSize,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('horizontal ranking thumbnails stretch to tile height', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(1);
    await tester.pumpAndSettle();
    final tile = find.byKey(const Key('communityRankingHorizontalCard')).first;
    final thumb = find
        .byKey(const Key('communityRankingHorizontalThumbnail'))
        .first;
    expect(
      tester.getSize(thumb).height,
      closeTo(tester.getSize(tile).height, 0.5),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('タグチップ遷移ではタグ検索タブと検索語を自動選択する', (tester) async {
    await tester.pumpWidget(app(initialTag: '手描き'));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const Key('communitySearchModeToggle'));
    expect(toggle, findsOneWidget);
    expect(
      find.byKey(const Key('communitySearchModePill')),
      findsOneWidget,
      reason: 'Tag mode is selectable immediately beside Search',
    );
    expect(find.byType(SpacedSegmentedButton<bool>), findsNothing);

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, '手描き');
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 3);
    final exact = find.byKey(const Key('communitySearchExactMatch'));
    expect(tester.widget<CheckboxListTile>(exact).value, isTrue);
    expect(find.byKey(const Key('communityTagExactMatch')), findsNothing);
    await tester.tap(exact);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(exact).value, isFalse);
  });

  testWidgets('キーワード/タグ検索を切り替えると古い検索語を持ち越さない', (tester) async {
    await tester.pumpWidget(app(initialTag: '手描き'));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const Key('communitySearchModeToggle'));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('communitySearchModePill')), findsOneWidget);
    expect(find.byType(SpacedSegmentedButton<bool>), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '',
    );
  });
  testWidgets('space-delimited tags must all match by default', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final works = buildDummyCommunityWorks();
    final matching = works.where(
      (work) => work.tags.contains('手描き') && work.tags.contains('オリジナル'),
    );
    // 作品広場は横画面の側（初め）の作品だけを出し、縦画面の作品も合うなら
    // そちらへ移るボタンを一覧の終わり（空なら空の表示の下）に出す。
    final landscape = matching.where((work) => !work.isShort).length;
    final portrait = matching.where((work) => work.isShort).length;
    expect(landscape + portrait, greaterThan(0));
    await tester.pumpWidget(app(initialTag: '手描き オリジナル'));
    await tester.pumpAndSettle();
    expect(find.byType(CommunityWorkCard), findsNWidgets(landscape));
    final other = find.byKey(const Key('communityShowOtherOrientation'));
    expect(other, portrait > 0 ? findsOneWidget : findsNothing);
    if (portrait > 0) {
      await tester.ensureVisible(other);
      await tester.tap(other);
      await tester.pumpAndSettle();
      expect(find.byType(CommunityWorkCard), findsNWidgets(portrait));
    }
  });

  testWidgets('keyword search switches between partial and exact matches', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await selectSearch(tester);
    await tester.enterText(
      find.byKey(const Key('communitySearchInput')),
      '夜明け',
    );
    await tester.tap(find.byKey(const Key('communitySearchButton')));
    await tester.pumpAndSettle();
    expect(find.byType(CommunityWorkCard), findsWidgets);
    await tester.tap(find.byKey(const Key('communitySearchExactMatch')));
    await tester.pumpAndSettle();
    expect(find.byType(CommunityWorkCard), findsNothing);
  });

  testWidgets('keyword and tag searches respect tags, title and -exclusions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await selectSearch(tester);
    await tester.enterText(
      find.byKey(const Key('communitySearchInput')),
      '手描き -風景',
    );
    await tester.tap(find.byKey(const Key('communitySearchButton')));
    await tester.pumpAndSettle();
    final keywordCards = tester
        .widgetList<CommunityWorkCard>(find.byType(CommunityWorkCard))
        .toList();
    expect(keywordCards, isNotEmpty);
    expect(
      keywordCards.every((card) {
        final w = card.work;
        final terms = [...w.tags, w.title].join(' ').toLowerCase();
        return terms.contains('手描き') && !terms.contains('風景');
      }),
      isTrue,
    );
    await tester.tap(find.byKey(const Key('communitySearchModeToggle')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('communitySearchInput')),
      '手描き',
    );
    await tester.tap(find.byKey(const Key('communitySearchButton')));
    await tester.pumpAndSettle();
    final tagCards = tester
        .widgetList<CommunityWorkCard>(find.byType(CommunityWorkCard))
        .toList();
    expect(tagCards, isNotEmpty);
    expect(
      tagCards.every(
        (card) => card.work.tags.any((tag) => tag.contains('手描き')),
      ),
      isTrue,
    );
  });

  testWidgets('five adaptive tabs divide width equally on SP and PC', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final width in [320.0, 360.0, 375.0, 390.0, 430.0, 720.0, 1440.0]) {
      tester.view.physicalSize = Size(width, 844);
      for (final locale in [
        const Locale('ja'),
        const Locale('en'),
        const Locale('fr'),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(app(locale: locale));
        await tester.pumpAndSettle();
        final barFinder = find.byType(TabBar);
        final bar = tester.widget<TabBar>(barFinder);
        expect(bar.tabs.length, 5);
        final expected = tester.getSize(barFinder).width / 5;
        for (var i = 0; i < 5; i++) {
          final tab = find.byKey(Key('communityTabWidth$i'));
          expect(
            tester.getSize(tab).width,
            closeTo(expected, 0.5),
            reason: '$locale at width $width tab $i',
          );
          final rect = tester.getRect(tab);
          expect(rect.left, greaterThanOrEqualTo(-0.5));
          expect(rect.right, lessThanOrEqualTo(width + 0.5));
          expect(
            find.descendant(of: tab, matching: find.byType(Icon)),
            findsOneWidget,
          );
          final visibleLabel = find.descendant(
            of: tab,
            matching: find.bySubtype<Text>(),
          );
          if (width <= 430) {
            expect(
              visibleLabel,
              findsNothing,
              reason: '$locale width $width stays icon-only',
            );
          } else if (width >= 1440) {
            expect(
              visibleLabel,
              findsOneWidget,
              reason: '$locale width $width shows full text labels',
            );
          }
          // No mixed mode: all tabs are icons, or every one has a label.
          final hasLabels = find
              .descendant(
                of: find.byKey(const Key('communityTabWidth0')),
                matching: find.bySubtype<Text>(),
              )
              .evaluate()
              .isNotEmpty;
          expect(
            visibleLabel.evaluate().isNotEmpty,
            hasLabels,
            reason: '$locale width $width tab $i must match first tab',
          );
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('wide labels disappear when accessibility text needs space', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(720, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(app(locale: const Locale('ja')));
    await tester.pumpAndSettle();
    final firstTab = find.byKey(const Key('communityTabWidth0'));
    expect(
      find.descendant(of: firstTab, matching: find.bySubtype<Text>()),
      findsOneWidget,
    );
    tester.platformDispatcher.textScaleFactorTestValue = 3.0;
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      final tab = find.byKey(Key('communityTabWidth$i'));
      expect(
        find.descendant(of: tab, matching: find.bySubtype<Text>()),
        findsNothing,
        reason: 'at 3x text scale, icons regain the space',
      );
      expect(
        find.descendant(of: tab, matching: find.byType(Icon)),
        findsOneWidget,
      );
      expect(tester.getRect(tab).width, closeTo(144, 0.5));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('long press reveals the localized bookmark tab name', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(CommunityScreen)),
    )!;
    await tester.longPress(find.byKey(const Key('communityTab4')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text(l10n.homeTabBookmarked), findsOneWidget);
    expect(
      tester.widget<TabBar>(find.byType(TabBar)).controller!.index,
      0,
      reason: 'long-press should reveal the name without changing tabs',
    );
    await tester.tap(find.byKey(const Key('communityTab4')));
    await tester.pumpAndSettle();
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long localized plaza tabs align to the leading edge', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final locale in [
      const Locale('ja'),
      const Locale('en'),
      const Locale('fr'),
      const Locale('es'),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app(locale: locale));
      await tester.pumpAndSettle();
      final bar = tester.widget<TabBar>(find.byType(TabBar));
      if (bar.isScrollable) {
        expect(
          bar.tabAlignment,
          TabAlignment.start,
          reason: '$locale: scrolling tabs must start at the leading edge',
        );
      }
      final first = find.byKey(const Key('communityTab0'));
      final rect = tester.getRect(first);
      expect(
        rect.left,
        greaterThanOrEqualTo(0),
        reason: '$locale: first label must be on screen',
      );
      expect(
        rect.right,
        lessThanOrEqualTo(320),
        reason: '$locale: first label must not get clipped',
      );
      final initialBottom = tester.getRect(find.byType(TabBar)).bottom;
      expect(find.byKey(const Key('communitySearchButton')), findsNothing);
      await selectSearch(tester);
      expect(find.byKey(const Key('communitySearchButton')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(SpacedSegmentedButton<bool>), findsNothing);
      expect(
        find.byKey(const Key('communitySearchModeToggle')),
        findsOneWidget,
      );
      expect(
        tester.getRect(find.byType(TabBar)).bottom,
        lessThanOrEqualTo(initialBottom + 1),
        reason: '$locale: search must not add an entire mode-control row',
      );
      expect(tester.takeException(), isNull, reason: '$locale');
    }
  });

  testWidgets('search sort and tile-size controls align across languages', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final locale in AppLocalizations.supportedLocales) {
      for (final width in [320.0, 390.0, 720.0]) {
        tester.view.physicalSize = Size(width, 844);
        await tester.pumpWidget(app(locale: locale));
        await tester.pumpAndSettle();
        await selectSearch(tester);
        final sorter = tester.getRect(
          find.byKey(const Key('communitySortButton')),
        );
        final size = tester.getRect(
          find.byKey(const Key('communityTileSizeButton')),
        );
        final search = tester.getRect(
          find.byKey(const Key('communitySearchButton')),
        );
        final mode = tester.getRect(
          find.byKey(const Key('communitySearchModePill')),
        );
        final scope = '${locale.toLanguageTag()} width $width';
        expect(mode.right, lessThanOrEqualTo(search.left), reason: scope);
        expect(mode.left, greaterThanOrEqualTo(size.right - 1), reason: scope);
        expect(
          size.left,
          greaterThanOrEqualTo(sorter.right - 1),
          reason: scope,
        );
        expect(
          search.left,
          greaterThanOrEqualTo(size.right - 1),
          reason: scope,
        );
        expect(search.right, lessThanOrEqualTo(width + 0.5), reason: scope);
        expect(search.width, inInclusiveRange(72, 132), reason: scope);
        expect(tester.takeException(), isNull, reason: scope);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'five tabs isolate Search and prevent ranking filter/reordering',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      final bar = tester.widget<TabBar>(find.byType(TabBar));
      expect(bar.tabs.length, 5);
      // New arrivals retain content filter, but never render search controls.
      expect(
        find.byKey(const Key('communityContentFilterButton')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('communitySearchInput')), findsNothing);
      expect(
        find.byKey(const Key('communitySavedSearchAccordion')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('communitySearchHistoryAccordion')),
        findsNothing,
      );

      bar.controller!.animateTo(1);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('communityContentFilterButton')),
        findsNothing,
      );
      expect(find.byKey(const Key('communitySearchInput')), findsNothing);
      expect(find.byKey(const Key('communitySearchRow')), findsNothing);
      final rankingBefore = tester
          .widgetList(find.byKey(const Key('communityRankingHorizontalCard')))
          .length;
      expect(rankingBefore, greaterThan(0));

      bar.controller!.animateTo(3);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('communitySearchInput')), findsOneWidget);
      expect(
        find.byKey(const Key('communitySavedSearchAccordion')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('communitySearchHistoryAccordion')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('communitySearchExactMatch')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const Key('communitySearchInput')),
        '検索では見つからない文字列',
      );
      await tester.tap(find.byKey(const Key('communitySearchButton')));
      await tester.pumpAndSettle();
      expect(find.byType(CommunityWorkCard), findsNothing);

      bar.controller!.animateTo(1);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('communityRankingHorizontalCard')),
        findsNWidgets(rankingBefore),
        reason: 'Search queries must never renumber the ranking',
      );
      bar.controller!.animateTo(2);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('communityContentFilterButton')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('communitySearchInput')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
