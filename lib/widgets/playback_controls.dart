import 'package:flutter/material.dart';

import 'stepped_slider.dart';

// 再生の欄の共通の部品（タイムライン・作品詳細・作品広場の作品の詳細・
// サムネイルを選ぶダイアログ・ホーム画面ウィジェットの絵を選ぶ画面）。
// 以前は画面ごとに作りが違い、シークバーの高さ（36〜48px）と線の始まり、
// 再生ボタンの形（差し色で塗った丸・灰色の丸の印・ただの印）、プレビューの
// 全画面ボタンとフレーム数の置き方がそろわなかった。

/// シークバーの高さ。線の上下18pxずつが触れる所（Sliderの既定の48pxでは、
/// 上のプレビュー・下の再生の操作との間が空きすぎた）。
const double kPlaybackSeekBarHeight = 36;

/// 再生の操作の列の高さ（ボタンの押せる所）。
const double kPlaybackTransportHeight = 48;

/// プレビューの角の操作（全画面・フレーム数）の枠の大きさと、角からの距離。
const double kPreviewCornerControlSize = 48;
const double kPreviewCornerControlInset = 4;

/// 全画面ボタンの見た目（円）の大きさと、角からの距離。押せる所は
/// [kPreviewCornerControlSize] のまま残し、円だけ小さくして枠の右下に
/// 寄せる（所有者の依頼、2026-12-08「全画面ボタンのサイズだけもう少し
/// 小さくしてさらに右上の端に寄せてもらえますか？今ちょっとプレビューの
/// 邪魔になってる気がするんです」、同日「タイムラインモードの全画面
/// ボタンを右上から右下に移動させてください」）。
const double kPreviewFullscreenVisualSize = 36;
const double kPreviewFullscreenInset = 2;

/// シークバー。線は欄の左右の端まで（外側の余白は呼ぶ側が決める）。
class PlaybackSeekBar extends StatelessWidget {
  const PlaybackSeekBar({
    super.key,
    required this.value,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.onChangeEnd,
    this.dense = false,
  });

  final double value;
  final double max;
  final int? divisions;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;

  /// PC密度（高さ24px）。スマホは従来の36px。
  final bool dense;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: dense ? 24 : kPlaybackSeekBarHeight,
    child: SliderTheme(
      data: SliderTheme.of(context).copyWith(
        // Zero padding also removes Slider's own horizontal track inset, so
        // the track spans the bar from edge to edge.
        padding: EdgeInsets.zero,
        trackHeight: 2,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      ),
      // コマ送りボタンは再生ボタンの左右にあるので、±ボタンは出さない。
      child: SteppedSlider(
        value: value.clamp(0, max <= 0 ? 0 : max).toDouble(),
        min: 0,
        max: max <= 0 ? 1 : max,
        divisions: divisions,
        showSteppers: false,
        onChanged: onChanged,
        onChangeEnd: onChangeEnd,
      ),
    ),
  );
}

/// 再生の操作の列：［経過時間］最初へ・1つ戻る・再生/一時停止・1つ進む・
/// 最後へ［全体の長さ］。再生ボタンだけを差し色で塗った丸にする（主な操作）。
/// 時間が無いときは5つのボタンだけを真ん中に並べる。
class PlaybackTransportBar extends StatelessWidget {
  const PlaybackTransportBar({
    super.key,
    required this.playing,
    required this.onStart,
    required this.onBack,
    required this.onPlayPause,
    required this.onForward,
    required this.onEnd,
    required this.startTooltip,
    required this.backTooltip,
    required this.playTooltip,
    required this.pauseTooltip,
    required this.forwardTooltip,
    required this.endTooltip,
    this.currentTime,
    this.totalTime,
    this.startKey,
    this.backKey,
    this.playPauseKey,
    this.forwardKey,
    this.endKey,
    this.dense = false,
  });

  final bool playing;
  final VoidCallback? onStart;
  final VoidCallback? onBack;
  final VoidCallback? onPlayPause;
  final VoidCallback? onForward;
  final VoidCallback? onEnd;
  final String startTooltip;
  final String backTooltip;
  final String playTooltip;
  final String pauseTooltip;
  final String forwardTooltip;
  final String endTooltip;

  /// 経過時間と全体の長さ（左右の端の欄）。どちらもnullなら時間の欄を出さない。
  final Widget? currentTime;
  final Widget? totalTime;
  final Key? startKey;
  final Key? backKey;
  final Key? playPauseKey;
  final Key? forwardKey;
  final Key? endKey;

  /// PC密度（ボタン32px・再生の丸28px）。スマホは従来の48/40px。
  final bool dense;

