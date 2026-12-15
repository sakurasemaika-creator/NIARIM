import 'asset_tags.dart';
import 'brush_extension_defaults.dart';
import 'pixel_color_mode.dart';
import 'brush_random_settings.dart';
import 'brush_pressure_curve.dart';
import 'brush_dynamics_settings.dart';
import 'layer.dart';

enum BrushImageInkMode { dark, light, alpha, silhouette }

enum HairFoldMode { waveTopView, waveLowAngle, curlRight, curlLeft, crescent }

/// The widest stamp spacing (canvas px) the brush settings offer. Built-in
/// brushes stay within it so their settings can be reproduced in a copy.
const int kBrushSpacingMax = 200;
const double kDefaultNibWidthRatio = 2.6;
const double kMinNibWidthRatio = 0.1;
const double kMaxNibWidthRatio = 4.0;

/// 保存した整数の項目を読む。同じ値の小数（80.0）で保存されていても読む
/// （別の道具で書いたJSONは整数を小数で書くことがある）。数でない値と、
/// 整数でない小数は型の違いとして扱う。
int _wholeNumber(Object? value) {
  if (value is int) return value;
  // 小数で正確に表せる整数の範囲（2の53乗まで）だけを受ける。
  if (value is double &&
      value.abs() <= 9007199254740992 &&
      value == value.roundToDouble()) {
    return value.round();
  }
  throw FormatException('Expected a whole number, found ${value.runtimeType}');
}

/// A saved 0–100 setting added in a later version: 0 when it is missing or
/// not a number.
int _percentOrZero(Object? value) =>
    value is num && value.isFinite ? value.round().clamp(0, 100) : 0;

/// A saved brush number: a non-numeric or non-finite value (1e999 in a
/// received or hand-edited brush reads as infinity, which then cannot be
/// written back as JSON) takes [fallback]; a finite one is brought into
/// [min]..[max], the range the settings offer.
double _finiteOr(
  Object? value,
  double fallback, {
  double min = -1000000,
  double max = 1000000,
}) {
  if (value is! num || !value.isFinite) return fallback;
  return value.toDouble().clamp(min, max).toDouble();
}

/// Built-in brushes the app no longer ships (the spray). Saved data that
/// still names one (the brush list, the brush in use, quick tools,
/// shortcuts, a workspace, a received .niatra) drops it as it is read.
const retiredBuiltInBrushIds = {'Brush0013'};

/// Whether [id] names a brush in [retiredBuiltInBrushIds].
bool isRetiredBuiltInBrush(String? id) =>
    id != null && retiredBuiltInBrushIds.contains(id);

class Brush {
  final String id;
  final String name;
  final double size;
  final int opacity;
  final int spacing;
  final bool stabilization;
  final int stabilizationStrength;
  final bool pixelMode;
  final BrushPressureOnSettings pressureOn;
  final BrushPressureOffSettings pressureOff;
  final FadeMode fadeMode;
  final FadeEndpointSettings fadeIn;
  final FadeEndpointSettings fadeOut;

  /// 入り抜き：線の始点と終点に向かって太さだけを細くする（色・不透明度は
  /// 変えない）。値（%）は端での太さ、距離（px）はそこから全部の太さになる
  /// までの長さ。縁取りペンは縁取りを含む全体の形を細くする。
  final FadeMode taperMode;
  final FadeEndpointSettings taperIn;
  final FadeEndpointSettings taperOut;
  final bool strokeDecay;
  final bool isFavorite;
  final String? folderId;
  final String? customImagePath;
  final List<String> customImagePaths;
  final BrushImageSelectionMode customImageSelectionMode;
  final BrushImageInkMode imageInkMode;
  final double tipSpacingFactor;
  final double chainAspect;
  final double chainThickness;
  final bool rotation;
  final double density;
  final double scatter;
  final BrushRandomSettings randomSettings;
  final BrushPressureCurve pressureCurve;
  final BrushDynamicsSettings dynamicsSettings;
  final String? dualBrushPath;
  final double dualBrushScale;
  final double dualBrushAngle;
  final BrushDualBlendMode dualBrushBlendMode;
  final LayerBlendMode strokeBlendMode;
  final String? surfaceTexturePath;
  final int surfaceTextureStrength;
  final double surfaceTextureScale;

  /// Fixed paper/charcoal granulation in percent (0 = smooth).
  final int grainStrength;
  final double? calligraphyAngle;

  /// Horizontal scale of a flat tip before applying its angle.
  final double nibWidthRatio;
  final PixelColorMode pixelColorMode;
  final int pixelColorLevels;
  final List<int> pixelExplicitColors;
  final List<String> tags;

  final bool lateralRepeatEnabled;
  final int lateralRepeatCount;
  final double lateralRepeatSpacing;
  final bool outlineEnabled;
  final double outlineWidth;
  final int outlineColor;

  /// Whether overlapping outline-pen strokes keep their own outlines across
  /// one another. Off, a stroke merges with what the layer already shows:
  /// only the outside of the combined shape is outlined.
  final bool outlineKeepOverlap;

  /// 強弱: the outline thickens towards the apex of every curve of the
  /// stroke, from [outlineWidth] where the curve begins and ends to
  /// [outlineAccentWidth] (px) at its apex. Pressure and taper shape the
  /// stroke as a whole but never the outline's width, so this is how an
  /// outline pen's outline gets its own rhythm.
  final bool outlineAccentEnabled;
  final double outlineAccentWidth;

  /// The initial palette color when selecting this preset, if provided.
  final int? presetColor;
  final bool foldEnabled;

  /// Legacy perpendicular cuts retained for existing saved brushes.
  final bool foldFlatEnds;

  /// Departure angle in degrees relative to the inner outline's tangent.
  /// Positive values point toward the ribbon or strand's interior.
  final double foldDepartureAngle;
  final double foldCurveStartRatio;
  final double foldAngleRatio;
  final double foldTriggerDepthRatio;
  final double foldLengthRatio;
  final double foldEndTaperRatio;
  final HairFoldMode foldMode;
  final double yBranchAngle;
  final double yBranchLengthRatio;
  final double yBranchWidthRatio;
  final double yBranchEndTaperRatio;
  final BrushTipShape tipShape;

  /// 毛のすじ (0–100): streaks along the stroke where the bristles of a
  /// loaded brush run; the paint thins between them.
  final int bristleStreaks;

  /// かすれ (0–100): how dry the brush gets along a stroke. A dry brush
  /// leaves paint only where a bristle still holds enough, breaking into
  /// scratchy streaks from the edges in.
  final int dryBrush;

