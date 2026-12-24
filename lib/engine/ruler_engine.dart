import 'dart:math';
import 'dart:ui';

import '../models/ruler.dart';
import 'fisheye_perspective.dart';

class RulerEngine {
  Ruler? _activeRuler;
  Ruler? get activeRuler => _activeRuler;

  // 透視定規（1〜3点透視）用：1ストローク中は最初に決定した消失点・直線を
  // 維持し続けるための状態（消失点へ向かう直線に沿って描画補助する）。
  Offset? _strokeAnchor;

  /// The direction of the guide line the stroke follows (unit length).
  Offset? _strokeGuide;

  // 魚眼パース定規用：ストロークが沿う線（描き始めの向きで決める）と、
  // 向きを決めるまでに動く距離（キャンバスpx）。
  FisheyeCurve? _strokeCurve;
  double _directionDistance = 8;

  void setActiveRuler(Ruler? ruler) {
    _activeRuler = ruler;
    _strokeAnchor = null;
    _strokeGuide = null;
    _strokeCurve = null;
  }

  /// 1回のドラッグ（ストローク）開始時に呼び出す。透視定規のスナップ基準を
  /// リセットし、次のsnapToRuler呼び出しが新しいストロークの開始点として
  /// 扱われるようにする。[directionDistance]は、魚眼パース定規でどの線に
  /// 沿うかを決めるまでに動く距離（キャンバスpx。画面上で一定になるよう
  /// 呼び出し側が拡大率から決める）。
  void beginStroke({double? directionDistance}) {
    _strokeAnchor = null;
    _strokeGuide = null;
    _strokeCurve = null;
    if (directionDistance != null) _directionDistance = directionDistance;
  }

  Offset snapToRuler(Offset point) {
    final ruler = _activeRuler;
    // Snap is independent from ruler visibility/existence. Keeping the active
    // ruler here lets its guide and handles remain usable while brush input is
    // temporarily freehand, then resume against the exact same ruler.
    if (ruler == null || !ruler.snapEnabled || ruler.type.isCompositionGuide) {
      return point;
    }
    final settings = ruler.settings;
    return switch (ruler.type) {
      RulerType.line => _snapToLine(point),
      RulerType.circle => _snapToCircle(point),
      RulerType.ellipse => _snapToEllipse(point),
      RulerType.radial => _snapToRadial(point),
      RulerType.onePointPerspective => _snapToPerspective(
        point,
        [settings.vanishingPoint1 ?? ruler.position],
        horizontal: true,
        vertical: true,
      ),
      RulerType.twoPointPerspective => _snapToPerspective(point, [
        settings.vanishingPoint1 ?? const Offset(200, 540),
        settings.vanishingPoint2 ?? const Offset(1720, 540),
      ], vertical: true),
      RulerType.threePointPerspective => _snapToPerspective(point, [
        settings.vanishingPoint1 ?? const Offset(200, 540),
        settings.vanishingPoint2 ?? const Offset(1720, 540),
        settings.vanishingPoint3 ?? const Offset(960, 100),
      ]),
      RulerType.fisheyePerspective => _snapToFisheye(point, ruler),
      // 複製定規は線を沿わせず、そのまま描いて複製する。
      RulerType.mirror ||
      RulerType.radialMirror ||
      RulerType.rotationalSymmetry => point,
      RulerType.parallel => _snapToParallel(point, ruler),
      RulerType.concentricEllipse => _snapToConcentric(point, ruler),
      RulerType.curve => _snapToCurve(point, ruler),
      RulerType.goldenSpiral ||
      RulerType.phiGrid ||
      RulerType.goldenTriangles ||
      RulerType.ruleOfThirds ||
      RulerType.diagonalMethod ||
      RulerType.dynamicSymmetry => point,
    };
  }

  /// 魚眼パース定規：描き始めの点を通る3本の線（横の円弧・縦の円弧・
  /// 中心を通る直線）のうち、描き始めた向きに最も近い1本に沿わせる。
  /// 向きが決まるまで（[_directionDistance]動くまで）は描き始めの点に
  /// 留め、決まった後は同じ線の上へ投影し続ける。
  Offset _snapToFisheye(Offset point, Ruler ruler) {
    final radius = ruler.settings.radiusX ?? 300;
    final c = cos(ruler.rotation);
    final s = sin(ruler.rotation);
    Offset toLocal(Offset p) {
      final d = p - ruler.position;
      return Offset(d.dx * c + d.dy * s, -d.dx * s + d.dy * c);
    }

    Offset toWorld(Offset p) =>
        ruler.position + Offset(p.dx * c - p.dy * s, p.dx * s + p.dy * c);

    final anchor = _strokeAnchor;
    if (anchor == null) {
      _strokeAnchor = point;
      return point;
    }
    var curve = _strokeCurve;
    if (curve == null) {
      if ((point - anchor).distance < _directionDistance) return anchor;
      curve = _strokeCurve = fisheyeCurveAlong(
        toLocal(anchor),
        toLocal(point) - toLocal(anchor),
        radius,
      );
    }
    return toWorld(curve.project(toLocal(point)));
  }

