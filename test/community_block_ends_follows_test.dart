import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Blocking ends the follows between the two accounts both ways on the
/// server (owner decision 2026-12-04, 「ブロックしたらフォローも外して。」).
/// The app drops the follow at once and reads both accounts' counts again,
/// so no screen keeps showing the old follow state or counts.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const headers = {'content-type': 'application/json; charset=utf-8'};

  test(
    'blocking a followed author drops the follow and re-reads both counts',
    () async {
      // The server: "me" follows "fav" and "fav" follows "me".
      final following = <String>{'fav'};
      final counts = <String, Map<String, int>>{
        'me': {'followerCount': 1, 'followingCount': 1},
        'fav': {'followerCount': 1, 'followingCount': 1},
      };
      final calls = <String>[];
      final client = MockClient((request) async {
        final path = Uri.decodeFull(request.url.path);
        calls.add('${request.method} $path');
        Object body = <String, Object>{};
        if (request.method == 'POST' && path == '/blocks') {
          // What the server does: both follows end, both counts go down.
          following.clear();
          counts['me'] = {'followerCount': 0, 'followingCount': 0};
          counts['fav'] = {'followerCount': 0, 'followingCount': 0};
          return http.Response('{"ok":true}', 201, headers: headers);
        }
        final segments = path.split('/').where((s) => s.isNotEmpty).toList();
        if (path == '/works/latest') {
          body = {'works': <Object>[]};
        } else if (path == '/me/works') {
          body = {'authorId': 'me', 'works': <Object>[]};
        } else if (path == '/me/social') {
          body = {
            'userId': 'me',
            'bookmarks': <Object>[],
            'reposts': <Object>[],
            'following': [...following],
          };
        } else if (segments.length == 3 && segments.first == 'users') {
          body = switch (segments[2]) {
            'following' => {
              'following': [
                for (final id in following)
                  {'niarimUserId': id, 'channelName': 'Channel $id'},
              ],
              'nextCursor': null,
            },
            'social-counts' => counts[segments[1]] ?? const {},
            'works' => {'works': <Object>[]},
            'reposts' => {
              'userId': segments[1],
              'reposts': <Object>[],
              'nextCursor': null,
            },
            'bookmarks' => {'works': <Object>[], 'nextCursor': null},
            _ => <String, Object>{},
          };
        }
        return http.Response(jsonEncode(body), 200, headers: headers);
      });
      final service = CommunityService(
        api: CommunityApi(
          NiarimApiClient(
            baseUrl: 'https://example.invalid',
            httpClient: client,
            tokenProvider: () async => 'token',
            maxGetRetries: 0,
            retryBackoff: Duration.zero,
          ),
        ),
      );
      addTearDown(service.dispose);
      await service.contentFiltersReady;
      await service.loadOwnWorks();
      expect(await service.loadSocial(), isTrue);
      await service.refreshFollowerCount('me');
      await service.refreshFollowerCount('fav');
      expect(service.isFavoriteAuthor('fav'), isTrue);
      expect(service.followerCountOf('fav'), 1);
      expect(service.followerCountOf('me'), 1);
      expect(service.followingCountOf('me'), 1);

      calls.clear();
      await service.setAuthorBlocked('fav', true);
      // At once, before any reload finishes.
      expect(service.isFavoriteAuthor('fav'), isFalse);
      expect(service.followingCountOf('me'), 0);
      // Then both accounts' counts come from the server again.
      await pumpEventQueue();
      expect(calls, contains('GET /users/fav/social-counts'));
      expect(calls, contains('GET /users/me/social-counts'));
      expect(service.followerCountOf('fav'), 0);
      expect(service.followerCountOf('me'), 0);
      expect(service.favoriteAuthorIds, isEmpty);

      // Unblocking does not bring the follow back.
      await service.setAuthorBlocked('fav', false);
      await pumpEventQueue();
      expect(service.isFavoriteAuthor('fav'), isFalse);
    },
  );
}
