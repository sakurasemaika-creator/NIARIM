/// Per-dab random variation for a brush. Values are percentages (or degrees
/// for rotation/hue) and default to zero so brushes saved by older versions
/// render exactly as before.
class BrushRandomSettings {
  final int sizeJitter;
  final int opacityJitter;
  final int rotationJitter;
  final int positionXJitter;
  final int positionYJitter;
  final int hueJitter;
  final int saturationJitter;
  final int brightnessJitter;

  const BrushRandomSettings({
    this.sizeJitter = 0,
    this.opacityJitter = 0,
    this.rotationJitter = 0,
    this.positionXJitter = 0,
    this.positionYJitter = 0,
    this.hueJitter = 0,
    this.saturationJitter = 0,
    this.brightnessJitter = 0,
  });

  static const defaults = BrushRandomSettings();

  BrushRandomSettings copyWith({
    int? sizeJitter,
    int? opacityJitter,
    int? rotationJitter,
    int? positionXJitter,
    int? positionYJitter,
    int? hueJitter,
    int? saturationJitter,
    int? brightnessJitter,
  }) => BrushRandomSettings(
    sizeJitter: _clamp(sizeJitter ?? this.sizeJitter, 0, 100),
    opacityJitter: _clamp(opacityJitter ?? this.opacityJitter, 0, 100),
    rotationJitter: _clamp(rotationJitter ?? this.rotationJitter, 0, 180),
    positionXJitter: _clamp(positionXJitter ?? this.positionXJitter, 0, 100),
    positionYJitter: _clamp(positionYJitter ?? this.positionYJitter, 0, 100),
    hueJitter: _clamp(hueJitter ?? this.hueJitter, 0, 180),
    saturationJitter: _clamp(saturationJitter ?? this.saturationJitter, 0, 100),
    brightnessJitter: _clamp(brightnessJitter ?? this.brightnessJitter, 0, 100),
  );

  static int _clamp(int value, int min, int max) => value.clamp(min, max).toInt();

  Map<String, dynamic> toJson() => {
    'sizeJitter': sizeJitter,
    'opacityJitter': opacityJitter,
    'rotationJitter': rotationJitter,
    'positionXJitter': positionXJitter,
    'positionYJitter': positionYJitter,
    'hueJitter': hueJitter,
    'saturationJitter': saturationJitter,
    'brightnessJitter': brightnessJitter,
  };

  factory BrushRandomSettings.fromJson(Object? value) {
    final json = value is Map ? value : const <String, dynamic>{};
    int read(String key, int max) {
      final raw = json[key];
      if (raw is! num || !raw.isFinite) return 0;
      return raw.round().clamp(0, max).toInt();
    }
    return BrushRandomSettings(
      sizeJitter: read('sizeJitter', 100),
      opacityJitter: read('opacityJitter', 100),
      rotationJitter: read('rotationJitter', 180),
      positionXJitter: read('positionXJitter', 100),
      positionYJitter: read('positionYJitter', 100),
      hueJitter: read('hueJitter', 180),
      saturationJitter: read('saturationJitter', 100),
      brightnessJitter: read('brightnessJitter', 100),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BrushRandomSettings &&
      sizeJitter == other.sizeJitter &&
      opacityJitter == other.opacityJitter &&
      rotationJitter == other.rotationJitter &&
      positionXJitter == other.positionXJitter &&
      positionYJitter == other.positionYJitter &&
      hueJitter == other.hueJitter &&
      saturationJitter == other.saturationJitter &&
      brightnessJitter == other.brightnessJitter;

  @override
  int get hashCode => Object.hash(
    sizeJitter,
    opacityJitter,
    rotationJitter,
    positionXJitter,
    positionYJitter,
    hueJitter,
    saturationJitter,
    brightnessJitter,
  );
}
