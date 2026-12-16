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
    const target = 176.0;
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
    final result = applyValueFilter(
      input,
      targetLuminance: target,
      amount: 100,
    );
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
    final result = applyValueFilter(input, targetLuminance: 128, amount: 100);
    final targetY = _linear(0x80);
    for (var i = 0; i < colours.length; i++) {
      expect(_luminance(result, i * 4), closeTo(targetY, 0.012));
    }
  });

  test('Value Filter saturation keeps the aligned luminance', () {
    final input = Uint8List.fromList([220, 40, 40, 255, 30, 60, 220, 255]);
    for (final saturation in [-100.0, -40.0, 100.0]) {
      final result = applyValueFilter(
        input,
        targetLuminance: 240,
        amount: 100,
        saturation: saturation,
      );
      for (var i = 0; i < 2; i++) {
        expect(
          _luminance(result, i * 4),
          closeTo(_linear(240), 0.012),
          reason: 'saturation $saturation',
        );
      }
      if (saturation == -100) {
        // No chroma left: both pixels are the target grey itself.
        expect(result.sublist(0, 3), [240, 240, 240]);
        expect(result.sublist(4, 7), [240, 240, 240]);
      }
    }
  });

  test('legacy target colour migrates to its luminance', () {
    final restored = FilterDef.fromJson({
      'id': 'Filter0031',
      'name': 'Value Filter',
      'kind': 'value',
      'strength': 100,
      'valueFilterColor': 0xFF808080,
    });
    expect(restored.valueFilterLuminance, closeTo(128, 1));
    expect(restored.valueFilterSaturation, 0);
  });

  test('Value Filter amount zero is an exact no-op', () {
    final input = Uint8List.fromList([21, 80, 190, 170, 0, 0, 0, 0]);
    expect(applyValueFilter(input, targetLuminance: 128, amount: 0), input);
  });

  test('Value Filter settings survive JSON round-trip', () {
    const filter = FilterDef(
      id: 'Filter0031',
      name: 'Value Filter',
      kind: FilterKind.value,
      strength: 73,
      valueFilterLuminance: 240,
      valueFilterSaturation: -40,
    );
    final restored = FilterDef.fromJson(filter.toJson());
    expect(restored.kind, FilterKind.value);
    expect(restored.strength, 73);
    expect(restored.valueFilterLuminance, 240);
    expect(restored.valueFilterSaturation, -40);
  });
}
