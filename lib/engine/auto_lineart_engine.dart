import 'dart:math' as math;
import 'dart:typed_data';

import 'thinning.dart';

/// A lightweight vector-like representation used only while the Auto Line Art
/// filter is being previewed/applied. It is never persisted as a project layer.
class AutoLineartPoint {
  final double x;
  final double y;
  const AutoLineartPoint(this.x, this.y);
}

class AutoLineartPath {
  final List<AutoLineartPoint> points;
  final bool startIsJunction;
  final bool endIsJunction;
  final double persistence;

  /// For a dot in the rough (an eye, say): its radius in canvas pixels. A
  /// dot is drawn filled at its own size rather than as a line; 0 for a
  /// line.
  final double dotRadius;

  /// The interior points (indices into [points], ascending) where the rough
  /// turns at a corner: the line is drawn to a point there instead of
  /// rounding through it, and smoothing does not pull it in.
  final List<int> corners;

  const AutoLineartPath({
    required this.points,
    required this.startIsJunction,
    required this.endIsJunction,
    required this.persistence,
    this.dotRadius = 0,
    this.corners = const [],
  });
}

class AutoLineartGraph {
  final int width;
  final int height;
  final List<AutoLineartPath> paths;

  /// Size of the expensive topology-analysis region. This stays at zero for an
  /// empty graph and is mainly useful for diagnostics/tests; render coordinates
  /// always remain in the original canvas coordinate space.
  final int analysisWidth;
  final int analysisHeight;

  const AutoLineartGraph({
    required this.width,
    required this.height,
    required this.paths,
    this.analysisWidth = 0,
    this.analysisHeight = 0,
  });
}

/// Raster rough-line -> temporary centerline graph -> antialiased raster engine.
///
/// The graph is intentionally transient. NIARIM stays raster-only: the final
/// output is always a normal raster layer. Keeping the centerline as paths only
/// during preview makes width/taper/smoothing adjustments cheap and avoids
/// repeatedly skeletonizing the same rough artwork.
class AutoLineartEngine {
  AutoLineartEngine._();

  /// [_neighbors]' steps across and down, apart.
  static const _stepX = [-1, 0, 1, -1, 1, -1, 0, 1];
  static const _stepY = [-1, -1, -1, 0, 0, 1, 1, 1];

  static const _neighbors = <(int, int)>[
    (-1, -1),
    (0, -1),
    (1, -1),
    (-1, 0),
    (1, 0),
    (-1, 1),
    (0, 1),
    (1, 1),
  ];

  /// Builds the binary rough-line mask used by the topology pass.
  ///
  /// Transparent drawing layers keep the historical alpha-based behaviour.
  /// Imported/scanned roughs are often flattened onto an opaque white (or dark)
  /// background, though; treating alpha as foreground in that case turns the
  /// whole canvas into one solid blob. When at least 90% of the canvas is
  /// opaque, estimate a uniform background colour from the image border and use
  /// colour/luminance contrast instead. If the border itself is highly varied,
  /// fall back to alpha rather than guessing a background for arbitrary artwork.
  static Uint8List _buildForegroundMask(Uint8List rgba, int width, int height) {
    final pixelCount = width * height;
    final alphaMask = Uint8List(pixelCount);
    var alphaForeground = 0;
    for (var i = 0; i < pixelCount; i++) {
      if (rgba[i * 4 + 3] >= 24) {
        alphaMask[i] = 1;
        alphaForeground++;
      }
    }

    if (alphaForeground < pixelCount * 0.90 || width < 2 || height < 2) {
      return alphaMask;
    }

    final borderR = <int>[];
    final borderG = <int>[];
    final borderB = <int>[];
    void addBorderPixel(int x, int y) {
      final offset = (y * width + x) * 4;
      if (rgba[offset + 3] < 24) return;
      borderR.add(rgba[offset]);
      borderG.add(rgba[offset + 1]);
      borderB.add(rgba[offset + 2]);
    }

    for (var x = 0; x < width; x++) {
      addBorderPixel(x, 0);
      addBorderPixel(x, height - 1);
    }
    for (var y = 1; y < height - 1; y++) {
      addBorderPixel(0, y);
      addBorderPixel(width - 1, y);
    }
    if (borderR.length < 4) return alphaMask;

    borderR.sort();
    borderG.sort();
    borderB.sort();
    final middle = borderR.length ~/ 2;
    final bgR = borderR[middle];
    final bgG = borderG[middle];
    final bgB = borderB[middle];

    // Do not apply a single-background heuristic to photos/painted borders.
    final borderDistances = <double>[];
    for (var i = 0; i < borderR.length; i++) {
      final dr = borderR[i] - bgR;
      final dg = borderG[i] - bgG;
      final db = borderB[i] - bgB;
      borderDistances.add(math.sqrt((dr * dr + dg * dg + db * db).toDouble()));
    }
    borderDistances.sort();
    final p75 = borderDistances[((borderDistances.length - 1) * 0.75).round()];
    if (p75 > 42) return alphaMask;

    final bgLuminance = bgR * 0.299 + bgG * 0.587 + bgB * 0.114;
    final contrastMask = Uint8List(pixelCount);
    const minColorDistanceSq = 18 * 18;
    const minLuminanceDistance = 14.0;
    for (var i = 0; i < pixelCount; i++) {
      final offset = i * 4;
      if (rgba[offset + 3] < 24) continue;
      final r = rgba[offset];
      final g = rgba[offset + 1];
      final b = rgba[offset + 2];
      final dr = r - bgR;
      final dg = g - bgG;
      final db = b - bgB;
      final colorDistanceSq = dr * dr + dg * dg + db * db;
      final luminance = r * 0.299 + g * 0.587 + b * 0.114;
      if (colorDistanceSq >= minColorDistanceSq ||
          (luminance - bgLuminance).abs() >= minLuminanceDistance) {
        contrastMask[i] = 1;
      }
    }
    return contrastMask;
  }