  const Brush({
    required this.id,
    required this.name,
    required this.size,
    required this.opacity,
    required this.spacing,
    required this.stabilization,
    required this.stabilizationStrength,
    required this.pixelMode,
    this.pressureOn = BrushPressureOnSettings.defaults,
    this.pressureOff = BrushPressureOffSettings.defaults,
    required this.fadeMode,
    this.fadeIn = FadeEndpointSettings.full,
    this.fadeOut = FadeEndpointSettings.full,
    this.taperMode = FadeMode.off,
    this.taperIn = FadeEndpointSettings.full,
    this.taperOut = FadeEndpointSettings.full,
    required this.strokeDecay,
    this.isFavorite = false,
    this.folderId,
    this.customImagePath,
    this.customImagePaths = const [],
    this.customImageSelectionMode = BrushImageSelectionMode.random,
    this.imageInkMode = BrushImageInkMode.dark,
    this.tipSpacingFactor = 0,
    this.chainAspect = .64,
    this.chainThickness = .25,
    this.rotation = false,
    this.density = 1.0,
    this.scatter = 0.0,
    this.randomSettings = BrushRandomSettings.defaults,
    this.pressureCurve = BrushPressureCurve.defaults,
    this.dynamicsSettings = BrushDynamicsSettings.defaults,
    this.dualBrushPath,
    this.dualBrushScale = 1.0,
    this.dualBrushAngle = 0,
    this.dualBrushBlendMode = BrushDualBlendMode.multiply,
    this.strokeBlendMode = LayerBlendMode.normal,
    this.surfaceTexturePath,
    this.surfaceTextureStrength = 50,
    this.surfaceTextureScale = 1.0,
    this.grainStrength = 0,
    this.calligraphyAngle,
    this.nibWidthRatio = kDefaultNibWidthRatio,
    this.pixelColorMode = PixelColorMode.none,
    this.pixelColorLevels = 8,
    this.pixelExplicitColors = const [0xFF000000],
    this.tags = const [],
    this.lateralRepeatEnabled = false,
    this.lateralRepeatCount = 1,
    this.lateralRepeatSpacing = 1.0,
    this.outlineEnabled = false,
    this.outlineWidth = 1.5,
    this.outlineColor = 0xFF000000,
    this.outlineKeepOverlap = true,
    this.outlineAccentEnabled = false,
    this.outlineAccentWidth = 4.0,
    this.presetColor,
    this.foldEnabled = false,
    this.foldFlatEnds = false,
    this.foldDepartureAngle = 0,
    this.foldCurveStartRatio = BrushExtensionDefaults.foldCurveStartRatio,
    this.foldAngleRatio = BrushExtensionDefaults.foldAngleRatio,
    this.foldTriggerDepthRatio = BrushExtensionDefaults.foldTriggerDepthRatio,
    this.foldLengthRatio = BrushExtensionDefaults.foldLengthRatio,
    this.foldEndTaperRatio = 0.35,
    this.foldMode = HairFoldMode.waveTopView,
    this.yBranchAngle = 45.0,
    this.yBranchLengthRatio = 0.6,
    this.yBranchWidthRatio = 0.08,
    this.yBranchEndTaperRatio = 0.4,
    this.tipShape = BrushTipShape.round,
    this.bristleStreaks = 0,
    this.dryBrush = 0,
  });

  List<String> get resolvedCustomImagePaths {
    if (customImagePaths.isNotEmpty) return List.unmodifiable(customImagePaths);
    final legacy = customImagePath;
    return legacy == null || legacy.isEmpty ? const [] : [legacy];
  }

  static int clampLateralRepeatCount(int value) => value.clamp(1, 10).toInt();
  static double clampNibWidthRatio(double value) => value.isFinite
      ? value.clamp(kMinNibWidthRatio, kMaxNibWidthRatio).toDouble()
      : kDefaultNibWidthRatio;

  static double clampFoldDepartureAngle(double value) => value.isFinite
      ? value
            .clamp(
              -BrushExtensionDefaults.maxFoldDepartureAngle,
              BrushExtensionDefaults.maxFoldDepartureAngle,
            )
            .toDouble()
      : 0;

  static double clampFoldRatio(double value, double fallback) =>
      value.isFinite ? value.clamp(0.0, 1.0).toDouble() : fallback;
  static double clampFoldTriggerDepthRatio(double value) => value.isFinite
      ? value
            .clamp(0.0, BrushExtensionDefaults.maxFoldTriggerDepthRatio)
            .toDouble()
      : BrushExtensionDefaults.foldTriggerDepthRatio;
  static double clampFoldAngle(double value, double fallback) =>
      value.isFinite ? value.clamp(1.0, 180.0).toDouble() : fallback;

