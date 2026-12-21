import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_my_works_screen.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/collection_tile_layout.dart';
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
      // 新着・検索・ブックマーク・作者の投稿一覧はこのグリッド、フォロー中は
      // followingFeed。タイル（大・中）と詳細（横長）では投稿日時が出る。
      // 小表示のタイルは高さを幅に比例させるため投稿日時を省く
      // （2026-12-21。読み上げの名前には入る）。
      for (final size in CollectionViewSize.values) {
        for (final detail in [false, true]) {
          await tester.pumpWidget(
            app(
              CommunityWorkGrid(
                viewSize: size,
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
          final scope = '$width size=$size detail=$detail';
          expect(tester.takeException(), isNull, reason: scope);
          final posted = find.byKey(const ValueKey('community-posted-at-a'));
          if (size == CollectionViewSize.small && !detail) {
            expect(posted, findsNothing, reason: scope);
            expect(
              find.text('2026/12/11 9:38に投稿'),
              findsNothing,
              reason: scope,
            );
            continue;
          }
          expect(posted, findsOneWidget, reason: scope);
          expect(
            find.text('2026/12/11 9:38に投稿'),
            findsOneWidget,
            reason: scope,
          );
          final author = tester.getRect(find.text('作者a'));
          expect(
            tester.getRect(posted).top,
            greaterThanOrEqualTo(author.bottom - 1),
            reason: scope,
          );
        }
      }
      // フォロー中（おすすめ帯つき・なしの両方）。
      for (final recommended in [false, true]) {
        await tester.pumpWidget(
          app(
            CommunityWorkGrid(
              detail: true,
              followingFeed: true,
              works: [_work()],
              bookmarkedIds: const {},
              repostedByNames: recommended ? const {'a': '作者b'} : null,
              onTapWork: (_) {},
              onToggleBookmark: (_) {},
              onTapAuthor: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final scope = '$width following recommended=$recommended';
        expect(tester.takeException(), isNull, reason: scope);
        expect(find.text('2026/12/11 9:38に投稿'), findsOneWidget, reason: scope);
      }
      // ランキングは横長・大きなサムネイルの両形式。
      for (final layout in CommunityRankingLayout.values) {
        await tester.pumpWidget(
          app(
            CommunityRankingWorkList(
              works: [_work()],
              layout: layout,
              periodScores: const {'a': 10},
              bookmarkedIds: const {},
              onTapWork: (_) {},
              onToggleBookmark: (_) {},
              onTapAuthor: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final scope = '$width ranking=$layout';
        expect(tester.takeException(), isNull, reason: scope);
        expect(find.text('2026/12/11 9:38に投稿'), findsOneWidget, reason: scope);
        final author = tester.getRect(find.text('作者a'));
        final posted = tester.getRect(
          find.byKey(const ValueKey('community-posted-at-a')),
        );
        expect(
          posted.top,
          greaterThanOrEqualTo(author.bottom - 1),
          reason: scope,
        );
      }
    }
  });

  testWidgets('自分の投稿一覧のタイルにも投稿日時が出る', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final community = CommunityService();
    final auth = GoogleAuthService();
    await auth.init();
    addTearDown(community.dispose);
    addTearDown(auth.dispose);
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: community),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => PremiumService()),
        ],
        child: const MaterialApp(
          locale: Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityMyWorksScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final own = community.worksByAuthor(
      kDummySelfAuthorId,
      includeHidden: true,
    );
    expect(own, isNotEmpty);
    // 見えているタイルすべてに投稿日時の行がある。
    final rows = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('communityMyWorksRow-'),
    );
    expect(rows, findsWidgets);
    for (final element in rows.evaluate()) {
      final id = ((element.widget.key! as ValueKey<String>).value).substring(
        'communityMyWorksRow-'.length,
      );
      expect(
        find.descendant(
          of: find.byKey(ValueKey('communityMyWorksRow-$id')),
          matching: find.byKey(ValueKey('community-posted-at-$id')),
        ),
        findsOneWidget,
        reason: id,
      );
    }
  });
}
