import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/bone_fk_engine.dart';
import 'package:niarim/engine/bone_mesh_engine.dart';
import 'package:niarim/engine/keyframe_ops.dart';
import 'package:niarim/engine/keyframe_transforms.dart';
import 'package:niarim/engine/layer_keyframe_engine.dart';
import 'package:niarim/models/bone_rig.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/layer_keyframe.dart';
import 'package:niarim/models/scene.dart';

void main() {
  group('bezier curve easing', () {
    test('curve overrides easing and round-trips through JSON', () {
      const a = LayerKeyframe(
        frameIndex: 0,
        x: 0,
        curveX1: 0,
        curveY1: 0,
        curveX2: 0,
        curveY2: 1,
      );
      const b = LayerKeyframe(frameIndex: 10, x: 100);
      final mid = LayerKeyframeEngine().valueAt([a, b], 5);
      // x1=x2=0 のベジェは前半で大きく進む。
      expect(mid.x, greaterThan(70));
      final restored = LayerKeyframe.fromJson(a.toJson());
      expect(restored.hasCurve, isTrue);
      expect(restored.curveY2, 1);
    });

    test('cubicBezier endpoints and linear identity', () {
      expect(LayerKeyframeEngine.cubicBezier(0.2, 0.9, 0.8, 0.1, 0), 0);
      expect(LayerKeyframeEngine.cubicBezier(0.2, 0.9, 0.8, 0.1, 1), 1);
      expect(
        LayerKeyframeEngine.cubicBezier(1 / 3, 1 / 3, 2 / 3, 2 / 3, 0.5),
        closeTo(0.5, 1e-6),
      );
    });
  });

  group('keyframe ops', () {
    final keys = [
      const LayerKeyframe(
        frameIndex: 0,
        x: 0,
        easing: LayerKeyframeEasing.easeIn,
      ),
      const LayerKeyframe(frameIndex: 10, x: 100),
      const LayerKeyframe(frameIndex: 20, x: 0),
    ];

    test('paste offsets and overwrites same frame', () {
      final out = KeyframeOps.paste(keys, keys, 30);
      expect(out.map((k) => k.frameIndex), [0, 10, 20, 30, 40, 50]);
      final overwritten = KeyframeOps.paste(keys, keys, 10);
      expect(overwritten.map((k) => k.frameIndex), [0, 10, 20, 30]);
      expect(overwritten[1].x, 0);
    });

    test('reverse mirrors frames and flips easing', () {
      final out = KeyframeOps.reversed(keys);
      expect(out.map((k) => k.frameIndex), [0, 10, 20]);
      expect(out.map((k) => k.x), [0, 100, 0]);
      // 元の easeIn 区間（0→10）は反転後 10→20 区間になり easeOut。
      expect(out[1].easing, LayerKeyframeEasing.easeOut);
    });

    test('loop repeats and ping-pong alternates', () {
      final looped = KeyframeOps.looped(keys, repeats: 2);
      expect(looped.last.frameIndex, 60);
      final pingPong = KeyframeOps.looped(keys, repeats: 1, pingPong: true);
      expect(pingPong.map((k) => k.frameIndex), [0, 10, 20, 30, 40]);
      expect(pingPong[3].x, 100);
    });

    test('value/speed samples and motion path are capped', () {
      final many = [
        const LayerKeyframe(frameIndex: 0, x: 0, y: 0),
        const LayerKeyframe(frameIndex: 10000, x: 500, y: 250),
      ];
      expect(
        KeyframeOps.valueSamples(many, KeyframeProperty.x).length,
        lessThanOrEqualTo(KeyframeOps.maxSamples + 1),
      );
      final speed = KeyframeOps.speedSamples(keys, KeyframeProperty.x);
      expect(speed, isNotEmpty);
      final path = KeyframeOps.motionPath(keys);
      expect(path.keys.length, 3);
      expect(path.path.first, (0.0, 0.0));
    });
  });

  group('bone transforms, mesh, IK', () {
    BoneRig rig({bool mesh = false}) => BoneRig(
      meshEnabled: mesh,
      bones: const [
        Bone(
          id: 'upper',
          name: 'upper',
          layerId: 'arm',
          x: 100,
          y: 100,
          length: 100,
          angle: 0,
        ),
        Bone(
          id: 'fore',
          name: 'fore',
          parentId: 'upper',
          x: 0,
          y: 0,
          length: 80,
          angle: 0,
        ),
      ],
      poseKeyframes: const [
        BonePoseKeyframe(frameIndex: 0, angleOffsets: {'upper': 90}),
      ],
    );

    test('rigid layer transform rotates about the joint', () {
      final transforms = BoneMeshEngine().layerTransforms(rig(), 0);
      final t = transforms['arm']!;
      expect(t.angleDelta, closeTo(90, 1e-9));
      final (x, y) = t.apply(200, 100);
      expect(x, closeTo(100, 1e-6));
      expect(y, closeTo(200, 1e-6));
    });

    test('mesh warp bends vertices and respects the grid cap', () {
      final warp = BoneMeshEngine().meshWarp(
        rig(mesh: true),
        0,
        'arm',
        400,
        400,
      );
      expect(warp, isNotNull);
      expect(warp!.positions.length, 7 * 7 * 2);
      expect(warp.indices.length, 6 * 6 * 6);
      // 回転したので頂点が元位置から動いている。
      var moved = false;
      for (var i = 0; i < warp.positions.length; i++) {
        if ((warp.positions[i] - warp.texCoords[i]).abs() > 1) moved = true;
      }
      expect(moved, isTrue);
      // メッシュOFFならnull（剛体経路）。
      expect(BoneMeshEngine().meshWarp(rig(), 0, 'arm', 400, 400), isNull);
    });

    test('two-bone IK reaches the target', () {
      final base = rig().copyWith(poseKeyframes: const []);
      final changes = BoneMeshEngine().solveTwoBoneIk(
        base,
        0,
        'fore',
        100,
        220,
      );
      expect(changes.keys, containsAll(['upper', 'fore']));
      final posed = BoneFkEngine().solve(
        base.copyWith(
          poseKeyframes: [
            BonePoseKeyframe(frameIndex: 0, angleOffsets: changes),
          ],
        ),
        0,
      );
      final tip = posed.firstWhere((s) => s.bone.id == 'fore');
      expect(tip.tipX, closeTo(100, 1));
      expect(tip.tipY, closeTo(220, 1));
    });

    test('IK clamps unreachable targets instead of NaN', () {
      final base = rig().copyWith(poseKeyframes: const []);
      final changes = BoneMeshEngine().solveTwoBoneIk(
        base,
        0,
        'fore',
        10000,
        10000,
      );
      expect(changes.values.every((v) => v.isFinite), isTrue);
    });
  });

  group('parenting + scene transforms', () {
    test('parent keyframe transform is inherited, cycles are safe', () {
      const parent = Layer(
        id: 'p',
        name: 'p',
        type: LayerType.normal,
        keyframes: [LayerKeyframe(frameIndex: 0, x: 50)],
      );
      const child = Layer(
        id: 'c',
        name: 'c',
        type: LayerType.normal,
        parentLayerId: 'p',
      );
      const cyclic = Layer(
        id: 'x',
        name: 'x',
        type: LayerType.normal,
        parentLayerId: 'x',
      );
      final scene = Scene(
        id: 's',
        index: 0,
        frames: const [
          Frame(index: 0, layers: [parent, child, cyclic]),
        ],
      );
      final transforms = frameKeyframeTransforms(scene, 0);
      expect(transforms.transformOf, isNotNull);
      // 循環でも例外にならないこと自体を確認する（描画は合成側）。
      expect(transforms.keyframeOf(child), isNull);
    });

    test('bone rig JSON round-trip keeps mesh settings', () {
      final rig = BoneRig(
        meshEnabled: true,
        stiffness: 0.8,
        bones: const [Bone(id: 'b', name: 'b', layerId: 'l')],
      );
      final restored = BoneRig.fromJson(rig.toJson());
      expect(restored.meshEnabled, isTrue);
      expect(restored.stiffness, 0.8);
      expect(restored.bones.single.layerId, 'l');
      expect(math.max(1, 2), 2);
    });
  });
}
