import 'dart:math' as math;
import 'dart:typed_data';

import 'thinning.dart';

/// The widest stroke (px) whose loose ends are joined. A wider piece of
/// "line" is a filled shape (a coloured area on a flattened picture), and
/// the corners of its centre line are not the ends of a stroke.
const double _maxStrokeWidth = 32;

/// How much of the square on the gap a stroke must wrap round for its two
/// ends to be joined to each other: the area the stroke and the gap enclose,
/// over the gap's length squared. A semicircle encloses 0.39, a C 1.4, an
/// arc of 140° about 0.25; a straight stroke, a shallow arc (a mouth) and an
/// S enclose (next to) nothing and are left open.
const double _minWrap = 0.25;

/// The most a stroke is turned as it is carried on past its end, where it is
/// not carried on round its own curve (see [_maxShare]).
const double _maxTurn = math.pi / 3;

/// How much a stroke's two ends may add, carried on to close it, to what is
/// drawn: in turning and in length, a little over as much again (so the drawn
/// part is about half the closed shape or more). A half circle closes into its
/// circle, and a C with any gap; a shallow arc (a mouth) and an S stay open.
const double _maxShare = 1.25;

/// Joins every gap by a straight line, as the joins were before strokes were
/// carried on along their curves (for tests and comparison pictures).
bool debugStraightOpenStrokeJoins = false;