  Brush copyWith({
    String? id,
    String? name,
    double? size,
    int? opacity,
    int? spacing,
    bool? stabilization,
    int? stabilizationStrength,
    bool? pixelMode,
    BrushPressureOnSettings? pressureOn,
    BrushPressureOffSettings? pressureOff,
    FadeMode? fadeMode,
    FadeEndpointSettings? fadeIn,
    FadeEndpointSettings? fadeOut,
    FadeMode? taperMode,
    FadeEndpointSettings? taperIn,
    FadeEndpointSettings? taperOut,
    bool? strokeDecay,
    bool? isFavorite,
    String? folderId,
    bool clearFolder = false,
    String? customImagePath,
    List<String>? customImagePaths,
    BrushImageSelectionMode? customImageSelectionMode,
    BrushImageInkMode? imageInkMode,
    double? tipSpacingFactor,
    double? chainAspect,
    double? chainThickness,
    bool? rotation,
    double? density,
    double? scatter,
    BrushRandomSettings? randomSettings,
    BrushPressureCurve? pressureCurve,
    BrushDynamicsSettings? dynamicsSettings,
    String? dualBrushPath,
    bool clearDualBrush = false,
    double? dualBrushScale,
    double? dualBrushAngle,
    BrushDualBlendMode? dualBrushBlendMode,
    LayerBlendMode? strokeBlendMode,
    String? surfaceTexturePath,
    bool clearSurfaceTexture = false,
    int? surfaceTextureStrength,
    double? surfaceTextureScale,
    int? grainStrength,
    double? calligraphyAngle,
    double? nibWidthRatio,
    bool clearCalligraphyAngle = false,
    bool clearCustomImages = false,
    PixelColorMode? pixelColorMode,
    int? pixelColorLevels,
    List<int>? pixelExplicitColors,
    List<String>? tags,
    bool? lateralRepeatEnabled,
    int? lateralRepeatCount,
    double? lateralRepeatSpacing,
    bool? outlineEnabled,
    double? outlineWidth,
    int? outlineColor,
    bool? outlineKeepOverlap,
    bool? outlineAccentEnabled,
    double? outlineAccentWidth,
    int? presetColor,
    bool? foldEnabled,
    bool? foldFlatEnds,
    double? foldDepartureAngle,
    double? foldCurveStartRatio,
    double? foldAngleRatio,
    double? foldTriggerDepthRatio,
    double? foldLengthRatio,
    double? foldEndTaperRatio,
    HairFoldMode? foldMode,
    double? yBranchAngle,
    double? yBranchLengthRatio,
    double? yBranchWidthRatio,
    double? yBranchEndTaperRatio,
    BrushTipShape? tipShape,
    int? bristleStreaks,
    int? dryBrush,
  }) => Brush(
    id: id ?? this.id,
    name: name ?? this.name,
    size: size ?? this.size,
    opacity: opacity ?? this.opacity,
    spacing: spacing ?? this.spacing,
    stabilization: stabilization ?? this.stabilization,
    stabilizationStrength: stabilizationStrength ?? this.stabilizationStrength,
    pixelMode: pixelMode ?? this.pixelMode,
    pressureOn: pressureOn ?? this.pressureOn,
    pressureOff: pressureOff ?? this.pressureOff,
    fadeMode: fadeMode ?? this.fadeMode,
    fadeIn: fadeIn ?? this.fadeIn,
    fadeOut: fadeOut ?? this.fadeOut,
    taperMode: taperMode ?? this.taperMode,
    taperIn: taperIn ?? this.taperIn,
    taperOut: taperOut ?? this.taperOut,
    strokeDecay: strokeDecay ?? this.strokeDecay,
    isFavorite: isFavorite ?? this.isFavorite,
    folderId: clearFolder ? null : (folderId ?? this.folderId),
    customImagePath: clearCustomImages
        ? null
        : customImagePath ?? this.customImagePath,
    customImagePaths: clearCustomImages
        ? const []
        : customImagePaths ?? this.customImagePaths,
    customImageSelectionMode:
        customImageSelectionMode ?? this.customImageSelectionMode,
    imageInkMode: imageInkMode ?? this.imageInkMode,
    tipSpacingFactor: tipSpacingFactor ?? this.tipSpacingFactor,
    chainAspect: chainAspect ?? this.chainAspect,
    chainThickness: chainThickness ?? this.chainThickness,
    rotation: rotation ?? this.rotation,
    density: density ?? this.density,
    scatter: scatter ?? this.scatter,
    randomSettings: randomSettings ?? this.randomSettings,
    pressureCurve: pressureCurve ?? this.pressureCurve,
    dynamicsSettings: dynamicsSettings ?? this.dynamicsSettings,
    dualBrushPath: clearDualBrush || clearCustomImages ||
            (customImagePaths != null && !customImagePaths.contains(dualBrushPath ?? this.dualBrushPath))
        ? null : dualBrushPath ?? this.dualBrushPath,
    dualBrushScale: _finiteOr(dualBrushScale, this.dualBrushScale, min: 0.1, max: 4),
    dualBrushAngle: _finiteOr(dualBrushAngle, this.dualBrushAngle, min: -180, max: 180),
    dualBrushBlendMode: dualBrushBlendMode ?? this.dualBrushBlendMode,
    strokeBlendMode: strokeBlendMode ?? this.strokeBlendMode,
    surfaceTexturePath: clearSurfaceTexture
        ? null
        : surfaceTexturePath ?? this.surfaceTexturePath,
    surfaceTextureStrength: (surfaceTextureStrength ?? this.surfaceTextureStrength).clamp(0, 100).toInt(),
    surfaceTextureScale: _finiteOr(surfaceTextureScale, this.surfaceTextureScale, min: 0.05, max: 20),
    grainStrength: (grainStrength ?? this.grainStrength).clamp(0, 100),
    calligraphyAngle: clearCalligraphyAngle
        ? null
        : calligraphyAngle ?? this.calligraphyAngle,
    nibWidthRatio: clampNibWidthRatio(nibWidthRatio ?? this.nibWidthRatio),
    pixelColorMode: pixelColorMode ?? this.pixelColorMode,
    pixelColorLevels: pixelColorLevels ?? this.pixelColorLevels,
    pixelExplicitColors: pixelExplicitColors ?? this.pixelExplicitColors,
    tags: tags ?? this.tags,
    lateralRepeatEnabled: lateralRepeatEnabled ?? this.lateralRepeatEnabled,
    lateralRepeatCount: clampLateralRepeatCount(
      lateralRepeatCount ?? this.lateralRepeatCount,
    ),
    lateralRepeatSpacing: lateralRepeatSpacing ?? this.lateralRepeatSpacing,
    outlineEnabled: outlineEnabled ?? this.outlineEnabled,
    outlineWidth: outlineWidth ?? this.outlineWidth,
    outlineColor: outlineColor ?? this.outlineColor,
    outlineKeepOverlap: outlineKeepOverlap ?? this.outlineKeepOverlap,
    outlineAccentEnabled: outlineAccentEnabled ?? this.outlineAccentEnabled,
    outlineAccentWidth: outlineAccentWidth ?? this.outlineAccentWidth,
    presetColor: presetColor ?? this.presetColor,
    foldEnabled: foldEnabled ?? this.foldEnabled,
    foldFlatEnds: foldFlatEnds ?? this.foldFlatEnds,
    foldDepartureAngle: clampFoldDepartureAngle(
      foldDepartureAngle ?? this.foldDepartureAngle,
    ),
    foldCurveStartRatio: clampFoldRatio(
      foldCurveStartRatio ?? this.foldCurveStartRatio,
      BrushExtensionDefaults.foldCurveStartRatio,
    ),
    foldAngleRatio: clampFoldRatio(
      foldAngleRatio ?? this.foldAngleRatio,
      BrushExtensionDefaults.foldAngleRatio,
    ),
    foldTriggerDepthRatio: clampFoldTriggerDepthRatio(
      foldTriggerDepthRatio ?? this.foldTriggerDepthRatio,
    ),
    foldLengthRatio: clampFoldRatio(
      foldLengthRatio ?? this.foldLengthRatio,
      BrushExtensionDefaults.foldLengthRatio,
    ),
    foldEndTaperRatio: clampFoldRatio(
      foldEndTaperRatio ?? this.foldEndTaperRatio,
      .35,
    ),
    foldMode: foldMode ?? this.foldMode,
    yBranchAngle: yBranchAngle ?? this.yBranchAngle,
    yBranchLengthRatio: yBranchLengthRatio ?? this.yBranchLengthRatio,
    yBranchWidthRatio: yBranchWidthRatio ?? this.yBranchWidthRatio,
    yBranchEndTaperRatio: yBranchEndTaperRatio ?? this.yBranchEndTaperRatio,
    tipShape: tipShape ?? this.tipShape,
    bristleStreaks: (bristleStreaks ?? this.bristleStreaks).clamp(0, 100),
    dryBrush: (dryBrush ?? this.dryBrush).clamp(0, 100),
  );

  /// Whether the ends' width comes from the fade fields: an outline pen
  /// built in code with only a fade (the way an outline pen was shaped
  /// before 入り抜き existed; saved ones are moved to 入り抜き when read).
  bool get _shapesWithFade =>
      outlineEnabled && taperMode == FadeMode.off && fadeMode != FadeMode.off;

