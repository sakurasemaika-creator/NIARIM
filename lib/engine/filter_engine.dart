import 'dart:convert' show base64Decode;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/effect_filter_instance.dart';
import '../models/filter_def.dart';
import '../models/pixel_color_mode.dart';
import 'anime_border_lines.dart';
import 'background_acclimation_engine.dart';
import 'auto_lineart_engine.dart';
import 'ink_pool_engine.dart';
import 'monitor_screen_engine.dart';
import 'motion_effects_engine.dart';
import 'prism_filter_engine.dart';
import 'pixel_art_engine.dart';
import 'sphere_shading_engine.dart';
import 'texture_relief.dart';
import 'vhs_noise_engine.dart';
import 'watercolor_border_engine.dart';
import 'filter_keyframe_engine.dart';
import 'premultiplied.dart';
import 'tile_manager.dart' show roundHalfAway;
import 'tone_curve.dart';

import 'package:image/image.dart' as img;

/// Preview, apply and recorded replay share the same seeded noise settings.
/// The largest blur radius the drawing filters take, in canvas pixels.
const int kMaxBlurRadius = 100;

Uint8List applyNoiseFilter(
  Uint8List data,
  int width,
  int height,
  FilterDef filter, {
  int frameIndex = 0,
}) {
  final engine = FilterEngine();
  final strength = (filter.strength / 100).clamp(0.0, 1.0);
  // Grain is added to the straight colour (premultiplied pixels would get
  // colour in their transparent parts); the VHS shifts and smears across
  // pixels, so it is kept within each pixel's alpha instead.
  return switch (filter.noiseStyle) {
    NoiseStyle.filmGrain => onStraightColour(
      data,
      (straight) => engine.applyFilmGrain(
        straight,
        width,
        height,
        strength,
        seed: filter.noiseSeed,
      ),
    ),
    NoiseStyle.color => onStraightColour(
      data,
      (straight) => engine.applyColorNoise(
        straight,
        width,
        height,
        strength,
        seed: filter.noiseSeed,
      ),
    ),
    NoiseStyle.vhs => clampChannelsToAlpha(
      VhsNoiseEngine.apply(
        data,
        width,
        height,
        noiseStrength: filter.strength,
        scanlineStrength: filter.caSaturation,
        colorBleed: filter.caBrightness,
        tracking: filter.caContrast,
        seed: filter.noiseSeed,
        // Each frame takes its own noise, so applied to several frames
        // the VHS flickers as a tape does.
        frameIndex: frameIndex,
      ),
    ),
  };
}

/// Sphere shading as [filter] describes it, on a canvas of this size (the
/// preview passes its own smaller size: the light is measured in
/// proportions of the canvas, so it lands in the same place).
Uint8List applySphereShadingFilter(
  Uint8List data,
  int width,
  int height,
  FilterDef filter,
  Uint8List? mask,
) {
  final light = filter.sphereLight(width, height);
  return applySphereShading(
    data,
    width,
    height,
    shadowColor: filter.sphereShadowColor,
    lightColor: filter.sphereLightColor,
    shadowBlend: filter.sphereShadowBlend,
    lightBlend: filter.sphereLightBlend,
    combined: filter.sphereCombined,
    combinedBlend: filter.sphereCombinedBlend,
    centerX: light.centerX,
    centerY: light.centerY,
    radiusX: light.radiusX,
    radiusY: light.radiusY,
    lightBlur: filter.sphereLightBlur,
    shadowBlur: filter.sphereShadowBlur,
    mask: mask,
  );
}

/// モニター風 as [filter] describes it. Its sizes are measured against the
/// canvas's shorter side, so the preview's own smaller size gives the same
/// look.
Uint8List applyMonitorFilter(
  Uint8List data,
  int width,
  int height,
  FilterDef filter,
) => MonitorScreenEngine.apply(
  data,
  width,
  height,
  size: filter.monitorSize,
  distance: filter.monitorDistance,
  glow: filter.monitorGlow,
  vignette: filter.monitorVignette,
);

/// レトロアニメの仕上げの色補正：コントラスト−3%のあと彩度＋5%（参考の手順は
/// −2%だが、ユーザー指定で＋5%にしている）。
(int, int, int) retroAnimeColourCorrection(int red, int green, int blue) {
  var r = 128 + (red - 128) * 0.97;
  var g = 128 + (green - 128) * 0.97;
  var b = 128 + (blue - 128) * 0.97;
  final gray = r * 0.299 + g * 0.587 + b * 0.114;
  r = gray + (r - gray) * 1.05;
  g = gray + (g - gray) * 1.05;
  b = gray + (b - gray) * 1.05;
  return (_byteOf(r), _byteOf(g), _byteOf(b));
}

/// 描画フィルターの本適用（低スペック端末でのUIスレッドブロック防止のため
/// compute()経由でバックグラウンドisolate実行する想定のトップレベル関数）。
/// [maskData]は、眼鏡断層フィルター・球体陰影では選択レイヤーを単体合成した
/// rawRgba画像（[filterUsesSelectionMask]）、背景なじませでは対象レイヤー以外を
/// 合成した画像で、それ以外のフィルター種別では無視される。
Uint8List applyDrawFilterInIsolate(
  (Uint8List data, int width, int height, FilterDef filter, Uint8List? maskData)
  args,
) {
  final (data, width, height, filter, maskData) = args;
  return applyDrawFilterForFrameInIsolate((
    data,
    width,
    height,
    filter,
    maskData,
    0,
  ));
}

/// [applyDrawFilterInIsolate] for frame [frameIndex] of the scene (filters
/// that change over time, such as the VHS noise, take that frame's state).
Uint8List applyDrawFilterForFrameInIsolate(
  (
    Uint8List data,
    int width,
    int height,
    FilterDef filter,
    Uint8List? maskData,
    int frameIndex,
  )
  args,
) {
  final (data, width, height, filter, maskData, frameIndex) = args;
  final engine = FilterEngine();
  return switch (filter.kind) {
    FilterKind.gaussianBlur => engine.applyGaussianBlur(
      data,
      width,
      height,
      filter.strength,
    ),
    FilterKind.lensBlur => engine.applyLensBlur(
      data,
      width,
      height,
      filter.strength,
    ),
    FilterKind.animeStyle => engine.applyAnimeStyle(
      data,
      width,
      height,
      strength: filter.strength,
      colorCount: filter.colorLevels,
      edgeStrength: filter.edgeStrength,
      borderWidth: filter.animeBorderWidth,
      borderThreshold: filter.animeBorderThreshold,
    ),
    // 本適用は選択レイヤーを書き換えず新規レイヤーへ縁取りリングのみを
    // 描画するため、applyOutline（元の描画内容を保持した合成結果。
    // プレビュー専用）ではなくapplyOutlineLayer（リング部分のみ）を使う。
    FilterKind.outline => engine.applyOutlineLayer(
      data,
      width,
      height,
      color: filter.outlineColor,
      widthPx: filter.outlineWidth,
      erosion: filter.outlineErosion,
    ),
    FilterKind.toneCurve => engine.applyToneCurve(
      data,
      width,
      height,
      filter.toneCurvePoints.length >= 4
          ? [
              for (var i = 0; i + 1 < filter.toneCurvePoints.length; i += 2)
                ui.Offset(
                  filter.toneCurvePoints[i],
                  filter.toneCurvePoints[i + 1],
                ),
            ]
          : toneCurvePoints(filter.toneCurvePreset),
      redPoints: _storedCurve(filter.toneCurveRedPoints),
      greenPoints: _storedCurve(filter.toneCurveGreenPoints),
      bluePoints: _storedCurve(filter.toneCurveBluePoints),
    ),
    FilterKind.levels => engine.applyLevels(
      data,
      width,
      height,
      inputBlack: filter.inputBlack,
      inputWhite: filter.inputWhite,
      inputGamma: filter.inputGamma,
      outputBlack: filter.outputBlack,
      outputWhite: filter.outputWhite,
      redLevels: filter.levelsRed.length >= 5 ? filter.levelsRed : null,
      greenLevels: filter.levelsGreen.length >= 5 ? filter.levelsGreen : null,
      blueLevels: filter.levelsBlue.length >= 5 ? filter.levelsBlue : null,
    ),
    FilterKind.sharpen => engine.applySharpen(
      data,
      width,
      height,
      filter.strength,
    ),
    FilterKind.unsharpMask => engine.applyUnsharpMask(
      data,
      width,
      height,
      filter.strength,
      filter.edgeStrength,
    ),
    FilterKind.vignette => engine.applyVignette(
      data,
      width,
      height,
      filter.strength,
      color: filter.vignetteColor,
      range: filter.vignetteRange,
    ),
    FilterKind.noise => applyNoiseFilter(
      data,
      width,
      height,
      filter,
      frameIndex: frameIndex,
    ),
    FilterKind.retroAnime => engine.applyRetroAnime(
      data,
      width,
      height,
      filter.strength,
    ),
    FilterKind.crt => engine.applyCrt(
      data,
      width,
      height,
      filter.strength,
      aberration: filter.crtAberration,
      bleed: filter.crtBleed,
    ),
    FilterKind.colorAdjust => engine.applyColorAdjust(
      data,
      width,
      height,
      saturation: filter.caSaturation,
      brightness: filter.caBrightness,
      contrast: filter.caContrast,
      value: filter.caValue,
    ),
    FilterKind.value => applyValueFilter(
      data,
      targetLuminance: filter.valueFilterLuminance,
      amount: filter.strength,
      saturation: filter.valueFilterSaturation,
    ),
    FilterKind.threshold => engine.applyThreshold(
      data,
      width,
      height,
      filter.thresholdValue,
    ),
    FilterKind.fisheye => engine.applyFisheye(
      data,
      width,
      height,
      filter.strength,
      radiusPercent: filter.fisheyeRadius,
      centerOffsetX: filter.fisheyeCenter(width, height).x - width / 2,
      centerOffsetY: filter.fisheyeCenter(width, height).y - height / 2,
    ),
    FilterKind.sphereShading => applySphereShadingFilter(
      data,
      width,
      height,
      filter,
      maskData,
    ),
    FilterKind.watercolorBorder => applyWatercolorBorder(
      data,
      width,
      height,
      range: filter.watercolorBorderRange,
      blur: filter.watercolorBorderBlur,
      darkenEffect: filter.watercolorBorderDarken,
      colorEdges: filter.watercolorBorderColorEdges,
    ),
    FilterKind.monitor => applyMonitorFilter(data, width, height, filter),
    FilterKind.chromaticAberration => engine.applyChromaticShift(
      data,
      width,
      height,
      shiftX: filter.chromaticDisplacement.$1,
      shiftY: filter.chromaticDisplacement.$2,
      radial: filter.chromaticDisplacement.$3,
    ),
    FilterKind.lensDistortion => engine.applyLensDistortion(
      data,
      width,
      height,
      filter.strength,
      maskData,
      centerOffsetX: filter.lensCenterOffsetX,
      centerOffsetY: filter.lensCenterOffsetY,
    ),
    FilterKind.pixelate => engine.applyPixelate(
      data,
      width,
      height,
      mosaicSize: filter.pixelArtCellSize(width, height),
      colorMode: filter.pixelColorMode,
      colorLevels: filter.colorLevels,
      paletteColors: filter.pixelExplicitColors,
      dither: filter.pixelDither,
    ),
    FilterKind.mosaic => engine.applyMosaic(
      data,
      width,
      height,
      filter.strength.round().clamp(1, kPixelArtMaxBlockSize),
    ),
    FilterKind.auroraHologram => engine.applyAuroraHologram(
      data,
      width,
      height,
      strength: filter.strength,
      brightness: filter.hologramBrightness,
      saturation: filter.hologramSaturation,
      preset: filter.hologramPreset,
      keepLines: filter.hologramKeepLines,
      autoRelief: filter.hologramAutoRelief,
    ),
    // 背景馴染ませv2：maskDataは対象外の表示中レイヤーを合成した背景RGBA。
    FilterKind.backgroundBlend => BackgroundAcclimationEngine.apply(
      data,
      maskData,
      width,
      height,
      filter,
    ),
    // 墨溜まりの本適用は参照レイヤーを書き換えず、墨溜まり部分だけを
    // 新規レイヤーへ描くため透明背景の出力レイヤーを返す。
    FilterKind.inkPool => engine.applyInkPoolLayer(
      data,
      width,
      height,
      color: filter.inkPoolColor,
      rangePx: filter.inkPoolRange,
      centerWidthPx: filter.inkPoolCenterWidth,
      maxAngleDegrees: filter.inkPoolMaxAngle,
    ),
    FilterKind.prism => PrismFilterEngine(filterEngine: engine).apply(
      data,
      width,
      height,
      blurPx: filter.prismBlurPx,
      gradientDirectionDegrees: filter.prismDirectionDegrees,
    ),
    FilterKind.autoLineart => AutoLineartEngine.render(
      AutoLineartEngine.prepareEditableGraph(
        AutoLineartEngine.analyze(
          data,
          width,
          height,
          roughWidthPx: filter.autoLineartRoughWidth,
        ),
        smoothingLevel: filter.autoLineartSmoothing.round().clamp(0, 10),
      ),
      width,
      height,
      outputWidthPx: filter.autoLineartOutputWidth,
      taperLengthPx: filter.autoLineartTaper
          ? filter.autoLineartTaperLength
          : 0,
      smoothing: 0,
      color: filter.autoLineartColor,
    ),
  };
}

/// トーンカーブのプリセット形状を制御点（0.0〜1.0の正規化座標）へ変換する。
/// プレビュー・本適用の両方から共通利用する。
List<ui.Offset>? _storedCurve(List<double> values) => values.length >= 4
    ? [
        for (var i = 0; i + 1 < values.length; i += 2)
          ui.Offset(values[i], values[i + 1]),
      ]
    : null;

List<ui.Offset> toneCurvePoints(ToneCurvePreset preset) {
  return switch (preset) {
    ToneCurvePreset.linear => const [ui.Offset(0, 0), ui.Offset(1, 1)],
    ToneCurvePreset.brighten => const [
      ui.Offset(0, 0),
      ui.Offset(0.5, 0.65),
      ui.Offset(1, 1),
    ],
    ToneCurvePreset.darken => const [
      ui.Offset(0, 0),
      ui.Offset(0.5, 0.35),
      ui.Offset(1, 1),
    ],
    ToneCurvePreset.highContrast => const [
      ui.Offset(0, 0),
      ui.Offset(0.25, 0.15),
      ui.Offset(0.75, 0.85),
      ui.Offset(1, 1),
    ],
    ToneCurvePreset.lowContrast => const [
      ui.Offset(0, 0.15),
      ui.Offset(0.5, 0.5),
      ui.Offset(1, 0.85),
    ],
    ToneCurvePreset.invert => const [ui.Offset(0, 1), ui.Offset(1, 0)],
  };
}

/// 描画フィルター > 質感変更フィルターの配色プリセット。
/// 各要素は(入力明度0.0〜1.0の位置, R, G, B)で、位置は昇順に並べる。
/// 右端(1.0)は元絵の白いハイライトに対応するため、各配色で最も明るい色を置く。
/// プレビュー・本適用の両方から共通利用する。
/// 各プリセットの配色意図：
/// - silverHologram（オーロラホログラム）：水色・クリーム・ピンク・薄紫が
///   細かく巡る、銀地のホログラム箔。
/// - sampledGold（サンプルゴールド）：焦げ茶から山吹色・淡い金へ抜ける、
///   金属の金。
/// - silverFoil（プラチナシルバー）：スレートグレーから白へ抜ける、
///   彩度を抑えた銀。
/// - luminousPearl（ルミナスパール）：白に近い明るさの中に淡い虹色が
///   のる真珠。
/// - auroraPastel（オーロラパステル）：淡い虹色のフィルム。線の脇にだけ
///   縁の光（干渉色）がのる。
/// - darkRainbow（ダークレインボー）：暗い地から青・緑・紫へ光る虹。
List<(double, int, int, int)> auroraHologramStops(AuroraHologramPreset preset) {
  return switch (preset) {
    AuroraHologramPreset.silverHologram => const [
      (0.00, 78, 170, 208),
      (0.055, 104, 219, 239),
      (0.11, 183, 248, 241),
      (0.165, 250, 254, 238),
      (0.19, 255, 250, 220),
      (0.235, 255, 213, 195),
      (0.285, 250, 181, 222),
      (0.335, 216, 187, 247),
      (0.385, 157, 201, 251),
      (0.435, 111, 235, 243),
      (0.485, 172, 251, 224),
      (0.535, 250, 252, 224),
      (0.565, 255, 248, 217),
      (0.615, 255, 214, 188),
      (0.665, 251, 178, 221),
      (0.715, 213, 184, 248),
      (0.765, 149, 207, 252),
      (0.815, 116, 239, 242),
      (0.865, 198, 251, 227),
      (0.91, 255, 250, 224),
      (0.95, 255, 221, 201),
      (0.98, 255, 248, 229),
      (1.00, 255, 255, 255),
    ],
    AuroraHologramPreset.sampledGold => const [
      // ~50 clusters sampled only from gold-material pixels in the four supplied
      // references (costumes, sphere, band, cylinder); backgrounds/skin/black
      // framing were masked out. Smooth luminance ordering preserves metal form.
      (0.00, 70, 50, 31),
      (0.06, 104, 64, 41),
      (0.12, 130, 88, 45),
      (0.18, 150, 108, 56),
      (0.24, 170, 129, 71),
      (0.30, 183, 147, 92),
      (0.36, 197, 157, 81),
      (0.42, 208, 168, 105),
      (0.48, 216, 174, 119),
      (0.54, 222, 184, 111),
      (0.60, 227, 188, 135),
      (0.66, 238, 197, 141),
      (0.72, 241, 206, 157),
      (0.78, 247, 218, 145),
      (0.84, 251, 231, 126),
      (0.90, 253, 244, 126),
      (0.95, 254, 249, 163),
      (0.98, 255, 252, 205),
      (1.00, 255, 255, 244),
    ],
    AuroraHologramPreset.silverFoil => const [
      // Silver keeps most of the sphere below near-white. Narrow reflection
      // ramps provide a harder metallic boundary while preventing broad
      // clipped-white regions.
      (0.00, 7, 10, 14),
      (0.14, 34, 40, 47),
      (0.28, 75, 84, 94),
      (0.42, 126, 137, 148),
      (0.54, 170, 181, 192),
      (0.60, 196, 207, 216),
      (0.635, 226, 234, 240),
      (0.665, 242, 247, 250),
      (0.72, 213, 222, 230),
      (0.80, 185, 196, 207),
      (0.88, 207, 217, 226),
      (0.94, 226, 234, 241),
      (0.975, 241, 246, 250),
      (0.992, 249, 252, 254),
      (1.00, 255, 255, 255),
    ],
    AuroraHologramPreset.luminousPearl => const [
      // Object-output correction against the supplied pearl photograph/zoom:
      // only the deepest ~10% uses the sampled orange-beige shadow. Most
      // luminance maps to the sampled light rosy-cream body, never broad grey.
      (0.000, 190, 157, 123),
      (0.030, 198, 169, 139),
      (0.070, 205, 180, 153),
      (0.115, 211, 188, 164),
      (0.175, 217, 197, 178),
      (0.245, 221, 205, 191),
      (0.325, 222, 211, 203),
      (0.410, 225, 217, 211),
      (0.500, 228, 221, 215),
      (0.585, 231, 226, 221),
      (0.655, 234, 230, 225),
      (0.715, 237, 233, 229),
      (0.765, 240, 237, 234),
      (0.805, 234, 235, 237),
      (0.835, 218, 230, 237),
      (0.860, 205, 224, 235),
      (0.885, 229, 235, 235),
      (0.915, 239, 232, 218),
      (0.945, 246, 240, 230),
      (0.972, 251, 247, 240),
      (0.988, 253, 251, 247),
      (1.000, 255, 254, 252),
    ],
    AuroraHologramPreset.auroraPastel => const [
      // Transparent holographic film: most of the tonal range stays close to
      // clear/white-silver. Saturated colours are narrow interference flashes
      // beside bright specular planes, rather than broad painted colour bands.
      (0.000, 205, 230, 246), // cool transparent shadow
      (0.055, 215, 238, 250),
      (0.110, 225, 244, 252), // clear silver-blue body
      (0.165, 229, 246, 254),
      (0.215, 244, 250, 255), // near-clear face
      (0.250, 220, 241, 251), // pale cyan reflection
      (0.285, 185, 232, 248), // cyan flash
      (0.310, 157, 222, 243),
      (0.330, 203, 244, 250), // return quickly toward clear
      (0.350, 250, 253, 254),
      (0.365, 255, 255, 255), // sharp white specular
      (0.385, 238, 239, 250),
      (0.405, 194, 184, 247), // violet interference edge
      (0.425, 239, 190, 239), // pink interference edge
      (0.445, 252, 222, 239),
      (0.470, 250, 246, 255), // clear body again
      (0.515, 218, 240, 252),
      (0.550, 197, 233, 249), // ice blue
      (0.580, 166, 224, 245),
      (0.602, 91, 232, 222), // tiny emerald spectral flash
      (0.620, 178, 241, 241),
      (0.642, 246, 251, 252),
      (0.658, 255, 255, 255), // second white reflection plane
      (0.680, 239, 236, 250),
      (0.705, 205, 190, 247), // lavender
      (0.728, 244, 190, 234), // narrow magenta-pink
      (0.750, 252, 222, 231),
      (0.775, 255, 241, 252), // clear/white film face
      (0.815, 215, 239, 252),
      (0.845, 192, 232, 248), // cyan-blue edge
      (0.872, 165, 216, 244), // small deeper blue reflection
      (0.895, 204, 240, 255),
      (0.918, 252, 253, 253),
      (0.936, 255, 255, 255), // strongest white glint
      // Spectral warm edge is deliberately tiny and nearly white.
      (0.950, 255, 254, 220),
      (0.960, 255, 239, 219), // faint peach edge
      (0.972, 250, 224, 242),
      (0.984, 233, 235, 251),
      (0.992, 247, 251, 253),
      (1.000, 255, 255, 255),
    ],
    AuroraHologramPreset.darkRainbow => const [
      // Rebuilt from the supplied dark diffraction reference. Black/navy owns
      // most of the value range; sampled spectral colours appear as compact,
      // bright reflections rather than replacing the substrate.
      (0.000, 4, 3, 8),
      (0.180, 5, 4, 17),
      (0.330, 8, 8, 38),
      (0.460, 15, 13, 63),
      (0.560, 35, 24, 91),
      (0.620, 71, 30, 145),
      (0.670, 118, 36, 207),
      (0.710, 62, 70, 235),
      (0.750, 24, 137, 247),
      (0.790, 24, 214, 230),
      (0.825, 41, 231, 147),
      (0.855, 109, 226, 72),
      (0.885, 213, 226, 46),
      (0.910, 250, 225, 57),
      (0.932, 252, 160, 57),
      (0.950, 247, 83, 91),
      (0.966, 232, 58, 168),
      (0.980, 172, 58, 226),
      (0.990, 74, 112, 245),
      (1.000, 236, 248, 252),
    ],
  };
}