  /// Crops the binary foreground to the smallest useful work area. The expensive
  /// morphology/thinning passes run only inside this region; points are offset
  /// back into full-canvas coordinates before the graph is returned.
  static ({Uint8List mask, int width, int height, int offsetX, int offsetY})?
  _cropForegroundMask(
    Uint8List mask,
    int width,
    int height, {
    required int padding,
  }) {
    var minX = width;
    var minY = height;
    var maxX = -1;
    var maxY = -1;
    for (var y = 0; y < height; y++) {
      final row = y * width;
      for (var x = 0; x < width; x++) {
        if (mask[row + x] == 0) continue;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
    if (maxX < minX || maxY < minY) return null;

    minX = math.max(0, minX - padding);
    minY = math.max(0, minY - padding);
    maxX = math.min(width - 1, maxX + padding);
    maxY = math.min(height - 1, maxY + padding);
    final croppedWidth = maxX - minX + 1;
    final croppedHeight = maxY - minY + 1;

    if (croppedWidth == width && croppedHeight == height) {
      return (mask: mask, width: width, height: height, offsetX: 0, offsetY: 0);
    }

    final cropped = Uint8List(croppedWidth * croppedHeight);
    for (var y = 0; y < croppedHeight; y++) {
      final sourceStart = (minY + y) * width + minX;
      final targetStart = y * croppedWidth;
      cropped.setRange(
        targetStart,
        targetStart + croppedWidth,
        mask,
        sourceStart,
      );
    }
    return (
      mask: cropped,
      width: croppedWidth,
      height: croppedHeight,
      offsetX: minX,
      offsetY: minY,
    );
  }

  static AutoLineartGraph analyze(
    Uint8List rgba,
    int width,
    int height, {
    required double roughWidthPx,
  }) {
    if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
      return AutoLineartGraph(width: width, height: height, paths: const []);
    }

    // Fast path: ordinary NIARIM drawing layers are mostly transparent, so
    // _buildForegroundMask returns immediately after its alpha pass. Flattened
    // opaque roughs alone pay for border/background contrast estimation.
    final base = _buildForegroundMask(rgba, width, height);

    final rough = roughWidthPx.clamp(2.0, 80.0);

    // Thinning runs only inside the rough artwork's bounding box (plus a
    // margin, so ends and junctions are not cut by the crop's edge).
    final crop = _cropForegroundMask(
      base,
      width,
      height,
      padding: math.max(4, rough.ceil() + 2),
    );
    if (crop == null) {
      return AutoLineartGraph(width: width, height: height, paths: const []);
    }
    final localBase = crop.mask;
    final localWidth = crop.width;
    final localHeight = crop.height;

    // Only the specks of paper inside a stroke are filled, so a scribbled
    // stroke thins to one centre line instead of little loops. Two strokes
    // with paper between them stay two lines, however close they run.
    final cleaned = _fillPinholes(localBase, localWidth, localHeight, rough);

    // The centre line, without the short branches thinning sprouts at a
    // bump or a rounded end (anything shorter than the rough width off a
    // line).
    final skeleton = thinGuoHall(
      thinZhangSuen(cleaned, localWidth, localHeight),
      localWidth,
      localHeight,
    );
    _removeRedundantSteps(skeleton, localWidth, localHeight);
    _keepVanishedDots(cleaned, skeleton, localWidth, localHeight);
    // How far each pixel of the ink is from the paper: the ink's width
    // along the lines, where they merge and overlap.
    final paper = _distanceToPaper(cleaned, localWidth, localHeight);
    _pruneBranches(skeleton, localWidth, localHeight, rough, paper);
    // A branch taken off a junction can leave a corner pixel there.
    _removeRedundantSteps(skeleton, localWidth, localHeight);

    final rawPaths = _resolveJunctions(
      _separateMerges(
        _unpressTurns(
          _traceSkeleton(skeleton, localWidth, localHeight),
          cleaned,
          paper,
          localWidth,
          localHeight,
        ),
        paper,
        localWidth,
        localHeight,
      ),
      paper,
      localWidth,
      localHeight,
    );
    if (rawPaths.isEmpty) {
      return AutoLineartGraph(
        width: width,
        height: height,
        paths: const [],
        analysisWidth: localWidth,
        analysisHeight: localHeight,
      );
    }

    // One line's width: the middle of the ink widths along the lines.
    final inkWidths = Float64List.fromList([
      for (final raw in rawPaths)
        for (final p in raw.points)
          math.max(
            1.0,
            2 *
                    paper[p.y.floor().clamp(0, localHeight - 1) * localWidth +
                        p.x.floor().clamp(0, localWidth - 1)] -
                1,
          ),
    ]);
    final lineWidth = inkWidths.isEmpty
        ? rough
        : _select(inkWidths, inkWidths.length ~/ 2);

    final paths = <AutoLineartPath>[];
    for (final unreached in rawPaths) {
      if (unreached.points.length < 2) continue;
      final raw = _reachOutline(unreached, paper, localWidth, localHeight);
      const persistence = 1.0;

      // Corners put back, the line evened out between them, then thinned to
      // the points that keep its shape. The smoothing slider's own
      // smoothing is deferred to render(), so it does not rerun image
      // analysis. Restore full-canvas coordinates only after all local
      // topology work is complete.
      final restored = raw.points.length <= 2
          ? (points: raw.points, corners: const <int>[])
          : _restoreCorners(raw.points, paper, localWidth, localHeight);
      final cornered = raw.tips.isEmpty
          ? restored
          : (
              points: restored.points,
              corners: <int>{
                ...restored.corners,
                for (final tip in raw.tips)
                  for (var k = 1; k < restored.points.length - 1; k++)
                    if (identical(restored.points[k], tip)) k,
              }.toList()..sort(),
            );
      final local = <AutoLineartPoint>[];
      final corners = <int>[];
      if (raw.points.length <= 2) {
        local.addAll(cornered.points);
      } else {
        final held = {
          ...cornered.corners,
          if (raw.startIsJunction) 0,
          if (raw.endIsJunction) cornered.points.length - 1,
        };
        final centred = _recentred(
          cornered.points,
          held,
          paper,
          localWidth,
          localHeight,
          reach: lineWidth,
        );
        final turned = _reachTurns(
          centred.points,
          centred.single,
          held,
          paper,
          localWidth,
          localHeight,
          lineWidth,
        );
        // Each stretch between two corners on its own, so neither the
        // evening out nor the thinning reaches round a corner.
        var from = 0;
        for (final to in [...cornered.corners, cornered.points.length - 1]) {
          final span = turned.sublist(from, to + 1);
          if (local.isNotEmpty) {
            local.removeLast();
            corners.add(local.length);
          }
          local.addAll(
            _keepShape(
              _evenOut(
                span,
                lineWidth,
                single: centred.single.sublist(from, to + 1),
              ),
              .3,
            ),
          );
          from = to;
        }
      }
      final simplified = local
          .map(
            (p) => AutoLineartPoint(
              (p.x + crop.offsetX).clamp(0.0, width - 1.0),
              (p.y + crop.offsetY).clamp(0.0, height - 1.0),
            ),
          )
          .toList(growable: false);
      // A dot (thinned to one pixel) keeps the size it has in the rough.
      final first = raw.points.first, last = raw.points.last;
      final isDot =
          raw.points.length == 2 &&
          raw.startIsJunction &&
          raw.endIsJunction &&
          _distance(first, last) < 1;
      final dotRadius = isDot
          ? math.max(
              .5,
              paper[first.y.floor().clamp(0, localHeight - 1) * localWidth +
                      ((first.x + last.x) / 2).floor().clamp(
                        0,
                        localWidth - 1,
                      )] -
                  .5,
            )
          : 0.0;
      paths.add(
        AutoLineartPath(
          points: simplified,
          startIsJunction: raw.startIsJunction,
          endIsJunction: raw.endIsJunction,
          persistence: persistence,
          dotRadius: dotRadius,
          corners: List.unmodifiable(corners),
        ),
      );
    }

    return AutoLineartGraph(
      width: width,
      height: height,
      paths: paths,
      analysisWidth: localWidth,
      analysisHeight: localHeight,
    );
  }

  /// [raw] with each free end (not a junction) carried on the way the line
  /// is going out to the outline of the rough's ink. Thinning ends a line
  /// at the middle of the pen's round tip, half the pen's width short of
  /// where the rough's stroke ends. The line goes on along its own tangent
  /// at the end (a curve's, not the chord of its last pixels: the chord of
  /// a tight curve points out of it, and the line came out at the outer
  /// edge of the tip), kept on the middle of the ink across it, to the tip
  /// of the ink. An end whose ink does not end within twice its depth (an
  /// end inside a blob) stays where it is; so does a dot.
  static _RawPath _reachOutline(
    _RawPath raw,
    Float64List paper,
    int width,
    int height,
  ) {
    final points = raw.points;
    final length = _lengthOf(points);
    if (length < 1) return raw;
    AutoLineartPoint? reached(List<AutoLineartPoint> fromEnd) {
      final end = fromEnd.first;
      final depth = _depthAt(paper, width, height, end.x, end.y);
      if (depth <= .5) return null;
      final span = math.min(length / 2, math.max(6.0, depth * 4));
      // Read off the line's own middle (see [_recentred]): a stroke an
      // even number of pixels wide thins half a pixel to one side, and a
      // diagonal one steps from side to side, which tips the tangent.
      var reach = 0;
      for (var k = 1; k < fromEnd.length; k++) {
        reach = k;
        if (_distance(fromEnd.first, fromEnd[k]) > span + 2) break;
      }
      final centred = _recentred(
        fromEnd.sublist(0, reach + 1),
        const {},
        paper,
        width,
        height,
        reach: depth * 2,
      ).points;
      final out = _endTangent(centred, span);
      if (out == null) return null;
      final nx = -out.y, ny = out.x;
      final limit = depth * 2 + 2;
      var x = centred.first.x, y = centred.first.y;
      var at = _depthAt(paper, width, height, x, y);
      if (at <= .5) return null;
      var travelled = 0.0;
      while (true) {
        final ax = x + out.x * .25, ay = y + out.y * .25;
        final ahead = _depthAt(paper, width, height, ax, ay);
        if (ahead <= .5) {
          // Where the depth passes the outline between the two.
          final f = (at - .5) / (at - ahead);
          x += out.x * .25 * f;
          y += out.y * .25 * f;
          travelled += .25 * f;
          break;
        }
        x = ax;
        y = ay;
        travelled += .25;
        if (travelled > limit) return null;
        // A round tip is the same on either side of the stroke's own
        // tangent at its end: kept on the middle of the ink across, the
        // line reaches the tip's middle even when it set off a little to
        // one side.
        final off = _offCentre(
          paper,
          width,
          height,
          x,
          y,
          nx,
          ny,
          oneStroke: false,
        );
        if (off != null) {
          final shift = off.clamp(-.25, .25);
          x += nx * shift;
          y += ny * shift;
        }
        at = _depthAt(paper, width, height, x, y);
        if (at <= .5) break;
      }
      if (travelled < .25) return null;
      return AutoLineartPoint(x, y);
    }

    final start = raw.startIsJunction ? null : reached(points);
    final end = raw.endIsJunction
        ? null
        : reached(points.reversed.toList(growable: false));
    if (start == null && end == null) return raw;
    return _RawPath(
      points: [?start, ...points, ?end],
      startIsJunction: raw.startIsJunction,
      endIsJunction: raw.endIsJunction,
      pressedBy: raw.pressedBy,
      tips: raw.tips,
    );
  }

  /// [raw] with its points moved across the line onto the middle of the
  /// rough's ink. Thinning keeps one pixel of a stroke an even number of
  /// pixels wide, always the upper or the left one of the middle two, so
  /// the line ran half a pixel up and to the left of the stroke's middle
  /// (and a diagonal one stepped from side to side of it). A point is
  /// measured only where the ink across it is one stroke (as wide as the
  /// point's depth says: not where another stroke crosses, merges or runs
  /// beside it); the points between are moved as much as the measured
  /// points around them, easing to nothing at a junction or the point of a
  /// V (which stay where they are, the lines meeting there).
  ///
  /// [single] says, for each point, how far the line there runs down one
  /// stroke of its own (1) rather than where strokes merge or cross (0):
  /// how much of a measured point's move the point takes.
  static ({List<AutoLineartPoint> points, Float64List single}) _recentred(
    List<AutoLineartPoint> points,
    Set<int> held,
    Float64List paper,
    int width,
    int height, {
    required double reach,
  }) {
    final n = points.length;
    final single = Float64List(n);
    if (n < 3) return (points: points, single: single..fillRange(0, n, 1));
    final shiftX = Float64List(n), shiftY = Float64List(n);
    // 1: measured, 2: held where it is, 0: neither (filled in below).
    final known = Uint8List(n);
    var moves = false;
    for (var i = 0; i < n; i++) {
      final p = points[i];
      if (held.contains(i)) {
        known[i] = 2;
        continue;
      }
      final a = points[math.max(0, i - 2)], b = points[math.min(n - 1, i + 2)];
      final dx = b.x - a.x, dy = b.y - a.y;
      final length = math.sqrt(dx * dx + dy * dy);
      if (length < 1e-9) continue;
      final nx = -dy / length, ny = dx / length;
      final off = _offCentre(paper, width, height, p.x, p.y, nx, ny);
      if (off == null || off.abs() > .6) continue;
      known[i] = 1;
      single[i] = 1;
      shiftX[i] = nx * off;
      shiftY[i] = ny * off;
      if (off != 0) moves = true;
    }
    // The points not measured: between the known points around them by
    // length along the line where they are at most two [reach]es apart,
    // otherwise moved as much as the nearer one only within half a
    // [reach] of it, easing to nothing a [reach] away. A long stretch
    // without a measured point lies where strokes merge or cross, and
    // the line there was laid by the strokes' outlines, not by thinning.
    final along = Float64List(n);
    for (var i = 1; i < n; i++) {
      along[i] = along[i - 1] + _distance(points[i - 1], points[i]);
    }
    double fall(double away) => away <= reach / 2
        ? 1
        : away >= reach
        ? 0
        : 2 - 2 * away / reach;
    var before = -1;
    for (var i = 0; i < n; i++) {
      if (known[i] != 0) {
        before = i;
        continue;
      }
      var after = i + 1;
      while (after < n && known[after] == 0) {
        after++;
      }
      final close =
          before >= 0 && after < n && along[after] - along[before] <= 2 * reach;
      for (var j = i; j < after; j++) {
        if (close) {
          final span = along[after] - along[before];
          final t = span <= 0 ? 0.0 : (along[j] - along[before]) / span;
          shiftX[j] = shiftX[before] + (shiftX[after] - shiftX[before]) * t;
          shiftY[j] = shiftY[before] + (shiftY[after] - shiftY[before]) * t;
          single[j] = 1;
          continue;
        }
        final fromBefore = before < 0 ? 0.0 : fall(along[j] - along[before]);
        final fromAfter = after >= n ? 0.0 : fall(along[after] - along[j]);
        single[j] = math.max(
          before >= 0 && known[before] == 1 ? fromBefore : 0,
          after < n && known[after] == 1 ? fromAfter : 0,
        );
        if (fromBefore > 0) {
          shiftX[j] += shiftX[before] * fromBefore;
          shiftY[j] += shiftY[before] * fromBefore;
        }
        if (fromAfter > 0) {
          shiftX[j] += shiftX[after] * fromAfter;
          shiftY[j] += shiftY[after] * fromAfter;
        }
      }
      i = after - 1;
    }
    // A corner between single-stroke points is on one stroke too.
    for (var i = 1; i < n - 1; i++) {
      if (known[i] == 2) single[i] = math.min(single[i - 1], single[i + 1]);
    }
    if (!moves) return (points: points, single: single);
    return (
      points: [
        for (var i = 0; i < n; i++)
          known[i] == 2 || (shiftX[i] == 0 && shiftY[i] == 0)
              ? points[i]
              : AutoLineartPoint(
                  points[i].x + shiftX[i],
                  points[i].y + shiftY[i],
                ),
      ],
      single: single,
    );
  }

  /// The sharpest a line may turn (the angle between the line a
  /// [_reachTurns] arm back and an arm on) for its turn to be measured from
  /// the outline round it.
  static const _tightTurn = 100 * math.pi / 180;

  /// Where the line turns tightly (a hairpin whose two sides' ink runs
  /// together round its turn), thinning turns in the middle of the joined
  /// ink, inside where the pen turned. The pen's middle is half the line's
  /// width in from the ink's outline round the turn: the point of each such
  /// turn (the sharpest, its arms 1.5 line widths back and on at most
  /// [_tightTurn] apart) moves out to there, the points around it less,
  /// easing to nothing 1.5 widths along the line. A turn already half a
  /// width in (the pen turning round wider than its own width) is left as
  /// it is, as is one whose outline the depth does not reach on its own
  /// (deeper ink on the way: another stroke). [single] is raised where
  /// points move, so evening out keeps the turn as tight. [held] points
  /// (corners, junctions) stay.
  static List<AutoLineartPoint> _reachTurns(
    List<AutoLineartPoint> points,
    Float64List single,
    Set<int> held,
    Float64List paper,
    int width,
    int height,
    double lineWidth,
  ) {
    final n = points.length;
    if (n < 5) return points;
    final along = Float64List(n);
    for (var i = 1; i < n; i++) {
      along[i] = along[i - 1] + _distance(points[i - 1], points[i]);
    }
    final arm = lineWidth * 1.5;
    if (along[n - 1] < arm * 2) return points;
    // The segment the point [d] along the line lies on, read forward from
    // segment [from], and how far along that segment it is.
    int segmentAt(double d, int from) {
      var k = from;
      while (k < n - 2 && along[k + 1] < d) {
        k++;
      }
      return k;
    }

    double fraction(double d, int k) {
      final span = along[k + 1] - along[k];
      if (span <= 0) return 0.0;
      final r = (d - along[k]) / span;
      return r <= 0 ? 0.0 : (r > 1 ? 1.0 : r);
    }

    // How sharply the line turns at each point (the angle between its arms;
    // 0 where it has no arm on one side). The segments its arms end on are
    // kept, to find the way out of the few turns that are moved.
    final turn = Float64List(n);
    final backAt = Int32List(n), onAt = Int32List(n);
    var behind = 0, ahead = 0;
    final total = along[n - 1];
    for (var i = 0; i < n; i++) {
      final here = along[i];
      if (here < arm || total - here < arm) continue;
      final px = points[i].x, py = points[i].y;
      final db = here - arm, df = here + arm;
      behind = segmentAt(db, behind);
      ahead = segmentAt(df, ahead);
      backAt[i] = behind;
      onAt[i] = ahead;
      final tb = fraction(db, behind), tf = fraction(df, ahead);
      final b0 = points[behind], b1 = points[behind + 1];
      final f0 = points[ahead], f1 = points[ahead + 1];
      final bvx = b0.x + (b1.x - b0.x) * tb - px;
      final bvy = b0.y + (b1.y - b0.y) * tb - py;
      final fvx = f0.x + (f1.x - f0.x) * tf - px;
      final fvy = f0.y + (f1.y - f0.y) * tf - py;
      final bl2 = bvx * bvx + bvy * bvy, fl2 = fvx * fvx + fvy * fvy;
      final raw = bvx * fvx + bvy * fvy;
      if (bl2 >= 1e-16 &&
          fl2 >= 1e-16 &&
          raw < 0 &&
          raw * raw > .0324 * bl2 * fl2) {
        // Clearly wider than [_tightTurn] (cos 100.4°): never measured,
        // nor the sharpest beside a turn that is.
        turn[i] = math.pi;
        continue;
      }
      final bl = math.sqrt(bl2);
      if (bl < 1e-9) continue;
      final fl = math.sqrt(fl2);
      if (fl < 1e-9) continue;
      final dot = bvx / bl * (fvx / fl) + bvy / bl * (fvy / fl);
      turn[i] = math.acos(dot < -1 ? -1.0 : (dot > 1 ? 1.0 : dot));
    }
    // The way out of the turn at [i]: away from both its arms.
    AutoLineartPoint? outOf(int i) {
      final p = points[i];
      final db = along[i] - arm, df = along[i] + arm;
      final kb = backAt[i], kf = onAt[i];
      final tb = fraction(db, kb), tf = fraction(df, kf);
      final b = AutoLineartPoint(
        points[kb].x + (points[kb + 1].x - points[kb].x) * tb,
        points[kb].y + (points[kb + 1].y - points[kb].y) * tb,
      );
      final f = AutoLineartPoint(
        points[kf].x + (points[kf + 1].x - points[kf].x) * tf,
        points[kf].y + (points[kf + 1].y - points[kf].y) * tf,
      );
      final back = _normalized(AutoLineartPoint(b.x - p.x, b.y - p.y));
      final on = _normalized(AutoLineartPoint(f.x - p.x, f.y - p.y));
      if (back == null || on == null) return null;
      return _normalized(AutoLineartPoint(-(back.x + on.x), -(back.y + on.y)));
    }

    double? strokeWidth;
    Float64List? shiftX, shiftY;
    for (var i = 1; i < n - 1; i++) {
      if (turn[i] == 0 || turn[i] > _tightTurn || held.contains(i)) continue;
      var sharpest = true;
      for (var j = i - 1; j >= 0 && along[i] - along[j] <= arm; j--) {
        if (turn[j] != 0 && turn[j] < turn[i]) sharpest = false;
      }
      for (var j = i + 1; j < n && along[j] - along[i] <= arm; j++) {
        if (turn[j] != 0 && turn[j] <= turn[i]) sharpest = false;
      }
      if (!sharpest) continue;
      final out = outOf(i);
      if (out == null) continue;
      // The line's own width: its ink where it runs down one stroke.
      strokeWidth ??= () {
        final own = Float64List.fromList([
          for (var k = 0; k < n; k++)
            if (single[k] >= 1)
              math.max(
                1.0,
                2 * _depthAt(paper, width, height, points[k].x, points[k].y) -
                    1,
              ),
        ]);
        return own.length < 3 ? lineWidth : _select(own, own.length ~/ 2);
      }();
      final half = strokeWidth / 2;
      final p = points[i];
      final depth = _depthAt(paper, width, height, p.x, p.y);
      if (depth <= .5) continue;
      double? edge;
      var t = 0.0, last = depth;
      while (t < strokeWidth * 2.5) {
        final d = _depthAt(
          paper,
          width,
          height,
          p.x + out.x * (t + .25),
          p.y + out.y * (t + .25),
        );
        if (d > depth + .75) break;
        if (d <= .5) {
          edge = t + .25 * (last - .5) / (last - d);
          break;
        }
        last = d;
        t += .25;
      }
      if (edge == null) continue;
      final move = edge - half;
      if (move < 1 || move > strokeWidth) continue;
      final spread = strokeWidth * 1.5;
      shiftX ??= Float64List(n);
      shiftY ??= Float64List(n);
      for (var j = 0; j < n; j++) {
        final away = (along[j] - along[i]).abs();
        if (away >= spread || held.contains(j)) continue;
        final share = .5 + .5 * math.cos(math.pi * away / spread);
        shiftX[j] += out.x * move * share;
        shiftY[j] += out.y * move * share;
        if (share > single[j]) single[j] = share;
      }
    }
    if (shiftX == null || shiftY == null) return points;
    return [
      for (var i = 0; i < n; i++)
        shiftX[i] == 0 && shiftY[i] == 0
            ? points[i]
            : AutoLineartPoint(
                points[i].x + shiftX[i],
                points[i].y + shiftY[i],
              ),
    ];
  }

  /// How far the middle of the ink across ([x], [y]) along the unit normal
  /// ([nx], [ny]) is from it (positive along the normal): halfway between
  /// where the depth passes the outline on either side. Null where the ink
  /// across is not one stroke: deeper ink beside the point (another stroke
  /// crossing or running beside it), no outline within the depth, or (when
  /// [oneStroke]) a width the point's depth does not match.
  static double? _offCentre(
    Float64List paper,
    int width,
    int height,
    double x,
    double y,
    double nx,
    double ny, {
    bool oneStroke = true,
  }) {
    final depth = _depthAt(paper, width, height, x, y);
    if (depth <= .5) return null;
    final reach = depth + 2;
    double? side(double sign) {
      var last = depth;
      for (var t = 1.0; t <= reach; t += 1) {
        final d = _depthAt(
          paper,
          width,
          height,
          x + nx * t * sign,
          y + ny * t * sign,
        );
        if (d > depth + .75) return null;
        if (d <= .5) return t - 1 + (last - .5) / (last - d);
        last = d;
      }
      return null;
    }

    final ahead = side(1);
    if (ahead == null) return null;
    final behind = side(-1);
    if (behind == null) return null;
    if (oneStroke && ((ahead + behind) / 2 - depth).abs() > .6) return null;
    return (ahead - behind) / 2;
  }

  /// The unit direction a line leaves its first point in, out of the line:
  /// the tangent there of the circle through that point and the points
  /// [span] / 2 and [span] px along (straight on from the chord where they
  /// lie in a line), or null for a line with no length.
  static AutoLineartPoint? _endTangent(
    List<AutoLineartPoint> fromEnd,
    double span,
  ) {
    final a = fromEnd.first;
    final b = _alongFrom(fromEnd, 0, span / 2);
    final c = _alongFrom(fromEnd, 0, span);
    final bx = b.x - a.x, by = b.y - a.y;
    final cx = c.x - a.x, cy = c.y - a.y;
    final chord = _normalized(AutoLineartPoint(-cx, -cy));
    if (chord == null) return null;
    final det = 2 * (bx * cy - by * cx);
    if (det.abs() < 1e-9) return chord;
    final b2 = bx * bx + by * by, c2 = cx * cx + cy * cy;
    // The circle's centre, from the first point.
    final ox = (cy * b2 - by * c2) / det, oy = (bx * c2 - cx * b2) / det;
    final radius = math.sqrt(ox * ox + oy * oy);
    if (radius > 1e5) return chord;
    var tx = -oy / radius, ty = ox / radius;
    if (tx * cx + ty * cy > 0) {
      tx = -tx;
      ty = -ty;
    }
    return AutoLineartPoint(tx, ty);
  }

  /// Converts an analyzed topology graph into the temporary editable control
  /// polygon used by the preview. [smoothingLevel] is discrete (0..10).
  /// Levels 1..9 remove roughly 10%..90% of each path's interior controls;
  /// level 10 is intentionally special and leaves only the two endpoints,
  /// making every path a straight segment. Junction/end anchors remain exact.
  static AutoLineartGraph prepareEditableGraph(
    AutoLineartGraph source, {
    required int smoothingLevel,
  }) {
    final level = smoothingLevel.clamp(0, 10);
    if (level == 0 || source.paths.isEmpty) return source;

    final paths = <AutoLineartPath>[];
    for (final path in source.paths) {
      final original = path.points;
      if (original.length <= 2) {
        paths.add(path);
        continue;
      }

      if (level == 10) {
        paths.add(
          AutoLineartPath(
            points: [original.first, original.last],
            startIsJunction: path.startIsJunction,
            endIsJunction: path.endIsJunction,
            persistence: path.persistence,
            dotRadius: path.dotRadius,
          ),
        );
        continue;
      }

      // Each stretch between corners smoothed on its own (the whole line
      // when it has none), so a corner is not pulled in.
      final corners = path.corners;
      final work = <AutoLineartPoint>[];
      var from = 0;
      for (final to in [...corners, original.length - 1]) {
        final span = _smoothedControls(original.sublist(from, to + 1), level);
        if (work.isNotEmpty) work.removeLast();
        work.addAll(span);
        from = to;
      }

      // Keep the controls that shape the line most (a corner), dropping the
      // least telling first (Visvalingam), until the level's share is left.
      final interiorCount = original.length - 2 - corners.length;
      final keepInterior = (interiorCount * (1.0 - level / 10.0)).round().clamp(
        0,
        interiorCount,
      );
      final reduced = _keepMostTelling(
        work,
        keepInterior,
        maxDeviation: level * 0.6,
        pinned: corners,
      );

      paths.add(
        AutoLineartPath(
          points: reduced.points,
          startIsJunction: path.startIsJunction,
          endIsJunction: path.endIsJunction,
          persistence: path.persistence,
          dotRadius: path.dotRadius,
          corners: reduced.pinned,
        ),
      );
    }

    return AutoLineartGraph(
      width: source.width,
      height: source.height,
      paths: paths,
      analysisWidth: source.analysisWidth,
      analysisHeight: source.analysisHeight,
    );
  }

  /// [controls] smoothed along the line itself, a couple of pixels at a
  /// time, so that only jitter is evened out (averaging the sparse control
  /// points directly pulled a zigzag's corners towards each other and
  /// flattened it): each control takes the smoothed line's position at the
  /// same distance along it. The ends stay where they are.
  static List<AutoLineartPoint> _smoothedControls(
    List<AutoLineartPoint> controls,
    int level,
  ) {
    if (controls.length <= 2) return controls;
    final along = <double>[0];
    for (var i = 1; i < controls.length; i++) {
      along.add(along.last + _distance(controls[i - 1], controls[i]));
    }
    final dense = _resample(controls, 2.0);
    final passes = math.max(1, level);
    final amount = 0.12 + level * 0.025;
    var smooth = dense;
    for (var pass = 0; pass < passes; pass++) {
      final next = List<AutoLineartPoint>.from(smooth);
      for (var i = 1; i < smooth.length - 1; i++) {
        final prev = smooth[i - 1];
        final cur = smooth[i];
        final after = smooth[i + 1];
        next[i] = AutoLineartPoint(
          cur.x + (((prev.x + after.x) * 0.5) - cur.x) * amount,
          cur.y + (((prev.y + after.y) * 0.5) - cur.y) * amount,
        );
      }
      smooth = next;
    }
    return [
      controls.first,
      for (var i = 1; i < controls.length - 1; i++)
        _pointAlong(smooth, along[i] / along.last),
      controls.last,
    ];
  }

  /// Transfers manual control-point offsets from [edited] relative to [baseline]
  /// onto a newly prepared graph [target]. This is used when smoothing level or
  /// accepted rough width changes: persistent strokes retain the user's edits,
  /// newly detected strokes remain untouched, and removed/split strokes follow
  /// the fresh topology instead of resurrecting stale geometry.
  static AutoLineartGraph transferControlEdits(
    AutoLineartGraph baseline,
    AutoLineartGraph edited,
    AutoLineartGraph target,
  ) => transferControlEditsWithBaseline(baseline, edited, target).graph;

  /// [transferControlEdits], with the automatic graph the result is an edit
  /// of: path by path, [target]'s path where the edits were carried over as
  /// offsets, and the old automatic path where a hand-reshaped path (points
  /// added or deleted) was kept as it is. The next refresh transfers from
  /// this pair, so a kept path is kept again rather than read as offsets
  /// from an unrelated automatic path (which threw its points across the
  /// canvas when the two happened to have as many points).
  static ({AutoLineartGraph graph, AutoLineartGraph baseline})
  transferControlEditsWithBaseline(
    AutoLineartGraph baseline,
    AutoLineartGraph edited,
    AutoLineartGraph target,
  ) {
    if (baseline.paths.isEmpty ||
        edited.paths.isEmpty ||
        target.paths.isEmpty) {
      return (graph: target, baseline: target);
    }
    final diagonal = math.sqrt(
      target.width.toDouble() * target.width +
          target.height.toDouble() * target.height,
    );
    final maxMatch = math.max(8.0, diagonal * 0.18);
    final used = <int>{};
    final out = <AutoLineartPath>[];
    final outBaseline = <AutoLineartPath>[];

    for (final targetPath in target.paths) {
      var bestIndex = -1;
      var bestCost = double.infinity;
      var bestReversed = false;
      for (var i = 0; i < baseline.paths.length; i++) {
        if (used.contains(i) || i >= edited.paths.length) continue;
        final basePath = baseline.paths[i];
        final editedPath = edited.paths[i];
        if (basePath.points.length < 2 ||
            editedPath.points.length < 2 ||
            targetPath.points.length < 2) {
          continue;
        }
        var topologyPenalty = 0.0;
        if (basePath.startIsJunction != targetPath.startIsJunction) {
          topologyPenalty += maxMatch * 0.35;
        }
        if (basePath.endIsJunction != targetPath.endIsJunction) {
          topologyPenalty += maxMatch * 0.35;
        }
        double distance(AutoLineartPoint a, AutoLineartPoint b) {
          final dx = a.x - b.x;
          final dy = a.y - b.y;
          return math.sqrt(dx * dx + dy * dy);
        }

        final direct =
            distance(basePath.points.first, targetPath.points.first) +
            distance(basePath.points.last, targetPath.points.last) +
            topologyPenalty;
        final reverse =
            distance(basePath.points.first, targetPath.points.last) +
            distance(basePath.points.last, targetPath.points.first) +
            topologyPenalty;
        final reversed = reverse < direct;
        final cost = reversed ? reverse : direct;
        if (cost < bestCost) {
          bestCost = cost;
          bestIndex = i;
          bestReversed = reversed;
        }
      }

      if (bestIndex < 0 || bestCost > maxMatch * 2) {
        out.add(targetPath);
        outBaseline.add(targetPath);
        continue;
      }
      used.add(bestIndex);
      final basePath = baseline.paths[bestIndex];
      final editedPath = edited.paths[bestIndex];

      // Structural edits (segment insertion / point deletion) are intentional
      // user geometry, not merely offsets from the automatic baseline. Preserve
      // them verbatim across a smoothing/rough-width refresh instead of
      // dropping them because the point counts no longer match.
      if (basePath.points.length != editedPath.points.length) {
        out.add(
          AutoLineartPath(
            points: List<AutoLineartPoint>.unmodifiable(editedPath.points),
            startIsJunction: editedPath.startIsJunction,
            endIsJunction: editedPath.endIsJunction,
            persistence: editedPath.persistence,
            dotRadius: editedPath.dotRadius,
            corners: editedPath.corners,
          ),
        );
        outBaseline.add(basePath);
        continue;
      }

      final points = <AutoLineartPoint>[];
      var pathLength = 0.0;
      for (var i = 1; i < basePath.points.length; i++) {
        final dx = basePath.points[i].x - basePath.points[i - 1].x;
        final dy = basePath.points[i].y - basePath.points[i - 1].y;
        pathLength += math.sqrt(dx * dx + dy * dy);
      }
      final averageSpacing =
          pathLength / math.max(1, basePath.points.length - 1);
      // A manually moved point may itself disappear when smoothing is raised.
      // Spread that displacement over about 2.5 old control spacings so the
      // user's curve survives in neighboring retained controls instead of
      // snapping back to the automatic path.
      final influenceRadius = math.max(6.0, averageSpacing * 2.5);
      for (final tp in targetPath.points) {
        var offsetX = 0.0;
        var offsetY = 0.0;
        for (var bi = 0; bi < basePath.points.length; bi++) {
          final baseIndex = bestReversed ? basePath.points.length - 1 - bi : bi;
          final bp = basePath.points[baseIndex];
          final ep = editedPath.points[baseIndex];
          final editDx = ep.x - bp.x;
          final editDy = ep.y - bp.y;
          if (editDx.abs() < 1e-6 && editDy.abs() < 1e-6) continue;
          final dx = bp.x - tp.x;
          final dy = bp.y - tp.y;
          final distance = math.sqrt(dx * dx + dy * dy);
          if (distance >= influenceRadius) continue;
          final influence = 1.0 - distance / influenceRadius;
          offsetX += editDx * influence;
          offsetY += editDy * influence;
        }
        points.add(
          AutoLineartPoint(
            (tp.x + offsetX).clamp(
              0.0,
              math.max(0, target.width - 1).toDouble(),
            ),
            (tp.y + offsetY).clamp(
              0.0,
              math.max(0, target.height - 1).toDouble(),
            ),
          ),
        );
      }
      out.add(
        AutoLineartPath(
          points: points,
          startIsJunction: targetPath.startIsJunction,
          endIsJunction: targetPath.endIsJunction,
          persistence: targetPath.persistence,
          dotRadius: targetPath.dotRadius,
          corners: targetPath.corners,
        ),
      );
      outBaseline.add(targetPath);
    }

    AutoLineartGraph graphOf(List<AutoLineartPath> paths) => AutoLineartGraph(
      width: target.width,
      height: target.height,
      paths: paths,
      analysisWidth: target.analysisWidth,
      analysisHeight: target.analysisHeight,
    );
    return (graph: graphOf(out), baseline: graphOf(outBaseline));
  }

  /// Moves exactly one preview control point. Each editable control is
  /// independent, including controls that happen to share coordinates.
  static AutoLineartGraph moveControlPoint(
    AutoLineartGraph source, {
    required int pathIndex,
    required int pointIndex,
    required AutoLineartPoint point,
  }) {
    if (pathIndex < 0 ||
        pathIndex >= source.paths.length ||
        pointIndex < 0 ||
        pointIndex >= source.paths[pathIndex].points.length) {
      return source;
    }
    final nextPoint = AutoLineartPoint(
      point.x.clamp(0.0, math.max(0, source.width - 1).toDouble()),
      point.y.clamp(0.0, math.max(0, source.height - 1).toDouble()),
    );
    final paths = <AutoLineartPath>[];
    for (var p = 0; p < source.paths.length; p++) {
      final oldPath = source.paths[p];
      final points = List<AutoLineartPoint>.from(oldPath.points);
      for (var i = 0; i < points.length; i++) {
        if (p == pathIndex && i == pointIndex) points[i] = nextPoint;
      }
      paths.add(
        AutoLineartPath(
          points: points,
          startIsJunction: oldPath.startIsJunction,
          endIsJunction: oldPath.endIsJunction,
          persistence: oldPath.persistence,
          dotRadius: oldPath.dotRadius,
          corners: oldPath.corners,
        ),
      );
    }
    return AutoLineartGraph(
      width: source.width,
      height: source.height,
      paths: paths,
      analysisWidth: source.analysisWidth,
      analysisHeight: source.analysisHeight,
    );
  }

  static int controlPointCount(AutoLineartGraph graph) =>
      graph.paths.fold<int>(0, (sum, path) => sum + path.points.length);

  static Uint8List render(
    AutoLineartGraph graph,
    int width,
    int height, {
    required double outputWidthPx,
    required double taperLengthPx,
    required double smoothing,
    int color = 0xFF000000,
  }) {
    final out = Uint8List(width * height * 4);
    if (graph.paths.isEmpty || width <= 0 || height <= 0) return out;

    final sx = graph.width == 0 ? 1.0 : width / graph.width;
    final sy = graph.height == 0 ? 1.0 : height / graph.height;
    final scale = (sx + sy) * 0.5;
    final lineWidth = math.max(0.75, outputWidthPx);
    final taper = math.max(0.0, taperLengthPx);
    final smooth = smoothing.clamp(0.0, 100.0);

    for (final path in graph.paths) {
      if (path.points.length < 2) continue;
      var points = path.points
          .map((p) => AutoLineartPoint(p.x * sx, p.y * sy))
          .toList(growable: false);
      var corners = path.corners;
      if (corners.isEmpty) {
        points = _smoothPath(
          points,
          smooth,
          lockStart: path.startIsJunction,
          lockEnd: path.endIsJunction,
        );
      } else if (smooth > 0) {
        // Each stretch between corners smoothed on its own, the corners
        // held where they are.
        final smoothed = <AutoLineartPoint>[];
        final at = <int>[];
        var from = 0;
        for (final to in [...corners, points.length - 1]) {
          final span = _smoothPath(
            points.sublist(from, to + 1),
            smooth,
            lockStart: from > 0 || path.startIsJunction,
            lockEnd: to < points.length - 1 || path.endIsJunction,
          );
          if (smoothed.isNotEmpty) {
            smoothed.removeLast();
            at.add(smoothed.length);
          }
          smoothed.addAll(span);
          from = to;
        }
        points = smoothed;
        corners = at;
      }
      points = _curveThrough(points, corners: corners);
      // A dot is filled at its own size, never thinner than the lines.
      final dot = path.dotRadius > 0;
      if (!dot && (!path.startIsJunction || !path.endIsJunction)) {
        // A free end is where the rough's stroke ends: the line drawn there
        // ends at it, its round end inside the point rather than half the
        // line's width past it (as thin as a tapered end is drawn, or the
        // line's own width).
        final endRadius = math.max(.35, lineWidth * (taper > 0 ? .08 : 1) * .5);
        points = _trimEnds(
          points,
          path.startIsJunction ? 0 : endRadius,
          path.endIsJunction ? 0 : endRadius,
        );
      }
      _rasterizePath(
        out,
        width,
        height,
        points,
        lineWidth: dot
            ? math.max(lineWidth, path.dotRadius * 2 * scale)
            : lineWidth,
        taperLength: dot ? 0 : taper * scale,
        taperStart: !path.startIsJunction,
        taperEnd: !path.endIsJunction,
        color: color,
      );
    }
    return out;
  }

  /// [points] with [fromStart] px cut off its start and [fromEnd] px off
  /// its end, each no more than a quarter of the line.
  static List<AutoLineartPoint> _trimEnds(
    List<AutoLineartPoint> points,
    double fromStart,
    double fromEnd,
  ) {
    final total = _lengthOf(points);
    if (total <= 1e-6) return points;
    final a = math.min(fromStart, total / 4);
    final b = total - math.min(fromEnd, total / 4);
    final out = <AutoLineartPoint>[];
    var travelled = 0.0;
    for (var i = 1; i < points.length; i++) {
      final p = points[i - 1], q = points[i];
      final step = _distance(p, q);
      final next = travelled + step;
      AutoLineartPoint at(double s) {
        final t = step <= 1e-9 ? 0.0 : ((s - travelled) / step).clamp(0.0, 1.0);
        return AutoLineartPoint(p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t);
      }

      if (out.isEmpty && next >= a) out.add(at(a));
      if (out.isNotEmpty) {
        if (next >= b) {
          out.add(at(b));
          break;
        }
        out.add(q);
      }
      travelled = next;
    }
    return out.length < 2 ? points : out;
  }

  static List<AutoLineartPoint> _smoothPath(
    List<AutoLineartPoint> points,
    double smoothing, {
    required bool lockStart,
    required bool lockEnd,
  }) {
    if (smoothing <= 0 || points.length < 3) return points;

    // Resample first so smoothing behaves similarly on diagonal and axial
    // skeleton segments. Junction/end anchors remain exact endpoints. The
    // points are taken along the curve through the line's points, not the
    // straight runs between them: a curve kept as a few points is a polygon
    // inside it, and smoothing that pulled the line in off the rough's
    // middle (a third of a pixel round a small mouth).
    var work = _resample(_curveThrough(points), 1.5);
    final passes = (1 + smoothing / 18).round().clamp(1, 7);
    final amount = (0.18 + smoothing / 100 * 0.32).clamp(0.18, 0.50);
    // Each pass moves the points towards their neighbours and then back
    // away a little more (Taubin): the wobble smooths out while a curve
    // keeps its size, instead of shrinking into the inside of its turns.
    final inflate = 1 / (.1 - 1 / amount);
    for (var pass = 0; pass < passes; pass++) {
      for (final step in [amount, inflate]) {
        final next = List<AutoLineartPoint>.from(work);
        for (var i = 1; i < work.length - 1; i++) {
          final prev = work[i - 1];
          final cur = work[i];
          final after = work[i + 1];
          final targetX = (prev.x + after.x) * 0.5;
          final targetY = (prev.y + after.y) * 0.5;
          next[i] = AutoLineartPoint(
            cur.x + (targetX - cur.x) * step,
            cur.y + (targetY - cur.y) * step,
          );
        }
        if (lockStart) next[0] = points.first;
        if (lockEnd) next[next.length - 1] = points.last;
        work = next;
      }
    }
    return work;
  }

  /// The gentlest turn [_restoreCorners] takes for a corner.
  static const _cornerMinTurn = 28 * math.pi / 180;

  /// Thinning a thick stroke cuts its corners short: the centre line of a
  /// thick V thins to a flat or rounded bottom inside the corner, and the
  /// line drawn from it came out round where the rough has a corner. Put
  /// each corner back where the rough has it, and say where it is.
  ///
  /// A corner is read off the ink's outline. Away from the corner thinning
  /// leaves the centre line alone, so each arm's centre line there (half
  /// way between its two edges) is a straight line, and the two, extended,
  /// meet near the corner. Each arm's outer edge stays straight right up to
  /// the corner, so the arms are measured again from it next to the corner
  /// (the centre line lies the arm's half width in from it): there a
  /// wavering hand has hardly strayed from the corner it drew, where the
  /// far stretches of the centre line, extended, miss it by a pixel or
  /// more. Whether the rough really turns there at a point rather than round
  /// a bend is in the ink: a pen drawn round a corner leaves ink as deep as
  /// the arms' half width along both arms' centre lines right up to where
  /// they meet (its outer edge rounds off half the pen's width from the
  /// corner, its inner edge is two straight edges meeting at a point),
  /// while ink drawn round a bend falls short of that meeting point by as
  /// much as the bend is round. A curve, whose arms are not straight and
  /// whose turn grows the farther along them it is measured, and a gentle
  /// bend are left alone.
  static ({List<AutoLineartPoint> points, List<int> corners}) _restoreCorners(
    List<AutoLineartPoint> chain,
    Float64List paper,
    int width,
    int height,
  ) {
    final none = (points: chain, corners: const <int>[]);
    final n = chain.length;
    if (n < 8) return none;
    final closed = _distance(chain.first, chain.last) < 1e-6;
    final found = _findCorners(chain, paper, width, height);
    if (!closed) {
      return found.isEmpty ? none : _withCorners(chain, found);
    }
    // A closed line's seam hides a corner there: look again with the seam
    // moved away from the corners found (half way round when none was).
    var seam = n ~/ 2;
    if (found.isNotEmpty) {
      final at = [for (final c in found) c.index]..sort();
      var widest = -1;
      for (var k = 0; k < at.length; k++) {
        final a = at[k];
        final b = k + 1 < at.length ? at[k + 1] : at.first + n - 1;
        if (b - a > widest) {
          widest = b - a;
          seam = (a + (b - a) ~/ 2) % (n - 1);
        }
      }
    }
    if (seam <= 0) return found.isEmpty ? none : _withCorners(chain, found);
    final turned = [...chain.sublist(seam), ...chain.sublist(1, seam + 1)];
    final again = _findCorners(turned, paper, width, height);
    if (again.isEmpty) return none;
    return _withCorners(turned, again);
  }

  /// [chain] with each corner's stretch (where thinning cut the corner)
  /// given way to the corner itself.
  static ({List<AutoLineartPoint> points, List<int> corners}) _withCorners(
    List<AutoLineartPoint> chain,
    List<_Corner> found,
  ) {
    final sorted = [...found]..sort((a, b) => a.from.compareTo(b.from));
    final points = <AutoLineartPoint>[];
    final corners = <int>[];
    var k = 0;
    for (final c in sorted) {
      while (k <= c.from) {
        points.add(chain[k++]);
      }
      corners.add(points.length);
      points.add(c.at);
      k = c.to;
    }
    while (k < chain.length) {
      points.add(chain[k++]);
    }
    return (points: points, corners: corners);
  }

  /// The corners along the open line [chain] (see [_restoreCorners]).
  static List<_Corner> _findCorners(
    List<AutoLineartPoint> chain,
    Float64List paper,
    int width,
    int height,
  ) {
    final n = chain.length;
    // The ink's depth at a pixel, and between pixels (its half width along a
    // line's middle, give or take half a pixel).
    double depthAtPixel(int x, int y) =>
        x < 0 || y < 0 || x >= width || y >= height ? 0 : paper[y * width + x];
    double depthAt(double x, double y) => _depthAt(paper, width, height, x, y);

    final depths = Float64List(n);
    for (var k = 0; k < n; k++) {
      depths[k] = depthAtPixel(chain[k].x.floor(), chain[k].y.floor());
    }
    final halfWidth = _select(Float64List.fromList(depths), n ~/ 2);
    final inkWidth = math.max(1.0, 2 * halfWidth - 1);
    // How much of each arm is measured, and how far round the corner
    // thinning disturbs the centre line (the sharper the corner, the
    // farther along its arms).
    final armLength = math.max(10.0, inkWidth);
    double blurFor(double turn) =>
        1 +
        inkWidth *
            (.2 + .5 * math.tan(math.min(turn.abs(), 2.8) / 2)).clamp(0.0, 3.0);
    final along = Float64List(n);
    for (var k = 1; k < n; k++) {
      along[k] = along[k - 1] + _distance(chain[k - 1], chain[k]);
    }
    final total = along[n - 1];
    if (total < 2 * (armLength + blurFor(_cornerMinTurn))) return const [];
    // The first point at or after [s] along the line, and the last at or
    // before it.
    int firstFrom(double s) {
      var lo = 0, hi = n - 1;
      while (lo < hi) {
        final mid = (lo + hi) >> 1;
        if (along[mid] < s) {
          lo = mid + 1;
        } else {
          hi = mid;
        }
      }
      return lo;
    }

    int lastTo(double s) {
      final k = firstFrom(s);
      return k < n && along[k] <= s ? k : k - 1;
    }

    // Straight lines through runs of points (least squares), from running
    // sums of the points.
    final sx = Float64List(n + 1), sy = Float64List(n + 1);
    final sxx = Float64List(n + 1), syy = Float64List(n + 1);
    final sxy = Float64List(n + 1);
    for (var k = 0; k < n; k++) {
      final p = chain[k];
      sx[k + 1] = sx[k] + p.x;
      sy[k + 1] = sy[k] + p.y;
      sxx[k + 1] = sxx[k] + p.x * p.x;
      syy[k + 1] = syy[k] + p.y * p.y;
      sxy[k + 1] = sxy[k] + p.x * p.y;
    }
    _Line? lineThrough(int from, int to) {
      final m = to - from + 1;
      if (m < 3) return null;
      final mx = (sx[to + 1] - sx[from]) / m, my = (sy[to + 1] - sy[from]) / m;
      final cxx = (sxx[to + 1] - sxx[from]) / m - mx * mx;
      final cyy = (syy[to + 1] - syy[from]) / m - my * my;
      final cxy = (sxy[to + 1] - sxy[from]) / m - mx * my;
      final angle = .5 * math.atan2(2 * cxy, cxx - cyy);
      var dx = math.cos(angle), dy = math.sin(angle);
      final ox = chain[to].x - chain[from].x, oy = chain[to].y - chain[from].y;
      if (dx * ox + dy * oy < 0) {
        dx = -dx;
        dy = -dy;
      }
      return _Line(mx, my, dx, dy, from, to);
    }

    // The arms either side of [i], measured [blur] away from it.
    ({_Line before, _Line after, double turn})? armsAt(int i, double blur) {
      final si = along[i];
      if (si - blur - armLength < 0 || si + blur + armLength > total) {
        return null;
      }
      final before = lineThrough(
        firstFrom(si - blur - armLength),
        lastTo(si - blur),
      );
      final after = lineThrough(
        firstFrom(si + blur),
        lastTo(si + blur + armLength),
      );
      if (before == null || after == null) return null;
      final turn = math.atan2(
        before.dx * after.dy - before.dy * after.dx,
        before.dx * after.dx + before.dy * after.dy,
      );
      return (before: before, after: after, turn: turn);
    }

    // Where the line may turn at a corner: a quick look first, then the
    // arms measured beyond how far a turn that sharp disturbs them.
    final firstBlur = blurFor(_cornerMinTurn);
    // The unit direction of the line through [from]..[to] as lineThrough
    // has it, worked out without trigonometry (the same give or take
    // rounding), into [dir]; false where lineThrough has none or where the
    // points all but coincide.
    final dir = Float64List(2);
    bool directionOf(int from, int to) {
      final m = to - from + 1;
      if (m < 3) return false;
      final mx = (sx[to + 1] - sx[from]) / m, my = (sy[to + 1] - sy[from]) / m;
      final a =
          (sxx[to + 1] - sxx[from]) / m -
          mx * mx -
          ((syy[to + 1] - syy[from]) / m - my * my);
      final b = 2 * ((sxy[to + 1] - sxy[from]) / m - mx * my);
      final r = math.sqrt(a * a + b * b);
      if (!(r > 1e-9)) return false;
      final c2 = a / r;
      var dx = math.sqrt(math.max(0.0, (1 + c2) / 2));
      var dy = math.sqrt(math.max(0.0, (1 - c2) / 2));
      if (b < 0 || (b == 0 && b.isNegative)) dy = -dy;
      final ox = chain[to].x - chain[from].x, oy = chain[to].y - chain[from].y;
      if (dx * ox + dy * oy < 0) {
        dx = -dx;
        dy = -dy;
      }
      dir[0] = dx;
      dir[1] = dy;
      return true;
    }

    // The quick look passes over the points whose arms turn clearly less
    // than it asks (by a margin far wider than the rounding above), with
    // the arms' ends found by walking along the line, not searching it.
    final straightOn = math.cos(_cornerMinTurn * .75 * .99);
    var inFrom = 0, inTo = 0, outFrom = 0, outTo = 0;
    int walk(int p, double s) {
      while (p < n - 1 && along[p] < s) {
        p++;
      }
      return p;
    }

    final candidates = <_Corner>[];
    for (var i = 1; i < n - 1; i++) {
      final si = along[i];
      if (si - firstBlur - armLength < 0 ||
          si + firstBlur + armLength > total) {
        continue;
      }
      inFrom = walk(inFrom, si - firstBlur - armLength);
      inTo = walk(inTo, si - firstBlur);
      outFrom = walk(outFrom, si + firstBlur);
      outTo = walk(outTo, si + firstBlur + armLength);
      final beforeTo = along[inTo] <= si - firstBlur ? inTo : inTo - 1;
      final afterTo = along[outTo] <= si + firstBlur + armLength
          ? outTo
          : outTo - 1;
      if (inFrom > beforeTo - 2 || outFrom > afterTo - 2) continue;
      if (directionOf(inFrom, beforeTo)) {
        final bx = dir[0], by = dir[1];
        if (directionOf(outFrom, afterTo) &&
            bx * dir[0] + by * dir[1] > straightOn) {
          continue;
        }
      }
      final quick = armsAt(i, firstBlur);
      if (quick == null || quick.turn.abs() < _cornerMinTurn * .75) continue;
      var blur = blurFor(quick.turn);
      var arms = armsAt(i, blur);
      if (arms == null) continue;
      blur = blurFor(arms.turn);
      arms = armsAt(i, blur);
      if (arms == null || arms.turn.abs() < _cornerMinTurn) continue;
      if (arms.turn.abs() > 172 * math.pi / 180) continue;
      final at = arms.before.meet(arms.after);
      if (at == null) continue;
      candidates.add(
        _Corner(
          index: i,
          at: at,
          turn: arms.turn,
          blur: blur,
          before: arms.before,
          after: arms.after,
          from: i,
          to: i,
        ),
      );
    }
    if (candidates.isEmpty) return const [];

    // A corner is a run of candidates: try the sharpest of each run first,
    // the one nearest the corner of those as sharp.
    final runs = <List<_Corner>>[];
    for (final c in candidates) {
      if (runs.isNotEmpty && c.index - runs.last.last.index <= 2) {
        runs.last.add(c);
      } else {
        runs.add([c]);
      }
    }
    final straightness = .6 + .04 * inkWidth;
    final depthTolerance = .6 + .06 * inkWidth;
    _Corner? confirmed(_Corner found) {
      var c = found;
      // The turn all at the corner: measured farther out along the arms it
      // is the same, where round a curve it grows.
      final farther =
          armsAt(c.index, c.blur + armLength / 2) ??
          armsAt(c.index, c.blur + armLength / 4);
      if (farther == null) {
        return null;
      }
      if ((farther.turn - c.turn).abs() >
          math.max(5 * math.pi / 180, .2 * c.turn.abs())) {
        return null;
      }
      // Each arm straight, measured on to 1.6 times its length where the
      // line goes that far: a curve bends away from its arm.
      for (final (line, outwards) in [(c.before, -1.0), (c.after, 1.0)]) {
        final reach = c.blur + armLength * 1.6;
        final from = outwards < 0
            ? firstFrom(math.max(0, along[c.index] - reach))
            : line.from;
        final to = outwards < 0
            ? line.to
            : lastTo(math.min(total, along[c.index] + reach));
        final long = lineThrough(from, to);
        if (long == null) return null;
        for (var k = from; k <= to; k++) {
          if (long.offset(chain[k]).abs() > straightness) {
            return null;
          }
        }
      }
      // The ink as deep as the arms along both arms' centre lines to the
      // corner.
      final ridge = Float64List.fromList([
        for (var k = c.before.from; k <= c.before.to; k++) depths[k],
        for (var k = c.after.from; k <= c.after.to; k++) depths[k],
      ]);
      final depth = _select(ridge, ridge.length ~/ 2);
      // The arms again from their outer edges, which stay straight right up
      // to the corner where thinning bends the centre line: the centre line
      // lies the arm's depth in from its outer edge, and measured next to
      // the corner it puts the corner where a wavering hand has it.
      final outwards = c.turn > 0 ? 1.0 : -1.0;
      final bends = [0.0, 0.0];
      _Line? edgeArm(_Line line, double away) {
        final ux = line.dx * away, uy = line.dy * away;
        final nx = line.dy * outwards, ny = -line.dx * outwards;
        final a = depth / 2;
        final near = 1.5 + .1 * inkWidth;
        var count = 0;
        var mx = 0.0, my = 0.0;
        final xs = <double>[], ys = <double>[];
        for (var t = 0; t <= armLength; t++) {
          final s = near + t;
          final qx = c.at.x + ux * s, qy = c.at.y + uy * s;
          final o = depth - a - depthAt(qx + nx * a, qy + ny * a);
          if (o.abs() > a) return null;
          final px = qx - nx * o, py = qy - ny * o;
          xs.add(px);
          ys.add(py);
          mx += px;
          my += py;
          count++;
        }
        mx /= count;
        my /= count;
        var cxx = 0.0, cyy = 0.0, cxy = 0.0;
        for (var k = 0; k < count; k++) {
          final ex = xs[k] - mx, ey = ys[k] - my;
          cxx += ex * ex;
          cyy += ey * ey;
          cxy += ex * ey;
        }
        final angle = .5 * math.atan2(2 * cxy, cxx - cyy);
        var dx = math.cos(angle), dy = math.sin(angle);
        if (dx * line.dx + dy * line.dy < 0) {
          dx = -dx;
          dy = -dy;
        }
        final fitted = _Line(mx, my, dx, dy, line.from, line.to);
        for (var k = 0; k < count; k++) {
          if (fitted.offset(AutoLineartPoint(xs[k], ys[k])).abs() >
              straightness) {
            return null;
          }
        }
        // How far the arm turns between its near and far halves.
        double headingOf(int from, int to) {
          final m = to - from;
          var hx = 0.0, hy = 0.0;
          for (var k = from; k < to; k++) {
            hx += xs[k];
            hy += ys[k];
          }
          hx /= m;
          hy /= m;
          var hxx = 0.0, hyy = 0.0, hxy = 0.0;
          for (var k = from; k < to; k++) {
            final ex = xs[k] - hx, ey = ys[k] - hy;
            hxx += ex * ex;
            hyy += ey * ey;
            hxy += ex * ey;
          }
          var angle = .5 * math.atan2(2 * hxy, hxx - hyy);
          if (math.cos(angle) * line.dx + math.sin(angle) * line.dy < 0) {
            angle += math.pi;
          }
          return angle;
        }

        final half = count ~/ 2;
        var bend = headingOf(half, count) - headingOf(0, half);
        while (bend > math.pi) {
          bend -= 2 * math.pi;
        }
        while (bend < -math.pi) {
          bend += 2 * math.pi;
        }
        bends[away < 0 ? 0 : 1] = bend * away * outwards;
        return fitted;
      }

      final edgeBefore = edgeArm(c.before, -1);
      final edgeAfter = edgeArm(c.after, 1);
      if (edgeBefore == null || edgeAfter == null) {
        return null;
      }
      final at = edgeBefore.meet(edgeAfter);
      if (at == null || _distance(at, c.at) > c.blur) {
        return null;
      }
      final turn = math.atan2(
        edgeBefore.dx * edgeAfter.dy - edgeBefore.dy * edgeAfter.dx,
        edgeBefore.dx * edgeAfter.dx + edgeBefore.dy * edgeAfter.dy,
      );
      if (turn.abs() < _cornerMinTurn || turn * c.turn <= 0) {
        return null;
      }
      // Round a curve the edges keep turning along the arms themselves, a
      // good part of the turn between them; at a corner they run straight.
      // A shaky hand round a curve can bend one arm the other way, so that
      // the two cancel: the arms of a corner, shaky or not, bend no more
      // than about a seventh of the turn each.
      if (bends[0] + bends[1] > .3 * turn.abs() ||
          bends[0].abs() + bends[1].abs() > .4 * turn.abs()) {
        return null;
      }
      c = _Corner(
        index: c.index,
        at: at,
        turn: turn,
        blur: c.blur,
        before: c.before,
        after: c.after,
        from: c.from,
        to: c.to,
      );
      if (_distance(c.at, chain[c.index]) > c.blur + 1) {
        return null;
      }
      // A corner the hand rounded off by up to a quarter of the pen still
      // reads as one: the arms then meet that rounding times
      // sec(turn / 2) - 1 out from the ink's ridge. Turned further than
      // 135 degrees the arms run together well past the pen's width and
      // their meeting point is no longer to be trusted out of the ink.
      final shallowest =
          depth -
          (c.turn.abs() > .75 * math.pi
              ? depthTolerance
              : math.max(
                  depthTolerance,
                  depth / 2 * math.min(1.0, 1 / math.cos(c.turn.abs() / 2) - 1),
                ));
      for (final (line, end) in [
        (c.before, chain[c.before.to]),
        (c.after, chain[c.after.from]),
      ]) {
        final reach = _distance(c.at, end);
        final steps = reach.ceil();
        final ux = (end.x - c.at.x) / math.max(reach, 1e-9);
        final uy = (end.y - c.at.y) / math.max(reach, 1e-9);
        // The arm's measured end lies before the corner on the arm in, and
        // after it on the arm out.
        final ahead = ux * line.dx + uy * line.dy;
        if (identical(line, c.before) ? ahead >= 0 : ahead <= 0) {
          return null;
        }
        for (var t = 0; t <= steps; t++) {
          final d = math.min(t.toDouble(), reach);
          if (depthAt(c.at.x + ux * d, c.at.y + uy * d) < shallowest) {
            return null;
          }
        }
      }
      // The stretch thinning disturbed: from the last point on the arm in
      // to the first on the arm out.
      var from = c.before.to;
      while (from > c.before.from &&
          c.before.offset(chain[from]).abs() > straightness) {
        from--;
      }
      for (var k = c.before.to; k < c.index; k++) {
        if (c.before.offset(chain[k]).abs() > straightness ||
            c.before.alongFrom(c.at, chain[k]) > -.5) {
          break;
        }
        from = k;
      }
      var to = c.after.from;
      while (to < c.after.to &&
          c.after.offset(chain[to]).abs() > straightness) {
        to++;
      }
      for (var k = c.after.from; k > c.index; k--) {
        if (c.after.offset(chain[k]).abs() > straightness ||
            c.after.alongFrom(c.at, chain[k]) < .5) {
          break;
        }
        to = k;
      }
      if (from >= to) {
        return null;
      }
      return _Corner(
        index: c.index,
        at: c.at,
        turn: c.turn,
        blur: c.blur,
        before: c.before,
        after: c.after,
        from: from,
        to: to,
      );
    }

    final corners = <_Corner>[];
    for (final run in runs) {
      final sharpest = run.fold(0.0, (m, c) => math.max(m, c.turn.abs()));
      final order = [...run]
        ..sort((a, b) {
          final aSharp = a.turn.abs() >= sharpest - 2 * math.pi / 180;
          final bSharp = b.turn.abs() >= sharpest - 2 * math.pi / 180;
          if (aSharp != bSharp) return aSharp ? -1 : 1;
          return _distance(
            a.at,
            chain[a.index],
          ).compareTo(_distance(b.at, chain[b.index]));
        });
      for (final c in order.take(3)) {
        final kept = confirmed(c);
        if (kept != null) {
          corners.add(kept);
          break;
        }
      }
    }
    // Two corners whose stretches overlap: the sharper one.
    corners.sort((a, b) => b.turn.abs().compareTo(a.turn.abs()));
    final taken = <_Corner>[];
    for (final c in corners) {
      if (taken.any((t) => c.from < t.to && t.from < c.to)) continue;
      taken.add(c);
    }
    return taken;
  }

  /// A smooth curve through the control points (Catmull-Rom), so a circle
  /// with few controls stays round instead of becoming a polygon; at a sharp
  /// corner the curve keeps the corner.
  static List<AutoLineartPoint> _curveThrough(
    List<AutoLineartPoint> points, {
    List<int> corners = const [],
  }) {
    final n = points.length;
    if (n < 3) return points;
    final closed = _distance(points.first, points.last) < 1e-6;
    // The points either side of [k]; round the seam of a closed line.
    AutoLineartPoint before(int k) =>
        k > 0 ? points[k - 1] : (closed ? points[n - 2] : points[k]);
    AutoLineartPoint after(int k) =>
        k < n - 1 ? points[k + 1] : (closed ? points[1] : points[k]);
    bool corner(int k) {
      if (!closed && (k <= 0 || k >= n - 1)) return true;
      if (corners.contains(k)) return true;
      final a = before(k), b = points[k], c = after(k);
      final ux = b.x - a.x, uy = b.y - a.y, vx = c.x - b.x, vy = c.y - b.y;
      final lu = math.sqrt(ux * ux + uy * uy),
          lv = math.sqrt(vx * vx + vy * vy);
      if (lu == 0 || lv == 0) return true;
      return (ux * vx + uy * vy) / (lu * lv) < 0.5;
    }

    // Tangents per unit of the segment they shape: one-sided at a corner
    // and at the ends of an open line; elsewhere along the chord through the
    // neighbours, in proportion to this segment's share of the two, so a
    // short segment next to a long one does not overshoot.
    (double, double) smooth(int k, double share) {
      final a = before(k), c = after(k);
      return ((c.x - a.x) * share, (c.y - a.y) * share);
    }

    (double, double) tangentIn(int k) {
      final a = before(k), b = points[k];
      if (corner(k)) return (b.x - a.x, b.y - a.y);
      final lin = _distance(a, b), lout = _distance(b, after(k));
      return smooth(k, lin / (lin + lout));
    }

    (double, double) tangentOut(int k) {
      final b = points[k], c = after(k);
      if (corner(k)) return (c.x - b.x, c.y - b.y);
      final lin = _distance(before(k), b), lout = _distance(b, c);
      return smooth(k, lout / (lin + lout));
    }

    final out = <AutoLineartPoint>[points.first];
    for (var k = 0; k + 1 < n; k++) {
      final p0 = points[k], p1 = points[k + 1];
      final (m0x, m0y) = tangentOut(k);
      final (m1x, m1y) = tangentIn(k + 1);
      final steps = math.max(1, (_distance(p0, p1) / 1.5).ceil());
      for (var j = 1; j <= steps; j++) {
        final t = j / steps;
        final t2 = t * t, t3 = t2 * t;
        final h00 = 2 * t3 - 3 * t2 + 1;
        final h10 = t3 - 2 * t2 + t;
        final h01 = -2 * t3 + 3 * t2;
        final h11 = t3 - t2;
        out.add(
          AutoLineartPoint(
            h00 * p0.x + h10 * m0x + h01 * p1.x + h11 * m1x,
            h00 * p0.y + h10 * m0y + h01 * p1.y + h11 * m1y,
          ),
        );
      }
    }
    return out;
  }

  static double _distance(AutoLineartPoint a, AutoLineartPoint b) {
    final dx = b.x - a.x, dy = b.y - a.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// The point a fraction [t] (0..1) of the way along [points] by length.
  static AutoLineartPoint _pointAlong(List<AutoLineartPoint> points, double t) {
    if (points.length == 1) return points.first;
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += _distance(points[i - 1], points[i]);
    }
    var target = t.clamp(0.0, 1.0) * total;
    for (var i = 1; i < points.length; i++) {
      final seg = _distance(points[i - 1], points[i]);
      if (target <= seg || i == points.length - 1) {
        final f = seg <= 1e-9 ? 0.0 : (target / seg).clamp(0.0, 1.0);
        final a = points[i - 1], b = points[i];
        return AutoLineartPoint(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f);
      }
      target -= seg;
    }
    return points.last;
  }

  /// [points] with at most [keepInterior] of its interior points left: the
  /// ones whose removal would change the line least go first (Visvalingam),
  /// but never one standing more than [maxDeviation] px off the line its
  /// neighbours make, so a corner (a zigzag's points) survives every level
  /// while jitter goes. The [pinned] points (indices, ascending) always
  /// stay, on top of the [keepInterior]; where they end up is returned.
  static ({List<AutoLineartPoint> points, List<int> pinned}) _keepMostTelling(
    List<AutoLineartPoint> points,
    int keepInterior, {
    required double maxDeviation,
    List<int> pinned = const [],
  }) {
    final kept = List<AutoLineartPoint>.from(points);
    final held = List<bool>.filled(points.length, false, growable: true);
    for (final i in pinned) {
      held[i] = true;
    }
    double deviation(int i) {
      final a = kept[i - 1], b = kept[i], c = kept[i + 1];
      final twiceArea = ((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y))
          .abs();
      final base = _distance(a, c);
      return base < 1e-9 ? _distance(a, b) : twiceArea / base;
    }

    while (kept.length - 2 - pinned.length > keepInterior) {
      var weakest = -1;
      var weakestDeviation = double.infinity;
      for (var i = 1; i < kept.length - 1; i++) {
        if (held[i]) continue;
        final d = deviation(i);
        if (d < weakestDeviation) {
          weakestDeviation = d;
          weakest = i;
        }
      }
      if (weakest < 0 || weakestDeviation > maxDeviation) break;
      kept.removeAt(weakest);
      held.removeAt(weakest);
    }
    // Two controls at the same place are one.
    final result = <AutoLineartPoint>[kept.first];
    final at = <int>[];
    for (var i = 1; i < kept.length; i++) {
      final p = kept[i];
      if (i < kept.length - 1 && p.x == result.last.x && p.y == result.last.y) {
        if (held[i] &&
            result.length > 1 &&
            (at.isEmpty || at.last != result.length - 1)) {
          at.add(result.length - 1);
        }
        continue;
      }
      if (held[i] && i < kept.length - 1) at.add(result.length);
      result.add(p);
    }
    return (points: result, pinned: at);
  }

  static List<AutoLineartPoint> _resample(
    List<AutoLineartPoint> points,
    double spacing,
  ) {
    if (points.length < 2) return points;
    final result = <AutoLineartPoint>[points.first];
    var carry = 0.0;
    for (var i = 1; i < points.length; i++) {
      var ax = points[i - 1].x;
      var ay = points[i - 1].y;
      final bx = points[i].x;
      final by = points[i].y;
      var dx = bx - ax;
      var dy = by - ay;
      var seg = math.sqrt(dx * dx + dy * dy);
      if (seg <= 1e-6) continue;
      while (carry + seg >= spacing) {
        final need = spacing - carry;
        final t = need / seg;
        ax += dx * t;
        ay += dy * t;
        result.add(AutoLineartPoint(ax, ay));
        dx = bx - ax;
        dy = by - ay;
        seg = math.sqrt(dx * dx + dy * dy);
        carry = 0;
        if (seg <= 1e-6) break;
      }
      carry += seg;
    }
    final last = points.last;
    if ((result.last.x - last.x).abs() > 1e-4 ||
        (result.last.y - last.y).abs() > 1e-4) {
      result.add(last);
    }
    return result;
  }

  static void _rasterizePath(
    Uint8List out,
    int width,
    int height,
    List<AutoLineartPoint> points, {
    required double lineWidth,
    required double taperLength,
    required bool taperStart,
    required bool taperEnd,
    required int color,
  }) {
    final cumulative = List<double>.filled(points.length, 0);
    for (var i = 1; i < points.length; i++) {
      final dx = points[i].x - points[i - 1].x;
      final dy = points[i].y - points[i - 1].y;
      cumulative[i] = cumulative[i - 1] + math.sqrt(dx * dx + dy * dy);
    }
    final total = cumulative.last;
    if (total <= 1e-6) return;
    // A short stroke (or a dot) keeps its full width in the middle instead
    // of tapering away to nothing.
    final tapered = math.min(taperLength, total / 3);

    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final segStart = cumulative[i - 1];
      final segEnd = cumulative[i];
      final maxRadius = lineWidth * 0.5 + 1.25;
      final minX = (math.min(a.x, b.x) - maxRadius).floor().clamp(0, width - 1);
      final maxX = (math.max(a.x, b.x) + maxRadius).ceil().clamp(0, width - 1);
      final minY = (math.min(a.y, b.y) - maxRadius).floor().clamp(
        0,
        height - 1,
      );
      final maxY = (math.max(a.y, b.y) + maxRadius).ceil().clamp(0, height - 1);
      final vx = b.x - a.x;
      final vy = b.y - a.y;
      final vv = vx * vx + vy * vy;
      if (vv <= 1e-8) continue;

      for (var y = minY; y <= maxY; y++) {
        for (var x = minX; x <= maxX; x++) {
          final px = x + 0.5;
          final py = y + 0.5;
          final t = (((px - a.x) * vx + (py - a.y) * vy) / vv).clamp(0.0, 1.0);
          final qx = a.x + vx * t;
          final qy = a.y + vy * t;
          final dx = px - qx;
          final dy = py - qy;
          final dist = math.sqrt(dx * dx + dy * dy);
          final along = segStart + (segEnd - segStart) * t;

          var widthFactor = 1.0;
          if (tapered > 0) {
            if (taperStart) {
              widthFactor = math.min(
                widthFactor,
                (along / tapered).clamp(0.08, 1.0),
              );
            }
            if (taperEnd) {
              widthFactor = math.min(
                widthFactor,
                ((total - along) / tapered).clamp(0.08, 1.0),
              );
            }
          }
          final radius = math.max(0.35, lineWidth * widthFactor * 0.5);
          // Analytic one-pixel coverage band = antialiasing. No user toggle:
          // Auto Line Art is always antialiased by design.
          final coverage = (radius + 0.5 - dist).clamp(0.0, 1.0);
          if (coverage <= 0) continue;
          final index = (y * width + x) * 4;
          final alpha = (coverage * 255).round();
          final colorAlpha = (color >> 24) & 0xFF;
          final finalAlpha = (alpha * colorAlpha / 255).round();
          if (finalAlpha > out[index + 3]) {
            // Layer pixels are premultiplied.
            out[index] = (((color >> 16) & 0xFF) * finalAlpha / 255).round();
            out[index + 1] = (((color >> 8) & 0xFF) * finalAlpha / 255).round();
            out[index + 2] = ((color & 0xFF) * finalAlpha / 255).round();
            out[index + 3] = finalAlpha;
          }
        }
      }
    }
  }