/// The joins a fill uses to close the gaps left open in the line art [line]
/// ([width] × [height], one byte a pixel, non-zero for a line pixel): a
/// mask, one byte a pixel, set where a join runs over a pixel that is not a
/// line, or null when nothing is joined.
///
/// The lines are thinned to their centre lines (the short branches thinning
/// sprouts at a bump or a square end taken off). At each loose end, the way
/// the stroke runs and how much it curves are read off its last few line
/// widths (the circle through the middles of three stretches of it, which
/// evens out the pixel steps and a hand's jitter), and the stroke is carried
/// on past the end at that angle and curve. Gaps are closed in two ways:
///
/// * A loose end that stops just short of a line ahead of it (within three
///   line widths and a few pixels, and 60° of the way the stroke was going;
///   the line may be the same stroke's other end): the stroke is carried on
///   until it runs into that line, or, when the line is the end of another
///   stroke, both strokes are carried on until they meet (two straight
///   strokes meet at a sharp corner).
/// * A stroke with two loose ends neither of which was joined so (a C, a U,
///   an outline cut off by the edge of the canvas) that wraps round the gap
///   between its ends: both ends are carried on until they meet (a C closes
///   into the circle it was drawn on), or, when both run off the canvas
///   first, to the canvas's edge and along it.
///
/// Near a line, a stroke is carried on no farther than the gap is wide (and a
/// line width), and turned by no more than [_maxTurn]. A stroke closed on
/// itself is carried on round its own curve (when the curve it ends with is
/// the one it is drawn with: no spiral, no S), adding no more turning and no
/// more length than [_maxShare] times what is drawn. Where the carried-on
/// strokes do not meet within that, or run over another line, the gap is
/// joined by a straight line.
///
/// [line] holds one layer's lines: strokes on different layers are never
/// joined to each other (the caller joins each layer's lines on their own).
///
/// A join is as thick as the stroke at the end it starts from. Ends of
/// strokes far apart are never joined, and the line art itself is not
/// changed: the fill treats the joins as lines.
Uint8List? openStrokeJoins(Uint8List line, int width, int height) {
  var minX = width, minY = height, maxX = -1, maxY = -1;
  for (var y = 0; y < height; y++) {
    final row = y * width;
    var first = -1, last = -1;
    for (var x = 0; x < width; x++) {
      if (line[row + x] == 0) continue;
      if (first < 0) first = x;
      last = x;
    }
    if (first < 0) continue;
    if (first < minX) minX = first;
    if (last > maxX) maxX = last;
    if (y < minY) minY = y;
    maxY = y;
  }
  if (maxX < 0) return null;

  // The lines' bounding box with a border of paper round it (thinning keeps
  // the outermost pixels, and a line cut off by the canvas's edge then ends
  // there).
  final w = maxX - minX + 3;
  final h = maxY - minY + 3;
  final mask = Uint8List(w * h);
  for (var y = minY; y <= maxY; y++) {
    final from = y * width;
    final to = (y - minY + 1) * w + 1 - minX;
    for (var x = minX; x <= maxX; x++) {
      if (line[from + x] != 0) mask[to + x] = 1;
    }
  }

  final skeleton = _Skeleton(
    thinGuoHall(thinZhangSuen(mask, w, h), w, h),
    w,
    h,
  );
  final depth = _depthIntoLine(mask, w, h);
  skeleton.removeRedundantSteps();
  skeleton.pruneSpurs(depth);
  skeleton.removeRedundantSteps();

  final ends = skeleton.looseEnds(depth);
  if (ends.isEmpty) return null;

  final out = Uint8List(width * height);
  var joined = false;
  final straight = debugStraightOpenStrokeJoins;

  /// [pixel] (of the window) in canvas pixels.
  double xOf(int pixel) => (pixel % w - 1 + minX).toDouble();
  double yOf(int pixel) => (pixel ~/ w - 1 + minY).toDouble();

  /// The window pixel under the canvas point ([x], [y]), or -1 outside it.
  int windowPixel(double x, double y) {
    final px = x.round() + 1 - minX, py = y.round() + 1 - minY;
    if (px < 0 || py < 0 || px >= w || py >= h) return -1;
    return py * w + px;
  }

  /// Draws the join along the points [xs], [ys] (canvas pixels), [r] thick
  /// on each side.
  void drawPolyline(List<double> xs, List<double> ys, double r) {
    // Long straight pieces where the points run within a quarter pixel of
    // one line (fewer, longer capsules cover the same pixels).
    var from = 0;
    while (from + 1 < xs.length) {
      var to = from + 1;
      while (to + 1 < xs.length && _within(xs, ys, from, to + 1, 0.25)) {
        to++;
      }
      _drawCapsule(
        out,
        line,
        width,
        height,
        xs[from],
        ys[from],
        xs[to],
        ys[to],
        r,
      );
      from = to;
    }
    if (xs.length == 1) {
      _drawCapsule(out, line, width, height, xs[0], ys[0], xs[0], ys[0], r);
    }
    joined = true;
  }

  /// The straight join from [a] to [b] (window pixels), [r] thick on each
  /// side.
  void joinStraight(int a, int b, double r) {
    _drawCapsule(out, line, width, height, xOf(a), yOf(a), xOf(b), yOf(b), r);
    joined = true;
  }

  /// Marks the line pixels joined to [end] within a little more than half its
  /// width and its round tip (the tip of the stroke it carries on, which the
  /// centre line stops short of) with [ownId] in the skeleton's stamps.
  void markOwn(_End end, int ownId) {
    final marks = skeleton.stamps;
    final reach = end.width / 2 + 6;
    final reach2 = reach * reach;
    final ex = end.pixel % w, ey = end.pixel ~/ w;
    final queue = <int>[end.pixel];
    marks[end.pixel] = ownId;
    for (var head = 0; head < queue.length; head++) {
      final p = queue[head];
      for (final o in skeleton.around) {
        final q = p + o;
        if (mask[q] == 0 || marks[q] == ownId) continue;
        final qx = q % w - ex, qy = q ~/ w - ey;
        if (qx * qx + qy * qy > reach2) continue;
        marks[q] = ownId;
        queue.add(q);
      }
    }
  }

  /// Whether any of [paths] (canvas points), carried on from the ends [a]
  /// and [b], runs over a line other than the strokes it carries on.
  bool runsOverALine(List<(List<double>, List<double>)> paths, _End a, _End b) {
    final ownId = skeleton.newStamp();
    markOwn(a, ownId);
    markOwn(b, ownId);
    final marks = skeleton.stamps;
    for (final (xs, ys) in paths) {
      for (var k = 0; k + 1 < xs.length; k++) {
        final dx = xs[k + 1] - xs[k], dy = ys[k + 1] - ys[k];
        final steps = math.max(1, math.sqrt(dx * dx + dy * dy).ceil());
        for (var t = 0; t <= steps; t++) {
          final x = xs[k] + dx * t / steps, y = ys[k] + dy * t / steps;
          final q = windowPixel(x, y);
          if (q < 0 || mask[q] == 0 || marks[q] == ownId) continue;
          return true;
        }
      }
    }
    return false;
  }

  /// Carries the strokes on past the loose ends [a] and [b] until they meet,
  /// and draws them [r] thick on each side; false (nothing drawn) where they
  /// do not meet within reach, or run over another line on the way.
  ///
  /// Each is carried on as far as [length] px (the gap and a line width when
  /// not given) and turned by up to [turn], curving by [curveA] and [curveB]
  /// (the curves the ends end with when not given); both together by no more
  /// than [addedTurn] and [addedLength] (no limit when not given).
  bool joinRound(
    _End a,
    _End b,
    double r, {
    double? length,
    double turn = _maxTurn,
    double? curveA,
    double? curveB,
    double addedTurn = double.infinity,
    double addedLength = double.infinity,
  }) {
    final ka = curveA ?? a.k, kb = curveB ?? b.k;
    if (straight) return false;
    final ax = xOf(a.pixel), ay = yOf(a.pixel);
    final bx = xOf(b.pixel), by = yOf(b.pixel);
    final gap = math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by));
    if (gap < 3) return false;
    final limit = length ?? gap + (a.width + b.width) / 2;
    final step = (limit / 32).clamp(1.0, 4.0);
    final runA = _Run.on(
      ax,
      ay,
      a.tx,
      a.ty,
      ka,
      limit,
      step,
      width,
      height,
      turn: turn,
    );
    final runB = _Run.on(
      bx,
      by,
      b.tx,
      b.ty,
      kb,
      limit,
      step,
      width,
      height,
      turn: turn,
    );
    final paths = <(List<double>, List<double>)>[];
    final meeting = _meet(runA, runB, math.max(1.5, r), step);
    var alongEdge = <double>[];
    // How far each run goes (to where they meet, or to the canvas's edge).
    double sA, sB;
    if (meeting != null) {
      final (i, j, x, y) = meeting;
      sA = runA.along[i];
      sB = runB.along[j];
      final pa = runA.upTo(i), pb = runB.upTo(j);
      if (x != null && y != null) {
        pa.$1.add(x);
        pa.$2.add(y);
        pb.$1.add(x);
        pb.$2.add(y);
      } else {
        // The two runs come within reach of each other: the short step
        // between them.
        pa.$1.add(pb.$1.last);
        pa.$2.add(pb.$2.last);
      }
      paths
        ..add(pa)
        ..add(pb);
    } else if (runA.exited && runB.exited) {
      // Both run off the canvas before they meet: closed along its edge.
      final edge = _alongEdge(
        runA.xs.last,
        runA.ys.last,
        runB.xs.last,
        runB.ys.last,
        width,
        height,
      );
      if (edge == null) return false;
      alongEdge = edge;
      sA = runA.along.last;
      sB = runB.along.last;
      paths
        ..add(runA.upTo(runA.xs.length - 1))
        ..add(runB.upTo(runB.xs.length - 1));
    } else {
      return false;
    }
    if (ka.abs() * sA + kb.abs() * sB > addedTurn || sA + sB > addedLength) {
      return false;
    }
    if (runsOverALine(paths, a, b)) return false;
    for (final (xs, ys) in paths) {
      drawPolyline(xs, ys, r);
    }
    for (var k = 0; k + 3 < alongEdge.length; k += 2) {
      _drawCapsule(
        out,
        line,
        width,
        height,
        alongEdge[k],
        alongEdge[k + 1],
        alongEdge[k + 2],
        alongEdge[k + 3],
        r,
      );
    }
    return true;
  }

  /// Carries the stroke on past the loose end [end] until it runs into a
  /// line other than its own (the pixels marked [stamp] in [reached]),
  /// within [reach], and draws it [r] thick on each side; false (nothing
  /// drawn) where it runs into none.
  bool joinOnward(
    _End end,
    Int32List reached,
    int stamp,
    double reach,
    double r,
  ) {
    if (straight) return false;
    final x0 = xOf(end.pixel), y0 = yOf(end.pixel);
    final run = _Run.on(
      x0,
      y0,
      end.tx,
      end.ty,
      end.k,
      reach,
      0.5,
      width,
      height,
    );
    for (var k = 1; k < run.xs.length; k++) {
      final q = windowPixel(run.xs[k], run.ys[k]);
      if (q < 0 || mask[q] == 0 || reached[q] == stamp) continue;
      final path = run.upTo(k);
      drawPolyline(path.$1, path.$2, r);
      return true;
    }
    return false;
  }

  /// The loose end (other than [own]) whose tip [pixel] lies on, if any:
  /// a stroke that stops just short of another stroke's end meets it end to
  /// end, and the join runs between the two ends.
  _End? endAt(int pixel, _End own) {
    final px = pixel % w, py = pixel ~/ w;
    _End? best;
    var bestDistance = double.infinity;
    for (final end in ends) {
      if (identical(end, own) || !end.stroke) continue;
      final dx = (end.pixel % w - px).toDouble();
      final dy = (end.pixel ~/ w - py).toDouble();
      final d2 = dx * dx + dy * dy;
      final tip = end.width / 2 + 2.5;
      if (d2 > tip * tip || d2 >= bestDistance) continue;
      best = end;
      bestDistance = d2;
    }
    return best;
  }

  // An end that stops just short of a line ahead of it, to that line.
  final nearJoined = <_End>{};
  final reached = skeleton.stamps;
  final queue = <int>[];
  for (final end in ends) {
    if (!end.stroke) continue;
    final dx = end.dx, dy = end.dy;
    if (dx == 0 && dy == 0) continue;
    // Already joined from the other end of the same gap.
    if (nearJoined.contains(end)) continue;
    final reach = (3 * end.width + 4).clamp(8.0, 48.0);
    final r = reach.floor();
    final r2 = reach * reach;
    final ex = end.pixel % w, ey = end.pixel ~/ w;
    // The line this end belongs to, as far as the reach goes: what is left
    // within reach is another line (or this one coming back round).
    final stamp = skeleton.newStamp();
    queue
      ..clear()
      ..add(end.pixel);
    reached[end.pixel] = stamp;
    for (var head = 0; head < queue.length; head++) {
      final p = queue[head];
      for (final o in skeleton.around) {
        final q = p + o;
        if (mask[q] == 0 || reached[q] == stamp) continue;
        final qx = q % w - ex, qy = q ~/ w - ey;
        if (qx * qx + qy * qy > r2) continue;
        reached[q] = stamp;
        queue.add(q);
      }
    }
    var best = -1;
    var bestDistance = double.infinity;
    final y0 = math.max(0, ey - r), y1 = math.min(h - 1, ey + r);
    final x0 = math.max(0, ex - r), x1 = math.min(w - 1, ex + r);
    for (var y = y0; y <= y1; y++) {
      final oy = y - ey;
      for (var x = x0; x <= x1; x++) {
        final q = y * w + x;
        if (mask[q] == 0 || reached[q] == stamp) continue;
        final ox = x - ex;
        final d2 = (ox * ox + oy * oy).toDouble();
        if (d2 > r2 || d2 >= bestDistance) continue;
        // Ahead of the end: within 60° of the way the stroke was going.
        if (ox * dx + oy * dy < 0.5 * math.sqrt(d2)) continue;
        best = q;
        bestDistance = d2;
      }
    }
    if (best < 0) continue;
    nearJoined.add(end);
    final other = endAt(best, end);
    if (other != null) {
      // End to end: both strokes carried on until they meet, or a straight
      // join between the two ends' centre lines.
      nearJoined.add(other);
      final thickness = math.max(1.0, (end.width + other.width) / 4);
      if (!joinRound(end, other, thickness)) {
        joinStraight(end.pixel, other.pixel, thickness);
      }
    } else {
      final thickness = math.max(1.0, end.width / 2);
      if (!joinOnward(end, reached, stamp, reach, thickness)) {
        joinStraight(end.pixel, best, thickness);
      }
    }
  }

  // A stroke whose ends were not joined to anything near, its two ends to
  // each other (a nearly closed shape was closed above, across its own gap
  // or to the line its end stops short of).
  final endsOf = <int, List<_End>>{};
  for (final end in ends) {
    (endsOf[end.component] ??= []).add(end);
  }
  for (final pair in endsOf.values) {
    if (pair.length != 2) continue;
    final a = pair[0], b = pair[1];
    if (!a.stroke || !b.stroke) continue;
    if (nearJoined.contains(a) || nearJoined.contains(b)) continue;
    final route = skeleton.route(a.pixel, b.pixel);
    if (route == null) continue;
    final ax = (a.pixel % w).toDouble(), ay = (a.pixel ~/ w).toDouble();
    final bx = (b.pixel % w).toDouble(), by = (b.pixel ~/ w).toDouble();
    final gap2 = (ax - bx) * (ax - bx) + (ay - by) * (ay - by);
    if (gap2 < 4) continue;
    var twice = 0.0;
    for (var k = 0; k < route.length; k++) {
      final p = route[k];
      final q = k + 1 < route.length ? route[k + 1] : route[0];
      twice += (p % w) * (q ~/ w) - (q % w) * (p ~/ w);
    }
    if (twice.abs() / 2 < _minWrap * gap2) continue;
    final thickness = math.max(1.0, (a.width + b.width) / 4);
    // Carried on round the curve the stroke is drawn with, adding no more
    // turning and length than [_maxShare] times what is drawn.
    // The route runs from [b] to [a]: in at [b] against the way the stroke
    // runs out of it, out at [a] the way it runs out of [a].
    final (drawnLength, drawnTurn) = _bendOf(
      route,
      w,
      -b.tx,
      -b.ty,
      a.tx,
      a.ty,
    );
    final roundCurve = _endsFollow(a, b, drawnLength, drawnTurn);
    final drawn = drawnTurn.abs();
    // Round its own curve, both ends turn by the stroke's mean curve (read
    // off the whole stroke, steadier than off its ends), so the two meet on
    // the circle it is drawn on.
    final mean = drawnLength > 0 ? drawnTurn / drawnLength : 0.0;
    if (!joinRound(
      a,
      b,
      thickness,
      length: _maxShare * drawnLength,
      turn: roundCurve ? math.min(math.pi, _maxShare * drawn) : _maxTurn,
      curveA: roundCurve ? mean : null,
      curveB: roundCurve ? -mean : null,
      addedTurn: _maxShare * drawn,
      addedLength: _maxShare * drawnLength,
    )) {
      joinStraight(a.pixel, b.pixel, thickness);
    }
  }

  return joined ? out : null;
}

