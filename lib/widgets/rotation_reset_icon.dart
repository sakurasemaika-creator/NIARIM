import 'package:flutter/material.dart';

/// キャンバスの回転を0°へ戻す印（所有者の依頼、2026-12-17）。
///
/// 以前は左回転・右回転の間に `Icons.restart_alt`（左回りの矢印）を
/// 置いていて、左回転と同じ向きの矢印に見えて誤認した。矢印は使わず、
/// まっすぐ立ったフレームと、その下の水平線・中心の点で「まっすぐ
/// （0°）に戻る」ことを示す。色は[color]（無指定なら周りの
/// [IconTheme]）の1色で、オニオンスキンの印と同じ描き方。
class RotationResetIcon extends StatelessWidget {
  const RotationResetIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: _RotationResetPainter(color ?? theme.color ?? Colors.black),
      ),
    );
  }
}

class _RotationResetPainter extends CustomPainter {
  const _RotationResetPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // 24pxの格子で描き、実際の大きさへ合わせる。
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    // まっすぐ立ったフレーム（紙）。
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(5.5, 3.5, 13, 14),
        const Radius.circular(1.5),
      ),
      stroke,
    );
    // フレームの中心の点（回転の中心）。
    canvas.drawCircle(const Offset(12, 10.5), 1.7, Paint()..color = color);
    // 下の水平線（0°の基準線）。フレームの下辺と平行なことが、
    // 傾いていないことを示す。
    canvas.drawLine(const Offset(3, 21), const Offset(21, 21), stroke);
  }

  @override
  bool shouldRepaint(covariant _RotationResetPainter oldDelegate) =>
      oldDelegate.color != color;
}
