// 保持セル数（その絵を何セル見せるか）は、保存・再生・書き出しに反映する。
//
// 所有者の依頼（2026-12-02）「保持セル数はちゃんと設定した分保存・反映される
// ようにしましょう」「上書きかずらすかユーザーが選べるようにしましょう。
// 保持セルを選択するポップアップの中でラジオボタンを1つ追加するイメージで」。
// 以前は数を覚えるだけで、保存にも再生・書き出しにも入っていなかった。
//
// 保持したセルは時間の枠（コマ）として持ち、絵は持たずに前の絵を見せる
// （Frame.held）。ずらすと後ろのコマが後ろへ動き、上書きすると後ろのコマが
// この絵になる（長さは変わらない）。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' hide UndoManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/layer_range_resolver.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/frame_strip_widget.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

const _size = 64;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('niarim-frame-hold-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => temp.path);
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  final undoOf = Expando<UndoManager>('undo');

  /// Paints the drawing of [frame] all in [grey].
  void paint(
    ProjectService service,
    String id,
    String sceneId,
    int frame,
    int grey,
  ) {
    final layer = service
        .layersOf(id, sceneId, frame)
        .firstWhere((l) => l.type == LayerType.normal);
    final pixels = Uint8List(_size * _size * 4);
    for (var i = 0; i < pixels.length; i += 4) {
      pixels[i] = grey;
      pixels[i + 1] = grey;
      pixels[i + 2] = grey;
      pixels[i + 3] = 255;
    }
    service
        .tileManagerOf(id)
        .replaceLayerPixels(
          service.tileKeyFor(id, sceneId, frame, layer.id),
          pixels,
        );
  }

  /// A work of [count] frames; frame i is painted in the grey 10·(i+1).
  Future<(ProjectService, Project, String)> work(int count) async {
    final undo = UndoManager();
    final service = ProjectService()..setUndoManager(undo);
    undoOf[service] = undo;
    await service.init();
    final project = await service.createProject(
      name: '保持セル',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: _size,
      exportHeight: _size,
    );
    final sceneId = service.scenesOf(project.id).first.id;
    service.setSceneFrameCount(project.id, sceneId, count);
    for (var i = 0; i < count; i++) {
      paint(service, project.id, sceneId, i, 10 * (i + 1));
    }
    return (service, project, sceneId);
  }

  /// The grey the drawing shown at [frame] has (0 when it shows nothing).
  int greyAt(ProjectService service, String id, String sceneId, int frame) {
    final layer = service
        .layersOf(id, sceneId, frame)
        .firstWhere((l) => l.type == LayerType.normal);
    final key = service.tileKeyFor(id, sceneId, frame, layer.id);
    final tile = service.tileManagerOf(id).getTile(key, 0, 0);
    return tile?[3] == 0 || tile == null ? 0 : tile[0];
  }

  List<int> greys(ProjectService service, String id, String sceneId) => [
    for (var i = 0; i < service.frameCount(id, sceneId); i++)
      greyAt(service, id, sceneId, i),
  ];

  List<bool> held(ProjectService service, String id, String sceneId) => [
    for (final frame in service.sceneOf(id, sceneId)!.frames) frame.held,
  ];

  test(
    'copying cells on the timeline adds one cell each: a held cell holds '
    'one cell longer, a held drawing is copied after its held cells',
    () async {
      final (service, project, scene) = await work(3);
      service.setFrameHold(project.id, scene, 1, 2);
      expect(greys(service, project.id, scene), [10, 20, 20, 30]);

      // The drawing (cell 2): its copy comes after the held cell, which keeps
      // holding cell 2.
      service.duplicateCell(project.id, scene, 1);
      expect(greys(service, project.id, scene), [10, 20, 20, 20, 30]);
      expect(held(service, project.id, scene), [
        false,
        false,
        true,
        false,
        false,
      ]);
      expect(service.drawnFrameIndex(project.id, scene, 2), 1);

      // The held cell (cell 3): cell 2 is held one cell longer.
      service.duplicateCell(project.id, scene, 2);
      expect(greys(service, project.id, scene), [10, 20, 20, 20, 20, 30]);
      expect(held(service, project.id, scene), [
        false,
        false,
        true,
        true,
        false,
        false,
      ]);
      expect(service.frameHold(project.id, scene, 1), 3);

      // One step each.
      undoOf[service]!.undo(projectId: project.id);
      expect(greys(service, project.id, scene), [10, 20, 20, 20, 30]);
      undoOf[service]!.undo(projectId: project.id);
      expect(greys(service, project.id, scene), [10, 20, 20, 30]);
      expect(held(service, project.id, scene), [false, false, true, false]);
    },
  );

  test('shifting holds a drawing for more cells and moves the rest later; '
      'one undo step', () async {
    final (service, project, scene) = await work(3);
    service.setFrameHold(project.id, scene, 0, 3);
    expect(greys(service, project.id, scene), [10, 10, 10, 20, 30]);
    expect(held(service, project.id, scene), [false, true, true, false, false]);
    expect(service.frameHold(project.id, scene, 0), 3);
    expect(service.frameHold(project.id, scene, 2), 3);
    expect(service.drawnFrameIndex(project.id, scene, 2), 0);

    service.setFrameHold(project.id, scene, 0, 2);
    expect(greys(service, project.id, scene), [10, 10, 20, 30]);

    undoOf[service]!.undo(projectId: project.id);
    expect(greys(service, project.id, scene), [10, 10, 10, 20, 30]);
    undoOf[service]!.undo(projectId: project.id);
    expect(greys(service, project.id, scene), [10, 20, 30]);
    service.dispose();
  });

  test('overwriting holds a drawing over the frames after it; the length '
      'stays and a drawing held past them keeps its later cells', () async {
    final (service, project, scene) = await work(4);
    // 10, 20 held for 3 cells, 30, 40.
    service.setFrameHold(project.id, scene, 1, 3);
    expect(greys(service, project.id, scene), [10, 20, 20, 20, 30, 40]);

    service.setFrameHold(
      project.id,
      scene,
      0,
      3,
      change: FrameHoldChange.overwrite,
    );
    expect(greys(service, project.id, scene), [
      10,
      10,
      10,
      20,
      30,
      40,
    ], reason: '20 keeps the cell after the overwritten ones');
    expect(held(service, project.id, scene), [
      false,
      true,
      true,
      false,
      false,
      false,
    ]);

    // Holding it shorter leaves empty frames; the length stays.
    service.setFrameHold(
      project.id,
      scene,
      0,
      1,
      change: FrameHoldChange.overwrite,
    );
    expect(greys(service, project.id, scene), [10, 0, 0, 20, 30, 40]);
    expect(held(service, project.id, scene).every((h) => !h), isTrue);
    expect(
      service.layersOf(project.id, scene, 1).map((l) => l.id),
      service
          .layersOf(project.id, scene, 0)
          .where((l) => l.type == LayerType.normal)
          .map((l) => l.id),
      reason: 'an empty frame has the layers of the drawing it held',
    );

    // Overwriting past the end adds cells.
    service.setFrameHold(
      project.id,
      scene,
      5,
      3,
      change: FrameHoldChange.overwrite,
    );
    expect(greys(service, project.id, scene), [10, 0, 0, 20, 30, 40, 40, 40]);
    service.dispose();
  });

  test('a held work is saved and read back', () async {
    final (service, project, scene) = await work(3);
    service.setFrameHold(project.id, scene, 1, 3);
    await service.saveProject(project.id);
    service.dispose();

    final next = ProjectService();
    await next.init();
    addTearDown(next.dispose);
    next.readTilesNow(project.id);
    final reopened = next.scenesOf(project.id).first.id;
    expect(greys(next, project.id, reopened), [10, 20, 20, 20, 30]);
    expect(next.frameHold(project.id, reopened, 1), 3);
  });

  test('the export draws a held cell with the drawing it holds', () async {
    final (service, project, sceneId) = await work(2);
    service.setFrameHold(project.id, sceneId, 0, 2);
    final scenes = service.scenesOf(project.id);
    final scene = scenes.first;
    final homes = buildLayerHomeIndex(scenes);
    Future<Uint8List> render(int frame) => ExportEngine().renderFrame(
      layers: resolveFrameLayers(
        scenes,
        homes,
        scene.id,
        frame,
        scene.frames[frame].layers,
      ),
      tileManager: service.tileManagerOf(project.id),
      sceneId: scene.id,
      frameIndex: frame,
      drawingWidth: _size,
      drawingHeight: _size,
      width: _size,
      height: _size,
      backgroundColor: 0xFFFFFFFF,
      layerHomes: homes,
      scene: scene,
    );
    final first = await render(0);
    final heldCell = await render(1);
    final next = await render(2);
    expect(first[0], 10);
    expect(heldCell, first);
    expect(next[0], 20);
    service.dispose();
  });

  test('removing, pasting into and moving held cells keep the drawings they '
      'show', () async {
    final (service, project, scene) = await work(2);
    service.setFrameHold(project.id, scene, 0, 3);
    expect(greys(service, project.id, scene), [10, 10, 10, 20]);

    // Removing the first cell of a held drawing makes it one cell shorter.
    service.removeFrame(project.id, scene, 0);
    expect(greys(service, project.id, scene), [10, 10, 20]);
    expect(held(service, project.id, scene), [false, true, false]);
    undoOf[service]!.undo(projectId: project.id);

    // A frame pasted inside a held drawing: the cells after it still show
    // that drawing.
    service.insertDuplicatedFrame(
      projectId: project.id,
      sourceSceneId: scene,
      sourceFrameIndex: 3,
      targetSceneId: scene,
      insertAt: 1,
    );
    expect(greys(service, project.id, scene), [10, 20, 10, 10, 20]);
    undoOf[service]!.undo(projectId: project.id);

    // A held cell copied is the drawing it shows.
    service.insertDuplicatedFrame(
      projectId: project.id,
      sourceSceneId: scene,
      sourceFrameIndex: 2,
      targetSceneId: scene,
      insertAt: 4,
    );
    expect(greys(service, project.id, scene), [10, 10, 10, 20, 10]);
    expect(held(service, project.id, scene).last, isFalse);
    undoOf[service]!.undo(projectId: project.id);

    // A held cell moved behind another drawing keeps its own.
    service.reorderFrames(project.id, scene, [0, 1, 3, 2]);
    expect(greys(service, project.id, scene), [10, 10, 20, 10]);
    // Moved to the start too.
    undoOf[service]!.undo(projectId: project.id);
    service.reorderFrames(project.id, scene, [1, 0, 2, 3]);
    expect(greys(service, project.id, scene), [10, 10, 10, 20]);
    expect(held(service, project.id, scene).first, isFalse);
    service.dispose();
  });

  test('duplicating a held drawing copies it with its hold; removing it with '
      'its hold takes all its cells', () async {
    final (service, project, scene) = await work(2);
    service.setFrameHold(project.id, scene, 0, 2);
    service.duplicateFrame(project.id, scene, 0);
    expect(greys(service, project.id, scene), [10, 10, 10, 10, 20]);
    expect(held(service, project.id, scene), [false, true, false, true, false]);
    service.removeFrameWithHold(project.id, scene, 3);
    expect(greys(service, project.id, scene), [10, 10, 20]);
    service.dispose();
  });

  testWidgets('the hold dialog chooses between shifting and overwriting; the '
      'frame strip shows held cells and skips them', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    final providers = (await tester.runAsync(buildAppProviders))!;
    ProjectService? projects;
    StateSetter? rebuild;
    String? projectId;
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MultiProvider(
          providers: providers,
          child: Builder(
            builder: (themeContext) => MaterialApp(
              theme: themeContext.watch<ThemeService>().themeData,
              locale: const Locale('ja'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: StatefulBuilder(
                builder: (context, setState) {
                  projects ??= context.read<ProjectService>();
                  rebuild = setState;
                  if (projectId == null) return const SizedBox.expand();
                  return CanvasScreen(projectId: projectId);
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final project = (await tester.runAsync(
      () => projects!.createProject(
        name: '保持セル',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 320,
      ),
    ))!;
    projectId = project.id;
    final ps = projects!;
    final scene = ps.scenesOf(project.id).first.id;
    ps.setSceneFrameCount(project.id, scene, 4);
    rebuild!(() {});
    await tester.pump(const Duration(milliseconds: 1400));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    final before = ps.frameCount(project.id, scene);

    Future<void> openHold(int cell) async {
      await tester.longPress(find.byKey(ValueKey('frameStripCell$cell')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('frameStripMenuHold')));
      await tester.pumpAndSettle();
    }

    await openHold(0);
    expect(find.text(l10n.frameStripHoldShiftTitle), findsOneWidget);
    expect(find.text(l10n.frameStripHoldOverwriteTitle), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add).last);
    await tester.tap(find.byIcon(Icons.add).last);
    await tester.tap(find.byKey(const Key('frameStripHoldOverwrite')));
    await tester.pump();
    final dialogRect = tester.getRect(find.byType(AlertDialog));
    expect(dialogRect.height, lessThanOrEqualTo(640));
    await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      Directory('build/frame-hold').createSync(recursive: true);
      File(
        'build/frame-hold/hold_dialog_360.png',
      ).writeAsBytesSync(png!.buffer.asUint8List());
    });
    await tester.tap(find.text(l10n.commonOk));
    await tester.pumpAndSettle();
    expect(ps.frameCount(project.id, scene), before, reason: 'overwritten');
    expect(ps.frameHold(project.id, scene, 0), 3);
    expect(ps.isHeldCell(project.id, scene, 1), isTrue);
    expect(ps.isHeldCell(project.id, scene, 2), isTrue);

    // A held cell is marked in the strip; choosing it chooses its drawing.
    expect(
      find.bySemanticsLabel(l10n.frameStripHeldCellLabel(1)),
      findsNWidgets(2),
    );
    await tester.tap(find.byKey(const ValueKey('frameStripCell2')));
    await tester.pumpAndSettle();
    final strip = tester.widget<FrameStripWidget>(
      find.byType(FrameStripWidget),
    );
    expect(strip.currentFrame, 0);

    // The dialog remembers the choice; shifting makes the work longer.
    await openHold(0);
    final overwrite = tester.widget<RadioListTile<FrameHoldChange>>(
      find.byKey(const Key('frameStripHoldOverwrite')),
    );
    expect(overwrite.value, FrameHoldChange.overwrite);
    await tester.tap(find.byKey(const Key('frameStripHoldShift')));
    await tester.tap(find.byIcon(Icons.add).last);
    await tester.tap(find.text(l10n.commonOk));
    await tester.pumpAndSettle();
    expect(ps.frameCount(project.id, scene), before + 1);
    expect(ps.frameHold(project.id, scene, 0), 4);
    expect(tester.takeException(), isNull);
  });
}
