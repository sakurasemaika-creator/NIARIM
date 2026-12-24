import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/ruler_engine.dart';
import 'package:niarim/models/ruler.dart';

void main() {
  RulerEngine engineFor(Ruler ruler) => RulerEngine()..setActiveRuler(ruler);

  test('線対称定規：軸の反対側へ鏡写しされる', () {
    final engine = engineFor(
      Ruler(
        type: RulerType.mirror,
        position: const Offset(100, 100),
        rotation: math.pi / 2, // 縦の軸
        settings: const RulerSettings(),
      ),
    );
    final transforms = engine.replicationTransforms();
    expect(transforms, hasLength(2));
    final mirrored = transforms[1].apply(const Offset(160, 130));
    expect(mirrored.dx, closeTo(40, 0.001));
    expect(mirrored.dy, closeTo(130, 0.001));
  });

  test('回転対称定規：分割数だけ回転複製される', () {
    final engine = engineFor(
      Ruler(
        type: RulerType.rotationalSymmetry,
        position: Offset.zero,
        settings: const RulerSettings(divisions: 4),
      ),
    );
    final transforms = engine.replicationTransforms();
    expect(transforms, hasLength(4));
    final rotated = transforms[1].apply(const Offset(100, 0));
    expect(rotated.dx, closeTo(0, 0.001));
    expect(rotated.dy, closeTo(100, 0.001));
  });

  test('放射対称定規：分割数の2倍に複製され上限16分割', () {
    final engine = engineFor(
      Ruler(
        type: RulerType.radialMirror,
        position: Offset.zero,
        settings: const RulerSettings(divisions: 99),
      ),
    );
    expect(engine.replicationTransforms(), hasLength(32));
  });

  test('スナップOFFでは複製されない', () {
    final engine = engineFor(
      Ruler(
        type: RulerType.mirror,
        position: Offset.zero,
        snapEnabled: false,
        settings: const RulerSettings(),
      ),
    );
    expect(engine.replicationTransforms(), hasLength(1));
  });

  test('曲線定規：制御点を通る曲線へ寄る', () {
    final engine = engineFor(
      Ruler(
        type: RulerType.curve,
        position: Offset.zero,
        settings: const RulerSettings(
          curvePoints: [Offset(0, 0), Offset(100, -100), Offset(200, 0)],
        ),
      ),
    );
    final snapped = engine.snapToRuler(const Offset(100, -80));
    expect((snapped - const Offset(100, -100)).distance, lessThan(25));
  });
}