/// 画素の色を指定方式で減色する（モザイク化は行わない、色のみの処理）。
/// ドット絵フィルター（[FilterEngine.applyPixelate]がモザイク化と組み合わせて
/// 使う）と、ブラシのピクセルモード（ストローク確定直後、タッチした範囲
/// だけに適用する。canvas_area.dart参照）の両方から共用する、トップレベル
/// の純粋関数。
///
/// - [PixelColorMode.none]：何もしない（元の色をそのまま返す）。
/// - [PixelColorMode.count]：共通[PixelArtEngine]の減色規則で、生成色を
///   [colorLevels]以下へ制限する。
/// - [PixelColorMode.explicit] / [PixelColorMode.palette]：[paletteColors]
///   （ARGB int）のうち最も近い色（RGB二乗距離）へ各画素をスナップする。
///   パレット選択（palette）は選んだ瞬間にexplicitへ解決されるため
///   （UI層でパレットの色をpaletteColorsとして渡す）、本関数の時点では
///   両者を区別せず同じロジックで扱う。[paletteColors]が空の場合は何もしない。
/// 透明画素（alpha=0）は常にスキップする（トーン等と同様、地の色を
/// 荒らさないため）。
Uint8List quantizeColors(
  Uint8List data, {
  required PixelColorMode colorMode,
  int colorLevels = 6,
  List<int> paletteColors = const [],
}) {
  if (data.isEmpty) return Uint8List.fromList(data);
  // Brush pixel mode already rasterizes at one canvas pixel per sample. Route
  // its color policy through the same PixelArtEngine contract as filter/stamp
  // pixelization, with pixelSize=1 so geometry is left untouched.
  final pixelCount = data.length ~/ 4;
  return const PixelArtEngine().convert(
    data,
    pixelCount,
    1,
    pixelSize: 1,
    colorMode: colorMode,
    colorLevels: colorLevels,
    paletteColors: paletteColors,
    squareBlocks: false,
  );
}

/// `value.round().clamp(0, 255)` for a finite [value], without the native
/// call [double.round] makes (the same integer).
@pragma('vm:prefer-inline')
int _byteOf(double value) {
  final v = roundHalfAway(value);
  return v < 0 ? 0 : (v > 255 ? 255 : v);
}

/// `value.clamp(0, 255)` for a [value] that is not NaN, as a double (the
/// same number).
@pragma('vm:prefer-inline')
double _channelRange(double value) =>
    value < 0 ? 0.0 : (value > 255 ? 255.0 : value);

/// Decoded custom-scatter sprites, keyed by their base64 PNG. Only the
/// last few are kept; decoding is the expensive part, drawing is not.
final Map<String, (Uint8List, int, int)?> _scatterSpriteCache = {};

(Uint8List, int, int)? _scatterSprite(String? base64Png) {
  if (base64Png == null || base64Png.isEmpty) return null;
  if (_scatterSpriteCache.containsKey(base64Png)) {
    return _scatterSpriteCache[base64Png];
  }
  (Uint8List, int, int)? decoded;
  try {
    // The stored picture is at most 256 px; anything far larger (a
    // hand-edited file) is refused from its header, before a full decode
    // allocates its bitmap on every preview frame.
    if (base64Png.length > 4 * 1024 * 1024) {
      throw const FormatException('Scatter picture too large');
    }
    final bytes = base64Decode(base64Png);
    final info = img.findDecoderForData(bytes)?.startDecode(bytes);
    if (info == null ||
        info.width <= 0 ||
        info.height <= 0 ||
        info.width > 1024 ||
        info.height > 1024) {
      throw const FormatException('Scatter picture size out of range');
    }
    final image = img.decodeImage(bytes);
    if (image != null && image.width > 0 && image.height > 0) {
      final rgba = image.convert(numChannels: 4);
      final out = Uint8List(rgba.width * rgba.height * 4);
      var i = 0;
      for (final pixel in rgba) {
        final a = pixel.a.toInt().clamp(0, 255);
        out[i] = (pixel.r.toInt().clamp(0, 255) * a + 127) ~/ 255;
        out[i + 1] = (pixel.g.toInt().clamp(0, 255) * a + 127) ~/ 255;
        out[i + 2] = (pixel.b.toInt().clamp(0, 255) * a + 127) ~/ 255;
        out[i + 3] = a;
        i += 4;
      }
      decoded = (out, rgba.width, rgba.height);
    }
  } catch (_) {
    decoded = null;
  }
  if (_scatterSpriteCache.length >= 4) _scatterSpriteCache.clear();
  _scatterSpriteCache[base64Png] = decoded;
  return decoded;
}

/// Match pixels to a target luminance while retaining their RGB chroma
/// direction as far as the sRGB gamut allows. [targetLuminance] is the
/// grey value (0 to 255) whose luma — measured with the Rec.2020 weights
/// on the sRGB-encoded channels, the brightness a colour has when turned
/// black and white — every pixel is aligned to; [saturation] (-100 to
/// 100) scales the chroma vector before gamut compression, so the aligned
/// luminance is kept either way. Alpha and transparent pixels are
/// unchanged.
Uint8List applyValueFilter(
  Uint8List premultipliedRgba, {
  required double targetLuminance,
  double amount = 100,
  double saturation = 0,
}) {
  final mix = (amount / 100).clamp(0.0, 1.0).toDouble();
  if (mix <= 0) return Uint8List.fromList(premultipliedRgba);
  final targetY = targetLuminance.round().clamp(0, 255).toDouble();
  final chromaFactor = 1 + saturation.clamp(-100, 100) / 100;

  return onStraightColour(premultipliedRgba, (straight) {
    final out = Uint8List.fromList(straight);
    for (var i = 0; i + 3 < straight.length; i += 4) {
      if (straight[i + 3] == 0) continue;
      final r = straight[i].toDouble();
      final g = straight[i + 1].toDouble();
      final b = straight[i + 2].toDouble();
      final y = 0.2627 * r + 0.678 * g + 0.0593 * b;
      final dr = (r - y) * chromaFactor;
      final dg = (g - y) * chromaFactor;
      final db = (b - y) * chromaFactor;

      // Retain the chroma vector's direction. Compress chroma only when
      // required to fit the requested luminance inside sRGB. Because the
      // Rec.2020 weights sum to 1, the mapped colour keeps luma targetY.
      var chromaScale = 1.0;
      for (final delta in [dr, dg, db]) {
        if (delta > 1e-12) {
          chromaScale = math.min(chromaScale, (255 - targetY) / delta);
        } else if (delta < -1e-12) {
          chromaScale = math.min(chromaScale, targetY / -delta);
        }
      }
      chromaScale = chromaScale.clamp(0.0, 1.0).toDouble();
      int channel(double original, double delta) =>
          (original + (targetY + delta * chromaScale - original) * mix)
              .round()
              .clamp(0, 255)
              .toInt();
      out[i] = channel(r, dr);
      out[i + 1] = channel(g, dg);
      out[i + 2] = channel(b, db);
    }
    return out;
  });
}

class FilterEngine {
  /// タイムラインの演出フィルター一覧を、[frameIndex]が範囲内かつ有効なものだけ、
  /// タイムライン上の並び順（[effects]の順）に適用する。
  Uint8List applyEffectFilters(
    Uint8List data,
    int width,
    int height,
    List<EffectFilterInstance> effects,
    int frameIndex,
  ) {
    var result = data;
    for (final raw in effects) {
      if (!raw.enabled ||
          frameIndex < raw.startFrame ||
          frameIndex > raw.endFrame) {
        continue;
      }
      // 値キーフレームがあれば、このフレームの値へ解決してから適用する
      // （プレビューも書き出しもこの経路を通る）。
      final e = raw.atFrame(frameIndex);
      result = switch (e.type) {
        // Legacy fade entries keep their original full-range behaviour.
        EffectFilterType.fade => () {
          final along = e.endFrame > e.startFrame
              ? (frameIndex - e.startFrame) / (e.endFrame - e.startFrame)
              : 1.0;
          return applyFade(
            result,
            width,
            height,
            e.fadeColor,
            e.fadeIn ? 1 - along : along,
          );
        }(),
        // Fade-in: begin with the chosen colour, then reveal the picture over
        // param1 frames. The effect remains active for the whole selected
        // frame range after the fade has finished.
        EffectFilterType.fadeIn => () {
          final rangeLength = e.endFrame - e.startFrame + 1;
          final fadeLength = e.param1.round().clamp(1, rangeLength).toInt();
          final progress = fadeLength <= 1
              ? 1.0
              : ((frameIndex - e.startFrame) / (fadeLength - 1)).clamp(
                  0.0,
                  1.0,
                );
          return applyFade(result, width, height, e.fadeColor, 1 - progress);
        }(),
        // Fade-out: keep the picture unchanged until the last param1 frames,
        // then transition to the chosen colour.
        EffectFilterType.fadeOut => () {
          final rangeLength = e.endFrame - e.startFrame + 1;
          final fadeLength = e.param1.round().clamp(1, rangeLength).toInt();
          final fadeStart = e.endFrame - fadeLength + 1;
          final progress = fadeLength <= 1
              ? 1.0
              : ((frameIndex - fadeStart) / (fadeLength - 1)).clamp(0.0, 1.0);
          return applyFade(result, width, height, e.fadeColor, progress);
        }(),
        EffectFilterType.gaussianBlur => applyGaussianBlur(
          result,
          width,
          height,
          e.param1,
        ),
        EffectFilterType.lensBlur => applyLensBlur(
          result,
          width,
          height,
          e.param1,
        ),
        EffectFilterType.mosaic => applyMosaic(
          result,
          width,
          height,
          e.param1.round(),
        ),
        EffectFilterType.chromaticAberration => applyChromaticAberration(
          result,
          width,
          height,
          e.param1,
          0,
        ),
        EffectFilterType.noise => applyNoise(
          result,
          width,
          height,
          (e.param1 / 20).clamp(0.0, 1.0),
          NoiseType.gaussian,
        ),
        EffectFilterType.sepia => applySepia(
          result,
          width,
          height,
          (e.param1 / 20).clamp(0.0, 1.0),
        ),
        // 単色化：param1=混合量（0〜20相当を0.0〜1.0へ換算）、
        // fadeColor（他の演出フィルターと共用のColorスロットを流用）=単色化する色。
        EffectFilterType.monochrome => applyMonochrome(
          result,
          width,
          height,
          (e.param1 / 20).clamp(0.0, 1.0),
          targetColor: e.fadeColor.toARGB32(),
        ),
        // 色調調整：param1=彩度、param2=明度、param3=コントラスト、
        // param4=バリュー（いずれも-100〜100）。バリューを足す前に保存した
        // 効果はparam4が既定の0で、従来と同じ絵になる。
        EffectFilterType.colorAdjust => applyColorAdjust(
          result,
          width,
          height,
          saturation: e.param1,
          brightness: e.param2,
          contrast: e.param3,
          value: e.param4,
        ),
        // 二値化：param1=閾値（0〜255）。
        EffectFilterType.threshold => applyThreshold(
          result,
          width,
          height,
          e.param1,
        ),
        EffectFilterType.animeStyle => applyAnimeStyle(
          result,
          width,
          height,
          strength: e.param1,
          colorCount: 6,
          edgeStrength: (e.param1 / 20).clamp(0.0, 1.0),
        ),
        EffectFilterType.retroAnime => applyRetroAnime(
          result,
          width,
          height,
          (e.param1 / 20 * 100).clamp(0.0, 100.0),
        ),
        EffectFilterType.crt => applyCrt(
          result,
          width,
          height,
          (e.param1 / 20 * 100).clamp(0.0, 100.0),
        ),
        // 動くノイズ：param1=強度（1〜20）、param2=量（1〜100%）、param3=粒の
        // 大きさ（1〜8）、param4=種類（AnimatedNoiseKind。0＝フィルムの粒で、
        // 種類を足す前に保存した効果と同じ絵）。
        EffectFilterType.animatedNoise => switch (AnimatedNoiseKind.fromParam(
          e.param4,
        )) {
          AnimatedNoiseKind.filmGrain => applyAnimatedNoise(
            result,
            width,
            height,
            frameIndex,
            strength: (e.param1 / 20).clamp(0.0, 1.0),
            amount: (e.param2 / 100).clamp(0.0, 1.0),
            size: e.param3.round().clamp(1, 8),
          ),
          final kind => MotionEffects.noise(
            result,
            width,
            height,
            frameIndex,
            kind: kind,
            strength: (e.param1 / 20).clamp(0.0, 1.0),
            amount: (e.param2 / 100).clamp(0.0, 1.0),
            size: e.param3.round().clamp(1, 8),
            seed: VhsNoiseEngine.seedFromString(e.id),
          ),
        },
        EffectFilterType.rain => applyRain(
          result,
          width,
          height,
          frameIndex,
          intensity: e.param1.round().clamp(1, 20),
          speed: e.param2,
          size: e.param3,
          windAngleDeg: e.param4,
        ),
        // 霧：param1=濃さ、param2=速さ、param3=霧の大きさ、param5=下に溜める
        // （いずれも0〜100）、param4=流れる向き（度、0＝右・90＝下）、
        // fadeColor=霧の色。
        EffectFilterType.fog => MotionEffects.fog(
          result,
          width,
          height,
          frameIndex,
          density: e.param1,
          speed: e.param2,
          size: e.param3,
          direction: e.param4,
          ground: e.param5,
          color: e.fadeColor.toARGB32(),
          seed: VhsNoiseEngine.seedFromString(e.id),
        ),
        // 雪・花びら・紙吹雪：param1=降る量（1〜20）、param2=速さ（1〜40）、
        // param3=粒の大きさ（1〜10）、param4=風向き（-60〜60度）、
        // param5=降るもの（FallingKind）、fadeColor=雪・花びらの色。
        EffectFilterType.snow => MotionEffects.falling(
          result,
          width,
          height,
          frameIndex,
          kind: FallingKind.fromParam(e.param5),
          amount: e.param1,
          speed: e.param2,
          size: e.param3,
          windDeg: e.param4,
          color: e.fadeColor.toARGB32(),
          seed: VhsNoiseEngine.seedFromString(e.id),
        ),
        // 光の粒：param1=量（1〜20）、param2=速さ（0〜100）、param3=粒の大きさ
        // （1〜20）、param4=きらめき（0〜100）、fadeColor=光の色。
        EffectFilterType.sparkle => MotionEffects.sparkle(
          result,
          width,
          height,
          frameIndex,
          amount: e.param1,
          speed: e.param2,
          size: e.param3,
          twinkle: e.param4,
          color: e.fadeColor.toARGB32(),
          seed: VhsNoiseEngine.seedFromString(e.id),
        ),
        // 陽炎：param1=強度、param2=速さ、param3=揺れの細かさ、param4=かかる
        // 高さ（下から、いずれも0〜100）。
        EffectFilterType.heatHaze => MotionEffects.heatHaze(
          result,
          width,
          height,
          frameIndex,
          strength: e.param1,
          speed: e.param2,
          fineness: e.param3,
          range: e.param4,
          seed: VhsNoiseEngine.seedFromString(e.id),
        ),
        EffectFilterType.fisheye => applyFisheye(
          result,
          width,
          height,
          (e.param1 / 20 * 100).clamp(0.0, 100.0),
        ),
        // ドット絵：param1=モザイクブロックサイズ（1〜64px）、
        // param2=色数（2〜32）。スタンプのピクセルモードと同じ
        // applyPixelateを使う。
        EffectFilterType.pixelate => applyPixelate(
          result,
          width,
          height,
          mosaicSize: e.param1.round().clamp(1, kPixelArtMaxBlockSize),
          colorMode: e.pixelColorMode,
          colorLevels: e.param2.round().clamp(1, 256),
          paletteColors: e.pixelExplicitColors,
          dither: e.pixelDither,
        ),
        // オーロラホログラム：param1=フィルター強度（0〜100）、
        // param2=明度、param3=彩度（いずれも-100〜100）、
        // param4=配色プリセットのインデックス（AuroraHologramPreset.values）。
        // 「自動立体」はhologramAutoRelief（既定オフ）。
        EffectFilterType.auroraHologram => applyAuroraHologram(
          result,
          width,
          height,
          strength: e.param1,
          brightness: e.param2,
          saturation: e.param3,
          preset:
              AuroraHologramPreset.values[e.param4.round().clamp(
                0,
                AuroraHologramPreset.values.length - 1,
              )],
          keepLines: true,
          autoRelief: e.hologramAutoRelief,
        ),
        // 墨溜まり：param1=範囲(px)、param2=鋭角中央の太さ(px)、
        // fadeColorスロットを色として共用する。演出フィルターでは
        // レイヤー追加を行わず、フレーム合成結果へ非破壊で重ねる。
        EffectFilterType.inkPool => applyInkPoolComposite(
          result,
          width,
          height,
          color: e.fadeColor.toARGB32(),
          rangePx: e.param1,
          centerWidthPx: e.param2,
        ),
        EffectFilterType.vhsNoise => VhsNoiseEngine.apply(
          result,
          width,
          height,
          noiseStrength: e.param1,
          scanlineStrength: e.param2,
          colorBleed: e.param3,
          tracking: e.param4,
          seed: VhsNoiseEngine.seedFromString(e.id),
          frameIndex: frameIndex,
        ),
        // トーンカーブ：param1=プリセット（ToneCurvePreset.values）、
        // param2=強さ（0〜100%、元の色との混ぜ具合）。
        EffectFilterType.toneCurve => _mixWith(
          result,
          applyToneCurve(
            result,
            width,
            height,
            toneCurvePoints(
              ToneCurvePreset.values[e.param1.round().clamp(
                0,
                ToneCurvePreset.values.length - 1,
              )],
            ),
          ),
          (e.param2 / 100).clamp(0.0, 1.0),
        ),
        // レベル補正：param1=入力の黒、param2=入力の白、param3=ガンマ、
        // param4=出力の黒、param5=出力の白。
        EffectFilterType.levels => applyLevels(
          result,
          width,
          height,
          inputBlack: e.param1.round().clamp(0, 254),
          inputWhite: e.param2.round().clamp(
            e.param1.round().clamp(0, 254) + 1,
            255,
          ),
          inputGamma: e.param3.clamp(0.1, 9.99),
          outputBlack: _byteOf(e.param4),
          outputWhite: _byteOf(e.param5),
        ),
        // シャープ：param1=強さ（0〜100）。
        EffectFilterType.sharpen => applySharpen(
          result,
          width,
          height,
          e.param1,
        ),
        // アンシャープマスク：param1=ぼかし半径（1〜20）、param2=量（0〜3）。
        EffectFilterType.unsharpMask => applyUnsharpMask(
          result,
          width,
          height,
          e.param1.clamp(1.0, 20.0),
          e.param2.clamp(0.0, 3.0),
        ),
        // 周辺減光：param1=範囲（0〜100%）、param2=濃さ（0〜100）、
        // fadeColor=減光の色。
        EffectFilterType.vignette => applyVignette(
          result,
          width,
          height,
          e.param2,
          color: e.fadeColor.toARGB32(),
          range: e.param1,
        ),
        // 水彩境界：param1=範囲（px）、param2=縁の濃さ、param4=ぼかし幅（px）、
        // param5=色の境目にも付ける（0.5以上で入）。縁に色を溜めるだけで、
        // 内側は変えない。param3（以前の透明度の影響）は古い保存を読めるよう
        // 残すが使わない。
        EffectFilterType.watercolorBorder => applyWatercolorBorder(
          result,
          width,
          height,
          range: e.param1,
          darkenEffect: e.param2,
          blur: e.param4,
          colorEdges: e.param5 >= 0.5,
        ),
        // モニター風：param1=画素の大きさ、param2=見る距離、param3=発光、
        // param4=周辺減光、param5=ちらつき（いずれも0〜100）。ちらつきの帯と
        // 明るさはフレームの番号だけで決まる。
        EffectFilterType.monitor => MonitorScreenEngine.apply(
          result,
          width,
          height,
          size: e.param1,
          distance: e.param2,
          glow: e.param3,
          vignette: e.param4,
          flicker: e.param5,
          frameIndex: frameIndex,
        ),
        EffectFilterType.customScatter => () {
          final sc = e.scatter;
          final sprite = _scatterSprite(sc.imageBase64);
          return MotionEffects.customScatter(
            result,
            width,
            height,
            frameIndex - e.startFrame,
            sprite: sprite?.$1,
            spriteWidth: sprite?.$2 ?? 0,
            spriteHeight: sprite?.$3 ?? 0,
            color: e.fadeColor.toARGB32(),
            seed:
                VhsNoiseEngine.seedFromString(e.id) +
                (sc.seed.isFinite ? sc.seed : 0)
                        .clamp(-1000000, 1000000)
                        .round() *
                    7919,
            density: sc.density,
            // Each motion ingredient has an ON/OFF beside its slider;
            // off keeps the slider value stored but draws without it.
            // Travel off also stops gravity and wind, so copies move
            // only in place (sway, twinkle, spin).
            speed: sc.moveOn ? sc.speed : 0,
            randomness: sc.randomnessOn ? sc.randomness : 0,
            twinkle: sc.twinkleOn ? sc.twinkle : 0,
            twinkleSpeed: sc.twinkleSpeed,
            sway: sc.swayOn ? sc.sway : 0,
            directionDeg: sc.direction,
            size: sc.size,
            sizeVariation: sc.sizeVariationOn ? sc.sizeVariation : 0,
            rotationDeg: sc.rotation,
            rotationSpeed: sc.rotationOn ? sc.rotationSpeed : 0,
            opacity: sc.opacity,
            areaWidth: sc.areaOn ? sc.areaWidth : 100,
            areaHeight: sc.areaOn ? sc.areaHeight : 100,
            areaCenterX: sc.areaOn ? sc.areaCenterX : 50,
            areaCenterY: sc.areaOn ? sc.areaCenterY : 50,
            lifetime: sc.lifetimeOn ? sc.lifetime : 0,
            gravity: sc.moveOn && sc.gravityOn ? sc.gravity : 0,
            wind: sc.moveOn && sc.windOn ? sc.wind : 0,
            hueShift: sc.hueOn ? sc.hueShift : 0,
            colorVariation: sc.hueOn ? sc.colorVariation : 0,
            flipRandom: sc.flipRandom >= 0.5,
            blendAdd: sc.blendAdd >= 0.5,
          );
        }(),
      };
    }
    return result;
  }

