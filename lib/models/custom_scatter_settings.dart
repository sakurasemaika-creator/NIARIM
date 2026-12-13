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

  /// The longest stored picture kept when reading: the picker shrinks the
  /// picture to 256 px before storing it, so a far longer string is not a
  /// picture this app made and is dropped rather than decoded every frame.
  static const int maxImageBase64Length = 4 * 1024 * 1024;

  factory CustomScatterSettings.fromJson(Map<dynamic, dynamic> json) {
    // Every value is brought into the range its slider offers, so what
    // the sheet shows is what the engine draws (a density of 300 from a
    // hand-edited file showed as 200 on the slider but drew 300 copies,
    // and a huge seed overflowed when the engine rounded it).
    double num_(String key, double fallback, double min, double max) {
      final v = json[key];
      return v is num && v.isFinite
          ? v.toDouble().clamp(min, max).toDouble()
          : fallback;
    }

    const d = CustomScatterSettings();
    final image = json['imageBase64'];
    return CustomScatterSettings(
      density: num_('density', d.density, 1, 200),
      speed: num_('speed', d.speed, 0, 100),
      randomness: num_('randomness', d.randomness, 0, 100),
      twinkle: num_('twinkle', d.twinkle, 0, 100),
      twinkleSpeed: num_('twinkleSpeed', d.twinkleSpeed, 0, 100),
      sway: num_('sway', d.sway, 0, 100),
      direction: num_('direction', d.direction, -180, 180),
      size: num_('size', d.size, 1, 60),
      sizeVariation: num_('sizeVariation', d.sizeVariation, 0, 100),
      rotation: num_('rotation', d.rotation, -180, 180),
      rotationSpeed: num_('rotationSpeed', d.rotationSpeed, -100, 100),
      opacity: num_('opacity', d.opacity, 0, 100),
      areaWidth: num_('areaWidth', d.areaWidth, 5, 200),
      areaHeight: num_('areaHeight', d.areaHeight, 5, 200),
      areaCenterX: num_('areaCenterX', d.areaCenterX, 0, 100),
      areaCenterY: num_('areaCenterY', d.areaCenterY, 0, 100),
      lifetime: num_('lifetime', d.lifetime, 0, 600),
      gravity: num_('gravity', d.gravity, -100, 100),
      wind: num_('wind', d.wind, -100, 100),
      hueShift: num_('hueShift', d.hueShift, 0, 100),
      colorVariation: num_('colorVariation', d.colorVariation, 0, 100),
      flipRandom: num_('flipRandom', d.flipRandom, 0, 1),
      blendAdd: num_('blendAdd', d.blendAdd, 0, 1),
      seed: num_('seed', d.seed, -1000000, 1000000),
      imageBase64:
          image is String &&
              image.isNotEmpty &&
              image.length <= maxImageBase64Length
          ? image
          : null,
    );
  }
}