/// How deep each pixel of [mask] lies in the line, in thirds of a pixel
/// (a 3-4 chamfer distance to the nearest pixel of paper: 3 for a pixel on
/// the line's edge). [mask]'s outermost pixels must be paper.
Uint16List _depthIntoLine(Uint8List mask, int w, int h) {
  const far = 60000;
  final d = Uint16List(w * h);
  for (var i = 0; i < d.length; i++) {
    if (mask[i] != 0) d[i] = far;
  }
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final p = y * w + x;
      var v = d[p];
      if (v == 0) continue;
      final a = d[p - 1] + 3;
      if (a < v) v = a;
      final b = d[p - w] + 3;
      if (b < v) v = b;
      final c = d[p - w - 1] + 4;
      if (c < v) v = c;
      final e = d[p - w + 1] + 4;
      if (e < v) v = e;
      d[p] = v;
    }
  }
  for (var y = h - 2; y >= 1; y--) {
    for (var x = w - 2; x >= 1; x--) {
      final p = y * w + x;
      var v = d[p];
      if (v == 0) continue;
      final a = d[p + 1] + 3;
      if (a < v) v = a;
      final b = d[p + w] + 3;
      if (b < v) v = b;
      final c = d[p + w + 1] + 4;
      if (c < v) v = c;
      final e = d[p + w - 1] + 4;
      if (e < v) v = e;
      d[p] = v;
    }
  }
  return d;
}

