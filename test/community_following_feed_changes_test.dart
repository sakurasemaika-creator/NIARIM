import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/feed_keys.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The following feed reads every followed author's first works and repost
/// pages once a session, and afterwards asks the server what changed
/// (`GET /me/feed-changes`) and reads only the pages that changed. The feed
/// it shows must be the one a full read shows, entry for entry.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the hashed keys are the server\'s', () {
    // node -e 'crypto.createHash("sha256").update("user:Nabc")…slice(0,16)'
    expect(feedUserKey('Nabc'), '8d83ebeab9ed68b7');
    expect(feedWorkKey('abcdefghijk'), '0c9946930e2ab7c6');
  });

  test('a refresh with nothing changed reads no page', () async {
    final plaza = _Plaza(pageSize: 25);
    for (var i = 0; i < 50; i++) {
      plaza.addUser('a$i');
      plaza.post('a$i');
      plaza.following.add('a$i');
    }
    // Changes from a minute before the last read are returned again, so
    // the posts are made well before it.
    plaza.tick(const Duration(minutes: 2));
    final viewer = await plaza.signIn();
    expect(viewer.reads.where((r) => r.startsWith('/users/')), hasLength(102));
    expect(viewer.sinces, [null]);

    viewer.reads.clear();
    plaza.tick();
    expect(await viewer.service.refreshFollowingFeed(), isTrue);
    expect(viewer.reads, ['/me/feed-changes']);
    // The time asked for is the last reply's.
    expect(viewer.sinces.last, viewer.served.first);

    // One new post: that author's works page only.
    viewer.reads.clear();
    plaza.tick();
    plaza.post('a7');
    expect(await viewer.service.refreshFollowingFeed(), isTrue);
    expect(viewer.reads.toSet(), {'/me/feed-changes', '/users/a7/works'});
    await plaza.expectSameAsFullRead(viewer);
  });

  test(
    'the viewer own posts and reposts are part of the following feed',
    () async {
      final plaza = _Plaza(pageSize: 25);
      plaza.addUser('me');
      plaza.addUser('a');
      final ownWorkId = plaza.post('me');
      plaza.post('a');
      plaza.repost('me', workOf: 'a');
      plaza.following.add('a');

      final viewer = await plaza.signIn();
      final feed = viewer.service.favoriteAuthorFeed;
      expect(feed.map((entry) => entry.work.id), contains(ownWorkId));
      final ownRepost = feed.firstWhere((entry) => entry.isRepost);
      expect(ownRepost.repostedByAuthorId, 'me');
      expect(ownRepost.repostedByAuthorName, 'Name me');
    },
  );

  test('an author profile reads its public repost list in pages', () async {
    final plaza = _Plaza(pageSize: 1);
    plaza.addUser('me');
    plaza.addUser('reposter');
    plaza.addUser('original');
    plaza.post('original');
    plaza.post('original');
    plaza.repost('reposter', workOf: 'original');
    plaza.repost('reposter', workOf: 'original');

    final viewer = await plaza.signIn();
    expect(await viewer.service.refreshAuthorReposts('reposter'), isTrue);
    expect(viewer.service.repostedWorksOf('reposter'), hasLength(1));
    expect(viewer.service.hasMoreAuthorReposts('reposter'), isTrue);

    expect(await viewer.service.loadMoreAuthorReposts('reposter'), isTrue);
    expect(viewer.service.repostedWorksOf('reposter'), hasLength(2));
    expect(viewer.service.hasMoreAuthorReposts('reposter'), isFalse);
  });

  test('every change shows as a full read shows it', () async {
    for (final seed in [1, 2, 3, 4, 5, 6]) {
      final plaza = _Plaza(pageSize: 3, random: Random(seed));
      final authors = [for (var i = 0; i < 8; i++) 'u$i'];
      for (final id in authors) {
        plaza.addUser(id);
      }
      for (var i = 0; i < 30; i++) {
        plaza.post(plaza.pick(authors));
      }
      for (var i = 0; i < 12; i++) {
        plaza.repost(plaza.pick(authors));
      }
      plaza.following.addAll(authors.take(5));
      final viewer = await plaza.signIn();
      await plaza.expectSameAsFullRead(viewer, reason: 'seed $seed start');

      var pagesRead = 0;
      for (var step = 0; step < 60; step++) {
        final done = await plaza.change(viewer, authors);
        if (plaza.random.nextInt(4) == 0) {
          await viewer.service.loadMoreFollowingFeed();
        }
        viewer.reads.clear();
        expect(await viewer.service.refreshFollowingFeed(), isTrue);
        pagesRead += viewer.reads.where((r) => r.startsWith('/users/')).length;
        await plaza.expectSameAsFullRead(viewer, reason: 'seed $seed: $done');
      }
      // Far fewer pages than reading every followed author's two pages
      // each time.
      debugPrint('seed $seed: $pagesRead pages in 60 reads');
      expect(pagesRead, lessThan(60 * 2 * 5 ~/ 2), reason: 'seed $seed');
    }
  });

  test('without the changes every page is read, as before', () async {
    for (final answer in ['404', '500', 'malformed', 'incomplete']) {
      final plaza = _Plaza(pageSize: 25);
      for (var i = 0; i < 3; i++) {
        plaza.addUser('a$i');
        plaza.post('a$i');
        plaza.following.add('a$i');
      }
      final viewer = await plaza.signIn();
      plaza.changesAnswer = answer;
      viewer.reads.clear();
      plaza.tick();
      plaza.rename('a1', 'A one');
      expect(await viewer.service.refreshFollowingFeed(), isTrue);
      expect(
        viewer.reads.where((r) => r.startsWith('/users/')),
        hasLength(8),
        reason: answer,
      );
      await plaza.expectSameAsFullRead(viewer, reason: answer);
      // Without a reply to go on, the next read starts again from nothing.
      plaza.changesAnswer = null;
      plaza.tick();
      await viewer.service.refreshFollowingFeed();
      expect(
        viewer.sinces.last,
        answer == 'incomplete'
            ? viewer.served[viewer.served.length - 2]
            : isNull,
        reason: answer,
      );
    }
  });

  test('a change in the blocks reads every page', () async {
    final plaza = _Plaza(pageSize: 25);
    for (final id in ['a', 'b', 'c']) {
      plaza.addUser(id);
      plaza.post(id);
      plaza.following.add(id);
    }
    plaza.repost('a', workOf: 'c');
    final viewer = await plaza.signIn();
    viewer.reads.clear();
    plaza.tick();
    plaza.blocked.add('c');
    expect(await viewer.service.refreshFollowingFeed(), isTrue);
    expect(viewer.reads.where((r) => r.startsWith('/users/')), hasLength(8));
    await plaza.expectSameAsFullRead(viewer);
  });

  test(
    'a failed read changes nothing and the next one reads the change',
    () async {
      final plaza = _Plaza(pageSize: 25);
      for (final id in ['a', 'b']) {
        plaza.addUser(id);
        plaza.post(id);
        plaza.following.add(id);
      }
      final viewer = await plaza.signIn();
      final before = viewer.service.favoriteAuthorFeed
          .map((e) => e.work.id)
          .toList();
      plaza.tick();
      plaza.post('b');
      plaza.failing.add('/users/b/works');
      viewer.reads.clear();
      expect(await viewer.service.refreshFollowingFeed(), isFalse);
      expect(viewer.service.favoriteAuthorFeed.map((e) => e.work.id), before);
      plaza.failing.clear();
      plaza.tick();
      expect(await viewer.service.refreshFollowingFeed(), isTrue);
      // The time asked for is still the last good read's.
      expect(viewer.sinces.last, viewer.sinces[viewer.sinces.length - 2]);
      expect(viewer.reads.last, '/users/b/works');
      await plaza.expectSameAsFullRead(viewer);
    },
  );

  test('calls made while a read runs share one more read after it', () async {
    final plaza = _Plaza(pageSize: 25);
    for (final id in ['a', 'b']) {
      plaza.addUser(id);
      plaza.post(id);
      plaza.following.add(id);
    }
    final viewer = await plaza.signIn();
    viewer.reads.clear();
    final first = viewer.service.refreshFollowingFeed();
    final second = viewer.service.refreshFollowingFeed();
    final third = viewer.service.refreshFollowingFeed();
    expect(identical(second, third), isTrue);
    expect(await Future.wait([first, second, third]), [true, true, true]);
    expect(viewer.reads.where((r) => r == '/me/feed-changes'), hasLength(2));
  });

  test('signing out forgets the pages and the time', () async {
    final plaza = _Plaza(pageSize: 25);
    plaza.addUser('a');
    plaza.post('a');
    plaza.following.add('a');
    final viewer = await plaza.signIn();
    viewer.service.forgetOwner();
    viewer.service.setCurrentUserId('me');
    viewer.reads.clear();
    expect(await viewer.service.loadSocial(), isTrue);
    // The following feed is fetched on demand, not as part of social sync.
    expect(await viewer.service.refreshFollowingFeed(), isTrue);
    expect(viewer.sinces.last, isNull);
    expect(viewer.reads.where((r) => r.startsWith('/users/')), hasLength(4));
  });
}

