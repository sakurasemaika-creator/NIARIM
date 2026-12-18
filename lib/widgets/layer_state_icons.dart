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
        canvas.drawLine(
          a + step * d,
          a + step * math.min(d + 1.8, length),
          dashed,
        );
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

/// 表示中の全レイヤーを1枚に結合する印：3枚のレイヤーがそれぞれ
/// 下向きの矢印で下の1枚へ集まる形。「下のレイヤーと結合」
/// ([MergeDownLayerIcon]、1枚→矢印→1枚）と、集まる枚数と矢印の
/// 本数で描き分ける（所有者の依頼、2026-12-18）。
///
/// 以前は薄いシートを3枚／2枚重ねただけの印で、本が積み重なって
/// いるように見えて「統合」と分からなかった（所有者の指摘、
/// 2026-12-18）。一般的なお絵かきソフト（CLIP STUDIO PAINTの
/// 「下のレイヤーと結合」、MediBang Paintの「下に統合」、Krita・
/// Photoshopの結合）でも、結合はシートと下向きの動きで表すので、
/// シートの間に下向き矢印を入れて「下の1枚になる」動きを見せる。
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
          all: true,
        ),
      ),
    );
  }
}

/// 選択中のレイヤーを1つ下のレイヤーと結合する印：上の1枚が
/// 下向きの矢印で下の1枚になる形。全統合（3枚が集まる）と
/// 描き分ける。レイヤー行の結合ボタンと、行・メニューの結合は
/// すべてこの印にそろえる。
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
          all: false,
        ),
      ),
    );
  }
}

class _MergeLayersPainter extends CustomPainter {
  const _MergeLayersPainter(this.color, {required this.all});

  final Color color;

  /// 全統合ならtrue（3枚が集まる）、下の1枚と結合ならfalse
  /// （1枚が下りる）。
  final bool all;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final ink = Paint()..color = color;
    final sheetFill = Paint()..color = color.withValues(alpha: 0.22);
    Paint sheetOutline(double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round;

    void sheet(Rect rect, double outlineWidth) {
      final shape = RRect.fromRectAndRadius(rect, const Radius.circular(1.3));
      canvas.drawRRect(shape, sheetFill);
      canvas.drawRRect(shape, sheetOutline(outlineWidth));
    }

    // 矢印（軸と三角の頭）。[from]から[tip]へ向かう。
    void arrow(Offset from, Offset tip, double shaftWidth, double headHalf) {
      final direction = (tip - from) / (tip - from).distance;
      final headLength = headHalf * 1.45;
      final base = tip - direction * headLength;
      final perpendicular = Offset(-direction.dy, direction.dx);
      canvas.drawLine(
        from,
        base + direction * 0.6,
        Paint()
          ..color = color
          ..strokeWidth = shaftWidth
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(
            base.dx + perpendicular.dx * headHalf,
            base.dy + perpendicular.dy * headHalf,
          )
          ..lineTo(
            base.dx - perpendicular.dx * headHalf,
            base.dy - perpendicular.dy * headHalf,
          )
          ..close(),
        ink,
      );
    }

    if (all) {
      // 上の3枚（全部のレイヤー）と、それぞれから下の1枚へ
      // 集まる3本の矢印。
      for (final left in const [1.6, 8.9, 16.2]) {
        sheet(Rect.fromLTWH(left, 2.6, 6.2, 4.8), 1.5);
      }
      arrow(const Offset(4.7, 8.6), const Offset(8, 15.9), 1.8, 1.7);
      arrow(const Offset(12, 8.6), const Offset(12, 16.1), 2, 1.85);
      arrow(const Offset(19.3, 8.6), const Offset(16, 15.9), 1.8, 1.7);
    } else {
      // 上の1枚と、下の1枚へ下りる1本の矢印。
      sheet(const Rect.fromLTWH(4, 2.4, 16, 5.4), 1.7);
      arrow(const Offset(12, 9), const Offset(12, 16.3), 2.3, 2.2);
    }
    // 結合した後の1枚（濃く塗る）。
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4, 17.4, 16, 4.4),
        const Radius.circular(1.3),
      ),
      ink,
    );
  }

  @override
  bool shouldRepaint(covariant _MergeLayersPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.all != all;
}

