import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'filter_engine.dart';
import 'tile_manager.dart';

/// How strongly the finger (warp), blur and mosaic tools work, from
/// [min] to [max]. The range they reach is the tool's size.
abstract final class FingerToolStrength {
  static const int min = 1;
  static const int max = 100;

  /// The pixels follow the finger all the way.
  static const int warpDefault = 100;
  static const int blurDefault = 25;
  static const int mosaicDefault = 25;

  /// The share of the finger's movement the pixels under its centre follow.
  static double warpFollow(int strength) => strength.clamp(min, max) / 100;

  /// The strength given to [FilterEngine.applyGaussianBlur] for one dab
  /// (about three standard deviations, in pixels).
  static double blurStrength(int strength) =>
      math.max(1.0, strength.clamp(min, max) / 4);

  /// The side of the mosaic's blocks in canvas pixels (2 to 40).
  static int mosaicBlock(int strength) =>
      (2 + (strength.clamp(min, max) - 1) * 38 / 99).round();
}

/// One stroke of the finger (warp) tool: the pixels near the finger are
/// pushed the way it moves, most at its centre and none at the edge of its
/// reach.
class FingerWarpStroke {
  FingerWarpStroke({
    required this.tiles,
    required this.layerKey,
    required this.buffer,
  });

  final TileManager tiles;
  final String layerKey;

  /// The layer's pixels as the stroke has left them so far (the whole
  /// canvas, premultiplied RGBA).
  final Uint8List buffer;

  /// What the pixels a push reads were before it (only the part it reads).
  Uint8List _before = Uint8List(0);
  final Map<int, Uint8List> _written = {};

  /// Pushes the pixels within [radius] of [center] by [delta] times
  /// [follow] (times a smooth falloff to the edge). Pixels outside
  /// [selection] (a canvas-sized mask, 0 = outside) stay. Returns whether a
  /// tile was written.
  bool push(
    ui.Offset center,
    ui.Offset delta, {
    required double radius,
    double follow = 1,
    Uint8List? selection,
  }) {
    final w = tiles.canvasWidth;
    final h = tiles.canvasHeight;
    if (radius < 2) return false;
    final minX = (center.dx - radius).floor().clamp(0, w - 1);
    final maxX = (center.dx + radius).ceil().clamp(0, w - 1);
    final minY = (center.dy - radius).floor().clamp(0, h - 1);
    final maxY = (center.dy + radius).ceil().clamp(0, h - 1);
    if (minX > maxX || minY > maxY) return false;
    final pushX = delta.dx * follow;
    final pushY = delta.dy * follow;

    // Every pixel a sample reads lies within the push of the pixels written
    // (and one more for the interpolation): only that part is kept as it was
    // before this push (the whole canvas was copied on every move).
    final reachX = pushX.abs().ceil() + 2;
    final reachY = pushY.abs().ceil() + 2;
    final left = math.max(0, minX - reachX);
    final right = math.min(w - 1, maxX + reachX);
    final top = math.max(0, minY - reachY);
    final bottom = math.min(h - 1, maxY + reachY);
    final span = right - left + 1;
    final rows = bottom - top + 1;
    if (_before.length < span * rows * 4) {
      _before = Uint8List(span * rows * 4);
    }
    final before = _before;
    for (var y = top; y <= bottom; y++) {
      final from = (y * w + left) * 4;
      before.setRange(
        (y - top) * span * 4,
        (y - top + 1) * span * 4,
        buffer,
        from,
      );
    }

    const size = TileManager.tileSize;
    _written.clear();
    var changed = false;
    final cx = center.dx;
    final cy = center.dy;
    for (var y = minY; y <= maxY; y++) {
      final dy = y - cy;
      final dy2 = dy * dy;
      final ty = y ~/ size;
      final tileRow = (y - ty * size) * size;
      for (var x = minX; x <= maxX; x++) {
        final dx = x - cx;
        final dist = math.sqrt(dx * dx + dy2);
        if (dist > radius || (selection != null && selection[y * w + x] == 0)) {
          continue;
        }
        final t = 1.0 - (dist / radius);
        final falloff = t * t * (3.0 - 2.0 * t); // smoothstep
        if (falloff <= 0) continue;
        final srcX = x - pushX * falloff;
        final srcY = y - pushY * falloff;
        final idx = (y * w + x) * 4;
        _sample(before, left, top, span, w, h, srcX, srcY, buffer, idx);
        final tx = x ~/ size;
        final tile = _written[tx] ??= tiles.getOrCreateTile(layerKey, tx, ty);
        final ti = (tileRow + x - tx * size) * 4;
        tile[ti] = buffer[idx];
        tile[ti + 1] = buffer[idx + 1];
        tile[ti + 2] = buffer[idx + 2];
        tile[ti + 3] = buffer[idx + 3];
      }
      if (y == maxY || (y + 1) % size == 0) {
        // The row of tiles is done.
        for (final tx in _written.keys) {
          tiles.markDirty(layerKey, tx, ty);
        }
        if (_written.isNotEmpty) changed = true;
        _written.clear();
      }
    }
    return changed;
  }

