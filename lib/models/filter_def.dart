import 'dart:math' as math;

import '../engine/monitor_screen_engine.dart'
    show
        kMonitorDefaultDistance,
        kMonitorDefaultGlow,
        kMonitorDefaultSize,
        kMonitorDefaultVignette;
import 'layer.dart';
import 'pixel_color_mode.dart';

enum FilterKind {
  gaussianBlur,
  lensBlur,
  animeStyle,
  outline,
  toneCurve,
  levels,
  sharpen,
  unsharpMask,
  vignette,
  noise,
  retroAnime,
  crt,
  colorAdjust,
  value,
  threshold,
  fisheye,
  chromaticAberration,
  lensDistortion,
  pixelate,
  mosaic,
  auroraHologram,
  backgroundBlend,
  inkPool,
  autoLineart,
  prism,
  sphereShading,
  watercolorBorder,
  monitor,
}

/// Shared noise algorithm, independent of preset identity.
enum NoiseStyle { filmGrain, color, vhs }

enum ToneCurvePreset {
  linear,
  brighten,
  darken,
  highContrast,
  lowContrast,
  invert,
}

/// How the Value Filter measures luminance (the brightness a colour has
/// when turned black and white): the Rec.601, Rec.709 or Rec.2020 luma
/// weights, applied to the sRGB-encoded channels. Rec.601 is the default,
/// matching the value-palette tool and the reference figure.
enum ValueFilterMethod {
  rec601(0.299, 0.587, 0.114),
  rec709(0.2126, 0.7152, 0.0722),
  rec2020(0.2627, 0.678, 0.0593);

  const ValueFilterMethod(this.redWeight, this.greenWeight, this.blueWeight);

  final double redWeight;
  final double greenWeight;
  final double blueWeight;

  /// The label shown in the pull-down, the same in every language.
  String get label => switch (this) {
    ValueFilterMethod.rec601 => 'Rec.601',
    ValueFilterMethod.rec709 => 'Rec.709',
    ValueFilterMethod.rec2020 => 'Rec.2020',
  };
}

enum AuroraHologramPreset {
  silverHologram,
  sampledGold,
  silverFoil,
  luminousPearl,
  auroraPastel,
  darkRainbow,
}

/// Serializable drawing-filter definition.
/// Prism uses [prismBlurPx] as Gaussian blur radius in pixels and
/// [prismDirectionDegrees] as the dark-rainbow gradient direction in degrees.
/// The largest block size the Mosaic and Pixel Art sliders reach, in canvas
/// pixels (100 steps from 1).
const int kPixelArtMaxBlockSize = 100;

/// Where a filter that draws onto a new layer puts that layer, given the
/// source layer's index (0 = the top layer): auto line art goes directly
/// above the source so the clean lines show over the rough sketch; outline
/// and ink pool go directly beneath it.
int generatedLayerInsertIndex(FilterKind kind, int sourceIndex) =>
    kind == FilterKind.autoLineart ? sourceIndex : sourceIndex + 1;

/// Names the layer a filter that draws onto a new layer makes from the
/// layer called [sourceName] (in the app's language, where one is known).
typedef GeneratedLayerNamer = String Function(
  String sourceName,
  FilterDef filter,
);

/// [created], a filter's new layer inserted at [insertIndex] among
/// [before] (the layers before it was added, index 0 = the top), set up to
/// fit there: it joins [source]'s folder, and it is clipped when the layer
/// directly above it is clipped. Otherwise it would become that layer's
/// clipping base: a clipped source would clip to its own outline beneath
/// it, and a layer clipped to the source to the line art put above it.
Layer generatedLayerFitted(
  Layer created,
  Layer source,
  List<Layer> before,
  int insertIndex,
) {
  final above = insertIndex > 0 && insertIndex <= before.length
      ? before[insertIndex - 1]
      : null;
  final clipped =
      above != null &&
      above.hasClipping &&
      above.parentFolderId == source.parentFolderId;
  return created.copyWith(
    parentFolderId: source.parentFolderId,
    hasClipping: clipped,
  );
}

/// Whether a filter of this kind works only where the selection layer is
/// painted (the glasses lens, and sphere shading when one is painted), so
/// applying it needs the selection layer's pixels.
/// Whether the filter draws its result on a new layer (beside the source)
/// rather than changing the layer itself.
bool filterGeneratesLayer(FilterKind kind) =>
    kind == FilterKind.outline ||
    kind == FilterKind.inkPool ||
    kind == FilterKind.autoLineart;

bool filterUsesSelectionMask(FilterKind kind) =>
    kind == FilterKind.lensDistortion || kind == FilterKind.sphereShading;

/// Whether a filter of this kind can be applied to the selection itself
/// (the selection layer): a selection is only coverage — the alpha of the
/// selection layer's pixels, which is all the lens and sphere-shading
/// masks ever read — so a filter only counts when its own operation
/// reshapes that coverage in a way its settings predict.
///
/// Applies (the coverage itself moves):
/// - gaussianBlur, lensBlur: blur all four premultiplied channels, so the
///   coverage spreads past the edge and the selection feathers.
/// - fisheye: resamples whole pixels, alpha with them, so the selection's
///   shape warps.
/// - lensDistortion: resamples all four channels inside its lens area,
///   which starts from the selection itself, so the selection warps there.
/// - pixelate, mosaic: lay the coverage out in blocks, so the selection
///   turns blocky.
///
/// Does not apply:
/// - toneCurve, levels, colorAdjust, animeStyle, retroAnime,
///   auroraHologram, noise, chromaticAberration, sharpen, unsharpMask,
///   threshold, crt, monitor, watercolorBorder, sphereShading: they only
///   recolour pixels (watercolour also densifies a rim's colour) and leave
///   the coverage as it was — a mask has no colour to change. Threshold
///   reads the colour's luminance, not the coverage, so a feathered edge
///   stays feathered; the CRT's bleed and the chromatic shift only move the
///   coverage as a side effect (a sideways smear, a fringe past the edge),
///   not as a reshaping the filter's settings predict.
/// - outline, inkPool, autoLineart: they draw onto a new layer instead of
///   changing the selection.
/// - vignette: it paints coverage into the canvas's corners, outside the
///   selection's own shape.
/// - backgroundBlend: it blends the layer's colours towards the other
///   layers, which a mask has no use for, and leaves the coverage alone.
/// - prism: its rainbow is colour only (the coverage only moves as a side
///   effect of the glow's blur), and applying it would also switch the
///   selection layer to Linear Dodge, which means nothing for a mask.
bool filterAppliesToSelection(FilterKind kind) => switch (kind) {
  FilterKind.gaussianBlur ||
  FilterKind.lensBlur ||
  FilterKind.fisheye ||
  FilterKind.lensDistortion ||
  FilterKind.pixelate ||
  FilterKind.mosaic => true,
  _ => false,
};