class _Work {
  final String id;
  final String author;
  String title;
  final DateTime postedAt;
  bool public = true;
  bool kids = false;
  _Work(this.id, this.author, this.title, this.postedAt);
}

class _Viewer {
  final CommunityService service;
  final List<String> reads;
  final List<String?> sinces;

  /// The `asOf` of every reply to `GET /me/feed-changes`.
  final List<String> served;
  _Viewer(this.service, this.reads, this.sinces, this.served);
}

/// A small stand-in for the plaza's server: authors' works and reposts
/// pages, and the change log `GET /me/feed-changes` answers from, noted the
/// way the server's writes note it.
class _Plaza {
  final int pageSize;
  final Random random;
  _Plaza({required this.pageSize, Random? random})
    : random = random ?? Random(0);

  DateTime now = DateTime.utc(2027, 1, 1, 12);
  final names = <String, String>{};
  final works = <String, _Work>{};
  final reposts = <String, List<({String workId, DateTime at})>>{};
  final following = <String>[];
  final blocked = <String>{};
  final failing = <String>{};
  final events = <({DateTime at, String kind, String? user, String? work})>[];
  final hides = <({DateTime at, String workId})>[];
  String? changesAnswer;
  var _serial = 0;

  static const headers = {'content-type': 'application/json; charset=utf-8'};

