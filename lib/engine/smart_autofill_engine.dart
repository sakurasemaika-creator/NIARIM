import 'dart:math' as math;
import 'dart:typed_data';

import 'open_stroke_join.dart';

/// One seed stroke in analysis coordinates. Label 0 is the background,
/// labels 1..n are the parts in guide order.
class SmartAutofillSeed {
  const SmartAutofillSeed({
    required this.label,
    required this.points,
    this.radius = 2,
    this.initialCost = 0,
  });

  final int label;

  /// Flat x,y pairs in analysis pixels.
  final Float32List points;
  final double radius;
  final int initialCost;
}

/// An invisible divider stroke in analysis coordinates.
class SmartAutofillDivider {
  const SmartAutofillDivider({required this.points, this.radius = 1.5});

  final Float32List points;
  final double radius;
}

class SmartAutofillInput {
  const SmartAutofillInput({
    required this.width,
    required this.height,
    required this.boundary,
    required this.labelCount,
    required this.seeds,
    this.dividers = const [],
    this.previousLabels,
    this.previousShiftX = 0,
    this.previousShiftY = 0,
    this.priorCost = 56,
    this.joinGaps = true,
    this.expectedAreaRatios,
    this.referenceCenters,
    this.expectedParents,
  });

  final int width;
  final int height;

  /// Boundary strength per pixel, 0 (open) .. 255 (solid line). The combined
  /// alpha of the reference line-art layers.
  final Uint8List boundary;

  /// Including the background label 0. Capped at 64 by the caller.
  final int labelCount;
  final List<SmartAutofillSeed> seeds;
  final List<SmartAutofillDivider> dividers;

  /// The previous frame's decision at the same analysis size, used as a soft
  /// prior (never overriding this frame's line art or hand-placed seeds).
  final Uint8List? previousLabels;
  final int previousShiftX;
  final int previousShiftY;
  final int priorCost;

  /// Close small gaps in the combined line art before deciding.
  final bool joinGaps;

  /// Each label's expected share (0..1) of the whole object, from the
  /// reference setup; 0 or missing means unknown. Position — adjacency
  /// and relative placement — decides first: this only tips an area
  /// whose positional evidence is nearly even, and its bonus is capped
  /// so it can never override clear adjacency. A shadow that grows
  /// between scenes therefore stays on the side it sits.
  final Float32List? expectedAreaRatios;

  /// Where each label sat on the reference setup, as normalized x,y
  /// pairs indexed by label (label 0 unused; -1 means unknown). Only
  /// the order between parts is read from these — which part sits
  /// above, below, left, or right of which — never the absolute
  /// place, so the object may move or change size between scenes.
  /// Order is position evidence, like adjacency: it outweighs the
  /// size-ratio bonus, which only tips what position leaves even.
  final Float32List? referenceCenters;

  /// The label enclosing each label on the reference setup (an eye
  /// inside the face), indexed by label; -1 means not nested. An
  /// unseeded area enclosed by that label is evidence for the nested
  /// part, not for more of the enclosing part.
  final Int32List? expectedParents;
}

class SmartAutofillResult {
  const SmartAutofillResult({
    required this.width,
    required this.height,
    required this.labels,
    required this.confidence,
    required this.review,
    required this.regionIds,
    required this.regionCount,
    required this.reviewRegionCount,
    required this.labelAreas,
    required this.estimatedBytes,
    required this.settledStates,
  });

  final int width;
  final int height;

  /// Winning label per pixel (0 = background).
  final Uint8List labels;

  /// 0..255, from the cost margin over the runner-up label.
  final Uint8List confidence;

  /// 1 where the decision should be checked by the person.
  final Uint8List review;

  /// Connected region of one label per pixel (Part ID is the label; this is
  /// the per-frame Region ID).
  final Int32List regionIds;
  final int regionCount;
  final int reviewRegionCount;
  final Int32List labelAreas;

  /// Bytes held by the decision arrays, for the low-end memory budget.
  final int estimatedBytes;
  final int settledStates;

  int get reviewPixels {
    var count = 0;
    for (final value in review) {
      if (value != 0) count++;
    }
    return count;
  }
}

/// The region decision behind 「まとめて塗り分け」.
///
/// All reference line art is combined into one boundary map, so a part does
/// not need its own closed outline: the hair outline plus the fringe line
/// and the face outline plus the same fringe line already enclose hair and
/// face. Short seed strokes say which part is which; a multi-source
/// geodesic Voronoi (Dijkstra where crossing a line costs far more than
/// walking in the open) assigns every pixel to a part, keeping the
/// runner-up cost for confidence. Internal lines (hair bundles, clothing
/// folds) split a part into regions that still share the part label.
///
/// Everything runs on a capped analysis size with typed arrays and a bucket
/// queue, so the work and memory stay bounded on low-end phones: at the
/// default cap (384px long edge) the arrays total a few megabytes and each
/// pixel settles at most twice.
abstract final class SmartAutofillEngine {
  static const int maxLongEdge = 384;
  static const int maxPixels = 384 * 384;
  static const int previewMaxLongEdge = 256;
  static const int maxLabels = 64;

