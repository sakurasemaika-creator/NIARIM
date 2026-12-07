import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'premultiplied.dart';
import 'stamp_engine.dart';
import 'tile_manager.dart';
import 'tone_engine.dart';

/// A tone or stamp stroke drawn straight onto a layer's tiles while the
/// pointer moves, as a pen stroke is: what shows under the pen is the
/// finished picture (it was a thin preview line until the pointer was
/// lifted). The pixels are the ones the whole-canvas engines
/// ([ToneEngine.drawToneStroke], [StampEngine.stampAlongPath]) give for the
/// finished path.
///
/// The caller opens the tile manager's undo recording before the first
/// point and closes it after [finish] (the recording also keeps the
/// selection and the layer's opacity lock).
abstract class LiveSubToolStroke {
  /// Draws the stroke on to [point]; returns whether any tile changed.
  bool add(ui.Offset point);

  /// Ends the stroke; returns whether any tile changed.
  bool finish();
}

/// A tone stroke: discs of the tone pattern along the path, each canvas
/// pixel painted once however many discs cover it.
class LiveToneStroke implements LiveSubToolStroke {
  LiveToneStroke({
    required this.tiles,
    required this.layerKey,
    required double brushSize,
    required ui.Color color,
    required int opacity,
    required this.texture,
    required this.textureWidth,
    required this.textureHeight,
    this.erase = false,
  }) : radius = (brushSize / 2).round(),
       _alpha = (color.a * opacity.clamp(0, 100) * 255 / 100).round(),
       _red = (color.r * 255).round(),
       _green = (color.g * 255).round(),
       _blue = (color.b * 255).round();

  final TileManager tiles;
  final String layerKey;
  final int radius;
  final Uint8List texture;
  final int textureWidth;
  final int textureHeight;

  /// Takes paint away in the tone's shape instead of laying it.
  final bool erase;

  final int _alpha;
  final int _red;
  final int _green;
  final int _blue;

  /// The pixels this stroke has painted, a tile at a time.
  final Map<int, Uint8List> _covered = {};

  /// The tiles written during one [add] (fetched for writing once each).
  final Map<int, Uint8List> _writable = {};
  ui.Offset? _last;

  @override
  bool add(ui.Offset point) {
    final from = _last;
    _last = point;
    _writable.clear();
    if (from == null) return _dab(point);
    var changed = false;
    for (final p in ToneEngine.toneSegmentDabs(from, point, radius)) {
      if (_dab(p)) changed = true;
    }
    return changed;
  }

  @override
  bool finish() => false;

  bool _dab(ui.Offset centre) {
    const size = TileManager.tileSize;
    final w = tiles.canvasWidth;
    final h = tiles.canvasHeight;
    final cx = centre.dx.round();
    final cy = centre.dy.round();
    final r = radius;
    final y0 = math.max(cy - r, 0);
    final y1 = math.min(cy + r, h - 1);
    var changed = false;
    for (var py = y0; py <= y1; py++) {
      final dy = py - cy;
      final span = _wholeRoot(r * r - dy * dy);
      final x0 = math.max(cx - span, 0);
      final x1 = math.min(cx + span, w - 1);
      if (x0 > x1) continue;
      final ty = py ~/ size;
      final rowInTile = (py - ty * size) * size;
      final textureRow = (py % textureHeight) * textureWidth;
      var px = x0;
      while (px <= x1) {
        final tx = px ~/ size;
        final tileLeft = tx * size;
        final end = math.min(x1, tileLeft + size - 1);
        final index = ty * tiles.tilesX + tx;
        final covered = _covered.putIfAbsent(
          index,
          () => Uint8List(size * size),
        );
        Uint8List? tile = _writable[index];
        // Nothing to take away where the layer has no tile.
        final bare =
            erase && tile == null && tiles.getTile(layerKey, tx, ty) == null;
        for (; px <= end; px++) {
          final coverage = texture[(textureRow + px % textureWidth) * 4 + 3];
          if (coverage == 0) continue;
          final local = rowInTile + px - tileLeft;
          if (covered[local] != 0) continue;
          covered[local] = 1;
          if (bare) continue;
          if (erase) {
            tile ??= _writableTile(index, tx, ty);
            final keep = 1.0 - coverage / 255.0;
            final at = local * 4;
            for (var channel = 0; channel < 4; channel++) {
              tile[at + channel] = (tile[at + channel] * keep).round();
            }
            changed = true;
          } else {
            if (premultipliedChannel(_alpha, coverage) == 0) continue;
            tile ??= _writableTile(index, tx, ty);
            compositeMaskedColor(
              tile,
              local * 4,
              _red,
              _green,
              _blue,
              _alpha,
              coverage,
            );
            changed = true;
          }
        }
      }
    }
    return changed;
  }

