import 'package:flutter/material.dart' show Color;

import '../engine/filter_engine.dart' show EffectFilterType;
import 'custom_scatter_settings.dart';
import 'layer_keyframe.dart' show LayerKeyframeEasing;
import 'pixel_color_mode.dart';

/// 演出フィルターの値キーフレーム：[frameIndex]（シーン内の絶対
/// フレーム）時点で記録したパラメータ一式。キー同士の間は補間され、
/// 先頭より前・末尾より後は端の値で固定される（レイヤーKFと同じ）。
/// 種別ごとに意味の違うparam1〜param5をそのまま記録するので、
/// ぼかしの強さ・モザイクの大きさ・色調整の各値など、スライダーで
/// 変えられる値はすべてアニメーションできる。
class FilterKeyframe {
  final int frameIndex;
  final double param1;
  final double param2;
  final double param3;
  final double param4;
  final double param5;

  /// 次のキーへのつなぎ方（レイヤーKFと同じイージング）。
  final LayerKeyframeEasing easing;

  const FilterKeyframe({
    required this.frameIndex,
    required this.param1,
    required this.param2,
    required this.param3,
    required this.param4,
    required this.param5,
    this.easing = LayerKeyframeEasing.linear,
  });

  FilterKeyframe copyWith({
    int? frameIndex,
    double? param1,
    double? param2,
    double? param3,
    double? param4,
    double? param5,
    LayerKeyframeEasing? easing,
  }) => FilterKeyframe(
    frameIndex: frameIndex ?? this.frameIndex,
    param1: param1 ?? this.param1,
    param2: param2 ?? this.param2,
    param3: param3 ?? this.param3,
    param4: param4 ?? this.param4,
    param5: param5 ?? this.param5,
    easing: easing ?? this.easing,
  );

  Map<String, dynamic> toJson() => {
    'frameIndex': frameIndex,
    'param1': param1,
    'param2': param2,
    'param3': param3,
    'param4': param4,
    'param5': param5,
    if (easing != LayerKeyframeEasing.linear) 'easing': easing.name,
  };

  static FilterKeyframe? fromJson(Object? json) {
    if (json is! Map) return null;
    double param(Object? v, double fallback) =>
        v is num && v.isFinite ? v.toDouble().clamp(-100000, 100000) : fallback;
    final frame = json['frameIndex'];
    if (frame is! num || !frame.isFinite) return null;
    return FilterKeyframe(
      frameIndex: frame.toInt().clamp(0, 1 << 30),
      param1: param(json['param1'], 5.0),
      param2: param(json['param2'], 50.0),
      param3: param(json['param3'], 2.0),
      param4: param(json['param4'], 0.0),
      param5: param(json['param5'], 255.0),
      easing: LayerKeyframeEasing.values.firstWhere(
        (e) => e.name == json['easing'],
        orElse: () => LayerKeyframeEasing.linear,
      ),
    );
  }
}

/// タイムラインへ適用する演出フィルターの1インスタンス。
/// シーンごとに保持し、指定した開始〜終了フレームの範囲でのみ・非破壊で適用される。
class EffectFilterInstance {
  final String id;
  final EffectFilterType type;
  final String? name;
  final int startFrame;
  final int endFrame;
  final bool enabled;
  // ぼかし強度・モザイクサイズ・色収差強度・ノイズ強度など種別ごとの主パラメータ
  final double param1;
  // 動くノイズ・雨など、パラメータを複数持つフィルター用の追加スロット
  // （動くノイズ：param2=粒の量、param3=粒の大きさ。雨：param2=速さ、
  // param3=粒の大きさ、param4=風向きの角度）。未使用の種別では既定値のまま。
  final double param2;
  final double param3;
  final double param4;
  // レベル補正の出力の白（0〜255）。他の種別では使わない。
  final double param5;
  final Color fadeColor;
  // ドット絵演出フィルター（pixelate）の配色方式。countの場合はparam2
  // （色数）を、explicit（パレットから選んだ直後もこれになる。
  // PixelColorMode参照）の場合はpixelExplicitColorsを使う。
  final PixelColorMode pixelColorMode;
  final List<int> pixelExplicitColors;
  // ドット絵演出フィルターで色を限るとき、1色では遠い所を数色の規則的な
  // 並び（ディザリング）で近づけるか。オフなら最も近い1色で塗る。
  final bool pixelDither;
  // フェードの向き：false＝始めの絵から終わりで色へ（フェードアウト）、
  // true＝始めの色から終わりで絵へ（フェードイン）。
  final bool fadeIn;
  // 質感変更（auroraHologram）の「自動立体」：trueなら形から立体を読み
  // 自動で陰影を付ける。false（既定）なら陰影を付けず、元絵の輝度だけで
  // 色を決める（グラデーションマップ）。描画フィルターの
  // FilterDef.hologramAutoReliefと同じ意味。
  final bool hologramAutoRelief;
  // カスタム散らしの設定（他の種別では既定値のまま）。
  final CustomScatterSettings scatter;

