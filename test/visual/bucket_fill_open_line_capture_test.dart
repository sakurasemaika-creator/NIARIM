import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/models/layer.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart' show DrawingTool;
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/canvas_paper.dart';
import '../helpers/fill_fixtures.dart';
import '../helpers/project_storage.dart';

const _width = 300;
const _height = 300;
const _fillColor = Color(0xFF3388CC);

class _CaptureCase {
  const _CaptureCase({
    required this.id,
    required this.strokes,
    required this.fillX,
    required this.fillY,
    required this.outsideX,
    required this.outsideY,
    this.rasterLineArtPath,
    this.mouthInteriorX,
    this.mouthInteriorY,
    this.eyeInteriorX,
    this.eyeInteriorY,
    this.fillColor,
  });

  final String id;
  final List<List<(double, double)>> strokes;
  final int fillX;
  final int fillY;
  final int outsideX;
  final int outsideY;
  final String? rasterLineArtPath;
  final int? mouthInteriorX;
  final int? mouthInteriorY;
  final int? eyeInteriorX;
  final int? eyeInteriorY;
  final Color? fillColor;
}

List<_CaptureCase> _cases() => [
  _CaptureCase(
    id: '01-c-shaped-curve',
    strokes: [arcPoints(150, 150, 95, 40, 320)],
    fillX: 150,
    fillY: 150,
    outsideX: 285,
    outsideY: 150,
  ),
  _CaptureCase(
    id: '02-face-contour',
    strokes: [
      arcPoints(150, 150, 112, 215, 505),
      arcPoints(115, 140, 10, 0, 360),
      arcPoints(185, 140, 10, 0, 360),
      arcPoints(150, 174, 29, 20, 160),
    ],
    fillX: 150,
    fillY: 150,
    outsideX: 288,
    outsideY: 150,
  ),
  _CaptureCase(
    id: '03-sharp-corners',
    strokes: [
      [(70, 90), (240, 90), (240, 200)],
      [(230, 210), (60, 210), (60, 100)],
    ],
    fillX: 150,
    fillY: 150,
    outsideX: 10,
    outsideY: 10,
  ),
  _CaptureCase(
    id: '04-canvas-edge-curve',
    strokes: [arcPoints(150, 230, 95, 140, 400)],
    fillX: 150,
    fillY: 260,
    outsideX: 10,
    outsideY: 290,
  ),
  _CaptureCase(
    id: '05-user-smiley-face',
    strokes: const [],
    fillX: 150,
    fillY: 150,
    outsideX: 10,
    outsideY: 150,
    rasterLineArtPath: 'test/fixtures/bucket-fill-smiley-lineart.png',
    mouthInteriorX: 150,
    mouthInteriorY: 195,
    eyeInteriorX: 100,
    eyeInteriorY: 138,
    fillColor: const Color(0xFF3488CB),
  ),
];

