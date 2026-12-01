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

/// The joins a fill uses to close the gaps left open in the line art [line]
/// ([width] × [height], one byte a pixel, non-zero for a line pixel): a
/// mask, one byte a pixel, set where a join runs over a pixel that is not a
/// line, or null when nothing is joined.
///
/// The lines are thinned to their centre lines (the short branches thinning
/// sprouts at a bump or a square end taken off) and joined in two ways:
///
/// * A loose end that stops just short of a line ahead of it (within three
///   line widths and a few pixels, and 60° of the way the stroke was going;
///   the line may be the same stroke's other end): the end, to the nearest
///   pixel of that line.
/// * A stroke with two loose ends neither of which was joined so (a C, a U,
///   an outline cut off by the edge of the canvas) that wraps round the gap
///   between its ends: the two ends, by a straight line.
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
  void join(
    int a,
    double ax,
    double ay,
    int b,
    double bx,
    double by,
    double r,
  ) {
    _drawCapsule(
      out,
      line,
      width,
      height,
      ax - 1 + minX,
      ay - 1 + minY,
      bx - 1 + minX,
      by - 1 + minY,
      r,
    );
    joined = true;
  }

  // An end that stops just short of a line ahead of it, to that line.
  final nearJoined = <_End>{};
  final reached = skeleton.stamps;
  final queue = <int>[];
  for (final end in ends) {
    if (!end.stroke) continue;
    final dx = end.dx, dy = end.dy;
    if (dx == 0 && dy == 0) continue;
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
    join(
      end.pixel,
      ex.toDouble(),
      ey.toDouble(),
      best,
      (best % w).toDouble(),
      (best ~/ w).toDouble(),
      math.max(1.0, end.width / 2),
    );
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
    join(
      a.pixel,
      ax,
      ay,
      b.pixel,
      bx,
      by,
      math.max(1.0, (a.width + b.width) / 4),
    );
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

/// A loose end of a centre line: its [pixel], the [component] (connected
/// centre line) it is on, the stroke's [width] near it, the unit way
/// ([dx], [dy]) the stroke runs out of it, and whether it is the end of a
/// [stroke] (not the corner of a filled shape).
class _End {
  final int pixel;
  final int component;
  final double width;
  final double dx;
  final double dy;
  final bool stroke;

  const _End(
    this.pixel,
    this.component,
    this.width,
    this.dx,
    this.dy,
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
      final walked = walk(p, 40);
      var nearDepth = 0, farDepth = 0;
      for (var k = 0; k < walked.pixels.length; k++) {
        final d = depth[walked.pixels[k]];
        if (walked.along[k] <= 16 && d > nearDepth) nearDepth = d;
        if (d > farDepth) farDepth = d;
      }
      final width = math.max(1.0, 2 * nearDepth / 3 - 1);
      // A stroke is longer than it is wide: the centre line left of a dot
      // or a small filled patch (an eye) is not, and joining it would cut
      // the paper round it.
      final run = walked.along.last;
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
      ends.add(_End(p, component[p], width, dx, dy, stroke));
    }
    return ends;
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
