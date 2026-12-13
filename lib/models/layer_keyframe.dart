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
}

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
  final LayerKeyframeEasing easing;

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
    this.easing = LayerKeyframeEasing.linear,
    this.exactFrame,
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
    LayerKeyframeEasing? easing,
    Object? exactFrame = _keepExact,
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
      easing: easing ?? this.easing,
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
    'easing': easing.name,
    if (exactFrame case final exact? when exact.isFinite && exact != frameIndex)
      'exactFrame': exact,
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
    // 未設定（古い保存データ）はlinear扱いにし、従来の挙動を保つ。
    easing: LayerKeyframeEasing.values.firstWhere(
      (e) => e.name == j['easing'],
      orElse: () => LayerKeyframeEasing.linear,
    ),
    exactFrame: switch (j['exactFrame']) {
      final num exact when exact.isFinite => exact.toDouble(),
      _ => null,
    },
  );
}

const Object _keepExact = Object();

/// A saved keyframe number, finite and in the range the app writes.
double _finite(Object? value, double fallback, {double max = 1000000}) {
  if (value is! num || !value.isFinite) return fallback;
  return value.toDouble().clamp(-max, max).toDouble();
}