void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final scenario in _cases()) {
    testWidgets('capture real Bucket Fill operation: ${scenario.id}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'bucket_join_open_strokes': true,
      });
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final projects = ProjectService();
      final undo = app_undo.UndoManager();
      projects.setUndoManager(undo);
      final brushes = BrushService();
      await tester.runAsync(brushes.init);
      brushes.setCurrentColor(scenario.fillColor ?? _fillColor);

      final project = (await tester.runAsync(
        () => projects.createProject(
          name: 'bucket-fill-capture-${scenario.id}',
          fps: 24,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: _width,
          exportHeight: _height,
        ),
      ))!;
      final scene = projects.scenesOf(project.id).first;
      final fillLayer = projects.layersOf(project.id, scene.id, 0).first;
      final lineLayer = projects.addLayer(
        projectId: project.id,
        sceneId: scene.id,
        frameIndex: 0,
        type: LayerType.normal,
        name: '線画',
        insertIndex: projects.layersOf(project.id, scene.id, 0).length,
      );
      final tileManager = projects.tileManagerOf(project.id);
      final lineKey = projects.tileKeyFor(
        project.id,
        scene.id,
        0,
        lineLayer.id,
      );
      final fillKey = projects.tileKeyFor(
        project.id,
        scene.id,
        0,
        fillLayer.id,
      );
      final linePixels = scenario.rasterLineArtPath == null
          ? Uint8List(_width * _height * 4)
          : (await tester.runAsync(
              () => _decodeRgba(File(scenario.rasterLineArtPath!)),
            ))!;
      if (scenario.rasterLineArtPath == null) {
        for (final stroke in scenario.strokes) {
          drawStroke(linePixels, _width, _height, stroke, 5);
        }
      }
      tileManager.replaceLayerPixels(lineKey, linePixels);
      // Refresh the production layer image and notify CanvasArea before the
      // first capture, so the pre-fill screenshot contains the seeded art.
      final lineImage = await tester.runAsync(
        () => tileManager.compositeLayerToImage(lineKey),
      );
      lineImage!.dispose();
      projects.updateLayer(
        projectId: project.id,
        sceneId: scene.id,
        frameIndex: 0,
        layer: lineLayer,
      );
      undo.clear();
      final originalLinePixels = _readLayer(tileManager, lineKey);

      final providers = (await tester.runAsync(buildAppProviders))!;
      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: MultiProvider(
            providers: [
              ...providers,
              ChangeNotifierProvider<ProjectService>.value(value: projects),
              ChangeNotifierProvider<app_undo.UndoManager>.value(value: undo),
              ChangeNotifierProvider<BrushService>.value(value: brushes),
            ],
            child: MaterialApp(
              home: Scaffold(
                backgroundColor: const Color(0xFFF3F3F3),
                body: CanvasArea(
                  project: projects.projects.firstWhere(
                    (e) => e.id == project.id,
                  ),
                  currentLayerId: fillLayer.id,
                  currentTool: DrawingTool.bucket,
                  isEraser: false,
                  currentFrame: 0,
                  sceneId: scene.id,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);

      final output = Directory('build/bucket-fill-captures')
        ..createSync(recursive: true);
      await _capture(
        tester,
        boundaryKey,
        File('${output.path}/${scenario.id}-before.png'),
      );

      // Use the production CanvasArea hit-test and pointer path, not a direct
      // call to BucketFillEngine. The canvas receives a real bucket gesture.
      final area = find.byType(CanvasArea);
      final canvasRect = canvasDrawingRectFor(
        tester.getSize(area),
        project,
        lift: canvasPaperLift(tester),
      );
      final tapPosition =
          tester.getTopLeft(area) +
          canvasRect.topLeft +
          Offset(
            canvasRect.width * scenario.fillX / _width,
            canvasRect.height * scenario.fillY / _height,
          );
      final gesture = await tester.startGesture(
        tapPosition,
        kind: PointerDeviceKind.touch,
      );
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();
      }
      await gesture.up();
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();
      }
      expect(tester.takeException(), isNull);

      final filledPixels = _readLayer(tileManager, fillKey);
      // Keep the real post-fill canvas even when a diagnostic assertion fails.
      await _capture(
        tester,
        boundaryKey,
        File('${output.path}/${scenario.id}-after.png'),
      );
      for (final y in [150, 165, 180, 190, 195, 200, 205, 210, 220]) {
        debugPrint(
          'BUCKET_FACE_ALPHA:${y}:${_alphaAt(filledPixels, 150, y)}',
        );
      }
      expect(
        _alphaAt(filledPixels, scenario.fillX, scenario.fillY),
        255,
        reason: 'the intended region must be filled',
      );
      expect(
        _alphaAt(filledPixels, scenario.outsideX, scenario.outsideY),
        0,
        reason: 'the fill must remain inside the completed boundary',
      );
      if (scenario.mouthInteriorX != null && scenario.mouthInteriorY != null) {
        expect(
          _alphaAt(
            filledPixels,
            scenario.mouthInteriorX!,
            scenario.mouthInteriorY!,
          ),
          255,
          reason:
              'the open smile curve must not leave a white pocket inside the face',
        );
      }
      if (scenario.eyeInteriorX != null && scenario.eyeInteriorY != null) {
        expect(
          _alphaAt(
            filledPixels,
            scenario.eyeInteriorX!,
            scenario.eyeInteriorY!,
          ),
          0,
          reason: 'closed eye line art must remain a separate unfilled region',
        );
      }
      final linePixelsAfter = _readLayer(tileManager, lineKey);
      expect(
        _sameBytes(originalLinePixels, linePixelsAfter),
        isTrue,
        reason:
            'joining is a temporary fill boundary; line art must not be edited',
      );

      File('${output.path}/manifest.txt').writeAsStringSync(
        'Flutter production CanvasArea capture\n'
        'Case: ${scenario.id}\n'
        'Operation: real pointer gesture with DrawingTool.bucket\n'
        'Setting: bucket_join_open_strokes=true\n'
        'Line-art pixels unchanged: true\n'
        'Filled pixel: (${scenario.fillX}, ${scenario.fillY})\n',
        mode: FileMode.append,
      );

      debugPrint('BUCKET_FILL_CAPTURE_PASS:${scenario.id}');
      await tester.pumpWidget(const SizedBox());
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}

Future<Uint8List> _decodeRgba(File file) async {
  final codec = await ui.instantiateImageCodec(
    file.readAsBytesSync(),
    targetWidth: _width,
    targetHeight: _height,
  );
  try {
    final frame = await codec.getNextFrame();
    try {
      final data = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      return Uint8List.fromList(data!.buffer.asUint8List());
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  File output,
) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await output.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

Uint8List _readLayer(TileManager tileManager, String key) {
  final bytes = Uint8List(_width * _height * 4);
  for (var tileY = 0; tileY < tileManager.tilesY; tileY++) {
    for (var tileX = 0; tileX < tileManager.tilesX; tileX++) {
      final tile = tileManager.getTile(key, tileX, tileY);
      if (tile == null) continue;
      for (var y = 0; y < TileManager.tileSize; y++) {
        final canvasY = tileY * TileManager.tileSize + y;
        if (canvasY >= _height) break;
        for (var x = 0; x < TileManager.tileSize; x++) {
          final canvasX = tileX * TileManager.tileSize + x;
          if (canvasX >= _width) break;
          final source = (y * TileManager.tileSize + x) * 4;
          final target = (canvasY * _width + canvasX) * 4;
          for (var channel = 0; channel < 4; channel++) {
            bytes[target + channel] = tile[source + channel];
          }
        }
      }
    }
  }
  return bytes;
}

int _alphaAt(Uint8List pixels, int x, int y) =>
    pixels[(y * _width + x) * 4 + 3];

bool _sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
