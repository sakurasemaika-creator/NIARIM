import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'bucket_fill_engine.dart' show BucketLayerPixels;
import 'open_stroke_join.dart';

/// What the lasso's 「線に吸着」 works on, sent to a background isolate.
typedef LassoRegionSnapArgs = ({
  List<Offset> lasso,
  Uint8List rgba,
  int width,
  int height,
  int gapTolerancePx,
  List<BucketLayerPixels>? layers,
  LassoSnapJoins? joins,
});

/// [LassoRegionSnap.select] for `compute`.
Uint8List? lassoRegionSnapInIsolate(LassoRegionSnapArgs args) =>
    LassoRegionSnap.select(
      lasso: args.lasso,
      rgba: args.rgba,
      width: args.width,
      height: args.height,
      gapTolerancePx: args.gapTolerancePx,
      layers: args.layers,
      joins: args.joins,
    );

/// The breaks in a picture's strokes joined ([LassoRegionSnap.joinsFor]):
/// the joins (null when nothing is joined) and the stroke ends left loose.
/// They depend on the picture only, so they are found while the lasso is
/// drawn.
typedef LassoSnapJoins = ({Uint8List? joins, List<LassoLooseEnd> loose});

/// A stroke end left without a join: the end of its centre line (a canvas
/// pixel), the stroke's width there, and how far (from that pixel) the
/// nearest other line of its own layer is ([double.infinity] when none is
/// within [LassoRegionSnap.maxGapTolerancePx] of the stroke's tip).
typedef LassoLooseEnd = ({int pixel, double width, double gap});

/// [LassoRegionSnap.joinsFor] for `compute`.
LassoSnapJoins lassoSnapJoinsInIsolate(
  ({Uint8List rgba, int width, int height, List<BucketLayerPixels>? layers})
  args,
) => LassoRegionSnap.joinsFor(
  rgba: args.rgba,
  width: args.width,
  height: args.height,
  layers: args.layers,
);

/// The lasso's 「線に吸着」: what the lasso encloses is selected the way a
/// bucket fill sees the picture, hugging the drawing exactly.
///
/// The picture is split into areas a bucket would fill: paper (transparent,
/// or near-white on a flattened reference) cut up by the lines, and fills of
/// one colour wider than a line. The areas lying mostly inside the lasso are
/// selected, with the lines that bound them out to their outer edge, so the
/// selection's edge follows the drawing's outline however the finger
/// wandered. Lines inside a selected area go with it; a line running on out
/// of the outline (a hair strand, the side of a neighbouring shape) is cut
/// at the outline, and a line that only crosses the lasso is left out.
///
/// Breaks in the outline are closed the way 「途切れた線をつないで塗る」 joins
/// them ([openStrokeJoins]): a stroke is carried on past its loose end at its
/// own angle and curve to the line it stops short of, or round to its other
/// end, and the join is taken as a line (the selection runs out to its far
/// edge, so it does not dent where the outline breaks). The lines themselves
/// are not widened, so a narrow space between two lines stays its own area.
/// A gap the joins leave open is closed only round a loose end, up to the
/// gap tolerance.
class LassoRegionSnap {
  LassoRegionSnap._();

  /// The largest break in a line that is closed, in canvas pixels.
  static const int maxGapTolerancePx = 12;

  /// A paint region no thicker than twice this (in pixels) is a line.
  static const int _lineHalfWidth = 4;

