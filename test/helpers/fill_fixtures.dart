import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:niarim/engine/autofill_engine.dart';
import 'package:niarim/engine/bucket_fill_engine.dart';
import 'package:niarim/engine/lasso_fill_engine.dart';
import 'package:niarim/models/autofill_gradient.dart';
import 'package:niarim/models/autofill_preset.dart';

/// Line art and fills for checking that the fills stay the same, byte for
/// byte, while joining open lines is off. Only the settings the fills had
/// before that option are used here. The gradient fixture's colours mix
/// like paint (as the autofill gradient now does), so its hashes pin that
/// mixing rather than straight RGB interpolation.

const fixtureWidth = 160;
const fixtureHeight = 120;

/// Draws an anti-aliased black stroke of [width] along [points] into the
/// premultiplied RGBA [rgba] ([w] × [h]).
void drawStroke(
  Uint8List rgba,
  int w,
  int h,
  List<(double, double)> points,
  double width,
) {
  final r = width / 2;
  for (var k = 0; k + 1 < points.length; k++) {
    final (ax, ay) = points[k];
    final (bx, by) = points[k + 1];
    final x0 = math.max(0, (math.min(ax, bx) - r - 2).floor());
    final x1 = math.min(w - 1, (math.max(ax, bx) + r + 2).ceil());
    final y0 = math.max(0, (math.min(ay, by) - r - 2).floor());
    final y1 = math.min(h - 1, (math.max(ay, by) + r + 2).ceil());
    final vx = bx - ax, vy = by - ay;
    final l2 = vx * vx + vy * vy;
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final px = x + 0.5 - ax, py = y + 0.5 - ay;
        var t = l2 == 0 ? 0.0 : (px * vx + py * vy) / l2;
        t = t.clamp(0.0, 1.0);
        final ox = px - t * vx, oy = py - t * vy;
        final d = math.sqrt(ox * ox + oy * oy);
        final cover = (r + 0.5 - d).clamp(0.0, 1.0);
        final a = (cover * 255).round();
        final i = (y * w + x) * 4 + 3;
        if (a > rgba[i]) rgba[i] = a;
      }
    }
  }
}

/// Points along a circle's arc from [fromDeg] to [toDeg] (degrees, y down).
List<(double, double)> arcPoints(
  double cx,
  double cy,
  double radius,
  double fromDeg,
  double toDeg,
) {
  final steps = math.max(8, ((toDeg - fromDeg).abs() / 3).ceil());
  return [
    for (var i = 0; i <= steps; i++)
      () {
        final a = (fromDeg + (toDeg - fromDeg) * i / steps) * math.pi / 180;
        return (cx + radius * math.cos(a), cy + radius * math.sin(a));
      }(),
  ];
}

/// Line art with a closed box, an open C, a circle with a small gap, a U
/// standing on the bottom edge and a short dash.
Uint8List fixtureLineArt() {
  const w = fixtureWidth, h = fixtureHeight;
  final rgba = Uint8List(w * h * 4);
  drawStroke(rgba, w, h, [(8, 8), (50, 8), (50, 40), (8, 40), (8, 8)], 3);
  drawStroke(rgba, w, h, arcPoints(90, 28, 18, 40, 320), 3);
  drawStroke(rgba, w, h, arcPoints(135, 28, 16, 15, 345), 2.5);
  drawStroke(rgba, w, h, [(20, 120), (20, 70), (60, 70), (60, 120)], 4);
  drawStroke(rgba, w, h, [(100, 80), (120, 95)], 3);
  return rgba;
}

/// [lines] over opaque white paper (premultiplied, as the canvas reads it).
Uint8List onPaper(Uint8List lines) {
  final out = Uint8List(lines.length);
  for (var i = 0; i < lines.length; i += 4) {
    final keep = 255 - lines[i + 3];
    out[i] = keep;
    out[i + 1] = keep;
    out[i + 2] = keep;
    out[i + 3] = 255;
  }
  return out;
}

/// A small dotted tone (8 × 8).
Uint8List fixtureTone() {
  final tone = Uint8List(8 * 8 * 4);
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      if ((x + y) % 3 == 0) tone[(y * 8 + x) * 4 + 3] = 255;
    }
  }
  return tone;
}