  /// 入り抜き as drawn: how the width narrows towards the ends.
  FadeMode get shapeTaperMode => _shapesWithFade ? fadeMode : taperMode;
  FadeEndpointSettings get shapeTaperIn => _shapesWithFade ? fadeIn : taperIn;
  FadeEndpointSettings get shapeTaperOut =>
      _shapesWithFade ? fadeOut : taperOut;

  /// フェード as drawn: how the colour fades towards the ends. An outline
  /// pen never fades (its ends change only its shape).
  FadeMode get colourFadeMode => outlineEnabled ? FadeMode.off : fadeMode;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'size': size,
    'opacity': opacity,
    'spacing': spacing,
    'stabilization': stabilization,
    'stabilizationStrength': stabilizationStrength,
    'pixelMode': pixelMode,
    'pressureOn': pressureOn.toJson(),
    'pressureOff': pressureOff.toJson(),
    'fadeMode': fadeMode.name,
    'fadeIn': fadeIn.toJson(),
    'fadeOut': fadeOut.toJson(),
    'strokeDecay': strokeDecay,
    'isFavorite': isFavorite,
    'folderId': folderId,
    'customImagePath': customImagePath,
    'customImagePaths': customImagePaths,
    'customImageSelectionMode': customImageSelectionMode.name,
    'imageInkMode': imageInkMode.name,
    'tipSpacingFactor': tipSpacingFactor,
    'chainAspect': chainAspect,
    'chainThickness': chainThickness,
    'rotation': rotation,
    'density': density,
    'scatter': scatter,
    'grainStrength': grainStrength,
    'calligraphyAngle': calligraphyAngle,
    if (nibWidthRatio != kDefaultNibWidthRatio)
      'nibWidthRatio': clampNibWidthRatio(nibWidthRatio),
    'pixelColorMode': pixelColorMode.name,
    'pixelColorLevels': pixelColorLevels,
    'pixelExplicitColors': pixelExplicitColors,
    'tags': tags,
    'lateralRepeatEnabled': lateralRepeatEnabled,
    'lateralRepeatCount': clampLateralRepeatCount(lateralRepeatCount),
    'lateralRepeatSpacing': lateralRepeatSpacing,
    'outlineEnabled': outlineEnabled,
    'outlineWidth': outlineWidth,
    'outlineColor': outlineColor,
    'outlineKeepOverlap': outlineKeepOverlap,
    'outlineAccentEnabled': outlineAccentEnabled,
    'outlineAccentWidth': outlineAccentWidth,
    if (presetColor != null) 'presetColor': presetColor,
    'foldEnabled': foldEnabled,
    if (foldFlatEnds) 'foldFlatEnds': true,
    'foldDepartureAngle': clampFoldDepartureAngle(foldDepartureAngle),
    'foldCurveStartRatio': clampFoldRatio(
      foldCurveStartRatio,
      BrushExtensionDefaults.foldCurveStartRatio,
    ),
    'foldAngleRatio': clampFoldRatio(
      foldAngleRatio,
      BrushExtensionDefaults.foldAngleRatio,
    ),
    'foldTriggerDepthRatio': clampFoldTriggerDepthRatio(foldTriggerDepthRatio),
    'foldLengthRatio': clampFoldRatio(
      foldLengthRatio,
      BrushExtensionDefaults.foldLengthRatio,
    ),
    'foldEndTaperRatio': clampFoldRatio(foldEndTaperRatio, .35),
    'foldMode': foldMode.name,
    'yBranchAngle': yBranchAngle,
    'yBranchLengthRatio': yBranchLengthRatio,
    'yBranchWidthRatio': yBranchWidthRatio,
    'yBranchEndTaperRatio': yBranchEndTaperRatio,
    'tipShape': tipShape.name,
    // Last, so a brush QR code made before 入り抜き existed (its values in
    // the order of the keys) still reads: it just ends before these.
    'taperMode': taperMode.name,
    'taperIn': taperIn.toJson(),
    'taperOut': taperOut.toJson(),
    // After 入り抜き for the same reason: older QR codes end before these.
    'bristleStreaks': bristleStreaks,
    'dryBrush': dryBrush,
    // Appended to preserve the positional v1 brush QR schema for older codes.
    'randomSettings': randomSettings.toJson(),
    'pressureCurve': pressureCurve.toJson(),
    'surfaceTexturePath': surfaceTexturePath,
    'surfaceTextureStrength': surfaceTextureStrength,
    'surfaceTextureScale': surfaceTextureScale,
    'dynamicsSettings': dynamicsSettings.toJson(),
    'dualBrushPath': dualBrushPath,
    'dualBrushScale': dualBrushScale,
    'dualBrushAngle': dualBrushAngle,
    'dualBrushBlendMode': dualBrushBlendMode.name,
    'strokeBlendMode': strokeBlendMode.name,
  };

  factory Brush.fromJson(Map<String, dynamic> j) {
    final ends = BrushEnds.read(j);
    return Brush(
      id: j['id'] as String,
      name: j['name'] as String,
      size: _finiteOr(j['size'], 10, min: 1, max: 500),
      opacity: _wholeNumber(j['opacity']).clamp(0, 100),
      spacing: _wholeNumber(j['spacing']).clamp(0, kBrushSpacingMax),
      stabilization: j['stabilization'] as bool,
      stabilizationStrength: _wholeNumber(
        j['stabilizationStrength'],
      ).clamp(0, 100),
      pixelMode: (j['pixelMode'] ?? j['dotPenMode']) as bool? ?? false,
      pressureOn: BrushPressureOnSettings.fromJson(
        j['pressureOn'] as Map<String, dynamic>,
      ),
      pressureOff: BrushPressureOffSettings.fromJson(
        j['pressureOff'] as Map<String, dynamic>,
      ),
      fadeMode: ends.fadeMode,
      fadeIn: ends.fadeIn,
      fadeOut: ends.fadeOut,
      taperMode: ends.taperMode,
      taperIn: ends.taperIn,
      taperOut: ends.taperOut,
      strokeDecay: j['strokeDecay'] as bool,
      isFavorite: j['isFavorite'] as bool? ?? false,
      folderId: j['folderId'] as String?,
      customImagePath: j['customImagePath'] as String?,
      customImagePaths:
          (j['customImagePaths'] as List<dynamic>?)
              ?.whereType<String>()
              .toList() ??
          const [],
      customImageSelectionMode: BrushImageSelectionMode.values.firstWhere(
        (e) => e.name == j['customImageSelectionMode'],
        orElse: () => BrushImageSelectionMode.random,
      ),
      imageInkMode: BrushImageInkMode.values.firstWhere(
        (e) => e.name == j['imageInkMode'],
        // Older snapshots did not store the source-ink setting. Preserve their
        // bundled light-on-dark material once, then serialize an explicit mode.
        orElse: () =>
            j['imageInkMode'] == null &&
                [
                  j['customImagePath'],
                  ...?j['customImagePaths'] as List<dynamic>?,
                ].whereType<String>().any(
                  (path) => path.startsWith('assets/brushes/bangs_'),
                )
            ? BrushImageInkMode.light
            : BrushImageInkMode.dark,
      ),
      tipSpacingFactor: _finiteOr(j['tipSpacingFactor'], 0, min: 0, max: 100),
      chainAspect: _finiteOr(j['chainAspect'], .64, min: 0, max: 100),
      chainThickness: _finiteOr(j['chainThickness'], .25, min: 0, max: 100),
      rotation: j['rotation'] as bool? ?? false,
      density: _finiteOr(j['density'], 1, min: 0, max: 100),
      scatter: _finiteOr(j['scatter'], 0, min: 0, max: 10000),
      grainStrength: _percentOrZero(j['grainStrength']),
      calligraphyAngle: j['verticalNib'] == true
          ? 0
          : j['calligraphyAngle'] is num &&
                (j['calligraphyAngle'] as num).isFinite
          ? _finiteOr(j['calligraphyAngle'], 0, min: -360, max: 360)
          : null,
      nibWidthRatio: clampNibWidthRatio(
        (j['nibWidthRatio'] as num?)?.toDouble() ??
            (j['verticalNib'] == true ? .38 : kDefaultNibWidthRatio),
      ),
      pixelColorMode: PixelColorMode.values.firstWhere(
        (e) => e.name == j['pixelColorMode'],
        orElse: () => PixelColorMode.none,
      ),
      pixelColorLevels: j['pixelColorLevels'] == null
          ? 8
          : _wholeNumber(j['pixelColorLevels']),
      pixelExplicitColors:
          (j['pixelExplicitColors'] as List<dynamic>?)
              ?.map(_wholeNumber)
              .toList() ??
          const [0xFF000000],
      tags: parseTags(j['tags']),
      lateralRepeatEnabled: j['lateralRepeatEnabled'] as bool? ?? false,
      lateralRepeatCount: clampLateralRepeatCount(
        _finiteOr(j['lateralRepeatCount'], 1).round(),
      ),
      lateralRepeatSpacing: _finiteOr(
        j['lateralRepeatSpacing'],
        1,
        min: 0,
        max: 100,
      ),
      outlineEnabled: j['outlineEnabled'] as bool? ?? false,
      outlineWidth: _finiteOr(j['outlineWidth'], 1.5, min: 0, max: 500),
      outlineColor: _finiteOr(
        j['outlineColor'],
        0xFF000000,
        min: 0,
        max: 0xFFFFFFFF,
      ).round(),
      outlineKeepOverlap: j['outlineKeepOverlap'] as bool? ?? true,
      outlineAccentEnabled: j['outlineAccentEnabled'] as bool? ?? false,
      outlineAccentWidth: _finiteOr(
        j['outlineAccentWidth'],
        4,
        min: 0,
        max: 500,
      ),
      presetColor: j['presetColor'] is num && (j['presetColor'] as num).isFinite
          ? _finiteOr(j['presetColor'], 0, min: 0, max: 0xFFFFFFFF).round()
          : null,
      foldEnabled: j['foldEnabled'] as bool? ?? false,
      foldFlatEnds: j['foldFlatEnds'] as bool? ?? false,
      foldDepartureAngle: clampFoldDepartureAngle(
        j['foldDepartureAngle'] is num
            ? (j['foldDepartureAngle'] as num).toDouble()
            : 0,
      ),
      foldCurveStartRatio: clampFoldRatio(
        (j['foldCurveStartRatio'] as num?)?.toDouble() ??
            BrushExtensionDefaults.foldCurveStartRatio,
        BrushExtensionDefaults.foldCurveStartRatio,
      ),
      foldAngleRatio: clampFoldRatio(
        (j['foldAngleRatio'] as num?)?.toDouble() ??
            BrushExtensionDefaults.foldAngleRatio,
        BrushExtensionDefaults.foldAngleRatio,
      ),
      foldTriggerDepthRatio: clampFoldTriggerDepthRatio(
        (j['foldTriggerDepthRatio'] as num?)?.toDouble() ??
            (j['foldCrescentDepthThreshold'] as num?)?.toDouble() ??
            BrushExtensionDefaults.foldTriggerDepthRatio,
      ),
      foldLengthRatio: clampFoldRatio(
        (j['foldLengthRatio'] as num?)?.toDouble() ??
            BrushExtensionDefaults.foldLengthRatio,
        BrushExtensionDefaults.foldLengthRatio,
      ),
      foldEndTaperRatio: clampFoldRatio(
        (j['foldEndTaperRatio'] as num?)?.toDouble() ?? .35,
        .35,
      ),
      foldMode: HairFoldMode.values.firstWhere(
        (e) => e.name == j['foldMode'],
        orElse: () => HairFoldMode.waveTopView,
      ),
      yBranchAngle: _finiteOr(j['yBranchAngle'], 45, min: -360, max: 360),
      yBranchLengthRatio: _finiteOr(
        j['yBranchLengthRatio'],
        .6,
        min: 0,
        max: 100,
      ),
      yBranchWidthRatio: _finiteOr(
        j['yBranchWidthRatio'],
        .08,
        min: 0,
        max: 100,
      ),
      yBranchEndTaperRatio: _finiteOr(
        j['yBranchEndTaperRatio'],
        .4,
        min: 0,
        max: 100,
      ),
      tipShape: BrushTipShape.values.firstWhere(
        (e) => e.name == j['tipShape'],
        orElse: () => BrushTipShape.round,
      ),
      bristleStreaks: _percentOrZero(j['bristleStreaks']),
      dryBrush: _percentOrZero(j['dryBrush']),
      randomSettings: BrushRandomSettings.fromJson(j['randomSettings']),
      pressureCurve: BrushPressureCurve.fromJson(j['pressureCurve']),
      surfaceTexturePath: j['surfaceTexturePath'] is String && (j['surfaceTexturePath'] as String).isNotEmpty
          ? j['surfaceTexturePath'] as String
          : null,
      surfaceTextureStrength: j['surfaceTextureStrength'] == null ? 50 : _percentOrZero(j['surfaceTextureStrength']),
      surfaceTextureScale: _finiteOr(j['surfaceTextureScale'], 1, min: 0.05, max: 20),
      dynamicsSettings: BrushDynamicsSettings.fromJson(j['dynamicsSettings']),
      dualBrushPath: j['dualBrushPath'] is String && (j['dualBrushPath'] as String).isNotEmpty ? j['dualBrushPath'] as String : null,
      dualBrushScale: _finiteOr(j['dualBrushScale'], 1, min: 0.1, max: 4),
      dualBrushAngle: _finiteOr(j['dualBrushAngle'], 0, min: -180, max: 180),
      dualBrushBlendMode: BrushDualBlendMode.values.firstWhere((e)=>e.name==j['dualBrushBlendMode'],orElse:()=>BrushDualBlendMode.multiply),
      strokeBlendMode: LayerBlendMode.values.firstWhere((e)=>e.name==j['strokeBlendMode'],orElse:()=>LayerBlendMode.normal),
    );
  }
}

