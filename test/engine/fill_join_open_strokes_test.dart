import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/autofill_engine.dart';
import 'package:niarim/engine/bucket_fill_engine.dart';
import 'package:niarim/engine/lasso_fill_engine.dart';
import 'package:niarim/engine/open_stroke_join.dart';
import 'package:niarim/models/autofill_preset.dart';

import '../helpers/fill_fixtures.dart';

/// 「途切れた線をつないで塗る」: auto-fill, the bucket and the lasso's
/// 「囲って塗る」 close the gaps left open in the lines before finding the
/// area to fill, layer by layer, without drawing on any layer: each stroke is
/// carried on past its end at the angle and curve it ends with, until it
/// meets the line it runs into. Off (the default), every fill comes out as
/// before, byte for byte.

/// The hashes of the fixture fills before joining open lines was added
/// (dev_branch 57ab9d81).
const _legacyHashes = {
  'autofill.gap0.colorUpdate': 'ba79f8ed',
  'autofill.gap0.repaint': '2b6593f5',
  'autofill.gap0.smartUpdate': '0a4fe055',
  'autofill.gap100.colorUpdate': 'ba79f8ed',
  'autofill.gap100.repaint': '38e77765',
  'autofill.gap100.smartUpdate': 'bb01abe5',
  'autofill.gradient.colorUpdate': 'a72344e5',
  'autofill.gradient.repaint': 'acefed15',
  'autofill.gradient.smartUpdate': '9a4c5295',
  'autofill.outline.colorUpdate': '2a797b8d',
  'autofill.outline.repaint': '370f411d',
  'autofill.outline.smartUpdate': '519e0d55',
  'autofill.solid.colorUpdate': 'ba79f8ed',
  'autofill.solid.repaint': '38e77765',
  'autofill.solid.smartUpdate': 'bb01abe5',
  'autofill.tone.colorUpdate': 'cd538b65',
  'autofill.tone.repaint': 'cffca127',
  'autofill.tone.smartUpdate': 'de0446d4',
  'bucket.135.28.0.0.false.fill': 'bac261d9',
  'bucket.135.28.0.0.false.tone': 'b2ba3278',
  'bucket.135.28.0.2.false.fill': 'ed2d45a5',
  'bucket.135.28.0.2.false.tone': '7e8616c4',
  'bucket.135.28.0.2.true.fill': 'bac261d9',
  'bucket.135.28.0.2.true.tone': 'b2ba3278',
  'bucket.135.28.30.0.false.fill': '963fc6a8',
  'bucket.135.28.30.0.false.tone': 'ce355b5b',
  'bucket.135.28.30.2.false.fill': 'b8e60225',
  'bucket.135.28.30.2.false.tone': '46de874e',
  'bucket.135.28.30.2.true.fill': '963fc6a8',
  'bucket.135.28.30.2.true.tone': 'ce355b5b',
  'bucket.135.28.selection': '83ed6759',
  'bucket.30.24.0.0.false.fill': '46339159',
  'bucket.30.24.0.0.false.tone': '321142f9',
  'bucket.30.24.0.2.false.fill': '986f9409',
  'bucket.30.24.0.2.false.tone': 'c851cf21',
  'bucket.30.24.0.2.true.fill': '46339159',
  'bucket.30.24.0.2.true.tone': '321142f9',
  'bucket.30.24.30.0.false.fill': '46339159',
  'bucket.30.24.30.0.false.tone': '321142f9',
  'bucket.30.24.30.2.false.fill': '986f9409',
  'bucket.30.24.30.2.false.tone': 'c851cf21',
  'bucket.30.24.30.2.true.fill': '46339159',
  'bucket.30.24.30.2.true.tone': '321142f9',
  'bucket.30.24.selection': '46339159',
  'bucket.40.100.0.0.false.fill': 'c7b291b9',
  'bucket.40.100.0.0.false.tone': '34a5a499',
  'bucket.40.100.0.2.false.fill': 'f262d4d9',
  'bucket.40.100.0.2.false.tone': 'df28cb61',
  'bucket.40.100.0.2.true.fill': 'c7b291b9',
  'bucket.40.100.0.2.true.tone': '34a5a499',
  'bucket.40.100.30.0.false.fill': 'c7b291b9',
  'bucket.40.100.30.0.false.tone': '34a5a499',
  'bucket.40.100.30.2.false.fill': 'f262d4d9',
  'bucket.40.100.30.2.false.tone': 'df28cb61',
  'bucket.40.100.30.2.true.fill': 'c7b291b9',
  'bucket.40.100.30.2.true.tone': '34a5a499',
  'bucket.40.100.selection': 'c7b291b9',
  'bucket.5.60.0.0.false.fill': 'bac261d9',
  'bucket.5.60.0.0.false.tone': 'b2ba3278',
  'bucket.5.60.0.2.false.fill': 'ed2d45a5',
  'bucket.5.60.0.2.false.tone': '7e8616c4',
  'bucket.5.60.0.2.true.fill': 'bac261d9',
  'bucket.5.60.0.2.true.tone': 'b2ba3278',
  'bucket.5.60.30.0.false.fill': '963fc6a8',
  'bucket.5.60.30.0.false.tone': 'ce355b5b',
  'bucket.5.60.30.2.false.fill': 'b8e60225',
  'bucket.5.60.30.2.false.tone': '46de874e',
  'bucket.5.60.30.2.true.fill': '963fc6a8',
  'bucket.5.60.30.2.true.tone': 'ce355b5b',
  'bucket.5.60.selection': '202ea0fd',
  'bucket.90.28.0.0.false.fill': 'bac261d9',
  'bucket.90.28.0.0.false.tone': 'b2ba3278',
  'bucket.90.28.0.2.false.fill': 'ed2d45a5',
  'bucket.90.28.0.2.false.tone': '7e8616c4',
  'bucket.90.28.0.2.true.fill': 'bac261d9',
  'bucket.90.28.0.2.true.tone': 'b2ba3278',
  'bucket.90.28.30.0.false.fill': '963fc6a8',
  'bucket.90.28.30.0.false.tone': 'ce355b5b',
  'bucket.90.28.30.2.false.fill': 'b8e60225',
  'bucket.90.28.30.2.false.tone': '46de874e',
  'bucket.90.28.30.2.true.fill': '963fc6a8',
  'bucket.90.28.30.2.true.tone': 'ce355b5b',
  'bucket.90.28.selection': '67c0de51',
  'lasso.corner.clear': 'c7ab8ae1',
  'lasso.corner.red': 'c7ab8ae1',
  'lasso.corner.tone': 'c7ab8ae1',
  'lasso.ring.clear': 'c7ab8ae1',
  'lasso.ring.red': '89668f4d',
  'lasso.ring.tone': 'ddd0bc51',
};

