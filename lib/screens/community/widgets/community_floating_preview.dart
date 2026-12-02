import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../config/font_fallback.dart';
import '../../../l10n/app_localizations.dart';
import '../../../router.dart';
import '../../../services/community_preview_service.dart';
import '../../../services/community_service.dart';
import '../../../services/api/community_api.dart';
import 'community_playback_status_view.dart';
import '../../../widgets/ad_banner_mock_widget.dart';
import '../../../widgets/drag_handle_bar.dart';
import '../../../widgets/resize_corner_glyph.dart';
import 'community_youtube_player.dart';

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
  /// The drag handle above Details and the space below it.
  static const double _gripBlock = DragHandleBar.barHeight + 4;

  /// The size of Details where it is an icon.
  static const double _detailsIconSize = 20;

  /// The bottom-right corner and pointer where a resize drag started.
  Offset? _resizeCorner;
  Offset? _resizeStartPointer;
  double? _resizeStartWidth;

  void _endResizeDrag() {
    _resizeCorner = null;
    _resizeStartPointer = null;
    _resizeStartWidth = null;
  }

  bool _isPlaying = true;
  CommunityPlaybackStatus _playbackStatus = CommunityPlaybackStatus.checking;
  String? _lastWorkId;
  bool? _showingPlayer;
  int _playbackCheckEpoch = 0;
  final _resizeFocusKey = GlobalKey();
  final _closeFocusKey = GlobalKey();
  final _playFocusKey = GlobalKey();
  final _detailsFocusKey = GlobalKey();
  final _playFocus = FocusNode(debugLabel: 'Community preview play');
  final _resizeFocus = FocusNode(debugLabel: 'Community preview resize');
  final _detailsFocus = FocusNode(debugLabel: 'Community preview details');
  final _closeFocus = FocusNode(debugLabel: 'Community preview close');

  /// Recheck at each action boundary: privacy can change after a preview opens.
  /// Discard stale replies from previous checks or another preview.
  Future<CommunityPlaybackStatus?> _checkPlayback(String workId) async {
    final epoch = ++_playbackCheckEpoch;
    final status = await context.read<CommunityService>().playbackStatus(
      workId,
    );
    if (!mounted ||
        _lastWorkId != workId ||
        epoch != _playbackCheckEpoch ||
        context.read<CommunityPreviewService>().work?.id != workId) {
      return null;
    }
    setState(() {
      _playbackStatus = status;
      if (status != CommunityPlaybackStatus.available) _isPlaying = false;
    });
    return status;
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

  Future<void> _resumeIfAvailable(String workId) async {
    if (_lastWorkId != workId || _isPlaying) return;
    setState(() => _playbackStatus = CommunityPlaybackStatus.checking);
    final status = await _checkPlayback(workId);
    if (status == CommunityPlaybackStatus.available &&
        mounted &&
        _lastWorkId == workId) {
      setState(() => _isPlaying = true);
    }
  }

  void _retryPlayback() {
    final workId = _lastWorkId;
    if (workId == null) return;
    setState(() => _playbackStatus = CommunityPlaybackStatus.checking);
    _checkPlayback(workId);
  }

  @override
  void dispose() {
    _playFocus.dispose();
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
      _playbackStatus = CommunityPlaybackStatus.checking;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _lastWorkId == opened.id) _checkPlayback(opened.id);
      });
    }
    final community = context.watch<CommunityService>();
    final work = community.byId(opened.id) ?? opened;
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
    final hasVideo = CommunityYoutubePlayer.isValidVideoId(work.id);
    final canPlay =
        hasVideo && _playbackStatus == CommunityPlaybackStatus.available;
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
    final width = math.min(service.width, availableWidth);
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
    final detailsWidth = math.max(64.0, text.width + 24);
    final detailsTextHeight = text.height;
    text.dispose();
    final hintStyle = theme.textTheme.bodySmall;
    // Every control is on one row along the top edge, above the player (never
    // over it), laid out like the focus window's header: resize at the left
    // end with play beside it, the drag handle stacked above Details in the
    // middle, and close at the right end. The whole row moves the preview.
    // Details is words where they fit there, else an icon.
    double rowHeightFor({required bool detailsAsText}) => math.max(
      48.0,
      _gripBlock + (detailsAsText ? detailsTextHeight : _detailsIconSize) + 16,
    );
    final textRowHeight = rowHeightFor(detailsAsText: true);
    _PreviewLayout layoutFor(double w) {
      final playerHeight = CommunityPreviewService.playerHeightFor(w);
      final showPlayer =
          w >= CommunityPreviewService.minWidth &&
          playerHeight + textRowHeight <= availableHeight;
      final iconButtons =
          1 + (showPlayer ? 1 : 0) + (showPlayer && canPlay ? 1 : 0);
      final detailsAsText = w - iconButtons * 48 >= detailsWidth;
      final rowHeight = rowHeightFor(detailsAsText: detailsAsText);
      var below = playerHeight;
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
        rowHeight: rowHeight,
        playerHeight: playerHeight,
        size: Size(w, math.min(availableHeight, rowHeight + below)),
      );
    }

    final layout = layoutFor(width);
    final showPlayer = layout.showPlayer;
    final detailsAsText = layout.detailsAsText;
    final rowHeight = layout.rowHeight;
    final playerHeight = layout.playerHeight;
    final height = layout.size.height;
    if (_showingPlayer != showPlayer) {
      final shouldFocus =
          _showingPlayer == null ||
          [
            _playFocus,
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
            final target = showPlayer && hasVideo ? _playFocus : _detailsFocus;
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
            topLimit + availableHeight - height - 16,
          ),
    );

    void moveBy(Offset delta) => service.updatePosition(
      boundedPosition(boundedPosition(service.position ?? position) + delta),
    );
    double currentWidth() => math.min(service.width, availableWidth);

    // As in the focus window, the resize control is at the top-left and the
    // bottom-right corner stays where it is: drag left or up to grow.
    Offset bottomRight() => position + Offset(width, height);
    void resizeFrom(Offset corner, double next) {
      final widest = math.max(
        CommunityPreviewService.minWidth,
        corner.dx - leftLimit,
      );
      service.updateWidth(
        math.min(next, widest),
        availableWidth: availableWidth,
      );
      final size = layoutFor(math.min(service.width, availableWidth)).size;
      service.updatePosition(
        boundedFor(corner - Offset(size.width, size.height), size),
      );
    }

    void resize(double next) => resizeFrom(bottomRight(), next);
    void cycleWidth() => resize(
      currentWidth() >=
              math.min(availableWidth, CommunityPreviewService.maxWidth) - .1
          ? CommunityPreviewService.minWidth
          : currentWidth() + 80,
    );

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
          resize(currentWidth() - 24);
        } else if (key == LogicalKeyboardKey.arrowRight ||
            key == LogicalKeyboardKey.arrowUp) {
          resize(currentWidth() + 24);
        } else if (key == LogicalKeyboardKey.home) {
          resize(CommunityPreviewService.minWidth);
        } else if (key == LogicalKeyboardKey.end) {
          resize(availableWidth);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: Semantics(
        value: '${width.round()} px',
        increasedValue:
            '${(width + 24).clamp(CommunityPreviewService.minWidth, math.max(CommunityPreviewService.minWidth, math.min(availableWidth, CommunityPreviewService.maxWidth))).round()} px',
        decreasedValue:
            '${(width - 24).clamp(CommunityPreviewService.minWidth, CommunityPreviewService.maxWidth).round()} px',
        onIncrease:
            width < math.min(availableWidth, CommunityPreviewService.maxWidth)
            ? () => resize(currentWidth() + 24)
            : null,
        onDecrease: width > CommunityPreviewService.minWidth
            ? () => resize(currentWidth() - 24)
            : null,
        child: GestureDetector(
          // The control follows the finger from where it was pressed.
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (event) {
            _resizeFocus.requestFocus();
            _resizeCorner = bottomRight();
            _resizeStartPointer = event.globalPosition;
            _resizeStartWidth = width;
          },
          onPanUpdate: (event) {
            final corner = _resizeCorner;
            final start = _resizeStartPointer;
            final startWidth = _resizeStartWidth;
            if (corner == null || start == null || startWidth == null) return;
            final moved = event.globalPosition - start;
            // The player keeps its shape, so up grows it as much as left.
            final byX = -moved.dx;
            final byY = -moved.dy * CommunityPreviewService.playerAspect;
            resizeFrom(
              corner,
              startWidth + (byX.abs() >= byY.abs() ? byX : byY),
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
              cycleWidth();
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
    final play = KeyedSubtree(
      key: _playFocusKey,
      child: IconButton(
        key: const Key('communityPreviewPlay'),
        focusNode: _playFocus,
        tooltip: _isPlaying
            ? l10n.communityFloatingPreviewPauseTooltip
            : l10n.communityFloatingPreviewPlayTooltip,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        visualDensity: VisualDensity.standard,
        icon: Icon(
          _isPlaying ? Icons.pause : Icons.play_arrow,
          size: 20,
          color: controlColor,
        ),
        onPressed: () {
          _playFocus.requestFocus();
          if (_isPlaying) {
            setState(() => _isPlaying = false);
          } else {
            _resumeIfAvailable(work.id);
          }
        },
      ),
    );
    final detailButton = KeyedSubtree(
      key: _detailsFocusKey,
      child: detailsAsText
          ? TextButton(
              key: const Key('communityPreviewDetails'),
              focusNode: _detailsFocus,
              style: TextButton.styleFrom(
                foregroundColor: controlColor,
                textStyle: detailStyle,
                minimumSize: Size(64, rowHeight),
                // The words sit below the drag handle.
                padding: const EdgeInsets.fromLTRB(12, _gripBlock, 12, 0),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.standard,
              ),
              onPressed: () => _openDetailsIfAvailable(work.id),
              child: Text(l10n.communityFloatingPreviewDetailButton),
            )
          : IconButton(
              key: const Key('communityPreviewDetails'),
              focusNode: _detailsFocus,
              tooltip: l10n.communityFloatingPreviewDetailButton,
              constraints: BoxConstraints.tightFor(
                width: 48,
                height: rowHeight,
              ),
              padding: const EdgeInsets.only(top: _gripBlock),
              visualDensity: VisualDensity.standard,
              icon: Icon(
                Icons.article_outlined,
                size: _detailsIconSize,
                color: controlColor,
              ),
              onPressed: () => _openDetailsIfAvailable(work.id),
            ),
    );
    // The drag handle and Details are one group centred in the row, the
    // handle just above the words (or the icon).
    final gripTop =
        (rowHeight -
            _gripBlock -
            (detailsAsText ? detailsTextHeight : _detailsIconSize)) /
        2;
    final gripStripTop = math.max(0.0, gripTop - 4);
    final middle = Expanded(
      child: SizedBox(
        height: rowHeight,
        child: Stack(
          children: [
            Center(child: detailButton),
            // Pressing the handle moves the preview and never opens Details.
            Positioned(
              top: gripStripTop,
              left: 0,
              right: 0,
              height: gripTop - gripStripTop + DragHandleBar.barHeight + 2,
              child: Center(
                child: AbsorbPointer(
                  child: Semantics(
                    hint: l10n.communityFloatingPreviewMoveHint,
                    child: SizedBox(
                      width: DragHandleBar.barWidth + 16,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(height: gripTop - gripStripTop),
                          const SizedBox(
                            height: DragHandleBar.barHeight,
                            child: DragHandleBar(
                              gap: 0,
                              barKey: Key('communityPreviewGripBar'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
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
            child: Row(
              children: [
                if (showPlayer) resizeControl,
                if (showPlayer && canPlay) play,
                middle,
                close,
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
                                          CommunityPlaybackStatus.available
                                      ? CommunityPlaybackStatusView(
                                          status: _playbackStatus,
                                          onRetry: _retryPlayback,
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
    required this.rowHeight,
    required this.playerHeight,
    required this.size,
  });

  final bool showPlayer;
  final bool detailsAsText;
  final double rowHeight;
  final double playerHeight;
  final Size size;
}
