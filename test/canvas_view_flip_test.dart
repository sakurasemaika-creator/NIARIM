import 'helpers/project_storage.dart';

import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/screens/canvas/canvas_screen.dart' show DrawingTool;
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _w = 600;
const _h = 300;

/// 表示だけの左右・上下の反転（キャンバスの上部バー、所有者の依頼
/// 2026-12-04）：作品の絵は変えず、画面への出し方だけを鏡に映す。反転した
/// 表示でも、ペン・選択範囲・ハンドル・ピンチ・ホイールの拡大・全体表示・
/// ナビゲーターは、指・ペンの下で働く。
void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('canvasViewFlipMatrix', () {
    const size = Size(400, 300);
    Offset map(Matrix4 m, Offset p) => MatrixUtils.transformPoint(m, p);

    test('mirrors around the middle of the widget', () {
      final h = canvasViewFlipMatrix(size, horizontal: true, vertical: false);
      expect(map(h, const Offset(10, 20)), const Offset(390, 20));
      expect(map(h, const Offset(200, 150)), const Offset(200, 150));
      final v = canvasViewFlipMatrix(size, horizontal: false, vertical: true);
      expect(map(v, const Offset(10, 20)), const Offset(10, 280));
      final both = canvasViewFlipMatrix(size, horizontal: true, vertical: true);
      expect(map(both, const Offset(10, 20)), const Offset(390, 280));
      // The drawing rectangle (centred) lands on itself.
      final rect = canvasDrawingRectFor(size, null);
      expect(MatrixUtils.transformRect(both, rect), rect);
    });

    test('no flip leaves the view as it is', () {
      final view = Matrix4.diagonal3Values(2, 2, 1)..setTranslationRaw(5, 7, 0);
      expect(
        identical(
          canvasViewWithFlip(view, size, horizontal: false, vertical: false),
          view,
        ),
        isTrue,
      );
      final flipped = canvasViewWithFlip(
        view,
        size,
        horizontal: true,
        vertical: false,
      );
      // Zoom applies after the mirror: (10,20) → (390,20) → ×2 + (5,7).
      expect(map(flipped, const Offset(10, 20)), const Offset(785, 47));
    });
  });

  testWidgets('a flipped view draws, selects and zooms under the pointer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 500);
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
        name: 'view-flip',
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
    final tm = projects.tileManagerOf(p.id);

    final providers = await tester.runAsync(buildAppProviders);
    var tool = DrawingTool.pen;
    var flipH = false;
    var flipV = false;
    CanvasViewRequest? request;
    Uint8List? mask;
    late StateSetter rebuild;
    final screen = GlobalKey();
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
            body: RepaintBoundary(
              key: screen,
              child: StatefulBuilder(
                builder: (context, setState) {
                  rebuild = setState;
                  return CanvasArea(
                    project: projects.projects.firstWhere((e) => e.id == p.id),
                    currentLayerId: layer.id,
                    currentTool: tool,
                    currentFrame: 0,
                    sceneId: scene.id,
                    viewFlipHorizontal: flipH,
                    viewFlipVertical: flipV,
                    viewRequest: request,
                    onSelectionMaskChanged: (m) => mask = m,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    final area = find.byType(CanvasArea);
    Future<void> settle() async {
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
      }
      await tester.pump();
    }

    /// The transform the canvas is shown with (zoom, pan, rotation, flip).
    Matrix4 shown() => tester
        .widget<Transform>(
          find
              .ancestor(
                of: find
                    .descendant(
                      of: area,
                      matching: find.byType(RepaintBoundary),
                    )
                    .first,
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform;

    Offset toScreen(Offset canvasPoint) {
      final rect = canvasDrawingRectFor(tester.getSize(area), p);
      final local = rect.topLeft + canvasPoint * (rect.width / _w);
      return tester.getTopLeft(area) +
          MatrixUtils.transformPoint(shown(), local);
    }

    Offset toCanvas(Offset global) {
      final rect = canvasDrawingRectFor(tester.getSize(area), p);
      final inverse = Matrix4.inverted(shown());
      final local = MatrixUtils.transformPoint(
        inverse,
        global - tester.getTopLeft(area),
      );
      return (local - rect.topLeft) / (rect.width / _w);
    }

    Future<void> setView({bool? h, bool? v, CanvasViewAction? action}) async {
      rebuild(() {
        if (h != null) flipH = h;
        if (v != null) flipV = v;
        if (action != null) {
          request = CanvasViewRequest((request?.serial ?? 0) + 1, action);
        }
      });
      // The flip and the view request are taken on the next frame.
      await tester.pump();
      await tester.pump();
    }

    Future<void> drag(List<Offset> screenPoints) async {
      final g = await tester.startGesture(
        screenPoints.first,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await tester.pump();
      for (var i = 1; i < screenPoints.length; i++) {
        for (var s = 1; s <= 6; s++) {
          await g.moveTo(
            Offset.lerp(screenPoints[i - 1], screenPoints[i], s / 6)!,
          );
          await tester.pump(const Duration(milliseconds: 16));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 2)),
          );
        }
      }
      await g.up();
      await settle();
    }

    int alphaAt(int x, int y) {
      final tile = tm.getTile(key, x ~/ 256, y ~/ 256);
      if (tile == null) return 0;
      return tile[((y % 256) * 256 + x % 256) * 4 + 3];
    }

    Future<Uint8List> screenPixels() async {
      final boundary =
          screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!.buffer.asUint8List();
      }))!;
    }

    // ── 左右反転：画面の左で描いた線は、作品の右（鏡の位置）に入る ──
    await setView(h: true);
    expect(shown().entry(0, 0), lessThan(0), reason: 'shown mirrored');
    // On the screen, from the left part of the canvas to the right.
    final left = tester.getTopLeft(area) + const Offset(200, 150);
    final right = tester.getTopLeft(area) + const Offset(260, 150);
    final from = toCanvas(left);
    final to = toCanvas(right);
    expect(from.dx, greaterThan(to.dx), reason: 'screen right is canvas left');
    expect(from.dy, closeTo(to.dy, 0.01));
    await drag([left, right]);
    expect(undo.canUndo, isTrue);
    final mid = Offset.lerp(from, to, 0.5)!;
    expect(alphaAt(mid.dx.round(), mid.dy.round()), greaterThan(200));
    // The unflipped place of the same screen point stays empty.
    final rect = canvasDrawingRectFor(tester.getSize(area), p);
    final unflipped =
        (Offset.lerp(left, right, 0.5)! -
            tester.getTopLeft(area) -
            rect.topLeft) /
        (rect.width / _w);
    expect(alphaAt(unflipped.dx.round(), unflipped.dy.round()), 0);
    // And the line is shown under the pointer.
    final pixels = await screenPixels();
    final size = tester.getSize(find.byKey(screen));
    final under = Offset.lerp(left, right, 0.5)!;
    final i = (under.dy.round() * size.width.round() + under.dx.round()) * 4;
    expect(pixels[i], greaterThan(180), reason: 'red under the pointer');
    expect(pixels[i + 1], lessThan(90));
    undo.undo();
    await settle();

    // ── 上下にも反転：選択範囲は指の下の範囲（作品では上下左右の鏡）──
    await setView(v: true);
    expect(shown().entry(1, 1), lessThan(0));
    rebuild(() => tool = DrawingTool.selectRect);
    await tester.pump();
    final topLeftOnScreen = tester.getTopLeft(area) + const Offset(150, 60);
    final bottomRightOnScreen =
        tester.getTopLeft(area) + const Offset(250, 140);
    await drag([topLeftOnScreen, bottomRightOnScreen]);
    expect(mask, isNotNull);
    final a = toCanvas(topLeftOnScreen);
    final b = toCanvas(bottomRightOnScreen);
    final selected = Rect.fromPoints(a, b);
    bool inMask(Offset c) => mask![c.dy.round() * _w + c.dx.round()] != 0;
    expect(inMask(selected.center), isTrue);
    expect(inMask(selected.deflate(4).topLeft), isTrue);
    expect(inMask(selected.deflate(4).bottomRight), isTrue);
    expect(inMask(selected.inflate(6).topLeft), isFalse);
    // On the screen the selection is under the pointer's rectangle.
    expect(
      toScreen(selected.center),
      offsetMoreOrLessEquals(
        Offset.lerp(topLeftOnScreen, bottomRightOnScreen, 0.5)!,
        epsilon: 1.5,
      ),
    );

    // A scale handle is grabbed where it is drawn (the selection's corner as
    // shown): dragging it away from the middle scales the selection up.
    dynamic painter() => tester
        .widgetList<CustomPaint>(
          find.descendant(of: area, matching: find.byType(CustomPaint)),
        )
        .map((paint) => paint.painter)
        .firstWhere((p) => p.runtimeType.toString() == '_CanvasPainter');
    final bounds = painter().selectionAffordanceBounds as Rect;
    final corner = toScreen(bounds.bottomRight);
    final outward = corner + (corner - toScreen(bounds.center)) * 0.3;
    final g = await tester.startGesture(
      corner,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    await tester.pump();
    for (var s = 1; s <= 6; s++) {
      await g.moveTo(Offset.lerp(corner, outward, s / 6)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    final live = painter().selectionTransformLive as Matrix4?;
    expect(live, isNotNull, reason: 'the corner handle was grabbed');
    expect(live!.entry(0, 0), greaterThan(1.1), reason: 'scaled up');
    expect(live.entry(1, 0).abs(), lessThan(1e-6), reason: 'not rotated');
    await g.up();
    await settle();
    expect(tester.takeException(), isNull);
    undo.undo();
    await settle();

    // ── 反転を切り替えても、画面の真ん中に見えていた所は真ん中に残る ──
    await setView(action: CanvasViewAction.zoomIn);
    await setView(action: CanvasViewAction.zoomIn);
    await setView(action: CanvasViewAction.rotateRight);
    final center = tester.getCenter(area);
    // Move the view so the middle of the screen is off the middle of the work.
    final g2 = await tester.startGesture(
      center + const Offset(-80, 0),
      kind: PointerDeviceKind.touch,
    );
    final g3 = await tester.startGesture(
      center + const Offset(80, 0),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();
    for (var s = 1; s <= 6; s++) {
      await g2.moveTo(center + Offset(-80 + 10.0 * s, 8.0 * s));
      await g3.moveTo(center + Offset(80 + 10.0 * s, 8.0 * s));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g2.up();
    await g3.up();
    await settle();
    final atCenter = toCanvas(center);
    await setView(h: false);
    expect(
      toCanvas(center),
      offsetMoreOrLessEquals(atCenter, epsilon: 0.5),
      reason: 'turning the flip keeps the middle of the screen',
    );
    await setView(h: true, v: false);
    expect(toCanvas(center), offsetMoreOrLessEquals(atCenter, epsilon: 0.5));

    // ── 反転したままのピンチ：動かした指の下の点はその指に付いてくる ──
    final anchor = center + const Offset(-60, 20);
    final moving = center + const Offset(60, -20);
    final underAnchor = toCanvas(anchor);
    final underMoving = toCanvas(moving);
    final f1 = await tester.startGesture(anchor, kind: PointerDeviceKind.touch);
    final f2 = await tester.startGesture(moving, kind: PointerDeviceKind.touch);
    await tester.pump();
    const end = Offset(110, -70);
    for (var s = 1; s <= 8; s++) {
      await f2.moveTo(center + Offset.lerp(const Offset(60, -20), end, s / 8)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await f1.up();
    await f2.up();
    await settle();
    expect(toCanvas(anchor), offsetMoreOrLessEquals(underAnchor, epsilon: 0.5));
    expect(
      toCanvas(center + end),
      offsetMoreOrLessEquals(underMoving, epsilon: 0.5),
    );
    expect(
      shown().entry(0, 0) * shown().entry(1, 1) -
          shown().entry(0, 1) * shown().entry(1, 0),
      lessThan(0),
      reason: 'still a mirror image',
    );

    // ── Ctrl＋ホイール：カーソルの下の点のまま拡大する ──
    final cursor = center + const Offset(40, 30);
    final underCursor = toCanvas(cursor);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(cursor));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -20)));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(toCanvas(cursor), offsetMoreOrLessEquals(underCursor, epsilon: 0.5));

    // ── ナビゲーターで選んだ所が画面の真ん中に来る ──
    rebuild(() {
      request = CanvasViewRequest(
        (request?.serial ?? 0) + 1,
        CanvasViewAction.centerOn,
        normalizedCenter: const Offset(0.25, 0.75),
      );
    });
    await tester.pump();
    await tester.pump();
    expect(
      toCanvas(center),
      offsetMoreOrLessEquals(const Offset(_w * 0.25, _h * 0.75), epsilon: 1),
    );

    // ── 全体表示：反転したまま作品全体が描画範囲に収まる ──
    await setView(v: true, action: CanvasViewAction.fit);
    expect(
      toScreen(Offset.zero),
      offsetMoreOrLessEquals(
        tester.getTopLeft(area) + rect.bottomRight,
        epsilon: 0.5,
      ),
      reason: 'the top-left corner of the work is shown at the bottom right',
    );
    await setView(h: false, v: false);
    expect(
      toScreen(Offset.zero),
      offsetMoreOrLessEquals(
        tester.getTopLeft(area) + rect.topLeft,
        epsilon: 0.5,
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
