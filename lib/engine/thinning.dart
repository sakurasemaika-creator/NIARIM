import 'dart:math' as math;
import 'dart:typed_data';

/// Runs a two-pass thinning (Zhang–Suen, Guo–Hall...) on [image], in
/// place: each pass removes, all at once, the pixels inside the border
/// that [removable] picks from the picture as it stood when the pass began
/// (pass 0, then pass 1), and the thinning stops after a round of both
/// passes that removes nothing, or after [maxRounds] rounds.
///
/// [removable] must decide from the 3×3 pixels around a pixel only. A pass
/// then looks again only at the pixels next to one removed since it last
/// looked at them (and, the first time, at every pixel): around the others
/// nothing has changed, so they would decide as they did. The thinning
/// removes the same pixels, pass by pass, as looking at every pixel every
/// time, but a thick shape is peeled a ring at a time instead of all of it
/// being looked at again for each ring.
void thinTwoPass(
  Uint8List image,
  int width,
  int height, {
  int? maxRounds,
  required bool Function(int pixel, int pass) removable,
}) {
  if (width < 3 || height < 3) return;
  // Which passes each pixel is waiting for (bit 0: pass 0, bit 1: pass 1).
  final queued = Uint8List(width * height);
  var waiting = [_Pixels(), _Pixels()];
  for (var y = 1; y < height - 1; y++) {
    for (var x = 1; x < width - 1; x++) {
      final p = y * width + x;
      if (image[p] == 0) continue;
      waiting[0].add(p);
      waiting[1].add(p);
      queued[p] = 3;
    }
  }
  var spare = _Pixels();
  final remove = _Pixels();
  for (var round = 0; maxRounds == null || round < maxRounds; round++) {
    var changed = false;
    for (var pass = 0; pass < 2; pass++) {
      final bit = 1 << pass;
      final looking = waiting[pass];
      waiting[pass] = spare;
      remove.length = 0;
      final pixels = looking.data;
      for (var k = 0; k < looking.length; k++) {
        final p = pixels[k];
        queued[p] &= ~bit;
        if (image[p] == 0) continue;
        if (removable(p, pass)) remove.add(p);
      }
      looking.length = 0;
      spare = looking;
      if (remove.length == 0) continue;
      changed = true;
      final removed = remove.data;
      for (var k = 0; k < remove.length; k++) {
        image[removed[k]] = 0;
      }
      // Both passes look again around what was removed.
      for (var k = 0; k < remove.length; k++) {
        final p = removed[k];
        final x = p % width;
        final y = p ~/ width;
        for (var dy = -1; dy <= 1; dy++) {
          final ny = y + dy;
          if (ny < 1 || ny > height - 2) continue;
          for (var dx = -1; dx <= 1; dx++) {
            final nx = x + dx;
            if (nx < 1 || nx > width - 2) continue;
            final q = ny * width + nx;
            if (image[q] == 0) continue;
            final was = queued[q];
            if (was == 3) continue;
            if (was & 1 == 0) waiting[0].add(q);
            if (was & 2 == 0) waiting[1].add(q);
            queued[q] = 3;
          }
        }
      }
    }
    if (!changed) break;
  }
}

/// [thinZhangSuen]'s result thinned to 1 px where it is left 2 px wide
/// (Guo and Hall's two-pass thinning, which thins a diagonal staircase
/// without eating it). Guo-Hall on the whole rough puts the centre lines
/// of merged and crossing strokes elsewhere than the rest of the analysis
/// is made for, so it only finishes Zhang-Suen's work.
Uint8List thinGuoHall(Uint8List input, int width, int height) {
  final img = Uint8List.fromList(input);
  thinTwoPass(
    img,
    width,
    height,
    removable: (i, pass) {
      final p2 = img[i - width] != 0 ? 1 : 0;
      final p3 = img[i - width + 1] != 0 ? 1 : 0;
      final p4 = img[i + 1] != 0 ? 1 : 0;
      final p5 = img[i + width + 1] != 0 ? 1 : 0;
      final p6 = img[i + width] != 0 ? 1 : 0;
      final p7 = img[i + width - 1] != 0 ? 1 : 0;
      final p8 = img[i - 1] != 0 ? 1 : 0;
      final p9 = img[i - width - 1] != 0 ? 1 : 0;
      // One run of neighbours (the pixel joins nothing else together).
      final runs =
          (p2 == 0 && (p3 | p4) != 0 ? 1 : 0) +
          (p4 == 0 && (p5 | p6) != 0 ? 1 : 0) +
          (p6 == 0 && (p7 | p8) != 0 ? 1 : 0) +
          (p8 == 0 && (p9 | p2) != 0 ? 1 : 0);
      if (runs != 1) return false;
      // Not a line's end, and on the edge of the ink.
      final n1 = (p9 | p2) + (p3 | p4) + (p5 | p6) + (p7 | p8);
      final n2 = (p2 | p3) + (p4 | p5) + (p6 | p7) + (p8 | p9);
      final n = math.min(n1, n2);
      if (n < 2 || n > 3) return false;
      // The first pass peels the south-east side, the second the
      // north-west, so a line keeps its middle.
      final side = pass == 0
          ? (p6 | p7 | (1 - p9)) & p8
          : (p2 | p3 | (1 - p5)) & p4;
      return side == 0;
    },
  );
  return img;
}

/// The centre lines of [input] (Zhang and Suen's two-pass thinning,
/// with Lü and Wang's correction): 1 px wide, except a diagonal line in
/// one direction stays a 2 px staircase, which [thinGuoHall] finishes.
Uint8List thinZhangSuen(Uint8List input, int width, int height) {
  final img = Uint8List.fromList(input);
  thinTwoPass(
    img,
    width,
    height,
    maxRounds: math.max(width, height),
    removable: (i, pass) {
      final p2 = img[i - width];
      final p3 = img[i - width + 1];
      final p4 = img[i + 1];
      final p5 = img[i + width + 1];
      final p6 = img[i + width];
      final p7 = img[i + width - 1];
      final p8 = img[i - 1];
      final p9 = img[i - width - 1];
      final ns = p2 + p3 + p4 + p5 + p6 + p7 + p8 + p9;
      // At least 3 neighbours (Lü and Wang's correction): a diagonal
      // line peeled down to a 2 px staircase has 2 at its end, and
      // taking that end pass after pass eats the whole line (one
      // stroke of an X vanished, a 45° line came out shorter).
      if (ns < 3 || ns > 6) return false;
      // Background-to-ink steps going round the neighbours.
      final transitions =
          (p2 == 0 && p3 != 0 ? 1 : 0) +
          (p3 == 0 && p4 != 0 ? 1 : 0) +
          (p4 == 0 && p5 != 0 ? 1 : 0) +
          (p5 == 0 && p6 != 0 ? 1 : 0) +
          (p6 == 0 && p7 != 0 ? 1 : 0) +
          (p7 == 0 && p8 != 0 ? 1 : 0) +
          (p8 == 0 && p9 != 0 ? 1 : 0) +
          (p9 == 0 && p2 != 0 ? 1 : 0);
      if (transitions != 1) return false;
      if (pass == 0) {
        return p2 * p4 * p6 == 0 && p4 * p6 * p8 == 0;
      }
      return p2 * p4 * p8 == 0 && p2 * p6 * p8 == 0;
    },
  );
  return img;
}

/// A growable list of pixel indices that keeps its storage when emptied.
class _Pixels {
  Int32List data = Int32List(1024);
  int length = 0;

  void add(int value) {
    if (length == data.length) {
      data = Int32List(data.length * 2)..setAll(0, data);
    }
    data[length++] = value;
  }
}
