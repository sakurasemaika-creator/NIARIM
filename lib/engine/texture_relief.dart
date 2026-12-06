import 'dart:math' as math;
import 'dart:typed_data';

import 'distance_field.dart';

/// A soft relief read from a drawing, for lighting a flat picture as if it
/// were a material (質感変更).
///
/// Every drawn shape rises from the edge of the paint (where it meets
/// transparency): steeply at first, levelling out towards its middle, like
/// a stamped or inflated piece. Each separate shape rises to its own
/// height, so a small star and a whole figure both get a rounded profile.
/// Line art drawn on the layer is engraved into that surface as a narrow
/// groove. Where nothing marks an edge (a picture with no transparency and
/// no lines) the surface is flat.
class TextureRelief {
  TextureRelief._(this.normals, this.width, this.height, this.scale, this.flat);

  /// The unit surface normal of each point of the relief: x, y and z one
  /// after another (x to the right, y down, z towards the viewer). Flat is
  /// (0, 0, 1). The relief is [width] × [height] points, each covering
  /// [scale] × [scale] pixels of the picture.
  final Float32List normals;

  /// The size of the relief in points (see [normals]).
  final int width, height;

  /// How many pixels of the picture each point covers along each side.
  final int scale;

  /// Whether every normal is (0, 0, 1).
  final bool flat;

  /// For each of [pictureWidth] columns of the picture: the relief column
  /// at or to the left of its centre, the one to its right, and how far
  /// between the two the centre lies (0–1). [rowsAcross] gives the same for
  /// the rows: what the relief says at a pixel is the four points around it
  /// weighted together.
  (Int32List, Int32List, Float32List) columnsAcross(int pictureWidth) =>
      _across(pictureWidth, width);

  /// The rows' counterpart of [columnsAcross] for [pictureHeight] rows.
  (Int32List, Int32List, Float32List) rowsAcross(int pictureHeight) =>
      _across(pictureHeight, height);

  (Int32List, Int32List, Float32List) _across(int count, int points) {
    final before = Int32List(count);
    final after = Int32List(count);
    final share = Float32List(count);
    final last = points - 1.0;
    for (var k = 0; k < count; k++) {
      var at = (k + 0.5) / scale - 0.5;
      if (at < 0) at = 0;
      if (at > last) at = last;
      final low = at.toInt();
      before[k] = low;
      after[k] = low + 1 < points ? low + 1 : low;
      share[k] = at - low;
    }
    return (before, after, share);
  }

  /// The relief of a picture of [width] × [height] pixels whose straight
  /// RGBA is [rgba].
  ///
  /// A pixel under half opaque is outside the paint. [lineShare] is how
  /// much of each pixel is line art (0–1); half
  /// or more is the bottom of a groove. [steepness] is the slope (its
  /// tangent) at the edge of the paint and [rounding] how quickly it levels
  /// out towards the middle (1: evenly; more keeps the steep part close to
  /// the edge). [grooveSlope] is the slope beside a line and [grooveWidth]
  /// (pixels) how far the groove reaches. [smoothing] is the radius, in
  /// pixels, the groove is softened over.
  ///
  /// A large picture's relief is worked out on a smaller copy (no more than
  /// about [_workPixels] points, see [scale]): the relief is smooth, so the
  /// copy loses nothing that shows.
  static TextureRelief of(
    Uint8List rgba,
    Float32List lineShare,
    int width,
    int height, {
    required double steepness,
    required double rounding,
    required double grooveSlope,
    required double grooveWidth,
    int smoothing = 2,
  }) {
    final n = width * height;
    final f = n <= _workPixels ? 1 : math.sqrt(n / _workPixels).ceil();
    if (f == 1) {
      return _of(
        rgba,
        4,
        lineShare,
        width,
        height,
        1,
        steepness: steepness,
        rounding: rounding,
        grooveSlope: grooveSlope,
        grooveWidth: grooveWidth,
        smoothing: smoothing,
      );
    }
    // The smaller copy: each of its points covers f × f of the picture,
    // with their average opacity and the most line art among them.
    final w = (width + f - 1) ~/ f, h = (height + f - 1) ~/ f;
    final sums = Int32List(w * h);
    final smallLines = Float32List(w * h);
    for (var y = 0; y < height; y++) {
      final cells = (y ~/ f) * w;
      final row = y * width;
      for (var cx = 0; cx < w; cx++) {
        final from = cx * f;
        final to = from + f < width ? from + f : width;
        var sum = 0;
        var most = 0.0;
        for (var x = from; x < to; x++) {
          final p = row + x;
          sum += rgba[p * 4 + 3];
          final line = lineShare[p];
          if (line > most) most = line;
        }
        final c = cells + cx;
        sums[c] += sum;
        if (most > smallLines[c]) smallLines[c] = most;
      }
    }
    final smallAlpha = Uint8List(w * h);
    for (var cy = 0; cy < h; cy++) {
      final rows = math.min(f, height - cy * f);
      for (var cx = 0; cx < w; cx++) {
        final count = rows * math.min(f, width - cx * f);
        smallAlpha[cy * w + cx] = sums[cy * w + cx] ~/ count;
      }
    }
    return _of(
      smallAlpha,
      1,
      smallLines,
      w,
      h,
      f,
      steepness: steepness,
      rounding: rounding,
      grooveSlope: grooveSlope,
      grooveWidth: grooveWidth / f,
      smoothing: math.max(1, (smoothing / f).round()),
    );
  }

