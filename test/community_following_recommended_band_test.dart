import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

CommunityWork _work(String id, String title) => CommunityWork(
  id: id,
  title: title,
  authorId: 'artist-$id',
  authorName: '作者$id',
  likeCount: 42,
  bookmarkCount: 989,
  postedAt: DateTime.utc(2026, 10, 30),
  durationSeconds: 102,
  thumbnailColorIndex: 1,
);

void main() {
  testWidgets('フォロー中は横長カード（PC幅は2カラム）で、おすすめは重なった帯に出る', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    addTearDown(theme.dispose);
    final community = CommunityService();
    await community.contentFiltersReady;
    addTearDown(community.dispose);
    await loadAppFonts(tester);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final width in [320.0, 390.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 1000);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme.themeData,
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ChangeNotifierProvider<CommunityService>.value(
            value: community,
            child: Scaffold(
              body: SingleChildScrollView(
                child: CommunityWorkGrid(
                  detail: true,
                  followingFeed: true,
                  works: [_work('a', '夜明けの冒険'), _work('b', '雨上がりの約束')],
                  bookmarkedIds: const {},
                  repostedByNames: const {'a': 'ペン先ラボ'},
                  onTapWork: (_) {},
                  onToggleBookmark: (_) {},
                  onTapAuthor: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$width');

      // 横長カードが2件（タイルではない）。狭い幅は横幅いっぱい、
      // PC幅（1000px以上）は2カラムで半分ずつ（2026-12-21）。
      expect(
        find.byType(CommunityRankingWorkCard),
        findsNWidgets(2),
        reason: '$width',
      );
      final cardA = tester.getRect(
        find.byKey(const ValueKey('community-ranking-card-a')),
      );
      final cardB = tester.getRect(
        find.byKey(const ValueKey('community-ranking-card-b')),
      );
      if (width >= 1000) {
        expect(cardA.width, greaterThan(width / 2 - 40), reason: '$width');
        expect(cardA.width, lessThan(width / 2), reason: '$width');
        expect(cardB.left, greaterThanOrEqualTo(cardA.right), reason: '$width');
        // おすすめ帯の分だけAのカード本体は下がる。
        expect(cardA.top - cardB.top, closeTo(30, 0.5), reason: '$width');
      } else {
        expect(cardA.width, greaterThan(width - 40), reason: '$width');
        expect(cardB.top, greaterThanOrEqualTo(cardA.bottom), reason: '$width');
      }

      // おすすめの帯は1件だけ、文言は「○○さんがおすすめしました」。
      expect(
        find.byKey(const Key('communityRecommendedByBand')),
        findsOneWidget,
        reason: '$width',
      );
      expect(find.text('ペン先ラボさんがおすすめしました'), findsOneWidget);
      expect(find.textContaining('リポスト'), findsNothing);

      // 帯（裏のカード）の幅は作品カードとそろい、カードの上に重なる。
      final back = tester.getRect(
        find.byKey(const Key('communityRecommendedBackCard')),
      );
      expect(back.width, closeTo(cardA.width, 0.5), reason: '$width');
      expect(back.left, closeTo(cardA.left, 0.5), reason: '$width');
      expect(back.top, lessThan(cardA.top), reason: '$width');
      expect(back.bottom, closeTo(cardA.bottom, 0.5), reason: '$width');
    }
  });
}
