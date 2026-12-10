import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../services/community_service.dart';
import '../../widgets/ad_banner_mock_widget.dart';
import 'community_author_works_screen.dart';
import 'community_edit_feedback.dart';
import 'community_error_text.dart';
import 'widgets/community_top_edge_refresh.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/responsive.dart';

/// Private, owner-only directory of authors the current viewer follows.
/// The public author page never offers a link to somebody else's follow list.
class CommunityFollowingListScreen extends StatefulWidget {
  const CommunityFollowingListScreen({super.key});

  @override
  State<CommunityFollowingListScreen> createState() =>
      _CommunityFollowingListScreenState();
}

class _CommunityFollowingListScreenState
    extends State<CommunityFollowingListScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, String> _recentlyUnfollowed = {};
  final Map<String, Future<void>> _pendingToggles = {};
  late final int _accountRevision;
  bool _refreshing = false;

  bool _checkQueued = false;

  @override
  void initState() {
    super.initState();
    _accountRevision = context.read<CommunityService>().accountRevision;
    _scrollController.addListener(_loadMoreIfNear);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  /// Reads the next page of the list when it is scrolled near its end (or
  /// does not fill the screen). Stops at a failed page until Retry.
  void _loadMoreIfNear() {
    if (!mounted || _refreshing) return;
    final service = context.read<CommunityService>();
    if (service.accountRevision != _accountRevision ||
        !service.hasMoreOwnFollowing ||
        service.isLoadingOwnFollowing ||
        service.ownFollowingPageError != null) {
      return;
    }
    final near = _scrollController.positions.any(
      (position) =>
          position.hasContentDimensions && position.extentAfter <= 220,
    );
    if (near) service.loadMoreOwnFollowing();
  }

  void _checkAfterFrame() {
    if (_checkQueued) return;
    _checkQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkQueued = false;
      _loadMoreIfNear();
    });
  }

  Future<void> _refresh() async {
    if (_refreshing || !mounted) return;
    final service = context.read<CommunityService>();
    if (service.accountRevision != _accountRevision) return;
    setState(() => _refreshing = true);
    try {
      // A refresh started just after an unfollow must read after the write.
      await Future.wait(_pendingToggles.values.toList());
      if (!mounted || service.accountRevision != _accountRevision) return;
      await service.refreshOwnFollowing();
    } finally {
      if (mounted) {
        setState(() {
          _recentlyUnfollowed.clear();
          _refreshing = false;
        });
      }
    }
  }

  Future<void> _toggle(String id, String name) async {
    if (_refreshing || _pendingToggles.containsKey(id)) return;
    final service = context.read<CommunityService>();
    if (service.accountRevision != _accountRevision) return;
    if (service.isFavoriteAuthor(id)) _recentlyUnfollowed[id] = name;
    final mutation = reportFailedCommunityEdit(
      context,
      service,
      service.toggleFavoriteAuthor(id),
    );
    setState(() {
      _pendingToggles[id] = mutation;
    });
    try {
      await mutation;
    } finally {
      if (mounted) {
        setState(() {
          if (service.accountRevision != _accountRevision ||
              service.isFavoriteAuthor(id)) {
            _recentlyUnfollowed.remove(id);
          }
          _pendingToggles.remove(id);
        });
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<CommunityService>();
    final isSameAccount = service.accountRevision == _accountRevision;
    final paged =
        isSameAccount &&
        service.isBackendConnected &&
        service.currentUserId != null;
    // With the server the list is read page by page, in its own order; an
    // account unfollowed here keeps its row (with Follow) until a refresh.
    final rows = <({String id, bool following})>[
      if (paged)
        for (final id in service.ownFollowingListIds)
          if (service.isFavoriteAuthor(id))
            (id: id, following: true)
          else if (_recentlyUnfollowed.containsKey(id))
            (id: id, following: false)
          else if (isSameAccount) ...[
            for (final id in service.favoriteAuthorIds)
              (id: id, following: true),
            for (final entry in _recentlyUnfollowed.entries)
              if (!service.isFavoriteAuthor(entry.key))
                (id: entry.key, following: false),
          ],
    ];
    if (paged) _checkAfterFrame();
    final error = paged ? service.ownFollowingPageError : null;
    final firstPageWaiting =
        paged && !service.hasLoadedOwnFollowingPage && error == null;
    final morePages = paged && service.hasMoreOwnFollowing;
    final l10n = AppLocalizations.of(context)!;

    // Spinner, error with Retry, or More at the end of the list; nothing at
    // the end of the whole list.
    Widget? footer() {
      if (firstPageWaiting ||
          (morePages && (service.isLoadingOwnFollowing || _refreshing))) {
        return const CircularProgressIndicator();
      }
      if (error != null) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(communityErrorText(l10n, error), textAlign: TextAlign.center),
            TextButton(
              key: const Key('communityOwnFollowingRetry'),
              onPressed: service.hasLoadedOwnFollowingPage
                  ? () => service.loadMoreOwnFollowing()
                  : _refresh,
              child: Text(l10n.communityRetry),
            ),
          ],
        );
      }
      if (morePages) {
        return TextButton.icon(
          key: const Key('communityOwnFollowingLoadNextPage'),
          onPressed: () => service.loadMoreOwnFollowing(),
          icon: const Icon(Icons.expand_more),
          label: Text(MaterialLocalizations.of(context).moreButtonTooltip),
        );
      }
      return null;
    }

    final end = footer();
    final isEmpty = rows.isEmpty && end == null;

    Widget authorRow(String id, String name, {required bool following}) {
      return ListTile(
        key: Key('communityFollowingAuthor_$id'),
        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
        title: Text(name),
        onTap: () => Navigator.of(context).push(
          adMockMaterialPageRoute<void>(
            builder: (_) =>
                CommunityAuthorWorksScreen(authorId: id, authorName: name),
          ),
        ),
        trailing: OutlinedButton(
          key: Key(
            following
                ? 'communityFollowingUnfollow_$id'
                : 'communityFollowingFollow_$id',
          ),
          onPressed: _refreshing || _pendingToggles.containsKey(id)
              ? null
              : () => _toggle(id, name),
          child: Text(
            following
                ? l10n.communityUnfollowAction
                : l10n.communityFavoriteAuthorFollow,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: ModalRoute.of(context)?.canPop == true
            ? const BackButton()
            : null,
        title: FitOrHideTitle(l10n.communityTabFavoriteAuthors),
      ),
      body: desktopCentered(
        context,
        CommunityTopEdgeRefresh(
          key: const Key('communityOwnFollowingPullRefresh'),
          controller: _scrollController,
          enabled:
              isSameAccount &&
              (service.isBackendConnected || _recentlyUnfollowed.isNotEmpty),
          onRefresh: _refresh,
          child: ListView.builder(
            key: const Key('communityOwnFollowingList'),
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: isEmpty ? 1 : rows.length + (end == null ? 0 : 1),
            itemBuilder: (context, index) {
              if (isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(child: Text(l10n.communityFollowingListEmpty)),
                );
              }
              if (index < rows.length) {
                final row = rows[index];
                return authorRow(
                  row.id,
                  row.following
                      ? service.followedAuthorName(row.id)
                      : _recentlyUnfollowed[row.id]!,
                  following: row.following,
                );
              }
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Center(child: end),
              );
            },
          ),
        ),
      ),
    );
  }
}
