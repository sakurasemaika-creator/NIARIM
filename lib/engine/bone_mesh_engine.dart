import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/bone_rig.dart';
import 'bone_fk_engine.dart';

/// ボーン1本がパーツレイヤーへ与える剛体変形：静止姿勢の付け根
/// [restRootX]/[restRootY]を中心に[angleDelta]度回し、現在の付け根
/// [rootX]/[rootY]へ運ぶ。点p → root + R(delta)(p - restRoot)。
class BoneLayerTransform {
  final double restRootX;
  final double restRootY;
  final double rootX;
  final double rootY;
  final double angleDelta;

  const BoneLayerTransform({
    required this.restRootX,
    required this.restRootY,
    required this.rootX,
    required this.rootY,
    required this.angleDelta,
  });

  bool get isIdentity =>
      angleDelta == 0 && rootX == restRootX && rootY == restRootY;

  (double, double) apply(double x, double y) {
    final rad = angleDelta * math.pi / 180.0;
    final cos = math.cos(rad), sin = math.sin(rad);
    final dx = x - restRootX, dy = y - restRootY;
    return (rootX + dx * cos - dy * sin, rootY + dx * sin + dy * cos);
  }

  void applyToCanvas(ui.Canvas canvas) {
    canvas.translate(rootX, rootY);
    canvas.rotate(angleDelta * math.pi / 180.0);
    canvas.translate(-restRootX, -restRootY);
  }
}

/// メッシュ変形の結果：粗いグリッド頂点（変形後）と三角形インデックス。
/// 合成側はdrawVertices＋画像シェーダで描く。
class BoneMeshWarp {
  final Float32List positions; // 変形後 xy
  final Float32List texCoords; // 元画像の xy
  final Uint16List indices;
  const BoneMeshWarp(this.positions, this.texCoords, this.indices);
}

/// ボーンの合成接続（剛体・メッシュ・2ボーンIK）。低スペック方針：
/// グリッドは最大8x8分割（81頂点）、ウェイトは静止姿勢で計算して
/// キャッシュし、毎フレームは頂点変換だけを行う。
class BoneMeshEngine {
  static const int maxGrid = 8;

  final BoneFkEngine _fk = BoneFkEngine();
  final Map<String, List<List<double>>> _weightCache = {};

  /// [frame]時点でレイヤーid→剛体変形。割当のあるボーンだけ。
  Map<String, BoneLayerTransform> layerTransforms(BoneRig rig, int frame) {
    if (rig.bones.isEmpty) return const {};
    final rest = _fk.solve(rig.copyWith(poseKeyframes: const []), 0);
    final posed = _fk.solve(rig, frame);
    final restById = {for (final s in rest) s.bone.id: s};
    return {
      for (final s in posed)
        if (s.bone.layerId != null && restById[s.bone.id] != null)
          s.bone.layerId!: BoneLayerTransform(
            restRootX: restById[s.bone.id]!.rootX,
            restRootY: restById[s.bone.id]!.rootY,
            rootX: s.rootX,
            rootY: s.rootY,
            angleDelta: s.worldAngle - restById[s.bone.id]!.worldAngle,
          ),
    };
  }

  /// [layerId]に割り当てられたボーンとその子孫（メッシュを引く骨）。
  List<Bone> influencingBones(BoneRig rig, String layerId) {
    final safe = rig.sanitized();
    final roots = safe.bones.where((b) => b.layerId == layerId).toList();
    if (roots.isEmpty) return const [];
    final children = <String, List<Bone>>{};
    for (final b in safe.bones) {
      if (b.parentId != null) {
        children.putIfAbsent(b.parentId!, () => []).add(b);
      }
    }
    final out = <Bone>[];
    final queue = [...roots];
    while (queue.isNotEmpty && out.length < BoneRig.maxBones) {
      final b = queue.removeAt(0);
      out.add(b);
      queue.addAll(children[b.id] ?? const []);
    }
    return out;
  }

