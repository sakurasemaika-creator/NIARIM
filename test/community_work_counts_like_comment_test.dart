import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/widgets/community_work_counts.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';

import 'helpers/load_app_fonts.dart';

CommunityWork makeWork({
  required String id,
  int? viewCount,
  int? likeCount,
  int? commentCount,
  int repostCount = 5,
}) => CommunityWork(
  id: id,
  title: 'テスト作品',
  authorId: 'author_01',
  authorName: 'あにめ工房ミラ',
  viewCount: viewCount,
  likeCount: likeCount,
  commentCount: commentCount,
  bookmarkCount: 3,
  repostCount: repostCount,
  postedAt: DateTime(2026, 12, 1, 10, 0),
  durationSeconds: 60,
  thumbnailColorIndex: 0,
);

Future<void> pumpCounts(WidgetTester tester, CommunityWork work) async {
  await loadAppFonts(tester);
  final community = CommunityService();
  addTearDown(community.dispose);
  const locale = Locale('ja');
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<CommunityService>.value(value: community),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeService().themeDataFor(locale),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: CommunityWorkCounts(work: work, fontSize: 14),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('再生回数・高評価数・コメント数があるときは表示する', (tester) async {
    final work = makeWork(
      id: 'w1',
      viewCount: 12345,
      likeCount: 1234,
      commentCount: 56,
    );
    await pumpCounts(tester, work);

    expect(
      find.byKey(const ValueKey('community-view-count-w1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('community-like-count-w1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('community-comment-count-w1')),
      findsOneWidget,
    );
    // 日本語では 1,234 と3桁区切りで表示する。
    expect(find.text('12,345'), findsOneWidget);
    expect(find.text('1,234'), findsOneWidget);
    expect(find.text('56'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('再生回数・高評価数・コメント数が無いときは「取得中」と表示する', (tester) async {
    // 投稿したばかりで一度も取れていない、期限切れで消されたあとで
    // 取り直し中、取り直しに失敗した、のどれもが 0 には見えない。
    // 期限切れで属性が削除されたあとはこの同じ状態に戻る。
    final work = makeWork(id: 'w2');
    await pumpCounts(tester, work);

    expect(
      find.byKey(const ValueKey('community-view-count-w2')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('community-like-count-w2')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('community-comment-count-w2')),
      findsOneWidget,
    );
    expect(find.text('取得中'), findsNWidgets(3));
    // ブックマーク数・リポスト数は変わらず表示する。
    expect(
      find.byKey(const ValueKey('community-bookmark-count-w2')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('community-repost-count-w2')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('数が無いときも 320dp・200% 文字サイズではみ出さない', (tester) async {
    await loadAppFonts(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final community = CommunityService();
    addTearDown(community.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: community),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeService().themeDataFor(const Locale('ja')),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: CommunityWorkCounts(
                work: makeWork(id: 'w4'),
                fontSize: 14,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('取得中'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('再生回数・高評価数・コメント数が 0 のときは 0 と表示する', (tester) async {
    final work = makeWork(
      id: 'w3',
      viewCount: 0,
      likeCount: 0,
      commentCount: 0,
    );
    await pumpCounts(tester, work);

    expect(
      find.byKey(const ValueKey('community-view-count-w3')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('community-like-count-w3')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('community-comment-count-w3')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('community-view-count-w3')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('community-like-count-w3')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('community-comment-count-w3')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
