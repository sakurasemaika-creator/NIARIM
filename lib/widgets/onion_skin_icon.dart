import 'package:flutter/material.dart';

/// オニオンスキン（前後のコマを半透明で重ねて表示する）の印。
///
/// Material Iconsにふさわしいグリフが無い（`Icons.tune`はスライダー調整、
/// `Icons.layers_outlined`はレイヤーパネルと紛らわしい）ため描く。
/// 前のコマ・今のコマ・次のコマの3枚の枠を横にずらして重ね、前後は
/// 薄く、今のコマは濃く描く。色は[color]（無指定なら周りの
/// [IconTheme]）の1色で、半透明の重なりで前後を表す。
class OnionSkinIcon extends StatelessWidget {
  const OnionSkinIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: _OnionSkinPainter(color ?? theme.color ?? Colors.black),
      ),
    );
  }
}

class _OnionSkinPainter extends CustomPainter {
  const _OnionSkinPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // 24pxの格子で描き、実際の大きさへ合わせる。
    canvas.scale(size.width / 24, size.height / 24);
    const frameWidth = 10.5;
    const frameHeight = 15.0;
    const top = (24 - frameHeight) / 2;
    RRect frame(double left) => RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, frameWidth, frameHeight),
      const Radius.circular(2),
    );
    // 前後のコマ：薄い塗りと薄い枠。
    final ghostFill = Paint()..color = color.withValues(alpha: 0.16);
    final ghostStroke = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final left in const [1.5, 12.0]) {
      canvas.drawRRect(frame(left), ghostFill);
      canvas.drawRRect(frame(left), ghostStroke);
    }
    // 今のコマ：濃い枠と真ん中の点（描いている絵）。
    final current = frame(6.75);
    canvas.drawRRect(current, Paint()..color = color.withValues(alpha: 0.10));
    canvas.drawRRect(
      current,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    canvas.drawCircle(const Offset(12, 12), 1.7, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _OnionSkinPainter oldDelegate) =>
      oldDelegate.color != color;
}