/// Draws into [out] (where [line] has no line) the pixels within [r] of the
/// segment from ([ax], [ay]) to ([bx], [by]), in canvas pixels.
void _drawCapsule(
  Uint8List out,
  Uint8List line,
  int width,
  int height,
  double ax,
  double ay,
  double bx,
  double by,
  double r,
) {
  final x0 = math.max(0, (math.min(ax, bx) - r).floor());
  final x1 = math.min(width - 1, (math.max(ax, bx) + r).ceil());
  final y0 = math.max(0, (math.min(ay, by) - r).floor());
  final y1 = math.min(height - 1, (math.max(ay, by) + r).ceil());
  final vx = bx - ax, vy = by - ay;
  final length2 = vx * vx + vy * vy;
  final r2 = r * r;
  for (var y = y0; y <= y1; y++) {
    for (var x = x0; x <= x1; x++) {
      final px = x - ax, py = y - ay;
      var t = length2 == 0 ? 0.0 : (px * vx + py * vy) / length2;
      if (t < 0) t = 0;
      if (t > 1) t = 1;
      final ox = px - t * vx, oy = py - t * vy;
      if (ox * ox + oy * oy > r2) continue;
      final p = y * width + x;
      if (line[p] == 0) out[p] = 1;
    }
  }
}

/// The length of the centre line [route] (pixels of a window [w] wide, from
/// one loose end to the other) and how much it turns (radians, signed:
/// positive towards ([-dy], [dx]) of the way it runs, as [_End.k]), from the
/// way ([inX], [inY]) it runs in at its first end to the way ([outX],
/// [outY]) it runs out at its last, through points a few pixels apart, each
/// the middle of the stretch round it (which evens out the pixel steps and a
/// hand's jitter).
(double, double) _bendOf(
  List<int> route,
  int w,
  double inX,
  double inY,
  double outX,
  double outY,
) {
  final n = route.length;
  final along = Float64List(n);
  for (var k = 1; k < n; k++) {
    final dx = (route[k] % w - route[k - 1] % w).abs();
    final dy = (route[k] ~/ w - route[k - 1] ~/ w).abs();
    along[k] = along[k - 1] + (dx + dy == 2 ? math.sqrt2 : 1.0);
  }
  final length = along[n - 1];
  final spacing = (length / 24).clamp(4.0, 16.0);
  final xs = <double>[], ys = <double>[];
  var from = 0, to = 0;
  for (var at = 0.0; at <= length + 1e-9; at += spacing) {
    while (from < n - 1 && along[from] < at - spacing / 2) {
      from++;
    }
    while (to < n - 1 && along[to + 1] <= at + spacing / 2) {
      to++;
    }
    var sx = 0.0, sy = 0.0;
    for (var k = from; k <= to; k++) {
      sx += route[k] % w;
      sy += route[k] ~/ w;
    }
    final count = to - from + 1;
    xs.add(sx / count);
    ys.add(sy / count);
  }
  var turn = 0.0;
  // The length along the points (the pixel steps make the route itself up
  // to a tenth longer than the line they draw), from end to end.
  var smooth = math.sqrt(
    (xs.first - route[0] % w) * (xs.first - route[0] % w) +
        (ys.first - route[0] ~/ w) * (ys.first - route[0] ~/ w),
  );
  var last = math.atan2(inY, inX);
  for (var k = 1; k < xs.length; k++) {
    final dx = xs[k] - xs[k - 1], dy = ys[k] - ys[k - 1];
    final d2 = dx * dx + dy * dy;
    if (d2 < 1e-9) continue;
    smooth += math.sqrt(d2);
    final heading = math.atan2(dy, dx);
    turn += (heading - last + 3 * math.pi) % (2 * math.pi) - math.pi;
    last = heading;
  }
  final ex = route[n - 1] % w - xs.last, ey = route[n - 1] ~/ w - ys.last;
  smooth += math.sqrt(ex * ex + ey * ey);
  turn +=
      (math.atan2(outY, outX) - last + 3 * math.pi) % (2 * math.pi) - math.pi;
  return (math.min(length, smooth), turn);
}

/// Whether the stroke from [b] round to [a] ([length] px, turning by [turn]
/// radians from [b] to [a]) ends at both ends with the curve it is drawn
/// with: both ends turning the same way round as the whole stroke, by about
/// as much a pixel (between half and twice as much). A spiral (tighter at one
/// end), an S or a stroke with straight ends (a box) is not carried on round.
bool _endsFollow(_End a, _End b, double length, double turn) {
  if (length <= 0 || turn.abs() < math.pi / 3) return false;
  final mean = turn.abs() / length;
  // Run out of [a], the stroke turns as it does from [b] to [a]; run out of
  // [b], the other way.
  final ka = a.k * turn.sign, kb = -b.k * turn.sign;
  return ka >= 0.5 * mean &&
      ka <= 2 * mean &&
      kb >= 0.5 * mean &&
      kb <= 2 * mean;
}

