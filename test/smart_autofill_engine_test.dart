import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/smart_autofill_engine.dart';
import 'package:niarim/models/smart_autofill.dart';

/// A tiny line-art canvas for the region decision tests.
class _Canvas {
  _Canvas(this.width, this.height) : boundary = Uint8List(width * height);

  final int width;
  final int height;
  final Uint8List boundary;

  void point(double x, double y) {
    final px = x.round();
    final py = y.round();
    if (px < 0 || px >= width || py < 0 || py >= height) return;
    boundary[py * width + px] = 255;
  }

  void line(double x1, double y1, double x2, double y2) {
    final steps = math.max((x2 - x1).abs(), (y2 - y1).abs()).ceil() * 2;
    for (var i = 0; i <= steps; i++) {
      final t = steps == 0 ? 0.0 : i / steps;
      point(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t);
    }
  }

  void circle(double cx, double cy, double r, {double gap = 0}) {
    for (var a = gap; a < math.pi * 2 - gap; a += 0.01) {
      point(cx + math.cos(a) * r, cy + math.sin(a) * r);
    }
  }

  void arc(double cx, double cy, double r, double from, double to) {
    for (var a = from; a <= to; a += 0.01) {
      point(cx + math.cos(a) * r, cy + math.sin(a) * r);
    }
  }
}

SmartAutofillSeed _seed(int label, double x, double y) => SmartAutofillSeed(
  label: label,
  points: Float32List.fromList([x, y, x + 4, y]),
  radius: 2,
);