class PressureRangeSetting {
  final bool enabled;
  final int weak;
  final int strong;
  const PressureRangeSetting({
    required this.enabled,
    required this.weak,
    required this.strong,
  });
  PressureRangeSetting copyWith({bool? enabled, int? weak, int? strong}) =>
      PressureRangeSetting(
        enabled: enabled ?? this.enabled,
        weak: weak ?? this.weak,
        strong: strong ?? this.strong,
      );
  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'weak': weak,
    'strong': strong,
  };
  factory PressureRangeSetting.fromJson(Map<String, dynamic> j) =>
      PressureRangeSetting(
        enabled: j['enabled'] as bool,
        weak: _wholeNumber(j['weak']),
        strong: _wholeNumber(j['strong']),
      );
  @override
  bool operator ==(Object other) =>
      other is PressureRangeSetting &&
      enabled == other.enabled &&
      weak == other.weak &&
      strong == other.strong;
  @override
  int get hashCode => Object.hash(enabled, weak, strong);
}

class FixedBrushSetting {
  final bool enabled;
  final int value;
  const FixedBrushSetting({required this.enabled, required this.value});
  FixedBrushSetting copyWith({bool? enabled, int? value}) => FixedBrushSetting(
    enabled: enabled ?? this.enabled,
    value: value ?? this.value,
  );
  Map<String, dynamic> toJson() => {'enabled': enabled, 'value': value};
  factory FixedBrushSetting.fromJson(Map<String, dynamic> j) =>
      FixedBrushSetting(
        enabled: j['enabled'] as bool,
        value: _wholeNumber(j['value']),
      );
  @override
  bool operator ==(Object other) =>
      other is FixedBrushSetting &&
      enabled == other.enabled &&
      value == other.value;
  @override
  int get hashCode => Object.hash(enabled, value);
}