  /// 値キーフレーム。空なら従来どおりparam1〜param5をそのまま使う。
  /// 記録があるフレーム範囲では、補間した値がparam1〜param5に
  /// 代わって使われる（解決はFilterKeyframeEngine）。
  final List<FilterKeyframe> keyframes;

  const EffectFilterInstance({
    required this.id,
    required this.type,
    required this.startFrame,
    required this.endFrame,
    this.name,
    this.enabled = true,
    this.param1 = 5.0,
    this.param2 = 50.0,
    this.param3 = 2.0,
    this.param4 = 0.0,
    this.param5 = 255.0,
    this.fadeColor = const Color(0xFF000000),
    this.pixelColorMode = PixelColorMode.count,
    this.pixelExplicitColors = const [0xFF000000],
    this.pixelDither = true,
    this.fadeIn = false,
    this.hologramAutoRelief = false,
    this.scatter = const CustomScatterSettings(),
    this.keyframes = const [],
  });

  EffectFilterInstance copyWith({
    String? id,
    EffectFilterType? type,
    String? name,
    int? startFrame,
    int? endFrame,
    bool? enabled,
    double? param1,
    double? param2,
    double? param3,
    double? param4,
    double? param5,
    Color? fadeColor,
    PixelColorMode? pixelColorMode,
    List<int>? pixelExplicitColors,
    bool? pixelDither,
    bool? fadeIn,
    bool? hologramAutoRelief,
    CustomScatterSettings? scatter,
    List<FilterKeyframe>? keyframes,
  }) {
    return EffectFilterInstance(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      startFrame: startFrame ?? this.startFrame,
      endFrame: endFrame ?? this.endFrame,
      enabled: enabled ?? this.enabled,
      param1: param1 ?? this.param1,
      param2: param2 ?? this.param2,
      param3: param3 ?? this.param3,
      param4: param4 ?? this.param4,
      param5: param5 ?? this.param5,
      fadeColor: fadeColor ?? this.fadeColor,
      pixelColorMode: pixelColorMode ?? this.pixelColorMode,
      pixelExplicitColors: pixelExplicitColors ?? this.pixelExplicitColors,
      pixelDither: pixelDither ?? this.pixelDither,
      fadeIn: fadeIn ?? this.fadeIn,
      hologramAutoRelief: hologramAutoRelief ?? this.hologramAutoRelief,
      scatter: scatter ?? this.scatter,
      keyframes: keyframes ?? this.keyframes,
    );
  }

  /// [frameIndex]時点の値を記録したキーを返す（無ければnull）。
  FilterKeyframe? keyframeAt(int frameIndex) {
    for (final k in keyframes) {
      if (k.frameIndex == frameIndex) return k;
    }
    return null;
  }

  /// 現在のparam1〜param5を[frameIndex]のキーとして記録する
  /// （同じフレームのキーは置き換え、フレーム順に並べる）。
  EffectFilterInstance withKeyframeRecorded(int frameIndex) {
    final existing = keyframeAt(frameIndex);
    final key = FilterKeyframe(
      frameIndex: frameIndex,
      param1: param1,
      param2: param2,
      param3: param3,
      param4: param4,
      param5: param5,
      easing: existing?.easing ?? LayerKeyframeEasing.linear,
    );
    return copyWith(
      keyframes: [
        for (final k in keyframes)
          if (k.frameIndex != frameIndex) k,
        key,
      ]..sort((a, b) => a.frameIndex.compareTo(b.frameIndex)),
    );
  }

  EffectFilterInstance withoutKeyframeAt(int frameIndex) => copyWith(
    keyframes: [
      for (final k in keyframes)
        if (k.frameIndex != frameIndex) k,
    ],
  );
}
