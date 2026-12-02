import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/accent_text_theme.dart';
import '../../config/font_fallback.dart';
import '../../l10n/app_localizations.dart';
import '../../models/community_orientation.dart';
import '../../services/community_preview_service.dart';
import '../../services/community_service.dart';
import '../../utils/color_contrast.dart';
import '../../widgets/collection_tile_layout.dart';
import '../../widgets/empty_state_placeholder.dart';
import '../../widgets/keep_together_text.dart';
import 'community_edit_feedback.dart';
import 'community_error_text.dart';
import 'widgets/community_work_card.dart';
import 'widgets/community_list_controls.dart';
import 'widgets/community_shorts_viewer.dart';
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
    final loading = canReload && service.isSocialLoading;
    final error = canReload ? service.socialError : null;
    final needsLoad = canReload && !service.hasLoadedSocial && error == null;
    final hidden = service.bookmarkedIds.isNotEmpty;
    final title = loading
        ? l10n.homeBookmarkedLoading
        : error != null
        ? l10n.homeBookmarkedLoadFailed
        : needsLoad
        ? l10n.homeBookmarkedLoadPrompt
        : hidden
        ? l10n.homeBookmarkedHiddenTitle
        : l10n.homeBookmarkedEmptyTitle;
    final String? body = loading || needsLoad
        ? null
        : error != null
        ? communityErrorText(l10n, error)
        : hidden
        ? l10n.homeBookmarkedHiddenBody
        : service.isBackendConnected && service.currentUserId == null
        ? l10n.homeBookmarkedSignInBody
        : l10n.homeBookmarkedEmptyBody;

    Future<void> reload() async {
      if (!service.hasLoadedSocial || service.socialError != null) {
        await service.loadSocial();
      } else {
        await service.refreshViewerBookmarks();
      }
    }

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
                    child: messageText(
                      title,
                      textAlign: TextAlign.center,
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
                    messageText(
                      body,
                      textAlign: TextAlign.center,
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
                          onPressed: reload,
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
                  if (loading)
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
                          if (error != null)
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
                            onPressed: loading ? null : reload,
                            tooltip: error != null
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
                    works: works,
                    bookmarkedIds: service.bookmarkedIds,
                    // 縦画面の側では、押した作品から縦画面モード。
                    onTapWork: (work) => side.isPortrait
                        ? openCommunityVerticalMode(
                            context,
                            works: works,
                            start: work,
                          )
                        : context.read<CommunityPreviewService>().show(work),
                    onToggleBookmark: (work) => reportFailedCommunityEdit(
                      context,
                      service,
                      service.toggleBookmark(work.id),
                    ),
                  ),
                  if (otherSideSaved)
                    // Clear of the plaza's floating buttons at the end.
                    Padding(
                      padding: const EdgeInsets.only(bottom: 80),
                      child: CommunityOtherOrientationButton(
                        current: side,
                        onPressed: showOtherSide,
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
