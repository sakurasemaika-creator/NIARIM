/// キーフレーム間の補間カーブ（Task#137：イージング）。このキーフレーム
/// から「次のキーフレームへ」つながる区間の変化の付き方を指定する
/// （After Effects等の「アウトゴーイングのイージング」と同じ考え方。
/// 一覧の末尾のキーフレームに設定しても、次のキーフレームが無いため
/// 効果は無い）。既定は[linear]（従来どおりの等速）で、既存の保存データ
/// との後方互換を保つ。
enum LayerKeyframeEasing {
  /// 等速（従来の挙動）。
  linear,

  /// ゆっくり始まり、加速しながら終わる。
  easeIn,

  /// 素早く始まり、減速しながら終わる。
  easeOut,

  /// ゆっくり始まり、ゆっくり終わる（中間だけ速い）。
  easeInOut,

  /// 終端でバウンドしてから収まる（弾むような動き）。
  bounceOut,

  /// 次のキーまで値を保持し、次で瞬時に切り替える（AE/CapCutのHold）。
  hold,

  /// 終端を少し行き過ぎてから戻る。
  easeOutBack,

  /// 始点で少し逆へ引いてから進む。
  easeInBack,
}

/// キーフレームが動かすプロパティ（プロパティ別キー分離）。
/// 1つのキーが一部のプロパティだけを持つことができ、補間は
/// プロパティごとに、そのプロパティを持つキー同士だけで行う。
/// 例：位置はF1とF30、不透明度だけF10とF20にキーを打てる。
enum LayerKeyframeProperty {
  x,
  y,
  scale,
  scaleX,
  scaleY,
  rotation,
  rotationX,
  rotationY,
  opacity,
  anchorX,
  anchorY,
  skewX,
  skewY,
}

/// 編集画面でまとめて切り替えるプロパティの組。
const Map<String, Set<LayerKeyframeProperty>> layerKeyframePropertyGroups = {
  'position': {LayerKeyframeProperty.x, LayerKeyframeProperty.y},
  'scale': {
    LayerKeyframeProperty.scale,
    LayerKeyframeProperty.scaleX,
    LayerKeyframeProperty.scaleY,
  },
  'rotation': {
    LayerKeyframeProperty.rotation,
    LayerKeyframeProperty.rotationX,
    LayerKeyframeProperty.rotationY,
  },
  'opacity': {LayerKeyframeProperty.opacity},
  'anchor': {LayerKeyframeProperty.anchorX, LayerKeyframeProperty.anchorY},
  'skew': {LayerKeyframeProperty.skewX, LayerKeyframeProperty.skewY},
};

/// レイヤー単位の位置・拡大縮小・回転キーフレーム。カメラキーフレーム
/// （画面全体に対する変換）と同じ考え方で、こちらは個々のレイヤーの
/// 表示位置だけを動かす。レイヤーのピクセル内容自体は変更しない。
class LayerKeyframe {
  final int frameIndex;
  final double x;
  final double y;
  final double scale;
  final double rotation; // 度数法（Z軸回転＝画面内の回転）

  /// X軸回転・Y軸回転（度）。奥行きのある回転で、上下・左右が奥へ倒れる。
  final double rotationX;
  final double rotationY;

  /// 不透明度倍率 0..1（レイヤー自身の不透明度に掛ける）。既定1。
  final double opacity;

  /// 縦横別スケール。nullなら[scale]を使う（後方互換）。
  final double? scaleX;
  final double? scaleY;

  /// 回転・拡縮の中心（アンカーポイント）。キャンバスに対する0..1。
  final double anchorX;
  final double anchorY;

  /// スキュー（度）。
  final double skewX;
  final double skewY;
  final LayerKeyframeEasing easing;

  /// グラフエディタで編集した三次ベジェの制御点（AEの値グラフ相当）。
  /// 4つすべて揃ったときだけ[easing]の代わりに使う。xは区間内の
  /// 時間（0..1）、yは進み具合（範囲外も可＝行き過ぎ・引く動き）。
  final double? curveX1;
  final double? curveY1;
  final double? curveX2;
  final double? curveY2;

  /// このキーが動かすプロパティ。nullは全プロパティ（従来のキー・
  /// 旧保存データ）。空集合は「何も動かさないキー」として扱わず、
  /// 保存・読み込みでnull（全て）へ寄せる。
  final Set<LayerKeyframeProperty>? properties;

  bool hasProperty(LayerKeyframeProperty property) =>
      properties == null || properties!.contains(property);

  /// [other]と共通のプロパティを持つか（同じフレームで共存できるか）。
  bool overlapsProperties(LayerKeyframe other) {
    if (properties == null || other.properties == null) return true;
    return properties!.intersection(other.properties!).isNotEmpty;
  }