/// Whether the points between the [from]th and the [to]th of [xs], [ys]
/// all lie within [tolerance] px of the line between those two.
bool _within(
  List<double> xs,
  List<double> ys,
  int from,
  int to,
  double tolerance,
) {
  final ax = xs[from], ay = ys[from];
  final vx = xs[to] - ax, vy = ys[to] - ay;
  final length2 = vx * vx + vy * vy;
  if (length2 < 1e-12) return true;
  final limit = tolerance * tolerance * length2;
  for (var k = from + 1; k < to; k++) {
    final cross = (xs[k] - ax) * vy - (ys[k] - ay) * vx;
    if (cross * cross > limit) return false;
  }
  return true;
}

/// The way a stroke runs on past one of its loose ends, at the angle and
/// curve it ends with: points (canvas pixels) a [step] apart, from the end
/// on, as far as [limit] px, a turn of [turn] (radians), or the canvas's
/// edge.
class _Run {
  final List<double> xs;
  final List<double> ys;

  /// Each point's distance from the end, along the run.
  final List<double> along;

  /// Whether the run left the canvas (its last point is where it crossed
  /// the canvas's edge).
  final bool exited;

  _Run(this.xs, this.ys, this.along, this.exited);

  /// The run from ([x0], [y0]) the unit way ([tx], [ty]), turning by [k]
  /// radians a pixel (towards ([-ty], [tx]) when positive), on a canvas
  /// [width] × [height].
  factory _Run.on(
    double x0,
    double y0,
    double tx,
    double ty,
    double k,
    double limit,
    double step,
    int width,
    int height, {
    double turn = _maxTurn,
  }) {
    final xs = <double>[x0], ys = <double>[y0], along = <double>[0];
    final curved = k.abs() > 1e-6;
    final length = curved ? math.min(limit, turn / k.abs()) : limit;
    // On a curve, the points turn round the centre ([cx], [cy]).
    final cx = curved ? x0 - ty / k : 0.0, cy = curved ? y0 + tx / k : 0.0;
    final vx = x0 - cx, vy = y0 - cy;
    final right = width - 1.0, bottom = height - 1.0;
    var exited = false;
    final steps = (length / step).floor();
    // A step's turn, applied to the way from the centre one step at a time.
    final c = math.cos(k * step), sn = math.sin(k * step);
    var ux = vx, uy = vy;
    for (var n = 1; n <= steps; n++) {
      final s = n * step;
      double x, y;
      if (curved) {
        final turned = ux * c - uy * sn;
        uy = ux * sn + uy * c;
        ux = turned;
        x = cx + ux;
        y = cy + uy;
      } else {
        x = x0 + tx * s;
        y = y0 + ty * s;
      }
      if (x < 0 || y < 0 || x > right || y > bottom) {
        // Where the run crosses the canvas's edge, between the last point
        // and this one.
        final px = xs.last, py = ys.last;
        var t = 1.0;
        if (x < 0) t = math.min(t, -px / (x - px));
        if (x > right) t = math.min(t, (right - px) / (x - px));
        if (y < 0) t = math.min(t, -py / (y - py));
        if (y > bottom) t = math.min(t, (bottom - py) / (y - py));
        xs.add(px + t * (x - px));
        ys.add(py + t * (y - py));
        along.add(s - step + t * step);
        exited = true;
        break;
      }
      xs.add(x);
      ys.add(y);
      along.add(s);
    }
    return _Run(xs, ys, along, exited);
  }

  /// The run's points up to the [n]th (a copy).
  (List<double>, List<double>) upTo(int n) =>
      (xs.sublist(0, n + 1), ys.sublist(0, n + 1));
}

/// Where the runs [a] and [b] meet: the points ([i] of [a], [j] of [b]) the
/// two run to, and, where the runs cross, the point ([x], [y]) they cross
/// at (the runs end there); null when they do not come near each other.
///
/// The runs are followed from their ends on together, and the first place
/// either comes within reach of the other (within [base] px, and a little
/// more the farther both have run: two curves read off one circle part a
/// little where they meet) is where they meet. Just past that, a crossing is
/// taken in its place (two straight strokes meet at a sharp corner), or else
/// the nearest pair of points (of pairs about as near, the one the runs
/// reach first).
(int, int, double?, double?)? _meet(_Run a, _Run b, double base, double step) {
  final n = a.xs.length, m = b.xs.length;
  var found = -1;
  var window = 0;
  (int, int, double, double, double)? crossing;
  final near = <(int, int, double)>[];
  // Two segments a step long cross only where their ends are within two
  // steps of each other.
  final crossReach2 = 4 * step * step + 1e-9;

  /// Checks the pair; returns how far apart its points are.
  double check(int i, int j) {
    final dx = a.xs[i] - b.xs[j], dy = a.ys[i] - b.ys[j];
    final d2 = dx * dx + dy * dy;
    final reach = base + math.min(0.08 * (a.along[i] + b.along[j]), 6.0);
    if (d2 <= reach * reach) {
      if (found < 0) {
        found = math.max(i, j);
        window = (2 * reach / step).ceil() + 1;
      }
      near.add((i, j, math.sqrt(d2)));
    }
    if (i == 0 || j == 0 || d2 > crossReach2) return math.sqrt(d2);
    // The segments into the two points.
    final p0x = a.xs[i - 1], p0y = a.ys[i - 1];
    final rx = a.xs[i] - p0x, ry = a.ys[i] - p0y;
    final q0x = b.xs[j - 1], q0y = b.ys[j - 1];
    final sx = b.xs[j] - q0x, sy = b.ys[j] - q0y;
    final denominator = rx * sy - ry * sx;
    if (denominator.abs() < 1e-12) return math.sqrt(d2);
    final ox = q0x - p0x, oy = q0y - p0y;
    final t = (ox * sy - oy * sx) / denominator;
    final u = (ox * ry - oy * rx) / denominator;
    if (t < 0 || t > 1 || u < 0 || u > 1) return math.sqrt(d2);
    final along = math.max(
      a.along[i - 1] + t * (a.along[i] - a.along[i - 1]),
      b.along[j - 1] + u * (b.along[j] - b.along[j - 1]),
    );
    if (found < 0) {
      found = math.max(i, j);
      window = (2 * base / step).ceil() + 1;
    }
    final best = crossing;
    if (best == null || along < best.$5) {
      crossing = (i, j, p0x + t * rx, p0y + t * ry, along);
    }
    return math.sqrt(d2);
  }

  // Points along a run are no more than a step apart, so a pair farther
  // apart than [far] (beyond any reach, or a crossing) is followed by as many
  // more as the steps it would take to come within it.
  final far = math.max(base + 6.0, 2 * step);
  int skip(double d) {
    final steps = ((d - far) / step).floor();
    return steps > 1 ? steps : 1;
  }

  final levels = math.max(n, m);
  for (var level = 0; level < levels; level++) {
    if (found >= 0 && level > found + window) break;
    if (level < n) {
      for (var j = 0; j <= level && j < m;) {
        j += skip(check(level, j));
      }
    }
    if (level < m) {
      for (var i = 0; i < level && i < n;) {
        i += skip(check(i, level));
      }
    }
  }
  final cross = crossing;
  if (cross != null) return (cross.$1 - 1, cross.$2 - 1, cross.$3, cross.$4);
  if (near.isEmpty) return null;
  // The nearest pair, or one no more than half a pixel farther apart that
  // the runs reach sooner (runs along one curve from both ends come close
  // over a stretch: they meet at its start, not past each other).
  var closest = double.infinity;
  for (final (_, _, d) in near) {
    if (d < closest) closest = d;
  }
  (int, int, double)? best;
  for (final pair in near) {
    if (pair.$3 > closest + 0.5) continue;
    if (best == null || pair.$1 + pair.$2 < best.$1 + best.$2) best = pair;
  }
  return (best!.$1, best.$2, null, null);
}