  /// The colour at ([x], [y]) (canvas pixels, between pixels interpolated)
  /// of the pixels kept in [before] (the rows from [top], the columns from
  /// [left], [span] wide), written to [out] at [at]. Outside the canvas it
  /// is the nearest edge pixel, and transparent further than a pixel out.
  static void _sample(
    Uint8List before,
    int left,
    int top,
    int span,
    int w,
    int h,
    double x,
    double y,
    Uint8List out,
    int at,
  ) {
    if (x < 0 || y < 0 || x >= w - 1 || y >= h - 1) {
      final ix = x.round().clamp(0, w - 1);
      final iy = y.round().clamp(0, h - 1);
      if (x < -1 || y < -1 || x > w || y > h) {
        out[at] = 0;
        out[at + 1] = 0;
        out[at + 2] = 0;
        out[at + 3] = 0;
        return;
      }
      final idx = ((iy - top) * span + (ix - left)) * 4;
      out[at] = before[idx];
      out[at + 1] = before[idx + 1];
      out[at + 2] = before[idx + 2];
      out[at + 3] = before[idx + 3];
      return;
    }
    final x0 = x.floor();
    final y0 = y.floor();
    final fx = x - x0;
    final fy = y - y0;
    final i00 = ((y0 - top) * span + (x0 - left)) * 4;
    final i10 = i00 + 4;
    final i01 = i00 + span * 4;
    final i11 = i01 + 4;
    for (var c = 0; c < 4; c++) {
      final upper = before[i00 + c] * (1 - fx) + before[i10 + c] * fx;
      final lower = before[i01 + c] * (1 - fx) + before[i11 + c] * fx;
      final v = (upper * (1 - fy) + lower * fy).round();
      out[at + c] = v < 0 ? 0 : (v > 255 ? 255 : v);
    }
  }
}

/// One dab of the blur or mosaic tool: the pixels within [radius] of
/// [center] (outside [selection], a canvas-sized mask with 0 outside, they
/// stay) are replaced by the blurred ([blurStrength]) or mosaicked ([block]
/// pixels a side, on one grid over the canvas) pixels around them. Returns
/// whether a tile was written.
bool blurOrMosaicDab(
  TileManager tiles,
  String layerKey,
  ui.Offset center, {
  required int radius,
  required bool mosaic,
  double blurStrength = 1,
  int block = 2,
  Uint8List? selection,
  FilterEngine? engine,
}) {
  final w = tiles.canvasWidth;
  final h = tiles.canvasHeight;
  final cx = center.dx.round();
  final cy = center.dy.round();
  // The filter reads the real pixels around the circle too (only the
  // circle was read before, the rest stayed transparent, and the blur and
  // the mosaic blocks at the circle's edge mixed in that transparency: a
  // light ring on a filled area). The mosaic's blocks keep to one grid on
  // the canvas, so dabs next to each other line up.
  final margin = mosaic ? 0 : (blurStrength * 3).ceil();
  var minX = cx - radius - margin;
  var minY = cy - radius - margin;
  var maxX = cx + radius + margin;
  var maxY = cy + radius + margin;
  if (mosaic) {
    minX = (minX / block).floor() * block;
    minY = (minY / block).floor() * block;
    maxX = (maxX / block).floor() * block + block - 1;
    maxY = (maxY / block).floor() * block + block - 1;
  }
  // Clamped to the canvas, the start stays on the grid (0 is on it).
  minX = minX.clamp(0, w - 1);
  minY = minY.clamp(0, h - 1);
  maxX = maxX.clamp(0, w - 1);
  maxY = maxY.clamp(0, h - 1);
  if (minX >= maxX || minY >= maxY) return false;
  final regionW = maxX - minX + 1;
  final regionH = maxY - minY + 1;
  final region = Uint8List(regionW * regionH * 4);
  const size = TileManager.tileSize;
  // The pixels around the dab, a tile at a time (reading creates no tile).
  for (var ty = minY ~/ size; ty <= maxY ~/ size; ty++) {
    final y0 = math.max(minY, ty * size);
    final y1 = math.min(maxY, ty * size + size - 1);
    for (var tx = minX ~/ size; tx <= maxX ~/ size; tx++) {
      final tile = tiles.getTile(layerKey, tx, ty);
      if (tile == null) continue;
      final x0 = math.max(minX, tx * size);
      final x1 = math.min(maxX, tx * size + size - 1);
      for (var y = y0; y <= y1; y++) {
        final from = ((y - ty * size) * size + x0 - tx * size) * 4;
        region.setRange(
          ((y - minY) * regionW + x0 - minX) * 4,
          ((y - minY) * regionW + x1 - minX + 1) * 4,
          tile,
          from,
        );
      }
    }
  }
  final filters = engine ?? FilterEngine();
  final processed = mosaic
      ? filters.applyMosaic(region, regionW, regionH, block)
      : filters.applyGaussianBlur(region, regionW, regionH, blurStrength);
  // Written back only inside the circle.
  final r2 = radius * radius;
  var changed = false;
  for (var ty = minY ~/ size; ty <= maxY ~/ size; ty++) {
    final y0 = math.max(minY, ty * size);
    final y1 = math.min(maxY, ty * size + size - 1);
    for (var tx = minX ~/ size; tx <= maxX ~/ size; tx++) {
      final x0 = math.max(minX, tx * size);
      final x1 = math.min(maxX, tx * size + size - 1);
      Uint8List? tile;
      for (var y = y0; y <= y1; y++) {
        final dy2 = (y - cy) * (y - cy);
        for (var x = x0; x <= x1; x++) {
          if ((x - cx) * (x - cx) + dy2 > r2 ||
              (selection != null && selection[y * w + x] == 0)) {
            continue;
          }
          tile ??= tiles.getOrCreateTile(layerKey, tx, ty);
          final ti = ((y - ty * size) * size + x - tx * size) * 4;
          final ri = ((y - minY) * regionW + (x - minX)) * 4;
          tile[ti] = processed[ri];
          tile[ti + 1] = processed[ri + 1];
          tile[ti + 2] = processed[ri + 2];
          tile[ti + 3] = processed[ri + 3];
        }
      }
      if (tile != null) {
        tiles.markDirty(layerKey, tx, ty);
        changed = true;
      }
    }
  }
  return changed;
}
