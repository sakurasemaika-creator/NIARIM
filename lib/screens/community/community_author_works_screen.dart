import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/community_plaza_labels.dart';
import '../../models/community_orientation.dart';
import '../../models/community_work.dart';
import '../../services/community_preview_service.dart';
import '../../services/community_service.dart';
import '../../utils/responsive_tile_defaults.dart';
import '../../widgets/collection_tile_layout.dart';
import '../../widgets/sort_mode_control.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/ad_banner_mock_widget.dart';
import 'community_edit_feedback.dart';
import 'community_error_text.dart';
import 'community_moderation.dart';
import 'community_following_list_screen.dart';
import 'community_followers_screen.dart';
import 'widgets/community_shorts_viewer.dart';
import 'widgets/community_top_edge_refresh.dart';
import 'widgets/community_work_card.dart';
import 'widgets/community_orientation_switch.dart';
import 'widgets/community_list_controls.dart';
import '../../config/font_fallback.dart';
import '../../config/accent_text_theme.dart';

/// Confirm both mute and unmute; used by author profiles and muted-user lists.
Future<void> confirmCommunityAuthorMute(
  BuildContext context,
  CommunityService service,
  String authorId, {
  required bool mute,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final approved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        mute
            ? l10n.communityMuteConfirmTitle
            : l10n.communityUnmuteConfirmTitle,
      ),
      content: mute
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.communityMuteConfirmBody),
                const SizedBox(height: 12),
                Text(
                  CommunityPlazaLabels.of(dialogContext).mutePrivacyNotice,
                  key: const Key('communityMutePrivacyNoticeDialog'),
                  style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                    color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            )
          : null,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.communityMuteNo),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(
            mute
                ? l10n.communityMuteConfirmAction
                : l10n.communityUnmuteConfirmAction,
          ),
        ),
      ],
    ),
  );
  if (approved != true || !context.mounted) return;
  await service.setAuthorMuted(authorId, mute);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      persist: false,
      content: Text(mute ? l10n.communityMuteDone : l10n.communityUnmuteDone),
      // ミュートした直後に戻せる（以前は作品の詳細でミュートすると画面が
      // 「非表示」の文だけになり、戻す道が無かった）。
      action: mute
          ? SnackBarAction(
              label: l10n.commonUndo,
              onPressed: () => service.setAuthorMuted(authorId, false),
            )
          : null,
    ),
  );
}

/// 特定の作者の投稿作品とリポストを表示するプロフィール画面。
/// ログイン中の本人のプロフィールを開いた場合だけ、本人専用の
/// ブックマーク一覧も表示する（他人のブックマーク一覧は表示・取得しない）。
/// 作品カードの作者名タップから遷移する。
///
/// 作品・ブックマーク状態はアプリ全体で共有する`CommunityService`から
/// 都度取得する。画面遷移時のスナップショットを保持しないことで、
/// この画面を開いた後のブックマーク操作や一覧更新もすぐに反映される。
class CommunityAuthorWorksScreen extends StatefulWidget {
  final String authorId;
  final String authorName;

  const CommunityAuthorWorksScreen({
    super.key,
    required this.authorId,
    required this.authorName,
  });

  @override
  State<CommunityAuthorWorksScreen> createState() =>
      _CommunityAuthorWorksScreenState();
}

