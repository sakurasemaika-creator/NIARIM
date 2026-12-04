// A work by an author the viewer blocked keeps its place in the ranking as a
// stand-in card (owner decision, 2026-12-04: 「作者をブロックした時も作品
// ミュートみたいな感じでランキングは詰めずに専用表示するようにして一時表示
// などの選択もできるようにしてくださいね」). Tapping it offers to show it for
// now, to unblock the author or to cancel; a work shown for now still does not
// open. A work by an author who blocked the viewer stays a redacted slot that
// reveals nothing and keeps its place too.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_orientation.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'ranking-block-account';
  @override
  String get email => 'example.invalid';
  @override
  String get displayName => 'Example';
  @override
  String? get photoUrl => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SignedIn extends GoogleAuthService {
  final _user = _Account();
  @override
  GoogleSignInAccount? get account => _user;
  @override
  bool get isConfigured => true;
}

const _headers = {'content-type': 'application/json; charset=utf-8'};
const _blockedAuthor = 'author_blocked';

Map<String, dynamic> _work(
  String id, {
  required int place,
  bool portrait = false,
  bool blockedByViewer = false,
}) => {
  'workId': id,
  'authorId': blockedByViewer ? _blockedAuthor : 'author_$id',
  'channelName': blockedByViewer ? 'Blocked creator' : 'Author $id',
  'channelAvatarUrl': '',
  'title': 'Work $id',
  'postedAt': '2027-01-10T12:00:00.000Z',
  'youtubeUrl': 'https://www.youtube.com/watch?v=$id',
  'thumbnailUrl': '',
  'bookmarkCount': 10,
  'periodBookmarkCount': 10,
  'rankingPlace': place,
  'repostCount': 0,
  'isShort': portrait,
  'tags': <String>[],
  'lockedTags': <String>[],
  'isNiarimPublished': true,
  'containsGenerativeAiImageOrVideo': false,
  if (blockedByViewer) 'authorBlockedByViewer': true,
};

/// The redacted slot the server sends for a work by an author who blocked
/// the viewer (`toHiddenRankingSlot`): no title, author or work id.
Map<String, dynamic> _hiddenSlot(
  int position, {
  required int place,
  bool portrait = false,
}) => {
  'workId': 'ranking-hidden-$position',
  'authorId': '',
  'channelName': '',
  'channelAvatarUrl': '',
  'title': '',
  'postedAt': '1970-01-01T00:00:00.000Z',
  'youtubeUrl': '',
  'thumbnailUrl': '',
  'bookmarkCount': 0,
  'repostCount': 0,
  'isShort': portrait,
  'tags': <String>[],
  'lockedTags': <String>[],
  'isNiarimPublished': false,
  'isUnavailable': true,
  'containsGenerativeAiImageOrVideo': false,
  'rankingPlace': place,
};

/// Both sides together, as the server pages them.
List<Map<String, dynamic>> _ranking() => [
  _work('L1', place: 1),
  _work('P1', place: 1, portrait: true),
  _work('B2', place: 2, blockedByViewer: true),
  _hiddenSlot(3, place: 3),
  _hiddenSlot(4, place: 2, portrait: true),
  _work('L4', place: 4),
];

class _Server {
  final requests = <String>[];
  bool unblocked = false;

  /// When set, a ranking read is answered (as the server saw it when the
  /// read arrived) only once this completes.
  Completer<void>? holdRanking;

