import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// Slider本体の左右に「－」「＋」ボタンを添えた共通ウィジェット。指や
/// マウスでの細かいドラッグ操作が難しい環境でも、ボタンタップだけで
/// [step]刻みの微調整ができるようにする。既存の`Slider(...)`をそのまま
/// `SteppedSlider(...)`へ置き換えるだけで使える（プロパティ構成は
/// Sliderに準拠）。
///
/// ±ボタンの押せる所は48×48。スライダーの横幅（つまみが動く範囲）は
/// ボタンが40pxだった頃と同じで、広げた分はスライダーとボタンの間の
/// 余白（スライダーの端の、つまみが動かない所）に重ねる。つまみが端に
/// 来て重なった所は、つまみを動かせるようにスライダーへ譲る。
///
/// マウス・トラックパッドでは、スライダーの上でホイールを回すと
/// [step]刻みで増減する（上回転で増、下回転で減）。端まで来ている
/// 向きでは受け取らず、親のスクロールへ譲る。Ctrl/Command併用時は
/// キャンバスの拡大縮小などに譲る。
class SteppedSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;
  // ボタン1回あたりの増減幅。既定は1（0〜100等の一般的な整数レンジ向け）。
  // 0〜1・-1〜1のような小数レンジのスライダーでは、呼び出し側で0.01〜0.1
  // 程度の小さい値を指定する。
  final double step;
  // nullの場合はSlider同様に操作不可（無効）表示になる。
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final Color? activeColor;
  final Color? inactiveColor;
  final String? label;
  // シークバーのように、既に再生ボタンの左右に同じ役割のコマ送りボタンが
  // あるなど±ボタンが冗長になる場面ではfalseにして非表示にする。
  final bool showSteppers;
  final bool compact;

  /// ±ボタンの押せる所の一辺。既定は指向けの48。PCドックの窓の中では
  /// ほかのドック部品と同じ36まで詰める。
  final double stepperExtent;

  /// スライダー本体（[Slider]）に付けるキー。
  final Key? sliderKey;

  /// ［－］［＋］が端で反対の端へ回るか（359°→0°のような角度）。回るときは
  /// 端でもボタンを押せる。
  final bool wrap;

  /// ［－］［＋］で移る先を自分で決めるとき（対数の目盛りで区切りのよい
  /// 値へ移る等）。[from]はスライダーの位置、返すのも位置。nullを返す向きの
  /// ボタンは押せない。
  final double? Function(double from, {required bool minus})? stepFrom;

  /// [stepFrom]を使うときの±ボタンの吹き出し（移る先の値など）。
  final String Function({required bool minus})? stepTooltip;

  /// スライダーの左右に空けておく幅。スマホ（±48px）ではボタンが
  /// 40pxだった頃の幅のままにして、スライダーの横幅を変えない。
  /// PC密度の小さい±ボタンでは、その分だけ通り道を長くする。
  static const double sliderInset = 40;

  double get _inset =>
      stepperExtent >= buttonExtent ? sliderInset : stepperExtent;

  /// ±ボタンの押せる所の一辺。
  static const double buttonExtent = 48;

  const SteppedSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onChangeEnd,
    this.divisions,
    this.step = 1,
    this.activeColor,
    this.inactiveColor,
    this.label,
    this.showSteppers = true,
    this.compact = false,
    this.stepperExtent = buttonExtent,
    this.sliderKey,
    this.wrap = false,
    this.stepFrom,
    this.stepTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(min, max);
    final slider = Slider(
      key: sliderKey,
      value: clamped,
      min: min,
      max: max,
      divisions: divisions,
      label: label,
      activeColor: activeColor,
      inactiveColor: inactiveColor,
      onChanged: onChanged,
      onChangeEnd: onChangeEnd,
    );

    final baseTheme = SliderTheme.of(context);
    final sliderTheme = compact
        ? baseTheme.copyWith(overlayShape: SliderComponentShape.noOverlay)
        : baseTheme;
    final sliderWidget = compact
        ? SliderTheme(data: sliderTheme, child: slider)
        : slider;
    if (!showSteppers) return _wheel(sliderWidget, clamped);

    final enabled = onChanged != null;
    final discrete = divisions != null;
    final thumbSize = (sliderTheme.thumbShape ?? const RoundSliderThumbShape())
        .getPreferredSize(enabled, discrete);
    final overlaySize =
        (sliderTheme.overlayShape ?? const RoundSliderOverlayShape())
            .getPreferredSize(enabled, discrete);
    final padding = sliderTheme.padding?.resolve(Directionality.of(context));
    // Where the track begins inside the slider's own box: Slider keeps
    // room for half the overlay (or half the thumb, if larger) at each end.
    final trackInset =
        padding?.left ?? math.max(overlaySize.width, thumbSize.width) / 2;
    final span = max - min;
    return _wheel(
      LayoutBuilder(
        builder: (context, constraints) {
          // 幅が±の分にも足りない所（狭いドック・大きな文字）では、
          // 左右の空きを幅の半分まで詰めて、行がはみ出さないように
          // する。足りる幅では今までどおり（スマホ版も変わらない）。
          final inset = constraints.hasBoundedWidth
              ? math.min(_inset, constraints.maxWidth / 2)
              : _inset;
          final thumb = _ThumbSpot(
            fraction: span <= 0 ? 0 : ((clamped - min) / span).clamp(0.0, 1.0),
            trackInset: trackInset,
            size: thumbSize,
            inset: inset,
          );

          Widget stepper({required bool minus}) {
            final custom = stepFrom?.call(clamped, minus: minus);
            final atEnd = stepFrom != null
                ? custom == null
                : !wrap && (minus ? clamped <= min : clamped >= max);
            return _YieldToThumb(
              thumb: thumb,
              child: Center(
                child: SizedBox(
                  width: stepperExtent,
                  height: stepperExtent,
                  child: IconButton(
                    icon: Icon(
                      minus
                          ? Icons.remove_circle_outline
                          : Icons.add_circle_outline,
                      // ±の押せる所に合わせる（48px→22px、26px→18px）。
                      size: stepperExtent >= buttonExtent ? 22 : 18,
                    ),
                    // 押せないときの色も周りの印の色から作る。既定（本文の文字色）
                    // のままだと、メニューの面（PCの帯など）で面と同色になった。
                    disabledColor: IconTheme.of(
                      context,
                    ).color?.withValues(alpha: 0.38),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints.tightFor(
                      width: stepperExtent,
                      height: stepperExtent,
                    ),
                    visualDensity: VisualDensity.standard,
                    tooltip:
                        stepTooltip?.call(minus: minus) ??
                        (minus ? '-$step' : '+$step'),
                    onPressed: (onChanged == null || atEnd)
                        ? null
                        : () {
                            final v = custom != null
                                ? custom.clamp(min, max)
                                : _stepped(clamped, minus: minus);
                            onChanged!(v);
                            onChangeEnd?.call(v);
                          },
                  ),
                ),
              ),
            );
          }

          return Stack(
            alignment: Alignment.center,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: stepperExtent),
                child: Row(
                  children: [
                    SizedBox(width: inset),
                    Expanded(child: sliderWidget),
                    SizedBox(width: inset),
                  ],
                ),
              ),
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: stepperExtent,
                child: stepper(minus: true),
              ),
              PositionedDirectional(
                end: 0,
                top: 0,
                bottom: 0,
                width: stepperExtent,
                child: stepper(minus: false),
              ),
            ],
          );
        },
      ),
      clamped,
    );
  }

  /// ホイールで[step]刻みに増減させる包み。端で動けない向きは
  /// falseを返し、親のスクロールへ譲る。
  Widget _wheel(Widget child, double clamped) {
    return _SliderWheel(
      onStep: ({required bool minus}) {
        if (onChanged == null) return false;
        final custom = stepFrom?.call(clamped, minus: minus);
        if (stepFrom != null && custom == null) return false;
        final v = custom != null
            ? custom.clamp(min, max).toDouble()
            : _stepped(clamped, minus: minus);
        if (v == clamped && !wrap) return false;
        onChanged!(v);
        onChangeEnd?.call(v);
        return true;
      },
      child: child,
    );
  }

  /// One step down or up from [from]. With [wrap], stepping past an end
  /// comes round to the other end (359° + 1 → 0°).
  double _stepped(double from, {required bool minus}) {
    final next = minus ? from - step : from + step;
    if (wrap) {
      if (next > max) return min;
      if (next < min) return max;
    }
    return next.clamp(min, max);
  }
}