class PressureMixingOnSetting {
  final bool enabled;
  final BrushMixingMode mode;

  /// 混色度合い（0〜100）：筆圧が弱い時・強い時。
  final int weakRate;
  final int strongRate;

  /// 1 is darker, 3 is neutral, and 5 is brighter (油彩風).
  final int brightnessCorrection;

  /// 色延び（0〜100、油彩風）：拾った色をどこまで引きずるか（次の色の上へ、
  /// 紙の上へ。最大でブラシの幅の6倍）。
  final int stretch;

  /// 水分量（0〜100、水彩風）：塗り全体の水っぽさ。既定（50）までは選んだ
  /// 色のまま、多いほど薄く透け、下の色となじみ、筆の外へ広くにじみ、縁が
  /// 柔らかく、むらが出る。少ないほどくっきりして広がらず、下の色と混ざり
  /// にくい。
  final int water;

  /// 絵具量（0〜100、水彩風）：多いほど色が濃い（既定の60で選んだ色）。
  final int pigment;

  /// にじみ（0〜100、水彩風）：乾くときに水が筆の外へどこまで、どれだけ
  /// 不揃いに運ぶか（水分量が多いほど遠くまで。水が無ければ広がらない）。
  final int bleed;

  /// むら（0〜100、水彩風）：紙の目と顔料のむらの強さ（選んだ色の前後に
  /// 濃く・薄く）。0なら均一にパキッと塗れる。
  final int texture;

  /// 境界のぼかし（0〜100、水彩風）：0は縁がくっきり、大きいほど縁へ
  /// 向かってなめらかに薄れるグラデーションになる（水分量が多いと、その
  /// 上にさらに柔らかくなる）。
  final int softEdge;
  const PressureMixingOnSetting({
    required this.enabled,
    required this.mode,
    required this.weakRate,
    required this.strongRate,
    this.brightnessCorrection = 3,
    this.stretch = kDefaultMixingStretch,
    this.water = kDefaultMixingWater,
    this.pigment = kDefaultMixingPigment,
    this.bleed = kDefaultMixingBleed,
    this.texture = kDefaultMixingTexture,
    this.softEdge = kDefaultMixingSoftEdge,
  });
  PressureMixingOnSetting copyWith({
    bool? enabled,
    BrushMixingMode? mode,
    int? weakRate,
    int? strongRate,
    int? brightnessCorrection,
    int? stretch,
    int? water,
    int? pigment,
    int? bleed,
    int? texture,
    int? softEdge,
  }) => PressureMixingOnSetting(
    enabled: enabled ?? this.enabled,
    mode: mode ?? this.mode,
    weakRate: weakRate ?? this.weakRate,
    strongRate: strongRate ?? this.strongRate,
    brightnessCorrection: brightnessCorrection ?? this.brightnessCorrection,
    stretch: stretch ?? this.stretch,
    water: water ?? this.water,
    pigment: pigment ?? this.pigment,
    bleed: bleed ?? this.bleed,
    texture: texture ?? this.texture,
    softEdge: softEdge ?? this.softEdge,
  );
  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'mode': mode.name,
    'weakRate': weakRate,
    'strongRate': strongRate,
    'brightnessCorrection': brightnessCorrection,
    'stretch': stretch,
    'water': water,
    'pigment': pigment,
    'bleed': bleed,
    'texture': texture,
    'softEdge': softEdge,
  };
  factory PressureMixingOnSetting.fromJson(Map<String, dynamic> j) =>
      PressureMixingOnSetting(
        enabled: j['enabled'] as bool,
        mode: _parseBrushMixingMode(j['mode']),
        weakRate: _wholeNumber(j['weakRate']),
        strongRate: _wholeNumber(j['strongRate']),
        brightnessCorrection:
            ((j['brightnessCorrection'] as num?)?.toInt() ?? 3)
                .clamp(1, 5)
                .toInt(),
        stretch: _percent(j['stretch'], kDefaultMixingStretch),
        water: _percent(j['water'], kDefaultMixingWater),
        pigment: _percent(j['pigment'], kDefaultMixingPigment),
        bleed: _percent(j['bleed'], kDefaultMixingBleed),
        texture: _percent(j['texture'], kDefaultMixingTexture),
        softEdge: _percent(j['softEdge'], kDefaultMixingSoftEdge),
      );
  @override
  bool operator ==(Object other) =>
      other is PressureMixingOnSetting &&
      enabled == other.enabled &&
      mode == other.mode &&
      weakRate == other.weakRate &&
      strongRate == other.strongRate &&
      brightnessCorrection == other.brightnessCorrection &&
      stretch == other.stretch &&
      water == other.water &&
      pigment == other.pigment &&
      bleed == other.bleed &&
      texture == other.texture &&
      softEdge == other.softEdge;
  @override
  int get hashCode => Object.hash(
    enabled,
    mode,
    weakRate,
    strongRate,
    brightnessCorrection,
    stretch,
    water,
    pigment,
    bleed,
    texture,
    softEdge,
  );
}

class PressureMixingOffSetting {
  final bool enabled;
  final BrushMixingMode mode;

  /// 混色度合い（0〜100）。
  final int rate;

