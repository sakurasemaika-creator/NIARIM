import 'dart:math' as math;
import 'dart:ui';

class Ruler {
  final RulerType type;
  final Offset position;
  final double rotation;
  final bool isLocked;
  final bool isVisible;

  /// Whether brush input should be constrained by this ruler.
  ///
  /// Visibility is intentionally independent: a ruler may stay on canvas while
  /// snapping is disabled so the user can freely draw and later re-enable the
  /// same guide without recreating it.
  final bool snapEnabled;
  final RulerSettings settings;

  const Ruler({
    required this.type,
    required this.position,
    this.rotation = 0,
    this.isLocked = false,
    this.isVisible = true,
    this.snapEnabled = true,
    required this.settings,
  });

  Ruler copyWith({
    RulerType? type,
    Offset? position,
    double? rotation,
    bool? isLocked,
    bool? isVisible,
    bool? snapEnabled,
    RulerSettings? settings,
  }) {
    return Ruler(
      type: type ?? this.type,
      position: position ?? this.position,
      rotation: rotation ?? this.rotation,
      isLocked: isLocked ?? this.isLocked,
      isVisible: isVisible ?? this.isVisible,
      snapEnabled: snapEnabled ?? this.snapEnabled,
      settings: settings ?? this.settings,
    );
  }
}

enum RulerType {
  line,
  circle,
  ellipse,
  radial,
  onePointPerspective,
  twoPointPerspective,
  threePointPerspective,

  /// 魚眼パース（5点の曲線透視）。[Ruler.position]がレンズの中心、
  /// [RulerSettings.radiusX]がレンズの縁の半径、[Ruler.rotation]が傾き。
  fisheyePerspective,

  /// 線対称：軸（[Ruler.position]を通り[Ruler.rotation]方向の直線）を境に
  /// 描いた線が反対側へ複製される。
  mirror,

  /// 放射対称：中心まわりに分割数だけ鏡写しを繰り返す。
  radialMirror,

  /// 回転対称：中心まわりに分割数だけ回転複製する（向きも一緒に回る）。
  rotationalSymmetry,

  /// 平行：描き始めの点を通り、定規の角度と平行な直線に沿う。
  parallel,

  /// 同心円：中心からの距離（楕円の縦横比）を保って描く。
  concentricEllipse,

  /// 曲線：制御点を通る滑らかな曲線に沿う。
  curve,
  goldenSpiral,
  phiGrid,
  goldenTriangles,
  ruleOfThirds,
  diagonalMethod,
  dynamicSymmetry,
}

extension RulerTypeReplication on RulerType {
  /// 描いた線そのものを複製する定規（沿わせるのではなく増やす）。
  bool get isReplication => switch (this) {
    RulerType.mirror ||
    RulerType.radialMirror ||
    RulerType.rotationalSymmetry => true,
    _ => false,
  };
}

/// 複製定規が1本の線を増やすときの変換（回転・鏡写しの組み合わせ）。
/// 点は (a*x + c*y + tx, b*x + d*y + ty) へ移る。
class RulerTransform {
  final double a, b, c, d, tx, ty;
  const RulerTransform(this.a, this.b, this.c, this.d, this.tx, this.ty);
  static const identity = RulerTransform(1, 0, 0, 1, 0, 0);
  bool get isIdentity =>
      a == 1 && b == 0 && c == 0 && d == 1 && tx == 0 && ty == 0;
  Offset apply(Offset p) =>
      Offset(a * p.dx + c * p.dy + tx, b * p.dx + d * p.dy + ty);

  /// 進行方向の角度を変換後の向きへ直す（鏡写しでは反転する）。
  double applyAngle(double angle) {
    final v = Offset(
      a * math.cos(angle) + c * math.sin(angle),
      b * math.cos(angle) + d * math.sin(angle),
    );
    return v.direction;
  }
}

extension RulerTypeComposition on RulerType {
  bool get isCompositionGuide => switch (this) {
    RulerType.goldenSpiral ||
    RulerType.phiGrid ||
    RulerType.goldenTriangles ||
    RulerType.ruleOfThirds ||
    RulerType.diagonalMethod ||
    RulerType.dynamicSymmetry => true,
    _ => false,
  };
}

class RulerSettings {
  final int? divisions;
  final Offset? vanishingPoint1;
  final Offset? vanishingPoint2;
  final Offset? vanishingPoint3;
  final double? radiusX;
  final double? radiusY;
  final bool flipHorizontal;

  /// Composition-guide frame size in canvas pixels. These are independent of
  /// the canvas so a guide can be positioned and transformed as an overlay.
  final double? guideWidth;
  final double? guideHeight;

  /// 曲線定規の制御点（キャンバス座標）。空なら既定の弧を使う。
  final List<Offset> curvePoints;

  const RulerSettings({
    this.divisions,
    this.vanishingPoint1,
    this.vanishingPoint2,
    this.vanishingPoint3,
    this.radiusX,
    this.radiusY,
    this.flipHorizontal = false,
    this.guideWidth,
    this.guideHeight,
    this.curvePoints = const [],
  });

  RulerSettings copyWith({
    int? divisions,
    Offset? vanishingPoint1,
    Offset? vanishingPoint2,
    Offset? vanishingPoint3,
    double? radiusX,
    double? radiusY,
    bool? flipHorizontal,
    double? guideWidth,
    double? guideHeight,
    List<Offset>? curvePoints,
  }) {
    return RulerSettings(
      divisions: divisions ?? this.divisions,
      vanishingPoint1: vanishingPoint1 ?? this.vanishingPoint1,
      vanishingPoint2: vanishingPoint2 ?? this.vanishingPoint2,
      vanishingPoint3: vanishingPoint3 ?? this.vanishingPoint3,
      radiusX: radiusX ?? this.radiusX,
      radiusY: radiusY ?? this.radiusY,
      flipHorizontal: flipHorizontal ?? this.flipHorizontal,
      guideWidth: guideWidth ?? this.guideWidth,
      guideHeight: guideHeight ?? this.guideHeight,
      curvePoints: curvePoints ?? this.curvePoints,
    );
  }
}