  double propertyValue(LayerKeyframeProperty property) => switch (property) {
    LayerKeyframeProperty.x => x,
    LayerKeyframeProperty.y => y,
    LayerKeyframeProperty.scale => scale,
    LayerKeyframeProperty.scaleX => effectiveScaleX,
    LayerKeyframeProperty.scaleY => effectiveScaleY,
    LayerKeyframeProperty.rotation => rotation,
    LayerKeyframeProperty.rotationX => rotationX,
    LayerKeyframeProperty.rotationY => rotationY,
    LayerKeyframeProperty.opacity => opacity,
    LayerKeyframeProperty.anchorX => anchorX,
    LayerKeyframeProperty.anchorY => anchorY,
    LayerKeyframeProperty.skewX => skewX,
    LayerKeyframeProperty.skewY => skewY,
  };

  bool get hasCurve =>
      curveX1 != null && curveY1 != null && curveX2 != null && curveY2 != null;

  double get effectiveScaleX => scaleX ?? scale;
  double get effectiveScaleY => scaleY ?? scale;

  /// The key's time before it was rounded to [frameIndex], kept when a
  /// clip's speed moves the key between frames. The next change of speed
  /// starts from it, so speeds changed back and forth bring the key back to
  /// its frame instead of letting it drift a frame at a time. Null when the
  /// key lies exactly on its frame.
  final double? exactFrame;

  const LayerKeyframe({
    required this.frameIndex,
    this.x = 0,
    this.y = 0,
    this.scale = 1.0,
    this.rotation = 0,
    this.rotationX = 0,
    this.rotationY = 0,
    this.opacity = 1.0,
    this.scaleX,
    this.scaleY,
    this.anchorX = 0.5,
    this.anchorY = 0.5,
    this.skewX = 0,
    this.skewY = 0,
    this.easing = LayerKeyframeEasing.linear,
    this.curveX1,
    this.curveY1,
    this.curveX2,
    this.curveY2,
    this.exactFrame,
    this.properties,
  });

  /// The key's time: [exactFrame] while it still rounds to [frameIndex]
  /// (a key moved without it falls back to its frame).
  double get exactTime {
    final exact = exactFrame;
    return exact != null && exact.isFinite && exact.round() == frameIndex
        ? exact
        : frameIndex.toDouble();
  }

  LayerKeyframe copyWith({
    int? frameIndex,
    double? x,
    double? y,
    double? scale,
    double? rotation,
    double? rotationX,
    double? rotationY,
    double? opacity,
    Object? scaleX = _keepExact,
    Object? scaleY = _keepExact,
    double? anchorX,
    double? anchorY,
    double? skewX,
    double? skewY,
    LayerKeyframeEasing? easing,
    Object? curveX1 = _keepExact,
    Object? curveY1 = _keepExact,
    Object? curveX2 = _keepExact,
    Object? curveY2 = _keepExact,
    Object? exactFrame = _keepExact,
    Object? properties = _keepExact,
  }) {
    final next = frameIndex ?? this.frameIndex;
    final exact = this.exactFrame;
    return LayerKeyframe(
      // A key moved by whole frames keeps its fraction with it.
      exactFrame: exactFrame != _keepExact
          ? exactFrame as double?
          : exact == null
          ? null
          : exact + (next - this.frameIndex),
      frameIndex: next,
      x: x ?? this.x,
      y: y ?? this.y,
      scale: scale ?? this.scale,
      rotation: rotation ?? this.rotation,
      rotationX: rotationX ?? this.rotationX,
      rotationY: rotationY ?? this.rotationY,
      opacity: opacity ?? this.opacity,
      scaleX: scaleX != _keepExact ? scaleX as double? : this.scaleX,
      scaleY: scaleY != _keepExact ? scaleY as double? : this.scaleY,
      anchorX: anchorX ?? this.anchorX,
      anchorY: anchorY ?? this.anchorY,
      skewX: skewX ?? this.skewX,
      skewY: skewY ?? this.skewY,
      easing: easing ?? this.easing,
      curveX1: curveX1 != _keepExact ? curveX1 as double? : this.curveX1,
      curveY1: curveY1 != _keepExact ? curveY1 as double? : this.curveY1,
      curveX2: curveX2 != _keepExact ? curveX2 as double? : this.curveX2,
      curveY2: curveY2 != _keepExact ? curveY2 as double? : this.curveY2,
      properties: properties != _keepExact
          ? properties as Set<LayerKeyframeProperty>?
          : this.properties,
    );
  }

  /// [a]から[b]へ、既に補間カーブ適用済みの[t]（0〜1）で線形補間する。
  /// イージング自体の適用はLayerKeyframeEngine側（[t]を歪める側）が担い、
  /// ここは純粋な線形補間のみを行う。
  static LayerKeyframe lerp(LayerKeyframe a, LayerKeyframe b, double t) {
    return LayerKeyframe(
      frameIndex: (a.frameIndex + (b.frameIndex - a.frameIndex) * t).round(),
      x: a.x + (b.x - a.x) * t,
      y: a.y + (b.y - a.y) * t,
      scale: a.scale + (b.scale - a.scale) * t,
      rotation: a.rotation + (b.rotation - a.rotation) * t,
      rotationX: a.rotationX + (b.rotationX - a.rotationX) * t,
      rotationY: a.rotationY + (b.rotationY - a.rotationY) * t,
      opacity: (a.opacity + (b.opacity - a.opacity) * t).clamp(0.0, 1.0),
      scaleX: a.effectiveScaleX + (b.effectiveScaleX - a.effectiveScaleX) * t,
      scaleY: a.effectiveScaleY + (b.effectiveScaleY - a.effectiveScaleY) * t,
      anchorX: a.anchorX + (b.anchorX - a.anchorX) * t,
      anchorY: a.anchorY + (b.anchorY - a.anchorY) * t,
      skewX: a.skewX + (b.skewX - a.skewX) * t,
      skewY: a.skewY + (b.skewY - a.skewY) * t,
    );
  }