  /// Composes the reference rough at a reduced opacity under the generated
  /// line-art preview. The source layer itself is never mutated, so closing or
  /// cancelling the filter has no opacity side effects.
  static Uint8List composePreview(
    Uint8List rough,
    Uint8List line, {
    double roughOpacity = 0.4,
  }) {
    final length = math.min(rough.length, line.length);
    final out = Uint8List(length);
    final ro = roughOpacity.clamp(0.0, 1.0);
    for (var i = 0; i + 3 < length; i += 4) {
      final ra = rough[i + 3] / 255.0 * ro;
      final la = line[i + 3] / 255.0;
      final oa = la + ra * (1.0 - la);
      if (oa <= 1e-8) continue;
      double channel(int c) {
        final lr = line[i + c] / 255.0;
        final rr = rough[i + c] / 255.0;
        return (lr * la + rr * ra * (1.0 - la)) / oa;
      }

      out[i] = (channel(0) * 255).round().clamp(0, 255);
      out[i + 1] = (channel(1) * 255).round().clamp(0, 255);
      out[i + 2] = (channel(2) * 255).round().clamp(0, 255);
      out[i + 3] = (oa * 255).round().clamp(0, 255);
    }
    return out;
  }

  /// [points] with the wobble of a hand-drawn line, and the bends thinning
  /// leaves next to junctions and joins, evened out: each point moved to
  /// the average of the line around it (a Gaussian over half a line's
  /// [width]). The ends stay put, and so do corners (where the line turns
  /// 40° or more within a line's width), with the smoothing easing off
  /// towards them.
  static List<AutoLineartPoint> _evenOut(
    List<AutoLineartPoint> points,
    double width, {
    Float64List? single,
  }) {
    final dense = _resample(points, 1);
    final n = dense.length;
    if (n < 5) return points;
    final k = math.max(3, width.round());
    final sigma = math.max(1.5, width / 2);
    double turnAt(int i) {
      if (i - k < 0 || i + k >= n) return 0;
      final a = dense[i - k], b = dense[i], c = dense[i + k];
      final h1 = math.atan2(b.y - a.y, b.x - a.x);
      final h2 = math.atan2(c.y - b.y, c.x - b.x);
      return _wrapAngle(h2 - h1).abs();
    }

    final turns = [for (var i = 0; i < n; i++) turnAt(i)];
    final anchors = <int>[0];
    for (var i = 1; i < n - 1; i++) {
      if (turns[i] < 40 * math.pi / 180) continue;
      var peak = true;
      for (var o = -k; o <= k && peak; o++) {
        final j = i + o;
        if (j <= 0 || j >= n - 1 || j == i) continue;
        if (turns[j] > turns[i] || (turns[j] == turns[i] && j < i)) {
          peak = false;
        }
      }
      if (peak) anchors.add(i);
    }
    anchors.add(n - 1);
    final reach = (sigma * 2).ceil();
    final weights = Float64List(2 * reach + 1);
    for (var o = -reach; o <= reach; o++) {
      weights[o + reach] = math.exp(-o * o / (2 * sigma * sigma));
    }
    final xs = Float64List(n), ys = Float64List(n);
    for (var i = 0; i < n; i++) {
      xs[i] = dense[i].x;
      ys[i] = dense[i].y;
    }
    // One Gaussian pass between the anchors, easing to nothing at them.
    void blur(Float64List x, Float64List y, Float64List toX, Float64List toY) {
      for (var a = 0; a + 1 < anchors.length; a++) {
        final from = anchors[a], to = anchors[a + 1];
        for (var i = from; i < to; i++) {
          final ease = (math.min(i - from, to - i) / (sigma * 2)).clamp(
            0.0,
            1.0,
          );
          if (ease == 0) {
            toX[i] = x[i];
            toY[i] = y[i];
            continue;
          }
          var sx = 0.0, sy = 0.0, total = 0.0;
          final lo = math.max(from, i - reach), hi = math.min(to, i + reach);
          for (var j = lo; j <= hi; j++) {
            final w = weights[j - i + reach];
            sx += x[j] * w;
            sy += y[j] * w;
            total += w;
          }
          toX[i] = x[i] + (sx / total - x[i]) * ease;
          toY[i] = y[i] + (sy / total - y[i]) * ease;
        }
      }
      toX[n - 1] = x[n - 1];
      toY[n - 1] = y[n - 1];
    }

    // Blurring a curve also pulls it in towards the inside of each turn
    // (a circle of radius r by r·(1 − e^(−σ²/2r²)), well over half a pixel
    // round a small mouth): blurred twice, and the second blur's pull
    // added back to the first, the line keeps the rough's curves where
    // they are and only loses the wobble. Only down one stroke of its own
    // ([single], one per point of [points]) as far as the blur reaches:
    // where strokes merge or cross the line was laid from their
    // outlines, and the pull added back there would bend the lines
    // meeting at a merge in sooner.
    final onceX = Float64List(n), onceY = Float64List(n);
    blur(xs, ys, onceX, onceY);
    final twiceX = Float64List(n), twiceY = Float64List(n);
    blur(onceX, onceY, twiceX, twiceY);
    final keep = Float64List(n)..fillRange(0, n, 1);
    if (single != null && single.length == points.length) {
      // [dense] lies one px apart along [points]: each takes the share
      // of the input points it lies between.
      var at = 0.0;
      var k = 0;
      for (var i = 1; i < points.length && k < n; i++) {
        final length = _distance(points[i - 1], points[i]);
        if (length <= 1e-6) continue;
        while (k < n - 1 && k <= at + length) {
          final t = ((k - at) / length).clamp(0.0, 1.0);
          keep[k] = single[i - 1] + (single[i] - single[i - 1]) * t;
          k++;
        }
        at += length;
      }
      keep[n - 1] = single.last;
      // The pull at a point comes from the blur's whole reach round it.
      final spread = Float64List(n);
      for (var i = 0; i < n; i++) {
        var least = keep[i];
        final lo = math.max(0, i - reach), hi = math.min(n - 1, i + reach);
        for (var j = lo; j <= hi && least > 0; j++) {
          if (keep[j] < least) least = keep[j];
        }
        spread[i] = least;
      }
      keep.setAll(0, spread);
    }
    return [
      for (var i = 0; i < n; i++)
        AutoLineartPoint(
          onceX[i] + (onceX[i] - twiceX[i]) * keep[i],
          onceY[i] + (onceY[i] - twiceY[i]) * keep[i],
        ),
    ];
  }

