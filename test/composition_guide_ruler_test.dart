import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/ruler_engine.dart';
import 'package:niarim/models/ruler.dart';
import 'package:niarim/utils/composition_guide_geometry.dart';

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
  test('golden guides start with a golden-ratio frame in canvas orientation', () {
    for (final type in [
      RulerType.goldenSpiral,
      RulerType.phiGrid,
      RulerType.goldenTriangles,
      RulerType.dynamicSymmetry,
    ]) {
      final landscape = compositionGuideInitialSize(type, 1920, 1080);
      expect(landscape.width / landscape.height, closeTo(kGoldenRatio, 1e-6));
      expect(landscape.width, lessThanOrEqualTo(1920 * 0.88));
      expect(landscape.height, lessThanOrEqualTo(1080 * 0.88));

      final portrait = compositionGuideInitialSize(type, 1080, 1920);
      expect(portrait.width / portrait.height, closeTo(1 / kGoldenRatio, 1e-6));
      expect(portrait.width, lessThanOrEqualTo(1080 * 0.88));
      expect(portrait.height, lessThanOrEqualTo(1920 * 0.88));
    }

    final thirds = compositionGuideInitialSize(RulerType.ruleOfThirds, 1920, 1080);
    expect(thirds.width / thirds.height, closeTo(1920 / 1080, 1e-6));
  });

  test('golden guide resize preserves ratio and the opposite corner', () {
    final height = 600 / kGoldenRatio;
    final ruler = Ruler(
      type: RulerType.phiGrid,
      position: const Offset(500, 400),
      settings: RulerSettings(guideWidth: 600, guideHeight: height),
    );
    final originalTopLeft = compositionGuideHandlePositions(
      ruler,
    )['resizeTL']!;
    final resized = compositionGuideWithHandleAt(
      ruler,
      'resizeBR',
      Offset(200 + 900, 400 - height / 2 + height * 1.5),
    );

    expect(
      resized.settings.guideWidth! / resized.settings.guideHeight!,
      closeTo(kGoldenRatio, 1e-6),
    );
    expect(resized.settings.guideWidth, closeTo(900, 1e-4));
    final resizedTopLeft = compositionGuideHandlePositions(
      resized,
    )['resizeTL']!;
    expect((resizedTopLeft - originalTopLeft).distance, lessThan(1e-4));
  });

  test('free-aspect composition guide can change width and height separately', () {
    final ruler = Ruler(
      type: RulerType.ruleOfThirds,
      position: const Offset(500, 500),
      settings: const RulerSettings(guideWidth: 600, guideHeight: 400),
    );
    final originalTopLeft = compositionGuideHandlePositions(
      ruler,
    )['resizeTL']!;
    final resized = compositionGuideWithHandleAt(
      ruler,
      'resizeBR',
      const Offset(1000, 550),
    );

    expect(resized.settings.guideWidth, closeTo(800, 1e-6));
    expect(resized.settings.guideHeight, closeTo(250, 1e-6));
    expect(resized.settings.guideWidth! / resized.settings.guideHeight!, closeTo(3.2, 1e-6));
    final resizedTopLeft = compositionGuideHandlePositions(
      resized,
    )['resizeTL']!;
    expect((resizedTopLeft - originalTopLeft).distance, lessThan(1e-6));
  });

  test('composition guide move and rotate preserve frame dimensions', () {
    final ruler = Ruler(
      type: RulerType.goldenSpiral,
      position: const Offset(400, 300),
      settings: const RulerSettings(guideWidth: 800, guideHeight: 800 / 1.618033988749895),
    );
    final moved = compositionGuideWithHandleAt(
      ruler,
      'move',
      const Offset(700, 600),
    );
    expect(moved.position, const Offset(700, 600));
    expect(moved.settings.guideWidth, ruler.settings.guideWidth);
    expect(moved.settings.guideHeight, ruler.settings.guideHeight);

    final rotated = compositionGuideWithHandleAt(
      moved,
      'rotate',
      const Offset(800, 500),
    );
    expect(rotated.rotation, closeTo(math.pi / 4, 1e-6));
    expect(rotated.settings.guideWidth, ruler.settings.guideWidth);
    expect(rotated.settings.guideHeight, ruler.settings.guideHeight);
  });

  test('mirrored golden guide corners keep the opposite physical corner fixed', () {
    final height = 600 / kGoldenRatio;
    final ruler = Ruler(
      type: RulerType.goldenSpiral,
      position: const Offset(500, 400),
      settings: RulerSettings(
        guideWidth: 600,
        guideHeight: height,
        flipHorizontal: true,
      ),
    );
    final handles = compositionGuideHandlePositions(ruler);
    final fixedCorner = handles['resizeBR']!;
    final resized = compositionGuideWithHandleAt(
      ruler,
      'resizeTL',
      Offset(1100, 400 - height / 2 - height * 1.5),
    );

    expect(resized.settings.guideWidth, closeTo(900, 1e-4));
    expect(
      resized.settings.guideWidth! / resized.settings.guideHeight!,
      closeTo(kGoldenRatio, 1e-6),
    );
    final after = compositionGuideHandlePositions(resized);
    expect((after['resizeBR']! - fixedCorner).distance, lessThan(1e-4));
    expect(after['resizeTL']!.dx, closeTo(1100, 1e-4));
  });

}