  /// [filtered] mixed back towards [original] so only [amount] (0 to 1) of
  /// the change is kept.
  Uint8List _mixWith(Uint8List original, Uint8List filtered, double amount) {
    if (amount >= 1) return filtered;
    final out = Uint8List(original.length);
    for (var i = 0; i < original.length; i++) {
      out[i] = (original[i] + (filtered[i] - original[i]) * amount).round();
    }
    return out;
  }

  /// Gaussian blur of radius [strength] px (1..[kMaxBlurRadius]). All four
  /// premultiplied channels are blurred, so the blur spreads out of the
  /// drawn shape into the transparent pixels around it as far as it eats
  /// into it. Radii up to 20 use the exact kernel; larger ones three box
  /// passes (the usual fast approximation), which keeps the cost flat.
  Uint8List applyGaussianBlur(
    Uint8List data,
    int width,
    int height,
    double strength,
  ) {
    // A fractional radius keeps its fraction in the kernel's sigma: scaled
    // previews pass radii like 1.32, and rounding that to 1 (sigma 1/3, a
    // near-identity kernel) made an unsharp mask's sample picture look
    // untouched. Integer radii are unchanged.
    final radius = strength.ceil().clamp(1, kMaxBlurRadius);
    if (radius > 20) {
      return _boxGaussian(data, width, height, strength / 3.0);
    }
    final kernel = _gaussianKernel(radius, sigma: strength / 3.0);
    final tmp = _convolveH(data, width, height, kernel);
    return _convolveV(tmp, width, height, kernel);
  }

  /// A Gaussian blur of standard deviation [sigma] px, the way most painting
  /// apps measure a Gaussian blur's size ([applyGaussianBlur]'s strength is
  /// three times it).
  Uint8List applyGaussianBlurSigma(
    Uint8List data,
    int width,
    int height,
    double sigma,
  ) {
    if (sigma <= 0) return Uint8List.fromList(data);
    return sigma * 3 <= 20
        ? applyGaussianBlur(data, width, height, sigma * 3)
        : _boxGaussian(data, width, height, sigma);
  }

  /// A Gaussian of [sigma] approximated by three box blurs.
  Uint8List _boxGaussian(Uint8List data, int width, int height, double sigma) {
    // Box widths whose three passes match the Gaussian's variance.
    const n = 3;
    final ideal = math.sqrt(12 * sigma * sigma / n + 1);
    var lower = ideal.floor();
    if (lower.isEven) lower--;
    final upper = lower + 2;
    final m =
        ((12 * sigma * sigma - n * lower * lower - 4 * n * lower - 3 * n) /
                (-4 * lower - 4))
            .round();
    var out = data;
    for (var i = 0; i < n; i++) {
      final r = ((i < m ? lower : upper) - 1) ~/ 2;
      out = _boxPass(out, width, height, r, horizontal: true);
      out = _boxPass(out, width, height, r, horizontal: false);
    }
    return out;
  }

  /// One running-sum box blur of radius [r] along rows or columns (edges
  /// extend the outermost pixel, as the exact kernel does). The sums are
  /// whole numbers, so the columns are summed side by side a row at a time
  /// (reading the picture in order) with the same totals.
  Uint8List _boxPass(
    Uint8List data,
    int width,
    int height,
    int r, {
    required bool horizontal,
  }) {
    if (r <= 0) return Uint8List.fromList(data);
    final out = Uint8List(data.length);
    final window = 2 * r + 1;
    // Each possible sum's rounded average, worked out once.
    final average = Uint8List(255 * window + 1);
    for (var sum = 0; sum < average.length; sum++) {
      average[sum] = roundHalfAway(sum / window);
    }
    if (horizontal) {
      for (var y = 0; y < height; y++) {
        final base = y * width * 4;
        var s0 = 0, s1 = 0, s2 = 0, s3 = 0;
        for (var k = -r; k <= r; k++) {
          final at = base + (k < 0 ? 0 : (k > width - 1 ? width - 1 : k)) * 4;
          s0 += data[at];
          s1 += data[at + 1];
          s2 += data[at + 2];
          s3 += data[at + 3];
        }
        for (var x = 0; x < width; x++) {
          final o = base + x * 4;
          out[o] = average[s0];
          out[o + 1] = average[s1];
          out[o + 2] = average[s2];
          out[o + 3] = average[s3];
          final into =
              base + (x + r + 1 > width - 1 ? width - 1 : x + r + 1) * 4;
          final from = base + (x - r < 0 ? 0 : x - r) * 4;
          s0 += data[into] - data[from];
          s1 += data[into + 1] - data[from + 1];
          s2 += data[into + 2] - data[from + 2];
          s3 += data[into + 3] - data[from + 3];
        }
      }
      return out;
    }
    final stride = width * 4;
    final sums = Int32List(stride);
    for (var k = -r; k <= r; k++) {
      final row = (k < 0 ? 0 : (k > height - 1 ? height - 1 : k)) * stride;
      for (var i = 0; i < stride; i++) {
        sums[i] += data[row + i];
      }
    }
    for (var y = 0; y < height; y++) {
      final row = y * stride;
      final into = (y + r + 1 > height - 1 ? height - 1 : y + r + 1) * stride;
      final from = (y - r < 0 ? 0 : y - r) * stride;
      for (var i = 0; i < stride; i++) {
        out[row + i] = average[sums[i]];
        sums[i] += data[into + i] - data[from + i];
      }
    }
    return out;
  }

