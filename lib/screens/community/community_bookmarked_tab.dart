import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/accent_text_theme.dart';
import '../../config/font_fallback.dart';
import '../../l10n/app_localizations.dart';
import '../../models/community_orientation.dart';
import '../../services/community_service.dart';
import '../../utils/color_contrast.dart';
import '../../widgets/collection_tile_layout.dart';
import '../../widgets/pc_layout.dart';
import '../../widgets/empty_state_placeholder.dart';
import 'community_edit_feedback.dart';
import 'community_error_text.dart';
import 'widgets/community_work_card.dart';
import 'widgets/community_list_controls.dart';
import 'widgets/community_shorts_viewer.dart';
import 'widgets/community_floating_preview.dart';
import 'widgets/community_orientation_switch.dart';
import '../../widgets/menu_surface.dart';

/// 閲覧フィルターとブックマーク日時順を反映する公開作品一覧。
class CommunityBookmarkedTab extends StatefulWidget {
  const CommunityBookmarkedTab({
    super.key,
    required this.onBrowseWorks,
    required this.scrollController,
    this.viewSize = CollectionViewSize.medium,
    this.detail = false,
    required this.onViewChanged,
  });

  final VoidCallback onBrowseWorks;
  final ScrollController scrollController;

  /// 作品の並べ方（作品広場のほかのタブと同じもの。変えるのは
  /// [onViewChanged]）。
  final CollectionViewSize viewSize;
  final bool detail;
  final ValueChanged<CommunityWorkView> onViewChanged;

  @override
  State<CommunityBookmarkedTab> createState() => _CommunityBookmarkedTabState();
}

enum _BookmarkOrder { saved, posted, name }