  /// The analysis size for a canvas: the canvas size when small, otherwise
  /// scaled down to the caps. The caller composites the reference layers
  /// directly at this size, so no full-size boundary map is ever built.
  static (int, int) analysisSize(
    int canvasWidth,
    int canvasHeight, {
    int longEdgeCap = maxLongEdge,
    int pixelCap = maxPixels,
  }) {
    final width = math.max(1, canvasWidth);
    final height = math.max(1, canvasHeight);
    var scale = 1.0;
    final longEdge = math.max(width, height);
    if (longEdge > longEdgeCap) scale = longEdgeCap / longEdge;
    final pixels = width * height * scale * scale;
    if (pixels > pixelCap) scale *= math.sqrt(pixelCap / pixels);
    return (
      math.max(1, (width * scale).round()),
      math.max(1, (height * scale).round()),
    );
  }

  static SmartAutofillResult decide(SmartAutofillInput input) {
    final width = input.width;
    final height = input.height;
    final pixels = width * height;
    final labelCount = input.labelCount.clamp(1, maxLabels);
    final boundary = Uint8List.fromList(input.boundary);
    for (final divider in input.dividers) {
      _stampStroke(
        boundary,
        width,
        height,
        divider.points,
        divider.radius,
        255,
      );
    }
    if (input.joinGaps) _joinGaps(boundary, width, height);

    // Entering a pixel costs 1 in the open and up to about 1017 through a
    // solid line, so a label walks around a gap end rather than leaking
    // through the line, and only crosses where there is no way around.
    // The crossing price must clearly beat the soft border prior below:
    // an unseeded bundle split off by an internal line belongs to the
    // part beside it, not to the background outside the outline.
    final enterCost = Int32List(pixels);
    for (var i = 0; i < pixels; i++) {
      final strength = boundary[i];
      enterCost[i] = 1 + ((strength * strength) >> 6);
    }

    final bestLabel = Uint8List(pixels)..fillRange(0, pixels, 0xFF);
    final bestCost = Int32List(pixels)..fillRange(0, pixels, 0x3FFFFFFF);
    final secondLabel = Uint8List(pixels)..fillRange(0, pixels, 0xFF);
    final secondCost = Int32List(pixels)..fillRange(0, pixels, 0x3FFFFFFF);
    final settled = Uint8List(pixels * 2);

    // Bucket queue (Dial): edge costs are integers up to ~384, so queued
    // distances stay within one bucket ring of the current distance.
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
      if (label == bestLabel[pixel]) {
        if (cost >= bestCost[pixel]) return;
        bestCost[pixel] = cost;
        push(pixel, label, cost);
        return;
      }
      if (label == secondLabel[pixel]) {
        if (cost >= secondCost[pixel]) return;
        secondCost[pixel] = cost;
        push(pixel, label, cost);
        return;
      }
      if (cost < bestCost[pixel]) {
        // The old winner becomes the runner-up when it beats the old one.
        if (bestLabel[pixel] != 0xFF && bestCost[pixel] < secondCost[pixel]) {
          secondLabel[pixel] = bestLabel[pixel];
          secondCost[pixel] = bestCost[pixel];
          push(pixel, secondLabel[pixel], secondCost[pixel]);
        }
        bestLabel[pixel] = label;
        bestCost[pixel] = cost;
        push(pixel, label, cost);
      } else if (cost < secondCost[pixel]) {
        secondLabel[pixel] = label;
        secondCost[pixel] = cost;
        push(pixel, label, cost);
      }
    }

    // Hand-placed seeds are hard evidence.
    final seedPixels = Uint8List(pixels);
    final seedLabels = Uint8List(pixels)..fillRange(0, pixels, 0xFF);
    for (final seed in input.seeds) {
      if (seed.label < 0 || seed.label >= labelCount) continue;
      _forEachStrokePixel(width, height, seed.points, seed.radius, (pixel) {
        seedPixels[pixel] = 1;
        seedLabels[pixel] =
            seedLabels[pixel] == 0xFF || seedLabels[pixel] == seed.label
            ? seed.label
            : 0xFE; // conflicting seeds: keep the geodesic decision
        offer(pixel, seed.label, seed.initialCost);
      });
    }