  /// [points] thinned to those that keep its shape within [tolerance] px
  /// (Douglas–Peucker).
  static List<AutoLineartPoint> _keepShape(
    List<AutoLineartPoint> points,
    double tolerance,
  ) {
    if (points.length < 3) return points;
    final keep = List<bool>.filled(points.length, false)
      ..[0] = true
      ..[points.length - 1] = true;
    final stack = <(int, int)>[(0, points.length - 1)];
    while (stack.isNotEmpty) {
      final (a, b) = stack.removeLast();
      if (b - a < 2) continue;
      final pa = points[a], pb = points[b];
      final dx = pb.x - pa.x, dy = pb.y - pa.y;
      final length = math.sqrt(dx * dx + dy * dy);
      var worst = -1.0;
      var at = -1;
      for (var i = a + 1; i < b; i++) {
        final p = points[i];
        final d = length < 1e-9
            ? _distance(p, pa)
            : ((p.x - pa.x) * dy - (p.y - pa.y) * dx).abs() / length;
        if (d > worst) {
          worst = d;
          at = i;
        }
      }
      if (worst > tolerance) {
        keep[at] = true;
        stack
          ..add((a, at))
          ..add((at, b));
      }
    }
    return [
      for (var i = 0; i < points.length; i++)
        if (keep[i]) points[i],
    ];
  }

  static List<_RawPath> _traceSkeleton(
    Uint8List skeleton,
    int width,
    int height,
  ) {
    bool on(int x, int y) =>
        x >= 0 &&
        y >= 0 &&
        x < width &&
        y < height &&
        skeleton[y * width + x] != 0;

    final degrees = Int8List(width * height);
    final anchors = <int>{};
    for (var i = 0; i < skeleton.length; i++) {
      if (skeleton[i] == 0) continue;
      final d = _branchDegree(skeleton, width, height, i % width, i ~/ width);
      degrees[i] = d;
      if (d != 2) anchors.add(i);
    }

    // A junction is often a small knot of junction pixels: treat each knot
    // as one point (its middle), so its pixels are not joined to each other
    // by a mesh of tiny paths, and the lines meeting there meet at one place.
    final knot = Int32List(width * height)..fillRange(0, width * height, -1);
    final knotMiddles = <AutoLineartPoint>[];
    for (final start in anchors) {
      if (degrees[start] < 3 || knot[start] != -1) continue;
      final id = knotMiddles.length;
      final members = <int>[start];
      knot[start] = id;
      for (var head = 0; head < members.length; head++) {
        final p = members[head];
        final x = p % width, y = p ~/ width;
        for (final (dx, dy) in _neighbors) {
          if (!on(x + dx, y + dy)) continue;
          final q = (y + dy) * width + x + dx;
          if (degrees[q] >= 3 && knot[q] == -1) {
            knot[q] = id;
            members.add(q);
          }
        }
      }
      var sx = 0.0, sy = 0.0;
      for (final p in members) {
        sx += p % width + 0.5;
        sy += p ~/ width + 0.5;
      }
      knotMiddles.add(
        AutoLineartPoint(sx / members.length, sy / members.length),
      );
    }

    final usedEdges = <int>{};
    int edgeKey(int a, int b) {
      final lo = math.min(a, b);
      final hi = math.max(a, b);
      return lo * (width * height) + hi;
    }

    List<int> neighborsOf(int index) {
      final x = index % width;
      final y = index ~/ width;
      final result = <int>[];
      for (final (dx, dy) in _neighbors) {
        final nx = x + dx;
        final ny = y + dy;
        if (nx < 0 || nx >= width || ny < 0 || ny >= height) continue;
        final ni = ny * width + nx;
        if (skeleton[ni] != 0) result.add(ni);
      }
      return result;
    }

    final traced = Uint8List(skeleton.length);
    final paths = <_RawPath>[];
    void trace(int start, int first, Set<int> stops) {
      final ek = edgeKey(start, first);
      if (usedEdges.contains(ek)) return;
      usedEdges.add(ek);
      final chain = <int>[start, first];
      var previous = start;
      var current = first;
      while (!stops.contains(current)) {
        // Step to the next pixel along the line: not back, and not to a
        // pixel touching where we came from (the corner of a diagonal step).
        final px = previous % width, py = previous ~/ width;
        final options = neighborsOf(current).where((n) {
          if (n == previous) return false;
          if (traced[n] != 0 && !stops.contains(n)) return false;
          final nx = n % width, ny = n ~/ width;
          return (nx - px).abs() > 1 ||
              (ny - py).abs() > 1 ||
              stops.contains(n);
        }).toList();
        if (options.isEmpty) break;
        // Prefer an edge-neighbour, then the straightest continuation.
        final cx = current % width, cy = current ~/ width;
        final inX = cx - px, inY = cy - py;
        var next = options.first;
        var best = -999.0;
        for (final candidate in options) {
          final nx = candidate % width, ny = candidate ~/ width;
          final outX = nx - cx, outY = ny - cy;
          var score = (inX * outX + inY * outY).toDouble();
          if (outX == 0 || outY == 0) score += .5;
          if (stops.contains(candidate)) score += 4;
          if (score > best) {
            best = score;
            next = candidate;
          }
        }
        final nextEdge = edgeKey(current, next);
        if (usedEdges.contains(nextEdge)) break;
        usedEdges.add(nextEdge);
        traced[current] = 1;
        previous = current;
        current = next;
        chain.add(current);
        if (chain.length > skeleton.length) break;
      }
      for (final i in chain) {
        traced[i] = 1;
      }
      // Within one knot: not a line of its own.
      final sameKnot = knot[start] != -1 && knot[start] == knot[current];
      if (chain.length >= 2 && !(sameKnot && start != current)) {
        final points = chain
            .map((i) => AutoLineartPoint((i % width) + 0.5, (i ~/ width) + 0.5))
            .toList();
        if (knot[start] != -1) points[0] = knotMiddles[knot[start]];
        if (knot[current] != -1) {
          points[points.length - 1] = knotMiddles[knot[current]];
        }
        paths.add(
          _RawPath(
            points: List.unmodifiable(points),
            startIsJunction: degrees[start] >= 3 || start == current,
            endIsJunction: degrees[current] >= 3 || start == current,
          ),
        );
      }
    }

    for (final start in anchors.toList()) {
      traced[start] = 1;
      final around = neighborsOf(start);
      if (around.isEmpty) {
        // A dot (an eye, say) thins to a single pixel: keep it as a dot.
        final x = (start % width) + 0.5, y = (start ~/ width) + 0.5;
        paths.add(
          _RawPath(
            points: [
              AutoLineartPoint(x - .25, y),
              AutoLineartPoint(x + .25, y),
            ],
            startIsJunction: true,
            endIsJunction: true,
          ),
        );
        continue;
      }
      for (final first in around) {
        if (traced[first] != 0 && !anchors.contains(first)) continue;
        trace(start, first, anchors);
      }
    }
    // Closed loops (a circle that touches nothing) have no end or junction
    // to start from: start anywhere on them and go round back to it.
    for (var i = 0; i < skeleton.length; i++) {
      if (skeleton[i] == 0 || traced[i] != 0) continue;
      traced[i] = 1;
      final around = neighborsOf(i);
      if (around.isEmpty) continue;
      trace(i, around.first, {i});
    }
    return paths;
  }

  /// Where two rough lines run into each other, their ink merges into one
  /// stroke as wide as both, narrowing as they come together, and thinning
  /// leaves a Y: the two lines bend into a junction and one line runs on
  /// down the middle of the merged ink. Draw them as the rough has them
  /// instead: each line runs on along its own side of the merged ink, half
  /// the extra width out from its middle, so the two come together
  /// gradually where the ink narrows to one line's width (or end side by
  /// side where it never does).
  ///
  /// A merge is a junction of three lines where two of them come in at an
  /// acute angle from the same side and the ink at the junction is clearly
  /// wider than either of them; an ordinary fork or a line ending on
  /// another is left as it is.
  static List<_RawPath> _separateMerges(
    List<_RawPath> paths,
    Float64List paper,
    int width,
    int height,
  ) {
    if (paths.length < 3) return paths;
    double inkWidth(AutoLineartPoint p) {
      final x = p.x.floor().clamp(0, width - 1);
      final y = p.y.floor().clamp(0, height - 1);
      return math.max(1.0, 2 * paper[y * width + x] - 1);
    }

    var result = List<_RawPath>.of(paths);
    // Junctions found to be no merge, with the lines that settled it: a
    // junction whose lines are all still the same is no merge again.
    final misses = <(double, double), List<Object>>{};
    // Each merge replaces three paths (and leaves a junction that is no
    // merge); a line may meet the next merge further on, so look again
    // until nothing changes.
    for (var round = 0; round < paths.length; round++) {
      final merge = _findMerge(result, inkWidth, paper, width, height, misses);
      if (merge == null) break;
      result = merge;
    }
    return result;
  }

  /// Whether [a] and [b] hold the same objects (lines by identity, flags
  /// and coordinates by value) in the same order.
  static bool _sameObjects(List<Object> a, List<Object> b) {
    if (a.length != b.length) return false;
    for (var k = 0; k < a.length; k++) {
      final x = a[k], y = b[k];
      if (x is _RawPath ? !identical(x, y) : x != y) return false;
    }
    return true;
  }

  /// The ink's depth ([paper]) between pixels, read off the four around.
  static double _depthAt(
    Float64List paper,
    int width,
    int height,
    double x,
    double y,
  ) {
    double at(int px, int py) => px < 0 || py < 0 || px >= width || py >= height
        ? 0
        : paper[py * width + px];
    final fx = x - .5, fy = y - .5;
    final x0 = fx.floor(), y0 = fy.floor();
    final tx = fx - x0, ty = fy - y0;
    return (at(x0, y0) * (1 - tx) + at(x0 + 1, y0) * tx) * (1 - ty) +
        (at(x0, y0 + 1) * (1 - tx) + at(x0 + 1, y0 + 1) * tx) * ty;
  }

