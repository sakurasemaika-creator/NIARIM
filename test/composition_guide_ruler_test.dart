import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/ruler_engine.dart';
import 'package:niarim/models/ruler.dart';

void main() {
  test('composition guides never snap drawing input', () {
    const point = Offset(37, 81);
    for (final type in [
      RulerType.goldenSpiral,
      RulerType.phiGrid,
      RulerType.goldenTriangles,
      RulerType.ruleOfThirds,
      RulerType.diagonalMethod,
      RulerType.dynamicSymmetry,
    ]) {
      final engine = RulerEngine()
        ..setActiveRuler(
          Ruler(
            type: type,
            position: const Offset(100, 100),
            snapEnabled: true,
            settings: const RulerSettings(),
          ),
        );
      expect(engine.snapToRuler(point), point, reason: type.name);
      expect(engine.arcBetween(point, const Offset(60, 120)), isEmpty);
    }
  });

  test('composition guide type identifies itself for panel behavior', () {
    for (final type in [
      RulerType.goldenSpiral,
      RulerType.phiGrid,
      RulerType.goldenTriangles,
      RulerType.ruleOfThirds,
      RulerType.diagonalMethod,
      RulerType.dynamicSymmetry,
    ]) {
      expect(type.isCompositionGuide, isTrue);
    }
    expect(RulerType.line.isCompositionGuide, isFalse);
  });
}
