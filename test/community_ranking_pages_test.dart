import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The ranking is a live list read in pages. A work that rises from the next
/// page while the reader scrolls is returned again on that page: it keeps its
/// first place instead of showing twice (two cards with the same key).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const headers = {'content-type': 'application/json; charset=utf-8'};

  Map<String, dynamic> workJson(String id, int periodCount) => {
    'workId': id,
    'authorId': 'author_$id',
    'channelName': 'Author',
    'title': 'Work $id',
    'postedAt': '2027-01-10T12:00:00.000Z',
    'youtubeUrl': 'https://www.youtube.com/watch?v=$id',
    'thumbnailUrl': 'https://example.invalid/t.jpg',
    'viewCount': 0,
    'likeCount': 0,
    'commentCount': 0,
    'bookmarkCount': periodCount,
    'periodBookmarkCount': periodCount,
    'repostCount': 0,
    'isShort': false,
    'tags': <String>[],
    'lockedTags': <String>[],
    'isNiarimPublished': true,
    'containsGenerativeAiImageOrVideo': false,
  };

  test(
    'the cumulative repost ranking requests repost pages and keeps their order',
    () async {
      final cursors = <String?>[];
      final paths = <String>[];
      final client = MockClient((request) async {
        paths.add(request.url.path);
        final cursor = request.url.queryParameters['cursor'];
        cursors.add(cursor);
        final body = cursor == null
            ? {
                'period': 'reposts',
                'metric': 'reposts',
                'works': [
                  workJson('repost-a', 0)..remove('periodBookmarkCount'),
                  workJson('repost-b', 0)..remove('periodBookmarkCount'),
                ],
                'nextCursor': '2',
              }
            : {
                'period': 'reposts',
                'metric': 'reposts',
                'works': [
                  workJson('repost-c', 0)..remove('periodBookmarkCount'),
                ],
                'nextCursor': null,
              };
        return http.Response(jsonEncode(body), 200, headers: headers);
      });
      final service = CommunityService(
        api: CommunityApi(
          NiarimApiClient(
            baseUrl: 'https://example.invalid',
            httpClient: client,
            tokenProvider: () async => 'ID_TOKEN',
            maxGetRetries: 0,
            retryBackoff: Duration.zero,
          ),
        ),
      );
      addTearDown(service.dispose);

      await service.fetchRanking(RankingPeriod.reposts);
      expect(await service.loadMoreRanking(RankingPeriod.reposts), isTrue);

      expect(paths, ['/ranking/reposts', '/ranking/reposts']);
      expect(cursors, [null, '2']);
      expect(service.rankedWorks.map((w) => w.id), [
        'repost-a',
        'repost-b',
        'repost-c',
      ]);
      expect(service.periodRankingBookmarkCounts, isEmpty);
      expect(service.hasMoreRanking, isFalse);
    },
  );

  test(
    'a work returned again on the next page keeps its first place',
    () async {
      final cursors = <String?>[];
      final client = MockClient((request) async {
        final cursor = request.url.queryParameters['cursor'];
        cursors.add(cursor);
        final body = cursor == null
            ? {
                'period': 'daily',
                'windowId': '20270110',
                'works': [workJson('a', 9), workJson('b', 7), workJson('c', 5)],
                'nextCursor': '3.20270110',
              }
            : {
                'period': 'daily',
                'windowId': '20270110',
                // A work rose above "c" meanwhile, so "c" comes again.
                'works': [workJson('c', 5), workJson('e', 2)],
                'nextCursor': null,
              };
        return http.Response(jsonEncode(body), 200, headers: headers);
      });
      final service = CommunityService(
        api: CommunityApi(
          NiarimApiClient(
            baseUrl: 'https://example.invalid',
            httpClient: client,
            tokenProvider: () async => 'ID_TOKEN',
            maxGetRetries: 0,
            retryBackoff: Duration.zero,
          ),
        ),
      );

      await service.fetchRanking(RankingPeriod.day);
      expect(await service.loadMoreRanking(RankingPeriod.day), isTrue);

      // The server's cursor (with the window it pins) goes back as it came.
      expect(cursors, [null, '3.20270110']);
      expect(service.rankedWorks.map((w) => w.id), ['a', 'b', 'c', 'e']);
      expect(service.periodRankingBookmarkCounts, {
        'a': 9,
        'b': 7,
        'c': 5,
        'e': 2,
      });
      expect(service.hasMoreRanking, isFalse);
    },
  );
}
