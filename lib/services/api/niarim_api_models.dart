import '../../models/community_work.dart';

/// バックエンドが返す作品1件（`backend/src/api/routes/_publicWork.ts`の
/// `toPublicWork`と1対1で対応する）。
class ApiWork {
  final String workId;
  final String authorId;
  final String channelName;
  final String channelAvatarUrl;
  final String title;
  final DateTime postedAt;
  final String youtubeUrl;
  final String thumbnailUrl;

  /// YouTube の再生回数・高評価数・コメント数。30 日以内に取り直せなかった
  /// 場合は属性ごと削除されるため、無いことがある。無いときはハイフン
  /// と表示する（実際の 0 件とは区別する）。
  final int? viewCount;
  final int? likeCount;
  final int? commentCount;
  final int bookmarkCount;

  /// Bookmarks added during the selected calendar ranking window; absent elsewhere.
  final int? periodBookmarkCount;

  /// Recommendations added during the selected calendar ranking window.
  final int? periodRepostCount;

  /// The place of a ranked work within its side of the plaza (landscape or
  /// portrait), ties sharing the better place: the place the ranking
  /// missions settle on. Absent outside the ranking.
  final int? rankingPlace;
  final int repostCount;
  final bool isShort;
  final List<String> tags;
  final Set<String> lockedTags;

  /// タグNGワードの一覧。投稿者本人への応答にだけ入るため、公開応答
  /// では null（「空」ではなく「知らされていない」）。
  final List<String>? tagNgWords;
  final bool isNiarimPublished;
  final bool isUnavailable;
  final bool containsGenerativeAiImageOrVideo;

  /// YouTube側の「子ども向け」判定（`status.madeForKids`）。公開作品の
  /// 返事には常に入る（古い作品は false）。
  final bool youtubeMadeForKids;

  /// YouTube側の年齢制限（`contentDetails.contentRating.ytRating` が
  /// `ytAgeRestricted`）。投稿後に YouTube が制限を付けた作品は広場に
  /// 残り、アプリは「YouTubeで見る」ボタンを出す。公開作品の返事には
  /// 常に入る（古い作品は false）。
  final bool youtubeAgeRestricted;

  /// Set on a ranking entry whose author the signed-in viewer blocked. The
  /// ranking keeps such a work in its place (with its public data) so the
  /// app can show a stand-in card there instead of closing the gap.
  final bool authorBlockedByViewer;

  /// Owner-list responses include the current YouTube privacy state so the app
  /// can distinguish a NIARIM-hidden work from a work forced hidden by YouTube.
  /// Public list responses intentionally omit it.
  final String? youtubePrivacyStatus;

  /// Owner-only scheduled YouTube public release (UTC).
  final DateTime? scheduledPublishAt;

  /// Owner-only: when YouTube first answered that the video does not exist
  /// (deleted). The daily check removes the work a day or more later, so
  /// 作品管理 says that the work will leave the plaza.
  final DateTime? youtubeGoneAt;

  final int projectFps;
  final int projectFrameCount;
  final int projectWorkSeconds;
  final DateTime? projectCreatedAt;
  final int projectCanvasWidth;
  final int projectCanvasHeight;

  const ApiWork({
    required this.workId,
    required this.authorId,
    required this.channelName,
    required this.channelAvatarUrl,
    required this.title,
    required this.postedAt,
    required this.youtubeUrl,
    required this.thumbnailUrl,
    this.viewCount,
    this.likeCount,
    this.commentCount,
    required this.bookmarkCount,
    this.periodBookmarkCount,
    this.periodRepostCount,
    this.rankingPlace,
    required this.repostCount,
    required this.isShort,
    required this.tags,
    required this.lockedTags,
    this.tagNgWords,
    required this.isNiarimPublished,
    this.isUnavailable = false,
    required this.containsGenerativeAiImageOrVideo,
    this.youtubeMadeForKids = false,
    this.youtubeAgeRestricted = false,
    this.authorBlockedByViewer = false,
    this.youtubePrivacyStatus,
    this.scheduledPublishAt,
    this.youtubeGoneAt,
    this.projectFps = 0,
    this.projectFrameCount = 0,
    this.projectWorkSeconds = 0,
    this.projectCreatedAt,
    this.projectCanvasWidth = 0,
    this.projectCanvasHeight = 0,
  });

