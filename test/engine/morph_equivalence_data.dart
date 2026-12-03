import 'dart:math' as math;
import 'dart:typed_data';

/// Shared test data for the _Morph 32-bit rewrite regression test.
///
/// [morphPictures] regenerates the exact pictures the goldens under
/// test/testdata/morph_equivalence/ were captured from (same seed, same
/// order). The goldens were captured from the 64-bit _Morph
/// implementation; the regression test in pixel_art_lines_test.dart runs
/// the same pictures through PixelArtEngine.convert and compares the
/// output byte for byte.
List<(Uint8List data, int w, int h, bool paper)> morphPictures() {
  final random = math.Random(20261203);
  return [
    for (final (w, h, paper) in const [
      (40, 40, true),
      (48, 32, true),
      (64, 64, true),
      (33, 47, true),
      (96, 64, true),
      (24, 24, true),
      (40, 40, false),
      (64, 48, false),
    ])
      (_morphPicture(random, w, h, paper: paper), w, h, paper),
  ];
}

/// Pixel sizes the goldens were captured at.
const morphGoldenSizes = [4, 8];

String morphGoldenName(int index, int size) =>
    'golden_${index}_size$size.bin';

Uint8List _morphPicture(math.Random random, int w, int h, {bool paper = true}) {
  final data = Uint8List(w * h * 4);
  if (paper) {
    for (var p = 0; p < w * h; p++) {
      data.setAll(p * 4, [255, 255, 255, 255]);
    }
  }
  // A few dark strokes of varying width and angle.
  final strokes = 3 + random.nextInt(4);
  for (var s = 0; s < strokes; s++) {
    final x = random.nextDouble() * w;
    final y = random.nextDouble() * h;
    final angle = random.nextDouble() * math.pi;
    final length = 8 + random.nextDouble() * (w * 0.8);
    final width = 1.5 + random.nextDouble() * 4.5;
    final ink = 20 + random.nextInt(60);
    final steps = length.ceil();
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final cx = x + math.cos(angle) * length * t;
      final cy = y + math.sin(angle) * length * t;
      final r = (width / 2).ceil();
      for (var dy = -r; dy <= r; dy++) {
        for (var dx = -r; dx <= r; dx++) {
          final px = cx.round() + dx, py = cy.round() + dy;
          if (px < 0 || py < 0 || px >= w || py >= h) continue;
          if (dx * dx + dy * dy > r * r + r) continue;
          final p = (py * w + px) * 4;
          data[p] = ink;
          data[p + 1] = ink + 8;
          data[p + 2] = ink + 16;
          data[p + 3] = 255;
        }
      }
    }
  }
  // Speckle: exercises the open/filter paths on transparent layers.
  if (!paper) {
    for (var i = 0; i < w * h ~/ 12; i++) {
      final p = random.nextInt(w * h) * 4;
      final v = random.nextInt(256);
      data[p] = v;
      data[p + 1] = v;
      data[p + 2] = v;
      data[p + 3] = 255;
    }
  }
  return data;
}
