import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../../../config/font_fallback.dart';

import 'package:provider/provider.dart';

import '../community_screen.dart' show openCommunityTagSearch;

import 'package:shared_preferences/shared_preferences.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/community_work.dart';
import '../../../router.dart';
import '../../../services/community_preview_service.dart';
import '../../../services/community_service.dart';
import '../../../widgets/ad_banner_mock_widget.dart';
import '../community_author_works_screen.dart';
import 'community_playback_status_view.dart';
import 'community_youtube_player.dart';
import '../../../services/api/community_api.dart';
import '../community_edit_feedback.dart';
import '../../../utils/tolerant_preferences.dart';
import '../../../config/accent_text_theme.dart';

import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'community_youtube_comments_section.dart';
import '../community_moderation.dart';
import '../community_work_detail_screen.dart';
import '../../../widgets/drag_handle_bar.dart';

enum CommunityShortsEndBehavior { loopCurrent, autoAdvance }

/// 「縦画面のみ」に絞った一覧で作品を押したときに開く縦画面モード。
///
/// 縦画面のみの表示と縦画面モードは1つの動き：押した作品から始まり、上へ
/// 送ると[works]の前の作品、下へ送ると次の作品（所有者の判断、2026-11-30。
/// 以前は並び順のメニューの「縦画面モードで見る」から別に開き、いつも先頭の
/// 作品から始まった）。[works]はその一覧に出ている順のまま渡す。
void openCommunityVerticalMode(
  BuildContext context, {
  required List<CommunityWork> works,
  required CommunityWork start,
  bool ownerView = false,
}) {
  final communityService = context.read<CommunityService>();
  context.read<CommunityPreviewService?>()?.close();
  Navigator.of(context).push(
    adMockMaterialPageRoute(
      builder: (_) => CommunityShortsScreen(
        works: works,
        initialWorkId: start.id,
        ownerView: ownerView,
        bookmarkedIds: communityService.bookmarkedIds,
        onToggleBookmark: (w) => reportFailedCommunityEdit(
          context,
          communityService,
          communityService.toggleBookmark(w.id),
        ),
      ),
    ),
  );
}

/// 「縦画面モード」。YouTubeプレーヤー領域の上にはNIARIM独自UIを重ねず、
/// 作者・タグ・制作情報・操作はすべて動画外の下部パネルへ分離する。
class CommunityShortsScreen extends StatefulWidget {
  final List<CommunityWork> works;
  final int initialIndex;

  /// 呼び出し側との互換性のため残す初期スナップショット。
  /// 表示中のブックマーク状態はCommunityServiceをwatchして取得する。
  final Set<String> bookmarkedIds;

  /// 呼び出し側との互換性のため残す。現在の縦画面内操作は
  /// CommunityService.toggleBookmark()を直接呼ぶ。
  final void Function(CommunityWork work) onToggleBookmark;

  /// Opened by the poster from their own author page: their own works stay
  /// even when hidden or filtered out, as on that page.
  final bool ownerView;

  /// The work to start on (the one tapped in the list). It wins over
  /// [initialIndex], and is found among the works the viewer shows, so a
  /// work the viewer leaves out does not shift the start.
  final String? initialWorkId;

  const CommunityShortsScreen({
    super.key,
    required this.works,
    this.initialIndex = 0,
    this.initialWorkId,
    required this.bookmarkedIds,
    required this.onToggleBookmark,
    this.ownerView = false,
  });

  @override
  State<CommunityShortsScreen> createState() => _CommunityShortsScreenState();
}

class _CommunityShortsScreenState extends State<CommunityShortsScreen> {
  static const _endBehaviorPreferenceKey =
      'community_vertical_video_end_behavior';

  late final PageController _controller = PageController(
    initialPage: _currentIndex,
  );
  late int _currentIndex = widget.initialIndex;
  CommunityShortsEndBehavior _endBehavior =
      CommunityShortsEndBehavior.loopCurrent;

  @override
  void initState() {
    super.initState();
    final startId = widget.initialWorkId;
    if (startId != null) {
      final start = _shownWorks(
        context.read<CommunityService>(),
      ).indexWhere((work) => work.id == startId);
      if (start >= 0) _currentIndex = start;
    }
    _loadEndBehavior();
  }

  /// The works it was opened with, as they are now: a flag, tag or title
  /// changed meanwhile, or a filter set meanwhile, applies at once.
  List<CommunityWork> _shownWorks(CommunityService communityService) => [
    for (final opened in widget.works)
      if (communityService.byId(opened.id) ?? opened case final work
          when (widget.ownerView && communityService.isOwnWork(work)) ||
              communityService.isDiscoverableForViewer(work))
        work,
  ];