/// スライダーの上のホイールを1刻みの増減へ変える。マウスは1ノッチ
/// 1刻み、トラックパッドは細かいデルタをためて50pxで1刻み。
class _SliderWheel extends StatefulWidget {
  const _SliderWheel({required this.onStep, required this.child});

  /// [minus]向きへ1刻み動かせたらtrue。端で動けなければfalse。
  final bool Function({required bool minus}) onStep;
  final Widget child;

  @override
  State<_SliderWheel> createState() => _SliderWheelState();
}

class _SliderWheelState extends State<_SliderWheel> {
  double _trackpadDelta = 0;

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final delta = event.scrollDelta;
    if (delta.dy == 0 || delta.dx != 0) return;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed) return;
    final bool minus;
    if (event.kind == PointerDeviceKind.trackpad) {
      _trackpadDelta += delta.dy;
      if (_trackpadDelta.abs() < 50) {
        // まだ1刻みに届かない。親へ流すと画面がスクロールしてしまうので
        // 受け取るだけにする（端かどうかは刻みが出たときに決まる）。
        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
          event.respond(allowPlatformDefault: false);
        });
        return;
      }
      minus = _trackpadDelta > 0;
      _trackpadDelta = 0;
    } else {
      minus = delta.dy > 0;
    }
    if (!widget.onStep(minus: minus)) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      event.respond(allowPlatformDefault: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerSignal: _onPointerSignal,
      child: widget.child,
    );
  }
}

