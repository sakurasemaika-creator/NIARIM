import 'dart:math' as math;

import 'community_moderation.dart';
import '../../config/signal_colors.dart';
import '../../utils/tolerant_preferences.dart';
import '../../config/accent_text_theme.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../router.dart' show appRouter;

import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/community_plaza_labels.dart';
import '../../models/community_orientation.dart';
import '../../models/community_work.dart';
import '../../services/community_preview_service.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/api/community_api.dart' show RankingPeriod, CommunityApi;
import '../../l10n/community_ranking_layout_labels.dart';
import 'widgets/community_ranking_work_list.dart';
import '../../widgets/labeled_slider.dart';
import '../../widgets/ad_banner_mock_widget.dart';
import 'widgets/community_plaza_menu.dart';
import '../../widgets/mission_completion_dialog.dart';
import '../rewards/login_bonus_entry_dialog.dart';
import '../rewards/login_bonus_sign_in_banner.dart';
import 'community_edit_feedback.dart';
import 'community_bookmarked_tab.dart';
import 'community_author_works_screen.dart';
import '../../services/community_notice.dart';
import 'community_my_works_screen.dart';
import 'widgets/community_shorts_viewer.dart';
import 'widgets/community_floating_preview.dart';
import 'widgets/community_work_card.dart';
import 'widgets/community_list_controls.dart';
import 'widgets/community_orientation_switch.dart';
import '../../config/font_fallback.dart';
import '../../utils/color_contrast.dart';
import '../../widgets/collection_tile_layout.dart';
import '../../utils/responsive_tile_defaults.dart';
import '../../widgets/responsive.dart';
import '../../widgets/typing_dialog_inset.dart';
import '../../widgets/empty_state_placeholder.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/pc_layout.dart';

enum _RankingPeriod { allTime, yearly, monthly, weekly, daily }

// ランキングの指標はブックマーク数とおすすめ数の2つだけ。投稿日時順の
// 並び替えは置かない（新着タブが投稿日時順そのもの）。
enum _RankingSort { bookmarks, reposts }

enum _PlazaSort { newest, name, bookmarks, reposts }

enum _PostDateFilter { all, today, thisWeek, thisMonth, thisYear, custom }

enum _DurationFilterMode { all, upTo, range }

const _communityThresholdChoices = <int>[
  0,
  50,
  100,
  1000,
  5000,
  10000,
  50000,
  100000,
  500000,
  1000000,
];

/// 作品広場画面。
///
/// 設定済みのCommunity backendから一覧を取得し、未設定時はdemo dataを使う。
/// 作品カードをタップするとフローティング動画
/// プレビューウィンドウ（`CommunityFloatingPreview`）が開き、そこから
/// 「詳細へ」ボタンで作品詳細画面（別ルート、`CommunityWorkDetailScreen`）
/// へ遷移する。
/// 作品広場でタグを探す（作品の詳細・縦画面モードのタグから）。その下に
/// 作品広場が開いていれば、上に開いた画面を閉じてその作品広場でタグを探す。
/// 無いときだけ作品広場を開く。以前はいつも作品広場をもう1つ上に積んでいて、
/// 「戻る」で前の作品広場・作品の詳細に戻り、作品広場が2つ重なっていた。
void openCommunityTagSearch(String tag) {
  final plaza = _CommunityScreenState._open.lastOrNull;
  final route = plaza == null || !plaza.mounted
      ? null
      : ModalRoute.of(plaza.context);
  final navigator = route?.navigator;
  if (plaza != null && route != null && route.isActive && navigator != null) {
    plaza._showTagSearch(tag);
    navigator.popUntil((r) => r == route);
    return;
  }
  appRouter.push('/community', extra: tag);
}

class CommunityScreen extends StatefulWidget {
  final String? initialTagFilter;

  const CommunityScreen({super.key, this.initialTagFilter});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// 開いている作品広場（古い順）。タグで探すときに、下の作品広場へ戻る。
  static final List<_CommunityScreenState> _open = [];

  // A Works Plaza page kept open counts toward time missions even without
  // video playback or user gestures. Only authenticated server time counts.
  Timer? _plazaPulseTimer;
  bool _plazaInForeground = true;
  bool _plazaPulseBusy = false;
  String _plazaSession = _newPlazaSession();

  static String _newPlazaSession() {
    final random = Random.secure();
    return base64Url
        .encode(List<int>.generate(24, (_) => random.nextInt(256)))
        .replaceAll('=', '');
  }

  Future<void> _pulsePlazaTime() async {
    if (_plazaPulseBusy ||
        !mounted ||
        !_plazaInForeground ||
        !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return;
    }
    final owner = context.read<GoogleAuthService?>()?.account?.id;
    final api = context.read<CommunityService>().api;
    if (owner == null || api == null) return;
    // The pulse timer is also the retry for a login visit that failed
    // (offline at entry) and for popups that arrived while another
    // screen was on top.
    _recordCumulativeLoginVisit(owner, api);
    _showPendingPlazaCompletions(owner);
    _plazaPulseBusy = true;
    try {
      final result = await api.pulsePlazaMissions(_plazaSession);
      if (!mounted ||
          context.read<GoogleAuthService?>()?.account?.id != owner ||
          !identical(context.read<CommunityService>().api, api)) {
        return;
      }
      if (!_plazaInForeground ||
          !(ModalRoute.of(context)?.isCurrent ?? false)) {
        // The server reports each achievement once; keep it for the
        // return to the plaza instead of dropping the popup.
        if ((result['newlyAchieved'] as List?)?.isNotEmpty ?? false) {
          _pendingPlazaCompletions = (owner: owner, response: result);
        }
        return;
      }
      // 累計ログインの達成と同じ知らせ（題・本文・ボタン）で、各行は
      // その言語の期間と目標の時間。
      await showPlazaMissionCompletions(context, result);
    } catch (error) {
      debugPrint('Plaza mission timer temporarily unavailable: $error');
    } finally {
      _plazaPulseBusy = false;
    }
  }

  String? _lastLoginVisitKey;
  // A visit (or plaza achievement) whose popup could not be shown because
  // another screen was on top when the answer arrived. The server reports
  // a new day / achievement only once, so the answer is kept until the
  // plaza is current again for the same account.
  ({String owner, CommunityApi api, Map<String, dynamic> visit})?
  _pendingLoginVisit;
  ({String owner, Map<String, dynamic> response})? _pendingPlazaCompletions;
  bool _showingLoginVisit = false;