  Future<void> _loadEndBehavior() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.readString(_endBehaviorPreferenceKey);
    if (!mounted || saved == null) return;
    final restored = CommunityShortsEndBehavior.values.where(
      (value) => value.name == saved,
    );
    if (restored.isEmpty) return;
    setState(() => _endBehavior = restored.first);
  }

  Future<void> _setEndBehavior(CommunityShortsEndBehavior value) async {
    if (_endBehavior == value) return;
    setState(() => _endBehavior = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_endBehaviorPreferenceKey, value.name);
  }

  void _stepPage(int delta, int count) {
    if (!_controller.hasClients ||
        _controller.position.isScrollingNotifier.value) {
      return;
    }
    final next = _currentIndex + delta;
    if (next < 0 || next >= count) return;
    final position = _controller.position;
    if (position is! ScrollPositionWithSingleContext) {
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    position.beginActivity(
      _PageStepActivity(
        position,
        from: position.pixels,
        to: next * position.viewportDimension,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        vsync: position.context.vsync,
      ),
    );
  }

  void _onWheel(PointerSignalEvent event, int count) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (signal) {
      _stepPage(event.scrollDelta.dy > 0 ? 1 : -1, count);
    });
  }

  /// Called by the real IFrame player when the active video ends.
  void _handlePlaybackEnded(
    int pageIndex,
    List<CommunityWork> visibleWorks, {
    VoidCallback? onLoopCurrent,
  }) {
    if (!mounted || pageIndex != _currentIndex || visibleWorks.isEmpty) return;

    if (_endBehavior == CommunityShortsEndBehavior.loopCurrent) {
      onLoopCurrent?.call();
      return;
    }

    final nextIndex = pageIndex + 1;
    if (nextIndex < visibleWorks.length) {
      _controller.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    if (visibleWorks.length > 1) {
      _controller.animateToPage(
        0,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      onLoopCurrent?.call();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final communityService = context.watch<CommunityService>();
    final visibleWorks = _shownWorks(communityService);
    if (_currentIndex >= visibleWorks.length && visibleWorks.isNotEmpty) {
      _currentIndex = visibleWorks.length - 1;
    }

    final count = visibleWorks.length;
    final pages = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _stepPage(1, count),
        const SingleActivator(LogicalKeyboardKey.pageDown): () =>
            _stepPage(1, count),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _stepPage(-1, count),
        const SingleActivator(LogicalKeyboardKey.pageUp): () =>
            _stepPage(-1, count),
      },
      child: Focus(
        autofocus: true,
        child: PageView.builder(
          controller: _controller,
          scrollDirection: Axis.vertical,
          itemCount: count,
          onPageChanged: (index) => setState(() => _currentIndex = index),
          itemBuilder: (context, index) {
            final work = visibleWorks[index];
            return Listener(
              behavior: HitTestBehavior.opaque,
              onPointerSignal: (event) => _onWheel(event, count),
              child: _ShortsVerifiedPage(
                key: ValueKey('shorts-verified-${work.id}'),
                work: work,
                position: index + 1,
                count: count,
                endBehavior: _endBehavior,
                onEndBehaviorChanged: _setEndBehavior,
                isCurrentPage: index == _currentIndex,
                isBookmarked: communityService.isBookmarked(work.id),
                onToggleBookmark: () => reportFailedCommunityEdit(
                  context,
                  communityService,
                  communityService.toggleBookmark(work.id),
                ),
                onPlaybackEnded: (onLoopCurrent) => _handlePlaybackEnded(
                  index,
                  visibleWorks,
                  onLoopCurrent: onLoopCurrent,
                ),
              ),
            );
          },
        ),
      ),
    );

    // 地はテーマ・外観のパネルの背景色（ほかの画面と同じ）。動画の枠だけ
    // YouTubeのプレーヤーと同じ黒。
    // Esc leaves the viewer, wherever the focus is on this screen (the
    // header's buttons too); an open menu closes first, on its own route.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, box) {
              // 上の帯は置かない（閉じる・何本目かは作品ごとの下部の
              // タイトル行の右。所有者の指定、2026-12-01「別でバーを作るのではなく
              // 右側のアイコン群の列に追加することでさらに画面を大きく」、
              // 2026-12-08に操作は下部へ移して動画を横幅いっぱいに）。
              // 広い画面（PC・タブレット）は右端に前後の作品へ送るボタン。
              final wide = box.maxWidth >= 600;
              return wide
                  ? Row(
                      children: [
                        Expanded(child: pages),
                        _buildStepButtons(l10n, count),
                      ],
                    )
                  : pages;
            },
          ),
        ),
      ),
    );
  }

  /// 広い画面の右端の「前の作品」「次の作品」（YouTube ShortsのPCと同じ所）。
  /// スマホは上下にスワイプで送る。
  Widget _buildStepButtons(AppLocalizations l10n, int count) {
    Widget step(Key key, IconData icon, String tooltip, int delta) {
      final next = _currentIndex + delta;
      return IconButton.outlined(
        key: key,
        tooltip: tooltip,
        icon: Icon(icon),
        onPressed: next < 0 || next >= count
            ? null
            : () => _stepPage(delta, count),
      );
    }

    return SizedBox(
      width: 64,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          step(
            const Key('communityShortsPrevious'),
            Icons.keyboard_arrow_up_rounded,
            l10n.communityShortsPrevious,
            -1,
          ),
          const SizedBox(height: 16),
          step(
            const Key('communityShortsNext'),
            Icons.keyboard_arrow_down_rounded,
            l10n.communityShortsNext,
            1,
          ),
        ],
      ),
    );
  }
}

/// ホイール・キーで1つ送る動き。送っている間もページ（ホイールを受ける
/// [Listener]）に触れられる。既定の送り（animateToPage）は送る間ページへの
/// 触れを止めるので、その間に届いたホイールはPageView自身が受けて送りを止め、
/// 53pxだけ動かしてから元のページへ戻していた（ホイールを続けて回すと1つも
/// 進まなかった）。今は送る間のホイールもページの[Listener]が受け、送り終える
/// まで何もしない。
class _PageStepActivity extends DrivenScrollActivity {
  _PageStepActivity(
    super.delegate, {
    required super.from,
    required super.to,
    required super.duration,
    required super.curve,
    required super.vsync,
  });

  @override
  bool get shouldIgnorePointer => false;
}

/// Revalidate each vertical-page activation (including when a queued next
/// video becomes current). No cached title or video is shown before approval.
class _ShortsVerifiedPage extends StatefulWidget {
  const _ShortsVerifiedPage({
    super.key,
    required this.work,
    required this.position,
    required this.count,
    required this.endBehavior,
    required this.onEndBehaviorChanged,
    required this.isCurrentPage,
    required this.isBookmarked,
    required this.onToggleBookmark,
    required this.onPlaybackEnded,
  });

  final CommunityWork work;
  final int position;
  final int count;
  final CommunityShortsEndBehavior endBehavior;
  final ValueChanged<CommunityShortsEndBehavior> onEndBehaviorChanged;
  final bool isCurrentPage;
  final bool isBookmarked;
  final VoidCallback onToggleBookmark;
  final void Function(VoidCallback? onLoopCurrent) onPlaybackEnded;

  @override
  State<_ShortsVerifiedPage> createState() => _ShortsVerifiedPageState();
}

class _ShortsVerifiedPageState extends State<_ShortsVerifiedPage> {
  CommunityPlaybackStatus _status = CommunityPlaybackStatus.checking;
  int _checkEpoch = 0;