  T pick<T>(List<T> from) => from[random.nextInt(from.length)];

  void tick([Duration by = const Duration(seconds: 30)]) {
    now = now.add(by);
  }

  void addUser(String id) => names[id] = 'Name $id';

  void note(String kind, {String? user, String? work}) =>
      events.add((at: now, kind: kind, user: user, work: work));

  String post(String author) {
    tick(const Duration(seconds: 1));
    final id = 'w${(_serial++).toString().padLeft(4, '0')}';
    works[id] = _Work(id, author, 'Work $id', now);
    note('work', user: author, work: id);
    return id;
  }

  void repost(String reposter, {String? workOf}) {
    final candidates = works.values
        .where(
          (w) =>
              w.public &&
              (workOf == null || w.author == workOf) &&
              !(reposts[reposter] ?? const []).any((r) => r.workId == w.id),
        )
        .toList();
    if (candidates.isEmpty) return;
    tick(const Duration(seconds: 1));
    final work = pick(candidates);
    (reposts[reposter] ??= []).insert(0, (workId: work.id, at: now));
    note('repost', user: reposter);
  }

  void rename(String id, String name) {
    names[id] = name;
    note('author', user: id);
  }

  /// One change chosen at random, as the server's writes note it.
  Future<String> change(_Viewer viewer, List<String> authors) async {
    tick(Duration(seconds: 1 + random.nextInt(600)));
    final all = works.values.toList();
    switch (random.nextInt(12)) {
      case 0:
        return 'post ${post(pick(authors))}';
      case 1:
        final work = pick(all);
        work.title = '${work.title}!';
        // Only a work listed on its author's page notes the change.
        if (work.public) note('work', user: work.author, work: work.id);
        return 'title ${work.id}';
      case 2:
        final shown = all.where((w) => w.public).toList();
        if (shown.isEmpty) return 'none';
        final work = pick(shown)..public = false;
        hides.add((at: now, workId: work.id));
        return 'hide ${work.id}';
      case 3:
        final hidden = all.where((w) => !w.public).toList();
        if (hidden.isEmpty) return 'none';
        final work = pick(hidden)..public = true;
        note('work', user: work.author, work: work.id);
        return 'unhide ${work.id}';
      case 4:
        final reposter = pick(authors);
        repost(reposter);
        return 'repost $reposter';
      case 5:
        final reposter = pick(authors);
        final list = reposts[reposter];
        if (list == null || list.isEmpty) return 'none';
        list.removeAt(random.nextInt(list.length));
        note('repost', user: reposter);
        return 'unrepost $reposter';
      case 6:
        final id = pick(authors);
        rename(id, '${names[id]}+');
        return 'rename $id';
      case 7:
        final work = pick(all);
        work.kids = !work.kids;
        note('work', work: work.id);
        return 'kids ${work.id}';
      case 8:
        final id = pick(authors);
        await viewer.service.toggleFavoriteAuthor(id);
        return 'follow $id';
      case 9:
        final id = pick(authors);
        if (!blocked.remove(id)) blocked.add(id);
        return 'block $id';
      case 10:
        tick(const Duration(hours: 7));
        return 'a long time';
      default:
        return 'none';
    }
  }