  /// One byte per pixel, 1 where selected; null when the picture gives
  /// nothing to snap to (no drawing inside the lasso, or none it encloses),
  /// and the lasso is then taken as drawn.
  ///
  /// [layers]: when [rgba] is every visible layer drawn together, each of
  /// those layers on its own, so the strokes of one layer are joined only to
  /// that layer's lines (as the bucket's joins are). Null: [rgba] is one
  /// layer. A [gapTolerancePx] of 0 closes no break at all. [joins]: the
  /// breaks already joined by [joinsFor] for this picture (found while the
  /// lasso was drawn); null to join them here.
  static Uint8List? select({
    required List<Offset> lasso,
    required Uint8List rgba,
    required int width,
    required int height,
    int gapTolerancePx = 6,
    List<BucketLayerPixels>? layers,
    LassoSnapJoins? joins,
  }) {
    final n = width * height;
    if (lasso.length < 3 || n == 0 || rgba.length < n * 4) return null;
    final inside = polygonMask(lasso, width, height);

    // Paint regions: neighbouring painted pixels of nearly the same colour,
    // as a bucket's tolerance groups them.
    final paper = Uint8List(n);
    var paintInside = 0;
    for (var p = 0; p < n; p++) {
      if (_isPaper(rgba, p)) {
        paper[p] = 1;
      } else if (inside[p] != 0) {
        paintInside++;
      }
    }
    if (paintInside == 0) return null;
    final region = Int32List(n)..fillRange(0, n, -1);
    final queue = Int32List(n);
    final regionSeeds = <int>[];
    for (var seed = 0; seed < n; seed++) {
      if (paper[seed] != 0 || region[seed] != -1) continue;
      final id = regionSeeds.length;
      regionSeeds.add(seed);
      var head = 0, tail = 0;
      region[seed] = id;
      queue[tail++] = seed;
      while (head < tail) {
        final p = queue[head++];
        final x = p % width;
        void visit(int q) {
          if (paper[q] == 0 && region[q] == -1 && _similar(rgba, seed, q)) {
            region[q] = id;
            queue[tail++] = q;
          }
        }

        if (x > 0) visit(p - 1);
        if (x < width - 1) visit(p + 1);
        if (p >= width) visit(p - width);
        if (p < n - width) visit(p + width);
      }
    }
    // How far each painted pixel is from the edge of its own region: a
    // region whose middle is no further than a line's half width is a line.
    final depth = _chamfer(width, height, (p) => paper[p] == 0, region);
    final thickest = Int32List(regionSeeds.length);
    for (var p = 0; p < n; p++) {
      final id = region[p];
      if (id >= 0 && depth[p] > thickest[id]) thickest[id] = depth[p];
    }
    final line = Uint8List(n);
    for (var p = 0; p < n; p++) {
      final id = region[p];
      if (id >= 0 && thickest[id] <= _lineHalfWidth * 3) line[p] = 1;
    }

    // Breaks in the lines: joined along the strokes (the joins count as
    // lines from here on), and what is left open round a loose end closed up
    // to the tolerance while the areas are found.
    final tolerance = gapTolerancePx.clamp(0, maxGapTolerancePx);
    var edge = line;
    var wall = line;
    if (tolerance > 0) {
      final found =
          joins ??
          joinsFor(rgba: rgba, width: width, height: height, layers: layers);
      final joined = found.joins;
      if (joined != null) {
        edge = Uint8List.fromList(line);
        for (var p = 0; p < n; p++) {
          if (joined[p] != 0) edge[p] = 1;
        }
      }
      // Only an end with a line of its own layer near enough: the gap to
      // another layer's line is not closed (as the joins are not made).
      final closing = [
        for (final end in found.loose)
          if (end.gap <= tolerance + end.width / 2 + .5) end,
      ];
      wall = closing.isEmpty
          ? edge
          : _closeRoundEnds(edge, width, height, closing, tolerance);
    }

    // The areas: paper between the lines, and the wider fills.
    final label = Int32List(n)..fillRange(0, n, -1);
    final totals = <int>[];
    final insides = <int>[];
    final opens = <bool>[];
    for (var seed = 0; seed < n; seed++) {
      if (wall[seed] != 0 || label[seed] != -1) continue;
      final id = totals.length;
      final kind = region[seed];
      var total = 0, within = 0, head = 0, tail = 0;
      var open = false;
      label[seed] = id;
      queue[tail++] = seed;
      while (head < tail) {
        final p = queue[head++];
        total++;
        if (inside[p] != 0) within++;
        final x = p % width;
        if (x == 0 || x == width - 1 || p < width || p >= n - width) {
          open = true;
        }
        void visit(int q) {
          if (wall[q] == 0 && label[q] == -1 && region[q] == kind) {
            label[q] = id;
            queue[tail++] = q;
          }
        }

        if (x > 0) visit(p - 1);
        if (x < width - 1) visit(p + 1);
        if (p >= width) visit(p - width);
        if (p < n - width) visit(p + width);
      }
      totals.add(total);
      insides.add(within);
      opens.add(open);
    }
    // Areas mostly inside the lasso; the paper round the drawing, running
    // on to the canvas's edge, only when the lasso takes nearly all of it.
    final chosen = [
      for (var l = 0; l < totals.length; l++)
        opens[l]
            ? insides[l] * 10 >= totals[l] * 9
            : insides[l] * 2 >= totals[l],
    ];
    if (!chosen.contains(true)) return null;

    // The band that closed the gaps round loose ends goes to the nearest
    // area.
    var head = 0, tail = 0;
    for (var p = 0; p < n; p++) {
      if (label[p] != -1) queue[tail++] = p;
    }
    while (head < tail) {
      final p = queue[head++];
      final id = label[p];
      final x = p % width;
      void spread(int q) {
        if (label[q] == -1 && edge[q] == 0) {
          label[q] = id;
          queue[tail++] = q;
        }
      }

      if (x > 0) spread(p - 1);
      if (x < width - 1) spread(p + 1);
      if (p >= width) spread(p - width);
      if (p < n - width) spread(p + width);
    }

    final mask = Uint8List(n);
    var selected = 0;
    for (var p = 0; p < n; p++) {
      final id = label[p];
      if (id >= 0 && chosen[id]) {
        mask[p] = 1;
        selected++;
      }
    }

    // The lines (and joins) bounding the selected areas, out to their far
    // edge: from the selected areas into the lines, as far as the line is
    // thick where it is crossed (twice the deepest point passed, and a pixel
    // to spare), so a line running on out of the outline is cut where it
    // leaves it.
    final lineDepth = _chamfer(width, height, (p) => edge[p] != 0, null);
    final steps = Int32List(n)..fillRange(0, n, -1);
    final deepest = Int32List(n);
    head = 0;
    tail = 0;
    for (var p = 0; p < n; p++) {
      if (mask[p] != 0) {
        steps[p] = 0;
        queue[tail++] = p;
      }
    }
    while (head < tail) {
      final p = queue[head++];
      final x = p % width;
      void cross(int q) {
        if (edge[q] == 0 || mask[q] != 0) return;
        final s = steps[p] + 1;
        final d = math.max(deepest[p], lineDepth[q]);
        if (steps[q] == -1) {
          // Depths are in thirds of a pixel (chamfer 3-4).
          if (s * 3 > 2 * d + 3) return;
          steps[q] = s;
          deepest[q] = d;
          mask[q] = 1;
          selected++;
          queue[tail++] = q;
        } else if (steps[q] == s && d > deepest[q]) {
          deepest[q] = d;
        }
      }

      // Diagonal steps too, so the outer corners of an outline are as near
      // as its sides.
      for (var dy = -1; dy <= 1; dy++) {
        final row = p ~/ width + dy;
        if (row < 0 || row >= height) continue;
        for (var dx = -1; dx <= 1; dx++) {
          if ((dx == 0 && dy == 0) || x + dx < 0 || x + dx >= width) continue;
          cross(row * width + x + dx);
        }
      }
    }

    return selected == 0 ? null : mask;
  }