void main() {
  group('SmartAutofillEngine.decide', () {
    test('hair and face share one fringe line, drawn once', () {
      // The natural way to draw: a hair outline, a face outline, and the
      // fringe boundary between them only once. Neither part is a closed
      // outline on its own layer; combined, the lines enclose both.
      final canvas = _Canvas(120, 120);
      canvas.arc(60, 52, 42, math.pi, math.pi * 2); // hair top
      canvas.line(18, 52, 24, 96); // hair sides
      canvas.line(102, 52, 96, 96);
      canvas.line(24, 96, 96, 96); // hair bottom edge behind the face
      canvas.arc(60, 66, 30, 0, math.pi); // face jaw
      canvas.line(30, 66, 30, 44); // face sides up to the fringe
      canvas.line(90, 66, 90, 44);
      canvas.line(30, 44, 45, 54); // fringe boundary, once
      canvas.line(45, 54, 60, 44);
      canvas.line(60, 44, 75, 54);
      canvas.line(75, 54, 90, 44);

      final result = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 120,
          height: 120,
          boundary: canvas.boundary,
          labelCount: 3,
          seeds: [_seed(1, 60, 24), _seed(2, 60, 72)],
        ),
      );

      int at(int x, int y) => result.labels[y * 120 + x];
      expect(at(60, 24), 1, reason: 'hair above the fringe');
      expect(at(24, 70), 1, reason: 'hair beside the face');
      expect(at(60, 72), 2, reason: 'face below the fringe');
      expect(at(60, 110), 0, reason: 'outside is background');
      expect(at(4, 4), 0);
    });

    test('internal lines split regions but keep the part', () {
      final canvas = _Canvas(100, 100);
      canvas.circle(50, 50, 38);
      canvas.line(50, 12, 50, 88); // a hair-bundle line through the middle
      canvas.line(20, 50, 80, 50);
      final result = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 100,
          height: 100,
          boundary: canvas.boundary,
          labelCount: 2,
          seeds: [_seed(1, 34, 34)],
        ),
      );
      int at(int x, int y) => result.labels[y * 100 + x];
      expect(at(34, 34), 1);
      expect(at(66, 34), 1, reason: 'the next bundle is the same part');
      expect(at(66, 66), 1);
      expect(at(4, 4), 0);
      expect(result.regionCount, greaterThan(2));
    });

    test('a line across a circle separates the two sides', () {
      final canvas = _Canvas(100, 100);
      canvas.circle(50, 50, 38);
      canvas.line(12, 50, 88, 50);
      final result = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 100,
          height: 100,
          boundary: canvas.boundary,
          labelCount: 3,
          seeds: [_seed(1, 50, 30), _seed(2, 50, 70)],
        ),
      );
      expect(result.labels[30 * 100 + 50], 1);
      expect(result.labels[70 * 100 + 50], 2);
    });

    test('a short line inside a circle does not leak the part outside', () {
      final canvas = _Canvas(100, 100);
      canvas.circle(50, 50, 38);
      canvas.line(38, 50, 62, 50); // reaches neither side
      final result = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 100,
          height: 100,
          boundary: canvas.boundary,
          labelCount: 2,
          seeds: [_seed(1, 50, 34)],
        ),
      );
      expect(result.labels[34 * 100 + 50], 1);
      expect(result.labels[66 * 100 + 50], 1, reason: 'around the line end');
      expect(result.labels[4 * 100 + 4], 0, reason: 'not outside the circle');
    });

    test('a small gap in the outline is closed, not leaked through', () {
      final canvas = _Canvas(100, 100);
      canvas.circle(50, 50, 38, gap: 0.09); // a few pixels missing
      final result = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 100,
          height: 100,
          boundary: canvas.boundary,
          labelCount: 2,
          seeds: [_seed(1, 50, 50)],
        ),
      );
      expect(result.labels[50 * 100 + 50], 1);
      expect(result.labels[50 * 100 + 94], 0, reason: 'beyond the gap');
      expect(result.labelAreas[1], lessThan(6000));
    });

    test('an invisible divider separates parts with no drawn boundary', () {
      final canvas = _Canvas(100, 100);
      canvas.circle(50, 50, 38);
      final result = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 100,
          height: 100,
          boundary: canvas.boundary,
          labelCount: 3,
          seeds: [_seed(1, 50, 32), _seed(2, 50, 68)],
          dividers: [
            SmartAutofillDivider(
              points: Float32List.fromList([12, 50, 88, 50]),
            ),
          ],
        ),
      );
      expect(result.labels[32 * 100 + 50], 1);
      expect(result.labels[68 * 100 + 50], 2);
    });

    test('no boundary at all still decides and flags review', () {
      final result = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 60,
          height: 60,
          boundary: Uint8List(60 * 60),
          labelCount: 2,
          seeds: [_seed(1, 30, 30)],
        ),
      );
      expect(result.labels[30 * 60 + 30], 1);
      expect(result.reviewPixels, greaterThan(0));
    });

    test('a part touching the canvas edge is not eaten by the background', () {
      final canvas = _Canvas(100, 100);
      canvas.line(30, 0, 30, 70);
      canvas.line(70, 0, 70, 70);
      canvas.line(30, 70, 70, 70);
      final result = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 100,
          height: 100,
          boundary: canvas.boundary,
          labelCount: 2,
          seeds: [_seed(1, 50, 34)],
        ),
      );
      expect(result.labels[4 * 100 + 50], 1, reason: 'up to the top edge');
      expect(result.labels[4 * 100 + 8], 0);
    });

    test('the previous frame carries parts, split and merged', () {
      final first = _Canvas(100, 100);
      first.circle(34, 50, 24);
      first.circle(68, 50, 24);
      final firstResult = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 100,
          height: 100,
          boundary: first.boundary,
          labelCount: 3,
          seeds: [_seed(1, 34, 50), _seed(2, 68, 50)],
        ),
      );
      // Next frame: the two shapes merged into one outline, no new seeds.
      final second = _Canvas(100, 100);
      second.arc(50, 50, 40, 0, math.pi * 2);
      final secondResult = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 100,
          height: 100,
          boundary: second.boundary,
          labelCount: 3,
          seeds: const [],
          previousLabels: firstResult.labels,
        ),
      );
      expect(secondResult.labels[50 * 100 + 30], 1);
      expect(secondResult.labels[50 * 100 + 72], 2);
      expect(secondResult.labels[4 * 100 + 4], 0);
    });

    test('a correction seed overrides the previous frame', () {
      final canvas = _Canvas(80, 80);
      canvas.circle(40, 40, 30);
      final previous = Uint8List(80 * 80)..fillRange(0, 80 * 80, 1);
      final result = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: 80,
          height: 80,
          boundary: canvas.boundary,
          labelCount: 3,
          seeds: [_seed(2, 40, 40)],
          previousLabels: previous,
        ),
      );
      expect(result.labels[40 * 80 + 40], 2);
    });

    test('analysis size is capped for large canvases', () {
      expect(
        SmartAutofillEngine.analysisSize(800, 600),
        (800, 600).$1 > 384 ? (384, 288) : (800, 600),
      );
      final (w, h) = SmartAutofillEngine.analysisSize(4000, 4000);
      expect(w, lessThanOrEqualTo(384));
      expect(w * h, lessThanOrEqualTo(SmartAutofillEngine.maxPixels));
      expect(SmartAutofillEngine.analysisSize(320, 240), (320, 240));
    });

    test('the capped decision stays within the memory budget', () {
      const width = 384;
      const height = 216;
      final canvas = _Canvas(width, height);
      for (var i = 0; i < 12; i++) {
        canvas.circle(40.0 + i * 28, 108, 42);
        canvas.line(40.0 + i * 28, 66, 40.0 + i * 28, 150);
      }
      final stopwatch = Stopwatch()..start();
      final result = SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: width,
          height: height,
          boundary: canvas.boundary,
          labelCount: 5,
          seeds: [
            _seed(1, 60, 90),
            _seed(2, 150, 120),
            _seed(3, 240, 90),
            _seed(4, 320, 120),
          ],
        ),
      );
      stopwatch.stop();
      // ignore: avoid_print
      print(
        'smart autofill 384x216: ${stopwatch.elapsedMilliseconds}ms, '
        '${(result.estimatedBytes / 1024).round()}KiB, '
        '${result.settledStates} settled states',
      );
      expect(result.estimatedBytes, lessThan(16 * 1024 * 1024));
      expect(result.settledStates, lessThanOrEqualTo(width * height * 2));
    });
  });

  group('SmartAutofillGuide', () {
    test('round-trips through JSON', () {
      const guide = SmartAutofillGuide(
        partIds: ['hair', 'skin'],
        anchors: [
          SmartAutofillAnchor(
            sceneId: 'scene1',
            frameIndex: 3,
            strokes: [
              SmartAutofillStroke(partId: 'hair', points: [0.4, 0.2, 0.5, 0.2]),
              SmartAutofillStroke(partId: null, points: [0.3, 0.5, 0.7, 0.5]),
              SmartAutofillStroke(partId: '', points: [0.05, 0.05, 0.1, 0.05]),
            ],
          ),
        ],
      );
      final restored = SmartAutofillGuide.fromJson(guide.toJson());
      expect(restored, isNotNull);
      expect(restored!.partIds, ['hair', 'skin']);
      expect(restored.anchors.single.frameIndex, 3);
      expect(restored.anchors.single.strokes[1].isDivider, isTrue);
      expect(restored.anchors.single.strokes[2].isBackground, isTrue);
      expect(guide.toJson(), isNot(contains('referenceLayerIds')));
      // A boundary-layer choice saved by an older version is ignored.
      final legacy = SmartAutofillGuide.fromJson({
        ...guide.toJson(),
        'referenceLayerIds': ['Layer0001'],
      });
      expect(legacy?.partIds, ['hair', 'skin']);
    });

    test('malformed saved guides are dropped, not fatal', () {
      expect(SmartAutofillGuide.fromJson(null), isNull);
      expect(SmartAutofillGuide.fromJson({'partIds': 'hair'}), isNull);
      expect(
        SmartAutofillGuide.fromJson({
          'partIds': ['hair'],
          'anchors': [
            {
              'sceneId': 's',
              'frameIndex': 0,
              'strokes': [
                {
                  'partId': 'hair',
                  'points': [0.1],
                },
              ],
            },
          ],
        }),
        isNull,
      );
    });
  });
}
