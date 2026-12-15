import 'dart:math' as math;

import 'package:flutter/material.dart';

/// マウス・ペンをキャンバスに重ねている間、その位置へ描くブラシ径の円。
///
/// 液晶タブレット・板タブ・モニター操作では、描き始める前に太さが
/// 画面上でどれくらいになるか分かる必要がある。白と黒の二重円＋中心点で、
/// どんな色の絵の上でも見えるようにする。
class BrushHoverCursor extends StatelessWidget {
  const BrushHoverCursor({super.key, required this.diameter});

  /// 画面上の直径（論理px）。ブラシ径×表示倍率。
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final size = math.max(diameter, 4.0);
    return IgnorePointer(
      child: CustomPaint(
        size: Size.square(size),
        painter: BrushHoverCursorPainter(diameter: diameter),
      ),
    );
  }
}

/// [BrushHoverCursor]の描画。直径が小さいときは円を最小4pxで描き、
/// 中心点で正確な位置を示す。
class BrushHoverCursorPainter extends CustomPainter {
  const BrushHoverCursorPainter({required this.diameter});

  final double diameter;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.max(diameter, 4.0) / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    // 外側に白、内側に黒。明るい絵でも暗い絵でもどちらかが見える。
    canvas.drawCircle(center, radius, ring..color = Colors.white70);
    if (radius > 2) {
      canvas.drawCircle(center, radius - 1, ring..color = Colors.black54);
    }
    canvas.drawCircle(center, 1, Paint()..color = Colors.black54);
    canvas.drawCircle(center, 0.5, Paint()..color = Colors.white70);
  }

  @override
  bool shouldRepaint(BrushHoverCursorPainter old) => old.diameter != diameter;
}
