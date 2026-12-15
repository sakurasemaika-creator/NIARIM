import '../models/layer_keyframe.dart';
import 'layer_keyframe_engine.dart';

/// グラフエディタで扱うプロパティ（プロパティ別トラック）。
/// モデル側の[LayerKeyframeProperty]の別名（回転X/Y・スキュー含む全て）。
typedef KeyframeProperty = LayerKeyframeProperty;

double keyframePropertyValue(LayerKeyframe kf, KeyframeProperty property) =>
    switch (property) {
      KeyframeProperty.x => kf.x,
      KeyframeProperty.y => kf.y,
      KeyframeProperty.scale => kf.scale,
      KeyframeProperty.scaleX => kf.effectiveScaleX,
      KeyframeProperty.scaleY => kf.effectiveScaleY,
      KeyframeProperty.rotation => kf.rotation,
      KeyframeProperty.rotationX => kf.rotationX,
      KeyframeProperty.rotationY => kf.rotationY,
      KeyframeProperty.opacity => kf.opacity,
      KeyframeProperty.anchorX => kf.anchorX,
      KeyframeProperty.anchorY => kf.anchorY,
      KeyframeProperty.skewX => kf.skewX,
      KeyframeProperty.skewY => kf.skewY,
    };

LayerKeyframe keyframeWithProperty(
  LayerKeyframe kf,
  KeyframeProperty property,
  double value,
) {
  // グラフでそのプロパティを動かしたら、そのキーもそのプロパティを
  // 持つようにする（分離キーで値を変えても効かない、を防ぐ）。
  final base = kf.properties == null || kf.hasProperty(property)
      ? kf
      : kf.copyWith(properties: {...kf.properties!, property});
  return switch (property) {
    KeyframeProperty.x => base.copyWith(x: value),
    KeyframeProperty.y => base.copyWith(y: value),
    KeyframeProperty.scale => base.copyWith(scale: value),
    KeyframeProperty.scaleX => base.copyWith(scaleX: value),
    KeyframeProperty.scaleY => base.copyWith(scaleY: value),
    KeyframeProperty.rotation => base.copyWith(rotation: value),
    KeyframeProperty.rotationX => base.copyWith(rotationX: value),
    KeyframeProperty.rotationY => base.copyWith(rotationY: value),
    KeyframeProperty.opacity => base.copyWith(opacity: value.clamp(0.0, 1.0)),
    KeyframeProperty.anchorX => base.copyWith(anchorX: value),
    KeyframeProperty.anchorY => base.copyWith(anchorY: value),
    KeyframeProperty.skewX => base.copyWith(skewX: value),
    KeyframeProperty.skewY => base.copyWith(skewY: value),
  };
}

/// キーフレーム一式への編集操作（コピー/ペースト・反転・ループ・
/// グラフ/モーションパスのサンプリング）。すべて純粋関数で、結果は
/// フレーム順に並び、同一フレームは後勝ちで1つに潰す。低スペックでも
/// 落ちないよう、生成するキーの総数に上限を持つ。
class KeyframeOps {
  static const int maxKeys = 512;
  static const int maxSamples = 240;

  static List<LayerKeyframe> _normalize(Iterable<LayerKeyframe> keys) {
    // 同じフレームでも、プロパティが重ならない分離キーは共存させる。
    // 重なる分は後勝ちで、そのプロパティだけを新しいキーへ移す。
    final out = <LayerKeyframe>[];
    for (final k in keys) {
      if (k.frameIndex < 0) continue;
      if (out.length >= maxKeys) break;
      for (var i = out.length - 1; i >= 0; i--) {
        final old = out[i];
        if (old.frameIndex != k.frameIndex || !old.overlapsProperties(k)) {
          continue;
        }
        if (k.properties == null) {
          out.removeAt(i);
        } else if (old.properties == null) {
          // 従来キーからは、移るプロパティを除いた残りを分離キーにする。
          final rest = LayerKeyframeProperty.values
              .where((p) => !k.properties!.contains(p))
              .toSet();
          if (rest.isEmpty) {
            out.removeAt(i);
          } else {
            out[i] = old.copyWith(properties: rest);
          }
        } else {
          final rest = old.properties!.difference(k.properties!);
          if (rest.isEmpty) {
            out.removeAt(i);
          } else {
            out[i] = old.copyWith(properties: rest);
          }
        }
      }
      out.add(k);
    }
    return out..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
  }

  /// [keys]を[atFrame]（先頭キーの位置）へ貼る。既存キーと重なる
  /// フレームは貼った側で上書きする。
  static List<LayerKeyframe> paste(
    List<LayerKeyframe> existing,
    List<LayerKeyframe> keys,
    int atFrame,
  ) {
    if (keys.isEmpty) return _normalize(existing);
    final sorted = [...keys]
      ..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
    final offset = atFrame - sorted.first.frameIndex;
    return _normalize([
      ...existing,
      for (final k in sorted) k.copyWith(frameIndex: k.frameIndex + offset),
    ]);
  }