const _w = 200, _h = 200;

/// A layer (premultiplied RGBA, [_w] × [_h]) with [strokes] of [width].
Uint8List _layer(List<List<(double, double)>> strokes, {double width = 4}) {
  final rgba = Uint8List(_w * _h * 4);
  for (final points in strokes) {
    drawStroke(rgba, _w, _h, points, width);
  }
  return rgba;
}

/// The line pixels of [rgba] (any paint).
Uint8List _lines(Uint8List rgba) {
  final out = Uint8List(rgba.length ~/ 4);
  for (var p = 0; p < out.length; p++) {
    if (rgba[p * 4 + 3] != 0) out[p] = 1;
  }
  return out;
}

/// Whether ([x], [y]) is shut off from the canvas edge by [rgba]'s lines
/// and [joins].
bool _enclosed(Uint8List rgba, Uint8List? joins, int x, int y) {
  final w = _w, h = _h;
  bool wall(int p) => rgba[p * 4 + 3] != 0 || (joins != null && joins[p] != 0);
  final seen = Uint8List(w * h);
  final queue = <int>[];
  void seed(int p) {
    if (!wall(p) && seen[p] == 0) {
      seen[p] = 1;
      queue.add(p);
    }
  }

  for (var i = 0; i < w; i++) {
    seed(i);
    seed((h - 1) * w + i);
  }
  for (var j = 0; j < h; j++) {
    seed(j * w);
    seed(j * w + w - 1);
  }
  for (var head = 0; head < queue.length; head++) {
    final p = queue[head];
    final px = p % w;
    if (px > 0) seed(p - 1);
    if (px < w - 1) seed(p + 1);
    if (p >= w) seed(p - w);
    if (p < w * h - w) seed(p + w);
  }
  final p = y * w + x;
  return !wall(p) && seen[p] == 0;
}

