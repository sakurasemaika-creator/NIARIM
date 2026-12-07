import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/auto_lineart_engine.dart';

/// 自動線画の解析を速くした所（紙の点を埋める・紙までの距離・細線の分岐の
/// 数え方）は、結果を1ビットも変えない。元の書き方を参照に持って突き合わせ、
/// 解析の結果は速くする前の版で取った指紋と比べる。
void main() {
  group('fills the same specks of paper as the walk it replaced', () {
    for (final (w, h) in [
      (1, 1),
      (1, 17),
      (23, 1),
      (5, 5),
      (64, 48),
      (97, 61),
    ]) {
      for (final density in [.0, .3, .55, .8, 1.0]) {
        test('${w}x$h ink ${(density * 100).round()}%', () {
          final random = math.Random(w * 1000 + h + (density * 100).round());
          final mask = Uint8List(w * h);
          for (var i = 0; i < mask.length; i++) {
            mask[i] = random.nextDouble() < density ? 1 : 0;
          }
          for (final rough in [2.0, 6.0, 12.0, 30.0]) {
            expect(
              AutoLineartEngine.debugFillPinholes(mask, w, h, rough),
              _fillPinholesReference(mask, w, h, rough),
              reason: 'rough $rough',
            );
          }
        });
      }
    }
  });

  group('gives the same distances to the paper as the passes it replaced', () {
    for (final (w, h) in [(1, 1), (1, 30), (40, 1), (17, 33), (70, 45)]) {
      for (final density in [.0, .4, .9, 1.0]) {
        test('${w}x$h ink ${(density * 100).round()}%', () {
          final random = math.Random(w * 7 + h * 13 + (density * 10).round());
          final mask = Uint8List(w * h);
          for (var i = 0; i < mask.length; i++) {
            mask[i] = random.nextDouble() < density ? 1 : 0;
          }
          final got = AutoLineartEngine.debugDistanceToPaper(mask, w, h);
          final want = _distanceToPaperReference(mask, w, h);
          // Bit for bit, the columns with no paper (far values) included.
          expect(got.buffer.asUint64List(), want.buffer.asUint64List());
        });
      }
    }
  });

  test('analyses roughs into the very lines it did before it was sped up', () {
    // Changed on purpose (2026-12-04): corners are now found from the
    // outer edges of the ink and kept sharp, so the hair's zigzag and the
    // collar's corners reach the corner of the ink instead of being cut
    // round by a thick pen; a tight bend the rough drew round (the tips of
    // the scribbles) stays round instead of being pushed out past the ink
    // as a corner (the old lines left 7 to 44 px outside the scribbles'
    // ink, the new ones none); and each run between corners is smoothed on
    // its own. Changed on purpose again (2026-12-04): the point of a sharp
    // V drawn with a thinner pen than the rough width is no longer cut off
    // as a bump, and a shaky hand's sharp V is split into its two lines
    // (scribbles 2: where two strokes cross close to both their ends, each
    // now runs on to its own end as the rough does, instead of the two
    // being bent into one corner). Changed on purpose again (2026-12-04):
    // a line's free ends reach the outline of the rough's ink instead of
    // stopping half the pen's width short at the middle of its round end,
    // and a short line drawn on past a junction (a stroke ending just past
    // another) stays instead of being cut off as a bump. Changed on purpose
    // again (2026-12-04): the line runs down the middle of the rough's ink
    // where it is one stroke (thinning left a stroke an even number of
    // pixels wide half a pixel up or to the left of it), its free ends are
    // aimed along the stroke's curve rather than its chord, and smoothing
    // no longer pulls a tight curve (a small smile) in towards its inside.
    // Changed on purpose again (2026-12-04): two lines of different widths
    // running into one another are told apart, and the two lines of a band
    // (two strokes side by side in one ink) each run down the middle of
    // their own width rather than an even share of the band. Changed on
    // purpose again (2026-12-04): at a tight hairpin (the stroke turning back
    // on itself), the line's tip is moved out to the middle of the rough's
    // round end instead of stopping short inside it.
    const before = <String, int>{
      'character ink 4.0 rough 6.0': 0x7d88cf2ed67239ac,
      'character ink 4.0 rough 12.0': 0x7daee3ad47de90b5,
      'character ink 4.0 rough 20.0': 0x7b9fa9019a9b037,
      'character ink 8.0 rough 6.0': 0x3b19d0400a3426f3,
      'character ink 8.0 rough 12.0': 0x7cdbf87026e89e92,
      'character ink 8.0 rough 20.0': -0x33a9401c9fc8530b,
      'character ink 12.0 rough 6.0': -0x2dd9475cccaabf97,
      'character ink 12.0 rough 12.0': 0x139a7e0e42c75a6a,
      'character ink 12.0 rough 20.0': -0x17f360802785e87c,
      'character on white': 0x2ee108cc00fb147a,
      'character 400x220': -0x29cc0e2eddcbe02e,
      'scribbles 0': -0x2f9442b0ae82f307,
      'scribbles 1': -0x7290b89e5805f521,
      'scribbles 2': -0x7c04d1f624b0fc4c,
      'scribbles 3': -0x5f1152957837d048,
    };
    for (final (name, rgba, w, h, rough) in _cases()) {
      final graph = AutoLineartEngine.analyze(rgba, w, h, roughWidthPx: rough);
      expect(_fingerprint(graph), before[name], reason: name);
    }
  });
}

