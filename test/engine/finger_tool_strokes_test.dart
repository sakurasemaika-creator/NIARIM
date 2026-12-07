import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/engine/finger_tool_strokes.dart';
import 'package:niarim/engine/tile_manager.dart';

const _layer = 'L';

/// The layer's pixels as one canvas-sized buffer (premultiplied RGBA).
Uint8List _pixelsOf(TileManager tiles) {
  final w = tiles.canvasWidth;
  final out = Uint8List(w * tiles.canvasHeight * 4);
  const size = TileManager.tileSize;
  for (var ty = 0; ty < tiles.tilesY; ty++) {
    for (var tx = 0; tx < tiles.tilesX; tx++) {
      final tile = tiles.getTile(_layer, tx, ty);
      if (tile == null) continue;
      for (var y = 0; y < size && ty * size + y < tiles.canvasHeight; y++) {
        for (var x = 0; x < size && tx * size + x < w; x++) {
          final o = ((ty * size + y) * w + tx * size + x) * 4;
          final i = (y * size + x) * 4;
          out[o] = tile[i];
          out[o + 1] = tile[i + 1];
          out[o + 2] = tile[i + 2];
          out[o + 3] = tile[i + 3];
        }
      }
    }
  }
  return out;
}

/// A layer with soft blobs of colour on it (some tiles left empty).
TileManager _painted(int w, int h, math.Random random) {
  final tiles = TileManager(canvasWidth: w, canvasHeight: h);
  for (var n = 0; n < 14; n++) {
    final cx = random.nextInt(w);
    final cy = random.nextInt(h);
    final r = 10 + random.nextInt(60);
    final colour = [
      random.nextInt(256),
      random.nextInt(256),
      random.nextInt(256),
    ];
    final alpha = 40 + random.nextInt(216);
    for (var y = math.max(0, cy - r); y < math.min(h, cy + r); y++) {
      for (var x = math.max(0, cx - r); x < math.min(w, cx + r); x++) {
        if ((x - cx) * (x - cx) + (y - cy) * (y - cy) > r * r) continue;
        final tile = tiles.getOrCreateTile(
          _layer,
          x ~/ TileManager.tileSize,
          y ~/ TileManager.tileSize,
        );
        final i =
            ((y % TileManager.tileSize) * TileManager.tileSize +
                x % TileManager.tileSize) *
            4;
        tile[i] = colour[0] * alpha ~/ 255;
        tile[i + 1] = colour[1] * alpha ~/ 255;
        tile[i + 2] = colour[2] * alpha ~/ 255;
        tile[i + 3] = alpha;
      }
    }
  }
  return tiles;
}

Uint8List? _selection(int w, int h, math.Random random) {
  if (random.nextBool()) return null;
  final mask = Uint8List(w * h);
  final x0 = random.nextInt(w ~/ 2);
  final y0 = random.nextInt(h ~/ 2);
  for (var y = y0; y < h - random.nextInt(h ~/ 3); y++) {
    for (var x = x0; x < w; x++) {
      mask[y * w + x] = 1;
    }
  }
  return mask;
}

// ── The way the canvas pushed and blurred before (kept to compare) ─────────

List<int> _referenceSample(Uint8List buffer, int w, int h, double x, double y) {
  if (x < 0 || y < 0 || x >= w - 1 || y >= h - 1) {
    final ix = x.round().clamp(0, w - 1);
    final iy = y.round().clamp(0, h - 1);
    if (x < -1 || y < -1 || x > w || y > h) return const [0, 0, 0, 0];
    final idx = (iy * w + ix) * 4;
    return [buffer[idx], buffer[idx + 1], buffer[idx + 2], buffer[idx + 3]];
  }
  final x0 = x.floor();
  final y0 = y.floor();
  final x1 = x0 + 1;
  final y1 = y0 + 1;
  final fx = x - x0;
  final fy = y - y0;
  List<int> at(int px, int py) {
    final idx = (py * w + px) * 4;
    return [buffer[idx], buffer[idx + 1], buffer[idx + 2], buffer[idx + 3]];
  }

  final c00 = at(x0, y0);
  final c10 = at(x1, y0);
  final c01 = at(x0, y1);
  final c11 = at(x1, y1);
  final result = <int>[];
  for (int i = 0; i < 4; i++) {
    final top = c00[i] * (1 - fx) + c10[i] * fx;
    final bottom = c01[i] * (1 - fx) + c11[i] * fx;
    result.add((top * (1 - fy) + bottom * fy).round().clamp(0, 255));
  }
  return result;
}