  static List<_RawPath>? _findMerge(
    List<_RawPath> paths,
    double Function(AutoLineartPoint p) inkWidth,
    Float64List paper,
    int width,
    int height,
    Map<(double, double), List<Object>> misses,
  ) {
    final ends = <(double, double), List<(int, bool)>>{};
    // Every line end marked a junction (as [_crossingArms] finds them).
    final junctionEnds = <(double, double), List<(int, bool)>>{};
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      if (path.points.isEmpty) continue;
      if (path.startIsJunction) {
        final p = path.points.first;
        (junctionEnds[(p.x, p.y)] ??= []).add((i, true));
        if (path.points.length >= 2) (ends[(p.x, p.y)] ??= []).add((i, true));
      }
      if (path.endIsJunction) {
        final p = path.points.last;
        (junctionEnds[(p.x, p.y)] ??= []).add((i, false));
        if (path.points.length >= 2) {
          (ends[(p.x, p.y)] ??= []).add((i, false));
        }
      }
    }
    for (final MapEntry(key: (jx, jy), value: meeting) in ends.entries) {
      if (meeting.length != 3) continue;
      if ({for (final (i, _) in meeting) i}.length != 3) continue;
      // What settles this junction: its three lines, and the lines at each
      // one's far end (the merged line's far junction is looked at).
      final settledBy = <Object>[
        for (final (i, atStart) in meeting) ...[paths[i], atStart],
        for (final (i, atStart) in meeting)
          ...() {
            final points = paths[i].points;
            final far = atStart ? points.last : points.first;
            return [
              far.x,
              far.y,
              for (final (j, jAtStart)
                  in junctionEnds[(far.x, far.y)] ?? const <(int, bool)>[]) ...[
                paths[j],
                jAtStart,
              ],
            ];
          }(),
      ];
      final missed = misses[(jx, jy)];
      if (missed != null && _sameObjects(missed, settledBy)) continue;
      misses[(jx, jy)] = settledBy;
      final junction = AutoLineartPoint(jx, jy);
      final across = inkWidth(junction);
      // Each line from the junction outwards.
      final lines = [
        for (final (i, atStart) in meeting)
          atStart
              ? paths[i].points
              : paths[i].points.reversed.toList(growable: false),
      ];
      // Which way each heads, a little way out (past the junction's knot).
      final headings = [
        for (final line in lines) _headingFrom(line, across * 1.5),
      ];
      if (headings.any((h) => h == null)) continue;
      // The two coming in together: the pair at the smallest angle.
      var a = 0, b = 1, c = 2;
      var best = -2.0;
      for (final (x, y, z) in const [(0, 1, 2), (0, 2, 1), (1, 2, 0)]) {
        final cos = _dot(headings[x]!, headings[y]!);
        if (cos > best) {
          best = cos;
          (a, b, c) = (x, y, z);
        }
      }
      // Acute between them, and the third leaving the other way.
      if (best < math.cos(75 * math.pi / 180)) continue;
      final bisector = _normalized(
        AutoLineartPoint(
          headings[a]!.x + headings[b]!.x,
          headings[a]!.y + headings[b]!.y,
        ),
      );
      if (bisector == null || _dot(bisector, headings[c]!) > -.5) continue;
      // One line's width: the two coming in, away from the junction.
      final widthA = _medianWidth(lines[a], across * 1.5, inkWidth);
      final widthB = _medianWidth(lines[b], across * 1.5, inkWidth);
      // Two lines of clearly different widths: a thick pen's line running
      // into a thin one, or one of them already two lines side by side (a
      // hair outline coming down just outside the head, meeting the
      // hairline at its tip). Two lines merging run on into ink at least as
      // wide as the wider of them; a band meeting a line at its tip leaves
      // the junction one line wide, and is no merge: _resolveJunctions
      // splits that band into its two lines.
      final wider = math.max(widthA, widthB);
      final narrower = math.min(widthA, widthB);
      final unequal = wider >= narrower * 1.4;
      if (unequal &&
          _medianWidth(lines[c], across * 1.5, inkWidth) < wider * .85) {
        continue;
      }
      final lineWidth = (widthA + widthB) / 2;
      if (across < lineWidth * 1.3) continue;
      final merged = lines[c];
      final count = merged.length;
      final mergedPath = paths[meeting[c].$1];
      final farIsJunction = meeting[c].$2
          ? mergedPath.endIsJunction
          : mergedPath.startIsJunction;
      // The ink where two lines run side by side is twice one line's width,
      // but round the point of a V the pen's round tip fills the notch only
      // so far: at a 150° turn the ink at the junction is about 1.6 lines
      // wide, and a shaky hand takes it under 1.4. A short free end on out
      // of the V's middle (thinning's line into the tip) needs less.
      if (across < lineWidth * 1.4 &&
          (farIsJunction || _lengthOf(merged) > lineWidth * 2)) {
        continue;
      }
      // Two lines lying over each other on to the next junction, coming
      // together only for a moment where they cross (a head's round bottom
      // under a collar line), or crossing at a slant (their shared ink a
      // short line on to a junction where two lines leave it again):
      // _resolveJunctions carries each on through the ink.
      if (farIsJunction) {
        final crossing =
            _lengthOf(merged) <= lineWidth * 9 &&
            _crossingArms(paths, meeting[c].$1, merged.last, lineWidth * 1.5);
        if (crossing || _overlapping(merged, lineWidth, inkWidth)) continue;
      }
      // Each side of the merged ink, along the line leaving it, half the
      // extra width out from its middle. Lines of different widths each
      // keep their own half width in from their own edge of the ink: the
      // wider one half the width past its own out from the middle, the
      // narrower one further, until the ink narrows to the wider line's
      // width and the narrower one is inside it.
      List<double> sideOffsets(double ownWidth) {
        final raw = [
          for (final p in merged)
            () {
              final w = inkWidth(p);
              if (!unequal) return math.max(0.0, (w - lineWidth) / 2);
              final extra = math.max(0.0, w - wider);
              return ownWidth >= wider
                  ? extra / 2
                  : extra / 2 +
                        (wider - narrower) /
                            2 *
                            math.min(1.0, extra / narrower);
            }(),
        ];
        final offsets = List<double>.generate(count, (k) {
          var sum = 0.0, n = 0;
          for (var o = -2; o <= 2; o++) {
            final i = k + o;
            if (i < 0 || i >= count) continue;
            sum += raw[i];
            n++;
          }
          return sum / n;
        });
        offsets[0] = raw[0];
        return offsets;
      }

      final offsetsA = sideOffsets(widthA);
      final offsetsB = unequal ? sideOffsets(widthB) : offsetsA;
      // Where the two have come together (the ink one line wide).
      var meet = count - 1;
      for (var k = 1; k < count; k++) {
        if (offsetsA[k] <= .5 && offsetsB[k] <= .5) {
          meet = k;
          break;
        }
      }
      // Still apart at the next junction: lines overlapping between two
      // junctions, which _resolveJunctions joins up through the ink.
      if (meet == count - 1 && farIsJunction) continue;
      AutoLineartPoint tangentAt(int k) {
        final from = merged[math.max(0, k - 2)];
        final to = merged[math.min(count - 1, k + 2)];
        return _normalized(AutoLineartPoint(to.x - from.x, to.y - from.y)) ??
            const AutoLineartPoint(1, 0);
      }

      final leaving = tangentAt(0);
      double side(AutoLineartPoint heading) =>
          leaving.x * heading.y - leaving.y * heading.x >= 0 ? 1 : -1;
      final sideA = side(headings[a]!), sideB = side(headings[b]!);
      if (sideA == sideB) continue;
      List<AutoLineartPoint> along(double sign, List<double> offsets) => [
        for (var k = 0; k <= meet; k++)
          () {
            final t = tangentAt(k);
            return AutoLineartPoint(
              merged[k].x - t.y * offsets[k] * sign,
              merged[k].y + t.x * offsets[k] * sign,
            );
          }(),
      ];
      // The incoming lines without their last bend into the junction.
      List<AutoLineartPoint>? trimmed(List<AutoLineartPoint> line) {
        final reach = (across + lineWidth) / 2;
        var from = 0;
        while (from < line.length && _distance(line[from], junction) < reach) {
          from++;
        }
        if (line.length - from < 2) return null;
        return line.sublist(from).reversed.toList(growable: false);
      }

      final inA = trimmed(lines[a]), inB = trimmed(lines[b]);
      if (inA == null || inB == null) continue;
      final together = offsetsA[meet] <= .5 && offsetsB[meet] <= .5;
      final rest = meet < count - 1;
      _RawPath incoming(
        int which,
        List<AutoLineartPoint> line,
        double sign,
        List<double> offsets,
      ) {
        final path = paths[meeting[which].$1];
        // The line's own far end keeps what it was.
        final farEnd = meeting[which].$2
            ? path.endIsJunction
            : path.startIsJunction;
        final points = [...line, ...along(sign, offsets)];
        return _RawPath(
          points: points,
          startIsJunction: farEnd,
          endIsJunction: together || rest || farIsJunction,
          tips: _RawPath.tipsAmong(points, [path]),
        );
      }

      final replaced = {for (final (i, _) in meeting) i};
      // The two coming together just where the merged ink ends: the point
      // of a V (a pen turning sharply back on itself, or two lines drawn to
      // a point), one line round it; _restoreCorners puts the point back.
      if (!farIsJunction &&
          math.max(offsetsA[meet], offsetsB[meet]) <=
              math.max(.5, lineWidth / 4) &&
          _lengthOf(merged.sublist(meet)) <= lineWidth) {
        final farA = meeting[a].$2
            ? paths[meeting[a].$1].endIsJunction
            : paths[meeting[a].$1].startIsJunction;
        final farB = meeting[b].$2
            ? paths[meeting[b].$1].endIsJunction
            : paths[meeting[b].$1].startIsJunction;
        // The point itself: the merged ink ends round the pen's tip, half a
        // line's width on from it, a little past where thinning stops.
        final end = merged.last;
        final heading = tangentAt(count - 1);
        var reach = 0.0;
        while (reach < lineWidth * 2 &&
            _depthAt(
                  paper,
                  width,
                  height,
                  end.x + heading.x * (reach + .25),
                  end.y + heading.y * (reach + .25),
                ) >
                .5) {
          reach += .25;
        }
        final tipAt = math.max(0.0, reach - lineWidth / 2);
        final tip = AutoLineartPoint(
          end.x + heading.x * tipAt,
          end.y + heading.y * tipAt,
        );
        final points = [
          ...inA,
          ...along(sideA, offsetsA),
          tip,
          ...along(sideB, offsetsB).reversed,
          ...inB.reversed,
        ];
        return [
          for (var i = 0; i < paths.length; i++)
            if (!replaced.contains(i)) paths[i],
          _RawPath(
            points: points,
            startIsJunction: farA,
            endIsJunction: farB,
            tips: [
              tip,
              ..._RawPath.tipsAmong(points, [
                paths[meeting[a].$1],
                paths[meeting[b].$1],
              ]),
            ],
          ),
        ];
      }
      return [
        for (var i = 0; i < paths.length; i++)
          if (!replaced.contains(i)) paths[i],
        incoming(a, inA, sideA, offsetsA),
        incoming(b, inB, sideB, offsetsB),
        if (rest)
          _RawPath(
            points: merged.sublist(meet),
            startIsJunction: true,
            endIsJunction: farIsJunction,
            tips: _RawPath.tipsAmong(merged.sublist(meet), [mergedPath]),
          ),
      ];
    }
    return null;
  }

  /// A line turning back round paper (a smile) whose turn a thick pen
  /// pressed into a line running across under it (a collar) has lost the
  /// turn's ink in that line's: thinning runs its two sides down as a V into
  /// the other line, and the V's point carries on to it. Lines meeting within
  /// a line's width of each other are one place; where two of the lines
  /// leaving it head off on the same side of two that run on through it,
  /// with paper between them, put the turn's course back as the rough has
  /// it: half a line in from the edge of the paper it turns round, the one
  /// edge of its ink that is left. What thinning ran from the V's point to
  /// the other line goes, and the two halves of the line running through,
  /// left meeting only each other there, are one line again, marked with
  /// the turn ([_RawPath.pressedBy]): the turn's ink lies over its edge on
  /// that side. A turn whose paper comes to a point (a corner pressed into a
  /// line) is left alone, so the corner keeps its point.
  static List<_RawPath> _unpressTurns(
    List<_RawPath> paths,
    Uint8List ink,
    Float64List paper,
    int width,
    int height,
  ) {
    if (paths.length < 4) return paths;
    // The line ends at each junction point.
    final endsAt = <(double, double), List<(int, bool)>>{};
    for (var i = 0; i < paths.length; i++) {
      final points = paths[i].points;
      if (points.length < 2) continue;
      if (paths[i].startIsJunction) {
        (endsAt[(points.first.x, points.first.y)] ??= []).add((i, true));
      }
      if (paths[i].endIsJunction) {
        (endsAt[(points.last.x, points.last.y)] ??= []).add((i, false));
      }
    }
    // Four ends at least where the lines meet: at one point, or at two
    // joined by a short line.
    var crowded = false;
    for (final ends in endsAt.values) {
      if (ends.length >= 4) {
        crowded = true;
        break;
      }
    }
    if (!crowded) {
      for (final path in paths) {
        if (!path.startIsJunction || !path.endIsJunction) continue;
        final a = path.points.first, b = path.points.last;
        if ((endsAt[(a.x, a.y)]?.length ?? 0) >= 3 &&
            (endsAt[(b.x, b.y)]?.length ?? 0) >= 3 &&
            (a.x != b.x || a.y != b.y)) {
          crowded = true;
          break;
        }
      }
    }
    if (!crowded) return paths;

    double paperAt(double x, double y) {
      final px = x.floor(), py = y.floor();
      if (px < 0 || py < 0 || px >= width || py >= height) return 0;
      return paper[py * width + px];
    }

    // One line's width, as _resolveJunctions takes it (the middle of the
    // widths along the lines, picked out without sorting them all).
    var counted = 0;
    for (final path in paths) {
      counted += math.max(0, path.points.length - 4);
    }
    if (counted == 0) return paths;
    final widths = Float64List(counted);
    counted = 0;
    for (final path in paths) {
      for (var i = 2; i + 2 < path.points.length; i++) {
        widths[counted++] = math.max(
          1.0,
          2 * paperAt(path.points[i].x, path.points[i].y) - 1,
        );
      }
    }
    final line = math.max(2.0, _select(widths, widths.length ~/ 2));

    // The places: junction points joined by a line shorter than one line's
    // width, both met by other lines too.
    final places = endsAt.keys.toList(growable: false);
    final placeOf = {for (var k = 0; k < places.length; k++) places[k]: k};
    final parent = List<int>.generate(places.length, (k) => k);
    int find(int a) {
      while (parent[a] != a) {
        parent[a] = parent[parent[a]];
        a = parent[a];
      }
      return a;
    }

    final inside = <int>{};
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      if (!path.startIsJunction || !path.endIsJunction) continue;
      if (path.points.length < 2) continue;
      final a = placeOf[(path.points.first.x, path.points.first.y)]!;
      final b = placeOf[(path.points.last.x, path.points.last.y)]!;
      if (a == b) continue;
      if (endsAt[places[a]]!.length < 2 || endsAt[places[b]]!.length < 2) {
        continue;
      }
      if (_lengthOf(path.points) >= line) continue;
      inside.add(i);
      parent[find(a)] = find(b);
    }
    final members = <int, List<int>>{};
    for (var k = 0; k < places.length; k++) {
      (members[find(k)] ??= []).add(k);
    }

    final level = (line + 1) / 2;
    final used = <int>{};
    final replaced = <int, _RawPath>{};
    final dropped = <int>{};
    final throughs = <((int, bool), (int, bool), List<AutoLineartPoint>)>[];
    for (final group in members.values) {
      final leaving = <(int, bool)>[
        for (final k in group)
          for (final end in endsAt[places[k]]!)
            if (!inside.contains(end.$1)) end,
      ];
      if (leaving.length < 4) continue;
      final outward = [
        for (final (i, atStart) in leaving)
          atStart
              ? paths[i].points
              : paths[i].points.reversed.toList(growable: false),
      ];
      final headings = [
        for (final side in outward) _headingFrom(side, line * 1.5),
      ];
      // The two running on through it, the most nearly opposite.
      var c = -1, d = -1;
      var straightest = -.7;
      for (var x = 0; x < leaving.length; x++) {
        for (var y = x + 1; y < leaving.length; y++) {
          final hx = headings[x], hy = headings[y];
          if (hx == null || hy == null) continue;
          final cos = _dot(hx, hy);
          if (cos < straightest) {
            straightest = cos;
            c = x;
            d = y;
          }
        }
      }
      if (c < 0) continue;
      final across = _normalized(
        AutoLineartPoint(
          headings[d]!.x - headings[c]!.x,
          headings[d]!.y - headings[c]!.y,
        ),
      );
      if (across == null) continue;
      // The two leaving on one side of it, each clearly off its course.
      for (final sign in const [1.0, -1.0]) {
        final arms = <int>[
          for (var k = 0; k < leaving.length; k++)
            if (k != c &&
                k != d &&
                headings[k] != null &&
                sign *
                        (across.x * headings[k]!.y -
                            across.y * headings[k]!.x) >=
                    .5)
              k,
        ];
        if (arms.length != 2) continue;
        final (ia, atStartA) = leaving[arms[0]];
        final (ib, atStartB) = leaving[arms[1]];
        if (ia == ib || used.contains(ia) || used.contains(ib)) continue;
        final turn = _pressedTurn(
          outward[arms[0]],
          outward[arms[1]],
          headings[arms[0]]!,
          headings[arms[1]]!,
          [for (final k in group) places[k]],
          ink,
          width,
          height,
          line,
          level,
        );
        if (turn == null) continue;
        final pathA = paths[ia], pathB = paths[ib];
        used
          ..add(ia)
          ..add(ib);
        replaced[math.min(ia, ib)] = _RawPath(
          points: List.unmodifiable(turn),
          startIsJunction: atStartA
              ? pathA.endIsJunction
              : pathA.startIsJunction,
          endIsJunction: atStartB ? pathB.endIsJunction : pathB.startIsJunction,
        );
        dropped.add(math.max(ia, ib));
        throughs.add((leaving[c], leaving[d], turn));
      }
    }
    if (replaced.isEmpty) return paths;

    // What thinning ran from a V's point on into the place, left with
    // nothing else meeting it at its end there.
    var count = <(double, double), int>{};
    for (var changed = true; changed;) {
      changed = false;
      count = <(double, double), int>{};
      for (var i = 0; i < paths.length; i++) {
        if (dropped.contains(i) || replaced.containsKey(i)) continue;
        final path = paths[i];
        if (path.points.length < 2) continue;
        if (path.startIsJunction) {
          final p = path.points.first;
          count[(p.x, p.y)] = (count[(p.x, p.y)] ?? 0) + 1;
        }
        if (path.endIsJunction) {
          final p = path.points.last;
          count[(p.x, p.y)] = (count[(p.x, p.y)] ?? 0) + 1;
        }
      }
      for (final i in inside) {
        if (dropped.contains(i)) continue;
        final a = paths[i].points.first, b = paths[i].points.last;
        if ((count[(a.x, a.y)] ?? 0) < 2 || (count[(b.x, b.y)] ?? 0) < 2) {
          dropped.add(i);
          changed = true;
        }
      }
    }
    // The line running through, left meeting nothing else where the V's
    // point ran into it: one line again, as if the turn had not touched it.
    for (final ((ic, atStartC), (id, atStartD), turn) in throughs) {
      if (ic == id) continue;
      if (replaced.containsKey(ic) ||
          replaced.containsKey(id) ||
          dropped.contains(ic) ||
          dropped.contains(id)) {
        continue;
      }
      final pathC = paths[ic], pathD = paths[id];
      final atC = atStartC ? pathC.points.first : pathC.points.last;
      final atD = atStartD ? pathD.points.first : pathD.points.last;
      if (atC.x != atD.x || atC.y != atD.y || count[(atC.x, atC.y)] != 2) {
        continue;
      }
      // Thinning bent it towards the V's point there; it runs on straight
      // across instead, a point every pixel or so.
      final into = (atStartC ? pathC.points.reversed : pathC.points).toList();
      final out = (atStartD ? pathD.points : pathD.points.reversed).toList();
      var keepInto = into.length - 1, keepOut = 0;
      while (keepInto > 0 && _distance(into[keepInto - 1], atC) < line / 2) {
        keepInto--;
      }
      while (keepOut < out.length - 1 &&
          _distance(out[keepOut + 1], atC) < line / 2) {
        keepOut++;
      }
      if (keepInto > 0) keepInto--;
      if (keepOut < out.length - 1) keepOut++;
      final from = into[keepInto], to = out[keepOut];
      final steps = math.max(1, _distance(from, to).round());
      replaced[math.min(ic, id)] = _RawPath(
        points: List.unmodifiable([
          ...into.sublist(0, keepInto + 1),
          for (var k = 1; k < steps; k++)
            AutoLineartPoint(
              from.x + (to.x - from.x) * k / steps,
              from.y + (to.y - from.y) * k / steps,
            ),
          ...out.sublist(keepOut),
        ]),
        startIsJunction: atStartC ? pathC.endIsJunction : pathC.startIsJunction,
        endIsJunction: atStartD ? pathD.endIsJunction : pathD.startIsJunction,
        pressedBy: List.unmodifiable(turn),
      );
      dropped.add(math.max(ic, id));
    }
    return [
      for (var i = 0; i < paths.length; i++)
        if (replaced[i] case final turn?)
          turn
        else if (!dropped.contains(i))
          paths[i],
    ];
  }

  /// The course of a turn pressed into a line (see [_unpressTurns]): its two
  /// sides [a] and [b], each from the place where the lines meet ([at], its
  /// junction points) outwards, heading off as [headingA] and [headingB].
  /// The points from [a]'s far end round to [b]'s, or null when they turn
  /// round no paper close by, the course round it leaves the ink or runs
  /// far, or the paper comes to a point.
  static List<AutoLineartPoint>? _pressedTurn(
    List<AutoLineartPoint> a,
    List<AutoLineartPoint> b,
    AutoLineartPoint headingA,
    AutoLineartPoint headingB,
    List<(double, double)> at,
    Uint8List ink,
    int width,
    int height,
    double line,
    double level,
  ) {
    var cx = 0.0, cy = 0.0;
    for (final (x, y) in at) {
      cx += x;
      cy += y;
    }
    cx /= at.length;
    cy /= at.length;
    // The paper the turn goes round: between its two sides.
    final between = _normalized(
      AutoLineartPoint(headingA.x + headingB.x, headingA.y + headingB.y),
    );
    if (between == null) return null;
    int? seedX, seedY;
    var seedAt = 0.0;
    for (var s = 0.0; s <= line * 3; s += .5) {
      final x = (cx + between.x * s).floor(), y = (cy + between.y * s).floor();
      if (x < 0 || y < 0 || x >= width || y >= height) break;
      if (ink[y * width + x] == 0) {
        seedX = x;
        seedY = y;
        seedAt = s;
        break;
      }
    }
    if (seedX == null || seedY == null) return null;
    // A window round the place and the stretch of each side looked along
    // below, with room for the paper the course keeps to.
    final reach = (seedAt + line) * 2 + line;
    var minX = seedX + .5, maxX = seedX + .5;
    var minY = seedY + .5, maxY = seedY + .5;
    void include(double x, double y) {
      minX = math.min(minX, x);
      maxX = math.max(maxX, x);
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
    }

    for (final (x, y) in at) {
      include(x, y);
    }
    for (final side in [a, b]) {
      var along = 0.0;
      for (var k = 0; k < side.length; k++) {
        if (k > 0) along += _distance(side[k - 1], side[k]);
        if (along > reach + line * 2) break;
        include(side[k].x, side[k].y);
      }
    }
    final margin = level + 3;
    final left = math.max(0, (minX - margin).floor());
    final top = math.max(0, (minY - margin).floor());
    final w = math.min(width, (maxX + margin).ceil() + 1) - left;
    final h = math.min(height, (maxY + margin).ceil() + 1) - top;
    if (w <= 2 || h <= 2) return null;
    // The paper round the turn, and how far each pixel is from it.
    final pocket = Uint8List(w * h)..fillRange(0, w * h, 1);
    final queue = Int32List(w * h);
    var queued = 1;
    queue[0] = (seedY - top) * w + seedX - left;
    pocket[queue[0]] = 0;
    for (var head = 0; head < queued; head++) {
      final p = queue[head];
      final x = p % w, y = p ~/ w;
      for (var n = 0; n < 4; n++) {
        final nx = x + const [1, -1, 0, 0][n];
        final ny = y + const [0, 0, 1, -1][n];
        if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
        final q = ny * w + nx;
        if (pocket[q] == 0 || ink[(top + ny) * width + left + nx] != 0) {
          continue;
        }
        pocket[q] = 0;
        queue[queued++] = q;
      }
    }
    final away = _distanceToPaper(pocket, w, h);
    double awayAt(double x, double y) {
      final px = x.floor() - left, py = y.floor() - top;
      if (px < 0 || py < 0 || px >= w || py >= h) return double.infinity;
      return away[py * w + px];
    }

    // Where each side, followed out from the place, is back on that course
    // for good: on it for a line's width on (or to its end), and then two
    // line widths further on (or its end), where it heads along the course
    // too. Thinning runs each side of the V straight from the turn's ends
    // to its point, across the course and close beside it.
    int? onCourse(List<AutoLineartPoint> side) {
      final along = <double>[0];
      for (var k = 1; k < side.length; k++) {
        along.add(along.last + _distance(side[k - 1], side[k]));
      }
      bool on(int j) => (awayAt(side[j].x, side[j].y) - level).abs() <= 1;
      for (var k = 0; k < side.length && along[k] <= reach; k++) {
        var steady = true;
        for (var j = k; j < side.length && along[j] - along[k] <= line; j++) {
          if (!on(j)) {
            steady = false;
            break;
          }
        }
        if (!steady) continue;
        var cut = k;
        while (cut + 1 < side.length &&
            along[cut + 1] - along[k] <= line * 2 &&
            on(cut + 1)) {
          cut++;
        }
        return cut;
      }
      return null;
    }

    final cutA = onCourse(a), cutB = onCourse(b);
    if (cutA == null || cutB == null) return null;
    // The course: the ink pixels that far from the paper, the fewest steps
    // from one side's point to the other's.
    bool onBand(int x, int y) =>
        x >= 0 &&
        y >= 0 &&
        x < w &&
        y < h &&
        ink[(top + y) * width + left + x] != 0 &&
        (away[y * w + x] - level).abs() <= .8;
    int? nearest(AutoLineartPoint p) {
      int? best;
      var bestD = double.infinity;
      final px = p.x.floor() - left, py = p.y.floor() - top;
      for (var y = py - 2; y <= py + 2; y++) {
        for (var x = px - 2; x <= px + 2; x++) {
          if (!onBand(x, y)) continue;
          final dx = x + .5 + left - p.x, dy = y + .5 + top - p.y;
          final dd = dx * dx + dy * dy;
          if (dd < bestD) {
            bestD = dd;
            best = y * w + x;
          }
        }
      }
      return best;
    }

    final from = nearest(a[cutA]), to = nearest(b[cutB]);
    if (from == null || to == null) return null;
    final previous = Int32List(w * h)..fillRange(0, w * h, -2);
    previous[from] = -1;
    queue[0] = from;
    queued = 1;
    for (var head = 0; head < queued && previous[to] == -2; head++) {
      final p = queue[head];
      final x = p % w, y = p ~/ w;
      for (final (dx, dy) in _neighbors) {
        final nx = x + dx, ny = y + dy;
        if (!onBand(nx, ny)) continue;
        final q = ny * w + nx;
        if (previous[q] != -2) continue;
        previous[q] = p;
        queue[queued++] = q;
      }
    }
    if (previous[to] == -2) return null;
    final route = <int>[];
    for (var p = to; p != -1; p = previous[p]) {
      route.add(p);
    }
    // Not far round: about as long as the V it replaces, or a little longer.
    final direct =
        _distance(a[cutA], AutoLineartPoint(cx, cy)) +
        _distance(b[cutB], AutoLineartPoint(cx, cy));
    if (route.length > direct * 2 + line) return null;
    // Each pixel moved onto the course itself.
    final course = <AutoLineartPoint>[
      for (final p in route.reversed)
        () {
          final x = p % w, y = p ~/ w;
          double at(int ax, int ay) =>
              away[ay.clamp(0, h - 1) * w + ax.clamp(0, w - 1)];
          final gx = (at(x + 1, y) - at(x - 1, y)) / 2;
          final gy = (at(x, y + 1) - at(x, y - 1)) / 2;
          final g2 = gx * gx + gy * gy;
          var shift = g2 < 1e-9 ? 0.0 : (away[p] - level) / g2;
          final g = math.sqrt(g2);
          if (shift * g > 1) shift = 1 / g;
          if (shift * g < -1) shift = -1 / g;
          return AutoLineartPoint(
            left + x + .5 - gx * shift,
            top + y + .5 - gy * shift,
          );
        }(),
    ];
    // The paper coming to a point: the course turns round it as tightly as
    // half a line, a corner's turn, not a curve's.
    final along = <double>[0];
    for (var k = 1; k < course.length; k++) {
      along.add(along.last + _distance(course[k - 1], course[k]));
    }
    final chord = level;
    if (along.last > chord * 2) {
      AutoLineartPoint pointAt(double s) {
        var k = 1;
        while (k < along.length - 1 && along[k] < s) {
          k++;
        }
        final span = along[k] - along[k - 1];
        final t = span <= 0 ? 0.0 : ((s - along[k - 1]) / span).clamp(0.0, 1.0);
        return AutoLineartPoint(
          course[k - 1].x + (course[k].x - course[k - 1].x) * t,
          course[k - 1].y + (course[k].y - course[k - 1].y) * t,
        );
      }

      for (var s = chord; s <= along.last - chord; s += .5) {
        final p0 = pointAt(s - chord), p1 = pointAt(s), p2 = pointAt(s + chord);
        final h1 = math.atan2(p1.y - p0.y, p1.x - p0.x);
        final h2 = math.atan2(p2.y - p1.y, p2.x - p1.x);
        if (_wrapAngle(h2 - h1).abs() > .8) return null;
      }
    }
    // Joined on where each side leaves off, not back behind it.
    int closest(AutoLineartPoint p) {
      var best = 0;
      for (var k = 1; k < course.length; k++) {
        if (_distance(course[k], p) < _distance(course[best], p)) best = k;
      }
      return best;
    }

    final first = closest(a[cutA]), last = closest(b[cutB]);
    if (last - first < 2) return null;
    return [
      ...a.sublist(cutA).reversed,
      ...course.sublist(first + 1, last),
      ...b.sublist(cutB),
    ];
  }

  /// Whether path [own] only bridges across between two other lines: at
  /// each of its ends exactly two other lines, running on through the
  /// junction (more than 100° apart) and each leaving it at least 75° from
  /// [own], their headings taken [reach] px out.
  static bool _bridgesAcross(List<_RawPath> paths, int own, double reach) {
    final points = paths[own].points;
    for (final atStart in const [true, false]) {
      final junction = atStart ? points.first : points.last;
      final out = _headingFrom(
        atStart ? points : points.reversed.toList(growable: false),
        reach,
      );
      if (out == null) return false;
      final arms = _armsAt(paths, own, junction, reach);
      if (arms.length != 2 || _dot(arms[0], arms[1]) > -.17) return false;
      if (arms.any((arm) => _dot(arm, out) > .26)) return false;
    }
    return true;
  }

  /// The way each other line leaves [junction], where path [own] ends,
  /// taken [reach] px out.
  static List<AutoLineartPoint> _armsAt(
    List<_RawPath> paths,
    int own,
    AutoLineartPoint junction,
    double reach,
  ) {
    final arms = <AutoLineartPoint>[];
    for (var j = 0; j < paths.length; j++) {
      if (j == own) continue;
      final path = paths[j];
      for (final atStart in const [true, false]) {
        if (atStart ? !path.startIsJunction : !path.endIsJunction) continue;
        final end = atStart ? path.points.first : path.points.last;
        if (end.x != junction.x || end.y != junction.y) continue;
        final heading = _headingFrom(
          atStart ? path.points : path.points.reversed.toList(growable: false),
          reach,
        );
        if (heading != null) arms.add(heading);
      }
    }
    return arms;
  }

  /// Whether the other lines meet path [own]'s end at [junction] the way
  /// two lines crossing at a slant do: exactly two other lines there, each
  /// leaving away from [own] (a line running on beside [own] leaves the same
  /// way as it), their headings taken [reach] px out.
  static bool _crossingArms(
    List<_RawPath> paths,
    int own,
    AutoLineartPoint junction,
    double reach,
  ) {
    final points = paths[own].points;
    final into = _headingFrom(
      _distance(points.first, junction) < 1e-6
          ? points
          : points.reversed.toList(growable: false),
      reach,
    );
    if (into == null) return false;
    var arms = 0;
    for (var j = 0; j < paths.length; j++) {
      if (j == own) continue;
      final path = paths[j];
      for (final atStart in const [true, false]) {
        if (atStart ? !path.startIsJunction : !path.endIsJunction) continue;
        final end = atStart ? path.points.first : path.points.last;
        if (end.x != junction.x || end.y != junction.y) continue;
        final out = _headingFrom(
          atStart ? path.points : path.points.reversed.toList(growable: false),
          reach,
        );
        if (out == null || _dot(out, into) > -.3) return false;
        arms++;
      }
    }
    return arms == 2;
  }

  /// The [k]th smallest of [values] (0 the smallest), as sorting them
  /// would give; [values] is reordered.
  static double _select(Float64List values, int k) {
    var lo = 0, hi = values.length - 1;
    while (lo < hi) {
      final pivot = values[(lo + hi) >> 1];
      var i = lo, j = hi;
      while (i <= j) {
        while (values[i] < pivot) {
          i++;
        }
        while (values[j] > pivot) {
          j--;
        }
        if (i <= j) {
          final t = values[i];
          values[i] = values[j];
          values[j] = t;
          i++;
          j--;
        }
      }
      if (k <= j) {
        hi = j;
      } else if (k >= i) {
        lo = i;
      } else {
        return values[k];
      }
    }
    return values[k];
  }

  static double _lengthOf(List<AutoLineartPoint> points) {
    var length = 0.0;
    for (var k = 1; k < points.length; k++) {
      length += _distance(points[k - 1], points[k]);
    }
    return length;
  }

  /// Whether [line] (between two junctions) is two lines of [lineWidth]
  /// lying over each other: not too long, and its ink, away from the
  /// junctions, mostly clearly wider than one line.
  static bool _overlapping(
    List<AutoLineartPoint> line,
    double lineWidth,
    double Function(AutoLineartPoint p) inkWidth,
  ) {
    var length = 0.0;
    for (var k = 1; k < line.length; k++) {
      length += _distance(line[k - 1], line[k]);
    }
    if (length > lineWidth * 14) return false;
    final inner = <double>[];
    var travelled = 0.0;
    for (var k = 1; k < line.length; k++) {
      travelled += _distance(line[k - 1], line[k]);
      if (travelled >= lineWidth && travelled <= length - lineWidth) {
        inner.add(inkWidth(line[k]));
      }
    }
    if (inner.isEmpty) return false;
    inner.sort();
    return inner[inner.length ~/ 2] >= lineWidth * 1.4;
  }

  /// Where lines cross, meet or lie over each other, thinning bends each one
  /// into the junction, and where two lines overlap between two junctions
  /// it runs a single line down the middle of their ink (the bottom of a
  /// head drawn over a collar line becomes one line, the sides of the head
  /// bending into it). Resolve each junction as the rough was drawn:
  ///
  /// * A short line across a narrow neck of ink (two lines only touching)
  ///   is no line.
  /// * Where two lines run side by side in one band of ink (a hair outline
  ///   just outside the head), each gets its own line along its side of the
  ///   ink, and the lines coming into the band at both ends are carried on
  ///   along them as a whole, so that each course runs smoothest.
  /// * Each line is cut back to where the junction stops bending it.
  /// * The lines that carry on through a junction most smoothly are joined
  ///   by a smooth curve, provided the curve stays inside the ink (a collar
  ///   line straight across, a head's curve round under it, two strokes
  ///   crossing at a slant straight through their shared ink). Smoothest
  ///   means keeping both lines' course at the junction and their curve
  ///   over a few line widths beyond it, so lines that only touch stay on
  ///   their sides. The smoothest joins are taken first, each line end at
  ///   most once; a line turning back sharply (a hair outline turning into
  ///   the hairline at its tip) is joined through its corner after them.
  /// * The single middle line of two overlapping lines is dropped when the
  ///   joins account for its ink.
  /// * A line that only reaches a junction runs straight on until it meets
  ///   another line there.
  static List<_RawPath> _resolveJunctions(
    List<_RawPath> input,
    Float64List paper,
    int width,
    int height,
  ) {
    if (input.length < 2) return input;
    // Bands of two lines side by side are added as their two lines.
    final paths = List<_RawPath>.of(input);
    double paperAt(double x, double y) {
      final px = x.floor(), py = y.floor();
      if (px < 0 || py < 0 || px >= width || py >= height) return 0;
      return paper[py * width + px];
    }

    double inkWidth(AutoLineartPoint p) =>
        math.max(1.0, 2 * paperAt(p.x, p.y) - 1);
    double lengthOf(List<AutoLineartPoint> points) {
      var length = 0.0;
      for (var i = 1; i < points.length; i++) {
        length += _distance(points[i - 1], points[i]);
      }
      return length;
    }

    // One line's width: the middle of the ink widths along all the lines.
    final widths = Float64List.fromList([
      for (final path in paths)
        for (var i = 2; i + 2 < path.points.length; i++)
          inkWidth(path.points[i]),
    ]);
    if (widths.isEmpty) return input;
    final line = math.max(2.0, _select(widths, widths.length ~/ 2));

    // The junctions, as clusters: two junctions joined by a line shorter
    // than one line's width are one place.
    final ids = <(double, double), int>{};
    final parent = <int>[];
    int idOf(AutoLineartPoint p) => ids.putIfAbsent((p.x, p.y), () {
      parent.add(parent.length);
      return parent.length - 1;
    });
    int find(int a) {
      while (parent[a] != a) {
        parent[a] = parent[parent[a]];
        a = parent[a];
      }
      return a;
    }

    const keep = 0, link = 1, overlap = 2;
    final role = List<int>.filled(paths.length, keep, growable: true);
    // How many line ends meet at each junction point (a dot's two ends are
    // junctions that meet nothing).
    final meeting = <(double, double), int>{};
    for (final path in paths) {
      if (path.points.length < 2) continue;
      if (path.startIsJunction) {
        final p = path.points.first;
        meeting[(p.x, p.y)] = (meeting[(p.x, p.y)] ?? 0) + 1;
      }
      if (path.endIsJunction) {
        final p = path.points.last;
        meeting[(p.x, p.y)] = (meeting[(p.x, p.y)] ?? 0) + 1;
      }
    }
    bool meets(AutoLineartPoint p) => (meeting[(p.x, p.y)] ?? 0) >= 2;
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      if (path.points.length < 2) continue;
      if (path.startIsJunction) idOf(path.points.first);
      if (path.endIsJunction) idOf(path.points.last);
      if (!path.startIsJunction || !path.endIsJunction) continue;
      if (!meets(path.points.first) || !meets(path.points.last)) continue;
      final a = idOf(path.points.first), b = idOf(path.points.last);
      if (a == b) continue;
      final length = lengthOf(path.points);
      if (length < line) {
        role[i] = link;
        parent[find(a)] = find(b);
      }
    }
    // Two lines only touching: thinning leaves a short line across the
    // narrow neck of ink between them, clearly narrower than a line in its
    // middle (a smile's bottom brushing a collar line), or, where a thick
    // pen pressed them together, a line about one line long across from
    // one line running on to the other. No line was drawn there.
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      if (role[i] != keep || !path.startIsJunction || !path.endIsJunction) {
        continue;
      }
      if (!meets(path.points.first) || !meets(path.points.last)) continue;
      if (path.points.length < 3 || lengthOf(path.points) > line * 2) continue;
      var narrowest = double.infinity;
      for (var k = 1; k + 1 < path.points.length; k++) {
        narrowest = math.min(narrowest, inkWidth(path.points[k]));
      }
      if (narrowest <= line * .7 ||
          (lengthOf(path.points) <= line * 1.6 &&
              _bridgesAcross(paths, i, line * 1.5))) {
        role[i] = link;
      }
    }
    // Two lines lying over each other between two junctions: their ink is
    // clearly wider than one line all along.
    final partners = <(int, int)>{};
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      if (role[i] != keep || !path.startIsJunction || !path.endIsJunction) {
        continue;
      }
      if (!meets(path.points.first) || !meets(path.points.last)) continue;
      final a = find(idOf(path.points.first));
      final b = find(idOf(path.points.last));
      if (a == b) continue;
      final length = lengthOf(path.points);
      if (length > line * 14) continue;
      final inner = <double>[];
      var travelled = 0.0;
      for (var k = 1; k < path.points.length; k++) {
        travelled += _distance(path.points[k - 1], path.points[k]);
        if (travelled >= line && travelled <= length - line) {
          inner.add(inkWidth(path.points[k]));
        }
      }
      inner.sort();
      // Or the middle of two lines crossing at a slant: thinning leaves
      // their shared ink as a short line between two junctions, the two
      // other lines at each leaving away from it, its ink no wider than one
      // line across.
      final crossing =
          length <= line * 9 &&
          _crossingArms(paths, i, path.points.first, line * 1.5) &&
          _crossingArms(paths, i, path.points.last, line * 1.5);
      if (!crossing &&
          (inner.isEmpty || inner[inner.length ~/ 2] < line * 1.4)) {
        continue;
      }
      role[i] = overlap;
      partners
        ..add((a, b))
        ..add((b, a));
    }

    // A band where the two lines run side by side (a hair outline running
    // down just outside the head, a head's bottom under a collar line it
    // crosses at either end): each line on its own side, its centre half a
    // line in from that side's edge of the ink, so each keeps its course.
    // Where they cross or touch in the middle of the band the joins through
    // it are made below instead.
    final sides = <int, (int, int)>{};
    final sideClusters = <int, (int, int)>{};
    final sideHeadings = <int, (AutoLineartPoint, AutoLineartPoint)>{};
    // Two lines running into one end of [i] the way it runs (a hair outline
    // and the head's outline coming down together): they merge into it,
    // where the lines meeting a T's bar or crossing it would come in from
    // the side.
    bool fedByTwo(int i) {
      final points = paths[i].points;
      for (final atStart in const [true, false]) {
        final junction = atStart ? points.first : points.last;
        final into = _headingFrom(
          atStart ? points : points.reversed.toList(growable: false),
          line * 1.5,
        );
        if (into == null) continue;
        var feeders = 0;
        for (var j = 0; j < input.length; j++) {
          if (j == i || role[j] == link) continue;
          final other = paths[j];
          for (final otherAtStart in const [true, false]) {
            if (otherAtStart ? !other.startIsJunction : !other.endIsJunction) {
              continue;
            }
            final end = otherAtStart ? other.points.first : other.points.last;
            if (end.x != junction.x || end.y != junction.y) continue;
            final out = _headingFrom(
              otherAtStart
                  ? other.points
                  : other.points.reversed.toList(growable: false),
              line * 1.5,
            );
            if (out != null && -_dot(out, into) > .5) feeders++;
          }
        }
        if (feeders >= 2) return true;
      }
      return false;
    }

    for (var i = 0; i < input.length; i++) {
      final path = paths[i];
      if (role[i] == link || !path.startIsJunction || !path.endIsJunction) {
        continue;
      }
      if (role[i] != overlap) {
        // Not wide enough all along to be two lines over each other: two
        // lines merging, ink a little wider than one line on average.
        if (!meets(path.points.first) || !meets(path.points.last)) continue;
        if (find(idOf(path.points.first)) == find(idOf(path.points.last))) {
          continue;
        }
        final widths = [
          for (var k = 2; k + 2 < path.points.length; k++)
            inkWidth(path.points[k]),
        ]..sort();
        if (widths.isEmpty ||
            widths[widths.length ~/ 2] < line * 1.15 ||
            lengthOf(path.points) > line * 14 ||
            !fedByTwo(i)) {
          continue;
        }
      }
      final points = paths[i].points;
      final first = points.first, last = points.last;
      final inner = <int>[
        for (var k = 0; k < points.length; k++)
          if (_distance(points[k], first) >= line / 2 &&
              _distance(points[k], last) >= line / 2)
            k,
      ];
      if (inner.length < 4) continue;
      final count = inner.length;
      AutoLineartPoint tangentAt(int k) {
        final from = points[inner[math.max(0, k - 2)]];
        final to = points[inner[math.min(count - 1, k + 2)]];
        return _normalized(AutoLineartPoint(to.x - from.x, to.y - from.y)) ??
            const AutoLineartPoint(1, 0);
      }

      final normals = [
        for (var k = 0; k < count; k++)
          () {
            final t = tangentAt(k);
            return AutoLineartPoint(-t.y, t.x);
          }(),
      ];
      // Each side line's own width: that of the lines running into the band
      // on its side at either end (a thick pen's line beside a thin one's),
      // or the picture's line width where none does or they are about it.
      final sideWidths = <double, List<double>>{1: [], -1: []};
      for (final atStart in const [true, false]) {
        final junction = atStart ? first : last;
        final k = atStart ? 0 : count - 1;
        final along = tangentAt(k);
        for (var j = 0; j < input.length; j++) {
          if (j == i || role[j] == link) continue;
          final other = paths[j];
          for (final otherAtStart in const [true, false]) {
            if (otherAtStart ? !other.startIsJunction : !other.endIsJunction) {
              continue;
            }
            final end = otherAtStart ? other.points.first : other.points.last;
            if (end.x != junction.x || end.y != junction.y) continue;
            final outward = otherAtStart
                ? other.points
                : other.points.reversed.toList(growable: false);
            final out = _headingFrom(outward, line * 1.5);
            // Lines carrying on the band's way, not crossing it.
            if (out == null || _dot(out, along).abs() < .5) continue;
            final away = _alongFrom(outward, 0, line * 1.5);
            final across = _dot(
              AutoLineartPoint(away.x - junction.x, away.y - junction.y),
              normals[k],
            );
            if (across == 0) continue;
            sideWidths[across > 0 ? 1.0 : -1.0]!.add(
              _medianWidth(outward, line * 1.5, inkWidth),
            );
          }
        }
      }
      double sideWidth(double sign) {
        final widths = sideWidths[sign]!;
        if (widths.isEmpty) return line;
        final own = widths.reduce((a, b) => a + b) / widths.length;
        return (own - line).abs() > line * .2 ? own : line;
      }

      final plusWidth = sideWidth(1), minusWidth = sideWidth(-1);
      final pairWidth = (plusWidth + minusWidth) / 2;
      // How far the ink reaches to each side, across the band.
      double edge(AutoLineartPoint p, AutoLineartPoint normal) {
        var d = 0.0;
        while (d < line * 2 &&
            paperAt(p.x + normal.x * (d + .5), p.y + normal.y * (d + .5)) >=
                .5) {
          d += .5;
        }
        return d;
      }

      List<double> smoothed(List<double> raw) =>
          List<double>.generate(count, (k) {
            var sum = 0.0, n = 0;
            for (var o = -2; o <= 2; o++) {
              if (k + o < 0 || k + o >= count) continue;
              sum += raw[k + o];
              n++;
            }
            return sum / n;
          });
      // Where a turn pressed into this line lies over its ink (a smile's
      // bottom on a collar), the edge on that side is the turn's, not this
      // line's: there the line's edge runs on straight between where it
      // shows on either side.
      final pressed = paths[i].pressedBy;
      // The pixels the turn's ink lies over: within half a line (and a
      // pixel for its soft edge) of its centre line.
      var turnLeft = 0, turnTop = 0, turnWidth = 0, turnHeight = 0;
      var underTurn = Uint8List(0);
      if (pressed != null) {
        final reach = line / 2 + 1;
        var minX = double.infinity, minY = double.infinity;
        var maxX = -double.infinity, maxY = -double.infinity;
        for (final q in pressed) {
          minX = math.min(minX, q.x);
          maxX = math.max(maxX, q.x);
          minY = math.min(minY, q.y);
          maxY = math.max(maxY, q.y);
        }
        turnLeft = (minX - reach).floor();
        turnTop = (minY - reach).floor();
        turnWidth = (maxX + reach).ceil() - turnLeft + 1;
        turnHeight = (maxY + reach).ceil() - turnTop + 1;
        underTurn = Uint8List(turnWidth * turnHeight);
        for (final q in pressed) {
          final y0 = math.max(0, (q.y - reach).floor() - turnTop);
          final y1 = math.min(turnHeight - 1, (q.y + reach).ceil() - turnTop);
          final x0 = math.max(0, (q.x - reach).floor() - turnLeft);
          final x1 = math.min(turnWidth - 1, (q.x + reach).ceil() - turnLeft);
          for (var y = y0; y <= y1; y++) {
            final dy = turnTop + y + .5 - q.y;
            for (var x = x0; x <= x1; x++) {
              final dx = turnLeft + x + .5 - q.x;
              if (dx * dx + dy * dy < reach * reach) {
                underTurn[y * turnWidth + x] = 1;
              }
            }
          }
        }
      }
      bool turnOver(double x, double y) {
        final px = x.floor() - turnLeft, py = y.floor() - turnTop;
        return px >= 0 &&
            py >= 0 &&
            px < turnWidth &&
            py < turnHeight &&
            underTurn[py * turnWidth + px] != 0;
      }

      List<double> edges(double sign) {
        final ownWidth = sign > 0 ? plusWidth : minusWidth;
        final raw = <double?>[];
        for (var k = 0; k < count; k++) {
          final p = points[inner[k]];
          final normal = AutoLineartPoint(
            normals[k].x * sign,
            normals[k].y * sign,
          );
          if (pressed == null) {
            raw.add(edge(p, normal) + .5 - ownWidth / 2);
            continue;
          }
          double? reached = 0.0;
          while (reached! < line * 2) {
            final x = p.x + normal.x * (reached + .5);
            final y = p.y + normal.y * (reached + .5);
            if (paperAt(x, y) < .5) break;
            if (turnOver(x, y)) {
              reached = null;
              break;
            }
            reached += .5;
          }
          raw.add(reached == null ? null : reached + .5 - ownWidth / 2);
        }
        if (pressed == null) return [for (final e in raw) e!];
        final known = [
          for (var k = 0; k < count; k++)
            if (raw[k] != null) k,
        ];
        if (known.isEmpty) return const [];
        var next = 0;
        return [
          for (var k = 0; k < count; k++)
            () {
              if (raw[k] case final e?) return e;
              while (next < known.length && known[next] < k) {
                next++;
              }
              if (next == 0) return raw[known.first]!;
              if (next == known.length) return raw[known.last]!;
              final a = known[next - 1], b = known[next];
              return raw[a]! + (raw[b]! - raw[a]!) * (k - a) / (b - a);
            }(),
        ];
      }

      final plusEdges = edges(1), minusEdges = edges(-1);
      if (plusEdges.isEmpty || minusEdges.isEmpty) continue;
      final plus = smoothed(plusEdges);
      final minus = smoothed(minusEdges);
      // Two lines crossing at a slant (or touching) come together in the
      // middle of their shared ink and part towards both its ends: not side
      // by side. The junctions settle which way each carries on. (Lines side
      // by side may come together or cross towards one end, where one turns
      // away, and another line's ink may widen a band's ends, so those are
      // left out.)
      double separation(int k) => plus[k] + minus[k] + pairWidth - line;
      final lo = (count * .15).ceil(), hi = (count * .85).floor() - 1;
      var least = double.infinity;
      for (var k = lo; k <= hi; k++) {
        least = math.min(least, separation(k));
      }
      var from = -1, to = -1;
      for (var k = lo; k <= hi; k++) {
        if (separation(k) > least + .2) continue;
        if (from < 0) from = k;
        to = k;
      }
      var before = 0.0, after = 0.0;
      for (var k = lo; k <= hi; k++) {
        if (k < from) before = math.max(before, separation(k));
        if (k > to) after = math.max(after, separation(k));
      }
      final closest = (from + to) / 2;
      if (from >= 0 &&
          closest >= count / 3 &&
          closest <= count * 2 / 3 &&
          (least < line / 4 ||
              (least < line * .6 &&
                  before >= least * 1.3 &&
                  after >= least * 1.3))) {
        continue;
      }
      // A short band at the middle of two lines crossing (its two lines
      // never clearly part inside it): each line coming in carries on
      // straighter as the line leaving on the other side than on its own.
      if (count <= line * 2 &&
          _crossingArms(paths, i, first, line * 1.5) &&
          _crossingArms(paths, i, last, line * 1.5)) {
        final atStart = _armsAt(paths, i, first, line * 1.5);
        final atEnd = _armsAt(paths, i, last, line * 1.5);
        if (atStart.length == 2 && atEnd.length == 2) {
          final startNormal = normals[0], endNormal = normals[count - 1];
          bool plusSide(AutoLineartPoint arm, AutoLineartPoint normal) =>
              _dot(arm, normal) > 0;
          double bend(AutoLineartPoint into, AutoLineartPoint out) =>
              math.acos((-_dot(into, out)).clamp(-1.0, 1.0));
          final [s0, s1] = atStart;
          final [e0, e1] = atEnd;
          if (plusSide(s0, startNormal) != plusSide(s1, startNormal) &&
              plusSide(e0, endNormal) != plusSide(e1, endNormal)) {
            final sameSide =
                plusSide(s0, startNormal) == plusSide(e0, endNormal);
            final alongSides = sameSide
                ? bend(s0, e0) + bend(s1, e1)
                : bend(s0, e1) + bend(s1, e0);
            final across = sameSide
                ? bend(s0, e1) + bend(s1, e0)
                : bend(s0, e0) + bend(s1, e1);
            if (across < alongSides) continue;
          }
        }
      }
      // The longest part of the band that is just the two lines side by
      // side: not where another line leaves it (the ink across much wider
      // than two lines, or one side's edge suddenly moving out), nor where
      // the two come within half a line of each other (crossing or merging
      // there, their ink's edges no longer tell where each runs).
      bool clean(int k) =>
          separation(k) + line <= line * 2.5 && separation(k) >= line / 2;
      bool steady(int k, int from) =>
          (plus[k] - plus[from]).abs() <= .6 &&
          (minus[k] - minus[from]).abs() <= .6;
      var runStart = 0, runEnd = -1;
      for (var k = 0; k < count; k++) {
        if (!clean(k)) continue;
        var end = k;
        while (end + 1 < count && clean(end + 1) && steady(end + 1, end)) {
          end++;
        }
        if (end - k > runEnd - runStart) {
          runStart = k;
          runEnd = end;
        }
        k = end;
      }
      final runLength = runEnd - runStart + 1;
      // Two lines: the two centres mostly at least 1.5 px apart (they may
      // come together at an end, where they merge or cross).
      final separations = [
        for (var k = runStart; k < runStart + runLength; k++) separation(k),
      ]..sort();
      final apart =
          runLength >= 4 && separations[separations.length ~/ 2] >= 1.5;
      if (!apart) continue;
      List<AutoLineartPoint> along(List<double> offsets, double sign) => [
        for (var k = runStart; k < runStart + runLength; k++)
          AutoLineartPoint(
            points[inner[k]].x + normals[k].x * offsets[k] * sign,
            points[inner[k]].y + normals[k].y * offsets[k] * sign,
          ),
      ];

      final clusters = (find(idOf(first)), find(idOf(last)));
      final left = paths.length;
      for (final (offsets, sign) in [(plus, 1.0), (minus, -1.0)]) {
        final side = along(offsets, sign);
        paths.add(
          _RawPath(points: side, startIsJunction: true, endIsJunction: true),
        );
        role.add(keep);
        sideClusters[paths.length - 1] = clusters;
        // Each side line heads at its ends the way its own course runs
        // there.
        final towardsStart = _endHeading(side, line);
        final towardsEnd = _endHeading(side.reversed.toList(), line);
        final band = (
          AutoLineartPoint(-tangentAt(runStart).x, -tangentAt(runStart).y),
          tangentAt(runStart + runLength - 1),
        );
        sideHeadings[paths.length - 1] = (
          towardsStart ?? band.$1,
          towardsEnd ?? band.$2,
        );
      }
      sides[i] = (left, left + 1);
      role[i] = overlap;
      // Its lines are joined only at either end, not across the band.
      partners
        ..remove(clusters)
        ..remove((clusters.$2, clusters.$1));
    }

    // Each line end at a junction, cut back to where the junction stops
    // bending it, with the way it heads there.
    final ends = <_JunctionEnd>[];
    final trims = List<List<int>>.generate(
      paths.length,
      (i) => [0, paths[i].points.length - 1],
    );
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      if (role[i] != keep || path.points.length < 2) continue;
      int? cutAt(bool atStart) {
        if (atStart ? !path.startIsJunction : !path.endIsJunction) return null;
        final junction = atStart ? path.points.first : path.points.last;
        if (!meets(junction)) return null;
        final reach = inkWidth(junction) / 2 + line / 2;
        final n = path.points.length;
        var cut = 0;
        while (cut < n &&
            _distance(path.points[atStart ? cut : n - 1 - cut], junction) <
                reach) {
          cut++;
        }
        return cut;
      }

      // Both ends' cuts must leave a line between them. A short line
      // between two wide junctions (the inner side of a thin slit of
      // paper between two strokes) is shared out between its two ends in
      // proportion, so both still join on.
      final cuts = [cutAt(true), cutAt(false)];
      final room = path.points.length - 4;
      if (cuts[0] != null && cuts[1] != null && cuts[0]! + cuts[1]! > room) {
        final total = cuts[0]! + cuts[1]!;
        if (room >= 2) {
          final first = (room * cuts[0]! / total).round().clamp(1, room - 1);
          cuts[0] = first;
          cuts[1] = room - first;
        }
      }
      for (final atStart in const [true, false]) {
        final cut = cuts[atStart ? 0 : 1];
        if (cut == null) continue;
        final junction = atStart ? path.points.first : path.points.last;
        final outward = atStart
            ? path.points
            : path.points.reversed.toList(growable: false);
        final other = atStart ? trims[i][1] : outward.length - 1 - trims[i][0];
        if (cut >= other - 2) continue;
        final from = outward[cut];
        final fitted = _headingAtCut(outward, cut, line);
        if (fitted == null) continue;
        final (heading, curvature) = fitted;
        if (atStart) {
          trims[i][0] = cut;
        } else {
          trims[i][1] = outward.length - 1 - cut;
        }
        ends.add(
          _JunctionEnd(
            i,
            atStart,
            find(idOf(junction)),
            junction,
            from,
            heading,
            curvature,
          ),
        );
      }
    }
    // Each side line's ends, where it was cut from its band.
    for (final MapEntry(key: i, value: (startCluster, endCluster))
        in sideClusters.entries) {
      final points = paths[i].points;
      for (final atStart in const [true, false]) {
        final outward = atStart
            ? points
            : points.reversed.toList(growable: false);
        final (startHeading, endHeading) = sideHeadings[i]!;
        final heading = atStart ? startHeading : endHeading;
        const curvature = 0.0;
        final band = sides.entries.firstWhere(
          (e) => e.value.$1 == i || e.value.$2 == i,
        );
        final bandPoints = paths[band.key].points;
        ends.add(
          _JunctionEnd(
            i,
            atStart,
            atStart ? startCluster : endCluster,
            atStart ? bandPoints.first : bandPoints.last,
            outward.first,
            heading,
            curvature,
          ),
        );
      }
    }
    if (ends.length < 2) return input;

    // How far one end's line, run on into the junction as it was going
    // (keeping its curvature, or straight on, whichever comes closer: a
    // straight stroke's fitted curvature is mostly its pixel steps, which
    // run on across a wide junction would bend it away), misses the other
    // end: the nearest it comes, in line widths, plus how far its heading
    // there is from the other line's, in radians; the two ways averaged.
    // Lines that carry on through a junction keep their course and angle.
    double mismatch(_JunctionEnd a, _JunctionEnd b, double span) {
      double miss(_JunctionEnd from, _JunctionEnd to, {required bool bend}) {
        final want = math.atan2(-to.heading.y, -to.heading.x);
        var nearest = double.infinity, angle = 0.0;
        for (final (p, heading) in from.trajectory(
          span * 1.5 + line,
          .5,
          bend: bend,
        )) {
          final d = _distance(p, to.point);
          if (d < nearest) {
            nearest = d;
            angle = heading;
          }
        }
        return nearest / line + _wrapAngle(angle - want).abs();
      }

      return math.min(
        (miss(a, b, bend: true) + miss(b, a, bend: true)) / 2,
        (miss(a, b, bend: false) + miss(b, a, bend: false)) / 2,
      );
    }

    // A line's last [widths] line widths before the junction, from where it
    // was cut back, away from the junction.
    List<AutoLineartPoint> course(_JunctionEnd end, {double widths = 3}) {
      final points = paths[end.path].points;
      final lo = trims[end.path][0], hi = trims[end.path][1];
      final kept = points.sublist(lo, hi + 1);
      final run = end.atStart ? kept : kept.reversed.toList(growable: false);
      final out = <AutoLineartPoint>[run.first];
      var travelled = 0.0;
      for (var k = 1; k < run.length && travelled <= line * widths; k++) {
        travelled += _distance(run[k - 1], run[k]);
        out.add(run[k]);
      }
      return out;
    }

    // How far two lines joined end to end stay from one smooth curve over
    // six line widths either side of the junction, in line widths. Lines
    // that only touch (a hair outline resting on the head) and lines that
    // cross both run on smoothly at the junction itself; further out, only
    // the line that really carries on keeps the same curve (the head's
    // circle, the crossing stroke's straight line).
    double runsOn(_JunctionEnd a, _JunctionEnd b) =>
        _smoothFitError([
          ...course(a, widths: 6).reversed,
          ...course(b, widths: 6),
        ]) /
        line;

    // How well a line and a side line of a band make one smooth course
    // through the junction: a parabola fitted, in the side line's frame, to
    // the side line's first three line widths and the line's last three
    // before the junction; the root mean square of how far they stay from
    // it, in line widths. Their ends' headings are too unsteady to decide
    // it by (both lines lean together where they merge), their courses
    // either side of the junction are not.
    double offRail(_JunctionEnd from, _JunctionEnd rail) {
      final origin = rail.point, along = rail.heading;
      final samples = [
        for (final p in [...course(rail), ...course(from)])
          (
            ((p.x - origin.x) * along.x + (p.y - origin.y) * along.y) / line,
            ((p.y - origin.y) * along.x - (p.x - origin.x) * along.y) / line,
          ),
      ];
      // Least squares for v = a + b u + c u².
      final m = List<double>.filled(9, 0), r = List<double>.filled(3, 0);
      for (final (u, v) in samples) {
        final row = [1.0, u, u * u];
        for (var i = 0; i < 3; i++) {
          r[i] += row[i] * v;
          for (var j = 0; j < 3; j++) {
            m[i * 3 + j] += row[i] * row[j];
          }
        }
      }
      final fit = _solve3(m, r);
      if (fit == null) return double.infinity;
      var total = 0.0;
      for (final (u, v) in samples) {
        final off = v - (fit[0] + fit[1] * u + fit[2] * u * u);
        total += off * off;
      }
      return math.sqrt(total / samples.length);
    }

    // Junctions where side lines of two bands meet (another line touching a
    // band splits it there): the side lines carry on from band to band, so
    // there every join is weighed by how well it keeps both lines' course,
    // not settled per band.
    final bandsAt = <int, Set<int>>{};
    for (final MapEntry(key: band, value: (first, second)) in sides.entries) {
      for (final rail in [first, second]) {
        final (startCluster, endCluster) = sideClusters[rail]!;
        bandsAt.putIfAbsent(startCluster, () => {}).add(band);
        bandsAt.putIfAbsent(endCluster, () => {}).add(band);
      }
    }
    final contested = {
      for (final MapEntry(key: cluster, value: bands) in bandsAt.entries)
        if (bands.length > 1) cluster,
    };

    // The joins, the ones that keep both lines' course best first.
    final joins = <(double, int, int, List<AutoLineartPoint>)>[];
    // Lines carrying on along a side line of a band, settled per junction.
    final railJoins = <(double, int, int, List<AutoLineartPoint>)>[];
    for (var a = 0; a < ends.length; a++) {
      for (var b = a + 1; b < ends.length; b++) {
        final ea = ends[a], eb = ends[b];
        if (ea.cluster != eb.cluster &&
            !partners.contains((ea.cluster, eb.cluster))) {
          continue;
        }
        final span = _distance(ea.point, eb.point);
        if (span > line * 14) continue;
        final curve = _junctionCurve(ea, eb, span);
        // Inside the ink all the way.
        if (curve.any((p) => paperAt(p.x, p.y) < 1)) continue;
        var turn = 0.0;
        var heading = math.atan2(ea.heading.y, ea.heading.x);
        final through = [ea.point, ...curve, eb.point];
        for (var k = 1; k < through.length; k++) {
          final dx = through[k].x - through[k - 1].x;
          final dy = through[k].y - through[k - 1].y;
          if (dx * dx + dy * dy < 1e-6) continue;
          final next = math.atan2(dy, dx);
          turn += _wrapAngle(next - heading).abs();
          heading = next;
        }
        turn += _wrapAngle(
          math.atan2(-eb.heading.y, -eb.heading.x) - heading,
        ).abs();
        if (turn <= 110 * math.pi / 180) {
          final aSide = sideClusters.containsKey(ea.path);
          final bSide = sideClusters.containsKey(eb.path);
          if (aSide != bSide &&
              ea.cluster == eb.cluster &&
              !contested.contains(ea.cluster)) {
            railJoins.add((
              aSide ? offRail(eb, ea) : offRail(ea, eb),
              a,
              b,
              curve,
            ));
            continue;
          }
          final cost = aSide == bSide || contested.contains(ea.cluster)
              ? mismatch(ea, eb, span) + 15 * runsOn(ea, eb)
              : aSide
              ? offRail(eb, ea)
              : offRail(ea, eb);
          joins.add((cost + span * 1e-4, a, b, curve));
        }
      }
    }
    // A line that turns sharply in the junction (a hair outline running
    // down beside the head and turning back into the hairline at its tip):
    // both ends run straight on to where they meet, inside the ink. Taken
    // after the smooth joins, for the ends they leave.
    for (var a = 0; a < ends.length; a++) {
      for (var b = a + 1; b < ends.length; b++) {
        final ea = ends[a], eb = ends[b];
        if (ea.cluster != eb.cluster &&
            !partners.contains((ea.cluster, eb.cluster))) {
          continue;
        }
        // A side line's heading at its end is only as good as the few
        // pixels of the band left there: it may turn a little to meet the
        // other line inside the ink.
        final aSide = sideClusters.containsKey(ea.path);
        final bSide = sideClusters.containsKey(eb.path);
        (double, List<AutoLineartPoint>)? corner;
        for (final degrees
            in aSide || bSide
                ? const [0, 5, -5, 10, -10, 15, -15, 20, -20]
                : const [0]) {
          final angle = degrees * math.pi / 180;
          corner = _cornerJoin(
            aSide ? ea.turned(angle) : ea,
            bSide && !aSide ? eb.turned(angle) : eb,
            line,
            paperAt,
          );
          if (corner != null) break;
        }
        if (corner == null) continue;
        joins.add((1000 + corner.$1, a, b, corner.$2));
      }
    }
    joins.sort((x, y) => x.$1.compareTo(y.$1));
    final joined = <int, (int, List<AutoLineartPoint>)>{};
    // Each band's side lines are carried on at both its ends together: the
    // lines in and out are paired with the side lines so that each course
    // through the band (the line in, the side line, the line out) runs
    // smoothest. One line taking a side line greedily can leave another
    // only the wrong one, and the two cross in the band; and where two lines
    // come together so closely that either could carry on along either
    // side line (a hair outline coming down onto the head's outline), the
    // lines at the band's other end tell them apart.
    for (final MapEntry(value: (first, second)) in sides.entries) {
      final rails = [first, second];
      // The joins open to a side line's end: the line's end, the side
      // line's end, and the join from the one to the other.
      List<(int, int, List<AutoLineartPoint>)> optionsAt(
        int rail,
        bool atStart,
      ) => [
        for (final (_, a, b, curve) in railJoins)
          if (joined.containsKey(a) || joined.containsKey(b))
            ...const <(int, int, List<AutoLineartPoint>)>[]
          else if (ends[b].path == rail && ends[b].atStart == atStart)
            (a, b, curve)
          else if (ends[a].path == rail && ends[a].atStart == atStart)
            (b, a, curve.reversed.toList(growable: false)),
      ];
      // Every way to pair the lines at one end of the band with its two
      // side lines (or leave a side line's end without one).
      List<List<(int, int, List<AutoLineartPoint>)?>> pairings(bool atStart) {
        final options = [for (final rail in rails) optionsAt(rail, atStart)];
        return [
          for (final x in [null, ...options[0]])
            for (final y in [null, ...options[1]])
              if (x == null || y == null || x.$1 != y.$1) [x, y],
        ];
      }

      final intos = pairings(true), outs = pairings(false);
      if (intos.length * outs.length > 4096) continue;
      var best = const <(int, int, List<AutoLineartPoint>)>[];
      var bestScore = double.infinity;
      for (final into in intos) {
        for (final out in outs) {
          var score = 0.0;
          for (var r = 0; r < 2; r++) {
            final points = [
              if (into[r] case final join?) ...course(ends[join.$1]).reversed,
              ...paths[rails[r]].points,
              if (out[r] case final join?) ...course(ends[join.$1]),
            ];
            // Pairs made count against the cost, so more lines carried on
            // wins over leaving one out to save a little.
            score +=
                _smoothFitError(points) / line -
                2.0 * ((into[r] == null ? 0 : 1) + (out[r] == null ? 0 : 1));
          }
          if (score < bestScore) {
            bestScore = score;
            best = [...into.nonNulls, ...out.nonNulls];
          }
        }
      }
      for (final (a, b, curve) in best) {
        joined[a] = (b, curve);
        joined[b] = (a, curve.reversed.toList(growable: false));
      }
    }
    for (final (_, a, b, curve) in joins) {
      if (joined.containsKey(a) || joined.containsKey(b)) continue;
      joined[a] = (b, curve);
      joined[b] = (a, curve.reversed.toList(growable: false));
    }

    // The middle line of overlapping lines goes only when the joins run
    // through its ink.
    _PointGrid? through;
    for (var i = 0; i < paths.length; i++) {
      if (role[i] != overlap || sides.containsKey(i)) continue;
      through ??= _PointGrid([for (final j in joined.values) ...j.$2]);
      var covered = 0;
      for (final p in paths[i].points) {
        final reach = inkWidth(p) / 2 + 1;
        if (through.any(p, reach, (q) => _distance(p, q) <= reach)) covered++;
      }
      if (covered < paths[i].points.length * .8) role[i] = keep;
    }

    // A line end left over runs straight on until it meets another line.
    final others = _PointGrid([
      for (final j in joined.values) ...j.$2,
      for (var i = 0; i < paths.length; i++)
        if (role[i] == keep)
          for (var k = trims[i][0]; k <= trims[i][1]; k++) paths[i].points[k],
    ]);
    final ownPoints = <int, Set<AutoLineartPoint>>{};
    final extended = <int, List<AutoLineartPoint>>{};
    for (var e = 0; e < ends.length; e++) {
      if (joined.containsKey(e)) continue;
      final end = ends[e];
      final reach = _distance(end.point, end.junction) * 2.5 + 1;
      final own = ownPoints[end.path] ??= Set<AutoLineartPoint>.identity()
        ..addAll(paths[end.path].points);
      AutoLineartPoint? meets;
      for (var step = 1.0; step <= reach && meets == null; step += .5) {
        final q = AutoLineartPoint(
          end.point.x + end.heading.x * step,
          end.point.y + end.heading.y * step,
        );
        if (paperAt(q.x, q.y) < 1) break;
        if (others.any(
          q,
          .75,
          (o) => _distance(o, q) <= .75 && !own.contains(o),
        )) {
          meets = q;
        }
      }
      extended[e] = [meets ?? end.junction];
    }

    // Each line, cut back, joined end to end with its joins.
    final pieceEnds = <(int, bool), int>{
      for (var e = 0; e < ends.length; e++) (ends[e].path, ends[e].atStart): e,
    };
    List<AutoLineartPoint> piece(int i, bool forward) {
      final points = paths[i].points.sublist(trims[i][0], trims[i][1] + 1);
      final startEnd = pieceEnds[(i, true)];
      final endEnd = pieceEnds[(i, false)];
      final full = [
        if (startEnd != null && extended.containsKey(startEnd))
          ...extended[startEnd]!.reversed,
        ...points,
        if (endEnd != null && extended.containsKey(endEnd))
          ...extended[endEnd]!,
      ];
      return forward ? full : full.reversed.toList(growable: false);
    }

    bool flagOf(int i, bool atStart) {
      final e = pieceEnds[(i, atStart)];
      // A line end cut back at a junction meets another line there.
      if (e != null) return true;
      return atStart ? paths[i].startIsJunction : paths[i].endIsJunction;
    }

    int? joinAt(int i, bool atStart) => pieceEnds[(i, atStart)] == null
        ? null
        : joined[pieceEnds[(i, atStart)]!]?.$1;

    final result = <_RawPath>[];
    final visited = List<bool>.filled(paths.length, false);
    void walk(int first, bool forward) {
      final points = <AutoLineartPoint>[];
      var current = first;
      var ahead = forward;
      final startFlag = flagOf(first, forward);
      var endFlag = true;
      while (true) {
        visited[current] = true;
        points.addAll(piece(current, ahead));
        final exitAtStart = !ahead;
        final e = pieceEnds[(current, exitAtStart)];
        final next = e == null ? null : joined[e];
        if (next == null) {
          endFlag = flagOf(current, exitAtStart);
          break;
        }
        final target = ends[next.$1];
        points.addAll(next.$2);
        if (visited[target.path]) {
          // Round to where the line began: a closed loop.
          points.add(points.first);
          break;
        }
        current = target.path;
        ahead = target.atStart;
      }
      if (points.length >= 2) {
        result.add(
          _RawPath(
            points: List.unmodifiable(points),
            startIsJunction: startFlag,
            endIsJunction: endFlag,
            tips: _RawPath.tipsAmong(points, [
              for (var i = 0; i < paths.length; i++)
                if (visited[i] && paths[i].tips.isNotEmpty) paths[i],
            ]),
          ),
        );
      }
    }

    for (var i = 0; i < paths.length; i++) {
      if (visited[i] || role[i] != keep) continue;
      if (joinAt(i, true) == null) {
        walk(i, true);
      } else if (joinAt(i, false) == null) {
        walk(i, false);
      }
    }
    // What is left are closed loops of joined lines.
    for (var i = 0; i < paths.length; i++) {
      if (visited[i] || role[i] != keep) continue;
      walk(i, true);
    }
    return result;
  }

  /// Where [a] and [b], each run on from its cut-back point the way it was
  /// going into the junction (keeping its curvature), meet: how far the
  /// line turns there and the points from one end to the other through
  /// that corner (not the ends themselves). Null when they do not meet
  /// within a few line [width]s, the way there leaves the ink, or the
  /// corner is sharper than 15°.
  static (double, List<AutoLineartPoint>)? _cornerJoin(
    _JunctionEnd a,
    _JunctionEnd b,
    double width,
    double Function(double x, double y) paperAt,
  ) {
    const step = .5;
    final reach = width * 6;
    final runA = [(a.point, 0.0), ...a.trajectory(reach, step)];
    final runB = [(b.point, 0.0), ...b.trajectory(reach, step)];
    // The first crossing of the two runs (least run in all).
    (int, int, AutoLineartPoint)? meet;
    for (var i = 1; i < runA.length; i++) {
      final p0 = runA[i - 1].$1, p1 = runA[i].$1;
      for (var j = 1; j < runB.length; j++) {
        if (meet != null && i + j >= meet.$1 + meet.$2) break;
        final q0 = runB[j - 1].$1, q1 = runB[j].$1;
        final rx = p1.x - p0.x, ry = p1.y - p0.y;
        final sx = q1.x - q0.x, sy = q1.y - q0.y;
        final cross = rx * sy - ry * sx;
        if (cross.abs() < 1e-9) continue;
        final qx = q0.x - p0.x, qy = q0.y - p0.y;
        final t = (qx * sy - qy * sx) / cross;
        final u = (qx * ry - qy * rx) / cross;
        if (t < 0 || t > 1 || u < 0 || u > 1) continue;
        meet = (i, j, AutoLineartPoint(p0.x + rx * t, p0.y + ry * t));
      }
    }
    if (meet == null) return null;
    final (i, j, corner) = meet;
    final turn = _wrapAngle(runB[j].$2 + math.pi - runA[i].$2).abs();
    if (turn > 165 * math.pi / 180) return null;
    final points = <AutoLineartPoint>[
      for (var k = 1; k < i; k++) runA[k].$1,
      corner,
      for (var k = j - 1; k >= 1; k--) runB[k].$1,
    ];
    if (points.any((p) => paperAt(p.x, p.y) < 1)) return null;
    return (turn, points);
  }

  /// The way a line heads at its point [cut] (towards [outward]'s start, the
  /// junction), and how it curves, as it runs further out: fitted to the
  /// line beyond the junction's pull (from half a line's [width] on, up to
  /// six widths or a corner) and followed back to the cut, so a curve keeps
  /// its curvature. Where too little line is left before a corner, its
  /// heading over a few pixels on the junction's side of the cut.
  static (AutoLineartPoint, double)? _headingAtCut(
    List<AutoLineartPoint> outward,
    int cut,
    double width,
  ) {
    final reach = width * 6;
    final samples = <(double, AutoLineartPoint)>[(0, outward[cut])];
    for (var d = 2.0; d <= reach; d += 2) {
      final p = _alongFrom(outward, cut, d);
      if (_distance(p, samples.last.$2) < 1e-3) break;
      samples.add((d, p));
    }
    // Up to a corner: where the line's heading over 4 px turns by more than
    // 25° from the 4 px before, checked every 2 px (pixel steps turn a 2 px
    // chord by up to 45°, but a 4 px one far less; a smooth curve turns a
    // few degrees, a corner's turn spread over a few pixels shows in full in
    // one of the pairs).
    final chords = <int, double>{};
    for (var k = 2; k < samples.length; k++) {
      final from = samples[k - 2].$2, to = samples[k].$2;
      final heading = math.atan2(to.y - from.y, to.x - from.x);
      final before = chords[k - 2];
      if (before != null &&
          _wrapAngle(heading - before).abs() > 25 * math.pi / 180) {
        samples.removeRange(k - 1, samples.length);
        break;
      }
      chords[k] = heading;
    }
    samples.removeAt(0);
    final far = [
      for (final (d, p) in samples)
        if (d >= width * .5) (d, p),
    ];
    // x(s) and y(s) as quadratics in the distance s along the line.
    (List<double>, List<double>)? quadratics(
      List<(double, AutoLineartPoint)> fit,
    ) {
      if (fit.length < 4 || fit.last.$1 - fit.first.$1 < width) return null;
      double sum(double Function(double s) f) {
        var total = 0.0;
        for (final (d, _) in fit) {
          total += f(d);
        }
        return total;
      }

      final n = fit.length.toDouble();
      final s1 = sum((s) => s), s2 = sum((s) => s * s);
      final s3 = sum((s) => s * s * s), s4 = sum((s) => s * s * s * s);
      List<double>? solve(double Function(AutoLineartPoint p) of) {
        var b0 = 0.0, b1 = 0.0, b2 = 0.0;
        for (final (d, p) in fit) {
          final v = of(p);
          b0 += v;
          b1 += v * d;
          b2 += v * d * d;
        }
        final m = [
          [n, s1, s2, b0],
          [s1, s2, s3, b1],
          [s2, s3, s4, b2],
        ];
        for (var col = 0; col < 3; col++) {
          var pivot = col;
          for (var row = col + 1; row < 3; row++) {
            if (m[row][col].abs() > m[pivot][col].abs()) pivot = row;
          }
          if (m[pivot][col].abs() < 1e-9) return null;
          final swap = m[col];
          m[col] = m[pivot];
          m[pivot] = swap;
          for (var row = 0; row < 3; row++) {
            if (row == col) continue;
            final f = m[row][col] / m[col][col];
            for (var k = col; k < 4; k++) {
              m[row][k] -= f * m[col][k];
            }
          }
        }
        return [for (var k = 0; k < 3; k++) m[k][3] / m[k][k]];
      }

      final fx = solve((p) => p.x), fy = solve((p) => p.y);
      return fx == null || fy == null ? null : (fx, fy);
    }

    // The curvature of the fitted curve at [s], turning the way out.
    double curvatureAt((List<double>, List<double>) curve, double s) {
      final (fx, fy) = curve;
      final vx = fx[1] + 2 * fx[2] * s, vy = fy[1] + 2 * fy[2] * s;
      final speed = math.sqrt(vx * vx + vy * vy);
      if (speed < 1e-9) return 0;
      return (vx * 2 * fy[2] - vy * 2 * fx[2]) / (speed * speed * speed);
    }

    // A line that stays straight over all the samples (its fitted arc less
    // than ¾ px off straight): its direction from a straight fit to them
    // all. The curve's own slope at the cut, run on past the samples,
    // swings with the pixel steps by up to 20° on a short stretch.
    final whole = quadratics(far);
    if (whole != null) {
      final n = far.length.toDouble();
      var mean = 0.0;
      for (final (d, _) in far) {
        mean += d;
      }
      mean /= n;
      final reachOfFit = far.last.$1 - far.first.$1;
      if (curvatureAt(whole, mean).abs() * reachOfFit * reachOfFit / 8 < .75) {
        double slope(double Function(AutoLineartPoint p) of) {
          var average = 0.0;
          for (final (_, p) in far) {
            average += of(p);
          }
          average /= n;
          var top = 0.0, bottom = 0.0;
          for (final (d, p) in far) {
            top += (d - mean) * (of(p) - average);
            bottom += (d - mean) * (d - mean);
          }
          return top / bottom;
        }

        final along = _normalized(
          AutoLineartPoint(slope((p) => p.x), slope((p) => p.y)),
        );
        if (along != null) {
          return (AutoLineartPoint(-along.x, -along.y), 0.0);
        }
      }
    }
    // A curve: fitted over its first three widths, so the fit follows its
    // bend there, and followed back to the cut. The heading points towards
    // the junction and the curvature goes that way (the opposite sign to
    // going out).
    final near = quadratics([
      for (final (d, p) in far)
        if (d <= width * 3) (d, p),
    ]);
    if (near != null) {
      final heading = _normalized(AutoLineartPoint(-near.$1[1], -near.$2[1]));
      if (heading != null) {
        final limit = 1 / (width * 1.5);
        return (heading, (-curvatureAt(near, 0)).clamp(-limit, limit));
      }
    }
    // A corner close beyond the cut: the line's heading on the junction's
    // side of the cut.
    final inner = _alongFrom(outward, cut, -4);
    final at = outward[cut];
    final heading = _normalized(
      AutoLineartPoint(inner.x - at.x, inner.y - at.y),
    );
    return heading == null ? null : (heading, 0.0);
  }

  /// The point [distance] px along [points] from its point [from]: towards
  /// its end for a positive distance, its start for a negative one (or the
  /// end point it reaches first).
  static AutoLineartPoint _alongFrom(
    List<AutoLineartPoint> points,
    int from,
    double distance,
  ) {
    final step = distance >= 0 ? 1 : -1;
    var left = distance.abs();
    var i = from;
    while (i + step >= 0 && i + step < points.length) {
      final run = _distance(points[i], points[i + step]);
      if (run >= left && run > 0) {
        final t = left / run;
        return AutoLineartPoint(
          points[i].x + (points[i + step].x - points[i].x) * t,
          points[i].y + (points[i + step].y - points[i].y) * t,
        );
      }
      left -= run;
      i += step;
    }
    return points[i];
  }

  /// A smooth curve from line end [a] to line end [b] (across [span] px),
  /// leaving and arriving the way each line heads: its points between them.
  static List<AutoLineartPoint> _junctionCurve(
    _JunctionEnd a,
    _JunctionEnd b,
    double span,
  ) {
    // Handles as for a circular arc turning as much as the two headings do
    // (a third of the span for a straight join).
    final turn = math.acos(
      (-(a.heading.x * b.heading.x + a.heading.y * b.heading.y)).clamp(
        -1.0,
        1.0,
      ),
    );
    final c = math.cos(turn / 4);
    final handle = span / (3 * c * c);
    final p0 = a.point, p3 = b.point;
    final p1 = AutoLineartPoint(
      p0.x + a.heading.x * handle,
      p0.y + a.heading.y * handle,
    );
    final p2 = AutoLineartPoint(
      p3.x + b.heading.x * handle,
      p3.y + b.heading.y * handle,
    );
    final count = math.max(2, span.ceil());
    return [
      for (var k = 1; k < count; k++)
        () {
          final t = k / count, u = 1 - t;
          final w0 = u * u * u, w1 = 3 * u * u * t;
          final w2 = 3 * u * t * t, w3 = t * t * t;
          return AutoLineartPoint(
            p0.x * w0 + p1.x * w1 + p2.x * w2 + p3.x * w3,
            p0.y * w0 + p1.y * w1 + p2.y * w2 + p3.y * w3,
          );
        }(),
    ];
  }

  static double _wrapAngle(double a) {
    var angle = a;
    while (angle > math.pi) {
      angle -= 2 * math.pi;
    }
    while (angle < -math.pi) {
      angle += 2 * math.pi;
    }
    return angle;
  }

  /// The unit direction from the start of [line] to its point [reach] px
  /// along (or its end), or null for a line with no length.
  static AutoLineartPoint? _headingFrom(
    List<AutoLineartPoint> line,
    double reach,
  ) {
    var travelled = 0.0;
    var to = line.last;
    for (var i = 1; i < line.length; i++) {
      travelled += _distance(line[i - 1], line[i]);
      if (travelled >= reach) {
        to = line[i];
        break;
      }
    }
    return _normalized(
      AutoLineartPoint(to.x - line.first.x, to.y - line.first.y),
    );
  }

  /// The middle ink width along [line] from [from] px out to three times
  /// that, or along its outer half when it is shorter.
  static double _medianWidth(
    List<AutoLineartPoint> line,
    double from,
    double Function(AutoLineartPoint p) inkWidth,
  ) {
    final widths = <double>[];
    var travelled = 0.0;
    for (var i = 1; i < line.length; i++) {
      travelled += _distance(line[i - 1], line[i]);
      if (travelled >= from && travelled <= from * 3) {
        widths.add(inkWidth(line[i]));
      }
    }
    if (widths.isEmpty) {
      for (var i = line.length ~/ 2; i < line.length; i++) {
        widths.add(inkWidth(line[i]));
      }
    }
    widths.sort();
    return widths[widths.length ~/ 2];
  }

  static double _dot(AutoLineartPoint a, AutoLineartPoint b) =>
      a.x * b.x + a.y * b.y;

  /// The way a line heads out of its end [fromEnd].first, from a parabola
  /// fitted to its first two line [width]s (a few pixels' tangent leans
  /// with the pixel steps); null when too little of it is left.
  static AutoLineartPoint? _endHeading(
    List<AutoLineartPoint> fromEnd,
    double width,
  ) {
    final window = <AutoLineartPoint>[fromEnd.first];
    var travelled = 0.0;
    for (var k = 1; k < fromEnd.length && travelled < width * 2; k++) {
      travelled += _distance(fromEnd[k - 1], fromEnd[k]);
      window.add(fromEnd[k]);
    }
    if (window.length < 3) return null;
    final inward = _normalized(
      AutoLineartPoint(
        window.last.x - window.first.x,
        window.last.y - window.first.y,
      ),
    );
    if (inward == null) return null;
    final origin = window.first;
    final m = List<double>.filled(9, 0), r = List<double>.filled(3, 0);
    for (final p in window) {
      final u = (p.x - origin.x) * inward.x + (p.y - origin.y) * inward.y;
      final v = (p.y - origin.y) * inward.x - (p.x - origin.x) * inward.y;
      final row = [1.0, u, u * u];
      for (var i = 0; i < 3; i++) {
        r[i] += row[i] * v;
        for (var j = 0; j < 3; j++) {
          m[i * 3 + j] += row[i] * row[j];
        }
      }
    }
    final fit = _solve3(m, r);
    if (fit == null) return null;
    // The slope at the end, back in the picture, pointing out of the line.
    final slope = fit[1];
    return _normalized(
      AutoLineartPoint(
        -(inward.x - slope * inward.y),
        -(inward.y + slope * inward.x),
      ),
    );
  }

  /// How far [points] stay from the smooth curve that fits them best, a
  /// circle or a parabola along their chord: the root mean square, in px.
  static double _smoothFitError(List<AutoLineartPoint> points) {
    final n = points.length;
    if (n < 4) return 0;
    var mx = 0.0, my = 0.0;
    for (final p in points) {
      mx += p.x;
      my += p.y;
    }
    mx /= n;
    my /= n;
    var best = double.infinity;
    // A circle, fitted algebraically (Kåsa) about the points' centre.
    {
      final m = List<double>.filled(9, 0), r = List<double>.filled(3, 0);
      for (final p in points) {
        final x = p.x - mx, y = p.y - my;
        final row = [x, y, 1.0];
        for (var i = 0; i < 3; i++) {
          r[i] -= row[i] * (x * x + y * y);
          for (var j = 0; j < 3; j++) {
            m[i * 3 + j] += row[i] * row[j];
          }
        }
      }
      final fit = _solve3(m, r);
      if (fit != null) {
        final cx = -fit[0] / 2, cy = -fit[1] / 2;
        final squared = cx * cx + cy * cy - fit[2];
        if (squared > 0) {
          final radius = math.sqrt(squared);
          var total = 0.0;
          for (final p in points) {
            final off =
                math.sqrt(
                  (p.x - mx - cx) * (p.x - mx - cx) +
                      (p.y - my - cy) * (p.y - my - cy),
                ) -
                radius;
            total += off * off;
          }
          best = math.sqrt(total / n);
        }
      }
    }
    // A parabola across the chord from the first point to the last (a
    // straight line, too).
    final along = _normalized(
      AutoLineartPoint(
        points.last.x - points.first.x,
        points.last.y - points.first.y,
      ),
    );
    if (along != null) {
      final origin = points.first;
      final scale = math.max(1.0, _distance(points.first, points.last));
      final samples = [
        for (final p in points)
          (
            ((p.x - origin.x) * along.x + (p.y - origin.y) * along.y) / scale,
            (p.y - origin.y) * along.x - (p.x - origin.x) * along.y,
          ),
      ];
      final m = List<double>.filled(9, 0), r = List<double>.filled(3, 0);
      for (final (u, v) in samples) {
        final row = [1.0, u, u * u];
        for (var i = 0; i < 3; i++) {
          r[i] += row[i] * v;
          for (var j = 0; j < 3; j++) {
            m[i * 3 + j] += row[i] * row[j];
          }
        }
      }
      final fit = _solve3(m, r);
      if (fit != null) {
        var total = 0.0;
        for (final (u, v) in samples) {
          final off = v - (fit[0] + fit[1] * u + fit[2] * u * u);
          total += off * off;
        }
        best = math.min(best, math.sqrt(total / n));
      }
    }
    return best.isFinite ? best : 0;
  }

  /// The solution of the 3×3 system [m] (row major) · x = [r], or null when
  /// it has none to speak of.
  static List<double>? _solve3(List<double> m, List<double> r) {
    double det3(List<double> a) =>
        a[0] * (a[4] * a[8] - a[5] * a[7]) -
        a[1] * (a[3] * a[8] - a[5] * a[6]) +
        a[2] * (a[3] * a[7] - a[4] * a[6]);
    final det = det3(m);
    if (det.abs() < 1e-9) return null;
    return [
      for (var column = 0; column < 3; column++)
        det3([for (var i = 0; i < 9; i++) i % 3 == column ? r[i ~/ 3] : m[i]]) /
            det,
    ];
  }

  static AutoLineartPoint? _normalized(AutoLineartPoint v) {
    final length = math.sqrt(v.x * v.x + v.y * v.y);
    if (length < 1e-9) return null;
    return AutoLineartPoint(v.x / length, v.y / length);
  }

  /// The distance from each pixel of [mask] to the nearest pixel of paper
  /// (exact, Euclidean; Felzenszwalb and Huttenlocher's two passes).
  static Float64List _distanceToPaper(Uint8List mask, int width, int height) {
    const far = 1e20;
    final grid = Float64List(width * height);
    final size = math.max(width, height);
    final v = Int32List(size), z = Float64List(size + 1);
    // The lower envelope of the parabolas over [f] (n values) into [d].
    void pass(Float64List f, Float64List d, int n) {
      var k = 0;
      v[0] = 0;
      z[0] = -far;
      z[1] = far;
      for (var q = 1; q < n; q++) {
        final fq = f[q] + q * q;
        var at = v[k];
        var s = (fq - (f[at] + at * at)) / (2 * q - 2 * at);
        // z[0] is far below any meeting point, so this stops at k = 0.
        while (s <= z[k]) {
          k--;
          at = v[k];
          s = (fq - (f[at] + at * at)) / (2 * q - 2 * at);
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

    // Down the columns a few at a time, reading and writing the rows a
    // stretch at once (a whole column at a time steps a row's width
    // through memory for every pixel).
    const band = 16;
    final fs = [for (var c = 0; c < band; c++) Float64List(height)];
    final ds = [for (var c = 0; c < band; c++) Float64List(height)];
    for (var x0 = 0; x0 < width; x0 += band) {
      final columns = math.min(band, width - x0);
      for (var y = 0; y < height; y++) {
        final row = y * width + x0;
        for (var c = 0; c < columns; c++) {
          fs[c][y] = mask[row + c] != 0 ? far : 0;
        }
      }
      for (var c = 0; c < columns; c++) {
        pass(fs[c], ds[c], height);
      }
      for (var y = 0; y < height; y++) {
        final row = y * width + x0;
        for (var c = 0; c < columns; c++) {
          grid[row + c] = ds[c][y];
        }
      }
    }
    final f = Float64List(width), d = Float64List(width);
    for (var y = 0; y < height; y++) {
      final row = y * width;
      for (var x = 0; x < width; x++) {
        f[x] = grid[row + x];
      }
      pass(f, d, width);
      for (var x = 0; x < width; x++) {
        grid[row + x] = math.sqrt(d[x]);
      }
    }
    return grid;
  }

  /// The centre line [render] draws for [path] (no smoothing), for tests.
  static List<AutoLineartPoint> debugRenderedCentreLine(AutoLineartPath path) =>
      path.points.length < 2
      ? path.points
      : _curveThrough(path.points, corners: path.corners);

  /// [_distanceToPaper], for tests (it must give the same distances as the
  /// whole-column passes it replaced).
  static Float64List debugDistanceToPaper(
    Uint8List mask,
    int width,
    int height,
  ) => _distanceToPaper(mask, width, height);

  /// [mask] with the specks of background inside a stroke filled in: an
  /// enclosed patch at most half the [rough] width across and a third of it
  /// square in area. A gap between two strokes (long, however narrow) or the
  /// inside of a small loop is left alone.
  static Uint8List _fillPinholes(
    Uint8List mask,
    int width,
    int height,
    double rough,
  ) {
    final out = Uint8List.fromList(mask);
    final n = width * height;
    final maxSide = math.max(2, (rough / 2).floor());
    final maxArea = math.max(4, (rough * rough / 9).floor());
    // Each patch of background is walked once (side neighbours); a pixel
    // is put on [patch] when it is first reached.
    final seen = Uint8List(n);
    final patch = Int32List(n);
    for (var start = 0; start < n; start++) {
      if (mask[start] != 0 || seen[start] != 0) continue;
      patch[0] = start;
      var length = 1;
      seen[start] = 1;
      var enclosed = true;
      var minX = width, minY = height, maxX = -1, maxY = -1;
      for (var head = 0; head < length; head++) {
        final p = patch[head];
        final y = p ~/ width;
        final x = p - y * width;
        if (x == 0 || y == 0 || x == width - 1 || y == height - 1) {
          enclosed = false;
        }
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        if (x > 0) {
          final q = p - 1;
          if (mask[q] == 0 && seen[q] == 0) {
            seen[q] = 1;
            patch[length++] = q;
          }
        }
        if (x < width - 1) {
          final q = p + 1;
          if (mask[q] == 0 && seen[q] == 0) {
            seen[q] = 1;
            patch[length++] = q;
          }
        }
        if (y > 0) {
          final q = p - width;
          if (mask[q] == 0 && seen[q] == 0) {
            seen[q] = 1;
            patch[length++] = q;
          }
        }
        if (y < height - 1) {
          final q = p + width;
          if (mask[q] == 0 && seen[q] == 0) {
            seen[q] = 1;
            patch[length++] = q;
          }
        }
      }
      if (!enclosed || length > maxArea) continue;
      if (maxX - minX + 1 > maxSide || maxY - minY + 1 > maxSide) continue;
      for (var i = 0; i < length; i++) {
        out[patch[i]] = 1;
      }
    }
    return out;
  }

  /// [_fillPinholes], for tests (it must fill the same specks as the walk
  /// it replaced).
  static Uint8List debugFillPinholes(
    Uint8List mask,
    int width,
    int height,
    double rough,
  ) => _fillPinholes(mask, width, height, rough);

  /// Removes, from the thinned line [skeleton], the short branches that
  /// thinning sprouts off a line at a bump or a rounded end: a piece running
  /// from a free end to a junction in fewer than [rough] pixels whose ink
  /// ([paper], the depth of each pixel) stays inside the ink round the
  /// junction. A short stroke on its own (no junction) stays, and so does a
  /// short line drawn on from a junction (a stroke ending just past
  /// another).
  static void _pruneBranches(
    Uint8List skeleton,
    int width,
    int height,
    double rough,
    Float64List paper,
  ) {
    bool on(int x, int y) =>
        x >= 0 &&
        y >= 0 &&
        x < width &&
        y < height &&
        skeleton[y * width + x] != 0;
    int lines(int x, int y) => _branchDegree(skeleton, width, height, x, y);

    for (var round = 0; round < 3; round++) {
      var removed = false;
      for (var p = 0; p < skeleton.length; p++) {
        if (skeleton[p] == 0) continue;
        final x0 = p % width, y0 = p ~/ width;
        if (lines(x0, y0) != 1) continue;
        // Walk from this free end along the line.
        final walked = <int>[p];
        var length = 0.0;
        var reachedJunction = false;
        var joint = -1;
        var current = p;
        var previous = -1;
        while (length < rough) {
          final cx = current % width, cy = current ~/ width;
          var next = -1;
          var nextStraight = false;
          for (final (dx, dy) in _neighbors) {
            if (!on(cx + dx, cy + dy)) continue;
            final q = (cy + dy) * width + cx + dx;
            if (q == previous || walked.contains(q)) continue;
            // Prefer a side neighbour (the corner of a diagonal step is
            // the same line).
            final straight = dx == 0 || dy == 0;
            if (next == -1 || (straight && !nextStraight)) {
              next = q;
              nextStraight = straight;
            }
          }
          if (next == -1) break;
          final nx = next % width, ny = next ~/ width;
          length += (nx != cx && ny != cy) ? math.sqrt2 : 1.0;
          if (lines(nx, ny) >= 3) {
            reachedJunction = true;
            joint = next;
            break;
          }
          walked.add(next);
          previous = current;
          current = next;
        }
        if (!reachedJunction) continue;
        // A branch thinning sprouts at a bump or a rounded end stays inside
        // the ink round the junction: the branch and the ink beyond its end
        // reach no further from the junction than the ink's depth there.
        // A line drawn on from the junction reaches past it, by more than
        // half its own width (the ink of a thick line's sharp turn reaches
        // a little past the ink where its two arms meet: a corner, which
        // the arms make, not a line). So does thinning's line into the
        // point of a thick pen's sharp turn, which ends where the two arms,
        // carried on, meet: that is the corner, not a line.
        final beyond = length + paper[p] - paper[joint];
        if (beyond >= math.max(2.5, paper[p] * .5) &&
            !_spurIsCorner(skeleton, width, height, walked, joint, paper[p])) {
          continue;
        }
        // Thinning's line into the point of a sharp V drawn with a pen
        // thinner than the rough width is no bump: _findMerge makes the
        // point of it.
        if (_intoPointOfV(skeleton, width, height, walked, joint, length)) {
          continue;
        }
        for (final q in walked) {
          skeleton[q] = 0;
        }
        removed = true;
      }
      if (!removed) break;
    }
  }

  /// Whether [branch] (a short line of [skeleton] from its free end to just
  /// before the junction [joint]) is thinning's line into the point of a
  /// thick pen's turn: thinning cuts the turn short, joining the two arms
  /// some way inside it, and runs a line from there out to the point. The
  /// junction's two other lines, followed out past where thinning bends
  /// them ([depth], the ink's depth at the branch's end, sets how far) and
  /// carried on straight back, meet at the branch's end; each runs on alone
  /// that far (no other line joins it). A line drawn on from a junction
  /// does not: the lines it leaves meet at the junction (or run on as one
  /// line).
  static bool _spurIsCorner(
    Uint8List skeleton,
    int width,
    int height,
    List<int> branch,
    int joint,
    double depth,
  ) {
    final jx = joint % width, jy = joint ~/ width;
    final tx = branch.first % width, ty = branch.first ~/ width;
    final spur = math.sqrt(
      ((tx - jx) * (tx - jx) + (ty - jy) * (ty - jy)).toDouble(),
    );
    // Thinning cuts a turn short by about the pen's half width for a turn
    // of 40° or more (at the point of a narrower V or a fold, the line into
    // it is the point, which _findMerge makes).
    if (spur < 2 || spur > depth * 2) return false;
    final reach = math.max(8, (3 * depth).ceil());
    final half = reach ~/ 2;
    // Each line from the junction followed step by step, keeping where it
    // is halfway out and at the end.
    final line = <int, int>{};
    final seen = <int>{...branch, joint};
    var frontier = <int>[joint];
    final sums = <int, List<double>>{};
    for (var step = 1; step <= reach; step++) {
      final next = <int>[];
      for (final q in frontier) {
        final qx = q % width, qy = q ~/ width;
        for (final (dx, dy) in _neighbors) {
          final nx = qx + dx, ny = qy + dy;
          if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
          final n = ny * width + nx;
          if (skeleton[n] == 0 || !seen.add(n)) continue;
          // Past the junction's own pixels, each arm runs on alone to
          // [reach]: a line meeting another there is no arm of a turn.
          if (step > 2 && _branchDegree(skeleton, width, height, nx, ny) >= 3) {
            return false;
          }
          line[n] = step == 1 ? n : line[q]!;
          next.add(n);
        }
      }
      if (next.isEmpty) return false;
      if (step == half || step == reach) {
        final at = <int, List<double>>{};
        for (final n in next) {
          (at[line[n]!] ??= [0, 0, 0])
            ..[0] += n % width
            ..[1] += n ~/ width
            ..[2] += 1;
        }
        if (step == half) {
          sums.addAll({for (final e in at.entries) -1 - e.key: e.value});
        } else {
          // Exactly two lines got this far: the turn's two arms.
          if (at.length != 2) return false;
          sums.addAll(at);
        }
      }
      frontier = next;
    }
    final arms = [
      for (final e in sums.entries)
        if (e.key >= 0) e.key,
    ];
    final ends = <(double, double, double, double)>[];
    for (final arm in arms) {
      final far = sums[arm]!, mid = sums[-1 - arm];
      if (mid == null) return false;
      final fx = far[0] / far[2], fy = far[1] / far[2];
      var dx = mid[0] / mid[2] - fx, dy = mid[1] / mid[2] - fy;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d == 0) return false;
      dx /= d;
      dy /= d;
      ends.add((fx, fy, dx, dy));
    }
    // Where the two arms, carried on straight back, meet.
    final (ax, ay, adx, ady) = ends[0];
    final (bx, by, bdx, bdy) = ends[1];
    final cross = adx * bdy - ady * bdx;
    if (cross.abs() < math.sin(15 * math.pi / 180)) return false;
    final s = ((bx - ax) * bdy - (by - ay) * bdx) / cross;
    final u = ((bx - ax) * ady - (by - ay) * adx) / cross;
    if (s <= 0 || u <= 0) return false;
    final mx = ax + adx * s, my = ay + ady * s;
    final miss = math.sqrt((mx - tx) * (mx - tx) + (my - ty) * (my - ty));
    return miss <= math.max(1.0, spur * .3);
  }

  /// Whether [branch] (a short line of [skeleton] from its free end to just
  /// before the junction [joint], [length] pixels long) runs into the point
  /// of a V: thinning runs a line from where the two sides of a sharp V meet
  /// out into its point, and the two other lines leave the junction the
  /// other way, close together. Both are followed twice the branch's length
  /// out (at least 6 pixels): a prong of a rounded end (the other prong ends
  /// sooner, leaving one line) and a bump on a line (the line runs on both
  /// ways) do not pass. Nor does a branch touching the edge of the analysed
  /// area (the canvas's edge, as the crop leaves a margin elsewhere): there
  /// the ink is cut off, not drawn to a point.
  static bool _intoPointOfV(
    Uint8List skeleton,
    int width,
    int height,
    List<int> branch,
    int joint,
    double length,
  ) {
    for (final q in branch) {
      final qx = q % width, qy = q ~/ width;
      if (qx <= 0 || qy <= 0 || qx >= width - 1 || qy >= height - 1) {
        return false;
      }
    }
    final jx = joint % width, jy = joint ~/ width;
    var ox = (branch.first % width - jx).toDouble();
    var oy = (branch.first ~/ width - jy).toDouble();
    final out = math.sqrt(ox * ox + oy * oy);
    if (out == 0) return false;
    ox /= out;
    oy /= out;
    final reach = math.max(6, (2 * length).ceil());
    final seen = <int>{...branch, joint};
    var frontier = <int>[joint];
    for (var step = 0; step < reach; step++) {
      final next = <int>[];
      for (final q in frontier) {
        final qx = q % width, qy = q ~/ width;
        for (final (dx, dy) in _neighbors) {
          final nx = qx + dx, ny = qy + dy;
          if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
          final n = ny * width + nx;
          if (skeleton[n] == 0 || !seen.add(n)) continue;
          next.add(n);
        }
      }
      if (next.isEmpty) return false;
      frontier = next;
    }
    // Where the two lines have got to: both the other way (more than 120°
    // from the branch), within 75° of each other, and apart (not one line).
    final cosApart = math.cos(75 * math.pi / 180);
    var spread = 0.0;
    final headings = <(double, double)>[];
    for (final q in frontier) {
      final dx = (q % width - jx).toDouble(), dy = (q ~/ width - jy).toDouble();
      final d = math.sqrt(dx * dx + dy * dy);
      if (d == 0) return false;
      final hx = dx / d, hy = dy / d;
      if (hx * ox + hy * oy > -.5) return false;
      for (final (px, py) in headings) {
        if (hx * px + hy * py < cosApart) return false;
      }
      for (final r in frontier) {
        final ex = (q % width - r % width).toDouble();
        final ey = (q ~/ width - r ~/ width).toDouble();
        spread = math.max(spread, ex * ex + ey * ey);
      }
      headings.add((hx, hy));
    }
    return spread >= 9;
  }

  /// [_lineDegreeAt] on a cleaned skeleton (no diagonal steps' extra corner
  /// pixels left): there a pixel touching three or more line pixels is a
  /// junction. Two lines joining at a shallow angle meet in a triangle of
  /// three pixels, each touching the other two and its own line: counted in
  /// groups, each seems to lie on one line, and the junction would be missed.
  static int _branchDegree(
    Uint8List skeleton,
    int width,
    int height,
    int x,
    int y,
  ) => _branchDegreeTable[_around(skeleton, width, height, x, y)];

  /// The 3 x 3 pixels of [skeleton] round ([x], [y]) as bits: bit k is
  /// [_neighbors] k, bit 8 the pixel itself (outside the picture, off).
  /// [_lineDegreeAt] and [_branchDegreeAt] read nothing else, so they are
  /// looked up by it.
  static int _around(Uint8List skeleton, int width, int height, int x, int y) {
    final p = y * width + x;
    if (x > 0 && y > 0 && x < width - 1 && y < height - 1) {
      final up = p - width, down = p + width;
      return (skeleton[up - 1] != 0 ? 1 : 0) |
          (skeleton[up] != 0 ? 2 : 0) |
          (skeleton[up + 1] != 0 ? 4 : 0) |
          (skeleton[p - 1] != 0 ? 8 : 0) |
          (skeleton[p + 1] != 0 ? 16 : 0) |
          (skeleton[down - 1] != 0 ? 32 : 0) |
          (skeleton[down] != 0 ? 64 : 0) |
          (skeleton[down + 1] != 0 ? 128 : 0) |
          (skeleton[p] != 0 ? 256 : 0);
    }
    var bits = 0;
    for (var k = 0; k < 8; k++) {
      final (dx, dy) = _neighbors[k];
      final nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
      if (skeleton[ny * width + nx] != 0) bits |= 1 << k;
    }
    if (x >= 0 && y >= 0 && x < width && y < height && skeleton[p] != 0) {
      bits |= 256;
    }
    return bits;
  }

  /// How many bits of a byte are set.
  static final Uint8List _bitCount = Uint8List.fromList([
    for (var b = 0; b < 256; b++)
      [for (var k = 0; k < 8; k++) (b >> k) & 1].fold<int>(0, (a, c) => a + c),
  ]);

  /// [_lineDegreeAt] and [_branchDegreeAt] for every 3 x 3 pattern of
  /// [_around].
  static final Uint8List _lineDegreeTable = _degreeTable(branch: false);
  static final Uint8List _branchDegreeTable = _degreeTable(branch: true);

  static Uint8List _degreeTable({required bool branch}) {
    final table = Uint8List(512);
    final patch = Uint8List(9);
    for (var bits = 0; bits < 512; bits++) {
      for (var k = 0; k < 8; k++) {
        final (dx, dy) = _neighbors[k];
        patch[(1 + dy) * 3 + 1 + dx] = bits & (1 << k) != 0 ? 1 : 0;
      }
      patch[4] = bits & 256 != 0 ? 1 : 0;
      table[bits] = branch
          ? _branchDegreeAt(patch, 3, 3, 1, 1)
          : _lineDegreeAt(patch, 3, 3, 1, 1);
    }
    return table;
  }

  /// [_branchDegree], worked out from the pixels (for [_degreeTable]).
  static int _branchDegreeAt(
    Uint8List skeleton,
    int width,
    int height,
    int x,
    int y,
  ) {
    final degree = _lineDegreeAt(skeleton, width, height, x, y);
    if (degree != 2) return degree;
    var count = 0;
    for (final (dx, dy) in _neighbors) {
      final nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
      if (skeleton[ny * width + nx] != 0) count++;
    }
    return count >= 3 ? 3 : 2;
  }

  /// How many lines leave pixel ([x], [y]) of the thinned [skeleton]: the
  /// groups of touching line pixels round it (a diagonal step's corner
  /// pixel touches both sides, so it is one line, not two). A pixel of a
  /// 2 x 2 knot, where thinning leaves two crossing lines, is a junction.
  /// It is looked up in [_lineDegreeTable].
  static int _lineDegreeAt(
    Uint8List skeleton,
    int width,
    int height,
    int x,
    int y,
  ) {
    bool on(int px, int py) =>
        px >= 0 &&
        py >= 0 &&
        px < width &&
        py < height &&
        skeleton[py * width + px] != 0;
    final around = <(int, int)>[
      for (final (dx, dy) in _neighbors)
        if (on(x + dx, y + dy)) (dx, dy),
    ];
    if (around.isEmpty) return 0;
    for (final (kx, ky) in const [(0, 0), (-1, 0), (0, -1), (-1, -1)]) {
      if (on(x + kx, y + ky) &&
          on(x + kx + 1, y + ky) &&
          on(x + kx, y + ky + 1) &&
          on(x + kx + 1, y + ky + 1)) {
        return 3;
      }
    }
    final group = List<int>.generate(around.length, (k) => k);
    int find(int k) {
      while (group[k] != k) {
        k = group[k] = group[group[k]];
      }
      return k;
    }

    for (var a = 0; a < around.length; a++) {
      for (var b = a + 1; b < around.length; b++) {
        final (ax, ay) = around[a];
        final (bx, by) = around[b];
        if ((ax - bx).abs() <= 1 && (ay - by).abs() <= 1) {
          group[find(a)] = find(b);
        }
      }
    }
    return {for (var k = 0; k < around.length; k++) find(k)}.length;
  }

  /// Thinning leaves the odd extra pixel at a diagonal step (the corner of
  /// an L of three pixels): take those out, so every pixel along a line
  /// touches just the one before and the one after.
  static void _removeRedundantSteps(Uint8List skeleton, int width, int height) {
    for (var pass = 0; pass < 8; pass++) {
      var removed = false;
      for (var p = 0; p < skeleton.length; p++) {
        if (skeleton[p] == 0) continue;
        final y = p ~/ width;
        final around = _around(skeleton, width, height, p - y * width, y);
        final count = _bitCount[around & 255];
        if (count < 2 || count > 3) continue;
        if (_lineDegreeTable[around] != 1) continue;
        // A step's corner touches the line both above or below and to a
        // side (bits 1 and 6, 3 and 4 of [_around]). A line's end pixel
        // beside the next one does not, and taking it would shorten the
        // line (a 2 px staircase from its end on).
        if (around & (2 | 64) == 0 || around & (8 | 16) == 0) continue;
        skeleton[p] = 0;
        removed = true;
      }
      if (!removed) break;
    }
  }

  /// Thinning can wipe out a small round blob (an eye drawn as a dot)
  /// entirely: give every blob of [mask] left without a centre pixel one, at
  /// the blob pixel nearest its middle, so it is drawn as a dot.
  static void _keepVanishedDots(
    Uint8List mask,
    Uint8List skeleton,
    int width,
    int height,
  ) {
    final seen = Uint8List(mask.length);
    final queue = Int32List(mask.length);
    final offsets = Int32List.fromList([
      for (var k = 0; k < 8; k++) _stepY[k] * width + _stepX[k],
    ]);
    // Walks the blob of [start] from it, neighbours in [_neighbors]' order,
    // marking it seen; returns how many pixels it has, queued in [queue].
    // (A loop over the steps: the eight neighbours written out one by one
    // crashed the Dart VM's JIT.)
    int walk(int start) {
      seen[start] = 1;
      queue[0] = start;
      var tail = 1;
      for (var head = 0; head < tail; head++) {
        final p = queue[head];
        final y = p ~/ width, x = p - y * width;
        if (x > 0 && y > 0 && x < width - 1 && y < height - 1) {
          for (var k = 0; k < 8; k++) {
            final q = p + offsets[k];
            if (mask[q] == 0 || seen[q] != 0) continue;
            seen[q] = 1;
            queue[tail++] = q;
          }
          continue;
        }
        for (var k = 0; k < 8; k++) {
          final nx = x + _stepX[k], ny = y + _stepY[k];
          if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
          final q = ny * width + nx;
          if (mask[q] == 0 || seen[q] != 0) continue;
          seen[q] = 1;
          queue[tail++] = q;
        }
      }
      return tail;
    }

    // Every blob with a centre pixel is left as it is.
    for (var start = 0; start < mask.length; start++) {
      if (skeleton[start] != 0 && mask[start] != 0 && seen[start] == 0) {
        walk(start);
      }
    }
    // Each blob left (walked from its first pixel) gets the pixel nearest
    // its middle, the first such in the walk.
    for (var start = 0; start < mask.length; start++) {
      if (mask[start] == 0 || seen[start] != 0) continue;
      final count = walk(start);
      var sx = 0.0, sy = 0.0;
      for (var k = 0; k < count; k++) {
        final p = queue[k];
        sx += p % width;
        sy += p ~/ width;
      }
      final cx = sx / count, cy = sy / count;
      var best = queue[0];
      var bestDistance = double.infinity;
      for (var k = 0; k < count; k++) {
        final p = queue[k];
        final dx = p % width - cx, dy = p ~/ width - cy;
        final d = dx * dx + dy * dy;
        if (d < bestDistance) {
          bestDistance = d;
          best = p;
        }
      }
      skeleton[best] = 1;
    }
  }
}

/// [AutoLineartEngine.analyze] of a layer's RGBA ([rgba], [width] ×
/// [height]) for a rough width, in a background isolate (`compute`): the
/// filter panel analyses the layer at its own size while it is adjusted,
/// so the preview and the applied lines come from the same analysis.
AutoLineartGraph analyzeAutoLineartInIsolate(
  (Uint8List rgba, int width, int height, double roughWidthPx) args,
) {
  final (rgba, width, height, roughWidthPx) = args;
  return AutoLineartEngine.analyze(
    rgba,
    width,
    height,
    roughWidthPx: roughWidthPx,
  );
}

/// [AutoLineartEngine.render] of [graph] at [width] × [height], in a
/// background isolate (`compute`): Apply draws the lines the preview
/// showed at the canvas's size without holding up the screen.
Uint8List renderAutoLineartInIsolate(
  ({
    AutoLineartGraph graph,
    int width,
    int height,
    double outputWidthPx,
    double taperLengthPx,
    int color,
  })
  args,
) => AutoLineartEngine.render(
  args.graph,
  args.width,
  args.height,
  outputWidthPx: args.outputWidthPx,
  taperLengthPx: args.taperLengthPx,
  smoothing: 0,
  color: args.color,
);

/// A line's end at a junction, cut back to where the junction stops bending
/// it: [path] and which end, the junction [cluster] and [junction] point,
/// the cut-back [point], the unit [heading] the line has there, towards
/// the junction, and how it curves going that way ([curvature], radians
/// per px, positive turning clockwise on screen).
class _JunctionEnd {
  final int path;
  final bool atStart;
  final int cluster;
  final AutoLineartPoint junction;
  final AutoLineartPoint point;
  final AutoLineartPoint heading;
  final double curvature;

  const _JunctionEnd(
    this.path,
    this.atStart,
    this.cluster,
    this.junction,
    this.point,
    this.heading,
    this.curvature,
  );

  /// This end with its heading turned by [angle] radians.
  _JunctionEnd turned(double angle) {
    final c = math.cos(angle), s = math.sin(angle);
    return _JunctionEnd(
      path,
      atStart,
      cluster,
      junction,
      point,
      AutoLineartPoint(
        heading.x * c - heading.y * s,
        heading.x * s + heading.y * c,
      ),
      curvature,
    );
  }

  /// The line run on into the junction as it was going, keeping its
  /// [curvature] (or straight on, without [bend]): points [step] px apart,
  /// each with its heading, for [length] px.
  List<(AutoLineartPoint, double)> trajectory(
    double length,
    double step, {
    bool bend = true,
  }) {
    final turn = bend ? curvature * step : 0.0;
    var x = point.x, y = point.y;
    var angle = math.atan2(heading.y, heading.x);
    return [
      for (var d = step; d <= length; d += step)
        () {
          angle += turn;
          x += math.cos(angle) * step;
          y += math.sin(angle) * step;
          return (AutoLineartPoint(x, y), angle);
        }(),
    ];
  }
}

class _RawPath {
  final List<AutoLineartPoint> points;
  final bool startIsJunction;
  final bool endIsJunction;

  /// A line running through a place a turn was pressed into (see
  /// [AutoLineartEngine._unpressTurns]): that turn's points. Ink of the turn
  /// lies over this line's ink there, so it does not tell where this line's
  /// edge is.
  final List<AutoLineartPoint>? pressedBy;

  /// Points of [points] where the line comes to a point (the point of a V
  /// found in the ink, see [AutoLineartEngine._findMerge]): kept as corners.
  final List<AutoLineartPoint> tips;

  const _RawPath({
    required this.points,
    required this.startIsJunction,
    required this.endIsJunction,
    this.pressedBy,
    this.tips = const [],
  });

  /// The [tips] of [from] that are among [points].
  static List<AutoLineartPoint> tipsAmong(
    List<AutoLineartPoint> points,
    Iterable<_RawPath> from,
  ) => [
    for (final path in from)
      for (final tip in path.tips)
        if (points.any((p) => identical(p, tip))) tip,
  ];
}

/// A straight line through points [from] to [to] of a line being measured:
/// through ([x], [y]), along the unit vector ([dx], [dy]).
class _Line {
  final double x, y, dx, dy;
  final int from, to;
  const _Line(this.x, this.y, this.dx, this.dy, this.from, this.to);

  /// How far [p] is off the line, to its left (negative) or right.
  double offset(AutoLineartPoint p) => (p.x - x) * dy - (p.y - y) * dx;

  /// How far [p] is along the line from [origin].
  double alongFrom(AutoLineartPoint origin, AutoLineartPoint p) =>
      (p.x - origin.x) * dx + (p.y - origin.y) * dy;

  /// Where this line and [other] meet; null if they are parallel.
  AutoLineartPoint? meet(_Line other) {
    final denominator = dx * other.dy - dy * other.dx;
    if (denominator.abs() < 1e-9) return null;
    final t =
        ((other.x - x) * other.dy - (other.y - y) * other.dx) / denominator;
    return AutoLineartPoint(x + dx * t, y + dy * t);
  }
}

/// A corner [_restoreCorners] found: at [at], where the line turns by
/// [turn]; points [from] and [to] of the line are the last on the arm in
/// and the first on the arm out, and the points between give way to it.
class _Corner {
  final int index;
  final AutoLineartPoint at;
  final double turn;
  final double blur;
  final _Line before, after;
  final int from, to;
  const _Corner({
    required this.index,
    required this.at,
    required this.turn,
    required this.blur,
    required this.before,
    required this.after,
    required this.from,
    required this.to,
  });
}

/// Points bucketed by where they lie, to find those near a point without
/// looking at every one.
class _PointGrid {
  _PointGrid(Iterable<AutoLineartPoint> points) {
    for (final p in points) {
      (_cells[_key(_cellOf(p.x), _cellOf(p.y))] ??= []).add(p);
    }
  }

  static const double _size = 4;
  final _cells = <int, List<AutoLineartPoint>>{};

  static int _cellOf(double v) => (v / _size).floor();

  // Two cells may share a key only far outside any picture; their points
  // are still each tested by the caller, so a shared key costs only time.
  static int _key(int cx, int cy) => cx * 1000003 + cy;

  /// Whether a point within [radius] of [at] passes [test] (every point
  /// that near is offered to [test]; some farther ones may be too).
  bool any(
    AutoLineartPoint at,
    double radius,
    bool Function(AutoLineartPoint) test,
  ) {
    final x0 = _cellOf(at.x - radius) - 1, x1 = _cellOf(at.x + radius) + 1;
    final y0 = _cellOf(at.y - radius) - 1, y1 = _cellOf(at.y + radius) + 1;
    for (var cx = x0; cx <= x1; cx++) {
      for (var cy = y0; cy <= y1; cy++) {
        final cell = _cells[_key(cx, cy)];
        if (cell == null) continue;
        for (final p in cell) {
          if (test(p)) return true;
        }
      }
    }
    return false;
  }
}