  void _showPendingPlazaCompletions(String owner) {
    final pending = _pendingPlazaCompletions;
    if (pending == null || pending.owner != owner || !mounted) return;
    _pendingPlazaCompletions = null;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted &&
          (ModalRoute.of(context)?.isCurrent ?? false) &&
          context.read<GoogleAuthService?>()?.account?.id == owner) {
        await showPlazaMissionCompletions(context, pending.response);
      } else {
        _pendingPlazaCompletions ??= pending;
      }
    });
  }

  void _showPendingLoginVisit() {
    final pending = _pendingLoginVisit;
    if (pending == null || _showingLoginVisit || !mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? false) ||
        context.read<GoogleAuthService?>()?.account?.id != pending.owner ||
        !identical(context.read<CommunityService>().api, pending.api)) {
      return;
    }
    _pendingLoginVisit = null;
    _showingLoginVisit = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!mounted ||
            !(ModalRoute.of(context)?.isCurrent ?? false) ||
            context.read<GoogleAuthService?>()?.account?.id != pending.owner) {
          _pendingLoginVisit ??= pending;
          return;
        }
        // A new day's login bonus first (claiming shows the earned
        // amount and the double-reward ad), then missions achieved by
        // this visit, so the bonus screen always precedes the mission
        // popup.
        await showLoginBonusEntryDialog(
          context,
          owner: pending.owner,
          api: pending.api,
          visit: pending.visit,
        );
        if (mounted &&
            (ModalRoute.of(context)?.isCurrent ?? false) &&
            context.read<GoogleAuthService?>()?.account?.id == pending.owner) {
          await showServerMissionCompletions(context, pending.visit);
        }
      } finally {
        _showingLoginVisit = false;
      }
    });
  }

  void _recordCumulativeLoginVisit(String? ownerId, CommunityApi? api) {
    if (ownerId == null || api == null) return;
    final today = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 9))
        .toIso8601String()
        .substring(0, 10);
    final key = '$ownerId/$today';
    if (_lastLoginVisitKey == key) {
      _showPendingLoginVisit();
      return;
    }
    _lastLoginVisitKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          context.read<GoogleAuthService?>()?.account?.id != ownerId ||
          !identical(context.read<CommunityService>().api, api)) {
        return;
      }
      try {
        final visit = await api.visitLoginBonus();
        if (!mounted) return;
        _pendingLoginVisit = (owner: ownerId, api: api, visit: visit);
        _showPendingLoginVisit();
      } catch (error) {
        // Offline at entry must not lose the day: forget the attempt so
        // the next build or pulse (online again) records the visit.
        if (_lastLoginVisitKey == key) _lastLoginVisitKey = null;
        debugPrint('Plaza cumulative visit recording unavailable: $error');
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _plazaInForeground = true;
      _plazaSession = _newPlazaSession();
      _pulsePlazaTime();
      _recordCumulativeLoginVisit(
        context.read<GoogleAuthService?>()?.account?.id,
        context.read<CommunityService>().api,
      );
      if (_tabController.index == 1) {
        _fetchRanking();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _plazaInForeground = false;
    }
  }

  static const _savedSearchesKey = 'community.savedSearches.v1';
  static const _historyKey = 'community.searchHistory.v1';
  static const _tileSizeKey = 'community.tileSize.v2';
  static const _tileWidthKey = 'community.tileMinWidth.v1';
  static const _rankingLayoutKey = 'community.rankingLayout.v1';
  final List<Map<String, dynamic>> _savedSearches = [];
  final List<Map<String, dynamic>> _searchHistory = [];
  String _searchAccount = 'guest';
  _PlazaSort _plazaSort = _PlazaSort.newest;
  bool _plazaSortAscending = false;
  bool _plazaSortChosen = false;
  bool _showDetails = false;

  bool get _ascendingRankingScore => _sortAscending;
  late final TabController _tabController;
  // 既定はデイリー（累計ではない）。
  _RankingPeriod _period = _RankingPeriod.daily;
  _RankingSort _sort = _RankingSort.bookmarks;
  bool _sortAscending = false;
  String _searchQuery = '';
  String _draftQuery = '';

  /// 入力した言葉がまだ検索されていない（結果は前の検索のまま）か。
  /// ヘッダー欄と検索タブ欄の両方から更新し、表示だけ組み立て直す。
  final _searchPending = ValueNotifier<bool>(false);

  void _syncSearchPending() {
    _searchPending.value = _draftQuery.trim() != _searchQuery;
  }

  final _searchController = TextEditingController();
  bool _tagSearchMode = false;
  _PostDateFilter _postDateFilter = _PostDateFilter.all;
  DateTimeRange? _customPostDateRange;
  bool _tagExactMatch = false;
  CollectionViewSize? _chosenTileSize;
  CollectionViewSize get _tileSize =>
      _chosenTileSize ?? defaultTileSizeFor(MediaQuery.sizeOf(context).width);
  CommunityRankingLayout _rankingLayout = CommunityRankingLayout.horizontal;
  _DurationFilterMode _durationMode = _DurationFilterMode.all;
  double _upToMinutes = 5;
  int _minimumMinutes = 0;
  int _maximumMinutes = 10;
  int _minimumViews = 0;
  int _minimumBookmarks = 0;
  final _tabScrollControllers = List.generate(5, (_) => ScrollController());

  // 左下の「↑」は、いま見ているタブの一覧を上へ戻せるときだけ出す（ホームと
  // 同じ）。以前は一番上でも、空の一覧でも出ていて、押しても何も起きず、
  // 空の広場の案内や左下のカードに重なった。
  // 上へ戻せるか（「↑」だけを組み立て直す。画面ごと組み立て直すと、一覧を
  // 一番上から送り出すたびに作品広場の全部の部品を作り直していた）。
  final _canGoUp = ValueNotifier<bool>(false);

  void _syncCanGoUp() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncCanGoUp());
      return;
    }
    final canGoUp = _tabScrollControllers[_tabController.index].positions.any(
      (p) =>
          p.hasPixels &&
          p.hasContentDimensions &&
          p.pixels > p.minScrollExtent + 0.5,
    );
    _canGoUp.value = canGoUp;
  }

  final _visiblePageCounts = List<int>.filled(5, CommunityService.pageSize);
  final _pagingTabs = List<bool>.filled(5, false);
  final _refreshingTabs = List<bool>.filled(5, false);
  final _refreshedInPullGesture = List<bool>.filled(5, false);
  final _pullBeganAtTop = List<bool>.filled(5, false);

  List<CommunityWork> _visible(List<CommunityWork> works, int tab) =>
      works.take(_visiblePageCounts[tab]).toList();

  void _resetPage(int tab) {
    _visiblePageCounts[tab] = CommunityService.pageSize;
    final controller = _tabScrollControllers[tab];
    if (controller.hasClients) controller.jumpTo(0);
  }

  RankingPeriod get _apiRankingPeriod => switch ((_sort, _period)) {
    (_RankingSort.reposts, _RankingPeriod.allTime) => RankingPeriod.reposts,
    (_RankingSort.reposts, _RankingPeriod.yearly) => RankingPeriod.repostYear,
    (_RankingSort.reposts, _RankingPeriod.monthly) => RankingPeriod.repostMonth,
    (_RankingSort.reposts, _RankingPeriod.weekly) => RankingPeriod.repostWeek,
    (_RankingSort.reposts, _RankingPeriod.daily) => RankingPeriod.repostDay,
    (_, _RankingPeriod.allTime) => RankingPeriod.bookmarks,
    (_, _RankingPeriod.yearly) => RankingPeriod.year,
    (_, _RankingPeriod.monthly) => RankingPeriod.month,
    (_, _RankingPeriod.weekly) => RankingPeriod.week,
    (_, _RankingPeriod.daily) => RankingPeriod.day,
  };

  /// 表示フィルター（投稿日・長さ・再生数・ブックマーク数）で絞っているか。
  bool get _narrowsByFilters =>
      _postDateFilter != _PostDateFilter.all ||
      _durationMode != _DurationFilterMode.all ||
      _minimumViews > 0 ||
      _minimumBookmarks > 0;

  void _refreshSearchAfterSettingChange() {
    _resetPage(3);
    final service = context.read<CommunityService>();
    if (service.isBackendConnected) {
      service.refreshSearch(
        query: _searchQuery,
        tagMode: _tagSearchMode,
        exact: _tagExactMatch,
      );
    }
  }

  void _onPageScroll(int tab) {
    // Saved works have their own server refresh and no public pagination.
    if (tab == 4 || !mounted || _pagingTabs[tab]) return;
    final controller = _tabScrollControllers[tab];
    if (!controller.hasClients || controller.position.extentAfter > 220) {
      return;
    }
    _loadNextPage(tab);
  }

  Widget _pageFooter(int tab, CommunityService service) {
    final moreFromBackend =
        service.isBackendConnected &&
        switch (tab) {
          0 => service.hasMoreLatest,
          1 => service.hasMoreRanking,
          2 => service.hasMoreFollowing,
          _ =>
            service.searchReady ? service.hasMoreSearch : service.hasMoreLatest,
        };
    final loaded = _tabWorks(tab, service).length;
    final canLoadMore = moreFromBackend || _visiblePageCounts[tab] < loaded;
    // At the end of this side (or when it shows nothing yet), point to the
    // other side when it has works, so a shorter list is never mistaken for
    // all the works there are.
    final showOther =
        (!canLoadMore || loaded == 0) &&
        _tabWorks(tab, service, side: _side.other).isNotEmpty;
    if (!canLoadMore && !showOther) return const SizedBox.shrink();
    // Room below the buttons so they scroll clear of the floating buttons
    // (「↑」 and 自分の投稿) instead of sitting between them.
    return Padding(
      padding: EdgeInsets.only(
        bottom: 80 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canLoadMore)
            Center(
              child: TextButton.icon(
                key: Key('communityLoadNextPage$tab'),
                onPressed: _pagingTabs[tab] ? null : () => _loadNextPage(tab),
                icon: const Icon(Icons.expand_more),
                // Use Flutter's localized 'More' label (no fixed language/color).
                label: Text(
                  MaterialLocalizations.of(context).moreButtonTooltip,
                ),
              ),
            ),
          if (showOther)
            CommunityOtherOrientationButton(
              current: _side,
              onPressed: () => _setSide(_side.other),
            ),
        ],
      ),
    );
  }

  /// [tab]の一覧に出る作品（並べる前の全部。[side]は既定で今の側）。
  List<CommunityWork> _tabWorks(
    int tab,
    CommunityService service, {
    CommunityOrientation? side,
  }) {
    final all = service.discoverableWorks;
    return switch (tab) {
      0 => _newArrivals(
        service.isBackendConnected ? service.latestPageWorks : all,
        side: side,
      ),
      1 => (side ?? _side).apply(_rankingWorks(all)),
      2 => _applySearch(
        service.favoriteAuthorFeed.map((item) => item.work).toList(),
        side: side,
      ),
      _ => _applySearch(
        service.isBackendConnected
            ? service.searchReady
                  ? service.searchedWorks
                  : service.latestPageWorks
            : all,
        includeQuery: true,
        side: side,
      ),
    };
  }

  void _loadNextPage(int tab) {
    if (!mounted || _pagingTabs[tab]) return;
    final service = context.read<CommunityService>();
    final loaded = _tabWorks(tab, service).length;
    final hasMore =
        service.isBackendConnected &&
        switch (tab) {
          0 => service.hasMoreLatest,
          1 => service.hasMoreRanking,
          2 => service.hasMoreFollowing,
          _ =>
            service.searchReady ? service.hasMoreSearch : service.hasMoreLatest,
        };
    if (!hasMore && _visiblePageCounts[tab] >= loaded) return;
    _pagingTabs[tab] = true;
    // What this page belongs to: if the viewer changes the search, the
    // ranking period/sort or the side while it loads, the reply is for the
    // old list and must not widen the new list's first page.
    final condition = (
      _searchQuery,
      _tagSearchMode,
      _tagExactMatch,
      _period,
      _sort,
      _sortAscending,
      _side,
    );
    Future<void>(() async {
      var loadedPage = !hasMore;
      try {
        if (hasMore) {
          loadedPage = switch (tab) {
            0 => await service.loadMoreLatest(),
            1 => await service.loadMoreRanking(
              _apiRankingPeriod,
              ascending: _ascendingRankingScore,
              sortBookmarks: _sort != _RankingSort.reposts,
            ),
            2 => await service.loadMoreFollowingFeed(),
            _ =>
              service.searchReady
                  ? await service.loadMoreSearch()
                  : await service.loadMoreLatest(),
          };
        }
        // A failed page (offline) does not widen the list either: the
        // footer stays so the viewer can try again from the same place.
        if (mounted &&
            loadedPage &&
            condition ==
                (
                  _searchQuery,
                  _tagSearchMode,
                  _tagExactMatch,
                  _period,
                  _sort,
                  _sortAscending,
                  _side,
                )) {
          setState(() => _visiblePageCounts[tab] += CommunityService.pageSize);
        }
      } finally {
        _pagingTabs[tab] = false;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _open.add(this);
    WidgetsBinding.instance.addObserver(this);
    _plazaPulseTimer = Timer.periodic(
      const Duration(minutes: 2),
      (_) => _pulsePlazaTime(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pulsePlazaTime();
    });
    _loadSavedSearches();
    _restoreDisplayFilters();
    _loadTileSize();
    _loadRankingLayout();
    _tabController = TabController(length: 5, vsync: this)
      ..addListener(_onTabChanged);
    for (var i = 0; i < _tabScrollControllers.length; i++) {
      final tab = i;
      _tabScrollControllers[i].addListener(() {
        _onPageScroll(tab);
        if (tab == _tabController.index) _syncCanGoUp();
      });
    }
    final initialTag = widget.initialTagFilter;
    if (initialTag != null && initialTag.isNotEmpty) {
      _tagSearchMode = true;
      _tagExactMatch = true;
      _searchQuery = initialTag;
      _draftQuery = initialTag;
      _searchController.text = initialTag;
      _tabController.index = 3;
    }
    // With a backend, the plaza shows the server's latest works and the
    // selected ranking; without one, the bundled dummy works.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final service = context.read<CommunityService>();
      if (!service.isBackendConnected) return;
      service.refreshFromBackend();
      _fetchRanking();
      if (_searchQuery.isNotEmpty) {
        service.refreshSearch(
          query: _searchQuery,
          tagMode: _tagSearchMode,
          exact: _tagExactMatch,
        );
      }
    });
  }

  /// 覚えていた表示フィルターで開く。起動の直後でまだ読み込んでいなければ、
  /// 読み込めた時点で（利用者がその間に変えていなければ）当てる。
  void _restoreDisplayFilters() {
    final service = context.read<CommunityService>();
    _applyDisplayFilters(service.displayFilters);
    service.contentFiltersReady.then((_) {
      if (!mounted || _displayFiltersChanged) return;
      setState(() => _applyDisplayFilters(service.displayFilters));
    });
  }

  Future<void> _loadTileSize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.readString(_tileSizeKey);
      final legacy = prefs.readDouble(_tileWidthKey);
      final size =
          CollectionViewSize.values
              .where((size) => size.name == saved)
              .firstOrNull ??
          (legacy == null
              ? null
              : legacy > 145 && legacy < 205
              ? CollectionViewSize.medium
              : legacy <= 145
              ? CollectionViewSize.small
              : CollectionViewSize.large);
      if (mounted) setState(() => _chosenTileSize = size);
    } catch (error) {
      debugPrint('Community tile width could not be restored: $error');
    }
  }

  /// いま出している側（横画面・縦画面）。どのタブも同じ側を出す。
  CommunityOrientation get _side =>
      context.read<CommunityService>().plazaOrientation;

  /// 側を切り替える（所有者の判断、2026-12-01「横画面のみと縦画面のみを
  /// 完全に分けちゃう」）。どのタブも一覧の先頭から見せる。
  void _setSide(CommunityOrientation side) {
    if (side == _side) return;
    setState(() {
      for (var tab = 0; tab < _visiblePageCounts.length; tab++) {
        _resetPage(tab);
      }
    });
    unawaited(context.read<CommunityService>().setPlazaOrientation(side));
  }

  Widget _tileSizeButton(AppLocalizations l10n, {bool ranking = false}) =>
      CommunityWorkViewButton(
        key: Key(
          ranking
              ? 'communityRankingTileSizeButton'
              : 'communityTileSizeButton',
        ),
        tooltip: l10n.communityTileSize,
        // 見出しの行は用紙の上。
        iconColor: paperMenuButtonInk(context),
        detail: !ranking && _showDetails,
        allowDetail: !ranking,
        size: _tileSize,
        onChanged: (view) => _setWorkView(view, ranking: ranking),
      );

  /// PCでは表示切替を常設のセグメントで出す（詳細・大・中・小）。
  Widget _tileSizeSegment(AppLocalizations l10n, {bool ranking = false}) =>
      CommunityWorkViewSegment(
        key: Key(
          ranking
              ? 'communityRankingTileSizeSegment'
              : 'communityTileSizeSegment',
        ),
        detail: !ranking && _showDetails,
        allowDetail: !ranking,
        size: _tileSize,
        onChanged: (view) => _setWorkView(view, ranking: ranking),
      );

  /// 作品の並べ方（詳細・タイルの大きさ）を変える。新着・フォロー中・検索・
  /// ブックマークのタブで同じ並べ方を使い、大きさは覚える。
  Future<void> _setWorkView(
    CommunityWorkView view, {
    bool ranking = false,
  }) async {
    final size = view.tileSize;
    setState(() {
      if (!ranking) _showDetails = view == CommunityWorkView.detail;
      if (size != null) _chosenTileSize = size;
    });
    if (size != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tileSizeKey, size.name);
    }
  }

  Future<void> _loadRankingLayout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.readString(_rankingLayoutKey);
      if (!mounted || saved == null) return;
      final layouts = CommunityRankingLayout.values.where(
        (item) => item.name == saved,
      );
      if (layouts.isNotEmpty) {
        setState(() => _rankingLayout = layouts.first);
      }
    } catch (error) {
      debugPrint('Ranking layout could not be restored: $error');
    }
  }

  Future<void> _setRankingLayout(CommunityRankingLayout value) async {
    setState(() => _rankingLayout = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_rankingLayoutKey, value.name);
    } catch (error) {
      debugPrint('Ranking layout could not be saved: $error');
    }
  }

  // History and saved criteria are device-local, scoped to an account.
  void _useSearchAccount(String account) {
    if (_searchAccount == account) return;
    setState(() {
      _searchAccount = account;
      _savedSearches.clear();
      _searchHistory.clear();
    });
    _loadSavedSearches();
  }

  /// A stored history/saved entry with only the fields the plaza reads,
  /// each of the type it expects. Entries written by an older build (or
  /// damaged in storage) with, say, a number where the name belongs used
  /// to crash the list on its `as String?` casts; unreadable fields fall
  /// back to "not specified" and an entry with no query at all is dropped.
  static Map<String, dynamic>? _sanitizeSearchEntry(Map<dynamic, dynamic> raw) {
    String text(String key) => raw[key] is String ? raw[key] as String : '';
    // The search field takes at most 200 characters; a longer stored query
    // (damaged or from an older build) is cut to what the field can hold
    // instead of being sent whole.
    final rawQuery = text('query');
    final query = rawQuery.characters.length > 200
        ? rawQuery.characters.take(200).toString()
        : rawQuery;
    // A saved entry may hold filters only (empty query); drop just the
    // entries with neither a query nor a name to show.
    if (query.trim().isEmpty && text('name').trim().isEmpty) return null;
    num? number(String key) => raw[key] is num ? raw[key] as num : null;
    return {
      'name': text('name').isEmpty ? query : text('name'),
      'query': query,
      'tagMode': raw['tagMode'] == true,
      'exactTag': raw['exactTag'] == true,
      if (raw['orientation'] is String) 'orientation': raw['orientation'],
      if (raw['videoType'] is num) 'videoType': raw['videoType'],
      for (final key in const [
        'dateFilter',
        'durationMode',
        'upToMinutes',
        'minimumMinutes',
        'maximumMinutes',
        'minimumViews',
        'minimumBookmarks',
      ])
        if (number(key) != null) key: number(key),
      if (raw['dateStart'] is String) 'dateStart': raw['dateStart'],
      if (raw['dateEnd'] is String) 'dateEnd': raw['dateEnd'],
    };
  }

  Future<void> _loadSavedSearches() async {
    final account = _searchAccount;
    try {
      final prefs = await SharedPreferences.getInstance();
      List<Map<String, dynamic>> read(String key) {
        // One unreadable list (broken JSON, a value of the wrong type)
        // must not take the other list down with it.
        try {
          final raw =
              prefs.readString('$key.$account') ??
              (account == 'guest' && key == _savedSearchesKey
                  ? prefs.readString(key)
                  : null);
          if (raw == null) return [];
          final decoded = jsonDecode(raw);
          if (decoded is! List) return [];
          return decoded
              .whereType<Map>()
              .map(_sanitizeSearchEntry)
              .whereType<Map<String, dynamic>>()
              .take(10)
              .toList();
        } catch (error) {
          debugPrint('Community search data could not be read: $error');
          return [];
        }
      }

      final saved = read(_savedSearchesKey);
      final history = read(_historyKey);
      if (!mounted || account != _searchAccount) return;
      setState(() {
        _savedSearches
          ..clear()
          ..addAll(saved);
        _searchHistory
          ..clear()
          ..addAll(history);
      });
    } catch (error) {
      debugPrint('Community search data could not be loaded: $error');
    }
  }

  // The account and the payload are taken before the first await: if the
  // account switches while preferences load, the list that was current
  // must still land under its own account, never the next one's.
  Future<void> _persistSavedSearches() async {
    final key = '$_savedSearchesKey.$_searchAccount';
    final payload = jsonEncode(_savedSearches);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, payload);
  }

  Future<void> _persistSearchHistory() async {
    final key = '$_historyKey.$_searchAccount';
    final payload = jsonEncode(_searchHistory);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, payload);
  }

  Future<void> _runSearch() async {
    final query = _searchController.text.trim();
    final account = _searchAccount;
    // The history entry is the search as run: taking the snapshot after
    // the refresh would record whatever the field holds by then (the
    // viewer may already be typing the next query).
    final snapshot = query.isEmpty
        ? null
        : _currentSearchSnapshot(query, query: query);
    setState(() {
      _searchQuery = query;
      _draftQuery = query;
      _resetPage(3);
    });
    _syncSearchPending();
    final service = context.read<CommunityService>();
    if (service.isBackendConnected) {
      await service.refreshSearch(
        query: query,
        tagMode: _tagSearchMode,
        exact: _tagExactMatch,
      );
    }
    // Leaving the plaza (or switching account) during the refresh must
    // not setState on a dead screen or file this account's history
    // under the next account.
    if (snapshot == null || !mounted || account != _searchAccount) return;
    setState(() {
      // A repeated identical query is moved to the top.
      _searchHistory.removeWhere(
        (x) =>
            x['query'] == snapshot['query'] &&
            x['tagMode'] == snapshot['tagMode'] &&
            x['exactTag'] == snapshot['exactTag'],
      );
      _searchHistory.insert(0, snapshot);
      if (_searchHistory.length > 10) {
        _searchHistory.removeRange(10, _searchHistory.length);
      }
    });
    await _persistSearchHistory();
  }

  Future<void> _saveSearchFromHistory(Map<String, dynamic> item) async {
    final l10n = AppLocalizations.of(context)!;
    if (_savedSearches.length >= 10) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.communitySavedSearchLimit)));
      return;
    }
    final snapshot = Map<String, dynamic>.from(item);
    snapshot['name'] = snapshot['query'] as String? ?? '';
    // Rapid taps on the save icon used to fill the saved list with copies
    // of the same search. The same criteria are saved only once.
    bool sameCriteria(Map<String, dynamic> a, Map<String, dynamic> b) {
      final keys = {...a.keys, ...b.keys}..remove('name');
      return keys.every((key) => a[key] == b[key]);
    }

    if (_savedSearches.any((saved) => sameCriteria(saved, snapshot))) return;
    setState(() => _savedSearches.add(snapshot));
    await _persistSavedSearches();
  }

  Future<void> _confirmDeleteSavedSearch(int index) async {
    if (index < 0 || index >= _savedSearches.length) return;
    final entry = _savedSearches[index];
    final l10n = AppLocalizations.of(context)!;
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.communityDeleteSavedSearchConfirm),
        content: Text(entry['name'] as String? ?? ''),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: warningFilledButtonStyle(dialogContext),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    // Delete the entry the dialog showed: the list may have moved (or
    // been cleared by an account switch) while it was open.
    if (yes == true && mounted) {
      final at = _savedSearches.indexOf(entry);
      if (at != -1) await _deleteSavedSearch(at);
    }
  }

  /// 表示フィルターの今の値（保存した検索条件と、覚えておく表示フィルターに
  /// 同じ形で書く）。
  Map<String, Object?> _displayFilterSnapshot() => {
    'dateFilter': _postDateFilter.index,
    'dateStart': _customPostDateRange?.start.toIso8601String(),
    'dateEnd': _customPostDateRange?.end.toIso8601String(),
    'durationMode': _durationMode.index,
    'upToMinutes': _upToMinutes,
    'minimumMinutes': _minimumMinutes,
    'maximumMinutes': _maximumMinutes,
    'minimumViews': _minimumViews,
    'minimumBookmarks': _minimumBookmarks,
  };

  Map<String, dynamic> _currentSearchSnapshot(String name, {String? query}) => {
    'name': name,
    'query': query ?? _searchController.text.trim(),
    'tagMode': _tagSearchMode,
    'exactTag': _tagExactMatch,
    'orientation': _side.name,
    ..._displayFilterSnapshot(),
  };

  /// [_displayFilterSnapshot]の形の値を表示フィルターへ戻す（無い項目・
  /// 読めない値は「指定なし」）。setStateは呼び出し側で。
  void _applyDisplayFilters(Map<String, Object?> saved) {
    int choice(String key, int max) {
      final value = saved[key];
      return (value is num ? value.toInt() : 0).clamp(0, max).toInt();
    }

    final startText = saved['dateStart'];
    final endText = saved['dateEnd'];
    final start = startText is String ? DateTime.tryParse(startText) : null;
    final end = endText is String ? DateTime.tryParse(endText) : null;
    _postDateFilter = _PostDateFilter
        .values[choice('dateFilter', _PostDateFilter.values.length - 1)];
    _customPostDateRange = start == null || end == null || end.isBefore(start)
        ? null
        : DateTimeRange(start: start, end: end);
    _durationMode = _DurationFilterMode
        .values[choice('durationMode', _DurationFilterMode.values.length - 1)];
    final upTo = saved['upToMinutes'];
    _upToMinutes = (upTo is num ? upTo.toDouble() : 5).clamp(1, 60).toDouble();
    _minimumMinutes = choice('minimumMinutes', 9999);
    _maximumMinutes = saved.containsKey('maximumMinutes')
        ? choice('maximumMinutes', 9999)
        : 10;
    _minimumViews = choice('minimumViews', 999999999);
    _minimumBookmarks = choice('minimumBookmarks', 999999999);
    if (!_communityThresholdChoices.contains(_minimumViews)) {
      _minimumViews = 0;
    }
    if (!_communityThresholdChoices.contains(_minimumBookmarks)) {
      _minimumBookmarks = 0;
    }
  }

  /// 利用者が表示フィルターを変えたか（覚えていた絞り込みが読み込み後に
  /// 届いても、変えた後なら上書きしない）。
  bool _displayFiltersChanged = false;

  /// 今の表示フィルターを覚える（作品広場を出て戻っても・起動し直しても
  /// 同じ絞り込みで開く）。何も絞り込んでいなければ覚えを消す。
  void _rememberDisplayFilters() {
    _displayFiltersChanged = true;
    unawaited(
      context.read<CommunityService>().setDisplayFilters(
        _narrowsByFilters ? _displayFilterSnapshot() : const {},
      ),
    );
  }

  /// 表示フィルターをすべて外す（横画面・縦画面の側はそのまま）。
  void _clearFilters() {
    setState(() {
      _applyDisplayFilters(const {});
      for (var tab = 0; tab < _visiblePageCounts.length; tab++) {
        _visiblePageCounts[tab] = CommunityService.pageSize;
      }
    });
    _rememberDisplayFilters();
  }

  void _restoreSavedSearch(Map<String, dynamic> saved) {
    setState(() {
      _draftQuery = saved['query'] as String? ?? '';
      _searchController.text = _draftQuery;
      // 欄の語で一覧も探す（以前は欄に入れるだけで、一覧は前に探した語の
      // まま絞られていた）。
      _searchQuery = _draftQuery.trim();
      _tagSearchMode = saved['tagMode'] == true;
      _tagExactMatch = saved['exactTag'] == true;
      _applyDisplayFilters(saved);
    });
    final side =
        CommunityOrientationX.fromName(saved['orientation']) ??
        CommunityOrientationX.fromLegacyVideoType(saved['videoType']);
    if (side != null) _setSide(side);
    _rememberDisplayFilters();
    _tabController.animateTo(3);
    _resetPage(3);
    final service = context.read<CommunityService>();
    if (service.isBackendConnected) {
      service.refreshSearch(
        query: _searchQuery,
        tagMode: _tagSearchMode,
        exact: _tagExactMatch,
      );
    }
    _scrollCurrentTabToTop();
  }

  Future<void> _saveCurrentSearch() async {
    final l10n = AppLocalizations.of(context)!;
    if (_savedSearches.length >= 10) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.communitySavedSearchLimit)));
      return;
    }
    final account = _searchAccount;
    final controller = TextEditingController(text: _searchController.text);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: typingDialogInsetPadding(dialogContext),
        title: Text(l10n.communitySaveSearch),
        content: TextField(
          key: const Key('communitySavedSearchName'),
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: InputDecoration(labelText: l10n.communitySavedSearchName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.commonCancel),
          ),
          // 空の名前では保存できない（押しても無言で閉じるだけだった）。
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => FilledButton(
              onPressed: controller.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, controller.text.trim()),
              child: Text(l10n.commonSave),
            ),
          ),
        ],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();
    // An account switch while naming clears the list; the criteria typed
    // under the old account must not be saved into the new one. The
    // 10-entry limit is checked again for the same reason.
    if (!mounted ||
        name == null ||
        name.isEmpty ||
        account != _searchAccount ||
        _savedSearches.length >= 10) {
      return;
    }
    setState(() => _savedSearches.add(_currentSearchSnapshot(name)));
    await _persistSavedSearches();
  }

  Future<void> _deleteSavedSearch(int index) async {
    if (index < 0 || index >= _savedSearches.length) return;
    setState(() => _savedSearches.removeAt(index));
    await _persistSavedSearches();
  }

  Future<void> _confirmDeleteHistory(int index) async {
    if (index < 0 || index >= _searchHistory.length) return;
    final entry = _searchHistory[index];
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(CommunityPlazaLabels.of(dialogContext).deleteHistory),
        content: Text(entry['query'] as String? ?? ''),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppLocalizations.of(dialogContext)!.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppLocalizations.of(dialogContext)!.commonDelete),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    final at = _searchHistory.indexOf(entry);
    if (at == -1) return;
    setState(() => _searchHistory.removeAt(at));
    await _persistSearchHistory();
  }

  /// The following tab shows the followed authors' works and reposts as
  /// the server has them now.
  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    _syncCanGoUp();
    final service = context.read<CommunityService>();
    service.clearTemporaryUnmutes();
    if (_tabController.index == 1 && service.isBackendConnected) {
      _fetchRanking();
    }
    if (_tabController.index == 2 && service.isBackendConnected) {
      service.refreshFollowingFeed();
    }
    if (_tabController.index == 4 &&
        service.isBackendConnected &&
        service.currentUserId != null &&
        !service.hasLoadedSocial &&
        service.socialError == null &&
        !service.isSocialLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tabController.index == 4) service.loadSocial();
      });
    }
  }

  /// Brings the selected ranking into the service's store; the ranking tab
  /// then ranks and filters it like every other work.
  Future<void> _fetchRanking() async {
    final service = context.read<CommunityService>();
    if (!service.isBackendConnected) return;
    final period = _apiRankingPeriod;
    final order = _sort;
    await service.fetchRanking(
      period,
      ascending: _ascendingRankingScore,
      sortBookmarks: order != _RankingSort.reposts,
    );
  }

  /// Refresh the selected tab only; other tab requests, scroll positions and
  /// displayed page counts remain untouched.
  /// 作品広場を読み直す。空の表示はどのタブでも新着の読み込みを見るので、
  /// 新着を取り直してから、いま見ているタブも取り直す。
  Future<void> _retryPlaza() async {
    await _refreshTab(0);
    final tab = _tabController.index;
    if (mounted && tab != 0) await _refreshTab(tab);
  }

  Future<void> _refreshTab(int tab) async {
    if (!mounted || _refreshingTabs[tab]) return;
    final service = context.read<CommunityService>();
    if (!service.isBackendConnected) return;
    _refreshingTabs[tab] = true;
    try {
      switch (tab) {
        case 0:
          await service.refreshFromBackend();
        case 1:
          await _fetchRanking();
        case 2:
          await service.refreshFollowingFeed();
        case 3:
          if (service.searchReady) {
            await service.refreshSearch(
              query: _searchQuery,
              tagMode: _tagSearchMode,
              exact: _tagExactMatch,
            );
          } else {
            await service.refreshFromBackend();
          }
      }
      if (mounted) {
        setState(() => _resetPage(tab));
      }
    } finally {
      _refreshingTabs[tab] = false;
    }
  }

  /// The indicator only activates at the scrollable content's top edge.
  /// Empty/short lists remain pullable, without full-screen navigation.
  Widget _pullToRefresh(CommunityService service, int tab, Widget child) {
    if (!service.isBackendConnected) return child;
    return RefreshIndicator(
      key: const Key('communityPullToRefresh'),
      triggerMode: RefreshIndicatorTriggerMode.onEdge,
      notificationPredicate: (notification) =>
          notification.depth == 0 &&
          notification.metrics.axis == Axis.vertical &&
          notification.metrics.extentBefore == 0 &&
          _pullBeganAtTop[tab] &&
          !_refreshedInPullGesture[tab],
      onRefresh: () {
        if (!_pullBeganAtTop[tab] || _refreshedInPullGesture[tab]) {
          return Future<void>.value();
        }
        _refreshedInPullGesture[tab] = true;
        _pullBeganAtTop[tab] = false;
        return _refreshTab(tab);
      },
      // Check the scroll position at the very start of the touch. A swipe
      // originating below the top must never turn into refresh, even if
      // an ensuing jumpTo(0) emits scroll notifications.
      child: Listener(
        onPointerDown: (_) {
          final controller = _tabScrollControllers[tab];
          _pullBeganAtTop[tab] =
              !controller.hasClients ||
              controller.position.pixels <=
                  controller.position.minScrollExtent + 0.5;
          _refreshedInPullGesture[tab] = false;
        },
        onPointerCancel: (_) => _pullBeganAtTop[tab] = false,
        child: child,
      ),
    );
  }

  /// Content that fills the refresh viewport even when the list is short.
  Widget _scrollableContent(Widget child, {required int tab}) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      controller: _tabScrollControllers[tab],
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: constraints.maxWidth,
          minHeight: constraints.maxHeight,
        ),
        child: child,
      ),
    ),
  );

  @override
  void didUpdateWidget(covariant CommunityScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newTag = widget.initialTagFilter;
    if (newTag != null &&
        newTag.isNotEmpty &&
        newTag != oldWidget.initialTagFilter) {
      _showTagSearch(newTag);
    }
  }

  /// 検索のタブで[tag]のタグを（完全に一致する物を）探す。
  void _showTagSearch(String tag) {
    setState(() {
      _tagSearchMode = true;
      _tagExactMatch = true;
      _searchQuery = tag;
      _draftQuery = tag;
      _searchController.text = tag;
      _tabController.index = 3;
      _resetPage(3);
    });
    final service = context.read<CommunityService>();
    if (service.isBackendConnected) {
      service.refreshSearch(query: tag, tagMode: true, exact: true);
    }
  }

  @override
  void dispose() {
    _open.remove(this);
    _plazaPulseTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    _searchController.dispose();
    _searchPending.dispose();
    for (final controller in _tabScrollControllers) {
      controller.dispose();
    }
    _canGoUp.dispose();
    super.dispose();
  }

  bool _matchesPostDate(DateTime postedAt) {
    final today = DateTime.now();
    final startToday = DateTime(today.year, today.month, today.day);
    final start = switch (_postDateFilter) {
      _PostDateFilter.all => null,
      _PostDateFilter.today => startToday,
      _PostDateFilter.thisWeek => startToday.subtract(
        Duration(days: startToday.weekday - DateTime.monday),
      ),
      _PostDateFilter.thisMonth => DateTime(today.year, today.month),
      _PostDateFilter.thisYear => DateTime(today.year),
      _PostDateFilter.custom => _customPostDateRange?.start,
    };
    if (start == null) return true;
    final end = _postDateFilter == _PostDateFilter.custom
        ? _customPostDateRange?.end.add(const Duration(days: 1))
        : null;
    return !postedAt.isBefore(start) && (end == null || postedAt.isBefore(end));
  }

  List<CommunityWork> _applySearch(
    List<CommunityWork> works, {
    bool includeQuery = false,
    CommunityOrientation? side,
  }) {
    final typeFiltered = (side ?? _side)
        .apply(works)
        .where((work) => _matchesPostDate(work.postedAt))
        .where((work) => work.bookmarkCount >= _minimumBookmarks)
        .where(
          (work) => switch (_durationMode) {
            _DurationFilterMode.all => true,
            _DurationFilterMode.upTo =>
              work.durationSeconds <= (_upToMinutes * 60).round(),
            _DurationFilterMode.range =>
              work.durationSeconds >= _minimumMinutes * 60 &&
                  work.durationSeconds <= _maximumMinutes * 60,
          },
        )
        .toList();
    final query = _searchQuery.trim().toLowerCase();
    if (!includeQuery || query.isEmpty) return typeFiltered;
    // Positive terms must all match; -term excludes; quoted phrases supported.
    final terms = RegExp(
      r'-?"[^"]+"|-?\S+',
    ).allMatches(query).map((m) => m.group(0)!).toList();
    bool matches(CommunityWork work, String raw) {
      final term = raw.replaceAll('"', '').replaceFirst(RegExp(r'^[#＃]+'), '');
      if (term.isEmpty) return false;
      final matchesTag = work.tags.any((tag) {
        final tagName = tag
            .trim()
            .toLowerCase()
            .replaceFirst(RegExp(r'^[#＃\s]+'), '')
            .trim();
        return _tagExactMatch ? tagName == term : tagName.contains(term);
      });
      if (_tagSearchMode) return matchesTag;
      final title = work.title.toLowerCase();
      final author = work.authorName.toLowerCase();
      return matchesTag ||
          (_tagExactMatch
              ? title == term || author == term
              : title.contains(term) || author.contains(term));
    }

    return typeFiltered.where((work) {
      return terms.every((token) {
        final negative = token.startsWith('-') && token.length > 1;
        final word = negative ? token.substring(1) : token;
        final found = matches(work, word);
        return negative ? !found : found;
      });
    }).toList();
  }

  List<CommunityWork> _sortPlazaWorks(List<CommunityWork> works) {
    if (_plazaSort != _PlazaSort.bookmarks &&
        _plazaSort != _PlazaSort.reposts) {
      return sortCommunityWorks(
        works,
        byName: _plazaSort == _PlazaSort.name,
        ascending: _plazaSortAscending,
      );
    }
    return [...works]..sort((a, b) {
      final direction = _plazaSortAscending ? 1 : -1;
      final order = _plazaSort == _PlazaSort.reposts
          ? a.repostCount.compareTo(b.repostCount)
          : a.bookmarkCount.compareTo(b.bookmarkCount);
      return order == 0 ? a.id.compareTo(b.id) : direction * order;
    });
  }

  List<CommunityWork> _newArrivals(
    List<CommunityWork> works, {
    CommunityOrientation? side,
  }) => _sortPlazaWorks(_applySearch(works, side: side));

  Duration? _periodWindow(_RankingPeriod period) => switch (period) {
    _RankingPeriod.allTime => null,
    _RankingPeriod.yearly => const Duration(days: 365),
    _RankingPeriod.monthly => const Duration(days: 30),
    _RankingPeriod.weekly => const Duration(days: 7),
    _RankingPeriod.daily => const Duration(days: 1),
  };

  List<CommunityWork> _rankingWorks(List<CommunityWork> allWorks) {
    final service = context.read<CommunityService>();
    if (service.isBackendConnected) {
      // The server's ranking for the period, in its order, as the viewer's
      // filters allow. Both all-time and period ranking use the NIARIM
      // bookmark counts returned by the backend, never local view estimates.
      // The server pages the *global* Top 50 in the requested order.
      // Re-sorting just the first 25 locally would misrepresent the ranking.
      return [...service.rankedWorks];
    }
    // Ranking is not subject to the search tab or local filter criteria.
    final filtered = allWorks.toList();
    final window = _periodWindow(_period);
    final now = DateTime.now();
    double scoreOf(CommunityWork w) {
      final metric = _sort == _RankingSort.reposts
          ? w.repostCount
          : w.bookmarkCount;
      if (window == null) return metric.toDouble();
      final age = now.difference(w.postedAt);
      final windowSeconds = window.inSeconds.toDouble();
      final ageSeconds = age.inSeconds.toDouble().clamp(
        windowSeconds,
        double.infinity,
      );
      final weight = windowSeconds / ageSeconds;
      return metric * weight;
    }

    final direction = _ascendingRankingScore ? 1 : -1;
    filtered.sort((a, b) => direction * scoreOf(a).compareTo(scoreOf(b)));
    return filtered.take(50).toList();
  }

  void _openFloatingPreview(CommunityWork work) {
    openCommunityFloatingPreview(context, work);
  }

  /// ランキングの作品を押したとき。縦画面の側では、押した作品から[shown]
  /// （ランキングの順）の縦画面モードで開く。
  Future<void> _openRankingPreview(
    CommunityWork work,
    List<CommunityWork> shown,
  ) async {
    if (work.isUnavailable || !work.isNiarimPublished) return;
    final service = context.read<CommunityService>();
    // A work by an author the viewer blocked keeps its place in the ranking.
    // Shown for now, it opens read only in the detail screen (the video, the
    // description and the comments; no bookmark, repost, follow or tags),
    // not in the vertical mode or the floating player, which carry those
    // actions. Still a stand-in, it asks first.
    if (service.isAuthorBlocked(work.authorId)) {
      if (service.opensBlockedAuthorWorkReadOnly(work.id)) {
        context.push('/community/work/${work.id}');
      } else {
        showBlockedCommunityWorkChoices(context, work);
      }
      return;
    }
    // Fail closed when the privacy check cannot be completed.
    if (service.isBackendConnected) {
      final checked = await service.validateRankingWorkForOpen(work.id);
      if (!mounted) return;
      if (!checked) {
        if (service.isAuthorBlocked(work.authorId)) {
          // Blocked on another device: the place stays, now as a stand-in
          // with its choices.
          showBlockedCommunityWorkChoices(context, work);
          return;
        }
        // An old row may have been withdrawn; load compact, current ranks.
        _fetchRanking();
        return;
      }
      final current = service.rankedWorks;
      if (!current.any(
        (w) => w.id == work.id && !w.isUnavailable && w.isNiarimPublished,
      )) {
        return;
      }
    }
    if (!mounted) return;
    if (_side.isPortrait) {
      openCommunityVerticalMode(context, works: shown, start: work);
    } else {
      _openFloatingPreview(work);
    }
  }

  void _openAuthorWorks(CommunityWork work) {
    context.read<CommunityService>().clearTemporaryUnmutes();
    Navigator.of(context).push(
      adMockMaterialPageRoute(
        builder: (_) => CommunityAuthorWorksScreen(
          authorId: work.authorId,
          authorName: work.authorName,
        ),
      ),
    );
  }

  Future<void> _showContentFilters(
    CommunityService service, {
    bool muteOnly = false,
  }) async {
    await service.contentFiltersReady;
    if (!mounted) return;
    final result = await showDialog<_ContentFilterInput>(
      context: context,
      builder: (_) => _ContentFilterDialog(
        muteOnly: muteOnly,
        initialWords: service.mutedWords.toList(),
        initialTags: service.mutedTags.toList(),
        initialHideAi: service.hideGenerativeAiImageVideo,
        initialDateFilter: _postDateFilter,
        initialDateRange: _customPostDateRange,
        initialExactTag: _tagExactMatch,
        initialDurationMode: _durationMode,
        initialUpToMinutes: _upToMinutes,
        initialMinimumMinutes: _minimumMinutes,
        initialMaximumMinutes: _maximumMinutes,
        initialMinimumViews: _minimumViews,
        initialMinimumBookmarks: _minimumBookmarks,
      ),
    );
    if (result == null) return;
    if (muteOnly) {
      await service.setMutedWords(result.words);
      await service.setMutedTags(result.tags);
      await service.setHideGenerativeAiImageVideo(result.hideAi);
      return;
    }
    await service.setHideGenerativeAiImageVideo(result.hideAi);
    if (mounted) {
      setState(() {
        _postDateFilter = result.dateFilter;
        _customPostDateRange = result.dateRange;
        _durationMode = result.durationMode;
        _upToMinutes = result.upToMinutes;
        // 最小と最大を逆に入れたら入れ替える（以前はそのまま保存され、どの
        // 作品も出なくなった）。
        _minimumMinutes = math.min(
          result.minimumMinutes,
          result.maximumMinutes,
        );
        _maximumMinutes = math.max(
          result.minimumMinutes,
          result.maximumMinutes,
        );
        _minimumViews = result.minimumViews;
        _minimumBookmarks = result.minimumBookmarks;
      });
      _rememberDisplayFilters();
    }
  }

  void _scrollCurrentTabToTop() {
    final controller = _tabScrollControllers[_tabController.index];
    if (!controller.hasClients) return;
    controller.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _openMyWorks({bool startPosting = false}) {
    context.read<CommunityService>().clearTemporaryUnmutes();
    Navigator.of(context).push(
      adMockMaterialPageRoute<void>(
        builder: (_) => CommunityMyWorksScreen(startPosting: startPosting),
      ),
    );
  }

  /// 一覧で作品を押したとき。縦画面の側では、押した作品から縦画面モードで
  /// 開き、上下に送ると[shown]（その一覧に出ている順）の前後の作品へ移る。
  /// 横画面の側は浮かぶプレビュー。
  void _openWork(CommunityWork work, List<CommunityWork> shown) {
    if (_side.isPortrait) {
      openCommunityVerticalMode(context, works: shown, start: work);
    } else {
      _openFloatingPreview(work);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final communityService = context.watch<CommunityService>();
    _recordCumulativeLoginVisit(
      context.watch<GoogleAuthService?>()?.account?.id,
      communityService.api,
    );
    final currentAccount = communityService.currentUserId ?? 'guest';
    if (_searchAccount != currentAccount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _useSearchAccount(currentAccount);
      });
    }
    final allWorks = communityService.discoverableWorks;
    final bookmarkedIds = communityService.bookmarkedIds;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final screenSize = MediaQuery.sizeOf(context);
    final width = screenSize.width;
    // 横向きで高さが足りない画面では、ヘッダーが画面の半分近くを
    // 占めていたので、帯を薄くし見本の注記は題の下に出さない
    // （作品カード側の注記は残る）。
    final shortLandscape =
        screenSize.width > screenSize.height && screenSize.height < 500;
    final pc = isPcLayout(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final horizontalInsets = MediaQuery.paddingOf(context).horizontal;
    final barBackground = opaqueOver(
      theme.appBarTheme.backgroundColor ?? scheme.surface,
      opaqueOver(theme.scaffoldBackgroundColor, Colors.black),
    );
    final foreground = theme.appBarTheme.foregroundColor ?? scheme.onSurface;
    final selected =
        theme.tabBarTheme.labelColor ?? AccentTextTheme.of(context);
    final unselected =
        theme.tabBarTheme.unselectedLabelColor ?? scheme.onSurfaceVariant;
    final titleStyle =
        (theme.appBarTheme.titleTextStyle ?? theme.textTheme.titleLarge!)
            .copyWith(color: foreground, inherit: false);
    final labelStyle =
        theme.tabBarTheme.labelStyle ?? theme.textTheme.titleSmall!;
    Size measure(
      String text,
      TextStyle style, {
      double maxWidth = double.infinity,
    }) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        locale: Localizations.localeOf(context),
      )..layout(maxWidth: maxWidth);
      final size = painter.size;
      painter.dispose();
      return size;
    }

    // The title can use the full band below the actions when the translated
    // name or the selected text scale makes the inline slot too narrow.
    const titleGap = 12.0;
    final leadingWidth = width < 280 ? 48.0 : 56.0;
    const actionWidth = 48.0;
    // Leave space for the bookmarks tab's extra action so switching tabs
    // never changes the position of the page title.
    const actionCount = 4;
    final inlineWidth =
        (width -
                horizontalInsets -
                leadingWidth -
                actionWidth * actionCount -
                titleGap * 2)
            .clamp(1.0, double.infinity);
    final titleBelowActions =
        measure(l10n.communityScreenTitle, titleStyle).width > inlineWidth;
    final titleWidth = titleBelowActions
        ? (width - horizontalInsets - 32).clamp(1.0, double.infinity)
        : inlineWidth;
    final titleHeight = measure(
      l10n.communityScreenTitle,
      titleStyle,
      maxWidth: titleWidth,
    ).height;
    final showSampleNotice =
        !communityService.isBackendConnected && !shortLandscape;
    final sampleStyle = theme.textTheme.labelMedium!.copyWith(
      color: foreground,
      inherit: false,
    );
    final sampleHeight = showSampleNotice
        ? measure(
                l10n.communitySampleBadge,
                sampleStyle,
                maxWidth: titleWidth,
              ).height +
              2
        : 0.0;
    final titleBlock = Padding(
      padding: titleBelowActions
          ? const EdgeInsets.fromLTRB(16, 3, 16, 9)
          : EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.communityScreenTitle, style: titleStyle),
          ),
          if (showSampleNotice) ...[
            const SizedBox(height: 2),
            Text(
              l10n.communitySampleBadge,
              key: const Key('communitySampleNotice'),
              style: sampleStyle,
            ),
          ],
        ],
      ),
    );
    final labels = [
      l10n.communityTabNew,
      l10n.communityTabRanking,
      l10n.communityTabFavoriteAuthors,
      CommunityPlazaLabels.of(context).searchTab,
      l10n.homeTabBookmarked,
    ];
    const tabIcons = <IconData>[
      Icons.schedule_outlined,
      Icons.emoji_events_outlined,
      Icons.person_outlined,
      Icons.search,
      Icons.bookmark_border,
    ];
    final searchFill =
        theme.inputDecorationTheme.fillColor ?? scheme.surfaceContainerLow;
    Widget searchRowFor(int tab) {
      final headingStyle = theme.textTheme.titleSmall?.copyWith(
        fontFamily: headingFontFamilyFor(Localizations.maybeLocaleOf(context)),
        fontFamilyFallback: headingFontFallbackFor(
          Localizations.maybeLocaleOf(context),
        ),
      );

      Widget accordion({
        required String title,
        required Key key,
        required bool saved,
      }) {
        final entries = saved ? _savedSearches : _searchHistory;
        return ExpansionTile(
          key: key,
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          shape: const Border(),
          collapsedShape: const Border(),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(title, style: headingStyle)),
              const SizedBox(width: 6),
              Text('(${entries.length}/10)', style: theme.textTheme.bodySmall),
            ],
          ),
          children: [
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  saved
                      ? l10n.communitySavedSearchEmpty
                      : l10n.communitySearchHistoryEmpty,
                ),
              ),
            for (var index = 0; index < entries.length; index++)
              ListTile(
                key: ValueKey(
                  (saved
                          ? 'communitySavedSearch-'
                          : 'communitySearchHistory-') +
                      index.toString(),
                ),
                dense: true,
                title: Text(
                  entries[index]['name'] as String? ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => _restoreSavedSearch(entries[index]),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!saved)
                      IconButton(
                        key: ValueKey('communitySaveHistory-$index'),
                        icon: const Icon(Icons.save_outlined),
                        tooltip: l10n.communitySaveSearch,
                        onPressed: () => _saveSearchFromHistory(entries[index]),
                      ),
                    IconButton(
                      key: ValueKey(
                        saved
                            ? 'communityDeleteSavedSearch-$index'
                            : 'communityDeleteHistory-$index',
                      ),
                      icon: const Icon(Icons.delete_outline),
                      tooltip: l10n.commonDelete,
                      onPressed: () => saved
                          ? _confirmDeleteSavedSearch(index)
                          : _confirmDeleteHistory(index),
                    ),
                  ],
                ),
              ),
            if (saved)
              TextButton.icon(
                key: const Key('communitySaveCurrentSearchButton'),
                onPressed: _saveCurrentSearch,
                icon: const Icon(Icons.add),
                label: Text(l10n.communitySaveSearch),
              ),
          ],
        );
      }

      final screenWidth = MediaQuery.sizeOf(context).width;
      final showDirectionButton = tab != 3 || screenWidth >= 338;
      final directionLabel = _plazaSortAscending
          ? l10n.homeSortDirectionAscTooltip
          : l10n.homeSortDirectionDescTooltip;
      void toggleDirection() => setState(() {
        _plazaSortAscending = !_plazaSortAscending;
        _plazaSortChosen = true;
        _resetPage(tab);
      });
      return Padding(
        key: const Key('communitySearchRow'),
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (tab == 3) ...[
              Material(
                key: const Key('communitySearchTrigger'),
                color: searchFill,
                borderRadius: BorderRadius.circular(24),
                // 角の丸みの外へ入力欄の塗りを出さない（左の角が四角く
                // 切れて見えた）。
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('communitySearchInput'),
                          controller: _searchController,
                          maxLength: 200,
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: _tagSearchMode
                                ? l10n.communityTagSearchHint
                                : l10n.communitySearchHint,
                            border: InputBorder.none,
                            isDense: true,
                            // 文字を丸い角から離す（以前は左の端に付いた）。
                            contentPadding: const EdgeInsets.fromLTRB(
                              16,
                              12,
                              0,
                              12,
                            ),
                          ),
                          onChanged: (value) {
                            _draftQuery = value;
                            _syncSearchPending();
                          },
                          onSubmitted: (_) => _runSearch(),
                          textInputAction: TextInputAction.search,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        // 押すと検索語を消す（閉じるのではない）。
                        tooltip: l10n.communitySearchClearTooltip,
                        onPressed: () {
                          setState(() {
                            _searchController.clear();
                            _draftQuery = '';
                            _searchQuery = '';
                          });
                          _syncSearchPending();
                          _refreshSearchAfterSettingChange();
                        },
                      ),
                    ],
                  ),
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: _searchPending,
                builder: (context, pending, _) => pending
                    ? Padding(
                        key: const Key('communitySearchPendingHint'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 16,
                              color: AccentTextTheme.of(context),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l10n.communitySearchPendingHint,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AccentTextTheme.of(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              CheckboxListTile(
                key: const Key('communitySearchExactMatch'),
                value: _tagExactMatch,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(CommunityPlazaLabels.of(context).exactTitle),
                onChanged: (enabled) {
                  setState(() => _tagExactMatch = enabled ?? false);
                  _refreshSearchAfterSettingChange();
                },
              ),
              accordion(
                title: l10n.communitySavedSearches,
                key: const Key('communitySavedSearchAccordion'),
                saved: true,
              ),
              accordion(
                title: l10n.communitySearchHistory,
                key: const Key('communitySearchHistoryAccordion'),
                saved: false,
              ),
            ],
            Row(
              children: [
                IconButton(
                  key: const Key('communityContentFilterButton'),
                  // 絞り込んでいる間は印を付ける（以前は絞り込んでいることが
                  // 分からず、作品が少ない・無い理由が見えなかった）。
                  icon: Badge(
                    key: const Key('communityContentFilterActive'),
                    isLabelVisible: _narrowsByFilters,
                    smallSize: 8,
                    backgroundColor: AccentTextTheme.of(context),
                    child: const Icon(Icons.tune),
                  ),
                  tooltip: l10n.communityContentFilterTitle,
                  onPressed: () => _showContentFilters(communityService),
                ),
                PopupMenuButton<String>(
                  key: const Key('communitySortButton'),
                  tooltip: l10n.communitySortLabel,
                  icon: const Icon(Icons.sort),
                  iconColor: paperMenuButtonInk(context),
                  onSelected: (value) {
                    if (value == 'direction') {
                      toggleDirection();
                      return;
                    }
                    setState(() {
                      _plazaSort = switch (value) {
                        'name' => _PlazaSort.name,
                        'bookmarks' => _PlazaSort.bookmarks,
                        'reposts' => _PlazaSort.reposts,
                        _ => _PlazaSort.newest,
                      };
                      _plazaSortAscending = _plazaSort == _PlazaSort.name;
                      _plazaSortChosen = true;
                      _resetPage(tab);
                    });
                  },
                  // 選んだ並び順に印を付ける。選んだことが無い間はサーバーの
                  // 順なので、どれにも印を付けない。
                  itemBuilder: (_) => [
                    CheckedPopupMenuItem(
                      value: 'newest',
                      checked:
                          _plazaSortChosen && _plazaSort == _PlazaSort.newest,
                      child: Text(l10n.communityTabNew),
                    ),
                    CheckedPopupMenuItem(
                      value: 'bookmarks',
                      checked:
                          _plazaSortChosen &&
                          _plazaSort == _PlazaSort.bookmarks,
                      child: Text(l10n.communityRankingSortBookmarks),
                    ),
                    CheckedPopupMenuItem(
                      value: 'reposts',
                      checked:
                          _plazaSortChosen && _plazaSort == _PlazaSort.reposts,
                      child: Text(l10n.communityRepostCount),
                    ),
                    CheckedPopupMenuItem(
                      value: 'name',
                      checked:
                          _plazaSortChosen && _plazaSort == _PlazaSort.name,
                      child: Text(l10n.homeSortFieldName),
                    ),
                    if (!showDirectionButton)
                      PopupMenuItem(
                        value: 'direction',
                        child: Text(directionLabel),
                      ),
                  ],
                ),
                if (showDirectionButton)
                  IconButton(
                    key: const Key('communityPlazaSortDirection'),
                    icon: Icon(
                      _plazaSortAscending
                          ? Icons.arrow_upward
                          : Icons.arrow_downward,
                    ),
                    tooltip: directionLabel,
                    onPressed: toggleDirection,
                  ),
                if (tab != 2)
                  // 検索タブはモード切替と検索ボタンも同じ行にあるため、
                  // 1024px級では英語等の長い表示切替セグメントが溢れる
                  // （enで75px溢れを再監査で確認）。狭いPC幅の検索タブ
                  // だけボタン形式へ落とす。
                  (pc && !(tab == 3 && screenWidth < 1240))
                      ? _tileSizeSegment(l10n)
                      : _tileSizeButton(l10n),
                const Spacer(),
                if (tab == 3) ...[
                  Tooltip(
                    // 今の探し方だけを言う（以前は2つの状態の文を「/」で
                    // つないでいた）。
                    message: _tagSearchMode
                        ? l10n.creativePanelSearchModeTag
                        : l10n.creativePanelSearchModeKeyword,
                    child: Material(
                      color: _tagSearchMode
                          ? scheme.secondaryContainer
                          : scheme.surfaceContainerHigh,
                      shape: StadiumBorder(
                        side: BorderSide(color: scheme.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('communitySearchModeToggle'),
                        onTap: () {
                          setState(() {
                            _tagSearchMode = !_tagSearchMode;
                            _searchQuery = '';
                            _draftQuery = '';
                            _searchController.clear();
                          });
                          _refreshSearchAfterSettingChange();
                        },
                        child: SizedBox(
                          key: const Key('communitySearchModePill'),
                          // 隣の検索ボタンと同じ高さ（押せる所は48px）。
                          height: 48,
                          width: MediaQuery.sizeOf(context).width < 540
                              ? 48
                              : 150,
                          child: MediaQuery.sizeOf(context).width < 540
                              ? Center(
                                  child: Icon(
                                    _tagSearchMode
                                        ? Icons.sell_outlined
                                        : Icons.search,
                                    size: 22,
                                    color: scheme.onSurface,
                                  ),
                                )
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        l10n.communitySearchModeKeywordLabel,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: !_tagSearchMode
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                          color: !_tagSearchMode
                                              ? AccentTextTheme.of(context)
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                        ),
                                        child: Text(
                                          '|',
                                          style: TextStyle(
                                            color: scheme.outline,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        l10n.communitySearchModeTagLabel,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: _tagSearchMode
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                          color: _tagSearchMode
                                              ? AccentTextTheme.of(context)
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    // Long translations would otherwise expand the button
                    // beyond 132px on narrow 320px phones.
                    width: (screenWidth - 214 - (showDirectionButton ? 48 : 0))
                        .clamp(72.0, 132.0),
                    child: FilledButton(
                      key: const Key('communitySearchButton'),
                      onPressed: _runSearch,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(72, 48),
                        maximumSize: const Size(132, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(l10n.commonSearch, maxLines: 1),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }

    final tabHeight = shortLandscape ? 40.0 : 48.0;
    const indicatorWeight = 3.0;
    // 広い画面（expanded幅）では横画面・縦画面の切り替えをタブの行の右へ
    // 入れ、切り替え専用の帯1段を一覧へ返す。ただし切り替え（300px）と
    // PC左レール（97px）を引いた残りで5タブ全部に名前が収まらない幅
    // （1024px級）では、タブ名を消すより切り替えを下の帯へ戻す。
    // 切り替えは232pxまで詰め、1024px幅でもタブ行の右に収める
    // （300pxでは全幅の帯へ落ちて行が1段増えた）。
    const orientationSwitchWidth = 232.0;
    final pcRailWidth = pcNavRailWidth(context) + 1;
    final tabWidthWithSwitch =
        (width - (pc ? pcRailWidth : 0) - orientationSwitchWidth) /
        labels.length;
    final labelsFitWithSwitch = labels.every(
      (label) =>
          24 + 8 + measure(label, labelStyle).width + 16 <= tabWidthWithSwitch,
    );
    final orientationInTabRow =
        widthSizeClass(width) == WindowSizeClass.expanded &&
        labelsFitWithSwitch;
    return PcRailShell(
      current: PcDestination.community,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            key: const Key('communityBackToSplashButton'),
            icon: const Icon(Icons.arrow_back),
            tooltip: l10n.homeBackToSplashTooltip,
            onPressed: () {
              communityService.clearTemporaryUnmutes();
              // The preview is intentionally app-wide while browsing content,
              // but it must not remain over the launch actions after leaving
              // the plaza for the splash screen.
              context.read<CommunityPreviewService>().close();
              context.go('/');
            },
          ),
          backgroundColor: barBackground,
          foregroundColor: foreground,
          titleTextStyle: titleStyle,
          iconTheme: IconThemeData(color: foreground),
          actionsIconTheme: IconThemeData(color: foreground),
          titleSpacing: titleGap,
          leadingWidth: leadingWidth,
          toolbarHeight: titleBelowActions || shortLandscape
              ? 48
              : (titleHeight + sampleHeight + 16)
                    .clamp(kToolbarHeight, double.infinity)
                    .toDouble(),
          title: titleBelowActions
              ? null
              : pc
              ? Row(
                  children: [
                    titleBlock,
                    const SizedBox(width: 24),
                    // 検索欄はPCでは常設。Enterで検索タブへ移って探す。
                    // 高さはタップ領域の決まり（44px以上）に合わせて
                    // 48px（40pxでは上下の帯が押せず、PC設定の検索欄と
                    // 高さもそろわなかった）。
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: SizedBox(
                          height: 48,
                          child: TextField(
                            key: const Key('communityHeaderSearchInput'),
                            controller: _searchController,
                            maxLength: 200,
                            textAlignVertical: TextAlignVertical.center,
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: _tagSearchMode
                                  ? l10n.communityTagSearchHint
                                  : l10n.communitySearchHint,
                              prefixIcon: const Icon(Icons.search, size: 20),
                              // 未実行の入力がある間は、押して検索できる
                              // 印を出す（結果と入力が食い違う状態を
                              // 見分けられるように）。
                              suffixIcon: ValueListenableBuilder<bool>(
                                valueListenable: _searchPending,
                                builder: (context, pending, _) => pending
                                    ? IconButton(
                                        key: const Key(
                                          'communityHeaderSearchRun',
                                        ),
                                        icon: Icon(
                                          Icons.search,
                                          size: 20,
                                          color: AccentTextTheme.of(context),
                                        ),
                                        tooltip: l10n.commonSearch,
                                        onPressed: () {
                                          _tabController.animateTo(3);
                                          _runSearch();
                                        },
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              isDense: true,
                              filled: true,
                              fillColor: searchFill,
                              border: const OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(24),
                                ),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            onChanged: (value) {
                              _draftQuery = value;
                              _syncSearchPending();
                            },
                            onSubmitted: (_) {
                              _tabController.animateTo(3);
                              _runSearch();
                            },
                            textInputAction: TextInputAction.search,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : titleBlock,
          actions: [
            // ブックマークのタブの表示サイズは一覧の上のボタン（ほかのタブと
            // 同じ所）だけにする（以前は上部バーにもあり、2つのボタンの印が
            // 食い違っていた）。
            IconButton(
              icon: Badge(
                label: Text('${communityService.unreadMilestoneCount}'),
                isLabelVisible: communityService.unreadMilestoneCount > 0,
                child: const Icon(Icons.notifications_outlined),
              ),
              tooltip: l10n.communityFollowNotificationsTooltip,
              onPressed: () => context.push(communityNotificationsRoute),
            ),
            IconButton(
              key: const Key('communityMuteSettingsButton'),
              icon: const Icon(Icons.visibility_off_outlined),
              tooltip: CommunityPlazaLabels.of(context).muteSettings,
              onPressed: () =>
                  _showContentFilters(communityService, muteOnly: true),
            ),
            // ヘルプはハンバーガーメニューの中（ヘッダーはベル／目／
            // ハンバーガーの3つに保つ）。自分の投稿も右下ボタンではなく
            // メニューの中（作品を見ているだけの誤タップ防止）。
            CommunityPlazaMenuButton(
              onMyWorks: _openMyWorks,
              onMuteSettings: () =>
                  _showContentFilters(communityService, muteOnly: true),
              onBlockedUsers: () => manageCommunityBlocks(context),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(
              tabHeight +
                  indicatorWeight +
                  // PCでは横画面・縦画面の切り替えをタブと同じ段に入れる
                  // （段を1つ減らす）。
                  (orientationInTabRow
                      ? 0
                      : shortLandscape
                      ? CommunityOrientationSwitch.compactHeight
                      : CommunityOrientationSwitch.height) +
                  (titleBelowActions ? titleHeight + sampleHeight + 12 : 0),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (titleBelowActions) titleBlock,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          const iconSize = 24.0;
                          const labelGap = 8.0;
                          // Reserve breathing room in every cell, including at large
                          // accessibility text scales and in longer translations. All
                          // five tabs change modes together so their look stays uniform.
                          const horizontalBreathingRoom = 16.0;
                          final tabWidth = constraints.maxWidth / labels.length;
                          final showLabels = labels.every(
                            (label) =>
                                iconSize +
                                    labelGap +
                                    measure(label, labelStyle).width +
                                    horizontalBreathingRoom <=
                                tabWidth,
                          );
                          return TabBar(
                            controller: _tabController,
                            isScrollable: true,
                            tabAlignment: TabAlignment.start,
                            labelPadding: EdgeInsets.zero,
                            labelStyle: labelStyle,
                            unselectedLabelStyle: labelStyle,
                            labelColor: selected,
                            unselectedLabelColor: unselected,
                            indicatorColor: selected,
                            indicatorWeight: indicatorWeight,
                            tabs: [
                              for (var i = 0; i < labels.length; i++)
                                Tab(
                                  key: Key('communityTab$i'),
                                  height: tabHeight,
                                  child: SizedBox(
                                    key: Key('communityTabWidth$i'),
                                    width: tabWidth,
                                    child: Tooltip(
                                      message: labels[i],
                                      child: Center(
                                        child: showLabels
                                            ? Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    tabIcons[i],
                                                    size: iconSize,
                                                  ),
                                                  const SizedBox(
                                                    width: labelGap,
                                                  ),
                                                  Text(
                                                    labels[i],
                                                    maxLines: 1,
                                                    softWrap: false,
                                                    overflow: TextOverflow.clip,
                                                  ),
                                                ],
                                              )
                                            : Icon(tabIcons[i], size: iconSize),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    if (orientationInTabRow)
                      SizedBox(
                        width: orientationSwitchWidth,
                        child: CommunityOrientationSwitch(
                          value: communityService.plazaOrientation,
                          onChanged: _setSide,
                          compact: true,
                        ),
                      ),
                  ],
                ),
                // 横画面・縦画面の切り替えはタブのすぐ下に固定する（どのタブ
                // でも同じ側を出し、どこまで送っても見える）。地は上部バーの色
                // ではなく、下の並び替えの行・一覧と同じ用紙の色にする。
                if (!orientationInTabRow)
                  ColoredBox(
                    key: const Key('communityOrientationBand'),
                    color: opaqueOver(
                      theme.scaffoldBackgroundColor,
                      Colors.black,
                    ),
                    // PCで帯へ落ちたときは全幅に広げず、タブ行にいた
                    // ときと同じ右端へ寄せる。
                    child: pc
                        ? Align(
                            alignment: Alignment.centerRight,
                            child: SizedBox(
                              width: orientationSwitchWidth + 24,
                              child: CommunityOrientationSwitch(
                                value: communityService.plazaOrientation,
                                onChanged: _setSide,
                                compact: shortLandscape,
                              ),
                            ),
                          )
                        : CommunityOrientationSwitch(
                            value: communityService.plazaOrientation,
                            onChanged: _setSide,
                            compact: shortLandscape,
                          ),
                  ),
              ],
            ),
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: _canGoUp,
                builder: (context, canGoUp, _) => !canGoUp
                    ? const SizedBox.shrink()
                    : FloatingActionButton(
                        key: const Key('communityScrollToTopButton'),
                        heroTag: 'community-scroll-to-top',
                        // 補助のボタンは小さくして作品カードを覆う面積を
                        // 減らす（押せる所はpaddedで48pxのまま）。
                        mini: true,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        shape: const CircleBorder(side: BorderSide.none),
                        elevation: 0,
                        focusElevation: 0,
                        hoverElevation: 0,
                        highlightElevation: 0,
                        tooltip: l10n.communityScrollToTop,
                        onPressed: _scrollCurrentTabToTop,
                        child: const Icon(Icons.arrow_upward),
                      ),
              ),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              const LoginBonusSignInBanner(),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    Builder(
                      builder: (context) {
                        final listed = _newArrivals(
                          communityService.isBackendConnected
                              ? communityService.latestPageWorks
                              : allWorks,
                        );
                        final works = _visible(listed, 0);
                        if (works.isEmpty) {
                          return _pullToRefresh(
                            communityService,
                            0,
                            _scrollableContent(
                              Column(
                                children: [
                                  searchRowFor(0),
                                  _buildPlazaEmptyState(
                                    l10n,
                                    communityService,
                                    0,
                                    plazaEmpty:
                                        (communityService.isBackendConnected
                                                ? communityService
                                                      .latestPageWorks
                                                : allWorks)
                                            .isEmpty,
                                  ),
                                  _pageFooter(0, communityService),
                                ],
                              ),
                              tab: 0,
                            ),
                          );
                        }
                        return _pullToRefresh(
                          communityService,
                          0,
                          _scrollableContent(
                            Column(
                              children: [
                                searchRowFor(0),
                                CommunityWorkGrid(
                                  viewSize: _tileSize,
                                  detail: _showDetails,
                                  works: works,
                                  bookmarkedIds: bookmarkedIds,
                                  onTapWork: (w) => _openWork(w, listed),
                                  onToggleBookmark: (w) =>
                                      reportCommunityBookmarkToggle(
                                        context,
                                        communityService,
                                        w.id,
                                      ),
                                  onTapAuthor: _openAuthorWorks,
                                  bottomPadding: 88,
                                ),
                                _pageFooter(0, communityService),
                              ],
                            ),
                            tab: 0,
                          ),
                        );
                      },
                    ),
                    _pullToRefresh(
                      communityService,
                      1,
                      _scrollableContent(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // PCでは期間・指標・並び替え等の操作を1行に並べる
                            // （3段に分かれて一覧の始まりが下がっていた）。
                            // 期間520＋指標300の固定上限のままだと、幅1024
                            // では左レール（96＋区切り1）の分だけ本文が
                            // 927しかなく、右の操作（昇順・降順と表示の
                            // 切り替えの2つで96）と余白を合わせて1000
                            // 必要ではみ出していた。本文幅から右の
                            // 操作と余白を引いた分へ期間と指標を縮めて
                            // 1行に収める。大きなサムネイル表示では右に
                            // 表示サイズのセグメントも増えるので、その分も引く。
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final textScale =
                                    MediaQuery.textScalerOf(context).scale(14) /
                                    14;
                                // 表示サイズのセグメントは言語で幅が大きく
                                // 変わる（大/中/小で168、Grande/Mediano/
                                // Pequeñoで251）。固定値で引くとスペイン語
                                // 等でまだはみ出したので、一番長いラベルを
                                // 測って3つ分（左右余白16込み、最小56）を引く。
                                final tileSegmentStyle =
                                    theme.segmentedButtonTheme.style?.textStyle
                                        ?.resolve(const {}) ??
                                    theme.textTheme.labelLarge!;
                                final tileSegmentReserve =
                                    _rankingLayout ==
                                        CommunityRankingLayout.largeThumbnail
                                    ? 3 *
                                              math.max(
                                                56.0,
                                                [
                                                          l10n.homeViewModeLarge,
                                                          l10n.homeViewModeMedium,
                                                          l10n.homeViewModeSmall,
                                                        ]
                                                        .map(
                                                          (label) => measure(
                                                            label,
                                                            tileSegmentStyle,
                                                          ).width,
                                                        )
                                                        .reduce(math.max) +
                                                    16,
                                              ) +
                                          2
                                    : 0.0;
                                final rightReserve = 96 + tileSegmentReserve;
                                final segmentBudget = pc
                                    ? math.max(
                                        0.0,
                                        constraints.maxWidth -
                                            12 -
                                            8 -
                                            4 -
                                            12 -
                                            rightReserve,
                                      )
                                    : 820.0;
                                // 指標は「ブックマーク数」「Recommendations」
                                // 等が切れない幅（228）を下限として守り、
                                // 残りを期間へ回す。比率だけで縮めると
                                // 大きなサムネイル表示の1024幅で指標が
                                // 202まで細り、ラベルが省略されていた。
                                final metricMaxWidth = pc
                                    ? math.min(
                                        300.0,
                                        math.max(
                                          segmentBudget * 300 / 820,
                                          math.min(
                                            228 * textScale,
                                            segmentBudget,
                                          ),
                                        ),
                                      )
                                    : 420.0;
                                final periodMaxWidth = pc
                                    ? math.min(
                                        520.0,
                                        math.max(
                                          0.0,
                                          segmentBudget - metricMaxWidth,
                                        ),
                                      )
                                    : 640.0;
                                return Flex(
                                  direction: pc
                                      ? Axis.horizontal
                                      : Axis.vertical,
                                  crossAxisAlignment: pc
                                      ? CrossAxisAlignment.center
                                      : CrossAxisAlignment.stretch,
                                  children: [
                                    Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        12,
                                        8,
                                        pc ? 0 : 12,
                                        0,
                                      ),
                                      child: Flex(
                                        direction: pc
                                            ? Axis.horizontal
                                            : Axis.vertical,
                                        crossAxisAlignment: pc
                                            ? CrossAxisAlignment.center
                                            : CrossAxisAlignment.start,
                                        children: [
                                          // Single choices, in the same joined
                                          // segmented shape as the orientation switch:
                                          // no check marks, only the chosen segment is
                                          // coloured. Periods run shortest first.
                                          ConstrainedBox(
                                            constraints: BoxConstraints(
                                              maxWidth: periodMaxWidth,
                                            ),
                                            child: SegmentedButton<_RankingPeriod>(
                                              key: const Key(
                                                'communityRankingPeriodSwitch',
                                              ),
                                              showSelectedIcon: false,
                                              expandedInsets: EdgeInsets.zero,
                                              // PCでは高さをPC密度テーマの
                                              // セグメント基準にそろえる。
                                              style: ButtonStyle(
                                                visualDensity: pc
                                                    ? VisualDensity.compact
                                                    : VisualDensity.standard,
                                                tapTargetSize: pc
                                                    ? MaterialTapTargetSize
                                                          .shrinkWrap
                                                    : MaterialTapTargetSize
                                                          .padded,
                                                padding:
                                                    const WidgetStatePropertyAll(
                                                      EdgeInsets.symmetric(
                                                        horizontal: 4,
                                                      ),
                                                    ),
                                              ),
                                              segments: [
                                                for (final period in const [
                                                  _RankingPeriod.daily,
                                                  _RankingPeriod.weekly,
                                                  _RankingPeriod.monthly,
                                                  _RankingPeriod.yearly,
                                                  _RankingPeriod.allTime,
                                                ])
                                                  ButtonSegment(
                                                    value: period,
                                                    label: Text(
                                                      _periodLabel(
                                                        l10n,
                                                        period,
                                                      ),
                                                      key: Key(
                                                        'communityRankingPeriod_${period.name}',
                                                      ),
                                                      maxLines: 1,
                                                      softWrap: false,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                              ],
                                              selected: {_period},
                                              onSelectionChanged: (selection) {
                                                final period = selection.first;
                                                if (_period == period) {
                                                  return;
                                                }
                                                setState(() {
                                                  _period = period;
                                                  _resetPage(1);
                                                });
                                                _fetchRanking();
                                              },
                                            ),
                                          ),
                                          SizedBox(
                                            width: pc ? 8 : 0,
                                            height: pc ? 0 : 8,
                                          ),
                                          ConstrainedBox(
                                            constraints: BoxConstraints(
                                              maxWidth: metricMaxWidth,
                                            ),
                                            child: SegmentedButton<_RankingSort>(
                                              key: const Key(
                                                'communityRankingMetricSwitch',
                                              ),
                                              showSelectedIcon: false,
                                              expandedInsets: EdgeInsets.zero,
                                              // PCでは高さをPC密度テーマの
                                              // セグメント基準にそろえる。
                                              style: ButtonStyle(
                                                visualDensity: pc
                                                    ? VisualDensity.compact
                                                    : VisualDensity.standard,
                                                tapTargetSize: pc
                                                    ? MaterialTapTargetSize
                                                          .shrinkWrap
                                                    : MaterialTapTargetSize
                                                          .padded,
                                                padding:
                                                    const WidgetStatePropertyAll(
                                                      EdgeInsets.symmetric(
                                                        horizontal: 4,
                                                      ),
                                                    ),
                                              ),
                                              segments: [
                                                ButtonSegment(
                                                  value: _RankingSort.bookmarks,
                                                  label: Text(
                                                    l10n.communityRankingSortBookmarks,
                                                    key: const Key(
                                                      'communityRankingBookmarksPill',
                                                    ),
                                                    maxLines: 1,
                                                    softWrap: false,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                ButtonSegment(
                                                  value: _RankingSort.reposts,
                                                  label: Text(
                                                    l10n.communityRepostCount,
                                                    key: const Key(
                                                      'communityRankingRepostsPill',
                                                    ),
                                                    maxLines: 1,
                                                    softWrap: false,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                              selected: {_sort},
                                              onSelectionChanged: (selection) {
                                                final sort = selection.first;
                                                if (_sort == sort) return;
                                                setState(() {
                                                  _sort = sort;
                                                  _sortAscending = false;
                                                  _resetPage(1);
                                                });
                                                unawaited(_fetchRanking());
                                              },
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Flexible(
                                      flex: pc ? 1 : 0,
                                      fit: pc ? FlexFit.tight : FlexFit.loose,
                                      child: Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          pc ? 4 : 12,
                                          pc ? 8 : 4,
                                          12,
                                          0,
                                        ),
                                        child: Row(
                                          children: [
                                            const Spacer(),
                                            IconButton(
                                              icon: Icon(
                                                _sortAscending
                                                    ? Icons.arrow_upward
                                                    : Icons.arrow_downward,
                                              ),
                                              tooltip: _sortAscending
                                                  ? l10n.communityRankingSortAscendingTooltip
                                                  : l10n.communityRankingSortDescendingTooltip,
                                              onPressed: () {
                                                setState(() {
                                                  _sortAscending =
                                                      !_sortAscending;
                                                  _resetPage(1);
                                                });
                                                _fetchRanking();
                                              },
                                            ),
                                            PopupMenuButton<
                                              CommunityRankingLayout
                                            >(
                                              key: const Key(
                                                'communityRankingLayoutButton',
                                              ),
                                              iconColor: paperMenuButtonInk(
                                                context,
                                              ),
                                              tooltip:
                                                  CommunityRankingLayoutLabels.of(
                                                    context,
                                                  ).title,
                                              icon: Icon(
                                                _rankingLayout ==
                                                        CommunityRankingLayout
                                                            .horizontal
                                                    ? Icons.view_agenda_outlined
                                                    : Icons
                                                          .view_stream_outlined,
                                              ),
                                              onSelected: _setRankingLayout,
                                              itemBuilder: (context) {
                                                final words =
                                                    CommunityRankingLayoutLabels.of(
                                                      context,
                                                    );
                                                return [
                                                  CheckedPopupMenuItem(
                                                    value:
                                                        CommunityRankingLayout
                                                            .horizontal,
                                                    checked:
                                                        _rankingLayout ==
                                                        CommunityRankingLayout
                                                            .horizontal,
                                                    child: Text(
                                                      words.horizontal,
                                                    ),
                                                  ),
                                                  CheckedPopupMenuItem(
                                                    value:
                                                        CommunityRankingLayout
                                                            .largeThumbnail,
                                                    checked:
                                                        _rankingLayout ==
                                                        CommunityRankingLayout
                                                            .largeThumbnail,
                                                    child: Text(
                                                      words.largeThumbnail,
                                                    ),
                                                  ),
                                                ];
                                              },
                                            ),
                                            if (_rankingLayout ==
                                                CommunityRankingLayout
                                                    .largeThumbnail)
                                              pc
                                                  ? _tileSizeSegment(
                                                      l10n,
                                                      ranking: true,
                                                    )
                                                  : _tileSizeButton(
                                                      l10n,
                                                      ranking: true,
                                                    ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            Builder(
                              builder: (context) {
                                final allRanked = _rankingWorks(allWorks);
                                // 順位は見ている側（横画面・縦画面）の中で数える
                                // （両方を合わせた順位だと、縦画面の1位が「3」に
                                // なった）。サーバーの順位（同じ数は同じ順位、
                                // ランキングのミッションの確定と同じ数）があれば
                                // それを出し、無ければ並びの順に数える。
                                final filtered = _side.apply(allRanked);
                                final places = communityService.rankingPlaces;
                                final rankNumbers = _ascendingRankingScore
                                    ? null
                                    : {
                                        for (
                                          var i = 0;
                                          i < filtered.length;
                                          i++
                                        )
                                          filtered[i].id:
                                              places[filtered[i].id] ?? i + 1,
                                      };
                                final ranked = _visible(filtered, 1);
                                if (ranked.isEmpty) {
                                  return _buildPlazaEmptyState(
                                    l10n,
                                    communityService,
                                    1,
                                    plazaEmpty: allWorks.isEmpty,
                                  );
                                }
                                if (_rankingLayout ==
                                    CommunityRankingLayout.largeThumbnail) {
                                  return CommunityWorkGrid(
                                    key: const Key('communityRankingWorkList'),
                                    works: ranked,
                                    viewSize: _tileSize,
                                    rankNumbers: rankNumbers,
                                    periodScores: communityService
                                        .periodRankingBookmarkCounts,
                                    periodReposts:
                                        _sort == _RankingSort.reposts,
                                    bookmarkedIds: bookmarkedIds,
                                    onTapWork: (w) =>
                                        _openRankingPreview(w, ranked),
                                    onToggleBookmark: (work) =>
                                        reportCommunityBookmarkToggle(
                                          context,
                                          communityService,
                                          work.id,
                                        ),
                                    onTapAuthor: _openAuthorWorks,
                                    bottomPadding: 88,
                                  );
                                }
                                return CommunityRankingWorkList(
                                  layout: _rankingLayout,
                                  works: ranked,
                                  // Smallest-first responses do not carry global ranks.
                                  showRanks: !_ascendingRankingScore,
                                  rankNumbers: rankNumbers,
                                  periodScores: communityService
                                      .periodRankingBookmarkCounts,
                                  periodReposts: _sort == _RankingSort.reposts,
                                  bookmarkedIds: bookmarkedIds,
                                  onTapWork: (work) {
                                    _openRankingPreview(work, ranked);
                                  },
                                  onToggleBookmark: (w) =>
                                      reportCommunityBookmarkToggle(
                                        context,
                                        communityService,
                                        w.id,
                                      ),
                                  onTapAuthor: _openAuthorWorks,
                                  bottomPadding: 88,
                                );
                              },
                            ),
                            _pageFooter(1, communityService),
                          ],
                        ),
                        tab: 1,
                      ),
                    ),
                    Builder(
                      builder: (context) {
                        final feed = communityService.favoriteAuthorFeed;
                        final filtered = _applySearch(
                          feed.map((item) => item.work).toList(),
                        );
                        final listed = _plazaSortChosen
                            ? _sortPlazaWorks(filtered)
                            : filtered;
                        final works = _visible(listed, 2);
                        final repostedByNames = {
                          for (final e in feed)
                            if (e.repostedByAuthorName != null)
                              e.work.id: e.repostedByAuthorName!,
                        };
                        if (communityService.favoriteAuthorIds.isEmpty &&
                            feed.isEmpty &&
                            !communityService.hasMoreFollowing) {
                          return _pullToRefresh(
                            communityService,
                            2,
                            _scrollableContent(
                              Column(
                                children: [
                                  searchRowFor(2),
                                  _buildNoFavoriteAuthorsState(l10n),
                                ],
                              ),
                              tab: 2,
                            ),
                          );
                        }
                        if (works.isEmpty) {
                          return _pullToRefresh(
                            communityService,
                            2,
                            _scrollableContent(
                              Column(
                                children: [
                                  searchRowFor(2),
                                  _buildSearchEmptyState(l10n, 2),
                                  _pageFooter(2, communityService),
                                ],
                              ),
                              tab: 2,
                            ),
                          );
                        }
                        return _pullToRefresh(
                          communityService,
                          2,
                          _scrollableContent(
                            Column(
                              children: [
                                searchRowFor(2),
                                // 見本データではフォローしていなくても作品が
                                // 並ぶので、その旨を一覧の上にも出す
                                // （ヘッダーの小さい注記だけでは誤解した）。
                                if (!communityService.isBackendConnected)
                                  Padding(
                                    key: const Key(
                                      'communityFollowingSampleNotice',
                                    ),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      8,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.info_outline,
                                          size: 16,
                                          color: AccentTextTheme.of(context),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          l10n.communitySampleBadge,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: AccentTextTheme.of(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                // フォロー中はタイルではなく、ランキングと同じ
                                // 横幅いっぱいのカードで出す（おすすめ表示を
                                // カードにくっつけて出すため）。
                                CommunityWorkGrid(
                                  key: const Key('communityFollowingWorkList'),
                                  viewSize: _tileSize,
                                  detail: true,
                                  followingFeed: true,
                                  works: works,
                                  bookmarkedIds: bookmarkedIds,
                                  onTapWork: (w) => _openWork(w, listed),
                                  onToggleBookmark: (w) =>
                                      reportCommunityBookmarkToggle(
                                        context,
                                        communityService,
                                        w.id,
                                      ),
                                  onTapAuthor: _openAuthorWorks,
                                  repostedByNames: repostedByNames,
                                  bottomPadding: 88,
                                ),
                                _pageFooter(2, communityService),
                              ],
                            ),
                            tab: 2,
                          ),
                        );
                      },
                    ),
                    Builder(
                      builder: (context) {
                        final filtered = _applySearch(
                          communityService.isBackendConnected
                              ? communityService.searchReady
                                    ? communityService.searchedWorks
                                    : communityService.latestPageWorks
                              : allWorks,
                          includeQuery: true,
                        );
                        final listed = _plazaSortChosen
                            ? _sortPlazaWorks(filtered)
                            : filtered;
                        final works = _visible(listed, 3);
                        return _pullToRefresh(
                          communityService,
                          3,
                          _scrollableContent(
                            Column(
                              children: [
                                searchRowFor(3),
                                if (works.isEmpty)
                                  _buildSearchEmptyState(l10n, 3)
                                else
                                  CommunityWorkGrid(
                                    viewSize: _tileSize,
                                    detail: _showDetails,
                                    works: works,
                                    bookmarkedIds: bookmarkedIds,
                                    onTapWork: (w) => _openWork(w, listed),
                                    onToggleBookmark: (w) =>
                                        reportCommunityBookmarkToggle(
                                          context,
                                          communityService,
                                          w.id,
                                        ),
                                    onTapAuthor: _openAuthorWorks,
                                    bottomPadding: 88,
                                  ),
                                _pageFooter(3, communityService),
                              ],
                            ),
                            tab: 3,
                          ),
                        );
                      },
                    ),
                    CommunityBookmarkedTab(
                      key: const PageStorageKey('community-bookmarks'),
                      scrollController: _tabScrollControllers[4],
                      viewSize: _tileSize,
                      detail: _showDetails,
                      onViewChanged: _setWorkView,
                      onBrowseWorks: () => _tabController.animateTo(0),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// フォロー中の作者がいないときの表示。ブックマークのタブ・ホームの一覧の
  /// 空の表示と同じ形（中立の丸の印・題・説明・「新着」へのボタン）に
  /// そろえる。以前は題が左寄せで、次にどこへ行けばよいかのボタンが無かった。
  Widget _buildNoFavoriteAuthorsState(AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    final accent = AccentTextTheme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const EmptyStateIcon(icon: Icons.person_add_alt_1),
            const SizedBox(height: 16),
            emptyStateText(
              context,
              l10n.communityFavoriteAuthorsEmptyTitle,
              keepLastPhrase: true,
              style: localizedHeadingStyle(
                context,
                TextStyle(
                  color: scheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            emptyStateText(
              context,
              l10n.communityFavoriteAuthorsEmptyBody,
              keepLastPhrase: true,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('communityFollowEmptyBrowseNew'),
              style: OutlinedButton.styleFrom(foregroundColor: accent),
              onPressed: () => _tabController.animateTo(0),
              icon: const Icon(Icons.explore_outlined),
              label: Text(l10n.communityTabNew),
            ),
          ],
        ),
      ),
    );
  }

  /// 新着・ランキングの一覧が空のときの表示。作品広場そのものが空のとき
  /// （[plazaEmpty]）は、検索・絞り込みで隠れたのではないので「作品が
  /// ありません」と言わず、読み込み中・読み込めない（再試行）・まだ投稿が
  /// 無い（投稿の案内）を分けて出す。以前はどれも検索の×の印と「作品が
  /// ありません」で、サーバーにつないだ直後・通信の失敗でも作品が無いように
  /// 見え、公開したばかりの空の広場では次に何をすればよいか分からなかった。
  Widget _buildPlazaEmptyState(
    AppLocalizations l10n,
    CommunityService service,
    int tab, {
    required bool plazaEmpty,
  }) {
    final rankingFailed = tab == 1 && service.rankingError != null;
    final rankingLoading = tab == 1 && service.isFetchingRanking;
    if (!rankingFailed &&
        !rankingLoading &&
        (!plazaEmpty || _searchQuery.trim().isNotEmpty)) {
      return _buildSearchEmptyState(l10n, tab);
    }
    final scheme = Theme.of(context).colorScheme;
    final connected = service.isBackendConnected;
    final failed =
        rankingFailed ||
        (connected && service.lastError != null && !service.isLoading);
    final loading =
        rankingLoading ||
        (connected &&
            !failed &&
            (service.isLoading || !service.hasFetchedLatest));
    final title = loading
        ? l10n.communityPlazaLoading
        : failed
        ? l10n.communityPlazaLoadFailedTitle
        : l10n.communityPlazaEmptyTitle;
    final body = loading
        ? null
        : failed
        ? l10n.communityPlazaLoadFailedBody
        : l10n.communityPlazaEmptyBody;
    return Padding(
      key: Key(
        loading
            ? 'communityPlazaLoading'
            : failed
            ? 'communityPlazaLoadFailed'
            : 'communityPlazaEmpty',
      ),
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                EmptyStateIcon(
                  icon: loading
                      ? Icons.hourglass_empty
                      : failed
                      ? Icons.cloud_off_outlined
                      : Icons.video_library_outlined,
                ),
                const SizedBox(height: 16),
                emptyStateText(
                  context,
                  title,
                  keepLastPhrase: true,
                  style: localizedHeadingStyle(
                    context,
                    TextStyle(
                      color: scheme.onSurface,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (body != null) ...[
                  const SizedBox(height: 8),
                  emptyStateText(
                    context,
                    body,
                    keepLastPhrase: true,
                    keep: _lastChineseClause(body),
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
                if (!loading) ...[
                  const SizedBox(height: 20),
                  if (failed)
                    OutlinedButton.icon(
                      key: const Key('communityPlazaRetry'),
                      onPressed: _retryPlaza,
                      icon: const Icon(Icons.refresh),
                      label: Text(l10n.communityRetry),
                    )
                  else
                    FilledButton.icon(
                      key: const Key('communityPlazaPostFirst'),
                      onPressed: () => _openMyWorks(startPosting: true),
                      icon: const Icon(Icons.video_call_outlined),
                      label: Text(l10n.communityPostButton),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 中国語の文の最後の句（最後の「，」の後）。短ければ1つのかたまりとして
  /// 折り、最後の1字と句点だけが次の行に残らないようにする（「…显示在这 /
  /// 里。」）。日本語は[messageText]の keepLastPhrase がかなの境目で扱う。
  static List<String> _lastChineseClause(String text) {
    final comma = text.lastIndexOf('\uFF0C');
    if (comma < 0) return const [];
    final tail = text.substring(comma + 1);
    return tail.characters.length <= 12 ? [tail] : const [];
  }

  /// 一覧が空のときの表示。絞り込み（表示フィルター）で隠れているときは、
  /// そう伝えてその場で外せるボタンを出す（以前は「作品がありません」だけで、
  /// 絞り込んでいることも外し方も分からなかった）。もう一方の側（横画面・
  /// 縦画面）にだけ作品があるときは「この一覧に縦画面の作品はありません」と
  /// 言い、切り替えるボタンを下（[_pageFooter]）に出す。
  Widget _buildSearchEmptyState(AppLocalizations l10n, int tab) {
    final service = context.read<CommunityService>();
    // A search still on its way, or one that failed (offline), is not
    // "no results": say so, and offer the retry in place.
    if (tab == 3 && (service.isSearching || service.searchError != null)) {
      final failed = !service.isSearching;
      final scheme = Theme.of(context).colorScheme;
      return Padding(
        key: Key(
          failed ? 'communitySearchLoadFailed' : 'communitySearchLoading',
        ),
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmptyStateIcon(
                icon: failed ? Icons.cloud_off_outlined : Icons.hourglass_empty,
              ),
              const SizedBox(height: 12),
              emptyStateText(
                context,
                failed
                    ? l10n.communityPlazaLoadFailedTitle
                    : l10n.communityPlazaLoading,
                keepLastPhrase: true,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              if (failed) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  key: const Key('communitySearchRetry'),
                  onPressed: () => _refreshTab(3),
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.communityRetry),
                ),
              ],
            ],
          ),
        ),
      );
    }
    final query = _searchQuery.trim();
    final filtered = _narrowsByFilters;
    final onlyOtherSide = _tabWorks(
      tab,
      context.read<CommunityService>(),
      side: _side.other,
    ).isNotEmpty;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmptyStateIcon(
              icon: query.isNotEmpty
                  ? Icons.search_off
                  : onlyOtherSide
                  ? _side.icon
                  : filtered
                  ? Icons.filter_alt_off_outlined
                  : Icons.search_off,
            ),
            const SizedBox(height: 12),
            emptyStateText(
              context,
              query.isNotEmpty
                  ? l10n.communitySearchNoResults(query)
                  : onlyOtherSide
                  ? _side.emptyLabel(l10n)
                  : filtered
                  ? l10n.communityFilterNoResults
                  : l10n.communityEmptyState,
              keepLastPhrase: true,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (filtered) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const Key('communityClearFilters'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AccentTextTheme.of(context),
                ),
                onPressed: _clearFilters,
                icon: const Icon(Icons.filter_alt_off_outlined),
                label: messageText(
                  l10n.communityClearFilters,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _periodLabel(AppLocalizations l10n, _RankingPeriod period) {
    return switch (period) {
      _RankingPeriod.allTime => l10n.communityRankingPeriodAllTime,
      _RankingPeriod.yearly => l10n.communityRankingPeriodYearly,
      _RankingPeriod.monthly => l10n.communityRankingPeriodMonthly,
      _RankingPeriod.weekly => l10n.communityRankingPeriodWeekly,
      _RankingPeriod.daily => l10n.communityRankingPeriodDaily,
    };
  }
}

/// 投稿日の範囲のカレンダーで、今月を下端に置いて開く。Flutterの範囲の
/// カレンダーは最初に見せる月（今月）を上端に置くので、今日までに限ると
/// 今月の下が空き、前の月は上へ戻さないと見えなかった。最初に見せる月から
/// 後ろの月が画面に収まるときだけ、最後の月が下端に来るように送る（前に
/// 選んだ範囲の月から開くときは、その後ろが画面を埋めるならそのまま）。
class _LatestMonthAtBottom extends StatefulWidget {
  const _LatestMonthAtBottom({required this.child});

  final Widget child;

  @override
  State<_LatestMonthAtBottom> createState() => _LatestMonthAtBottomState();
}

class _LatestMonthAtBottomState extends State<_LatestMonthAtBottom> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _align());
  }

  void _align() {
    if (!mounted) return;
    // 月の一覧は、最初に見せる月より前の月を上へ並べる（中心の前に別の
    // 並びがある）ビューポート。
    RenderViewport? months;
    void visit(RenderObject object) {
      if (months != null) return;
      if (object is RenderViewport &&
          object.center != null &&
          object.firstChild != object.center) {
        months = object;
        return;
      }
      object.visitChildren(visit);
    }

    final root = context.findRenderObject();
    if (root == null) return;
    visit(root);
    final viewport = months;
    final after = viewport?.center;
    final position = viewport?.offset;
    if (after is! RenderSliverMultiBoxAdaptor ||
        position is! ScrollPosition ||
        !position.hasContentDimensions ||
        position.maxScrollExtent > 0) {
      return;
    }
    final last = after.lastChild;
    if (last == null) return;
    position.ensureVisible(last, alignment: 1);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _MuteEntry {
  _MuteEntry(this.value, {this.editing = false});
  String value;
  bool editing;
  final FocusNode focusNode = FocusNode();

  void dispose() => focusNode.dispose();
}

/// Edit the draft only. Save commits all fields; Cancel discards everything.
class _ContentFilterDialog extends StatefulWidget {
  const _ContentFilterDialog({
    this.muteOnly = false,
    required this.initialWords,
    required this.initialTags,
    required this.initialHideAi,
    required this.initialDateFilter,
    required this.initialDateRange,
    required this.initialExactTag,
    required this.initialDurationMode,
    required this.initialUpToMinutes,
    required this.initialMinimumMinutes,
    required this.initialMaximumMinutes,
    required this.initialMinimumViews,
    required this.initialMinimumBookmarks,
  });

  final bool muteOnly;
  final List<String> initialWords;
  final List<String> initialTags;
  final bool initialHideAi;
  final _PostDateFilter initialDateFilter;
  final DateTimeRange? initialDateRange;
  final bool initialExactTag;
  final _DurationFilterMode initialDurationMode;
  final double initialUpToMinutes;
  final int initialMinimumMinutes;
  final int initialMaximumMinutes;
  final int initialMinimumViews;
  final int initialMinimumBookmarks;

  @override
  State<_ContentFilterDialog> createState() => _ContentFilterDialogState();
}

class _ContentFilterDialogState extends State<_ContentFilterDialog> {
  late final List<_MuteEntry> _words;
  late final List<_MuteEntry> _tags;
  late bool _hideAi;
  late _PostDateFilter _dateFilter;
  DateTimeRange? _dateRange;
  late bool _exactTag;
  late _DurationFilterMode _durationMode;
  late double _upToMinutes;
  late int _minimumMinutes;
  late int _maximumMinutes;
  late int _minimumViews;
  late int _minimumBookmarks;

  @override
  void initState() {
    super.initState();
    _words = widget.initialWords.map(_makeEntry).toList();
    _tags = widget.initialTags.map(_makeEntry).toList();
    _hideAi = widget.initialHideAi;
    _dateFilter = widget.initialDateFilter;
    _dateRange = widget.initialDateRange;
    _exactTag = widget.initialExactTag;
    _durationMode = widget.initialDurationMode;
    _upToMinutes = widget.initialUpToMinutes;
    _minimumMinutes = widget.initialMinimumMinutes;
    _maximumMinutes = widget.initialMaximumMinutes;
    _minimumViews = widget.initialMinimumViews;
    _minimumBookmarks = widget.initialMinimumBookmarks;
  }

  _MuteEntry _makeEntry(String value, {bool editing = false}) {
    final entry = _MuteEntry(value, editing: editing);
    entry.focusNode.addListener(() {
      if (!entry.focusNode.hasFocus &&
          entry.editing &&
          mounted &&
          (_words.contains(entry) || _tags.contains(entry))) {
        setState(() => entry.editing = false);
      }
    });
    return entry;
  }

  @override
  void dispose() {
    for (final entry in [..._words, ..._tags]) {
      entry.dispose();
    }
    super.dispose();
  }

  void _focusAfterBuild(_MuteEntry entry, List<_MuteEntry> entries) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && entries.contains(entry)) entry.focusNode.requestFocus();
    });
  }

  void _add(List<_MuteEntry> entries) {
    final entry = _makeEntry('', editing: true);
    setState(() => entries.add(entry));
    _focusAfterBuild(entry, entries);
  }

  void _edit(_MuteEntry entry, List<_MuteEntry> entries) {
    setState(() => entry.editing = true);
    _focusAfterBuild(entry, entries);
  }

  void _finishEditing(_MuteEntry entry) {
    entry.focusNode.unfocus();
    if (entry.editing && mounted) {
      setState(() => entry.editing = false);
    }
  }

  void _remove(List<_MuteEntry> entries, _MuteEntry entry) {
    setState(() => entries.remove(entry));
    // Let the removed TextFormField unmount before releasing its focus node.
    WidgetsBinding.instance.addPostFrameCallback((_) => entry.dispose());
  }

  Widget _section({
    required String title,
    required String hint,
    required String keyPrefix,
    required List<_MuteEntry> entries,
    required String emptyLabel,
    required int maxLength,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return ExpansionTile(
      key: Key('${keyPrefix}Accordion'),
      initiallyExpanded: false,
      tilePadding: EdgeInsets.zero,
      shape: const Border(),
      collapsedShape: const Border(),
      childrenPadding: const EdgeInsets.only(bottom: 8),
      title: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontFamily: headingFontFamilyFor(
            Localizations.maybeLocaleOf(context),
          ),
          fontFamilyFallback: headingFontFallbackFor(
            Localizations.maybeLocaleOf(context),
          ),
        ),
      ),
      children: [
        const SizedBox(height: 6),
        Text(
          hint,
          softWrap: true,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        TextButton.icon(
          key: Key('${keyPrefix}AddButton'),
          onPressed: () => _add(entries),
          icon: const Icon(Icons.add),
          label: Text(l10n.communityMuteAddNew),
        ),
        if (entries.isEmpty)
          Padding(padding: const EdgeInsets.all(12), child: Text(emptyLabel)),
        for (final entry in entries)
          Padding(
            key: ObjectKey(entry),
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                IconButton(
                  key: Key('${keyPrefix}Edit_${entries.indexOf(entry)}'),
                  tooltip: l10n.commonEdit,
                  onPressed: () => _edit(entry, entries),
                  icon: const Icon(Icons.edit_outlined),
                ),
                Expanded(
                  child: entry.editing
                      ? TextFormField(
                          key: Key(
                            '${keyPrefix}Entry_${entries.indexOf(entry)}',
                          ),
                          initialValue: entry.value,
                          focusNode: entry.focusNode,
                          onChanged: (text) => entry.value = text,
                          onFieldSubmitted: (_) => _finishEditing(entry),
                          onTapOutside: (_) => _finishEditing(entry),
                          maxLines: 1,
                          maxLength: maxLength,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            isDense: true,
                            counterText: '',
                            hintText: title,
                            border: const OutlineInputBorder(),
                          ),
                        )
                      : InkWell(
                          key: Key(
                            '${keyPrefix}Display_${entries.indexOf(entry)}',
                          ),
                          onTap: () => _edit(entry, entries),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            child: Text(
                              entry.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                ),
                IconButton(
                  key: Key('${keyPrefix}Delete_${entries.indexOf(entry)}'),
                  tooltip: l10n.commonDelete,
                  onPressed: () => _remove(entries, entry),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _dateLabel(AppLocalizations l10n, _PostDateFilter date) =>
      switch (date) {
        _PostDateFilter.all => l10n.communityPostPeriodAll,
        _PostDateFilter.today => l10n.communityPostPeriodToday,
        _PostDateFilter.thisWeek => l10n.communityPostPeriodWeek,
        _PostDateFilter.thisMonth => l10n.communityPostPeriodMonth,
        _PostDateFilter.thisYear => l10n.communityPostPeriodYear,
        _PostDateFilter.custom => l10n.communityPostPeriodCustom,
      };

  Future<void> _chooseDateRange() async {
    // 投稿日なので今日まで（以前は来年の末まで選べ、今月の下に先の月が
    // 続いていた）。前に選んだ範囲が今日より先にかかっていれば今日までに
    // 縮める。
    final today = DateUtils.dateOnly(DateTime.now());
    final previous = _dateRange;
    final initial = previous == null || previous.start.isAfter(today)
        ? null
        : DateTimeRange(
            start: previous.start,
            end: previous.end.isAfter(today) ? today : previous.end,
          );
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: initial,
      firstDate: DateTime(2005),
      lastDate: today,
      builder: (context, child) => _LatestMonthAtBottom(child: child!),
    );
    if (picked != null && mounted) {
      setState(() {
        _dateRange = picked;
        _dateFilter = _PostDateFilter.custom;
      });
    }
  }

  Future<void> _manageMutedAuthors() async {
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.communityMutedAuthors),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              CommunityPlazaLabels.of(dialogContext).mutePrivacyNotice,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SizedBox(
                width: 420,
                child: Consumer<CommunityService>(
                  builder: (_, service, _) {
                    final muted = service.mutedAuthorIds.toList()
                      ..sort(
                        (a, b) => (service.authorNameOf(a) ?? a).compareTo(
                          service.authorNameOf(b) ?? b,
                        ),
                      );
                    if (muted.isEmpty) {
                      return Text(l10n.communityMutedAuthorsEmpty);
                    }
                    return ListView.builder(
                      shrinkWrap: true,
                      itemCount: muted.length,
                      itemBuilder: (_, i) {
                        final id = muted[i];
                        final name = service.authorNameOf(id) ?? id;
                        return ListTile(
                          key: ValueKey('communityMutedAuthor-$id'),
                          title: Text(name),
                          onTap: () {
                            Navigator.of(dialogContext).pop();
                            Navigator.of(context).push(
                              adMockMaterialPageRoute<void>(
                                builder: (_) => CommunityAuthorWorksScreen(
                                  authorId: id,
                                  authorName: name,
                                ),
                              ),
                            );
                          },
                          trailing: IconButton(
                            key: ValueKey('communityUnmuteAuthor-$id'),
                            tooltip: l10n.communityUnmuteAuthor,
                            onPressed: () => confirmCommunityAuthorMute(
                              context,
                              service,
                              id,
                              mute: false,
                            ),
                            icon: const Icon(Icons.visibility_outlined),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.commonClose),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = opaqueOver(
      theme.dialogTheme.backgroundColor ?? scheme.surfaceContainerHigh,
      theme.scaffoldBackgroundColor,
    );
    final dateLabels = [
      for (final date in _PostDateFilter.values) _dateLabel(l10n, date),
    ];
    final durationLabels = [
      l10n.communityDurationAny,
      l10n.communityDurationUpTo,
      l10n.communityDurationRange,
    ];
    List<Widget> selectedLabels(List<String> labels) => [
      for (final label in labels)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(label, maxLines: 1, softWrap: false),
          ),
        ),
    ];
    // 生成AI使用作品の非表示はワード/タグとは独立したトグルで、
    // ミュート設定と表示フィルターの両方から同じ設定を切り替える。
    final hideAiSwitch = SwitchTheme(
      data: SwitchTheme.of(
        context,
      ).copyWith(trackOutlineWidth: const WidgetStatePropertyAll(2)),
      child: SwitchListTile(
        key: const Key('communityHideGenerativeAiToggle'),
        contentPadding: EdgeInsets.zero,
        activeTrackColor: opaqueOver(
          scheme.primary.withValues(alpha: 0.2),
          background,
        ),
        activeThumbColor: scheme.onPrimary,
        thumbIcon: WidgetStatePropertyAll(
          Icon(Icons.circle_outlined, color: scheme.onSurface, size: 20),
        ),
        inactiveTrackColor: opaqueOver(
          theme.scaffoldBackgroundColor,
          background,
        ),
        inactiveThumbColor: scheme.onSurfaceVariant,
        trackOutlineColor: WidgetStatePropertyAll(scheme.onSurface),
        value: _hideAi,
        onChanged: (value) => setState(() => _hideAi = value),
        title: messageText(
          l10n.communityHideGenerativeAiImageVideo,
          keepLastPhrase: true,
        ),
      ),
    );
    return AlertDialog(
      // 低い横向き画面（640×360・文字2倍）では、上下24pxの空きのままだと
      // ダイアログの高さが足りず、保存ボタンが48pxをわずかに割った。
      // 低い画面では上下の空きを詰めて、操作の段の高さを確保する。
      insetPadding: typingDialogInsetPadding(
        context,
        usual: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: MediaQuery.sizeOf(context).height < 480 ? 12 : 24,
        ),
      ),
      title: Text(
        widget.muteOnly
            ? CommunityPlazaLabels.of(context).muteSettings
            : l10n.communityContentFilterTitle,
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!widget.muteOnly) ...[
                Text(
                  l10n.communityPostPeriodTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontFamily: headingFontFamilyFor(
                      Localizations.maybeLocaleOf(context),
                    ),
                    fontFamilyFallback: headingFontFallbackFor(
                      Localizations.maybeLocaleOf(context),
                    ),
                  ),
                ),
                MenuSurface(
                  child: DropdownButtonFormField<_PostDateFilter>(
                    key: const Key('communityPostDateFilter'),
                    initialValue: _dateFilter,
                    isExpanded: true,
                    selectedItemBuilder: (_) => selectedLabels(dateLabels),
                    items: [
                      for (final date in _PostDateFilter.values)
                        DropdownMenuItem(
                          value: date,
                          child: messageText(dateLabels[date.index]),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      if (value == _PostDateFilter.custom) {
                        _chooseDateRange();
                      } else {
                        setState(() => _dateFilter = value);
                      }
                    },
                  ),
                ),
                if (_dateFilter == _PostDateFilter.custom)
                  TextButton.icon(
                    key: const Key('communityPostDateChooseRange'),
                    onPressed: _chooseDateRange,
                    icon: const Icon(Icons.date_range_outlined),
                    label: Text(
                      _dateRange == null
                          ? l10n.communityPostPeriodChooseRange
                          : '${MaterialLocalizations.of(context).formatShortDate(_dateRange!.start)} - ${MaterialLocalizations.of(context).formatShortDate(_dateRange!.end)}',
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  l10n.communityDurationFilterTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontFamily: headingFontFamilyFor(
                      Localizations.maybeLocaleOf(context),
                    ),
                    fontFamilyFallback: headingFontFallbackFor(
                      Localizations.maybeLocaleOf(context),
                    ),
                  ),
                ),
                MenuSurface(
                  child: DropdownButtonFormField<_DurationFilterMode>(
                    key: const Key('communityDurationMode'),
                    initialValue: _durationMode,
                    isExpanded: true,
                    selectedItemBuilder: (_) => selectedLabels(durationLabels),
                    items: [
                      for (final mode in _DurationFilterMode.values)
                        DropdownMenuItem(
                          value: mode,
                          child: messageText(durationLabels[mode.index]),
                        ),
                    ],
                    onChanged: (value) => setState(
                      () => _durationMode = value ?? _DurationFilterMode.all,
                    ),
                  ),
                ),
                // アプリのほかのスライダーと同じ形（1行目に名前と長さ〔押すと
                // 打てる〕、2行目に［－］スライダー［＋］）。
                if (_durationMode == _DurationFilterMode.upTo)
                  LabeledSlider(
                    sliderKey: const Key('communityDurationSlider'),
                    label: l10n.communityDurationMaximum,
                    valueText: l10n.communityDurationUpToMinutes(
                      _upToMinutes.round(),
                    ),
                    value: _upToMinutes,
                    min: 1,
                    max: 60,
                    divisions: 59,
                    sliderLabel: '${_upToMinutes.round()}',
                    onChanged: (value) => setState(() => _upToMinutes = value),
                  ),
                if (_durationMode == _DurationFilterMode.range)
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const Key('communityDurationMinimum'),
                          initialValue: '$_minimumMinutes',
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: l10n.communityDurationMinimum,
                          ),
                          onChanged: (value) => _minimumMinutes =
                              (int.tryParse(value) ?? 0).clamp(0, 9999).toInt(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          key: const Key('communityDurationMaximum'),
                          initialValue: '$_maximumMinutes',
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: l10n.communityDurationMaximum,
                          ),
                          onChanged: (value) => _maximumMinutes =
                              (int.tryParse(value) ?? 0).clamp(0, 9999).toInt(),
                        ),
                      ),
                    ],
                  ),
                for (final filter in [1]) ...[
                  const SizedBox(height: 12),
                  Text(
                    filter == 0
                        ? l10n.communityMinimumViews
                        : l10n.communityMinimumBookmarks,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontFamily: headingFontFamilyFor(
                        Localizations.maybeLocaleOf(context),
                      ),
                      fontFamilyFallback: headingFontFallbackFor(
                        Localizations.maybeLocaleOf(context),
                      ),
                    ),
                  ),
                  MenuSurface(
                    child: DropdownButtonFormField<int>(
                      key: Key(
                        filter == 0
                            ? 'communityMinimumViews'
                            : 'communityMinimumBookmarks',
                      ),
                      initialValue: filter == 0
                          ? _minimumViews
                          : _minimumBookmarks,
                      isExpanded: true,
                      items: [
                        for (final count in _communityThresholdChoices)
                          DropdownMenuItem(
                            value: count,
                            child: Text(
                              count == 0
                                  ? l10n.communityThresholdAny
                                  : filter == 0
                                  ? l10n.communityMinimumViewsOption(
                                      NumberFormat.decimalPattern().format(
                                        count,
                                      ),
                                    )
                                  : l10n.communityMinimumBookmarksOption(
                                      NumberFormat.decimalPattern().format(
                                        count,
                                      ),
                                    ),
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(() {
                        if (filter == 0) {
                          _minimumViews = value ?? 0;
                        } else {
                          _minimumBookmarks = value ?? 0;
                        }
                      }),
                    ),
                  ),
                ],
              ],
              if (widget.muteOnly) ...[
                _section(
                  title: l10n.communityMutedWords,
                  hint: l10n.communityMutedWordsHint,
                  keyPrefix: 'communityMutedWords',
                  entries: _words,
                  emptyLabel: l10n.communityMutedWordsEmpty,
                  // A work title is at most 100 characters, so a longer
                  // word could never match (and a pasted essay would be
                  // checked against every title).
                  maxLength: 100,
                ),
                const SizedBox(height: 12),
                _section(
                  title: l10n.communityMutedTags,
                  hint: l10n.communityMutedTagsHint,
                  keyPrefix: 'communityMutedTags',
                  entries: _tags,
                  emptyLabel: l10n.communityMutedTagsEmpty,
                  // Tags themselves are at most 30 characters.
                  maxLength: 30,
                ),
                const SizedBox(height: 12),
                hideAiSwitch,
                ExpansionTile(
                  key: const Key('communityMutedAuthorsAccordion'),
                  tilePadding: EdgeInsets.zero,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  initiallyExpanded: false,
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.communityMutedAuthors,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontFamily: headingFontFamilyFor(
                            Localizations.maybeLocaleOf(context),
                          ),
                          fontFamilyFallback: headingFontFallbackFor(
                            Localizations.maybeLocaleOf(context),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        CommunityPlazaLabels.of(context).mutePrivacyNotice,
                        key: const Key('communityMutePrivacyNoticeSettings'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  children: [
                    Consumer<CommunityService>(
                      builder: (_, service, _) {
                        final ids = service.mutedAuthorIds.toList()..sort();
                        if (ids.isEmpty) {
                          return Text(l10n.communityMutedAuthorsEmpty);
                        }
                        return Column(
                          children: [
                            for (final id in ids)
                              ListTile(
                                key: ValueKey('communityMutedAuthorInline-$id'),
                                title: Text(service.authorNameOf(id) ?? id),
                                onTap: () {
                                  final navigator = Navigator.of(context);
                                  final name = service.authorNameOf(id) ?? id;
                                  navigator.pop();
                                  navigator.push(
                                    adMockMaterialPageRoute<void>(
                                      builder: (_) =>
                                          CommunityAuthorWorksScreen(
                                            authorId: id,
                                            authorName: name,
                                          ),
                                    ),
                                  );
                                },
                                trailing: IconButton(
                                  key: ValueKey(
                                    'communityUnmuteAuthorInline-$id',
                                  ),
                                  tooltip: l10n.communityUnmuteAuthor,
                                  // 下の「ミュートしたユーザー」の一覧と同じく
                                  // 確かめてから解除する（このダイアログの
                                  // 「キャンセル」では戻らない操作なので）。
                                  onPressed: () => confirmCommunityAuthorMute(
                                    context,
                                    service,
                                    id,
                                    mute: false,
                                  ),
                                  icon: const Icon(Icons.visibility_outlined),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    TextButton.icon(
                      key: const Key('communityManageMutedAuthors'),
                      onPressed: _manageMutedAuthors,
                      icon: const Icon(Icons.person_off_outlined),
                      label: Text(l10n.communityMutedAuthors),
                    ),
                    if (context.watch<CommunityService>().isBackendConnected)
                      TextButton.icon(
                        icon: const Icon(Icons.block),
                        onPressed: () => manageCommunityBlocks(context),
                        label: Text(l10n.communityBlockedUsers),
                      ),
                  ],
                ),
              ],
              if (!widget.muteOnly) hideAiSwitch,
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('communityContentFilterSaveButton'),
          // キャンセルと同じく48pxを明示する（テーマ任せだとPC密度の
          // 最小高32pxに寄り、大きな文字でも48pxをわずかに割った）。
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.pop(
            context,
            _ContentFilterInput(
              hideAi: _hideAi,
              words: _words.map((entry) => entry.value).toList(),
              tags: _tags.map((entry) => entry.value).toList(),
              dateFilter:
                  _dateFilter == _PostDateFilter.custom && _dateRange == null
                  ? _PostDateFilter.all
                  : _dateFilter,
              dateRange: _dateRange,
              exactTag: _exactTag,
              durationMode: _durationMode,
              upToMinutes: _upToMinutes,
              minimumMinutes: _minimumMinutes,
              maximumMinutes: _maximumMinutes,
              minimumViews: _minimumViews,
              minimumBookmarks: _minimumBookmarks,
            ),
          ),
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

class _ContentFilterInput {
  const _ContentFilterInput({
    required this.hideAi,
    required this.words,
    required this.tags,
    required this.dateFilter,
    required this.dateRange,
    required this.exactTag,
    required this.durationMode,
    required this.upToMinutes,
    required this.minimumMinutes,
    required this.maximumMinutes,
    required this.minimumViews,
    required this.minimumBookmarks,
  });

  final bool hideAi;
  final List<String> words;
  final List<String> tags;
  final _PostDateFilter dateFilter;
  final DateTimeRange? dateRange;
  final bool exactTag;
  final _DurationFilterMode durationMode;
  final double upToMinutes;
  final int minimumMinutes;
  final int maximumMinutes;
  final int minimumViews;
  final int minimumBookmarks;
}