  /// シャープ化：3x3の固定小カーネルによる畳み込み（負荷はガウスぼかし
  /// 半径1回分よりさらに軽い）。[strength]は0〜100（%）で、カーネルの
  /// かかり具合を調整する。中心画素の重みを上げ、上下左右の重みを下げる
  /// 古典的なシャープカーネルの応用。アルファは変化させない（線画の輪郭を
  /// 崩さないため）。
  Uint8List applySharpen(
    Uint8List data,
    int width,
    int height,
    double strength,
  ) {
    final amount = (strength / 100.0).clamp(0.0, 2.0);
    if (amount <= 0) return Uint8List.fromList(data);
    final result = Uint8List.fromList(data);
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final idx = (y * width + x) * 4;
        if (data[idx + 3] == 0) continue;
        for (int c = 0; c < 3; c++) {
          final center = data[idx + c];
          double sum = 0;
          int n = 0;
          if (y > 0) {
            sum += data[((y - 1) * width + x) * 4 + c];
            n++;
          }
          if (y < height - 1) {
            sum += data[((y + 1) * width + x) * 4 + c];
            n++;
          }
          if (x > 0) {
            sum += data[(y * width + x - 1) * 4 + c];
            n++;
          }
          if (x < width - 1) {
            sum += data[(y * width + x + 1) * 4 + c];
            n++;
          }
          final neighborAvg = n > 0 ? sum / n : center.toDouble();
          final sharpened = center + amount * (center - neighborAvg);
          result[idx + c] = _byteOf(sharpened);
        }
      }
    }
    return clampChannelsToAlpha(result);
  }

  /// アンシャープマスク：元画像からガウスぼかし版を引いた差分（＝輪郭付近の
  /// 高周波成分）を[amount]倍して元画像へ加算する、写真編集ソフトでも定番の
  /// シャープ化手法。内部で使うガウスぼかしは既存のapplyGaussianBlurと同じ
  /// 実装のため、負荷はガウスぼかしフィルター1回分＋差分計算のみで軽い。
  /// [radiusStrength]はぼかし半径（px、1〜20。gaussianBlurと同じ意味）、
  /// [amount]はかかり具合（0.0〜3.0程度、既定1.0）。
  Uint8List applyUnsharpMask(
    Uint8List data,
    int width,
    int height,
    double radiusStrength,
    double amount,
  ) {
    final blurred = applyGaussianBlur(data, width, height, radiusStrength);
    final result = Uint8List.fromList(data);
    for (int i = 0; i < data.length; i += 4) {
      if (data[i + 3] == 0) continue;
      for (int c = 0; c < 3; c++) {
        final orig = data[i + c];
        final blur = blurred[i + c];
        final sharpened = orig + amount * (orig - blur);
        result[i + c] = _byteOf(sharpened);
      }
    }
    return clampChannelsToAlpha(result);
  }

  /// Lens blur (bokeh) of radius [strength] px (1..[kMaxBlurRadius]): each
  /// pixel takes the average over a disc, like an out-of-focus lens, and
  /// brighter pixels count for more, so highlights open into round bright
  /// discs instead of melting away as in [applyGaussianBlur]. Like it, it
  /// spreads into the transparent pixels around the drawing, as far out as
  /// in: the opacity is a plain average over the disc, and only the colour
  /// is weighted by brightness (transparent pixels add no colour, so they
  /// do not count as black). Each row of
  /// the disc is summed from running row totals, so the cost grows with the
  /// radius, not with its square.
  Uint8List applyLensBlur(
    Uint8List data,
    int width,
    int height,
    double strength,
  ) {
    final radius = strength.round().clamp(1, kMaxBlurRadius);
    final pixels = width * height;
    // Weight 1 for black up to 16 for white (the colour's own luma, before
    // its opacity, to the 4th power).
    final weight = Int32List(pixels);
    for (var p = 0; p < pixels; p++) {
      final i = p * 4;
      final alpha = data[i + 3];
      if (alpha == 0) {
        weight[p] = 1;
        continue;
      }
      final luma = (data[i] * 77 + data[i + 1] * 150 + data[i + 2] * 29) >> 8;
      final t = (luma / alpha).clamp(0.0, 1.0);
      weight[p] = 1 + (15 * t * t * t * t).round();
    }
    final rowLength = width + 1;
    final ring = 2 * radius + 1;
    // Running totals along each of the last [ring] rows: weight × each
    // premultiplied colour channel, weight × opacity, and opacity, five to
    // a column.
    final totals = Int32List(ring * rowLength * 5);
    void buildRow(int y) {
      var at = (y % ring) * rowLength * 5 + 5;
      var r = 0, g = 0, b = 0, wa = 0, a = 0;
      for (var x = 0; x < width; x++, at += 5) {
        final p = y * width + x;
        final i = p * 4;
        final wt = weight[p];
        r += data[i] * wt;
        g += data[i + 1] * wt;
        b += data[i + 2] * wt;
        wa += data[i + 3] * wt;
        a += data[i + 3];
        totals[at] = r;
        totals[at + 1] = g;
        totals[at + 2] = b;
        totals[at + 3] = wa;
        totals[at + 4] = a;
      }
    }

    final halfWidths = Int32List.fromList([
      for (var dy = -radius; dy <= radius; dy++)
        math.sqrt(radius * radius - dy * dy).floor(),
    ]);
    final slots = Int32List(ring);
    final result = Uint8List(data.length);
    var built = -1;
    for (var y = 0; y < height; y++) {
      final last = math.min(height - 1, y + radius);
      while (built < last) {
        built++;
        buildRow(built);
      }
      // The disc's rows inside the picture, and where their totals are.
      final dyFrom = y - radius < 0 ? -y : -radius;
      final dyTo = y + radius >= height ? height - 1 - y : radius;
      for (var dy = dyFrom; dy <= dyTo; dy++) {
        slots[dy + radius] = ((y + dy) % ring) * rowLength * 5;
      }
      for (var x = 0; x < width; x++) {
        // Whole numbers: the same sums in any order.
        var s0 = 0, s1 = 0, s2 = 0, s3 = 0, s4 = 0;
        var count = 0;
        for (var dy = dyFrom; dy <= dyTo; dy++) {
          final half = halfWidths[dy + radius];
          final x0 = x - half < 0 ? 0 : x - half;
          final x1 = x + half > width - 1 ? width - 1 : x + half;
          count += x1 - x0 + 1;
          final slot = slots[dy + radius];
          final hi = slot + (x1 + 1) * 5;
          final lo = slot + x0 * 5;
          s0 += totals[hi] - totals[lo];
          s1 += totals[hi + 1] - totals[lo + 1];
          s2 += totals[hi + 2] - totals[lo + 2];
          s3 += totals[hi + 3] - totals[lo + 3];
          s4 += totals[hi + 4] - totals[lo + 4];
        }
        final weightedAlpha = s3;
        if (weightedAlpha == 0 || count == 0) continue;
        final o = (y * width + x) * 4;
        final a = _byteOf(s4 / count);
        result[o + 3] = a;
        // The brightness-weighted straight colour, at the disc's opacity.
        final scale = a / weightedAlpha;
        result[o] = math.min(a, roundHalfAway(s0 * scale));
        result[o + 1] = math.min(a, roundHalfAway(s1 * scale));
        result[o + 2] = math.min(a, roundHalfAway(s2 * scale));
      }
    }
    return result;
  }

  Uint8List applyMosaic(Uint8List data, int width, int height, int mosaicSize) {
    // 1 leaves every pixel as it is.
    final size = mosaicSize.clamp(1, kPixelArtMaxBlockSize);
    final result = Uint8List.fromList(data);
    for (int y = 0; y < height; y += size) {
      for (int x = 0; x < width; x += size) {
        int r = 0, g = 0, b = 0, a = 0, count = 0;
        for (int dy = 0; dy < size && y + dy < height; dy++) {
          for (int dx = 0; dx < size && x + dx < width; dx++) {
            final idx = ((y + dy) * width + (x + dx)) * 4;
            r += data[idx];
            g += data[idx + 1];
            b += data[idx + 2];
            a += data[idx + 3];
            count++;
          }
        }
        if (count == 0) continue;
        final ar = (r / count).round();
        final ag = (g / count).round();
        final ab = (b / count).round();
        final aa = (a / count).round();
        for (int dy = 0; dy < size && y + dy < height; dy++) {
          for (int dx = 0; dx < size && x + dx < width; dx++) {
            final idx = ((y + dy) * width + (x + dx)) * 4;
            result[idx] = ar;
            result[idx + 1] = ag;
            result[idx + 2] = ab;
            result[idx + 3] = aa;
          }
        }
      }
    }
    return result;
  }

  /// 色収差（[strength]px、[direction]ラジアンの向き）。演出フィルター・
  /// ブラウン管が使う。向きと量を横・縦のずれに直して[applyChromaticShift]へ
  /// 渡す。
  Uint8List applyChromaticAberration(
    Uint8List data,
    int width,
    int height,
    double strength,
    double direction,
  ) {
    final shift = strength.clamp(1, 30).toDouble();
    return applyChromaticShift(
      data,
      width,
      height,
      shiftX: math.cos(direction) * shift,
      shiftY: math.sin(direction) * shift,
    );
  }

  /// Chromatic aberration: red is displaced one way and blue the other, green
  /// stays put. [shiftX]/[shiftY] move them sideways (canvas px); [radial]
  /// moves them apart along the line from the centre, by [radial] px at the
  /// corners and proportionally less inwards (a lens magnifying each colour
  /// slightly differently), so the centre stays sharp.
  ///
  /// Pixels are premultiplied, so each channel is sampled together with the
  /// alpha it was painted with and the result takes the strongest of them:
  /// the coloured fringes may extend past the shape's edge instead of being
  /// clipped to it, and stay valid premultiplied colours.
  Uint8List applyChromaticShift(
    Uint8List data,
    int width,
    int height, {
    double shiftX = 0,
    double shiftY = 0,
    double radial = 0,
  }) {
    if (width <= 0 || height <= 0) return Uint8List.fromList(data);
    if (shiftX == 0 && shiftY == 0 && radial == 0) {
      return Uint8List.fromList(data);
    }
    final cx = (width - 1) / 2.0, cy = (height - 1) / 2.0;
    final corner = math.max(1.0, math.sqrt(cx * cx + cy * cy));
    final perPixel = radial / corner;
    final result = Uint8List(data.length);
    final maxX = width - 1.0, maxY = height - 1.0;
    // Bilinear sample of one channel and of the alpha, clamped at the edges
    // so a picture that fills the canvas doesn't gain a dark border.
    var sampled = 0.0, sampledAlpha = 0.0;
    void sample(double x, double y, int channel) {
      final fx = x < 0.0 ? 0.0 : (x > maxX ? maxX : x);
      final fy = y < 0.0 ? 0.0 : (y > maxY ? maxY : y);
      final x0 = fx.floor(), y0 = fy.floor();
      final x1 = math.min(x0 + 1, width - 1), y1 = math.min(y0 + 1, height - 1);
      final tx = fx - x0, ty = fy - y0;
      final i00 = (y0 * width + x0) * 4, i10 = (y0 * width + x1) * 4;
      final i01 = (y1 * width + x0) * 4, i11 = (y1 * width + x1) * 4;
      var top =
          data[i00 + channel] * 1.0 * (1 - tx) + data[i10 + channel] * 1.0 * tx;
      var bottom =
          data[i01 + channel] * 1.0 * (1 - tx) + data[i11 + channel] * 1.0 * tx;
      sampled = top * (1 - ty) + bottom * ty;
      top = data[i00 + 3] * 1.0 * (1 - tx) + data[i10 + 3] * 1.0 * tx;
      bottom = data[i01 + 3] * 1.0 * (1 - tx) + data[i11 + 3] * 1.0 * tx;
      sampledAlpha = top * (1 - ty) + bottom * ty;
    }

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = (y * width + x) * 4;
        final dx = shiftX + (x - cx) * perPixel;
        final dy = shiftY + (y - cy) * perPixel;
        // Red appears moved by (dx, dy): read it from the opposite side.
        sample(x - dx, y - dy, 0);
        final red = sampled, redAlpha = sampledAlpha;
        sample(x + dx, y + dy, 2);
        final blue = sampled, blueAlpha = sampledAlpha;
        final alpha = math.max(
          data[i + 3] * 1.0,
          math.max(redAlpha, blueAlpha),
        );
        result[i] = _byteOf(red);
        result[i + 1] = data[i + 1];
        result[i + 2] = _byteOf(blue);
        result[i + 3] = _byteOf(alpha);
      }
    }
    return result;
  }

  /// 魚眼レンズ風の湾曲。中心を膨らませ、外側ほど圧縮して見せることで、
  /// 魚眼・広角レンズで撮影したような歪みを再現する。中心から各画素までの
  /// 距離（効く範囲の半径を1.0とする正規化距離）を[exponent]乗した位置から
  /// サンプリングする。[strength]（歪み）は-100〜100（%）で、正なら
  /// [exponent]が1より大きくなり、中心付近の画素ほど中心寄りから取られる
  /// ＝中心が膨らんで周辺が圧縮される魚眼（樽型）、負なら逆に中心がすぼまる
  /// （糸巻き型）。
  Uint8List applyFisheye(
    Uint8List data,
    int width,
    int height,
    double strength, {
    double radiusPercent = 100,
    double centerOffsetX = 0,
    double centerOffsetY = 0,
  }) {
    final amount = (strength / 100.0).clamp(-1.0, 1.0);
    if (amount == 0) return Uint8List.fromList(data);
    final exponent = amount > 0 ? 1.0 + amount * 1.5 : 1.0 + amount * 0.85;
    final cx = width / 2.0 + centerOffsetX;
    final cy = height / 2.0 + centerOffsetY;
    final maxCanvasR = math.sqrt(width * width + height * height) / 2.0;
    final maxR = math.max(
      1.0,
      maxCanvasR * (radiusPercent / 100.0).clamp(0.01, 1.0),
    );
    final result = Uint8List(data.length);
    // Whole pixels are copied as 32-bit words.
    final aligned = data.offsetInBytes % 4 == 0
        ? data
        : Uint8List.fromList(data);
    final from = aligned.buffer.asUint32List(
      aligned.offsetInBytes,
      aligned.length ~/ 4,
    );
    final to = result.buffer.asUint32List(0, result.length ~/ 4);
    // The source of a pixel is the centre plus its offset scaled by
    // newR / r (what the angle's cosine and sine come to), the quick way;
    // only a source that comes nearer than [margin] to the middle between
    // two pixels (where the quick way could round to the other one) is
    // worked out with the angle, the way the filter is defined.
    final margin =
        debugFisheyeMargin * (cx.abs() + cy.abs() + maxR + width + height);
    // The pixel mirrored across the centre column (and the row mirrored
    // across the centre row) has the same distance, and so the same power,
    // when the centre falls on a whole or half pixel.
    final rowR = Float64List(width);
    final rowPower = Float64List(width);
    final twiceCx = 2 * cx, twiceCy = 2 * cy;
    final columnsMirror =
        twiceCx == twiceCx.roundToDouble() && twiceCx.abs() < 1e9;
    final rowsMirror =
        twiceCy == twiceCy.roundToDouble() && twiceCy.abs() < 1e9;
    final columnSum = columnsMirror ? twiceCx.toInt() : 0;
    final rowSum = rowsMirror ? twiceCy.toInt() : 0;
    final lastX = width - 1, lastY = height - 1;
    for (int y = 0; y < height; y++) {
      final pair = rowSum - y;
      final ny = (y - cy) / maxR;
      final pairNy = (pair - cy) / maxR;
      final mirrors = rowsMirror && pairNy == -ny;
      // Done along with the row it mirrors.
      if (mirrors && pair >= 0 && pair < y) continue;
      final rows = mirrors && pair > y && pair < height ? 2 : 1;
      for (int x = 0; x < width; x++) {
        final nx = (x - cx) / maxR;
        final r = math.sqrt(nx * nx + ny * ny);
        rowR[x] = r;
        if (r > 1.0) {
          to[y * width + x] = from[y * width + x];
          if (rows == 2) to[pair * width + x] = from[pair * width + x];
          continue;
        }
        var newR = 0.0;
        if (r > 1e-6) {
          final mirror = columnSum - x;
          if (columnsMirror && mirror >= 0 && mirror < x && rowR[mirror] == r) {
            newR = rowPower[mirror];
          } else {
            newR = math.pow(r, exponent).toDouble();
          }
          rowPower[x] = newR;
        }
        final scale = r > 1e-6 ? newR * maxR / r : 0.0;
        for (var row = 0; row < rows; row++) {
          final atY = row == 0 ? y : pair;
          final atNy = row == 0 ? ny : pairNy;
          double srcX, srcY;
          if (r <= 1e-6) {
            srcX = cx;
            srcY = cy;
          } else {
            srcX = cx + nx * scale;
            srcY = cy + atNy * scale;
            final fx = srcX - srcX.floorToDouble() - .5;
            final fy = srcY - srcY.floorToDouble() - .5;
            if (!(fx > margin || fx < -margin) ||
                !(fy > margin || fy < -margin)) {
              final theta = math.atan2(atNy, nx);
              srcX = cx + math.cos(theta) * newR * maxR;
              srcY = cy + math.sin(theta) * newR * maxR;
            }
          }
          var sx = roundHalfAway(srcX);
          if (sx < 0) sx = 0;
          if (sx > lastX) sx = lastX;
          var sy = roundHalfAway(srcY);
          if (sy < 0) sy = 0;
          if (sy > lastY) sy = lastY;
          to[atY * width + x] = from[sy * width + sx];
        }
      }
    }
    return result;
  }

  /// Tests only: how near, as a share of the size of the coordinates, a
  /// fisheye source may come to the middle between two pixels before it is
  /// worked out with the angle instead of the quick way.
  static double debugFisheyeMargin = 1e-9;

  /// 眼鏡断層フィルター：塗った範囲（[maskData]、眼鏡のレンズ部分）を、
  /// 度の強い眼鏡のレンズ越しに見たように写す。[maskData]は[data]と同じ
  /// 大きさのrawRgbaで、アルファ0の画素は対象外。null・全画素透明なら
  /// 何もしない。
  ///
  /// 本物のレンズと同じく、レンズ越しの景色は**レンズの中心を基準に一様に**
  /// 縮む（凹レンズ＝近視用、[strength]が負）か、膨らむ（凸レンズ＝遠視用、
  /// 正）だけで、渦のように吸い込まれる歪みにはならない。縮んだ分レンズの
  /// 縁の外側の景色がレンズ内に入り込むので、顔の輪郭がレンズの縁で内側へ
  /// ずれる「断層」になる。縁へ行くほど少しだけ倍率が変わる（凹レンズの
  /// 樽型・凸レンズの糸巻き型の歪み）。
  ///
  /// マスクを4連結の連結成分（＝レンズ1枚）ごとに分け、各成分の重心
  /// （＋[centerOffsetX]・[centerOffsetY]）をレンズの中心とする。
  /// [strength]は-100〜100で、倍率は中心で1＋strength/400（-100で0.75倍、
  /// -50で約0.88倍＝強度近視の眼鏡程度）。マスクの縁が半透明の画素は、
  /// レンズ越しの色と元の色をアルファでブレンドする。
  Uint8List applyLensDistortion(
    Uint8List data,
    int width,
    int height,
    double strength,
    Uint8List? maskData, {
    double centerOffsetX = 0,
    double centerOffsetY = 0,
  }) {
    if (maskData == null) return Uint8List.fromList(data);
    final amount = (strength / 100.0).clamp(-1.0, 1.0);
    if (amount == 0) return Uint8List.fromList(data);
    // Magnification at the centre, and how much it changes towards the rim
    // (barrel distortion for a minus lens, pincushion for a plus lens).
    final centreScale = 1.0 + amount * 0.25;
    final rimChange = amount * 0.08;
    final result = Uint8List.fromList(data);
    final total = width * height;
    final visited = Uint8List(total);
    final queue = <int>[];
    final pixels = <int>[];
    for (int start = 0; start < total; start++) {
      if (visited[start] != 0) continue;
      if (maskData[start * 4 + 3] == 0) {
        visited[start] = 1;
        continue;
      }
      // このマスク画素を起点に4連結のフラッドフィルで連結成分を集める。
      queue
        ..clear()
        ..add(start);
      visited[start] = 1;
      pixels.clear();
      double sumX = 0, sumY = 0;
      while (queue.isNotEmpty) {
        final idx = queue.removeLast();
        final px = idx % width;
        final py = idx ~/ width;
        pixels.add(idx);
        sumX += px;
        sumY += py;
        void visit(int n) {
          if (visited[n] == 0 && maskData[n * 4 + 3] != 0) {
            visited[n] = 1;
            queue.add(n);
          }
        }

        if (px > 0) visit(idx - 1);
        if (px < width - 1) visit(idx + 1);
        if (py > 0) visit(idx - width);
        if (py < height - 1) visit(idx + width);
      }
      if (pixels.isEmpty) continue;
      final cx = (sumX / pixels.length) + centerOffsetX;
      final cy = (sumY / pixels.length) + centerOffsetY;
      double rimRadius = 1.0;
      for (final idx in pixels) {
        final dx = (idx % width) - cx;
        final dy = (idx ~/ width) - cy;
        final r = math.sqrt(dx * dx + dy * dy);
        if (r > rimRadius) rimRadius = r;
      }
      final sample = Uint8List(4);
      for (final idx in pixels) {
        final dx = (idx % width) - cx;
        final dy = (idx ~/ width) - cy;
        final rr = (dx * dx + dy * dy) / (rimRadius * rimRadius);
        // What is seen here lies 1/scale times as far from the centre.
        final scale = centreScale * (1 + rimChange * rr);
        _sampleBilinear(
          data,
          width,
          height,
          cx + dx / scale,
          cy + dy / scale,
          sample,
        );
        final dstIdx = idx * 4;
        // マスクの縁（フェザリング済みの半透明画素）は、レンズ越しの色と
        // 元の色をアルファでブレンドして継ぎ目を目立たなくする。
        final maskAlpha = maskData[dstIdx + 3] / 255.0;
        for (int c = 0; c < 4; c++) {
          result[dstIdx + c] = _byteOf(
            sample[c] * maskAlpha + data[dstIdx + c] * (1 - maskAlpha),
          );
        }
      }
    }
    return result;
  }

  /// Bilinear sample of premultiplied RGBA at ([x], [y]) (pixel centres at
  /// integer coordinates), clamped to the image, into [out].
  static void _sampleBilinear(
    Uint8List data,
    int width,
    int height,
    double x,
    double y,
    Uint8List out,
  ) {
    final fx = x.clamp(0.0, width - 1.0);
    final fy = y.clamp(0.0, height - 1.0);
    final x0 = fx.floor();
    final y0 = fy.floor();
    final x1 = math.min(x0 + 1, width - 1);
    final y1 = math.min(y0 + 1, height - 1);
    final tx = fx - x0;
    final ty = fy - y0;
    final i00 = (y0 * width + x0) * 4;
    final i10 = (y0 * width + x1) * 4;
    final i01 = (y1 * width + x0) * 4;
    final i11 = (y1 * width + x1) * 4;
    for (var c = 0; c < 4; c++) {
      final top = data[i00 + c] + (data[i10 + c] - data[i00 + c]) * tx;
      final bottom = data[i01 + c] + (data[i11 + c] - data[i01 + c]) * tx;
      out[c] = _byteOf(top + (bottom - top) * ty);
    }
  }

  Uint8List applyFilmGrain(
    Uint8List data,
    int width,
    int height,
    double strength, {
    int? seed,
  }) {
    final result = Uint8List.fromList(data);
    final rng = seed == null ? math.Random() : math.Random(seed);
    final amount = (strength.clamp(0.0, 1.0) * 255).round();
    for (var i = 0; i < result.length; i += 4) {
      if (result[i + 3] == 0) continue;
      final n = (_gaussianRandom(rng) * amount).round().clamp(-amount, amount);
      result[i] = (result[i] + n).clamp(0, 255);
      result[i + 1] = (result[i + 1] + n).clamp(0, 255);
      result[i + 2] = (result[i + 2] + n).clamp(0, 255);
    }
    return result;
  }

  Uint8List applyColorNoise(
    Uint8List data,
    int width,
    int height,
    double strength, {
    int? seed,
  }) {
    final result = Uint8List.fromList(data);
    final rng = seed == null ? math.Random() : math.Random(seed);
    final amount = (strength.clamp(0.0, 1.0) * 255).round();
    for (var i = 0; i < result.length; i += 4) {
      if (result[i + 3] == 0) continue;
      for (var c = 0; c < 3; c++) {
        final n = (_gaussianRandom(rng) * amount).round().clamp(
          -amount,
          amount,
        );
        result[i + c] = (result[i + c] + n).clamp(0, 255);
      }
    }
    return result;
  }

  Uint8List applyNoise(
    Uint8List data,
    int width,
    int height,
    double strength,
    NoiseType type,
  ) {
    final result = Uint8List.fromList(data);
    final rng = math.Random();
    final s = _byteOf(strength * 255);
    for (int i = 0; i < result.length; i += 4) {
      if (result[i + 3] == 0) continue;
      final n = type == NoiseType.gaussian
          ? (_gaussianRandom(rng) * s).round().clamp(-s, s)
          : (rng.nextInt(s * 2 + 1) - s);
      result[i] = (result[i] + n).clamp(0, 255);
      result[i + 1] = (result[i + 1] + n).clamp(0, 255);
      result[i + 2] = (result[i + 2] + n).clamp(0, 255);
    }
    return result;
  }

  /// 動くノイズ（フィルムグレイン風）：[frameIndex]をシードにすることで、
  /// 同じフレームへ戻ってきた時は毎回同じ粒状になり（スクラブ時にちらつかない）、
  /// 次のフレームでは別の粒状になる（再生すると粒がちらついて動いて見える）。
  /// [size]px四方のブロック単位でノイズを乗せることで粒の大きさを、
  /// [amount]（0〜1）で乗る確率（密度）を、[strength]（0〜1）で強さを調整する。
  Uint8List applyAnimatedNoise(
    Uint8List data,
    int width,
    int height,
    int frameIndex, {
    required double strength,
    required double amount,
    required int size,
  }) {
    final result = Uint8List.fromList(data);
    final blockSize = size.clamp(1, 8);
    final rng = math.Random(frameIndex * 7919 + 13);
    final s = _byteOf(strength * 255);
    for (int by = 0; by < height; by += blockSize) {
      final y1 = math.min(by + blockSize, height);
      for (int bx = 0; bx < width; bx += blockSize) {
        final hit = rng.nextDouble() < amount;
        final n = hit ? (_gaussianRandom(rng) * s).round().clamp(-s, s) : 0;
        if (n == 0) continue;
        final x1 = math.min(bx + blockSize, width);
        for (int y = by; y < y1; y++) {
          for (int x = bx; x < x1; x++) {
            final i = (y * width + x) * 4;
            final a = result[i + 3];
            if (a == 0) continue;
            // Premultiplied: no channel above the pixel's alpha (opaque
            // pixels, the usual frame, are as before).
            result[i] = (result[i] + n).clamp(0, a);
            result[i + 1] = (result[i + 1] + n).clamp(0, a);
            result[i + 2] = (result[i + 2] + n).clamp(0, a);
          }
        }
      }
    }
    return result;
  }

  /// 動く雨：[frameIndex]に応じて雨粒が[speed]で降り落ち、[windAngleDeg]
  /// （0=真下、正負で左右に傾く）方向へ流れる。各雨粒は自身のインデックスで
  /// シードした乱数から開始位置・速度のばらつきを決めるため、フレームが
  /// 変わっても同じ粒が連続して動いて見える（フレームごとに乱数を振り直す
  /// と粒がテレポートして見えてしまうため）。[intensity]は粒の本数、
  /// [size]は線の太さ。
  Uint8List applyRain(
    Uint8List data,
    int width,
    int height,
    int frameIndex, {
    required int intensity,
    required double speed,
    required double size,
    required double windAngleDeg,
  }) {
    final result = Uint8List.fromList(data);
    final count = (intensity * 15).clamp(15, 300);
    final angleRad = windAngleDeg * math.pi / 180.0;
    final dirX = math.sin(angleRad);
    final dirY = math.cos(angleRad);
    final streakLen = (12 + speed * 2).clamp(8.0, 60.0);
    final thickness = size.clamp(1.0, 6.0).round();
    for (int i = 0; i < count; i++) {
      final rng = math.Random(i * 92821 + 17);
      final x0 = rng.nextDouble() * width;
      final y0 = rng.nextDouble() * (height + streakLen) - streakLen;
      final fallSpeed = speed * (0.7 + rng.nextDouble() * 0.6);
      final travel = frameIndex * fallSpeed;
      final y = (y0 + travel) % (height + streakLen * 2) - streakLen;
      final x = (x0 + travel * dirX) % width;
      final steps = streakLen.round();
      for (int step = 0; step < steps; step++) {
        final px = (x - dirX * step).round();
        final py = (y - dirY * step).round();
        if (py < 0 || py >= height) continue;
        final alpha = (1.0 - step / steps) * 0.5;
        for (int tx = -thickness ~/ 2; tx <= thickness ~/ 2; tx++) {
          final rx = ((px + tx) % width + width) % width;
          final idx = (py * width + rx) * 4;
          if (result[idx + 3] == 0) continue;
          result[idx] = _byteOf(result[idx] + (220 - result[idx]) * alpha);
          result[idx + 1] = _byteOf(
            result[idx + 1] + (235 - result[idx + 1]) * alpha,
          );
          result[idx + 2] = _byteOf(
            result[idx + 2] + (255 - result[idx + 2]) * alpha,
          );
        }
      }
    }
    return result;
  }

  /// アニメ調：色数を減らし（ポスタリゼーション）、色が変わる境目に
  /// 境界線を引く（[animeBorderLines]）。境界線は隣どうしの色の差が
  /// [borderThreshold]（CIELABのΔE）以上の所に、幅[borderWidth]（px）で、
  /// 境目の**暗い側**へ引く（線画の黒い線は太らない）。[edgeStrength]は
  /// 線の濃さ（0〜1、1で黒）。
  /// Anime style on the straight colour of the premultiplied layer (see
  /// [onStraightColour]): colours are quantised as painted, not darkened by
  /// their edge transparency.
  Uint8List applyAnimeStyle(
    Uint8List data,
    int width,
    int height, {
    required double strength,
    required int colorCount,
    required double edgeStrength,
    double borderWidth = 2,
    double borderThreshold = 20,
  }) => onStraightColour(
    data,
    (straight) => _animeStyleStraight(
      straight,
      width,
      height,
      strength: strength,
      colorCount: colorCount,
      edgeStrength: edgeStrength,
      borderWidth: borderWidth,
      borderThreshold: borderThreshold,
    ),
  );

  Uint8List _animeStyleStraight(
    Uint8List data,
    int width,
    int height, {
    required double strength,
    required int colorCount,
    required double edgeStrength,
    required double borderWidth,
    required double borderThreshold,
  }) {
    // ① 色数削減（ポスタリゼーション）
    final step = (256 / colorCount.clamp(2, 32)).round();
    // Each value's level, worked out once.
    final level = Uint8List(256);
    for (var v = 0; v < 256; v++) {
      level[v] = ((v / step).round() * step).clamp(0, 255);
    }
    final posterized = Uint8List.fromList(data);
    for (int i = 0; i < posterized.length; i += 4) {
      posterized[i] = level[posterized[i]];
      posterized[i + 1] = level[posterized[i + 1]];
      posterized[i + 2] = level[posterized[i + 2]];
    }
    // ② 色が変わる境目に境界線
    if (edgeStrength <= 0 || borderWidth <= 0) return posterized;
    // Borders are found in the picture as it looks on white paper, so a
    // shape on a transparent layer has one along its edge too (its
    // see-through pixels carry no colour of their own).
    final lines = animeBorderLines(
      data,
      width,
      height,
      lineWidth: borderWidth,
      threshold: borderThreshold,
    );
    final darkness = edgeStrength.clamp(0.0, 1.0);
    for (var p = 0; p < lines.coverage.length; p++) {
      final cover = lines.coverage[p];
      if (cover <= 0) continue;
      final i = p * 4;
      if (posterized[i + 3] == 0) continue;
      // Only the darker colour's share of an anti-aliased pixel darkens.
      for (var c = 0; c < 3; c++) {
        final ink = math.max(0.0, posterized[i + c] - lines.light[p * 3 + c]);
        posterized[i + c] = _byteOf(posterized[i + c] - ink * darkness * cover);
      }
    }
    return posterized;
  }

  /// 縁取りフィルター（プレビュー・単一レイヤー合成用）：選択レイヤーの
  /// 描画内容（不透明部分）はそのまま残し、その周囲へ指定色・指定px幅の
  /// 縁取りを重ねた画像を返す。プレビューサムネイルの生成にのみ使用する
  /// （実際の本適用は、選択レイヤーを書き換えずリング部分だけを新規
  /// レイヤーへ描画するため[applyOutlineLayer]を使う）。
  Uint8List applyOutline(
    Uint8List data,
    int width,
    int height, {
    required int color,
    required double widthPx,
    double erosion = 0,
  }) => _outlineFill(
    data,
    width,
    height,
    color: color,
    widthPx: widthPx,
    erosion: erosion,
    keepSource: true,
  );

  /// 縁取りフィルター（本適用用）：選択レイヤーの描画内容はコピーせず、
  /// 縁取りリング部分だけを描画した画像（それ以外は透明）を返す。
  /// 選択レイヤーの直下へ挿入する新規レイヤーのピクセルデータとして使う
  /// （filter_panel.dartの`_applyToFrame`参照）。
  Uint8List applyOutlineLayer(
    Uint8List data,
    int width,
    int height, {
    required int color,
    required double widthPx,
    double erosion = 0,
  }) => _outlineFill(
    data,
    width,
    height,
    color: color,
    widthPx: widthPx,
    erosion: erosion,
    keepSource: false,
  );

  /// 縁取り計算の共通処理。[keepSource]がtrueなら元の絵を縁取りの上に
  /// 重ねた結果を返す（[applyOutline]、適用後の見た目と同じ）。falseなら
  /// 縁取りリング部分だけを書き込み、それ以外は透明のまま返す
  /// （[applyOutlineLayer]）。形と見なした画素はリングの対象から除外する
  /// ため、元の描画内容がリングで隠れることはない。
  /// [color]はARGB32形式のint値（FilterDef.outlineColorと同じ表現）。
  ///
  /// [erosion]（0〜100）は、どこまで薄い画素を「形」と見なすかのしきい値。
  /// 0では不透明度10より濃い画素がすべて形で、縁取りはその外側だけに付く
  /// （従来どおり）。上げるほど薄い画素を形から外すので、縁取りがぼかした
  /// 縁の薄い部分の下まで食い込み、見えている本体に沿うようになる
  /// （縁取りは元のレイヤーの下に置くので、薄い部分から透けて見える）。
  /// 100では完全に不透明な画素だけが形になる。
  Uint8List _outlineFill(
    Uint8List data,
    int width,
    int height, {
    required int color,
    required double widthPx,
    required bool keepSource,
    double erosion = 0,
  }) {
    final radius = widthPx.round().clamp(1, 100);
    final result = Uint8List(data.length);
    final ca = (color >> 24) & 0xFF;
    final cr = (color >> 16) & 0xFF;
    final cg = (color >> 8) & 0xFF;
    final cb = color & 0xFF;
    final alphaThreshold = (10 + (erosion / 100).clamp(0.0, 1.0) * (254 - 10))
        .round();

    // 元画像の不透明部分のバウンディングボックスを求め、縁取り半径分広げた
    // 範囲だけを探索する（全画面を毎回スキャンする無駄を避けるための最適化）。
    int minX = width, minY = height, maxX = -1, maxY = -1;
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        if (data[(y * width + x) * 4 + 3] > alphaThreshold) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }
    if (maxX < 0) return result; // 描画内容が無い場合は何もしない

    final startX = (minX - radius).clamp(0, width - 1);
    final endX = (maxX + radius).clamp(0, width - 1);
    final startY = (minY - radius).clamp(0, height - 1);
    final endY = (maxY + radius).clamp(0, height - 1);
    final r2 = radius * radius;

    // A pixel is in the ring when a shape pixel lies within the disk of
    // [radius] around it: on some row dy away, within that row's half
    // width of the disk. Each row's distance to its nearest shape pixel
    // (capped past the radius) answers that for the whole row at once.
    final halfWidths = Int32List(2 * radius + 1);
    for (var dy = -radius; dy <= radius; dy++) {
      halfWidths[dy + radius] = math.sqrt(r2 - dy * dy).floor();
    }
    final far = radius + 1;
    final spanWidth = endX - startX + 1;
    final rowsFrom = (startY - radius).clamp(0, height - 1);
    final rowsTo = (endY + radius).clamp(0, height - 1);
    final nearest = Uint8List(
      (rowsTo - rowsFrom + 1) * spanWidth,
    ); // 0..far: distance along the row
    for (var ny = rowsFrom; ny <= rowsTo; ny++) {
      final rowBase = ny * width;
      final at = (ny - rowsFrom) * spanWidth;
      // The nearest shape pixel on the left, looking from radius beyond the
      // span, then on the right.
      var run = far;
      for (var nx = math.max(0, startX - radius); nx < startX; nx++) {
        run = data[(rowBase + nx) * 4 + 3] > alphaThreshold
            ? 0
            : (run < far ? run + 1 : far);
      }
      for (var x = startX; x <= endX; x++) {
        run = data[(rowBase + x) * 4 + 3] > alphaThreshold
            ? 0
            : (run < far ? run + 1 : far);
        nearest[at + x - startX] = run;
      }
      run = far;
      for (var nx = math.min(width - 1, endX + radius); nx > endX; nx--) {
        run = data[(rowBase + nx) * 4 + 3] > alphaThreshold
            ? 0
            : (run < far ? run + 1 : far);
      }
      for (var x = endX; x >= startX; x--) {
        run = data[(rowBase + x) * 4 + 3] > alphaThreshold
            ? 0
            : (run < far ? run + 1 : far);
        final o = at + x - startX;
        if (run < nearest[o]) nearest[o] = run;
      }
    }

    for (int y = startY; y <= endY; y++) {
      final dyFrom = math.max(-radius, rowsFrom - y);
      final dyTo = math.min(radius, rowsTo - y);
      for (int x = startX; x <= endX; x++) {
        final idx = (y * width + x) * 4;
        if (data[idx + 3] > alphaThreshold) continue; // 形の中には付けない
        bool hit = false;
        final column = x - startX;
        for (var dy = dyFrom; dy <= dyTo; dy++) {
          if (nearest[(y + dy - rowsFrom) * spanWidth + column] <=
              halfWidths[dy + radius]) {
            hit = true;
            break;
          }
        }
        if (hit) {
          // Premultiplied, like the layers.
          result[idx] = (cr * ca + 127) ~/ 255;
          result[idx + 1] = (cg * ca + 127) ~/ 255;
          result[idx + 2] = (cb * ca + 127) ~/ 255;
          result[idx + 3] = ca;
        }
      }
    }
    if (!keepSource) return result;
    // The preview shows the picture over its outline, as the applied result
    // (the outline on its own layer beneath) looks.
    for (var i = 0; i < result.length; i += 4) {
      final keep = 255 - data[i + 3];
      for (var c = 0; c < 4; c++) {
        result[i + c] = (data[i + c] + (result[i + c] * keep + 127) ~/ 255)
            .clamp(0, 255);
      }
    }
    return result;
  }

  /// ピクセル化（ドット絵化）：ブロック平均化（モザイク）で低解像度化した
  /// うえで色数削減（ポスタリゼーション）を行い、ドット絵らしい見た目に
  /// する。スタンプ画像のピクセルモードで使用する。ペン・テキストの
  /// ピクセルモード（アルファの二値化のみで
  /// 済む単色描画）と異なり、スタンプ画像は任意の多色RGBA画像のため、
  /// 単純な二値化だけでは真のドット絵にはならず、実際に低解像度化＋
  /// 色数削減の両方が必要になる。
  /// 周辺減光（ビネット）：画面中心からの距離に応じて四隅を[color]（既定は
  /// 黒）で覆う、イラスト・漫画の演出で定番の効果。キャンバス全体が対象で、
  /// 透明な所にも四隅の影を描く（描いた絵の上だけに限らない）。中心からの
  /// 距離計算のみの単純な1パス処理で負荷は軽い。[strength]（濃さ）は
  /// 0〜100（%）で四隅の暗さ、[range]（範囲）は0〜100（%）で四隅から中心へ
  /// 向かってどこまで暗くするか（既定40＝中心から6割の所までは変えない）。
  /// [color]に黒以外を指定すると、暗くするのではなく
  /// 指定色を周辺へかぶせる（夕焼けオレンジ・夜の青など）演出にも使える。
  /// [onlyOnPaint]がtrueなら描いた絵の上だけを、その不透明度のまま暗くする
  /// （ブラウン管の画面の縁など、絵の一部として使うとき）。
  Uint8List applyVignette(
    Uint8List data,
    int width,
    int height,
    double strength, {
    int color = 0xFF000000,
    bool onlyOnPaint = false,
    double range = 40,
  }) {
    final amount = (strength / 100.0).clamp(0.0, 1.0);
    final reach = (range / 100.0).clamp(0.0, 1.0);
    if (amount <= 0 || reach <= 0) return Uint8List.fromList(data);
    final result = Uint8List.fromList(data);
    final cr = (color >> 16) & 0xFF;
    final cg = (color >> 8) & 0xFF;
    final cb = color & 0xFF;
    final cx = width / 2.0;
    final cy = height / 2.0;
    // 対角線の半分を最大距離とし、中心付近は影響なし・外周に近づくほど
    // 指定色へ寄っていくようにする（中心から1−範囲までは変化なし、そこから
    // 外周へ滑らかに変化する古典的なビネット形状）。
    final maxDist = math.sqrt(cx * cx + cy * cy);
    final innerRadius = 1 - reach;
    for (int y = 0; y < height; y++) {
      final dy = (y + .5 - cy) / maxDist;
      for (int x = 0; x < width; x++) {
        final idx = (y * width + x) * 4;
        final a = data[idx + 3];
        if (onlyOnPaint && a == 0) continue;
        final dx = (x + .5 - cx) / maxDist;
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist <= innerRadius) continue;
        final t = ((dist - innerRadius) / (1.0 - innerRadius)).clamp(0.0, 1.0);
        // A smooth ramp, so the shadow has no visible inner edge.
        final mix = t * t * (3 - 2 * t) * amount;
        if (onlyOnPaint) {
          // Towards the colour at this pixel's own opacity (premultiplied).
          result[idx] = _byteOf(
            data[idx] + (premultipliedChannel(cr, a) - data[idx]) * mix,
          );
          result[idx + 1] = _byteOf(
            data[idx + 1] + (premultipliedChannel(cg, a) - data[idx + 1]) * mix,
          );
          result[idx + 2] = _byteOf(
            data[idx + 2] + (premultipliedChannel(cb, a) - data[idx + 2]) * mix,
          );
          continue;
        }
        // The shadow, of opacity [mix], laid over the pixel (premultiplied
        // source-over): on transparent canvas it is the shadow itself.
        final keep = 1 - mix;
        result[idx] = _byteOf(cr * mix + data[idx] * keep);
        result[idx + 1] = _byteOf(cg * mix + data[idx + 1] * keep);
        result[idx + 2] = _byteOf(cb * mix + data[idx + 2] * keep);
        result[idx + 3] = _byteOf(255 * mix + a * keep);
      }
    }
    return result;
  }

  /// セピア調（回想・過去シーンの演出で定番の褐色トーン）。輝度を求めて
  /// 古典的なセピア変換式でRGBを求め、[amount]（0.0〜1.0）で元の色との
  /// ブレンド量を調整する。1画素あたりの計算のみで負荷は軽い。
  Uint8List applySepia(Uint8List data, int width, int height, double amount) {
    if (amount <= 0) return Uint8List.fromList(data);
    final result = Uint8List.fromList(data);
    for (int i = 0; i < data.length; i += 4) {
      if (data[i + 3] == 0) continue;
      final r = data[i], g = data[i + 1], b = data[i + 2];
      final sr = _channelRange(r * 0.393 + g * 0.769 + b * 0.189);
      final sg = _channelRange(r * 0.349 + g * 0.686 + b * 0.168);
      final sb = _channelRange(r * 0.272 + g * 0.534 + b * 0.131);
      result[i] = _byteOf(r + (sr - r) * amount);
      result[i + 1] = _byteOf(g + (sg - g) * amount);
      result[i + 2] = _byteOf(b + (sb - b) * amount);
    }
    return result;
  }

  /// 単色化：輝度を求め、[targetColor]（既定は白＝従来通りのグレースケール）を
  /// 輝度で明暗づけした色へ置き換える（duotone的な処理：白を指定すれば普通の
  /// 白黒、セピア色を指定すればセピア調、というように任意の1色で単色化できる）。
  /// [amount]（0.0〜1.0）で元の色との混合量を調整する（100%で完全な単色化）。
  /// 1画素あたりの計算のみで負荷は軽い。描画フィルター・演出フィルター両方から使う。
  Uint8List applyMonochrome(
    Uint8List data,
    int width,
    int height,
    double amount, {
    int targetColor = 0xFFFFFFFF,
  }) {
    if (amount <= 0) return Uint8List.fromList(data);
    final tr = (targetColor >> 16) & 0xFF;
    final tg = (targetColor >> 8) & 0xFF;
    final tb = targetColor & 0xFF;
    final result = Uint8List.fromList(data);
    for (int i = 0; i < data.length; i += 4) {
      if (data[i + 3] == 0) continue;
      final r = data[i], g = data[i + 1], b = data[i + 2];
      final luminance = (r * 0.299 + g * 0.587 + b * 0.114) / 255.0;
      final mr = _byteOf(tr * luminance);
      final mg = _byteOf(tg * luminance);
      final mb = _byteOf(tb * luminance);
      result[i] = _byteOf(r + (mr - r) * amount);
      result[i + 1] = _byteOf(g + (mg - g) * amount);
      result[i + 2] = _byteOf(b + (mb - b) * amount);
    }
    return result;
  }

  /// 描画フィルター > 質感変更：選択中の配色（[preset]のカラーストップ、
  /// [auroraHologramStops]参照）へ置き換え、元の色と[strength]で
  /// ブレンドする。[strength]（0〜100、ブレンド比率）・[brightness]・
  /// [saturation]（いずれも-100〜100、配色へのHSL調整量）は独立に効く。
  /// 配色パターン自体はプリセットのみ選択可能（ユーザー個別指定不可）。
  ///
  /// 「自動立体」[autoRelief]がオフ（既定）では陰影を勝手に付けない：
  /// 各画素の色はその画素自身の輝度だけで配色帯から決まる
  /// （グラデーションマップ）。同じ輝度なら場所・形によらず同じ色になり、
  /// 立体感・陰影の構造は元絵のまま変わらない。オンでは従来どおり、
  /// 塗りの縁と線画からレリーフ（立体）を読み、光の当たり方で陰影を
  /// 自動生成する（[TextureRelief]）。
  /// On the straight colour of the premultiplied layer (see
  /// [onStraightColour]).
  Uint8List applyAuroraHologram(
    Uint8List data,
    int width,
    int height, {
    required double strength,
    required double brightness,
    required double saturation,
    required AuroraHologramPreset preset,
    bool keepLines = false,
    bool autoRelief = false,
  }) => _auroraHologramStraight(
    unpremultiplied(data),
    width,
    height,
    strength: strength,
    brightness: brightness,
    saturation: saturation,
    preset: preset,
    keepLines: keepLines,
    autoRelief: autoRelief,
  );

  /// How much of each pixel is line art drawn on the layer (0 to 1): a
  /// dark pixel (luminance under 100) with something clearly lighter (by 20
  /// or more) within 5 px on both sides of it in some direction, as across
  /// a line. The edge of a wide dark area is lighter on one side only, so
  /// shadows and dark clothes are not lines; an outline next to shading is
  /// still lighter on both sides. See-through pixels count as white paper.
  /// The share fades out towards the lighter, anti-aliased edge of the line.
  /// [data] is straight RGBA.
  Float32List _lineArtShare(Uint8List data, int width, int height) {
    final n = width * height;
    final share = Float32List(n);
    // Each pixel's luminance in thousandths (0.299, 0.587 and 0.114 of red,
    // green and blue, exactly), and the lightest in each 8 × 8 block (see
    // below).
    final luma = Int32List(n);
    final bw = (width + 7) >> 3, bh = (height + 7) >> 3;
    final block = Int32List(bw * bh);
    for (var y = 0; y < height; y++) {
      final blocks = (y >> 3) * bw;
      var p = y * width;
      for (var x0 = 0; x0 < width; x0 += 8) {
        final x1 = x0 + 8 < width ? x0 + 8 : width;
        var most = 0;
        for (var x = x0; x < x1; x++, p++) {
          final i = p * 4;
          final v = data[i + 3] == 0
              ? 255000
              : data[i] * 299 + data[i + 1] * 587 + data[i + 2] * 114;
          luma[p] = v;
          if (v > most) most = v;
        }
        final b = blocks + (x0 >> 3);
        if (most > block[b]) block[b] = most;
      }
    }
    // The lightest luminance in each 8 × 8 block and the blocks around it:
    // everything a line's step can reach from a pixel of the block (5
    // pixels each way) lies among them, so a dark pixel with nothing
    // lighter by 20 there is not line art.
    final around = Int32List(bw * bh);
    for (var by = 0; by < bh; by++) {
      for (var bx = 0; bx < bw; bx++) {
        var most = 0;
        for (var cy = by - 1; cy <= by + 1; cy++) {
          if (cy < 0 || cy >= bh) continue;
          for (var cx = bx - 1; cx <= bx + 1; cx++) {
            if (cx < 0 || cx >= bw) continue;
            final v = block[cy * bw + cx];
            if (v > most) most = v;
          }
        }
        around[by * bw + bx] = most;
      }
    }
    // The line pixels, in order (every one has a share above 0).
    final found = <int>[];
    for (var y = 0; y < height; y++) {
      final blocks = (y >> 3) * bw;
      for (var x = 0; x < width; x++) {
        final p = y * width + x;
        final from = luma[p];
        if (from >= 100000 || data[p * 4 + 3] == 0) continue;
        final than = from + 20000;
        if (around[blocks + (x >> 3)] < than) continue;
        if (_lineAcross(luma, data, width, height, x, y, 1, 0, than) ||
            _lineAcross(luma, data, width, height, x, y, 0, 1, than) ||
            _lineAcross(luma, data, width, height, x, y, 1, 1, than) ||
            _lineAcross(luma, data, width, height, x, y, 1, -1, than)) {
          final fade = (100000 - from) / 40000;
          share[p] = fade > 1 ? 1 : fade;
          found.add(p);
        }
      }
    }
    // Lines run on; a few pixels on their own are where shading turns
    // steeply at a shape's edge.
    final seen = Uint8List(n);
    final stack = <int>[], piece = <int>[];
    for (final start in found) {
      if (seen[start] != 0) continue;
      seen[start] = 1;
      stack.add(start);
      piece.clear();
      while (stack.isNotEmpty) {
        final p = stack.removeLast();
        piece.add(p);
        final px = p % width, py = p ~/ width;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final qx = px + dx, qy = py + dy;
            if (qx < 0 || qy < 0 || qx >= width || qy >= height) continue;
            final q = qy * width + qx;
            if (share[q] == 0 || seen[q] != 0) continue;
            seen[q] = 1;
            stack.add(q);
          }
        }
      }
      if (piece.length < 24) {
        for (final p in piece) {
          share[p] = 0;
        }
      }
    }
    return share;
  }

  /// Whether the pixel at ([x], [y]) is line art across the direction
  /// ([dx], [dy]): a step up to [than] or lighter within reach on both sides
  /// (see [_stepWithin]), with a surface (not transparency) on at least one
  /// of them. A thin dark shape alone on the transparency is a surface
  /// itself.
  @pragma('vm:prefer-inline')
  static bool _lineAcross(
    Int32List luma,
    Uint8List data,
    int width,
    int height,
    int x,
    int y,
    int dx,
    int dy,
    int than,
  ) {
    final ahead = _stepWithin(luma, data, width, height, x, y, dx, dy, than);
    if (ahead == 0) return false;
    final behind = _stepWithin(luma, data, width, height, x, y, -dx, -dy, than);
    return behind != 0 && (ahead == 2 || behind == 2);
  }

  /// A line ends in a step: most of the way (three quarters) up to the
  /// lighter side is climbed within the last two pixels (a pen's soft
  /// edge), where shading that darkens towards a shape's edge climbs
  /// gradually. Looking from ([x], [y]) along ([dx], [dy]) for up to 5
  /// pixels, on [luma] in thousandths: 0: no step; 1: a step out to
  /// transparency; 2: a step up to a lighter surface.
  static int _stepWithin(
    Int32List luma,
    Uint8List data,
    int width,
    int height,
    int x,
    int y,
    int dx,
    int dy,
    int than,
  ) {
    final p = y * width + x;
    final from = luma[p];
    final step = dy * width + dx;
    // Away from the picture's edges every step stays inside it.
    final inside = x >= 5 && y >= 5 && x < width - 5 && y < height - 5;
    for (var k = 1; k <= 5; k++) {
      if (!inside) {
        final qx = x + dx * k, qy = y + dy * k;
        if (qx < 0 || qy < 0 || qx >= width || qy >= height) return 0;
      }
      final q = p + step * k;
      final here = luma[q];
      if (here < than) continue;
      final before = k <= 2 ? from : luma[p + step * (k - 2)];
      if ((here - before) * 4 < (here - from) * 3) return 0;
      return data[q * 4 + 3] == 0 ? 1 : 2;
    }
    return 0;
  }

  /// The texture filter on [data], a straight-colour copy of the layer that
  /// becomes the (premultiplied) result.
  Uint8List _auroraHologramStraight(
    Uint8List data,
    int width,
    int height, {
    required double strength,
    required double brightness,
    required double saturation,
    required AuroraHologramPreset preset,
    bool keepLines = false,
    bool autoRelief = false,
  }) {
    final amount = (strength / 100).clamp(0.0, 1.0);
    if (amount <= 0) return premultiplyInPlace(Uint8List.fromList(data));
    // The preset's colours with the brightness and saturation adjustments,
    // in 1024 steps.
    const steps = 1023;
    final stops = auroraHologramStops(preset);
    final palR = Uint8List(steps + 1);
    final palG = Uint8List(steps + 1);
    final palB = Uint8List(steps + 1);
    for (var k = 0; k <= steps; k++) {
      final (mr, mg, mb) = _sampleGradient(stops, k / steps);
      final (ar, ag, ab) = _adjustHsl(
        mr,
        mg,
        mb,
        saturationDelta: saturation / 100,
        lightnessDelta: brightness / 100,
      );
      palR[k] = ar;
      palG[k] = ag;
      palB[k] = ab;
    }
    if (!autoRelief) {
      // 自動立体オフ：陰影を付けず、元絵の輝度だけで色を決める
      // （グラデーションマップ）。線画を残す場合だけ線の検出が要る。
      return _textureGradientMap(
        data,
        width,
        height,
        palR: palR,
        palG: palG,
        palB: palB,
        amount: amount,
        lines: keepLines ? _lineArtShare(data, width, height) : null,
      );
    }
    // Line art drawn on the layer is an edge of the relief whether it keeps
    // its own colour or not, so the surfaces come out the same either way;
    // only the lines themselves differ.
    final lineShare = _lineArtShare(data, width, height);
    final lines = keepLines ? lineShare : null;
    final look = _TextureLook.of(preset);
    final relief = TextureRelief.of(
      data,
      lineShare,
      width,
      height,
      steepness: look.steepness,
      rounding: look.rounding,
      grooveSlope: look.grooveSlope,
      grooveWidth: look.grooveWidth,
      smoothing: look.smoothing,
    );

    // The light falls the way the picture's own shading says: where the
    // relief faces one way the drawing is lighter, the light comes from
    // there (from the upper left, in front, when the shading does not
    // tell). The viewer looks straight at the picture.
    final (ux, uy) = _shadingLight(data, relief, lineShare, width, height);
    final (channels, count) = _reliefLighting(relief, preset, look, ux, uy);
    // The pastel colours pearl and film play through, by hue.
    final playColours = switch (preset) {
      AuroraHologramPreset.luminousPearl => _pearlOrient,
      _ => _auroraFilm,
    };
    final play = Int32List(257);
    for (var k = 0; k <= 256; k++) {
      final (pr, pg, pb) = _sampleGradient(playColours, k / 256);
      play[k] = (pr << 16) | (pg << 8) | pb;
    }
    // Metal: the drawing's lightness (in 256 steps, as a gradient map reads
    // it) raised to the look's power.
    final tone = Float64List(256);
    for (var k = 0; k < 256; k++) {
      tone[k] = math.pow(k / 255, look.toneCurve).toDouble();
    }
    return _TextureShading(
      data: data,
      width: width,
      height: height,
      relief: relief,
      channels: channels,
      count: count,
      palR: palR,
      palG: palG,
      palB: palB,
      play: play,
      tone: tone,
      look: look,
      amount: amount,
      lines: lines,
    ).shade(preset);
  }

  /// 質感変更「自動立体」オフの画素処理：各画素の色を、その画素自身の
  /// 輝度（0.299R+0.587G+0.114B）だけで配色帯（[palR]/[palG]/[palB]、
  /// 明度・彩度調整済み）から決めるグラデーションマップ。場所・形・
  /// 周囲の画素には一切よらないので、同じ輝度の画素はどこでも同じ色に
  /// なり、元絵の陰影の構造はそのまま残る。[data]はstraight RGBAの
  /// コピーで、premultipliedの結果をその場に書き戻す。透明画素と
  /// アルファは変えない。[lines]（線画の割合）があれば、その分だけ
  /// 元の色を残す（「線画を残す」）。
  static Uint8List _textureGradientMap(
    Uint8List data,
    int width,
    int height, {
    required Uint8List palR,
    required Uint8List palG,
    required Uint8List palB,
    required double amount,
    required Float32List? lines,
  }) {
    final n = width * height;
    for (var p = 0; p < n; p++) {
      final i = p * 4;
      final alpha = data[i + 3];
      if (alpha == 0) continue;
      final r = data[i], g = data[i + 1], b = data[i + 2];
      // 輝度（千分率 0〜255000）を配色帯の1024段階へ丸める。
      final k = ((r * 299 + g * 587 + b * 114) * 1023 + 127500) ~/ 255000;
      final mix = amount * (1 - (lines == null ? 0.0 : lines[p]));
      _TextureShading._put(
        data,
        i,
        alpha,
        r,
        g,
        b,
        palR[k].toDouble(),
        palG[k].toDouble(),
        palB[k].toDouble(),
        mix,
      );
    }
    return data;
  }

  /// How each point of [relief] takes the light falling from ([ux], [uy])
  /// (see [_shadingLight]) for [preset]: [count] numbers per point that
  /// move a pixel's colour along with its own lightness (see
  /// [_TextureShading]). Worked out once per point, then spread over the
  /// pixels between.
  static (Float32List, int) _reliefLighting(
    TextureRelief relief,
    AuroraHologramPreset preset,
    _TextureLook look,
    double ux,
    double uy,
  ) {
    const lz = 0.5426, across = 0.8400;
    final lx = ux * across, ly = uy * across;
    final hLen = math.sqrt(lx * lx + ly * ly + (lz + 1) * (lz + 1));
    final hx = lx / hLen, hy = ly / hLen, hz = (lz + 1) / hLen;
    // The glints of the light, by how squarely the surface faces the
    // half-way direction (from as squarely as flat, hz, to fully, 1): a
    // sharp one and a broad sheen. Nothing on a flat surface.
    const glintSteps = 2048;
    final sharp = _glintTable(hz, look.shine, glintSteps);
    final broad = _glintTable(hz, look.sheen, glintSteps);
    final toGlint = glintSteps / (1 - hz);
    // What a polished surface mirrors, by how far it faces the light (-1:
    // away, 1: towards it): the bright sky on the lit side, the dark band
    // of the horizon just past the middle, the dim ground beyond it and a
    // dark rim. Nothing on a flat surface.
    const envSteps = 1024;
    final mirror = Float32List(envSteps + 1);
    final mirrorFlat = _mirrored(0);
    for (var k = 0; k <= envSteps; k++) {
      mirror[k] = _mirrored(k / envSteps * 2 - 1) - mirrorFlat;
    }
    final count = switch (preset) {
      AuroraHologramPreset.sampledGold || AuroraHologramPreset.silverFoil => 2,
      AuroraHologramPreset.silverHologram => 3,
      _ => 4,
    };
    final normals = relief.normals;
    final points = relief.width * relief.height;
    final out = Float32List(points * count);
    final litWeight = look.litWeight, mirrorWeight = look.mirrorWeight;
    final glintWeight = look.glintWeight, sheenWeight = look.sheenWeight;
    final anglePhase = look.anglePhase;
    for (var q = 0; q < points; q++) {
      final nx = normals[q * 3], ny = normals[q * 3 + 1];
      final nz = normals[q * 3 + 2];
      // How much more (or less) light the surface takes than if it were
      // flat; how far it leans away from the viewer; how far it faces the
      // light and to the side of it; what it mirrors; the glints.
      final lit = nx * lx + ny * ly + (nz - 1) * lz;
      final litOn = lit > 0 ? lit : 0.0;
      final lean = 1 - nz;
      final toward = nx * ux + ny * uy;
      final aside = ny * ux - nx * uy;
      final env = mirror[((toward + 1) * (envSteps / 2)).toInt()];
      final nh = nx * hx + ny * hy + nz * hz;
      final g0 = nh <= hz ? 0 : ((nh - hz) * toGlint).toInt();
      final spark = sharp[g0] * glintWeight + broad[g0] * sheenWeight;
      final o = q * count;
      switch (preset) {
        case AuroraHologramPreset.sampledGold:
        case AuroraHologramPreset.silverFoil:
          out[o] = litWeight * lit + mirrorWeight * env;
          out[o + 1] = spark;
        case AuroraHologramPreset.luminousPearl:
          out[o] = litWeight * lit - 0.26 * lean;
          if (lean > 0) {
            final turn = lean < 0.35 ? lean / 0.35 : 1.0;
            final over = lean > 0.6 ? (lean > 1.0 ? 0.4 : lean - 0.6) : 0;
            out[o + 1] = 0.55 * turn * (1 - over);
          }
          out[o + 2] = 0.35 * (toward + aside) + lean;
          out[o + 3] = spark;
        case AuroraHologramPreset.silverHologram:
          out[o] = anglePhase * (toward + 0.5 * aside);
          out[o + 1] = 0.40 * lit + mirrorWeight * env;
          out[o + 2] = spark;
        case AuroraHologramPreset.auroraPastel:
          out[o] = lit;
          out[o + 1] = anglePhase * (toward + 0.5 * aside) + 0.8 * lean;
          final edge = lean * 3 > 1 ? 1.0 : lean * 3;
          final film = 0.30 + 0.45 * edge + 0.25 * litOn;
          out[o + 2] = film > 0.85 ? 0.85 : film;
          out[o + 3] = spark;
        case AuroraHologramPreset.darkRainbow:
          out[o] = 0.25 * lit + mirrorWeight * env;
          out[o + 1] = 0.35 * (toward + 0.5 * aside) + 0.35 * lean;
          final rim = lean * lean * 2.5;
          out[o + 2] =
              0.70 * (rim > 1 ? 1 : rim) +
              0.80 * litOn +
              0.60 * (env > 0 ? env : 0);
          out[o + 3] = spark;
      }
    }
    return (out, count);
  }

  /// The direction (in the picture, x right and y down, unit length) the
  /// light comes from, as the drawing's own shading shows it: how much
  /// lighter the drawing is where the [normals] lean each way, over the
  /// paint that is not line art. Upper left where the shading does not
  /// tell (a flat picture, or shading that does not follow the relief).
  (double, double) _shadingLight(
    Uint8List data,
    TextureRelief relief,
    Float32List lineShare,
    int width,
    int height,
  ) {
    const fallbackX = -0.6460, fallbackY = -0.7633;
    // Least squares of luminance against 1, nx and ny, over a pixel of the
    // picture at each point of the relief.
    final normals = relief.normals, f = relief.scale;
    var s1 = 0.0, sx = 0.0, sy = 0.0, sxx = 0.0, syy = 0.0, sxy = 0.0;
    var sl = 0.0, slx = 0.0, sly = 0.0;
    for (var cy = 0; cy < relief.height; cy++) {
      final y = cy * f < height ? cy * f : height - 1;
      for (var cx = 0; cx < relief.width; cx++) {
        final x = cx * f < width ? cx * f : width - 1;
        final p = y * width + x;
        final i = p * 4;
        if (data[i + 3] < 128 || lineShare[p] >= 0.5) continue;
        final q = (cy * relief.width + cx) * 3;
        final nx = normals[q], ny = normals[q + 1];
        if (nx == 0 && ny == 0) continue;
        final l =
            (data[i] * 0.299 + data[i + 1] * 0.587 + data[i + 2] * 0.114) / 255;
        s1 += 1;
        sx += nx;
        sy += ny;
        sxx += nx * nx;
        syy += ny * ny;
        sxy += nx * ny;
        sl += l;
        slx += l * nx;
        sly += l * ny;
      }
    }
    if (s1 < 16) return (fallbackX, fallbackY);
    // Centre the sums, then solve the 2 × 2 system for the slopes.
    final cxx = sxx - sx * sx / s1, cyy = syy - sy * sy / s1;
    final cxy = sxy - sx * sy / s1;
    final clx = slx - sl * sx / s1, cly = sly - sl * sy / s1;
    final det = cxx * cyy - cxy * cxy;
    if (det.abs() < 1e-9) return (fallbackX, fallbackY);
    final bx = (clx * cyy - cly * cxy) / det;
    final by = (cly * cxx - clx * cxy) / det;
    final strength = math.sqrt(bx * bx + by * by);
    // A weak tilt of the shading leans the light only a little away from
    // the upper left.
    final trust = ((strength - 0.04) / 0.16).clamp(0.0, 1.0);
    if (trust == 0) return (fallbackX, fallbackY);
    var x = fallbackX + (bx / strength - fallbackX) * trust;
    var y = fallbackY + (by / strength - fallbackY) * trust;
    final len = math.sqrt(x * x + y * y);
    if (len < 1e-6) return (fallbackX, fallbackY);
    x /= len;
    y /= len;
    return (x, y);
  }

  /// [stops]（明度0.0〜1.0の位置とRGB色のペア。位置は昇順）を[t]（0.0〜1.0）
  /// で線形補間する。
  (int, int, int) _sampleGradient(
    List<(double, int, int, int)> stops,
    double t,
  ) {
    final clamped = t.clamp(0.0, 1.0);
    for (int i = 0; i < stops.length - 1; i++) {
      final (pos0, r0, g0, b0) = stops[i];
      final (pos1, r1, g1, b1) = stops[i + 1];
      if (clamped <= pos1 || i == stops.length - 2) {
        final span = pos1 - pos0;
        final localT = span <= 0
            ? 0.0
            : ((clamped - pos0) / span).clamp(0.0, 1.0);
        return (
          (r0 + (r1 - r0) * localT).round(),
          (g0 + (g1 - g0) * localT).round(),
          (b0 + (b1 - b0) * localT).round(),
        );
      }
    }
    final (_, r, g, b) = stops.last;
    return (r, g, b);
  }

  /// RGB色をHSLへ変換し、彩度・明度へそれぞれ[saturationDelta]・
  /// [lightnessDelta]（-1.0〜1.0）を加算してRGBへ戻す。
  (int, int, int) _adjustHsl(
    int r,
    int g,
    int b, {
    required double saturationDelta,
    required double lightnessDelta,
  }) {
    final (h, s, l) = _rgbToHsl(r / 255.0, g / 255.0, b / 255.0);
    final newS = (s + saturationDelta).clamp(0.0, 1.0);
    final newL = (l + lightnessDelta).clamp(0.0, 1.0);
    final (nr, ng, nb) = _hslToRgb(h, newS, newL);
    return (_byteOf(nr * 255), _byteOf(ng * 255), _byteOf(nb * 255));
  }

  (double, double, double) _rgbToHsl(double r, double g, double b) {
    final maxV = math.max(r, math.max(g, b));
    final minV = math.min(r, math.min(g, b));
    final l = (maxV + minV) / 2;
    if (maxV == minV) return (0, 0, l);
    final d = maxV - minV;
    final s = l > 0.5 ? d / (2 - maxV - minV) : d / (maxV + minV);
    double h;
    if (maxV == r) {
      h = ((g - b) / d) % 6;
    } else if (maxV == g) {
      h = (b - r) / d + 2;
    } else {
      h = (r - g) / d + 4;
    }
    h *= 60;
    if (h < 0) h += 360;
    return (h, s, l);
  }

  (double, double, double) _hslToRgb(double h, double s, double l) {
    if (s == 0) return (l, l, l);
    final q = l < 0.5 ? l * (1 + s) : l + s - l * s;
    final p = 2 * l - q;
    final hk = h / 360;
    double hue2rgb(double t) {
      if (t < 0) t += 1;
      if (t > 1) t -= 1;
      if (t < 1 / 6) return p + (q - p) * 6 * t;
      if (t < 1 / 2) return q;
      if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
      return p;
    }

    return (hue2rgb(hk + 1 / 3), hue2rgb(hk), hue2rgb(hk - 1 / 3));
  }

  /// 二値化：輝度が[threshold]（0〜255）以上の画素を白、未満を黒に分ける。
  /// アルファはそのまま維持する。色調調整・単色化・「明度で透過」と組み合わせて
  /// 線画抽出に使うことを想定している。
  /// Threshold on the straight colour (see [onStraightColour]): a
  /// half-transparent edge turns black or white like the solid paint.
  Uint8List applyThreshold(
    Uint8List data,
    int width,
    int height,
    double threshold,
  ) => onStraightColour(
    data,
    (straight) => _thresholdStraight(straight, width, height, threshold),
  );

  Uint8List _thresholdStraight(
    Uint8List data,
    int width,
    int height,
    double threshold,
  ) {
    final result = Uint8List.fromList(data);
    for (int i = 0; i < data.length; i += 4) {
      if (data[i + 3] == 0) continue;
      final r = data[i], g = data[i + 1], b = data[i + 2];
      final luminance = r * 0.299 + g * 0.587 + b * 0.114;
      final v = luminance >= threshold ? 255 : 0;
      result[i] = v;
      result[i + 1] = v;
      result[i + 2] = v;
    }
    return result;
  }

  /// 色調調整：彩度・明度・コントラスト・バリューをそれぞれ独立に調整する
  /// （キャンバス上部バーの設定/編集メニュー「色調調整」、描画・演出
  /// フィルターの「色調調整」種別で共通利用）。各パラメータは-100〜100
  /// （0が変化なし）。1画素あたりの計算のみで負荷は軽い。
  ///
  /// 明度は各チャンネルへの加算（黒も持ち上がる／沈む）なのに対し、
  /// バリューは白黒にしたときの明るさ（輝度、Rec.601の
  /// 0.299/0.587/0.114）への倍率（1 + value/100、-100で0倍・
  /// +100で2倍）で、色相を保ったまま目標輝度へ寄せる。暗くする
  /// ときはRGBへ同じ倍率を掛けるだけだが、明るくするときに飽和色は
  /// RGB倍率では最大チャンネルが255で頭打ちになって輝度が上がら
  /// ないため、色域の限界まで拡大した後は白へ寄せて残りの輝度を
  /// 上げる（色相は保たれ、彩度だけが下がる）。黒は輝度0なので
  /// 黒のまま。スライダーの並びどおり彩度→明度→コントラストの
  /// 後に掛ける。
  Uint8List applyColorAdjust(
    Uint8List data,
    int width,
    int height, {
    required double saturation,
    required double brightness,
    required double contrast,
    double value = 0,
  }) {
    if (saturation == 0 && brightness == 0 && contrast == 0 && value == 0) {
      return Uint8List.fromList(data);
    }
    final result = Uint8List.fromList(data);
    final satFactor = 1.0 + saturation / 100.0;
    final briOffset = brightness / 100.0 * 255.0;
    // 範囲外（手で書き換えた保存等）でも色が反転しないよう0未満は0倍。
    final valueFactor = math.max(0.0, 1.0 + value / 100.0);
    // 古典的なコントラスト補正式：F = 259*(C+255) / (255*(259-C))
    final contrastScaled = (contrast / 100.0 * 255.0).clamp(-255.0, 255.0);
    final conF =
        (259 * (contrastScaled + 255)) / (255 * (259 - contrastScaled));
    for (int i = 0; i < data.length; i += 4) {
      final alpha = data[i + 3];
      if (alpha == 0) continue;
      var r = straightChannel(data[i], alpha).toDouble();
      var g = straightChannel(data[i + 1], alpha).toDouble();
      var b = straightChannel(data[i + 2], alpha).toDouble();
      if (saturation != 0) {
        final gray = r * 0.299 + g * 0.587 + b * 0.114;
        r = gray + (r - gray) * satFactor;
        g = gray + (g - gray) * satFactor;
        b = gray + (b - gray) * satFactor;
      }
      if (brightness != 0) {
        r += briOffset;
        g += briOffset;
        b += briOffset;
      }
      if (contrast != 0) {
        r = conF * (r - 128) + 128;
        g = conF * (g - 128) + 128;
        b = conF * (b - 128) + 128;
      }
      if (value != 0) {
        // バリューは表示される色の輝度を基準にするため、先行する
        // 彩度・明度・コントラストで範囲外へ出た分はここで収める。
        r = _channelRange(r);
        g = _channelRange(g);
        b = _channelRange(b);
        final luminance = r * 0.299 + g * 0.587 + b * 0.114;
        if (luminance > 0) {
          final target = math.min(255.0, luminance * valueFactor);
          if (target <= luminance) {
            // 暗くする側（-100で目標0＝黒）は倍率だけで色相も
            // 彩度も保たれる。
            final scale = target / luminance;
            r *= scale;
            g *= scale;
            b *= scale;
          } else {
            final needed = target / luminance;
            final maxChannel = math.max(r, math.max(g, b));
            final gamutScale = 255.0 / maxChannel;
            if (needed <= gamutScale) {
              r *= needed;
              g *= needed;
              b *= needed;
            } else {
              // 飽和色は最大チャンネルが255で頭打ちになるため、
              // 色域の限界まで拡大した後は白へ寄せて目標輝度まで
              // 上げる。白への寄せはチャンネル差を一様に縮めるので
              // 色相は保たれる。
              r *= gamutScale;
              g *= gamutScale;
              b *= gamutScale;
              final scaledLuminance = luminance * gamutScale;
              final towardWhite = scaledLuminance >= 255.0
                  ? 1.0
                  : (target - scaledLuminance) / (255.0 - scaledLuminance);
              r += (255.0 - r) * towardWhite;
              g += (255.0 - g) * towardWhite;
              b += (255.0 - b) * towardWhite;
            }
          }
        }
        // 輝度0（黒）は目標も0で、黒のまま変わらない。
      }
      result[i] = premultipliedChannel(_byteOf(r), alpha);
      result[i + 1] = premultipliedChannel(_byteOf(g), alpha);
      result[i + 2] = premultipliedChannel(_byteOf(b), alpha);
    }
    return result;
  }

  /// レトロアニメ風：暖色寄りのカラーグレーディング・彩度低下・粒状ノイズを
  /// 組み合わせた、昔のセルアニメ・VHS録画のような質感。1画素あたりの
  /// 色変換とノイズ処理1回分のみで、既存のanimeStyle（ポスタリゼーション＋
  /// Sobelエッジ検出）より軽い。
  /// Retro anime on the straight colour of the premultiplied layer (see
  /// [onStraightColour]).
  Uint8List applyRetroAnime(
    Uint8List data,
    int width,
    int height,
    double strength, {
    int? seed,
  }) => onStraightColour(
    data,
    (straight) =>
        _retroAnimeStraight(straight, width, height, strength, seed: seed),
  );

  Uint8List _retroAnimeStraight(
    Uint8List data,
    int width,
    int height,
    double strength, {
    int? seed,
  }) {
    // Reference workflow: colour overlays -> low-contrast merge -> unsharp ->
    // glow -> shifted edge/cel overlap -> degraded glass/glitch -> final
    // colour correction -> mixed monochrome/colour noise. The UI strength
    // controls how far the flattened result is mixed back into the source.
    // NIARIM intentionally uses +5% saturation at the final colour-correction
    // stage (the referenced recipe uses -2%).
    final amount = (strength / 100.0).clamp(0.0, 1.0);
    if (amount <= 0) return Uint8List.fromList(data);

    final original = Uint8List.fromList(data);
    var work = Uint8List.fromList(data);

    // 1) Pale cyan, Difference, 11%.
    const cyan = (r: 180, g: 229, b: 232);
    for (var i = 0; i < work.length; i += 4) {
      if (work[i + 3] == 0) continue;
      final dr = (work[i] - cyan.r).abs();
      final dg = (work[i + 1] - cyan.g).abs();
      final db = (work[i + 2] - cyan.b).abs();
      work[i] = _byteOf(work[i] * 0.89 + dr * 0.11);
      work[i + 1] = _byteOf(work[i + 1] * 0.89 + dg * 0.11);
      work[i + 2] = _byteOf(work[i + 2] * 0.89 + db * 0.11);
    }

    // 2) Warm beige, Multiply, 85%.
    const beige = (r: 244, g: 222, b: 183);
    for (var i = 0; i < work.length; i += 4) {
      if (work[i + 3] == 0) continue;
      final mr = work[i] * beige.r / 255.0;
      final mg = work[i + 1] * beige.g / 255.0;
      final mb = work[i + 2] * beige.b / 255.0;
      work[i] = _byteOf(work[i] * 0.15 + mr * 0.85);
      work[i + 1] = _byteOf(work[i + 1] * 0.15 + mg * 0.85);
      work[i + 2] = _byteOf(work[i + 2] * 0.15 + mb * 0.85);
    }

    // 3) Inverted merged copy at 5% to soften contrast.
    for (var i = 0; i < work.length; i += 4) {
      if (work[i + 3] == 0) continue;
      work[i] = (work[i] * 0.95 + (255 - work[i]) * 0.05).round();
      work[i + 1] = (work[i + 1] * 0.95 + (255 - work[i + 1]) * 0.05).round();
      work[i + 2] = (work[i + 2] * 0.95 + (255 - work[i + 2]) * 0.05).round();
    }

    // 4) Unsharp mask: radius 5 px, amount 70%.
    work = applyUnsharpMask(work, width, height, 5, 0.70);

    // 5) Glow: Gaussian radius 10 px, merged at 27%.
    final glow = applyGaussianBlur(work, width, height, 10);
    for (var i = 0; i < work.length; i += 4) {
      if (work[i + 3] == 0) continue;
      for (var ch = 0; ch < 3; ch++) {
        work[i + ch] = _byteOf(work[i + ch] * 0.73 + glow[i + ch] * 0.27);
      }
    }

    // 6) Cel-overlap impression: shifted Sobel edge, Multiply at 28%.
    final edges = _sobelEdge(work, width, height);
    final edged = Uint8List.fromList(work);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final dst = (y * width + x) * 4;
        if (work[dst + 3] == 0) continue;
        final sx = (x - 1).clamp(0, width - 1);
        final sy = (y - 1).clamp(0, height - 1);
        final e = edges[sy * width + sx] / 255.0;
        final multiplier = 1.0 - e * 0.28;
        edged[dst] = _byteOf(work[dst] * multiplier);
        edged[dst + 1] = _byteOf(work[dst + 1] * multiplier);
        edged[dst + 2] = _byteOf(work[dst + 2] * multiplier);
      }
    }
    work = edged;

    // 7/8) Degraded glass + 2 px RGB glitch. A deterministic seed keeps
    // preview, apply and recorded replay visually stable.
    final rng = math.Random(seed ?? 43098);
    final glass = Uint8List.fromList(work);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = (y * width + x) * 4;
        if (work[i + 3] == 0) continue;
        final jitterX = (rng.nextDouble() * 7 - 3.5).round();
        final jitterY = (rng.nextDouble() * 7 - 3.5).round();
        final sx = (x + jitterX).clamp(0, width - 1);
        final sy = (y + jitterY).clamp(0, height - 1);
        final s = (sy * width + sx) * 4;
        for (var ch = 0; ch < 3; ch++) {
          glass[i + ch] = (work[i + ch] * 0.75 + work[s + ch] * 0.25).round();
        }
      }
    }
    // The glitch reads the glass result only (never a pixel this pass has
    // already shifted, which smeared one blue along whole rows).
    final degraded = Uint8List.fromList(glass);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = (y * width + x) * 4;
        if (glass[i + 3] == 0) continue;
        final rx = (x + 2).clamp(0, width - 1);
        final bx = (x - 2).clamp(0, width - 1);
        degraded[i] = glass[(y * width + rx) * 4];
        degraded[i + 2] = glass[(y * width + bx) * 4 + 2];
      }
    }
    work = degraded;

    // 9) Contrast -3%, saturation +5% (user-requested deviation from recipe).
    for (var i = 0; i < work.length; i += 4) {
      if (work[i + 3] == 0) continue;
      final (r, g, b) = retroAnimeColourCorrection(
        work[i],
        work[i + 1],
        work[i + 2],
      );
      work[i] = r;
      work[i + 1] = g;
      work[i + 2] = b;
    }

    // 10) Overlay-like neutral grain: grayscale body plus sparse colour grain.
    final grayGrain = applyFilmGrain(
      work,
      width,
      height,
      0.17,
      seed: seed ?? 43098,
    );
    final colorGrain = applyColorNoise(
      grayGrain,
      width,
      height,
      0.015,
      seed: (seed ?? 43098) + 1,
    );
    for (var i = 0; i < work.length; i += 4) {
      if (work[i + 3] == 0) continue;
      for (var ch = 0; ch < 3; ch++) {
        final grain = colorGrain[i + ch];
        final base = work[i + ch];
        final overlay = base < 128
            ? (2 * base * grain / 255.0)
            : (255 - 2 * (255 - base) * (255 - grain) / 255.0);
        work[i + ch] = _byteOf(base * 0.25 + overlay * 0.75);
      }
    }

    final result = Uint8List.fromList(original);
    for (var i = 0; i < result.length; i += 4) {
      if (original[i + 3] == 0) continue;
      for (var ch = 0; ch < 3; ch++) {
        result[i + ch] = _byteOf(
          original[i + ch] + (work[i + ch] - original[i + ch]) * amount,
        );
      }
    }
    return result;
  }

  /// ブラウン管：電子ビームのにじみ（横方向のぼかし）→色ずれ（RとBの横ずれ）
  /// →RGBの蛍光体の縦じま＋走査線→周辺減光の順に重ねる。VHS（時間で揺れる
  /// トラッキング・色のにじみ・ノイズ）とは違い、画面そのものの構造を見せる。
  /// [strength]は蛍光体・走査線・周辺減光の濃さ、[aberration]は色ずれ
  /// （100で4px）、[bleed]はにじみ（100で半径4pxの横ぼかし）。いずれも0〜100。
  Uint8List applyCrt(
    Uint8List data,
    int width,
    int height,
    double strength, {
    double aberration = 30,
    double bleed = 30,
  }) {
    final amount = (strength / 100.0).clamp(0.0, 1.0);
    final shift = (aberration / 100.0).clamp(0.0, 1.0) * 4;
    final smear = ((bleed / 100.0).clamp(0.0, 1.0) * 4).round();
    var result = smear > 0
        ? _convolveH(data, width, height, _gaussianKernel(smear))
        : Uint8List.fromList(data);
    if (shift > 0) {
      result = applyChromaticShift(result, width, height, shiftX: shift);
    }
    if (amount <= 0) return result;
    // Each column shows one phosphor colour more than the other two (an
    // aperture grille), and every other row (the even ones) is a darker gap
    // between scan lines. The lit colour is lifted a little so the screen doesn't just
    // get darker; premultiplied channels never exceed their alpha.
    final dim = 1 - amount * 0.45;
    final lift = 1 + amount * 0.25;
    final gap = 1 - amount * 0.35;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = (y * width + x) * 4;
        final a = result[i + 3];
        if (a == 0) continue;
        for (var c = 0; c < 3; c++) {
          var f = c == x % 3 ? lift : dim;
          if (y.isEven) f *= gap;
          final v = roundHalfAway(result[i + c] * f);
          result[i + c] = v < 0 ? 0 : (v > a ? a : v);
        }
      }
    }
    return applyVignette(
      result,
      width,
      height,
      20 + amount * 30,
      onlyOnPaint: true,
    );
  }

  /// モザイク化（[mosaicSize]）＋配色処理（[colorMode]）を組み合わせた
  /// ドット絵化。色を限るときは、[dither]なら1色では遠いドットを2色の
  /// 組み合わせ（4×4の規則的な配置）で近づける。細い線は線ごとに1色・
  /// 1つの太さのピクセルパーフェクトな線に描き直す（[redrawLines]）。
  Uint8List applyPixelate(
    Uint8List data,
    int width,
    int height, {
    num mosaicSize = 8,
    PixelColorMode colorMode = PixelColorMode.count,
    int colorLevels = 6,
    List<int> paletteColors = const [],
    bool dither = true,
    bool redrawLines = true,
  }) => const PixelArtEngine().convert(
    data,
    width,
    height,
    pixelSize: mosaicSize,
    colorMode: colorMode,
    colorLevels: colorLevels,
    paletteColors: paletteColors,
    dither: dither,
    redrawLines: redrawLines,
  );

  Uint8List applyFade(
    Uint8List data,
    int width,
    int height,
    ui.Color fadeColor,
    double progress,
  ) {
    final result = Uint8List.fromList(data);
    final fr = (fadeColor.r * 255).round();
    final fg = (fadeColor.g * 255).round();
    final fb = (fadeColor.b * 255).round();
    final t = progress.clamp(0.0, 1.0);
    for (int i = 0; i < result.length; i += 4) {
      result[i] = _byteOf(result[i] * (1 - t) + fr * t);
      result[i + 1] = _byteOf(result[i + 1] * (1 - t) + fg * t);
      result[i + 2] = _byteOf(result[i + 2] * (1 - t) + fb * t);
    }
    return result;
  }

  /// The tone curve: [curvePoints] (the master, RGB) and then each channel's
  /// own curve, as smooth curves ([ToneCurve]) on the straight colour, so a
  /// half-transparent edge changes like solid paint and transparent pixels
  /// stay transparent.
  Uint8List applyToneCurve(
    Uint8List data,
    int width,
    int height,
    List<ui.Offset> curvePoints, {
    List<ui.Offset>? redPoints,
    List<ui.Offset>? greenPoints,
    List<ui.Offset>? bluePoints,
  }) {
    List<int> lutOf(List<ui.Offset>? points) =>
        points == null || points.length < 2
        ? List<int>.generate(256, (i) => i)
        : ToneCurve(points).lut();
    final master = lutOf(curvePoints);
    List<int> through(List<ui.Offset>? channel) {
      final own = lutOf(channel);
      return [for (var i = 0; i < 256; i++) own[master[i]]];
    }

    return applyStraightChannelLuts(
      data,
      through(redPoints),
      through(greenPoints),
      through(bluePoints),
    );
  }

  /// 墨溜まりフィルターの「効果レイヤー」だけを生成する（[InkPoolEngine]）。
  /// 線が[maxAngleDegrees]以下の角度で出会う所（既定90°：角・T字・交差の
  /// 狭い側）の中心線に沿って、出会う点で
  /// [centerWidthPx]の太さ、そこから[rangePx]離れた両端で0px（なめらかな
  /// 先端）になるよう直線的に細くなる墨溜まりを描く。返り値は透明背景＋墨溜まり色だけ
  /// なので、描画フィルターでは参照レイヤーの直下へ新規レイヤーとして置ける。
  Uint8List applyInkPoolLayer(
    Uint8List data,
    int width,
    int height, {
    required int color,
    required double rangePx,
    required double centerWidthPx,
    double maxAngleDegrees = 90,
  }) => InkPoolEngine.layer(
    data,
    width,
    height,
    color: color,
    rangePx: rangePx,
    centreWidthPx: centerWidthPx,
    maxAngleDegrees: maxAngleDegrees,
  );

  /// 演出フィルター向け墨溜まり。上の効果レイヤーをフレーム合成結果へ
  /// アルファ合成する。描画フィルター版と違いプロジェクトのレイヤー構造は
  /// 変更せず、指定フレーム範囲でだけ非破壊に見える。
  Uint8List applyInkPoolComposite(
    Uint8List data,
    int width,
    int height, {
    required int color,
    required double rangePx,
    required double centerWidthPx,
    double maxAngleDegrees = 90,
  }) {
    final ink = applyInkPoolLayer(
      data,
      width,
      height,
      color: color,
      rangePx: rangePx,
      centerWidthPx: centerWidthPx,
      maxAngleDegrees: maxAngleDegrees,
    );
    final out = Uint8List.fromList(data);
    for (var i = 0; i < out.length; i += 4) {
      final a = ink[i + 3] / 255.0;
      if (a <= 0) continue;
      out[i] = _byteOf(ink[i] * a + out[i] * (1 - a));
      out[i + 1] = _byteOf(ink[i + 1] * a + out[i + 1] * (1 - a));
      out[i + 2] = _byteOf(ink[i + 2] * a + out[i + 2] * (1 - a));
      out[i + 3] = math.max(out[i + 3], ink[i + 3]);
    }
    return out;
  }

  /// Levels: the master (RGB) settings first, then each channel's own on
  /// top, as in other painting apps (a channel left at its defaults changes
  /// nothing). Applied to the straight colour, like [applyToneCurve].
  /// A channel's values are `[inputBlack, inputWhite, gamma, outputBlack,
  /// outputWhite]`.
  Uint8List applyLevels(
    Uint8List data,
    int width,
    int height, {
    required int inputBlack,
    required int inputWhite,
    double inputGamma = 1.0,
    required int outputBlack,
    required int outputWhite,
    List<double>? redLevels,
    List<double>? greenLevels,
    List<double>? blueLevels,
  }) {
    final master = levelsLut(
      inputBlack,
      inputWhite,
      inputGamma,
      outputBlack,
      outputWhite,
    );
    List<int> through(List<double>? values) {
      if (values == null || values.length < 5) return master;
      final own = levelsLut(
        values[0].round(),
        values[1].round(),
        values[2],
        values[3].round(),
        values[4].round(),
      );
      return [for (var i = 0; i < 256; i++) own[master[i]]];
    }

    return applyStraightChannelLuts(
      data,
      through(redLevels),
      through(greenLevels),
      through(blueLevels),
    );
  }

  /// One channel's levels as a lookup table.
  static List<int> levelsLut(
    int inputBlack,
    int inputWhite,
    double gamma,
    int outputBlack,
    int outputWhite,
  ) {
    final inRange = (inputWhite - inputBlack).clamp(1, 255);
    final outRange = outputWhite - outputBlack;
    final g = gamma.clamp(0.1, 10.0);
    return List<int>.generate(256, (v) {
      final normalized = ((v - inputBlack) / inRange).clamp(0.0, 1.0);
      final corrected = math.pow(normalized, 1.0 / g);
      return (corrected * outRange + outputBlack).round().clamp(0, 255);
    });
  }

  // ─── ヘルパー ─────────────────────────────────────────────────────────

  List<double> _gaussianKernel(int radius, {double? sigma}) {
    final s = sigma ?? radius / 3.0;
    final kernel = List<double>.generate(radius * 2 + 1, (i) {
      final x = i - radius;
      return math.exp(-(x * x) / (2 * s * s));
    });
    final sum = kernel.fold(0.0, (a, b) => a + b);
    return kernel.map((v) => v / sum).toList();
  }

  /// [kernel] along each row (edges extend the outermost pixel).
  Uint8List _convolveH(
    Uint8List data,
    int width,
    int height,
    List<double> kernel,
  ) {
    final radius = kernel.length ~/ 2;
    final taps = kernel.length;
    final weights = Float64List.fromList(kernel);
    final flat = _flatSums(weights);
    final words = _pixelWords(data);
    // Where the run of identical pixels each pixel is in starts, along the
    // row: a window inside one run is a flat window.
    final runStart = Int32List(width);
    final result = Uint8List(data.length);
    for (int y = 0; y < height; y++) {
      final row = y * width;
      if (words != null) {
        for (int x = 1; x < width; x++) {
          runStart[x] = words[row + x] == words[row + x - 1]
              ? runStart[x - 1]
              : x;
        }
      }
      for (int x = 0; x < width; x++) {
        final idx = (row + x) * 4;
        if (words != null &&
            runStart[x + radius < width ? x + radius : width - 1] <=
                (x > radius ? x - radius : 0)) {
          result[idx] = flat[data[idx]];
          result[idx + 1] = flat[data[idx + 1]];
          result[idx + 2] = flat[data[idx + 2]];
          result[idx + 3] = flat[data[idx + 3]];
          continue;
        }
        double r = 0, g = 0, b = 0, a = 0;
        if (x >= radius && x + radius < width) {
          // Inside the row: the taps are the pixels in a run.
          var at = (row + x - radius) * 4;
          for (int k = 0; k < taps; k++, at += 4) {
            final w = weights[k];
            r += data[at] * w;
            g += data[at + 1] * w;
            b += data[at + 2] * w;
            a += data[at + 3] * w;
          }
        } else {
          for (int k = 0; k < taps; k++) {
            var nx = x + k - radius;
            if (nx < 0) nx = 0;
            if (nx > width - 1) nx = width - 1;
            final at = (row + nx) * 4;
            final w = weights[k];
            r += data[at] * w;
            g += data[at + 1] * w;
            b += data[at + 2] * w;
            a += data[at + 3] * w;
          }
        }
        result[idx] = _byteOf(r);
        result[idx + 1] = _byteOf(g);
        result[idx + 2] = _byteOf(b);
        result[idx + 3] = _byteOf(a);
      }
    }
    return result;
  }

  /// [kernel] down each column (edges extend the outermost pixel).
  Uint8List _convolveV(
    Uint8List data,
    int width,
    int height,
    List<double> kernel,
  ) {
    final radius = kernel.length ~/ 2;
    final taps = kernel.length;
    final weights = Float64List.fromList(kernel);
    final flat = _flatSums(weights);
    final words = _pixelWords(data);
    final rows = Int32List(taps);
    // Where the run of identical pixels down each column starts, at the
    // lowest row the window reaches.
    final runStart = Int32List(width);
    var lead = 0;
    final result = Uint8List(data.length);
    final stride = width * 4;
    for (int y = 0; y < height; y++) {
      for (int k = 0; k < taps; k++) {
        var ny = y + k - radius;
        if (ny < 0) ny = 0;
        if (ny > height - 1) ny = height - 1;
        rows[k] = ny * stride;
      }
      final lowest = y + radius < height ? y + radius : height - 1;
      final highest = y > radius ? y - radius : 0;
      if (words != null) {
        while (lead < lowest) {
          lead++;
          final below = lead * width;
          final above = below - width;
          for (int x = 0; x < width; x++) {
            if (words[below + x] != words[above + x]) runStart[x] = lead;
          }
        }
      }
      final out = y * stride;
      for (int x = 0; x < stride; x += 4) {
        if (words != null && runStart[x >> 2] <= highest) {
          final at = out + x;
          result[at] = flat[data[at]];
          result[at + 1] = flat[data[at + 1]];
          result[at + 2] = flat[data[at + 2]];
          result[at + 3] = flat[data[at + 3]];
          continue;
        }
        double r = 0, g = 0, b = 0, a = 0;
        for (int k = 0; k < taps; k++) {
          final idx = rows[k] + x;
          final w = weights[k];
          r += data[idx] * w;
          g += data[idx + 1] * w;
          b += data[idx + 2] * w;
          a += data[idx + 3] * w;
        }
        result[out + x] = _byteOf(r);
        result[out + x + 1] = _byteOf(g);
        result[out + x + 2] = _byteOf(b);
        result[out + x + 3] = _byteOf(a);
      }
    }
    return result;
  }

  /// What a convolution with [weights] gives where every tap holds the
  /// same value, for each value: the same sum, term by term, as any window
  /// of that value.
  static Uint8List _flatSums(Float64List weights) {
    final flat = Uint8List(256);
    for (var v = 0; v < 256; v++) {
      double sum = 0;
      for (var k = 0; k < weights.length; k++) {
        sum += v * weights[k];
      }
      flat[v] = _byteOf(sum);
    }
    return flat;
  }

  /// [data]'s pixels as 32-bit words (to tell identical pixels apart in one
  /// comparison), or null when its bytes do not start on a word.
  static Uint32List? _pixelWords(Uint8List data) =>
      data.offsetInBytes % 4 == 0 && data.length % 4 == 0
      ? data.buffer.asUint32List(data.offsetInBytes, data.length ~/ 4)
      : null;

  List<int> _sobelEdge(Uint8List data, int width, int height) {
    final result = Int32List(width * height);
    if (width < 3 || height < 3) return result;
    // Each pixel's grey, once (every 3×3 around it uses the same value).
    final grey = Int32List(width * height);
    for (var p = 0; p < grey.length; p++) {
      final idx = p * 4;
      grey[p] = roundHalfAway(
        data[idx] * 0.299 + data[idx + 1] * 0.587 + data[idx + 2] * 0.114,
      );
    }
    for (int y = 1; y < height - 1; y++) {
      for (int x = 1; x < width - 1; x++) {
        final m = y * width + x;
        final a = m - width, b = m + width;
        final g00 = grey[a - 1], g01 = grey[a], g02 = grey[a + 1];
        final g10 = grey[m - 1], g12 = grey[m + 1];
        final g20 = grey[b - 1], g21 = grey[b], g22 = grey[b + 1];
        final gx = -g00 + g02 - 2 * g10 + 2 * g12 - g20 + g22;
        final gy = -g00 - 2 * g01 - g02 + g20 + 2 * g21 + g22;
        result[m] = _byteOf(math.sqrt(gx * gx + gy * gy));
      }
    }
    return result;
  }

  double _gaussianRandom(math.Random rng) {
    // Box-Muller変換
    final u1 = rng.nextDouble();
    final u2 = rng.nextDouble();
    return math.sqrt(-2 * math.log(u1 + 1e-10)) * math.cos(2 * math.pi * u2);
  }
}

