import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/models/brush_pressure_curve.dart';

Brush _brush(String id) => Brush(
  id: id,
  name: id,
  size: 20,
  opacity: 80,
  spacing: 10,
  stabilization: false,
  stabilizationStrength: 50,
  pixelMode: false,
  fadeMode: FadeMode.off,
  strokeDecay: false,
);

void main() {
  group('BrushPressureCurve', () {
    test('defaults to a linear response', () {
      const curve = BrushPressureCurve();
      expect(curve.transform(0), 0);
      expect(curve.transform(0.25), 0.25);
      expect(curve.transform(0.5), 0.5);
      expect(curve.transform(0.75), 0.75);
      expect(curve.transform(1), 1);
    });

    test('interpolates between the five control points', () {
      const curve = BrushPressureCurve(
        values: [0, 0.1, 0.3, 0.9, 1],
      );
      expect(curve.transform(0.375), closeTo(0.2, 1e-9));
      expect(curve.transform(0.625), closeTo(0.6, 1e-9));
    });

    test('clamps out-of-range input and control values', () {
      const curve = BrushPressureCurve(
        values: [-1, 0.2, 0.4, 1.2, 1],
      );
      expect(curve.transform(-2), 0);
      expect(curve.transform(2), 1);
      expect(curve.transform(0), 0);
      expect(curve.transform(0.75), 1);
    });

    test('a brush pressure curve survives JSON round trip', () {
      final original = _brush('pressure-curve-roundtrip').copyWith(
        pressureCurve: const BrushPressureCurve(
          values: [0, 0.08, 0.34, 0.82, 1],
        ),
      );

      final restored = Brush.fromJson(original.toJson());

      expect(restored.pressureCurve, original.pressureCurve);
    });

    test('legacy brush data without a curve uses the linear default', () {
      final json = _brush('pressure-curve-legacy').toJson()
        ..remove('pressureCurve');

      final restored = Brush.fromJson(json);

      expect(restored.pressureCurve, BrushPressureCurve.defaults);
      expect(restored.pressureCurve.transform(0.4), closeTo(0.4, 1e-9));
    });

    test('malformed saved curves fall back to the linear default', () {
      expect(
        BrushPressureCurve.fromJson({'values': [0, 0.5]}),
        BrushPressureCurve.defaults,
      );
      expect(
        BrushPressureCurve.fromJson({
          'values': [0, 0.2, double.nan, 0.8, 1],
        }),
        BrushPressureCurve.defaults,
      );
    });
  });
}