  factory ApiWork.fromJson(Map<String, dynamic> json) => ApiWork(
    workId: _string(json['workId']),
    authorId: _string(json['authorId']),
    channelName: _string(json['channelName']),
    channelAvatarUrl: _string(json['channelAvatarUrl']),
    title: _string(json['title']),
    postedAt: _dateTime(json['postedAt']),
    youtubeUrl: _string(json['youtubeUrl']),
    thumbnailUrl: _string(json['thumbnailUrl']),
    likeCount: _nullableInt(json['likeCount']),
    commentCount: _nullableInt(json['commentCount']),
    viewCount: _nullableInt(json['viewCount']),
    bookmarkCount: _int(json['bookmarkCount']),
    periodBookmarkCount: _nullableInt(json['periodBookmarkCount']),
    periodRepostCount: _nullableInt(json['periodRepostCount']),
    rankingPlace: _nullableInt(json['rankingPlace']),
    repostCount: _int(json['repostCount']),
    isShort: json['isShort'] == true,
    tags: _stringList(json['tags']),
    lockedTags: _stringList(json['lockedTags']).toSet(),
    tagNgWords: json['tagNgWords'] is List
        ? _stringList(json['tagNgWords'])
        : null,
    isNiarimPublished: json['isNiarimPublished'] != false,
    isUnavailable: json['isUnavailable'] == true,
    containsGenerativeAiImageOrVideo:
        json['containsGenerativeAiImageOrVideo'] == true,
    youtubeMadeForKids: json['youtubeMadeForKids'] == true,
    youtubeAgeRestricted: json['youtubeAgeRestricted'] == true,
    authorBlockedByViewer: json['authorBlockedByViewer'] == true,
    youtubePrivacyStatus: _nullableString(json['youtubePrivacyStatus']),
    scheduledPublishAt: _nullableDateTime(json['scheduledPublishAt']),
    youtubeGoneAt: _nullableDateTime(json['youtubeGoneAt']),
    projectFps: _int(json['projectFps']),
    projectFrameCount: _int(json['projectFrameCount']),
    projectWorkSeconds: _int(json['projectWorkSeconds']),
    projectCreatedAt: _nullableDateTime(json['projectCreatedAt']),
    projectCanvasWidth: _int(json['projectCanvasWidth']),
    projectCanvasHeight: _int(json['projectCanvasHeight']),
  );

  int get _derivedDurationSeconds => projectFps > 0 && projectFrameCount > 0
      ? projectFrameCount ~/ projectFps
      : 0;

  CommunityWork toCommunityWork() => isUnavailable
      ? CommunityWork.unavailable(workId, isShort: isShort)
      : CommunityWork(
          id: workId,
          title: title,
          authorId: authorId,
          authorName: channelName,
          viewCount: viewCount,
          likeCount: likeCount,
          commentCount: commentCount,
          bookmarkCount: bookmarkCount,
          repostCount: repostCount,
          postedAt: postedAt,
          durationSeconds: _derivedDurationSeconds,
          thumbnailColorIndex: workId.hashCode.abs() % 6,
          thumbnailUrl: thumbnailUrl,
          projectFps: projectFps,
          projectFrameCount: projectFrameCount,
          projectWorkSeconds: projectWorkSeconds,
          projectCreatedAt: projectCreatedAt,
          projectCanvasWidth: projectCanvasWidth,
          projectCanvasHeight: projectCanvasHeight,
          tags: tags,
          lockedTags: lockedTags,
          tagNgWords: tagNgWords ?? const [],
          tagNgWordsKnown: tagNgWords != null,
          isNiarimPublished: isNiarimPublished,
          isShort: isShort,
          containsGenerativeAiImageOrVideo: containsGenerativeAiImageOrVideo,
          youtubeMadeForKids: youtubeMadeForKids,
          youtubeAgeRestricted: youtubeAgeRestricted,
        );
}

class ApiUserRef {
  final String niarimUserId;
  final String? channelName;
  final String? channelAvatarUrl;
  final DateTime? bookmarkedAt;

  const ApiUserRef({
    required this.niarimUserId,
    this.channelName,
    this.channelAvatarUrl,
    this.bookmarkedAt,
  });

  factory ApiUserRef.fromJson(Map<String, dynamic> json) => ApiUserRef(
    niarimUserId: _string(json['niarimUserId']),
    channelName: _nullableString(json['channelName']),
    channelAvatarUrl: _nullableString(json['channelAvatarUrl']),
    bookmarkedAt: json['bookmarkedAt'] == null
        ? null
        : _dateTime(json['bookmarkedAt']),
  );

  String get displayName => (channelName == null || channelName!.isEmpty)
      ? niarimUserId
      : channelName!;
}