LayerBlendMode _blendModeNamed(Object? name, LayerBlendMode fallback) =>
    LayerBlendMode.values.firstWhere(
      (mode) => mode.name == name,
      orElse: () => fallback,
    );

class FilterDef {
  final String id;
  final String name;
  final FilterKind kind;
  final bool isFavorite;
  final bool isSettingsPreset;

  /// The user's tags (as the brushes, tones and stamps have; built-in
  /// filters can carry them too) and the user's folder in the filter list.
  /// They sort the list only and are not settings of the filter.
  final List<String> tags;
  final String? folderId;
  final double strength;
  final NoiseStyle noiseStyle;
  final int noiseSeed;
  final int colorLevels;
  final double edgeStrength;
  final int inputBlack;
  final int inputWhite;
  final double inputGamma;
  final int outputBlack;
  final int outputWhite;

  /// Optional per-channel Levels overrides: [inputBlack, inputWhite, gamma, outputBlack, outputWhite].
  final List<double> levelsRed;
  final List<double> levelsGreen;
  final List<double> levelsBlue;
  final ToneCurvePreset toneCurvePreset;
  final List<double> toneCurvePoints;
  final List<double> toneCurveRedPoints;
  final List<double> toneCurveGreenPoints;
  final List<double> toneCurveBluePoints;
  final int outlineColor;
  final double outlineWidth;
  final int vignetteColor;

  /// How far in from the corners the vignette reaches (0 to 100 % of the
  /// way to the centre; its darkness is [strength]).
  final double vignetteRange;
  final double caSaturation;
  final double caBrightness;
  final double caContrast;

  /// 色調調整のバリュー（白黒にしたときの輝度への倍率、-100〜100。
  /// 0が変化なし）。
  /// バリューを足す前の保存には無く、既定の0で従来と同じ絵になる。
  final double caValue;

  /// バリューフィルターの基準輝度（0〜255。白黒にしたときの明るさで、
  /// 絵全体の輝度をこの値に揃える）。
  final double valueFilterLuminance;

  /// バリューフィルターの彩度（-100〜100。0が元の色味のまま）。
  final double valueFilterSaturation;

  /// バリューフィルターの輝度の計算方法（初期値はRec.601）。
  final ValueFilterMethod valueFilterMethod;
  final double thresholdValue;
  final double lensCenterOffsetX;
  final double lensCenterOffsetY;
  final double fisheyeRadius;
  final double fisheyeCenterX;
  final double fisheyeCenterY;
  final double chromaticShiftX;
  final double chromaticShiftY;
  final double chromaticShiftZ;
  final PixelColorMode pixelColorMode;
  final List<int> pixelExplicitColors;

  /// Pixel art with limited colours: whether dots no single colour comes
  /// close to are made of a few of them in a regular pattern (dithering),
  /// or filled with the nearest one.
  final bool pixelDither;

  /// Pixel art: whether the panel shows the size as a dot count across and
  /// down the canvas rather than as the block-size slider. Either way the
  /// size itself is [strength] (see [pixelArtCellSize]).
  final bool pixelArtByDots;

  /// Cathode-ray tube: colour misregistration and beam bleed, 0 to 100.
  final double crtAberration;
  final double crtBleed;

  /// Anime style: how wide (px) the border lines drawn where colours
  /// change are (0 = none).
  final double animeBorderWidth;

  /// Anime style: how different (ΔE in CIELAB) two neighbouring colours
  /// must be for a border line between them.
  final double animeBorderThreshold;

  /// Outline: how faint a pixel may be and still count as the shape, 0 to
  /// 100 (see FilterEngine's outline): higher lets the outline reach in
  /// under a soft edge.
  final double outlineErosion;
  final double hologramBrightness;
  final double hologramSaturation;
  final AuroraHologramPreset hologramPreset;

  /// 質感変更: thin near-black line art drawn on the layer keeps its own
  /// colour, and only the surfaces take the texture.
  final bool hologramKeepLines;
  final int bgBlendColor;
  final double bgBlendDirection;
  final double bgBlendLength;
  final double bgBlendBlur;
  final bool bgBlendAutoLight;
  final double bgBlendStrength;
  final double bgBlendLightStrength;
  final double bgBlendShadowStrength;
  final double bgBlendAmbientStrength;
  final double bgBlendReflectionStrength;
  final double bgBlendColorBleed;
  final double bgBlendSoftness;
  final double bgBlendSecondaryStrength;
  final double bgBlendMaterialProtection;

  /// 背景馴染ませ: how far the drawing's brightness, saturation and colour
  /// in each tone are brought into the background's (0 to 100).
  final double bgBlendToneMatch;
  final double bgBlendSamplingBand;
  final int bgBlendLightColor;
  final int bgBlendAmbientColor;
  final int bgBlendShadowColor;
  final int bgBlendReflectionColor;
  final bool bgBlendShowAnalysis;
  final int inkPoolColor;
  final double inkPoolRange;
  final double inkPoolCenterWidth;

  /// The widest angle (degrees, 0 to 180) between two lines at which ink
  /// pools; 90 takes acute and right angles.
  final double inkPoolMaxAngle;
  final double autoLineartRoughWidth;
  final double autoLineartOutputWidth;
  final double autoLineartTaperLength;

  /// Whether the lines' ends taper (入り抜き) over [autoLineartTaperLength].
  /// Off unless the user turns it on; a saved filter from before the switch
  /// existed always tapered, so a missing value reads as on.
  final bool autoLineartTaper;
  final double autoLineartSmoothing;
  final int autoLineartColor;
  final double prismBlurPx;
  final double prismDirectionDegrees;

  /// Sphere shading: the colours (ARGB; their alpha is how strongly they go
  /// on, so transparent leaves that side alone) and the blend modes they go
  /// on in, either each its own ([sphereCombined] false) or both as one map
  /// in [sphereCombinedBlend].
  final int sphereShadowColor;
  final int sphereLightColor;
  final LayerBlendMode sphereShadowBlend;
  final LayerBlendMode sphereLightBlend;
  final bool sphereCombined;
  final LayerBlendMode sphereCombinedBlend;