  CommunityService service() => CommunityService(
    api: CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://example.invalid',
        tokenProvider: () async => 'test-token',
        httpClient: MockClient((request) async {
          final path = request.url.path;
          requests.add('${request.method} $path');
          if (request.method == 'DELETE' && path == '/blocks/$_blockedAuthor') {
            unblocked = true;
            return http.Response('{"ok":true}', 200, headers: _headers);
          }
          if (path == '/ranking/visibility') {
            final ids = (request.url.queryParameters['ids'] ?? '').split(',');
            return http.Response(
              jsonEncode({
                'visibility': {for (final id in ids) id: true},
                'authorBlockedByViewer': [
                  if (!unblocked)
                    for (final id in ids)
                      if (id == 'B2') id,
                ],
              }),
              200,
              headers: _headers,
            );
          }
          if (path.startsWith('/ranking')) {
            final body = jsonEncode({
              'period': 'daily',
              'windowId': '20270110',
              'works': [
                for (final w in _ranking())
                  if (unblocked && w['authorBlockedByViewer'] == true)
                    ({...w}..remove('authorBlockedByViewer'))
                  else
                    w,
              ],
              'nextCursor': null,
            });
            await holdRanking?.future;
            return http.Response(body, 200, headers: _headers);
          }
          return http.Response(
            jsonEncode({'works': <Object>[], 'nextCursor': null}),
            200,
            headers: _headers,
          );
        }),
        maxGetRetries: 0,
        retryBackoff: Duration.zero,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'the ranking keeps both kinds of blocked places, on each side',
    () async {
      final server = _Server();
      final service = server.service();
      addTearDown(service.dispose);
      await service.fetchRanking(RankingPeriod.day);

      expect(service.rankedWorks.map((w) => w.id), [
        'L1',
        'P1',
        'B2',
        'ranking-hidden-3',
        'ranking-hidden-4',
        'L4',
      ]);
      // The flag teaches the block before the list of blocked users is read.
      expect(service.isAuthorBlocked(_blockedAuthor), isTrue);
      final blocked = service.byId('B2')!;
      expect(service.isBlockedPlaceholder(blocked), isTrue);
      expect(service.isBlockedWorkRevealed(blocked), isFalse);
      // Kept out of the discovery lists and the vertical mode as before.
      expect(service.isDiscoverableForViewer(blocked), isFalse);

      // The redacted slot says nothing but its side and its place.
      final hidden = service.byId('ranking-hidden-3')!;
      expect(hidden.isUnavailable, isTrue);
      expect(hidden.title, isEmpty);
      expect(hidden.authorId, isEmpty);
      expect(hidden.authorName, isEmpty);
      expect(hidden.isShort, isFalse);
      expect(service.byId('ranking-hidden-4')!.isShort, isTrue);
      expect(service.isBlockedPlaceholder(hidden), isFalse);
      expect(service.rankingPlaces['ranking-hidden-3'], 3);
      expect(service.rankingPlaces['ranking-hidden-4'], 2);
      expect(service.rankingPlaces['B2'], 2);
      expect(service.rankingPlaces['L4'], 4);

      // Each side keeps its own places, gaps and all.
      final landscape = CommunityOrientation.landscape;
      expect(
        [
          for (final w in service.rankedWorks)
            if (w.isShort == (landscape == CommunityOrientation.portrait)) w.id,
        ],
        ['L1', 'B2', 'ranking-hidden-3', 'L4'],
      );
      expect(
        [
          for (final w in service.rankedWorks)
            if (w.isShort) w.id,
        ],
        ['P1', 'ranking-hidden-4'],
      );

      // Shown for now: as long as a temporary unmute.
      service.revealBlockedWorkTemporarily('B2');
      expect(service.isBlockedPlaceholder(blocked), isFalse);
      expect(service.isBlockedWorkRevealed(blocked), isTrue);
      expect(service.isDiscoverableForViewer(blocked), isFalse);
      service.clearTemporaryUnmutes();
      expect(service.isBlockedPlaceholder(blocked), isTrue);
      service.revealBlockedWorkTemporarily('B2');
      service.hideBlockedWorkAgain('B2');
      expect(service.isBlockedPlaceholder(blocked), isTrue);

      // Unblocking shows the work as any other.
      service.revealBlockedWorkTemporarily('B2');
      await service.setAuthorBlocked(_blockedAuthor, false);
      expect(server.requests, contains('DELETE /blocks/$_blockedAuthor'));
      expect(service.isAuthorBlocked(_blockedAuthor), isFalse);
      expect(service.isBlockedPlaceholder(blocked), isFalse);
      expect(service.isBlockedWorkRevealed(blocked), isFalse);
      expect(service.isDiscoverableForViewer(blocked), isTrue);
      // A later ranking read no longer flags the author.
      await service.fetchRanking(RankingPeriod.day);
      expect(service.isAuthorBlocked(_blockedAuthor), isFalse);
    },
  );

  test(
    'a ranking read before the viewer unblocked does not block again',
    () async {
      final server = _Server()..holdRanking = Completer<void>();
      final service = server.service();
      addTearDown(service.dispose);
      // The viewer unblocks while a ranking read that still flags the author
      // is on its way.
      final pending = service.fetchRanking(RankingPeriod.day);
      await Future<void>.delayed(Duration.zero);
      expect(server.requests.single, startsWith('GET /ranking/'));
      await service.setAuthorBlocked(_blockedAuthor, false);
      server.holdRanking!.complete();
      await pending;
      expect(service.rankedWorks.map((w) => w.id), contains('B2'));
      expect(service.isAuthorBlocked(_blockedAuthor), isFalse);
    },
  );

  test(
    'the visibility check keeps a viewer-blocked work in its place',
    () async {
      final server = _Server();
      final service = server.service();
      addTearDown(service.dispose);
      await service.fetchRanking(RankingPeriod.day);
      final checked = await service.api!.rankingVisibility(['B2', 'L1']);
      expect(checked.hidden, isEmpty);
      expect(checked.authorBlockedByViewer, {'B2'});
      expect(await service.validateRankingWorkForOpen('B2'), isFalse);
      expect(service.rankedWorks.map((w) => w.id), contains('B2'));
      expect(await service.validateRankingWorkForOpen('L1'), isTrue);
    },
  );