  /// メッシュ変形を解く。影響ボーンが無い・全て無変形ならnull（通常描画）。
  BoneMeshWarp? meshWarp(
    BoneRig rig,
    int frame,
    String layerId,
    double width,
    double height, {
    int grid = 6,
  }) {
    if (!rig.meshEnabled || width <= 0 || height <= 0) return null;
    final bones = influencingBones(rig, layerId);
    if (bones.isEmpty) return null;
    final transforms = _boneTransforms(rig, frame, bones);
    if (transforms.every((t) => t.isIdentity)) return null;
    final g = grid.clamp(1, maxGrid);
    final weights = _weights(rig, bones, width, height, g);
    final verts = (g + 1) * (g + 1);
    final positions = Float32List(verts * 2);
    final tex = Float32List(verts * 2);
    var v = 0;
    for (var row = 0; row <= g; row++) {
      for (var col = 0; col <= g; col++, v++) {
        final x = width * col / g;
        final y = height * row / g;
        tex[v * 2] = x;
        tex[v * 2 + 1] = y;
        var px = 0.0, py = 0.0;
        final w = weights[v];
        for (var i = 0; i < bones.length; i++) {
          if (w[i] == 0) continue;
          final (tx, ty) = transforms[i].apply(x, y);
          px += tx * w[i];
          py += ty * w[i];
        }
        positions[v * 2] = px;
        positions[v * 2 + 1] = py;
      }
    }
    final indices = Uint16List(g * g * 6);
    var n = 0;
    for (var row = 0; row < g; row++) {
      for (var col = 0; col < g; col++) {
        final a = row * (g + 1) + col;
        final b = a + 1;
        final c = a + g + 1;
        final d = c + 1;
        indices[n++] = a;
        indices[n++] = b;
        indices[n++] = c;
        indices[n++] = b;
        indices[n++] = d;
        indices[n++] = c;
      }
    }
    return BoneMeshWarp(positions, tex, indices);
  }

  List<BoneLayerTransform> _boneTransforms(
    BoneRig rig,
    int frame,
    List<Bone> bones,
  ) {
    final rest = _fk.solve(rig.copyWith(poseKeyframes: const []), 0);
    final posed = _fk.solve(rig, frame);
    final restById = {for (final s in rest) s.bone.id: s};
    final posedById = {for (final s in posed) s.bone.id: s};
    return [
      for (final b in bones)
        BoneLayerTransform(
          restRootX: restById[b.id]?.rootX ?? 0,
          restRootY: restById[b.id]?.rootY ?? 0,
          rootX: posedById[b.id]?.rootX ?? 0,
          rootY: posedById[b.id]?.rootY ?? 0,
          angleDelta:
              (posedById[b.id]?.worldAngle ?? 0) -
              (restById[b.id]?.worldAngle ?? 0),
        ),
    ];
  }

  /// 静止姿勢のボーン線分までの距離による逆二乗ウェイト。硬さが
  /// 大きいほど指数を上げ、近いボーンへ寄せる（スターチ相当）。
  List<List<double>> _weights(
    BoneRig rig,
    List<Bone> bones,
    double width,
    double height,
    int grid,
  ) {
    final key =
        '${bones.map((b) => '${b.id}:${b.x},${b.y},${b.length},${b.angle},${b.parentId}').join('|')}'
        '#$width,$height,$grid,${rig.stiffness}';
    final cached = _weightCache[key];
    if (cached != null) return cached;
    final rest = _fk.solve(rig.copyWith(poseKeyframes: const []), 0);
    final restById = {for (final s in rest) s.bone.id: s};
    final exponent = 1.0 + rig.stiffness.clamp(0.0, 1.0) * 3.0;
    final out = <List<double>>[];
    for (var row = 0; row <= grid; row++) {
      for (var col = 0; col <= grid; col++) {
        final x = width * col / grid;
        final y = height * row / grid;
        final raw = <double>[];
        var sum = 0.0;
        for (final b in bones) {
          final s = restById[b.id];
          final d = s == null
              ? 1e9
              : _distanceToSegment(x, y, s.rootX, s.rootY, s.tipX, s.tipY);
          final w = 1.0 / math.pow(d * d + 100.0, exponent / 2);
          raw.add(w.toDouble());
          sum += w;
        }
        out.add([for (final w in raw) sum == 0 ? 0 : w / sum]);
      }
    }
    if (_weightCache.length >= 4) {
      _weightCache.remove(_weightCache.keys.first);
    }
    _weightCache[key] = out;
    return out;
  }