enum NoiseType { gaussian, uniform }

enum EffectFilterType {
  fade,
  gaussianBlur,
  lensBlur,
  mosaic,
  chromaticAberration,
  noise,
  sepia,
  animeStyle,
  retroAnime,
  crt,
  animatedNoise,
  rain,
  // Moving effects with no drawing-filter counterpart (motion_effects_engine).
  fog,
  snow,
  sparkle,
  heatHaze,
  monochrome,
  colorAdjust,
  threshold,
  fisheye,
  pixelate,
  auroraHologram,
  inkPool,
  vhsNoise,
  toneCurve,
  levels,
  sharpen,
  unsharpMask,
  vignette,
  watercolorBorder,
  monitor,
  // New, separately selectable fade directions. Keep [fade] above for
  // projects saved before fade-in and fade-out became separate effects.
  fadeIn,
  fadeOut,
  // The user's own picture scattered with a chosen motion.
  customScatter,
}

/// New effects available in the timeline's Add menu. The two colour-only
/// legacy entries remain in [EffectFilterType] so previously saved projects
/// can still be loaded and rendered, but are no longer offered for new use.
const List<EffectFilterType> kSelectableEffectFilterTypes = [
  EffectFilterType.fadeIn,
  EffectFilterType.fadeOut,
  EffectFilterType.gaussianBlur,
  EffectFilterType.lensBlur,
  EffectFilterType.mosaic,
  EffectFilterType.chromaticAberration,
  EffectFilterType.noise,
  EffectFilterType.animeStyle,
  EffectFilterType.retroAnime,
  EffectFilterType.crt,
  EffectFilterType.animatedNoise,
  EffectFilterType.rain,
  EffectFilterType.fog,
  EffectFilterType.snow,
  EffectFilterType.sparkle,
  EffectFilterType.heatHaze,
  EffectFilterType.colorAdjust,
  EffectFilterType.threshold,
  EffectFilterType.fisheye,
  EffectFilterType.pixelate,
  EffectFilterType.auroraHologram,
  EffectFilterType.inkPool,
  EffectFilterType.vhsNoise,
  EffectFilterType.toneCurve,
  EffectFilterType.levels,
  EffectFilterType.sharpen,
  EffectFilterType.unsharpMask,
  EffectFilterType.vignette,
  EffectFilterType.watercolorBorder,
  EffectFilterType.monitor,
  EffectFilterType.customScatter,
];

