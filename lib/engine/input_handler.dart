import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import 'drawing_engine.dart';

class InputHandler {
  bool _isStylusActive = false;
  InputType _lastInputType = InputType.touch;
  final Map<int, ({double x, double y, int timeUs})> _lastPointerSamples = {};

  InputType get lastInputType => _lastInputType;
  bool get isStylusActive => _isStylusActive;

  InputType classifyInput(PointerEvent event) {
    if (event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus) {
      _isStylusActive = true;
      _lastInputType = InputType.stylus;
      return InputType.stylus;
    } else if (event.kind == PointerDeviceKind.mouse) {
      _lastInputType = InputType.mouse;
      return InputType.mouse;
    } else {
      _lastInputType = InputType.touch;
      return InputType.touch;
    }
  }

  /// [pressureCurve]は筆圧カーブ（アプリ全体に適用）を掛けるための
  /// 変換関数。未指定の場合は生の筆圧値をそのまま使う。
  StrokePoint toStrokePoint(
    PointerEvent event, {
    double Function(double)? pressureCurve,
  }) {
    final type = _lastInputType; // classifyInput()は呼び出し元で既に実行済み
    if (event is PointerDownEvent) _lastPointerSamples.remove(event.pointer);
    final position = event.localPosition;
    final nowUs = event.timeStamp.inMicroseconds;
    final previous = _lastPointerSamples[event.pointer];
    var speed = 0.0;
    if (previous != null && nowUs > previous.timeUs) {
      final elapsedSeconds = (nowUs - previous.timeUs) / 1000000.0;
      final dx = position.dx - previous.x;
      final dy = position.dy - previous.y;
      speed = (math.sqrt(dx * dx + dy * dy) / elapsedSeconds).clamp(0.0, 10000.0).toDouble();
    }
    _lastPointerSamples[event.pointer] = (x:position.dx,y:position.dy,timeUs:nowUs);
    // A mouse has no hardware pressure; some desktop backends report zero.
    final rawPressure = event.kind == PointerDeviceKind.mouse
        ? 1.0
        : event.pressure.clamp(0.0, 1.0);
    return StrokePoint(
      x: position.dx,
      y: position.dy,
      speed: speed,
      pressure: pressureCurve != null
          ? pressureCurve(rawPressure)
          : rawPressure,
      tiltX: event.tilt * math.cos(event.orientation),
      tiltY: event.tilt * math.sin(event.orientation),
      inputType: type,
    );
  }

  bool shouldRejectPalmTouch(
    InputType type, {
    required bool palmRejectionEnabled,
  }) => palmRejectionEnabled && type == InputType.touch && _isStylusActive;

  void onPointerUp(PointerEvent event) {
    _lastPointerSamples.remove(event.pointer);
    if (event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus) {
      _isStylusActive = false;
    }
  }

  void onStylusUp() {
    _isStylusActive = false;
    _lastPointerSamples.clear();
  }

  bool shouldDraw(PointerEvent event, {required bool hasStylusSupport}) {
    // classifyInput()は呼び出し元で既に実行済みの前提で_lastInputTypeを参照
    if (!hasStylusSupport) return true;
    return _lastInputType == InputType.stylus ||
        _lastInputType == InputType.mouse;
  }
}