  static double _distanceToSegment(
    double px,
    double py,
    double ax,
    double ay,
    double bx,
    double by,
  ) {
    final dx = bx - ax, dy = by - ay;
    final len2 = dx * dx + dy * dy;
    final t = len2 == 0
        ? 0.0
        : (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0);
    final cx = ax + dx * t, cy = ay + dy * t;
    return math.sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy));
  }

  /// 2ボーンIK：[endBoneId]とその親の2本で、先端を[targetX],[targetY]
  /// へ届かせる角度オフセット（ボーンid→度）を返す。届かない距離は
  /// 伸ばし切った位置へ寄せる。[bendSign]は肘の曲がる向き。
  /// 親が無い・長さ0なら空を返す。
  Map<String, double> solveTwoBoneIk(
    BoneRig rig,
    int frame,
    String endBoneId,
    double targetX,
    double targetY, {
    double bendSign = 1,
  }) {
    final safe = rig.sanitized();
    final byId = {for (final b in safe.bones) b.id: b};
    final end = byId[endBoneId];
    final parent = end?.parentId == null ? null : byId[end!.parentId];
    if (end == null || parent == null) return const {};
    final l1 = parent.length, l2 = end.length;
    if (l1 <= 0 || l2 <= 0) return const {};
    // 親の付け根は現在の姿勢のまま（祖先の回転は変えない）。
    final posed = _fk.solve(safe, frame);
    final posedById = {for (final s in posed) s.bone.id: s};
    final root = posedById[parent.id];
    if (root == null) return const {};
    // 祖先だけの世界角度 = 親の世界角度 - 親自身の角度。
    final currentOffsets = _offsetsOf(safe, frame);
    final parentOwn = parent.angle + (currentOffsets[parent.id] ?? 0);
    final ancestorAngle = root.worldAngle - parentOwn;

    var dx = targetX - root.rootX;
    var dy = targetY - root.rootY;
    var dist = math.sqrt(dx * dx + dy * dy);
    final maxReach = (l1 + l2) * 0.999;
    final minReach = (l1 - l2).abs() * 1.001 + 0.001;
    if (dist > maxReach || dist < minReach) {
      final clamped = dist.clamp(minReach, maxReach);
      if (dist == 0) {
        dx = clamped;
        dy = 0;
      } else {
        dx *= clamped / dist;
        dy *= clamped / dist;
      }
      dist = clamped;
    }
    final cosElbow = ((dist * dist - l1 * l1 - l2 * l2) / (2 * l1 * l2)).clamp(
      -1.0,
      1.0,
    );
    final elbow = math.acos(cosElbow) * (bendSign < 0 ? -1 : 1);
    final targetAngle = math.atan2(dy, dx);
    final shoulder =
        targetAngle -
        math.atan2(l2 * math.sin(elbow), l1 + l2 * math.cos(elbow));
    double deg(double rad) => rad * 180 / math.pi;
    // 親のオフセット = 目標の世界角度 - 祖先角度 - 基準角度。
    // 子の付け根位置のずれ（end.x/y）は通常0（親の先端に付く）前提で、
    // ずれがある場合は近似としてそのまま使う。
    return {
      parent.id: deg(shoulder) - ancestorAngle - parent.angle,
      end.id: deg(elbow) - end.angle,
    };
  }

  Map<String, double> _offsetsOf(BoneRig rig, int frame) {
    // FKエンジンと同じ補間結果を、姿勢キーの線形補間で再現する。
    final keys = [...rig.poseKeyframes]
      ..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
    if (keys.isEmpty) return const {};
    if (frame <= keys.first.frameIndex) return keys.first.angleOffsets;
    if (frame >= keys.last.frameIndex) return keys.last.angleOffsets;
    for (var i = 0; i < keys.length - 1; i++) {
      final a = keys[i], b = keys[i + 1];
      if (frame >= a.frameIndex && frame <= b.frameIndex) {
        final span = b.frameIndex - a.frameIndex;
        final t = span == 0 ? 0.0 : (frame - a.frameIndex) / span;
        final ids = {...a.angleOffsets.keys, ...b.angleOffsets.keys};
        return {
          for (final id in ids)
            id:
                (a.angleOffsets[id] ?? 0) +
                ((b.angleOffsets[id] ?? 0) - (a.angleOffsets[id] ?? 0)) * t,
        };
      }
    }
    return keys.last.angleOffsets;
  }
}
