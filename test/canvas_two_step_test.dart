// キャンバスで、ある操作の後に別の操作を続けたときだけ起きていた不具合。
//
// 所有者の依頼（2026-12-01）：「2つの操作を続けたときだけ起きる不具合…を
// すべて見つけて修正してください」。キャンバスのコードを「操作A→操作B」の
// 形で読んで見つけた：
// - 色調整を開いたまま取り消すと、見本も「適用」も取り消す前の絵のままで、
//   適用すると取り消した線が戻った。
// - 自由変形の間に取り消すと、隠れたレイヤーを取り消し、適用で前の絵を
//   書き戻した。
// - 投げ縄塗りの後にツールバーのペンへ移ると、ペンのサブツールが投げ縄塗りの
//   ままで、太さが別の欄に覚えられた。
// - テキストツールで重なった2つの文字を押すと、下の文字が開いた。タイムラインの
//   文字の素材をつかめて、左上へ跳んだ。
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/text_render.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/models/layer.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/first_use_tooltips.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_two_step_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
      'pen_pressure_enabled': false,
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> settleIo(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// A 320×180 work opened on the canvas. [texts] are placed at the canvas
  /// centre with the text tool's layers, the last one on top.
  Future<
    ({
      app_undo.UndoManager undo,
      Rect area,
      ProjectService service,
      String id,
      String sceneId,
      String drawingKey,
      List<String> textIds,
    })
  >
  open(
    WidgetTester tester, {
    List<String> texts = const [],
    bool lastIsTimelineText = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settleIo(tester, 4);
    final home = tester.element(find.byType(HomeScreen));
    final service = home.read<ProjectService>();
    final undo = home.read<app_undo.UndoManager>();
    late String id;
    await tester.runAsync(() async {
      final project = await service.createProject(
        name: '二段',
        fps: 2,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      );
      id = project.id;
    });
    final scene = service.scenesOf(id).first;
    final drawing = service.layersOf(id, scene.id, 0).first;
    final tiles = service.tileManagerOf(id);
    final textIds = <String>[];
    for (var i = 0; i < texts.length; i++) {
      final text = service.addTextLayer(
        projectId: id,
        sceneId: scene.id,
        frameIndex: 0,
        text: texts[i],
        position: const Offset(120, 70),
        nameFor: (n) => 'Text $n',
      );
      final object = text.textObject!.copyWith(fontSize: 40);
      final bytes = await tester.runAsync(
        () => rasterizeTextObject(object, 320, 180),
      );
      tiles.replaceLayerPixels(
        service.tileKeyFor(id, scene.id, 0, text.id),
        bytes!,
      );
      final timeline = lastIsTimelineText && i == texts.length - 1;
      service.updateLayer(
        projectId: id,
        sceneId: scene.id,
        frameIndex: 0,
        layer: text.copyWith(
          textObject: object,
          type: timeline ? LayerType.timelineText : null,
        ),
      );
      textIds.add(text.id);
    }
    undo.clear();
    appRouter.push('/canvas/$id');
    await settleIo(tester, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);
    return (
      undo: undo,
      area: canvasPaperBox(tester),
      service: service,
      id: id,
      sceneId: scene.id,
      drawingKey: service.tileKeyFor(id, scene.id, 0, drawing.id),
      textIds: textIds,
    );
  }

  Offset onCanvas(Rect area, double x, double y) {
    final scale = area.width / 320 < area.height / 180
        ? area.width / 320
        : area.height / 180;
    final origin = area.center - Offset(160 * scale, 90 * scale);
    return origin + Offset(x * scale, y * scale);
  }

  Future<void> drag(WidgetTester tester, Offset from, Offset to) async {
    final gesture = await tester.startGesture(
      from,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    for (var i = 1; i <= 8; i++) {
      await gesture.moveTo(Offset.lerp(from, to, i / 8)!);
      await tester.pump();
    }
    await gesture.up();
    await settleIo(tester, 4);
  }

  Future<void> tapCanvas(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await settleIo(tester, 3);
    await tester.pumpAndSettle();
  }

  Future<void> chooseTool(WidgetTester tester, IconData icon) async {
    final button = find.byIcon(icon).first;
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    // The tool buttons wait for a possible double tap before they act.
    await tester.pump(const Duration(milliseconds: 400));
    await settleIo(tester, 2);
  }

  Future<void> openEditMenuItem(WidgetTester tester, IconData icon) async {
    await tester.tap(find.byTooltip('設定/編集').first);
    await settleIo(tester, 2);
    final item = find.widgetWithIcon(ListTile, icon);
    await tester.ensureVisible(item);
    await tester.pump();
    await tester.tap(item);
    await settleIo(tester, 4);
  }

  Future<void> pressUndo(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settleIo(tester, 4);
  }

  bool hasInk(ProjectService service, String id, String key) {
    final layer = service.tileManagerOf(id).exportAll()[key];
    if (layer == null) return false;
    for (final tile in layer.values) {
      final bytes = tile as List<int>;
      for (var i = 3; i < bytes.length; i += 4) {
        if (bytes[i] != 0) return true;
      }
    }
    return false;
  }

  CanvasArea area(WidgetTester tester) =>
      tester.widget<CanvasArea>(find.byType(CanvasArea));

  testWidgets('undo while colour adjust is open: apply keeps the undo', (
    tester,
  ) async {
    final c = await open(tester);
    await chooseTool(tester, Icons.brush);
    await drag(tester, onCanvas(c.area, 40, 40), onCanvas(c.area, 280, 50));
    expect(hasInk(c.service, c.id, c.drawingKey), isTrue);

    await openEditMenuItem(tester, Icons.color_lens_outlined);
    expect(find.text('適用'), findsWidgets);
    await pressUndo(tester);
    expect(hasInk(c.service, c.id, c.drawingKey), isFalse);
    await tester.tap(find.widgetWithText(FilledButton, '適用').first);
    await settleIo(tester, 6);
    expect(
      hasInk(c.service, c.id, c.drawingKey),
      isFalse,
      reason: 'applying must not bring back the undone line',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('undo during a free transform cancels the transform only', (
    tester,
  ) async {
    final c = await open(tester);
    await chooseTool(tester, Icons.brush);
    await drag(tester, onCanvas(c.area, 40, 40), onCanvas(c.area, 280, 50));
    final undos = c.undo.undoCount;
    await openEditMenuItem(tester, Icons.crop_free);
    expect(area(tester).currentTool, DrawingTool.meshTransform);
    await pressUndo(tester);
    expect(area(tester).currentTool, isNot(DrawingTool.meshTransform));
    expect(c.undo.undoCount, undos, reason: 'the line was not undone');
    expect(hasInk(c.service, c.id, c.drawingKey), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the pen after lasso fill draws with the brush', (tester) async {
    await open(tester);
    final bucket = find.byIcon(Icons.format_color_fill).first;
    await tester.ensureVisible(bucket);
    await tester.pump();
    await tester.longPress(bucket);
    await settleIo(tester, 3);
    await tester.tap(find.byIcon(Icons.gesture).last);
    await settleIo(tester, 3);
    // The lasso fill's options sheet: close it.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settleIo(tester, 3);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(area(tester).currentTool, DrawingTool.lasso);
    expect(area(tester).currentSubTool, PenSubTool.lassoFill);
    final pen = find.byTooltip('ペン（長押しでサブツール）').first;
    await tester.ensureVisible(pen);
    await tester.pump();
    await tester.tap(pen);
    await tester.pump(const Duration(milliseconds: 400));
    await settleIo(tester, 2);
    expect(area(tester).currentTool, DrawingTool.pen);
    expect(area(tester).currentSubTool, PenSubTool.brush);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the text tool opens the upper of two overlapping texts', (
    tester,
  ) async {
    final c = await open(tester, texts: ['LOWER', 'UPPER']);
    // The text added last is on top (index 0).
    expect(c.service.layersOf(c.id, c.sceneId, 0).first.id, c.textIds.last);
    await chooseTool(tester, Icons.text_fields);
    await tapCanvas(tester, onCanvas(c.area, 150, 90));
    expect(find.byType(EditableText), findsWidgets);
    final editing = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((e) => e.controller.text)
        .toList();
    expect(editing, contains('UPPER'));
    expect(editing, isNot(contains('LOWER')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the text tool leaves timeline text materials alone', (
    tester,
  ) async {
    final c = await open(tester, texts: ['TITLE'], lastIsTimelineText: true);
    final key = c.service.tileKeyFor(c.id, c.sceneId, 0, c.textIds.single);
    final before = c.service.tileManagerOf(c.id).exportAll()[key]!.keys.toSet();
    await chooseTool(tester, Icons.text_fields);
    await drag(tester, onCanvas(c.area, 150, 90), onCanvas(c.area, 170, 110));
    expect(
      c.service.tileManagerOf(c.id).exportAll()[key]!.keys.toSet(),
      before,
      reason: 'the material is not moved by the canvas text tool',
    );
    await tapCanvas(tester, onCanvas(c.area, 150, 90));
    expect(find.textContaining('タイムラインの素材'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the selection button keeps the selection tool chosen last', (
    tester,
  ) async {
    await open(tester);
    final select = find.byTooltip('選択（長押しで種別変更）').first;
    await tester.ensureVisible(select);
    await tester.pump();
    await tester.longPress(select);
    await settleIo(tester, 3);
    await tester.tap(find.text('矩形選択').last);
    await settleIo(tester, 3);
    expect(area(tester).currentTool, DrawingTool.selectRect);
    // The selection's window has the screen: close it to go back to the
    // toolbar.
    final close = find.byKey(const ValueKey('focus-mode-menu-close'));
    if (close.evaluate().isNotEmpty) {
      await tester.tap(close.first);
      await settleIo(tester, 3);
    }
    final pen = find.byTooltip('ペン（長押しでサブツール）').first;
    await tester.ensureVisible(pen);
    await tester.pump();
    await tester.tap(pen);
    await tester.pump(const Duration(milliseconds: 400));
    await settleIo(tester, 2);
    expect(area(tester).currentTool, DrawingTool.pen);
    await tester.ensureVisible(select);
    await tester.pump();
    await tester.tap(select);
    await tester.pump(const Duration(milliseconds: 400));
    await settleIo(tester, 2);
    expect(
      area(tester).currentTool,
      DrawingTool.selectRect,
      reason: 'a tap used to always pick the lasso',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('system back on a canvas or timeline reached with go() does '
      'not close the app', (tester) async {
    final c = await open(tester);
    // As after creating a work, or coming back from the timeline: the canvas
    // is the only page.
    appRouter.go('/timeline/${c.id}');
    await settleIo(tester, 10);
    expect(find.byType(TimelineScreen), findsOneWidget);
    final leftTimeline = await tester.binding.handlePopRoute();
    await settleIo(tester, 10);
    expect(leftTimeline, isTrue, reason: 'the app must not be closed');
    expect(find.byType(CanvasScreen), findsOneWidget);
    expect(find.byType(TimelineScreen), findsNothing);

    // Nothing changed: back goes to the work list without asking.
    final leftCanvas = await tester.binding.handlePopRoute();
    await settleIo(tester, 10);
    expect(leftCanvas, isTrue, reason: 'the app must not be closed');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(CanvasScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onion skin stays on after a trip to the timeline', (
    tester,
  ) async {
    final c = await open(tester);
    CanvasArea area() => tester.widget<CanvasArea>(find.byType(CanvasArea));
    expect(area().onionSkinSettings.enabled, isFalse);
    area().onToggleOnionSkin!();
    await tester.pump();
    expect(area().onionSkinSettings.enabled, isTrue);

    // Canvas → timeline → canvas, as the timeline button and its back do.
    appRouter.go('/timeline/${c.id}');
    await settleIo(tester, 10);
    expect(find.byType(TimelineScreen), findsOneWidget);
    appRouter.go('/canvas/${c.id}');
    await settleIo(tester, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);
    expect(
      area().onionSkinSettings.enabled,
      isTrue,
      reason: 'the onion skin used to be off again on the rebuilt canvas',
    );
    expect(tester.takeException(), isNull);
  });
}