/// 選択範囲を反転する印：キャンバスの枠の中で、選択範囲の境界
/// （点線の四角）の外側が塗られ、内側が空いた形。「選ばれている
/// 部分と選ばれていない部分が入れ替わる」ことを、塗りの位置で表す。
/// 以前のしずく（[Icons.invert_colors_outlined]）は色の反転に見え、
/// 不透明度のしずく（[Icons.opacity]）とも紛らわしかった（所有者の
/// 指摘、2026-12-18）。
class SelectionInvertIcon extends StatelessWidget {
  const SelectionInvertIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: _SelectionInvertPainter(color ?? theme.color ?? Colors.black),
      ),
    );
  }
}

class _SelectionInvertPainter extends CustomPainter {
  const _SelectionInvertPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);

    // キャンバスの枠と、その中いっぱいに塗られた「反転後の
    // 選択範囲」。元の選択範囲（点線の四角）の内側だけ空ける。
    const frame = Rect.fromLTWH(2.5, 2.5, 19, 19);
    const hole = Rect.fromLTWH(7.5, 7.5, 9, 9);
    canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());
    canvas.drawRRect(
      RRect.fromRectAndRadius(frame, const Radius.circular(2)),
      Paint()..color = color.withValues(alpha: 0.55),
    );
    canvas.drawRect(hole, Paint()..blendMode = BlendMode.clear);
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(frame, const Radius.circular(2)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    // 元の選択範囲の境界は点線（マーチングアンツ）。
    final dashed = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    void dashedLine(Offset a, Offset b) {
      final length = (b - a).distance;
      final step = (b - a) / length;
      for (var d = 0.0; d < length; d += 3.4) {
        canvas.drawLine(
          a + step * d,
          a + step * math.min(d + 2, length),
          dashed,
        );
      }
    }

    dashedLine(hole.topLeft, hole.topRight);
    dashedLine(hole.topRight, hole.bottomRight);
    dashedLine(hole.bottomRight, hole.bottomLeft);
    dashedLine(hole.bottomLeft, hole.topLeft);
  }

  @override
  bool shouldRepaint(covariant _SelectionInvertPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// フィルターの印：シートの中の描線が粒になってほどけ、右上の
/// 閃光へ変わっていく形。絵に効果がかかってきらめく様子を、
/// 描線→粒→閃光の流れで見せる。
///
/// もとは描画内容クリアの印として描いたが、所有者が「フィルター
/// ボタンのアイコンにしてください。クリアはまた違う表現のほうが
/// いいですね」と決めた（2026-12-18）ため、フィルターへ移した。
class FilterSparkleIcon extends StatelessWidget {
  const FilterSparkleIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: _FilterSparklePainter(color ?? theme.color ?? Colors.black),
      ),
    );
  }
}