void _referenceWarp(
  TileManager tiles,
  Uint8List buffer,
  ui.Offset center,
  ui.Offset delta,
  double radius,
  Uint8List? selection,
) {
  final w = tiles.canvasWidth;
  final h = tiles.canvasHeight;
  if (radius < 2) return;
  final minX = (center.dx - radius).floor().clamp(0, w - 1);
  final maxX = (center.dx + radius).ceil().clamp(0, w - 1);
  final minY = (center.dy - radius).floor().clamp(0, h - 1);
  final maxY = (center.dy + radius).ceil().clamp(0, h - 1);
  if (minX > maxX || minY > maxY) return;
  final srcSnapshot = Uint8List.fromList(buffer);
  for (int y = minY; y <= maxY; y++) {
    for (int x = minX; x <= maxX; x++) {
      final dist = math.sqrt(
        (x - center.dx) * (x - center.dx) + (y - center.dy) * (y - center.dy),
      );
      if (dist > radius || selection?[y * w + x] == 0) continue;
      final t = 1.0 - (dist / radius);
      final falloff = t * t * (3.0 - 2.0 * t);
      if (falloff <= 0) continue;
      final srcX = x - delta.dx * falloff;
      final srcY = y - delta.dy * falloff;
      final sampled = _referenceSample(srcSnapshot, w, h, srcX, srcY);
      final idx = (y * w + x) * 4;
      buffer[idx] = sampled[0];
      buffer[idx + 1] = sampled[1];
      buffer[idx + 2] = sampled[2];
      buffer[idx + 3] = sampled[3];
      final tx = x ~/ TileManager.tileSize;
      final ty = y ~/ TileManager.tileSize;
      final tile = tiles.getOrCreateTile(_layer, tx, ty);
      tiles.setPixel(
        tile,
        x % TileManager.tileSize,
        y % TileManager.tileSize,
        sampled[0],
        sampled[1],
        sampled[2],
        sampled[3],
      );
      tiles.markDirty(_layer, tx, ty);
    }
  }
}

