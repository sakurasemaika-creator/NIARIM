// スタンプ・トーン・投げ縄塗り・移動は、指を離した後に裏でレイヤーを計算して
// 書く。続けて手早く使っても、前の描き込みを消さず、1回ずつ取り消せること。
//
// コードを読んで見つけた（2026-12-01）：書き込みは1つずつ順に行われず、
// 2つ目の計算が1つ目の書き込みより前のレイヤーを読んで、1つ目を上書きして
// 消していた。取り消しの記録も1つしか開けないので、2つ目には取り消しが残らず、
// 取り消すと2つ目の一部まで消えた。計算の途中で描き始めたペンの線も、
// 後から書かれた結果で消えた。
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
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
import 'package:niarim/services/tone_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/project_storage.dart';

const _w = 480;
const _h = 200;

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
      ValueNotifier<(DrawingTool, PenSubTool)> tool,
      Offset Function(Offset) at,
    })
  >
  open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final projects = ProjectService();
    final undo = app_undo.UndoManager();
    projects.setUndoManager(undo);
    final brushes = BrushService();
    await tester.runAsync(brushes.init);
    brushes.setCurrentColor(const Color(0xFF172639));
    brushes.updateCurrentBrushSize(40, remember: false);
    final p = (await tester.runAsync(
      () => projects.createProject(
        name: 'quick-commits',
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
    final tool = ValueNotifier((DrawingTool.pen, PenSubTool.stamp));
    addTearDown(tool.dispose);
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
            body: ValueListenableBuilder(
              valueListenable: tool,
              builder: (context, t, _) => CanvasArea(
                project: p,
                currentLayerId: layer.id,
                currentTool: t.$1,
                currentSubTool: t.$2,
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
      tool: tool,
      at: at,
    );
  }

  Future<void> tap(WidgetTester tester, Offset at) async {
    final g = await tester.startGesture(
      at,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    await g.moveBy(const Offset(1, 0));
    await g.up();
    await tester.pump();
  }

  Future<void> drag(WidgetTester tester, List<Offset> points) async {
    final g = await tester.startGesture(
      points.first,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    for (final p in points.skip(1)) {
      await g.moveTo(p);
    }
    await g.up();
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester, app_undo.UndoManager undo, int n) {
    return () async {
      for (var i = 0; i < 200 && undo.undoCount < n; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump();
      }
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump();
      }
    }();
  }

  Future<List<int>> inkIn(
    WidgetTester tester,
    TileManager tiles,
    String key,
    List<Rect> regions,
  ) async {
    return (await tester.runAsync(() async {
      final image = await tiles.compositeLayerToImage(key);
      final raw = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      image.dispose();
      return [
        for (final r in regions)
          () {
            var count = 0;
            for (var y = r.top.toInt(); y < r.bottom.toInt(); y++) {
              for (var x = r.left.toInt(); x < r.right.toInt(); x++) {
                if (raw[(y * _w + x) * 4 + 3] != 0) count++;
              }
            }
            return count;
          }(),
      ];
    }))!;
  }

  final regions = [
    Rect.fromCenter(center: const Offset(80, 100), width: 70, height: 70),
    Rect.fromCenter(center: const Offset(240, 100), width: 70, height: 70),
    Rect.fromCenter(center: const Offset(400, 100), width: 70, height: 70),
  ];

  testWidgets('quick stamps keep each other and undo one at a time', (
    tester,
  ) async {
    final c = await open(tester);
    // Three stamps without waiting for the previous one to be written.
    for (final r in regions) {
      await tap(tester, c.at(r.center));
    }
    await settle(tester, c.undo, 3);
    expect(tester.takeException(), isNull);
    expect(c.undo.undoCount, 3);
    var ink = await inkIn(tester, c.tiles, c.key, regions);
    expect(ink.every((n) => n > 0), isTrue, reason: '$ink');

    c.undo.undo();
    await settle(tester, c.undo, 0);
    ink = await inkIn(tester, c.tiles, c.key, regions);
    expect(ink[0], greaterThan(0), reason: '$ink');
    expect(ink[1], greaterThan(0), reason: '$ink');
    expect(ink[2], 0, reason: '$ink');
    c.undo.undo();
    c.undo.undo();
    await settle(tester, c.undo, 0);
    ink = await inkIn(tester, c.tiles, c.key, regions);
    expect(ink, [0, 0, 0]);
  });

  testWidgets('a pen stroke drawn while a stamp is computed stays', (
    tester,
  ) async {
    final c = await open(tester);
    await tap(tester, c.at(regions[0].center));
    c.tool.value = (DrawingTool.pen, PenSubTool.brush);
    await tester.pump();
    await drag(tester, [
      for (var x = 210; x <= 270; x += 4) c.at(Offset(x.toDouble(), 100)),
    ]);
    await settle(tester, c.undo, 2);
    expect(tester.takeException(), isNull);
    expect(c.undo.undoCount, 2);
    final ink = await inkIn(tester, c.tiles, c.key, regions);
    expect(ink[0], greaterThan(0), reason: 'stamp $ink');
    expect(ink[1], greaterThan(0), reason: 'pen line $ink');
  });

  testWidgets('quick lasso fills keep each other', (tester) async {
    final c = await open(tester);
    c.tool.value = (DrawingTool.lasso, PenSubTool.brush);
    await tester.pump();
    for (final r in regions) {
      final s = r.deflate(10);
      await drag(tester, [
        c.at(s.topLeft),
        c.at(s.topRight),
        c.at(s.bottomRight),
        c.at(s.bottomLeft),
        c.at(s.topLeft),
      ]);
    }
    await settle(tester, c.undo, 3);
    expect(tester.takeException(), isNull);
    expect(c.undo.undoCount, 3);
    final ink = await inkIn(tester, c.tiles, c.key, regions);
    expect(ink.every((n) => n > 0), isTrue, reason: '$ink');
  });

  testWidgets('two quick moves both apply and undo separately', (tester) async {
    final c = await open(tester);
    await tap(tester, c.at(regions[0].center));
    await settle(tester, c.undo, 1);
    c.tool.value = (DrawingTool.move, PenSubTool.brush);
    await tester.pump();
    await drag(tester, [
      for (var i = 0; i <= 8; i++) c.at(Offset(80 + i * 20.0, 100)),
    ]);
    await drag(tester, [
      for (var i = 0; i <= 8; i++) c.at(Offset(240 + i * 20.0, 100)),
    ]);
    await settle(tester, c.undo, 3);
    expect(tester.takeException(), isNull);
    expect(c.undo.undoCount, 3);
    var ink = await inkIn(tester, c.tiles, c.key, regions);
    expect(ink[0], 0, reason: '$ink');
    expect(ink[1], 0, reason: '$ink');
    expect(ink[2], greaterThan(0), reason: '$ink');
    c.undo.undo();
    await settle(tester, c.undo, 0);
    ink = await inkIn(tester, c.tiles, c.key, regions);
    expect(ink[1], greaterThan(0), reason: 'after one undo $ink');
    expect(ink[2], 0, reason: 'after one undo $ink');
  });
}
