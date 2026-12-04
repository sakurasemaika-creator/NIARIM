import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/community/community_bookmarked_tab.dart';
import 'package:niarim/screens/community/community_followers_screen.dart';
import 'package:niarim/screens/community/community_following_list_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

/// The account's own lists (bookmarks, following, followers) are read page
/// by page: the next page is read when the list is scrolled near its end,
/// with a spinner, an error with Retry and More at the end like the other
/// plaza lists, and a row is never shown twice when the list changes between
/// pages.

const _headers = {'content-type': 'application/json; charset=utf-8'};
http.Response _reply(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status, headers: _headers);
http.Response _unavailable() =>
    http.Response('{"error":"unavailable"}', 503, headers: _headers);

Map<String, Object> _work(String id) => {
  'workId': id,
  'authorId': 'creator',
  'channelName': 'Creator',
  'title': 'Saved $id',
  'postedAt': '2026-11-10T00:00:00Z',
  'isNiarimPublished': true,
};

CommunityService _service(MockClient client, {String user = 'self'}) {
  final service = CommunityService(
    api: CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://example.invalid',
        httpClient: client,
        maxGetRetries: 0,
        retryBackoff: Duration.zero,
        tokenProvider: () async => 'test',
      ),
    ),
  );
  service.setCurrentUserId(user);
  return service;
}

