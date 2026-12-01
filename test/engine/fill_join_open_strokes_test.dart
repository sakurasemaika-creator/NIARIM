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
/// area to fill, layer by layer, without drawing on any layer. Off (the
/// default), every fill comes out as before, byte for byte.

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
  });

  group('layer by layer', () {
    // Two half-circles with 10 px gaps at the top and bottom: a circle when
    // the two are drawn on one layer, two separate strokes on two layers.
    final left = arcPoints(100, 100, 60, 95, 265);
    final right = arcPoints(100, 100, 60, -85, 85);

    test('two half-circles on one layer are closed into a circle', () {
      final layer = _layer([left, right]);
      expect(_enclosed(layer, null, 100, 100), isFalse);
      final joins = openStrokeJoins(_lines(layer), _w, _h)!;
      expect(_enclosed(layer, joins, 100, 100), isTrue);
      // Across the gaps (not by chords of each half).
      expect(joins[40 * _w + 100], isNonZero);
      expect(joins[160 * _w + 100], isNonZero);
    });

    test('two half-circles on two layers are not joined to each other', () {
      final a = _layer([left]);
      final b = _layer([right]);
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
      // The gaps between the halves stay open: the middle of the circle
      // runs out through them.
      expect(joins?[40 * _w + 100] ?? 0, 0);
      expect(joins?[160 * _w + 100] ?? 0, 0);
      expect(_enclosed(merged, joins, 100, 100), isFalse);
      // A bucket tap in the middle leaks out through the gaps.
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
      expect(_filledAt(on, 146, 100), isTrue);
      expect(_filledAt(on, 152, 100), isFalse);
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
