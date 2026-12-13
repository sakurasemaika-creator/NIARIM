/// Settings of the custom-scatter effect filter: the user's own picture
/// scattered over the frame with a motion of their choosing.
///
/// Every value is a plain number so the whole setting can ride along in
/// project files, named presets and share cards as JSON. Ranges are the
/// ones the timeline sliders offer; the engine clamps again when drawing.
class CustomScatterSettings {
  const CustomScatterSettings({
    this.density = 24,
    this.speed = 30,
    this.randomness = 50,
    this.twinkle = 30,
    this.twinkleSpeed = 30,
    this.sway = 40,
    this.direction = 90,
    this.size = 8,
    this.sizeVariation = 50,
    this.rotation = 0,
    this.rotationSpeed = 20,
    this.opacity = 100,
    this.areaWidth = 100,
    this.areaHeight = 100,
    this.areaCenterX = 50,
    this.areaCenterY = 50,
    this.lifetime = 0,
    this.gravity = 0,
    this.wind = 0,
    this.hueShift = 0,
    this.colorVariation = 0,
    this.flipRandom = 0,
    this.blendAdd = 0,
    this.seed = 0,
    this.imageBase64,
  });

  /// How many copies are on the frame at once. 1 means exactly one.
  final double density;

  /// Travel speed, 0 (still) to 100.
  final double speed;

  /// How much each copy's speed and direction stray from the setting.
  final double randomness;

  /// 明滅: how deeply each copy fades in and out, 0..100.
  final double twinkle;

  /// How fast the twinkle cycles, 0..100.
  final double twinkleSpeed;

  /// ゆらぎ: sideways wandering while travelling, 0..100.
  final double sway;

  /// Travel direction in degrees: 0 = right, 90 = down, -90 = up.
  final double direction;

  /// Copy size as a percentage of the frame's short side, 1..60.
  final double size;

  /// How much sizes vary between copies, 0..100.
  final double sizeVariation;

  /// Starting rotation in degrees.
  final double rotation;

  /// Spin speed, -100..100 (sign picks the way round).
  final double rotationSpeed;

  /// Overall opacity, 0..100.
  final double opacity;

  /// 出現範囲: the spawning area as a percentage of the frame.
  final double areaWidth;
  final double areaHeight;

  /// Centre of the spawning area, as a percentage of the frame.
  final double areaCenterX;
  final double areaCenterY;

  /// Frames one copy lives before fading out and starting again.
  /// 0 means copies travel on without a lifetime cycle.
  final double lifetime;

  /// Downward pull added over time, -100..100.
  final double gravity;

  /// Sideways push added over time, -100..100.
  final double wind;

  /// Hue rotation over time, 0..100 (100 = a full turn per cycle).
  final double hueShift;

  /// Per-copy hue spread, 0..100.
  final double colorVariation;

  /// 1 when copies are randomly mirrored, 0 when they are not.
  final double flipRandom;

  /// 1 for additive (screen-like) blending, 0 for normal.
  final double blendAdd;

  /// Reshuffle seed: changing it re-rolls every copy's place and motion.
  final double seed;

  /// The user's picture as a small PNG (base64), or null for the built-in
  /// star drawn in the effect's colour.
  final String? imageBase64;

