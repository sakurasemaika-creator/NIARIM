import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Calls [onDoubleTap] when [child] is tapped twice in a row, without holding
/// back a single tap on [child].
///
/// A [GestureDetector] with `onDoubleTap` holds the gesture arena after the
/// first tap until [kDoubleTapTimeout] has passed, so a canvas tool button
/// wrapped in one took effect about 300 ms after it was released: a stroke
/// started right after choosing the eraser was still drawn with the pen.
/// This only watches the pointers (a [Listener] does not join the arena), so
/// the button below wins as soon as it is released, and two quick taps on it
/// also call [onDoubleTap] (the button gets both taps; choosing the same
/// tool twice changes nothing).
///
/// Taps are told apart from presses with timers, not the events' time
/// stamps: those stay at zero in widget tests.
class DoubleTapToDescribe extends StatefulWidget {
  const DoubleTapToDescribe({
    super.key,
    required this.onDoubleTap,
    required this.child,
  });

  final VoidCallback onDoubleTap;
  final Widget child;

  @override
  State<DoubleTapToDescribe> createState() => _DoubleTapToDescribeState();
}

class _DoubleTapToDescribeState extends State<DoubleTapToDescribe> {
  int? _pointer;
  Offset? _downAt;
  bool _notATap = false;
  bool _secondTap = false;
  Offset? _firstTapAt;
  Timer? _pressTimer;
  Timer? _secondTapTimer;

  @override
  void dispose() {
    _pressTimer?.cancel();
    _secondTapTimer?.cancel();
    super.dispose();
  }

  void _forgetFirstTap() {
    _secondTapTimer?.cancel();
    _secondTapTimer = null;
    _firstTapAt = null;
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null) {
      // A second finger: neither is a tap.
      _notATap = true;
      return;
    }
    _pointer = event.pointer;
    _downAt = event.position;
    _notATap = false;
    final first = _firstTapAt;
    _secondTap =
        first != null && (event.position - first).distance <= kDoubleTapSlop;
    _forgetFirstTap();
    _pressTimer?.cancel();
    _pressTimer = Timer(kLongPressTimeout, () => _notATap = true);
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    if ((event.position - _downAt!).distance > kTouchSlop) _notATap = true;
  }

  void _up(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    _pressTimer?.cancel();
    final at = _downAt!;
    final tapped = !_notATap && (event.position - at).distance <= kTouchSlop;
    _pointer = null;
    _downAt = null;
    if (!tapped) {
      _secondTap = false;
      return;
    }
    if (_secondTap) {
      _secondTap = false;
      widget.onDoubleTap();
      return;
    }
    _firstTapAt = at;
    _secondTapTimer = Timer(kDoubleTapTimeout, _forgetFirstTap);
  }

  void _cancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _pressTimer?.cancel();
    _pointer = null;
    _downAt = null;
    _secondTap = false;
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _up,
    onPointerCancel: _cancel,
    child: widget.child,
  );
}