/// A C: a circle round (100, 100) open on the right (a 80° gap).
List<(double, double)> get _c => arcPoints(100, 100, 60, 40, 320);

const _part = AutofillPart(id: 'p', name: 'p', color: 0xFF3388CC);

/// An arc round (100, 100) of radius 60 from [from]° to [to]°, drawn by a
/// hand that wobbles: the radius waves by 1.5 px and each point is off by up
/// to 0.6 px more.
List<(double, double)> _jittered(int seed, double from, double to) {
  final random = math.Random(seed);
  final phase = random.nextDouble() * 6;
  final points = <(double, double)>[];
  final steps = ((to - from) / 3).ceil();
  for (var i = 0; i <= steps; i++) {
    final a = (from + (to - from) * i / steps) * math.pi / 180;
    final r =
        60 + 1.5 * math.sin(3 * a + phase) + (random.nextDouble() - 0.5) * 1.2;
    points.add((100 + r * math.cos(a), 100 + r * math.sin(a)));
  }
  return points;
}

/// [lines] with the joins drawn straight across every gap, as they were
/// before strokes were carried on along their curves.
Uint8List? _straightJoins(Uint8List lines) {
  debugStraightOpenStrokeJoins = true;
  try {
    return openStrokeJoins(lines, _w, _h);
  } finally {
    debugStraightOpenStrokeJoins = false;
  }
}

/// How many pixels of [fill] are painted.
int _painted(Uint8List fill) {
  var n = 0;
  for (var p = 0; p < _w * _h; p++) {
    if (fill[p * 4 + 3] != 0) n++;
  }
  return n;
}

bool _filledAt(Uint8List fill, int x, int y) => fill[(y * _w + x) * 4 + 3] != 0;

