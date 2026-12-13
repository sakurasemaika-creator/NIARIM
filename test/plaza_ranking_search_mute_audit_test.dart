import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

CommunityWork work(
  String id, {
  String authorId = 'fav',
  List<String> tags = const ['手描き'],
  int bookmarkCount = 3,
}) => CommunityWork(
  id: id,
  title: 'Work $id',
  authorId: authorId,
  authorName: 'Author $authorId',
  likeCount: 0,
  bookmarkCount: bookmarkCount,
  postedAt: DateTime(2026, 12, 1),
  durationSeconds: 30,
  thumbnailColorIndex: 0,
  tags: tags,
);

Map<String, dynamic> apiWork(String id) => {
  'workId': id,
  'authorId': 'fav',
  'channelName': 'Author fav',
  'title': 'Work $id',
  'postedAt': '2026-12-01T00:00:00.000Z',
  'youtubeUrl': 'https://www.youtube.com/watch?v=$id',
  'thumbnailUrl': 'https://example.invalid/t.jpg',
  'likeCount': 0,
  'commentCount': 0,
  'bookmarkCount': 3,
  'repostCount': 0,
  'isShort': false,
  'tags': ['手描き'],
  'lockedTags': <String>[],
  'isNiarimPublished': true,
  'containsGenerativeAiImageOrVideo': false,
};

CommunityService backendService(
  Future<http.Response> Function(http.Request) handler,
) => CommunityService(
  api: CommunityApi(
    NiarimApiClient(
      baseUrl: 'https://example.invalid',
      httpClient: MockClient(handler),
      maxGetRetries: 0,
    ),
  ),
);