/// How each 質感変更 preset reads the relief and the light.
/// The texture filter's pixel pass: each pixel's colour from its own
/// lightness and the lighting of the relief around it (the numbers
/// [FilterEngine._reliefLighting] worked out for each point of the relief,
/// spread over the pixels between the points). [data] is a straight-RGBA
/// copy of the layer, and the premultiplied result is written over it. Each material has a loop of its own (one
/// loop deciding the material at every pixel is markedly slower).
class _TextureShading {
  _TextureShading({
    required this.data,
    required this.width,
    required this.height,
    required this.relief,
    required this.channels,
    required this.count,
    required this.palR,
    required this.palG,
    required this.palB,
    required this.play,
    required this.tone,
    required this.look,
    required this.amount,
    required this.lines,
  }) {
    final (low, high, share) = relief.columnsAcross(width);
    for (var x = 0; x < width; x++) {
      low[x] *= count;
      high[x] *= count;
    }
    colLow = low;
    colHigh = high;
    colShare = share;
    final (above, below, down) = relief.rowsAcross(height);
    rowLow = above;
    rowHigh = below;
    rowShare = down;
    row = Float64List(relief.width * count);
  }

  final Uint8List data;
  final int width, height;
  final TextureRelief relief;
  final Float32List channels;
  final int count;
  final Uint8List palR, palG, palB;
  final Int32List play;
  final Float64List tone;
  final _TextureLook look;
  final double amount;
  final Float32List? lines;