/// 32-bit FNV-1a of [bytes], as hex.
String fnv(Uint8List bytes) {
  var hash = 0x811c9dc5;
  for (final b in bytes) {
    hash ^= b;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

/// Each fixture fill, by name, with the hash of its output.
Map<String, String> fixtureFillHashes() {
  const w = fixtureWidth, h = fixtureHeight;
  final lines = fixtureLineArt();
  final paper = onPaper(lines);
  final tone = fixtureTone();
  final hashes = <String, String>{};

  final autofill = AutofillEngine();
  const base = AutofillPart(id: 'p', name: 'p', color: 0xFF3388CC);
  final parts = <String, AutofillPart>{
    'solid': base,
    'gap0': base.copyWith(lineGapFill: 0),
    'gap100': base.copyWith(lineGapFill: 100),
    'gradient': base.copyWith(
      gradient: const AutofillGradient(
        type: AutofillGradientType.linear,
        angle: 30,
        colors: [0xFFFF0000, 0xFF0000FF],
        stops: [0, 1],
      ),
    ),
    'outline': base.copyWith(
      outlineEnabled: true,
      outlineColor: 0xFF112233,
      outlineWidth: 3,
    ),
    'tone': base.copyWith(useTone: true, toneId: 't'),
  };
  final existing = Uint8List(w * h * 4);
  for (var i = 0; i < existing.length; i += 4) {
    if ((i ~/ 4) % 7 < 4) {
      existing[i] = 200;
      existing[i + 3] = 255;
    }
  }
  for (final entry in parts.entries) {
    for (final mode in AutofillMode.values) {
      final result = autofill.execute(
        mode: mode,
        lineartData: lines,
        existingData: mode == AutofillMode.repaint ? null : existing,
        width: w,
        height: h,
        part: entry.value,
        toneTexture: entry.key == 'tone' ? tone : null,
        toneWidth: 8,
        toneHeight: 8,
      );
      hashes['autofill.${entry.key}.${mode.name}'] = fnv(result!);
    }
  }

  final bucket = BucketFillEngine();
  final selection = Uint8List(w * h);
  for (var i = 0; i < selection.length; i++) {
    if (i % w < 100) selection[i] = 1;
  }
  for (final (x, y) in [(30, 24), (90, 28), (135, 28), (40, 100), (5, 60)]) {
    for (final tolerance in [0.0, 30.0]) {
      for (final (expand, under) in [(0, false), (2, false), (2, true)]) {
        final name = 'bucket.$x.$y.${tolerance.round()}.$expand.$under';
        hashes['$name.fill'] = fnv(
          bucket.fill(
            canvasData: paper,
            width: w,
            height: h,
            startX: x,
            startY: y,
            fillColor: const ui.Color(0xFFCC4411),
            tolerance: tolerance,
            expandPx: expand,
            fillUnderLine: under,
          ),
        );
        hashes['$name.tone'] = fnv(
          bucket.fillWithTone(
            canvasData: paper,
            width: w,
            height: h,
            startX: x,
            startY: y,
            toneColor: const ui.Color(0xFF224466),
            toneTexture: tone,
            toneWidth: 8,
            toneHeight: 8,
            tolerance: tolerance,
            expandPx: expand,
            fillUnderLine: under,
          ),
        );
      }
    }
    hashes['bucket.$x.$y.selection'] = fnv(
      bucket.fill(
        canvasData: paper,
        width: w,
        height: h,
        startX: x,
        startY: y,
        fillColor: const ui.Color(0xFFCC4411),
        selectionMask: selection,
      ),
    );
  }

  final lasso = LassoFillEngine();
  const ring = [
    ui.Offset(2, 2),
    ui.Offset(158, 2),
    ui.Offset(158, 118),
    ui.Offset(2, 118),
  ];
  const corner = [
    ui.Offset(60, 5),
    ui.Offset(158, 5),
    ui.Offset(158, 60),
    ui.Offset(60, 60),
  ];
  for (final (name, points) in [('ring', ring), ('corner', corner)]) {
    for (final (colorName, color) in [
      ('red', const ui.Color(0xFFEE2211)),
      ('clear', const ui.Color(0x00000000)),
    ]) {
      hashes['lasso.$name.$colorName'] = fnv(
        lasso.fillEnclosed(
          points: points,
          color: color,
          canvasData: lines,
          width: w,
          height: h,
        ),
      );
    }
    hashes['lasso.$name.tone'] = fnv(
      lasso.fillEnclosed(
        points: points,
        color: const ui.Color(0xFF2233EE),
        canvasData: lines,
        width: w,
        height: h,
        toneTexture: tone,
        toneTextureWidth: 8,
        toneTextureHeight: 8,
        selectionMask: selection,
      ),
    );
  }
  return hashes;
}
