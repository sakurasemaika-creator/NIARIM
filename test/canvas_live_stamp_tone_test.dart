// スタンプ・トーンは、ペンと同じく描いている間から選んだスタンプ・トーンが
// そのまま出る（所有者の依頼、2026-12-06「スタンプやトーンを描画する時謎の
// 茶色い線を出すのをやめてください。ペン使用時と同じく選択したものが直ぐに
// 反映されるようにしてください。」）。以前は描いている間は差し色の細い線
// （テーマの3つ目の色、既定のテーマで茶色）だけを出し、指を離してから絵に
// していた。取り消しは今までどおり1本の線で1手。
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
import 'package:niarim/models/project.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart' show DrawingTool;
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/stamp_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/project_storage.dart';

const _w = 480;
const _h = 200;
const _out = 'build/canvas-live-stamp-tone';

void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () =>
        SharedPreferences.setMockInitialValues({'pen_pressure_enabled': false}),
  );

  Future<
    ({
      Project project,
      app_undo.UndoManager undo,
      TileManager tiles,
      String key,
      GlobalKey capture,
      Offset Function(Offset) at,
    })
  >
  open(WidgetTester tester, PenSubTool subTool) async {
    tester.view.physicalSize = const Size(900, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final projects = ProjectService();
    final undo = app_undo.UndoManager();
    projects.setUndoManager(undo);
    final brushes = BrushService();
    await tester.runAsync(brushes.init);
    brushes.setCurrentColor(const Color(0xFF2050C0));
    brushes.updateCurrentBrushSize(40, remember: false);
    final p = (await tester.runAsync(
      () => projects.createProject(
        name: 'live-stamp-tone',
        fps: 24,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _w,
        exportHeight: _h,
      ),
    ))!;
    final scene = projects.scenesOf(p.id).first;
    final layer = projects.layersOf(p.id, scene.id, 0).first;
    final key = projects.tileKeyFor(p.id, scene.id, 0, layer.id);
    final providers = await tester.runAsync(buildAppProviders);
    final tones = ToneService();
    final stamps = StampService();
    await tester.runAsync(tones.init);
    await tester.runAsync(stamps.init);
    stamps.selectStamp(stamps.stamps.first.id);
    final capture = GlobalKey();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ...providers!,
          ChangeNotifierProvider<ProjectService>.value(value: projects),
          ChangeNotifierProvider<app_undo.UndoManager>.value(value: undo),
          ChangeNotifierProvider<BrushService>.value(value: brushes),
          ChangeNotifierProvider<ToneService>.value(value: tones),
          ChangeNotifierProvider<StampService>.value(value: stamps),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: RepaintBoundary(
              key: capture,
              child: CanvasArea(
                project: p,
                currentLayerId: layer.id,
                currentTool: DrawingTool.pen,
                currentSubTool: subTool,
                currentFrame: 0,
                sceneId: scene.id,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    final area = find.byType(CanvasArea);
    Offset at(Offset c) {
      final r = canvasDrawingRectFor(
        tester.getSize(area),
        p,
        lift: canvasPaperLift(tester),
      );
      return tester.getTopLeft(area) + r.topLeft + c * (r.width / _w);
    }

    return (
      project: p,
      undo: undo,
      tiles: projects.tileManagerOf(p.id),
      key: key,
      capture: capture,
      at: at,
    );
  }

  Future<void> settle(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  /// How many pixels of the layer have paint on them inside [region].
  int inkIn(TileManager tiles, String key, Rect region) {
    var count = 0;
    for (var y = region.top.toInt(); y < region.bottom.toInt(); y++) {
      for (var x = region.left.toInt(); x < region.right.toInt(); x++) {
        final tile = tiles.getTile(
          key,
          x ~/ TileManager.tileSize,
          y ~/ TileManager.tileSize,
        );
        if (tile == null) continue;
        final i =
            ((y % TileManager.tileSize) * TileManager.tileSize +
                x % TileManager.tileSize) *
            4;
        if (tile[i + 3] != 0) count++;
      }
    }
    return count;
  }

  /// The canvas as it is on the screen now (straight RGBA), also saved as
  /// [name].png.
  Future<(Uint8List, int, int)> shot(
    WidgetTester tester,
    GlobalKey capture,
    String name,
  ) async {
    final boundary =
        capture.currentContext!.findRenderObject() as RenderRepaintBoundary;
    return (await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final raw = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      final size = (image.width, image.height);
      image.dispose();
      Directory(_out).createSync(recursive: true);
      await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
      return (raw!.buffer.asUint8List(), size.$1, size.$2);
    }))!;
  }

  /// Pixels of the screen [pixels] close to the theme's tertiary colour
  /// (the colour the preview line was drawn in).
  int previewLinePixels((Uint8List, int, int) pixels) {
    final tertiary = ThemeService.activeColorScheme.tertiary;
    final r = (tertiary.r * 255).round();
    final g = (tertiary.g * 255).round();
    final b = (tertiary.b * 255).round();
    final raw = pixels.$1;
    var count = 0;
    for (var i = 0; i < raw.length; i += 4) {
      if ((raw[i] - r).abs() < 10 &&
          (raw[i + 1] - g).abs() < 10 &&
          (raw[i + 2] - b).abs() < 10) {
        count++;
      }
    }
    return count;
  }

  for (final subTool in [PenSubTool.stamp, PenSubTool.tone]) {
    testWidgets('${subTool.name}: the stroke shows while the pointer moves, '
        'with no preview line, and undoes in one step', (tester) async {
      final c = await open(tester, subTool);
      final points = [
        const Offset(80, 100),
        const Offset(160, 90),
        const Offset(240, 110),
        const Offset(320, 100),
      ];
      final g = await tester.startGesture(
        c.at(points.first),
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await settle(tester);
      // The first stamp or the first disc of tone is there as soon as the
      // pointer is down.
      expect(
        inkIn(
          c.tiles,
          c.key,
          Rect.fromCircle(center: points.first, radius: 24),
        ),
        greaterThan(0),
      );
      for (final p in points.skip(1)) {
        await g.moveTo(c.at(p));
        await tester.pump();
      }
      await settle(tester);
      // Still drawing: the whole path is on the layer already, nothing is
      // in the undo history yet.
      for (final p in points) {
        expect(
          inkIn(c.tiles, c.key, Rect.fromCircle(center: p, radius: 12)),
          greaterThan(0),
          reason: 'at $p',
        );
      }
      expect(c.undo.undoCount, 0);
      final mid = await shot(tester, c.capture, '${subTool.name}_mid_stroke');
      expect(previewLinePixels(mid), 0);
      // The canvas on the screen shows the paint under the path.
      final paper = canvasDrawingRectFor(
        tester.getSize(find.byType(CanvasArea)),
        c.project,
        lift: canvasPaperLift(tester),
      );
      var darkOnScreen = 0;
      final scale = paper.width / _w;
      for (var y = 85; y <= 115; y++) {
        for (var x = 0; x < (paper.width).toInt(); x++) {
          final sx = (paper.left + x).toInt();
          final sy = (paper.top + y * scale).toInt();
          final i = (sy * mid.$2 + sx) * 4;
          if (mid.$1[i] < 200 && mid.$1[i + 1] < 200) darkOnScreen++;
        }
      }
      expect(darkOnScreen, greaterThan(40));

      await g.up();
      await settle(tester);
      expect(c.undo.undoCount, 1);
      final drawn = inkIn(c.tiles, c.key, const Rect.fromLTWH(0, 0, 480, 200));
      expect(drawn, greaterThan(0));
      await shot(tester, c.capture, '${subTool.name}_lifted');

      c.undo.undo();
      await settle(tester);
      expect(inkIn(c.tiles, c.key, const Rect.fromLTWH(0, 0, 480, 200)), 0);
      c.undo.redo();
      await settle(tester);
      expect(inkIn(c.tiles, c.key, const Rect.fromLTWH(0, 0, 480, 200)), drawn);
    });
  }

  testWidgets('a second finger takes the stamp stroke back', (tester) async {
    final c = await open(tester, PenSubTool.stamp);
    final g = await tester.startGesture(
      c.at(const Offset(100, 100)),
      kind: PointerDeviceKind.touch,
    );
    await settle(tester);
    await g.moveTo(c.at(const Offset(200, 100)));
    await settle(tester);
    expect(
      inkIn(c.tiles, c.key, const Rect.fromLTWH(0, 0, 480, 200)),
      greaterThan(0),
    );
    await g.cancel();
    await settle(tester);
    expect(inkIn(c.tiles, c.key, const Rect.fromLTWH(0, 0, 480, 200)), 0);
    expect(c.undo.undoCount, 0);
  });
}