  /// See [PressureMixingOnSetting.brightnessCorrection].
  final int brightnessCorrection;

  /// See [PressureMixingOnSetting.stretch].
  final int stretch;

  /// See [PressureMixingOnSetting.water].
  final int water;

  /// See [PressureMixingOnSetting.pigment].
  final int pigment;

  /// See [PressureMixingOnSetting.bleed].
  final int bleed;

  /// See [PressureMixingOnSetting.texture].
  final int texture;

  /// See [PressureMixingOnSetting.softEdge].
  final int softEdge;
  const PressureMixingOffSetting({
    required this.enabled,
    required this.mode,
    required this.rate,
    this.brightnessCorrection = 3,
    this.stretch = kDefaultMixingStretch,
    this.water = kDefaultMixingWater,
    this.pigment = kDefaultMixingPigment,
    this.bleed = kDefaultMixingBleed,
    this.texture = kDefaultMixingTexture,
    this.softEdge = kDefaultMixingSoftEdge,
  });
  PressureMixingOffSetting copyWith({
    bool? enabled,
    BrushMixingMode? mode,
    int? rate,
    int? brightnessCorrection,
    int? stretch,
    int? water,
    int? pigment,
    int? bleed,
    int? texture,
    int? softEdge,
  }) => PressureMixingOffSetting(
    enabled: enabled ?? this.enabled,
    mode: mode ?? this.mode,
    rate: rate ?? this.rate,
    brightnessCorrection: brightnessCorrection ?? this.brightnessCorrection,
    stretch: stretch ?? this.stretch,
    water: water ?? this.water,
    pigment: pigment ?? this.pigment,
    bleed: bleed ?? this.bleed,
    texture: texture ?? this.texture,
    softEdge: softEdge ?? this.softEdge,
  );
  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'mode': mode.name,
    'rate': rate,
    'brightnessCorrection': brightnessCorrection,
    'stretch': stretch,
    'water': water,
    'pigment': pigment,
    'bleed': bleed,
    'texture': texture,
    'softEdge': softEdge,
  };
  factory PressureMixingOffSetting.fromJson(Map<String, dynamic> j) =>
      PressureMixingOffSetting(
        enabled: j['enabled'] as bool,
        mode: _parseBrushMixingMode(j['mode']),
        rate: _wholeNumber(j['rate']),
        brightnessCorrection:
            ((j['brightnessCorrection'] as num?)?.toInt() ?? 3)
                .clamp(1, 5)
                .toInt(),
        stretch: _percent(j['stretch'], kDefaultMixingStretch),
        water: _percent(j['water'], kDefaultMixingWater),
        pigment: _percent(j['pigment'], kDefaultMixingPigment),
        bleed: _percent(j['bleed'], kDefaultMixingBleed),
        texture: _percent(j['texture'], kDefaultMixingTexture),
        softEdge: _percent(j['softEdge'], kDefaultMixingSoftEdge),
      );
  @override
  bool operator ==(Object other) =>
      other is PressureMixingOffSetting &&
      enabled == other.enabled &&
      mode == other.mode &&
      rate == other.rate &&
      brightnessCorrection == other.brightnessCorrection &&
      stretch == other.stretch &&
      water == other.water &&
      pigment == other.pigment &&
      bleed == other.bleed &&
      texture == other.texture &&
      softEdge == other.softEdge;
  @override
  int get hashCode => Object.hash(
    enabled,
    mode,
    rate,
    brightnessCorrection,
    stretch,
    water,
    pigment,
    bleed,
    texture,
    softEdge,
  );
}

class BrushPressureOnSettings {
  final PressureRangeSetting size;
  final PressureRangeSetting opacity;
  final PressureRangeSetting blur;
  final PressureRangeSetting edgeJitter;
  final PressureMixingOnSetting mixing;
  const BrushPressureOnSettings({
    required this.size,
    required this.opacity,
    required this.blur,
    required this.edgeJitter,
    required this.mixing,
  });
  static const defaults = BrushPressureOnSettings(
    size: PressureRangeSetting(enabled: false, weak: 100, strong: 100),
    opacity: PressureRangeSetting(enabled: false, weak: 100, strong: 100),
    blur: PressureRangeSetting(enabled: false, weak: 0, strong: 0),
    edgeJitter: PressureRangeSetting(enabled: false, weak: 0, strong: 0),
    mixing: PressureMixingOnSetting(
      enabled: false,
      mode: BrushMixingMode.oil,
      weakRate: 0,
      strongRate: 0,
    ),
  );
  BrushPressureOnSettings copyWith({
    PressureRangeSetting? size,
    PressureRangeSetting? opacity,
    PressureRangeSetting? blur,
    PressureRangeSetting? edgeJitter,
    PressureMixingOnSetting? mixing,
  }) => BrushPressureOnSettings(
    size: size ?? this.size,
    opacity: opacity ?? this.opacity,
    blur: blur ?? this.blur,
    edgeJitter: edgeJitter ?? this.edgeJitter,
    mixing: mixing ?? this.mixing,
  );
  Map<String, dynamic> toJson() => {
    'size': size.toJson(),
    'opacity': opacity.toJson(),
    'blur': blur.toJson(),
    'edgeJitter': edgeJitter.toJson(),
    'mixing': mixing.toJson(),
  };
  factory BrushPressureOnSettings.fromJson(Map<String, dynamic> j) =>
      BrushPressureOnSettings(
        size: PressureRangeSetting.fromJson(j['size'] as Map<String, dynamic>),
        opacity: PressureRangeSetting.fromJson(
          j['opacity'] as Map<String, dynamic>,
        ),
        blur: PressureRangeSetting.fromJson(j['blur'] as Map<String, dynamic>),
        edgeJitter: PressureRangeSetting.fromJson(
          j['edgeJitter'] as Map<String, dynamic>,
        ),
        mixing: PressureMixingOnSetting.fromJson(
          j['mixing'] as Map<String, dynamic>,
        ),
      );
  @override
  bool operator ==(Object other) =>
      other is BrushPressureOnSettings &&
      size == other.size &&
      opacity == other.opacity &&
      blur == other.blur &&
      edgeJitter == other.edgeJitter &&
      mixing == other.mixing;
  @override
  int get hashCode => Object.hash(size, opacity, blur, edgeJitter, mixing);
}