    // The previous frame is a soft prior: sampled, shifted, and priced so
    // this frame's line art and seeds win wherever they disagree.
    final previous = input.previousLabels;
    if (previous != null && previous.length == pixels) {
      final step = pixels > 60000 ? 3 : 2;
      for (var y = 0; y < height; y += step) {
        final py = y - input.previousShiftY;
        if (py < 0 || py >= height) continue;
        for (var x = 0; x < width; x += step) {
          final px = x - input.previousShiftX;
          if (px < 0 || px >= width) continue;
          final label = previous[py * width + px];
          if (label < labelCount) {
            offer(y * width + x, label, input.priorCost);
          }
        }
      }
    }

    // The canvas border is probably background, but a part may touch the
    // edge, so this is soft evidence too (an explicit background seed is
    // hard). Only pixels reachable from the border without crossing a
    // solid line get the prior: the outside of a closed outline is
    // background, while an unseeded area enclosed by internal lines
    // belongs to the part beside it (position/adjacency first), not to
    // the background leaking through the outline.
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

    var settledStates = 0;
    var distance = 0;
    const maxDistance = 1 << 22;
    while (pending > 0 && distance <= maxDistance) {
      final bucket = distance & (bucketCount - 1);
      var entry = bucketHeads[bucket];
      if (entry < 0) {
        distance++;
        continue;
      }
      // Extract every entry at this distance; later entries sharing the
      // bucket (a full ring ahead) stay queued. Queued distances never run
      // a full ring ahead of the current distance because edge costs are
      // far below the ring size, so this stays a single pass.
      var keptHead = -1;
      var keptTail = -1;
      final ready = <int>[];
      while (entry >= 0) {
        final next = entryNext[entry];
        if (entryCost[entry] == distance) {
          ready.add(entry);
          pending--;
        } else {
          if (keptHead < 0) {
            keptHead = entry;
          } else {
            entryNext[keptTail] = entry;
          }
          keptTail = entry;
          entryNext[entry] = -1;
        }
        entry = next;
      }
      bucketHeads[bucket] = keptHead;
      if (ready.isEmpty) {
        distance++;
        continue;
      }
      for (final readyEntry in ready) {
        final pixel = entryPixel[readyEntry];
        final label = entryLabel[readyEntry];
        final cost = entryCost[readyEntry];
        final slot = label == bestLabel[pixel] && cost == bestCost[pixel]
            ? 0
            : label == secondLabel[pixel] && cost == secondCost[pixel]
            ? 1
            : -1;
        if (slot < 0 || settled[pixel * 2 + slot] != 0) continue;
        settled[pixel * 2 + slot] = 1;
        settledStates++;
        final x = pixel % width;
        final y = pixel ~/ width;
        for (var dy = -1; dy <= 1; dy++) {
          final ny = y + dy;
          if (ny < 0 || ny >= height) continue;
          for (var dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            final nx = x + dx;
            if (nx < 0 || nx >= width) continue;
            final neighbour = ny * width + nx;
            // A diagonal step may not cut the corner between two solid
            // line pixels.
            if (dx != 0 &&
                dy != 0 &&
                boundary[y * width + nx] >= 160 &&
                boundary[ny * width + x] >= 160) {
              continue;
            }
            final step = dx == 0 || dy == 0
                ? enterCost[neighbour]
                : enterCost[neighbour] + (enterCost[neighbour] >> 1) + 1;
            offer(neighbour, label, cost + step);
          }
        }
      }
    }

    final labels = Uint8List(pixels);
    final confidence = Uint8List(pixels);
    final review = Uint8List(pixels);
    final labelAreas = Int32List(labelCount);
    final margins = Int32List(pixels);
    for (var i = 0; i < pixels; i++) {
      final label = bestLabel[i] == 0xFF ? 0 : bestLabel[i];
      labels[i] = label;
      labelAreas[label]++;
      final margin = secondLabel[i] == 0xFF
          ? 1 << 20
          : math.max(0, secondCost[i] - bestCost[i]);
      margins[i] = margin > 100000 ? 100000 : margin;
      confidence[i] = (margin * 255) ~/ (margin + 48);
      // Pixels under the line itself are not worth flagging; the fill there
      // is covered by the line art.
      if (confidence[i] < 72 && boundary[i] < 160) review[i] = 1;
    }

