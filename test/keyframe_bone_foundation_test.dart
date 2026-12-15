import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/bone_fk_engine.dart';
import 'package:niarim/engine/layer_keyframe_engine.dart';
import 'package:niarim/models/bone_rig.dart';
import 'package:niarim/models/layer_keyframe.dart';

void main() {
  group('keyframe extensions', () {
    test('opacity, scaleXY, anchor, skew round-trip and lerp', () {
      const a = LayerKeyframe(
        frameIndex: 0,
        opacity: 0,
        scaleX: 1,
        scaleY: 2,
        anchorX: 0,
        anchorY: 1,
        skewX: 10,
      );
      const b = LayerKeyframe(
        frameIndex: 10,
        opacity: 1,
        scaleX: 3,
        scaleY: 4,
        anchorX: 1,
        anchorY: 0,
        skewX: -10,
      );
      final mid = LayerKeyframe.lerp(a, b, 0.5);
      expect(mid.opacity, 0.5);
      expect(mid.effectiveScaleX, 2);
      expect(mid.effectiveScaleY, 3);
      expect(mid.anchorX, 0.5);
      expect(mid.skewX, 0);
      final restored = LayerKeyframe.fromJson(a.toJson());
      expect(restored.opacity, 0);
      expect(restored.scaleY, 2);
      expect(restored.anchorY, 1);
    });

    test('old data defaults and hold/back easing', () {
      final old = LayerKeyframe.fromJson({
        'frameIndex': 3,
        'x': 1,
        'y': 2,
        'scale': 1,
        'rotation': 0,
      });
      expect(old.opacity, 1);
      expect(old.anchorX, 0.5);
      expect(LayerKeyframeEngine.ease(LayerKeyframeEasing.hold, 0.99), 0);
      expect(LayerKeyframeEngine.ease(LayerKeyframeEasing.hold, 1), 1);
      expect(
        LayerKeyframeEngine.ease(LayerKeyframeEasing.easeOutBack, 0.8),
        greaterThan(1),
      );
      expect(
        LayerKeyframeEngine.ease(LayerKeyframeEasing.easeInBack, 0.2),
        lessThan(0),
      );
    });
  });

  group('bone FK', () {
    test('child follows parent rotation and pose keyframes interpolate', () {
      const rig = BoneRig(
        bones: [
          Bone(id: 'arm', name: 'arm', x: 0, y: 0, length: 100, angle: 0),
          Bone(id: 'hand', name: 'hand', parentId: 'arm', length: 50, angle: 0),
        ],
        poseKeyframes: [
          BonePoseKeyframe(frameIndex: 0),
          BonePoseKeyframe(frameIndex: 10, angleOffsets: {'arm': 90}),
        ],
      );
      final engine = BoneFkEngine();
      final start = engine.solve(rig, 0);
      expect(start[1].rootX, closeTo(100, 0.001));
      expect(start[1].tipX, closeTo(150, 0.001));
      final end = engine.solve(rig, 10);
      expect(end[0].tipY, closeTo(100, 0.001));
      expect(end[1].rootY, closeTo(100, 0.001));
      expect(end[1].tipY, closeTo(150, 0.001));
      final mid = engine.solve(rig, 5);
      expect(mid[0].worldAngle, closeTo(45, 0.001));
    });

    test('cycles and overflow are sanitized, json round-trips', () {
      final rig = BoneRig.fromJson({
        'bones': [
          {'id': 'a', 'name': 'a', 'parentId': 'b'},
          {'id': 'b', 'name': 'b', 'parentId': 'a'},
        ],
        'poseKeyframes': [],
      });
      expect(
        rig.bones.where((b) => b.parentId == null).length,
        greaterThanOrEqualTo(1),
      );
      expect(BoneFkEngine().solve(rig, 0), hasLength(2));
      final restored = BoneRig.fromJson(rig.toJson());
      expect(restored.bones, hasLength(2));
    });
  });
}