void _referenceBlurMosaic(
  TileManager tiles,
  ui.Offset center, {
  required int radius,
  required bool isMosaic,
  required double strength,
  required int block,
  Uint8List? selection,
}) {
  final w = tiles.canvasWidth;
  final h = tiles.canvasHeight;
  final cx = center.dx.round();
  final cy = center.dy.round();
  final margin = isMosaic ? 0 : (strength * 3).ceil();
  var minX = cx - radius - margin;
  var minY = cy - radius - margin;
  var maxX = cx + radius + margin;
  var maxY = cy + radius + margin;
  if (isMosaic) {
    minX = (minX / block).floor() * block;
    minY = (minY / block).floor() * block;
    maxX = (maxX / block).floor() * block + block - 1;
    maxY = (maxY / block).floor() * block + block - 1;
  }
  minX = minX.clamp(0, w - 1);
  minY = minY.clamp(0, h - 1);
  maxX = maxX.clamp(0, w - 1);
  maxY = maxY.clamp(0, h - 1);
  if (minX >= maxX || minY >= maxY) return;
  final regionW = maxX - minX + 1;
  final regionH = maxY - minY + 1;
  final region = Uint8List(regionW * regionH * 4);
  for (int y = minY; y <= maxY; y++) {
    for (int x = minX; x <= maxX; x++) {
      final tile = tiles.getTile(
        _layer,
        x ~/ TileManager.tileSize,
        y ~/ TileManager.tileSize,
      );
      if (tile == null) continue;
      final ti =
          ((y % TileManager.tileSize) * TileManager.tileSize +
              x % TileManager.tileSize) *
          4;
      final ri = ((y - minY) * regionW + (x - minX)) * 4;
      region[ri] = tile[ti];
      region[ri + 1] = tile[ti + 1];
      region[ri + 2] = tile[ti + 2];
      region[ri + 3] = tile[ti + 3];
    }
  }
  final processed = isMosaic
      ? FilterEngine().applyMosaic(region, regionW, regionH, block)
      : FilterEngine().applyGaussianBlur(region, regionW, regionH, strength);
  for (int y = minY; y <= maxY; y++) {
    for (int x = minX; x <= maxX; x++) {
      final dist = math.sqrt(
        (x - cx) * (x - cx) + (y - cy) * (y - cy).toDouble(),
      );
      if (dist > radius || selection?[y * w + x] == 0) continue;
      final tx = x ~/ TileManager.tileSize;
      final ty = y ~/ TileManager.tileSize;
      final tile = tiles.getOrCreateTile(_layer, tx, ty);
      final ti =
          ((y % TileManager.tileSize) * TileManager.tileSize +
              x % TileManager.tileSize) *
          4;
      final ri = ((y - minY) * regionW + (x - minX)) * 4;
      tile[ti] = processed[ri];
      tile[ti + 1] = processed[ri + 1];
      tile[ti + 2] = processed[ri + 2];
      tile[ti + 3] = processed[ri + 3];
      tiles.markDirty(_layer, tx, ty);
    }
  }
}

Set<String> _tileKeys(TileManager tiles) {
  final keys = <String>{};
  for (var ty = 0; ty < tiles.tilesY; ty++) {
    for (var tx = 0; tx < tiles.tilesX; tx++) {
      if (tiles.getTile(_layer, tx, ty) != null) keys.add('$tx,$ty');
    }
  }
  return keys;
}

