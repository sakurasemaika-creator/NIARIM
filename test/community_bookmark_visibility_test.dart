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
      tokenProvider: () async => 'bookmark-visibility-token',
      maxGetRetries: 0,
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test("a public author's bookmark page is loaded into its profile list", () async {
    final requests = <http.Request>[];
    final service = serviceFor(MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/users/author/works') {
        return jsonReply({
          'authorId': 'author',
          'bookmarksPublic': true,
          'works': [],
          'nextCursor': null,
        });
      }
      if (request.url.path == '/users/author/bookmarks') {
        return jsonReply({
          'userId': 'author',
          'bookmarksPublic': true,
          'works': [work('saved-work', 'creator')],
          'nextCursor': null,
        });
      }
      return jsonReply({'error': 'unexpected request'}, status: 404);
    }));
    addTearDown(service.dispose);
    await service.contentFiltersReady;
    service.setCurrentUserId('viewer');

    expect(await service.refreshAuthorWorks('author'), isTrue);
    expect(service.authorBookmarksPublicOf('author'), isTrue);
    expect(await service.refreshAuthorBookmarks('author'), isTrue);
    expect(
      service.bookmarkedWorksOf('author').map((entry) => entry.id),
      ['saved-work'],
    );
    expect(
      requests.where((request) => request.url.path == '/users/author/bookmarks'),
      hasLength(1),
    );
  });

  test("a private author's bookmarks are not requested or displayed", () async {
    var bookmarkRequests = 0;
    final service = serviceFor(MockClient((request) async {
      if (request.url.path == '/users/private/works') {
        return jsonReply({
          'authorId': 'private',
          'bookmarksPublic': false,
          'works': [],
          'nextCursor': null,
        });
      }
      if (request.url.path == '/users/private/bookmarks') {
        bookmarkRequests++;
      }
      return jsonReply({'error': 'unexpected request'}, status: 404);
    }));
    addTearDown(service.dispose);
    await service.contentFiltersReady;
    service.setCurrentUserId('viewer');

    expect(await service.refreshAuthorWorks('private'), isTrue);
    expect(service.authorBookmarksPublicOf('private'), isFalse);
    expect(await service.refreshAuthorBookmarks('private'), isFalse);
    expect(service.bookmarkedWorksOf('private'), isEmpty);
    expect(bookmarkRequests, 0);
  });

  test('a forbidden fetch clears a previously public bookmark collection', () async {
    var bookmarkRequests = 0;
    final service = serviceFor(MockClient((request) async {
      if (request.url.path == '/users/author/works') {
        return jsonReply({
          'authorId': 'author',
          'bookmarksPublic': true,
          'works': [],
          'nextCursor': null,
        });
      }
      if (request.url.path == '/users/author/bookmarks') {
        bookmarkRequests++;
        return jsonReply({'error': 'private'}, status: 403);
      }
      return jsonReply({'error': 'unexpected request'}, status: 404);
    }));
    addTearDown(service.dispose);
    await service.contentFiltersReady;
    service.setCurrentUserId('viewer');

    expect(await service.refreshAuthorWorks('author'), isTrue);
    expect(service.authorBookmarksPublicOf('author'), isTrue);
    expect(await service.refreshAuthorBookmarks('author'), isFalse);
    expect(bookmarkRequests, 1);
    expect(service.authorBookmarksPublicOf('author'), isFalse);
    expect(service.bookmarkedWorksOf('author'), isEmpty);
    expect(service.hasLoadedAuthorBookmarks('author'), isFalse);
  });

  test('the visibility switch sends the owner preference to the backend', () async {
    http.Request? savedRequest;
    final service = serviceFor(MockClient((request) async {
      savedRequest = request;
      return jsonReply({'bookmarksPublic': true});
    }));
    addTearDown(service.dispose);
    await service.contentFiltersReady;
    service.setCurrentUserId('owner');

    expect(await service.setBookmarkVisibility(true), isTrue);
    expect(service.authorBookmarksPublicOf('owner'), isTrue);
    expect(savedRequest?.method, 'POST');
    expect(savedRequest?.url.path, '/me/bookmarks-visibility');
    expect(
      jsonDecode(savedRequest!.body),
      {'bookmarksPublic': true},
    );
  });
}