/// A page of public works with an opaque cursor for the next 25 results.
class ApiWorkPage {
  final List<ApiWork> works;
  final String? nextCursor;

  const ApiWorkPage({required this.works, this.nextCursor});

  factory ApiWorkPage.fromJson(Map<String, dynamic> json) => ApiWorkPage(
    works: _works(json['works']),
    nextCursor: _nullableString(json['nextCursor']),
  );
}

class ApiRankingPage {
  final String period;
  final List<ApiWork> works;
  final String? nextCursor;
  final DateTime? computedAt;
  final String? windowId;

  const ApiRankingPage({
    required this.period,
    required this.works,
    this.nextCursor,
    this.computedAt,
    this.windowId,
  });

  factory ApiRankingPage.fromJson(Map<String, dynamic> json) => ApiRankingPage(
    period: _string(json['period']),
    works: _works(json['works']),
    nextCursor: _nullableString(json['nextCursor']),
    computedAt: json['computedAt'] == null
        ? null
        : _dateTime(json['computedAt']),
    windowId: _nullableString(json['windowId']),
  );
}

/// GET /me/works: the signed-in account's works and its NIARIM user id, which
/// the server derives from the ID token (the app never generates it).
class ApiMyWorks {
  final String? authorId;
  final List<ApiWork> works;
  final String? nextCursor;

  const ApiMyWorks({
    required this.authorId,
    required this.works,
    this.nextCursor,
  });

  factory ApiMyWorks.fromJson(Map<String, dynamic> json) => ApiMyWorks(
    authorId: _nullableString(json['authorId']),
    works: _works(json['works']),
    nextCursor: _nullableString(json['nextCursor']),
  );
}

/// One entry of GET /users/{id}/reposts: a work the user reposted (as the
/// public sees it) and when.
class ApiRepost {
  final DateTime repostedAt;
  final ApiWork work;

  const ApiRepost({required this.repostedAt, required this.work});

  factory ApiRepost.fromJson(Map<String, dynamic> json) => ApiRepost(
    repostedAt: _dateTime(json['repostedAt']),
    work: ApiWork.fromJson(
      json['work'] is Map<String, dynamic>
          ? json['work'] as Map<String, dynamic>
          : const <String, dynamic>{},
    ),
  );
}

/// A single page of a followed author's repost activity.
class ApiRepostPage {
  final List<ApiRepost> reposts;
  final String? nextCursor;

  /// The reposter's current name (sent with a page that has reposts).
  final String? reposterName;

  /// The hashed keys (as in [ApiFeedChanges.works]) of the reposted works
  /// this page left out because they are hidden or not public now. The
  /// following feed reads the page again when one of them changes.
  final Set<String> hiddenWorkKeys;

  const ApiRepostPage({
    required this.reposts,
    this.nextCursor,
    this.reposterName,
    this.hiddenWorkKeys = const {},
  });

  factory ApiRepostPage.fromJson(Map<String, dynamic> json) => ApiRepostPage(
    reposts: _list(
      json['reposts'],
    ).whereType<Map<String, dynamic>>().map(ApiRepost.fromJson).toList(),
    nextCursor: _nullableString(json['nextCursor']),
    reposterName: switch (json['channelName']) {
      final String name when name.isNotEmpty => name,
      _ => null,
    },
    hiddenWorkKeys: {..._list(json['hiddenWorkKeys']).whereType<String>()},
  );
}

/// GET /me/feed-changes: what changed for the following feed since the
/// app's last read of it, so a refresh reads only the followed authors'
/// pages that changed. Accounts and works are named by hashed keys
/// (`feedUserKey`/`feedWorkKey` on the server): the first 16 hex digits of
/// the SHA-256 of `user:{id}` or `work:{id}`.
class ApiFeedChanges {
  /// The server's time of the reply: the `since` of the next read.
  final String asOf;

  /// False when the changes cannot be told (the first read of a session, a
  /// `since` too old, or too many changes): every page is read.
  final bool complete;

  /// A digest of the blocks around the viewer; a different one than last
  /// time means every page is read.
  final String blocks;

  /// Accounts whose works page changed.
  final Set<String> authors;

  /// Accounts whose reposts page changed.
  final Set<String> reposters;

  /// Accounts whose name or icon changed.
  final Set<String> renamed;

  /// Works that changed, or were hidden or shown again.
  final Set<String> works;

  const ApiFeedChanges({
    required this.asOf,
    required this.complete,
    required this.blocks,
    this.authors = const {},
    this.reposters = const {},
    this.renamed = const {},
    this.works = const {},
  });