  /// Sphere shading's light ellipse: its centre as a percentage of the
  /// canvas width and height, its width and height as a percentage of the
  /// canvas's shorter side (so equal sizes make a circle), and how much of
  /// its radius the edge fades over into the light ([sphereLightBlur]) and
  /// out into the shadow ([sphereShadowBlur]), 0 to 100 each.
  final double sphereLightX;
  final double sphereLightY;
  final double sphereLightWidth;
  final double sphereLightHeight;
  final double sphereLightBlur;
  final double sphereShadowBlur;

  /// 水彩境界: how far in from an edge the darker rim reaches and how much
  /// it is softened (pixels), how much darker the rim is (0–100), and
  /// whether borders between clearly different colours get a rim too (not
  /// just the paint's outline).
  final double watercolorBorderRange;
  final double watercolorBorderBlur;

  /// The former 透明度の影響 (0–100), which made the inside see-through. The
  /// filter only adds the rim now (the brush's 水分量 decides how see-through
  /// a wash is), so this is not used; it is kept so saved filters load and
  /// save as they were.
  final double watercolorBorderOpacity;
  final double watercolorBorderDarken;
  final bool watercolorBorderColorEdges;

  /// モニター風 (0 to 100 each): the screen's pixels, from a PC monitor's
  /// fine stripes to a live venue's big LED dots, how far away the screen is
  /// seen from, how much its light spreads, and how much the corners darken.
  final double monitorSize;
  final double monitorDistance;
  final double monitorGlow;
  final double monitorVignette;

  const FilterDef({
    required this.id,
    required this.name,
    required this.kind,
    this.isFavorite = false,
    this.isSettingsPreset = false,
    this.tags = const [],
    this.folderId,
    this.strength = 8,
    this.noiseStyle = NoiseStyle.filmGrain,
    this.noiseSeed = 1984,
    this.colorLevels = 6,
    this.edgeStrength = 0.4,
    this.inputBlack = 0,
    this.inputWhite = 255,
    this.inputGamma = 1.0,
    this.outputBlack = 0,
    this.outputWhite = 255,
    this.levelsRed = const [],
    this.levelsGreen = const [],
    this.levelsBlue = const [],
    this.toneCurvePreset = ToneCurvePreset.linear,
    this.toneCurvePoints = const [],
    this.toneCurveRedPoints = const [],
    this.toneCurveGreenPoints = const [],
    this.toneCurveBluePoints = const [],
    this.outlineColor = 0xFF000000,
    this.outlineWidth = 6,
    this.vignetteColor = 0xFF000000,
    this.vignetteRange = 40,
    this.caSaturation = 0,
    this.caBrightness = 0,
    this.caContrast = 0,
    this.caValue = 0,
    this.valueFilterLuminance = 128,
    this.valueFilterSaturation = 0,
    this.valueFilterMethod = ValueFilterMethod.rec601,
    this.thresholdValue = 128,
    this.lensCenterOffsetX = 0,
    this.lensCenterOffsetY = 0,
    this.fisheyeRadius = 100,
    this.fisheyeCenterX = 0,
    this.fisheyeCenterY = 0,
    this.chromaticShiftX = 100,
    this.chromaticShiftY = 0,
    this.chromaticShiftZ = 0,
    this.pixelColorMode = PixelColorMode.count,
    this.pixelExplicitColors = const [0xFF000000],
    this.pixelDither = true,
    this.pixelArtByDots = false,
    this.crtAberration = 30,
    this.crtBleed = 30,
    this.animeBorderWidth = 2,
    this.animeBorderThreshold = 20,
    this.outlineErosion = 0,
    this.hologramBrightness = 0,
    this.hologramSaturation = 0,
    this.hologramPreset = AuroraHologramPreset.silverHologram,
    this.hologramKeepLines = true,
    this.bgBlendColor = -1,
    this.bgBlendDirection = 315,
    this.bgBlendLength = 20,
    this.bgBlendBlur = 6,
    this.bgBlendAutoLight = true,
    this.bgBlendStrength = 70,
    this.bgBlendLightStrength = 65,
    this.bgBlendShadowStrength = 45,
    this.bgBlendAmbientStrength = 18,
    this.bgBlendReflectionStrength = 22,
    this.bgBlendColorBleed = 35,
    this.bgBlendSoftness = 55,
    this.bgBlendSecondaryStrength = 35,
    this.bgBlendMaterialProtection = 75,
    this.bgBlendToneMatch = 50,
    this.bgBlendSamplingBand = 28,
    this.bgBlendLightColor = -1,
    this.bgBlendAmbientColor = -1,
    this.bgBlendShadowColor = -1,
    this.bgBlendReflectionColor = -1,
    this.bgBlendShowAnalysis = true,
    this.inkPoolColor = 0xFF000000,
    this.inkPoolRange = 12,
    this.inkPoolCenterWidth = 6,
    this.inkPoolMaxAngle = 90,
    this.autoLineartRoughWidth = 12,
    this.autoLineartOutputWidth = 2,
    this.autoLineartTaperLength = 8,
    this.autoLineartTaper = false,
    this.autoLineartSmoothing = 5,
    this.autoLineartColor = 0xFF000000,
    this.prismBlurPx = 17,
    this.prismDirectionDegrees = 90,
    this.sphereShadowColor = 0x994B4270,
    this.sphereLightColor = 0x99FFF0C8,
    this.sphereShadowBlend = LayerBlendMode.multiply,
    this.sphereLightBlend = LayerBlendMode.screen,
    this.sphereCombined = false,
    this.sphereCombinedBlend = LayerBlendMode.hardLight,
    this.sphereLightX = 40,
    this.sphereLightY = 35,
    this.sphereLightWidth = 60,
    this.sphereLightHeight = 60,
    this.sphereLightBlur = 30,
    this.sphereShadowBlur = 30,
    this.watercolorBorderRange = 10,
    this.watercolorBorderBlur = 2,
    this.watercolorBorderOpacity = 45,
    this.watercolorBorderDarken = 40,
    this.watercolorBorderColorEdges = true,
    this.monitorSize = kMonitorDefaultSize,
    this.monitorDistance = kMonitorDefaultDistance,
    this.monitorGlow = kMonitorDefaultGlow,
    this.monitorVignette = kMonitorDefaultVignette,
  });

