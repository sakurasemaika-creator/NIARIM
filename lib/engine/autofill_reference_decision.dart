import 'dart:math' as math;
import 'dart:typed_data';

import 'open_stroke_join.dart';

/// One tapped part position in analysis coordinates. Label 0 is the
/// background, labels 1..n are the parts in preset order.
class ReferenceDecisionSeed {
  const ReferenceDecisionSeed({
    required this.label,
    required this.points,
    this.radius = 2,
  });

  final int label;

  /// Flat x,y pairs in analysis pixels.
  final Float32List points;
  final double radius;
}

class ReferenceDecisionInput {
  const ReferenceDecisionInput({
    required this.width,
    required this.height,
    required this.boundary,
    required this.labelCount,
    required this.seeds,
  });

  final int width;
  final int height;

  /// Boundary strength per pixel, 0 (open) .. 255 (solid line): the
  /// alpha of the reference line art.
  final Uint8List boundary;

  /// Including the background label 0. Capped at 64 by the caller.
  final int labelCount;
  final List<ReferenceDecisionSeed> seeds;
}

class ReferenceDecisionResult {
  const ReferenceDecisionResult({required this.labels});

  /// Winning label per pixel (0 = background).
  final Uint8List labels;
}

/// The area decision behind the autofill preset's reference preview.
///
/// All reference lines combined form the boundaries, so no single part
/// outline has to close on its own. A multi-source geodesic Voronoi
/// (Dijkstra where crossing a line costs far more than walking in the
/// open) assigns every pixel to the tapped part it belongs to, so the
/// preview paints each part's enclosed area in its colour. This is
/// only the setup preview; the fill itself runs per part layer.
///
/// Everything runs on a capped analysis size with typed arrays and a
/// bucket queue, so the work and memory stay bounded on low-end phones.
abstract final class AutofillReferenceDecision {
  static const int previewMaxLongEdge = 256;
  static const int maxLabels = 64;

  /// The analysis size for an image: the image size when small,
  /// otherwise scaled down to the caps.
  static (int, int) analysisSize(
    int imageWidth,
    int imageHeight, {
    int longEdgeCap = previewMaxLongEdge,
  }) {
    final width = math.max(1, imageWidth);
    final height = math.max(1, imageHeight);
    var scale = 1.0;
    final longEdge = math.max(width, height);
    if (longEdge > longEdgeCap) scale = longEdgeCap / longEdge;
    final pixels = width * height * scale * scale;
    const pixelCap = 256 * 256;
    if (pixels > pixelCap) scale *= math.sqrt(pixelCap / pixels);
    return (
      math.max(1, (width * scale).round()),
      math.max(1, (height * scale).round()),
    );
  }