class _CommunityAuthorWorksScreenState extends State<CommunityAuthorWorksScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  /// 出している側（横画面・縦画面）。作品広場と同じ側で、切り替えると
  /// 作品広場の側も変わる。
  CommunityOrientation get _side =>
      context.read<CommunityService>().plazaOrientation;
  final ScrollController _authorWorksScroll = ScrollController();
  final ScrollController _bookmarksScroll = ScrollController();
  final ScrollController _repostsScroll = ScrollController();
  bool _refreshingAuthorWorks = false;
  bool _refreshingBookmarks = false;
  bool _readingBookmarks = false;
  bool _refreshingReposts = false;
  bool _readingReposts = false;
  int _visibleWorks = CommunityService.pageSize;
  int _visibleReposts = CommunityService.pageSize;
  bool _loadingMoreWorks = false;

  CollectionViewSize? _chosenViewSize;
  bool _detail = false;
  CollectionViewSize get _viewSize =>
      _chosenViewSize ?? defaultTileSizeFor(MediaQuery.sizeOf(context).width);
  bool _sortByName = false;
  bool _sortAscending = false;

  /// 追加の並び替え基準（'bookmarks' / 'reposts'）。nullは名前／投稿日。
  String? _sortExtra;

  bool get _needsCompleteList =>
      _sortByName || _sortAscending || _sortExtra != null;

  void _syncTabController() {
    final service = context.read<CommunityService>();
    final isSelf = service.isOwnAuthor(widget.authorId);
    final length = isSelf ? 3 : 2;
    if (_tabController.length == length) return;
    final wasSelf = _tabController.length == 3;
    final oldIndex = _tabController.index;
    final nextIndex = isSelf
        ? oldIndex
        : (wasSelf && oldIndex == 2 ? 1 : oldIndex.clamp(0, 1));
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _tabController = TabController(
      length: length,
      initialIndex: nextIndex,
      vsync: this,
    )..addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onTabChanged();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTabController();
  }

  void _setSide(CommunityOrientation side) {
    if (side == _side) return;
    setState(() => _visibleWorks = CommunityService.pageSize);
    if (_authorWorksScroll.hasClients) _authorWorksScroll.jumpTo(0);
    if (_bookmarksScroll.hasClients) _bookmarksScroll.jumpTo(0);
    if (_repostsScroll.hasClients) _repostsScroll.jumpTo(0);
    unawaited(context.read<CommunityService>().setPlazaOrientation(side));
  }

  List<CommunityWork> _sortWorks(Iterable<CommunityWork> works) {
    if (_sortExtra == null) {
      return sortCommunityWorks(
        works,
        byName: _sortByName,
        ascending: _sortAscending,
      );
    }
    final direction = _sortAscending ? 1 : -1;
    return [...works]..sort((a, b) {
      final order = _sortExtra == 'reposts'
          ? a.repostCount.compareTo(b.repostCount)
          : a.bookmarkCount.compareTo(b.bookmarkCount);
      return order == 0 ? a.id.compareTo(b.id) : direction * order;
    });
  }

  void _updateSort({bool? byName, bool? ascending, String? extra}) {
    setState(() {
      if (extra != null) {
        _sortExtra = extra;
        _sortAscending = false;
      } else if (byName != null) {
        _sortExtra = null;
        if (byName != _sortByName) {
          _sortByName = byName;
          _sortAscending = byName;
        }
      }
      if (ascending != null) _sortAscending = ascending;
      _visibleWorks = CommunityService.pageSize;
    });
    if (_authorWorksScroll.hasClients) _authorWorksScroll.jumpTo(0);
    if (_bookmarksScroll.hasClients) _bookmarksScroll.jumpTo(0);
    if (_needsCompleteList) {
      if (_tabController.index == 0) unawaited(_loadMoreAuthorWorks());
      final service = context.read<CommunityService>();
      if (service.isOwnAuthor(widget.authorId) && _tabController.index == 2) {
        unawaited(_readBookmarks());
      }
    }
  }

  void _onAuthorScroll() {
    if (!_authorWorksScroll.hasClients ||
        _authorWorksScroll.position.extentAfter > 220 ||
        _loadingMoreWorks ||
        _refreshingAuthorWorks) {
      return;
    }
    final service = context.read<CommunityService>();
    final count = _side
        .apply(
          service.worksByAuthor(
            widget.authorId,
            includeHidden: service.isOwnAuthor(widget.authorId),
          ),
        )
        .length;
    if (_visibleWorks < count) {
      setState(() => _visibleWorks += CommunityService.pageSize);
    } else if (!_needsCompleteList) {
      unawaited(_loadMoreAuthorWorks());
    }
  }

  void _onBookmarksUserScroll(UserScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical ||
        notification.direction == ScrollDirection.idle ||
        notification.metrics.extentAfter > 220 ||
        _readingBookmarks ||
        _refreshingBookmarks ||
        _tabController.index != 2) {
      return;
    }
    final service = context.read<CommunityService>();
    if (service.isOwnAuthor(widget.authorId) &&
        service.hasMoreBookmarks &&
        !_needsCompleteList) {
      unawaited(_readBookmarks());
    }
  }

  Future<void> _refreshAuthorWorks() async {
    if (_refreshingAuthorWorks || _loadingMoreWorks) return;
    final service = context.read<CommunityService>();
    if (!service.isBackendConnected) return;
    setState(() => _refreshingAuthorWorks = true);
    try {
      final refreshed = await service.refreshAuthorWorks(widget.authorId);
      if (!mounted) return;
      _syncTabController();
      if (refreshed) _visibleWorks = CommunityService.pageSize;
    } finally {
      if (mounted) setState(() => _refreshingAuthorWorks = false);
    }
    if (mounted && _needsCompleteList) await _loadMoreAuthorWorks();
  }

  Future<void> _refreshReposts() async {
    if (_refreshingReposts) return;
    final service = context.read<CommunityService>();
    if (!service.isBackendConnected) return;
    setState(() => _refreshingReposts = true);
    try {
      if (await service.refreshAuthorReposts(widget.authorId)) {
        _visibleReposts = CommunityService.pageSize;
      }
    } finally {
      if (mounted) setState(() => _refreshingReposts = false);
    }
  }

  Future<void> _readReposts() async {
    final service = context.read<CommunityService>();
    if (_readingReposts || _refreshingReposts || !service.isBackendConnected) {
      return;
    }
    setState(() => _readingReposts = true);
    try {
      if (!service.hasLoadedAuthorReposts(widget.authorId)) {
        await service.loadMoreAuthorReposts(widget.authorId);
      }
    } finally {
      if (mounted) setState(() => _readingReposts = false);
    }
  }

  Future<void> _refreshBookmarks() async {
    if (_refreshingBookmarks) return;
    final service = context.read<CommunityService>();
    if (!service.isBackendConnected || !service.isOwnAuthor(widget.authorId)) {
      return;
    }
    _refreshingBookmarks = true;
    try {
      // Refresh the newest page first. Only a sort that needs the complete
      // collection reads the remaining pages immediately.
      if (await service.refreshViewerBookmarks() && _needsCompleteList) {
        await service.loadAllBookmarks();
      }
    } finally {
      _refreshingBookmarks = false;
    }
  }

  /// Reads the signed-in user's saved works when their own bookmarks pane is
  /// shown (or Retry is pressed), page by page.
  Future<void> _readBookmarks() async {
    final service = context.read<CommunityService>();
    if (_readingBookmarks ||
        _refreshingBookmarks ||
        !service.isBackendConnected ||
        !service.isOwnAuthor(widget.authorId)) {
      return;
    }
    setState(() => _readingBookmarks = true);
    try {
      if (_needsCompleteList) {
        await service.loadAllBookmarks();
      } else {
        await service.loadMoreBookmarks();
        // Sorting may have changed while the first page was in flight.
        if (_needsCompleteList && service.hasMoreBookmarks) {
          await service.loadAllBookmarks();
        }
      }
    } finally {
      if (mounted) setState(() => _readingBookmarks = false);
    }
  }

  void _onTabChanged() {
    if (!mounted) return;
    final service = context.read<CommunityService>();
    final isSelf = service.isOwnAuthor(widget.authorId);
    final repostsIndex = 1;
    if (isSelf &&
        _tabController.index == 2 &&
        service.bookmarkPageError == null &&
        (!service.hasLoadedBookmarkPage ||
            (_needsCompleteList && service.hasMoreBookmarks))) {
      unawaited(_readBookmarks());
    } else if (_tabController.index == repostsIndex &&
        service.authorRepostPageError(widget.authorId) == null &&
        !service.hasLoadedAuthorReposts(widget.authorId)) {
      unawaited(_readReposts());
    }
  }

  Future<void> _loadMoreReposts() async {
    final service = context.read<CommunityService>();
    if (_readingReposts || _refreshingReposts) return;
    final loaded = service.repostedWorksOf(widget.authorId).length;
    if (loaded <= _visibleReposts &&
        service.hasMoreAuthorReposts(widget.authorId)) {
      setState(() => _readingReposts = true);
      try {
        await service.loadMoreAuthorReposts(widget.authorId);
      } finally {
        if (mounted) {
          setState(() {
            _visibleReposts += CommunityService.pageSize;
            _readingReposts = false;
          });
        }
      }
    } else if (mounted) {
      setState(() => _visibleReposts += CommunityService.pageSize);
    }
  }

  Future<void> _loadMoreAuthorWorks() async {
    final service = context.read<CommunityService>();
    if (_loadingMoreWorks ||
        _refreshingAuthorWorks ||
        !service.hasMoreAuthor(widget.authorId)) {
      return;
    }
    setState(() => _loadingMoreWorks = true);
    try {
      do {
        if (!await service.loadMoreAuthorWorks(widget.authorId) || !mounted) {
          return;
        }
      } while (_needsCompleteList && service.hasMoreAuthor(widget.authorId));
    } finally {
      if (mounted) setState(() => _loadingMoreWorks = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: context.read<CommunityService>().isOwnAuthor(widget.authorId)
          ? 3
          : 2,
      vsync: this,
    );
    _authorWorksScroll.addListener(_onAuthorScroll);
    _tabController.addListener(_onTabChanged);
    // With a backend the page lists the author's works as the server has
    // them now, not only those another list happened to bring in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final service = context.read<CommunityService>();
      if (service.isBackendConnected) {
        unawaited(_refreshAuthorWorks());
      }
      service.refreshFollowerCount(widget.authorId);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _authorWorksScroll.dispose();
    _bookmarksScroll.dispose();
    _repostsScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final communityService = context.watch<CommunityService>();
    final isSelf = communityService.isOwnAuthor(widget.authorId);
    final isFavorite = communityService.isFavoriteAuthor(widget.authorId);
    final isMuted = communityService.isAuthorMuted(widget.authorId);
    final works = communityService.worksByAuthor(
      widget.authorId,
      includeHidden: isSelf,
    );
    // 投稿数の表示（works.length）は絞り込みの影響を受けない総数のままにする。
    final side = communityService.plazaOrientation;
    final sortedWorks = _sortWorks(side.apply(works));
    final filteredWorks = sortedWorks.take(_visibleWorks).toList();
    final moreAuthorPages = communityService.hasMoreAuthor(widget.authorId);
    final sorting =
        _needsCompleteList && (_refreshingAuthorWorks || moreAuthorPages);
    final moreVisibleWorks = sortedWorks.length > filteredWorks.length;
    final followerCount = communityService.followerCountOf(widget.authorId);
    final followingCount = communityService.followingCountOf(widget.authorId);
    final bookmarkedIds = communityService.bookmarkedIds;
    final savedWorks = communityService.bookmarkedWorksOf(widget.authorId);
    final bookmarkedWorks = side.apply(savedWorks);
    final repostedWorks = side.apply(
      communityService.repostedWorksOf(widget.authorId),
    );
    final sortedRepostedWorks = _sortWorks(repostedWorks);
    final visibleRepostedWorks = sortedRepostedWorks
        .take(_visibleReposts)
        .toList();
    final moreVisibleReposts =
        sortedRepostedWorks.length > visibleRepostedWorks.length;
    final repostsReading =
        communityService.isBackendConnected &&
        communityService.authorRepostPageError(widget.authorId) == null &&
        (_readingReposts ||
            communityService.isLoadingAuthorReposts(widget.authorId) ||
            !communityService.hasLoadedAuthorReposts(widget.authorId));
    final repostsError = communityService.isBackendConnected
        ? communityService.authorRepostPageError(widget.authorId)
        : null;
    // Newest-first uses the pages already read; full name/oldest-first
    // sorting waits for the complete private list.
    final bookmarksReading =
        isSelf &&
        communityService.isBackendConnected &&
        communityService.bookmarkPageError == null &&
        (_readingBookmarks ||
            communityService.isLoadingBookmarks ||
            !communityService.hasLoadedBookmarkPage);
    final bookmarksError = isSelf && communityService.isBackendConnected
        ? communityService.bookmarkPageError
        : null;
    // この側に無くても、もう一方の側に作品があればそちらへ切り替える道を出す。
    Widget otherSideButton() => CommunityOtherOrientationButton(
      current: side,
      onPressed: () => _setSide(side.other),
    );

    Widget socialCount(String key, String label, Widget screen) {
      if (!isSelf) {
        return Text(
          label,
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        );
      }
      final color = AccentTextTheme.of(context);
      return InkWell(
        key: Key(key),
        borderRadius: BorderRadius.circular(6),
        onTap: () => Navigator.of(
          context,
        ).push(adMockMaterialPageRoute<void>(builder: (_) => screen)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 12, color: color),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right, size: 16, color: color),
              ],
            ),
          ),
        ),
      );
    }

    void toggleBookmark(CommunityWork work) => reportFailedCommunityEdit(
      context,
      communityService,
      communityService.toggleBookmark(work.id),
    );
    // 縦画面の側では、押した作品から縦画面モードで開き、上下に送ると
    // その一覧の前後の作品へ移る（広場と同じ。別のボタンは置かない）。
    void openWork(CommunityWork work, List<CommunityWork> shown) =>
        side.isPortrait
        ? openCommunityVerticalMode(
            context,
            works: shown,
            start: work,
            ownerView: isSelf,
          )
        : context.read<CommunityPreviewService>().show(work);

    Widget workGrid(
      List<CommunityWork> visibleWorks, {
      List<CommunityWork>? listed,
    }) => CommunityWorkGrid(
      works: visibleWorks,
      viewSize: _viewSize,
      detail: _detail,
      bookmarkedIds: bookmarkedIds,
      onTapWork: (work) => openWork(work, listed ?? visibleWorks),
      onToggleBookmark: toggleBookmark,
    );

    final worksPane = CommunityTopEdgeRefresh(
      key: const Key('communityAuthorWorksPullRefresh'),
      controller: _authorWorksScroll,
      enabled: communityService.isBackendConnected,
      onRefresh: _refreshAuthorWorks,
      child: SingleChildScrollView(
        controller: _authorWorksScroll,
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            if (!sorting && filteredWorks.isNotEmpty)
              workGrid(filteredWorks, listed: sortedWorks),
            if (!sorting &&
                filteredWorks.isEmpty &&
                !_loadingMoreWorks &&
                !_refreshingAuthorWorks)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  side.other.apply(works).isNotEmpty
                      ? side.emptyLabel(l10n)
                      : l10n.communityNoWorksMessage,
                  textAlign: TextAlign.center,
                ),
              ),
            if (_loadingMoreWorks || (sorting && _refreshingAuthorWorks))
              const Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              )
            else if (moreAuthorPages || moreVisibleWorks)
              TextButton.icon(
                key: const Key('communityAuthorLoadNextPage'),
                onPressed: () {
                  if (!sorting && moreVisibleWorks) {
                    setState(() => _visibleWorks += CommunityService.pageSize);
                  } else {
                    unawaited(_loadMoreAuthorWorks());
                  }
                },
                icon: Icon(sorting ? Icons.refresh : Icons.expand_more),
                label: Text(
                  sorting
                      ? l10n.communityRetry
                      : MaterialLocalizations.of(context).moreButtonTooltip,
                ),
              )
            else if (!sorting && side.other.apply(works).isNotEmpty)
              otherSideButton(),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        leading: ModalRoute.of(context)?.canPop == true
            ? const BackButton()
            : null,
        title: FitOrHideTitle(widget.authorName),
        actions: [
          if (!isSelf && communityService.isBackendConnected)
            PopupMenuButton<bool>(
              onSelected: (report) {
                if (report) {
                  reportCommunityContent(context, authorId: widget.authorId);
                } else {
                  confirmCommunityBlock(
                    context,
                    widget.authorId,
                    blocked: !communityService.isAuthorBlocked(widget.authorId),
                  );
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: true,
                  child: Text(l10n.communityReportAuthor),
                ),
                PopupMenuItem(
                  value: false,
                  child: Text(
                    communityService.isAuthorBlocked(widget.authorId)
                        ? l10n.communityUnblockAuthor
                        : l10n.communityBlockAuthor,
                  ),
                ),
              ],
            ),
          CommunityWorkViewButton(
            key: const Key('communityAuthorViewSize'),
            detail: _detail,
            size: _viewSize,
            onChanged: (mode) => setState(() {
              _detail = mode == CommunityWorkView.detail;
              _chosenViewSize = mode.tileSize ?? _chosenViewSize;
            }),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: l10n.communityAuthorTabWorks),
            Tab(text: l10n.communityAuthorTabReposts),
            if (isSelf) Tab(text: l10n.communityAuthorTabBookmarks),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // 作者の頭文字の丸は中立の面の色（差し色の淡い丸にしない）。
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: scheme.surfaceContainerHighest,
                    child: Text(
                      widget.authorName.substring(0, 1),
                      style: TextStyle(
                        fontSize: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.authorName,
                          style: localizedHeadingStyle(
                            context,
                            const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              l10n.communityAuthorWorksCount(works.length),
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            socialCount(
                              'communityOwnFollowingCountButton',
                              l10n.communityAuthorFollowingCount(
                                followingCount,
                              ),
                              const CommunityFollowingListScreen(),
                            ),
                            socialCount(
                              'communityOwnFollowersCountButton',
                              l10n.communityAuthorFollowerCount(followerCount),
                              CommunityFollowersScreen(
                                ownerId: widget.authorId,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Keep the less-frequent mute action compact in the
                  // profile row; following receives the full-width action.
                  if (!isSelf)
                    IconButton.outlined(
                      key: const Key('communityAuthorMuteToggle'),
                      tooltip: isMuted
                          ? l10n.communityUnmuteAuthor
                          : l10n.communityMuteShort,
                      onPressed: () => confirmCommunityAuthorMute(
                        context,
                        communityService,
                        widget.authorId,
                        mute: !isMuted,
                      ),
                      icon: Icon(
                        isMuted
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                ],
              ),
            ),
            if (!isSelf)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: OutlinedButton.icon(
                  key: const Key('communityAuthorFollowToggle'),
                  onPressed: () => reportFailedCommunityEdit(
                    context,
                    communityService,
                    communityService.toggleFavoriteAuthor(widget.authorId),
                  ),
                  icon: Icon(
                    isFavorite
                        ? Icons.person_remove_alt_1
                        : Icons.person_add_alt_1,
                  ),
                  label: Text(
                    isFavorite
                        ? l10n.communityFavoriteAuthorFollowing
                        : l10n.communityFavoriteAuthorFollow,
                  ),
                ),
              ),
            // 横画面・縦画面の切り替え（作品広場と同じ。一覧の上に固定）。
            CommunityOrientationSwitch(value: side, onChanged: _setSide),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SortModeControl(
                dateLabel: l10n.communityAuthorSortPosted,
                sortByName: _sortByName,
                sortAscending: _sortAscending,
                onSortByNameChanged: (byName) => _updateSort(byName: byName),
                onToggleDirection: () =>
                    _updateSort(ascending: !_sortAscending),
                extraFields: [
                  (
                    value: 'bookmarks',
                    label: l10n.communityRankingSortBookmarks,
                  ),
                  (value: 'reposts', label: l10n.communityRepostCount),
                ],
                selectedExtra: _sortExtra,
                onExtraSelected: (value) => _updateSort(extra: value),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  worksPane,
                  CommunityTopEdgeRefresh(
                    key: const Key('communityAuthorRepostsPullRefresh'),
                    controller: _repostsScroll,
                    enabled: communityService.isBackendConnected,
                    onRefresh: _refreshReposts,
                    child: SingleChildScrollView(
                      controller: _repostsScroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Column(
                        children: [
                          if (repostedWorks.isEmpty &&
                              !repostsReading &&
                              repostsError == null)
                            Padding(
                              padding: const EdgeInsets.all(32),
                              child: Text(
                                l10n.communityNoWorksMessage,
                                textAlign: TextAlign.center,
                              ),
                            )
                          else if (visibleRepostedWorks.isNotEmpty)
                            workGrid(
                              visibleRepostedWorks,
                              listed: sortedRepostedWorks,
                            ),
                          if (repostsReading)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (repostsError != null)
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  Text(
                                    communityErrorText(l10n, repostsError),
                                    textAlign: TextAlign.center,
                                  ),
                                  TextButton(
                                    key: const Key(
                                      'communityAuthorRepostsRetry',
                                    ),
                                    onPressed: _refreshReposts,
                                    child: Text(l10n.communityRetry),
                                  ),
                                ],
                              ),
                            ),
                          if (moreVisibleReposts ||
                              communityService.hasMoreAuthorReposts(
                                widget.authorId,
                              ))
                            TextButton.icon(
                              key: const Key('communityAuthorRepostsLoadMore'),
                              onPressed: repostsReading
                                  ? null
                                  : _loadMoreReposts,
                              icon: const Icon(Icons.expand_more),
                              label: Text(
                                MaterialLocalizations.of(
                                  context,
                                ).moreButtonTooltip,
                              ),
                            ),
                          if (side.other
                                  .apply(
                                    communityService.repostedWorksOf(
                                      widget.authorId,
                                    ),
                                  )
                                  .isNotEmpty &&
                              !repostsReading)
                            otherSideButton(),
                        ],
                      ),
                    ),
                  ),
                  if (isSelf)
                    CommunityTopEdgeRefresh(
                      key: const Key('communityAuthorBookmarksPullRefresh'),
                      controller: _bookmarksScroll,
                      enabled: communityService.isBackendConnected,
                      onRefresh: _refreshBookmarks,
                      child: NotificationListener<UserScrollNotification>(
                        onNotification: (notification) {
                          _onBookmarksUserScroll(notification);
                          return false;
                        },
                        child: SingleChildScrollView(
                          controller: _bookmarksScroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: Column(
                            children: [
                              if (bookmarkedWorks.isEmpty &&
                                  !bookmarksReading &&
                                  bookmarksError == null)
                                Padding(
                                  padding: const EdgeInsets.all(32),
                                  child: Center(
                                    // ブックマークはあるのに出せる作品が無い
                                    // ときは「ありません」と言わない（まだ
                                    // 読み込めていないか、今は公開されて
                                    // いない、またはもう一方の側にある）。
                                    child: Text(
                                      side.other.apply(savedWorks).isNotEmpty
                                          ? side.emptyLabel(l10n)
                                          : savedWorks.isNotEmpty
                                          ? l10n.communityNoWorksMessage
                                          : bookmarkedIds.isEmpty
                                          ? l10n.communityBookmarksEmptyMessage
                                          : l10n.communityBookmarksHiddenMessage,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                )
                              else if (bookmarkedWorks.isNotEmpty)
                                workGrid(_sortWorks(bookmarkedWorks)),
                              if (bookmarksReading)
                                const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              else if (bookmarksError != null)
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    children: [
                                      Text(
                                        communityErrorText(
                                          l10n,
                                          bookmarksError,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      TextButton(
                                        key: const Key(
                                          'communityAuthorBookmarksRetry',
                                        ),
                                        onPressed: _readBookmarks,
                                        child: Text(l10n.communityRetry),
                                      ),
                                    ],
                                  ),
                                )
                              else if (communityService.hasMoreBookmarks &&
                                  !bookmarksReading)
                                TextButton.icon(
                                  key: const Key(
                                    'communityAuthorBookmarksLoadNextPage',
                                  ),
                                  onPressed: _readBookmarks,
                                  icon: const Icon(Icons.expand_more),
                                  label: Text(
                                    MaterialLocalizations.of(
                                      context,
                                    ).moreButtonTooltip,
                                  ),
                                ),
                              if (side.other.apply(savedWorks).isNotEmpty &&
                                  !bookmarksReading)
                                otherSideButton(),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