  /// 1 where the pixel's centre is inside [polygon] (even-odd rule).
  static Uint8List polygonMask(List<Offset> polygon, int width, int height) {
    final mask = Uint8List(width * height);
    final count = polygon.length;
    if (count < 3) return mask;
    final crossings = <double>[];
    for (var y = 0; y < height; y++) {
      final cy = y + .5;
      crossings.clear();
      for (var k = 0; k < count; k++) {
        final a = polygon[k];
        final b = polygon[(k + 1) % count];
        if ((a.dy <= cy && b.dy > cy) || (b.dy <= cy && a.dy > cy)) {
          crossings.add(a.dx + (cy - a.dy) / (b.dy - a.dy) * (b.dx - a.dx));
        }
      }
      crossings.sort();
      final row = y * width;
      for (var k = 0; k + 1 < crossings.length; k += 2) {
        // Pixel x is inside when its centre x + .5 lies in [from, to).
        final from = (crossings[k] - .5).ceil().clamp(0, width);
        final to = (crossings[k + 1] - .5).ceil().clamp(0, width);
        for (var x = from; x < to; x++) {
          mask[row + x] = 1;
        }
      }
    }
    return mask;
  }

  /// Paper: see-through, or near-white on a flattened, opaque reference.
  static bool _isPaper(Uint8List rgba, int p) {
    final i = p * 4;
    final a = rgba[i + 3];
    if (a < 24) return true;
    if (a < 245) return false;
    final luma = rgba[i] * .2126 + rgba[i + 1] * .7152 + rgba[i + 2] * .0722;
    return luma >= 235;
  }