  CustomScatterSettings copyWith({
    double? density,
    double? speed,
    double? randomness,
    double? twinkle,
    double? twinkleSpeed,
    double? sway,
    double? direction,
    double? size,
    double? sizeVariation,
    double? rotation,
    double? rotationSpeed,
    double? opacity,
    double? areaWidth,
    double? areaHeight,
    double? areaCenterX,
    double? areaCenterY,
    double? lifetime,
    double? gravity,
    double? wind,
    double? hueShift,
    double? colorVariation,
    double? flipRandom,
    double? blendAdd,
    double? seed,
    String? imageBase64,
    bool clearImage = false,
  }) {
    return CustomScatterSettings(
      density: density ?? this.density,
      speed: speed ?? this.speed,
      randomness: randomness ?? this.randomness,
      twinkle: twinkle ?? this.twinkle,
      twinkleSpeed: twinkleSpeed ?? this.twinkleSpeed,
      sway: sway ?? this.sway,
      direction: direction ?? this.direction,
      size: size ?? this.size,
      sizeVariation: sizeVariation ?? this.sizeVariation,
      rotation: rotation ?? this.rotation,
      rotationSpeed: rotationSpeed ?? this.rotationSpeed,
      opacity: opacity ?? this.opacity,
      areaWidth: areaWidth ?? this.areaWidth,
      areaHeight: areaHeight ?? this.areaHeight,
      areaCenterX: areaCenterX ?? this.areaCenterX,
      areaCenterY: areaCenterY ?? this.areaCenterY,
      lifetime: lifetime ?? this.lifetime,
      gravity: gravity ?? this.gravity,
      wind: wind ?? this.wind,
      hueShift: hueShift ?? this.hueShift,
      colorVariation: colorVariation ?? this.colorVariation,
      flipRandom: flipRandom ?? this.flipRandom,
      blendAdd: blendAdd ?? this.blendAdd,
      seed: seed ?? this.seed,
      imageBase64: clearImage ? null : (imageBase64 ?? this.imageBase64),
    );
  }

  Map<String, dynamic> toJson() => {
    'density': density,
    'speed': speed,
    'randomness': randomness,
    'twinkle': twinkle,
    'twinkleSpeed': twinkleSpeed,
    'sway': sway,
    'direction': direction,
    'size': size,
    'sizeVariation': sizeVariation,
    'rotation': rotation,
    'rotationSpeed': rotationSpeed,
    'opacity': opacity,
    'areaWidth': areaWidth,
    'areaHeight': areaHeight,
    'areaCenterX': areaCenterX,
    'areaCenterY': areaCenterY,
    'lifetime': lifetime,
    'gravity': gravity,
    'wind': wind,
    'hueShift': hueShift,
    'colorVariation': colorVariation,
    'flipRandom': flipRandom,
    'blendAdd': blendAdd,
    'seed': seed,
    if (imageBase64 != null) 'imageBase64': imageBase64,
  };

  factory CustomScatterSettings.fromJson(Map<dynamic, dynamic> json) {
    double num_(String key, double fallback) {
      final v = json[key];
      return v is num && v.isFinite ? v.toDouble() : fallback;
    }

    const d = CustomScatterSettings();
    final image = json['imageBase64'];
    return CustomScatterSettings(
      density: num_('density', d.density),
      speed: num_('speed', d.speed),
      randomness: num_('randomness', d.randomness),
      twinkle: num_('twinkle', d.twinkle),
      twinkleSpeed: num_('twinkleSpeed', d.twinkleSpeed),
      sway: num_('sway', d.sway),
      direction: num_('direction', d.direction),
      size: num_('size', d.size),
      sizeVariation: num_('sizeVariation', d.sizeVariation),
      rotation: num_('rotation', d.rotation),
      rotationSpeed: num_('rotationSpeed', d.rotationSpeed),
      opacity: num_('opacity', d.opacity),
      areaWidth: num_('areaWidth', d.areaWidth),
      areaHeight: num_('areaHeight', d.areaHeight),
      areaCenterX: num_('areaCenterX', d.areaCenterX),
      areaCenterY: num_('areaCenterY', d.areaCenterY),
      lifetime: num_('lifetime', d.lifetime),
      gravity: num_('gravity', d.gravity),
      wind: num_('wind', d.wind),
      hueShift: num_('hueShift', d.hueShift),
      colorVariation: num_('colorVariation', d.colorVariation),
      flipRandom: num_('flipRandom', d.flipRandom),
      blendAdd: num_('blendAdd', d.blendAdd),
      seed: num_('seed', d.seed),
      imageBase64: image is String && image.isNotEmpty ? image : null,
    );
  }
}