  Map<String, Object?> json(_Work w) => {
    'workId': w.id,
    'authorId': w.author,
    'channelName': names[w.author],
    'title': w.title,
    'postedAt': w.postedAt.toIso8601String(),
    'youtubeUrl': 'https://www.youtube.com/watch?v=${w.id}',
    'thumbnailUrl': 'https://example.invalid/${w.id}.jpg',
    'bookmarkCount': 0,
    'repostCount': 0,
    'isShort': false,
    'tags': <String>[],
    'lockedTags': <String>[],
    'isNiarimPublished': true,
    'youtubeMadeForKids': w.kids,
  };

  ({List<Object?> items, String? next}) page(List<Object?> all, String? at) {
    final start = at == null ? 0 : int.parse(at);
    final end = min(start + pageSize, all.length);
    return (
      items: all.sublist(min(start, all.length), end),
      next: end < all.length ? '$end' : null,
    );
  }

  Object feedChanges(String? since) {
    final asOf = now.toIso8601String();
    final digest = (blocked.toList()..sort()).join(',');
    final sinceAt = since == null ? null : DateTime.tryParse(since);
    final usable =
        sinceAt != null &&
        !sinceAt.isBefore(now.subtract(const Duration(hours: 6)));
    if (!usable || changesAnswer == 'incomplete') {
      return {
        'asOf': asOf,
        'complete': false,
        'blocks': digest,
        'authors': <String>[],
        'reposters': <String>[],
        'renamed': <String>[],
        'works': <String>[],
      };
    }
    final from = sinceAt.subtract(const Duration(minutes: 1));
    final recent = events.where((e) => !e.at.isBefore(from));
    return {
      'asOf': asOf,
      'complete': true,
      'blocks': digest,
      'authors': {
        for (final e in recent)
          if (e.kind == 'work' && e.user != null) feedUserKey(e.user!),
      }.toList(),
      'reposters': {
        for (final e in recent)
          if (e.kind == 'repost' && e.user != null) feedUserKey(e.user!),
      }.toList(),
      'renamed': {
        for (final e in recent)
          if (e.kind == 'author') feedUserKey(e.user!),
      }.toList(),
      'works': {
        for (final e in recent)
          if (e.work != null) feedWorkKey(e.work!),
        for (final h in hides)
          if (!h.at.isBefore(sinceAt.subtract(const Duration(minutes: 17))))
            feedWorkKey(h.workId),
      }.toList(),
    };
  }

