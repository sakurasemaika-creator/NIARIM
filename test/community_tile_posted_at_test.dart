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

CommunityWork _work() => CommunityWork(
  id: 'a',
  title: '夜明けの冒険',
  authorId: 'artist-a',
  authorName: '作者a',
  likeCount: 42,
  bookmarkCount: 989,
  postedAt: DateTime(2026, 12, 11, 9, 38),
  durationSeconds: 102,
  thumbnailColorIndex: 1,
);

void main() {
  testWidgets('広場のタイルと横長カードは作者名の下に投稿日時を出す', (tester) async {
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

    Widget app(Widget child) => MaterialApp(
      theme: theme.themeData,
      locale: const Locale('ja'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ChangeNotifierProvider<CommunityService>.value(
        value: community,
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

    for (final width in [320.0, 390.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 1200);
      // タイル表示と詳細（横長）表示の両方。
      for (final detail in [false, true]) {
        await tester.pumpWidget(
          app(
            CommunityWorkGrid(
              detail: detail,
              works: [_work()],
              bookmarkedIds: const {},
              onTapWork: (_) {},
              onToggleBookmark: (_) {},
              onTapAuthor: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final scope = '$width detail=$detail';
        expect(tester.takeException(), isNull, reason: scope);
        final posted = find.byKey(const ValueKey('community-posted-at-a'));
        expect(posted, findsOneWidget, reason: scope);
        expect(find.text('2026/12/11 9:38に投稿'), findsOneWidget, reason: scope);
        // 作者名の下にある。
        final author = tester.getRect(find.text('作者a'));
        expect(
          tester.getRect(posted).top,
          greaterThanOrEqualTo(author.bottom - 1),
          reason: scope,
        );
      }

      // ランキングの大きなサムネイル表示でも作者名の下に出る。
      await tester.pumpWidget(
        app(
          CommunityRankingWorkList(
            works: [_work()],
            layout: CommunityRankingLayout.largeThumbnail,
            periodScores: const {'a': 10},
            bookmarkedIds: const {},
            onTapWork: (_) {},
            onToggleBookmark: (_) {},
            onTapAuthor: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$width large');
      expect(find.text('2026/12/11 9:38に投稿'), findsOneWidget);
      final author = tester.getRect(find.text('作者a'));
      final posted = tester.getRect(
        find.byKey(const ValueKey('community-posted-at-a')),
      );
      expect(posted.top, greaterThanOrEqualTo(author.bottom - 1));
    }
  });
}