  Future<CommunityService> openRanking(
    WidgetTester tester,
    _Server server, {
    CommunityOrientation side = CommunityOrientation.landscape,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = server.service();
    addTearDown(service.dispose);
    await service.setPlazaOrientation(side);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider<GoogleAuthService>.value(value: _SignedIn()),
          ChangeNotifierProvider<SettingsService>(
            create: (_) => SettingsService(),
          ),
          ChangeNotifierProvider<PremiumService>(
            create: (_) => PremiumService(),
          ),
          ChangeNotifierProvider<CommunityPreviewService>(
            create: (_) => CommunityPreviewService(),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CommunityScreen(),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('communityTab1')));
    await settle(tester);
    return service;
  }

  Map<String, int?> shownRanks(WidgetTester tester) => {
    for (final card in tester.widgetList<CommunityRankingWorkCard>(
      find.byType(CommunityRankingWorkCard),
    ))
      card.work.id: card.rank,
  };

  testWidgets('the stand-in keeps the place; its choices work', (tester) async {
    final server = _Server();
    final service = await openRanking(tester, server);

    // Same places on the landscape side, the gaps kept.
    expect(shownRanks(tester), {
      'L1': 1,
      'B2': 2,
      'ranking-hidden-3': 3,
      'L4': 4,
    });
    final stand = find.byKey(const ValueKey('community-ranking-card-B2'));
    expect(stand, findsOneWidget);
    expect(
      find.descendant(of: stand, matching: find.text('ブロックしたユーザーの作品です')),
      findsOneWidget,
    );
    expect(find.text('Work B2'), findsNothing);
    expect(find.text('Blocked creator'), findsNothing);
    expect(
      find.descendant(of: stand, matching: find.byIcon(Icons.block)),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('community-bookmark-B2')), findsNothing);
    // The redacted slot shows nothing about its work.
    final redacted = find.byKey(
      const ValueKey('community-ranking-card-ranking-hidden-3'),
    );
    expect(
      find.descendant(of: redacted, matching: find.text('この作品は削除または非公開です')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('communityRankingMenu-ranking-hidden-3')),
      findsNothing,
    );

    // Tap: the choices. Cancel changes nothing.
    await tester.tap(stand);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('communityBlockedWorkChoices')),
      findsOneWidget,
    );
    expect(find.text('ブロックしたユーザーの作品を表示しますか？'), findsOneWidget);
    expect(find.text('一時的に表示する'), findsOneWidget);
    expect(find.text('ブロックを解除'), findsOneWidget);
    await tester.tap(find.byKey(const Key('communityBlockedWorkCancel')));
    await tester.pumpAndSettle();
    expect(find.text('Work B2'), findsNothing);

    // Shown for now: the card shows the work, its author and bookmark stay
    // closed, and tapping it says why it does not open.
    await tester.tap(stand);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('communityBlockedWorkReveal')));
    await tester.pumpAndSettle();
    expect(find.text('Work B2'), findsOneWidget);
    expect(find.text('ブロックしたユーザーの作品です'), findsNothing);
    expect(find.byKey(const ValueKey('community-bookmark-B2')), findsNothing);
    expect(shownRanks(tester)['B2'], 2);
    final requestsBefore = server.requests.length;
    await tester.tap(find.text('Work B2'));
    await tester.pumpAndSettle();
    expect(find.text('ブロックしたユーザーの作品は開けません'), findsOneWidget);
    // Nothing was asked of the server and no preview opened.
    expect(server.requests.length, requestsBefore);
    final preview = tester
        .element(find.byType(CommunityScreen))
        .read<CommunityPreviewService>();
    expect(preview.work, isNull);

    // The menu hides it again.
    await tester.tap(find.byKey(const ValueKey('communityRankingMenu-B2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('この作品を非表示にする').last);
    await tester.pumpAndSettle();
    expect(find.text('Work B2'), findsNothing);
    expect(service.isBlockedPlaceholder(service.byId('B2')!), isTrue);

    // Unblock from the choices, with the usual confirmation.
    await tester.tap(stand);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('communityBlockedWorkUnblock')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'ブロックを解除'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'ブロックを解除'));
    await settle(tester);
    expect(server.unblocked, isTrue);
    expect(find.text('Work B2'), findsOneWidget);
    expect(find.text('Blocked creator'), findsOneWidget);
    expect(find.byKey(const ValueKey('community-bookmark-B2')), findsOneWidget);
    expect(shownRanks(tester)['B2'], 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving the ranking tab hides the work shown for now', (
    tester,
  ) async {
    final server = _Server();
    final service = await openRanking(tester, server);
    service.revealBlockedWorkTemporarily('B2');
    await tester.pumpAndSettle();
    expect(find.text('Work B2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('communityTab0')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('communityTab1')));
    await settle(tester);
    expect(find.text('Work B2'), findsNothing);
    expect(find.text('ブロックしたユーザーの作品です'), findsOneWidget);
  });

  testWidgets('the portrait side keeps its redacted place', (tester) async {
    final server = _Server();
    await openRanking(tester, server, side: CommunityOrientation.portrait);
    expect(shownRanks(tester), {'P1': 1, 'ranking-hidden-4': 2});
    expect(find.text('ブロックしたユーザーの作品です'), findsNothing);
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}