const headers = {'content-type': 'application/json; charset=utf-8'};
http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: headers);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('rapid bookmark taps run one at a time and keep parity', () async {
    var serverOn = false;
    var sent = 0;
    final gate = Completer<void>();
    final service = backendService((request) async {
      sent++;
      if (sent == 1) await gate.future;
      serverOn = !serverOn;
      return json({'bookmarked': serverOn});
    });
    service.replaceWorksForTest([work('aaaaaaaaaaa')]);

    final first = service.toggleBookmark('aaaaaaaaaaa');
    final second = service.toggleBookmark('aaaaaaaaaaa');
    await Future<void>.delayed(Duration.zero);
    // The second tap is queued, not sent over the first, but it already
    // shows: rapid taps flip the display at once.
    expect(sent, 1);
    expect(service.isBookmarked('aaaaaaaaaaa'), isFalse);
    gate.complete();
    expect(await first, isTrue);
    expect(await second, isTrue);
    expect(sent, 2);
    expect(service.isBookmarked('aaaaaaaaaaa'), isFalse);
    expect(service.byId('aaaaaaaaaaa')!.bookmarkCount, 3);
  });

  test(
    'rapid bookmark taps that both fail leave the record untouched',
    () async {
      final service = backendService((_) async => json({'error': 'down'}, 500));
      service.replaceWorksForTest([work('aaaaaaaaaaa')]);

      final results = await Future.wait([
        service.toggleBookmark('aaaaaaaaaaa'),
        service.toggleBookmark('aaaaaaaaaaa'),
      ]);
      expect(results, [isFalse, isFalse]);
      expect(service.isBookmarked('aaaaaaaaaaa'), isFalse);
      expect(service.byId('aaaaaaaaaaa')!.bookmarkCount, 3);
    },
  );

  test('a muted author\'s reposts leave the following feed', () async {
    final service = CommunityService();
    service.replaceWorksForTest([
      work('aaaaaaaaaaa', authorId: 'fav'),
      work('bbbbbbbbbbb', authorId: 'other'),
      work('ccccccccccc', authorId: 'fav2'),
    ]);
    await service.toggleFavoriteAuthor('fav');
    await service.toggleFavoriteAuthor('fav2');
    await service.toggleRepost('bbbbbbbbbbb', authorId: 'fav');
    await service.toggleRepost('ccccccccccc', authorId: 'fav');
    expect(
      service.favoriteAuthorFeed.any((e) => e.work.id == 'bbbbbbbbbbb'),
      isTrue,
    );

    await service.setAuthorMuted('fav', true);
    final feed = service.favoriteAuthorFeed;
    expect(feed.any((e) => e.work.id == 'bbbbbbbbbbb'), isFalse);
    // fav2's own work stays, as their post rather than fav's repost.
    final own = feed.singleWhere((e) => e.work.id == 'ccccccccccc');
    expect(own.isRepost, isFalse);
  });

  test('search and ranking failures are kept apart from no results', () async {
    final service = backendService((_) async => json({'error': 'x'}, 500));
    expect(
      await service.refreshSearch(query: 'x', tagMode: false, exact: false),
      isFalse,
    );
    expect(service.isSearching, isFalse);
    expect(service.searchError, isNotNull);
    expect(service.rankingError, isNull);

    await service.fetchRanking(RankingPeriod.bookmarks);
    expect(service.isFetchingRanking, isFalse);
    expect(service.rankingError, isNotNull);
  });

  test('a ranking page already loading is shared, not refused', () async {
    var pageRequests = 0;
    final gate = Completer<void>();
    final service = backendService((request) async {
      pageRequests++;
      if (request.url.queryParameters['cursor'] == null) {
        return json({
          'period': 'bookmarks',
          'works': [apiWork('aaaaaaaaaaa')],
          'nextCursor': '25',
        });
      }
      await gate.future;
      return json({
        'period': 'bookmarks',
        'works': [apiWork('bbbbbbbbbbb')],
        'nextCursor': null,
      });
    });
    await service.fetchRanking(RankingPeriod.bookmarks);
    final first = service.loadMoreRanking(RankingPeriod.bookmarks);
    final second = service.loadMoreRanking(RankingPeriod.bookmarks);
    await Future<void>.delayed(Duration.zero);
    expect(pageRequests, 2);
    gate.complete();
    expect(await first, isTrue);
    expect(await second, isTrue);
    expect(service.rankedWorks.map((w) => w.id), [
      'aaaaaaaaaaa',
      'bbbbbbbbbbb',
    ]);
  });

  Widget plaza({CommunityService? service, GlobalKey? boundary}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<CommunityService>.value(
          value: service ?? CommunityService(),
        ),
        ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
        ChangeNotifierProvider(create: (_) => SettingsService()),
        ChangeNotifierProvider(create: (_) => GoogleAuthService()),
      ],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            RepaintBoundary(key: boundary, child: child),
        home: const CommunityScreen(),
      ),
    );
  }

  Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('build/audit6-captures')
        ..createSync(recursive: true);
      File(
        '${dir.path}/$name.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('saving the same history search twice saves it once', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'community.searchHistory.v1.guest': jsonEncode([
        {'name': '手描き', 'query': '手描き', 'tagMode': false, 'exactTag': false},
      ]),
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(plaza());
    await tester.pumpAndSettle();
    tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(3);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('communitySearchHistoryAccordion')),
    );
    await tester.tap(find.byKey(const Key('communitySearchHistoryAccordion')));
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('communitySaveHistory-0'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('communitySavedSearchAccordion')),
    );
    await tester.tap(find.byKey(const Key('communitySavedSearchAccordion')));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final saved =
        jsonDecode(prefs.getString('community.savedSearches.v1.guest') ?? '[]')
            as List;
    expect(saved, hasLength(1));
    expect(
      find.byKey(const ValueKey('communitySavedSearch-0')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('communitySavedSearch-1')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('add-tag dialog refuses empty and duplicate tags', (
    tester,
  ) async {
    final service = CommunityService();
    service.replaceWorksForTest([work('aaaaaaaaaaa')]);
    final oldPlayer = CommunityYoutubePlayer.debugPlayerBuilder;
    CommunityYoutubePlayer.debugPlayerBuilder = (_, _, _) =>
        const ColoredBox(color: Colors.black);
    addTearDown(() => CommunityYoutubePlayer.debugPlayerBuilder = oldPlayer);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => GoogleAuthService()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CommunityWorkDetailScreen(workId: 'aaaaaaaaaaa'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final add = find.byType(ActionChip).last;
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    FilledButton ok() =>
        tester.widget<FilledButton>(find.byKey(const Key('communityAddTagOk')));
    expect(ok().onPressed, isNull);
    await tester.enterText(
      find.byKey(const Key('communityAddTagInput')),
      '手描き',
    );
    await tester.pump();
    expect(ok().onPressed, isNull);
    await tester.enterText(
      find.byKey(const Key('communityAddTagInput')),
      '新しいタグ',
    );
    await tester.pump();
    expect(ok().onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('communityAddTagOk')));
    await tester.pumpAndSettle();
    expect(service.byId('aaaaaaaaaaa')!.tags, contains('新しいタグ'));
    expect(tester.takeException(), isNull);
  });

  for (final (name, size, scale) in <(String, Size, double)>[
    ('sp390', const Size(390, 844), 1),
    ('pc1440', const Size(1440, 900), 1),
    ('landscape', const Size(844, 390), 1),
    ('sp390_text2', const Size(390, 844), 2),
  ]) {
    testWidgets('plaza tabs and mute dialog at $name', (tester) async {
      await loadAppFonts(tester);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final boundary = GlobalKey();
      await tester.pumpWidget(plaza(boundary: boundary));
      await tester.pumpAndSettle();
      await capture(tester, boundary, '${name}_new');
      tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(1);
      await tester.pumpAndSettle();
      await capture(tester, boundary, '${name}_ranking');
      tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(2);
      await tester.pumpAndSettle();
      await capture(tester, boundary, '${name}_following');
      tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(3);
      await tester.pumpAndSettle();
      await capture(tester, boundary, '${name}_search');
      await tester.tap(find.byKey(const Key('communityMuteSettingsButton')));
      await tester.pumpAndSettle();
      await capture(tester, boundary, '${name}_mute');
      expect(tester.takeException(), isNull, reason: name);
    });
  }
}