  /// 時間の文字の書式（経過時間・全体の長さ）。
  static TextStyle timeStyle(BuildContext context) => TextStyle(
    fontSize: 12,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // No LayoutBuilder: the bar also sits in dialogs, which measure their
    // content's intrinsic size.
    final extent = dense ? 32.0 : kPlaybackTransportHeight;
    Widget button(
      Key? key,
      IconData icon,
      String tooltip,
      VoidCallback? onPressed,
    ) => IconButton(
      key: key,
      icon: Icon(icon, size: dense ? 18 : null),
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: extent, height: extent),
      onPressed: onPressed,
    );
    final play = SizedBox.square(
      dimension: extent,
      child: Center(
        child: IconButton.filled(
          key: playPauseKey,
          icon: Icon(
            playing ? Icons.pause : Icons.play_arrow,
            size: dense ? 18 : null,
          ),
          tooltip: playing ? pauseTooltip : playTooltip,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            // The filled circle is 40px; the press area stays 48px.
            fixedSize: Size(dense ? 28 : 40, dense ? 28 : 40),
            minimumSize: Size(dense ? 28 : 40, dense ? 28 : 40),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          onPressed: onPlayPause,
        ),
      ),
    );
    final buttons = <Widget>[
      button(startKey, Icons.skip_previous, startTooltip, onStart),
      button(backKey, Icons.fast_rewind, backTooltip, onBack),
      play,
      button(forwardKey, Icons.fast_forward, forwardTooltip, onForward),
      button(endKey, Icons.skip_next, endTooltip, onEnd),
    ];
    if (currentTime == null && totalTime == null) {
      // A narrow dialog wraps the buttons onto a second row instead of
      // shrinking them.
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 4,
        runSpacing: 4,
        children: buttons,
      );
    }
    Widget time(Widget? child, Alignment alignment) => Flexible(
      flex: 1,
      fit: FlexFit.loose,
      child: Align(
        alignment: alignment,
        widthFactor: 1,
        child: child == null
            ? const SizedBox.shrink()
            : FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );
    // Buttons get twice the share of the time labels, so they keep their
    // 48px press area down to a 288px bar (320px screen minus margins);
    // with seven equal shares they shrank to 41px there, and to 31px in
    // the timeline's narrower bar. The time text scales down instead.
    // On a very narrow screen the buttons still narrow rather than
    // overflowing.
    if (dense) {
      // PCでは時刻をボタン群のすぐ左右に固定幅で置き、シークバーと
      // 端をそろえる（以前は時刻が中途半端な位置に浮いた）。ただし
      // 狭いプレビュー（幅300pxのモニターでは再生の列に204pxしか
      // 残らない）では固定幅のままでは60pxはみ出すので、時刻の欄だけ
      // 縮めて字を収める（ボタンは32pxのまま）。
      Widget denseTime(Widget? child, Alignment alignment) => Flexible(
        fit: FlexFit.loose,
        child: SizedBox(
          width: 48,
          child: Align(
            alignment: alignment,
            child: child == null
                ? null
                : FittedBox(fit: BoxFit.scaleDown, child: child),
          ),
        ),
      );
      return SizedBox(
        height: extent,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            denseTime(currentTime, Alignment.centerRight),
            const SizedBox(width: 4),
            ...buttons,
            const SizedBox(width: 4),
            denseTime(totalTime, Alignment.centerLeft),
          ],
        ),
      );
    }
    return SizedBox(
      height: kPlaybackTransportHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          time(currentTime, Alignment.centerRight),
          for (final button in buttons) Flexible(flex: 2, child: button),
          time(totalTime, Alignment.centerLeft),
        ],
      ),
    );
  }
}

/// プレビューの角の操作の下地と文字の色：メニューの背景色（まとまった操作を
/// 載せる面の色）とメニューの文字色。絵の上でも読めるよう少しだけ透かす。
({Color surface, Color foreground}) _cornerColors(BuildContext context) {
  final theme = Theme.of(context);
  return (
    surface: (theme.cardTheme.color ?? theme.colorScheme.surface).withValues(
      alpha: .85,
    ),
    foreground:
        theme.popupMenuTheme.textStyle?.color ?? theme.colorScheme.onSurface,
  );
}

/// プレビューの右下の全画面ボタン。押せる所は他の角の操作と同じ
/// [kPreviewCornerControlSize] の枠だが、見た目の円は
/// [kPreviewFullscreenVisualSize] まで小さくして枠の右下に寄せるので、
/// 絵の邪魔になりにくい。呼ぶ側は枠を角から [kPreviewFullscreenInset]
/// だけ離して置く（円の端もその距離になる）。
class PreviewFullscreenButton extends StatelessWidget {
  const PreviewFullscreenButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
  });

  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = _cornerColors(context);
    return SizedBox.square(
      dimension: kPreviewCornerControlSize,
      child: Stack(
        children: [
          Positioned(
            bottom: 0,
            right: 0,
            child: SizedBox.square(
              dimension: kPreviewFullscreenVisualSize,
              child: Material(
                color: colors.surface,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: Center(
                  child: Icon(
                    Icons.fullscreen,
                    color: colors.foreground,
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
          // 押せる所は枠全体。見た目の円より外側（左上寄り）も押せる。
          Positioned.fill(
            child: IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(
                width: kPreviewCornerControlSize,
                height: kPreviewCornerControlSize,
              ),
              icon: const SizedBox.shrink(),
              tooltip: tooltip,
              onPressed: onPressed,
            ),
          ),
        ],
      ),
    );
  }
}

/// プレビューの左下のフレーム数。全画面ボタンと同じ枠の真ん中に、同じ下地で
/// 出す（長い数は枠に収まるよう縮める）。
class PreviewFrameCountBadge extends StatelessWidget {
  const PreviewFrameCountBadge({super.key, required this.text, this.textKey});

  final String text;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final colors = _cornerColors(context);
    return IgnorePointer(
      child: SizedBox.square(
        dimension: kPreviewCornerControlSize,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: colors.surface,
                shape: const StadiumBorder(),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  text,
                  key: textKey,
                  maxLines: 1,
                  style: TextStyle(
                    color: colors.foreground,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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
