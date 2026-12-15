/// 2Dボーン（リグ）の保存形式。パーツレイヤーを親子でつなぎ、関節の
/// 回転をキーフレームで動かすための土台。メッシュ変形（スキニング）は
/// 次段階で、この形式の上に載せる。低スペックでも落ちないよう、ボーン数と
/// 階層の深さに上限を持ち、壊れたデータ（循環・欠けた親）は読み込み時に
/// 安全側へ寄せる。
class Bone {
  final String id;
  final String name;

  /// 親ボーンのid。nullならルート。
  final String? parentId;

  /// 動かす対象レイヤー（パーツ）のid。nullなら制御専用（ヌル相当）。
  final String? layerId;

  /// 親の関節から見た付け根位置（キャンバス座標、ルートは絶対座標）。
  final double x;
  final double y;

  /// ボーンの長さ（px）と基準角度（度、0=右向き）。
  final double length;
  final double angle;

  const Bone({
    required this.id,
    required this.name,
    this.parentId,
    this.layerId,
    this.x = 0,
    this.y = 0,
    this.length = 100,
    this.angle = 0,
  });

  Bone copyWith({
    String? name,
    Object? parentId = _keep,
    Object? layerId = _keep,
    double? x,
    double? y,
    double? length,
    double? angle,
  }) => Bone(
    id: id,
    name: name ?? this.name,
    parentId: parentId != _keep ? parentId as String? : this.parentId,
    layerId: layerId != _keep ? layerId as String? : this.layerId,
    x: x ?? this.x,
    y: y ?? this.y,
    length: length ?? this.length,
    angle: angle ?? this.angle,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (parentId != null) 'parentId': parentId,
    if (layerId != null) 'layerId': layerId,
    'x': x,
    'y': y,
    'length': length,
    'angle': angle,
  };

  factory Bone.fromJson(Map<String, dynamic> j) => Bone(
    id: j['id'] as String,
    name: (j['name'] as String?) ?? '',
    parentId: j['parentId'] as String?,
    layerId: j['layerId'] as String?,
    x: _finite(j['x'], 0),
    y: _finite(j['y'], 0),
    length: _finite(j['length'], 100).clamp(0.0, 100000.0).toDouble(),
    angle: _finite(j['angle'], 0),
  );
}

const Object _keep = Object();

double _finite(Object? v, double fallback) => v is num && v.isFinite
    ? v.toDouble().clamp(-1000000.0, 1000000.0)
    : fallback;

/// 1フレーム分のボーン姿勢（ボーンid→基準角度からの回転差・度）。
class BonePoseKeyframe {
  final int frameIndex;
  final Map<String, double> angleOffsets;

  const BonePoseKeyframe({
    required this.frameIndex,
    this.angleOffsets = const {},
  });

  BonePoseKeyframe copyWith({
    int? frameIndex,
    Map<String, double>? angleOffsets,
  }) => BonePoseKeyframe(
    frameIndex: frameIndex ?? this.frameIndex,
    angleOffsets: angleOffsets ?? this.angleOffsets,
  );

  Map<String, dynamic> toJson() => {
    'frameIndex': frameIndex,
    'angleOffsets': angleOffsets,
  };

  factory BonePoseKeyframe.fromJson(Map<String, dynamic> j) => BonePoseKeyframe(
    frameIndex: j['frameIndex'] as int,
    angleOffsets: {
      for (final e
          in ((j['angleOffsets'] as Map<String, dynamic>?) ?? const {}).entries)
        e.key: _finite(e.value, 0),
    },
  );
}

/// ボーン一式＋姿勢キーフレーム。
class BoneRig {
  /// 低スペック端末でも毎フレーム解ける上限。
  static const int maxBones = 64;
  static const int maxDepth = 16;

  final List<Bone> bones;
  final List<BonePoseKeyframe> poseKeyframes;

  /// メッシュ変形（スキニング）を使うか。OFFならパーツレイヤーを
  /// 関節中心に剛体回転させる（軽い）。
  final bool meshEnabled;

  /// メッシュの硬さ 0..1（AEパペットのスターチ相当）。大きいほど
  /// 近いボーンだけに強く引かれ、形が崩れにくい。
  final double stiffness;

  const BoneRig({
    this.bones = const [],
    this.poseKeyframes = const [],
    this.meshEnabled = false,
    this.stiffness = 0.5,
  });

  BoneRig copyWith({
    List<Bone>? bones,
    List<BonePoseKeyframe>? poseKeyframes,
    bool? meshEnabled,
    double? stiffness,
  }) => BoneRig(
    bones: bones ?? this.bones,
    poseKeyframes: poseKeyframes ?? this.poseKeyframes,
    meshEnabled: meshEnabled ?? this.meshEnabled,
    stiffness: (stiffness ?? this.stiffness).clamp(0.0, 1.0).toDouble(),
  );

  /// 循環・欠けた親・上限超過を安全側へ寄せた複製を返す。
  BoneRig sanitized() {
    final kept = <Bone>[];
    final ids = <String>{};
    for (final b in bones) {
      if (kept.length >= maxBones) break;
      if (!ids.add(b.id)) continue;
      kept.add(b);
    }
    final byId = {for (final b in kept) b.id: b};
    bool chainOk(Bone b) {
      var depth = 0;
      var cur = b;
      final seen = <String>{b.id};
      while (cur.parentId != null) {
        if (++depth > maxDepth) return false;
        final parent = byId[cur.parentId];
        if (parent == null || !seen.add(parent.id)) return false;
        cur = parent;
      }
      return true;
    }

    return BoneRig(
      meshEnabled: meshEnabled,
      stiffness: stiffness.clamp(0.0, 1.0).toDouble(),
      bones: [
        for (final b in kept)
          if (b.parentId == null || chainOk(b))
            b
          else
            b.copyWith(parentId: null),
      ],
      poseKeyframes: poseKeyframes,
    );
  }

  Map<String, dynamic> toJson() => {
    'bones': bones.map((b) => b.toJson()).toList(),
    'poseKeyframes': poseKeyframes.map((k) => k.toJson()).toList(),
    if (meshEnabled) 'meshEnabled': true,
    if (stiffness != 0.5) 'stiffness': stiffness,
  };

  factory BoneRig.fromJson(Map<String, dynamic> j) => BoneRig(
    bones: ((j['bones'] as List<dynamic>?) ?? const [])
        .map((e) => Bone.fromJson(e as Map<String, dynamic>))
        .toList(),
    poseKeyframes: ((j['poseKeyframes'] as List<dynamic>?) ?? const [])
        .map((e) => BonePoseKeyframe.fromJson(e as Map<String, dynamic>))
        .toList(),
    meshEnabled: j['meshEnabled'] == true,
    stiffness: _finite(j['stiffness'], 0.5).clamp(0.0, 1.0).toDouble(),
  ).sanitized();
}