  static TextureRelief _of(
    Uint8List alpha,
    int stride,
    Float32List lineShare,
    int width,
    int height,
    int scale, {
    required double steepness,
    required double rounding,
    required double grooveSlope,
    required double grooveWidth,
    required int smoothing,
  }) {
    final n = width * height;
    final normals = Float32List(n * 3);
    for (var p = 2; p < normals.length; p += 3) {
      normals[p] = 1;
    }
    if (n == 0) return TextureRelief._(normals, width, height, scale, true);

    // Only the paint and a margin around it can lean: the work is done on
    // that part of the picture.
    var left = width, right = -1, top = height, bottom = -1;
    var outsideCount = 0;
    final outsideAll = Uint8List(n);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final p = y * width + x;
        if (alpha[p * stride + stride - 1] < 128) {
          outsideAll[p] = 1;
          outsideCount++;
          continue;
        }
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
    if (right < 0) {
      return TextureRelief._(normals, width, height, scale, true);
    }
    const margin = _widest + 2;
    left = math.max(0, left - margin);
    top = math.max(0, top - margin);
    right = math.min(width - 1, right + margin);
    bottom = math.min(height - 1, bottom + margin);
    final w = right - left + 1, h = bottom - top + 1, m = w * h;

    final outside = Uint8List(m);
    final line = Uint8List(m);
    var lineCount = 0;
    for (var y = 0; y < h; y++) {
      final from = (y + top) * width + left;
      for (var x = 0; x < w; x++) {
        final q = y * w + x;
        outside[q] = outsideAll[from + x];
        if (lineShare[from + x] >= 0.5) {
          line[q] = 1;
          lineCount++;
        }
      }
    }

    final surface = Float32List(m);
    var shaped = false;
    if (outsideCount > 0) {
      shaped = true;
      final distance = distanceToSeeds(outside, w, h);
      // Each separate shape rises to its own deepest distance from the
      // edge.
      final region = Int32List(m)..fillRange(0, m, -1);
      final stack = Int32List(m);
      final members = Int32List(m);
      const steps = 4096;
      final profile = Float32List(steps + 1);
      for (var k = 0; k <= steps; k++) {
        profile[k] =
            (1 - math.pow(1 - k / steps, rounding + 1)).toDouble() *
            steepness /
            (rounding + 1);
      }
      for (var start = 0; start < m; start++) {
        if (outside[start] != 0 || region[start] != -1) continue;
        var depth = 0, count = 0;
        stack[depth++] = start;
        region[start] = start;
        var most = 0.0;
        while (depth > 0) {
          final p = stack[--depth];
          members[count++] = p;
          final d = distance[p];
          if (d > most) most = d;
          final x = p % w;
          if (x > 0 && outside[p - 1] == 0 && region[p - 1] == -1) {
            region[p - 1] = start;
            stack[depth++] = p - 1;
          }
          if (x < w - 1 && outside[p + 1] == 0 && region[p + 1] == -1) {
            region[p + 1] = start;
            stack[depth++] = p + 1;
          }
          if (p >= w && outside[p - w] == 0 && region[p - w] == -1) {
            region[p - w] = start;
            stack[depth++] = p - w;
          }
          if (p + w < m && outside[p + w] == 0 && region[p + w] == -1) {
            region[p + w] = start;
            stack[depth++] = p + w;
          }
        }
        final toStep = steps / most;
        for (var k = 0; k < count; k++) {
          final p = members[k];
          final at = distance[p] * toStep;
          surface[p] = most * profile[at >= steps ? steps : at.toInt()];
        }
      }

      // Deep inside a shape the surface is softened over a wider reach (in
      // proportion to the distance from the edge), so the ridges where the
      // slopes from opposite edges meet are rounded off; near the edge it
      // stays crisp.
      final levels = [for (final r in _levels) _boxBlur(surface, w, h, r)];
      final quarters = (_widest / _reachPerPixel * 4).ceil();
      final pick = Int32List(quarters + 1);
      final weight = Float32List(quarters + 1);
      for (var k = 0; k <= quarters; k++) {
        final reach = (k / 4 * _reachPerPixel).clamp(
          _levels.first.toDouble(),
          _widest.toDouble(),
        );
        var at = 0;
        while (at < _levels.length - 2 && reach > _levels[at + 1]) {
          at++;
        }
        final a = math.log(_levels[at]), b = math.log(_levels[at + 1]);
        pick[k] = at;
        weight[k] = (math.log(reach) - a) / (b - a);
      }
      for (var p = 0; p < m; p++) {
        final q = (distance[p] * 4).toInt();
        final k = q > quarters ? quarters : q;
        final at = pick[k];
        final low = levels[at][p];
        surface[p] = low + (levels[at + 1][p] - low) * weight[k];
      }
    }

    // Line art: a groove whose bottom is the middle of the line.
    if (lineCount > 0 && lineCount < m) {
      shaped = true;
      final distance = distanceToSeeds(line, w, h);
      final reach = grooveWidth * 8;
      const perPixel = 8;
      final count = (reach * perPixel).ceil();
      final shape = Float32List(count + 1);
      final depth = grooveSlope * grooveWidth;
      for (var k = 0; k <= count; k++) {
        shape[k] = -depth * math.exp(-k / perPixel / grooveWidth);
      }
      final groove = Float32List(m);
      for (var p = 0; p < m; p++) {
        final at = distance[p] * perPixel;
        if (at < count) groove[p] = shape[at.toInt()];
      }
      final soft = _boxBlur(groove, w, h, smoothing);
      for (var p = 0; p < m; p++) {
        surface[p] += soft[p];
      }
    }
    if (!shaped) return TextureRelief._(normals, width, height, scale, true);

    var anyTilt = false;
    for (var y = 0; y < h; y++) {
      final row = y * w;
      final up = y > 0 ? row - w : row;
      final down = y < h - 1 ? row + w : row;
      final ySpan = (y > 0 ? 1 : 0) + (y < h - 1 ? 1 : 0);
      final out = ((y + top) * width + left) * 3;
      for (var x = 0; x < w; x++) {
        final l = x > 0 ? x - 1 : x;
        final r = x < w - 1 ? x + 1 : x;
        final xSpan = r - l;
        final gx = xSpan == 0
            ? 0.0
            : (surface[row + r] - surface[row + l]) / xSpan;
        final gy = ySpan == 0
            ? 0.0
            : (surface[down + x] - surface[up + x]) / ySpan;
        if (gx == 0 && gy == 0) continue;
        final inv = 1 / math.sqrt(gx * gx + gy * gy + 1);
        final at = out + x * 3;
        normals[at] = -gx * inv;
        normals[at + 1] = -gy * inv;
        normals[at + 2] = inv;
        anyTilt = true;
      }
    }
    return TextureRelief._(normals, width, height, scale, !anyTilt);
  }
}