  /// Where each column of the picture lies between the relief's columns
  /// (offsets into [row]) and each row between the relief's rows (see
  /// [TextureRelief.columnsAcross]).
  late final Int32List colLow, colHigh, rowLow, rowHigh;
  late final Float32List colShare, rowShare;

  /// The relief's lighting along the picture's current row (see [fillRow]).
  late final Float64List row;

  static const _steps = 1023;

  @pragma('vm:prefer-inline')
  static int _at(double t) => t <= 0
      ? 0
      : t >= 1
      ? _steps
      : (t * _steps + 0.5).toInt();

  /// Fills [row] with the lighting along row [y] of the picture, between
  /// the two rows of the relief it lies between.
  void fillRow(int y) {
    final channels = this.channels, row = this.row;
    final size = row.length;
    final above = rowLow[y] * size, below = rowHigh[y] * size;
    final t = rowShare[y];
    for (var k = 0; k < size; k++) {
      final v = channels[above + k];
      row[k] = v + (channels[below + k] - v) * t;
    }
  }

  /// Writes the pixel at [i]: [mix] of the way from the drawing's colour
  /// ([r], [g], [b]) to ([outR], [outG], [outB]), premultiplied by [alpha].
  @pragma('vm:prefer-inline')
  static void _put(
    Uint8List result,
    int i,
    int alpha,
    int r,
    int g,
    int b,
    double outR,
    double outG,
    double outB,
    double mix,
  ) {
    final nr = _byteOfPositive(r + (outR - r) * mix);
    final ng = _byteOfPositive(g + (outG - g) * mix);
    final nb = _byteOfPositive(b + (outB - b) * mix);
    if (alpha == 255) {
      result[i] = nr;
      result[i + 1] = ng;
      result[i + 2] = nb;
    } else {
      result[i] = premultipliedChannel(nr, alpha);
      result[i + 1] = premultipliedChannel(ng, alpha);
      result[i + 2] = premultipliedChannel(nb, alpha);
    }
  }

