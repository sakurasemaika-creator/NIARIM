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
    this.colorArgb = 0xFFFFC94A,
    this.moveEnabled = 1,
    this.randomnessEnabled = 1,
    this.swayEnabled = 1,
    this.twinkleEnabled = 1,
    this.rotationEnabled = 1,
    this.sizeVariationEnabled = 1,
    this.areaEnabled = 1,
    this.lifetimeEnabled = 1,
    this.gravityEnabled = 1,
    this.windEnabled = 1,
    this.hueEnabled = 1,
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

  /// The built-in star's colour (ARGB). It rides with the settings so a
  /// preset or share card restores the exact same state; the effect
  /// instance's fadeColor mirrors it for drawing.
  final int colorArgb;

  // ON/OFF for each motion ingredient (1 = on, 0 = off, like flipRandom).
  // Turning one off keeps its slider value, so turning it back on brings
  // the motion back exactly as it was; a slider at 0 loses the value.
  // Old saved data has none of these keys and reads as all on, which is
  // the behaviour it was saved with.

  /// Travel in [direction] at [speed]. Off: copies stay where they
  /// spawned (sway, twinkle and spin still work in place; gravity and
  /// wind do not drag them away either).
  final double moveEnabled;
  final double randomnessEnabled;
  final double swayEnabled;
  final double twinkleEnabled;

  /// Spin at [rotationSpeed]; the starting [rotation] still applies.
  final double rotationEnabled;
  final double sizeVariationEnabled;

  /// Spawn inside the area below; off means the whole frame.
  final double areaEnabled;
  final double lifetimeEnabled;
  final double gravityEnabled;
  final double windEnabled;

  /// Hue turn and per-copy hue spread together.
  final double hueEnabled;

  bool get moveOn => moveEnabled >= 0.5;
  bool get randomnessOn => randomnessEnabled >= 0.5;
  bool get swayOn => swayEnabled >= 0.5;
  bool get twinkleOn => twinkleEnabled >= 0.5;
  bool get rotationOn => rotationEnabled >= 0.5;
  bool get sizeVariationOn => sizeVariationEnabled >= 0.5;
  bool get areaOn => areaEnabled >= 0.5;
  bool get lifetimeOn => lifetimeEnabled >= 0.5;
  bool get gravityOn => gravityEnabled >= 0.5;
  bool get windOn => windEnabled >= 0.5;
  bool get hueOn => hueEnabled >= 0.5;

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
    int? colorArgb,
    double? moveEnabled,
    double? randomnessEnabled,
    double? swayEnabled,
    double? twinkleEnabled,
    double? rotationEnabled,
    double? sizeVariationEnabled,
    double? areaEnabled,
    double? lifetimeEnabled,
    double? gravityEnabled,
    double? windEnabled,
    double? hueEnabled,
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
      colorArgb: colorArgb ?? this.colorArgb,
      moveEnabled: moveEnabled ?? this.moveEnabled,
      randomnessEnabled: randomnessEnabled ?? this.randomnessEnabled,
      swayEnabled: swayEnabled ?? this.swayEnabled,
      twinkleEnabled: twinkleEnabled ?? this.twinkleEnabled,
      rotationEnabled: rotationEnabled ?? this.rotationEnabled,
      sizeVariationEnabled: sizeVariationEnabled ?? this.sizeVariationEnabled,
      areaEnabled: areaEnabled ?? this.areaEnabled,
      lifetimeEnabled: lifetimeEnabled ?? this.lifetimeEnabled,
      gravityEnabled: gravityEnabled ?? this.gravityEnabled,
      windEnabled: windEnabled ?? this.windEnabled,
      hueEnabled: hueEnabled ?? this.hueEnabled,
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
    'colorArgb': colorArgb,
    'moveEnabled': moveEnabled,
    'randomnessEnabled': randomnessEnabled,
    'swayEnabled': swayEnabled,
    'twinkleEnabled': twinkleEnabled,
    'rotationEnabled': rotationEnabled,
    'sizeVariationEnabled': sizeVariationEnabled,
    'areaEnabled': areaEnabled,
    'lifetimeEnabled': lifetimeEnabled,
    'gravityEnabled': gravityEnabled,
    'windEnabled': windEnabled,
    'hueEnabled': hueEnabled,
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
      colorArgb: json['colorArgb'] is num && (json['colorArgb'] as num).isFinite
          ? (json['colorArgb'] as num).round().clamp(0, 0xFFFFFFFF)
          : d.colorArgb,
      moveEnabled: num_('moveEnabled', d.moveEnabled, 0, 1),
      randomnessEnabled: num_('randomnessEnabled', d.randomnessEnabled, 0, 1),
      swayEnabled: num_('swayEnabled', d.swayEnabled, 0, 1),
      twinkleEnabled: num_('twinkleEnabled', d.twinkleEnabled, 0, 1),
      rotationEnabled: num_('rotationEnabled', d.rotationEnabled, 0, 1),
      sizeVariationEnabled: num_(
        'sizeVariationEnabled',
        d.sizeVariationEnabled,
        0,
        1,
      ),
      areaEnabled: num_('areaEnabled', d.areaEnabled, 0, 1),
      lifetimeEnabled: num_('lifetimeEnabled', d.lifetimeEnabled, 0, 1),
      gravityEnabled: num_('gravityEnabled', d.gravityEnabled, 0, 1),
      windEnabled: num_('windEnabled', d.windEnabled, 0, 1),
      hueEnabled: num_('hueEnabled', d.hueEnabled, 0, 1),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CustomScatterSettings &&
      other.density == density &&
      other.speed == speed &&
      other.randomness == randomness &&
      other.twinkle == twinkle &&
      other.twinkleSpeed == twinkleSpeed &&
      other.sway == sway &&
      other.direction == direction &&
      other.size == size &&
      other.sizeVariation == sizeVariation &&
      other.rotation == rotation &&
      other.rotationSpeed == rotationSpeed &&
      other.opacity == opacity &&
      other.areaWidth == areaWidth &&
      other.areaHeight == areaHeight &&
      other.areaCenterX == areaCenterX &&
      other.areaCenterY == areaCenterY &&
      other.lifetime == lifetime &&
      other.gravity == gravity &&
      other.wind == wind &&
      other.hueShift == hueShift &&
      other.colorVariation == colorVariation &&
      other.flipRandom == flipRandom &&
      other.blendAdd == blendAdd &&
      other.seed == seed &&
      other.imageBase64 == imageBase64 &&
      other.colorArgb == colorArgb &&
      other.moveEnabled == moveEnabled &&
      other.randomnessEnabled == randomnessEnabled &&
      other.swayEnabled == swayEnabled &&
      other.twinkleEnabled == twinkleEnabled &&
      other.rotationEnabled == rotationEnabled &&
      other.sizeVariationEnabled == sizeVariationEnabled &&
      other.areaEnabled == areaEnabled &&
      other.lifetimeEnabled == lifetimeEnabled &&
      other.gravityEnabled == gravityEnabled &&
      other.windEnabled == windEnabled &&
      other.hueEnabled == hueEnabled;

  @override
  int get hashCode => Object.hashAll([
    density,
    speed,
    randomness,
    twinkle,
    twinkleSpeed,
    sway,
    direction,
    size,
    sizeVariation,
    rotation,
    rotationSpeed,
    opacity,
    areaWidth,
    areaHeight,
    areaCenterX,
    areaCenterY,
    lifetime,
    gravity,
    wind,
    hueShift,
    colorVariation,
    flipRandom,
    blendAdd,
    seed,
    imageBase64,
    colorArgb,
    moveEnabled,
    randomnessEnabled,
    swayEnabled,
    twinkleEnabled,
    rotationEnabled,
    sizeVariationEnabled,
    areaEnabled,
    lifetimeEnabled,
    gravityEnabled,
    windEnabled,
    hueEnabled,
  ]);
}
