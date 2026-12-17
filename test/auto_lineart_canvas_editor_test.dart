import 'helpers/project_storage.dart';

import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/auto_lineart_engine.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart' show DrawingTool;
import 'package:niarim/screens/canvas/widgets/auto_lineart_canvas_editor.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Auto line art's control points are edited on the canvas itself, over
/// the filter preview: they follow zoom, pan and rotation, their hit
/// targets are screen-sized at any zoom, a tap asks to delete, a drag
/// moves, and add/delete modes work as they did in the panel's small
/// preview (which is gone).
void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const graph = AutoLineartGraph(
    width: 100,
    height: 100,
    paths: [
      AutoLineartPath(
        points: [
          AutoLineartPoint(20, 50),
          AutoLineartPoint(50, 50),
          AutoLineartPoint(80, 50),
        ],
        startIsJunction: false,
        endIsJunction: false,
        persistence: 1,
      ),
    ],
  );

  late AutoLineartGraph shown;
  late List<(int, int, AutoLineartPoint)> moves;
  late List<AutoLineartGraph> changes;
  late List<int> editStarts;
  late List<int> editEnds;

  /// A 100x100 canvas shown at 400x400 (4 screen px per canvas px), so
  /// the middle point (50, 50) is at the canvas's centre.
  Future<Offset> pumpCanvas(
    WidgetTester tester, {
    AutoLineartControlMode mode = AutoLineartControlMode.move,
    AutoLineartGraph initial = graph,
  }) async {
    tester.view.physicalSize = const Size(600, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    shown = initial;
    moves = [];
    changes = [];
    editStarts = [];
    editEnds = [];

    final projects = ProjectService();
    final undo = app_undo.UndoManager();
    projects.setUndoManager(undo);
    final project = await tester.runAsync(
      () => projects.createProject(
        name: 'lineart-canvas-editor',
        fps: 24,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 100,
        exportHeight: 100,
      ),
    );
    final p = project!;
    final scene = projects.scenesOf(p.id).first;
    final layer = projects.layersOf(p.id, scene.id, 0).first;
    final appProviders = await tester.runAsync(buildAppProviders);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ...appProviders!,
          ChangeNotifierProvider<ProjectService>.value(value: projects),
          ChangeNotifierProvider<app_undo.UndoManager>.value(value: undo),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) => SizedBox(
                  width: 400,
                  height: 400,
                  child: CanvasArea(
                    project: p,
                    currentLayerId: layer.id,
                    currentTool: DrawingTool.pen,
                    lockToolInput: true,
                    currentFrame: 0,
                    sceneId: scene.id,
                    autoLineartEditor: AutoLineartCanvasEditor(
                      graph: shown,
                      mode: mode,
                      onPointMoved: (path, point, at) {
                        moves.add((path, point, at));
                        setState(() {
                          shown = AutoLineartEngine.moveControlPoint(
                            shown,
                            pathIndex: path,
                            pointIndex: point,
                            point: at,
                          );
                        });
                      },
                      onGraphChanged: (next) {
                        changes.add(next);
                        setState(() => shown = next);
                      },
                      onEditStart: editStarts.add,
                      onEditEnd: editEnds.add,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    return tester.getCenter(find.byType(CanvasArea));
  }

  testWidgets('dragging a point on the canvas moves only that point', (
    tester,
  ) async {
    final centre = await pumpCanvas(tester);
    await tester.dragFrom(centre, const Offset(40, -40));
    await tester.pump();

    expect(moves, isNotEmpty);
    expect(moves.last.$1, 0);
    expect(moves.last.$2, 1);
    // 40 screen px at 4 screen px per canvas px.
    expect(moves.last.$3.x, closeTo(60, 1));
    expect(moves.last.$3.y, closeTo(40, 1));
    expect(shown.paths.single.points.first.x, 20);
    expect(editStarts, hasLength(1));
    expect(editEnds, editStarts, reason: 'one touch, one edit');
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('the hit target is screen-sized: 20px away still grabs, '
      'and the point does not jump to the finger', (tester) async {
    final centre = await pumpCanvas(tester);
    await tester.dragFrom(centre + const Offset(20, 0), const Offset(0, -40));
    await tester.pump();

    expect(moves, isNotEmpty);
    expect(moves.last.$2, 1);
    // Grabbed 5 canvas px right of the point, dragged straight up: the
    // point keeps its x instead of jumping under the finger.
    expect(moves.last.$3.x, closeTo(50, 1));
    expect(moves.last.$3.y, closeTo(40, 1));
  });

  testWidgets('overlapping hit targets select the nearest point', (
    tester,
  ) async {
    const near = AutoLineartGraph(
      width: 100,
      height: 100,
      paths: [
        AutoLineartPath(
          points: [
            AutoLineartPoint(45, 50),
            AutoLineartPoint(55, 50),
            AutoLineartPoint(80, 50),
          ],
          startIsJunction: false,
          endIsJunction: false,
          persistence: 1,
        ),
      ],
    );
    final centre = await pumpCanvas(tester, initial: near);
    // Canvas (54, 50): 1px from the second point, 9px from the first.
    await tester.dragFrom(centre + const Offset(16, 0), const Offset(0, -40));
    await tester.pump();
    expect(moves.last.$2, 1);
  });

  testWidgets('after pinch zoom the points follow the view and the hit '
      'target stays screen-sized', (tester) async {
    final centre = await pumpCanvas(tester);
    final a = await tester.startGesture(
      centre - const Offset(50, 0),
      kind: PointerDeviceKind.touch,
    );
    final b = await tester.startGesture(
      centre + const Offset(50, 0),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();
    await b.moveTo(centre + const Offset(100, 0));
    await tester.pump();
    await a.moveTo(centre - const Offset(100, 0));
    await tester.pump();
    await a.up();
    await b.up();
    await tester.pump();
    expect(moves, isEmpty, reason: 'zooming moved no point');

    // Zoomed 2x about the centre: the middle point is still centred,
    // 20 screen px away still grabs it, and 40 screen px of drag is
    // now 5 canvas px.
    await tester.dragFrom(centre + const Offset(20, 0), const Offset(0, -40));
    await tester.pump();
    expect(moves, isNotEmpty);
    expect(moves.last.$2, 1);
    expect(moves.last.$3.y, closeTo(45, 1.5));
  });

  testWidgets('after rotating the view a drag moves the point in canvas '
      'coordinates, not screen ones', (tester) async {
    final centre = await pumpCanvas(tester);
    // Two fingers turn a quarter turn about the centre.
    final a = await tester.startGesture(
      centre - const Offset(60, 0),
      kind: PointerDeviceKind.touch,
    );
    final b = await tester.startGesture(
      centre + const Offset(60, 0),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();
    await a.moveTo(centre - const Offset(0, 60));
    await tester.pump();
    await b.moveTo(centre + const Offset(0, 60));
    await tester.pump();
    await a.up();
    await b.up();
    await tester.pump();
    expect(moves, isEmpty, reason: 'rotating moved no point');

    await tester.dragFrom(centre, const Offset(40, 0));
    await tester.pump();
    expect(moves, isNotEmpty);
    final at = moves.last.$3;
    // A quarter turn: screen-right is canvas up or down, so the point
    // moved about 10 canvas px vertically and hardly at all across.
    expect((at.y - 50).abs(), closeTo(10, 2));
    expect((at.x - 50).abs(), lessThan(2));
  });

  testWidgets('a wobbling tap does not move the point and asks to delete; '
      'cancel keeps it, delete removes it', (tester) async {
    final centre = await pumpCanvas(tester);
    final gesture = await tester.startGesture(centre);
    await gesture.moveBy(const Offset(2, 1));
    await gesture.moveBy(const Offset(1, -2));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(moves, isEmpty, reason: 'the point stays where it was');
    final ja = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(ja.filterAutoLineartDeletePointConfirm), findsOneWidget);
    await tester.tap(find.text(ja.commonCancel));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    expect(shown.paths.single.points, hasLength(3));

    await tester.tapAt(centre);
    await tester.pumpAndSettle();
    await tester.tap(find.text(ja.commonDelete));
    await tester.pumpAndSettle();
    expect(changes, hasLength(1));
    expect(shown.paths.single.points, hasLength(2));
  });

  testWidgets('in add mode a tap on a line adds a point on release, '
      'and a drag adds nothing', (tester) async {
    final centre = await pumpCanvas(tester, mode: AutoLineartControlMode.add);
    // On the segment between the first two points: canvas (35, 50).
    final onSegment = centre + const Offset(-60, 0);
    final press = await tester.startGesture(onSegment);
    await tester.pump();
    expect(changes, isEmpty, reason: 'nothing yet while the finger is down');
    await press.up();
    await tester.pump();
    expect(changes, hasLength(1));
    expect(shown.paths.single.points, hasLength(4));
    expect(shown.paths.single.points[1].x, closeTo(35, 1));
    expect(editStarts, hasLength(1));
    expect(editEnds, editStarts);

    final drag = await tester.startGesture(onSegment);
    await drag.moveBy(const Offset(0, 60));
    await drag.up();
    await tester.pump();
    expect(changes, hasLength(1), reason: 'a drag is not a tap');
  });

  testWidgets('in delete mode a tap deletes the point at once', (tester) async {
    final centre = await pumpCanvas(
      tester,
      mode: AutoLineartControlMode.delete,
    );
    await tester.tapAt(centre);
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(changes, hasLength(1));
    expect(shown.paths.single.points, hasLength(2));
    expect(editStarts, hasLength(1));
    expect(editEnds, editStarts);
  });

  testWidgets('a press away from every point moves nothing', (tester) async {
    final centre = await pumpCanvas(tester);
    await tester.dragFrom(
      centre + const Offset(-160, -160),
      const Offset(40, 40),
    );
    await tester.pump();
    expect(moves, isEmpty);
    expect(changes, isEmpty);
    expect(editStarts, isEmpty);
  });

  group('graph helpers', () {
    test('hit point and segment respect the tolerance', () {
      expect(autoLineartHitPoint(graph, const Offset(52, 50), 6), (0, 1));
      expect(autoLineartHitPoint(graph, const Offset(52, 50), 1), isNull);
      expect(autoLineartHitSegment(graph, const Offset(35, 53), 4), (0, 1));
      expect(autoLineartHitSegment(graph, const Offset(35, 60), 4), isNull);
    });

    test('insert and delete keep corners and junctions straight', () {
      const withCorner = AutoLineartGraph(
        width: 100,
        height: 100,
        paths: [
          AutoLineartPath(
            points: [
              AutoLineartPoint(10, 10),
              AutoLineartPoint(50, 10),
              AutoLineartPoint(50, 50),
            ],
            startIsJunction: true,
            endIsJunction: false,
            persistence: 1,
            corners: [1],
          ),
        ],
      );
      final inserted = autoLineartGraphWithPointInserted(
        withCorner,
        0,
        1,
        const AutoLineartPoint(30, 10),
      );
      expect(inserted.paths.single.points, hasLength(4));
      expect(inserted.paths.single.corners, [2]);

      final deletedEnd = autoLineartGraphWithPointDeleted(withCorner, 0, 0);
      expect(deletedEnd.paths.single.startIsJunction, isFalse);
      expect(deletedEnd.paths.single.points, hasLength(2));

      final gone = autoLineartGraphWithPointDeleted(deletedEnd, 0, 0);
      expect(gone.paths, isEmpty, reason: 'a line of one point goes away');
    });

    test('points clamp inside the canvas', () {
      final at = autoLineartClampPoint(graph, const Offset(-5, 250));
      expect(at.x, 0);
      expect(at.y, 99);
    });

    test('the painter draws at any view transform', () async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final view = Matrix4.identity()
        ..translateByDouble(200, 200, 0, 1)
        ..rotateZ(0.7)
        ..scaleByDouble(3, 3, 1, 1)
        ..translateByDouble(-200, -200, 0, 1);
      AutoLineartControlPainter(
        graph: graph,
        drawingRect: const Rect.fromLTWH(0, 0, 400, 400),
        viewTransform: view,
        color: Colors.red,
        outlineColor: Colors.white,
        activePoint: (0, 1),
      ).paint(canvas, const Size(400, 400));
      final image = await recorder.endRecording().toImage(400, 400);
      image.dispose();
    });
  });
}