  Future<_Viewer> signIn({List<String>? follows}) async {
    final reads = <String>[];
    final sinces = <String?>[];
    final served = <String>[];
    final client = MockClient((request) async {
      final path = Uri.decodeFull(request.url.path);
      final query = request.url.queryParameters;
      final segments = path.split('/').where((s) => s.isNotEmpty).toList();
      if (request.method == 'GET') reads.add(path);
      if (failing.contains(path)) {
        return http.Response(
          jsonEncode({'error': 'down'}),
          500,
          headers: headers,
        );
      }
      Object body;
      if (path == '/me/feed-changes') {
        sinces.add(query['since']);
        switch (changesAnswer) {
          case '404':
            return http.Response(
              jsonEncode({'error': 'no'}),
              404,
              headers: headers,
            );
          case '500':
            return http.Response(
              jsonEncode({'error': 'no'}),
              500,
              headers: headers,
            );
          case 'malformed':
            body = {'asOf': 1};
          default:
            final reply = feedChanges(query['since']) as Map<String, Object?>;
            served.add(reply['asOf']! as String);
            body = reply;
        }
      } else if (path == '/me/social') {
        body = {
          'userId': 'me',
          'bookmarks': <Object>[],
          'reposts': <Object>[],
          'following': follows ?? following,
        };
      } else if (request.method == 'POST' &&
          segments.length == 3 &&
          segments[2] == 'follow') {
        final id = segments[1];
        final on = !following.remove(id);
        if (on) following.add(id);
        body = {'following': on};
      } else if (segments.length == 3 && segments.first == 'users') {
        final id = segments[1];
        if (segments[2] == 'works') {
          final list = blocked.contains(id)
              ? <_Work>[]
              : (works.values.where((w) => w.author == id && w.public).toList()
                  ..sort((a, b) {
                    final c = b.postedAt.compareTo(a.postedAt);
                    return c != 0 ? c : b.id.compareTo(a.id);
                  }));
          final p = page([for (final w in list) json(w)], query['cursor']);
          body = {'authorId': id, 'works': p.items, 'nextCursor': p.next};
        } else {
          final list = blocked.contains(id)
              ? const <({String workId, DateTime at})>[]
              : reposts[id] ?? const [];
          final p = page(list, query['cursor']);
          final entries = p.items.cast<({String workId, DateTime at})>();
          bool shown(String workId) {
            final w = works[workId]!;
            return w.public && !blocked.contains(w.author);
          }

          body = {
            'userId': id,
            'channelName': names[id],
            'reposts': [
              for (final e in entries)
                if (shown(e.workId))
                  {
                    'repostedAt': e.at.toIso8601String(),
                    'work': json(works[e.workId]!),
                  },
            ],
            'nextCursor': p.next,
            'hiddenWorkKeys': [
              for (final e in entries)
                if (!works[e.workId]!.public) feedWorkKey(e.workId),
            ],
          };
        }
      } else {
        body = {'works': <Object>[], 'notifications': <Object>[]};
      }
      return http.Response(jsonEncode(body), 200, headers: headers);
    });
    final service = CommunityService(
      api: CommunityApi(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          httpClient: client,
          tokenProvider: () async => 'fixture',
          maxGetRetries: 0,
          retryBackoff: Duration.zero,
        ),
      ),
    );
    addTearDown(service.dispose);
    await service.contentFiltersReady;
    service.setCurrentUserId('me');
    expect(await service.loadSocial(), isTrue);
    // The test covers the following feed, so open it explicitly after the
    // session's lightweight social-state sync.
    expect(await service.refreshFollowingFeed(), isTrue);
    return _Viewer(service, reads, sinces, served);
  }

  static List<String> describe(CommunityService service) => [
    for (final e in service.favoriteAuthorFeed)
      [
        e.work.id,
        e.feedTime.toIso8601String(),
        e.repostedByAuthorId ?? '-',
        e.repostedByAuthorName ?? '-',
        e.work.title,
        e.work.authorName,
        '${e.work.youtubeMadeForKids}',
      ].join(' | '),
  ];

  /// The viewer's feed is the one a new session reading every page shows.
  Future<void> expectSameAsFullRead(_Viewer viewer, {String? reason}) async {
    final follows = [
      for (final id in following)
        if (viewer.service.isFavoriteAuthor(id)) id,
    ];
    final fresh = await signIn(follows: follows);
    expect(describe(viewer.service), describe(fresh.service), reason: reason);
    expect(
      viewer.service.hasMoreFollowing,
      fresh.service.hasMoreFollowing,
      reason: reason,
    );
  }
}
