import 'dart:ui' as ui;

import '../models/bone_rig.dart';
import '../models/layer.dart';
import '../models/layer_group.dart';
import '../models/layer_keyframe.dart';
import '../models/scene.dart';
import 'bone_mesh_engine.dart';
import 'layer_keyframe_engine.dart';

/// 1フレーム分の合成に渡すキーフレーム解決一式：レイヤー自身・
/// グループ・親レイヤー継承＋ボーン剛体変形（[transformOf]）・
/// ボーンメッシュ変形（[meshOf]）。合成する側はこれをそのまま渡す。
final _engine = LayerKeyframeEngine();
final _boneEngine = BoneMeshEngine();

typedef FrameKeyframeTransforms = ({
  LayerKeyframe? Function(Layer layer) keyframeOf,
  LayerKeyframe? Function(Layer layer) groupKeyframeOf,
  void Function(ui.Canvas canvas, Layer layer, double width, double height)?
  transformOf,
  BoneMeshWarp? Function(Layer layer, double width, double height)? meshOf,
});

/// [scene]の[frameIndex]時点の解決一式を作る。親レイヤーの探索は
/// シーン内の全フレームのレイヤーから引く（共通レイヤーは他フレームに
/// 実体があるため）。循環・深さ上限16で安全側へ寄せる。
FrameKeyframeTransforms frameKeyframeTransforms(
  Scene scene,
  int frameIndex, {
  List<Layer>? layers,
}) {
  final byId = <String, Layer>{};
  for (final frame in scene.frames) {
    for (final layer in frame.layers) {
      byId.putIfAbsent(layer.id, () => layer);
    }
  }
  if (layers != null) {
    for (final layer in layers) {
      byId[layer.id] = layer;
    }
  }
  return keyframeTransformsFor(
    groups: scene.groups,
    rig: scene.boneRig,
    frameIndex: frameIndex,
    layersById: byId,
  );
}

/// シーン全体を持たない呼び出し側（書き出しレンダラ等）用。
FrameKeyframeTransforms keyframeTransformsFor({
  required List<LayerGroup> groups,
  required BoneRig rig,
  required int frameIndex,
  required Map<String, Layer> layersById,
}) {
  final byId = layersById;
  final boneTransforms = rig.bones.isEmpty || rig.meshEnabled
      ? const <String, BoneLayerTransform>{}
      : _boneEngine.layerTransforms(rig, frameIndex);
  final hasExtra =
      boneTransforms.isNotEmpty ||
      byId.values.any((l) => l.parentLayerId != null);
  return (
    keyframeOf: (layer) => layer.keyframes.isEmpty
        ? null
        : _engine.valueAt(layer.keyframes, frameIndex),
    groupKeyframeOf: (layer) => groupKeyframeAt(groups, layer, frameIndex),
    transformOf: !hasExtra
        ? null
        : (canvas, layer, width, height) {
            final ancestors = <Layer>[];
            final seen = <String>{layer.id};
            var parentId = layer.parentLayerId;
            while (parentId != null &&
                ancestors.length < 16 &&
                seen.add(parentId)) {
              final parent = byId[parentId];
              if (parent == null) break;
              ancestors.add(parent);
              parentId = parent.parentLayerId;
            }
            for (final ancestor in ancestors.reversed) {
              if (ancestor.keyframes.isEmpty) continue;
              final kf = _engine.valueAt(ancestor.keyframes, frameIndex);
              if (!_engine.isIdentity(kf)) {
                _engine.apply(canvas, kf, width, height);
              }
            }
            final bone = boneTransforms[layer.id];
            if (bone != null && !bone.isIdentity) bone.applyToCanvas(canvas);
          },
    meshOf: !rig.meshEnabled || rig.bones.isEmpty
        ? null
        : (layer, width, height) =>
              _boneEngine.meshWarp(rig, frameIndex, layer.id, width, height),
  );
}

/// グループだけ・レイヤーだけの解決（シーンが無い呼び出し側用）。
LayerKeyframe? groupKeyframeAt(
  List<LayerGroup> groups,
  Layer layer,
  int frameIndex,
) {
  for (final g in groups) {
    if (!g.memberLayerIds.contains(layer.id)) continue;
    return g.keyframes.isEmpty
        ? null
        : _engine.valueAt(g.keyframes, frameIndex);
  }
  return null;
}
