import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/layer_keyframe.dart';
import 'perspective_transform.dart';

/// レイヤー単位の位置・拡大縮小・回転をキーフレーム間で補間し、合成時に
/// 適用するエンジン。CameraEngineと同じ補間方式だが、対象は画面全体では
/// なく個々のレイヤー1枚。レイヤーのピクセル内容自体は変更せず、
/// 合成（表示・書き出し）時の配置だけを変える非破壊な変形。
class LayerKeyframeEngine {
  /// [keyframes]から[frame]時点の値を補間する。キーフレームが無い場合は
  /// 変化なし（x=0,y=0,scale=1,rotation=0）を返す。キーフレームより前は
  /// 先頭、後ろは末尾の値でクランプする。
  LayerKeyframe valueAt(List<LayerKeyframe> keyframes, int frame) {
    if (keyframes.isEmpty) return const LayerKeyframe(frameIndex: 0);
    final sorted = [...keyframes]
      ..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
    // 従来キー（全プロパティ）だけなら従来どおり一括補間する。
    if (sorted.every((k) => k.properties == null)) {
      return _valueAtAll(sorted, frame);
    }
    // プロパティ別キー分離：プロパティごとに、そのプロパティを持つ
    // キー同士だけで補間する。持つキーが無いプロパティは無変形の
    // 既定値、1つだけならその値で固定する。イージング・ベジェは
    // そのプロパティの区間の開始側キーのものを使う。
    double at(LayerKeyframeProperty property, double fallback) {
      final keys = [
        for (final k in sorted)
          if (k.hasProperty(property)) k,
      ];
      if (keys.isEmpty) return fallback;
      if (frame <= keys.first.frameIndex) {
        return keys.first.propertyValue(property);
      }
      if (frame >= keys.last.frameIndex) {
        return keys.last.propertyValue(property);
      }
      for (var i = 0; i < keys.length - 1; i++) {
        final a = keys[i];
        final b = keys[i + 1];
        if (frame < a.frameIndex || frame > b.frameIndex) continue;
        final span = b.frameIndex - a.frameIndex;
        final t = span == 0 ? 0.0 : (frame - a.frameIndex) / span;
        final eased = a.hasCurve
            ? cubicBezier(a.curveX1!, a.curveY1!, a.curveX2!, a.curveY2!, t)
            : ease(a.easing, t);
        final va = a.propertyValue(property);
        return va + (b.propertyValue(property) - va) * eased;
      }
      return keys.last.propertyValue(property);
    }

    return LayerKeyframe(
      frameIndex: frame,
      x: at(LayerKeyframeProperty.x, 0),
      y: at(LayerKeyframeProperty.y, 0),
      scale: at(LayerKeyframeProperty.scale, 1.0),
      rotation: at(LayerKeyframeProperty.rotation, 0),
      rotationX: at(LayerKeyframeProperty.rotationX, 0),
      rotationY: at(LayerKeyframeProperty.rotationY, 0),
      opacity: at(LayerKeyframeProperty.opacity, 1.0).clamp(0.0, 1.0),
      // 横/縦スケールのキーが無ければ等倍スケールへ追随させる。
      scaleX: sorted.any((k) => k.hasProperty(LayerKeyframeProperty.scaleX))
          ? at(LayerKeyframeProperty.scaleX, 1.0)
          : null,
      scaleY: sorted.any((k) => k.hasProperty(LayerKeyframeProperty.scaleY))
          ? at(LayerKeyframeProperty.scaleY, 1.0)
          : null,
      anchorX: at(LayerKeyframeProperty.anchorX, 0.5),
      anchorY: at(LayerKeyframeProperty.anchorY, 0.5),
      skewX: at(LayerKeyframeProperty.skewX, 0),
      skewY: at(LayerKeyframeProperty.skewY, 0),
    );
  }

  LayerKeyframe _valueAtAll(List<LayerKeyframe> sorted, int frame) {
    if (frame <= sorted.first.frameIndex) return sorted.first;
    if (frame >= sorted.last.frameIndex) return sorted.last;
    for (int i = 0; i < sorted.length - 1; i++) {
      final a = sorted[i];
      final b = sorted[i + 1];
      if (frame >= a.frameIndex && frame <= b.frameIndex) {
        final span = b.frameIndex - a.frameIndex;
        final t = span == 0 ? 0.0 : (frame - a.frameIndex) / span;
        // イージングは区間の開始側（a）のキーフレームが「次のキーフレームへ
        // どうつながるか」を決める（layer_keyframe.dartのLayerKeyframeEasing
        // ドキュメントコメント参照）。tを歪めてから線形補間することで、
        // 補間対象の値（x/y/scale/rotation）を問わず同じカーブを適用できる。
        return LayerKeyframe.lerp(
          a,
          b,
          a.hasCurve
              ? cubicBezier(a.curveX1!, a.curveY1!, a.curveX2!, a.curveY2!, t)
              : ease(a.easing, t),
        );
      }
    }
    return sorted.last;
  }