/// The pinhole filling as it was written before (one list per pixel).
Uint8List _fillPinholesReference(
  Uint8List mask,
  int width,
  int height,
  double rough,
) {
  final out = Uint8List.fromList(mask);
  final n = width * height;
  final maxSide = math.max(2, (rough / 2).floor());
  final maxArea = math.max(4, (rough * rough / 9).floor());
  final seen = Uint8List(n);
  final patch = <int>[];
  for (var start = 0; start < n; start++) {
    if (mask[start] != 0 || seen[start] != 0) continue;
    patch
      ..clear()
      ..add(start);
    seen[start] = 1;
    var enclosed = true;
    var minX = width, minY = height, maxX = -1, maxY = -1;
    for (var head = 0; head < patch.length; head++) {
      final p = patch[head];
      final x = p % width, y = p ~/ width;
      if (x == 0 || y == 0 || x == width - 1 || y == height - 1) {
        enclosed = false;
      }
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      for (final q in [p - 1, p + 1, p - width, p + width]) {
        if (q < 0 || q >= n) continue;
        if ((q - p).abs() == 1 && q ~/ width != y) continue;
        if (mask[q] != 0 || seen[q] != 0) continue;
        seen[q] = 1;
        patch.add(q);
      }
    }
    if (!enclosed || patch.length > maxArea) continue;
    if (maxX - minX + 1 > maxSide || maxY - minY + 1 > maxSide) continue;
    for (final p in patch) {
      out[p] = 1;
    }
  }
  return out;
}

/// The distance to the paper as it was written before (whole columns).
Float64List _distanceToPaperReference(Uint8List mask, int width, int height) {
  const far = 1e20;
  final grid = Float64List(width * height);
  for (var i = 0; i < grid.length; i++) {
    grid[i] = mask[i] != 0 ? far : 0;
  }
  final size = math.max(width, height);
  final f = Float64List(size), d = Float64List(size);
  final v = Int32List(size), z = Float64List(size + 1);
  void pass(int n) {
    var k = 0;
    v[0] = 0;
    z[0] = -far;
    z[1] = far;
    for (var q = 1; q < n; q++) {
      double meet(int at) =>
          ((f[q] + q * q) - (f[at] + at * at)) / (2 * q - 2 * at);
      var s = meet(v[k]);
      while (s <= z[k]) {
        k--;
        s = meet(v[k]);
      }
      k++;
      v[k] = q;
      z[k] = s;
      z[k + 1] = far;
    }
    k = 0;
    for (var q = 0; q < n; q++) {
      while (z[k + 1] < q) {
        k++;
      }
      final dq = q - v[k];
      d[q] = dq * dq + f[v[k]];
    }
  }

  for (var x = 0; x < width; x++) {
    for (var y = 0; y < height; y++) {
      f[y] = grid[y * width + x];
    }
    pass(height);
    for (var y = 0; y < height; y++) {
      grid[y * width + x] = d[y];
    }
  }
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      f[x] = grid[y * width + x];
    }
    pass(width);
    for (var x = 0; x < width; x++) {
      grid[y * width + x] = math.sqrt(d[x]);
    }
  }
  return grid;
}

