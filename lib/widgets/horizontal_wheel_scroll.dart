import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 横スクロールの帯（チップの行・フレーム帯・タブ帯など）の上で、
/// マウスホイールの縦回転を横スクロールへ変える。
///
/// Flutterの既定では横スクロールはShift+ホイールでしか動かず、通常の
/// ホイールは親の縦スクロールへ流れてしまう（帯そのものは動かない）。
/// モニター操作では帯の上にカーソルがある間のホイールは帯を動かすのが
/// 一般的なので、その振る舞いに合わせる。
///
/// - 横方向のデルタ（トラックパッドの横スワイプ・チルトホイール）は
///   既定の処理に任せる。
/// - Ctrl/Command（拡大縮小）・Shift（既定の軸反転）が押されている間は
///   何もしない。
/// - 帯が端まで来ていてその向きへ動けないときは受け取らず、親の
///   縦スクロールへ譲る。
/// [HorizontalWheelScroll]を止める範囲。タイムラインのトラック行のように
/// 通常ホイールへ別の意味（縦スクロール）を持たせている場所で使う。
class HorizontalWheelScrollScope extends InheritedWidget {
  const HorizontalWheelScrollScope({
    super.key,
    required this.enabled,
    required super.child,
  });

  final bool enabled;

  static bool enabledOf(BuildContext context) {
    final scope =
        context
                .getElementForInheritedWidgetOfExactType<
                  HorizontalWheelScrollScope
                >()
                ?.widget
            as HorizontalWheelScrollScope?;
    return scope?.enabled ?? true;
  }

  @override
  bool updateShouldNotify(HorizontalWheelScrollScope old) =>
      old.enabled != enabled;
}

class HorizontalWheelScroll extends StatefulWidget {
  const HorizontalWheelScroll({
    super.key,
    this.controller,
    this.axisDirection,
    required this.child,
  });

  /// 対象の横スクロールのコントローラー。`ScrollBehavior.buildScrollbar`
  /// 経由では対象の`Scrollable`が祖先にも子孫にもいないため、ここで渡す。
  /// nullなら子孫・祖先から横スクロールを探す。
  final ScrollController? controller;

  /// 対象の向き（右から左の帯ではデルタを反転する）。
  final AxisDirection? axisDirection;

  final Widget child;

  @override
  State<HorizontalWheelScroll> createState() => _HorizontalWheelScrollState();
}

class _HorizontalWheelScrollState extends State<HorizontalWheelScroll> {
  @override
  Widget build(BuildContext context) {
    return Listener(
      // 帯の項目の隙間でもホイールを受け取る。
      behavior: HitTestBehavior.translucent,
      onPointerSignal: _onPointerSignal,
      child: widget.child,
    );
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (!HorizontalWheelScrollScope.enabledOf(context)) return;
    if (event is! PointerScrollEvent) return;
    final delta = event.scrollDelta;
    if (delta.dy == 0 || delta.dx != 0) return;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return;
    }
    final ScrollPosition? position;
    final AxisDirection? direction;
    final controller = widget.controller;
    if (controller != null) {
      position = controller.positions.singleOrNull;
      direction = widget.axisDirection;
    } else {
      final state = _horizontalScrollable();
      position = state?.position;
      direction = state?.widget.axisDirection;
    }
    if (position == null || !position.hasContentDimensions) return;
    final pos = position;
    var scrollDelta = delta.dy;
    if (direction == AxisDirection.left) {
      scrollDelta = -scrollDelta;
    }
    final target = (position.pixels + scrollDelta)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if (target == position.pixels) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (!pos.hasContentDimensions) return;
      pos.pointerScroll(scrollDelta);
      event.respond(allowPlatformDefault: false);
    });
  }

  /// 子孫にある最初の横スクロールの状態。帯の中身（項目）までは
  /// 降りない：横スクロール自体は帯のすぐ内側にあるため、見つけた時点で
  /// 探索を止める。
  ScrollableState? _horizontalScrollable() {
    ScrollableState? found;
    void visit(Element element) {
      if (found != null) return;
      final widget = element.widget;
      if (widget is Scrollable &&
          axisDirectionToAxis(widget.axisDirection) == Axis.horizontal &&
          element is StatefulElement &&
          element.state is ScrollableState) {
        found = element.state as ScrollableState;
        return;
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    if (found != null) return found;
    // AppScrollBehavior.buildScrollbar経由では、対象の横スクロールは
    // この包みの祖先にいる（包みはその中身を包んでいる）。
    final ancestor = Scrollable.maybeOf(context);
    if (ancestor != null &&
        axisDirectionToAxis(ancestor.widget.axisDirection) == Axis.horizontal) {
      return ancestor;
    }
    return null;
  }
}