  Offset _snapToLine(Offset point) {
    final ruler = _activeRuler!;
    final angle = ruler.rotation;
    final c = cos(angle);
    final s = sin(angle);
    final dx = point.dx - ruler.position.dx;
    final dy = point.dy - ruler.position.dy;
    final projection = dx * c + dy * s;
    return Offset(
      ruler.position.dx + projection * c,
      ruler.position.dy + projection * s,
    );
  }

  Offset _snapToCircle(Offset point) {
    final ruler = _activeRuler!;
    final radius = ruler.settings.radiusX ?? 100;
    final dx = point.dx - ruler.position.dx;
    final dy = point.dy - ruler.position.dy;
    final dist = sqrt(dx * dx + dy * dy);
    if (dist == 0) return point;
    return Offset(
      ruler.position.dx + dx / dist * radius,
      ruler.position.dy + dy / dist * radius,
    );
  }

  Offset _snapToEllipse(Offset point) {
    final ruler = _activeRuler!;
    final rx = ruler.settings.radiusX ?? 100;
    final ry = ruler.settings.radiusY ?? 60;
    final dx = point.dx - ruler.position.dx;
    final dy = point.dy - ruler.position.dy;
    // rotationは楕円全体の回転角度（楕円定規の回転）。
    // 一旦楕円のローカル座標系（回転前）へ変換してから楕円上の最近傍角度を求め、
    // 再度ワールド座標へ回転させて戻す。
    final cr = cos(-ruler.rotation);
    final sr = sin(-ruler.rotation);
    final localDx = dx * cr - dy * sr;
    final localDy = dx * sr + dy * cr;
    if (rx <= 0 || ry <= 0) return point;
    final angle = atan2(localDy / ry, localDx / rx);
    return _fromEllipseAngle(ruler.position, rx, ry, cr, -sr, angle);
  }

  /// Intermediate points on the short arc between two snapped samples.
  /// The maximum radius bounds how far each chord can leave the guide.
  List<Offset> arcBetween(Offset from, Offset to) {
    final ruler = _activeRuler;
    if (ruler == null || !ruler.snapEnabled || ruler.type.isCompositionGuide) {
      return const [];
    }
    if (ruler.type == RulerType.fisheyePerspective) {
      final curve = _strokeCurve;
      final localCenter = curve?.center;
      final radius = curve?.radius;
      if (localCenter == null || radius == null) return const [];
      final c = cos(ruler.rotation), s = sin(ruler.rotation);
      final center =
          ruler.position +
          Offset(
            localCenter.dx * c - localCenter.dy * s,
            localCenter.dx * s + localCenter.dy * c,
          );
      return _arcOnEllipse(from, to, center, radius, radius, 1, 0);
    }
    if (ruler.type != RulerType.circle && ruler.type != RulerType.ellipse) {
      return const [];
    }
    final rx = ruler.settings.radiusX ?? 100;
    final ry = ruler.type == RulerType.circle
        ? rx
        : ruler.settings.radiusY ?? 60;
    final c = ruler.type == RulerType.circle ? 1.0 : cos(ruler.rotation);
    final s = ruler.type == RulerType.circle ? 0.0 : sin(ruler.rotation);
    return _arcOnEllipse(from, to, ruler.position, rx, ry, c, s);
  }

  List<Offset> _arcOnEllipse(
    Offset from,
    Offset to,
    Offset center,
    double rx,
    double ry,
    double c,
    double s,
  ) {
    if (rx <= 0 || ry <= 0 || !rx.isFinite || !ry.isFinite) return const [];
    double angle(Offset point) {
      final d = point - center;
      return atan2((-d.dx * s + d.dy * c) / ry, (d.dx * c + d.dy * s) / rx);
    }

    final start = angle(from);
    final sweep = (angle(to) - start + pi) % (2 * pi) - pi;
    if (!sweep.isFinite) return const [];
    final segments = (sweep.abs() * sqrt(max(rx, ry))).ceil().clamp(1, 512);
    return [
      for (var index = 1; index < segments; index++)
        _fromEllipseAngle(
          center,
          rx,
          ry,
          c,
          s,
          start + sweep * index / segments,
        ),
    ];
  }

  Offset _fromEllipseAngle(
    Offset center,
    double rx,
    double ry,
    double c,
    double s,
    double angle,
  ) {
    final x = rx * cos(angle);
    final y = ry * sin(angle);
    return center + Offset(x * c - y * s, x * s + y * c);
  }

