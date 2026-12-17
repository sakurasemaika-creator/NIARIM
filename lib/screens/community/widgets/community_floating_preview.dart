import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../config/font_fallback.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/community_work.dart';
import '../../../router.dart';
import '../../../services/community_local_video_store.dart';
import '../../../services/community_preview_service.dart';
import '../../../services/community_service.dart';
import '../../../services/api/community_api.dart';
import 'community_local_video_player.dart';
import 'community_playback_status_view.dart';
import '../../../widgets/ad_banner_mock_widget.dart';
import '../../../widgets/drag_handle_bar.dart';
import '../../../widgets/info_glyph.dart';
import '../../../widgets/resize_corner_glyph.dart';
import 'community_youtube_player.dart';

/// Opens [work] from a list: the floating preview, except a made-for-kids
/// work, which never enters the preview and opens on its detail screen
/// instead (where it plays and the comments-disabled explanation shows).
void openCommunityFloatingPreview(BuildContext context, CommunityWork work) {
  if (work.youtubeMadeForKids) {
    context.read<CommunityPreviewService?>()?.close();
    appRouter.push('/community/work/${work.id}');
    return;
  }
  context.read<CommunityPreviewService>().show(work);
}

/// App-wide preview state survives navigation. The YouTube IFrame player is
/// mounted only after a fresh backend visibility check succeeds.
class CommunityFloatingPreview extends StatefulWidget {
  const CommunityFloatingPreview({super.key, this.obscured = false});

  final bool obscured;

  @override
  State<CommunityFloatingPreview> createState() =>
      _CommunityFloatingPreviewState();
}

class _CommunityFloatingPreviewState extends State<CommunityFloatingPreview> {
  /// Where the preview first opens: at the bottom right, just above the
  /// plaza's floating buttons (16px margin, a 56px button and 16px).
  static const double _defaultBottomGap = 88;

  /// The shortest drag handle (a narrow window shortens it from
  /// [DragHandleBar.barWidth]) and the room kept on each side of it.
  static const double _gripShortest = 24;
  static const double _gripSideRoom = 8;

  /// The gap between Details and close, so a tap near their boundary on a
  /// small screen does not hit the other one.
  static const double _detailsCloseGap = 8;

  /// The round Details button (an "i") where the words would crowd the row:
  /// its outline and mark. Pressing still has 48 × 48.
  static const double _detailsRoundSize = 36;
  static const double _detailsMarkSize = 20;

  /// The row's height; the words are used only where they keep it.
  static const double _rowHeight = 48;

  /// The bottom-right corner, pointer and scale where a resize drag started.
  Offset? _resizeCorner;
  Offset? _resizeStartPointer;
  double? _resizeStartScale;

  void _endResizeDrag() {
    _resizeCorner = null;
    _resizeStartPointer = null;
    _resizeStartScale = null;
  }

  bool _isPlaying = true;
  CommunityPlaybackStatus _playbackStatus = CommunityPlaybackStatus.checking;

  /// 投稿時に端末内に残した控えの動画。本人の作品で YouTube で再生
  /// できないときだけ再生する（予約投稿・非公開・削除済み）。
  File? _localVideoFile;
  bool _localVideoChecked = false;
  bool _localVideoFailed = false;
  String? _lastWorkId;
  bool? _showingPlayer;
  int _playbackCheckEpoch = 0;
  final _resizeFocusKey = GlobalKey();
  final _closeFocusKey = GlobalKey();
  final _detailsFocusKey = GlobalKey();
  final _resizeFocus = FocusNode(debugLabel: 'Community preview resize');
  final _detailsFocus = FocusNode(debugLabel: 'Community preview details');
  final _closeFocus = FocusNode(debugLabel: 'Community preview close');