void main() {
  test('the strength maps onto how far, how blurred and how coarse', () {
    expect(FingerToolStrength.warpFollow(100), 1.0);
    expect(FingerToolStrength.warpFollow(50), 0.5);
    expect(FingerToolStrength.warpFollow(0), 0.01);
    expect(FingerToolStrength.blurStrength(1), 1.0);
    expect(FingerToolStrength.blurStrength(25), 6.25);
    expect(FingerToolStrength.blurStrength(100), 25.0);
    expect(FingerToolStrength.mosaicBlock(1), 2);
    expect(FingerToolStrength.mosaicBlock(100), 40);
    var last = 0;
    for (var s = 1; s <= 100; s++) {
      final block = FingerToolStrength.mosaicBlock(s);
      expect(block, greaterThanOrEqualTo(last));
      last = block;
    }
  });

  test('a push at full strength writes what the canvas wrote before', () {
    final random = math.Random(7);
    for (var round = 0; round < 40; round++) {
      final w = 150 + random.nextInt(500);
      final h = 120 + random.nextInt(400);
      final expected = _painted(w, h, math.Random(round));
      final actual = _painted(w, h, math.Random(round));
      final selection = _selection(w, h, random);
      final expectedBuffer = _pixelsOf(expected);
      final actualBuffer = _pixelsOf(actual);
      final stroke = FingerWarpStroke(
        tiles: actual,
        layerKey: _layer,
        buffer: actualBuffer,
      );
      final radius = 2 + random.nextDouble() * 140;
      var at = ui.Offset(
        random.nextDouble() * (w + 40) - 20,
        random.nextDouble() * (h + 40) - 20,
      );
      for (var move = 0; move < 6; move++) {
        final delta = ui.Offset(
          random.nextDouble() * 60 - 30,
          random.nextDouble() * 60 - 30,
        );
        at += delta;
        _referenceWarp(expected, expectedBuffer, at, delta, radius, selection);
        stroke.push(at, delta, radius: radius, selection: selection);
      }
      expect(actualBuffer, expectedBuffer, reason: 'round $round');
      expect(_pixelsOf(actual), _pixelsOf(expected), reason: 'round $round');
      expect(_tileKeys(actual), _tileKeys(expected), reason: 'round $round');
    }
  });

  test('a weaker push moves the pixels part of the way', () {
    final random = math.Random(11);
    for (var round = 0; round < 12; round++) {
      final expected = _painted(400, 300, math.Random(round));
      final actual = _painted(400, 300, math.Random(round));
      final expectedBuffer = _pixelsOf(expected);
      final actualBuffer = _pixelsOf(actual);
      final stroke = FingerWarpStroke(
        tiles: actual,
        layerKey: _layer,
        buffer: actualBuffer,
      );
      final follow = FingerToolStrength.warpFollow(1 + random.nextInt(99));
      final at = ui.Offset(
        random.nextDouble() * 400,
        random.nextDouble() * 300,
      );
      final delta = ui.Offset(
        random.nextDouble() * 40 - 20,
        random.nextDouble() * 40 - 20,
      );
      _referenceWarp(
        expected,
        expectedBuffer,
        at,
        ui.Offset(delta.dx * follow, delta.dy * follow),
        60,
        null,
      );
      stroke.push(at, delta, radius: 60, follow: follow);
      expect(_pixelsOf(actual), _pixelsOf(expected), reason: 'round $round');
    }
  });

  test('a blur or mosaic dab writes what the canvas wrote before', () {
    final random = math.Random(3);
    for (var round = 0; round < 60; round++) {
      final w = 100 + random.nextInt(560);
      final h = 100 + random.nextInt(420);
      final expected = _painted(w, h, math.Random(round));
      final actual = _painted(w, h, math.Random(round));
      final selection = _selection(w, h, random);
      final mosaic = random.nextBool();
      final strength = 1 + random.nextInt(100);
      final radius = (random.nextInt(200) * 1.5).round().clamp(4, 300);
      final blur = FingerToolStrength.blurStrength(strength);
      final block = FingerToolStrength.mosaicBlock(strength);
      for (var dab = 0; dab < 3; dab++) {
        final at = ui.Offset(
          random.nextDouble() * (w + 40) - 20,
          random.nextDouble() * (h + 40) - 20,
        );
        _referenceBlurMosaic(
          expected,
          at,
          radius: radius,
          isMosaic: mosaic,
          strength: blur,
          block: block,
          selection: selection,
        );
        blurOrMosaicDab(
          actual,
          _layer,
          at,
          radius: radius,
          mosaic: mosaic,
          blurStrength: blur,
          block: block,
          selection: selection,
        );
      }
      expect(_pixelsOf(actual), _pixelsOf(expected), reason: 'round $round');
      expect(_tileKeys(actual), _tileKeys(expected), reason: 'round $round');
    }
  });

  test('a stronger blur and a coarser mosaic change more', () {
    int changedPixels(bool mosaic, int strength) {
      final tiles = _painted(300, 300, math.Random(5));
      final before = _pixelsOf(tiles);
      blurOrMosaicDab(
        tiles,
        _layer,
        const ui.Offset(150, 150),
        radius: 120,
        mosaic: mosaic,
        blurStrength: FingerToolStrength.blurStrength(strength),
        block: FingerToolStrength.mosaicBlock(strength),
      );
      final after = _pixelsOf(tiles);
      var changed = 0;
      for (var i = 0; i < after.length; i += 4) {
        final d =
            (after[i] - before[i]).abs() +
            (after[i + 1] - before[i + 1]).abs() +
            (after[i + 2] - before[i + 2]).abs() +
            (after[i + 3] - before[i + 3]).abs();
        changed += d;
      }
      return changed;
    }

    expect(changedPixels(false, 90), greaterThan(changedPixels(false, 10)));
    expect(changedPixels(true, 90), greaterThan(changedPixels(true, 10)));
  });
}
