// A work by an author the viewer blocked keeps its place in the ranking as a
// stand-in card (owner decision, 2026-12-04: 「作者をブロックした時も作品
// ミュートみたいな感じでランキングは詰めずに専用表示するようにして一時表示
// などの選択もできるようにしてくださいね」). Tapping it offers to show it for
// now, to unblock the author or to cancel. A work shown for now opens read
// only (owner decision, 2026-12-04: 「見るだけ開ける（おすすめ）」): the video,
// description and comments are there, every action the block forbids is not,
// and unblocking from the note makes the screen whole. A work by an author who
// blocked the viewer stays a redacted slot that reveals nothing and keeps its
// place too; it reads as any other unavailable slot (「この作品は表示できません」
// with the note naming the possible causes).
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_orientation.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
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
  'tags': blockedByViewer ? ['walk'] : <String>[],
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

  /// Every request with its query, to see the read-only flag.
  final urls = <String>[];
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
          urls.add(
            '${request.method} ${request.url.path}?${request.url.query}',
          );
          // The work opened read only: the server answers only when asked
          // with the flag, and only while the viewer still blocks the author
          // (blocked-author-read-only.test.ts in the backend).
          final readOnly =
              request.url.queryParameters['blockedAuthor'] == 'view';
          final blockedNow = !unblocked;
          if (path == '/works/B2/playback-status') {
            return http.Response(
              jsonEncode(
                blockedNow && !readOnly
                    ? {'status': 'unavailable'}
                    : {
                        'status': 'available',
                        'viewCount': 5,
                        if (blockedNow) 'authorBlockedByViewer': true,
                      },
              ),
              200,
              headers: _headers,
            );
          }
          if (path == '/works/B2/metadata' ||
              path == '/works/B2/youtube-comments') {
            if (blockedNow && !readOnly) {
              return http.Response(
                '{"error":"Not found"}',
                404,
                headers: _headers,
              );
            }
            return http.Response(
              jsonEncode(
                path.endsWith('/metadata')
                    ? {
                        'title': 'Work B2',
                        'description': 'Drawn on a rainy day',
                        if (blockedNow) 'authorBlockedByViewer': true,
                      }
                    : {
                        'comments': [
                          {
                            'author': 'A viewer',
                            'avatar': '',
                            'text': 'Lovely walk cycle',
                          },
                        ],
                        'nextCursor': null,
                        'unavailable': false,
                        if (blockedNow) 'authorBlockedByViewer': true,
                      },
              ),
              200,
              headers: _headers,
            );
          }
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
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const CommunityScreen()),
        GoRoute(
          path: '/community/work/:id',
          builder: (_, state) =>
              CommunityWorkDetailScreen(workId: state.pathParameters['id']!),
        ),
      ],
    );
    addTearDown(router.dispose);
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
        child: MaterialApp.router(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('communityTab1')));
    await settle(tester);
    return service;
  }

  /// A button (not a count) showing [icon].
  Finder button(IconData icon) => find.ancestor(
    of: find.byIcon(icon),
    matching: find.byWidgetPredicate(
      (w) => w is ButtonStyleButton || w is IconButton,
    ),
  );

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
    // The redacted slot shows nothing about its work, and reads as any
    // other work that cannot be shown: the same line and the same note
    // naming the possible causes without saying which.
    final redacted = find.byKey(
      const ValueKey('community-ranking-card-ranking-hidden-3'),
    );
    expect(
      find.descendant(of: redacted, matching: find.text('この作品は表示できません')),
      findsOneWidget,
    );
    final note = find.descendant(
      of: redacted,
      matching: find.byKey(const Key('communityUnavailableNote')),
    );
    expect(note, findsOneWidget);
    expect(tester.widget<Text>(note).data, '削除・非公開・ブロックのいずれかが原因です');
    expect(find.text('この作品は削除または非公開です'), findsNothing);
    expect(
      find.byKey(const ValueKey('communityRankingMenu-ranking-hidden-3')),
      findsNothing,
    );
    // The stand-in for a work the viewer blocked says so; it has no note.
    expect(
      find.descendant(
        of: stand,
        matching: find.byKey(const Key('communityUnavailableNote')),
      ),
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

    // Shown for now: the card shows the work; its author and bookmark stay
    // closed.
    await tester.tap(stand);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('communityBlockedWorkReveal')));
    await tester.pumpAndSettle();
    expect(find.text('Work B2'), findsOneWidget);
    expect(find.text('ブロックしたユーザーの作品です'), findsNothing);
    expect(find.byKey(const ValueKey('community-bookmark-B2')), findsNothing);
    expect(shownRanks(tester)['B2'], 2);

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

  testWidgets(
    'a work shown for now opens read only; unblocking there makes it whole',
    (tester) async {
      final server = _Server();
      final service = await openRanking(tester, server);
      final stand = find.byKey(const ValueKey('community-ranking-card-B2'));
      await tester.tap(stand);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('communityBlockedWorkReveal')));
      await tester.pumpAndSettle();
      final before = server.urls.length;

      // Tapping the work opens its detail, read only.
      await tester.tap(find.text('Work B2'));
      await settle(tester);
      expect(find.byType(CommunityWorkDetailScreen), findsOneWidget);
      expect(service.opensBlockedAuthorWorkReadOnly('B2'), isTrue);
      final readOnlyNote = find.byKey(
        const Key('communityDetailBlockedReadOnlyNote'),
      );
      expect(readOnlyNote, findsOneWidget);
      final unblock = find.byKey(
        const Key('communityDetailBlockedReadOnlyUnblock'),
      );
      expect(unblock, findsOneWidget);
      // The video plays here, not handed down to the mini player.
      expect(find.byKey(const Key('communityDetailPlayer')), findsOneWidget);
      expect(find.byKey(const Key('communityDetailSwipeToMini')), findsNothing);
      expect(find.text('Drawn on a rainy day'), findsOneWidget);
      // Nothing the block forbids is offered.
      expect(button(Icons.bookmark_border), findsNothing);
      expect(button(Icons.repeat), findsNothing);
      expect(button(Icons.person_add_alt_1), findsNothing);
      expect(find.text('タグを追加'), findsNothing);
      expect(find.text('ミュートする'), findsNothing);
      expect(find.text('ブロックする'), findsNothing);
      // The tag is a plain label, not a button.
      final tag = find.byKey(const ValueKey('communityDetailTag-walk'));
      expect(tag, findsOneWidget);
      expect(tester.widget(tag), isA<Chip>());
      // Reporting and watching on YouTube stay.
      expect(find.text('通報'), findsOneWidget);
      // The YouTube button label shortens with width; its tooltip always
      // carries the full name.
      expect(find.byTooltip('YouTubeでみる'), findsOneWidget);
      // The author's name is not a link to their page.
      await tester.tap(find.text('Blocked creator'));
      await tester.pumpAndSettle();
      expect(find.byType(CommunityWorkDetailScreen), findsOneWidget);

      // The comments read with the flag too.
      final comments = find.byKey(
        const Key('communityYoutubeCommentsExpansion'),
      );
      await tester.ensureVisible(comments);
      await tester.pumpAndSettle();
      await tester.tap(comments);
      await settle(tester);
      expect(find.text('Lovely walk cycle'), findsOneWidget);

      final asked = server.urls.sublist(before);
      for (final route in ['playback-status', 'metadata', 'youtube-comments']) {
        final reads = asked.where((u) => u.contains('/works/B2/$route'));
        expect(reads, isNotEmpty, reason: route);
        for (final read in reads) {
          expect(read, startsWith('GET '), reason: read);
          expect(read, contains('blockedAuthor=view'), reason: read);
        }
      }
      // Nothing was written, and no error was shown.
      expect(
        asked.where((u) => !u.startsWith('GET ')),
        isEmpty,
        reason: asked.join('\n'),
      );
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);

      // Unblocking from the note, with the usual confirmation, makes the
      // screen whole.
      await tester.ensureVisible(unblock);
      await tester.pumpAndSettle();
      await tester.tap(unblock);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'ブロックを解除'));
      await settle(tester);
      expect(server.unblocked, isTrue);
      expect(find.byType(CommunityWorkDetailScreen), findsOneWidget);
      expect(readOnlyNote, findsNothing);
      // Once the block is lifted, the detail player regains its normal swipe-to-mini affordance.
      expect(
        find.byKey(const Key('communityDetailSwipeToMini')),
        findsOneWidget,
      );
      expect(button(Icons.bookmark_border), findsWidgets);
      expect(button(Icons.repeat), findsWidgets);
      expect(button(Icons.person_add_alt_1), findsWidgets);
      expect(find.text('タグを追加'), findsOneWidget);
      expect(find.text('ブロックする'), findsOneWidget);
      expect(tester.widget(tag), isA<ActionChip>());
      expect(tester.takeException(), isNull);
    },
  );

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
    // Not shown for now, the detail does not open on its own: the server
    // answers without the flag that the work cannot be played.
    expect(service.opensBlockedAuthorWorkReadOnly('B2'), isFalse);
  });

  testWidgets('the portrait side keeps its redacted place', (tester) async {
    final server = _Server();
    await openRanking(tester, server, side: CommunityOrientation.portrait);
    expect(shownRanks(tester), {'P1': 1, 'ranking-hidden-4': 2});
    expect(find.text('ブロックしたユーザーの作品です'), findsNothing);
    expect(find.text('この作品は表示できません'), findsOneWidget);
    expect(find.byKey(const Key('communityUnavailableNote')), findsOneWidget);
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}
