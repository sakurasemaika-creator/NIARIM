import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/quick_tool_entry.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/color_picker_panel.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/palette_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/quick_tool_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/first_use_tooltips.dart';

/// キャンバスの画面全体のショートカットは、入力欄で打っている間は効かず
/// （色のコード欄でCtrl+Zを押してもキャンバスの線を取り消さない）、
/// Enterで入力を終えたら画面へ戻って効く。画面全体を素の
/// CallbackShortcutsで包むと入力欄より先にキーを取ってしまう。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_canvas_keys_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
      // 色のパネルがドックに開いたままの作業画面で確かめる。
      'force_pc_mode': 1,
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

  Future<void> pressCtrlZ(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settleIo(tester, 2);
  }

  testWidgets('a deleted quick-tool brush leaves the current tool intact', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settleIo(tester, 4);
    final home = tester.element(find.byType(HomeScreen));
    final brushes = home.read<BrushService>();
    final quickTools = home.read<QuickToolService>();
    final service = home.read<ProjectService>();
    final l10n = AppLocalizations.of(home)!;
    final selectedBrush = brushes.currentBrush!;
    final availableBrush = brushes.brushes.firstWhere(
      (brush) => brush.id != selectedBrush.id,
    );
    final deletedBrush = selectedBrush.copyWith(id: 'audit_deleted_brush');
    brushes.addBrush(deletedBrush);
    quickTools.replaceAll([
      const QuickToolEntry(id: 'eraser', label: 'Eraser', toolKey: 'eraser'),
      QuickToolEntry(
        id: 'deleted',
        label: 'Deleted brush',
        toolKey: 'pen',
        brushId: deletedBrush.id,
        sizeOverride: 5,
      ),
      QuickToolEntry(
        id: 'available',
        label: 'Available brush',
        toolKey: 'pen',
        brushId: availableBrush.id,
        sizeOverride: 12,
      ),
    ]);
    final project = (await tester.runAsync(
      () => service.createProject(
        name: 'Quick tools',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      ),
    ))!;
    appRouter.push('/canvas/${project.id}');
    await settleIo(tester, 10);
    final quickTool = find.byTooltip(l10n.toolbarQuickToolTooltip);
    // The PC toolbar scrolls; the taller brush row below it can leave the
    // quick-tool button outside the toolbar's visible part.
    await tester.ensureVisible(quickTool);
    await tester.pump();
    CanvasArea area() => tester.widget<CanvasArea>(find.byType(CanvasArea));

    await tester.tap(quickTool);
    await tester.pump();
    expect(area().currentTool, DrawingTool.eraser);
    final size = area().toolBrushSize;
    brushes.deleteBrush(deletedBrush.id);
    final brushBefore = brushes.currentBrush!.id;
    await tester.tap(quickTool);
    await tester.pumpAndSettle();
    expect(area().currentTool, DrawingTool.eraser);
    expect(area().toolBrushSize, size);
    expect(brushes.currentBrush!.id, brushBefore);
    expect(find.text(l10n.quickToolBrushUnavailable), findsOneWidget);

    await tester.tap(quickTool);
    await tester.pump();
    expect(area().currentTool, DrawingTool.pen);
    expect(brushes.currentBrush!.id, availableBrush.id);
    expect(area().toolBrushSize ?? brushes.currentBrush!.size, 12);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Ctrl+Z during a stroke preserves both strokes and their history',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final providers = (await tester.runAsync(buildAppProviders))!;
      await tester.pumpWidget(
        MultiProvider(providers: providers, child: const NiarimApp()),
      );
      await settleIo(tester, 4);
      final home = tester.element(find.byType(HomeScreen));
      final projects = home.read<ProjectService>();
      final history = home.read<app_undo.UndoManager>();
      final project = (await tester.runAsync(
        () => projects.createProject(
          name: 'Undo while drawing',
          fps: 1,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 640,
          exportHeight: 360,
        ),
      ))!;
      appRouter.push('/canvas/${project.id}');
      await settleIo(tester, 6);

      final viewport = tester.getRect(find.byType(CanvasArea));
      final drawing = canvasDrawingRectFor(
        viewport.size,
        project,
        lift: canvasPaperLift(tester),
      ).shift(viewport.topLeft);
      Offset position(double x, double y) =>
          drawing.topLeft + Offset(x * drawing.width, y * drawing.height);
      final scene = projects.scenesOf(project.id).single.id;
      final layer = projects.layersOf(project.id, scene, 0).first.id;
      final tiles = projects.tileManagerOf(project.id);
      final key = projects.tileKeyFor(project.id, scene, 0, layer);

      bool hasInk(double y) {
        final py = (tiles.canvasHeight * y).round();
        for (var dy = -5; dy <= 5; dy++) {
          for (
            var x = tiles.canvasWidth ~/ 3;
            x < tiles.canvasWidth * .52;
            x++
          ) {
            if (tiles.getPixelColorAt(key, x, py + dy) != null) return true;
          }
        }
        return false;
      }

      Future<TestGesture> startStroke(double y) async {
        final stroke = await tester.startGesture(
          position(.32, y),
          kind: PointerDeviceKind.mouse,
        );
        await stroke.moveTo(position(.5, y));
        await tester.pump();
        return stroke;
      }

      final first = await startStroke(.35);
      await first.up();
      await settleIo(tester, 2);
      final baseline = history.undoCount;
      expect(baseline, greaterThan(0));
      expect(hasInk(.35), isTrue);
      final second = await startStroke(.65);
      expect(tiles.isRecordingUndo, isTrue);
      await pressCtrlZ(tester);
      expect(history.undoCount, baseline);
      expect(hasInk(.35), isTrue);
      await second.moveTo(position(.68, .65));
      await second.up();
      await settleIo(tester, 2);
      expect(history.undoCount, baseline + 1);
      expect(hasInk(.65), isTrue);
      await pressCtrlZ(tester);
      expect(hasInk(.35), isTrue);
      expect(hasInk(.65), isFalse);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settleIo(tester, 2);
      expect(hasInk(.35), isTrue);
      expect(hasInk(.65), isTrue);
    },
  );

  testWidgets('Ctrl+Z while typing in the colour code is not canvas undo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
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
        name: 'キー',
        fps: 2,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      );
      id = project.id;
    });
    appRouter.push('/canvas/$id');
    await settleIo(tester, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);
    expect(find.byType(ColorPickerPanel), findsOneWidget);

    // 1本の線を描く（取り消せるものを作る）。
    final area = tester.getRect(find.byType(CanvasArea));
    final stroke = await tester.startGesture(
      area.center - const Offset(40, 0),
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    for (var dx = -30.0; dx <= 40; dx += 10) {
      await stroke.moveTo(area.center + Offset(dx, 0));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await stroke.up();
    await settleIo(tester, 4);
    expect(undo.canUndo, isTrue, reason: 'a stroke was drawn');

    // ドックの色のパネルの色のコード欄で打つ。色コード欄はPCドックの
    // スライダータブ側だけにある（2026-12-16）ので、先に切り替える。
    await tester.tap(find.byKey(const ValueKey('color-picker-tab-toggle')));
    await settleIo(tester, 2);
    final field = find
        .descendant(
          of: find.byType(ColorPickerPanel),
          matching: find.byType(TextField),
        )
        .first;
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, 'ff0000');
    await tester.pump();

    await pressCtrlZ(tester);
    expect(
      undo.canUndo,
      isTrue,
      reason: 'Ctrl+Z while typing must not undo the stroke on the canvas',
    );

    // Enterで入力を終えたら、フォーカスは画面へ戻り、Ctrl+Zはキャンバスの
    // 取り消しになる。
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settleIo(tester, 2);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'Canvas');
    final savedHex = tester.widget<TextField>(field).controller!.text;

    await tester.tap(field);
    await tester.enterText(field, 'G1Q');
    expect(tester.widget<TextField>(field).controller!.text, '1');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settleIo(tester, 2);
    expect(tester.widget<TextField>(field).controller!.text, savedHex);
    await pressCtrlZ(tester);
    expect(undo.canUndo, isFalse, reason: 'after Enter, Ctrl+Z is canvas undo');
    final context = tester.element(find.byType(ColorPickerPanel));
    final l10n = AppLocalizations.of(context)!;
    final palettes = context.read<PaletteService>();
    final oldCount = palettes.palettes.length;
    final newPalette = find.byTooltip(l10n.colorPickerNewPaletteTooltip);
    await tester.ensureVisible(newPalette);
    await tester.tap(newPalette);
    await tester.pumpAndSettle();
    final paletteName = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(paletteName, '   ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(palettes.palettes.length, oldCount);
    expect(paletteName, findsOneWidget);
    await tester.enterText(paletteName, '  Audit palette  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(paletteName, findsNothing);
    expect(palettes.palettes.length, oldCount + 1);
    expect(palettes.activePalette?.name, 'Audit palette');
    expect(tester.takeException(), isNull);
  });
}