  Uint8List _writableTile(int index, int tx, int ty) => _writable.putIfAbsent(
    index,
    () => tiles.getOrCreateTile(layerKey, tx, ty),
  );
}

/// A stamp stroke: the stamp image placed along the path
/// ([StampPathPlacer]), each one over the ones before it.
class LiveStampStroke implements LiveSubToolStroke {
  LiveStampStroke({
    required this.tiles,
    required this.layerKey,
    required this.stamp,
    required this.placer,
    this.opacity = 100,
  });

  final TileManager tiles;
  final String layerKey;
  final PreparedStamp stamp;
  final StampPathPlacer placer;
  final int opacity;

  /// A tile the layer does not have yet is drawn here first, so a stamp's
  /// empty corner does not leave an empty tile behind.
  Uint8List? _scratch;

  @override
  bool add(ui.Offset point) => _draw(placer.add(point));

  @override
  bool finish() => _draw(placer.finish());

  bool _draw(List<StampDab> dabs) {
    var changed = false;
    for (final dab in dabs) {
      if (_drawDab(dab)) changed = true;
    }
    return changed;
  }

  bool _drawDab(StampDab dab) {
    const size = TileManager.tileSize;
    final w = tiles.canvasWidth;
    final h = tiles.canvasHeight;
    final reach = stamp.reach(dab);
    final minX = (dab.x - reach).floor().clamp(0, w - 1);
    final maxX = (dab.x + reach).ceil().clamp(0, w - 1);
    final minY = (dab.y - reach).floor().clamp(0, h - 1);
    final maxY = (dab.y + reach).ceil().clamp(0, h - 1);
    var changed = false;
    for (var ty = minY ~/ size; ty <= maxY ~/ size; ty++) {
      for (var tx = minX ~/ size; tx <= maxX ~/ size; tx++) {
        final left = tx * size;
        final top = ty * size;
        final right = math.min(left + size, w);
        final bottom = math.min(top + size, h);
        if (tiles.getTile(layerKey, tx, ty) != null) {
          final tile = tiles.getOrCreateTile(layerKey, tx, ty);
          if (_drawInto(tile, dab, left, top, right, bottom)) changed = true;
          continue;
        }
        final scratch = _scratch ??= Uint8List(size * size * 4);
        if (!_drawInto(scratch, dab, left, top, right, bottom)) continue;
        // Rows of the tile this dab can reach (all others are still zero).
        final from = (math.max(minY, top) - top) * size * 4;
        final to = (math.min(maxY, bottom - 1) - top + 1) * size * 4;
        var ink = false;
        for (var i = from; i < to; i++) {
          if (scratch[i] != 0) {
            ink = true;
            break;
          }
        }
        if (ink) {
          tiles
              .getOrCreateTile(layerKey, tx, ty)
              .setRange(from, to, scratch, from);
          changed = true;
        }
        scratch.fillRange(from, to, 0);
      }
    }
    return changed;
  }

  bool _drawInto(
    Uint8List dst,
    StampDab dab,
    int left,
    int top,
    int right,
    int bottom,
  ) => stamp.draw(
    dst,
    tiles.canvasWidth,
    tiles.canvasHeight,
    dab,
    opacity: opacity,
    premultipliedDst: true,
    left: left,
    top: top,
    right: right,
    bottom: bottom,
    stride: TileManager.tileSize,
  );
}

/// The largest whole number whose square is at most [n] (0 for n < 0).
int _wholeRoot(int n) {
  if (n <= 0) return 0;
  var root = math.sqrt(n).floor();
  while (root * root > n) {
    root--;
  }
  while ((root + 1) * (root + 1) <= n) {
    root++;
  }
  return root;
}