  /// Recheck at each action boundary: privacy can change after a preview opens.
  /// Discard stale replies from previous checks or another preview.
  Future<CommunityPlaybackStatus?> _checkPlayback(String workId) async {
    final epoch = ++_playbackCheckEpoch;
    final result = await context.read<CommunityService>().playbackStatus(
      workId,
    );
    final status = result.status;
    if (!mounted ||
        _lastWorkId != workId ||
        epoch != _playbackCheckEpoch ||
        context.read<CommunityPreviewService>().work?.id != workId) {
      return null;
    }
    if (status != CommunityPlaybackStatus.available) {
      await _loadLocalVideo(workId);
      if (!mounted || _lastWorkId != workId) return null;
    }
    final community = context.read<CommunityService>();
    final known =
        community.byId(workId) ?? context.read<CommunityPreviewService>().work;
    final canPlayLocalCopy =
        _localVideoFile != null &&
        !_localVideoFailed &&
        known != null &&
        community.isOwnWork(known);
    setState(() {
      _playbackStatus = status;
      // 本人の控えを再生できるなら止めない。それ以外は今まで通り止める。
      if (status != CommunityPlaybackStatus.available && !canPlayLocalCopy) {
        _isPlaying = false;
      }
    });
    return status;
  }

  Future<void> _loadLocalVideo(String workId) async {
    final file = await CommunityLocalVideoStore().fileFor(workId);
    if (mounted && _lastWorkId == workId) {
      setState(() {
        _localVideoFile = file;
        _localVideoChecked = true;
      });
    }
  }

  Future<void> _openDetailsIfAvailable(String workId) async {
    if (_lastWorkId != workId) return;
    final community = context.read<CommunityService>();
    final owned = community.byId(workId);
    // The signed-in poster may still inspect and manage their own private
    // work. Public viewers must pass the fresh visibility preflight below.
    if (owned != null && community.isOwnWork(owned)) {
      context.read<CommunityPreviewService>().close();
      appRouter.push('/community/work/$workId');
      return;
    }
    setState(() => _playbackStatus = CommunityPlaybackStatus.checking);
    final status = await _checkPlayback(workId);
    if (status != CommunityPlaybackStatus.available ||
        !mounted ||
        context.read<CommunityPreviewService>().work?.id != workId) {
      return;
    }
    context.read<CommunityPreviewService>().close();
    appRouter.push('/community/work/$workId');
  }

  void _retryPlayback() {
    final workId = _lastWorkId;
    if (workId == null) return;
    setState(() => _playbackStatus = CommunityPlaybackStatus.checking);
    _checkPlayback(workId);
  }

