import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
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

import 'helpers/canvas_paper.dart';
import 'helpers/fill_fixtures.dart';
import 'helpers/project_storage.dart';

const _w = 300;
const _h = 300;

/// The bucket's 「途切れた線をつないで塗る」 joins the open lines of each
/// layer on its own (所有者の指定：全レイヤー統合ではなくレイヤーごとに判定):
/// two L strokes that make a box with gaps at two corners, on two layers, are
/// not closed into a box, though they look like one on the canvas (neither
/// closes on its own); on one layer they are.
void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();

  // A box round the middle with 10 px gaps at its top-left and bottom-right
  // corners.
  final left = [(70.0, 90.0), (240.0, 90.0), (240.0, 200.0)];
  final right = [(230.0, 210.0), (60.0, 210.0), (60.0, 100.0)];

  Uint8List drawn(List<List<(double, double)>> strokes) {
    final rgba = Uint8List(_w * _h * 4);
    for (final points in strokes) {
      drawStroke(rgba, _w, _h, points, 5);
    }
    return rgba;
  }

  for (final together in [false, true]) {
    testWidgets(
      together
          ? 'two L strokes on one layer are joined into a box'
          : 'two L strokes on two layers are not joined to each other',
      (tester) async {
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
        brushes.setCurrentColor(const Color(0xFFFF0000));
        final p = (await tester.runAsync(
          () => projects.createProject(
            name: 'bucket-layers',
            fps: 24,
            durationSeconds: 1,
            backgroundColor: 0xFFFFFFFF,
            exportWidth: _w,
            exportHeight: _h,
          ),
        ))!;
        final scene = projects.scenesOf(p.id).first;
        final fill = projects.layersOf(p.id, scene.id, 0).first;
        final tm = projects.tileManagerOf(p.id);
        String keyOf(Layer layer) =>
            projects.tileKeyFor(p.id, scene.id, 0, layer.id);
        Layer lines(String name) => projects.addLayer(
          projectId: p.id,
          sceneId: scene.id,
          frameIndex: 0,
          type: LayerType.normal,
          name: name,
        );
        if (together) {
          tm.replaceLayerPixels(keyOf(lines('lines')), drawn([left, right]));
        } else {
          tm.replaceLayerPixels(keyOf(lines('left')), drawn([left]));
          tm.replaceLayerPixels(keyOf(lines('right')), drawn([right]));
        }
        undo.clear();

        final providers = await tester.runAsync(buildAppProviders);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ...providers!,
              ChangeNotifierProvider<ProjectService>.value(value: projects),
              ChangeNotifierProvider<app_undo.UndoManager>.value(value: undo),
              ChangeNotifierProvider<BrushService>.value(value: brushes),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: CanvasArea(
                  project: projects.projects.firstWhere((e) => e.id == p.id),
                  currentLayerId: fill.id,
                  currentTool: DrawingTool.bucket,
                  isEraser: false,
                  currentFrame: 0,
                  sceneId: scene.id,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);

        final area = find.byType(CanvasArea);
        final rect = canvasDrawingRectFor(
          tester.getSize(area),
          p,
          lift: canvasPaperLift(tester),
        );
        final middle =
            tester.getTopLeft(area) +
            rect.topLeft +
            rect.size.center(Offset.zero);
        final g = await tester.startGesture(
          middle,
          kind: PointerDeviceKind.mouse,
          buttons: kPrimaryMouseButton,
        );
        for (var i = 0; i < 30; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
          await tester.pump();
        }
        await g.up();
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
          await tester.pump();
        }
        expect(tester.takeException(), isNull);

        final painted = _readLayer(tm, keyOf(fill));
        int alphaAt(int x, int y) => painted[(y * _w + x) * 4 + 3];
        expect(alphaAt(150, 150), 255, reason: 'the middle is filled');
        if (together) {
          expect(alphaAt(10, 10), 0, reason: 'the box holds the fill');
          // Out to the corners, sharp, and across the gaps the joins are
          // painted (no unpainted slit).
          expect(alphaAt(64, 94), 255);
          expect(alphaAt(236, 206), 255);
          expect(alphaAt(65, 90), 255);
        } else {
          expect(
            alphaAt(10, 10),
            255,
            reason: 'the fill runs out between the two layers\' lines',
          );
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}

Uint8List _readLayer(TileManager tm, String key) {
  final out = Uint8List(_w * _h * 4);
  for (var ty = 0; ty < tm.tilesY; ty++) {
    for (var tx = 0; tx < tm.tilesX; tx++) {
      final tile = tm.getTile(key, tx, ty);
      if (tile == null) continue;
      for (var y = 0; y < TileManager.tileSize; y++) {
        final cy = ty * TileManager.tileSize + y;
        if (cy >= _h) break;
        for (var x = 0; x < TileManager.tileSize; x++) {
          final cx = tx * TileManager.tileSize + x;
          if (cx >= _w) break;
          final s = (y * TileManager.tileSize + x) * 4;
          final d = (cy * _w + cx) * 4;
          for (var k = 0; k < 4; k++) {
            out[d + k] = tile[s + k];
          }
        }
      }
    }
  }
  return out;
}