class _CommunityBookmarkedTabState extends State<CommunityBookmarkedTab> {
  _BookmarkOrder _order = _BookmarkOrder.saved;
  bool _ascending = false;
  bool _refreshing = false;
  bool _readingEvery = false;
  bool _checkQueued = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_loadMoreIfNear);
  }

  @override
  void didUpdateWidget(covariant CommunityBookmarkedTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_loadMoreIfNear);
      widget.scrollController.addListener(_loadMoreIfNear);
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_loadMoreIfNear);
    super.dispose();
  }

  /// Any order but newest saved first sorts the whole list, so it needs
  /// every page.
  bool get _needsEveryPage => _order != _BookmarkOrder.saved || _ascending;

  /// Reads the first page, the next page when the list is scrolled near its
  /// end (or does not fill the view), and every page for the orders that
  /// sort the whole list. Stops at a failed page until Retry.
  void _loadMoreIfNear() {
    if (!mounted) return;
    final service = context.read<CommunityService>();
    if (!service.isBackendConnected || service.currentUserId == null) return;
    if (service.isLoadingBookmarks ||
        _readingEvery ||
        service.bookmarkPageError != null) {
      return;
    }
    if (!service.hasLoadedBookmarkPage) {
      service.loadMoreBookmarks();
      return;
    }
    if (!service.hasMoreBookmarks) return;
    if (_needsEveryPage) {
      _readEveryPage(service);
      return;
    }
    final controller = widget.scrollController;
    final near = controller.positions.any(
      (position) =>
          position.hasContentDimensions && position.extentAfter <= 220,
    );
    if (near) service.loadMoreBookmarks();
  }

  void _checkAfterFrame() {
    if (_checkQueued) return;
    _checkQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkQueued = false;
      _loadMoreIfNear();
    });
  }

  Future<void> _readEveryPage(CommunityService service) async {
    if (_readingEvery) return;
    setState(() => _readingEvery = true);
    try {
      await service.loadAllBookmarks();
    } finally {
      if (mounted) setState(() => _readingEvery = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = opaqueOver(theme.scaffoldBackgroundColor, Colors.black);
    // Text and icons on the background use the accent text colour; the
    // progress indicators are fills and keep the accent itself.
    final foreground = AccentTextTheme.of(context);
    final progress = scheme.primary;
    final textForeground = scheme.onSurface;
    final bodyForeground = scheme.onSurfaceVariant;
    final service = context.watch<CommunityService>();
    final savedWorks = service.bookmarkedWorksForViewer;
    // 作品広場のほかのタブと同じ側（横画面・縦画面）だけを出す。
    final side = service.plazaOrientation;
    final filtered = side.apply(savedWorks);
    final otherSideSaved = side.other.apply(savedWorks).isNotEmpty;
    void showOtherSide() {
      if (widget.scrollController.hasClients) {
        widget.scrollController.jumpTo(0);
      }
      service.setPlazaOrientation(side.other);
    }

    final works = _order == _BookmarkOrder.saved
        ? (_ascending ? filtered.reversed.toList() : filtered)
        : sortCommunityWorks(
            filtered,
            byName: _order == _BookmarkOrder.name,
            ascending: _ascending,
          );
    final canReload =
        service.isBackendConnected && service.currentUserId != null;
    if (canReload) _checkAfterFrame();
    final error = canReload ? service.bookmarkPageError : null;
    final morePages = canReload && service.hasMoreBookmarks;
    final loading =
        canReload &&
        error == null &&
        (_refreshing ||
            service.isLoadingBookmarks ||
            _readingEvery ||
            !service.hasLoadedBookmarkPage ||
            (savedWorks.isEmpty && morePages));
    // Saved works the viewer cannot see (blocked or removed), known only
    // once every page has been read.
    final hidden = !morePages && service.bookmarkedIds.isNotEmpty;
    final title = loading
        ? l10n.homeBookmarkedLoading
        : error != null
        ? l10n.homeBookmarkedLoadFailed
        : hidden
        ? l10n.homeBookmarkedHiddenTitle
        : l10n.homeBookmarkedEmptyTitle;
    final String? body = loading
        ? null
        : error != null
        ? communityErrorText(l10n, error)
        : hidden
        ? l10n.homeBookmarkedHiddenBody
        : service.isBackendConnected && service.currentUserId == null
        ? l10n.homeBookmarkedSignInBody
        : l10n.homeBookmarkedEmptyBody;

    Future<void> reload() async {
      if (_refreshing) return;
      setState(() => _refreshing = true);
      try {
        await Future.wait([
          if (!service.hasLoadedSocial || service.socialError != null)
            service.loadSocial(),
          service.refreshViewerBookmarks().then((read) async {
            if (read && _needsEveryPage) await service.loadAllBookmarks();
          }),
        ]);
      } finally {
        if (mounted) setState(() => _refreshing = false);
      }
    }

    // A failed later page reads on from where it stopped; a failed first
    // page reads the list again.
    Future<void> retry() async {
      if (!service.hasLoadedBookmarkPage) return reload();
      if (_needsEveryPage) return _readEveryPage(service);
      await service.loadMoreBookmarks();
    }

    final pageFooter = !morePages
        ? null
        : loading || _readingEvery || service.isLoadingBookmarks
        ? CircularProgressIndicator(color: progress)
        : error != null
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  communityErrorText(l10n, error),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: textForeground),
                ),
              ),
              TextButton.icon(
                key: const Key('communityBookmarksRetryPage'),
                style: TextButton.styleFrom(foregroundColor: foreground),
                onPressed: retry,
                icon: const Icon(Icons.refresh),
                label: Text(l10n.communityRetry),
              ),
            ],
          )
        : TextButton.icon(
            key: const Key('communityBookmarksLoadNextPage'),
            style: TextButton.styleFrom(foregroundColor: foreground),
            onPressed: () => service.loadMoreBookmarks(),
            icon: const Icon(Icons.expand_more),
            // Flutter's localized 'More' label, as on the other plaza lists.
            label: Text(MaterialLocalizations.of(context).moreButtonTooltip),
          );

    final scroll = LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        controller: widget.scrollController,
        physics: canReload ? const AlwaysScrollableScrollPhysics() : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: constraints.hasBoundedWidth ? constraints.maxWidth : 0,
            minHeight: constraints.hasBoundedHeight ? constraints.maxHeight : 0,
          ),
          child: Padding(
            padding: works.isEmpty ? const EdgeInsets.all(24) : EdgeInsets.zero,
            child: Column(
              mainAxisAlignment: works.isEmpty
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                if (savedWorks.isEmpty) ...[
                  if (loading)
                    CircularProgressIndicator(color: progress)
                  else
                    // ほかの空の表示（ホームの一覧）と同じ、その一覧の物の印
                    // （読み込めないときは通信の印）。
                    EmptyStateIcon(
                      icon: error != null
                          ? Icons.cloud_off_outlined
                          : Icons.bookmark_border,
                    ),
                  const SizedBox(height: 16),
                  Semantics(
                    liveRegion: true,
                    header: true,
                    // 最後の語だけの行（「…ありま / せん」）を作らない。
                    child: emptyStateText(
                      context,
                      title,
                      keepLastPhrase: true,
                      style: localizedHeadingStyle(
                        context,
                        TextStyle(
                          color: textForeground,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  if (body != null) ...[
                    const SizedBox(height: 8),
                    emptyStateText(
                      context,
                      body,
                      keepLastPhrase: true,
                      style: TextStyle(color: bodyForeground),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      if (canReload && !loading)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: foreground,
                          ),
                          onPressed: error != null ? retry : reload,
                          icon: const Icon(Icons.refresh),
                          label: Text(
                            error != null
                                ? l10n.communityRetry
                                : l10n.communityReloadTooltip,
                          ),
                        ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: foreground,
                        ),
                        onPressed: widget.onBrowseWorks,
                        icon: const Icon(Icons.explore_outlined),
                        label: Text(l10n.communityTabNew),
                      ),
                    ],
                  ),
                ] else ...[
                  if (_refreshing)
                    LinearProgressIndicator(
                      color: progress,
                      backgroundColor: Color.alphaBlend(
                        progress.withValues(alpha: 0.15),
                        background,
                      ),
                      semanticsLabel: l10n.homeBookmarkedLoading,
                    ),
                  if (canReload)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          // A failed later page says so at the end of the
                          // list, beside its Retry.
                          if (error != null && !morePages)
                            Expanded(
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  l10n.homeBookmarkedLoadFailed,
                                  style: TextStyle(color: textForeground),
                                ),
                              ),
                            )
                          else
                            const Spacer(),
                          IconButton(
                            onPressed: _refreshing ? null : reload,
                            tooltip: error != null && !morePages
                                ? l10n.communityRetry
                                : l10n.communityReloadTooltip,
                            icon: const Icon(Icons.refresh),
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        PopupMenuButton<_BookmarkOrder>(
                          tooltip: l10n.communitySortLabel,
                          icon: const Icon(Icons.sort),
                          iconColor: paperMenuButtonInk(context),
                          onSelected: (order) => setState(() {
                            _order = order;
                            _ascending = order == _BookmarkOrder.name;
                          }),
                          itemBuilder: (_) => [
                            for (final order in _BookmarkOrder.values)
                              CheckedPopupMenuItem(
                                value: order,
                                checked: order == _order,
                                child: Text(switch (order) {
                                  _BookmarkOrder.saved =>
                                    l10n.communityAuthorTabBookmarks,
                                  _BookmarkOrder.posted =>
                                    l10n.communityAuthorSortPosted,
                                  _BookmarkOrder.name => l10n.homeSortFieldName,
                                }),
                              ),
                          ],
                        ),
                        IconButton(
                          icon: Icon(
                            _ascending
                                ? Icons.arrow_upward
                                : Icons.arrow_downward,
                          ),
                          tooltip: _ascending
                              ? l10n.homeSortDirectionAscTooltip
                              : l10n.homeSortDirectionDescTooltip,
                          onPressed: () =>
                              setState(() => _ascending = !_ascending),
                        ),
                        if (isPcLayout(context))
                          CommunityWorkViewSegment(
                            key: const Key('communityBookmarksTileSizeSegment'),
                            detail: widget.detail,
                            size: widget.viewSize,
                            onChanged: widget.onViewChanged,
                          )
                        else
                          CommunityWorkViewButton(
                            key: const Key('communityBookmarksTileSizeButton'),
                            tooltip: l10n.communityTileSize,
                            iconColor: paperMenuButtonInk(context),
                            detail: widget.detail,
                            size: widget.viewSize,
                            onChanged: widget.onViewChanged,
                          ),
                      ],
                    ),
                  ),
                  if (works.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        otherSideSaved
                            ? side.emptyLabel(l10n)
                            : l10n.communityNoWorksMessage,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  CommunityWorkGrid(
                    viewSize: widget.viewSize,
                    detail: widget.detail,
                    bottomPadding: 4,
                    works: works,
                    bookmarkedIds: service.bookmarkedIds,
                    // 縦画面の側では、押した作品から縦画面モード。
                    onTapWork: (work) => side.isPortrait
                        ? openCommunityVerticalMode(
                            context,
                            works: works,
                            start: work,
                          )
                        : openCommunityFloatingPreview(context, work),
                    onToggleBookmark: (work) => reportCommunityBookmarkToggle(
                      context,
                      service,
                      work.id,
                    ),
                  ),
                  if (pageFooter != null ||
                      (otherSideSaved && (!morePages || works.isEmpty)))
                    // Clear of the plaza's floating buttons at the end.
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: 80 + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (pageFooter != null)
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Center(child: pageFooter),
                            ),
                          if (otherSideSaved && (!morePages || works.isEmpty))
                            CommunityOtherOrientationButton(
                              current: side,
                              onPressed: showOtherSide,
                            ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return canReload
        ? RefreshIndicator(onRefresh: reload, child: scroll)
        : scroll;
  }
}
