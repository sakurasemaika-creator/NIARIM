import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../../../config/font_fallback.dart';

import 'package:provider/provider.dart';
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
              // 広い画面（PC・タブレット）は右端に前後の作品へ送るボタン。
              final wide = box.maxWidth >= 600;
              return Column(
                children: [
                  _buildTopBar(context, l10n, count),
                  Expanded(
                    child: wide
                        ? Row(
                            children: [
                              Expanded(child: pages),
                              _buildStepButtons(l10n, count),
                            ],
                          )
                        : pages,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static const double _kShortsTopBarHeight = 48;

  /// 上の帯（プレーヤーの外）：閉じる・いま何本目か・再生が終わったときの動き。
  Widget _buildTopBar(BuildContext context, AppLocalizations l10n, int count) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: _kShortsTopBarHeight,
      child: Row(
        children: [
          IconButton(
            tooltip: l10n.communityShortsModeExitTooltip,
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Center(
              child: count == 0
                  ? null
                  : Text(
                      '${(_currentIndex + 1).clamp(1, count)} / $count',
                      key: const Key('communityShortsPosition'),
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
            ),
          ),
          PopupMenuButton<CommunityShortsEndBehavior>(
            tooltip: l10n.communityShortsEndBehaviorTooltip,
            initialValue: _endBehavior,
            onSelected: _setEndBehavior,
            icon: Icon(
              _endBehavior == CommunityShortsEndBehavior.loopCurrent
                  ? Icons.repeat_one_rounded
                  : Icons.vertical_align_bottom_rounded,
            ),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: CommunityShortsEndBehavior.loopCurrent,
                child: _EndBehaviorMenuItem(
                  selected:
                      _endBehavior == CommunityShortsEndBehavior.loopCurrent,
                  icon: Icons.repeat_one_rounded,
                  label: l10n.communityShortsEndBehaviorLoop,
                ),
              ),
              PopupMenuItem(
                value: CommunityShortsEndBehavior.autoAdvance,
                child: _EndBehaviorMenuItem(
                  selected:
                      _endBehavior == CommunityShortsEndBehavior.autoAdvance,
                  icon: Icons.vertical_align_bottom_rounded,
                  label: l10n.communityShortsEndBehaviorAutoAdvance,
                ),
              ),
            ],
          ),
        ],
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
    required this.isCurrentPage,
    required this.isBookmarked,
    required this.onToggleBookmark,
    required this.onPlaybackEnded,
  });

  final CommunityWork work;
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
    final status = await context.read<CommunityService>().playbackStatus(id);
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
    final status = await context.read<CommunityService>().playbackStatus(id);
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
      return SafeArea(
        child: Center(
          child: CommunityPlaybackStatusView(status: _status, onRetry: _verify),
        ),
      );
    }
    return _ShortsPage(
      work: widget.work,
      isCurrentPage: ModalRoute.isCurrentOf(context) ?? true,
      isBookmarked: widget.isBookmarked,
      onToggleBookmark: widget.onToggleBookmark,
      onPlaybackEnded: _handlePlaybackEnded,
      validatePlayback: _validateNativePlay,
    );
  }
}

/// 動画の右の操作の列の幅。
const double _kShortsRailWidth = 64;

/// 動画の下の2行（タイトルと投稿者）の高さ。
const double _kShortsCaptionHeight = 64;

/// 縦画面モードの1つの作品（所有者の提案、2026-12-01）。動画（YouTubeの
/// プレーヤー）は左上に寄せ、右に操作の列（作者・フォロー・ブックマーク・
/// リポスト・コメント・概要欄・その他）、下にタイトルと投稿者の2行が入る
/// 大きさにする。YouTubeの埋め込みの決まりで、プレーヤーの上には何も
/// 重ねられないので、3つのアプリが動画の上に置く操作はすべて動画の外に置く。
/// 動画の下にまだ空きがあれば、タグと制作情報を続けて出す。高さの低い画面
/// （横向きのスマホ）では、タイトルと投稿者を操作の列の右に置く。
class _ShortsPage extends StatelessWidget {
  final CommunityWork work;
  final bool isCurrentPage;
  final bool isBookmarked;
  final VoidCallback onToggleBookmark;
  final void Function(VoidCallback? onLoopCurrent) onPlaybackEnded;
  final Future<bool> Function() validatePlayback;