  /// Sphere shading's light ellipse on a canvas of this size, in pixels.
  ({double centerX, double centerY, double radiusX, double radiusY})
  sphereLight(int width, int height) {
    final side = math.min(width, height).toDouble();
    return (
      centerX: width * sphereLightX / 100,
      centerY: height * sphereLightY / 100,
      radiusX: side * sphereLightWidth / 200,
      radiusY: side * sphereLightHeight / 200,
    );
  }

  /// The fisheye's centre on a canvas of this size, in pixels:
  /// [fisheyeCenterX] and [fisheyeCenterY] move it from the middle by a
  /// percentage of the width and height (±50 reaches the edges).
  ({double x, double y}) fisheyeCenter(int width, int height) => (
    x: width * (0.5 + fisheyeCenterX / 100),
    y: height * (0.5 + fisheyeCenterY / 100),
  );

  /// Chromatic aberration as canvas-pixel displacements of red (blue goes
  /// the other way): sideways (x, y) and radial (outwards at the corners).
  /// [strength] is how far, [chromaticShiftX]/[chromaticShiftY]/
  /// [chromaticShiftZ] how much of it goes each way (-100 to 100 %).
  (double, double, double) get chromaticDisplacement => (
    strength * chromaticShiftX / 100,
    strength * chromaticShiftY / 100,
    strength * chromaticShiftZ / 100,
  );

  /// The size of a pixel-art dot in canvas pixels on a canvas of this size.
  /// It is [strength], which may be fractional when it was set as a dot
  /// count (100 dots across 1920 pixels is 19.2), and may exceed the
  /// slider's [kPixelArtMaxBlockSize] when set that way.
  double pixelArtCellSize(int canvasWidth, int canvasHeight) {
    final longest = canvasWidth > canvasHeight ? canvasWidth : canvasHeight;
    return strength.clamp(1, longest < 1 ? 1 : longest).toDouble();
  }