/// Where the slider's thumb sits, so the steppers can leave it alone.
@immutable
class _ThumbSpot {
  const _ThumbSpot({
    required this.fraction,
    required this.trackInset,
    required this.size,
    this.inset = SteppedSlider.sliderInset,
  });

  /// How far along the track the thumb is (0 at the minimum).
  final double fraction;

  /// Where the track begins inside the slider's box.
  final double trackInset;

  final Size size;
  final double inset;

  /// The thumb's box in the steppers' [Stack], which is [area] large.
  Rect rectIn(Size area, TextDirection direction) {
    final track = area.width - 2 * (inset + trackInset);
    var x = inset + trackInset + fraction * math.max(0, track);
    if (direction == TextDirection.rtl) x = area.width - x;
    // A little room for the rounded track's end and a finger's wobble.
    return Rect.fromCenter(
      center: Offset(x, area.height / 2),
      width: size.width + 4,
      height: size.height + 4,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _ThumbSpot &&
      other.fraction == fraction &&
      other.trackInset == trackInset &&
      other.size == size &&
      other.inset == inset;

  @override
  int get hashCode => Object.hash(fraction, trackInset, size, inset);
}

/// A stepper that lets touches on the slider's thumb through: the stepper
/// reaches over the slider's empty end, where the thumb sits at that end.
class _YieldToThumb extends SingleChildRenderObjectWidget {
  const _YieldToThumb({required this.thumb, required super.child});

  final _ThumbSpot thumb;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderYieldToThumb(thumb, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderYieldToThumb renderObject,
  ) {
    renderObject
      ..thumb = thumb
      ..direction = Directionality.of(context);
  }
}

class _RenderYieldToThumb extends RenderProxyBox {
  _RenderYieldToThumb(this.thumb, this.direction);

  _ThumbSpot thumb;
  TextDirection direction;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final area = parent;
    final data = parentData;
    if (area is RenderBox && area.hasSize && data is BoxParentData) {
      final inArea = position + data.offset;
      if (thumb.rectIn(area.size, direction).contains(inArea)) return false;
    }
    return super.hitTest(result, position: position);
  }
}
