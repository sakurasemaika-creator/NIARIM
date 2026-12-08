import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object> work(String id, String author) => {
  'workId': id,
  'authorId': author,
  'title': 'Bookmark fixture $id',
  'postedAt': '2026-10-21T00:00:00Z',
  'isNiarimPublished': true,
};

http.Response jsonReply(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

CommunityService serviceFor(MockClient client) => CommunityService(
  api: CommunityApi(
    NiarimApiClient(
      baseUrl: 'https://example.invalid',
      httpClient: client,
      tokenProvider: () async => 'bookmark-owner-token',
      maxGetRetries: 0,
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'the signed-in user reads their own saved works from /me/bookmarks',
    () async {
      final requests = <http.Request>[];
      final service = serviceFor(
        MockClient((request) async {
          requests.add(request);
          if (request.url.path == '/me/bookmarks') {
            return jsonReply({
              'userId': 'owner',
              'works': [work('saved-work', 'creator')],
              'nextCursor': null,
            });
          }
          return jsonReply({'error': 'unexpected request'}, status: 404);
        }),
      );
      addTearDown(service.dispose);
      await service.contentFiltersReady;
      service.setCurrentUserId('owner');

      expect(await service.refreshViewerBookmarks(), isTrue);
      expect(service.bookmarkedWorksForViewer.map((entry) => entry.id), [
        'saved-work',
      ]);
      expect(requests.map((request) => request.url.path), ['/me/bookmarks']);
      expect(requests.single.method, 'GET');
    },
  );

  test(
    'bookmark list state is held in memory and refreshed from the server',
    () async {
      var requestCount = 0;
      final service = serviceFor(
        MockClient((request) async {
          if (request.url.path == '/me/bookmarks') {
            requestCount++;
            return jsonReply({
              'userId': 'owner',
              'works': [work('saved-work', 'creator')],
              'nextCursor': null,
            });
          }
          return jsonReply({'error': 'unexpected request'}, status: 404);
        }),
      );
      addTearDown(service.dispose);
      await service.contentFiltersReady;
      service.setCurrentUserId('owner');

      expect(service.bookmarkedIds, isEmpty);
      expect(await service.refreshViewerBookmarks(), isTrue);
      expect(service.isBookmarked('saved-work'), isTrue);
      expect(requestCount, 1);

      // A new service/account session gets its state from the authenticated
      // server endpoint; no saved bookmark IDs are restored from preferences.
      service.setCurrentUserId(null);
      expect(service.bookmarkedIds, isEmpty);
    },
  );
}