  FilterDef copyWith({
    String? id,
    String? name,
    FilterKind? kind,
    bool? isFavorite,
    bool? isSettingsPreset,
    List<String>? tags,
    String? folderId,
    bool clearFolder = false,
    double? strength,
    NoiseStyle? noiseStyle,
    int? noiseSeed,
    int? colorLevels,
    double? edgeStrength,
    int? inputBlack,
    int? inputWhite,
    double? inputGamma,
    int? outputBlack,
    int? outputWhite,
    List<double>? levelsRed,
    List<double>? levelsGreen,
    List<double>? levelsBlue,
    ToneCurvePreset? toneCurvePreset,
    List<double>? toneCurvePoints,
    List<double>? toneCurveRedPoints,
    List<double>? toneCurveGreenPoints,
    List<double>? toneCurveBluePoints,
    int? outlineColor,
    double? outlineWidth,
    int? vignetteColor,
    double? vignetteRange,
    double? caSaturation,
    double? caBrightness,
    double? caContrast,
    double? caValue,
    double? valueFilterLuminance,
    double? valueFilterSaturation,
    ValueFilterMethod? valueFilterMethod,
    double? thresholdValue,
    double? lensCenterOffsetX,
    double? lensCenterOffsetY,
    double? fisheyeRadius,
    double? fisheyeCenterX,
    double? fisheyeCenterY,
    double? chromaticShiftX,
    double? chromaticShiftY,
    double? chromaticShiftZ,
    PixelColorMode? pixelColorMode,
    List<int>? pixelExplicitColors,
    bool? pixelDither,
    bool? pixelArtByDots,
    double? crtAberration,
    double? crtBleed,
    double? animeBorderWidth,
    double? animeBorderThreshold,
    double? outlineErosion,
    double? hologramBrightness,
    double? hologramSaturation,
    AuroraHologramPreset? hologramPreset,
    bool? hologramKeepLines,
    int? bgBlendColor,
    double? bgBlendDirection,
    double? bgBlendLength,
    double? bgBlendBlur,
    bool? bgBlendAutoLight,
    double? bgBlendStrength,
    double? bgBlendLightStrength,
    double? bgBlendShadowStrength,
    double? bgBlendAmbientStrength,
    double? bgBlendReflectionStrength,
    double? bgBlendColorBleed,
    double? bgBlendSoftness,
    double? bgBlendSecondaryStrength,
    double? bgBlendMaterialProtection,
    double? bgBlendToneMatch,
    double? bgBlendSamplingBand,
    int? bgBlendLightColor,
    int? bgBlendAmbientColor,
    int? bgBlendShadowColor,
    int? bgBlendReflectionColor,
    bool? bgBlendShowAnalysis,
    int? inkPoolColor,
    double? inkPoolRange,
    double? inkPoolCenterWidth,
    double? inkPoolMaxAngle,
    double? autoLineartRoughWidth,
    double? autoLineartOutputWidth,
    double? autoLineartTaperLength,
    bool? autoLineartTaper,
    double? autoLineartSmoothing,
    int? autoLineartColor,
    double? prismBlurPx,
    double? prismDirectionDegrees,
    int? sphereShadowColor,
    int? sphereLightColor,
    LayerBlendMode? sphereShadowBlend,
    LayerBlendMode? sphereLightBlend,
    bool? sphereCombined,
    LayerBlendMode? sphereCombinedBlend,
    double? sphereLightX,
    double? sphereLightY,
    double? sphereLightWidth,
    double? sphereLightHeight,
    double? sphereLightBlur,
    double? sphereShadowBlur,
    double? watercolorBorderRange,
    double? watercolorBorderBlur,
    double? watercolorBorderOpacity,
    double? watercolorBorderDarken,
    bool? watercolorBorderColorEdges,
    double? monitorSize,
    double? monitorDistance,
    double? monitorGlow,
    double? monitorVignette,
  }) {
    return FilterDef(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      isFavorite: isFavorite ?? this.isFavorite,
      isSettingsPreset: isSettingsPreset ?? this.isSettingsPreset,
      tags: tags ?? this.tags,
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      strength: strength ?? this.strength,
      noiseStyle: noiseStyle ?? this.noiseStyle,
      noiseSeed: noiseSeed ?? this.noiseSeed,
      colorLevels: colorLevels ?? this.colorLevels,
      edgeStrength: edgeStrength ?? this.edgeStrength,
      inputBlack: inputBlack ?? this.inputBlack,
      inputWhite: inputWhite ?? this.inputWhite,
      inputGamma: inputGamma ?? this.inputGamma,
      outputBlack: outputBlack ?? this.outputBlack,
      outputWhite: outputWhite ?? this.outputWhite,
      levelsRed: levelsRed ?? this.levelsRed,
      levelsGreen: levelsGreen ?? this.levelsGreen,
      levelsBlue: levelsBlue ?? this.levelsBlue,
      toneCurvePreset: toneCurvePreset ?? this.toneCurvePreset,
      toneCurvePoints: toneCurvePoints ?? this.toneCurvePoints,
      toneCurveRedPoints: toneCurveRedPoints ?? this.toneCurveRedPoints,
      toneCurveGreenPoints: toneCurveGreenPoints ?? this.toneCurveGreenPoints,
      toneCurveBluePoints: toneCurveBluePoints ?? this.toneCurveBluePoints,
      outlineColor: outlineColor ?? this.outlineColor,
      outlineWidth: outlineWidth ?? this.outlineWidth,
      vignetteColor: vignetteColor ?? this.vignetteColor,
      vignetteRange: vignetteRange ?? this.vignetteRange,
      caSaturation: caSaturation ?? this.caSaturation,
      caBrightness: caBrightness ?? this.caBrightness,
      caContrast: caContrast ?? this.caContrast,
      caValue: caValue ?? this.caValue,
      valueFilterLuminance: valueFilterLuminance ?? this.valueFilterLuminance,
      valueFilterSaturation:
          valueFilterSaturation ?? this.valueFilterSaturation,
      valueFilterMethod: valueFilterMethod ?? this.valueFilterMethod,
      thresholdValue: thresholdValue ?? this.thresholdValue,
      lensCenterOffsetX: lensCenterOffsetX ?? this.lensCenterOffsetX,
      lensCenterOffsetY: lensCenterOffsetY ?? this.lensCenterOffsetY,
      fisheyeRadius: fisheyeRadius ?? this.fisheyeRadius,
      fisheyeCenterX: fisheyeCenterX ?? this.fisheyeCenterX,
      fisheyeCenterY: fisheyeCenterY ?? this.fisheyeCenterY,
      chromaticShiftX: chromaticShiftX ?? this.chromaticShiftX,
      chromaticShiftY: chromaticShiftY ?? this.chromaticShiftY,
      chromaticShiftZ: chromaticShiftZ ?? this.chromaticShiftZ,
      pixelColorMode: pixelColorMode ?? this.pixelColorMode,
      pixelExplicitColors: pixelExplicitColors ?? this.pixelExplicitColors,
      pixelDither: pixelDither ?? this.pixelDither,
      pixelArtByDots: pixelArtByDots ?? this.pixelArtByDots,
      crtAberration: crtAberration ?? this.crtAberration,
      crtBleed: crtBleed ?? this.crtBleed,
      animeBorderWidth: animeBorderWidth ?? this.animeBorderWidth,
      animeBorderThreshold: animeBorderThreshold ?? this.animeBorderThreshold,
      outlineErosion: outlineErosion ?? this.outlineErosion,
      hologramBrightness: hologramBrightness ?? this.hologramBrightness,
      hologramSaturation: hologramSaturation ?? this.hologramSaturation,
      hologramPreset: hologramPreset ?? this.hologramPreset,
      hologramKeepLines: hologramKeepLines ?? this.hologramKeepLines,
      bgBlendColor: bgBlendColor ?? this.bgBlendColor,
      bgBlendDirection: bgBlendDirection ?? this.bgBlendDirection,
      bgBlendLength: bgBlendLength ?? this.bgBlendLength,
      bgBlendBlur: bgBlendBlur ?? this.bgBlendBlur,
      bgBlendAutoLight: bgBlendAutoLight ?? this.bgBlendAutoLight,
      bgBlendStrength: bgBlendStrength ?? this.bgBlendStrength,
      bgBlendLightStrength: bgBlendLightStrength ?? this.bgBlendLightStrength,
      bgBlendShadowStrength:
          bgBlendShadowStrength ?? this.bgBlendShadowStrength,
      bgBlendAmbientStrength:
          bgBlendAmbientStrength ?? this.bgBlendAmbientStrength,
      bgBlendReflectionStrength:
          bgBlendReflectionStrength ?? this.bgBlendReflectionStrength,
      bgBlendColorBleed: bgBlendColorBleed ?? this.bgBlendColorBleed,
      bgBlendSoftness: bgBlendSoftness ?? this.bgBlendSoftness,
      bgBlendSecondaryStrength:
          bgBlendSecondaryStrength ?? this.bgBlendSecondaryStrength,
      bgBlendMaterialProtection:
          bgBlendMaterialProtection ?? this.bgBlendMaterialProtection,
      bgBlendToneMatch: bgBlendToneMatch ?? this.bgBlendToneMatch,
      bgBlendSamplingBand: bgBlendSamplingBand ?? this.bgBlendSamplingBand,
      bgBlendLightColor: bgBlendLightColor ?? this.bgBlendLightColor,
      bgBlendAmbientColor: bgBlendAmbientColor ?? this.bgBlendAmbientColor,
      bgBlendShadowColor: bgBlendShadowColor ?? this.bgBlendShadowColor,
      bgBlendReflectionColor:
          bgBlendReflectionColor ?? this.bgBlendReflectionColor,
      bgBlendShowAnalysis: bgBlendShowAnalysis ?? this.bgBlendShowAnalysis,
      inkPoolColor: inkPoolColor ?? this.inkPoolColor,
      inkPoolRange: inkPoolRange ?? this.inkPoolRange,
      inkPoolCenterWidth: inkPoolCenterWidth ?? this.inkPoolCenterWidth,
      inkPoolMaxAngle: inkPoolMaxAngle ?? this.inkPoolMaxAngle,
      autoLineartRoughWidth:
          autoLineartRoughWidth ?? this.autoLineartRoughWidth,
      autoLineartOutputWidth:
          autoLineartOutputWidth ?? this.autoLineartOutputWidth,
      autoLineartTaperLength:
          autoLineartTaperLength ?? this.autoLineartTaperLength,
      autoLineartTaper: autoLineartTaper ?? this.autoLineartTaper,
      autoLineartSmoothing: autoLineartSmoothing ?? this.autoLineartSmoothing,
      autoLineartColor: autoLineartColor ?? this.autoLineartColor,
      prismBlurPx: prismBlurPx ?? this.prismBlurPx,
      prismDirectionDegrees:
          prismDirectionDegrees ?? this.prismDirectionDegrees,
      sphereShadowColor: sphereShadowColor ?? this.sphereShadowColor,
      sphereLightColor: sphereLightColor ?? this.sphereLightColor,
      sphereShadowBlend: sphereShadowBlend ?? this.sphereShadowBlend,
      sphereLightBlend: sphereLightBlend ?? this.sphereLightBlend,
      sphereCombined: sphereCombined ?? this.sphereCombined,
      sphereCombinedBlend: sphereCombinedBlend ?? this.sphereCombinedBlend,
      sphereLightX: sphereLightX ?? this.sphereLightX,
      sphereLightY: sphereLightY ?? this.sphereLightY,
      sphereLightWidth: sphereLightWidth ?? this.sphereLightWidth,
      sphereLightHeight: sphereLightHeight ?? this.sphereLightHeight,
      sphereLightBlur: sphereLightBlur ?? this.sphereLightBlur,
      sphereShadowBlur: sphereShadowBlur ?? this.sphereShadowBlur,
      watercolorBorderRange:
          watercolorBorderRange ?? this.watercolorBorderRange,
      watercolorBorderBlur: watercolorBorderBlur ?? this.watercolorBorderBlur,
      watercolorBorderOpacity:
          watercolorBorderOpacity ?? this.watercolorBorderOpacity,
      watercolorBorderDarken:
          watercolorBorderDarken ?? this.watercolorBorderDarken,
      watercolorBorderColorEdges:
          watercolorBorderColorEdges ?? this.watercolorBorderColorEdges,
      monitorSize: monitorSize ?? this.monitorSize,
      monitorDistance: monitorDistance ?? this.monitorDistance,
      monitorGlow: monitorGlow ?? this.monitorGlow,
      monitorVignette: monitorVignette ?? this.monitorVignette,
    );
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': 2,
    'id': id,
    'name': name,
    'kind': kind.name,
    'isFavorite': isFavorite,
    if (isSettingsPreset) 'isSettingsPreset': true,
    if (tags.isNotEmpty) 'tags': tags,
    if (folderId != null) 'folderId': folderId,
    'strength': strength,
    'noiseStyle': noiseStyle.name,
    'noiseSeed': noiseSeed,
    'colorLevels': colorLevels,
    'edgeStrength': edgeStrength,
    'inputBlack': inputBlack,
    'inputWhite': inputWhite,
    'inputGamma': inputGamma,
    'outputBlack': outputBlack,
    'outputWhite': outputWhite,
    'levelsRed': levelsRed,
    'levelsGreen': levelsGreen,
    'levelsBlue': levelsBlue,
    'toneCurvePreset': toneCurvePreset.name,
    'toneCurvePoints': toneCurvePoints,
    'toneCurveRedPoints': toneCurveRedPoints,
    'toneCurveGreenPoints': toneCurveGreenPoints,
    'toneCurveBluePoints': toneCurveBluePoints,
    'outlineColor': outlineColor,
    'outlineWidth': outlineWidth,
    'vignetteColor': vignetteColor,
    'vignetteRange': vignetteRange,
    'caSaturation': caSaturation,
    'caBrightness': caBrightness,
    'caContrast': caContrast,
    'caValue': caValue,
    'valueFilterLuminance': valueFilterLuminance,
    'valueFilterSaturation': valueFilterSaturation,
    'valueFilterMethod': valueFilterMethod.name,
    'thresholdValue': thresholdValue,
    'lensCenterOffsetX': lensCenterOffsetX,
    'lensCenterOffsetY': lensCenterOffsetY,
    'fisheyeRadius': fisheyeRadius,
    'fisheyeCenterX': fisheyeCenterX,
    'fisheyeCenterY': fisheyeCenterY,
    'chromaticShiftX': chromaticShiftX,
    'chromaticShiftY': chromaticShiftY,
    'chromaticShiftZ': chromaticShiftZ,
    'pixelColorMode': pixelColorMode.name,
    'pixelExplicitColors': pixelExplicitColors,
    'pixelDither': pixelDither,
    'pixelArtByDots': pixelArtByDots,
    'crtAberration': crtAberration,
    'crtBleed': crtBleed,
    'animeBorderWidth': animeBorderWidth,
    'animeBorderThreshold': animeBorderThreshold,
    'outlineErosion': outlineErosion,
    'hologramBrightness': hologramBrightness,
    'hologramSaturation': hologramSaturation,
    'hologramPreset': hologramPreset.name,
    'hologramKeepLines': hologramKeepLines,
    'bgBlendColor': bgBlendColor,
    'bgBlendDirection': bgBlendDirection,
    'bgBlendLength': bgBlendLength,
    'bgBlendBlur': bgBlendBlur,
    'bgBlendAutoLight': bgBlendAutoLight,
    'bgBlendStrength': bgBlendStrength,
    'bgBlendLightStrength': bgBlendLightStrength,
    'bgBlendShadowStrength': bgBlendShadowStrength,
    'bgBlendAmbientStrength': bgBlendAmbientStrength,
    'bgBlendReflectionStrength': bgBlendReflectionStrength,
    'bgBlendColorBleed': bgBlendColorBleed,
    'bgBlendSoftness': bgBlendSoftness,
    'bgBlendSecondaryStrength': bgBlendSecondaryStrength,
    'bgBlendMaterialProtection': bgBlendMaterialProtection,
    'bgBlendToneMatch': bgBlendToneMatch,
    'bgBlendSamplingBand': bgBlendSamplingBand,
    'bgBlendLightColor': bgBlendLightColor,
    'bgBlendAmbientColor': bgBlendAmbientColor,
    'bgBlendShadowColor': bgBlendShadowColor,
    'bgBlendReflectionColor': bgBlendReflectionColor,
    'bgBlendShowAnalysis': bgBlendShowAnalysis,
    'inkPoolColor': inkPoolColor,
    'inkPoolRange': inkPoolRange,
    'inkPoolCenterWidth': inkPoolCenterWidth,
    'inkPoolMaxAngle': inkPoolMaxAngle,
    'autoLineartRoughWidth': autoLineartRoughWidth,
    'autoLineartOutputWidth': autoLineartOutputWidth,
    'autoLineartTaperLength': autoLineartTaperLength,
    'autoLineartTaper': autoLineartTaper,
    'autoLineartSmoothing': autoLineartSmoothing,
    'autoLineartColor': autoLineartColor,
    'prismBlurPx': prismBlurPx,
    'prismDirectionDegrees': prismDirectionDegrees,
    'sphereShadowColor': sphereShadowColor,
    'sphereLightColor': sphereLightColor,
    'sphereShadowBlend': sphereShadowBlend.name,
    'sphereLightBlend': sphereLightBlend.name,
    'sphereCombined': sphereCombined,
    'sphereCombinedBlend': sphereCombinedBlend.name,
    'sphereLightX': sphereLightX,
    'sphereLightY': sphereLightY,
    'sphereLightWidth': sphereLightWidth,
    'sphereLightHeight': sphereLightHeight,
    'sphereLightBlur': sphereLightBlur,
    'sphereShadowBlur': sphereShadowBlur,
    'watercolorBorderRange': watercolorBorderRange,
    'watercolorBorderBlur': watercolorBorderBlur,
    'watercolorBorderOpacity': watercolorBorderOpacity,
    'watercolorBorderDarken': watercolorBorderDarken,
    'watercolorBorderColorEdges': watercolorBorderColorEdges,
    'monitorSize': monitorSize,
    'monitorDistance': monitorDistance,
    'monitorGlow': monitorGlow,
    'monitorVignette': monitorVignette,
  };