/// The radii (pixels) the shapes' surfaces are softened over, from the
/// edge inwards: a pixel this many times its distance from the edge.
const _levels = [1, 4, 16];

/// The most pixels the relief is worked out on (see [TextureRelief.of]).
const _workPixels = 150000;
const _widest = 16;
const _reachPerPixel = 0.6;

/// A box average of [radius] pixels each way (clamped at the edges), with
/// running sums.
Float32List _boxBlur(Float32List src, int width, int height, int radius) {
  if (radius <= 0) return Float32List.fromList(src);
  final tmp = Float32List(width * height);
  final out = Float32List(width * height);
  for (var y = 0; y < height; y++) {
    final row = y * width;
    var sum = 0.0;
    var from = 0, to = -1;
    for (var x = 0; x < width; x++) {
      final want = x + radius < width ? x + radius : width - 1;
      while (to < want) {
        sum += src[row + ++to];
      }
      final start = x - radius > 0 ? x - radius : 0;
      while (from < start) {
        sum -= src[row + from++];
      }
      tmp[row + x] = sum / (to - from + 1);
    }
  }
  final sums = Float64List(width);
  var from = 0, to = -1;
  for (var y = 0; y < height; y++) {
    final want = y + radius < height ? y + radius : height - 1;
    while (to < want) {
      to++;
      final row = to * width;
      for (var x = 0; x < width; x++) {
        sums[x] += tmp[row + x];
      }
    }
    final start = y - radius > 0 ? y - radius : 0;
    while (from < start) {
      final row = from * width;
      for (var x = 0; x < width; x++) {
        sums[x] -= tmp[row + x];
      }
      from++;
    }
    final inv = 1 / (to - from + 1);
    final row = y * width;
    for (var x = 0; x < width; x++) {
      out[row + x] = sums[x] * inv;
    }
  }
  return out;
}