/// The way along the canvas's edge (x, y, x, y, …) between two points on
/// it, ([ax], [ay]) and ([bx], [by]): straight along one side, or round the
/// corner between two sides; null for points on opposite sides.
List<double>? _alongEdge(
  double ax,
  double ay,
  double bx,
  double by,
  int width,
  int height,
) {
  final right = width - 1.0, bottom = height - 1.0;
  const near = 0.01;
  int sides(double x, double y) =>
      (x <= near ? 1 : 0) |
      (x >= right - near ? 2 : 0) |
      (y <= near ? 4 : 0) |
      (y >= bottom - near ? 8 : 0);
  final sa = sides(ax, ay), sb = sides(bx, by);
  if (sa == 0 || sb == 0) return null;
  if (sa & sb != 0) return [ax, ay, bx, by];
  // A corner both sides meet at.
  final both = sa | sb;
  final double? cx = both & 1 != 0
      ? 0
      : both & 2 != 0
      ? right
      : null;
  final double? cy = both & 4 != 0
      ? 0
      : both & 8 != 0
      ? bottom
      : null;
  if (cx == null || cy == null) return null;
  if ((both & 3) == 3 || (both & 12) == 12) return null;
  return [ax, ay, cx, cy, bx, by];
}

/// A loose end of a centre line: its [pixel], the [component] (connected
/// centre line) it is on, the stroke's [width] near it, the unit way
/// ([dx], [dy]) the stroke runs out of it seen from a little way back, the
/// way ([tx], [ty]) and curve [k] it ends with, and whether it is the end of
/// a [stroke] (not the corner of a filled shape).
class _End {
  final int pixel;
  final int component;
  final double width;
  final double dx;
  final double dy;

  /// The unit way the stroke runs out of the end, at the end itself.
  final double tx;
  final double ty;

  /// How much the stroke turns as it runs out of the end, in radians a
  /// pixel: positive towards ([-ty], [tx]), 0 for a straight stroke.
  final double k;
  final bool stroke;

  const _End(
    this.pixel,
    this.component,
    this.width,
    this.dx,
    this.dy,
    this.tx,
    this.ty,
    this.k,
    this.stroke,
  );
}

/// A thinned line picture (1 px centre lines; its outermost pixels empty).
class _Skeleton {
  final Uint8List on;
  final int w;
  final int h;

  /// The eight neighbours' offsets, in the order of [_bits]'s bits: NW, N,
  /// NE, W, E, SW, S, SE.
  final List<int> around;

  /// The line's pixels when it was made (some may have been taken out since).
  final Int32List _all;

  /// Which walk (or search) last went through each pixel.
  final Int32List _seen;
  int _walkId = 0;

  /// A mark for each pixel (of the whole picture, not just the line) that a
  /// search sets to [newStamp] where it has been.
  Int32List get stamps => _seen;

  /// A mark no pixel of [stamps] has yet.
  int newStamp() => ++_walkId;

  _Skeleton(this.on, this.w, this.h)
    : around = [-w - 1, -w, -w + 1, -1, 1, w - 1, w, w + 1],
      _all = _onPixels(on),
      _seen = Int32List(on.length);

  static Int32List _onPixels(Uint8List on) {
    var count = 0;
    for (var p = 0; p < on.length; p++) {
      if (on[p] != 0) count++;
    }
    final pixels = Int32List(count);
    var k = 0;
    for (var p = 0; p < on.length; p++) {
      if (on[p] != 0) pixels[k++] = p;
    }
    return pixels;
  }

  /// Which of [p]'s neighbours are on the line, one bit each.
  int _bits(int p) {
    final up = p - w, down = p + w;
    return (on[up - 1] != 0 ? 1 : 0) |
        (on[up] != 0 ? 2 : 0) |
        (on[up + 1] != 0 ? 4 : 0) |
        (on[p - 1] != 0 ? 8 : 0) |
        (on[p + 1] != 0 ? 16 : 0) |
        (on[down - 1] != 0 ? 32 : 0) |
        (on[down] != 0 ? 64 : 0) |
        (on[down + 1] != 0 ? 128 : 0);
  }

  /// How many lines leave [p]: the groups of touching neighbours (a
  /// diagonal step's corner pixel touches both sides, so it is one line);
  /// a pixel of a 2 × 2 knot is a junction.
  int degree(int p) => _degrees[_bits(p)];

