/// A per-brush response curve applied after the app-wide stylus pressure
/// calibration. Five evenly spaced control points keep the saved format small
/// while still allowing a useful custom pressure response.
class BrushPressureCurve {
  final List<double> values;

  const BrushPressureCurve({
    this.values = const [0, .25, .5, .75, 1],
  });

  static const defaults = BrushPressureCurve();

  BrushPressureCurve copyWith({List<double>? values}) => BrushPressureCurve(
    values: values == null
        ? this.values
        : List<double>.unmodifiable([
            for (final value in values) value.clamp(0.0, 1.0).toDouble(),
          ]),
  );

  /// Maps a normalized pressure value (0–1) through the saved curve.
  double transform(double pressure) {
    final input = pressure.clamp(0.0, 1.0).toDouble();
    if (values.length != 5) return input;
    final position = input * 4;
    final lower = position.floor().clamp(0, 4).toInt();
    final upper = (lower + 1).clamp(0, 4).toInt();
    if (lower == upper) return values[lower].clamp(0.0, 1.0).toDouble();
    final fraction = position - lower;
    final a = values[lower].clamp(0.0, 1.0).toDouble();
    final b = values[upper].clamp(0.0, 1.0).toDouble();
    return (a + (b - a) * fraction).clamp(0.0, 1.0).toDouble();
  }

  Map<String, dynamic> toJson() => {'values': values};

  factory BrushPressureCurve.fromJson(Object? raw) {
    if (raw is! Map || raw['values'] is! List) return defaults;
    final values = raw['values'] as List;
    if (values.length != 5 ||
        values.any((value) => value is! num || !(value as num).isFinite)) {
      return defaults;
    }
    return BrushPressureCurve(
      values: List<double>.unmodifiable([
        for (final value in values)
          (value as num).toDouble().clamp(0.0, 1.0).toDouble(),
      ]),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! BrushPressureCurve || other.values.length != values.length) {
      return false;
    }
    for (var i = 0; i < values.length; i++) {
      if (values[i] != other.values[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(values);
}
