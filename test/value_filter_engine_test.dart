import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/models/filter_def.dart';

int _value(Uint8List rgba, int offset) {
  final alpha = rgba[offset + 3];
  if (alpha == 0) return 0;
  int straight(int channel) =>
      (channel * 255 / alpha).round().clamp(0, 255).toInt();
  return math.max(
    straight(rgba[offset]),
    math.max(straight(rgba[offset + 1]), straight(rgba[offset + 2])),
  );
}

void main() {
  test('Value Filter fixes HSB/HSV brightness and keeps alpha', () {
    final input = Uint8List.fromList([
      255, 0, 0, 255, //
      0, 128, 0, 128, //
      0, 0, 255, 255, //
      0, 0, 0, 0,
    ]);
    final result = applyValueFilter(input, targetValue: 220, amount: 100);

    for (var i = 0; i < 3; i++) {
      // Premultiplied rounding can move a translucent pixel by one.
      expect(_value(result, i * 4), closeTo(220, 1));
      expect(result[i * 4 + 3], input[i * 4 + 3]);
    }
    // Hue and saturation are kept: pure red and pure blue stay vivid
    // instead of washing out the way luminance alignment made them.
    expect(result.sublist(0, 3), [220, 0, 0]);
    expect(result.sublist(8, 11), [0, 0, 220]);
    expect(result.sublist(12, 16), [0, 0, 0, 0]);
  });

  test('Value Filter aligns scattered brightness to one value', () {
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
      for (var i = 0; i < colours.length; i++) _value(input, i * 4),
    ];
    expect(before.reduce(math.max) - before.reduce(math.min), greaterThan(80));
    final result = applyValueFilter(input, targetValue: 220, amount: 100);
    for (var i = 0; i < colours.length; i++) {
      expect(_value(result, i * 4), 220);
    }
    // The red and blue mountains keep their saturation at V=220.
    expect(result[8], 220);
    expect(result[9], lessThan(60));
    expect(result[18], 220);
    expect(result[16], lessThan(60));
  });

  test('Value Filter saturation keeps the aligned brightness', () {
    final input = Uint8List.fromList([220, 40, 40, 255, 30, 60, 220, 255]);
    for (final saturation in [-100.0, -40.0, 100.0]) {
      final result = applyValueFilter(
        input,
        targetValue: 220,
        amount: 100,
        saturation: saturation,
      );
      for (var i = 0; i < 2; i++) {
        expect(_value(result, i * 4), 220, reason: 'saturation $saturation');
      }
      if (saturation == -100) {
        expect(result.sublist(0, 3), [220, 220, 220]);
        expect(result.sublist(4, 7), [220, 220, 220]);
      }
      if (saturation == 100) {
        expect(result[1], 0);
        expect(result[4], 0);
      }
    }
  });

  test('legacy target colour and luminance migrate to brightness', () {
    final fromColour = FilterDef.fromJson({
      'id': 'Filter0031',
      'name': 'Value Filter',
      'kind': 'value',
      'strength': 100,
      'valueFilterColor': 0xFF204080,
    });
    expect(fromColour.valueFilterValue, 128);
    expect(fromColour.valueFilterSaturation, 0);

    final fromLuminance = FilterDef.fromJson({
      'id': 'Filter0031',
      'name': 'Value Filter',
      'kind': 'value',
      'strength': 100,
      'valueFilterLuminance': 240,
    });
    expect(fromLuminance.valueFilterValue, 240);
  });

  test('Value Filter amount zero is an exact no-op', () {
    final input = Uint8List.fromList([21, 80, 190, 170, 0, 0, 0, 0]);
    expect(
      applyValueFilter(input, targetValue: 220, amount: 0, saturation: 100),
      input,
    );
  });

  test('Value Filter settings survive JSON round-trip', () {
    const filter = FilterDef(
      id: 'Filter0031',
      name: 'Value Filter',
      kind: FilterKind.value,
      strength: 100,
      valueFilterValue: 220,
      valueFilterSaturation: -40,
    );
    final restored = FilterDef.fromJson(filter.toJson());
    expect(restored.kind, FilterKind.value);
    expect(restored.strength, 100);
    expect(restored.valueFilterValue, 220);
    expect(restored.valueFilterSaturation, -40);
  });
}