/// A character's strokes (head, shirt, hair, smile) scaled by [scale] and
/// moved right by [offsetX], drawn [ink] px wide as anti-aliased discs.
Uint8List _character(int w, int h, double scale, double offsetX, double ink) {
  final rgba = Uint8List(w * h * 4);
  List<(double, double)> arc(
    double cx,
    double cy,
    double r,
    double from,
    double to,
  ) => [
    for (var a = from; a <= to + 1e-9; a += (to - from) / 48)
      (cx + r * math.cos(a), cy + r * math.sin(a)),
  ];
  List<(double, double)> quad(
    (double, double) a,
    (double, double) c,
    (double, double) b,
  ) => [
    for (var t = 0.0; t <= 1.0001; t += 1 / 24)
      (
        (1 - t) * (1 - t) * a.$1 + 2 * (1 - t) * t * c.$1 + t * t * b.$1,
        (1 - t) * (1 - t) * a.$2 + 2 * (1 - t) * t * c.$2 + t * t * b.$2,
      ),
  ];
  final strokes = [
    arc(115, 93, 60, 0, 2 * math.pi),
    [
      (64.0, 145.0),
      (165.0, 145.0),
      (194.0, 217.0),
      ...quad((194, 217), (115, 240), (35, 217)).skip(1),
      (64.0, 145.0),
    ],
    [
      ...quad((55, 95), (48, 20), (115, 27)),
      ...quad((115, 27), (186, 20), (178, 98)).skip(1),
      (145.0, 66.0),
      (114.0, 86.0),
      (94.0, 63.0),
      (55.0, 95.0),
    ],
    arc(115.5, 122, 13.5, .2, 2.9),
  ];
  void disc(double cx, double cy, double r) {
    for (var y = (cy - r - 1).floor(); y <= (cy + r + 1).ceil(); y++) {
      if (y < 0 || y >= h) continue;
      for (var x = (cx - r - 1).floor(); x <= (cx + r + 1).ceil(); x++) {
        if (x < 0 || x >= w) continue;
        final dx = x + .5 - cx, dy = y + .5 - cy;
        final d = math.sqrt(dx * dx + dy * dy);
        if (d > r + .5) continue;
        final a = ((r + .5 - d).clamp(0.0, 1.0) * 255).round();
        final i = (y * w + x) * 4;
        if (a > rgba[i + 3]) {
          rgba
            ..[i] = 36 * a ~/ 255
            ..[i + 1] = 39 * a ~/ 255
            ..[i + 2] = 57 * a ~/ 255
            ..[i + 3] = a;
        }
      }
    }
  }

  for (final line in strokes) {
    for (var k = 0; k + 1 < line.length; k++) {
      final ax = line[k].$1 * scale + offsetX, ay = line[k].$2 * scale;
      final bx = line[k + 1].$1 * scale + offsetX;
      final by = line[k + 1].$2 * scale;
      final steps = math
          .sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay))
          .ceil();
      for (var s = 0; s <= steps; s++) {
        final t = steps == 0 ? 0.0 : s / steps;
        disc(ax + (bx - ax) * t, ay + (by - ay) * t, ink / 2);
      }
    }
  }
  for (final (x, y) in const [(91.0, 104.0), (141.0, 104.0)]) {
    disc(x * scale + offsetX, y * scale, ink * .8);
  }
  return rgba;
}

