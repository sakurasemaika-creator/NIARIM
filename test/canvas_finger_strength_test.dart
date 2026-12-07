// 指先（歪み）・ガウスぼかし・モザイクは、使っている間、画面の下の太さ・
// 不透明度の行が「範囲」と「度合い」になり、どちらもスライダーで変えられる
// （所有者の依頼、2026-12-06「歪み、ガウスぼかし、モザイクなどはツール使用中に
// 画面下にスライダーを表示して範囲や度合いを調整できるようにしてほしいです。」）。
// 以前はこの行に不透明度が出ていたが、このツールでは何もしなかった。度合いは
// ツールごとに覚え、起動し直しても残る。
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/finger_tool_strokes.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/brush_size_slider.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/editable_slider_value.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the bottom row', () {
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('niarim_finger_strength_');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('shows the range and the strength of the finger, blur and '
        'mosaic tools and remembers the strength per tool', (tester) async {
      appRouter.go('/home');
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
        'first_launch': false,
        'language': 'ja',
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final providers = (await tester.runAsync(buildAppProviders))!;
      await tester.pumpWidget(
        MultiProvider(providers: providers, child: const NiarimApp()),
      );
      await settle(tester, 4);
      final home = tester.element(find.byType(HomeScreen));
      final projects = home.read<ProjectService>();
      final settings = home.read<SettingsService>();
      late String id;
      await tester.runAsync(() async {
        final project = await projects.createProject(
          name: 'finger strength',
          fps: 2,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 160,
          exportHeight: 90,
        );
        id = project.id;
      });
      appRouter.push('/canvas/$id');
      await settle(tester, 12);

      BrushSizeSlider slider() =>
          tester.widget<BrushSizeSlider>(find.byType(BrushSizeSlider));
      CanvasArea area() => tester.widget<CanvasArea>(find.byType(CanvasArea));
      final l10n = AppLocalizations.of(
        tester.element(find.byType(BrushSizeSlider)),
      )!;
      final inSlider = find.descendant(
        of: find.byType(BrushSizeSlider),
        matching: find.bySubtype<Text>(),
      );
      Iterable<String?> sliderWords() =>
          tester.widgetList<Text>(inSlider).map((t) => t.data);

      // The pen keeps its size and opacity.
      expect(slider().strength, isNull);
      expect(area().toolStrength, isNull);

      final finger = find.byTooltip(l10n.toolbarItemFinger);
      await tester.ensureVisible(finger.first);
      await tester.pumpAndSettle();
      await tester.tap(finger.hitTestable().first);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(area().currentTool, DrawingTool.finger);
      expect(slider().strength, FingerToolStrength.warpDefault);
      expect(area().toolStrength, FingerToolStrength.warpDefault);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('brushSizeSliderSecondValue')))
            .data,
        '${FingerToolStrength.warpDefault}',
      );
      expect(find.byIcon(Icons.speed), findsOneWidget);

      await tester.tap(find.text(l10n.canvasBrushSliderToggleLabel));
      await tester.pump(const Duration(milliseconds: 200));
      expect(sliderWords(), contains(l10n.canvasFingerRangeLabel));
      expect(sliderWords(), contains(l10n.canvasFingerStrengthLabel));
      expect(sliderWords(), isNot(contains(l10n.brushSettingsOpacityLabel)));
      expect(find.byKey(const Key('brushSizeSliderStrength')), findsOneWidget);

      Future<void> enter(int field, String text) async {
        await tester.tap(
          find
              .descendant(
                of: find.byType(BrushSizeSlider),
                matching: find.byType(EditableSliderValue),
              )
              .at(field),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), text);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }

      await enter(0, '30');
      await enter(1, '40');
      expect(slider().brushSize, 30);
      expect(area().toolBrushSize, 30);
      expect(slider().strength, 40);
      expect(area().toolStrength, 40);

      // The slider itself moves the strength too.
      final track = find.byKey(const Key('brushSizeSliderStrength'));
      await tester.drag(track, Offset(tester.getSize(track).width, 0));
      await tester.pumpAndSettle();
      expect(slider().strength, greaterThan(90));
      expect(area().toolStrength, slider().strength);
      await enter(1, '40');

      // The blur keeps a strength of its own.
      await tester.longPress(finger.hitTestable().first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.toolbarItemBlur));
      await tester.pumpAndSettle();
      expect(area().currentTool, DrawingTool.blur);
      expect(slider().strength, FingerToolStrength.blurDefault);
      await enter(1, '80');
      expect(area().toolStrength, 80);

      await tester.longPress(finger.hitTestable().first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.toolbarFingerSubtoolWarp));
      await tester.pumpAndSettle();
      expect(area().currentTool, DrawingTool.finger);
      expect(area().toolStrength, 40);

      await settle(tester, 2);
      expect(settings.toolStrength('finger'), 40);
      expect(settings.toolStrength('blur'), 80);
      final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
      expect(prefs.getInt('tool_strength_finger'), 40);
      expect(prefs.getInt('tool_strength_blur'), 80);

      // Back to the pen: the opacity is back.
      final pen = find.byTooltip(l10n.toolbarPenTooltip);
      await tester.ensureVisible(pen.first);
      await tester.pumpAndSettle();
      await tester.tap(pen.hitTestable().first);
      // The button waits for a double tap first.
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(slider().strength, isNull);
      expect(area().toolStrength, isNull);
      expect(sliderWords(), contains(l10n.brushSettingsOpacityLabel));
    });
  });

  group('drawing', () {
    useTemporaryProjectStorage();
    setUp(
      () => SharedPreferences.setMockInitialValues({
        'pen_pressure_enabled': false,
      }),
    );

    const w = 400;
    const h = 300;

    /// What the canvas starts as: thin vertical stripes for the blur (a
    /// stronger blur mixes them more), a gradient for the finger and the
    /// mosaic (pixels pushed further, bigger blocks, stray further from it).
    List<int> startingPixel(DrawingTool tool, int x) {
      if (tool != DrawingTool.blur) {
        final v = x * 255 ~/ (w - 1);
        return [v, 255 - v, 128, 255];
      }
      return (x ~/ 3).isEven ? [20, 30, 160, 255] : [250, 240, 90, 255];
    }

    /// Opens a canvas painted as [startingPixel] and returns how to draw on
    /// it with [tool] at the strength [strength] tells.
    Future<
      ({
        TileManager tiles,
        String key,
        Future<void> Function(List<Offset>) drag,
      })
    >
    open(
      WidgetTester tester,
      DrawingTool tool,
      ValueNotifier<int> strength,
    ) async {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final projects = ProjectService();
      final undo = app_undo.UndoManager();
      projects.setUndoManager(undo);
      final brushes = BrushService();
      await tester.runAsync(brushes.init);
      final p = (await tester.runAsync(
        () => projects.createProject(
          name: 'finger-strength',
          fps: 24,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: w,
          exportHeight: h,
        ),
      ))!;
      final scene = projects.scenesOf(p.id).first;
      final layer = projects.layersOf(p.id, scene.id, 0).first;
      final key = projects.tileKeyFor(p.id, scene.id, 0, layer.id);
      final tiles = projects.tileManagerOf(p.id);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final tile = tiles.getOrCreateTile(
            key,
            x ~/ TileManager.tileSize,
            y ~/ TileManager.tileSize,
          );
          final i =
              ((y % TileManager.tileSize) * TileManager.tileSize +
                  x % TileManager.tileSize) *
              4;
          tile.setAll(i, startingPixel(tool, x));
        }
      }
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
              body: ValueListenableBuilder(
                valueListenable: strength,
                builder: (context, s, _) => CanvasArea(
                  project: p,
                  currentLayerId: layer.id,
                  currentTool: tool,
                  toolBrushSize: 20,
                  toolStrength: s,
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
        return tester.getTopLeft(area) + r.topLeft + c * (r.width / w);
      }

      Future<void> drag(List<Offset> points) async {
        final g = await tester.startGesture(
          at(points.first),
          kind: PointerDeviceKind.mouse,
          buttons: kPrimaryMouseButton,
        );
        // The finger reads the layer first.
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump();
        }
        for (final p in points.skip(1)) {
          await g.moveTo(at(p));
          await tester.pump();
        }
        await g.up();
        await tester.pump();
      }

      return (tiles: tiles, key: key, drag: drag);
    }

    /// How much the band of rows [top] to [top]+[rows] differs from the
    /// stripes it started as.
    int changeIn(
      DrawingTool tool,
      TileManager tiles,
      String key,
      int top,
      int rows,
    ) {
      var change = 0;
      for (var y = top; y < top + rows; y++) {
        for (var x = 0; x < w; x++) {
          final tile = tiles.getTile(
            key,
            x ~/ TileManager.tileSize,
            y ~/ TileManager.tileSize,
          )!;
          final i =
              ((y % TileManager.tileSize) * TileManager.tileSize +
                  x % TileManager.tileSize) *
              4;
          final was = startingPixel(tool, x);
          for (var c = 0; c < 4; c++) {
            change += (tile[i + c] - was[c]).abs();
          }
        }
      }
      return change;
    }

    for (final tool in [
      DrawingTool.finger,
      DrawingTool.blur,
      DrawingTool.mosaic,
    ]) {
      testWidgets('${tool.name}: a stronger strength changes more', (
        tester,
      ) async {
        final strength = ValueNotifier(10);
        addTearDown(strength.dispose);
        final c = await open(tester, tool, strength);
        // A weak stroke along the upper half, a strong one along the lower.
        final upper = [for (var x = 40.0; x <= 360; x += 20) Offset(x, 75)];
        final lower = [for (var x = 40.0; x <= 360; x += 20) Offset(x, 225)];
        await c.drag(upper);
        strength.value = 95;
        await tester.pump();
        await c.drag(lower);
        final weak = changeIn(tool, c.tiles, c.key, 30, 90);
        final strong = changeIn(tool, c.tiles, c.key, 180, 90);
        expect(weak, greaterThan(0));
        expect(strong, greaterThan(weak * 1.3), reason: '$weak vs $strong');
      });
    }
  });
}
