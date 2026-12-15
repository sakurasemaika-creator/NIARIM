import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/brush_texture_cache.dart';
import 'package:niarim/engine/drawing_engine.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/brush.dart';

Future<void> _writeSolidPng(File file, ui.Color color) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, 16, 16),
    ui.Paint()..color = color,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(16, 16);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  await file.writeAsBytes(data!.buffer.asUint8List());
}

int _centerAlpha(DrawingEngine engine) {
  final tile = engine.tileManager.getOrCreateTile('layer', 0, 0);
  return tile[(64 * TileManager.tileSize + 64) * 4 + 3];
}

Future<int> _drawTexture(File texture) async {
  final brush = Brush(
    id: 'surface-texture-test',
    name: 'surface texture test',
    size: 20,
    opacity: 100,
    spacing: 4,
    stabilization: false,
    stabilizationStrength: 0,
    pixelMode: false,
    fadeMode: FadeMode.off,
    strokeDecay: false,
    surfaceTexturePath: texture.path,
    surfaceTextureStrength: 100,
    surfaceTextureScale: 1,
  );
  final engine = DrawingEngine(
    tileManager: TileManager(canvasWidth: 128, canvasHeight: 128),
  )
    ..currentBrush = brush
    ..currentColor = const ui.Color(0xFFFF0000);
  engine.beginStroke(
    const StrokePoint(x: 64, y: 64, pressure: 1, tiltX: 0, tiltY: 0),
    'layer',
  );
  engine.endStroke();
  final alpha = _centerAlpha(engine);
  engine.tileManager.dispose();
  return alpha;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('black surface relief removes ink and white relief preserves it', () async {
    final dir = await Directory.systemTemp.createTemp(
      'niarim-surface-texture-',
    );
    addTearDown(() => dir.delete(recursive: true));
    final black = File('${dir.path}/black.png');
    final white = File('${dir.path}/white.png');
    await _writeSolidPng(black, const ui.Color(0xFF000000));
    await _writeSolidPng(white, const ui.Color(0xFFFFFFFF));
    await Future.wait([
      preloadBrushTexture(black.path, mode: BrushImageInkMode.dark),
      preloadBrushTexture(white.path, mode: BrushImageInkMode.dark),
    ]);

    expect(await _drawTexture(black), 0);
    expect(await _drawTexture(white), 255);
  });

  test('surface texture strength zero leaves the stroke unchanged', () async {
    final dir = await Directory.systemTemp.createTemp(
      'niarim-surface-texture-off-',
    );
    addTearDown(() => dir.delete(recursive: true));
    final black = File('${dir.path}/black.png');
    await _writeSolidPng(black, const ui.Color(0xFF000000));
    await preloadBrushTexture(black.path, mode: BrushImageInkMode.dark);

    final brush = Brush(
      id: 'surface-texture-off',
      name: 'surface texture off',
      size: 20,
      opacity: 100,
      spacing: 4,
      stabilization: false,
      stabilizationStrength: 0,
      pixelMode: false,
      fadeMode: FadeMode.off,
      strokeDecay: false,
      surfaceTexturePath: black.path,
      surfaceTextureStrength: 0,
    );
    final engine = DrawingEngine(
      tileManager: TileManager(canvasWidth: 128, canvasHeight: 128),
    )
      ..currentBrush = brush
      ..currentColor = const ui.Color(0xFFFF0000);
    engine.beginStroke(
      const StrokePoint(x: 64, y: 64, pressure: 1, tiltX: 0, tiltY: 0),
      'layer',
    );
    engine.endStroke();
    expect(_centerAlpha(engine), 255);
    engine.tileManager.dispose();
  });
}