/// [count] random curved strokes, 3 to 9 px wide ([seed] picks them).
Uint8List _scribbles(int w, int h, int count, int seed) {
  final random = math.Random(seed);
  final rgba = Uint8List(w * h * 4);
  for (var k = 0; k < count; k++) {
    final ax = random.nextDouble() * w, ay = random.nextDouble() * h;
    final cx = ax + (random.nextDouble() - .5) * w * .6;
    final cy = ay + (random.nextDouble() - .5) * h * .6;
    final bx = ax + (random.nextDouble() - .5) * w * .7;
    final by = ay + (random.nextDouble() - .5) * h * .7;
    final r = (3 + random.nextDouble() * 6) / 2;
    for (var t = 0.0; t <= 1; t += 1 / 400) {
      final px = (1 - t) * (1 - t) * ax + 2 * (1 - t) * t * cx + t * t * bx;
      final py = (1 - t) * (1 - t) * ay + 2 * (1 - t) * t * cy + t * t * by;
      for (var y = (py - r).floor(); y <= (py + r).ceil(); y++) {
        if (y < 0 || y >= h) continue;
        for (var x = (px - r).floor(); x <= (px + r).ceil(); x++) {
          if (x < 0 || x >= w) continue;
          final dx = x + .5 - px, dy = y + .5 - py;
          if (dx * dx + dy * dy > r * r) continue;
          final i = (y * w + x) * 4;
          rgba
            ..[i] = 30
            ..[i + 1] = 30
            ..[i + 2] = 40
            ..[i + 3] = 255;
        }
      }
    }
  }
  return rgba;
}

/// [rgba] flattened onto an opaque white sheet (a scanned rough).
Uint8List _onWhite(Uint8List rgba) {
  final out = Uint8List(rgba.length);
  for (var i = 0; i < rgba.length; i += 4) {
    final a = rgba[i + 3];
    for (var c = 0; c < 3; c++) {
      out[i + c] = math.min(255, rgba[i + c] + (255 - a));
    }
    out[i + 3] = 255;
  }
  return out;
}

/// A fingerprint of every number in [graph] (FNV-1a over the bits).
int _fingerprint(AutoLineartGraph graph) {
  var hash = 0xcbf29ce484222325;
  final bytes = ByteData(8);
  void add(int value) {
    bytes.setInt64(0, value);
    for (var i = 0; i < 8; i++) {
      hash = (hash ^ bytes.getUint8(i)) * 0x100000001b3;
    }
  }

  void addDouble(double value) {
    bytes.setFloat64(0, value);
    for (var i = 0; i < 8; i++) {
      hash = (hash ^ bytes.getUint8(i)) * 0x100000001b3;
    }
  }

  add(graph.width);
  add(graph.height);
  add(graph.analysisWidth);
  add(graph.analysisHeight);
  add(graph.paths.length);
  for (final path in graph.paths) {
    add(path.startIsJunction ? 1 : 0);
    add(path.endIsJunction ? 1 : 0);
    addDouble(path.persistence);
    addDouble(path.dotRadius);
    add(path.points.length);
    for (final p in path.points) {
      addDouble(p.x);
      addDouble(p.y);
    }
  }
  return hash;
}

/// The roughs [analyze] is checked on, with the rough widths.
List<(String, Uint8List, int, int, double)> _cases() => [
  for (final ink in [4.0, 8.0, 12.0])
    for (final rough in [6.0, 12.0, 20.0])
      (
        'character ink $ink rough $rough',
        _character(256, 256, 1, 0, ink),
        256,
        256,
        rough,
      ),
  ('character on white', _onWhite(_character(256, 256, 1, 0, 8)), 256, 256, 12),
  ('character 400x220', _character(400, 220, .9, 0, 6), 400, 220, 10),
  for (var seed = 0; seed < 4; seed++)
    (
      'scribbles $seed',
      _scribbles(320, 240, 12 + seed * 10, seed),
      320,
      240,
      12,
    ),
];