  /// Opens the video on YouTube itself. An age-restricted video stays in
  /// the plaza, but the embedded player refuses it, so the preview shows
  /// a "Watch on YouTube" button instead.
  Future<void> _openYoutube(String workId) async {
    if (!CommunityYoutubePlayer.isValidVideoId(workId)) return;
    final url = Uri.https('www.youtube.com', '/watch', {'v': workId});
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Opening externally is best-effort; the preview stays open.
    }
  }

  Widget _ageRestrictedWatchButton(String workId, double height) {
    return SizedBox(
      height: height,
      child: Center(
        child: FilledButton.icon(
          key: const Key('communityPreviewWatchOnYoutube'),
          onPressed: () => _openYoutube(workId),
          icon: const Icon(Icons.smart_display_outlined),
          label: Text(
            AppLocalizations.of(context)!.communityWorkDetailViewOnYoutube,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _resizeFocus.dispose();
    _detailsFocus.dispose();
    _closeFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<CommunityPreviewService>();
    final opened = service.work;
    if (opened == null) {
      _lastWorkId = null;
      _showingPlayer = null;
      return const SizedBox.shrink();
    }
    if (_lastWorkId != opened.id) {
      _lastWorkId = opened.id;
      _isPlaying = service.startPlaying;
      _showingPlayer = null;
      _localVideoFile = null;
      _localVideoChecked = false;
      _localVideoFailed = false;
      _playbackStatus = CommunityPlaybackStatus.checking;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _lastWorkId == opened.id) _checkPlayback(opened.id);
      });
    }
    final community = context.watch<CommunityService>();
    final work = community.byId(opened.id) ?? opened;
    // A work freshly observed as made for kids leaves the preview at once
    // (it plays on the detail screen instead), even if it was opened
    // before the flag was known.
    if (work.youtubeMadeForKids) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (service.work?.id == opened.id) service.close();
      });
      return const SizedBox.shrink();
    }
    if (!community.isOwnWork(work) &&
        !work.isUnavailable &&
        work.isNiarimPublished &&
        !community.isDiscoverableForViewer(work)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (service.work?.id == opened.id) service.close();
      });
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final barColor = theme.cardTheme.color ?? theme.colorScheme.surface;
    final controlColor =
        theme.appBarTheme.foregroundColor ?? theme.colorScheme.onSurface;
    final media = MediaQuery.of(context);
    final leftLimit = media.padding.left;
    final topLimit = media.padding.top + kPersistentHorizontalAdMockExtent;
    final availableWidth = math.max(
      0.0,
      media.size.width - leftLimit - media.padding.right,
    );
    final availableHeight = math.max(
      0.0,
      media.size.height -
          topLimit -
          math.max(media.padding.bottom, media.viewInsets.bottom),
    );
    if (availableWidth == 0 || availableHeight == 0) {
      return const SizedBox.shrink();
    }
    // The preview takes the video's shape (the canvas the work was made on).
    final aspect = CommunityPreviewService.aspectOf(work);
    final smallest = CommunityPreviewService.smallestPlayerFor(aspect);
    const labelStyle = TextStyle(fontSize: 14, fontWeight: FontWeight.bold);
    final detailStyle =
        theme.textButtonTheme.style?.textStyle
            ?.resolve({})
            ?.merge(labelStyle) ??
        localizedHeadingStyle(context, labelStyle);
    final scaler = media.textScaler;
    final locale = Localizations.localeOf(context);
    final direction = Directionality.of(context);
    final text = TextPainter(
      text: TextSpan(
        text: l10n.communityFloatingPreviewDetailButton,
        style: detailStyle,
      ),
      textScaler: scaler,
      locale: locale,
      textDirection: direction,
    )..layout();
    final detailsWidth = math.max(48.0, text.width + 20);
    final detailsTextHeight = text.height;
    text.dispose();
    final hintStyle = theme.textTheme.bodySmall;
    // Every control is on one row along the top edge, above the player (never
    // over it), laid out like the focus window's header: resize at the left
    // end, the drag handle in the middle, then Details (the window's own
    // action, where the focus window keeps its menu) and close at the right
    // end. The whole row moves the preview. Play and pause are YouTube's own
    // controls in the player. Details is outlined so it reads as a button:
    // the words with 4px above and below where they fit in the 48px row
    // (ordinary text sizes), else a round button with an "i" (large text,
    // narrow windows), so the row never grows.
    final detailsOutlineHeight = math.max(28.0, detailsTextHeight + 8);
    final wordsFitRow = detailsOutlineHeight + 16 <= _rowHeight;
    const textRowHeight = _rowHeight;
    const minSide = CommunityPreviewService.minSide;
    // The largest scale whose player and row still fit on the screen.
    final fittingScale = math.min(
      availableWidth / smallest.width,
      (availableHeight - textRowHeight) / smallest.height,
    );
    final largestScale = math.max(
      1.0,
      math.min(CommunityPreviewService.largestScaleFor(aspect), fittingScale),
    );
    _PreviewLayout layoutFor(double scale) {
      var player = CommunityPreviewService.playerSizeAt(aspect, scale);
      // Shrink to the screen keeping the shape; never under YouTube's
      // 200 × 200 (where the shape does not fit, YouTube shows the video
      // inside the 200px side with bars).
      final fit = math.min(1.0, fittingScale / (player.width / smallest.width));
      if (fit < 1) {
        player = Size(
          math.max(minSide, player.width * fit),
          math.max(minSide, player.height * fit),
        );
      }
      // Whole pixels keep the window and its controls crisp.
      player = Size(
        math.min(availableWidth, player.width.roundToDouble()),
        player.height.roundToDouble(),
      );
      final showPlayer =
          player.width >= minSide &&
          player.width <= availableWidth &&
          player.height + textRowHeight <= availableHeight;
      final w = math.min(player.width, availableWidth);
      // The drag handle stays in the middle of the window with room on both
      // sides; Details is words where that still leaves the handle room.
      final left = showPlayer ? 48.0 : 0.0;
      double centredGrip(double detailsHit) => math.min(
        DragHandleBar.barWidth,
        2 *
            (math.min(
                  w / 2 - left,
                  w / 2 - detailsHit - _detailsCloseGap - 48,
                ) -
                _gripSideRoom),
      );
      final detailsAsText =
          wordsFitRow && centredGrip(detailsWidth) >= _gripShortest;
      var gripWidth = centredGrip(detailsAsText ? detailsWidth : 48);
      var gripLeft = (w - gripWidth) / 2;
      if (gripWidth < _gripShortest) {
        // Too narrow for the middle: the handle sits between resize and
        // Details.
        final slot = w - left - 48 - _detailsCloseGap - 48;
        gripWidth = (slot - 2 * _gripSideRoom).clamp(
          math.min(_gripShortest, math.max(0.0, slot)),
          DragHandleBar.barWidth,
        );
        gripLeft = left + (slot - gripWidth) / 2;
      }
      const rowHeight = _rowHeight;
      var below = player.height;
      if (!showPlayer) {
        final hint = TextPainter(
          text: TextSpan(
            text: l10n.communityFloatingPreviewCompactHint,
            style: hintStyle,
          ),
          textScaler: scaler,
          locale: locale,
          textDirection: direction,
        )..layout(maxWidth: math.max(1, w - 24));
        below = hint.height + 24;
        hint.dispose();
      }
      return _PreviewLayout(
        showPlayer: showPlayer,
        detailsAsText: detailsAsText,
        gripWidth: gripWidth,
        gripLeft: gripLeft,
        rowHeight: rowHeight,
        playerHeight: player.height,
        size: Size(w, math.min(availableHeight, rowHeight + below)),
      );
    }

    final layout = layoutFor(service.scale);
    final width = layout.size.width;
    final showPlayer = layout.showPlayer;
    final detailsAsText = layout.detailsAsText;
    final rowHeight = layout.rowHeight;
    final playerHeight = layout.playerHeight;
    final height = layout.size.height;
    if (_showingPlayer != showPlayer) {
      final shouldFocus =
          _showingPlayer == null ||
          [
            _resizeFocus,
            _detailsFocus,
            _closeFocus,
          ].any((node) => node.hasFocus);
      _showingPlayer = showPlayer;
      // Keep focus when resize replaces a focused player with its fallback.
      // A field or dialog outside this preview retains its own focus.
      if (shouldFocus) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              service.work?.id == work.id &&
              _showingPlayer == showPlayer) {
            final target = _detailsFocus;
            target.requestFocus();
            if (!showPlayer && target.context != null) {
              Scrollable.ensureVisible(target.context!, alignment: 1);
            }
          }
        });
      }
    }
    Offset boundedFor(Offset value, Size size) => Offset(
      value.dx.clamp(leftLimit, leftLimit + availableWidth - size.width),
      value.dy.clamp(topLimit, topLimit + availableHeight - size.height),
    );
    Offset boundedPosition(Offset value) => boundedFor(value, layout.size);
    final position = boundedPosition(
      service.position ??
          Offset(
            leftLimit + availableWidth - width - 16,
            topLimit + availableHeight - height - _defaultBottomGap,
          ),
    );

    void moveBy(Offset delta) => service.updatePosition(
      boundedPosition(boundedPosition(service.position ?? position) + delta),
    );
    // The scale on the screen now (under the desired one where the screen
    // is small).
    final shownScale = math.max(1.0, math.min(service.scale, largestScale));

    // As in the focus window, the resize control is at the top-left and the
    // bottom-right corner stays where it is: drag left or up to grow. The
    // window keeps the video's shape.
    Offset bottomRight() => position + Offset(width, height);
    void resizeFrom(Offset corner, double scale) {
      final widest = (corner.dx - leftLimit) / smallest.width;
      service.updateScale(
        math.max(1.0, math.min(scale, math.min(largestScale, widest))),
      );
      final size = layoutFor(service.scale).size;
      service.updatePosition(
        boundedFor(corner - Offset(size.width, size.height), size),
      );
    }

    void resize(double scale) => resizeFrom(bottomRight(), scale);
    // A key press or a read-out step moves the window's width by 24px.
    final step = 24 / smallest.width;
    void cycleSize() => resize(
      shownScale >= largestScale - .001 ? 1 : shownScale + 80 / smallest.width,
    );
    String widthAt(double scale) =>
        '${layoutFor(math.max(1.0, math.min(scale, largestScale))).size.width.round()} px';

    final resizeControl = Focus(
      key: _resizeFocusKey,
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        if (HardwareKeyboard.instance.isAltPressed) {
          return KeyEventResult.ignored;
        }
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.arrowLeft ||
            key == LogicalKeyboardKey.arrowDown) {
          resize(shownScale - step);
        } else if (key == LogicalKeyboardKey.arrowRight ||
            key == LogicalKeyboardKey.arrowUp) {
          resize(shownScale + step);
        } else if (key == LogicalKeyboardKey.home) {
          resize(1);
        } else if (key == LogicalKeyboardKey.end) {
          resize(largestScale);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: Semantics(
        value: '${width.round()} px',
        increasedValue: widthAt(shownScale + step),
        decreasedValue: widthAt(shownScale - step),
        onIncrease: shownScale < largestScale - .001
            ? () => resize(shownScale + step)
            : null,
        onDecrease: shownScale > 1.001 ? () => resize(shownScale - step) : null,
        child: GestureDetector(
          // The control follows the finger from where it was pressed.
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (event) {
            _resizeFocus.requestFocus();
            _resizeCorner = bottomRight();
            _resizeStartPointer = event.globalPosition;
            _resizeStartScale = shownScale;
          },
          onPanUpdate: (event) {
            final corner = _resizeCorner;
            final start = _resizeStartPointer;
            final startScale = _resizeStartScale;
            if (corner == null || start == null || startScale == null) return;
            final moved = event.globalPosition - start;
            // The window keeps the video's shape: follow whichever way the
            // pointer went further (left or up grows it).
            final player = CommunityPreviewService.playerSizeAt(
              aspect,
              startScale,
            );
            final byX = -moved.dx / player.width;
            final byY = -moved.dy / player.height;
            resizeFrom(
              corner,
              startScale * (1 + (byX.abs() >= byY.abs() ? byX : byY)),
            );
          },
          onPanEnd: (_) => _endResizeDrag(),
          onPanCancel: _endResizeDrag,
          child: IconButton(
            key: const Key('communityPreviewResize'),
            focusNode: _resizeFocus,
            tooltip: l10n.communityFloatingPreviewResizeTooltip,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            visualDensity: VisualDensity.standard,
            mouseCursor: SystemMouseCursors.resizeUpLeft,
            icon: ResizeCornerGlyph(color: controlColor),
            onPressed: () {
              _resizeFocus.requestFocus();
              cycleSize();
            },
          ),
        ),
      ),
    );
    final close = KeyedSubtree(
      key: _closeFocusKey,
      child: IconButton(
        key: const Key('communityPreviewClose'),
        focusNode: _closeFocus,
        tooltip: l10n.commonClose,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        visualDensity: VisualDensity.standard,
        icon: Icon(Icons.close, size: 18, color: controlColor),
        onPressed: service.close,
      ),
    );
    final detailsStyle = OutlinedButton.styleFrom(
      foregroundColor: controlColor,
      textStyle: detailStyle,
      side: BorderSide(color: Color.lerp(barColor, controlColor, 0.55)!),
      minimumSize: detailsAsText
          ? Size(48, detailsOutlineHeight)
          : const Size.square(_detailsRoundSize),
      fixedSize: detailsAsText ? null : const Size.square(_detailsRoundSize),
      padding: detailsAsText
          ? const EdgeInsets.symmetric(horizontal: 10)
          : EdgeInsets.zero,
      shape: detailsAsText ? null : const CircleBorder(),
      // The outline is drawn at its own size; pressing still has 48 × 48.
      tapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      foregroundBuilder: (context, states, child) =>
          child ?? const SizedBox.shrink(),
    );
    final detailButton = KeyedSubtree(
      key: _detailsFocusKey,
      child: detailsAsText
          ? OutlinedButton(
              key: const Key('communityPreviewDetails'),
              focusNode: _detailsFocus,
              style: detailsStyle,
              onPressed: () => _openDetailsIfAvailable(work.id),
              child: Text(l10n.communityFloatingPreviewDetailButton),
            )
          : Tooltip(
              message: l10n.communityFloatingPreviewDetailButton,
              child: OutlinedButton(
                key: const Key('communityPreviewDetails'),
                focusNode: _detailsFocus,
                style: detailsStyle,
                onPressed: () => _openDetailsIfAvailable(work.id),
                child: Semantics(
                  label: l10n.communityFloatingPreviewDetailButton,
                  child: InfoGlyph(color: controlColor, size: _detailsMarkSize),
                ),
              ),
            ),
    );
    // The drag handle marks the middle of the window; the whole row moves
    // the preview.
    final grip = Positioned(
      left: layout.gripLeft,
      top: (rowHeight - DragHandleBar.barHeight) / 2,
      width: layout.gripWidth,
      height: DragHandleBar.barHeight,
      child: Semantics(
        hint: l10n.communityFloatingPreviewMoveHint,
        child: DragHandleBar(
          gap: 0,
          width: layout.gripWidth,
          barKey: const Key('communityPreviewGripBar'),
        ),
      ),
    );
    // The row is the grip: drag it (anywhere but on a button) to move the
    // preview.
    final controls = MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: GestureDetector(
        key: const Key('communityPreviewGrip'),
        behavior: HitTestBehavior.opaque,
        onPanStart: (_) => service.updatePosition(position),
        onPanUpdate: (event) => moveBy(event.delta),
        child: Container(
          key: const Key('communityPreviewControls'),
          color: barColor,
          child: SizedBox(
            height: rowHeight,
            child: Stack(
              children: [
                Row(
                  children: [
                    if (showPlayer) resizeControl,
                    const Spacer(),
                    detailButton,
                    const SizedBox(width: _detailsCloseGap),
                    close,
                  ],
                ),
                grip,
              ],
            ),
          ),
        ),
      ),
    );
    return Positioned(
      left: position.dx,
      top: position.dy,
      child: SizedBox(
        width: width,
        height: height,
        // This surface lives outside the router's Navigator. A local overlay
        // supplies real hover/long-press tooltips without depending on a route.
        child: Offstage(
          offstage: widget.obscured,
          child: ExcludeFocus(
            excluding: widget.obscured,
            child: Overlay.wrap(
              clipBehavior: Clip.none,
              child: FocusTraversalGroup(
                policy: WidgetOrderTraversalPolicy(),
                child: Focus(
                  canRequestFocus: false,
                  onKeyEvent: (_, event) {
                    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
                      return KeyEventResult.ignored;
                    }
                    final key = event.logicalKey;
                    if (key == LogicalKeyboardKey.escape) {
                      service.close();
                      return KeyEventResult.handled;
                    }
                    if (!HardwareKeyboard.instance.isAltPressed) {
                      return KeyEventResult.ignored;
                    }
                    final delta = switch (key) {
                      LogicalKeyboardKey.arrowLeft => const Offset(-16, 0),
                      LogicalKeyboardKey.arrowRight => const Offset(16, 0),
                      LogicalKeyboardKey.arrowUp => const Offset(0, -16),
                      LogicalKeyboardKey.arrowDown => const Offset(0, 16),
                      _ => Offset.zero,
                    };
                    if (delta == Offset.zero) return KeyEventResult.ignored;
                    moveBy(delta);
                    return KeyEventResult.handled;
                  },
                  child: Material(
                    key: const Key('communityPreviewSurface'),
                    // Avoid the heavy, almost black elevation shadow shown
                    // as an outline around the floating preview.
                    elevation: 0,
                    color: barColor,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      // Give real YouTube player its touch gestures; drag the toolbar.
                      onPanStart: showPlayer
                          ? null
                          : (_) => service.updatePosition(position),
                      onPanUpdate: showPlayer
                          ? null
                          : (event) => moveBy(event.delta),
                      child: SingleChildScrollView(
                        physics: showPlayer
                            ? const NeverScrollableScrollPhysics()
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            controls,
                            if (showPlayer)
                              Semantics(
                                hint: l10n.communityFloatingPreviewMoveHint,
                                child: SizedBox(
                                  key: const Key('communityPreviewPlayer'),
                                  height: playerHeight,
                                  child:
                                      _playbackStatus !=
                                              CommunityPlaybackStatus
                                                  .available &&
                                          _playbackStatus !=
                                              CommunityPlaybackStatus
                                                  .checking &&
                                          community.isOwnWork(work) &&
                                          _localVideoFile != null &&
                                          !_localVideoFailed
                                      ? CommunityLocalVideoPlayer(
                                          key: ValueKey(
                                            'communityPreviewLocal-${work.id}',
                                          ),
                                          file: _localVideoFile!,
                                          playing: _isPlaying,
                                          startSeconds: service.startSeconds,
                                          onPlayingChanged: (playing) {
                                            if (mounted &&
                                                _lastWorkId == work.id &&
                                                _isPlaying != playing) {
                                              setState(
                                                () => _isPlaying = playing,
                                              );
                                            }
                                          },
                                          onFailed: () {
                                            if (mounted) {
                                              setState(
                                                () => _localVideoFailed = true,
                                              );
                                            }
                                          },
                                        )
                                      : _playbackStatus !=
                                            CommunityPlaybackStatus.available
                                      ? CommunityPlaybackStatusView(
                                          status: _playbackStatus,
                                          onRetry: _retryPlayback,
                                          // 本人の作品で控えが無いときは、
                                          // 端末内の元の動画が無いことが
                                          // 理由だと分かる文言にする。
                                          localVideoMissing:
                                              community.isOwnWork(work) &&
                                              _localVideoChecked &&
                                              _localVideoFile == null &&
                                              (_playbackStatus ==
                                                      CommunityPlaybackStatus
                                                          .private ||
                                                  _playbackStatus ==
                                                      CommunityPlaybackStatus
                                                          .deleted ||
                                                  _playbackStatus ==
                                                      CommunityPlaybackStatus
                                                          .unavailable),
                                        )
                                      : work.youtubeAgeRestricted
                                      ? _ageRestrictedWatchButton(
                                          work.id,
                                          playerHeight,
                                        )
                                      : CommunityYoutubePlayer(
                                          key: ValueKey(
                                            'communityPreviewYoutube-${work.id}',
                                          ),
                                          videoId: work.id,
                                          playing: _isPlaying,
                                          startSeconds: service.startSeconds,
                                          validatePlayback: () async =>
                                              await _checkPlayback(work.id) ==
                                              CommunityPlaybackStatus.available,
                                          onPlayingChanged: (playing) {
                                            if (mounted &&
                                                _lastWorkId == work.id &&
                                                _playbackStatus ==
                                                    CommunityPlaybackStatus
                                                        .available &&
                                                _isPlaying != playing) {
                                              setState(
                                                () => _isPlaying = playing,
                                              );
                                            }
                                          },
                                        ),
                                ),
                              )
                            else
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(
                                  l10n.communityFloatingPreviewCompactHint,
                                  key: const Key('communityPreviewCompactHint'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: controlColor,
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
          ),
        ),
      ),
    );
  }
}

/// The size of the floating preview for one width.
class _PreviewLayout {
  const _PreviewLayout({
    required this.showPlayer,
    required this.detailsAsText,
    required this.gripWidth,
    required this.gripLeft,
    required this.rowHeight,
    required this.playerHeight,
    required this.size,
  });

  final bool showPlayer;
  final bool detailsAsText;

  /// The drag handle's width and where it starts in the row.
  final double gripWidth;
  final double gripLeft;
  final double rowHeight;
  final double playerHeight;
  final Size size;
}
