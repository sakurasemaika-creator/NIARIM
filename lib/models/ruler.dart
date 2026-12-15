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
  goldenSpiral,
  phiGrid,
  goldenTriangles,
  ruleOfThirds,
  diagonalMethod,
  dynamicSymmetry,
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
    );
  }
}