  Uint8List shade(AuroraHologramPreset preset) => switch (preset) {
    AuroraHologramPreset.sampledGold ||
    AuroraHologramPreset.silverFoil => _metal(),
    AuroraHologramPreset.luminousPearl => _pearl(),
    AuroraHologramPreset.silverHologram => _foil(),
    AuroraHologramPreset.auroraPastel => _film(),
    AuroraHologramPreset.darkRainbow => _dark(),
  };

  /// Polished metal, shaded as the drawing is: its light and dark pick the
  /// tone, and the relief mirrors the room around it (sky, horizon,
  /// ground) with a hard glint of the light.
  Uint8List _metal() {
    final data = this.data, row = this.row, lines = this.lines;
    final colLow = this.colLow, colHigh = this.colHigh;
    final colShare = this.colShare;
    final palR = this.palR, palG = this.palG, palB = this.palB;
    final tone = this.tone, width = this.width, amount = this.amount;
    final topR = palR[_steps], topG = palG[_steps], topB = palB[_steps];
    // Each pixel is read before it is written, so the copy is written over.
    final result = data;
    for (var y = 0; y < height; y++) {
      var rowReady = false;
      for (var x = 0; x < width; x++) {
        final p = y * width + x;
        final i = p * 4;
        final alpha = data[i + 3];
        if (alpha == 0) continue;
        if (!rowReady) {
          fillRow(y);
          rowReady = true;
        }
        final ca = colLow[x], cb = colHigh[x], tx = colShare[x];
        final c0 = row[ca] + (row[cb] - row[ca]) * tx;
        final c1 = row[ca + 1] + (row[cb + 1] - row[ca + 1]) * tx;
        final r = data[i], g = data[i + 1], b = data[i + 2];
        // 0.299, 0.587 and 0.114 in 65536ths, rounded.
        final k = _at(
          tone[(r * 19595 + g * 38470 + b * 7471 + 32768) >> 16] + c0,
        );
        var outR = palR[k].toDouble();
        var outG = palG[k].toDouble();
        var outB = palB[k].toDouble();
        final spark = c1 > 1 ? 1.0 : c1;
        outR += (topR - outR) * spark;
        outG += (topG - outG) * spark;
        outB += (topB - outB) * spark;
        final mix = amount * (1 - (lines == null ? 0.0 : lines[p]));
        _put(result, i, alpha, r, g, b, outR, outG, outB, mix);
      }
    }
    return result;
  }

  /// Pearl: shaded as the drawing is, glowing softly from within, with a
  /// broad sheen of the light, a small bright glint, and a play of pastel
  /// colours where the surface turns away (orient).
  Uint8List _pearl() {
    final data = this.data, row = this.row, lines = this.lines;
    final colLow = this.colLow, colHigh = this.colHigh;
    final colShare = this.colShare;
    final palR = this.palR, palG = this.palG, palB = this.palB;
    final play = this.play, width = this.width, amount = this.amount;
    // Each pixel is read before it is written, so the copy is written over.
    final result = data;
    for (var y = 0; y < height; y++) {
      var rowReady = false;
      for (var x = 0; x < width; x++) {
        final p = y * width + x;
        final i = p * 4;
        final alpha = data[i + 3];
        if (alpha == 0) continue;
        if (!rowReady) {
          fillRow(y);
          rowReady = true;
        }
        final ca = colLow[x], cb = colHigh[x], tx = colShare[x];
        final c0 = row[ca] + (row[cb] - row[ca]) * tx;
        final c1 = row[ca + 1] + (row[cb + 1] - row[ca + 1]) * tx;
        final c3 = row[ca + 3] + (row[cb + 3] - row[ca + 3]) * tx;
        final r = data[i], g = data[i + 1], b = data[i + 2];
        final ls = (r * 0.299 + g * 0.587 + b * 0.114) / 255;
        final k = _at(ls + c0);
        var outR = palR[k].toDouble();
        var outG = palG[k].toDouble();
        var outB = palB[k].toDouble();
        if (c1 > 0) {
          final c2 = row[ca + 2] + (row[cb + 2] - row[ca + 2]) * tx;
          final c = play[(_fract(0.35 * ls + c2) * 256).toInt()];
          outR += ((c >> 16) - outR) * c1;
          outG += (((c >> 8) & 255) - outG) * c1;
          outB += ((c & 255) - outB) * c1;
        }
        final spark = c3 > 1 ? 1.0 : c3;
        outR += (255 - outR) * spark;
        outG += (255 - outG) * spark;
        outB += (255 - outB) * spark;
        final mix = amount * (1 - (lines == null ? 0.0 : lines[p]));
        _put(result, i, alpha, r, g, b, outR, outG, outB, mix);
      }
    }
    return result;
  }

  /// Holographic foil on polished silver: as dark or light as the drawing
  /// is shaded, mirroring the room like the metal does, its rainbow turning
  /// with the light and with the faces of the relief, as one sweep across
  /// the form.
  Uint8List _foil() {
    final data = this.data, row = this.row, lines = this.lines;
    final colLow = this.colLow, colHigh = this.colHigh;
    final colShare = this.colShare;
    final palR = this.palR, palG = this.palG, palB = this.palB;
    final width = this.width, amount = this.amount;
    final lumaPhase = look.lumaPhase, cycleFrom = look.cycleFrom;
    final cycleSpan = look.cycleSpan, silver = look.silver;
    final vivid = look.vivid;
    // The palette over the plain silver, and each colour's grey.
    final foilR = Float64List(_steps + 1), foilG = Float64List(_steps + 1);
    final foilB = Float64List(_steps + 1), foilMean = Float64List(_steps + 1);
    for (var k = 0; k <= _steps; k++) {
      final cr = palR[k] + (236 - palR[k]) * silver;
      final cg = palG[k] + (240 - palG[k]) * silver;
      final cb = palB[k] + (246 - palB[k]) * silver;
      foilR[k] = cr;
      foilG[k] = cg;
      foilB[k] = cb;
      foilMean[k] = (cr + cg + cb) / 3;
    }
    // Each pixel is read before it is written, so the copy is written over.
    final result = data;
    for (var y = 0; y < height; y++) {
      var rowReady = false;
      for (var x = 0; x < width; x++) {
        final p = y * width + x;
        final i = p * 4;
        final alpha = data[i + 3];
        if (alpha == 0) continue;
        if (!rowReady) {
          fillRow(y);
          rowReady = true;
        }
        final ca = colLow[x], cb = colHigh[x], tx = colShare[x];
        final c0 = row[ca] + (row[cb] - row[ca]) * tx;
        final c1 = row[ca + 1] + (row[cb + 1] - row[ca + 1]) * tx;
        final c2 = row[ca + 2] + (row[cb + 2] - row[ca + 2]) * tx;
        final r = data[i], g = data[i + 1], b = data[i + 2];
        final ls = (r * 0.299 + g * 0.587 + b * 0.114) / 255;
        final k = _at(cycleFrom + cycleSpan * _fract(lumaPhase * ls + c0));
        var shade = 0.20 + 0.86 * math.sqrt(ls) + c1;
        if (shade < 0.12) shade = 0.12;
        if (shade > 1.3) shade = 1.3;
        final cr = foilR[k], cg = foilG[k], cb2 = foilB[k];
        // A colour in shade keeps its colourfulness (a pastel in the dark
        // turns a deeper shade of itself, not grey).
        final mean = foilMean[k];
        final boost = vivid + (shade < 1 ? (1 - shade) * 1.4 : 0);
        var outR = (mean + (cr - mean) * boost) * shade;
        var outG = (mean + (cg - mean) * boost) * shade;
        var outB = (mean + (cb2 - mean) * boost) * shade;
        // The drawing's own highlights shine through.
        final gleam = ls <= 0.86 ? 0.0 : (ls - 0.86) / 0.14;
        var spark = c2 + 0.8 * gleam;
        if (spark > 1) spark = 1;
        outR += (255 - outR) * spark;
        outG += (255 - outG) * spark;
        outB += (255 - outB) * spark;
        final mix = amount * (1 - (lines == null ? 0.0 : lines[p]));
        _put(result, i, alpha, r, g, b, outR, outG, outB, mix);
      }
    }
    return result;
  }

  /// A clear iridescent film over the drawing: the film shows the
  /// drawing's light and dark, and its pastel colours gather where the
  /// surface turns and the light catches it.
  Uint8List _film() {
    final data = this.data, row = this.row, lines = this.lines;
    final colLow = this.colLow, colHigh = this.colHigh;
    final colShare = this.colShare;
    final palR = this.palR, palG = this.palG, palB = this.palB;
    final play = this.play, width = this.width, amount = this.amount;
    final lumaPhase = look.lumaPhase, vivid = look.vivid;
    // Each pixel is read before it is written, so the copy is written over.
    final result = data;
    for (var y = 0; y < height; y++) {
      var rowReady = false;
      for (var x = 0; x < width; x++) {
        final p = y * width + x;
        final i = p * 4;
        final alpha = data[i + 3];
        if (alpha == 0) continue;
        if (!rowReady) {
          fillRow(y);
          rowReady = true;
        }
        final ca = colLow[x], cb = colHigh[x], tx = colShare[x];
        final c0 = row[ca] + (row[cb] - row[ca]) * tx;
        final c1 = row[ca + 1] + (row[cb + 1] - row[ca + 1]) * tx;
        final film = row[ca + 2] + (row[cb + 2] - row[ca + 2]) * tx;
        final c3 = row[ca + 3] + (row[cb + 3] - row[ca + 3]) * tx;
        final r = data[i], g = data[i + 1], b = data[i + 2];
        final ls = (r * 0.299 + g * 0.587 + b * 0.114) / 255;
        var lightness = ls + 0.4 * c0;
        if (lightness < 0) lightness = 0;
        if (lightness > 1) lightness = 1;
        final body = _at(0.215 * lightness);
        var shade = 0.66 + 0.40 * math.sqrt(ls) + 0.28 * c0;
        if (shade < 0.45) shade = 0.45;
        if (shade > 1.1) shade = 1.1;
        final c = play[(_fract(lumaPhase * ls + c1) * 256).toInt()];
        final cr = palR[body] + ((c >> 16) - palR[body]) * film;
        final cg = palG[body] + (((c >> 8) & 255) - palG[body]) * film;
        final cb2 = palB[body] + ((c & 255) - palB[body]) * film;
        final mean = (cr + cg + cb2) / 3;
        final boost = vivid + (shade < 1 ? (1 - shade) * 1.4 : 0);
        var outR = (mean + (cr - mean) * boost) * shade;
        var outG = (mean + (cg - mean) * boost) * shade;
        var outB = (mean + (cb2 - mean) * boost) * shade;
        // The drawing's own highlights shine through.
        final gleam = ls <= 0.86 ? 0.0 : (ls - 0.86) / 0.14;
        var spark = c3 + 0.7 * gleam;
        if (spark > 1) spark = 1;
        outR += (255 - outR) * spark;
        outG += (255 - outG) * spark;
        outB += (255 - outB) * spark;
        final mix = amount * (1 - (lines == null ? 0.0 : lines[p]));
        _put(result, i, alpha, r, g, b, outR, outG, outB, mix);
      }
    }
    return result;
  }

  /// A dark, glossy body shaded as the drawing is, mirroring the room in
  /// deep tones; the spectrum flashes where the drawing is lit, where the
  /// surface turns towards the light or away from the viewer, and in the
  /// sky it mirrors.
  Uint8List _dark() {
    final data = this.data, row = this.row, lines = this.lines;
    final colLow = this.colLow, colHigh = this.colHigh;
    final colShare = this.colShare;
    final palR = this.palR, palG = this.palG, palB = this.palB;
    final width = this.width, amount = this.amount;
    final topR = palR[_steps], topG = palG[_steps], topB = palB[_steps];
    // Each pixel is read before it is written, so the copy is written over.
    final result = data;
    for (var y = 0; y < height; y++) {
      var rowReady = false;
      for (var x = 0; x < width; x++) {
        final p = y * width + x;
        final i = p * 4;
        final alpha = data[i + 3];
        if (alpha == 0) continue;
        if (!rowReady) {
          fillRow(y);
          rowReady = true;
        }
        final ca = colLow[x], cb = colHigh[x], tx = colShare[x];
        final c0 = row[ca] + (row[cb] - row[ca]) * tx;
        final c1 = row[ca + 1] + (row[cb + 1] - row[ca + 1]) * tx;
        final c2 = row[ca + 2] + (row[cb + 2] - row[ca + 2]) * tx;
        final c3 = row[ca + 3] + (row[cb + 3] - row[ca + 3]) * tx;
        final r = data[i], g = data[i + 1], b = data[i + 2];
        final ls = (r * 0.299 + g * 0.587 + b * 0.114) / 255;
        var lightness = ls + c0;
        if (lightness < 0) lightness = 0;
        if (lightness > 1) lightness = 1;
        final body = _at(0.04 + 0.44 * lightness);
        // Violet, blue, cyan and green, back and forth (the warm end of the
        // palette only in the drawing's brightest highlights).
        final gleam = ls <= 0.86 ? 0.0 : (ls - 0.86) / 0.14;
        final there = 1 - (2 * _fract(0.6 * ls + c1) - 1).abs();
        final spec = _at(0.62 + 0.24 * there + 0.12 * gleam);
        var flash = c2 + 0.35 * ls * ls;
        if (flash > 1) flash = 1;
        var outR = palR[body] + (palR[spec] - palR[body]) * flash;
        var outG = palG[body] + (palG[spec] - palG[body]) * flash;
        var outB = palB[body] + (palB[spec] - palB[body]) * flash;
        final spark = c3 > 1 ? 1.0 : c3;
        outR += (topR - outR) * spark;
        outG += (topG - outG) * spark;
        outB += (topB - outB) * spark;
        final mix = amount * (1 - (lines == null ? 0.0 : lines[p]));
        _put(result, i, alpha, r, g, b, outR, outG, outB, mix);
      }
    }
    return result;
  }
}

/// [_byteOf] without its branches for negative numbers (the same integer:
/// anything up to 0 is 0 either way).
@pragma('vm:prefer-inline')
int _byteOfPositive(double value) {
  if (value <= 0) return 0;
  if (value >= 254.5) return 255;
  final whole = value.toInt();
  return value - whole >= 0.5 ? whole + 1 : whole;
}

class _TextureLook {
  const _TextureLook({
    required this.steepness,
    required this.rounding,
    this.grooveSlope = 0.9,
    this.smoothing = 2,
    required this.shine,
    required this.glintWeight,
    this.sheen = 8,
    this.sheenWeight = 0,
    this.litWeight = 0,
    this.mirrorWeight = 0,
    this.lumaPhase = 0,
    this.anglePhase = 0,
    this.cycleFrom = 0,
    this.cycleSpan = 1,
    this.silver = 0,
    this.vivid = 1,
    this.toneCurve = 1,
  });

  /// The relief: the slope at a shape's edge, how quickly it levels out,
  /// the slope beside a line and how far (pixels) the groove is softened.
  final double steepness, rounding, grooveSlope;
  final int smoothing;

  /// The light's sharp glint (its exponent and strength) and broad sheen.
  final double shine, glintWeight, sheen, sheenWeight;

  /// How far the light on the relief and the room it mirrors move the
  /// tone along the palette (or, for the foil, its brightness).
  final double litWeight, mirrorWeight;

  /// Foil and film: how far the colour turns with the drawing's shading
  /// and with the faces of the relief, and the part of the palette it
  /// turns through.
  final double lumaPhase, anglePhase, cycleFrom, cycleSpan;

  /// Foil: how much of the plain silver shows under the colour. Foil and
  /// film: how colourful the colours are (1: as in the palette).
  final double silver, vivid;

  /// Metal: the drawing's lightness is raised to this power before it
  /// picks the tone (more than 1 keeps light skin and cloth golden rather
  /// than washing them out to the palette's pale end; black and white
  /// still map to its two ends).
  final double toneCurve;

  /// How far (pixels) the groove beside a line reaches.
  double get grooveWidth => 2.5;

  static _TextureLook of(AuroraHologramPreset preset) => switch (preset) {
    AuroraHologramPreset.sampledGold => const _TextureLook(
      steepness: 1.6,
      rounding: 1.6,
      shine: 70,
      glintWeight: 0.9,
      sheen: 9,
      sheenWeight: 0.22,
      litWeight: 0.26,
      mirrorWeight: 0.8,
      toneCurve: 1.35,
    ),
    AuroraHologramPreset.silverFoil => const _TextureLook(
      steepness: 1.6,
      rounding: 1.6,
      shine: 90,
      glintWeight: 1,
      sheen: 10,
      sheenWeight: 0.18,
      litWeight: 0.22,
      mirrorWeight: 0.95,
    ),
    AuroraHologramPreset.luminousPearl => const _TextureLook(
      steepness: 1.2,
      rounding: 1.2,
      grooveSlope: 0.6,
      smoothing: 3,
      shine: 60,
      glintWeight: 0.55,
      sheen: 5,
      sheenWeight: 0.40,
      litWeight: 0.30,
    ),
    // The palette runs twice through the spectrum between 0.055 and
    // 0.815, starting and ending on the same cyan.
    AuroraHologramPreset.silverHologram => const _TextureLook(
      steepness: 1.4,
      rounding: 1.5,
      shine: 60,
      glintWeight: 0.9,
      sheen: 8,
      sheenWeight: 0.15,
      mirrorWeight: 0.35,
      lumaPhase: 0.4,
      anglePhase: 0.45,
      cycleFrom: 0.055,
      cycleSpan: 0.76,
      silver: 0.1,
      vivid: 1.25,
    ),
    AuroraHologramPreset.auroraPastel => const _TextureLook(
      steepness: 1.4,
      rounding: 1.5,
      shine: 50,
      glintWeight: 0.75,
      sheen: 6,
      sheenWeight: 0.25,
      lumaPhase: 0.35,
      anglePhase: 0.40,
      vivid: 1.1,
    ),
    AuroraHologramPreset.darkRainbow => const _TextureLook(
      steepness: 1.4,
      rounding: 1.5,
      shine: 70,
      glintWeight: 0.85,
      sheen: 10,
      sheenWeight: 0.10,
      mirrorWeight: 0.5,
    ),
  };
}

/// The glint of a light by how squarely a surface faces the half-way
/// direction: [steps] + 1 values from as squarely as a flat surface does
/// ([flat], where it is 0) to fully (1), with [exponent] for sharpness.
Float32List _glintTable(double flat, double exponent, int steps) {
  final table = Float32List(steps + 1);
  final atFlat = math.pow(flat, exponent).toDouble();
  for (var k = 0; k <= steps; k++) {
    final c = flat + (1 - flat) * k / steps;
    table[k] = (math.pow(c, exponent) - atFlat) / (1 - atFlat);
  }
  return table;
}

/// What a polished surface mirrors, by how far it faces the light
/// ([toward], -1 to 1): a bright sky on the lit side, the dark band of the
/// horizon just past the middle, the dim ground beyond it and a dark rim
/// where it turns right away.
double _mirrored(double toward) {
  double rise(double from, double to, double v) {
    final t = ((v - from) / (to - from)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  return 0.30 * rise(0.05, 0.6, toward) -
      0.34 * _bump(toward, -0.32, 0.26) +
      0.08 * _bump(toward, -0.70, 0.20) -
      0.22 * rise(0.8, 0.99, -toward);
}

/// The pastel colours a pearl's surface plays through where it turns.
const List<(double, int, int, int)> _pearlOrient = [
  (0.00, 250, 214, 226),
  (0.20, 230, 214, 250),
  (0.40, 206, 230, 246),
  (0.60, 214, 244, 226),
  (0.80, 250, 238, 208),
  (1.00, 250, 214, 226),
];

/// The colours a clear holographic film flashes through, taken from the
/// オーロラパステル palette's interference edges.
const List<(double, int, int, int)> _auroraFilm = [
  (0.00, 185, 232, 248),
  (0.16, 178, 241, 241),
  (0.32, 197, 233, 249),
  (0.46, 194, 184, 247),
  (0.60, 239, 190, 239),
  (0.74, 244, 190, 234),
  (0.87, 255, 239, 219),
  (1.00, 185, 232, 248),
];

double _fract(double v) => v - v.floorToDouble();

/// A bell of [width] around [centre].
double _bump(double v, double centre, double width) {
  final d = (v - centre) / width;
  return math.exp(-d * d);
}
