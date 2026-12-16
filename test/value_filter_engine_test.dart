import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/models/filter_def.dart';

double _linear(int value) {
  final c = value / 255.0;
  return c <= 0.04045
      ? c / 12.92
      : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
}

double _luminance(Uint8List rgba, int offset) {
  final alpha = rgba[offset + 3];
  if (alpha == 0) return 0;
  int straight(int channel) =>
      (channel * 255 / alpha).round().clamp(0, 255).toInt();
  return 0.2126 * _linear(straight(rgba[offset])) +
      0.7152 * _linear(straight(rgba[offset + 1])) +
      0.0722 * _linear(straight(rgba[offset + 2]));
}

void main() {
  test('Value Filter matches target relative luminance and keeps alpha', () {
    const target = 0xFFB0B0B0;
    final input = Uint8List.fromList([
      255,
      0,
      0,
      255,
      0,
      128,
      0,
      128,
      0,
      0,
      255,
      255,
      0,
      0,
      0,
      0,
    ]);
    final result = applyValueFilter(input, targetColor: target, amount: 100);
    final targetY = _linear(0xB0);

    for (var i = 0; i < 3; i++) {
      expect(_luminance(result, i * 4), closeTo(targetY, 0.012));
      expect(result[i * 4 + 3], input[i * 4 + 3]);
    }
    expect(result[12], 0);
    expect(result[13], 0);
    expect(result[14], 0);
    expect(result[15], 0);
  });

  test('Value Filter aligns scattered luminance to one value', () {
    // Sky, sun, red/green/blue mountains, sea and meadow colours whose
    // luminance is deliberately scattered before the filter.
    const colours = [
      [30, 180, 230],
      [250, 220, 30],
      [220, 40, 40],
      [40, 200, 80],
      [30, 60, 220],
      [0, 110, 130],
      [150, 210, 40],
    ];
    final input = Uint8List.fromList([
      for (final c in colours) ...[...c, 255],
    ]);
    final before = [
      for (var i = 0; i < colours.length; i++) _luminance(input, i * 4),
    ];
    // Scattered before: brightest is more than four times the darkest.
    expect(before.reduce(math.max) / before.reduce(math.min), greaterThan(4));
    final result = applyValueFilter(
      input,
      targetColor: 0xFF808080,
      amount: 100,
    );
    final targetY = _linear(0x80);
    for (var i = 0; i < colours.length; i++) {
      expect(_luminance(result, i * 4), closeTo(targetY, 0.012));
    }
  });

  test('Value Filter amount zero is an exact no-op', () {
    final input = Uint8List.fromList([21, 80, 190, 170, 0, 0, 0, 0]);
    expect(applyValueFilter(input, targetColor: 0xFF808080, amount: 0), input);
  });

  test('Value Filter settings survive JSON round-trip', () {
    const filter = FilterDef(
      id: 'Filter0031',
      name: 'Value Filter',
      kind: FilterKind.value,
      strength: 73,
      valueFilterColor: 0xFF6A8FC0,
    );
    final restored = FilterDef.fromJson(filter.toJson());
    expect(restored.kind, FilterKind.value);
    expect(restored.strength, 73);
    expect(restored.valueFilterColor, 0xFF6A8FC0);
  });
}
