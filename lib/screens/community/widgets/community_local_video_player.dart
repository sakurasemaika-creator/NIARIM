import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../l10n/app_localizations.dart';
import 'community_youtube_player.dart' show CommunityPlayerHandle;

/// 投稿者本人の端末内に残した控えの動画を再生する（所有者の提案、
/// 2026-12-08）。YouTube から取得した動画ではなく、投稿時に本人が
/// 選んだファイルそのものなので、YouTube の埋め込みで再生できない
/// 非公開・予約投稿・削除済みの作品でも、本人に限って再生できる。
/// 呼び出し側は「本人の作品であること」と「YouTube で再生できない
/// こと」を確かめてからこれを出す。
class CommunityLocalVideoPlayer extends StatefulWidget {
  const CommunityLocalVideoPlayer({
    super.key,
    required this.file,
    required this.playing,
    this.startSeconds,
    this.handle,
    this.onPlayingChanged,
    this.onFailed,
  });

  final File file;

  /// 開いたときに再生するか。詳細画面では止めたまま出し、浮かぶ
  /// プレビューでは再生しながら出す（YouTube 側と同じ扱い）。
  final bool playing;

  /// Where playback starts (seconds); null starts at the beginning.
  final double? startSeconds;

  /// Lets the parent read where the player is (see [CommunityPlayerHandle]).
  final CommunityPlayerHandle? handle;

  /// Syncs the host with this player's play/pause state.
  final ValueChanged<bool>? onPlayingChanged;

  /// The file could not be played (moved, deleted, unreadable codec).
  /// The parent falls back to the playback-status view.
  final VoidCallback? onFailed;

  /// Flutter widget tests substitute a non-platform media surface.
  /// Production does not assign this hook and always uses the real player.
  @visibleForTesting
  static Widget Function(BuildContext, File, bool)? debugPlayerBuilder;

  @override
  State<CommunityLocalVideoPlayer> createState() =>
      _CommunityLocalVideoPlayerState();
}

class _CommunityLocalVideoPlayerState extends State<CommunityLocalVideoPlayer> {
  VideoPlayerController? _controller;
  bool _failed = false;
  bool _wasPlaying = false;

  @override
  void initState() {
    super.initState();
    widget.handle?.bind(_position);
    if (CommunityLocalVideoPlayer.debugPlayerBuilder == null) {
      _create();
    }
  }

  Future<({double seconds, bool playing})?> _position() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return null;
    return (
      seconds: controller.value.position.inMilliseconds / 1000,
      playing: controller.value.isPlaying,
    );
  }

  void _create() {
    final controller = VideoPlayerController.file(widget.file);
    _controller = controller;
    controller.addListener(_onValueChanged);
    unawaited(
      controller
          .initialize()
          .then((_) async {
            if (!mounted || !identical(_controller, controller)) return;
            final start = widget.startSeconds;
            if (start != null && start > 0) {
              await controller.seekTo(
                Duration(milliseconds: (start * 1000).round()),
              );
            }
            if (!mounted || !identical(_controller, controller)) return;
            setState(() {});
            if (widget.playing) await controller.play();
          })
          .catchError((Object _) {
            if (mounted && identical(_controller, controller)) {
              setState(() => _failed = true);
              widget.onFailed?.call();
            }
          }),
    );
  }

  void _onValueChanged() {
    final controller = _controller;
    if (!mounted || controller == null) return;
    final playing = controller.value.isPlaying;
    if (playing != _wasPlaying) {
      _wasPlaying = playing;
      widget.onPlayingChanged?.call(playing);
    }
    // 再生位置のバーと再生／一時停止の印を追随させる。
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant CommunityLocalVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.handle, widget.handle)) {
      oldWidget.handle?.unbind(_position);
      widget.handle?.bind(_position);
    }
    if (oldWidget.file.path != widget.file.path) {
      _disposeController();
      _failed = false;
      _wasPlaying = false;
      if (CommunityLocalVideoPlayer.debugPlayerBuilder == null) _create();
      return;
    }
    final controller = _controller;
    if (controller != null &&
        controller.value.isInitialized &&
        oldWidget.playing != widget.playing) {
      unawaited(widget.playing ? controller.play() : controller.pause());
    }
  }

  void _disposeController() {
    final old = _controller;
    _controller = null;
    if (old != null) {
      old.removeListener(_onValueChanged);
      unawaited(old.dispose());
    }
  }

  @override
  void dispose() {
    widget.handle?.unbind(_position);
    _disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final debugBuilder = CommunityLocalVideoPlayer.debugPlayerBuilder;
    if (debugBuilder != null) {
      return debugBuilder(context, widget.file, widget.playing);
    }
    final controller = _controller;
    if (_failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            AppLocalizations.of(context)!.homePreviewFailed,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
        child: SizedBox(
          width: 32,
          height: 32,
          child: CircularProgressIndicator(strokeWidth: 3),
        ),
      );
    }
    final playing = controller.value.isPlaying;
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio,
              child: VideoPlayer(controller),
            ),
          ),
          // 動画の上を押すと再生／一時停止。YouTube のプレーヤーではない
          // ので、操作を重ねても決まりに触れない。
          Positioned.fill(
            child: GestureDetector(
              key: const Key('communityLocalVideoTap'),
              behavior: HitTestBehavior.opaque,
              onTap: () =>
                  unawaited(playing ? controller.pause() : controller.play()),
              child: playing
                  ? const SizedBox.expand()
                  : const Center(
                      child: Icon(
                        Icons.play_circle_fill,
                        size: 56,
                        color: Colors.white70,
                      ),
                    ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: VideoProgressIndicator(
              controller,
              allowScrubbing: true,
              colors: VideoProgressColors(
                playedColor: Theme.of(context).colorScheme.primary,
                bufferedColor: Colors.white38,
                backgroundColor: Colors.white24,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