  /// [degree] for each set of neighbours.
  static final Uint8List _degrees = () {
    const offsets = [
      (-1, -1),
      (0, -1),
      (1, -1),
      (-1, 0),
      (1, 0),
      (-1, 1),
      (0, 1),
      (1, 1),
    ];
    bool has(int bits, int k) => bits & (1 << k) != 0;
    final table = Uint8List(256);
    for (var bits = 1; bits < 256; bits++) {
      if ((has(bits, 4) && has(bits, 6) && has(bits, 7)) ||
          (has(bits, 3) && has(bits, 5) && has(bits, 6)) ||
          (has(bits, 1) && has(bits, 2) && has(bits, 4)) ||
          (has(bits, 0) && has(bits, 1) && has(bits, 3))) {
        table[bits] = 3;
        continue;
      }
      final group = List<int>.generate(8, (k) => k);
      int find(int k) {
        while (group[k] != k) {
          k = group[k] = group[group[k]];
        }
        return k;
      }

      for (var a = 0; a < 8; a++) {
        if (!has(bits, a)) continue;
        for (var b = a + 1; b < 8; b++) {
          if (!has(bits, b)) continue;
          final (ax, ay) = offsets[a];
          final (bx, by) = offsets[b];
          if ((ax - bx).abs() <= 1 && (ay - by).abs() <= 1) {
            group[find(a)] = find(b);
          }
        }
      }
      table[bits] = {
        for (var k = 0; k < 8; k++)
          if (has(bits, k)) find(k),
      }.length;
    }
    return table;
  }();

  /// How many of the eight neighbours each set of neighbours has.
  static final Uint8List _counts = () {
    final table = Uint8List(256);
    for (var bits = 1; bits < 256; bits++) {
      table[bits] = table[bits >> 1] + (bits & 1);
    }
    return table;
  }();

  /// Takes out the odd extra pixel thinning leaves at a diagonal step (the
  /// corner of an L of three pixels), so each pixel along a line touches
  /// just the one before and the one after.
  void removeRedundantSteps() {
    // A step's corner touches the line above or below (N, S) and to a side
    // (W, E); a line's end pixel beside the next one does not.
    const vertical = 2 | 64, side = 8 | 16;
    for (var pass = 0; pass < 8; pass++) {
      var removed = false;
      for (final p in _all) {
        if (on[p] == 0) continue;
        final bits = _bits(p);
        final count = _counts[bits];
        if (count < 2 || count > 3 || _degrees[bits] != 1) continue;
        if (bits & vertical == 0 || bits & side == 0) continue;
        on[p] = 0;
        removed = true;
      }
      if (!removed) break;
    }
  }

  /// Walks from the loose end [start] along its line, for up to [limit]
  /// px or to a junction or the line's other end: the pixels walked (from
  /// [start] on, the junction last), each one's distance along the line,
  /// and whether it stopped at a junction.
  ({List<int> pixels, List<double> along, bool junction}) walk(
    int start,
    double limit,
  ) {
    final id = newStamp();
    final pixels = <int>[start];
    final along = <double>[0];
    _seen[start] = id;
    var length = 0.0;
    var current = start;
    while (length < limit) {
      var next = -1;
      var nextStraight = false;
      for (var k = 0; k < 8; k++) {
        final q = current + around[k];
        if (on[q] == 0 || _seen[q] == id) continue;
        // Prefer a side neighbour (the corner of a diagonal step is the same
        // line).
        final straight = k == 1 || k == 3 || k == 4 || k == 6;
        if (next == -1 || (straight && !nextStraight)) {
          next = q;
          nextStraight = straight;
        }
      }
      if (next == -1) break;
      length += nextStraight ? 1.0 : math.sqrt2;
      pixels.add(next);
      along.add(length);
      _seen[next] = id;
      if (degree(next) >= 3) {
        return (pixels: pixels, along: along, junction: true);
      }
      current = next;
    }
    return (pixels: pixels, along: along, junction: false);
  }

  /// Takes off the short branches thinning sprouts off a line at a bump, a
  /// corner or a square end: a piece from a loose end to a junction shorter
  /// than the line is wide there ([depth] in thirds of a pixel).
  void pruneSpurs(Uint16List depth) {
    for (var round = 0; round < 3; round++) {
      var removed = false;
      for (final p in _all) {
        if (on[p] == 0 || degree(p) != 1) continue;
        final walked = walk(p, _maxStrokeWidth);
        if (!walked.junction) continue;
        final junction = walked.pixels.last;
        final halfWidth = depth[junction] / 3;
        if (walked.along.last > 1.5 * halfWidth + 2) continue;
        for (var k = 0; k < walked.pixels.length - 1; k++) {
          on[walked.pixels[k]] = 0;
        }
        removed = true;
      }
      if (!removed) break;
    }
  }

  /// Every loose end, with the stroke's width and way near it ([depth] in
  /// thirds of a pixel).
  List<_End> looseEnds(Uint16List depth) {
    final component = Int32List(on.length);
    final queue = <int>[];
    var components = 0;
    final ends = <_End>[];
    for (final start in _all) {
      if (on[start] == 0 || component[start] != 0) continue;
      components++;
      queue
        ..clear()
        ..add(start);
      component[start] = components;
      for (var head = 0; head < queue.length; head++) {
        final p = queue[head];
        for (final o in around) {
          final q = p + o;
          if (on[q] == 0 || component[q] != 0) continue;
          component[q] = components;
          queue.add(q);
        }
      }
    }
    for (final p in _all) {
      if (on[p] == 0 || degree(p) != 1) continue;
      var walked = walk(p, 40);
      var nearDepth = 0, farDepth = 0;
      for (var k = 0; k < walked.pixels.length; k++) {
        if (walked.along[k] > 40) break;
        final d = depth[walked.pixels[k]];
        if (walked.along[k] <= 16 && d > nearDepth) nearDepth = d;
        if (d > farDepth) farDepth = d;
      }
      final width = math.max(1.0, 2 * nearDepth / 3 - 1);
      // A stroke is longer than it is wide: the centre line left of a dot
      // or a small filled patch (an eye) is not, and joining it would cut
      // the paper round it.
      final run = math.min(walked.along.last, 40.0);
      final stroke =
          2 * farDepth / 3 - 1 <= _maxStrokeWidth &&
          run >= math.min(2 * width + 2, 38);
      // The way the stroke runs out of the end, seen from a little way back.
      final back = (width + 2).clamp(3.0, 12.0);
      var k = 0;
      while (k + 1 < walked.pixels.length && walked.along[k] < back) {
        k++;
      }
      var dx = 0.0, dy = 0.0;
      if (k > 0) {
        final tail = walked.pixels[k];
        dx = (p % w - tail % w).toDouble();
        dy = (p ~/ w - tail ~/ w).toDouble();
        final length = math.sqrt(dx * dx + dy * dy);
        dx /= length;
        dy /= length;
      }
      // A wide stroke's curve is read off more of it.
      final span = (10 * width + 10).clamp(24.0, 72.0);
      if (span > 40 && !walked.junction && walked.along.last >= 40) {
        walked = walk(p, span);
      }
      final (tx, ty, curve) = _endsWith(walked, p, span, dx, dy);
      ends.add(_End(p, component[p], width, dx, dy, tx, ty, curve, stroke));
    }
    return ends;
  }

