import 'dart:math' as math;

import '../models/bone_rig.dart';
import '../models/layer_keyframe.dart';
import 'layer_keyframe_engine.dart';

/// 解いたボーン1本の世界座標（付け根・先端・世界角度）。
class SolvedBone {
  final Bone bone;
  final double rootX;
  final double rootY;
  final double tipX;
  final double tipY;

  /// 世界角度（度）。対象レイヤーは付け根を中心にこの角度だけ回す。
  final double worldAngle;

  const SolvedBone({
    required this.bone,
    required this.rootX,
    required this.rootY,
    required this.tipX,
    required this.tipY,
    required this.worldAngle,
  });
}

/// 2DボーンのFK（親から順に回転を積む）を解く軽量エンジン。
/// ボーン数上限（[BoneRig.maxBones]）の範囲なら毎フレーム解いても
/// 数百回の三角関数で済み、低スペック端末でも落ちない。IKと
/// メッシュ変形は次段階でこの上に載せる。
class BoneFkEngine {
  /// [frame]時点の姿勢を補間し、全ボーンの世界座標を返す。
  /// 姿勢キーが無いボーンは基準角度のまま。
  List<SolvedBone> solve(
    BoneRig rig,
    int frame, {
    LayerKeyframeEasing easing = LayerKeyframeEasing.linear,
  }) {
    final safe = rig.sanitized();
    final offsets = _offsetsAt(safe.poseKeyframes, frame, easing);
    final byId = {for (final b in safe.bones) b.id: b};
    final solved = <String, SolvedBone>{};

    SolvedBone solveOne(Bone b) {
      final cached = solved[b.id];
      if (cached != null) return cached;
      final own = b.angle + (offsets[b.id] ?? 0);
      double rootX, rootY, world;
      final parent = b.parentId == null ? null : byId[b.parentId];
      if (parent == null) {
        rootX = b.x;
        rootY = b.y;
        world = own;
      } else {
        final p = solveOne(parent);
        // 子の付け根は親の先端を基準に、親の回転を反映して置く。
        final rad = p.worldAngle * math.pi / 180.0;
        final cos = math.cos(rad), sin = math.sin(rad);
        rootX = p.tipX + b.x * cos - b.y * sin;
        rootY = p.tipY + b.x * sin + b.y * cos;
        world = p.worldAngle + own;
      }
      final rad = world * math.pi / 180.0;
      final result = SolvedBone(
        bone: b,
        rootX: rootX,
        rootY: rootY,
        tipX: rootX + b.length * math.cos(rad),
        tipY: rootY + b.length * math.sin(rad),
        worldAngle: world,
      );
      solved[b.id] = result;
      return result;
    }

    return [for (final b in safe.bones) solveOne(b)];
  }

  Map<String, double> _offsetsAt(
    List<BonePoseKeyframe> keys,
    int frame,
    LayerKeyframeEasing easing,
  ) {
    if (keys.isEmpty) return const {};
    final sorted = [...keys]
      ..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
    if (frame <= sorted.first.frameIndex) return sorted.first.angleOffsets;
    if (frame >= sorted.last.frameIndex) return sorted.last.angleOffsets;
    for (var i = 0; i < sorted.length - 1; i++) {
      final a = sorted[i], b = sorted[i + 1];
      if (frame >= a.frameIndex && frame <= b.frameIndex) {
        final span = b.frameIndex - a.frameIndex;
        final t = span == 0
            ? 0.0
            : LayerKeyframeEngine.ease(easing, (frame - a.frameIndex) / span);
        final ids = {...a.angleOffsets.keys, ...b.angleOffsets.keys};
        return {
          for (final id in ids)
            id:
                (a.angleOffsets[id] ?? 0) +
                ((b.angleOffsets[id] ?? 0) - (a.angleOffsets[id] ?? 0)) * t,
        };
      }
    }
    return sorted.last.angleOffsets;
  }
}