    // Enclosed areas nobody seeded inherit from the part beside them.
    // Internal lines (hair bundles, folds) split a part into enclosed
    // areas; crossing two of them must not hand the far area to the
    // background outside the outline. Adjacency — the longest shared
    // boundary with a known area — decides first; the expected size
    // ratio only adds a capped bonus where adjacency is nearly even, so
    // a shadow that changes size stays on the side it sits. Areas with
    // conflicting seeds keep the geodesic decision above.
    {
      final comp = Int32List(pixels)..fillRange(0, pixels, -1);
      final compLabel = <int>[];
      final compBorder = <bool>[];
      final compHasPrior = <bool>[];
      final compArea = <int>[];
      final compSumX = <int>[];
      final compSumY = <int>[];
      final compMinX = <int>[];
      final compMinY = <int>[];
      final compMaxX = <int>[];
      final compMaxY = <int>[];
      final compStack = Int32List(pixels);
      for (var start = 0; start < pixels; start++) {
        if (boundary[start] >= 160 || comp[start] >= 0) continue;
        final id = compLabel.length;
        var area = 0;
        var sumX = 0;
        var sumY = 0;
        var minX = width;
        var minY = height;
        var maxX = -1;
        var maxY = -1;
        var label = -1;
        var border = false;
        var hasPrior = false;
        var top = 0;
        compStack[top++] = start;
        comp[start] = id;
        while (top > 0) {
          final pixel = compStack[--top];
          area++;
          if (reachable[pixel] != 0) border = true;
          if (previous != null &&
              previous.length == pixels &&
              previous[pixel] != 0) {
            hasPrior = true;
          }
          final seedLabel = seedLabels[pixel];
          if (seedLabel != 0xFF) {
            label = label < 0 || label == seedLabel ? seedLabel : 0xFE;
          }
          final x = pixel % width;
          final y = pixel ~/ width;
          sumX += x;
          sumY += y;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
          void visit(int neighbour) {
            if (boundary[neighbour] < 160 && comp[neighbour] < 0) {
              comp[neighbour] = id;
              compStack[top++] = neighbour;
            }
          }

          if (x > 0) visit(pixel - 1);
          if (x < width - 1) visit(pixel + 1);
          if (y > 0) visit(pixel - width);
          if (y < height - 1) visit(pixel + width);
        }
        compLabel.add(border && label < 0 ? 0 : label);
        compBorder.add(border);
        compHasPrior.add(hasPrior);
        compArea.add(area);
        compSumX.add(sumX);
        compSumY.add(sumY);
        compMinX.add(minX);
        compMinY.add(minY);
        compMaxX.add(maxX);
        compMaxY.add(maxY);
      }
      // Shared boundary length between areas separated by line pixels.
      final shared = <int, int>{};
      for (var pixel = 0; pixel < pixels; pixel++) {
        if (boundary[pixel] < 160) continue;
        final x = pixel % width;
        final y = pixel ~/ width;
        final around = <int>{
          if (x > 0 && comp[pixel - 1] >= 0) comp[pixel - 1],
          if (x < width - 1 && comp[pixel + 1] >= 0) comp[pixel + 1],
          if (y > 0 && comp[pixel - width] >= 0) comp[pixel - width],
          if (y < height - 1 && comp[pixel + width] >= 0) comp[pixel + width],
        }.toList();
        for (var i = 0; i < around.length; i++) {
          for (var j = i + 1; j < around.length; j++) {
            final a = math.min(around[i], around[j]);
            final b = math.max(around[i], around[j]);
            final key = a * (compLabel.length + 1) + b;
            shared[key] = (shared[key] ?? 0) + 1;
          }
        }
      }
      final neighbours = <int, List<(int, int)>>{};
      shared.forEach((key, length) {
        final a = key ~/ (compLabel.length + 1);
        final b = key % (compLabel.length + 1);
        neighbours.putIfAbsent(a, () => []).add((b, length));
        neighbours.putIfAbsent(b, () => []).add((a, length));
      });
      // Size ratio as a capped bonus on positional evidence. The bonus
      // is at most +15%, so a candidate whose adjacency (or geodesic
      // share) is more than 15% stronger always wins: position first,
      // ratio only where position alone is nearly even.
      final ratios = input.expectedAreaRatios;
      var objectArea = 0;
      final knownArea = Int32List(labelCount);
      for (var id = 0; id < compLabel.length; id++) {
        if (compBorder[id]) continue;
        objectArea += compArea[id];
        final label = compLabel[id];
        if (label > 0 && label < labelCount) knownArea[label] += compArea[id];
      }
      double ratioFactor(int id, int label) {
        if (ratios == null || label <= 0 || label >= ratios.length) return 1;
        final expected = ratios[label];
        if (expected <= 0 || objectArea <= 0) return 1;
        final projected = (knownArea[label] + compArea[id]) / objectArea;
        final closeness =
            1 -
            math.min(
              1.0,
              (projected - expected).abs() / math.max(expected, 0.05),
            );
        return 1 + 0.15 * closeness;
      }

      // Where the seeded parts sit in this frame: the anchors the
      // reference order is checked against. Only seeded areas count,
      // so an inherited area cannot move an anchor and drift the order.
      final anchorArea = Int32List(labelCount);
      final anchorSumX = Float64List(labelCount);
      final anchorSumY = Float64List(labelCount);
      final anchorMinX = Int32List(labelCount)..fillRange(0, labelCount, width);
      final anchorMinY = Int32List(labelCount)
        ..fillRange(0, labelCount, height);
      final anchorMaxX = Int32List(labelCount)..fillRange(0, labelCount, -1);
      final anchorMaxY = Int32List(labelCount)..fillRange(0, labelCount, -1);
      for (var id = 0; id < compLabel.length; id++) {
        final label = compLabel[id];
        if (label <= 0 || label >= labelCount) continue;
        anchorArea[label] += compArea[id];
        anchorSumX[label] += compSumX[id];
        anchorSumY[label] += compSumY[id];
        if (compMinX[id] < anchorMinX[label]) {
          anchorMinX[label] = compMinX[id];
        }
        if (compMinY[id] < anchorMinY[label]) {
          anchorMinY[label] = compMinY[id];
        }
        if (compMaxX[id] > anchorMaxX[label]) {
          anchorMaxX[label] = compMaxX[id];
        }
        if (compMaxY[id] > anchorMaxY[label]) {
          anchorMaxY[label] = compMaxY[id];
        }
      }

      // Order evidence for giving area [id] to [label]: how well the
      // area sits where the reference setup puts that part relative
      // to the seeded parts — below the face and above the clothes,
      // say, or left of the nose. -1 (every relation reversed) to 1
      // (every relation kept); 0 when the reference says nothing.
      // Only relations the reference separates clearly are read, so
      // parts side by side at the same height do not vote on height.
      final centers = input.referenceCenters;
      double orderScore(int id, int label) {
        if (centers == null || label * 2 + 1 >= centers.length) return 0;
        final refX = centers[label * 2];
        final refY = centers[label * 2 + 1];
        if (refX < 0 || refY < 0) return 0;
        final cx = compSumX[id] / compArea[id] / width;
        final cy = compSumY[id] / compArea[id] / height;
        var votes = 0.0;
        var count = 0;
        for (var other = 1; other < labelCount; other++) {
          if (other == label || anchorArea[other] == 0) continue;
          if (other * 2 + 1 >= centers.length) continue;
          final otherRefX = centers[other * 2];
          final otherRefY = centers[other * 2 + 1];
          if (otherRefX < 0 || otherRefY < 0) continue;
          final anchorX = anchorSumX[other] / anchorArea[other] / width;
          final anchorY = anchorSumY[other] / anchorArea[other] / height;
          final refDy = refY - otherRefY;
          if (refDy.abs() > 0.06) {
            final dy = cy - anchorY;
            votes += (dy * refDy.sign / math.max(refDy.abs(), 0.08)).clamp(
              -1.0,
              1.0,
            );
            count++;
          }
          final refDx = refX - otherRefX;
          if (refDx.abs() > 0.06) {
            final dx = cx - anchorX;
            votes += (dx * refDx.sign / math.max(refDx.abs(), 0.08)).clamp(
              -1.0,
              1.0,
            );
            count++;
          }
        }
        return count == 0 ? 0 : votes / count;
      }

      // Order is position evidence, so it moves a score more than the
      // capped size-ratio bonus (at most +15%) can: a candidate whose
      // place in the order is wrong cannot be rescued by its size,
      // and clear adjacency (over ~35% stronger) still wins.
      double orderFactor(int id, int label) => 1 + 0.35 * orderScore(id, label);

      // Nesting evidence: the shared boundary length with the part
      // that encloses [label] on the reference setup, when this area
      // really is enclosed by it here — most of the area's boundary
      // touches that part and the area sits inside its extent. An
      // eye-shaped area inside the face is then the eye, not more
      // face; a fragment merely beside the face is not enclosed and
      // gets nothing.
      final parents = input.expectedParents;
      int enclosingLength(int id, int label) {
        if (parents == null || label >= parents.length) return 0;
        final parent = parents[label];
        if (parent <= 0 || parent >= labelCount || parent == label) {
          return 0;
        }
        if (anchorArea[parent] == 0) return 0;
        if (compMinX[id] < anchorMinX[parent] - 2 ||
            compMinY[id] < anchorMinY[parent] - 2 ||
            compMaxX[id] > anchorMaxX[parent] + 2 ||
            compMaxY[id] > anchorMaxY[parent] + 2) {
          return 0;
        }
        var parentLength = 0;
        var totalLength = 0;
        for (final (other, length) in neighbours[id] ?? const <(int, int)>[]) {
          totalLength += length;
          if (compLabel[other] == parent) parentLength += length;
        }
        if (parentLength == 0 || totalLength == 0) return 0;
        return parentLength * 100 >= totalLength * 65 ? parentLength : 0;
      }

      // What the geodesic decision already made of each area. An area it
      // gave to a part keeps that part: adjacency length alone would hand
      // the far hair bundle to the skin below the longer fringe line.
      // Inheritance only rescues areas the geodesic gave to background.
      final geodesicCounts = <int, int>{};
      for (var pixel = 0; pixel < pixels; pixel++) {
        final id = comp[pixel];
        if (id < 0) continue;
        final key = id * 64 + labels[pixel];
        geodesicCounts[key] = (geodesicCounts[key] ?? 0) + 1;
      }
      for (var id = 0; id < compLabel.length; id++) {
        if (compLabel[id] >= 0 || compHasPrior[id]) continue;
        var bestLabel = 0;
        var bestScore = (geodesicCounts[id * 64] ?? 0).toDouble();
        for (var label = 1; label < labelCount; label++) {
          final count = geodesicCounts[id * 64 + label] ?? 0;
          // An area enclosed by the part that encloses this label on
          // the reference setup is that nested part, even when the
          // geodesic walk handed it to the enclosing part; the order
          // check keeps a fragment in the wrong place (a cheek ring
          // below where the eye sits) with the enclosing part.
          final nested = enclosingLength(id, label) > 0
              ? compArea[id] * 1.1
              : 0.0;
          final score =
              (count + nested) *
              orderFactor(id, label) *
              ratioFactor(id, label);
          if (score > bestScore) {
            bestScore = score;
            bestLabel = label;
          }
        }
        if (bestLabel != 0) {
          compLabel[id] = bestLabel;
          if (!compBorder[id]) knownArea[bestLabel] += compArea[id];
        }
      }
      var progressed = true;
      while (progressed) {
        progressed = false;
        for (var id = 0; id < compLabel.length; id++) {
          // An area the previous frame already explains keeps that
          // decision (it may hold several parts merged into one outline).
          if (compLabel[id] >= 0 || compHasPrior[id]) continue;
          var bestLabel = -1;
          var bestScore = 0.0;
          var backgroundLength = 0;
          // Longest shared stretch per neighbouring label: the same
          // part beside the area along several stretches counts once.
          final beside = <int, int>{};
          for (final (other, length)
              in neighbours[id] ?? const <(int, int)>[]) {
            final otherLabel = compLabel[other];
            if (otherLabel < 0 || otherLabel == 0xFE) continue;
            if (otherLabel == 0) {
              // Every enclosed part area touches the background along
              // its outline; that alone must not claim it. Background
              // only wins when no part sits beside the area.
              if (length > backgroundLength) backgroundLength = length;
            } else if (length > (beside[otherLabel] ?? 0)) {
              beside[otherLabel] = length;
            }
          }
          for (var label = 1; label < labelCount; label++) {
            // Adjacency first, then the order the parts sit in, then
            // nesting (enclosed by its reference parent counts a
            // little more than the same stretch beside that parent,
            // so the eye inside the face is not more face), and the
            // size ratio only as the capped bonus on top.
            final enclosed = enclosingLength(id, label) * 1.1;
            final evidence = math.max(
              (beside[label] ?? 0).toDouble(),
              enclosed,
            );
            if (evidence <= 0) continue;
            final score =
                evidence * orderFactor(id, label) * ratioFactor(id, label);
            if (score > bestScore) {
              bestScore = score;
              bestLabel = label;
            }
          }
          if (bestLabel < 0 && backgroundLength > 0) bestLabel = 0;
          if (bestLabel >= 0) {
            compLabel[id] = bestLabel;
            if (bestLabel > 0 && !compBorder[id]) {
              knownArea[bestLabel] += compArea[id];
            }
            progressed = true;
          }
        }
      }
      for (var pixel = 0; pixel < pixels; pixel++) {
        final id = comp[pixel];
        if (id < 0) continue;
        final label = compLabel[id];
        if (label < 0 || label == 0xFE || label >= labelCount) continue;
        if (labels[pixel] != label) {
          labels[pixel] = label;
          // Adjacency to a seeded part is evidence enough not to flag
          // the whole area for review.
          if (label != 0) seedPixels[pixel] = 1;
        }
      }
      // Label areas follow the inherited decision.
      labelAreas.fillRange(0, labelCount, 0);
      for (var pixel = 0; pixel < pixels; pixel++) {
        labelAreas[labels[pixel]]++;
      }
    }