Widget _app(CommunityService service, Widget home) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: service),
    ChangeNotifierProvider(create: (_) => SettingsService()),
    ChangeNotifierProvider(create: (_) => PremiumService()),
  ],
  child: MaterialApp(
    locale: const Locale('ja'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

ScrollPosition _positionOf(WidgetTester tester, Finder scrollable) =>
    tester.state<ScrollableState>(scrollable).position;

Future<void> _pumpSteps(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a page that repeats a listed bookmark and a toggle made during a read '
      'keep every row once and the toggle as made', () async {
    final pageTwo = Completer<http.Response>();
    // What the server holds: each POST flips the work's bookmark.
    final serverSaved = {'a', 'b', 'c', 'd'};
    final service = _service(
      MockClient((request) async {
        final path = request.url.path;
        if (path == '/users/self/bookmarks') {
          if (request.url.queryParameters['cursor'] == null) {
            return _reply({
              'works': [_work('a'), _work('b'), _work('c')],
              'nextCursor': 'p2',
            });
          }
          return pageTwo.future;
        }
        if (path.startsWith('/works/') && path.endsWith('/bookmark')) {
          final id = path.split('/')[2];
          final on = serverSaved.add(id);
          if (!on) serverSaved.remove(id);
          return _reply({'bookmarked': on});
        }
        return _reply({'works': <Object>[], 'nextCursor': null});
      }),
    );
    addTearDown(service.dispose);
    await service.contentFiltersReady;
    expect(await service.loadMoreBookmarks(), isTrue);
    expect(service.hasMoreBookmarks, isTrue);
    List<String> listed() => [
      for (final w in service.bookmarkedWorksForViewer) w.id,
    ];
    expect(listed(), ['a', 'b', 'c']);

    // The next page is on its way when 'b' is unbookmarked.
    final reading = service.loadMoreBookmarks();
    expect(service.isLoadingBookmarks, isTrue);
    expect(await service.toggleBookmark('b'), isTrue);
    // The page was read before the toggle (it still lists 'b'), and repeats
    // 'c', already on the first page.
    pageTwo.complete(
      _reply({
        'works': [_work('c'), _work('b'), _work('d')],
        'nextCursor': null,
      }),
    );
    expect(await reading, isTrue);
    expect(listed(), ['a', 'c', 'd']);
    expect(service.bookmarkedIds, {'a', 'c', 'd'});
    expect(service.hasMoreBookmarks, isFalse);

    // Unbookmarked and bookmarked again: the newest, at the top, once.
    expect(await service.toggleBookmark('d'), isTrue);
    expect(listed(), ['a', 'c']);
    expect(await service.toggleBookmark('d'), isTrue);
    expect(listed(), ['d', 'a', 'c']);
  });

  testWidgets('the bookmarks tab reads the next page near the end, with a '
      'spinner, Retry and no row twice', (tester) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': 'en',
      'force_pc_mode': 0,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final dir = Directory.systemTemp.createTempSync('social-paging-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);

    // The server: 40 bookmarks, newest first, 25 to a page. The cursor
    // names the last row of the page before, as the server's does.
    final saved = [for (var i = 0; i < 40; i++) 'bm${'$i'.padLeft(2, '0')}'];
    var firstPages = 0;
    var laterPages = 0;
    final heldPage = Completer<http.Response>();
    final service = _service(
      MockClient((request) async {
        final path = request.url.path;
        if (path == '/me/social') {
          return _reply({
            'userId': 'fixture-owner',
            'bookmarks': saved,
            'reposts': <Object>[],
            'following': <Object>[],
          });
        }
        if (path == '/users/fixture-owner/bookmarks') {
          final cursor = request.url.queryParameters['cursor'];
          if (cursor == null) {
            firstPages++;
          } else if (++laterPages == 1) {
            return heldPage.future;
          }
          final start = cursor == null ? 0 : saved.indexOf(cursor) + 1;
          final end = (start + 25).clamp(0, saved.length);
          return _reply({
            'works': [for (final id in saved.sublist(start, end)) _work(id)],
            'nextCursor': end < saved.length ? saved[end - 1] : null,
          });
        }
        return _reply({
          'works': <Object>[],
          'following': <Object>[],
          'reposts': <Object>[],
          'nextCursor': null,
        });
      }),
      user: 'fixture-owner',
    );
    addTearDown(service.dispose);
    await service.contentFiltersReady;

    appRouter.go('/community');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ...providers!,
          ChangeNotifierProvider<CommunityService>.value(value: service),
        ],
        child: const NiarimApp(),
      ),
    );
    await tester.pumpAndSettle();
    final tab = find.byKey(const ValueKey('communityTab4'));
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await tester.pumpAndSettle();

    // The first page fills the view: the next one waits for a scroll.
    expect(firstPages, 1);
    expect(laterPages, 0);
    expect(find.text('Saved bm24'), findsOneWidget);
    expect(find.text('Saved bm25'), findsNothing);
    expect(
      find.byKey(const Key('communityBookmarksLoadNextPage')),
      findsOneWidget,
    );

    final scrollable = find
        .descendant(
          of: find.byType(CommunityBookmarkedTab),
          matching: find.byType(Scrollable),
        )
        .first;
    final position = _positionOf(tester, scrollable);
    position.jumpTo(position.maxScrollExtent);
    await _pumpSteps(tester);
    expect(laterPages, 1);
    expect(
      find.descendant(
        of: find.byType(CommunityBookmarkedTab),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('communityBookmarksLoadNextPage')),
      findsNothing,
    );

    heldPage.complete(_unavailable());
    await tester.pumpAndSettle();
    final retry = find.byKey(const Key('communityBookmarksRetryPage'));
    expect(retry, findsOneWidget);
    // A failed page is not asked for again by itself; the rows stay.
    await tester.pump(const Duration(seconds: 1));
    expect(laterPages, 1);
    expect(find.text('Saved bm24'), findsOneWidget);

    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(laterPages, 2);
    expect(find.text('Saved bm39'), findsOneWidget);
    expect(retry, findsNothing);
    expect(
      find.byKey(const Key('communityBookmarksLoadNextPage')),
      findsNothing,
    );
    final ids = [for (final w in service.bookmarkedWorksForViewer) w.id];
    expect(ids, saved);
    // Each row once on the screen too.
    for (final id in ['bm00', 'bm24', 'bm25', 'bm39']) {
      expect(find.text('Saved $id'), findsOneWidget, reason: id);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the own following list reads the next page near the end, '
      'retries a failed page and shows a follow made between pages once', (
    tester,
  ) async {
    String user(int i) => 'user${'$i'.padLeft(2, '0')}';
    var laterPages = 0;
    final heldPage = Completer<http.Response>();
    final service = _service(
      MockClient((request) async {
        final path = request.url.path;
        if (path == '/users/self/following') {
          if (request.url.queryParameters['cursor'] == null) {
            return _reply({
              'following': [
                for (var i = 0; i < 25; i++)
                  {'niarimUserId': user(i), 'channelName': 'Name ${user(i)}'},
              ],
              'nextCursor': user(24),
            });
          }
          if (++laterPages == 1) return heldPage.future;
          // The second page repeats the last row of the first, and lists
          // the account followed between the pages.
          return _reply({
            'following': [
              for (var i = 24; i < 30; i++)
                {'niarimUserId': user(i), 'channelName': 'Name ${user(i)}'},
              {'niarimUserId': 'zed', 'channelName': 'Zed'},
            ],
            'nextCursor': null,
          });
        }
        if (path == '/users/zed/follow') return _reply({'following': true});
        return _reply({
          'works': <Object>[],
          'reposts': <Object>[],
          'nextCursor': null,
        });
      }),
    );
    addTearDown(service.dispose);
    await tester.pumpWidget(
      _app(service, const CommunityFollowingListScreen()),
    );
    await tester.pumpAndSettle();
    expect(laterPages, 0);
    expect(find.text('Name user00'), findsOneWidget);

    // A follow made here shows at the top of the rows read so far.
    final follow = service.toggleFavoriteAuthor('zed');
    await tester.pumpAndSettle();
    expect(await follow, isTrue);
    expect(service.ownFollowingListIds.first, 'zed');
    expect(laterPages, 0);

    final scrollable = find.descendant(
      of: find.byKey(const Key('communityOwnFollowingList')),
      matching: find.byType(Scrollable),
    );
    var position = _positionOf(tester, scrollable);
    position.jumpTo(position.maxScrollExtent);
    await _pumpSteps(tester);
    expect(laterPages, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    heldPage.complete(_unavailable());
    await tester.pumpAndSettle();
    final retry = find.byKey(const Key('communityOwnFollowingRetry'));
    expect(retry, findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(laterPages, 1);

    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(laterPages, 2);
    expect(retry, findsNothing);
    expect(service.hasMoreOwnFollowing, isFalse);
    expect(service.ownFollowingListIds, [
      'zed',
      for (var i = 0; i < 30; i++) user(i),
    ]);
    position = _positionOf(tester, scrollable);
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('Name user29'), findsOneWidget);
    expect(
      find.byKey(const Key('communityOwnFollowingLoadNextPage')),
      findsNothing,
    );
    expect(service.favoriteAuthorIds, contains('zed'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('followers read the next page only when scrolled near the end, '
      'and a repeated follower shows once', (tester) async {
    var laterPages = 0;
    final unexpected = <String>[];
    String follower(int i) => 'follower${'$i'.padLeft(2, '0')}';
    final service = _service(
      MockClient((request) async {
        // flutter_test's expect() cannot run while a pump is in progress.
        if (request.url.path != '/users/self/followers') {
          unexpected.add(request.url.path);
          return _reply({}, 404);
        }
        if (request.url.queryParameters['cursor'] == null) {
          return _reply({
            'followers': [
              for (var i = 0; i < 30; i++)
                {
                  'niarimUserId': follower(i),
                  'channelName': 'F ${follower(i)}',
                },
            ],
            'nextCursor': follower(29),
          });
        }
        laterPages++;
        return _reply({
          'followers': [
            for (var i = 29; i < 35; i++)
              {'niarimUserId': follower(i), 'channelName': 'F ${follower(i)}'},
          ],
          'nextCursor': null,
        });
      }),
    );
    addTearDown(service.dispose);
    await tester.pumpWidget(
      _app(service, const CommunityFollowersScreen(ownerId: 'self')),
    );
    await tester.pumpAndSettle();
    expect(find.text('F follower00'), findsOneWidget);
    // The first page fills the screen: nothing more is read yet.
    await tester.pump(const Duration(seconds: 1));
    expect(laterPages, 0);

    final scrollable = find.descendant(
      of: find.byKey(const Key('communityOwnFollowersList')),
      matching: find.byType(Scrollable),
    );
    var position = _positionOf(tester, scrollable);
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(laterPages, 1);
    position = _positionOf(tester, scrollable);
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('F follower34'), findsOneWidget);
    expect(find.text('F follower29'), findsOneWidget);
    expect(find.text('さらに表示'), findsNothing);
    expect(unexpected, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