  static ReferenceDecisionResult decide(ReferenceDecisionInput input) {
    final width = input.width;
    final height = input.height;
    final pixels = width * height;
    final labelCount = input.labelCount.clamp(1, maxLabels);
    final boundary = Uint8List.fromList(input.boundary);
    _joinGaps(boundary, width, height);

    // Entering a pixel costs 1 in the open and up to about 1017 through
    // a solid line, so a label walks around a gap end rather than
    // leaking through the line, and only crosses where there is no way
    // around.
    final enterCost = Int32List(pixels);
    for (var i = 0; i < pixels; i++) {
      final strength = boundary[i];
      enterCost[i] = 1 + ((strength * strength) >> 6);
    }

    final bestLabel = Uint8List(pixels)..fillRange(0, pixels, 0xFF);
    final bestCost = Int32List(pixels)..fillRange(0, pixels, 0x3FFFFFFF);

    // Bucket queue (Dial): edge costs are integers, so queued distances
    // stay within one bucket ring of the current distance.
    const bucketCount = 2048;
    final bucketHeads = Int32List(bucketCount)..fillRange(0, bucketCount, -1);
    var entryPixel = Int32List(1 << 15);
    var entryLabel = Uint8List(1 << 15);
    var entryCost = Int32List(1 << 15);
    var entryNext = Int32List(1 << 15);
    var entryCount = 0;
    var pending = 0;

    void push(int pixel, int label, int cost) {
      if (entryCount == entryPixel.length) {
        final grown = entryPixel.length * 2;
        entryPixel = Int32List(grown)..setRange(0, entryCount, entryPixel);
        entryLabel = Uint8List(grown)..setRange(0, entryCount, entryLabel);
        entryCost = Int32List(grown)..setRange(0, entryCount, entryCost);
        entryNext = Int32List(grown)..setRange(0, entryCount, entryNext);
      }
      final entry = entryCount++;
      entryPixel[entry] = pixel;
      entryLabel[entry] = label;
      entryCost[entry] = cost;
      final bucket = cost & (bucketCount - 1);
      entryNext[entry] = bucketHeads[bucket];
      bucketHeads[bucket] = entry;
      pending++;
    }

    void offer(int pixel, int label, int cost) {
      if (cost >= bestCost[pixel]) return;
      bestLabel[pixel] = label;
      bestCost[pixel] = cost;
      push(pixel, label, cost);
    }

    // Tapped part positions are hard evidence.
    for (final seed in input.seeds) {
      if (seed.label < 0 || seed.label >= labelCount) continue;
      _forEachStrokePixel(width, height, seed.points, seed.radius, (pixel) {
        offer(pixel, seed.label, 0);
      });
    }

    // The image border is probably background, but a part may touch the
    // edge, so this is soft evidence. Only pixels reachable from the
    // border without crossing a solid line get it: the outside of a
    // closed outline is background, while an untapped area enclosed by
    // internal lines belongs to the part beside it.
    const borderCost = 28;
    final reachable = Uint8List(pixels);
    final stack = Int32List(pixels);
    var top = 0;
    void reach(int pixel) {
      if (reachable[pixel] == 0 && boundary[pixel] < 160) {
        reachable[pixel] = 1;
        stack[top++] = pixel;
      }
    }

    for (var x = 0; x < width; x++) {
      reach(x);
      reach((height - 1) * width + x);
    }
    for (var y = 0; y < height; y++) {
      reach(y * width);
      reach(y * width + width - 1);
    }
    while (top > 0) {
      final pixel = stack[--top];
      offer(pixel, 0, borderCost);
      final x = pixel % width;
      final y = pixel ~/ width;
      if (x > 0) reach(pixel - 1);
      if (x < width - 1) reach(pixel + 1);
      if (y > 0) reach(pixel - width);
      if (y < height - 1) reach(pixel + width);
    }

    var distance = 0;
    const maxDistance = 1 << 22;
    while (pending > 0 && distance <= maxDistance) {
      final bucket = distance & (bucketCount - 1);
      var entry = bucketHeads[bucket];
      if (entry < 0) {
        distance++;
        continue;
      }
      bucketHeads[bucket] = -1;
      while (entry >= 0) {
        final next = entryNext[entry];
        pending--;
        final pixel = entryPixel[entry];
        final label = entryLabel[entry];
        final cost = entryCost[entry];
        entry = next;
        if (cost != bestCost[pixel] || label != bestLabel[pixel]) continue;
        final x = pixel % width;
        final y = pixel ~/ width;
        if (x > 0) offer(pixel - 1, label, cost + enterCost[pixel - 1]);
        if (x < width - 1) {
          offer(pixel + 1, label, cost + enterCost[pixel + 1]);
        }
        if (y > 0) offer(pixel - width, label, cost + enterCost[pixel - width]);
        if (y < height - 1) {
          offer(pixel + width, label, cost + enterCost[pixel + width]);
        }
      }
    }

    final labels = Uint8List(pixels);
    for (var i = 0; i < pixels; i++) {
      final label = bestLabel[i];
      labels[i] = label == 0xFF ? 0 : label;
    }
    return ReferenceDecisionResult(labels: labels);
  }

  static void _joinGaps(Uint8List boundary, int width, int height) {
    final line = Uint8List(boundary.length);
    var linePixels = 0;
    for (var i = 0; i < boundary.length; i++) {
      if (boundary[i] >= 160) {
        line[i] = 1;
        linePixels++;
      }
    }
    if (linePixels == 0 || linePixels > boundary.length * 0.35) return;
    final joins = openStrokeJoins(line, width, height);
    if (joins == null) return;
    for (var i = 0; i < boundary.length; i++) {
      if (joins[i] != 0) boundary[i] = 255;
    }
  }

  static void _forEachStrokePixel(
    int width,
    int height,
    Float32List points,
    double radius,
    void Function(int pixel) visit,
  ) {
    if (points.length < 2) return;
    final r = radius.clamp(0.5, 32.0);
    final reach = r.ceil();
    void stamp(double cx, double cy) {
      final x0 = (cx - reach).floor().clamp(0, width - 1);
      final x1 = (cx + reach).ceil().clamp(0, width - 1);
      final y0 = (cy - reach).floor().clamp(0, height - 1);
      final y1 = (cy + reach).ceil().clamp(0, height - 1);
      for (var y = y0; y <= y1; y++) {
        for (var x = x0; x <= x1; x++) {
          final dx = x - cx;
          final dy = y - cy;
          if (dx * dx + dy * dy <= r * r) visit(y * width + x);
        }
      }
    }

    var previousX = points[0].toDouble();
    var previousY = points[1].toDouble();
    stamp(previousX, previousY);
    for (var i = 2; i + 1 < points.length; i += 2) {
      final x = points[i].toDouble();
      final y = points[i + 1].toDouble();
      final length = math.sqrt(
        (x - previousX) * (x - previousX) + (y - previousY) * (y - previousY),
      );
      final steps = math.max(1, (length / math.max(1.0, r * 0.75)).ceil());
      // A single stroke segment cannot stamp without bound.
      final cappedSteps = math.min(steps, 4096);
      for (var s = 1; s <= cappedSteps; s++) {
        final t = s / steps;
        stamp(previousX + (x - previousX) * t, previousY + (y - previousY) * t);
      }
      previousX = x;
      previousY = y;
    }
  }
}