  Offset _snapToRadial(Offset point) {
    final ruler = _activeRuler!;
    final divisions = ruler.settings.divisions ?? 8;
    final dx = point.dx - ruler.position.dx;
    final dy = point.dy - ruler.position.dy;
    // rotationは各スポークの基準角度のオフセット（回転角度は変更可能）。
    final angle = atan2(dy, dx) - ruler.rotation;
    final sliceAngle = 2 * pi / divisions;
    final snappedAngle =
        (angle / sliceAngle).round() * sliceAngle + ruler.rotation;
    final dist = sqrt(dx * dx + dy * dy);
    return Offset(
      ruler.position.dx + dist * cos(snappedAngle),
      ruler.position.dy + dist * sin(snappedAngle),
    );
  }

  /// 透視定規（1〜3点透視）：描き始めの点を通る案内線（各消失点へ向かう
  /// 直線、1点透視では水平・垂直、2点透視では垂直も）のうち、描き始めた
  /// 向きに最も近い1本に沿わせる。向きが決まるまで（[_directionDistance]
  /// 動くまで）は描き始めの点に留め、決まった後は同じ線の上へ投影し続ける。
  ///
  /// 以前は描き始めの点に最も近い消失点の線に決めていたため、2点透視で
  /// 遠い方の消失点へ向かう線・垂直の線、1点透視で水平の線が引けなかった。
  Offset _snapToPerspective(
    Offset point,
    List<Offset> vanishingPoints, {
    bool horizontal = false,
    bool vertical = false,
  }) {
    final anchor = _strokeAnchor;
    if (anchor == null) {
      _strokeAnchor = point;
      return point;
    }
    var guide = _strokeGuide;
    if (guide == null) {
      final drawn = point - anchor;
      if (drawn.distance < _directionDistance) return anchor;
      final along = drawn / drawn.distance;
      // The angle between the drawn direction and a line (either way along
      // it).
      double angleTo(Offset line) =>
          acos((line.dx * along.dx + line.dy * along.dy).abs().clamp(0.0, 1.0));
      Offset? best;
      var bestAngle = double.infinity;
      for (final vp in vanishingPoints) {
        final toVp = vp - anchor;
        if (toVp.distance < 1e-6) continue;
        final line = toVp / toVp.distance;
        final angle = angleTo(line);
        if (angle < bestAngle) {
          bestAngle = angle;
          best = line;
        }
      }
      // Horizontal and vertical help where no vanishing point's line goes:
      // taken only when clearly closer (a line to the vanishing point a few
      // degrees off vertical is not told apart from vertical by the start of
      // a stroke).
      const margin = 8 * pi / 180;
      for (final axis in [
        if (horizontal) const Offset(1, 0),
        if (vertical) const Offset(0, 1),
      ]) {
        final angle = angleTo(axis);
        if (best == null || angle + margin < bestAngle) {
          bestAngle = angle;
          best = axis;
        }
      }
      if (best == null) return point;
      guide = _strokeGuide = best;
    }
    final rel = point - anchor;
    return anchor + guide * (rel.dx * guide.dx + rel.dy * guide.dy);
  }

  /// 平行定規：描き始めの点を通り、定規の角度と平行な直線へ投影する。
  Offset _snapToParallel(Offset point, Ruler ruler) {
    final anchor = _strokeAnchor ??= point;
    final dir = Offset(cos(ruler.rotation), sin(ruler.rotation));
    final rel = point - anchor;
    return anchor + dir * (rel.dx * dir.dx + rel.dy * dir.dy);
  }

  /// 同心円定規：描き始めの点を通る同心楕円（縦横比は定規の設定）の上へ
  /// 投影する。半径は描き始めで決まるので、大きさの違う円を何本でも引ける。
  Offset _snapToConcentric(Offset point, Ruler ruler) {
    final anchor = _strokeAnchor ??= point;
    final rx = ruler.settings.radiusX ?? 200;
    final ry = ruler.settings.radiusY ?? rx;
    if (rx <= 0 || ry <= 0) return point;
    final c = cos(-ruler.rotation), s = sin(-ruler.rotation);
    Offset local(Offset p) {
      final d = p - ruler.position;
      return Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
    }

    final a = local(anchor);
    final scale = sqrt((a.dx / rx) * (a.dx / rx) + (a.dy / ry) * (a.dy / ry));
    if (scale <= 1e-9) return point;
    final p = local(point);
    final angle = atan2(p.dy / (ry * scale), p.dx / (rx * scale));
    final onEllipse = Offset(rx * scale * cos(angle), ry * scale * sin(angle));
    final bc = cos(ruler.rotation), bs = sin(ruler.rotation);
    return ruler.position +
        Offset(
          onEllipse.dx * bc - onEllipse.dy * bs,
          onEllipse.dx * bs + onEllipse.dy * bc,
        );
  }

