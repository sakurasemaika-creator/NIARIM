import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/layer_compositor.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/timeline_frame_renderer.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/layer_crop.dart';

/// The composed-frame cache in [TimelineFrameRenderer.compose] is keyed on
/// the rendered content, not the frame index: a still drawing held for many
/// frames composes once, and a change to anything the frame shows (tiles,
/// layer fields, video pixels) must produce a different picture. A wrong
/// key would silently show a stale frame, so these tests pin the key's
/// behaviour: same picture -> same bytes, changed picture -> different bytes.
const _w = 64;
const _h = 48;

void _fill(TileManager tiles, String key, int seed) {
  for (var ty = 0; ty < tiles.tilesY; ty++) {
    for (var tx = 0; tx < tiles.tilesX; tx++) {
      final tile = tiles.getOrCreateTile(key, tx, ty);
      for (var i = 0; i < tile.length; i += 4) {
        final x = (i ~/ 4) % 256;
        tile[i] = (x + seed) % 256;
        tile[i + 1] = (seed * 3) % 256;
        tile[i + 2] = (seed * 7) % 256;
        tile[i + 3] = 255;
      }
    }
  }
}

Future<ui.Image> _solidImage(int r, int g, int b) async {
  final bytes = Uint8List(_w * _h * 4);
  for (var i = 0; i < bytes.length; i += 4) {
    bytes[i] = r;
    bytes[i + 1] = g;
    bytes[i + 2] = b;
    bytes[i + 3] = 255;
  }
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    bytes,
    _w,
    _h,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  return completer.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the same picture at different frame indices renders once', () async {
    final tiles = TileManager(canvasWidth: _w, canvasHeight: _h);
    addTearDown(tiles.dispose);
    const layers = [Layer(id: 'Ink', name: 'Ink', type: LayerType.normal)];
    String key(String id) => frameLayerKey('S', 0, id);
    _fill(tiles, key('Ink'), 5);
    final renderer = TimelineFrameRenderer();
    Future<Uint8List> render(int frameIndex) => renderer.renderRgba(
      TimelineFrameRequest(
        tileManager: tiles,
        layers: layers,
        keyOf: (l) => key(l.id),
        frameIndex: frameIndex,
        drawingWidth: _w,
        drawingHeight: _h,
        outputWidth: _w,
        outputHeight: _h,
        backgroundColor: 0xFFFFFFFF,
      ),
    );
    final first = await render(0);
    final later = await render(7);
    expect(later, first);
  });

  test('a tile edit changes the picture', () async {
    final tiles = TileManager(canvasWidth: _w, canvasHeight: _h);
    addTearDown(tiles.dispose);
    const layers = [Layer(id: 'Ink', name: 'Ink', type: LayerType.normal)];
    String key(String id) => frameLayerKey('S', 0, id);
    _fill(tiles, key('Ink'), 5);
    final renderer = TimelineFrameRenderer();
    Future<Uint8List> render() => renderer.renderRgba(
      TimelineFrameRequest(
        tileManager: tiles,
        layers: layers,
        keyOf: (l) => key(l.id),
        frameIndex: 0,
        drawingWidth: _w,
        drawingHeight: _h,
        outputWidth: _w,
        outputHeight: _h,
        backgroundColor: 0xFFFFFFFF,
      ),
    );
    final before = await render();
    final tile = tiles.getOrCreateTile(key('Ink'), 0, 0);
    tile[0] = (tile[0] + 1) % 256;
    tile[1] = (tile[1] + 1) % 256;
    tile[2] = (tile[2] + 1) % 256;
    final after = await render();
    expect(after, isNot(before));
  });

  test('a layer opacity change changes the picture', () async {
    final tiles = TileManager(canvasWidth: _w, canvasHeight: _h);
    addTearDown(tiles.dispose);
    String key(String id) => frameLayerKey('S', 0, id);
    _fill(tiles, key('Ink'), 5);
    final renderer = TimelineFrameRenderer();
    Future<Uint8List> render(int opacity) => renderer.renderRgba(
      TimelineFrameRequest(
        tileManager: tiles,
        layers: [
          Layer(
            id: 'Ink',
            name: 'Ink',
            type: LayerType.normal,
            opacity: opacity,
          ),
        ],
        keyOf: (l) => key(l.id),
        frameIndex: 0,
        drawingWidth: _w,
        drawingHeight: _h,
        outputWidth: _w,
        outputHeight: _h,
        backgroundColor: 0xFFFFFFFF,
      ),
    );
    final opaque = await render(100);
    final faded = await render(40);
    expect(faded, isNot(opaque));
  });

  test('video frames do not share a picture across frame indices', () async {
    final tiles = TileManager(canvasWidth: _w, canvasHeight: _h);
    addTearDown(tiles.dispose);
    const layers = [
      Layer(id: 'video', name: 'video', type: LayerType.timelineVideo),
    ];
    final renderer = TimelineFrameRenderer();
    Future<Uint8List> render(int frameIndex) async {
      final image = await _solidImage(
        frameIndex == 0 ? 200 : 30,
        frameIndex == 0 ? 30 : 200,
        60,
      );
      return renderer.renderRgba(
        TimelineFrameRequest(
          tileManager: tiles,
          layers: layers,
          keyOf: (l) => frameLayerKey('S', 0, l.id),
          frameIndex: frameIndex,
          drawingWidth: _w,
          drawingHeight: _h,
          outputWidth: _w,
          outputHeight: _h,
          backgroundColor: 0xFFFFFFFF,
          pixelsOf: (layer, size) async => LayerPixelsImage(image),
        ),
      );
    }

    final first = await render(0);
    final second = await render(1);
    expect(second, isNot(first));
  });

  test(
    'evicting the oldest entry still renders the picture correctly',
    () async {
      final tiles = TileManager(canvasWidth: _w, canvasHeight: _h);
      addTearDown(tiles.dispose);
      const layers = [Layer(id: 'Ink', name: 'Ink', type: LayerType.normal)];
      String key(String id) => frameLayerKey('S', 0, id);
      _fill(tiles, key('Ink'), 5);
      final renderer = TimelineFrameRenderer();
      Future<Uint8List> render(int background) => renderer.renderRgba(
        TimelineFrameRequest(
          tileManager: tiles,
          layers: layers,
          keyOf: (l) => key(l.id),
          frameIndex: 0,
          drawingWidth: _w,
          drawingHeight: _h,
          outputWidth: _w,
          outputHeight: _h,
          backgroundColor: background,
        ),
      );
      final first = await render(0xFFFF0000);
      // Five distinct pictures: more than the cache holds (4), so the first
      // entry is evicted and must be re-composed, not lost or stale.
      for (final background in [
        0xFF00FF00,
        0xFF0000FF,
        0xFFFFFF00,
        0xFFFF00FF,
        0xFF00FFFF,
      ]) {
        await render(background);
      }
      expect(await render(0xFFFF0000), first);
    },
  );

  test('a layer crop change changes the picture, even after caching', () async {
    final tiles = TileManager(canvasWidth: _w, canvasHeight: _h);
    addTearDown(tiles.dispose);
    String key(String id) => frameLayerKey('S', 0, id);
    _fill(tiles, key('Ink'), 5);
    final renderer = TimelineFrameRenderer();
    const whole = Layer(id: 'Ink', name: 'Ink', type: LayerType.normal);
    final cropped = whole.copyWith(
      crop: const LayerCrop(left: .25, top: .25, right: .75, bottom: .75),
    );
    Future<Uint8List> render(Layer layer) => renderer.renderRgba(
      TimelineFrameRequest(
        tileManager: tiles,
        layers: [layer],
        keyOf: (l) => key(l.id),
        frameIndex: 0,
        drawingWidth: _w,
        drawingHeight: _h,
        outputWidth: _w,
        outputHeight: _h,
        backgroundColor: 0xFFFFFFFF,
      ),
    );
    final before = await render(whole);
    // The cache fills in the background; let it finish.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final again = await render(whole);
    expect(again, before);
    expect(renderer.debugComposeCount, 1, reason: 'the second frame is cached');
    final after = await render(cropped);
    expect(after, isNot(before));
    expect(renderer.debugComposeCount, 2);
  });
}