  /// 時間反転：区間[first,last]を鏡映しにする。イージングは向きを
  /// 入れ替え（easeIn↔easeOut、Back同士）、ベジェは制御点を鏡映しする。
  /// Holdは「次まで保持」なので、反転後は区間の終わり側のキーへ移す。
  static List<LayerKeyframe> reversed(List<LayerKeyframe> keys) {
    if (keys.length < 2) return _normalize(keys);
    final sorted = _normalize(keys);
    final first = sorted.first.frameIndex;
    final last = sorted.last.frameIndex;
    LayerKeyframeEasing flip(LayerKeyframeEasing e) => switch (e) {
      LayerKeyframeEasing.easeIn => LayerKeyframeEasing.easeOut,
      LayerKeyframeEasing.easeOut => LayerKeyframeEasing.easeIn,
      LayerKeyframeEasing.easeInBack => LayerKeyframeEasing.easeOutBack,
      LayerKeyframeEasing.easeOutBack => LayerKeyframeEasing.easeInBack,
      _ => e,
    };
    final out = <LayerKeyframe>[];
    for (var i = 0; i < sorted.length; i++) {
      final k = sorted[i];
      // 反転後のこのキーから次へつながる区間は、元の「前のキー→このキー」
      // 区間の鏡映し。その区間のカーブは元の前キーが持っていた。
      final prev = i == 0 ? null : sorted[i - 1];
      out.add(
        k.copyWith(
          frameIndex: first + (last - k.frameIndex),
          easing: prev == null ? k.easing : flip(prev.easing),
          curveX1: prev?.hasCurve == true ? 1 - prev!.curveX2! : null,
          curveY1: prev?.hasCurve == true ? 1 - prev!.curveY2! : null,
          curveX2: prev?.hasCurve == true ? 1 - prev!.curveX1! : null,
          curveY2: prev?.hasCurve == true ? 1 - prev!.curveY1! : null,
        ),
      );
    }
    return _normalize(out);
  }

  /// ループ：区間を[period]フレームごとに[repeats]回繰り返す。
  /// [pingPong]なら往復（反転を交互に挟む）。生成数は上限で止める。
  static List<LayerKeyframe> looped(
    List<LayerKeyframe> keys, {
    required int repeats,
    bool pingPong = false,
  }) {
    if (keys.length < 2 || repeats < 1) return _normalize(keys);
    final sorted = _normalize(keys);
    final span = sorted.last.frameIndex - sorted.first.frameIndex;
    if (span <= 0) return sorted;
    final out = <LayerKeyframe>[...sorted];
    for (var r = 1; r <= repeats && out.length < maxKeys; r++) {
      final base = pingPong && r.isOdd ? reversed(sorted) : sorted;
      // pingPongの反転区間は元の区間と同じ位置に重なるので、開始位置は
      // 常に first + span*r。境界のキーは同値で上書きされる。
      final offset = span * r;
      for (final k in base) {
        out.add(k.copyWith(frameIndex: k.frameIndex + offset));
        if (out.length >= maxKeys) break;
      }
    }
    return _normalize(out);
  }

  /// 値グラフ用サンプル：[property]の値をフレームごとに最大
  /// [maxSamples]点まで間引いて返す（フレーム, 値）。
  static List<(int, double)> valueSamples(
    List<LayerKeyframe> keys,
    KeyframeProperty property, {
    int? fromFrame,
    int? toFrame,
  }) {
    if (keys.isEmpty) return const [];
    final engine = LayerKeyframeEngine();
    final sorted = _normalize(keys);
    final from = fromFrame ?? sorted.first.frameIndex;
    final to = toFrame ?? sorted.last.frameIndex;
    if (to < from) return const [];
    final span = to - from;
    final step = span <= maxSamples ? 1 : (span / maxSamples).ceil();
    return [
      for (var f = from; f <= to; f += step)
        (f, keyframePropertyValue(engine.valueAt(sorted, f), property)),
      if ((to - from) % step != 0)
        (to, keyframePropertyValue(engine.valueAt(sorted, to), property)),
    ];
  }

  /// 速度グラフ用サンプル：値のフレームあたり変化量（中央差分）。
  static List<(int, double)> speedSamples(
    List<LayerKeyframe> keys,
    KeyframeProperty property,
  ) {
    final values = valueSamples(keys, property);
    if (values.length < 2) return const [];
    return [
      for (var i = 0; i < values.length; i++)
        (
          values[i].$1,
          i == 0
              ? (values[1].$2 - values[0].$2) /
                    (values[1].$1 - values[0].$1).clamp(1, 1 << 30)
              : i == values.length - 1
              ? (values[i].$2 - values[i - 1].$2) /
                    (values[i].$1 - values[i - 1].$1).clamp(1, 1 << 30)
              : (values[i + 1].$2 - values[i - 1].$2) /
                    (values[i + 1].$1 - values[i - 1].$1).clamp(1, 1 << 30),
        ),
    ];
  }

  /// モーションパス：アンカー中心の移動軌跡（x,yのオフセット）を
  /// サンプリングする。キーの位置も併せて返す。
  static ({List<(double, double)> path, List<(int, double, double)> keys})
  motionPath(List<LayerKeyframe> keys) {
    if (keys.isEmpty) return (path: const [], keys: const []);
    final engine = LayerKeyframeEngine();
    final sorted = _normalize(keys);
    final from = sorted.first.frameIndex;
    final to = sorted.last.frameIndex;
    final span = to - from;
    final step = span <= maxSamples ? 1 : (span / maxSamples).ceil();
    return (
      path: [
        for (var f = from; f <= to; f += step)
          () {
            final v = engine.valueAt(sorted, f);
            return (v.x, v.y);
          }(),
      ],
      keys: [
        for (final k in sorted)
          if (k.hasProperty(LayerKeyframeProperty.x) ||
              k.hasProperty(LayerKeyframeProperty.y))
            (k.frameIndex, k.x, k.y),
      ],
    );
  }
}