  /// 曲線定規の制御点（未設定なら中心まわりの既定の弧）。
  static List<Offset> curveControlPoints(Ruler ruler) {
    if (ruler.settings.curvePoints.length >= 2) {
      return ruler.settings.curvePoints;
    }
    final c = ruler.position;
    return [
      c + const Offset(-320, 120),
      c + const Offset(-110, -140),
      c + const Offset(120, -140),
      c + const Offset(320, 120),
    ];
  }

  /// 制御点を通るCatmull-Rom曲線を細かく刻んだ点列。
  static List<Offset> curveSamples(Ruler ruler, {int perSegment = 24}) {
    final pts = curveControlPoints(ruler);
    if (pts.length < 2) return pts;
    Offset at(int i) => pts[i.clamp(0, pts.length - 1)];
    final out = <Offset>[];
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = at(i - 1), p1 = at(i), p2 = at(i + 1), p3 = at(i + 2);
      for (var j = 0; j < perSegment; j++) {
        final t = j / perSegment;
        final t2 = t * t, t3 = t2 * t;
        out.add(
          Offset(
            0.5 *
                ((2 * p1.dx) +
                    (-p0.dx + p2.dx) * t +
                    (2 * p0.dx - 5 * p1.dx + 4 * p2.dx - p3.dx) * t2 +
                    (-p0.dx + 3 * p1.dx - 3 * p2.dx + p3.dx) * t3),
            0.5 *
                ((2 * p1.dy) +
                    (-p0.dy + p2.dy) * t +
                    (2 * p0.dy - 5 * p1.dy + 4 * p2.dy - p3.dy) * t2 +
                    (-p0.dy + 3 * p1.dy - 3 * p2.dy + p3.dy) * t3),
          ),
        );
      }
    }
    out.add(pts.last);
    return out;
  }

  Offset _snapToCurve(Offset point, Ruler ruler) {
    final samples = curveSamples(ruler);
    var best = point;
    var bestDist = double.infinity;
    for (var i = 0; i < samples.length - 1; i++) {
      final a = samples[i], b = samples[i + 1];
      final d = b - a;
      final len2 = d.dx * d.dx + d.dy * d.dy;
      final t = len2 <= 0
          ? 0.0
          : (((point - a).dx * d.dx + (point - a).dy * d.dy) / len2)
                .clamp(0.0, 1.0)
                .toDouble();
      final q = a + d * t;
      final dist = (point - q).distanceSquared;
      if (dist < bestDist) {
        bestDist = dist;
        best = q;
      }
    }
    return best;
  }
}

extension RulerReplication on RulerEngine {
  /// 複製定規の変換一覧（元の線を含む）。複製しない定規・スナップOFFでは
  /// 元の線だけを返す。分割数は描画負荷のため16まで。
  List<RulerTransform> replicationTransforms() {
    final ruler = activeRuler;
    if (ruler == null || !ruler.snapEnabled || !ruler.type.isReplication) {
      return const [RulerTransform.identity];
    }
    final c = ruler.position;
    RulerTransform about(double a, double b, double cc, double d) =>
        RulerTransform(
          a,
          b,
          cc,
          d,
          c.dx - (a * c.dx + cc * c.dy),
          c.dy - (b * c.dx + d * c.dy),
        );
    RulerTransform rotate(double angle) {
      final co = cos(angle), si = sin(angle);
      return about(co, si, -si, co);
    }

    // 軸方向 rotation の直線への鏡写し。
    RulerTransform mirror() {
      final co = cos(2 * ruler.rotation), si = sin(2 * ruler.rotation);
      return about(co, si, si, -co);
    }

    switch (ruler.type) {
      case RulerType.mirror:
        return [RulerTransform.identity, mirror()];
      case RulerType.rotationalSymmetry:
        final n = (ruler.settings.divisions ?? 6).clamp(2, 16);
        return [for (var k = 0; k < n; k++) rotate(2 * pi * k / n)];
      case RulerType.radialMirror:
        final n = (ruler.settings.divisions ?? 6).clamp(2, 16);
        final m = mirror();
        RulerTransform compose(RulerTransform r, RulerTransform q) =>
            RulerTransform(
              r.a * q.a + r.c * q.b,
              r.b * q.a + r.d * q.b,
              r.a * q.c + r.c * q.d,
              r.b * q.c + r.d * q.d,
              r.a * q.tx + r.c * q.ty + r.tx,
              r.b * q.tx + r.d * q.ty + r.ty,
            );
        return [
          for (var k = 0; k < n; k++) ...[
            rotate(2 * pi * k / n),
            compose(rotate(2 * pi * k / n), m),
          ],
        ];
      default:
        return const [RulerTransform.identity];
    }
  }
}
