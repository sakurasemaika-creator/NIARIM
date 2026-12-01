import 'dart:async';

import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../../l10n/app_localizations.dart';

/// The only YouTube media surface used by Community. Video files are never
/// downloaded or played outside the official YouTube IFrame player.
/// Parents must validate NIARIM + YouTube visibility before mounting this.
class CommunityYoutubePlayer extends StatefulWidget {
  const CommunityYoutubePlayer({
    super.key,
    required this.videoId,
    required this.playing,
    this.active = true,
    this.onEnded,
    this.validatePlayback,
    this.onPlayingChanged,
    this.detailPreviewHeight,
  });

  final String videoId;
  final bool playing;
  final bool active;
  final double? detailPreviewHeight;

  /// Allows Shorts to either replay the current video or advance a page.
  final void Function(VoidCallback replay)? onEnded;

  /// On each native IFrame play/resume, recheck the server-side visibility.
  /// Rejecting pauses the player and allows the parent to unmount it.
  final Future<bool> Function()? validatePlayback;

  /// Syncs the host play/pause button with YouTube's native controls.
  final ValueChanged<bool>? onPlayingChanged;

  static final RegExp videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');
  static bool isValidVideoId(String id) => videoIdPattern.hasMatch(id);

  /// Flutter widget tests substitute a non-platform media surface. Production
  /// does not assign this hook and always uses the real YouTube player.
  @visibleForTesting
  static Widget Function(BuildContext, String, bool)? debugPlayerBuilder;

  @override
  State<CommunityYoutubePlayer> createState() => _CommunityYoutubePlayerState();
}

class _CommunityYoutubePlayerState extends State<CommunityYoutubePlayer> {
  YoutubePlayerController? _controller;
  StreamSubscription<YoutubePlayerValue>? _events;
  bool _endedReported = false;
  bool _playerFailed = false;
  bool _verifyingPlayback = false;
  PlayerState _lastNativeState = PlayerState.unknown;

  @override
  void initState() {
    super.initState();
    _create();
  }

  void _create() {
    if (!CommunityYoutubePlayer.isValidVideoId(widget.videoId) ||
        CommunityYoutubePlayer.debugPlayerBuilder != null) {
      return;
    }
    final controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: widget.playing && widget.active,
      params: const YoutubePlayerParams(
        // YouTube requires a recognizable WebView document origin / Referer.
        // Match android/app/build.gradle.kts applicationId to prevent Error 153.
        origin: 'https://com.niarim.niarim',
        showControls: true,
        showFullscreenButton: true,
        playsInline: true,
        privacyEnhancedMode: true,
      ),
    );
    _controller = controller;
    _playerFailed = false;
    _endedReported = false;
    _lastNativeState = PlayerState.unknown;
    _events = controller.listen((value) {
      if (!mounted) return;
      if (value.hasError && !_playerFailed) {
        setState(() => _playerFailed = true);
      }
      if (value.playerState != _lastNativeState) {
        if (value.playerState == PlayerState.playing) {
          _endedReported = false;
          widget.onPlayingChanged?.call(true);
          if (widget.validatePlayback != null && !_verifyingPlayback) {
            unawaited(_recheckNativePlay(controller));
          }
        } else if (value.playerState == PlayerState.paused ||
            value.playerState == PlayerState.ended) {
          widget.onPlayingChanged?.call(false);
        }
        _lastNativeState = value.playerState;
      }
      if (value.playerState == PlayerState.ended && !_endedReported) {
        _endedReported = true;
        widget.onEnded?.call(() {
          if (mounted && widget.active) {
            unawaited(controller.loadVideoById(videoId: widget.videoId));
          }
        });
      }
    });
  }

  Future<void> _recheckNativePlay(YoutubePlayerController controller) async {
    if (_verifyingPlayback) return;
    _verifyingPlayback = true;
    bool allowed = false;
    try {
      allowed = await widget.validatePlayback?.call() ?? true;
    } catch (_) {
      allowed = false;
    } finally {
      _verifyingPlayback = false;
    }
    if (!allowed && mounted && identical(_controller, controller)) {
      try {
        await controller.pauseVideo();
      } catch (_) {
        // The owning view will fail closed and unmount the player.
      }
    }
  }

  void _disposeController() {
    final old = _controller;
    _controller = null;
    final subscription = _events;
    _events = null;
    if (subscription != null) unawaited(subscription.cancel());
    if (old != null) unawaited(old.close());
  }

  Future<void> _applyPlayback() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      if (widget.active && widget.playing) {
        await controller.playVideo();
      } else {
        await controller.pauseVideo();
      }
    } catch (_) {
      if (mounted && !_playerFailed) setState(() => _playerFailed = true);
    }
  }

  @override
  void didUpdateWidget(covariant CommunityYoutubePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      _disposeController();
      _create();
      return;
    }
    if (oldWidget.playing != widget.playing ||
        oldWidget.active != widget.active) {
      unawaited(_applyPlayback());
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.detailPreviewHeight case final height?) {
      return _buildDetailPreview(context, height);
    }
    return _buildPlayerSurface(context);
  }

  /// 作品広場の作品の詳細の再生欄：YouTubeのプレーヤーだけ。再生・一時停止・
  /// シークバー・全画面はYouTubeのプレーヤー自身の操作を使う（所有者の判断、
  /// 2026-12-01「横画面も含めてシークバーや再生停止ボタンも不要」。以前は
  /// NIARIMのシークバーと再生の列も下に並べていて、同じ操作が2つあった）。
  /// プレーヤーの角は切らない（YouTubeの決まりで、プレーヤーを覆う・隠す
  /// ことはしない）。
  Widget _buildDetailPreview(BuildContext context, double height) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      key: const Key('communityDetailPlayer'),
      height: height,
      child: ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: height * (16 / 9)),
            child: _buildPlayerSurface(context),
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerSurface(BuildContext context) {
    if (!CommunityYoutubePlayer.isValidVideoId(widget.videoId)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            AppLocalizations.of(context)!.communityPlayerNotLinked,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final debugBuilder = CommunityYoutubePlayer.debugPlayerBuilder;
    if (debugBuilder != null) {
      return debugBuilder(
        context,
        widget.videoId,
        widget.active && widget.playing,
      );
    }
    if (_playerFailed) {
      return Center(
        child: Text(
          AppLocalizations.of(context)!.communityPlayerPlaybackFailed,
        ),
      );
    }
    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) {
        // YouTube's own minimum embedded player viewport is 200 x 200.
        if (box.maxWidth < 200 || box.maxHeight < 200) {
          return Center(
            child: Text(
              AppLocalizations.of(context)!.communityPlayerTooSmall(200),
            ),
          );
        }
        return YoutubePlayer(
          controller: controller,
          aspectRatio: box.maxWidth / box.maxHeight,
          enableFullScreenOnVerticalDrag: false,
          backgroundColor: Colors.black,
        );
      },
    );
  }
}
