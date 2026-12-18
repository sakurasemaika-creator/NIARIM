// The stroke tip shown at once while tiles decode: which brushes it
// may stand in for, where one frame of prediction puts it, and the
// live region's growth. The tip is display only; the artwork is the
// stamps, checked pixel for pixel elsewhere.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/drawing_engine.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/services/brush_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final brushes = {for (final b in BrushService.builtInBrushes) b.id: b};

  DrawingEngine engineFor(String id) {
    final tm = TileManager(canvasWidth: 640, canvasHeight: 480);
    addTearDown(tm.dispose);
    return DrawingEngine(tileManager: tm)
      ..currentColor = Colors.black
      ..currentBrush = brushes[id]
      ..pressureEnabled = false;
  }

  group('tipPreviewEligible', () {
    test('plain round brushes can show their newest segment at once', () {
      for (final id in ['Brush0001', 'Brush0002', 'Brush0008', 'Brush0003']) {
        expect(engineFor(id).tipPreviewEligible, isTrue, reason: id);
      }
    });

    test('textured, mixing and grain brushes wait for their tiles', () {
      // 水彩 (mixing), チョーク (grain), ウェーブヘア (tip image),
      // カリグラフィー (flat nib), ピクセルペン (pixel grid).
      for (final id in [
        'Brush0010',
        'Brush0012',
        'Brush0023',
        'Brush0006',
        'Brush0014',
      ]) {
        expect(engineFor(id).tipPreviewEligible, isFalse, reason: id);
      }
    });

    test('the preview dab matches the stamp size and opacity', () {
      final engine = engineFor('Brush0001');
      final preview = engine.tipPreviewAt(const StrokePoint(x: 10, y: 10))!;
      expect(preview.diameter, brushes['Brush0001']!.size);
      expect(preview.alpha, 1.0);
      engine.currentColor = const Color(0x80000000);
      expect(
        engine.tipPreviewAt(const StrokePoint(x: 10, y: 10))!.alpha,
        closeTo(0.5, 0.01),
      );
      engine.isEraser = true;
      expect(
        engine.tipPreviewAt(const StrokePoint(x: 10, y: 10))!.alpha,
        1.0,
        reason: 'an eraser segment erases at the brush opacity',
      );
    });

    test('lastStrokePoint follows the effective point', () {
      final engine = engineFor('Brush0001');
      expect(engine.lastStrokePoint, isNull);
      engine.beginStroke(const StrokePoint(x: 10, y: 20), 'l');
      engine.continueStroke(const StrokePoint(x: 60, y: 20), 'l');
      expect(engine.lastStrokePoint, const ui.Offset(60, 20));
      engine.endStroke();
      expect(engine.lastStrokePoint, isNull);
    });
  });

  group('predictedTipEnd', () {
    test('one frame ahead on a fast straight stroke', () {
      final end = predictedTipEnd(
        previous: const Offset(0, 0),
        from: const Offset(60, 0),
        to: const Offset(120, 0),
        intervalMs: 16.7,
        horizonMs: 16.7,
      );
      expect(end, const Offset(180, 0));
    });

    test('no prediction when slow, turning, or untimed', () {
      expect(
        predictedTipEnd(
          previous: const Offset(0, 0),
          from: const Offset(5, 0),
          to: const Offset(10, 0),
          intervalMs: 16.7,
          horizonMs: 16.7,
        ),
        isNull,
      );
      expect(
        predictedTipEnd(
          previous: const Offset(0, 0),
          from: const Offset(60, 0),
          to: const Offset(60, 60),
          intervalMs: 16.7,
          horizonMs: 16.7,
        ),
        isNull,
      );
      expect(
        predictedTipEnd(
          previous: const Offset(0, 0),
          from: const Offset(60, 0),
          to: const Offset(120, 0),
          intervalMs: 0,
          horizonMs: 16.7,
        ),
        isNull,
      );
    });

    test('the extension is capped', () {
      final end = predictedTipEnd(
        previous: const Offset(0, 0),
        from: const Offset(200, 0),
        to: const Offset(400, 0),
        intervalMs: 8,
        horizonMs: 16.7,
      )!;
      expect((end - const Offset(400, 0)).distance, lessThanOrEqualTo(80));
    });
  });

  group('expandLiveDirty', () {
    const canvas = Size(1920, 1080);

    test('covers the added rect, snapped and clamped', () {
      final dirty = expandLiveDirty(
        null,
        const Rect.fromLTWH(700, 400, 60, 20),
        canvas,
      );
      expect(dirty.contains(const Offset(700, 400)), isTrue);
      expect(dirty.contains(const Offset(760, 420)), isTrue);
      final edge = expandLiveDirty(
        null,
        const Rect.fromLTWH(-50, -50, 100, 100),
        canvas,
      );
      expect(edge.left, 0);
      expect(edge.top, 0);
    });

    test('only grows, and stays put inside itself', () {
      final first = expandLiveDirty(
        null,
        const Rect.fromLTWH(700, 400, 60, 20),
        canvas,
      );
      final inside = expandLiveDirty(
        first,
        const Rect.fromLTWH(710, 405, 10, 10),
        canvas,
      );
      expect(inside, first);
      final grown = expandLiveDirty(
        first,
        const Rect.fromLTWH(1200, 400, 60, 20),
        canvas,
      );
      expect(grown.contains(first.topLeft), isTrue);
      expect(grown.contains(const Offset(1260, 420)), isTrue);
      expect(grown.width, greaterThan(first.width));
    });
  });
}