void main() {
  group('joining open lines', () {
    test('an open C is closed across its gap', () {
      final layer = _layer([_c]);
      expect(_enclosed(layer, null, 100, 100), isFalse);
      final joins = openStrokeJoins(_lines(layer), _w, _h);
      expect(joins, isNotNull);
      expect(_enclosed(layer, joins, 100, 100), isTrue);
    });

    test('an almost closed circle is closed across its small gap', () {
      // A 6 px gap at the right.
      final layer = _layer([arcPoints(100, 100, 60, 3.5, 356.5)]);
      expect(_enclosed(layer, null, 100, 100), isFalse);
      final joins = openStrokeJoins(_lines(layer), _w, _h)!;
      expect(_enclosed(layer, joins, 100, 100), isTrue);
      // Closed across the gap, not by a chord through the middle.
      expect(joins[100 * _w + 100], 0);
      expect(_enclosed(layer, joins, 60, 100), isTrue);
    });

    test('a stroke stopping just short of another line is joined to it', () {
      // A U and a lid that stops 10 px short of the U's right arm.
      final layer = _layer([
        [(40, 40), (40, 160), (160, 160), (160, 40)],
        [(40, 40), (148, 40)],
      ]);
      expect(_enclosed(layer, null, 100, 100), isFalse);
      final joins = openStrokeJoins(_lines(layer), _w, _h);
      expect(_enclosed(layer, joins, 100, 100), isTrue);
    });

    test('strokes far apart are not joined', () {
      // ( and ), 120 px apart.
      final layer = _layer([
        arcPoints(130, 100, 70, 130, 230),
        arcPoints(70, 100, 70, -50, 50),
      ]);
      final joins = openStrokeJoins(_lines(layer), _w, _h);
      expect(_enclosed(layer, joins, 100, 100), isFalse);
    });

    test('a straight line and a shallow arc are left open', () {
      final layer = _layer([
        [(20, 20), (180, 30)],
        arcPoints(100, 40, 80, 60, 120),
      ]);
      expect(openStrokeJoins(_lines(layer), _w, _h), isNull);
    });

    test('a dot beside a line is not joined to it', () {
      final layer = _layer([
        [(20, 100), (180, 100)],
        [(100, 88), (100, 88)],
      ], width: 9);
      expect(openStrokeJoins(_lines(layer), _w, _h), isNull);
    });

    test('a join never covers a line pixel', () {
      final layer = _layer([_c]);
      final joins = openStrokeJoins(_lines(layer), _w, _h)!;
      for (var p = 0; p < joins.length; p++) {
        if (joins[p] != 0) expect(layer[p * 4 + 3], 0);
      }
    });

    test('an outline cut off by the canvas edge is closed along it', () {
      // A U standing on the bottom edge (its ends run off the canvas).
      final layer = _layer([
        [(50, 200), (50, 80), (150, 80), (150, 200)],
      ]);
      expect(_enclosed(layer, null, 100, 150), isFalse);
      final joins = openStrokeJoins(_lines(layer), _w, _h);
      expect(_enclosed(layer, joins, 100, 150), isTrue);
    });

    test('two straight strokes that stop short of a corner meet at it, '
        'sharp', () {
      // A box whose lid stops 16 px short of its top-right corner, and whose
      // right side stops 16 px below it.
      final layer = _layer([
        [(40, 40), (40, 160), (160, 160), (160, 56)],
        [(40, 40), (144, 40)],
      ], width: 6);
      final lines = _lines(layer);
      final paper = onPaper(layer);
      Uint8List bucket(Uint8List? joins) => BucketFillEngine().fill(
        canvasData: paper,
        width: _w,
        height: _h,
        startX: 100,
        startY: 100,
        fillColor: const ui.Color(0xFFCC4411),
        joins: joins,
      );
      bool painted(Uint8List fill, int x, int y) =>
          fill[(y * _w + x) * 4 + 2] == 0x11;
      final joins = openStrokeJoins(lines, _w, _h)!;
      final sharp = bucket(joins);
      // The innermost pixel of the corner is filled, and nothing outside it.
      expect(painted(sharp, 156, 44), isTrue);
      expect(painted(sharp, 100, 100), isTrue);
      expect(painted(sharp, 166, 34), isFalse);
      expect(painted(sharp, 5, 5), isFalse);
      // The two strokes run on to the corner (where neither was drawn).
      expect(joins[40 * _w + 160], isNonZero);
      // A straight join across the gap bevels the corner off.
      final bevel = bucket(_straightJoins(lines));
      expect(painted(bevel, 100, 100), isTrue);
      expect(painted(bevel, 156, 44), isFalse);
    });

    test('a U that stops short of the canvas edge runs on round to it', () {
      // A circle round (100, 150) whose bottom is off the canvas, drawn to
      // 11 px above the bottom edge.
      final layer = _layer([arcPoints(100, 150, 60, 140, 400)]);
      final lines = _lines(layer);
      final joins = openStrokeJoins(lines, _w, _h)!;
      expect(_enclosed(layer, joins, 100, 150), isTrue);
      // Closed along the circle to the edge, and along the edge: the bottom
      // of the circle inside the canvas is enclosed.
      expect(_enclosed(layer, joins, 100, 196), isTrue);
      expect(_enclosed(layer, joins, 75, 196), isTrue);
      // Not out past the circle.
      expect(_enclosed(layer, joins, 45, 196), isFalse);
      // A straight join across the gap leaves the bottom open.
      final straight = _straightJoins(lines);
      expect(_enclosed(layer, straight, 100, 150), isTrue);
      expect(_enclosed(layer, straight, 100, 196), isFalse);
    });

    test('a 120° arc, the smile of a face and an S stay open', () {
      // Closed round, each would need more turning than it is drawn with.
      expect(
        openStrokeJoins(
          _lines(_layer([arcPoints(100, 100, 50, 30, 150)])),
          _w,
          _h,
        ),
        isNull,
      );
      final s = [
        ...arcPoints(100, 70, 30, -90, 90),
        ...arcPoints(100, 130, 30, 270, 90),
      ];
      expect(openStrokeJoins(_lines(_layer([s])), _w, _h), isNull);
      // The face is closed across its gap; nothing is drawn round the smile.
      final face = _layer([
        arcPoints(100, 100, 70, 200, 520),
        arcPoints(100, 120, 25, 30, 150),
      ]);
      final joins = openStrokeJoins(_lines(face), _w, _h)!;
      for (var y = 80; y < 150; y++) {
        for (var x = 60; x < 140; x++) {
          expect(joins[y * _w + x], 0, reason: '($x, $y)');
        }
      }
    });
  });

  group('layer by layer', () {
    // Two L strokes that make a box, with 8 px gaps at its top-left and
    // bottom-right corners: a box when the two are drawn on one layer, two
    // open strokes on two layers (neither closes on its own).
    final top = [(48.0, 60.0), (160.0, 60.0), (160.0, 132.0)];
    final bottom = [(152.0, 140.0), (40.0, 140.0), (40.0, 68.0)];

    test('two L strokes on one layer are closed into a box', () {
      final layer = _layer([top, bottom]);
      expect(_enclosed(layer, null, 100, 100), isFalse);
      final joins = openStrokeJoins(_lines(layer), _w, _h)!;
      expect(_enclosed(layer, joins, 100, 100), isTrue);
      // At both corners, sharp.
      expect(joins[60 * _w + 40], isNonZero);
      expect(joins[140 * _w + 160], isNonZero);
    });

    test('two L strokes on two layers are not joined to each other', () {
      final a = _layer([top]);
      final b = _layer([bottom]);
      // Neither closes on its own.
      expect(openStrokeJoins(_lines(a), _w, _h), isNull);
      expect(openStrokeJoins(_lines(b), _w, _h), isNull);
      final merged = Uint8List(a.length);
      for (var i = 0; i < merged.length; i++) {
        merged[i] = a[i] > b[i] ? a[i] : b[i];
      }
      final paper = onPaper(merged);
      final joins = BucketFillEngine().joinsForLayers(
        layers: [
          for (final layer in [a, b]) BucketLayerPixels.crop(layer, _w, _h)!,
        ],
        canvasData: paper,
        width: _w,
        height: _h,
        startX: 100,
        startY: 100,
      );
      // The corners stay open: the middle of the box runs out through them.
      expect(joins?[60 * _w + 40] ?? 0, 0);
      expect(joins?[140 * _w + 160] ?? 0, 0);
      expect(_enclosed(merged, joins, 100, 100), isFalse);
      // A bucket tap in the middle leaks out through the corners.
      final filled = BucketFillEngine().fill(
        canvasData: paper,
        width: _w,
        height: _h,
        startX: 100,
        startY: 100,
        fillColor: const ui.Color(0xFFCC4411),
        joins: joins,
      );
      expect(filled[(5 * _w + 5) * 4 + 2], isNot(255));

      // On one layer, the same lines are closed, and the tap stays inside.
      final together = BucketFillEngine().joinsForLayers(
        layers: [BucketLayerPixels.crop(merged, _w, _h)!],
        canvasData: paper,
        width: _w,
        height: _h,
        startX: 100,
        startY: 100,
      );
      expect(_enclosed(merged, together, 100, 100), isTrue);
      final inside = BucketFillEngine().fill(
        canvasData: paper,
        width: _w,
        height: _h,
        startX: 100,
        startY: 100,
        fillColor: const ui.Color(0xFFCC4411),
        joins: together,
      );
      expect(inside[(5 * _w + 5) * 4 + 2], 255);
      expect(inside[(100 * _w + 100) * 4 + 2], 0x11);
    });
  });

  group('auto-fill', () {
    final engine = AutofillEngine();
    final joining = _part.copyWith(joinOpenStrokes: true);

    test('fills an open C only when joining', () {
      final layer = _layer([_c]);
      final off = engine.repaint(
        lineartData: layer,
        width: _w,
        height: _h,
        part: _part,
      );
      expect(_filledAt(off, 100, 100), isFalse);
      final on = engine.repaint(
        lineartData: layer,
        width: _w,
        height: _h,
        part: joining,
      );
      expect(_filledAt(on, 100, 100), isTrue);
      expect(_filledAt(on, 5, 5), isFalse);
      // The gap's join is painted too (no unpainted line where none is
      // drawn), and nothing is drawn on the line art.
      // Closed round, along the circle the C was drawn on (not by a straight
      // cut across its gap at x ≈ 146).
      expect(_filledAt(on, 156, 100), isTrue);
      expect(_filledAt(on, 166, 100), isFalse);
      final run = runAutofillExecuteInIsolate((
        mode: AutofillMode.repaint,
        lineartData: layer,
        existingData: null,
        width: _w,
        height: _h,
        part: joining,
        toneTexture: null,
        toneWidth: 64,
        toneHeight: 64,
      ))!;
      final lines = run.lines ?? layer;
      for (var p = 0; p < _w * _h; p++) {
        expect(lines[p * 4 + 3], layer[p * 4 + 3]);
      }
    });

    test('closes a C with a 60° gap into its circle', () {
      // The C, and the whole circle it was drawn on.
      final c = _layer([arcPoints(100, 100, 60, 30, 330)]);
      final circle = _layer([arcPoints(100, 100, 60, 0, 360)]);
      int filled(Uint8List fill) {
        var n = 0;
        for (var p = 0; p < _w * _h; p++) {
          if (fill[p * 4 + 3] != 0) n++;
        }
        return n;
      }

      final whole = filled(
        engine.repaint(lineartData: circle, width: _w, height: _h, part: _part),
      );
      final joined = filled(
        engine.repaint(lineartData: c, width: _w, height: _h, part: joining),
      );
      // The circle's inside, and the join along the gap's 60° of its line.
      expect(joined, greaterThanOrEqualTo(0.98 * whole));
      expect(joined, lessThanOrEqualTo(1.03 * whole));
      // A straight cut across the gap (drawn as a line, what the join used
      // to be) fills less, and leaves the gap's side of the circle empty.
      final ends = [
        (100 + 60 * 0.8660, 100 + 60 * 0.5),
        (100 + 60 * 0.8660, 100 - 60 * 0.5),
      ];
      final chord = _layer([arcPoints(100, 100, 60, 30, 330), ends]);
      final cut = engine.repaint(
        lineartData: chord,
        width: _w,
        height: _h,
        part: _part,
      );
      expect(filled(cut), lessThan(joined));
      final round = engine.repaint(
        lineartData: c,
        width: _w,
        height: _h,
        part: joining,
      );
      // Inside the circle, past where the straight cut would be.
      expect(_filledAt(round, 156, 100), isTrue);
      expect(_filledAt(cut, 156, 100), isFalse);
    });

    test('closes a half circle into its circle', () {
      final whole = _painted(
        engine.repaint(
          lineartData: _layer([arcPoints(100, 100, 60, 0, 360)]),
          width: _w,
          height: _h,
          part: _part,
        ),
      );
      // The left half of the circle.
      final half = _layer([arcPoints(100, 100, 60, 90, 270)]);
      final on = engine.repaint(
        lineartData: half,
        width: _w,
        height: _h,
        part: joining,
      );
      expect(_painted(on), greaterThanOrEqualTo(0.98 * whole));
      expect(_painted(on), lessThanOrEqualTo(1.10 * whole));
      // The right half, where nothing is drawn, is filled out to the circle.
      expect(_filledAt(on, 150, 100), isTrue);
      expect(_filledAt(on, 100, 100), isTrue);
      expect(_filledAt(on, 166, 100), isFalse);
      expect(_filledAt(on, 5, 5), isFalse);
      // A hand-drawn half circle closes round too.
      for (var seed = 1; seed <= 4; seed++) {
        final wobbly = engine.repaint(
          lineartData: _layer([_jittered(seed, 90, 270)]),
          width: _w,
          height: _h,
          part: joining,
        );
        // Its ends lead a little in or out (a hand's half circle is not a
        // true one), but it closes round, near the circle.
        expect(_filledAt(wobbly, 145, 100), isTrue, reason: 'seed $seed');
        expect(_filledAt(wobbly, 175, 100), isFalse, reason: 'seed $seed');
        expect(_painted(wobbly), greaterThanOrEqualTo(0.93 * whole));
        expect(_painted(wobbly), lessThanOrEqualTo(1.15 * whole));
      }
    });

    test('closes a face outline round across its gap', () {
      // A face drawn with a 40° gap on the left.
      final face = _layer([arcPoints(100, 100, 70, 200, 520)]);
      final on = engine.repaint(
        lineartData: face,
        width: _w,
        height: _h,
        part: joining,
      );
      // The left of the circle (its line at x = 30) is filled out to where
      // the circle runs, past the gap's straight chord (x ≈ 34); nothing
      // outside it.
      expect(_filledAt(on, 34, 100), isTrue);
      expect(_filledAt(on, 31, 100), isTrue);
      expect(_filledAt(on, 26, 100), isFalse);
      expect(_filledAt(on, 5, 100), isFalse);
    });

    test('closes hand-drawn Cs round, though the hand wobbles', () {
      final whole = _painted(
        engine.repaint(
          lineartData: _layer([arcPoints(100, 100, 60, 0, 360)]),
          width: _w,
          height: _h,
          part: _part,
        ),
      );
      for (var seed = 1; seed <= 8; seed++) {
        final c = _layer([_jittered(seed, 30, 330)]);
        final on = engine.repaint(
          lineartData: c,
          width: _w,
          height: _h,
          part: joining,
        );
        final reason = 'seed $seed';
        expect(_filledAt(on, 100, 100), isTrue, reason: reason);
        expect(_filledAt(on, 5, 5), isFalse, reason: reason);
        // Round across the gap, past where a straight cut would be.
        expect(_filledAt(on, 156, 100), isTrue, reason: reason);
        expect(_filledAt(on, 168, 100), isFalse, reason: reason);
        expect(_painted(on), greaterThanOrEqualTo(0.98 * whole));
        expect(_painted(on), lessThanOrEqualTo(1.04 * whole));
      }
    });

    test('fills an almost closed shape', () {
      final layer = _layer([arcPoints(100, 100, 60, 3.5, 356.5)]);
      final on = engine.repaint(
        lineartData: layer,
        width: _w,
        height: _h,
        part: joining,
      );
      expect(_filledAt(on, 100, 100), isTrue);
      expect(_filledAt(on, 5, 5), isFalse);
    });

    test('does not fill between strokes far apart', () {
      final layer = _layer([
        arcPoints(130, 100, 70, 130, 230),
        arcPoints(70, 100, 70, -50, 50),
      ]);
      final on = engine.repaint(
        lineartData: layer,
        width: _w,
        height: _h,
        part: joining,
      );
      expect(_filledAt(on, 100, 100), isFalse);
    });

    test('the setting is saved with the part, and off by default', () {
      expect(_part.joinOpenStrokes, isFalse);
      expect(_part.toJson().containsKey('joinOpenStrokes'), isFalse);
      final saved = joining.toJson();
      expect(saved['joinOpenStrokes'], isTrue);
      expect(AutofillPart.fromJson(saved).joinOpenStrokes, isTrue);
      expect(AutofillPart.fromJson(_part.toJson()).joinOpenStrokes, isFalse);
    });
  });

  group('lasso 囲って塗る', () {
    final lasso = LassoFillEngine();
    const around = [
      ui.Offset(10, 10),
      ui.Offset(190, 10),
      ui.Offset(190, 190),
      ui.Offset(10, 190),
    ];

    test('fills an open C only when joining', () {
      final layer = _layer([_c]);
      final off = lasso.fillEnclosed(
        points: around,
        color: const ui.Color(0xFFEE2211),
        canvasData: layer,
        width: _w,
        height: _h,
      );
      expect(_filledAt(off, 100, 100), isFalse);
      final on = lasso.fillEnclosed(
        points: around,
        color: const ui.Color(0xFFEE2211),
        canvasData: layer,
        width: _w,
        height: _h,
        joinOpenStrokes: true,
      );
      expect(_filledAt(on, 100, 100), isTrue);
      expect(_filledAt(on, 15, 15), isFalse);
    });

    test('a higher line threshold fills under the soft edge', () {
      final layer = _layer([arcPoints(100, 100, 60, 0, 360)]);
      final hard = lasso.fillEnclosed(
        points: around,
        color: const ui.Color(0xFFEE2211),
        canvasData: layer,
        width: _w,
        height: _h,
      );
      final soft = lasso.fillEnclosed(
        points: around,
        color: const ui.Color(0xFFEE2211),
        canvasData: layer,
        width: _w,
        height: _h,
        lineAlphaLimit: 200,
      );
      var reached = 0;
      for (var p = 0; p < _w * _h; p++) {
        final a = layer[p * 4 + 3];
        if (a == 0 || a > 200) {
          // Outside the soft edge both fills agree.
          expect(soft[p * 4 + 3], hard[p * 4 + 3]);
          continue;
        }
        // The soft edge keeps its line, with the fill behind it.
        if (soft[p * 4 + 3] > hard[p * 4 + 3]) reached++;
        expect(soft[p * 4 + 3], greaterThanOrEqualTo(a));
      }
      expect(reached, greaterThan(0));
    });
  });

  test('with joining off, every fill is as before, byte for byte', () {
    expect(fixtureFillHashes(), _legacyHashes);
  });
}