  @override
  void initState() {
    super.initState();
    if (widget.isCurrentPage) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _verify());
    }
  }

  @override
  void didUpdateWidget(covariant _ShortsVerifiedPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.work.id != widget.work.id ||
        (!oldWidget.isCurrentPage && widget.isCurrentPage)) {
      _status = CommunityPlaybackStatus.checking;
      WidgetsBinding.instance.addPostFrameCallback((_) => _verify());
    }
    if (oldWidget.isCurrentPage && !widget.isCurrentPage) {
      // Invalidate an in-flight reply when the viewer swipes away.
      _checkEpoch++;
      _status = CommunityPlaybackStatus.checking;
    }
  }

  Future<void> _verify() async {
    if (!mounted || !widget.isCurrentPage) {
      return;
    }
    final id = widget.work.id;
    final epoch = ++_checkEpoch;
    setState(() => _status = CommunityPlaybackStatus.checking);
    final result = await context.read<CommunityService>().playbackStatus(id);
    final status = result.status;
    if (!mounted ||
        !widget.isCurrentPage ||
        widget.work.id != id ||
        epoch != _checkEpoch) {
      return;
    }
    setState(() => _status = status);
  }

  /// IFrame control resume and replay are fresh action boundaries.
  Future<bool> _validateNativePlay() async {
    if (!mounted ||
        !widget.isCurrentPage ||
        !(ModalRoute.isCurrentOf(context) ?? true)) {
      return false;
    }
    final id = widget.work.id;
    final epoch = ++_checkEpoch;
    final result = await context.read<CommunityService>().playbackStatus(id);
    final status = result.status;
    if (!mounted ||
        !widget.isCurrentPage ||
        !(ModalRoute.isCurrentOf(context) ?? true) ||
        widget.work.id != id ||
        epoch != _checkEpoch) {
      return false;
    }
    if (status != CommunityPlaybackStatus.available) {
      setState(() => _status = status);
    }
    return status == CommunityPlaybackStatus.available;
  }

  void _handlePlaybackEnded(VoidCallback? replay) {
    // Before looping or moving to the next video, revalidate this video.
    _validateNativePlay().then((allowed) {
      if (mounted && widget.isCurrentPage && allowed) {
        widget.onPlaybackEnded(replay);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isCurrentPage) return const SizedBox.expand();
    if (_status != CommunityPlaybackStatus.available) {
      // 動画が無いときも、閉じるは他の画面の戻るボタンと同じ画面内
      // 左上に置く（所有者の指定、2026-12-08）。
      return SafeArea(
        child: Stack(
          children: [
            Center(
              child: CommunityPlaybackStatusView(
                status: _status,
                onRetry: _verify,
              ),
            ),
            Positioned(
              top: 4,
              left: 4,
              child: IconButton(
                key: const Key('communityShortsClose'),
                tooltip: AppLocalizations.of(
                  context,
                )!.communityShortsModeExitTooltip,
                icon: const Icon(Icons.arrow_back, size: 22),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      );
    }
    return _ShortsPage(
      work: widget.work,
      position: widget.position,
      count: widget.count,
      endBehavior: widget.endBehavior,
      onEndBehaviorChanged: widget.onEndBehaviorChanged,
      isCurrentPage: ModalRoute.isCurrentOf(context) ?? true,
      isBookmarked: widget.isBookmarked,
      onToggleBookmark: widget.onToggleBookmark,
      onPlaybackEnded: _handlePlaybackEnded,
      validatePlayback: _validateNativePlay,
    );
  }
}

/// 横向き・PC（beside配置）で動画の右に置く操作の列の幅。押せる所（48px）が
/// 入る最小限まで細くして、その分動画を大きくする（所有者の指定、
/// 2026-12-08「縦に詰んだボタン群をもっと小さくして…もっと動画大きく
/// 表示できませんか」）。縦向きでは列を無くして操作を下部へ移し、動画を
/// 横幅いっぱいにする（所有者の決定、2026-12-08「右側のバーを無くして
/// ボタンを下側の余った空間に入れたら」）。埋め込みのプレーヤーには
/// 要素を重ねられないので、操作は動画の外（下）に置く。
const double _kShortsRailWidth = 52;

/// 縦向きの下部の操作行の高さ（押せる所48px）。
const double _kShortsActionsHeight = 48;

/// 縦向きで動画の下に空ける高さ（間隔と下部3行：タイトル22・投稿者36・
/// 操作48）。2行目はタイトルより小さくする（所有者の指定、2026-12-08）。
/// タグ・統計などの情報は下部に常時出さず、概要欄の中に置く。
const double _kShortsBottomHeight = 110;

/// YouTubeの埋め込みのプレーヤーの最小の大きさ（決まり：200×200以上）。
const double _kYoutubeMinimumSide = 200;

/// 操作の列から開く欄。
enum _ShortsPanel { about, comments }

/// 縦画面モードの1つの作品（所有者の提案、2026-12-01）。縦向きでは動画
/// （YouTubeのプレーヤー）を横幅いっぱいにし、下部は3行だけにする
/// （所有者の指定、2026-12-08）：1行目タイトル（右端に何本目か）、2行目
/// アイコン・投稿者名・フォローボタン（右端に右揃え）、3行目左下に終了の
/// 左矢印、右にブックマーク・
/// リポスト・コメント・概要欄・再生が終わったときの動き・その他
/// （3点メニューは慣習どおり右端、所有者の指定、2026-12-08）。
/// タグ・統計などの情報は概要欄の中に置く。
/// YouTubeの埋め込みの決まりで、プレーヤーの上には何も重ねられないので、
/// 3つのアプリが動画の上に置く操作はすべて動画の外に置く。タイトル行に
/// まだ空きがあれば、タグと制作情報を続けて出す。高さの低い画面（横向きの
/// スマホ）と横に余る画面（PC）では、動画の右に操作の列、その右にタイトル
/// 以下を置き（動画は高さで決まるので列が動画を狭めない）、終了の左矢印は
/// 他の画面の戻るボタンと同じ画面内左上に置く（所有者の指定、2026-12-08）。
///
/// 概要欄・コメントは、操作の印を押すとタイトルの所（動画の下、広い画面では右）に
/// 開き、もう一度押すと閉じる。開いている間、スマホでは動画を小さくして欄の
/// 場所を作る（欄を動画の上に重ねない）。
class _ShortsPage extends StatefulWidget {
  final CommunityWork work;
  final bool isCurrentPage;
  final bool isBookmarked;
  final VoidCallback onToggleBookmark;
  final void Function(VoidCallback? onLoopCurrent) onPlaybackEnded;
  final Future<bool> Function() validatePlayback;
  final int position;
  final int count;
  final CommunityShortsEndBehavior endBehavior;
  final ValueChanged<CommunityShortsEndBehavior> onEndBehaviorChanged;

  const _ShortsPage({
    required this.work,
    required this.isCurrentPage,
    required this.isBookmarked,
    required this.onToggleBookmark,
    required this.onPlaybackEnded,
    required this.validatePlayback,
    required this.position,
    required this.count,
    required this.endBehavior,
    required this.onEndBehaviorChanged,
  });

  @override
  State<_ShortsPage> createState() => _ShortsPageState();
}

class _ShortsPageState extends State<_ShortsPage> {
  _ShortsPanel? _open;
  final ScrollController _panelScroll = ScrollController();

  /// 下から開いた欄の高さ（画面の高さに対する割合）。つまみで変えた大きさは
  /// 次の作品・次に開いたときも使う（アプリを閉じるまで）。
  static double _panelShare = .55;

  /// つまみで動かしている間の欄の高さ（px）。
  double? _dragPanelHeight;

  /// 欄の高さがこれより低い所でつまみを離すと、欄を閉じる。
  static const double _closeBelow = 120;

  @override
  void didUpdateWidget(covariant _ShortsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.work.id != widget.work.id) _open = null;
  }

  @override
  void dispose() {
    _panelScroll.dispose();
    super.dispose();
  }

  void _toggle(_ShortsPanel panel) {
    setState(() {
      _open = _open == panel ? null : panel;
      _dragPanelHeight = null;
    });
    if (_panelScroll.hasClients) _panelScroll.jumpTo(0);
  }

  /// 下から開いた欄の一番上のつまみ。上へ動かすと欄が広く（動画が小さく）、
  /// 下へ動かすと欄が狭く（動画が大きく）なり、画面の下まで動かして離すと
  /// 欄を閉じる（所有者の指定、2026-12-01）。
  Widget _dragHandle({
    required double height,
    required double minHeight,
    required double maxHeight,
    required double pageHeight,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return Semantics(
      label: l10n.communityFloatingPreviewResizeTooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeUpDown,
        child: GestureDetector(
          key: const Key('communityShortsPanelHandle'),
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onVerticalDragUpdate: (details) => setState(() {
            _dragPanelHeight = ((_dragPanelHeight ?? height) - details.delta.dy)
                .clamp(32.0, maxHeight);
          }),
          onVerticalDragEnd: (_) {
            final dragged = _dragPanelHeight;
            setState(() {
              _dragPanelHeight = null;
              if (dragged == null) return;
              if (dragged < _closeBelow) {
                _open = null;
              } else {
                _panelShare = dragged.clamp(minHeight, maxHeight) / pageHeight;
              }
            });
          },
          child: const SizedBox(
            width: double.infinity,
            child: DragHandleBar(gap: DragHandleBar.resizeGap),
          ),
        ),
      ),
    );
  }

  Widget _panel(_ShortsPanel panel, {Widget? handle}) {
    final work = widget.work;
    return Column(
      key: Key('communityShortsPanel-${panel.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1),
        ?handle,
        Expanded(
          child: switch (panel) {
            // 作品の詳細の画面と同じ中身（プレーヤーを除く）。縦画面モードでも
            // 見られる情報・できる操作を減らさない。
            _ShortsPanel.about => CommunityWorkDetailScreen.embedded(
              key: ValueKey('communityShortsAbout-${work.id}'),
              workId: work.id,
              scrollController: _panelScroll,
            ),
            _ShortsPanel.comments => SingleChildScrollView(
              controller: _panelScroll,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              child: CommunityYoutubeCommentsSection(
                key: ValueKey('communityShortsComments-${work.id}'),
                workId: work.id,
                initiallyExpanded: true,
                onOpenYouTube: () => _openOnYoutube(context, work.id),
              ),
            ),
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final work = widget.work;
    // The whole player is the native YouTube IFrame surface. NIARIM's own
    // controls never cover it (nor its controls).
    final player = CommunityYoutubePlayer(
      key: ValueKey('communityShortsYoutube-${work.id}'),
      videoId: work.id,
      playing: widget.isCurrentPage,
      onEnded: (replay) => widget.onPlaybackEnded(replay),
      validatePlayback: widget.validatePlayback,
    );
    _ShortsActions actions(_ShortsActionsLayout layout) => _ShortsActions(
      work: work,
      isBookmarked: widget.isBookmarked,
      onToggleBookmark: widget.onToggleBookmark,
      open: _open,
      onToggle: _toggle,
      position: widget.position,
      count: widget.count,
      endBehavior: widget.endBehavior,
      onEndBehaviorChanged: widget.onEndBehaviorChanged,
      layout: layout,
    );
    final open = _open;
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, box) {
          const besideWidth = 300.0;
          const gap = 4.0;
          // 高さの低い画面（横向きのスマホ）と、高さいっぱいの動画の横に
          // 余りのある画面（PC・タブレットの横向き）は、タイトル以下（開いた
          // 欄も）を操作の列の右に置く。
          final beside =
              box.maxHeight < 480 ||
              box.maxWidth - box.maxHeight * 9 / 16 - _kShortsRailWidth >=
                  besideWidth;
          Widget videoBox(double width) => SizedBox(
            key: const Key('communityShortsPlayerBox'),
            width: width,
            height: width * 16 / 9,
            child: ColoredBox(color: Colors.black, child: player),
          );
          final caption = SingleChildScrollView(
            primary: false,
            padding: EdgeInsets.fromLTRB(
              beside ? 8 : 12,
              0,
              beside ? 12 : 4,
              4,
            ),
            child: _ShortsCaption(work: work, more: true),
          );
          if (beside) {
            // 終了の左矢印はプレビューの右上（操作の列の上）ではなく、
            // 他の画面の戻るボタンと同じ画面内左上に置く（所有者の指定、
            // 2026-12-08）。AppBarのleading（幅56・高さ56の中央に48pxの
            // ボタン）と同じく、左4・上4に置いて印の中心を(28, 28)に
            // する。動画に重ねないよう、左に56px分を空けて中身を置く。
            const closeWidth = 56.0;
            final contentWidth = math.max(0.0, box.maxWidth - closeWidth);
            final videoWidth = math.max(
              0.0,
              math.min(
                contentWidth -
                    _kShortsRailWidth -
                    math.min(besideWidth, contentWidth * .3),
                box.maxHeight * 9 / 16,
              ),
            );
            final restWidth = math.min(
              besideWidth + 140,
              contentWidth - videoWidth - _kShortsRailWidth,
            );
            return Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: closeWidth),
                  child: Align(
                    alignment: box.maxHeight < 480
                        ? Alignment.topLeft
                        : Alignment.topCenter,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        videoBox(videoWidth),
                        SizedBox(
                          width: _kShortsRailWidth,
                          height: box.maxHeight,
                          child: actions(_ShortsActionsLayout.rail),
                        ),
                        SizedBox(
                          width: restWidth,
                          height: box.maxHeight,
                          child: open == null ? caption : _panel(open),
                        ),
                      ],
                    ),
                  ),
                ),
                const Positioned(top: 4, left: 4, child: _ShortsCloseButton()),
              ],
            );
          }
          // 縦向きは操作を下部へ移し、動画を横幅いっぱいにする。
          final closedWidth = math.max(
            0.0,
            math.min(
              box.maxWidth,
              (box.maxHeight - _kShortsBottomHeight) * 9 / 16,
            ),
          );
          if (open == null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: videoBox(closedWidth),
                ),
                const SizedBox(height: gap),
                const Spacer(),
                actions(_ShortsActionsLayout.bottom),
              ],
            );
          }
          // 欄を開いている間：欄は画面の幅いっぱいに下から出し、動画と操作の
          // 行はそろって欄の上へ移る（操作を欄に重ねない。所有者の指定、
          // 2026-12-01）。何本目かと閉じるは欄のつまみの行の右に置く。
          // 動画はYouTubeの決まりの最小200×200を下回らない。
          final pageHeight = box.maxHeight;
          final minVideoHeight = _kYoutubeMinimumSide * 16 / 9;
          final topChrome = gap + _kShortsActionsHeight;
          final maxPanel = math.max(
            0.0,
            pageHeight - minVideoHeight - topChrome,
          );
          // 動画は画面の幅より大きくならないので、それより下へ動かして離した
          // ときは、欄が動画のすぐ下まで広がる（間に空きを残さない）。
          final minPanel = math.min(
            maxPanel,
            math.max(
              _closeBelow + 40,
              pageHeight - box.maxWidth * 16 / 9 - topChrome,
            ),
          );
          final settled = (pageHeight * _panelShare).clamp(minPanel, maxPanel);
          final panelHeight = _dragPanelHeight ?? settled;
          final topHeight = pageHeight - panelHeight;
          final videoWidth = math.max(
            0.0,
            math.min(
              box.maxWidth,
              math.max(0.0, topHeight - topChrome) * 9 / 16,
            ),
          );
          return Column(
            children: [
              SizedBox(
                height: topHeight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: videoBox(videoWidth),
                    ),
                    const SizedBox(height: gap),
                    actions(_ShortsActionsLayout.row),
                  ],
                ),
              ),
              SizedBox(
                height: panelHeight,
                child: _panel(
                  open,
                  handle: Row(
                    children: [
                      Expanded(
                        child: _dragHandle(
                          height: settled,
                          minHeight: minPanel,
                          maxHeight: maxPanel,
                          pageHeight: pageHeight,
                        ),
                      ),
                      _ShortsPositionAndClose(
                        position: widget.position,
                        count: widget.count,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

void _openAuthorWorks(BuildContext context, CommunityWork work) {
  Navigator.of(context).push(
    adMockMaterialPageRoute(
      builder: (_) => CommunityAuthorWorksScreen(
        authorId: work.authorId,
        authorName: work.authorName,
      ),
    ),
  );
}

/// YouTubeのアプリ（またはブラウザ）で開く。開けないときは知らせる。
Future<void> _openOnYoutube(BuildContext context, String workId) async {
  final messenger = ScaffoldMessenger.of(context);
  final failed = AppLocalizations.of(
    context,
  )!.communityWorkDetailYoutubeOpenFailed;
  var opened = false;
  if (CommunityYoutubePlayer.isValidVideoId(workId)) {
    try {
      opened = await launchUrl(
        Uri.https('www.youtube.com', '/watch', {'v': workId}),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
  }
  if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
}

/// 動画の下（または右）のタイトルと投稿者。[more]なら、その下にタグと
/// 制作情報も続ける（空いている所だけ見え、残りはスクロール）。
class _ShortsCaption extends StatelessWidget {
  const _ShortsCaption({required this.work, required this.more});

  final CommunityWork work;
  final bool more;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          work.title,
          key: const Key('communityShortsTitle'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          // 作品の詳細の画面のタイトルと同じ書体（小さく）。
          style: localizedUserNameStyle(
            context,
            work.title,
            localizedHeadingStyle(
              context,
              const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        // 投稿者名の行は、文字の上だけでなく行の右端まで押せる
        // （所有者の指定、2026-12-08）。見た目は変えない。
        SizedBox(
          width: double.infinity,
          child: InkWell(
            onTap: () => _openAuthorWorks(context, work),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Flexible(
                    fit: FlexFit.loose,
                    child: Text(
                      work.authorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: localizedHeadingStyle(
                        context,
                        TextStyle(
                          color: AccentTextTheme.of(context),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    '  ·  ${DateFormat.yMd(l10n.localeName).format(work.postedAt.toLocal())}',
                    maxLines: 1,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (more) ...[
          if (work.tags.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final tag in work.tags)
                  _ShortsTag(
                    tag: tag,
                    locked: work.lockedTags.contains(tag),
                    onPressed: () => openCommunityTagSearch(tag),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          _ShortsFacts(work: work),
        ],
      ],
    );
  }
}

/// 制作情報（長さ・コマ数・fps・大きさ・制作時間・作った日・再生回数）。
class _ShortsFacts extends StatelessWidget {
  const _ShortsFacts({required this.work});

  final CommunityWork work;

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remain = seconds % 60;
    return '$minutes:${remain.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final languageCode = Localizations.localeOf(context).languageCode;
    final workTime = formatProjectWorkTime(l10n, work.projectWorkSeconds);
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        if (work.durationSeconds > 0)
          _InfoItem(
            icon: Icons.schedule_rounded,
            text: _formatDuration(work.durationSeconds),
          ),
        if (work.projectFrameCount > 0)
          _InfoItem(
            icon: Icons.movie_outlined,
            text: '${work.projectFrameCount}f',
          ),
        if (work.projectFps > 0)
          _InfoItem(
            icon: Icons.speed_rounded,
            text: l10n.pcStatusFps(work.projectFps),
          ),
        if (work.projectCanvasWidth > 0 && work.projectCanvasHeight > 0)
          _InfoItem(
            icon: Icons.aspect_ratio_rounded,
            text: '${work.projectCanvasWidth}×${work.projectCanvasHeight}',
          ),
        if (workTime.isNotEmpty)
          _InfoItem(icon: Icons.timer_outlined, text: workTime),
        if (work.projectCreatedAt != null)
          _InfoItem(
            icon: Icons.edit_calendar_outlined,
            text: DateFormat.yMd(
              l10n.localeName,
            ).format(work.projectCreatedAt!),
          ),
        // 再生回数・高評価数・コメント数はまだ取れていないとき「取得中」
        // と出す。取れた結果が 0 のときだけ 0 と出す。
        _InfoItem(
          icon: Icons.play_arrow_rounded,
          text: work.viewCount != null
              ? formatCompactCount(work.viewCount!, languageCode)
              : l10n.communityCountsFetching,
        ),
        _InfoItem(
          icon: Icons.thumb_up_outlined,
          text: work.likeCount != null
              ? formatCompactCount(work.likeCount!, languageCode)
              : l10n.communityCountsFetching,
        ),
        _InfoItem(
          icon: Icons.comment_outlined,
          text: work.commentCount != null
              ? formatCompactCount(work.commentCount!, languageCode)
              : l10n.communityCountsFetching,
        ),
      ],
    );
  }
}

/// 縦画面モードの操作の置き方。
enum _ShortsActionsLayout {
  /// 横向き・PC：動画の右の列。
  rail,

  /// 縦向き・欄を閉じているとき：動画の下の3行。
  bottom,

  /// 縦向き・欄を開いているとき：動画と欄の間の操作の行だけ。
  row,
}

/// 縦画面モードの操作（動画の上ではなく外に置く）。縦向きの下部は3行
/// （タイトル／アイコン・投稿者名・フォロー／左端に終了の左矢印、右にブックマーク・
/// リポスト・コメント・概要欄・再生が終わったときの動き・その他）で、
/// 何本目かは下部の一番右上（タイトル行の右端）に置き、フォローは2行目の
/// 右端に右揃えにする（所有者の指定、2026-12-08）。投稿者アイコンから
/// フォローボタンのすぐ手前までは投稿者ページへ飛ぶ1つのボタンにする。
/// タイトルと投稿者名は横幅に収まらなければ1行で切り捨てて三点リーダで
/// 省略する。横向き・PCでは
/// 動画の右の列に、一番上に閉じる、一番下にいま何本目か、その間を下に寄せて
/// 並べる。フォロー・ブックマーク・リポストはもう一度押すと外れ、
/// コメント・概要欄はもう一度押すと閉じる。入らない大きさでは印を同じ割合で
/// 小さくする。
class _ShortsActions extends StatelessWidget {
  const _ShortsActions({
    required this.work,
    required this.isBookmarked,
    required this.onToggleBookmark,
    required this.open,
    required this.onToggle,
    required this.position,
    required this.count,
    required this.endBehavior,
    required this.onEndBehaviorChanged,
    required this.layout,
  });

  final CommunityWork work;
  final bool isBookmarked;
  final VoidCallback onToggleBookmark;
  final _ShortsPanel? open;
  final ValueChanged<_ShortsPanel> onToggle;
  final int position;
  final int count;
  final CommunityShortsEndBehavior endBehavior;
  final ValueChanged<CommunityShortsEndBehavior> onEndBehaviorChanged;

  final _ShortsActionsLayout layout;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final service = context.watch<CommunityService>();
    final languageCode = Localizations.localeOf(context).languageCode;
    final own = service.isOwnWork(work);
    final following = service.isFavoriteAuthor(work.authorId);
    final reposted = service.isRepostedBySelf(work.id);
    final reposts = service.repostCountOf(work.id, fallback: work.repostCount);
    final accent = AccentTextTheme.of(context);

    // 作者（押すと作者のページ）。頭文字の丸は中立の面の色。下部の2行目は
    // タイトルより小さくする（所有者の指定、2026-12-08）。
    final compactAuthor = layout == _ShortsActionsLayout.bottom;
    final authorItem = Tooltip(
      message: work.authorName,
      child: Semantics(
        button: true,
        label: work.authorName,
        child: InkResponse(
          key: const Key('communityShortsAuthor'),
          onTap: () => _openAuthorWorks(context, work),
          radius: 24,
          child: SizedBox(
            width: compactAuthor ? 28 : 48,
            height: compactAuthor ? 36 : 48,
            child: Center(
              child: CircleAvatar(
                radius: compactAuthor ? 10 : 16,
                backgroundColor: scheme.surfaceContainerHighest,
                child: ExcludeSemantics(
                  child: Text(
                    work.authorName.substring(0, 1),
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: compactAuthor ? 10 : 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final followItem = own
        ? null
        : _ShortsAction(
            key: const Key('communityShortsFollow'),
            icon: following ? Icons.how_to_reg : Icons.person_add_alt_1,
            iconColor: following ? accent : null,
            selected: following,
            label: null,
            tooltip: following
                ? l10n.communityFavoriteAuthorFollowing
                : l10n.communityFavoriteAuthorFollow,
            onPressed: () => reportFailedCommunityEdit(
              context,
              service,
              service.toggleFavoriteAuthor(work.authorId),
            ),
          );
    final bookmarkItem = _ShortsAction(
      key: const Key('communityShortsBookmark'),
      icon: isBookmarked ? Icons.bookmark : Icons.bookmark_border,
      iconColor: isBookmarked ? accent : null,
      selected: isBookmarked,
      label: formatCompactCount(work.bookmarkCount, languageCode),
      tooltip: isBookmarked
          ? l10n.communityWorkDetailBookmarkRemove
          : l10n.communityWorkDetailBookmarkAdd,
      onPressed: onToggleBookmark,
    );
    final repostItem = _ShortsAction(
      key: const Key('communityShortsRepost'),
      icon: Icons.repeat,
      iconColor: reposted ? accent : null,
      selected: reposted,
      label: formatCompactCount(reposts, languageCode),
      tooltip: reposted
          ? l10n.communityRepostedButton
          : l10n.communityRepostButton,
      onPressed: () => reportFailedCommunityEdit(
        context,
        service,
        service.toggleRepost(work.id),
      ),
    );
    final commentsItem = _ShortsAction(
      key: const Key('communityShortsComments'),
      icon: open == _ShortsPanel.comments
          ? Icons.chat_bubble
          : Icons.chat_bubble_outline,
      iconColor: open == _ShortsPanel.comments ? accent : null,
      selected: open == _ShortsPanel.comments,
      label: null,
      tooltip: l10n.communityYoutubeCommentHeading,
      onPressed: () => onToggle(_ShortsPanel.comments),
    );
    final aboutItem = _ShortsAction(
      key: const Key('communityShortsAbout'),
      icon: open == _ShortsPanel.about ? Icons.article : Icons.article_outlined,
      iconColor: open == _ShortsPanel.about ? accent : null,
      selected: open == _ShortsPanel.about,
      label: null,
      tooltip: l10n.communityWorkMetadataDescription,
      onPressed: () => onToggle(_ShortsPanel.about),
    );
    final moreItem = _ShortsMoreMenu(work: work, own: own);
    // 再生が終わったとき（同じ動画をもう一度・次の作品へ）。YouTubeの
    // 埋め込みのプレーヤーには繰り返しのボタンが無いので、NIARIMで持つ。
    final endItem = PopupMenuButton<CommunityShortsEndBehavior>(
      key: const Key('communityShortsEndBehavior'),
      // 印の高さを、数の付くブックマーク・リポストの印に揃える
      // （所有者の指定、2026-12-08）。
      padding: const EdgeInsets.only(bottom: 14),
      tooltip: l10n.communityShortsEndBehaviorTooltip,
      initialValue: endBehavior,
      onSelected: onEndBehaviorChanged,
      icon: Icon(
        endBehavior == CommunityShortsEndBehavior.loopCurrent
            ? Icons.repeat_one_rounded
            : Icons.vertical_align_bottom_rounded,
        size: 22,
        color: scheme.onSurface,
      ),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: CommunityShortsEndBehavior.loopCurrent,
          child: _EndBehaviorMenuItem(
            selected: endBehavior == CommunityShortsEndBehavior.loopCurrent,
            icon: Icons.repeat_one_rounded,
            label: l10n.communityShortsEndBehaviorLoop,
          ),
        ),
        PopupMenuItem(
          value: CommunityShortsEndBehavior.autoAdvance,
          child: _EndBehaviorMenuItem(
            selected: endBehavior == CommunityShortsEndBehavior.autoAdvance,
            icon: Icons.vertical_align_bottom_rounded,
            label: l10n.communityShortsEndBehaviorAutoAdvance,
          ),
        ),
      ],
    );
    if (layout != _ShortsActionsLayout.rail) {
      // 3行目（欄を開いているときはこの行だけ）：操作は右寄せで、印の高さは
      // 数の付くブックマーク・リポストに揃える。終了の左矢印は左端に置き、
      // 印の高さも揃える（所有者の指定、2026-12-08）。狭い画面では操作の印を同じ割合で
      // 一時的に小さくする（列と同じ扱い）。
      final actionRow = SizedBox(
        height: _kShortsActionsHeight,
        child: Row(
          children: [
            if (layout == _ShortsActionsLayout.bottom)
              const _ShortsCloseButton(bottom: true),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FittedBox(
                  key: const Key('communityShortsActionsItems'),
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 欄を開くと下部2行目（投稿者・フォロー）が欄に
                      // 置き換わるので、フォローはこの行に残す。操作は
                      // 開いている欄に触れない（所有者の指定、2026-12-01）。
                      if (layout == _ShortsActionsLayout.row) ?followItem,
                      bookmarkItem,
                      repostItem,
                      commentsItem,
                      aboutItem,
                      // 3点メニューは慣習どおり右端に置く
                      // （所有者の指定、2026-12-08）。
                      endItem,
                      moreItem,
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      if (layout == _ShortsActionsLayout.row) return actionRow;
      // 下部3行：タイトル（右端に何本目か）／アイコン・投稿者名・フォロー
      // （右端に右揃え）／操作。タグ・統計などは概要欄の中（下部には常時
      // 出さない）。タイトルと投稿者名は1行で三点リーダ省略。
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              height: 22,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      work.title,
                      key: const Key('communityShortsTitle'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: localizedUserNameStyle(
                        context,
                        work.title,
                        localizedHeadingStyle(
                          context,
                          const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // 何本目かは下部の一番右上（所有者の指定、2026-12-08）。
                  _ShortsPositionText(position: position, count: count),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                // 投稿者アイコンからフォローボタンのすぐ手前まで（自分の
                // 作品では行の右端まで）を、投稿者ページへ飛ぶ1つのボタンに
                // する（所有者の指定、2026-12-08）。見た目は変えない。
                Expanded(
                  child: Tooltip(
                    message: work.authorName,
                    child: Semantics(
                      button: true,
                      label: work.authorName,
                      child: InkWell(
                        key: const Key('communityShortsAuthor'),
                        onTap: () => _openAuthorWorks(context, work),
                        borderRadius: BorderRadius.circular(8),
                        child: ExcludeSemantics(
                          child: SizedBox(
                            height: 36,
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 28,
                                  child: Center(
                                    child: CircleAvatar(
                                      radius: 10,
                                      backgroundColor:
                                          scheme.surfaceContainerHighest,
                                      child: Text(
                                        work.authorName.substring(0, 1),
                                        style: TextStyle(
                                          color: scheme.onSurface,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    work.authorName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: localizedHeadingStyle(
                                      context,
                                      TextStyle(
                                        color: accent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (!own) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    key: const Key('communityShortsFollow'),
                    onPressed: () => reportFailedCommunityEdit(
                      context,
                      service,
                      service.toggleFavoriteAuthor(work.authorId),
                    ),
                    icon: Icon(
                      following ? Icons.how_to_reg : Icons.person_add_alt_1,
                      size: 16,
                      color: following ? accent : null,
                    ),
                    label: Text(
                      following
                          ? l10n.communityFavoriteAuthorFollowing
                          : l10n.communityFavoriteAuthorFollow,
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      // タイトルより小さくし、上下の余白を縮める
                      // （所有者の指定、2026-12-08）。
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      foregroundColor: following ? accent : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actionRow,
        ],
      );
    }
    // 終了の左矢印はこの列の上ではなく画面内左上（beside配置の側で
    // 置く。所有者の指定、2026-12-08）。
    return Column(
      children: [
        // 入らない高さ（横向き）では、間の印を重ねず、全部を同じ割合で
        // 一時的に小さくする（所有者の指定、2026-12-01）。
        Expanded(
          child: FittedBox(
            key: const Key('communityShortsRailItems'),
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                authorItem,
                ?followItem,
                bookmarkItem,
                repostItem,
                commentsItem,
                aboutItem,
                moreItem,
                endItem,
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 2, 0, 4),
          child: _ShortsPositionText(position: position, count: count),
        ),
      ],
    );
  }
}

/// 縦画面モードを終了する印（押せる所48px）。×だと下の欄を閉じると
/// 誤解されそうなので左矢印にし、長押しで「縦画面モードを終了する」と
/// 出す（所有者の指定、2026-12-08）。[bottom]なら下部の操作行の左端に
/// 置き、印の高さを他の操作に揃える。
class _ShortsCloseButton extends StatelessWidget {
  const _ShortsCloseButton({this.bottom = false});

  final bool bottom;

  @override
  Widget build(BuildContext context) {
    final tooltip = AppLocalizations.of(
      context,
    )!.communityShortsModeExitTooltip;
    if (!bottom) {
      return IconButton(
        key: const Key('communityShortsClose'),
        tooltip: tooltip,
        icon: const Icon(Icons.arrow_back, size: 22),
        onPressed: () => Navigator.of(context).maybePop(),
      );
    }
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkResponse(
          key: const Key('communityShortsClose'),
          onTap: () => Navigator.of(context).maybePop(),
          radius: 24,
          child: const SizedBox.square(
            dimension: 48,
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                // 他の操作と同じ上余白で、印の中心を操作行の上から
                // 17pxに揃える（所有者の指定、2026-12-08）。
                padding: EdgeInsets.only(top: 6),
                child: Icon(Icons.arrow_back, size: 22),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// いま何本目かの表示。
class _ShortsPositionText extends StatelessWidget {
  const _ShortsPositionText({required this.position, required this.count});

  final int position;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$position / $count',
      key: const Key('communityShortsPosition'),
      maxLines: 1,
      style: TextStyle(
        fontSize: 11,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// 下部（タイトル行・欄のつまみの行）の右に置く、何本目かと閉じる。
class _ShortsPositionAndClose extends StatelessWidget {
  const _ShortsPositionAndClose({required this.position, required this.count});

  final int position;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ShortsPositionText(position: position, count: count),
        _ShortsCloseButton(),
      ],
    );
  }
}

/// その他（⋯）：作品の詳細・YouTubeで見る、自分の作品でなければ通報・作者の
/// ミュート・ブロック（作品の詳細の画面と同じ操作）。
class _ShortsMoreMenu extends StatelessWidget {
  const _ShortsMoreMenu({required this.work, required this.own});

  final CommunityWork work;
  final bool own;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<CommunityService>();
    Widget item(IconData icon, String label) => Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Flexible(child: Text(label)),
      ],
    );
    return PopupMenuButton<String>(
      key: const Key('communityShortsMore'),
      // 印の高さを、数の付くブックマーク・リポストの印に揃える
      // （所有者の指定、2026-12-08）。
      padding: const EdgeInsets.only(bottom: 14),
      tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
      icon: Icon(
        Icons.more_horiz,
        size: 24,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      onSelected: (value) {
        switch (value) {
          case 'detail':
            appRouter.push('/community/work/${work.id}');
          case 'youtube':
            _openOnYoutube(context, work.id);
          case 'report':
            reportCommunityContent(context, workId: work.id);
          case 'mute':
            confirmCommunityAuthorMute(
              context,
              service,
              work.authorId,
              mute: true,
            );
          case 'block':
            confirmCommunityBlock(context, work.authorId, blocked: true);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'detail',
          child: item(
            Icons.info_outline_rounded,
            l10n.communityFloatingPreviewDetailButton,
          ),
        ),
        PopupMenuItem(
          value: 'youtube',
          child: item(
            Icons.smart_display_outlined,
            l10n.communityWorkDetailViewOnYoutube,
          ),
        ),
        if (!own) ...[
          const PopupMenuDivider(),
          PopupMenuItem(
            value: 'report',
            child: item(
              Icons.flag_outlined,
              l10n.communityWorkDetailReportButton,
            ),
          ),
          PopupMenuItem(
            value: 'mute',
            child: item(
              Icons.visibility_off_outlined,
              l10n.communityMuteConfirmAction,
            ),
          ),
          if (service.isBackendConnected)
            PopupMenuItem(
              value: 'block',
              child: item(Icons.block, l10n.communityBlockAuthor),
            ),
        ],
      ],
    );
  }
}

/// 縦画面モードの操作（印と、下に小さな数）。見た目の印は小さくするが、
/// 押せる所は48pxのまま残す。
class _ShortsAction extends StatelessWidget {
  const _ShortsAction({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
    this.iconColor,
    this.selected,
  });

  /// 入切の操作（フォロー・ブックマーク・リポスト・開いた欄）の今の状態。
  final bool? selected;
  final IconData icon;
  final String? label;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        toggled: selected,
        label: tooltip,
        child: InkResponse(
          onTap: onPressed,
          radius: 24,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              // 数の付くもの（ブックマーク・リポスト）と付かないもので印の
              // 高さを揃える（所有者の指定、2026-12-08）。
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                Icon(icon, size: 22, color: iconColor ?? scheme.onSurface),
                if (label != null)
                  ExcludeSemantics(
                    child: Text(
                      label!,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// タグ（押すと作品広場でそのタグを探す）。黒い地の上の細い縁の丸い札。
class _ShortsTag extends StatelessWidget {
  const _ShortsTag({
    required this.tag,
    required this.locked,
    required this.onPressed,
  });

  final String tag;
  final bool locked;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ActionChip(
      avatar: locked
          ? Icon(Icons.lock_outline, size: 13, color: scheme.onSurfaceVariant)
          : null,
      label: Text('#$tag'),
      labelStyle: const TextStyle(fontSize: 12),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onPressed: onPressed,
    );
  }
}

class _EndBehaviorMenuItem extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String label;

  const _EndBehaviorMenuItem({
    required this.selected,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: selected ? AccentTextTheme.of(context) : null,
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(label)),
        if (selected)
          Icon(Icons.check, size: 18, color: AccentTextTheme.of(context)),
      ],
    );
  }
}

class _InfoItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoItem({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 3),
        Text(text, style: TextStyle(fontSize: 12, color: color)),
      ],
    );
  }
}
