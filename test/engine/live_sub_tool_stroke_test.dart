import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/live_sub_tool_stroke.dart';
import 'package:niarim/engine/stamp_engine.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/tone_engine.dart';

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

/// A layer with a few soft blobs of colour on it (most tiles left empty).
TileManager _painted(int w, int h, math.Random random) {
  final tiles = TileManager(canvasWidth: w, canvasHeight: h);
  for (var n = 0; n < 5; n++) {
    final cx = random.nextInt(w);
    final cy = random.nextInt(h);
    final r = 10 + random.nextInt(50);
    final alpha = 40 + random.nextInt(216);
    final colour = [
      random.nextInt(256) * alpha ~/ 255,
      random.nextInt(256) * alpha ~/ 255,
      random.nextInt(256) * alpha ~/ 255,
    ];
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
        tile.setAll(i, [...colour, alpha]);
      }
    }
  }
  return tiles;
}

/// A tone pattern: dots of soft coverage, the rest left open.
Uint8List _toneTexture(int size, math.Random random) {
  final texture = Uint8List(size * size * 4);
  for (var i = 0; i < size * size; i++) {
    final x = i % size;
    final y = i ~/ size;
    final d = math.sqrt(
      math.pow((x % 8) - 3.5, 2) + math.pow((y % 8) - 3.5, 2),
    );
    final a = d < 2 ? 255 : (d < 3 ? random.nextInt(255) : 0);
    texture[i * 4 + 3] = a;
  }
  return texture;
}

/// A stamp image: a disc with a soft edge and uneven colour, premultiplied,
/// its corners transparent.
Uint8List _stampTexture(int size, math.Random random) {
  final texture = Uint8List(size * size * 4);
  final c = size / 2;
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final d = math.sqrt(math.pow(x + 0.5 - c, 2) + math.pow(y + 0.5 - c, 2));
      final edge = (c - d).clamp(0.0, 1.0);
      final a = (edge * (120 + random.nextInt(136))).round();
      final i = (y * size + x) * 4;
      texture[i] = random.nextInt(256) * a ~/ 255;
      texture[i + 1] = random.nextInt(256) * a ~/ 255;
      texture[i + 2] = random.nextInt(256) * a ~/ 255;
      texture[i + 3] = a;
    }
  }
  return texture;
}

List<ui.Offset> _path(int w, int h, math.Random random) {
  final points = <ui.Offset>[];
  var at = ui.Offset(
    random.nextDouble() * (w + 60) - 30,
    random.nextDouble() * (h + 60) - 30,
  );
  final count = 1 + random.nextInt(14);
  for (var i = 0; i < count; i++) {
    points.add(at);
    if (random.nextInt(6) == 0) continue; // the same point again
    at += ui.Offset(
      random.nextDouble() * 120 - 60,
      random.nextDouble() * 120 - 60,
    );
  }
  return points;
}

/// Tiles with nothing on them that [after] has and [before] did not.
List<String> _emptyNewTiles(Uint8List before, TileManager after) {
  final empty = <String>[];
  for (var ty = 0; ty < after.tilesY; ty++) {
    for (var tx = 0; tx < after.tilesX; tx++) {
      final tile = after.getTile(_layer, tx, ty);
      if (tile == null || tile.any((v) => v != 0)) continue;
      empty.add('$tx,$ty');
    }
  }
  return empty;
}