class _FilterSparklePainter extends CustomPainter {
  const _FilterSparklePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);

    // シート（左下）。絵はこの中で効果を受けて変わっていく。
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2, 6.5, 14, 14.5),
        const Radius.circular(2),
      ),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeJoin = StrokeJoin.round,
    );

    // シートの中の描線（左下）。右上へ向かうほどほどけて粒になる。
    final stroke = Path();
    for (var i = 0; i <= 24; i++) {
      final t = i / 24;
      final x = 4.7 + 5.7 * t;
      final y = 15.9 - 3.2 * t + 1.65 * math.sin(t * math.pi * 3);
      if (i == 0) {
        stroke.moveTo(x, y);
      } else {
        stroke.lineTo(x, y);
      }
    }
    canvas.drawPath(
      stroke,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // ほどけた粒。シートの右端を越えて閃光へ吸い込まれる。
    for (final (x, y, radius, alpha) in const [
      (12.0, 10.3, 0.92, 0.88),
      (13.9, 8.9, 0.72, 0.72),
      (15.7, 10.5, 0.52, 0.55),
    ]) {
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = color.withValues(alpha: alpha),
      );
    }

    // 効果の閃光（右上の大きな4方向の星と、小さな星）。
    void sparkle(Offset center, double radius) {
      final path = Path();
      for (var i = 0; i < 8; i++) {
        final r = i.isEven ? radius : radius * 0.34;
        final angle = -math.pi / 2 + i * math.pi / 4;
        final point = center + Offset(math.cos(angle), math.sin(angle)) * r;
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(path..close(), Paint()..color = color);
    }

    sparkle(const Offset(18.7, 5.6), 4.3);
    sparkle(const Offset(20.6, 13.4), 1.9);
  }

  @override
  bool shouldRepaint(covariant _FilterSparklePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 描画内容をクリアする印（レイヤーの描画内容クリアと、フレーム内
/// 初期化で共通）：シートの上の描線を、大きな消しゴムが拭って
/// 消していく形。シートは残り、中の絵だけがなくなることを見せる。
///
/// 他のイラスト制作アプリを確認した（2026-12-18）：CLIP STUDIO
/// PAINT・MediBang Paint・Procreate・Kritaはいずれも「クリア」は
/// メニュー文字やDeleteキーで、ゴミ箱はレイヤー削除に使う。つまり
/// アイコンだけで表すなら、ゴミ箱（レイヤーごと消える）と消しゴム
/// ツール（部分的に消す道具）のどちらとも違う形が要る。シート＋
/// 消しゴムなら「シートは残して中身を全部拭う」と読める。閃光の印は
/// フィルターへ移した（[FilterSparkleIcon]）。
class ClearDrawingIcon extends StatelessWidget {
  const ClearDrawingIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: _ClearDrawingPainter(color ?? theme.color ?? Colors.black),
      ),
    );
  }
}

class _ClearDrawingPainter extends CustomPainter {
  const _ClearDrawingPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    // 消しゴムの周りを透かすため、全体を1枚のレイヤーに描く。
    canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());

    // 残るシート（左下）。絵はこの中から拭われてなくなる。
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2.5, 6, 14.5, 15),
        const Radius.circular(2),
      ),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeJoin = StrokeJoin.round,
    );

    // シートの中の描線。右側は消しゴムに拭われて途切れている。
    final stroke = Path();
    for (var i = 0; i <= 20; i++) {
      final t = i / 20;
      final x = 5 + 7.5 * t;
      final y = 16.8 - 1.2 * t + 1.5 * math.sin(t * math.pi * 2.5);
      if (i == 0) {
        stroke.moveTo(x, y);
      } else {
        stroke.lineTo(x, y);
      }
    }
    canvas.drawPath(
      stroke,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // 大きな消しゴム（右上、シートの縁に重なる）。周りを少し
    // 透かして、シートの枠と描線から浮かせる。
    canvas.save();
    canvas.translate(17.4, 5.4);
    canvas.rotate(-0.56);
    final eraser = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-5.8, -3.1, 11.6, 6.2),
      const Radius.circular(1.6),
    );
    canvas.drawRRect(
      eraser,
      Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    // 下のシートの枠が透けないよう、中も一度透かしてから塗る。
    canvas.drawRRect(eraser, Paint()..blendMode = BlendMode.clear);
    canvas.drawRRect(eraser, Paint()..color = color);
    // 消しゴムの帯（拭う側＝左下寄りの境目。角度はそのままで
    // 向きを逆にした、所有者の決定 2026-12-18）。
    canvas.drawLine(
      const Offset(-2.8, -3.1),
      const Offset(-2.8, 3.1),
      Paint()
        ..blendMode = BlendMode.clear
        ..strokeWidth = 1.5,
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ClearDrawingPainter oldDelegate) =>
      oldDelegate.color != color;
}
