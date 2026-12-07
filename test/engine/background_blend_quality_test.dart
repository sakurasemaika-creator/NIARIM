import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/background_acclimation_engine.dart';
import 'package:niarim/engine/premultiplied.dart';
import 'package:niarim/models/filter_def.dart';

const _size = 160;

const _filter = FilterDef(
  id: 'Filter0020',
  name: '背景馴染ませ',
  kind: FilterKind.backgroundBlend,
);

/// A rectangle of straight colour [rgb] from ([x0], [y0]) to ([x1], [y1]),
/// opaque, with an [ink] outline [line] px wide when given.
Uint8List _drawing(
  List<int> rgb, {
  int x0 = 40,
  int y0 = 40,
  int x1 = 120,
  int y1 = 120,
  List<int>? ink,
  int line = 0,
}) {
  final out = Uint8List(_size * _size * 4);
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      final onLine =
          ink != null &&
          (x < x0 + line || x >= x1 - line || y < y0 + line || y >= y1 - line);
      out.setAll((y * _size + x) * 4, [...(onLine ? ink : rgb), 255]);
    }
  }
  return out;
}

Uint8List _background(List<int> Function(int x, int y) colour) {
  final out = Uint8List(_size * _size * 4);
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      out.setAll((y * _size + x) * 4, [...colour(x, y), 255]);
    }
  }
  return out;
}

List<int> _at(Uint8List data, int x, int y) {
  final i = (y * _size + x) * 4;
  return [
    for (var c = 0; c < 3; c++) straightChannel(data[i + c], data[i + 3]),
  ];
}

double _luma(List<int> c) => c[0] * .2126 + c[1] * .7152 + c[2] * .0722;

/// A dark room, a cyan neon tube on the right.
List<int> _neonRoom(int x, int y) =>
    x >= 140 && y >= 30 && y < 130 ? const [150, 240, 255] : const [18, 22, 48];

void main() {
  test('the light is the colour of what shines, not of the wall around '
      'it', () {
    final analysis = BackgroundAcclimationEngine.analyze(
      _drawing(const [200, 190, 180]),
      _background(_neonRoom),
      _size,
      _size,
      _filter,
    );
    final light = analysis.primaryColor;
    final rgb = [(light >> 16) & 0xFF, (light >> 8) & 0xFF, light & 0xFF];
    // Averaged with the dark wall, it was a dull dark teal.
    expect(_luma(rgb), greaterThan(140), reason: light.toRadixString(16));
    expect(rgb[2], greaterThan(rgb[0] + 60), reason: 'still cyan: $rgb');
  });

  test('the body takes the light on its lit side only: the far side is '
      'not whitened', () {
    // Daylight from the top left over a bluish scene.
    final scene = _background(
      (x, y) => x + y < 120 ? const [250, 245, 230] : const [70, 90, 140],
    );
    const skin = [222, 170, 140];
    final out = BackgroundAcclimationEngine.apply(
      _drawing(skin),
      scene,
      _size,
      _size,
      _filter,
    );
    // The far side (towards the bottom right, inside the outline's reach)
    // is not lighter than the drawing was: a light laid over all of it
    // lifted it into a milky veil.
    final far = _at(out, 100, 100);
    expect(_luma(far), lessThanOrEqualTo(_luma(skin) + 1), reason: '$far');
    // The lit side is lighter than the far side.
    final lit = _at(out, 60, 60);
    expect(_luma(lit), greaterThan(_luma(far) + 8), reason: '$lit / $far');
  });

  test('a colour keeps its own hue under a light of the opposite hue', () {
    const skin = [222, 170, 140];
    final out = BackgroundAcclimationEngine.apply(
      _drawing(skin),
      _background(_neonRoom),
      _size,
      _size,
      _filter,
    );
    final middle = _at(out, 80, 80);
    // Warm skin under a cyan light stays warm (cancelled out, it turned a
    // flat grey).
    expect(middle[0], greaterThan(middle[2] + 25), reason: '$middle');
  });

  test('outlines stay dark where the light falls on them', () {
    final scene = _background(
      (x, y) => x + y < 120 ? const [255, 250, 235] : const [60, 70, 110],
    );
    final out = BackgroundAcclimationEngine.apply(
      _drawing(const [222, 170, 140], ink: const [28, 30, 44], line: 3),
      scene,
      _size,
      _size,
      _filter.copyWith(bgBlendLightStrength: 100, bgBlendStrength: 100),
    );
    // The outline on the side facing the light.
    for (final (x, y) in const [(41, 70), (70, 41), (41, 41)]) {
      final c = _at(out, x, y);
      expect(_luma(c), lessThan(60), reason: '($x, $y) $c');
    }
  });

  test('the background beside the outline shows on it (light wrap): a '
      'bright sky, a dark wall hardly', () {
    // A bright orange sky on the right, a dark wall on the left.
    final scene = _background(
      (x, y) => x >= 80 ? const [255, 170, 60] : const [30, 30, 40],
    );
    const grey = [120, 120, 120];
    final drawing = _drawing(grey);
    final wrapped = BackgroundAcclimationEngine.apply(
      drawing,
      scene,
      _size,
      _size,
      _filter,
    );
    final plain = BackgroundAcclimationEngine.apply(
      drawing,
      scene,
      _size,
      _size,
      _filter.copyWith(bgBlendColorBleed: 0),
    );
    double warmth(List<int> c) => (c[0] - c[2]).toDouble();
    // On the right edge (towards the sky), the sky's orange spills over.
    final skySide = _at(wrapped, 118, 80), skyPlain = _at(plain, 118, 80);
    expect(
      warmth(skySide),
      greaterThan(warmth(skyPlain) + 6),
      reason: '$skySide / $skyPlain',
    );
    // On the left edge (the dark wall), hardly anything: less than half as
    // much as the sky's warmth on the other side.
    final wallSide = _at(wrapped, 41, 80), wallPlain = _at(plain, 41, 80);
    final skyGain = warmth(skySide) - warmth(skyPlain);
    for (var c = 0; c < 3; c++) {
      expect(
        (wallSide[c] - wallPlain[c]).abs(),
        lessThan(skyGain / 2),
        reason: '$wallSide / $wallPlain',
      );
    }
    // Well inside the outline, the wrap does not reach.
    expect(_at(wrapped, 80, 80), _at(plain, 80, 80));
  });

  test('a drawing that runs off the canvas has no speckles at the canvas '
      'edge', () {
    // The drawing reaches the canvas bottom; the background is one colour.
    final drawing = _drawing(const [200, 160, 120], y1: _size);
    final out = BackgroundAcclimationEngine.apply(
      drawing,
      _background((x, y) => const [90, 120, 200]),
      _size,
      _size,
      _filter,
    );
    // Along the bottom row, away from the drawing's sides, every pixel is
    // the same (a trace of rounding where there is no background showed as
    // coloured specks).
    final first = _at(out, 70, _size - 1);
    for (var x = 70; x < 90; x++) {
      expect(_at(out, x, _size - 1), first, reason: 'x = $x');
    }
  });
}