  factory ApiFeedChanges.fromJson(Map<String, dynamic> json) {
    final asOf = json['asOf'];
    final complete = json['complete'];
    final blocks = json['blocks'];
    if (asOf is! String ||
        asOf.isEmpty ||
        complete is! bool ||
        blocks is! String) {
      throw const FormatException('Invalid feed changes response');
    }
    Set<String> keys(String name) {
      final raw = json[name];
      if (raw is! List || raw.any((key) => key is! String)) {
        throw const FormatException('Invalid feed changes response');
      }
      return {...raw.cast<String>()};
    }

    return ApiFeedChanges(
      asOf: asOf,
      complete: complete,
      blocks: blocks,
      authors: keys('authors'),
      reposters: keys('reposters'),
      renamed: keys('renamed'),
      works: keys('works'),
    );
  }
}

/// GET /me/social: which works the signed-in account bookmarked and reposted
/// and which accounts it follows, as IDs only (the lists with names and works
/// are read page by page).
class ApiSocialState {
  /// Bookmarked work IDs, newest bookmark first.
  final List<String> bookmarks;

  /// Reposted works, newest repost first.
  final List<({String workId, DateTime repostedAt})> reposts;

  /// Followed account IDs.
  final List<String> following;

  const ApiSocialState({
    required this.bookmarks,
    required this.reposts,
    required this.following,
  });

  factory ApiSocialState.fromJson(Map<String, dynamic> json) {
    final bookmarks = json['bookmarks'];
    final reposts = json['reposts'];
    final following = json['following'];
    if (bookmarks is! List || reposts is! List || following is! List) {
      throw const FormatException('Invalid social state response');
    }
    return ApiSocialState(
      bookmarks: bookmarks.whereType<String>().toList(),
      reposts: [
        for (final entry in reposts.whereType<Map<String, dynamic>>())
          if (entry['workId'] case final String workId)
            (workId: workId, repostedAt: _dateTime(entry['repostedAt'])),
      ],
      following: following.whereType<String>().toList(),
    );
  }
}

/// GET /me/post-quota: how many more works the signed-in account may post
/// before the day's posts come back.
///
/// The posting day is YouTube's quota day: it changes at midnight Pacific
/// Time, when YouTube's 100 uploads a day come back (17:00 in Japan in
/// winter, 16:00 during US daylight saving).
class ApiPostQuota {
  /// Posts left now (the account's or NIARIM's, whichever is fewer).
  final int remaining;

  /// When the day's posts come back, or null from a server that does not
  /// say yet.
  final DateTime? resetsAt;

  const ApiPostQuota({required this.remaining, this.resetsAt});

  /// The `resetsAt` of a GET /me/post-quota reply or of a
  /// `POST_QUOTA_EXCEEDED` refusal (null when missing or unreadable).
  static DateTime? resetsAtIn(Map<String, dynamic>? json) =>
      _nullableDateTime(json?['resetsAt']);
}

/// One of today's posts reserved before uploading to YouTube
/// (`POST /me/post-reservations`). Registering the work with
/// [reservationId] uses it instead of taking another post.
class ApiPostReservation {
  final String reservationId;

  /// When the reservation lapses unused (a day after it was made).
  final DateTime? expiresAt;

  const ApiPostReservation({required this.reservationId, this.expiresAt});
}

// A field of an unexpected type (an older/newer server, a damaged reply)
// reads as absent instead of crashing the whole list on a cast.
List<dynamic> _list(Object? raw) => raw is List ? raw : const [];

List<ApiWork> _works(Object? raw) =>
    _list(raw).whereType<Map<String, dynamic>>().map(ApiWork.fromJson).toList();

String _string(Object? raw) => raw is String ? raw : '';

String? _nullableString(Object? raw) => raw is String ? raw : null;

int _int(Object? raw) => _nullableInt(raw) ?? 0;

/// Absent (expired or never fetched) stays null; 0 is a real count.
/// A non-finite number (JSON `1e999` decodes to Infinity) reads as
/// absent instead of throwing on `toInt()`.
int? _nullableInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.isFinite ? raw.toInt() : null;
  if (raw is String) return int.tryParse(raw);
  return null;
}

List<String> _stringList(Object? raw) =>
    _list(raw).whereType<String>().toList();

DateTime _dateTime(Object? raw) {
  if (raw is String) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) return parsed.toLocal();
  }
  return DateTime.fromMillisecondsSinceEpoch(0);
}

DateTime? _nullableDateTime(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}
