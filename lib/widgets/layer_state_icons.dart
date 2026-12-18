import 'dart:math' as math;

import 'package:flutter/material.dart';

/// レイヤーの状態を表す印で、Material Iconsに意味の伝わるグリフが
/// 無いもの。色は[color]（無指定なら周りの[IconTheme]）の1色で描く。

/// 不透明度ロック（透明ピクセルを守る）の印：市松模様（透明を表す
/// チェッカーボード）に鍵を重ねた形。Photoshopの市松模様と、CLIP
/// STUDIO PAINTの鍵＋市松模様に倣う。以前のしずく（[Icons.opacity]）は
/// 不透明度そのものと紛らわしかった。
class OpacityLockIcon extends StatelessWidget {
  const OpacityLockIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: _OpacityLockPainter(color ?? theme.color ?? Colors.black),
      ),
    );
  }
}

class _OpacityLockPainter extends CustomPainter {
  const _OpacityLockPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // 24pxの格子で描き、実際の大きさへ合わせる。
    canvas.scale(size.width / 24, size.height / 24);
    canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());

    // 市松模様のタイル（左上）。3×3の市松で「透明」を表す。
    const tile = Rect.fromLTWH(2, 2, 13.5, 13.5);
    final tileShape = RRect.fromRectAndRadius(tile, const Radius.circular(2));
    canvas.save();
    canvas.clipRRect(tileShape);
    const cell = 13.5 / 3;
    final check = Paint()..color = color.withValues(alpha: 0.75);
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 3; col++) {
        if ((row + col).isEven) {
          canvas.drawRect(
            Rect.fromLTWH(2 + col * cell, 2 + row * cell, cell, cell),
            check,
          );
        }
      }
    }
    canvas.restore();
    canvas.drawRRect(
      tileShape,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // 鍵（右下に重ねる）。市松と重なる所は縁取りを抜いて読みやすくする。
    const body = Rect.fromLTWH(12.5, 14.5, 9.5, 7.5);
    final bodyShape = RRect.fromRectAndRadius(body, const Radius.circular(1.8));
    final shackle = Path()
      ..addArc(const Rect.fromLTWH(14.6, 9.2, 5.3, 7), math.pi, math.pi);
    final clear = Paint()..blendMode = BlendMode.clear;
    canvas.drawPath(
      shackle,
      clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(body.inflate(1.1), const Radius.circular(2.6)),
      clear..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      shackle,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(bodyShape, Paint()..color = color);
    // 鍵穴。
    canvas.drawCircle(
      const Offset(17.25, 17.6),
      1.15,
      Paint()..blendMode = BlendMode.clear,
    );
    canvas.drawRect(
      const Rect.fromLTWH(16.7, 17.6, 1.1, 2.2),
      Paint()..blendMode = BlendMode.clear,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OpacityLockPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// クリッピング（下のレイヤーの不透明な範囲にだけ描く）の印：重なった
/// 2枚のレイヤーの間を下へ向かう矢印（Photoshopの下向き矢印）。
/// CLIP STUDIO PAINTの左の縦線は、レイヤー行の左端の線として別に出す。
/// 以前のはさみ（[Icons.content_cut]）は切り取りと紛らわしかった。
class ClippingIcon extends StatelessWidget {
  const ClippingIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: _ClippingPainter(color ?? theme.color ?? Colors.black),
      ),
    );
  }
}

class _ClippingPainter extends CustomPainter {
  const _ClippingPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);

    // 上のレイヤー（薄く）と下のレイヤー（濃く）。
    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7;
    final upper = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 2.5, 16, 7),
      const Radius.circular(1.8),
    );
    canvas.drawRRect(upper, Paint()..color = color.withValues(alpha: 0.16));
    canvas.drawRRect(upper, outline);
    final lower = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 16.5, 16, 5),
      const Radius.circular(1.8),
    );
    canvas.drawRRect(lower, Paint()..color = color.withValues(alpha: 0.38));
    canvas.drawRRect(lower, outline);

    // 上から下へ向かう矢印（下のレイヤーの形に切り取られる）。
    final arrow = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawLine(const Offset(12, 10.6), const Offset(12, 14.4), arrow);
    canvas.drawPath(
      Path()
        ..moveTo(8.6, 12.2)
        ..lineTo(12, 15.6)
        ..lineTo(15.4, 12.2),
      arrow,
    );
  }

  @override
  bool shouldRepaint(covariant _ClippingPainter oldDelegate) =>
      oldDelegate.color != color;
}