  const _ShortsPage({
    required this.work,
    required this.isCurrentPage,
    required this.isBookmarked,
    required this.onToggleBookmark,
    required this.onPlaybackEnded,
    required this.validatePlayback,
  });

  @override
  Widget build(BuildContext context) {
    // The whole player is the native YouTube IFrame surface. NIARIM's own
    // controls never cover it (nor its controls).
    final player = CommunityYoutubePlayer(
      key: ValueKey('communityShortsYoutube-${work.id}'),
      videoId: work.id,
      playing: isCurrentPage,
      onEnded: (replay) => onPlaybackEnded(replay),
      validatePlayback: validatePlayback,
    );
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, box) {
          // 高さの低い画面（横向きのスマホ）と、高さいっぱいの動画の横に
          // 余りのある画面（PC・タブレットの横向き）は、タイトルと投稿者を
          // 操作の列の右に置く。
          const gap = 8.0;
          const besideWidth = 300.0;
          final captionBeside =
              box.maxHeight < 480 ||
              box.maxWidth - box.maxHeight * 9 / 16 - _kShortsRailWidth >=
                  besideWidth;
          final maxVideoWidth =
              box.maxWidth -
              _kShortsRailWidth -
              (captionBeside ? math.min(besideWidth, box.maxWidth * .3) : 0);
          final maxVideoHeight =
              box.maxHeight - (captionBeside ? 0 : _kShortsCaptionHeight + gap);
          final videoWidth = math.max(
            0.0,
            math.min(maxVideoWidth, maxVideoHeight * 9 / 16),
          );
          final videoHeight = videoWidth * 16 / 9;
          final group = Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                key: const Key('communityShortsPlayerBox'),
                width: videoWidth,
                height: videoHeight,
                child: ColoredBox(color: Colors.black, child: player),
              ),
              SizedBox(
                width: _kShortsRailWidth,
                height: videoHeight,
                child: _ShortsRail(
                  work: work,
                  isBookmarked: isBookmarked,
                  onToggleBookmark: onToggleBookmark,
                ),
              ),
            ],
          );
          if (captionBeside) {
            final captionWidth = math.min(
              besideWidth + 60,
              box.maxWidth - videoWidth - _kShortsRailWidth,
            );
            return Align(
              alignment: box.maxHeight < 480
                  ? Alignment.topLeft
                  : Alignment.topCenter,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  group,
                  SizedBox(
                    width: captionWidth,
                    height: box.maxHeight,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(8, 0, 12, 8),
                      child: _ShortsCaption(work: work, more: true),
                    ),
                  ),
                ],
              ),
            );
          }
          // スマホは幅で決まり、左上に寄せる。PC・タブレットは高さで決まり、
          // 余った横幅の真ん中に置く。
          final centred = box.maxWidth - videoWidth - _kShortsRailWidth > 120;
          return Align(
            alignment: centred ? Alignment.topCenter : Alignment.topLeft,
            child: SizedBox(
              width: videoWidth + _kShortsRailWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  group,
                  const SizedBox(height: gap),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: _ShortsCaption(work: work, more: true),
                    ),
                  ),
                ],
              ),
            ),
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
              const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        InkWell(
          onTap: () => _openAuthorWorks(context, work),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Flexible(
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
        if (more) ...[
          if (work.tags.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in work.tags)
                  _ShortsTag(
                    tag: tag,
                    locked: work.lockedTags.contains(tag),
                    onPressed: () => appRouter.push('/community', extra: tag),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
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
      spacing: 14,
      runSpacing: 6,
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
        _InfoItem(
          icon: Icons.play_arrow_rounded,
          text: formatCompactCount(work.viewCount, languageCode),
        ),
      ],
    );
  }
}

/// 動画の右の操作の列（3つのアプリの右の列と同じ使い方。動画の上ではなく
/// 隣に置く）：作者・フォロー・ブックマーク・リポスト・コメント・概要欄・
/// その他（作品の詳細・YouTubeで見る・通報・ミュート・ブロック）。親指の
/// 届く下に寄せ、入らない高さではスクロールする。
class _ShortsRail extends StatelessWidget {
  const _ShortsRail({
    required this.work,
    required this.isBookmarked,
    required this.onToggleBookmark,
  });

  final CommunityWork work;
  final bool isBookmarked;
  final VoidCallback onToggleBookmark;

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