class BrushPressureOffSettings {
  final FixedBrushSetting blur;
  final FixedBrushSetting edgeJitter;
  final PressureMixingOffSetting mixing;
  const BrushPressureOffSettings({
    required this.blur,
    required this.edgeJitter,
    required this.mixing,
  });
  static const defaults = BrushPressureOffSettings(
    blur: FixedBrushSetting(enabled: false, value: 0),
    edgeJitter: FixedBrushSetting(enabled: false, value: 0),
    mixing: PressureMixingOffSetting(
      enabled: false,
      mode: BrushMixingMode.oil,
      rate: 0,
    ),
  );
  BrushPressureOffSettings copyWith({
    FixedBrushSetting? blur,
    FixedBrushSetting? edgeJitter,
    PressureMixingOffSetting? mixing,
  }) => BrushPressureOffSettings(
    blur: blur ?? this.blur,
    edgeJitter: edgeJitter ?? this.edgeJitter,
    mixing: mixing ?? this.mixing,
  );
  Map<String, dynamic> toJson() => {
    'blur': blur.toJson(),
    'edgeJitter': edgeJitter.toJson(),
    'mixing': mixing.toJson(),
  };
  factory BrushPressureOffSettings.fromJson(Map<String, dynamic> j) =>
      BrushPressureOffSettings(
        blur: FixedBrushSetting.fromJson(j['blur'] as Map<String, dynamic>),
        edgeJitter: FixedBrushSetting.fromJson(
          j['edgeJitter'] as Map<String, dynamic>,
        ),
        mixing: PressureMixingOffSetting.fromJson(
          j['mixing'] as Map<String, dynamic>,
        ),
      );
  @override
  bool operator ==(Object other) =>
      other is BrushPressureOffSettings &&
      blur == other.blur &&
      edgeJitter == other.edgeJitter &&
      mixing == other.mixing;
  @override
  int get hashCode => Object.hash(blur, edgeJitter, mixing);
}

enum FadeMode { off, weak, medium, strong, custom }

enum BrushTipShape { round, hollowSquare, hexagon, chainLink, ballChain }

enum BrushImageSelectionMode { random, sequential, randomPerStamp }

class FadeEndpointSettings {
  final double value;
  final double rangePx;
  const FadeEndpointSettings({required this.value, required this.rangePx});
  static const full = FadeEndpointSettings(value: 100, rangePx: 500);
  FadeEndpointSettings copyWith({double? value, double? rangePx}) =>
      FadeEndpointSettings(
        value: value ?? this.value,
        rangePx: rangePx ?? this.rangePx,
      );
  Map<String, dynamic> toJson() => {'value': value, 'rangePx': rangePx};
  factory FadeEndpointSettings.fromJson(Map<String, dynamic> j) =>
      FadeEndpointSettings(
        value: _finiteOr(j['value'], 100, min: 0, max: 100),
        rangePx: _finiteOr(j['rangePx'], 500, min: 0, max: 100000),
      );

  /// [value] read from a saved brush: [full] when it is missing or not an
  /// end's setting (a value of another type does not stop the brush loading).
  static FadeEndpointSettings readOr(Object? value) {
    if (value is! Map) return full;
    final v = value['value'];
    final range = value['rangePx'];
    if (v is! num || range is! num) return full;
    return FadeEndpointSettings(
      value: _finiteOr(v, 100, min: 0, max: 100),
      rangePx: _finiteOr(range, 500, min: 0, max: 100000),
    );
  }
}

/// A saved brush's フェード (opacity at the ends) and 入り抜き (width at the
/// ends).
///
/// Brushes saved before 入り抜き existed have no `taperMode`: their custom
/// fade drew thin ends (it narrowed the width as well as the colour), and an
/// outline pen's fade always shaped the pen. Those move to 入り抜き with the
/// fade off, so they keep their shape. The weak/medium/strong fades of other
/// brushes stay fades. A brush saved since has `taperMode` and is read as it
/// is, so this happens on every read of the old brush until it is next
/// saved, the same each time.
class BrushEnds {
  const BrushEnds({
    required this.fadeMode,
    required this.fadeIn,
    required this.fadeOut,
    required this.taperMode,
    required this.taperIn,
    required this.taperOut,
  });

  final FadeMode fadeMode;
  final FadeEndpointSettings fadeIn;
  final FadeEndpointSettings fadeOut;
  final FadeMode taperMode;
  final FadeEndpointSettings taperIn;
  final FadeEndpointSettings taperOut;

  static FadeMode _mode(Object? name) => FadeMode.values.firstWhere(
    (e) => e.name == name,
    orElse: () => FadeMode.off,
  );

  static BrushEnds read(Map<String, dynamic> j) {
    final fadeMode = _mode(j['fadeMode']);
    // Brushes saved before fade-in/out existed have neither.
    final fadeIn = j['fadeIn'] is Map<String, dynamic>
        ? FadeEndpointSettings.fromJson(j['fadeIn'] as Map<String, dynamic>)
        : FadeEndpointSettings.full;
    final fadeOut = j['fadeOut'] is Map<String, dynamic>
        ? FadeEndpointSettings.fromJson(j['fadeOut'] as Map<String, dynamic>)
        : FadeEndpointSettings.full;
    if (!j.containsKey('taperMode')) {
      final outline = j['outlineEnabled'] == true;
      if (fadeMode != FadeMode.off &&
          (outline || fadeMode == FadeMode.custom)) {
        return BrushEnds(
          fadeMode: FadeMode.off,
          fadeIn: FadeEndpointSettings.full,
          fadeOut: FadeEndpointSettings.full,
          taperMode: fadeMode,
          taperIn: fadeIn,
          taperOut: fadeOut,
        );
      }
    }
    return BrushEnds(
      fadeMode: fadeMode,
      fadeIn: fadeIn,
      fadeOut: fadeOut,
      taperMode: _mode(j['taperMode']),
      taperIn: FadeEndpointSettings.readOr(j['taperIn']),
      taperOut: FadeEndpointSettings.readOr(j['taperOut']),
    );
  }
}

/// How a brush mixes with the paint already on the layer.
enum BrushMixingMode {
  /// デジタル：混ぜずにそのまま塗る。
  off,

  /// 油彩風混色：下の色と絵の具のように混ぜ、拾った色を引きずって伸ばす。
  oil,

  /// 水彩風混色：透明な絵の具を重ね、縁に色が溜まり紙の目が出る。
  watercolor,
}

/// Saved values from before the modes were 油彩風/水彩風: 'perceptual'
/// (アナログ風) and the older 'simple' are oil-style, 'bleed' (にじみ, which
/// was replaced by 水彩風) is watercolour-style.
BrushMixingMode _parseBrushMixingMode(Object? value) => switch (value) {
  'off' => BrushMixingMode.off,
  'watercolor' || 'bleed' => BrushMixingMode.watercolor,
  _ => BrushMixingMode.oil,
};

int _percent(Object? value, int fallback) =>
    ((value as num?)?.toInt() ?? fallback).clamp(0, 100).toInt();

/// 色延びの初期値（油彩風）。
const int kDefaultMixingStretch = 30;

/// 水分量の初期値（水彩風）。
const int kDefaultMixingWater = 50;

/// 絵具量の初期値（水彩風）。
const int kDefaultMixingPigment = 60;

/// にじみの初期値（水彩風）。
const int kDefaultMixingBleed = 50;

/// むらの初期値（水彩風）。
const int kDefaultMixingTexture = 50;

/// 境界のぼかしの初期値（水彩風。0＝くっきり）。
const int kDefaultMixingSoftEdge = 0;
