import 'dart:async';

import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../../l10n/app_localizations.dart';
import '../../../utils/runtime_platform.dart';
import 'community_youtube_player_windows.dart';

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
    this.startSeconds,
    this.handle,
  });

  final String videoId;
  final bool playing;
  final bool active;
  final double? detailPreviewHeight;

  /// Where playback starts (seconds); null starts at the beginning.
  final double? startSeconds;

  /// Lets the parent read where the player is (see [CommunityPlayerHandle]).
  final CommunityPlayerHandle? handle;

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

/// 再生欄の外から、いまの再生位置と再生中かを読む（作品の詳細の再生欄を
/// 浮かぶプレビューへ小さくするとき、同じ所から続けるため）。プレーヤーが
/// 無い・答えないときはnull。
class CommunityPlayerHandle {
  Future<({double seconds, bool playing})?> Function()? _read;

  /// The local-file player (the poster's own copy) reports through the
  /// same handle, so minimizing to the floating preview keeps the place.
  void bind(Future<({double seconds, bool playing})?> Function() read) {
    _read = read;
  }

  void unbind(Future<({double seconds, bool playing})?> Function() read) {
    if (identical(_read, read)) _read = null;
  }

  Future<({double seconds, bool playing})?> position() async {
    final read = _read;
    if (read == null) return null;
    try {
      return await read().timeout(const Duration(milliseconds: 400));
    } catch (_) {
      return null;
    }
  }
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
    widget.handle?._read = _position;
    _create();
  }

  Future<({double seconds, bool playing})?> _position() async {
    final controller = _controller;
    if (controller == null) return null;
    final seconds = await controller.currentTime;
    return (seconds: seconds, playing: _lastNativeState == PlayerState.playing);
  }

  void _create() {
    if (!CommunityYoutubePlayer.isValidVideoId(widget.videoId) ||
        CommunityYoutubePlayer.debugPlayerBuilder != null ||
        // Windows版はWebView2側（WindowsYoutubePlayer）が再生する。
        isWindowsDesktop) {
      return;
    }
    final controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: widget.playing && widget.active,
      startSeconds: widget.startSeconds,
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
    if (!identical(oldWidget.handle, widget.handle)) {
      if (oldWidget.handle?._read == _position) {
        oldWidget.handle?._read = null;
      }
      widget.handle?._read = _position;
    }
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
    if (widget.handle?._read == _position) widget.handle?._read = null;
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
    if (isWindowsDesktop) {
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
          return WindowsYoutubePlayer(
            videoId: widget.videoId,
            playing: widget.playing,
            active: widget.active,
            startSeconds: widget.startSeconds,
            handle: widget.handle,
            onEnded: widget.onEnded,
            validatePlayback: widget.validatePlayback,
            onPlayingChanged: widget.onPlayingChanged,
          );
        },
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