  /// The way (a unit vector) and curve (radians a pixel) a stroke ends
  /// with at the loose end [p], from its centre line [walked] back from the
  /// end: the circle through the middles of the three thirds of its last
  /// [reach] px (a few line widths), which evens out the pixel steps and a
  /// hand's jitter (a straight line where the three are in line). The way
  /// ([dx], [dy]) seen from a little way back, and no curve, where too
  /// little of the stroke is left to tell.
  (double, double, double) _endsWith(
    ({List<int> pixels, List<double> along, bool junction}) walked,
    int p,
    double reach,
    double dx,
    double dy,
  ) {
    final span = math.min(reach, walked.along.last);
    if (span < 9) return (dx, dy, 0);
    var sx1 = 0.0, sy1 = 0.0, sx2 = 0.0, sy2 = 0.0, sx3 = 0.0, sy3 = 0.0;
    var n1 = 0, n2 = 0, n3 = 0;
    final first = span / 3, second = 2 * span / 3;
    for (var k = 0; k < walked.pixels.length; k++) {
      final a = walked.along[k];
      if (a > span) break;
      final q = walked.pixels[k];
      final x = (q % w).toDouble(), y = (q ~/ w).toDouble();
      if (a < first) {
        sx1 += x;
        sy1 += y;
        n1++;
      } else if (a < second) {
        sx2 += x;
        sy2 += y;
        n2++;
      } else {
        sx3 += x;
        sy3 += y;
        n3++;
      }
    }
    if (n1 == 0 || n2 == 0 || n3 == 0) return (dx, dy, 0);
    // From the farthest middle (3) to the nearest (1), the way the stroke
    // runs out.
    final x1 = sx1 / n1, y1 = sy1 / n1;
    final x2 = sx2 / n2, y2 = sy2 / n2;
    final x3 = sx3 / n3, y3 = sy3 / n3;
    final chordX = x1 - x3, chordY = y1 - y3;
    final chord = math.sqrt(chordX * chordX + chordY * chordY);
    if (chord < 1e-6) return (dx, dy, 0);
    final cross = (x2 - x3) * (y1 - y2) - (y2 - y3) * (x1 - x2);
    // How far the middle one stands off the line through the other two: a
    // fraction of a pixel is the pixel steps, not a curve.
    if (cross.abs() / chord < 0.35) return (chordX / chord, chordY / chord, 0);
    final l12 = math.sqrt((x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2));
    final l23 = math.sqrt((x2 - x3) * (x2 - x3) + (y2 - y3) * (y2 - y3));
    final curve = 2 * cross / (l12 * l23 * chord);
    // The circle's centre, and the way round it at the end.
    final d = 2 * (x1 * (y2 - y3) + x2 * (y3 - y1) + x3 * (y1 - y2));
    if (d.abs() < 1e-9) return (chordX / chord, chordY / chord, 0);
    final m1 = x1 * x1 + y1 * y1, m2 = x2 * x2 + y2 * y2;
    final m3 = x3 * x3 + y3 * y3;
    final cx = (m1 * (y2 - y3) + m2 * (y3 - y1) + m3 * (y1 - y2)) / d;
    final cy = (m1 * (x3 - x2) + m2 * (x1 - x3) + m3 * (x2 - x1)) / d;
    final rx = (p % w - cx) * curve, ry = (p ~/ w - cy) * curve;
    final length = math.sqrt(rx * rx + ry * ry);
    if (length < 1e-9) return (chordX / chord, chordY / chord, 0);
    return (-ry / length, rx / length, curve);
  }

  /// The pixels along the line from [a] to [b] (the shortest way, both
  /// included), or null when they are not on one line.
  List<int>? route(int a, int b) {
    final from = <int, int>{a: -1};
    final queue = <int>[a];
    for (var head = 0; head < queue.length; head++) {
      final p = queue[head];
      if (p == b) break;
      for (final o in around) {
        final q = p + o;
        if (on[q] == 0 || from.containsKey(q)) continue;
        from[q] = p;
        queue.add(q);
      }
    }
    if (!from.containsKey(b)) return null;
    final route = <int>[];
    for (var p = b; p != -1; p = from[p]!) {
      route.add(p);
    }
    return route;
  }
}

/// The pixels of [joins] ([width] × [height]) that a fill reaches: those
/// beside a [filled] pixel, and the join pixels beyond them along the same
/// joins. A join stands where a line would be, so the fill runs under it
/// (as it runs under a line) instead of leaving its shape unpainted.
List<int> joinPixelsReached(
  Uint8List joins,
  int width,
  int height,
  bool Function(int pixel) filled,
) {
  final reached = <int>[];
  final taken = Uint8List(joins.length);
  for (var p = 0; p < joins.length; p++) {
    if (joins[p] == 0) continue;
    final x = p % width;
    if ((x > 0 && filled(p - 1)) ||
        (x < width - 1 && filled(p + 1)) ||
        (p >= width && filled(p - width)) ||
        (p < joins.length - width && filled(p + width))) {
      taken[p] = 1;
      reached.add(p);
    }
  }
  for (var head = 0; head < reached.length; head++) {
    final p = reached[head];
    final x = p % width;
    void visit(int q) {
      if (joins[q] == 0 || taken[q] != 0) return;
      taken[q] = 1;
      reached.add(q);
    }

    if (x > 0) visit(p - 1);
    if (x < width - 1) visit(p + 1);
    if (p >= width) visit(p - width);
    if (p < joins.length - width) visit(p + width);
  }
  return reached;
}