void main() {
  test('a tone drawn as the pointer moves is the tone drawn at the end', () {
    final random = math.Random(21);
    for (var round = 0; round < 80; round++) {
      final w = 80 + random.nextInt(600);
      final h = 80 + random.nextInt(500);
      final tiles = _painted(w, h, math.Random(round));
      final before = _pixelsOf(tiles);
      final toneSize = 48 + 8 * random.nextInt(6);
      final texture = _toneTexture(toneSize, random);
      final points = _path(w, h, random);
      final brushSize = 0.5 + random.nextDouble() * 90;
      final erase = random.nextInt(4) == 0;
      final colour = ui.Color.fromARGB(
        random.nextInt(256),
        random.nextInt(256),
        random.nextInt(256),
        random.nextInt(256),
      );
      final opacity = random.nextInt(101);
      final engine = ToneEngine();
      final expected = erase
          ? engine.eraseToneStroke(
              points: points,
              brushSize: brushSize,
              canvasData: before,
              canvasWidth: w,
              canvasHeight: h,
              toneTexture: texture,
              toneWidth: toneSize,
              toneHeight: toneSize,
            )
          : engine.drawToneStroke(
              points: points,
              brushSize: brushSize,
              color: colour,
              canvasData: before,
              canvasWidth: w,
              canvasHeight: h,
              toneTexture: texture,
              toneWidth: toneSize,
              toneHeight: toneSize,
              opacity: opacity,
            );
      final stroke = LiveToneStroke(
        tiles: tiles,
        layerKey: _layer,
        brushSize: brushSize,
        color: colour,
        opacity: opacity,
        texture: texture,
        textureWidth: toneSize,
        textureHeight: toneSize,
        erase: erase,
      );
      for (final p in points) {
        stroke.add(p);
      }
      stroke.finish();
      expect(_pixelsOf(tiles), expected, reason: 'round $round');
      expect(_emptyNewTiles(before, tiles), isEmpty, reason: 'round $round');
    }
  });

  test('a stamp stroke drawn as the pointer moves is the one drawn at the '
      'end', () {
    final random = math.Random(5);
    for (var round = 0; round < 80; round++) {
      final w = 80 + random.nextInt(600);
      final h = 80 + random.nextInt(500);
      final tiles = _painted(w, h, math.Random(round));
      final before = _pixelsOf(tiles);
      final texSize = 16 + random.nextInt(140);
      final texture = _stampTexture(texSize, random);
      final points = _path(w, h, random);
      final stampSize = 2 + random.nextDouble() * 150;
      final rotation = random.nextBool();
      final scatter = random.nextBool() ? random.nextDouble() * 40 : 0.0;
      final density = 0.1 + random.nextDouble() * 4.9;
      final smooth = random.nextInt(3) != 0;
      final expected = StampEngine().stampAlongPath(
        canvasData: before,
        width: w,
        height: h,
        texture: texture,
        texSize: texSize,
        points: points,
        stampSize: stampSize,
        rotation: rotation,
        scatter: scatter,
        density: density,
        premultiplied: true,
        smooth: smooth,
      );
      final stroke = LiveStampStroke(
        tiles: tiles,
        layerKey: _layer,
        stamp: PreparedStamp(
          texture,
          texSize,
          stampSize,
          premultiplied: true,
          smooth: smooth,
        ),
        placer: StampPathPlacer(
          stampSize: stampSize,
          density: density,
          rotation: rotation,
          scatter: scatter,
        ),
      );
      for (final p in points) {
        stroke.add(p);
      }
      stroke.finish();
      expect(_pixelsOf(tiles), expected, reason: 'round $round');
      expect(_emptyNewTiles(before, tiles), isEmpty, reason: 'round $round');
    }
  });

  test('the first stamp shows as soon as the pointer is down', () {
    final tiles = TileManager(canvasWidth: 300, canvasHeight: 300);
    final texture = _stampTexture(64, math.Random(1));
    final stroke = LiveStampStroke(
      tiles: tiles,
      layerKey: _layer,
      stamp: PreparedStamp(texture, 64, 40, premultiplied: true),
      placer: StampPathPlacer(stampSize: 40),
    );
    expect(stroke.add(const ui.Offset(150, 150)), isTrue);
    final tile = tiles.getTile(_layer, 0, 0)!;
    expect(tile[(150 * TileManager.tileSize + 150) * 4 + 3], greaterThan(0));
  });
}