  Map<String, dynamic> toJson() => {
    'frameIndex': frameIndex,
    'x': x,
    'y': y,
    'scale': scale,
    'rotation': rotation,
    if (rotationX != 0) 'rotationX': rotationX,
    if (rotationY != 0) 'rotationY': rotationY,
    if (opacity != 1.0) 'opacity': opacity,
    if (scaleX != null) 'scaleX': scaleX,
    if (scaleY != null) 'scaleY': scaleY,
    if (anchorX != 0.5) 'anchorX': anchorX,
    if (anchorY != 0.5) 'anchorY': anchorY,
    if (skewX != 0) 'skewX': skewX,
    if (skewY != 0) 'skewY': skewY,
    'easing': easing.name,
    if (hasCurve) 'curve': [curveX1, curveY1, curveX2, curveY2],
    if (exactFrame case final exact? when exact.isFinite && exact != frameIndex)
      'exactFrame': exact,
    if (properties != null && properties!.isNotEmpty)
      'properties': [
        for (final p in LayerKeyframeProperty.values)
          if (properties!.contains(p)) p.name,
      ],
  };

  factory LayerKeyframe.fromJson(Map<String, dynamic> j) => LayerKeyframe(
    frameIndex: j['frameIndex'] as int,
    // 無限大（1e999）は保存し直せなくなるので既定値へ、巨大な有限値も
    // アプリが書く範囲へ寄せる。
    x: _finite(j['x'], 0),
    y: _finite(j['y'], 0),
    scale: _finite(j['scale'], 1.0, max: 1000),
    rotation: _finite(j['rotation'], 0),
    rotationX: _finite(j['rotationX'], 0),
    rotationY: _finite(j['rotationY'], 0),
    opacity: _finite(j['opacity'], 1.0).clamp(0.0, 1.0).toDouble(),
    scaleX: j['scaleX'] == null ? null : _finite(j['scaleX'], 1.0, max: 1000),
    scaleY: j['scaleY'] == null ? null : _finite(j['scaleY'], 1.0, max: 1000),
    anchorX: _finite(j['anchorX'], 0.5).clamp(-2.0, 3.0).toDouble(),
    anchorY: _finite(j['anchorY'], 0.5).clamp(-2.0, 3.0).toDouble(),
    skewX: _finite(j['skewX'], 0).clamp(-89.0, 89.0).toDouble(),
    skewY: _finite(j['skewY'], 0).clamp(-89.0, 89.0).toDouble(),
    // 未設定（古い保存データ）はlinear扱いにし、従来の挙動を保つ。
    easing: LayerKeyframeEasing.values.firstWhere(
      (e) => e.name == j['easing'],
      orElse: () => LayerKeyframeEasing.linear,
    ),
    curveX1: _curvePart(j['curve'], 0),
    curveY1: _curvePart(j['curve'], 1),
    curveX2: _curvePart(j['curve'], 2),
    curveY2: _curvePart(j['curve'], 3),
    exactFrame: switch (j['exactFrame']) {
      final num exact when exact.isFinite => exact.toDouble(),
      _ => null,
    },
    properties: _propertiesFromJson(j['properties']),
  );
}

const Object _keepExact = Object();

Set<LayerKeyframeProperty>? _propertiesFromJson(Object? value) {
  if (value is! List) return null;
  final out = <LayerKeyframeProperty>{
    for (final name in value)
      for (final p in LayerKeyframeProperty.values)
        if (p.name == name) p,
  };
  // 全プロパティ・空・未知だけの場合は従来キー（全て）として扱う。
  if (out.isEmpty || out.length == LayerKeyframeProperty.values.length) {
    return null;
  }
  return out;
}

/// A saved keyframe number, finite and in the range the app writes.
double _finite(Object? value, double fallback, {double max = 1000000}) {
  if (value is! num || !value.isFinite) return fallback;
  return value.toDouble().clamp(-max, max).toDouble();
}

double? _curvePart(Object? curve, int index) {
  if (curve is! List || curve.length != 4) return null;
  final v = curve[index];
  if (v is! num || !v.isFinite) return null;
  // xは時間なので0..1、yは行き過ぎを許して-2..3まで。
  return index.isEven
      ? v.toDouble().clamp(0.0, 1.0).toDouble()
      : v.toDouble().clamp(-2.0, 3.0).toDouble();
}
