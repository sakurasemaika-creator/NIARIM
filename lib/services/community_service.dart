import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:characters/characters.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'community_milestone_store.dart';
import '../models/community_orientation.dart';
import '../models/community_repost.dart';
import '../models/community_work.dart';
import 'api/community_api.dart';
import 'api/feed_keys.dart';
import 'api/niarim_api_exception.dart';
import 'api/niarim_api_models.dart';
import '../utils/tolerant_preferences.dart';

/// An account-scoped request finished after that account was replaced.
class CommunityAccountChangedException implements Exception {
  const CommunityAccountChangedException();
}

/// The server answered a side change with the work's side unchanged (a server
/// that does not take the side yet).
class CommunityOrientationNotSavedException implements Exception {
  const CommunityOrientationNotSavedException();
}

/// フォロー中の作者タブに表示する1件（[CommunityService.favoriteAuthorFeed]）。
/// フォロー中の作者自身の投稿か、フォロー中の作者が他者の作品をリポスト
/// したものかのいずれかを表す。[repostedByAuthorId]がnullでない場合は
/// 後者で、[feedTime]はリポスト日時（一覧の並び替えに使う「新着」の
/// 基準）になる。
class FavoriteFeedEntry {
  final CommunityWork work;
  final DateTime feedTime;
  final String? repostedByAuthorId;
  final String? repostedByAuthorName;

  const FavoriteFeedEntry({
    required this.work,
    required this.feedTime,
    this.repostedByAuthorId,
    this.repostedByAuthorName,
  });

  bool get isRepost => repostedByAuthorId != null;
}

/// 「作品広場」機能の作品一覧と、タグ・ブックマーク等の状態を
/// アプリ全体で共有するサービス。
///
/// `CommunityScreen`のState内にローカルで持っていたものを、フローティング
/// プレビューウィンドウ（画面をまたいで表示し続ける）・作品詳細画面
/// （別ルート）の両方から同じ状態を参照・編集できるように、アプリ全体で
/// 共有するProviderへ引き上げてある。
///
/// ## バックエンドとの関係
///
/// [api]を渡すと実際のバックエンド（`backend/`）から一覧を取得できる
/// （[refreshFromBackend]）。渡さない場合は従来どおり表示確認用の
/// ダミーデータで動く。どちらを使うかは
/// `NiarimApiConfig.isConfigured`（ビルド時の`--dart-define`）で決まり、
/// **デプロイ前でもアプリの画面確認・スクリーンショット・テストが一通り
/// できる状態を保つ**ようにしてある。
///
/// 書き込み系（タグ・公開設定・「AI画像・AI動画使用」・ブックマーク・
/// リポスト・フォロー）は、手元へ即座に反映してからサーバーへ送り、
/// サーバーの返事で置き換える（断られたら自分の変更だけを戻し、理由を
/// [lastError]に入れる）。IDトークンはGoogleログインから得る。
///
/// バックエンド接続時に手元へ置く作品は、サーバーが最後に確認したもの
/// だけ（新着・ランキング・自分の作品・フォロー中の作者の作品とリポスト・
/// ブックマーク・開いた作者ページ）。どの一覧も同じ1つのストアを読み、
/// 閲覧者のフィルター（AI画像・AI動画使用の非表示・ミュートタイトル・
/// ミュートタグ）を同じ判定で通す。
class CommunityService extends ChangeNotifier {
  /// バックエンドのAPIクライアント。未設定（デプロイ前）ならnull。
  final CommunityApi? api;

  CommunityService({this.api}) {
    contentFiltersReady = _loadContentFilters();
    if (api == null) {
      // No notifications about individual follows, even in demo mode.
      loadMilestones();
    }
  }

  /// Completes after persisted display filters have been restored.
  late final Future<void> contentFiltersReady;

  int _accountRevision = 0;
  bool _disposed = false;

  /// Changes whenever account-scoped results must no longer be applied.
  int get accountRevision => _accountRevision;

  bool _isCurrentAccount(int revision) =>
      !_disposed && revision == _accountRevision;