  /// イージングカーブに沿って[t]（0〜1、区間内の等速の進み具合）を歪める。
  /// 戻り値は必ずしも0〜1に収まらない（bounceOutは終端付近で1を僅かに
  /// 超えるオーバーシュートを含む）。
  /// The camera's keyframes use the same curves.
  static double ease(LayerKeyframeEasing easing, double t) {
    final clamped = t.clamp(0.0, 1.0);
    return switch (easing) {
      LayerKeyframeEasing.linear => clamped,
      LayerKeyframeEasing.easeIn => clamped * clamped,
      LayerKeyframeEasing.easeOut => 1 - (1 - clamped) * (1 - clamped),
      LayerKeyframeEasing.easeInOut =>
        clamped < 0.5
            ? 2 * clamped * clamped
            : 1 - math.pow(-2 * clamped + 2, 2) / 2,
      LayerKeyframeEasing.bounceOut => _bounceOut(clamped),
      LayerKeyframeEasing.hold => clamped >= 1 ? 1.0 : 0.0,
      LayerKeyframeEasing.easeOutBack => _easeOutBack(clamped),
      LayerKeyframeEasing.easeInBack => _easeInBack(clamped),
    };
  }

  /// 三次ベジェ（グラフエディタのハンドル）で[t]を歪める。x(t)=入力と
  /// なる媒介変数を二分法で解く（最大24回で打ち切り、低スペックでも
  /// 一定時間）。yは0..1の外も返しうる（行き過ぎ・引く動き）。
  static double cubicBezier(
    double x1,
    double y1,
    double x2,
    double y2,
    double t,
  ) {
    final x = t.clamp(0.0, 1.0);
    if (x == 0 || x == 1) return x;
    double sampleX(double u) {
      final v = 1 - u;
      return 3 * v * v * u * x1 + 3 * v * u * u * x2 + u * u * u;
    }

    var lo = 0.0, hi = 1.0, u = x;
    for (var i = 0; i < 24; i++) {
      u = (lo + hi) / 2;
      if (sampleX(u) < x) {
        lo = u;
      } else {
        hi = u;
      }
    }
    final v = 1 - u;
    return 3 * v * v * u * y1 + 3 * v * u * u * y2 + u * u * u;
  }

  static double _easeOutBack(double t) {
    const c1 = 1.70158;
    const c3 = c1 + 1;
    final u = t - 1;
    return 1 + c3 * u * u * u + c1 * u * u;
  }

  static double _easeInBack(double t) {
    const c1 = 1.70158;
    const c3 = c1 + 1;
    return c3 * t * t * t - c1 * t * t;
  }

  /// 標準的な"bounce out"イージング（終端で2回弾んでから収まる）。
  static double _bounceOut(double t) {
    const n1 = 7.5625;
    const d1 = 2.75;
    if (t < 1 / d1) {
      return n1 * t * t;
    } else if (t < 2 / d1) {
      final t2 = t - 1.5 / d1;
      return n1 * t2 * t2 + 0.75;
    } else if (t < 2.5 / d1) {
      final t2 = t - 2.25 / d1;
      return n1 * t2 * t2 + 0.9375;
    } else {
      final t2 = t - 2.625 / d1;
      return n1 * t2 * t2 + 0.984375;
    }
  }

  /// キーフレームが実質的に無変形（誰も動かしていない）かどうか。呼び出し側が
  /// 変形の要不要を判定して余計なcanvas.save/restoreを避けるために使う。
  bool isIdentity(LayerKeyframe kf) =>
      kf.x == 0 &&
      kf.y == 0 &&
      kf.scale == 1.0 &&
      kf.rotation == 0 &&
      kf.rotationX == 0 &&
      kf.rotationY == 0 &&
      kf.opacity == 1.0 &&
      kf.effectiveScaleX == 1.0 &&
      kf.effectiveScaleY == 1.0 &&
      kf.skewX == 0 &&
      kf.skewY == 0;

  /// [width]x[height]の中心を基準にレイヤーの変形を[canvas]へ適用する。
  /// 呼び出し側は事前に`canvas.save()`し、描画後に`canvas.restore()`すること。
  void apply(ui.Canvas canvas, LayerKeyframe kf, double width, double height) {
    if (kf.rotationX != 0 || kf.rotationY != 0) {
      // Turning about the X or Y axis needs depth: a perspective matrix.
      canvas.transform(
        perspectiveLayerMatrix(
          width: width,
          height: height,
          dx: kf.x,
          dy: kf.y,
          scale: kf.scale,
          rotationX: kf.rotationX,
          rotationY: kf.rotationY,
          rotationZ: kf.rotation,
        ),
      );
      return;
    }
    final cx = width * kf.anchorX;
    final cy = height * kf.anchorY;
    canvas.translate(cx + kf.x, cy + kf.y);
    canvas.rotate(kf.rotation * math.pi / 180.0);
    if (kf.skewX != 0 || kf.skewY != 0) {
      final m = Float64List(16)
        ..[0] = 1
        ..[5] = 1
        ..[10] = 1
        ..[15] = 1
        ..[4] = math.tan(kf.skewX * math.pi / 180.0)
        ..[1] = math.tan(kf.skewY * math.pi / 180.0);
      canvas.transform(m);
    }
    final sx = kf.effectiveScaleX == 0 ? 1.0 : kf.effectiveScaleX;
    final sy = kf.effectiveScaleY == 0 ? 1.0 : kf.effectiveScaleY;
    canvas.scale(sx, sy);
    canvas.translate(-cx, -cy);
  }
}