    final items = <Widget>[
      // 作者（押すと作者のページ）。頭文字の丸は中立の面の色。
      Tooltip(
        message: work.authorName,
        child: Semantics(
          button: true,
          label: work.authorName,
          child: InkResponse(
            key: const Key('communityShortsAuthor'),
            onTap: () => _openAuthorWorks(context, work),
            radius: 28,
            child: SizedBox.square(
              dimension: 52,
              child: Center(
                child: CircleAvatar(
                  radius: 19,
                  backgroundColor: scheme.surfaceContainerHighest,
                  child: ExcludeSemantics(
                    child: Text(
                      work.authorName.substring(0, 1),
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      if (!own)
        _ShortsAction(
          key: const Key('communityShortsFollow'),
          icon: following ? Icons.how_to_reg : Icons.person_add_alt_1,
          iconColor: following ? AccentTextTheme.of(context) : null,
          label: null,
          tooltip: following
              ? l10n.communityFavoriteAuthorFollowing
              : l10n.communityFavoriteAuthorFollow,
          onPressed: () => reportFailedCommunityEdit(
            context,
            service,
            service.toggleFavoriteAuthor(work.authorId),
          ),
        ),
      _ShortsAction(
        key: const Key('communityShortsBookmark'),
        icon: isBookmarked ? Icons.bookmark : Icons.bookmark_border,
        iconColor: isBookmarked ? AccentTextTheme.of(context) : null,
        label: formatCompactCount(work.bookmarkCount, languageCode),
        tooltip: isBookmarked
            ? l10n.communityWorkDetailBookmarkRemove
            : l10n.communityWorkDetailBookmarkAdd,
        onPressed: onToggleBookmark,
      ),
      _ShortsAction(
        key: const Key('communityShortsRepost'),
        icon: Icons.repeat,
        iconColor: reposted ? AccentTextTheme.of(context) : null,
        label: formatCompactCount(reposts, languageCode),
        tooltip: reposted
            ? l10n.communityRepostedButton
            : l10n.communityRepostButton,
        onPressed: () => reportFailedCommunityEdit(
          context,
          service,
          service.toggleRepost(work.id),
        ),
      ),
      _ShortsAction(
        key: const Key('communityShortsComments'),
        icon: Icons.chat_bubble_outline,
        label: null,
        tooltip: l10n.communityYoutubeCommentHeading,
        onPressed: () => _showShortsSheet(
          context,
          (_, controller) => SingleChildScrollView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: CommunityYoutubeCommentsSection(
              key: ValueKey('communityShortsComments-${work.id}'),
              workId: work.id,
              initiallyExpanded: true,
              onOpenYouTube: () => _openOnYoutube(context, work.id),
            ),
          ),
        ),
      ),
      _ShortsAction(
        key: const Key('communityShortsAbout'),
        icon: Icons.article_outlined,
        label: null,
        tooltip: l10n.communityWorkMetadataDescription,
        // 作品の詳細の画面と同じ中身（プレーヤーを除く）。縦画面モードでも
        // 見られる情報・できる操作を減らさない。
        onPressed: () => _showShortsSheet(
          context,
          (_, controller) => CommunityWorkDetailScreen.embedded(
            workId: work.id,
            scrollController: controller,
          ),
        ),
      ),
      _ShortsMoreMenu(work: work, own: own),
    ];
    // 低い画面だけスクロールする。スクロールバーは出さない（列の幅が狭い）。
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: SingleChildScrollView(
        reverse: true,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Column(mainAxisSize: MainAxisSize.min, children: items),
        ),
      ),
    );
  }
}

/// 縦画面モードから開くシート（概要欄・コメント）。動画は後ろで再生を続け、
/// 閉じると同じ所に戻る。広い画面では幅を抑える。[builder]はシートの
/// スクロールを受け取って、スクロールする中身を返す。
Future<void> _showShortsSheet(
  BuildContext context,
  Widget Function(BuildContext, ScrollController) builder,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (sheetContext) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: .6,
    minChildSize: .3,
    maxChildSize: .95,
    builder: builder,
  ),
);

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
      tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
      icon: Icon(
        Icons.more_horiz,
        size: 28,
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

/// 縦画面モードの操作（印と、下に小さな数）。押せる所は48px。
class _ShortsAction extends StatelessWidget {
  const _ShortsAction({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
    this.iconColor,
  });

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
        label: tooltip,
        child: InkResponse(
          onTap: onPressed,
          radius: 28,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 26, color: iconColor ?? scheme.onSurface),
                if (label != null)
                  ExcludeSemantics(
                    child: Text(
                      label!,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11,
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
