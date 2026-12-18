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

/// クリッピング（下のレイヤーの不透明な範囲にだけ描く）の印：下の
/// レイヤーの形と重なった部分だけが塗られて残る形。
/// 以前のはさみ（[Icons.content_cut]）は切り取りと紛らわしく、重なった
/// 2枚＋下向き矢印は「下のレイヤーと結合」に見えた（所有者の指摘、
/// 2026-12-18）ので、矢印を使わず「形の中だけ残る」形にした。
/// CLIP STUDIO PAINTの左の縦線は、レイヤー行の左端の線として別に出す。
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

    // 下のレイヤーの形（右下の四角）と上のレイヤー（左上の四角）。
    // 重なった部分だけが塗られて残り、はみ出した部分は破線になる。
    const lower = Rect.fromLTWH(8, 8, 12.5, 12.5);
    const upper = Rect.fromLTWH(3.5, 3.5, 12.5, 12.5);
    final intersection = upper.intersect(lower);
    canvas.drawRect(
      intersection,
      Paint()..color = color.withValues(alpha: 0.85),
    );
    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRect(lower, outline);
    // 上の四角は破線（下の形の外では消える部分）。
    final dashed = Paint()
      ..color = color.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    void dashedLine(Offset a, Offset b) {
      final length = (b - a).distance;
      final step = (b - a) / length;
      for (var d = 0.0; d < length; d += 3.2) {
        canvas.drawLine(a + step * d, a + step * math.min(d + 1.8, length), dashed);
      }
    }

    dashedLine(upper.topLeft, upper.topRight);
    dashedLine(upper.topRight, upper.bottomRight);
    dashedLine(upper.bottomRight, upper.bottomLeft);
    dashedLine(upper.bottomLeft, upper.topLeft);
  }

  @override
  bool shouldRepaint(covariant _ClippingPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 表示中の全レイヤーを1枚に結合する印：3枚のレイヤーが下の1枚へ
/// 集まる形。2枚だけの「下のレイヤーと結合」([MergeDownLayerIcon])と
/// 枚数で描き分ける（所有者の依頼、2026-12-18）。以前はどちらも
/// [Icons.merge_type]で、同じ印が2行に並んでいた。
class MergeAllLayersIcon extends StatelessWidget {
  const MergeAllLayersIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: _MergeLayersPainter(
          color ?? theme.color ?? Colors.black,
          sheets: 3,
        ),
      ),
    );
  }
}

/// 選択中のレイヤーを1つ下のレイヤーと結合する印：2枚のレイヤーが
/// 下の1枚になる形。全統合（3枚）と枚数で描き分ける。
class MergeDownLayerIcon extends StatelessWidget {
  const MergeDownLayerIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: _MergeLayersPainter(
          color ?? theme.color ?? Colors.black,
          sheets: 2,
        ),
      ),
    );
  }
}

class _MergeLayersPainter extends CustomPainter {
  const _MergeLayersPainter(this.color, {required this.sheets});

  final Color color;

  /// 結合する前の枚数（全統合は3、下と結合は2）。
  final int sheets;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeJoin = StrokeJoin.round;
    // 上の薄いレイヤーたち（結合後の1枚と合わせて[sheets]枚）。
    // 枚数が多いほど「全部」を表す。
    final tops = sheets == 3 ? const [2.0, 7.0, 12.0] : const [5.0, 11.0];
    for (var i = 0; i < tops.length; i++) {
      final sheet = RRect.fromRectAndRadius(
        Rect.fromLTWH(4, tops[i], 16, 4),
        const Radius.circular(1.4),
      );
      canvas.drawRRect(
        sheet,
        Paint()..color = color.withValues(alpha: 0.14 + i * 0.1),
      );
      canvas.drawRRect(sheet, outline);
    }
    // 結合した後の1枚（濃く太く）。
    final merged = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 17.5, 16, 4.5),
      const Radius.circular(1.4),
    );
    canvas.drawRRect(merged, Paint()..color = color.withValues(alpha: 0.9));
    canvas.drawRRect(merged, outline);
  }

  @override
  bool shouldRepaint(covariant _MergeLayersPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.sheets != sheets;
}
