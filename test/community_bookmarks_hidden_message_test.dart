import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_author_works_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 自分の作者ページの「ブックマーク」タブで、ブックマークはあるのに出せる
/// 作品が無い（まだ読み込めていない・今は公開されていない）ときは、
/// 「ブックマークした作品がありません」と言わない（DISC008）。
void main() {
  Future<CommunityService> open(
    WidgetTester tester, {
    CommunityService? suppliedService,
    String? currentUserId,
    String authorId = kDummySelfAuthorId,
    String authorName = 'me',
  }) async {
    SharedPreferences.setMockInitialValues({});
    final service = suppliedService ?? CommunityService();
    await service.contentFiltersReady;
    if (currentUserId != null) service.setCurrentUserId(currentUserId);
    final auth = GoogleAuthService();
    await auth.init();
    addTearDown(service.dispose);
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: service),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => PremiumService()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityAuthorWorksScreen(
            authorId: authorId,
            authorName: authorName,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return service;
  }

  Future<void> openBookmarksTab(WidgetTester tester) async {
    final l10n = lookupAppLocalizations(const Locale('ja'));
    await tester.tap(find.text(l10n.communityAuthorTabBookmarks));
    await tester.pumpAndSettle();
  }

  testWidgets(
    "another author's profile never shows the signed-in user's bookmarks",
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final privateAuthor = 'N${List.filled(32, "b").join()}';
      final requests = <http.Request>[];
      final service = CommunityService(
        api: CommunityApi(
          NiarimApiClient(
            baseUrl: 'https://example.invalid',
            httpClient: MockClient((request) async {
              requests.add(request);
              if (request.url.path == '/users/$privateAuthor/works') {
                return http.Response(
                  jsonEncode({
                    'authorId': privateAuthor,
                    'works': [],
                    'nextCursor': null,
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }
              if (request.url.path == '/users/$privateAuthor/social-counts') {
                return http.Response(
                  jsonEncode({'followerCount': 0, 'followingCount': 0}),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }
              return http.Response(
                jsonEncode({'error': 'unexpected request'}),
                404,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }),
            tokenProvider: () async => 'bookmark-owner-token',
            maxGetRetries: 0,
          ),
        ),
      );
      service.setCurrentUserId('N${List.filled(32, "a").join()}');

      await open(
        tester,
        suppliedService: service,
        authorId: privateAuthor,
        authorName: 'private author',
      );

      final l10n = lookupAppLocalizations(const Locale('ja'));
      expect(
        tester
            .widgetList<Tab>(find.byType(Tab))
            .map((tab) => tab.text)
            .toList(),
        [l10n.communityAuthorTabWorks, l10n.communityAuthorTabReposts],
      );
      expect(find.text(l10n.communityAuthorTabBookmarks), findsNothing);
      expect(
        requests.where(
          (request) => request.url.path == '/users/$privateAuthor/works',
        ),
        hasLength(1),
      );
      expect(
        requests.where(
          (request) => request.url.path == '/users/$privateAuthor/bookmarks',
        ),
        isEmpty,
      );
      expect(
        requests.where((request) => request.url.path == '/me/bookmarks'),
        isEmpty,
      );
    },
  );

  testWidgets('no bookmarks: says there are none', (tester) async {
    final service = await open(tester);
    expect(service.bookmarkedIds, isEmpty);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(
      tester.widgetList<Tab>(find.byType(Tab)).map((tab) => tab.text).toList(),
      [
        l10n.communityAuthorTabWorks,
        l10n.communityAuthorTabReposts,
        l10n.communityAuthorTabBookmarks,
      ],
    );
    await openBookmarksTab(tester);
    expect(find.text(l10n.communityBookmarksEmptyMessage), findsOneWidget);
    expect(find.text(l10n.communityBookmarksHiddenMessage), findsNothing);
  });

  testWidgets(
    'the private bookmarks tab fetches one page and loads the next on button tap',
    (tester) async {
      const owner = 'Naaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      Map<String, Object?> bookmarkWork(int i) => {
        'workId': 'saved-${i.toString().padLeft(3, "0")}',
        'authorId': 'creator',
        'channelName': 'creator',
        'channelAvatarUrl': '',
        'title': 'Saved work $i',
        'postedAt': '2026-12-08T00:00:00Z',
        'youtubeUrl': 'https://www.youtube.com/watch?v=00000000000',
        'thumbnailUrl': '',
        'bookmarkCount': 0,
        'repostCount': 0,
        'isShort': false,
        'tags': <String>[],
        'lockedTags': <String>[],
        'isNiarimPublished': true,
        'containsGenerativeAiImageOrVideo': false,
      };
      final requests = <http.Request>[];
      final service = CommunityService(
        api: CommunityApi(
          NiarimApiClient(
            baseUrl: 'https://example.invalid',
            httpClient: MockClient((request) async {
              requests.add(request);
              if (request.url.path == '/users/$owner/works') {
                return http.Response(
                  jsonEncode({'works': [], 'nextCursor': null}),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }
              if (request.url.path == '/users/$owner/social-counts') {
                return http.Response(
                  jsonEncode({'followerCount': 0, 'followingCount': 0}),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }
              if (request.url.path == '/me/bookmarks') {
                final cursor = request.url.queryParameters['cursor'];
                final page = cursor == null
                    ? List.generate(25, (i) => bookmarkWork(i))
                    : [bookmarkWork(25)];
                return http.Response(
                  jsonEncode({
                    'userId': owner,
                    'works': page,
                    'nextCursor': cursor == null ? 'next-page' : null,
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }
              return http.Response(
                jsonEncode({'error': 'unexpected request'}),
                404,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }),
            tokenProvider: () async => 'bookmark-owner-token',
            maxGetRetries: 0,
          ),
        ),
      );
      await open(
        tester,
        suppliedService: service,
        currentUserId: owner,
        authorId: owner,
        authorName: 'me',
      );
      await openBookmarksTab(tester);

      expect(
        requests.where((r) => r.url.path == '/me/bookmarks'),
        hasLength(1),
      );
      expect(service.bookmarkedWorksForViewer, hasLength(25));
      expect(service.hasMoreBookmarks, isTrue);
      expect(
        find.byKey(const Key('communityAuthorBookmarksLoadNextPage')),
        findsOneWidget,
      );

      final loadNext = find.byKey(
        const Key('communityAuthorBookmarksLoadNextPage'),
      );
      await tester.ensureVisible(loadNext);
      await tester.pumpAndSettle();
      await tester.tap(loadNext);
      await tester.pumpAndSettle();

      final bookmarkRequests = requests
          .where((r) => r.url.path == '/me/bookmarks')
          .toList();
      expect(bookmarkRequests, hasLength(2));
      expect(bookmarkRequests.first.url.queryParameters['cursor'], isNull);
      expect(bookmarkRequests.last.url.queryParameters['cursor'], 'next-page');
      expect(service.bookmarkedWorksForViewer, hasLength(26));
      expect(service.hasMoreBookmarks, isFalse);
      expect(
        find.byKey(const Key('communityAuthorBookmarksLoadNextPage')),
        findsNothing,
      );
    },
  );

  testWidgets('bookmarks whose works cannot be displayed: explains why', (
    tester,
  ) async {
    final service = await open(tester);
    // まだ読み込まれていない、削除済み等の作品のブックマーク。
    // ブックマークは手元へすぐ反映する（接続先の無いビルドでは送信の完了を
    // 待たない）。
    const missing = 'work-not-loaded';
    unawaited(service.toggleBookmark(missing));
    await tester.pumpAndSettle();
    expect(service.bookmarkedIds, contains(missing));
    expect(service.bookmarkedWorksOf(kDummySelfAuthorId), isEmpty);
    await openBookmarksTab(tester);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l10n.communityBookmarksHiddenMessage), findsOneWidget);
    expect(find.text(l10n.communityBookmarksEmptyMessage), findsNothing);
  });
}