    final regions = _regions(
      width,
      height,
      labels,
      margins,
      seedPixels,
      boundary,
      previous,
      input.previousShiftX,
      input.previousShiftY,
    );
    var reviewRegions = 0;
    for (var i = 0; i < pixels; i++) {
      if (regions.reviewRegion[regions.ids[i]] != 0 && boundary[i] < 160) {
        review[i] = 1;
      }
    }
    for (var r = 0; r < regions.count; r++) {
      if (regions.reviewRegion[r] != 0) reviewRegions++;
    }

    final estimatedBytes =
        boundary.length +
        enterCost.lengthInBytes +
        bestLabel.length +
        bestCost.lengthInBytes +
        secondLabel.length +
        secondCost.lengthInBytes +
        settled.length +
        seedPixels.length +
        entryPixel.lengthInBytes +
        entryLabel.length +
        entryCost.lengthInBytes +
        entryNext.lengthInBytes +
        labels.length +
        confidence.length +
        review.length +
        margins.lengthInBytes +
        regions.ids.lengthInBytes;

    return SmartAutofillResult(
      width: width,
      height: height,
      labels: labels,
      confidence: confidence,
      review: review,
      regionIds: regions.ids,
      regionCount: regions.count,
      reviewRegionCount: reviewRegions,
      labelAreas: labelAreas,
      estimatedBytes: estimatedBytes,
      settledStates: settledStates,
    );
  }

  /// Which label encloses which in a decided picture, for the
  /// reference setup: label L is nested in label P when almost all of
  /// L's border touches P, P is the larger area, and L sits inside
  /// P's extent (an eye inside the face, a pupil inside the eye).
  /// Parts merely beside each other — hair over face, a neck shadow
  /// between face and clothes — touch several labels and get no
  /// parent. Returns a parent label per label, -1 for none.
  static Int32List measureParents(
    Uint8List labels,
    int width,
    int height,
    int labelCount,
  ) {
    final parents = Int32List(labelCount)..fillRange(0, labelCount, -1);
    final area = Int32List(labelCount);
    final minX = Int32List(labelCount)..fillRange(0, labelCount, width);
    final minY = Int32List(labelCount)..fillRange(0, labelCount, height);
    final maxX = Int32List(labelCount)..fillRange(0, labelCount, -1);
    final maxY = Int32List(labelCount)..fillRange(0, labelCount, -1);
    // Border contacts between different labels, keyed by the pair.
    final contacts = <int, int>{};
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final label = labels[y * width + x];
        if (label >= labelCount) continue;
        area[label]++;
        if (x < minX[label]) minX[label] = x;
        if (x > maxX[label]) maxX[label] = x;
        if (y < minY[label]) minY[label] = y;
        if (y > maxY[label]) maxY[label] = y;
        void contact(int other) {
          if (other == label || other >= labelCount) return;
          final a = math.min(label, other);
          final b = math.max(label, other);
          final key = a * labelCount + b;
          contacts[key] = (contacts[key] ?? 0) + 1;
        }

        if (x < width - 1) contact(labels[y * width + x + 1]);
        if (y < height - 1) contact(labels[(y + 1) * width + x]);
      }
    }
    for (var label = 1; label < labelCount; label++) {
      if (area[label] == 0) continue;
      var total = 0;
      var bestParent = -1;
      var bestContact = 0;
      contacts.forEach((key, count) {
        final a = key ~/ labelCount;
        final b = key % labelCount;
        if (a != label && b != label) return;
        total += count;
        final other = a == label ? b : a;
        if (other > 0 && count > bestContact) {
          bestContact = count;
          bestParent = other;
        }
      });
      if (bestParent < 0 || total == 0) continue;
      if (bestContact * 100 < total * 70) continue;
      if (area[bestParent] <= area[label]) continue;
      if (minX[label] < minX[bestParent] - 1 ||
          minY[label] < minY[bestParent] - 1 ||
          maxX[label] > maxX[bestParent] + 1 ||
          maxY[label] > maxY[bestParent] + 1) {
        continue;
      }
      parents[label] = bestParent;
    }
    return parents;
  }

  /// Close small gaps in the combined line art. Skipped when the boundary
  /// covers much of the canvas (a filled picture, not line art), where
  /// thinning would be heavy and the joins meaningless.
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

  static void _stampStroke(
    Uint8List target,
    int width,
    int height,
    Float32List points,
    double radius,
    int value,
  ) {
    _forEachStrokePixel(width, height, points, radius, (pixel) {
      if (value > target[pixel]) target[pixel] = value;
    });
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

  static ({Int32List ids, int count, Uint8List reviewRegion}) _regions(
    int width,
    int height,
    Uint8List labels,
    Int32List margins,
    Uint8List seedPixels,
    Uint8List boundary,
    Uint8List? previous,
    int shiftX,
    int shiftY,
  ) {
    final pixels = width * height;
    final ids = Int32List(pixels)..fillRange(0, pixels, -1);
    final area = Int32List(pixels);
    final marginSum = Int32List(pixels);
    final flags = Uint8List(pixels); // 1 seed, 2 prior, 4 border, 8 open
    final regionLabel = Uint8List(pixels);
    final stack = Int32List(pixels);
    var count = 0;
    for (var start = 0; start < pixels; start++) {
      if (ids[start] >= 0) continue;
      final label = labels[start];
      regionLabel[count] = label;
      var top = 0;
      stack[top++] = start;
      ids[start] = count;
      while (top > 0) {
        final pixel = stack[--top];
        area[count]++;
        marginSum[count] += margins[pixel];
        if (seedPixels[pixel] != 0) flags[count] |= 1;
        if (boundary[pixel] < 160) flags[count] |= 8;
        final x = pixel % width;
        final y = pixel ~/ width;
        if (x == 0 || y == 0 || x == width - 1 || y == height - 1) {
          flags[count] |= 4;
        }
        if (previous != null && previous.length == pixels) {
          final px = x - shiftX;
          final py = y - shiftY;
          if (px >= 0 &&
              px < width &&
              py >= 0 &&
              py < height &&
              previous[py * width + px] == label) {
            flags[count] |= 2;
          }
        }
        if (x > 0 &&
            ids[pixel - 1] < 0 &&
            labels[pixel - 1] == label &&
            (boundary[pixel - 1] >= 160) == (boundary[pixel] >= 160)) {
          ids[pixel - 1] = count;
          stack[top++] = pixel - 1;
        }
        if (x < width - 1 &&
            ids[pixel + 1] < 0 &&
            labels[pixel + 1] == label &&
            (boundary[pixel + 1] >= 160) == (boundary[pixel] >= 160)) {
          ids[pixel + 1] = count;
          stack[top++] = pixel + 1;
        }
        if (y > 0 &&
            ids[pixel - width] < 0 &&
            labels[pixel - width] == label &&
            (boundary[pixel - width] >= 160) == (boundary[pixel] >= 160)) {
          ids[pixel - width] = count;
          stack[top++] = pixel - width;
        }
        if (y < height - 1 &&
            ids[pixel + width] < 0 &&
            labels[pixel + width] == label &&
            (boundary[pixel + width] >= 160) == (boundary[pixel] >= 160)) {
          ids[pixel + width] = count;
          stack[top++] = pixel + width;
        }
      }
      count++;
    }
    final reviewRegion = Uint8List(count);
    final notableArea = math.max(24, pixels ~/ 2000);
    for (var region = 0; region < count; region++) {
      if (area[region] < notableArea || flags[region] & 8 == 0) continue;
      final averageMargin = marginSum[region] / area[region];
      final hasEvidence = flags[region] & 3 != 0;
      // A sizeable region nobody seeded and the previous frame does not
      // explain, or one won by a narrow margin everywhere, is worth a look.
      // The background touching the border is expected, not a problem.
      final expectedBackground =
          regionLabel[region] == 0 && flags[region] & 4 != 0;
      if (!expectedBackground && (averageMargin < 10 || !hasEvidence)) {
        reviewRegion[region] = 1;
      }
    }
    return (ids: ids, count: count, reviewRegion: reviewRegion);
  }

  /// A coarse translation between two boundary maps, from their line
  /// centroids, clamped so a pose change cannot throw the prior far away.
  static (int, int) estimateShift(
    Uint8List previousBoundary,
    Uint8List currentBoundary,
    int width,
    int height,
  ) {
    (double, double)? centroid(Uint8List boundary) {
      var sumX = 0.0;
      var sumY = 0.0;
      var weight = 0.0;
      for (var y = 0; y < height; y += 2) {
        for (var x = 0; x < width; x += 2) {
          final strength = boundary[y * width + x];
          if (strength < 160) continue;
          sumX += x;
          sumY += y;
          weight += 1;
        }
      }
      if (weight < 8) return null;
      return (sumX / weight, sumY / weight);
    }

    final before = centroid(previousBoundary);
    final now = centroid(currentBoundary);
    if (before == null || now == null) return (0, 0);
    final maxShift = math.max(4, math.min(width, height) ~/ 6);
    return (
      (now.$1 - before.$1).round().clamp(-maxShift, maxShift),
      (now.$2 - before.$2).round().clamp(-maxShift, maxShift),
    );
  }
}