  /// Within a bucket's tolerance of each other (straight colour and
  /// opacity).
  static bool _similar(Uint8List rgba, int p, int q) {
    final i = p * 4, j = q * 4;
    final a = rgba[i + 3], b = rgba[j + 3];
    if ((a - b).abs() > 48) return false;
    for (var c = 0; c < 3; c++) {
      final u = a == 0 ? 0 : rgba[i + c] * 255 ~/ a;
      final v = b == 0 ? 0 : rgba[j + c] * 255 ~/ b;
      if ((u - v).abs() > 48) return false;
    }
    return true;
  }

  /// For each pixel where [within] holds, how far (chamfer 3-4, so in
  /// thirds of a pixel) it is from the nearest pixel outside it (or, with
  /// [regions], of another region); 0 elsewhere.
  static Int32List _chamfer(
    int width,
    int height,
    bool Function(int p) within,
    Int32List? regions,
  ) {
    const straight = 3, diagonal = 4;
    final n = width * height;
    final distance = Int32List(n);
    const far = 1 << 28;
    for (var p = 0; p < n; p++) {
      distance[p] = within(p) ? far : 0;
    }
    bool apart(int p, int q) => regions != null && regions[p] != regions[q];
    void relax(int p, int x, int y, int step) {
      if (x < 0 || y < 0 || x >= width || y >= height) {
        if (step < distance[p]) distance[p] = step;
        return;
      }
      final q = y * width + x;
      final d = (apart(p, q) ? 0 : distance[q]) + step;
      if (d < distance[p]) distance[p] = d;
    }

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final p = y * width + x;
        if (distance[p] == 0) continue;
        relax(p, x - 1, y, straight);
        relax(p, x, y - 1, straight);
        relax(p, x - 1, y - 1, diagonal);
        relax(p, x + 1, y - 1, diagonal);
      }
    }
    for (var y = height - 1; y >= 0; y--) {
      for (var x = width - 1; x >= 0; x--) {
        final p = y * width + x;
        if (distance[p] == 0) continue;
        relax(p, x + 1, y, straight);
        relax(p, x, y + 1, straight);
        relax(p, x + 1, y + 1, diagonal);
        relax(p, x - 1, y + 1, diagonal);
      }
    }
    return distance;
  }

  /// The breaks in the strokes of [rgba] joined as 「途切れた線をつないで
  /// 塗る」 joins them ([openStrokeJoins]), with the stroke ends left loose.
  ///
  /// Every painted pixel counts as ink here: a stroke stays whole where it
  /// crosses another (a crossing can be thick enough for [select] to take it
  /// for a fill), and shapes wider than a stroke are left alone by
  /// [openStrokeJoins] itself. With [layers] (when [rgba] is every visible
  /// layer drawn together), each layer's ink is joined on its own.
  static LassoSnapJoins joinsFor({
    required Uint8List rgba,
    required int width,
    required int height,
    List<BucketLayerPixels>? layers,
  }) {
    final n = width * height;
    final loose = <LassoLooseEnd>[];
    if (rgba.length < n * 4) return (joins: null, loose: loose);
    final ink = Uint8List(n);
    var any = false;
    for (var p = 0; p < n; p++) {
      if (!_isPaper(rgba, p)) {
        ink[p] = 1;
        any = true;
      }
    }
    if (!any) return (joins: null, loose: loose);
    return (joins: _joins(ink, width, height, layers, loose), loose: loose);
  }

  /// The joins closing the breaks in the [ink] ([openStrokeJoins]), or null
  /// when nothing is joined; the stroke ends left unjoined are added to
  /// [loose]. With [layers], each layer's own ink is joined on its own.
  static Uint8List? _joins(
    Uint8List ink,
    int width,
    int height,
    List<BucketLayerPixels>? layers,
    List<LassoLooseEnd> loose,
  ) {
    if (layers == null || layers.length < 2) {
      final ends = <({int pixel, double width})>[];
      final joins = openStrokeJoins(ink, width, height, looseEndsLeft: ends);
      _measureGaps(ink, width, height, ends, loose);
      return joins;
    }
    final n = width * height;
    Uint8List? all;
    final own = Uint8List(n);
    for (final layer in layers) {
      own.fillRange(0, n, 0);
      var any = false;
      final rgba = layer.rgba;
      for (var y = 0; y < layer.height; y++) {
        final row = (layer.top + y) * width + layer.left;
        for (var x = 0; x < layer.width; x++) {
          final p = row + x;
          if (ink[p] == 0 || rgba[(y * layer.width + x) * 4 + 3] < 24) {
            continue;
          }
          own[p] = 1;
          any = true;
        }
      }
      if (!any) continue;
      final ends = <({int pixel, double width})>[];
      final joins = openStrokeJoins(own, width, height, looseEndsLeft: ends);
      _measureGaps(own, width, height, ends, loose);
      if (joins == null) continue;
      final merged = all ??= Uint8List(n);
      for (var p = 0; p < n; p++) {
        if (joins[p] != 0) merged[p] = 1;
      }
    }
    return all;
  }

  /// Adds each of the [ends] to [out] with how far the nearest other line of
  /// [ink] is from it: ink within reach that the end's own stroke does not
  /// lead to (followed through [ink] from the end, within the reach).
  static void _measureGaps(
    Uint8List ink,
    int width,
    int height,
    List<({int pixel, double width})> ends,
    List<LassoLooseEnd> out,
  ) {
    final reached = <int>{};
    final queue = <int>[];
    for (final end in ends) {
      final cx = end.pixel % width, cy = end.pixel ~/ width;
      final reach = maxGapTolerancePx + end.width / 2 + 1;
      final r = reach.ceil();
      final r2 = reach * reach;
      reached.clear();
      queue
        ..clear()
        ..add(end.pixel);
      reached.add(end.pixel);
      for (var head = 0; head < queue.length; head++) {
        final p = queue[head];
        final px = p % width, py = p ~/ width;
        for (var dy = -1; dy <= 1; dy++) {
          final qy = py + dy;
          if (qy < 0 || qy >= height) continue;
          for (var dx = -1; dx <= 1; dx++) {
            final qx = px + dx;
            if (qx < 0 || qx >= width) continue;
            final q = qy * width + qx;
            if (ink[q] == 0 || reached.contains(q)) continue;
            final ox = qx - cx, oy = qy - cy;
            if (ox * ox + oy * oy > r2) continue;
            reached.add(q);
            queue.add(q);
          }
        }
      }
      var nearest = double.infinity;
      final y0 = math.max(0, cy - r), y1 = math.min(height - 1, cy + r);
      final x0 = math.max(0, cx - r), x1 = math.min(width - 1, cx + r);
      for (var y = y0; y <= y1; y++) {
        final oy = y - cy;
        for (var x = x0; x <= x1; x++) {
          final q = y * width + x;
          if (ink[q] == 0 || reached.contains(q)) continue;
          final ox = x - cx;
          final d2 = (ox * ox + oy * oy).toDouble();
          if (d2 <= r2 && d2 < nearest) nearest = d2;
        }
      }
      out.add((
        pixel: end.pixel,
        width: end.width,
        gap: nearest.isFinite ? math.sqrt(nearest) : double.infinity,
      ));
    }
  }

  /// [edge] with a disc round each of the [loose] ends: a gap of up to
  /// [tolerance] pixels between the tip of the stroke and the next line is
  /// closed. The lines elsewhere are not widened.
  static Uint8List _closeRoundEnds(
    Uint8List edge,
    int width,
    int height,
    List<LassoLooseEnd> loose,
    int tolerance,
  ) {
    final wall = Uint8List.fromList(edge);
    for (final end in loose) {
      final cx = end.pixel % width, cy = end.pixel ~/ width;
      // From the centre line's end: the stroke's tip lies half its width on.
      final radius = tolerance + end.width / 2;
      final r = radius.ceil();
      final r2 = radius * radius;
      final y0 = math.max(0, cy - r), y1 = math.min(height - 1, cy + r);
      final x0 = math.max(0, cx - r), x1 = math.min(width - 1, cx + r);
      for (var y = y0; y <= y1; y++) {
        final dy = y - cy;
        final row = y * width;
        for (var x = x0; x <= x1; x++) {
          final dx = x - cx;
          if (dx * dx + dy * dy <= r2) wall[row + x] = 1;
        }
      }
    }
    return wall;
  }
}
