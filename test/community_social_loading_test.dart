import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response reply(Object body, {int status = 200}) =>
    http.Response(jsonEncode(body), status);
CommunityService serviceFor(MockClient client) => CommunityService(
  api: CommunityApi(
    NiarimApiClient(
      baseUrl: 'https://example.invalid',
      httpClient: client,
      tokenProvider: () async => 'fixture',
      maxGetRetries: 0,
    ),
  ),
);

/// What `GET /me/social` answers: the IDs only.
Map<String, Object> social({
  List<String> bookmarks = const [],
  List<String> following = const [],
}) => {
  'userId': 'owner',
  'bookmarks': bookmarks,
  'reposts': <Object>[],
  'following': following,
};
final work = {
  'workId': 'saved',
  'authorId': 'other',
  'title': 'Saved fixture',
  'postedAt': '2026-10-22T00:00:00Z',
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'concurrent social reloads share one request and loading lifecycle',
    () async {
      final held = Completer<http.Response>();
      final started = Completer<void>();
      var calls = 0;
      final service = serviceFor(
        MockClient((r) async {
          if (r.url.path == '/me/social') {
            calls++;
            started.complete();
            return held.future;
          }
          // The following feed now reads the viewer as one of its authors,
          // so the feed pages must answer too.
          if (r.url.path == '/users/owner/works') {
            return reply({'works': []});
          }
          if (r.url.path == '/users/owner/reposts') {
            return reply({'reposts': []});
          }
          return reply({'error': 'not expected'}, status: 404);
        }),
      );
      addTearDown(service.dispose);
      await service.contentFiltersReady;
      service.setCurrentUserId('owner');
      final first = service.loadSocial();
      await started.future;
      final second = service.loadSocial();
      expect(service.isSocialLoading, isTrue);
      expect(service.hasLoadedSocial, isFalse);
      expect(calls, 1);
      held.complete(reply(social()));
      expect(await first, isTrue);
      expect(await second, isTrue);
      expect(calls, 1);
      expect(service.isSocialLoading, isFalse);
      expect(service.hasLoadedSocial, isTrue);
      expect(service.socialError, isNull);
    },
  );
  test(
    'failed refresh keeps cached bookmarks and successful retry clears its error',
    () async {
      var fail = false;
      final service = serviceFor(
        MockClient((r) async {
          if (fail) return reply({'error': 'unavailable'}, status: 503);
          if (r.url.path == '/me/social') {
            return reply(social(bookmarks: ['saved']));
          }
          if (r.url.path.endsWith('/bookmarks')) {
            return reply({
              'works': [work],
              'nextCursor': null,
            });
          }
          // The following feed now reads the viewer as one of its authors,
          // so the feed pages must answer too.
          if (r.url.path == '/users/owner/works') {
            return reply({'works': []});
          }
          if (r.url.path == '/users/owner/reposts') {
            return reply({'reposts': []});
          }
          return reply({'error': 'not expected'}, status: 404);
        }),
      );
      addTearDown(service.dispose);
      await service.contentFiltersReady;
      service.setCurrentUserId('owner');
      expect(await service.loadSocial(), isTrue);
      expect(await service.loadMoreBookmarks(), isTrue);
      fail = true;
      expect(await service.loadSocial(), isFalse);
      expect(await service.refreshViewerBookmarks(), isFalse);
      expect(service.bookmarkedIds, {'saved'});
      expect(service.bookmarkedWorksForViewer.single.id, 'saved');
      expect(service.socialError, isNotNull);
      expect(service.bookmarkPageError, isNotNull);
      expect(service.isSocialLoading, isFalse);
      expect(service.isLoadingBookmarks, isFalse);
      fail = false;
      expect(await service.loadSocial(), isTrue);
      expect(await service.refreshViewerBookmarks(), isTrue);
      expect(service.socialError, isNull);
      expect(service.bookmarkPageError, isNull);
      expect(service.bookmarkedIds, {'saved'});
      expect(service.bookmarkedWorksForViewer.single.id, 'saved');
    },
  );
  test(
    'a reply without the lists keeps what the app knows and is an error',
    () async {
      var broken = false;
      final service = serviceFor(
        MockClient((r) async {
          if (r.url.path == '/me/social') {
            return broken
                ? reply({'userId': 'owner', 'bookmarks': []})
                : reply(social(bookmarks: ['saved']));
          }
          // The following feed now reads the viewer as one of its authors,
          // so the feed pages must answer too.
          if (r.url.path == '/users/owner/works') {
            return reply({'works': []});
          }
          if (r.url.path == '/users/owner/reposts') {
            return reply({'reposts': []});
          }
          return reply({'error': 'not expected'}, status: 404);
        }),
      );
      addTearDown(service.dispose);
      await service.contentFiltersReady;
      service.setCurrentUserId('owner');
      expect(await service.loadSocial(), isTrue);
      broken = true;
      expect(await service.loadSocial(), isFalse);
      expect(service.socialError, isNotNull);
      expect(service.bookmarkedIds, {'saved'});
    },
  );
  test(
    'old account failure cannot end the new account loading state',
    () async {
      final old = Completer<http.Response>(), next = Completer<http.Response>();
      var started = 0;
      final service = serviceFor(
        MockClient((r) async {
          if (r.url.path == '/me/social') {
            started++;
            return started == 1 ? old.future : next.future;
          }
          // The following feed now reads the viewer as one of its authors,
          // so the feed pages must answer too.
          if (r.url.path == '/users/new/works') {
            return reply({'works': []});
          }
          if (r.url.path == '/users/new/reposts') {
            return reply({'reposts': []});
          }
          return reply({'error': 'not expected'}, status: 404);
        }),
      );
      addTearDown(service.dispose);
      await service.contentFiltersReady;
      service.setCurrentUserId('old');
      final first = service.loadSocial();
      await Future<void>.delayed(Duration.zero);
      expect(started, 1);
      service.forgetOwner();
      service.setCurrentUserId('new');
      final second = service.loadSocial();
      await Future<void>.delayed(Duration.zero);
      expect(started, 2);
      old.complete(reply({'error': 'unavailable'}, status: 503));
      expect(await first, isFalse);
      expect(service.isSocialLoading, isTrue);
      expect(service.hasLoadedSocial, isFalse);
      expect(service.socialError, isNull);
      next.complete(reply(social()));
      expect(await second, isTrue);
      expect(service.isSocialLoading, isFalse);
    },
  );
  test(
    'following-feed failure is deferred until the user opens that tab',
    () async {
      final service = serviceFor(
        MockClient((r) async {
          if (r.url.path == '/me/social') {
            return reply(social(bookmarks: ['saved'], following: ['author']));
          }
          return reply({'error': 'feed unavailable'}, status: 503);
        }),
      );
      addTearDown(service.dispose);
      await service.contentFiltersReady;
      service.setCurrentUserId('owner');
      expect(await service.loadSocial(), isTrue);
      expect(service.lastError, isNull);
      expect(service.hasLoadedSocial, isTrue);
      expect(service.socialError, isNull);
      expect(service.bookmarkedIds, {'saved'});
      expect(service.favoriteAuthorIds, {'author'});
      // No followed-author pages are read until the user opens that tab.
      expect(await service.refreshFollowingFeed(), isFalse);
      expect(service.lastError, isNotNull);
      expect(service.bookmarkedIds, {'saved'});
    },
  );
}