  /// The stored kind name; Prism snapshots written before schemaVersion
  /// existed carried another kind.
  static String? _kindName(Map<String, dynamic> j) =>
      j['schemaVersion'] == null && j['id'] == 'Filter0022'
      ? 'prism'
      : switch (j['kind']) {
          final String kind => kind,
          _ => null,
        };

  /// Whether [j] names a filter kind this app still has.
  static bool hasKnownKind(Map<String, dynamic> j) {
    final name = _kindName(j);
    return FilterKind.values.any((e) => e.name == name);
  }

  /// Throws a [FormatException] for a kind the app no longer has, so a
  /// recorded automation step reports it instead of applying another filter.
  factory FilterDef.fromJson(Map<String, dynamic> j) {
    // A value of the wrong type, a non-finite number (1e999 in JSON) or
    // a huge one (a hand-edited file, a damaged card) takes the field's
    // default or its nearest sane bound instead of throwing here or
    // later, when the engine rounds it or a slider shows it. Only a
    // missing id, name or known kind still refuses the filter.
    double d(String key, double fallback) {
      final v = j[key];
      return v is num && v.isFinite
          ? v.toDouble().clamp(-1000000, 1000000).toDouble()
          : fallback;
    }

    int i(String key, int fallback) {
      final v = j[key];
      return v is num && v.isFinite
          ? v.toDouble().clamp(-2147483648, 4294967295).round()
          : fallback;
    }

    bool b(String key, bool fallback) => switch (j[key]) {
      final bool value => value,
      _ => fallback,
    };

    List<double> doubles(String key) => switch (j[key]) {
      final List list => [
        for (final e in list.take(4096))
          if (e is num && e.isFinite)
            e.toDouble().clamp(-1000000, 1000000).toDouble(),
      ],
      _ => const [],
    };

    final id = j['id'];
    final name = j['name'];
    if (id is! String || name is! String) {
      throw const FormatException('Filter settings have no id or name');
    }
    return FilterDef(
      id: id,
      name: name,
      kind: FilterKind.values.firstWhere(
        (e) => e.name == _kindName(j),
        orElse: () =>
            throw FormatException('Unknown filter kind: ${_kindName(j)}'),
      ),
      isFavorite: b('isFavorite', false),
      isSettingsPreset: j['isSettingsPreset'] == true,
      tags: switch (j['tags']) {
        final List list => [
          for (final tag in list)
            if (tag is String) tag,
        ],
        _ => const [],
      },
      folderId: switch (j['folderId']) {
        final String id => id,
        _ => null,
      },
      strength: d('strength', 8),
      // One-time compatibility for snapshots written before noiseStyle existed.
      // New definitions and rendering never depend on a preset ID.
      noiseStyle: NoiseStyle.values.firstWhere(
        (e) => e.name == j['noiseStyle'],
        orElse: () => j['noiseStyle'] != null
            ? NoiseStyle.filmGrain
            : switch (j['id']) {
                'Filter0024' => NoiseStyle.vhs,
                'Filter0027' => NoiseStyle.color,
                _ => NoiseStyle.filmGrain,
              },
      ),
      noiseSeed: i(
        'noiseSeed',
        j['noiseStyle'] == null && j['id'] == 'Filter0024'
            ? d('thresholdValue', 1984).round()
            : 1984,
      ),
      colorLevels: i('colorLevels', 6),
      edgeStrength: d('edgeStrength', 0.4),
      inputBlack: i('inputBlack', 0),
      inputWhite: i('inputWhite', 255),
      inputGamma: d('inputGamma', 1.0),
      outputBlack: i('outputBlack', 0),
      outputWhite: i('outputWhite', 255),
      levelsRed: doubles('levelsRed'),
      levelsGreen: doubles('levelsGreen'),
      levelsBlue: doubles('levelsBlue'),
      caSaturation: d('caSaturation', 0),
      caBrightness: d('caBrightness', 0),
      caContrast: d('caContrast', 0),
      caValue: d('caValue', 0),
      // 基準色で保存されていた頃の設定は、その色の輝度へ移行する
      // （基準色は明るさしか使われていなかったため絵は変わらない）。
      valueFilterLuminance: d(
        'valueFilterLuminance',
        // 明度（V）固定方式で保存された設定は、初期値220が基準輝度128に
        // 対応するよう換算して移行する。
        j['valueFilterValue'] is num
            ? (j['valueFilterValue'] as num).toDouble() * 128 / 220
            : _legacyValueFilterLuminance(j['valueFilterColor']),
      ).clamp(0, 255).toDouble(),
      valueFilterSaturation: d(
        'valueFilterSaturation',
        0,
      ).clamp(-100, 100).toDouble(),
      // 計算方法が無かった頃の保存はRec.601で描かれていた。
      valueFilterMethod: ValueFilterMethod.values.firstWhere(
        (e) => e.name == j['valueFilterMethod'],
        orElse: () => ValueFilterMethod.rec601,
      ),
      toneCurvePreset: ToneCurvePreset.values.firstWhere(
        (e) => e.name == j['toneCurvePreset'],
        orElse: () => ToneCurvePreset.linear,
      ),
      toneCurvePoints: doubles('toneCurvePoints'),
      toneCurveRedPoints: doubles('toneCurveRedPoints'),
      toneCurveGreenPoints: doubles('toneCurveGreenPoints'),
      toneCurveBluePoints: doubles('toneCurveBluePoints'),
      outlineColor: i('outlineColor', 0xFF000000),
      outlineWidth: d('outlineWidth', 6),
      vignetteColor: i('vignetteColor', 0xFF000000),
      vignetteRange: d('vignetteRange', 40),
      thresholdValue: d('thresholdValue', 128),
      lensCenterOffsetX: d('lensCenterOffsetX', 0),
      lensCenterOffsetY: d('lensCenterOffsetY', 0),
      fisheyeRadius: d('fisheyeRadius', 100),
      fisheyeCenterX: d('fisheyeCenterX', 0),
      fisheyeCenterY: d('fisheyeCenterY', 0),
      chromaticShiftX: d('chromaticShiftX', 100),
      chromaticShiftY: d('chromaticShiftY', 0),
      chromaticShiftZ: d('chromaticShiftZ', 0),
      pixelColorMode: PixelColorMode.values.firstWhere(
        (e) => e.name == j['pixelColorMode'],
        orElse: () => PixelColorMode.count,
      ),
      pixelExplicitColors: switch (j['pixelExplicitColors']) {
        final List list => [
          for (final e in list.take(4096))
            if (e is num && e.isFinite) e.toInt() & 0xFFFFFFFF,
        ],
        _ => const [0xFF000000],
      },
      pixelDither: b('pixelDither', true),
      pixelArtByDots: b('pixelArtByDots', false),
      crtAberration: d('crtAberration', 30),
      crtBleed: d('crtBleed', 30),
      animeBorderWidth: d('animeBorderWidth', 2),
      animeBorderThreshold: d('animeBorderThreshold', 20),
      outlineErosion: d('outlineErosion', 0),
      hologramBrightness: d('hologramBrightness', 0),
      hologramSaturation: d('hologramSaturation', 0),
      hologramPreset: AuroraHologramPreset.values.firstWhere(
        (e) => e.name == j['hologramPreset'],
        orElse: () => AuroraHologramPreset.silverHologram,
      ),
      hologramKeepLines: b('hologramKeepLines', true),
      bgBlendColor: i('bgBlendColor', -1),
      bgBlendDirection: d('bgBlendDirection', 315),
      bgBlendLength: d('bgBlendLength', 20),
      bgBlendBlur: d('bgBlendBlur', 6),
      bgBlendAutoLight: b('bgBlendAutoLight', true),
      bgBlendStrength: d('bgBlendStrength', 70),
      bgBlendLightStrength: d('bgBlendLightStrength', 65),
      bgBlendShadowStrength: d('bgBlendShadowStrength', 45),
      bgBlendAmbientStrength: d('bgBlendAmbientStrength', 18),
      bgBlendReflectionStrength: d('bgBlendReflectionStrength', 22),
      bgBlendColorBleed: d('bgBlendColorBleed', 35),
      bgBlendSoftness: d('bgBlendSoftness', 55),
      bgBlendSecondaryStrength: d('bgBlendSecondaryStrength', 35),
      bgBlendMaterialProtection: d('bgBlendMaterialProtection', 75),
      bgBlendToneMatch: d('bgBlendToneMatch', 50),
      bgBlendSamplingBand: d('bgBlendSamplingBand', 28),
      bgBlendLightColor: i('bgBlendLightColor', -1),
      bgBlendAmbientColor: i('bgBlendAmbientColor', -1),
      bgBlendShadowColor: i('bgBlendShadowColor', -1),
      bgBlendReflectionColor: i('bgBlendReflectionColor', -1),
      bgBlendShowAnalysis: b('bgBlendShowAnalysis', true),
      inkPoolColor: i('inkPoolColor', 0xFF000000),
      inkPoolRange: d('inkPoolRange', 12),
      inkPoolCenterWidth: d('inkPoolCenterWidth', 6),
      inkPoolMaxAngle: d('inkPoolMaxAngle', 90),
      autoLineartRoughWidth: d('autoLineartRoughWidth', 12),
      autoLineartOutputWidth: d('autoLineartOutputWidth', 2),
      autoLineartTaperLength: d('autoLineartTaperLength', 8),
      autoLineartTaper: b('autoLineartTaper', true),
      autoLineartSmoothing: d('autoLineartSmoothing', 5),
      autoLineartColor: i('autoLineartColor', 0xFF000000),
      prismBlurPx: d('prismBlurPx', 17),
      prismDirectionDegrees: d('prismDirectionDegrees', 90),
      sphereShadowColor: i('sphereShadowColor', 0x994B4270),
      sphereLightColor: i('sphereLightColor', 0x99FFF0C8),
      sphereShadowBlend: _blendModeNamed(
        j['sphereShadowBlend'],
        LayerBlendMode.multiply,
      ),
      sphereLightBlend: _blendModeNamed(
        j['sphereLightBlend'],
        LayerBlendMode.screen,
      ),
      sphereCombined: b('sphereCombined', false),
      sphereCombinedBlend: _blendModeNamed(
        j['sphereCombinedBlend'],
        LayerBlendMode.hardLight,
      ),
      sphereLightX: d('sphereLightX', 40),
      sphereLightY: d('sphereLightY', 35),
      sphereLightWidth: d('sphereLightWidth', 60),
      sphereLightHeight: d('sphereLightHeight', 60),
      sphereLightBlur: d('sphereLightBlur', 30),
      sphereShadowBlur: d('sphereShadowBlur', 30),
      watercolorBorderRange: d('watercolorBorderRange', 10),
      watercolorBorderBlur: d('watercolorBorderBlur', 2),
      watercolorBorderOpacity: d('watercolorBorderOpacity', 45),
      watercolorBorderDarken: d('watercolorBorderDarken', 40),
      watercolorBorderColorEdges: b('watercolorBorderColorEdges', true),
      monitorSize: d('monitorSize', kMonitorDefaultSize),
      monitorDistance: d('monitorDistance', kMonitorDefaultDistance),
      monitorGlow: d('monitorGlow', kMonitorDefaultGlow),
      monitorVignette: d('monitorVignette', kMonitorDefaultVignette),
    );
  }
}

/// 旧保存値の基準色（ARGB）から、その色と同じ輝度（Rec.601、白黒にした
/// ときの明るさ）のグレー値（0〜255）を求める。基準色が無い・読めない
/// 保存では中間の128。
double _legacyValueFilterLuminance(Object? color) {
  if (color is! num || !color.isFinite) return 128;
  final argb = color.toInt();
  final y =
      0.299 * ((argb >> 16) & 0xFF) +
      0.587 * ((argb >> 8) & 0xFF) +
      0.114 * (argb & 0xFF);
  return y.clamp(0, 255).toDouble();
}