  Future<T> _awaitInAccount<T>(Future<T> pending, int revision) async {
    try {
      final value = await pending;
      if (!_isCurrentAccount(revision)) {
        throw const CommunityAccountChangedException();
      }
      return value;
    } catch (_) {
      if (!_isCurrentAccount(revision)) {
        throw const CommunityAccountChangedException();
      }
      rethrow;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _accountRevision++;
    super.dispose();
  }

  /// バックエンドに接続する設定になっているか。
  bool get isBackendConnected => api != null;

  /// A fresh, metadata-free playback check. In the demo build no remote player
  /// exists; keep the preview available for Flutter UI tests.
  Future<PlaybackStatusResult> playbackStatus(String workId) async {
    if (api == null) {
      return const PlaybackStatusResult(
        status: CommunityPlaybackStatus.available,
      );
    }
    try {
      final result = await api!.playbackStatus(
        workId,
        blockedAuthorView: opensBlockedAuthorWorkReadOnly(workId),
      );
      applyRefreshedCounts(
        workId,
        viewCount: result.viewCount,
        likeCount: result.likeCount,
        commentCount: result.commentCount,
      );
      applyRefreshedMadeForKids(workId, result.youtubeMadeForKids);
      applyRefreshedAgeRestricted(workId, result.youtubeAgeRestricted);
      return result;
    } catch (error) {
      debugPrint('Playback status check failed: $error');
      return const PlaybackStatusResult(
        status: CommunityPlaybackStatus.unknown,
      );
    }
  }

  /// Applies view/like/comment counts freshly observed when a work is opened.
  /// The previous counts stay on screen while the check runs; only a fresh
  /// observation replaces them, so a failed check never blanks the counts.
  void applyRefreshedCounts(
    String workId, {
    int? viewCount,
    int? likeCount,
    int? commentCount,
  }) {
    if (viewCount == null && likeCount == null && commentCount == null) return;
    final index = _indexOf(workId);
    if (index == -1) return;
    final work = _works[index];
    _works[index] = work.copyWith(
      viewCount: viewCount ?? work.viewCount,
      likeCount: likeCount ?? work.likeCount,
      commentCount: commentCount ?? work.commentCount,
    );
    if (!_disposed) notifyListeners();
  }

  /// Applies a freshly observed made-for-kids flag when a work is opened.
  /// Only a fresh observation replaces the stored value, so a failed check
  /// never flips it back.
  void applyRefreshedMadeForKids(String workId, bool? youtubeMadeForKids) {
    if (youtubeMadeForKids == null) return;
    final index = _indexOf(workId);
    if (index == -1) return;
    final work = _works[index];
    if (work.youtubeMadeForKids == youtubeMadeForKids) return;
    _works[index] = work.copyWith(youtubeMadeForKids: youtubeMadeForKids);
    if (!_disposed) notifyListeners();
  }

  /// Applies a freshly observed age-restriction flag when a work is opened.
  /// Only a fresh observation replaces the stored value, so a failed check
  /// never flips it back. An age-restricted work stays listed; the app
  /// shows a "Watch on YouTube" button instead of the embedded player.
  void applyRefreshedAgeRestricted(String workId, bool? youtubeAgeRestricted) {
    if (youtubeAgeRestricted == null) return;
    final index = _indexOf(workId);
    if (index == -1) return;
    final work = _works[index];
    if (work.youtubeAgeRestricted == youtubeAgeRestricted) return;
    _works[index] = work.copyWith(youtubeAgeRestricted: youtubeAgeRestricted);
    if (!_disposed) notifyListeners();
  }

  /// 直近の取得が失敗した理由（成功していればnull）。画面側で
  /// 「読み込めませんでした・再試行」を出すために使う。
  NiarimApiException? get lastError => _lastError;
  NiarimApiException? _lastError;

  /// バックエンドから一覧を取得中かどうか。
  bool get isLoading => _isLoading;
  bool _isLoading = false;

  /// バックエンドの新着一覧を一度でも取れたか。取れる前の空の一覧を
  /// 「作品がありません」と言わないために使う。
  bool get hasFetchedLatest => _hasFetchedLatest;
  bool _hasFetchedLatest = false;
  static const int pageSize = 25;
  String? _latestCursor;
  String? _rankingCursor;
  String? _searchCursor;
  String? _ownCursor;
  final Map<String, String?> _authorCursors = {};
  final Map<String, String?> _feedAuthorCursors = {};
  final Map<String, String?> _feedRepostCursors = {};

  /// The first page of each followed author's works and reposts as last
  /// read, and the server's time of that read ([refreshFollowingFeed]).
  final Map<String, _FollowedWorksPage> _feedWorks = {};
  final Map<String, _FollowedRepostsPage> _feedReposts = {};
  String? _feedAsOf;
  String? _feedBlocks;
  Future<bool>? _feedRefreshRun;
  Future<bool>? _feedRefreshQueued;
  bool _fetchingMoreLatest = false;
  bool _fetchingMoreRanking = false;
  bool _fetchingMoreSearch = false;
  bool _fetchingMoreOwn = false;
  bool _fetchingMoreFeed = false;
  final Set<String> _fetchingMoreAuthors = {};
  int _latestEpoch = 0;
  int _rankingEpoch = 0;
  final Map<String, int> _periodRankingBookmarkCounts = {};

  /// Display-only period score; canonical work.bookmarkCount remains cumulative.
  Map<String, int> get periodRankingBookmarkCounts =>
      Map<String, int>.unmodifiable(_periodRankingBookmarkCounts);
  final Map<String, int> _rankingPlaces = {};

  /// The server's place of each ranked work within its side of the plaza
  /// (ties share the better place), the same number the ranking missions
  /// settle on. Empty when the server sends no places.
  Map<String, int> get rankingPlaces =>
      Map<String, int>.unmodifiable(_rankingPlaces);
  int _searchEpoch = 0;
  String _searchQuery = '';
  bool _searchTagMode = false;
  bool _searchExact = false;
  bool _searchReady = false;
  Set<String> _searchIds = {};
  bool _isSearching = false;
  NiarimApiException? _searchError;
  bool _isFetchingRanking = false;
  NiarimApiException? _rankingError;
  Future<bool>? _rankingPageRequest;

  /// Whether a search reply is still on its way (the empty list then is
  /// "loading", not "no results").
  bool get isSearching => _isSearching;

  /// Why the last search failed, if it did. Kept apart from [lastError] so
  /// a failure on another tab does not turn an empty search into an error
  /// (or hide a real search failure behind "no results").
  NiarimApiException? get searchError => _searchError;

  bool get isFetchingRanking => _isFetchingRanking;
  NiarimApiException? get rankingError => _rankingError;

  bool get hasMoreLatest => _latestCursor != null;
  bool get hasMoreRanking => _rankingCursor != null;
  bool get hasMoreSearch => _searchCursor != null;
  bool get hasMoreOwn => _ownCursor != null;
  bool get hasMoreFollowing =>
      _feedAuthorCursors.values.any((v) => v != null) ||
      _feedRepostCursors.values.any((v) => v != null);
  bool hasMoreAuthor(String authorId) => _authorCursors[authorId] != null;
  bool get isFetchingMoreLatest => _fetchingMoreLatest;
  bool get isFetchingMoreRanking => _fetchingMoreRanking;
  bool get isFetchingMoreSearch => _fetchingMoreSearch;
  bool get isFetchingMoreOwn => _fetchingMoreOwn;
  bool get isFetchingMoreFollowing => _fetchingMoreFeed;
  bool get searchReady => _searchReady;
  List<CommunityWork> get searchedWorks => [
    for (final work in _works)
      if (_searchIds.contains(work.id) &&
          !isAuthorBlocked(work.authorId) &&
          work.isNiarimPublished &&
          !work.isUnavailable)
        work,
  ];
  List<CommunityWork> get latestPageWorks => [
    for (final work in _works)
      if (_latestIds.contains(work.id) &&
          !isAuthorBlocked(work.authorId) &&
          work.isNiarimPublished &&
          !work.isUnavailable)
        work,
  ];

  bool _isSocialLoading = false;
  bool _hasLoadedSocial = false;
  bool _hasRefreshedOwnFollowing = false;
  NiarimApiException? _socialError;
  Future<bool>? _socialRequest;

  /// Initial account lists are independent of public discovery/ranking and
  /// following-feed failures, which remain available through [lastError].
  bool get isSocialLoading => _isSocialLoading;
  bool get hasLoadedSocial => _hasLoadedSocial;
  NiarimApiException? get socialError => _socialError;

  // Toggles made on this device, so a list read while they were on their way
  // (or before the server answered) does not undo them on screen.
  final _bookmarkToggles = _LocalToggles();
  final _followToggles = _LocalToggles();
  final _repostToggles = _LocalToggles();

  // The signed-in viewer's bookmark list, read page by page (newest
  // bookmark first). [_bookmarkedIds] says which works are bookmarked; this
  // is the order and the works the list has shown.
  List<String> _bookmarkListIds = const [];
  String? _bookmarkCursor;
  bool _bookmarkListLoaded = false;
  int _bookmarkListGeneration = 0;
  Future<bool>? _bookmarkPageRequest;
  NiarimApiException? _bookmarkPageError;

  /// Whether the first page of the viewer's bookmark list has been read.
  bool get hasLoadedBookmarkPage => _bookmarkListLoaded;

  /// Whether the viewer's bookmark list has pages not read yet.
  bool get hasMoreBookmarks => _bookmarkListLoaded && _bookmarkCursor != null;
  bool get isLoadingBookmarks => _bookmarkPageRequest != null;
  NiarimApiException? get bookmarkPageError => _bookmarkPageError;

  // The signed-in viewer's own repost list, newest repost first.
  List<String> _repostListIds = const [];
  String? _repostCursor;
  bool _repostListLoaded = false;
  int _repostListGeneration = 0;
  Future<bool>? _repostPageRequest;
  NiarimApiException? _repostPageError;
  final Map<String, List<String>> _authorRepostListIds = {};
  final Map<String, String?> _authorRepostCursors = {};
  final Map<String, NiarimApiException?> _authorRepostErrors = {};
  final Set<String> _loadingAuthorReposts = {};

  bool get hasLoadedRepostPage => _repostListLoaded;
  bool get hasMoreReposts => _repostListLoaded && _repostCursor != null;
  bool get isLoadingReposts => _repostPageRequest != null;
  NiarimApiException? get repostPageError => _repostPageError;
  bool hasLoadedAuthorReposts(String authorId) => isOwnAuthor(authorId)
      ? hasLoadedRepostPage
      : _authorRepostListIds.containsKey(authorId);
  bool hasMoreAuthorReposts(String authorId) => isOwnAuthor(authorId)
      ? hasMoreReposts
      : _authorRepostCursors[authorId] != null;
  bool isLoadingAuthorReposts(String authorId) => isOwnAuthor(authorId)
      ? isLoadingReposts
      : _loadingAuthorReposts.contains(authorId);
  NiarimApiException? authorRepostPageError(String authorId) =>
      isOwnAuthor(authorId) ? repostPageError : _authorRepostErrors[authorId];

  List<CommunityWork> repostedWorksOf(String authorId) {
    if (isAuthorBlocked(authorId)) return const [];
    if (isOwnAuthor(authorId)) return repostedWorksForViewer;
    final ids = api == null
        ? (_reposts.where((entry) => entry.reposterId == authorId).toList()
                ..sort((a, b) => b.repostedAt.compareTo(a.repostedAt)))
              .map((entry) => entry.workId)
        : (_authorRepostListIds[authorId] ?? const <String>[]);
    return [
      for (final id in ids)
        if (byId(id) case final work?
            when !isAuthorBlocked(work.authorId) &&
                isDiscoverableForViewer(work))
          work,
    ];
  }

  Future<bool> refreshAuthorReposts(String authorId) {
    if (isOwnAuthor(authorId)) return refreshViewerReposts();
    if (api == null) return Future.value(false);
    _authorRepostListIds.remove(authorId);
    _authorRepostCursors.remove(authorId);
    _authorRepostErrors.remove(authorId);
    return _fetchAuthorRepostPage(authorId, first: true);
  }

  Future<bool> loadMoreAuthorReposts(String authorId) {
    if (isOwnAuthor(authorId)) return loadMoreReposts();
    if (api == null || _loadingAuthorReposts.contains(authorId)) {
      return Future.value(false);
    }
    if (!_authorRepostListIds.containsKey(authorId)) {
      return _fetchAuthorRepostPage(authorId, first: true);
    }
    if (_authorRepostCursors[authorId] == null) return Future.value(false);
    return _fetchAuthorRepostPage(authorId, first: false);
  }

  Future<bool> loadAllAuthorReposts(String authorId) async {
    if (isOwnAuthor(authorId)) return loadAllReposts();
    while (!_authorRepostListIds.containsKey(authorId) ||
        _authorRepostCursors[authorId] != null) {
      if (!await loadMoreAuthorReposts(authorId)) return false;
    }
    return true;
  }

  Future<bool> _fetchAuthorRepostPage(
    String authorId, {
    required bool first,
  }) async {
    final client = api;
    if (client == null || !_loadingAuthorReposts.add(authorId)) return false;
    final revision = _accountRevision;
    final cursor = first ? null : _authorRepostCursors[authorId];
    notifyListeners();
    try {
      final page = await client.repostsOfPage(authorId, cursor: cursor);
      if (!_isCurrentAccount(revision)) return false;
      final ids = <String>[];
      for (final entry in page.reposts) {
        final work = _plazaCopy(entry.work);
        _upsert(work);
        ids.add(work.id);
        _reposts.removeWhere(
          (r) => r.reposterId == authorId && r.workId == work.id,
        );
        _reposts.add(
          CommunityRepost(
            workId: work.id,
            reposterId: authorId,
            reposterName: page.reposterName ?? authorNameOf(authorId) ?? '',
            repostedAt: entry.repostedAt,
          ),
        );
      }
      final listed = first
          ? <String>{}
          : (_authorRepostListIds[authorId] ?? const <String>[]).toSet();
      _authorRepostListIds[authorId] = [
        if (!first) ...(_authorRepostListIds[authorId] ?? const <String>[]),
        for (final id in ids)
          if (listed.add(id)) id,
      ];
      _authorRepostCursors[authorId] = page.nextCursor;
      _authorRepostErrors.remove(authorId);
      _pruneUnconfirmed();
      return true;
    } on NiarimApiException catch (error) {
      if (_isCurrentAccount(revision)) _authorRepostErrors[authorId] = error;
      return false;
    } on Object catch (error) {
      if (_isCurrentAccount(revision)) {
        _authorRepostErrors[authorId] = _unreadablePage(error);
      }
      return false;
    } finally {
      _loadingAuthorReposts.remove(authorId);
      if (!_disposed) notifyListeners();
    }
  }

  /// The viewer's own reposts, newest repost first, through the viewer's filters.
  List<CommunityWork> get repostedWorksForViewer {
    final me = _selfId;
    final ownReposts =
        _reposts.where((entry) => entry.reposterId == me).toList()
          ..sort((a, b) => b.repostedAt.compareTo(a.repostedAt));
    final seen = <String>{};
    final ids = <String>[
      for (final entry in ownReposts)
        if (seen.add(entry.workId)) entry.workId,
      for (final id in _repostListIds)
        if (seen.add(id)) id,
    ];
    return [
      for (final id in ids)
        if (byId(id) case final work?
            when !isAuthorBlocked(work.authorId) &&
                isDiscoverableForViewer(work))
          work,
    ];
  }

  // The signed-in viewer's own following list, read page by page (by account
  // ID, as the server keeps it).
  List<String> _ownFollowingListIds = const [];
  String? _ownFollowingCursor;
  bool _ownFollowingListLoaded = false;
  int _ownFollowingGeneration = 0;
  Future<bool>? _ownFollowingRequest;
  NiarimApiException? _ownFollowingPageError;

  Future<bool> refreshViewerReposts() {
    if (api == null || _currentUserId == null) return Future.value(false);
    _repostListGeneration++;
    return _requestRepostPage(first: true);
  }

  Future<bool> loadMoreReposts() {
    if (api == null || _currentUserId == null) return Future.value(false);
    if (_repostPageRequest case final pending?) return pending;
    if (_repostListLoaded && _repostCursor == null) return Future.value(false);
    return _requestRepostPage(first: !_repostListLoaded);
  }

  Future<bool> loadAllReposts() async {
    final revision = _accountRevision;
    while (!_repostListLoaded || _repostCursor != null) {
      if (!await loadMoreReposts() || !_isCurrentAccount(revision)) {
        return false;
      }
    }
    return true;
  }

  Future<bool> _requestRepostPage({required bool first}) {
    final completer = Completer<bool>();
    final request = completer.future;
    _repostPageRequest = request;
    _repostPageError = null;
    notifyListeners();
    _fetchRepostPage(first: first, generation: _repostListGeneration).then(
      (value) {
        if (identical(_repostPageRequest, request)) {
          _repostPageRequest = null;
          if (!_disposed) notifyListeners();
        }
        completer.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        if (identical(_repostPageRequest, request)) {
          _repostPageRequest = null;
          if (!_disposed) notifyListeners();
        }
        completer.completeError(error, stack);
      },
    );
    return request;
  }

  Future<bool> _fetchRepostPage({
    required bool first,
    required int generation,
  }) async {
    final client = api;
    final me = _currentUserId;
    if (client == null || me == null) return false;
    final revision = _accountRevision;
    final cursor = first ? null : _repostCursor;
    if (first) _repostToggles.settle();
    bool current() =>
        _isCurrentAccount(revision) && generation == _repostListGeneration;
    try {
      final page = await client.repostsOfPage(me, cursor: cursor);
      if (!current()) return false;
      final works = [for (final entry in page.reposts) _plazaCopy(entry.work)];
      for (final work in works) {
        _upsert(work);
      }
      final pageIds = [for (final work in works) work.id];
      if (first) {
        final pending = [
          for (final id in _repostToggles.wantedOnNewestFirst)
            if (!pageIds.contains(id)) id,
        ];
        _repostListIds = [...pending, ...pageIds];
      } else {
        final listed = _repostListIds.toSet();
        _repostListIds = [
          ..._repostListIds,
          for (final id in pageIds)
            if (listed.add(id)) id,
        ];
      }
      final atById = {
        for (final entry in page.reposts) entry.work.workId: entry.repostedAt,
      };
      final name = page.reposterName ?? '';
      _reposts.removeWhere(
        (entry) => entry.reposterId == me && pageIds.contains(entry.workId),
      );
      for (final id in pageIds) {
        if (_repostToggles.wanted(id) != false) {
          _reposts.add(
            CommunityRepost(
              workId: id,
              reposterId: me,
              reposterName: name,
              repostedAt: atById[id] ?? DateTime.now(),
            ),
          );
        }
      }
      _repostCursor = page.nextCursor;
      _repostListLoaded = true;
      _repostPageError = null;
      _pruneUnconfirmed();
      return true;
    } on NiarimApiException catch (error) {
      if (!current()) return false;
      _repostPageError = error;
      _lastError = error;
      return false;
    } on Object catch (error) {
      if (!current()) return false;
      _repostPageError = _unreadablePage(error);
      return false;
    }
  }

  /// The accounts on the viewer's own following list in the order read so
  /// far (an account unfollowed since stays, so its row can follow again).
  List<String> get ownFollowingListIds =>
      List.unmodifiable(_ownFollowingListIds);
  bool get hasLoadedOwnFollowingPage => _ownFollowingListLoaded;
  bool get hasMoreOwnFollowing =>
      _ownFollowingListLoaded && _ownFollowingCursor != null;
  bool get isLoadingOwnFollowing => _ownFollowingRequest != null;
  NiarimApiException? get ownFollowingPageError => _ownFollowingPageError;

  /// バックエンドから新着一覧を取り直して[works]へ反映する。
  ///
  /// [api]がnull（デプロイ前）のときは何もしないでfalseを返す
  /// ＝ダミーデータのまま。失敗しても**手元の一覧は消さない**
  /// （画面が真っ白になるより、古い内容が残っているほうがましなため）。
  /// 失敗の理由は[lastError]に入る。
  Future<bool> refreshFromBackend() async {
    final client = api;
    if (client == null) return false;
    final epoch = ++_latestEpoch;
    _latestCursor = null;
    _isLoading = true;
    _lastError = null;
    notifyListeners();
    try {
      final page = await client.latestWorksPage(limit: pageSize);
      if (_disposed || epoch != _latestEpoch) return false;
      _latestCursor = page.nextCursor;
      _mergeLatest([for (final w in page.works) w.toCommunityWork()]);
      _hasFetchedLatest = true;
      return true;
    } on NiarimApiException catch (e) {
      if (_disposed) return false;
      _lastError = e;
      return false;
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Append a real next server page instead of downloading every work.
  Future<bool> loadMoreLatest() async {
    final client = api;
    final cursor = _latestCursor;
    if (client == null || cursor == null || _fetchingMoreLatest) return false;
    final epoch = _latestEpoch;
    _fetchingMoreLatest = true;
    notifyListeners();
    try {
      final page = await client.latestWorksPage(
        limit: pageSize,
        cursor: cursor,
      );
      if (_disposed || epoch != _latestEpoch) return false;
      _latestCursor = page.nextCursor;
      for (final apiWork in page.works) {
        final work = _plazaCopy(apiWork);
        _latestIds.add(work.id);
        _upsert(work);
      }
      _pruneUnconfirmed();
      notifyListeners();
      return true;
    } on NiarimApiException catch (error) {
      if (!_disposed && epoch == _latestEpoch) _lastError = error;
      return false;
    } finally {
      _fetchingMoreLatest = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> refreshSearch({
    required String query,
    required bool tagMode,
    required bool exact,
  }) async {
    final client = api;
    if (client == null) return false;
    final epoch = ++_searchEpoch;
    _isSearching = true;
    _searchError = null;
    _searchReady = true;
    _searchQuery = query;
    _searchTagMode = tagMode;
    _searchExact = exact;
    _searchCursor = null;
    _searchIds = {};
    notifyListeners();
    try {
      final page = await client.latestWorksPage(
        limit: pageSize,
        query: query,
        tagMode: tagMode,
        exact: exact,
      );
      if (_disposed || epoch != _searchEpoch) return false;
      _isSearching = false;
      _searchCursor = page.nextCursor;
      _searchIds = {for (final w in page.works) w.workId};
      for (final w in page.works) {
        _upsert(_plazaCopy(w));
      }
      _pruneUnconfirmed();
      notifyListeners();
      return true;
    } on NiarimApiException catch (error) {
      if (!_disposed && epoch == _searchEpoch) {
        _isSearching = false;
        _searchError = error;
        _lastError = error;
        notifyListeners();
      }
      return false;
    }
  }

  Future<bool> loadMoreSearch() async {
    final client = api;
    final cursor = _searchCursor;
    if (client == null || cursor == null || _fetchingMoreSearch) return false;
    final epoch = _searchEpoch;
    _fetchingMoreSearch = true;
    notifyListeners();
    try {
      final page = await client.latestWorksPage(
        limit: pageSize,
        cursor: cursor,
        query: _searchQuery,
        tagMode: _searchTagMode,
        exact: _searchExact,
      );
      if (_disposed || epoch != _searchEpoch) return false;
      _searchCursor = page.nextCursor;
      for (final w in page.works) {
        _searchIds.add(w.workId);
        _upsert(_plazaCopy(w));
      }
      _pruneUnconfirmed();
      notifyListeners();
      return true;
    } on NiarimApiException catch (error) {
      if (!_disposed && epoch == _searchEpoch) {
        _searchError = error;
        _lastError = error;
      }
      return false;
    } finally {
      _fetchingMoreSearch = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// ランキングを取得する（画面側がタブごとに呼ぶ）。
  /// [api]がnullなら手元のダミーデータから作った一覧を返す。
  Future<List<CommunityWork>> fetchRanking(
    RankingPeriod period, {
    bool ascending = false,
    bool sortBookmarks = false,
  }) async {
    final client = api;
    if (client == null) return discoverableWorks;
    final epoch = ++_rankingEpoch;
    final revision = _accountRevision;
    final blockEdits = _blockEdits;
    _isFetchingRanking = true;
    _rankingError = null;
    notifyListeners();
    _rankingCursor = null;
    // A newly fetched ranking replaces the prior ordering atomically.
    try {
      final page = await client.ranking(
        period,
        ascending: ascending,
        sortBookmarks: sortBookmarks,
      );
      if (_disposed || epoch != _rankingEpoch) return const [];
      _isFetchingRanking = false;
      _rankingCursor = page.nextCursor;
      _lastError = null;
      _learnRankingBlocks(page.works, revision, blockEdits);
      _periodRankingBookmarkCounts
        ..clear()
        ..addEntries([
          for (final work in page.works)
            if ((work.periodBookmarkCount ?? work.periodRepostCount)
                case final score?)
              MapEntry(work.workId, score),
        ]);
      _rankingPlaces
        ..clear()
        ..addEntries([
          for (final work in page.works)
            if (work.rankingPlace case final place? when place > 0)
              MapEntry(work.workId, place),
        ]);
      final ranked = [for (final w in page.works) _plazaCopy(w)];
      // Ranked works join the one store, so their detail, tags and the
      // viewer's filters work on the same copy as every other surface.
      for (final work in ranked) {
        _upsert(work);
      }
      _rankingIds = [for (final work in ranked) work.id];
      _pruneUnconfirmed();
      notifyListeners();
      return rankedWorks;
    } on NiarimApiException catch (e) {
      if (_disposed || epoch != _rankingEpoch) return const [];
      _isFetchingRanking = false;
      _rankingError = e;
      _lastError = e;
      // The previous period's order must not stand in for this one.
      _rankingIds = const [];
      _periodRankingBookmarkCounts.clear();
      _rankingPlaces.clear();
      _pruneUnconfirmed();
      notifyListeners();
      return const [];
    }
  }

  Future<bool> loadMoreRanking(
    RankingPeriod period, {
    bool ascending = false,
    bool sortBookmarks = false,
  }) {
    // A page already on its way is shared: the posted-order ranking reads
    // every page in a loop, and a scroll-triggered page must not make that
    // loop give up on the pages after it.
    if (_rankingPageRequest case final pending?) return pending;
    final request = _loadMoreRankingPage(
      period,
      ascending: ascending,
      sortBookmarks: sortBookmarks,
    );
    _rankingPageRequest = request;
    request.then((_) {
      if (identical(_rankingPageRequest, request)) {
        _rankingPageRequest = null;
      }
    });
    return request;
  }

  Future<bool> _loadMoreRankingPage(
    RankingPeriod period, {
    bool ascending = false,
    bool sortBookmarks = false,
  }) async {
    final client = api;
    final cursor = _rankingCursor;
    if (client == null || cursor == null || _fetchingMoreRanking) return false;
    final epoch = _rankingEpoch;
    final revision = _accountRevision;
    final blockEdits = _blockEdits;
    _fetchingMoreRanking = true;
    notifyListeners();
    try {
      final page = await client.ranking(
        period,
        cursor: cursor,
        ascending: ascending,
        sortBookmarks: sortBookmarks,
      );
      if (_disposed || epoch != _rankingEpoch) return false;
      _rankingCursor = page.nextCursor;
      _learnRankingBlocks(page.works, revision, blockEdits);
      // The server pages a live list: a work that rose from the next page
      // between the two reads comes again. Keep its first place (each card
      // and its key appear once) and only refresh the work itself.
      final listed = _rankingIds.toSet();
      for (final w in page.works) {
        if (listed.contains(w.workId)) {
          _upsert(_plazaCopy(w));
          continue;
        }
        listed.add(w.workId);
        if ((w.periodBookmarkCount ?? w.periodRepostCount) case final score?) {
          _periodRankingBookmarkCounts[w.workId] = score;
        }
        if (w.rankingPlace case final place? when place > 0) {
          _rankingPlaces[w.workId] = place;
        }
        _rankingIds.add(w.workId);
        _upsert(_plazaCopy(w));
      }
      _pruneUnconfirmed();
      notifyListeners();
      return true;
    } on NiarimApiException catch (error) {
      if (!_disposed && epoch == _rankingEpoch) {
        _rankingError = error;
        _lastError = error;
      }
      return false;
    } finally {
      _fetchingMoreRanking = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// The server marks the ranking works whose author this viewer blocked
  /// (it keeps them in their place instead of closing the gap): take those
  /// blocks in, so the cards stand in for the works even before the list
  /// of blocked users was read. A reply from an account the viewer has
  /// since left, or read before the viewer blocked or unblocked someone
  /// here, teaches nothing (it could bring back a block just lifted).
  void _learnRankingBlocks(
    Iterable<ApiWork> works,
    int revision,
    int blockEdits,
  ) {
    if (!_isCurrentAccount(revision) || blockEdits != _blockEdits) return;
    for (final work in works) {
      if (work.authorBlockedByViewer && work.authorId.isNotEmpty) {
        _blockedAuthorIds.add(work.authorId);
      }
    }
  }

  // With a backend the store starts empty rather than showing dummy works
  // until the first fetch. A release build never shows the sample works:
  // without a backend it shows the normal empty state.
  late final List<CommunityWork> _works = api == null && !kReleaseMode
      ? buildDummyCommunityWorks()
      : <CommunityWork>[];
  final Set<String> _bookmarkedIds = {};
  // お気に入り作者（フォロー、Task#144）のNIARIM User ID集合。
  // バックエンド接続時はサーバーのフォロー中一覧（[loadSocial]）で
  // 埋め、トグルはサーバーへ送る。未接続時はアプリ内一時状態のみ。
  final Set<String> _favoriteAuthorIds = {};
  // Followed authors' names from the server's following list, for the
  // 「○○さんがリポスト」 label of their reposts.
  final Map<String, String> _followedNames = {};

  static const _hideAiImageVideoKey = 'community.hideGenerativeAiImageVideo';
  static const _mutedWordsKey = 'community.mutedWords';
  static const _mutedTagsKey = 'community.mutedTags';
  static const _mutedAuthorsKey = 'community.mutedAuthors';
  static const _mutedWorksKey = 'community.mutedWorks.v1';
  static const _alwaysVisibleWorksKey = 'community.alwaysVisibleWorks.v1';
  static const _displayFiltersKey = 'community.displayFilters.v1';
  static const _plazaOrientationKey = 'community.plazaOrientation.v1';
  bool _hideGenerativeAiImageVideo = false;
  CommunityOrientation _plazaOrientation = CommunityOrientation.landscape;
  bool _plazaOrientationChosen = false;
  Map<String, Object?> _displayFilters = const {};
  final Set<String> _mutedWords = {};
  final Set<String> _mutedTags = {};
  final Set<String> _mutedAuthorIds = {};
  final Set<String> _blockedAuthorIds = {};

  /// Counts the viewer's own block changes and reads of the block list, so a
  /// reply read before one of them does not undo it.
  int _blockEdits = 0;
  final Set<String> _mutedWorkIds = {};
  final Set<String> _alwaysVisibleWorkIds = {};
  final Set<String> _temporaryVisibleWorkIds = {};

  /// Ranking works by blocked authors the viewer chose to see for now. They
  /// go away with the temporary unmutes (leaving the tab or the plaza).
  final Set<String> _revealedBlockedWorkIds = {};

  bool get hideGenerativeAiImageVideo => _hideGenerativeAiImageVideo;

  /// 作品広場の表示フィルター（投稿日・動画の長さ・ブックマーク数など）を
  /// 作品広場の画面が書いた形のまま覚えたもの。ダイアログの「保存」で残し、
  /// 作品広場を出て戻っても・起動し直しても同じ絞り込みで開く（以前は画面の
  /// 中だけに持ち、出入りで消えていた）。中身を読むのは作品広場の画面。
  Map<String, Object?> get displayFilters => _displayFilters;

  Future<void> setDisplayFilters(Map<String, Object?> filters) async {
    await contentFiltersReady;
    if (_disposed) return;
    _displayFilters = Map.unmodifiable(filters);
    final prefs = await SharedPreferences.getInstance();
    if (filters.isEmpty) {
      await prefs.remove(_displayFiltersKey);
    } else {
      await prefs.setString(_displayFiltersKey, jsonEncode(filters));
    }
  }

  /// 作品広場の一覧がいま出している側（横画面・縦画面）。作品広場の
  /// どのタブ・投稿者のページも同じ側を出し、起動し直しても残す。投稿を
  /// 終えたときは、投稿した作品の側へ移す（投稿した作品が一覧に見えずに
  /// 戸惑わないように）。
  CommunityOrientation get plazaOrientation => _plazaOrientation;

  Future<void> setPlazaOrientation(CommunityOrientation orientation) async {
    if (_disposed) return;
    // A choice made before the saved side was read wins over the saved one.
    _plazaOrientationChosen = true;
    if (orientation == _plazaOrientation) return;
    _plazaOrientation = orientation;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_plazaOrientationKey, orientation.name);
    } catch (error) {
      debugPrint('Community orientation could not be saved: $error');
    }
  }

  Set<String> get mutedWords => Set.unmodifiable(_mutedWords);
  Set<String> get mutedTags => Set.unmodifiable(_mutedTags);
  Set<String> get mutedAuthorIds => Set.unmodifiable(_mutedAuthorIds);
  bool isAuthorMuted(String authorId) => _mutedAuthorIds.contains(authorId);
  bool isAuthorBlocked(String id) => _blockedAuthorIds.contains(id);

  Future<Set<String>> loadBlockedAuthors() async {
    final client = api;
    if (client == null) return const {};
    final revision = _accountRevision;
    final ids = await _awaitInAccount(client.blockedAuthors(), revision);
    _blockEdits++;
    _blockedAuthorIds
      ..clear()
      ..addAll(ids);
    notifyListeners();
    return ids;
  }

  Future<void> setAuthorBlocked(String id, bool blocked) async {
    final client = api;
    if (client == null) throw StateError('Community API unavailable');
    await _awaitInAccount(
      client.setAuthorBlocked(id, blocked),
      _accountRevision,
    );
    _blockEdits++;
    // A work shown for now under an earlier block does not outlive it.
    _revealedBlockedWorkIds.removeWhere(
      (workId) => byId(workId)?.authorId == id,
    );
    if (blocked) {
      _blockedAuthorIds.add(id);
      // The server ends the follows both ways with the block (and does not
      // bring them back on unblock): drop the follow here at once and read
      // both accounts' counts again.
      final wasFollowing = _favoriteAuthorIds.remove(id);
      _followedNames.remove(id);
      _followerCounts.remove(id);
      _followingCounts.remove(id);
      final me = _selfId;
      if (me != null) {
        _followerCounts.remove(me);
        _followingCounts.remove(me);
        unawaited(refreshFollowerCount(me));
      }
      unawaited(refreshFollowerCount(id));
      if (wasFollowing) unawaited(refreshFollowingFeed());
    } else {
      _blockedAuthorIds.remove(id);
    }
    notifyListeners();
    unawaited(refreshFromBackend());
  }

  bool isWorkExplicitlyMuted(String id) => _mutedWorkIds.contains(id);

  /// Whether the ranking card of [work] stands in for a work by an author
  /// the viewer blocked: the place is kept, the work is not shown.
  bool isBlockedPlaceholder(CommunityWork work) =>
      !work.isUnavailable &&
      isAuthorBlocked(work.authorId) &&
      !_revealedBlockedWorkIds.contains(work.id);

  /// Whether the viewer chose to see [work], by an author they blocked, for
  /// now. The block stays: the work opens read only (see
  /// [opensBlockedAuthorWorkReadOnly]) and cannot be bookmarked.
  bool isBlockedWorkRevealed(CommunityWork work) =>
      !work.isUnavailable &&
      isAuthorBlocked(work.authorId) &&
      _revealedBlockedWorkIds.contains(work.id);

  /// Whether [workId] is a blocked author's work the viewer chose to see for
  /// now. Such a work opens read only: its description, playback status and
  /// comments are asked for with the read-only flag, and every action the
  /// block forbids (bookmark, repost, follow, tags, the author's page) is
  /// left out.
  bool opensBlockedAuthorWorkReadOnly(String workId) {
    final work = byId(workId);
    return work != null &&
        work.isNiarimPublished &&
        isBlockedWorkRevealed(work);
  }

  void revealBlockedWorkTemporarily(String id) {
    if (_disposed || !_revealedBlockedWorkIds.add(id)) return;
    notifyListeners();
  }

  void hideBlockedWorkAgain(String id) {
    if (_disposed || !_revealedBlockedWorkIds.remove(id)) return;
    notifyListeners();
  }

  /// Device-local view only. The server's ranking and publication remain intact.
  bool isWorkMuted(CommunityWork work) {
    if (isAuthorBlocked(work.authorId)) return true;
    // 隠れたカードの「この作品を再表示」は、作者のミュートで隠れた作品にも
    // 効く（以前は作者のミュートを先に見て、押しても隠れたままだった）。
    // ブロックは作品ごとには外せない。
    if (_temporaryVisibleWorkIds.contains(work.id) ||
        _alwaysVisibleWorkIds.contains(work.id)) {
      return false;
    }
    return isAuthorMuted(work.authorId) ||
        _mutedWorkIds.contains(work.id) ||
        !_passesContentFilters(work);
  }

  Future<void> setWorkMuted(String id) async {
    await contentFiltersReady;
    if (_disposed || id.isEmpty) return;
    _mutedWorkIds.add(id);
    _alwaysVisibleWorkIds.remove(id);
    _temporaryVisibleWorkIds.remove(id);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_mutedWorksKey, _mutedWorkIds.toList()..sort());
    await prefs.setStringList(
      _alwaysVisibleWorksKey,
      _alwaysVisibleWorkIds.toList()..sort(),
    );
  }

  Future<void> unmuteWork(String id, {required bool permanently}) async {
    await contentFiltersReady;
    if (_disposed || id.isEmpty) return;
    if (permanently) {
      _mutedWorkIds.remove(id);
      _temporaryVisibleWorkIds.remove(id);
      _alwaysVisibleWorkIds.add(id);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_mutedWorksKey, _mutedWorkIds.toList()..sort());
      await prefs.setStringList(
        _alwaysVisibleWorksKey,
        _alwaysVisibleWorkIds.toList()..sort(),
      );
    } else {
      _temporaryVisibleWorkIds.add(id);
    }
    notifyListeners();
  }

  void clearTemporaryUnmutes() {
    if (_disposed ||
        (_temporaryVisibleWorkIds.isEmpty && _revealedBlockedWorkIds.isEmpty)) {
      return;
    }
    _temporaryVisibleWorkIds.clear();
    _revealedBlockedWorkIds.clear();
    notifyListeners();
  }

  /// Never completes with an error: unreadable settings fall back to
  /// showing everything, so the setters below, which wait for this, keep
  /// working.
  Future<void> _loadContentFilters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _hideGenerativeAiImageVideo =
          prefs.readBool(_hideAiImageVideoKey) ?? false;
      _mutedWords
        ..clear()
        ..addAll(
          (prefs.readStringList(_mutedWordsKey) ?? const [])
              .map((e) => e.trim().toLowerCase())
              .where((e) => e.isNotEmpty),
        );
      _mutedTags
        ..clear()
        ..addAll(
          (prefs.readStringList(_mutedTagsKey) ?? const [])
              .map(_tagKey)
              .where((e) => e.isNotEmpty),
        );
      _mutedAuthorIds
        ..clear()
        ..addAll(
          (prefs.readStringList(_mutedAuthorsKey) ?? const []).where(
            (id) => id.isNotEmpty,
          ),
        );
      _mutedWorkIds
        ..clear()
        ..addAll(prefs.readStringList(_mutedWorksKey) ?? const []);
      _alwaysVisibleWorkIds
        ..clear()
        ..addAll(prefs.readStringList(_alwaysVisibleWorksKey) ?? const []);
      _displayFilters = _decodeDisplayFilters(
        prefs.readString(_displayFiltersKey),
      );
      if (!_plazaOrientationChosen) {
        _plazaOrientation =
            CommunityOrientationX.fromName(
              prefs.readString(_plazaOrientationKey),
            ) ??
            _plazaOrientation;
      }
    } catch (error) {
      debugPrint('Community content filters could not be restored: $error');
    }
    if (!_disposed) notifyListeners();
  }

  /// 読めない保存（壊れたJSON・型違い）は絞り込まない（何も消さない）。
  static Map<String, Object?> _decodeDisplayFilters(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return Map.unmodifiable(decoded);
    } on FormatException catch (error) {
      debugPrint('Community display filters could not be read: $error');
    }
    return const {};
  }

  /// Refresh in-memory rules after importing a portable device backup.
  Future<void> reloadLocalContentFilters() => _loadContentFilters();

  Future<void> setHideGenerativeAiImageVideo(bool value) async {
    await contentFiltersReady;
    if (_disposed) return;
    _hideGenerativeAiImageVideo = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hideAiImageVideoKey, value);
  }

  /// Splits what the viewer typed into mute entries: separated by commas
  /// (ASCII or full-width), 「、」 or new lines, trimmed and lower-cased.
  static List<String> parseFilterInput(String raw) => [
    for (final part in raw.split(RegExp(r'[,，、\n]')))
      if (part.trim().toLowerCase() case final entry when entry.isNotEmpty)
        entry,
  ];

  /// A tag as compared for muting: leading # signs (ASCII or full-width)
  /// and the spaces around them are not part of it, so 「#作画」,
  /// 「＃ 作画」 and 「# #作画」 all mute the tag 「作画」. (Stripping the
  /// # without trimming again left 「 作画」, which never matched.)
  static String _tagKey(String tag) =>
      tag.trim().toLowerCase().replaceFirst(RegExp(r'^[#＃\s]+'), '').trim();

  Future<void> setMutedWords(Iterable<String> values) async {
    await contentFiltersReady;
    if (_disposed) return;
    _mutedWords
      ..clear()
      ..addAll(
        values.map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty),
      );
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_mutedWordsKey, _mutedWords.toList()..sort());
  }

  Future<void> setMutedTags(Iterable<String> values) async {
    await contentFiltersReady;
    if (_disposed) return;
    _mutedTags
      ..clear()
      ..addAll(values.map(_tagKey).where((e) => e.isNotEmpty));
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_mutedTagsKey, _mutedTags.toList()..sort());
  }

  /// Viewer-only mute, independent of Google sign-in and of the backend block
  /// endpoint. A muted author's works disappear from discovery/search without
  /// sending a notification to that author.
  Future<void> setAuthorMuted(String authorId, bool muted) async {
    await contentFiltersReady;
    if (_disposed || authorId.isEmpty) return;
    if (muted) {
      _mutedAuthorIds.add(authorId);
    } else {
      _mutedAuthorIds.remove(authorId);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _mutedAuthorsKey,
      _mutedAuthorIds.toList()..sort(),
    );
  }

  bool _passesContentFilters(CommunityWork work) {
    if (_mutedAuthorIds.contains(work.authorId)) return false;
    if (_hideGenerativeAiImageVideo && work.containsGenerativeAiImageOrVideo) {
      return false;
    }
    // ミュートワードは作品タイトルだけを対象にする。作者名や作品広場の
    // ユーザータグへ波及させない（タグは下のミュートタグで独立判定）。
    final title = work.title.toLowerCase();
    if (_mutedWords.any(title.contains)) return false;

    // ミュートタグは作品広場で作品に設定されたタグだけが対象。
    // YouTube側のメタデータやタイトル中の #文字列 はタグ扱いしない。
    final communityTags = work.tags.map(_tagKey);
    if (communityTags.any(_mutedTags.contains)) return false;
    return true;
  }

  // リポスト（Task#145の調査を受けた新機能）。誰が・どの作品を・いつ
  // リポストしたかの記録。自分（kDummySelfAuthorId）のリポストは実際に
  // ボタン操作で追加・削除できるが、他のダミー作者のリポストは
  // 「フォロー中の作者タブに他者の作品が混ざる」見た目を最初から確認
  // できるよう、_buildDummyRepostsで固定シードの乱数によりあらかじめ
  // 何件か生成しておく。
  // Demo social data exists only without a backend: it must never be
  // attributed to real users' works.
  late final List<CommunityRepost> _reposts = api == null
      ? _buildDummyReposts(_works)
      : <CommunityRepost>[];
  // 他のダミー作者同士が誰をフォローしているかの表示確認用ダミーデータ
  // （固定シードの乱数で生成）。表示時はここへ「自分がフォローして
  // いれば自分自身のID」を加算する（followerIdsOf参照）。
  late final Map<String, Set<String>> _dummyFollowersByAuthor = api == null
      ? _buildDummyFollowersByAuthor(_works)
      : {};
  final CommunityMilestoneStore _milestoneStore = CommunityMilestoneStore();
  List<CommunityMilestoneEvent> _milestoneEvents = [];
  final Map<String, int> _followerCounts = {};
  final Map<String, int> _followingCounts = {};

  @visibleForTesting
  void replaceWorksForTest(Iterable<CommunityWork> works) {
    _works
      ..clear()
      ..addAll(works);
  }

  List<CommunityWork> get works => List.unmodifiable(_works);
  Set<String> get bookmarkedIds => Set.unmodifiable(_bookmarkedIds);

  /// The viewer's bookmarks, newest first, as their filters allow.
  /// Their own works remain visible even when hidden from other viewers.
  /// With a backend these are the pages of the bookmark list read so far
  /// ([loadMoreBookmarks]).
  List<CommunityWork> get bookmarkedWorksForViewer => [
    for (final id in api == null ? bookmarkedIdsNewestFirst : _bookmarkListIds)
      if (_bookmarkedIds.contains(id))
        if (byId(id) case final work? when !isAuthorBlocked(work.authorId))
          work,
  ];

  List<String> get bookmarkedIdsNewestFirst =>
      _bookmarkedIds.toList().reversed.toList();
  Set<String> get favoriteAuthorIds => Set.unmodifiable(_favoriteAuthorIds);

  /// 新着・ランキングなど「発見」用の一覧に出す作品（NIARIM側で非公開に
  /// した作品を除外する。13章：YouTube側が非公開・削除の場合も表示を
  /// 強制停止する設計だが、ダミーデータにはYouTube側状態の概念が無いため
  /// ここではNIARIM側設定のみを対象にする）。
  // Keep the raw discoverable slots, including muted works, so ranking
  // positions do not shift when a viewer mutes an author or keyword.
  // Individual feeds/author lists apply the viewer's filters separately.
  List<CommunityWork> get discoverableWorks => _works
      .where(
        (w) =>
            w.isNiarimPublished &&
            !w.isUnavailable &&
            !isAuthorBlocked(w.authorId),
      )
      .toList();

  /// Whether a work may appear in public discovery surfaces for the
  /// current viewer. Owner-only management screens intentionally bypass this.
  bool isDiscoverableForViewer(CommunityWork work) =>
      !work.isUnavailable && work.isNiarimPublished && !isWorkMuted(work);

  CommunityWork? byId(String workId) {
    final index = _indexOf(workId);
    return index == -1 ? null : _works[index];
  }

  /// [authorId]の投稿作品一覧。[includeHidden]がfalse（既定）の場合は
  /// NIARIM側で非公開にした作品を除外する。投稿者本人が自分の投稿者別
  /// 作品一覧を開く場合のみ[includeHidden]をtrueにして、非公開中の作品も
  /// 確認・再公開できるようにする。
  List<CommunityWork> worksByAuthor(
    String authorId, {
    bool includeHidden = false,
  }) => _works
      .where(
        (w) =>
            w.authorId == authorId &&
            (includeHidden || isDiscoverableForViewer(w)),
      )
      .toList();

  int _indexOf(String workId) => _works.indexWhere((w) => w.id == workId);

  /// The signed-in poster's NIARIM user id, from GET /me/works. Without a
  /// backend the dummy self author stands in; with one, nothing is the
  /// viewer's own until it is known.
  String? get currentUserId => _currentUserId;
  String? _currentUserId;

  // With a backend the store holds what the server last confirmed: the
  // latest page, the last ranking, the signed-in poster's own works, the
  // following feed (followed authors' works and reposts), the viewer's
  // bookmarks and the author pages opened.
  Set<String> _latestIds = {};
  List<String> _rankingIds = const [];
  final Set<String> _ownIds = {};
  Set<String> _feedIds = {};
  Set<String> _bookmarkWorkIds = {};
  final Map<String, Set<String>> _authorPageIds = {};

  /// Use the latest server order. A work removed or made private since that
  /// fetch simply disappears; displayed positions are compacted.
  /// The server keeps two kinds of slots in place for the viewer: a work by
  /// an author the viewer blocked (a stand-in card, see
  /// [isBlockedPlaceholder]) and a redacted slot for a work by an author
  /// who blocked the viewer ([CommunityWork.isUnavailable]).
  List<CommunityWork> get rankedWorks => [
    for (final id in _rankingIds)
      if (byId(id) case final work?
          when work.isUnavailable || work.isNiarimPublished)
        work,
  ];

  /// Check one card immediately before opening it. The inexpensive, strongly
  /// consistent metadata-free endpoint protects against a privacy change
  /// between the last ranking fetch and the tap. No per-list polling is needed.
  Future<bool> validateRankingWorkForOpen(String workId) async {
    final client = api;
    if (client == null) return true;
    final epoch = _rankingEpoch;
    if (!_rankingIds.contains(workId)) return false;
    final revision = _accountRevision;
    final blockEdits = _blockEdits;
    try {
      final checked = await client.rankingVisibility([workId]);
      if (_disposed || epoch != _rankingEpoch) return false;
      if (checked.authorBlockedByViewer.contains(workId)) {
        // Blocked meanwhile (on another device): the card keeps its place
        // and stands in for the work.
        final authorId = byId(workId)?.authorId ?? '';
        if (_isCurrentAccount(revision) &&
            blockEdits == _blockEdits &&
            authorId.isNotEmpty) {
          _blockedAuthorIds.add(authorId);
          notifyListeners();
        }
        return false;
      }
      final hidden = checked.hidden;
      if (hidden.contains(workId)) {
        _rankingIds.remove(workId);
        _periodRankingBookmarkCounts.remove(workId);
        _rankingPlaces.remove(workId);
        _pruneUnconfirmed();
        notifyListeners();
        return false;
      }
      return true;
    } catch (error) {
      if (!_disposed && epoch == _rankingEpoch) {
        debugPrint('Could not verify ranking visibility: $error');
      }
      return false; // Never open a work while visibility cannot be verified.
    }
  }

  void setCurrentUserId(String? id) {
    if (_currentUserId == id) return;
    if (_currentUserId != null) forgetOwner();
    _currentUserId = id;
    _milestoneEvents = [];
    loadMilestones();
    notifyListeners();
  }

  /// Whether the viewer posted [work], and so may change its settings and
  /// still sees it when it is hidden or filtered out.
  bool isOwnWork(CommunityWork work) => isOwnAuthor(work.authorId);

  bool isOwnAuthor(String authorId) => authorId == _selfId;

  /// Who the viewer is as a reposter, follower or bookmarker: the signed-in
  /// poster with a backend (null until known), the dummy self without one.
  String? get _selfId =>
      _currentUserId ?? (api == null ? kDummySelfAuthorId : null);

  static const _ownerByAccountPrefix = 'community.ownerByAccount.';

  /// Takes back the NIARIM user id this device last learned for the Google
  /// account [accountKey], so the poster is recognised as such (their own
  /// settings, their hidden works) from the start, before GET /me/works
  /// answers. A Google account always maps to the same NIARIM user, so
  /// the remembered id cannot belong to someone else.
  Future<void> restoreOwner(String accountKey) async {
    final revision = _accountRevision;
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.readString('$_ownerByAccountPrefix$accountKey');
      if (_isCurrentAccount(revision) && id != null && _currentUserId == null) {
        _currentUserId = id;
        notifyListeners();
      }
    } catch (error) {
      debugPrint('Community owner could not be restored: $error');
    }
  }

  /// Learns who the signed-in poster is from GET /me/works and keeps their
  /// works, hidden ones included, in the store so their detail and author
  /// pages open. With [accountKey] (the Google account) the id is
  /// remembered for [restoreOwner]. Returns the page, or null without a
  /// backend.
  Future<ApiMyWorks?> loadOwnWorks({String? accountKey}) async {
    final client = api;
    if (client == null) return null;
    final revision = _accountRevision;
    final ApiMyWorks page;
    _ownCursor = null;
    try {
      page = await _awaitInAccount(client.myWorks(), revision);
    } on CommunityAccountChangedException {
      return null;
    }
    if (!_isCurrentAccount(revision)) return null;
    setCurrentUserId(page.authorId);
    _ownCursor = page.nextCursor;
    _ownIds.clear();
    for (final apiWork in page.works) {
      final work = _plazaCopy(apiWork);
      _ownIds.add(work.id);
      _upsert(work);
    }
    _pruneUnconfirmed();
    notifyListeners();
    await _observeOwnMilestones(
      ownWorks: [for (final id in _ownIds) ?byId(id)],
    );
    final id = page.authorId;
    if (accountKey != null && id != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('$_ownerByAccountPrefix$accountKey', id);
      } catch (error) {
        debugPrint('Community owner could not be remembered: $error');
      }
    }
    return page;
  }

  Future<ApiMyWorks?> loadMoreOwnWorks() async {
    final client = api;
    final cursor = _ownCursor;
    if (client == null || cursor == null || _fetchingMoreOwn) return null;
    final revision = _accountRevision;
    final owner = _currentUserId;
    _fetchingMoreOwn = true;
    try {
      final page = await _awaitInAccount(
        client.myWorks(cursor: cursor),
        revision,
      );
      if (!_isCurrentAccount(revision) || page.authorId != owner) return null;
      _ownCursor = page.nextCursor;
      for (final apiWork in page.works) {
        final work = _plazaCopy(apiWork);
        _ownIds.add(work.id);
        _upsert(work);
      }
      notifyListeners();
      return page;
    } on CommunityAccountChangedException {
      return null;
    } finally {
      _fetchingMoreOwn = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// With a backend and a known poster, takes in which works the viewer
  /// bookmarked and reposted and whom they follow (IDs only, one read).
  /// The following feed is loaded separately when its tab is opened
  /// ([refreshFollowingFeed]); the lists with their works and names are read
  /// page by page ([loadMoreBookmarks], [refreshOwnFollowing]).
  Future<bool> loadSocial() {
    if (api == null || _currentUserId == null) return Future.value(false);
    if (_socialRequest case final pending?) return pending;
    final completer = Completer<bool>();
    final request = completer.future;
    _socialRequest = request;
    _loadSocial().then(
      (value) {
        if (identical(_socialRequest, request)) _socialRequest = null;
        completer.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        if (identical(_socialRequest, request)) _socialRequest = null;
        completer.completeError(error, stack);
      },
    );
    return request;
  }

  Future<bool> _loadSocial() async {
    final client = api;
    final me = _currentUserId;
    if (client == null || me == null) return false;
    final revision = _accountRevision;
    _isSocialLoading = true;
    _socialError = null;
    notifyListeners();
    // Toggles that are done are in what the server sends; only those still
    // on their way can be missing from it.
    _bookmarkToggles.settle();
    _followToggles.settle();
    _repostToggles.settle();
    try {
      final state = await client.socialState();
      if (!_isCurrentAccount(revision)) return false;
      // The server lists newest first; the set keeps oldest first.
      final bookmarked = _bookmarkToggles.applyTo(state.bookmarks.reversed);
      _bookmarkedIds
        ..clear()
        ..addAll(bookmarked);
      final following = _followToggles.applyTo(state.following);
      _favoriteAuthorIds
        ..clear()
        ..addAll(following);
      _followedNames.removeWhere((id, _) => !_favoriteAuthorIds.contains(id));
      final ownBefore = {
        for (final r in _reposts)
          if (r.reposterId == me) r.workId: r,
      };
      _reposts.removeWhere((r) => r.reposterId == me);
      final reposted = {for (final r in state.reposts) r.workId: r.repostedAt};
      for (final workId in _repostToggles.applyTo(reposted.keys)) {
        _reposts.add(
          ownBefore[workId] ??
              CommunityRepost(
                workId: workId,
                reposterId: me,
                reposterName: '',
                repostedAt: reposted[workId] ?? DateTime.now(),
              ),
        );
      }
      // Do not fetch every followed author's works and reposts at session
      // startup. The following tab refreshes its feed when the user opens it;
      // this keeps login and the other plaza tabs independent of follow count.
      _hasLoadedSocial = true;
      return true;
    } on NiarimApiException catch (error) {
      if (!_isCurrentAccount(revision)) return false;
      _lastError = error;
      _socialError = error;
      return false;
    } on FormatException catch (error) {
      // A reply without the lists must not empty what the app knows.
      if (!_isCurrentAccount(revision)) return false;
      _socialError = _unreadablePage(error);
      return false;
    } finally {
      if (_isCurrentAccount(revision)) {
        _isSocialLoading = false;
        notifyListeners();
      }
    }
  }

  /// Reads the first page of the signed-in viewer's bookmark list again
  /// (pull to refresh). Follows, rankings and other tabs are not refetched.
  Future<bool> refreshViewerBookmarks() {
    if (api == null || _currentUserId == null) return Future.value(false);
    _bookmarkListGeneration++;
    return _requestBookmarkPage(first: true);
  }

  /// Reads the next page of the viewer's bookmark list (the first when none
  /// has been read). A page already on its way is shared. Returns false when
  /// there is no more to read or it failed ([bookmarkPageError]).
  Future<bool> loadMoreBookmarks() {
    if (api == null || _currentUserId == null) return Future.value(false);
    if (_bookmarkPageRequest case final pending?) return pending;
    if (_bookmarkListLoaded && _bookmarkCursor == null) {
      return Future.value(false);
    }
    return _requestBookmarkPage(first: !_bookmarkListLoaded);
  }

  /// Reads every page of the viewer's bookmark list left (for an order other
  /// than the newest bookmark first). Returns false when a page failed.
  Future<bool> loadAllBookmarks() async {
    final revision = _accountRevision;
    while (!_bookmarkListLoaded || _bookmarkCursor != null) {
      if (!await loadMoreBookmarks() || !_isCurrentAccount(revision)) {
        return false;
      }
    }
    return true;
  }

  Future<bool> _requestBookmarkPage({required bool first}) {
    final completer = Completer<bool>();
    final request = completer.future;
    _bookmarkPageRequest = request;
    _bookmarkPageError = null;
    notifyListeners();
    _fetchBookmarkPage(first: first, generation: _bookmarkListGeneration).then(
      (value) {
        if (identical(_bookmarkPageRequest, request)) {
          _bookmarkPageRequest = null;
          if (!_disposed) notifyListeners();
        }
        completer.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        if (identical(_bookmarkPageRequest, request)) {
          _bookmarkPageRequest = null;
          if (!_disposed) notifyListeners();
        }
        completer.completeError(error, stack);
      },
    );
    return request;
  }

  Future<bool> _fetchBookmarkPage({
    required bool first,
    required int generation,
  }) async {
    final client = api;
    final me = _currentUserId;
    if (client == null || me == null) return false;
    final revision = _accountRevision;
    final cursor = first ? null : _bookmarkCursor;
    if (first) _bookmarkToggles.settle();
    bool current() =>
        _isCurrentAccount(revision) && generation == _bookmarkListGeneration;
    try {
      final page = await client.myBookmarksPage(cursor: cursor);
      if (!current()) return false;
      final works = [for (final w in page.works) _plazaCopy(w)];
      for (final work in works) {
        _upsert(work);
      }
      final pageIds = [for (final w in works) w.id];
      if (first) {
        // A bookmark made while the page was on its way may not be on it.
        final pending = [
          for (final id in _bookmarkToggles.wantedOnNewestFirst)
            if (!pageIds.contains(id)) id,
        ];
        _bookmarkListIds = [...pending, ...pageIds];
        _bookmarkWorkIds = {..._bookmarkListIds};
      } else {
        final listed = _bookmarkListIds.toSet();
        _bookmarkListIds = [
          ..._bookmarkListIds,
          for (final id in pageIds)
            if (listed.add(id)) id,
        ];
        _bookmarkWorkIds = {..._bookmarkWorkIds, ...pageIds};
      }
      for (final id in pageIds) {
        if (_bookmarkToggles.wanted(id) != false) _bookmarkedIds.add(id);
      }
      _bookmarkCursor = page.nextCursor;
      _bookmarkListLoaded = true;
      if (page.nextCursor == null) {
        // The whole list is known: it says exactly what is bookmarked.
        final all = _bookmarkToggles.applyTo(_bookmarkListIds.reversed);
        _bookmarkedIds
          ..clear()
          ..addAll(all);
      }
      _bookmarkPageError = null;
      _pruneUnconfirmed();
      return true;
    } on NiarimApiException catch (error) {
      if (!current()) return false;
      _bookmarkPageError = error;
      _lastError = error;
      return false;
    } on Object catch (error) {
      // A reply the app cannot read still stops the list at this page, so it
      // is not asked for again and again.
      if (!current()) return false;
      _bookmarkPageError = _unreadablePage(error);
      return false;
    }
  }

  static NiarimApiException _unreadablePage(Object error) =>
      NiarimApiException(502, 'Unreadable page: $error');

  /// The following feed from the server: followed authors' works and
  /// reposts, plus the viewer's own works and reposts. They join the one store,
  /// so the viewer's filters apply to them like to every other surface. Without
  /// a backend the dummy feed stays.
  ///
  /// The first read of a session reads the first page of every followed
  /// author's works and reposts. Later reads ask the server what changed
  /// since then (`GET /me/feed-changes`) and read only the pages that
  /// changed, keeping the others as last read (their counts can be a little
  /// old). The feed comes out the same as reading every page. A call made
  /// while one runs waits for it and reads once more after it.
  Future<bool> refreshFollowingFeed() {
    if (_feedRefreshRun == null) return _startFeedRefresh();
    return _feedRefreshQueued ??= _refreshAfterRunning();
  }

  Future<bool> _refreshAfterRunning() async {
    final running = _feedRefreshRun;
    if (running != null) {
      try {
        await running;
      } catch (_) {}
    }
    _feedRefreshQueued = null;
    return _startFeedRefresh();
  }

  Future<bool> _startFeedRefresh() {
    final run = _refreshFollowingFeedOnce();
    _feedRefreshRun = run;
    void clear() {
      if (identical(_feedRefreshRun, run)) _feedRefreshRun = null;
    }

    run.then((_) => clear(), onError: (Object _) => clear());
    return run;
  }

  Future<bool> _refreshFollowingFeedOnce() async {
    final client = api;
    if (client == null) return false;
    final revision = _accountRevision;
    final me = _currentUserId;
    final authors = {..._favoriteAuthorIds, ?me};
    try {
      ApiFeedChanges? changes;
      if (authors.isNotEmpty) {
        try {
          changes = await client.feedChanges(since: _feedAsOf);
        } on NiarimApiException catch (error) {
          // A server without the changes (404) or failing to read them:
          // every page is read, as before.
          if (!error.isNotFound && !error.isServerError) rethrow;
        } on FormatException {
          changes = null;
        }
        if (!_isCurrentAccount(revision)) return false;
      }
      final known =
          changes != null &&
          changes.complete &&
          _feedAsOf != null &&
          changes.blocks == _feedBlocks;
      final keyOf = feedUserKey;
      final worksToRead = [
        for (final id in authors)
          if (!known ||
              _feedWorks[id] == null ||
              _feedWorks[id]!.changedBy(keyOf(id), changes))
            id,
      ];
      final repostsToRead = [
        for (final id in authors)
          if (!known ||
              _feedReposts[id] == null ||
              _feedReposts[id]!.changedBy(keyOf(id), changes))
            id,
      ];
      final pages = await Future.wait([
        for (final id in worksToRead) client.worksByAuthorPage(id),
      ]);
      if (!_isCurrentAccount(revision)) return false;
      final reposts = await Future.wait<ApiRepostPage>([
        for (final id in repostsToRead) client.repostsOfPage(id),
      ]);
      if (!_isCurrentAccount(revision)) return false;

      final freshWorks = <String, _FollowedWorksPage>{
        for (var i = 0; i < worksToRead.length; i++)
          worksToRead[i]: _FollowedWorksPage.of(pages[i], _plazaCopy),
      };
      final freshReposts = <String, _FollowedRepostsPage>{
        for (var i = 0; i < repostsToRead.length; i++)
          repostsToRead[i]: _FollowedRepostsPage.of(reposts[i], _plazaCopy),
      };
      final works = <String, _FollowedWorksPage>{
        for (final id in authors) id: freshWorks[id] ?? _feedWorks[id]!,
      };
      final repostPages = <String, _FollowedRepostsPage>{
        for (final id in authors) id: freshReposts[id] ?? _feedReposts[id]!,
      };
      _feedWorks
        ..clear()
        ..addAll(works);
      _feedReposts
        ..clear()
        ..addAll(repostPages);
      _feedAsOf = changes?.asOf;
      _feedBlocks = changes?.blocks;

      _feedAuthorCursors
        ..clear()
        ..addEntries(authors.map((id) => MapEntry(id, works[id]!.nextCursor)));
      _feedRepostCursors
        ..clear()
        ..addEntries(
          authors.map((id) => MapEntry(id, repostPages[id]!.nextCursor)),
        );
      // A page read now replaces the stored copies of its works; one kept
      // from an earlier read only brings back a work the store let go.
      final stored = {for (final work in _works) work.id};
      void keep(CommunityWork work, {required bool fresh}) {
        if (fresh || stored.add(work.id)) _upsert(work);
      }

      final feed = <String>{};
      for (final id in authors) {
        final fresh = freshWorks.containsKey(id);
        for (final work in works[id]!.works) {
          keep(work, fresh: fresh);
          feed.add(work.id);
        }
      }
      // Keep the viewer's own reposts: they are also part of the following feed.
      _reposts.removeWhere((r) => r.reposterId != me);
      for (final reposterId in authors) {
        final page = repostPages[reposterId]!;
        final fresh = freshReposts.containsKey(reposterId);
        final reposterName = _rememberReposterName(
          reposterId,
          fresh || !_followedNames.containsKey(reposterId)
              ? page.reposterName
              : null,
        );
        for (final entry in page.entries) {
          final work = entry.work;
          keep(work, fresh: fresh);
          feed.add(work.id);
          _reposts.removeWhere(
            (r) => r.reposterId == reposterId && r.workId == work.id,
          );
          _reposts.add(
            CommunityRepost(
              workId: work.id,
              reposterId: reposterId,
              reposterName: reposterName,
              repostedAt: entry.repostedAt,
            ),
          );
        }
      }
      _feedIds = feed;
      _lastError = null;
      _pruneUnconfirmed();
      notifyListeners();
      return true;
    } on NiarimApiException catch (error) {
      if (!_isCurrentAccount(revision)) return false;
      _lastError = error;
      notifyListeners();
      return false;
    }
  }

  /// The reposter's current name for 「○○さんがリポスト」: the one the repost
  /// page sent (kept for the following list too), else one known already.
  String _rememberReposterName(String reposterId, String? fromPage) {
    if (fromPage != null) _followedNames[reposterId] = fromPage;
    return fromPage ??
        _followedNames[reposterId] ??
        authorNameOf(reposterId) ??
        '';
  }

  /// Only the next 25 works of each followed author are requested.
  /// Repost pages still use the separate repost endpoint.
  Future<bool> loadMoreFollowingFeed() async {
    final client = api;
    if (client == null || _fetchingMoreFeed || !hasMoreFollowing) return false;
    final revision = _accountRevision;
    _fetchingMoreFeed = true;
    notifyListeners();
    try {
      final targets = {
        for (final entry in _feedAuthorCursors.entries)
          if (entry.value != null &&
              (entry.key == _currentUserId ||
                  _favoriteAuthorIds.contains(entry.key)))
            entry.key: entry.value!,
      };
      final repostTargets = {
        for (final entry in _feedRepostCursors.entries)
          if (entry.value != null &&
              (entry.key == _currentUserId ||
                  _favoriteAuthorIds.contains(entry.key)))
            entry.key: entry.value!,
      };
      if (targets.isEmpty && repostTargets.isEmpty) return false;
      final pages = await Future.wait([
        for (final entry in targets.entries)
          client.worksByAuthorPage(entry.key, cursor: entry.value),
      ]);
      final repostPages = await Future.wait([
        for (final entry in repostTargets.entries)
          client.repostsOfPage(entry.key, cursor: entry.value),
      ]);
      if (!_isCurrentAccount(revision)) return false;
      var index = 0;
      for (final authorId in targets.keys) {
        final page = pages[index++];
        _feedAuthorCursors[authorId] = page.nextCursor;
        for (final w in page.works) {
          _feedIds.add(w.workId);
          _upsert(_plazaCopy(w));
        }
      }
      index = 0;
      for (final reposterId in repostTargets.keys) {
        final page = repostPages[index++];
        _feedRepostCursors[reposterId] = page.nextCursor;
        final reposterName = _rememberReposterName(
          reposterId,
          page.reposterName,
        );
        for (final entry in page.reposts) {
          final work = _plazaCopy(entry.work);
          _feedIds.add(work.id);
          _upsert(work);
          _reposts.add(
            CommunityRepost(
              workId: work.id,
              reposterId: reposterId,
              reposterName: reposterName,
              repostedAt: entry.repostedAt,
            ),
          );
        }
      }
      _pruneUnconfirmed();
      notifyListeners();
      return true;
    } on NiarimApiException catch (error) {
      if (_isCurrentAccount(revision)) _lastError = error;
      return false;
    } finally {
      _fetchingMoreFeed = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// An author's page from the server (the owner's own page includes their
  /// hidden works). The works join the one store; [worksByAuthor] then lists
  /// them through the viewer's filters. Without a backend nothing changes.
  Future<bool> refreshAuthorWorks(String authorId) async {
    final client = api;
    if (client == null) return false;
    final revision = _accountRevision;
    try {
      final page = await client.worksByAuthorPage(
        authorId,
        asOwner: isOwnAuthor(authorId),
      );
      if (!_isCurrentAccount(revision)) return false;
      _authorCursors[authorId] = page.nextCursor;
      final works = [for (final w in page.works) _plazaCopy(w)];
      for (final work in works) {
        _upsert(work);
      }
      _authorPageIds[authorId] = {for (final w in works) w.id};
      _lastError = null;
      _pruneUnconfirmed();
      notifyListeners();
      return true;
    } on NiarimApiException catch (error) {
      if (!_isCurrentAccount(revision)) return false;
      _lastError = error;
      notifyListeners();
      return false;
    }
  }

  Future<bool> loadMoreAuthorWorks(String authorId) async {
    final client = api;
    final cursor = _authorCursors[authorId];
    if (client == null ||
        cursor == null ||
        !_fetchingMoreAuthors.add(authorId)) {
      return false;
    }
    final revision = _accountRevision;
    try {
      final page = await client.worksByAuthorPage(
        authorId,
        asOwner: isOwnAuthor(authorId),
        cursor: cursor,
      );
      if (!_isCurrentAccount(revision)) return false;
      _authorCursors[authorId] = page.nextCursor;
      final ids = _authorPageIds.putIfAbsent(authorId, () => {});
      for (final w in page.works) {
        final work = _plazaCopy(w);
        ids.add(work.id);
        _upsert(work);
      }
      notifyListeners();
      return true;
    } on NiarimApiException catch (error) {
      if (_isCurrentAccount(revision)) _lastError = error;
      return false;
    } finally {
      _fetchingMoreAuthors.remove(authorId);
      if (!_disposed) notifyListeners();
    }
  }

  /// Signing out or switching accounts: the viewer is nobody's poster until
  /// [loadOwnWorks] runs again, and their hidden works leave the store.
  void forgetOwner() {
    _accountRevision++;
    _currentUserId = null;
    _blockedAuthorIds.clear();
    _revealedBlockedWorkIds.clear();
    _milestoneEvents = [];
    _followerCounts.clear();
    _followingCounts.clear();
    _lastError = null;
    _isSocialLoading = false;
    _hasLoadedSocial = false;
    _hasRefreshedOwnFollowing = false;
    _socialError = null;
    _socialRequest = null;
    _bookmarkToggles.clear();
    _followToggles.clear();
    _repostToggles.clear();
    _bookmarkListIds = const [];
    _bookmarkCursor = null;
    _repostListIds = const [];
    _repostCursor = null;
    _repostListLoaded = false;
    _repostListGeneration++;
    _repostPageRequest = null;
    _repostPageError = null;
    _authorRepostListIds.clear();
    _authorRepostCursors.clear();
    _authorRepostErrors.clear();
    _loadingAuthorReposts.clear();
    _bookmarkListLoaded = false;
    _bookmarkListGeneration++;
    _bookmarkPageRequest = null;
    _bookmarkPageError = null;
    _ownFollowingListIds = const [];
    _ownFollowingCursor = null;
    _ownFollowingListLoaded = false;
    _ownFollowingGeneration++;
    _ownFollowingRequest = null;
    _ownFollowingPageError = null;
    _ownIds.clear();
    if (api != null) {
      // The signed-out viewer has no bookmarks, follows or reposts.
      _bookmarkedIds.clear();
      _bookmarkWorkIds = {};
      _favoriteAuthorIds.clear();
      _followedNames.clear();
      _reposts.clear();
      _feedIds = {};
      _authorPageIds.clear();
      _authorCursors.clear();
      _feedAuthorCursors.clear();
      _feedRepostCursors.clear();
      _feedWorks.clear();
      _feedReposts.clear();
      _feedAsOf = null;
      _feedBlocks = null;
      _ownCursor = null;
      _searchEpoch++;
      _searchIds.clear();
      _searchCursor = null;
      _searchReady = false;
      _isSearching = false;
      _searchError = null;
      _rankingError = null;
      _works.removeWhere((work) => !work.isNiarimPublished);
    }
    _pruneUnconfirmed();
    notifyListeners();
  }

  /// The plaza's copy of a work the server sent: one private or deleted on
  /// YouTube is not public, whatever its own setting (the owner's API
  /// replies include such works).
  static CommunityWork _plazaCopy(ApiWork work) {
    final converted = work.toCommunityWork();
    if (converted.isUnavailable) return converted;
    final youtube = work.youtubePrivacyStatus;
    return youtube == 'private' || youtube == 'deleted'
        ? converted.copyWith(isNiarimPublished: false)
        : converted;
  }

  /// Puts the server's copy of a work in place of the local one, so every
  /// surface reading this service sees the change at once without
  /// refetching the latest list, which may not contain the work at all.
  void applyServerWork(CommunityWork work) {
    _upsert(work);
    notifyListeners();
  }

  /// 手動YouTubeプロフィール更新後に、読み込み済みの自分の作品だけ即時表示更新。
  /// サーバーは作品ごとに投稿者名を持たず、返すたびにアカウントの今の名前を
  /// 付けるので、次に読み込んだ一覧は新しい名前で届く。
  void applyMyYoutubeChannelName(String channelName) {
    final ownerId = _currentUserId;
    if (ownerId == null || channelName.trim().isEmpty) return;
    for (var i = 0; i < _works.length; i++) {
      final work = _works[i];
      if (work.authorId == ownerId) {
        _works[i] = work.copyWith(authorName: channelName);
      }
    }
    if (!_disposed) notifyListeners();
  }

  /// [incoming] with the tag NG words already known for that work kept,
  /// when the incoming copy does not carry the list. Public replies omit
  /// the list (only the poster is told it), so replacing the poster's
  /// copy with a public one must not blank it; a reply that does carry
  /// it (even empty) is the truth and replaces it.
  CommunityWork _withKnownTagNgWords(CommunityWork incoming) {
    if (incoming.tagNgWordsKnown) return incoming;
    final index = _indexOf(incoming.id);
    if (index == -1 || !_works[index].tagNgWordsKnown) return incoming;
    return incoming.copyWith(
      tagNgWords: _works[index].tagNgWords,
      tagNgWordsKnown: true,
    );
  }

  void _upsert(CommunityWork work) {
    final incoming = _withKnownTagNgWords(work);
    final index = _indexOf(incoming.id);
    if (index == -1) {
      final at = _works.indexWhere(
        (w) => w.postedAt.isBefore(incoming.postedAt),
      );
      _works.insert(at == -1 ? _works.length : at, incoming);
    } else {
      _works[index] = incoming;
    }
  }

  /// Takes in the latest page, in the server's order, ahead of the other
  /// works the server still confirms.
  void _mergeLatest(List<CommunityWork> page) {
    _latestIds = {for (final w in page) w.id};
    final others = [
      for (final w in _works)
        if (!_latestIds.contains(w.id)) w,
    ];
    // Read the known NG lists before the clear (see _withKnownTagNgWords).
    final merged = [for (final w in page) _withKnownTagNgWords(w)];
    _works
      ..clear()
      ..addAll(merged)
      ..addAll(others);
    _pruneUnconfirmed();
  }

  /// Drops works the server no longer confirms (one hidden or deleted since
  /// it was fetched), so no surface keeps showing a stale public copy.
  void _pruneUnconfirmed() {
    if (api == null) return;
    final confirmed = {
      ..._latestIds,
      ..._rankingIds,
      ..._searchIds,
      ..._ownIds,
      ..._feedIds,
      ..._bookmarkWorkIds,
      ..._repostListIds,
      for (final ids in _authorRepostListIds.values) ...ids,
      for (final ids in _authorPageIds.values) ...ids,
    };
    _works.removeWhere((w) => !confirmed.contains(w.id));
  }

  /// Sets the poster's 「AI画像・AI動画使用」 declaration on [workId]. Only the
  /// poster may change it; with a backend the server checks that as well,
  /// and its reply is applied.
  Future<CommunityWork> setAiImageVideoDisclosure(
    String workId,
    bool value,
  ) async {
    final known = byId(workId);
    if (known != null && !isOwnWork(known)) {
      throw StateError('Only the poster can change $workId');
    }
    final client = api;
    if (client != null) {
      final revision = _accountRevision;
      final reply = await _awaitInAccount(
        client.updateWorkAiImageVideoDisclosure(
          workId,
          containsGenerativeAiImageOrVideo: value,
        ),
        revision,
      );
      if (!_isCurrentAccount(revision)) {
        throw const CommunityAccountChangedException();
      }
      _ownIds.add(workId);
      applyServerWork(_plazaCopy(reply));
      return reply.toCommunityWork();
    }
    if (known == null) throw StateError('Unknown work: $workId');
    final updated = known.copyWith(containsGenerativeAiImageOrVideo: value);
    _works[_indexOf(workId)] = updated;
    notifyListeners();
    return updated;
  }

  /// Moves the poster's [workId] to the landscape or the portrait side of the
  /// Work Plaza (a side picked by mistake when posting). A server that does
  /// not take the side yet answers with the work unchanged; that is reported
  /// as [CommunityOrientationNotSavedException] instead of a silent no-op.
  Future<CommunityWork> setWorkOrientation(String workId, bool isShort) async {
    final known = byId(workId);
    if (known != null && !isOwnWork(known)) {
      throw StateError('Only the poster can change $workId');
    }
    final client = api;
    if (client != null) {
      final revision = _accountRevision;
      final reply = await _awaitInAccount(
        client.updateWorkOrientation(workId, isShort: isShort),
        revision,
      );
      if (!_isCurrentAccount(revision)) {
        throw const CommunityAccountChangedException();
      }
      _ownIds.add(workId);
      applyServerWork(_plazaCopy(reply));
      if (reply.isShort != isShort) {
        throw const CommunityOrientationNotSavedException();
      }
      return reply.toCommunityWork();
    }
    if (known == null) throw StateError('Unknown work: $workId');
    final updated = known.copyWith(isShort: isShort);
    _works[_indexOf(workId)] = updated;
    notifyListeners();
    return updated;
  }

  /// Takes the YouTube quota for one change of the poster's own video
  /// settings before the app calls YouTube with the poster's sign-in
  /// (`videos.update`, and `thumbnails.set` when [thumbnail]). A 429
  /// `YOUTUBE_CHECK_PAUSED` means the day's share is used up.
  Future<void> reserveYoutubeEdit(
    String workId, {
    required bool thumbnail,
  }) async {
    final known = byId(workId);
    if (known != null && !isOwnWork(known)) {
      throw StateError('Only the poster can change $workId');
    }
    final client = api;
    if (client == null) return;
    final revision = _accountRevision;
    await _awaitInAccount(
      client.reserveYoutubeEdit(workId, thumbnail: thumbnail),
      revision,
    );
    if (!_isCurrentAccount(revision)) {
      throw const CommunityAccountChangedException();
    }
  }

  /// Has the server read the poster's video on YouTube again (with the
  /// poster's sign-in) and file the work by what YouTube shows now, then
  /// puts that work in place here. Returns the owner's copy of the work,
  /// or null without a server.
  Future<ApiWork?> syncOwnWorkFromYoutube(
    String workId,
    String youtubeAccessToken,
  ) async {
    final known = byId(workId);
    if (known != null && !isOwnWork(known)) {
      throw StateError('Only the poster can change $workId');
    }
    final client = api;
    if (client == null) return null;
    final revision = _accountRevision;
    final reply = await _awaitInAccount(
      client.syncWorkFromYoutube(workId, youtubeAccessToken),
      revision,
    );
    if (!_isCurrentAccount(revision)) {
      throw const CommunityAccountChangedException();
    }
    _ownIds.add(workId);
    applyServerWork(_plazaCopy(reply));
    return reply;
  }

  /// The poster's NIARIM visibility setting, sent and applied; used by the
  /// owner list, which knows the setting it wants rather than a toggle.
  Future<CommunityWork> setNiarimVisibility(String workId, bool value) async {
    final client = api;
    if (client == null) {
      final known = byId(workId);
      if (known == null) throw StateError('Unknown work: $workId');
      if (known.isNiarimPublished != value) {
        await toggleNiarimVisibility(workId);
      }
      return byId(workId)!;
    }
    final revision = _accountRevision;
    final reply = await _awaitInAccount(
      client.updateWorkVisibility(workId, isNiarimPublished: value),
      revision,
    );
    if (!_isCurrentAccount(revision)) {
      throw const CommunityAccountChangedException();
    }
    _ownIds.add(workId);
    applyServerWork(_plazaCopy(reply));
    return reply.toCommunityWork();
  }

  /// Save NIARIM-owned title/description without modifying YouTube metadata.
  Future<CommunityWork> updateOwnWorkMetadata(
    String workId, {
    required String title,
    required String description,
  }) async {
    final known = byId(workId);
    if (known == null || !isOwnWork(known)) {
      throw StateError('Only the poster can edit $workId');
    }
    final trimmedTitle = title.trim();
    // Counted in grapheme clusters, as the input fields' maxLength and
    // the server do: 60 emoji are 60 characters, not 120 UTF-16 units.
    if (trimmedTitle.isEmpty ||
        trimmedTitle.characters.length > 100 ||
        description.characters.length > 2000) {
      throw ArgumentError('Invalid NIARIM work metadata');
    }
    final revision = _accountRevision;
    final client = api;
    if (client != null) {
      await _awaitInAccount(
        client.updateWorkMetadata(
          workId,
          title: trimmedTitle,
          description: description.trim(),
        ),
        revision,
      );
      if (!_isCurrentAccount(revision)) {
        throw const CommunityAccountChangedException();
      }
    }
    final latest = byId(workId);
    if (latest == null || !isOwnWork(latest)) {
      throw const CommunityAccountChangedException();
    }
    final updated = latest.copyWith(title: trimmedTitle);
    _upsert(updated);
    notifyListeners();
    return updated;
  }

  bool isBookmarked(String workId) => _bookmarkedIds.contains(workId);

  /// Bookmarks or un-bookmarks [workId]. Like the follow and repost toggles
  /// below: applied at once, then (with a backend) sent; the server's answer
  /// is kept, and a refused toggle is undone with [lastError] set. Returns
  /// true when it took effect and false when it was refused.
  Future<bool> toggleBookmark(String workId) {
    final revision = _accountRevision;
    return _toggleSocial(
      queue: _bookmarkToggles,
      id: workId,
      isOn: () => _bookmarkedIds.contains(workId),
      set: (on) {
        final current = byId(workId);
        if (current != null &&
            !current.isUnavailable &&
            on != _bookmarkedIds.contains(workId)) {
          final count = current.bookmarkCount + (on ? 1 : -1);
          _upsert(current.copyWith(bookmarkCount: max(0, count)));
        }
        _bookmarkToggles.set(workId, on);
        if (on) {
          _bookmarkedIds.add(workId);
          _bookmarkWorkIds = {..._bookmarkWorkIds, workId};
          // Bookmarked now: the newest on the list read so far.
          if (_bookmarkListLoaded) {
            _bookmarkListIds = [
              workId,
              for (final id in _bookmarkListIds)
                if (id != workId) id,
            ];
          }
        } else {
          // It leaves the list where it was, so the rows below do not move.
          _bookmarkedIds.remove(workId);
        }
      },
      send: (client) => client.toggleBookmark(workId),
      revision: revision,
    );
  }

  Future<bool> _toggleSocial({
    required _LocalToggles queue,
    required String id,
    required bool Function() isOn,
    required void Function(bool on) set,
    required Future<bool> Function(CommunityApi client) send,
    required int revision,
  }) async {
    if (!_isCurrentAccount(revision)) return false;
    // Applied at once, even for rapid taps: each tap flips what is shown.
    // Only the sends are serialized (see _LocalToggles.during), because
    // overlapping toggle requests could land in the other order — or both
    // fail — and leave the screen showing the opposite of the server.
    final wanted = !isOn();
    set(wanted);
    notifyListeners();
    final client = api;
    if (client == null) return true;
    _lastError = null;
    final run = queue.runFor(id, revision, base: !wanted);
    run.pending++;
    return queue.during(id, () async {
      try {
        if (!_isCurrentAccount(revision)) return false;
        // The server toggles its own record; its answer is the truth even
        // when the local copy was out of step.
        final serverOn = await send(client);
        if (!_isCurrentAccount(revision)) return false;
        run.serverOn = serverOn;
        // Only the last tap in a burst reconciles: an earlier reply does
        // not yet include the taps already shown after it.
        if (run.pending == 1 && isOn() != serverOn) set(serverOn);
        notifyListeners();
        return true;
      } on NiarimApiException catch (error) {
        if (!_isCurrentAccount(revision)) return false;
        _lastError = error;
        if (run.pending == 1) {
          // Back to what the server holds: its last answer, or the state
          // before this burst when no send of it landed.
          final serverState = run.serverOn ?? run.base;
          if (isOn() != serverState) set(serverState);
        }
        notifyListeners();
        return false;
      } finally {
        run.pending--;
        if (run.pending == 0) queue.endRun(id, revision, run);
      }
    });
  }

  /// バックエンド（backend/src/api/routes/tags.ts）と共通の1作品タグ上限。
  /// ダミーデータ利用時も同じ制約にして、開発中UIだけ11件以上追加できる
  /// 状態を防ぐ。
  static const int maxTagsPerWork = 10;

  /// バックエンド（backend/src/api/routes/tags.ts）と共通の、1作品に
  /// 登録できるタグNGワードの上限。
  static const int maxTagNgWordsPerWork = 30;

  /// Whether [tag] contains one of [ngWords], compared the way the
  /// server compares them (and the way muted tags are compared here):
  /// trimmed, lower-cased, leading `#`/`＃` dropped. See [_tagKey].
  static bool tagContainsNgWord(String tag, Iterable<String> ngWords) {
    final key = _tagKey(tag);
    return ngWords.any((word) {
      final wordKey = _tagKey(word);
      return wordKey.isNotEmpty && key.contains(wordKey);
    });
  }

  /// The stored form of an NG word: trimmed with leading `#`/`＃`
  /// dropped, case kept as the poster wrote it. Empty when nothing is
  /// left (the word was only `#` signs and spaces).
  static String normalizeTagNgWord(String word) =>
      word.trim().replaceFirst(RegExp(r'^[#＃\s]+'), '').trim();

  bool _refuseNgTag(CommunityWork work, String tag) {
    if (!work.tagNgWordsKnown || !tagContainsNgWord(tag, work.tagNgWords)) {
      return false;
    }
    _lastError = const NiarimApiException(
      403,
      'この作品では付けられないタグです',
      code: 'TAG_NG_WORD_BLOCKED',
    );
    return true;
  }

  /// Adds a community tag to [workId]. Tag edits, lock changes and the
  /// visibility toggle below apply locally at once; with a backend they are
  /// then sent and the server's copy replaces the local one. A refused edit
  /// undoes only itself on the current copy (so a change that succeeded
  /// meanwhile stays), and [lastError] says why. They return true when the
  /// edit took effect, false when it was refused, and null when there was
  /// nothing to do.
  Future<bool?> addTag(String workId, String tag) async {
    final trimmed = tag.trim();
    final current = byId(workId);
    if (trimmed.isEmpty ||
        trimmed.characters.length > 30 ||
        current == null ||
        current.tags.contains(trimmed) ||
        current.tags.length >= maxTagsPerWork) {
      return null;
    }
    // When the NG list is known (the poster's own copy), refuse here so
    // the tag never flashes on screen; otherwise the server refuses and
    // the optimistic edit is undone. Either way the wording is the same.
    if (_refuseNgTag(current, trimmed)) return false;
    return _edit(
      workId,
      apply: (w) =>
          w.tags.contains(trimmed) ? w : w.copyWith(tags: [...w.tags, trimmed]),
      undo: (w) => w.copyWith(
        tags: w.tags.where((t) => t != trimmed).toList(),
        lockedTags: {...w.lockedTags}..remove(trimmed),
      ),
      send: (client) => client.updateTag(
        workId,
        action: CommunityTagAction.add,
        tag: trimmed,
      ),
    );
  }

  /// Replaces a tag in one conditional server update, preserving its lock.
  Future<bool?> renameTag(String workId, String tag, String replacement) async {
    final name = replacement.trim();
    final work = byId(workId);
    if (work == null ||
        name.isEmpty ||
        name.characters.length > 30 ||
        !work.tags.contains(tag) ||
        work.tags.contains(name) ||
        (work.lockedTags.contains(tag) && !isOwnWork(work))) {
      return null;
    }
    if (_refuseNgTag(work, name)) return false;

    CommunityWork rename(CommunityWork item, String from, String to) {
      if (!item.tags.contains(from) || item.tags.contains(to)) return item;
      return item.copyWith(
        tags: [for (final value in item.tags) value == from ? to : value],
        lockedTags: {
          for (final value in item.lockedTags) value == from ? to : value,
        },
      );
    }

    return _edit(
      workId,
      apply: (item) => rename(item, tag, name),
      undo: (item) => rename(item, name, tag),
      send: (client) => client.updateTag(
        workId,
        action: CommunityTagAction.rename,
        tag: tag,
        newTag: name,
      ),
    );
  }

  /// Removes a tag. A locked tag cannot be removed (the UI offers no remove
  /// button for it).
  Future<bool?> removeTag(String workId, String tag) async {
    final current = byId(workId);
    final at = current?.tags.indexOf(tag) ?? -1;
    if (current == null || at == -1 || current.lockedTags.contains(tag)) {
      return null;
    }
    return _edit(
      workId,
      apply: (w) => w.copyWith(
        tags: w.tags.where((t) => t != tag).toList(),
        lockedTags: {...w.lockedTags}..remove(tag),
      ),
      undo: (w) => w.tags.contains(tag)
          ? w
          : w.copyWith(
              tags: [...w.tags]..insert(at.clamp(0, w.tags.length), tag),
            ),
      send: (client) =>
          client.updateTag(workId, action: CommunityTagAction.remove, tag: tag),
    );
  }

  /// Locks or unlocks a tag; only the poster may (the UI offers it to them
  /// alone, and the server refuses anyone else).
  Future<bool?> toggleTagLock(String workId, String tag) async {
    final current = byId(workId);
    if (current == null) return null;
    final lock = !current.lockedTags.contains(tag);
    Set<String> locked(CommunityWork w, bool on) =>
        on ? {...w.lockedTags, tag} : ({...w.lockedTags}..remove(tag));
    return _edit(
      workId,
      apply: (w) => w.copyWith(lockedTags: locked(w, lock)),
      undo: (w) => w.copyWith(lockedTags: locked(w, !lock)),
      send: (client) => client.updateTag(
        workId,
        action: lock ? CommunityTagAction.lock : CommunityTagAction.unlock,
        tag: tag,
      ),
    );
  }

  /// Registers [word] as a tag NG word on the poster's own work: tags
  /// containing it can no longer be added or renamed into, by anyone,
  /// and matching tags already on the work (locked ones included) come
  /// off at once. Returns like [addTag]: true when it took effect,
  /// false when refused ([lastError] says why), null when there was
  /// nothing to do (empty, too long, already registered, not the
  /// poster's work, or the per-work cap is already reached — the
  /// settings screen disables its add button at the cap).
  Future<bool?> addTagNgWord(String workId, String word) async {
    final normalized = normalizeTagNgWord(word);
    final current = byId(workId);
    if (normalized.isEmpty ||
        normalized.characters.length > 30 ||
        current == null ||
        !isOwnWork(current) ||
        current.tagNgWords.length >= maxTagNgWordsPerWork ||
        current.tagNgWords.any((w) => _tagKey(w) == _tagKey(normalized))) {
      return null;
    }
    // What registration takes off, so a refused send can put it back
    // exactly where it was.
    final removedTags = [
      for (final tag in current.tags)
        if (tagContainsNgWord(tag, [normalized])) tag,
    ];
    final removedLocked = current.lockedTags.intersection(removedTags.toSet());
    return _edit(
      workId,
      apply: (w) => w.copyWith(
        tags: [
          for (final tag in w.tags)
            if (!tagContainsNgWord(tag, [normalized])) tag,
        ],
        lockedTags: {
          for (final tag in w.lockedTags)
            if (!tagContainsNgWord(tag, [normalized])) tag,
        },
        tagNgWords: [...w.tagNgWords, normalized],
        tagNgWordsKnown: true,
      ),
      undo: (w) => w.copyWith(
        tags: [
          for (final tag in current.tags)
            if (w.tags.contains(tag) || removedTags.contains(tag)) tag,
          for (final tag in w.tags)
            if (!current.tags.contains(tag)) tag,
        ],
        lockedTags: {...w.lockedTags, ...removedLocked},
        tagNgWords: [
          for (final w2 in w.tagNgWords)
            if (_tagKey(w2) != _tagKey(normalized)) w2,
        ],
      ),
      send: (client) =>
          client.updateTagNgWord(workId, word: normalized, remove: false),
    );
  }

  /// Removes one NG word from the poster's own work. Tags that came off
  /// when it was registered do not come back; they can be added again.
  Future<bool?> removeTagNgWord(String workId, String word) async {
    final current = byId(workId);
    if (current == null ||
        !isOwnWork(current) ||
        !current.tagNgWords.any((w) => _tagKey(w) == _tagKey(word))) {
      return null;
    }
    final removed = [
      for (final w in current.tagNgWords)
        if (_tagKey(w) == _tagKey(word)) w,
    ];
    return _edit(
      workId,
      apply: (w) => w.copyWith(
        tagNgWords: [
          for (final w2 in w.tagNgWords)
            if (_tagKey(w2) != _tagKey(word)) w2,
        ],
        tagNgWordsKnown: true,
      ),
      undo: (w) => w.copyWith(tagNgWords: [...w.tagNgWords, ...removed]),
      send: (client) =>
          client.updateTagNgWord(workId, word: word, remove: true),
    );
  }

  /// Toggles the work-plaza visibility of the poster's own work
  /// (29_動画投稿・ランキング機能仕様.md, chapter 13).
  Future<bool?> toggleNiarimVisibility(String workId) async {
    final current = byId(workId);
    if (current == null) return null;
    final published = !current.isNiarimPublished;
    return _edit(
      workId,
      apply: (w) => w.copyWith(isNiarimPublished: published),
      undo: (w) => w.copyWith(isNiarimPublished: !published),
      send: (client) =>
          client.updateWorkVisibility(workId, isNiarimPublished: published),
    );
  }

  final Map<String, Future<void>> _editQueues = {};
  final Map<String, int> _editPending = {};

  /// Tag/visibility edits of one work: applied at once (rapid edits all
  /// show), but sent one at a time. Overlapping sends could land in the
  /// other order, and an older reply would overwrite a newer edit on
  /// screen; only the last reply of a burst is applied whole.
  Future<bool> _edit(
    String workId, {
    required CommunityWork Function(CommunityWork work) apply,
    required CommunityWork Function(CommunityWork work) undo,
    required Future<ApiWork> Function(CommunityApi client) send,
  }) async {
    final revision = _accountRevision;
    if (!_isCurrentAccount(revision)) return false;
    final index = _indexOf(workId);
    if (index == -1) return false;
    _works[index] = apply(_works[index]);
    notifyListeners();
    final client = api;
    if (client == null) return true;
    _lastError = null;
    _editPending[workId] = (_editPending[workId] ?? 0) + 1;
    final previous = _editQueues[workId];
    Future<bool> run() async {
      try {
        if (!_isCurrentAccount(revision)) {
          // Queued under an account the viewer has left: never send it as
          // the next account. Undo the optimistic edit unless a newer
          // edit of the same work is already shown on top of it.
          if ((_editPending[workId] ?? 0) == 1) {
            final at = _indexOf(workId);
            if (at != -1) _works[at] = undo(_works[at]);
            notifyListeners();
          }
          return false;
        }
        final work = await send(client);
        if (!_isCurrentAccount(revision)) return false;
        if ((_editPending[workId] ?? 0) == 1) {
          applyServerWork(_plazaCopy(work));
        }
        return true;
      } on NiarimApiException catch (error) {
        if (!_isCurrentAccount(revision)) return false;
        _lastError = error;
        final at = _indexOf(workId);
        if (at != -1) _works[at] = undo(_works[at]);
        notifyListeners();
        return false;
      } finally {
        final left = (_editPending[workId] ?? 1) - 1;
        if (left > 0) {
          _editPending[workId] = left;
        } else {
          _editPending.remove(workId);
        }
      }
    }

    final Future<bool> result = previous == null
        ? run()
        : previous.then((_) => run());
    final tail = result.then<void>((_) {}, onError: (Object _) {});
    _editQueues[workId] = tail;
    tail.then((_) {
      if (identical(_editQueues[workId], tail)) _editQueues.remove(workId);
    });
    return result;
  }

  // ─── お気に入り作者（フォロー、Task#144） ──────────────────────────
  // 29_動画投稿・ランキング機能仕様.md 13章「フォロワー限定公開（見送り）」
  // が前提としていた「フォロー関係の保存・判定」の実体。閲覧ログイン不要
  // という設計原則を保つため、バックエンド実装時もフォロー関係の判定は
  // 「フォロワー限定作品の絞り込み」のような一覧取得の必須条件にはせず、
  // あくまで閲覧者側の任意の個人設定（お気に入り作者の新着を見やすくする
  // ためのクライアント側フィルタ）として位置づける想定。

  bool isFavoriteAuthor(String authorId) =>
      _favoriteAuthorIds.contains(authorId);

  /// Follows or unfollows [authorId] (see [toggleBookmark]). With a
  /// backend, a new follow brings the author's works and reposts into the
  /// following feed.
  Future<bool> toggleFavoriteAuthor(String authorId) async {
    final revision = _accountRevision;
    final done = await _toggleSocial(
      queue: _followToggles,
      id: authorId,
      isOn: () => _favoriteAuthorIds.contains(authorId),
      set: (on) {
        _followToggles.set(authorId, on);
        if (!on) {
          _favoriteAuthorIds.remove(authorId);
          return;
        }
        _favoriteAuthorIds.add(authorId);
        // A follow made here shows at the top of the list read so far
        // (an unfollowed row followed again stays where it is).
        if (_ownFollowingListLoaded &&
            !_ownFollowingListIds.contains(authorId)) {
          _ownFollowingListIds = [authorId, ..._ownFollowingListIds];
        }
      },
      send: (client) => client.toggleFollow(authorId),
      revision: revision,
    );
    if (done && api != null) await refreshFollowingFeed();
    return done;
  }

  /// The name a followed account goes by on the viewer's following list
  /// (only the signed-in user's own following list is readable).
  String followedAuthorName(String authorId) =>
      _followedNames[authorId] ?? authorNameOf(authorId) ?? authorId;

  /// Reads the first page of the viewer's own following list again (opening
  /// the list and pull to refresh). Bookmarks, ranking and the surrounding
  /// plaza page are not reloaded.
  Future<bool> refreshOwnFollowing() {
    if (api == null || _currentUserId == null) return Future.value(false);
    _ownFollowingGeneration++;
    return _requestOwnFollowingPage(first: true);
  }

  /// Reads the next page of the viewer's own following list (the first when
  /// none has been read). A page already on its way is shared.
  Future<bool> loadMoreOwnFollowing() {
    if (api == null || _currentUserId == null) return Future.value(false);
    if (_ownFollowingRequest case final pending?) return pending;
    if (_ownFollowingListLoaded && _ownFollowingCursor == null) {
      return Future.value(false);
    }
    return _requestOwnFollowingPage(first: !_ownFollowingListLoaded);
  }

  Future<bool> _requestOwnFollowingPage({required bool first}) {
    final completer = Completer<bool>();
    final request = completer.future;
    _ownFollowingRequest = request;
    _ownFollowingPageError = null;
    notifyListeners();
    _fetchOwnFollowingPage(
      first: first,
      generation: _ownFollowingGeneration,
    ).then(
      (value) {
        if (identical(_ownFollowingRequest, request)) {
          _ownFollowingRequest = null;
          if (!_disposed) notifyListeners();
        }
        completer.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        if (identical(_ownFollowingRequest, request)) {
          _ownFollowingRequest = null;
          if (!_disposed) notifyListeners();
        }
        completer.completeError(error, stack);
      },
    );
    return request;
  }

  Future<bool> _fetchOwnFollowingPage({
    required bool first,
    required int generation,
  }) async {
    final client = api;
    final me = _currentUserId;
    if (client == null || me == null) return false;
    final revision = _accountRevision;
    final cursor = first ? null : _ownFollowingCursor;
    if (first) _followToggles.settle();
    bool current() =>
        _isCurrentAccount(revision) && generation == _ownFollowingGeneration;
    try {
      final page = await client.followingPage(me, cursor: cursor);
      if (!current()) return false;
      final pageIds = [for (final user in page.users) user.niarimUserId];
      for (final user in page.users) {
        if (user.channelName case final name?) {
          _followedNames[user.niarimUserId] = name;
        }
      }
      if (first) {
        // A follow made while the page was on its way may not be on it.
        final pending = [
          for (final id in _followToggles.wantedOnNewestFirst)
            if (!pageIds.contains(id)) id,
        ];
        _ownFollowingListIds = [...pending, ...pageIds];
      } else {
        final listed = _ownFollowingListIds.toSet();
        _ownFollowingListIds = [
          ..._ownFollowingListIds,
          for (final id in pageIds)
            if (listed.add(id)) id,
        ];
      }
      for (final id in pageIds) {
        if (_followToggles.wanted(id) != false) _favoriteAuthorIds.add(id);
      }
      _ownFollowingCursor = page.nextCursor;
      _ownFollowingListLoaded = true;
      if (page.nextCursor == null) {
        // The whole list is known: it says exactly whom the viewer follows.
        final all = _followToggles.applyTo(_ownFollowingListIds);
        _favoriteAuthorIds
          ..clear()
          ..addAll(all);
        _hasRefreshedOwnFollowing = true;
      }
      _ownFollowingPageError = null;
      return true;
    } on NiarimApiException catch (error) {
      if (!current()) return false;
      _ownFollowingPageError = error;
      _lastError = error;
      return false;
    } on Object catch (error) {
      if (!current()) return false;
      _ownFollowingPageError = _unreadablePage(error);
      return false;
    }
  }

  Future<({List<ApiUserRef> users, String? nextCursor})> loadOwnFollowers(
    String ownerId, {
    String? cursor,
  }) async {
    if (!isOwnAuthor(ownerId)) throw const CommunityAccountChangedException();
    final client = api;
    if (client == null) {
      return (
        users: [
          for (final id in followerIdsOf(ownerId))
            ApiUserRef(niarimUserId: id, channelName: authorNameOf(id)),
        ],
        nextCursor: null,
      );
    }
    return _awaitInAccount(
      client.followersOfPage(ownerId, cursor: cursor),
      _accountRevision,
    );
  }

  /// [authorId]のフォロワーID一覧。ダミーの固定フォロワー（他の作者同士の
  /// 関係を表示確認用に生成したもの）に加え、自分がこの作者をフォロー中
  /// なら自分自身のIDも即座に反映する。
  List<String> followerIdsOf(String authorId) {
    final dummy = _dummyFollowersByAuthor[authorId] ?? const <String>{};
    if (authorId != kDummySelfAuthorId && isFavoriteAuthor(authorId)) {
      return [...dummy, kDummySelfAuthorId];
    }
    return dummy.toList();
  }

  /// [authorId]のフォロワー名一覧（新着順ではなく作者ID順。実際の
  /// マルチユーザーバックエンドが無いため並び順に意味は無い）。
  List<String> followerNamesOf(String authorId) =>
      followerIdsOf(authorId).map((id) => authorNameOf(id) ?? id).toList();

  /// [authorId]が誰をフォロー中かのID一覧。自分（kDummySelfAuthorId）に
  /// ついては実際にトグル操作した[_favoriteAuthorIds]をそのまま返す。
  /// 他のダミー作者については、フォロワー関係のダミーデータ
  /// （[_dummyFollowersByAuthor]、「誰が誰のフォロワーか」）を逆引きする
  /// ことで、フォロワー一覧と矛盾しない「その作者は誰のフォロワーか」を
  /// 導出する（新たなダミーデータを別途持つ必要が無い）。
  List<String> followingIdsOf(String authorId) {
    if (authorId == kDummySelfAuthorId) return _favoriteAuthorIds.toList();
    return _dummyFollowersByAuthor.entries
        .where((e) => e.value.contains(authorId))
        .map((e) => e.key)
        .toList();
  }

  /// [authorId]がフォロー中の相手の名前一覧。
  List<String> followingNamesOf(String authorId) =>
      followingIdsOf(authorId).map((id) => authorNameOf(id) ?? id).toList();

  /// [authorId]のフォロー中人数（数字のみ）。フォロワー数と同様、常に
  /// 公開情報として扱う（29_動画投稿・ランキング機能仕様.md 22.5節）。
  int followingCountOf(String authorId) {
    if (isOwnAuthor(authorId) &&
        (_hasLoadedSocial || _hasRefreshedOwnFollowing)) {
      return _favoriteAuthorIds.length;
    }
    return _followingCounts[authorId] ??
        (api == null ? followingIdsOf(authorId).length : 0);
  }

  /// 作者IDから表示名を引く（見つからなければnull）。
  String? authorNameOf(String authorId) => _works
      .where((w) => w.authorId == authorId)
      .map((w) => w.authorName)
      .firstOrNull;

  /// 作者のフォロワー数（公開するのは件数だけ）。
  int followerCountOf(String authorId) =>
      _followerCounts[authorId] ??
      (api == null ? followerIdsOf(authorId).length : 0);

  /// A person's follower count is public, but individual followers are not.
  List<CommunityMilestoneEvent> get milestoneNotifications =>
      List.unmodifiable(_milestoneEvents);

  int get unreadMilestoneCount =>
      _milestoneEvents.where((event) => !event.read).length;

  Future<void> loadMilestones() async {
    final revision = _accountRevision;
    final account = _selfId;
    if (account == null) return;
    final items = await _milestoneStore.load(account);
    if (!_isCurrentAccount(revision) || _selfId != account) return;
    _milestoneEvents = items;
    notifyListeners();
  }

  Future<void> markMilestonesRead() async {
    final revision = _accountRevision;
    final account = _selfId;
    if (account == null) return;
    final items = await _milestoneStore.markAllRead(account);
    if (!_isCurrentAccount(revision) || _selfId != account) return;
    _milestoneEvents = items;
    notifyListeners();
  }

  Future<void> _observeOwnMilestones({
    int? followers,
    Iterable<CommunityWork>? ownWorks,
  }) async {
    final revision = _accountRevision;
    final account = _selfId;
    if (account == null) return;
    final snapshots = ownWorks == null
        ? null
        : <String, (String, int)>{
            for (final work in ownWorks)
              work.id: (work.title, work.bookmarkCount),
          };
    final events = await _milestoneStore.observe(
      account,
      followers: followers,
      bookmarks: snapshots,
    );
    if (_isCurrentAccount(revision) && _selfId == account) {
      _milestoneEvents = events;
      notifyListeners();
    }
  }

  /// Read only current aggregate counts from the server; prior counts live
  /// on this device. First observation establishes a baseline.
  Future<void> refreshFollowerCount(String authorId) async {
    final client = api;
    if (client == null) {
      if (isOwnAuthor(authorId)) {
        await _observeOwnMilestones(followers: followerIdsOf(authorId).length);
      }
      return;
    }
    final revision = _accountRevision;
    try {
      final counts = await client.socialCounts(authorId);
      if (!_isCurrentAccount(revision)) return;
      _followerCounts[authorId] = counts.followers;
      _followingCounts[authorId] = counts.following;
      notifyListeners();
      if (isOwnAuthor(authorId)) {
        await _observeOwnMilestones(followers: counts.followers);
      }
    } on NiarimApiException catch (error) {
      if (_isCurrentAccount(revision)) _lastError = error;
    }
  }

  /// フォロー中の作者タブに表示する一覧（新着順）。フォロー中の作者本人が
  /// 投稿した作品に加え、フォロー中の作者が他者の作品をリポストした場合も
  /// 含める（Xのリポスト同様、「フォロー中のタイムラインに他者の投稿が
  /// 混ざる」導線）。同じ作品が両方の理由に該当する場合は、より新しい方の
  /// 日時・理由を採用する。NIARIM側で非公開にした作品は除外する
  /// （discoverableWorksと同じ扱い）。
  List<FavoriteFeedEntry> get favoriteAuthorFeed {
    final byWork = <String, FavoriteFeedEntry>{};
    for (final w in discoverableWorks) {
      if ((_favoriteAuthorIds.contains(w.authorId) ||
              isOwnAuthor(w.authorId)) &&
          isDiscoverableForViewer(w) &&
          (api == null || isOwnAuthor(w.authorId) || _feedIds.contains(w.id))) {
        byWork[w.id] = FavoriteFeedEntry(work: w, feedTime: w.postedAt);
      }
    }
    for (final r in _reposts) {
      if ((!_favoriteAuthorIds.contains(r.reposterId) &&
              !isOwnAuthor(r.reposterId)) ||
          isAuthorBlocked(r.reposterId) ||
          // A muted author's reposts stay out too: muting someone must not
          // leave their 「○○さんがおすすめしました」 in the feed. (Their
          // own works are already out through isDiscoverableForViewer, and
          // a followed author's own work keeps its place above.)
          (!isOwnAuthor(r.reposterId) && isAuthorMuted(r.reposterId))) {
        continue;
      }
      final work = byId(r.workId);
      if (work == null ||
          isAuthorBlocked(work.authorId) ||
          !isDiscoverableForViewer(work)) {
        continue;
      }
      final existing = byWork[r.workId];
      // 既にフォロー中作者本人の投稿として含まれている場合でも、
      // リポストの方が新しければそちらの日時・「誰がリポストしたか」を
      // 優先する（「なぜこの作品がここに出てきたか」として、より新しい
      // 理由の方が利用者にとって分かりやすいため）。
      if (existing == null || r.repostedAt.isAfter(existing.feedTime)) {
        byWork[r.workId] = FavoriteFeedEntry(
          work: work,
          feedTime: r.repostedAt,
          repostedByAuthorId: r.reposterId,
          repostedByAuthorName: r.reposterName,
        );
      }
    }
    // All followed posts and reposts share ONE chronological stream.
    // Tie-break by work ID for deterministic order across page fetches.
    final list = byWork.values.toList()
      ..sort((a, b) {
        final newestFirst = b.feedTime.compareTo(a.feedTime);
        return newestFirst != 0 ? newestFirst : a.work.id.compareTo(b.work.id);
      });
    return list;
  }

  /// [favoriteAuthorFeed]のうち作品部分だけを取り出した一覧（既存の
  /// CommunityWorkGrid・ショートモード等、CommunityWorkのリストのみを
  /// 要求するUIとの互換性のため）。
  List<CommunityWork> get favoriteAuthorWorks =>
      favoriteAuthorFeed.map((e) => e.work).toList();

  // ─── リポスト（Task#145の調査を受けた実装） ─────────────────────────

  /// 閲覧者自身がこの作品をリポスト済みかどうか。
  bool isRepostedBySelf(String workId) {
    final self = _selfId;
    return self != null &&
        _reposts.any((r) => r.workId == workId && r.reposterId == self);
  }

  /// 本番の作品では、フィード内のリポスト行の数ではなく作品の総数を使う。
  int repostCountOf(String workId, {int fallback = 0}) => api == null
      ? _reposts.where((r) => r.workId == workId).length
      : byId(workId)?.repostCount ?? fallback;

  /// リポストの追加・取り消しを切り替える。[authorId]を省略すると閲覧者
  /// 自身としてリポストする（バックエンド接続時はサーバーへ送る。
  /// [toggleBookmark]参照）。他の作者を指定できるのはダミーデータだけ。
  /// 自分自身が投稿した作品もリポスト可能（Xの「引用リポスト」のように
  /// フォロワーへ改めて周知する用途を想定し、投稿者本人にも制限しない）。
  /// 何もしなかった（作品が無い）ときはnullを返す。
  Future<bool?> toggleRepost(String workId, {String? authorId}) async {
    final work = byId(workId);
    if (work == null) return null;
    final reposterId = authorId ?? _selfId ?? '';
    bool isOn() =>
        _reposts.any((r) => r.workId == workId && r.reposterId == reposterId);
    void set(bool on) {
      if (on == isOn()) return;
      final current = byId(workId);
      if (api != null && current != null && !current.isUnavailable) {
        final count = current.repostCount + (on ? 1 : -1);
        _upsert(current.copyWith(repostCount: max(0, count)));
      }
      if (reposterId == _currentUserId && _repostListLoaded) {
        _repostListIds = [
          if (on) workId,
          ..._repostListIds.where((id) => id != workId),
        ];
      }
      if (!on) {
        _reposts.removeWhere(
          (r) => r.workId == workId && r.reposterId == reposterId,
        );
        return;
      }
      final reposterName =
          _works
              .where((w) => w.authorId == reposterId)
              .map((w) => w.authorName)
              .firstOrNull ??
          (api == null ? work.authorName : '');
      _reposts.add(
        CommunityRepost(
          workId: workId,
          reposterId: reposterId,
          reposterName: reposterName,
          repostedAt: DateTime.now(),
        ),
      );
    }

    if (authorId != null && authorId != _selfId) {
      // Someone else's repost exists only in the dummy data.
      set(!isOn());
      notifyListeners();
      return true;
    }
    final revision = _accountRevision;
    return _toggleSocial(
      queue: _repostToggles,
      id: workId,
      isOn: isOn,
      set: (on) {
        _repostToggles.set(workId, on);
        set(on);
      },
      send: (client) => client.toggleRepost(workId),
      revision: revision,
    );
  }

  static List<CommunityRepost> _buildDummyReposts(List<CommunityWork> works) {
    final random = Random(99);
    final authorIds = works.map((w) => w.authorId).toSet().toList()..sort();
    final reposts = <CommunityRepost>[];
    for (final reposterId in authorIds) {
      // 自分の初期リポストは無し（能動的にボタンで付ける想定のため）。
      if (reposterId == kDummySelfAuthorId) continue;
      // 全作者が毎回リポストしているわけではない見た目にする。
      if (random.nextDouble() > 0.6) continue;
      final candidates = works
          .where((w) => w.authorId != reposterId && w.isNiarimPublished)
          .toList();
      if (candidates.isEmpty) continue;
      final target = candidates[random.nextInt(candidates.length)];
      final reposterName = works
          .firstWhere((w) => w.authorId == reposterId)
          .authorName;
      reposts.add(
        CommunityRepost(
          workId: target.id,
          reposterId: reposterId,
          reposterName: reposterName,
          repostedAt: DateTime.now().subtract(
            Duration(hours: random.nextInt(72)),
          ),
        ),
      );
    }
    return reposts;
  }

  /// The signed-in viewer's own bookmarks, newest saved first. Other
  /// users' bookmark relationships are never exposed by this service.
  List<CommunityWork> bookmarkedWorksOf(String authorId) {
    if (!isOwnAuthor(authorId) || isAuthorBlocked(authorId)) return const [];
    final ids = api == null
        ? _bookmarkedIds.toList().reversed.toList()
        : _bookmarkListIds;
    final byId = {for (final work in _works) work.id: work};
    return [
      for (final id in ids)
        if (_bookmarkedIds.contains(id))
          if (byId[id] case final work?
              when !isAuthorBlocked(work.authorId) &&
                  (work.isUnavailable ||
                      isOwnWork(work) ||
                      work.isNiarimPublished))
            work,
    ];
  }

  /// 他のダミー作者同士の「誰が誰をフォローしているか」の表示確認用
  /// ダミーデータ。実際のマルチユーザーバックエンドが無いため、ダミー
  /// 作者6人（author_01〜06、自分含む）の中で固定シードの乱数により
  /// 互いのフォロー関係を割り当てる。自分（kDummySelfAuthorId）は
  /// 実際にフォローボタンで操作した分だけがfollowerIdsOfで加算される
  /// ため、ここでは自分を他作者のフォロワーとしては登録しない。
  static Map<String, Set<String>> _buildDummyFollowersByAuthor(
    List<CommunityWork> works,
  ) {
    final random = Random(21);
    final authorIds = works.map((w) => w.authorId).toSet().toList()..sort();
    final result = <String, Set<String>>{for (final id in authorIds) id: {}};
    for (final followerId in authorIds) {
      if (followerId == kDummySelfAuthorId) continue;
      for (final targetId in authorIds) {
        if (targetId == followerId) continue;
        if (random.nextDouble() < 0.4) {
          result[targetId]!.add(followerId);
        }
      }
    }
    return result;
  }
}

/// Bookmark, follow or repost toggles made on this device that a list read
/// from the server may not have taken in yet. A toggle still on its way when
/// a read starts may be missing from what comes back, so what the viewer
/// chose last stays until the next fresh read ([settle]).
/// One burst of rapid toggles of the same id under one account.
class _ToggleRun {
  _ToggleRun(this.base);
  final bool base;
  bool? serverOn;
  int pending = 0;
}

class _LocalToggles {
  final Map<String, bool> _latest = {};
  final Map<String, int> _onTheirWay = {};
  final Map<String, Future<void>> _queues = {};
  final Map<String, _ToggleRun> _runs = {};
  int _generation = 0;

  /// The burst [id] is in under [revision], starting one from [base] (the
  /// state before its first tap) when none is running.
  _ToggleRun runFor(String id, int revision, {required bool base}) =>
      _runs.putIfAbsent('$revision:$id', () => _ToggleRun(base));

  void endRun(String id, int revision, _ToggleRun run) {
    if (identical(_runs['$revision:$id'], run)) {
      _runs.remove('$revision:$id');
    }
  }

  /// Sends the toggle of [id] after any toggle of the same id already on
  /// its way, counting it as on its way until it ends. The taps
  /// themselves are applied at once by the caller; only the sends queue.
  Future<T> during<T>(String id, Future<T> Function() toggle) {
    final generation = _generation;
    _onTheirWay.update(id, (n) => n + 1, ifAbsent: () => 1);
    Future<T> run() async {
      try {
        return await toggle();
      } finally {
        if (generation == _generation) {
          final left = (_onTheirWay[id] ?? 1) - 1;
          if (left > 0) {
            _onTheirWay[id] = left;
          } else {
            _onTheirWay.remove(id);
          }
        }
      }
    }

    final previous = _queues[id];
    final Future<T> result = previous == null
        ? run()
        : previous.then((_) => run());
    final tail = result.then<void>((_) {}, onError: (Object _) {});
    _queues[id] = tail;
    tail.then((_) {
      if (identical(_queues[id], tail)) _queues.remove(id);
    });
    return result;
  }

  /// [id] is now on ([on]) on this device.
  void set(String id, bool on) {
    _latest.remove(id);
    _latest[id] = on;
  }

  /// What the viewer chose last for [id], if a read may not have it yet.
  bool? wanted(String id) => _latest[id];

  /// The IDs turned on here that a read may not have, newest first.
  List<String> get wantedOnNewestFirst => [
    for (final entry in _latest.entries.toList().reversed)
      if (entry.value) entry.key,
  ];

  /// [ids] as read, with what the viewer chose since applied: an ID turned
  /// off is left out and one turned on is added at the end.
  List<String> applyTo(Iterable<String> ids) {
    final result = [
      for (final id in ids)
        if (_latest[id] != false) id,
    ];
    final listed = result.toSet();
    for (final entry in _latest.entries) {
      if (entry.value && listed.add(entry.key)) result.add(entry.key);
    }
    return result;
  }

  /// A fresh read is starting: the toggles that are done are in it.
  void settle() => _latest.removeWhere((id, _) => !_onTheirWay.containsKey(id));

  void clear() {
    _generation++;
    _latest.clear();
    _onTheirWay.clear();
    // Queued toggles still run (their account check makes them no-ops for
    // the next account); dropping the queue here would let a new toggle
    // overtake one still on its way.
  }
}

/// The first page of a followed author's works as the following feed last
/// read it.
class _FollowedWorksPage {
  final List<CommunityWork> works;
  final String? nextCursor;
  final Set<String> workKeys;

  const _FollowedWorksPage(this.works, this.nextCursor, this.workKeys);

  factory _FollowedWorksPage.of(
    ApiWorkPage page,
    CommunityWork Function(ApiWork) copy,
  ) {
    final works = [for (final work in page.works) copy(work)];
    return _FollowedWorksPage(works, page.nextCursor, {
      for (final work in works) feedWorkKey(work.id),
    });
  }

  /// Whether the page may differ from this copy after [changes]: the author
  /// posted, published or changed name, or one of its works changed.
  bool changedBy(String authorKey, ApiFeedChanges? changes) =>
      changes == null ||
      changes.authors.contains(authorKey) ||
      changes.renamed.contains(authorKey) ||
      workKeys.any(changes.works.contains);
}

/// The first page of a followed account's reposts as the following feed
/// last read it.
class _FollowedRepostsPage {
  final List<({CommunityWork work, DateTime repostedAt})> entries;
  final String? nextCursor;
  final String? reposterName;

  /// The works on the page and the ones it left out as hidden.
  final Set<String> workKeys;

  /// The authors of the works on the page.
  final Set<String> authorKeys;

  const _FollowedRepostsPage(
    this.entries,
    this.nextCursor,
    this.reposterName,
    this.workKeys,
    this.authorKeys,
  );

  factory _FollowedRepostsPage.of(
    ApiRepostPage page,
    CommunityWork Function(ApiWork) copy,
  ) {
    final entries = [
      for (final entry in page.reposts)
        (work: copy(entry.work), repostedAt: entry.repostedAt),
    ];
    return _FollowedRepostsPage(
      entries,
      page.nextCursor,
      page.reposterName,
      {
        for (final entry in entries) feedWorkKey(entry.work.id),
        ...page.hiddenWorkKeys,
      },
      {for (final entry in entries) feedUserKey(entry.work.authorId)},
    );
  }

  /// Whether the page may differ from this copy after [changes]: the
  /// account reposted or undid one, it or a reposted work's author changed
  /// name, or a work on it (or left out of it) changed.
  bool changedBy(String reposterKey, ApiFeedChanges? changes) =>
      changes == null ||
      changes.reposters.contains(reposterKey) ||
      changes.renamed.contains(reposterKey) ||
      workKeys.any(changes.works.contains) ||
      authorKeys.any(changes.renamed.contains);
}
