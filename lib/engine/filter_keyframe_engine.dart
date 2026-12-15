import '../models/effect_filter_instance.dart';
import 'layer_keyframe_engine.dart';

/// 演出フィルターの値キーフレームを解決する。
extension EffectFilterKeyframeAt on EffectFilterInstance {
  /// [frameIndex]時点で実際に使う値にしたインスタンス。
  /// キーが無ければそのまま。キーがあればparam1〜param5を
  /// キー同士で補間した値へ置き換える（先頭より前・末尾より後は
  /// 端の値で固定）。イージングは区間の開始側キーのもの。
  EffectFilterInstance atFrame(int frameIndex) {
    if (keyframes.isEmpty) return this;
    final keys = [...keyframes]
      ..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
    FilterKeyframe a;
    FilterKeyframe b;
    double t;
    if (frameIndex <= keys.first.frameIndex) {
      a = b = keys.first;
      t = 0;
    } else if (frameIndex >= keys.last.frameIndex) {
      a = b = keys.last;
      t = 0;
    } else {
      var i = 0;
      while (i < keys.length - 2 && frameIndex > keys[i + 1].frameIndex) {
        i++;
      }
      a = keys[i];
      b = keys[i + 1];
      final span = b.frameIndex - a.frameIndex;
      t = LayerKeyframeEngine.ease(
        a.easing,
        span == 0 ? 0.0 : (frameIndex - a.frameIndex) / span,
      );
    }
    double mix(double va, double vb) => va + (vb - va) * t;
    return copyWith(
      param1: mix(a.param1, b.param1),
      param2: mix(a.param2, b.param2),
      param3: mix(a.param3, b.param3),
      param4: mix(a.param4, b.param4),
      param5: mix(a.param5, b.param5),
    );
  }
}
