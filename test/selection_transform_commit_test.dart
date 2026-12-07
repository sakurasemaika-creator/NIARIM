import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/selection_transform_sliders.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/editable_slider_value.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';
import 'helpers/pump_real_async.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  testWidgets(
    'selection transforms move the selection with its pixels, track undo and '
    'can be reverted; 適用 of a free transform keeps the selection',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      });
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final providers = (await tester.runAsync(buildAppProviders))!;
      final open = ValueNotifier<String?>(null);
      addTearDown(open.dispose);
      late ProjectService projects;
      late UndoManager history;
      await tester.pumpWidget(
        MultiProvider(
          providers: providers,
          child: MaterialApp(
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                projects = context.read<ProjectService>();
                history = context.read<UndoManager>();
                return ValueListenableBuilder(
                  valueListenable: open,
                  builder: (_, id, _) => id == null
                      ? const SizedBox.expand()
                      : CanvasScreen(projectId: id),
                );
              },
            ),
          ),
        ),
      );
      const width = 96;
      const height = 96;
      final project = (await tester.runAsync(
        () => projects.createProject(
          name: 'selection transform',
          exportWidth: width,
          exportHeight: height,
          fps: 1,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
        ),
      ))!;
      final scene = projects.scenesOf(project.id).first;
      final layer = scene.frames.first.layers.first;
      final key = projects.tileKeyFor(project.id, scene.id, 0, layer.id);
      final tiles = projects.tileManagerOf(project.id);
      final pixels = Uint8List(width * height * 4);
      void mark(int x, int y) =>
          pixels.setAll((y * width + x) * 4, [255, 0, 0, 255]);
      for (var y = 30; y <= 38; y++) {
        mark(27, y);
      }
      for (var x = 27; x <= 33; x++) {
        mark(x, 38);
      }
      mark(80, 70);
      tiles.replaceLayerPixels(key, pixels);
      open.value = project.id;
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      int alpha(int x, int y) =>
          tiles.getTile(key, 0, 0)?[((y * TileManager.tileSize + x) * 4) + 3] ??
          0;
      Offset at(double x, double y) {
        final area = tester.getRect(find.byType(CanvasArea));
        final drawing = canvasDrawingRectFor(
          area.size,
          project,
          lift: canvasPaperLift(tester),
        );
        return area.topLeft +
            drawing.topLeft +
            Offset(x / width * drawing.width, y / height * drawing.height);
      }

      Future<Uint8List> imagePixels(ui.Image source) async {
        final image = source.clone();
        return (await tester.runAsync(() async {
          try {
            final data = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            return Uint8List.fromList(data.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        }))!;
      }

      Future<Uint8List> thumbnailPixels() async {
        // The frame list is hidden (kept, and kept up to date) while the
        // selection's focus window is open.
        final thumbnail = find.descendant(
          of: find.byKey(
            const ValueKey('frameStripCell0'),
            skipOffstage: false,
          ),
          matching: find.byType(RawImage, skipOffstage: false),
          skipOffstage: false,
        );
        return imagePixels(tester.widget<RawImage>(thumbnail).image!);
      }

      Future<Uint8List> selectionPixels() async {
        final paints = tester.widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(CanvasArea),
            matching: find.byType(CustomPaint),
          ),
        );
        final dynamic painter = paints
            .map((paint) => paint.painter)
            .firstWhere(
              (painter) => painter.runtimeType.toString() == '_CanvasPainter',
            );
        return imagePixels(painter.selectionOverlayImage as ui.Image);
      }

      ui.Image? selectionOverlay() {
        final paints = tester.widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(CanvasArea),
            matching: find.byType(CustomPaint),
          ),
        );
        final dynamic painter = paints
            .map((paint) => paint.painter)
            .firstWhere(
              (painter) => painter.runtimeType.toString() == '_CanvasPainter',
            );
        return painter.selectionOverlayImage as ui.Image?;
      }

      Future<void> historyKey(LogicalKeyboardKey key) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await pumpRealAsync(tester, const Duration(milliseconds: 180));
      }

      await pumpRealAsync(tester, const Duration(milliseconds: 240));
      final initialThumbnail = await thumbnailPixels();
      final l10n = lookupAppLocalizations(const Locale('ja'));
      await tester.ensureVisible(find.byIcon(Icons.highlight_alt).first);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.highlight_alt).hitTestable().first);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      Future<void> selectLasso() async {
        final lasso = await tester.startGesture(
          at(20, 24),
          kind: PointerDeviceKind.mouse,
        );
        for (final point in [at(40, 24), at(40, 44), at(20, 44), at(20, 24)]) {
          await lasso.moveTo(point);
          await tester.pump();
        }
        await lasso.up();
        await tester.pumpAndSettle();
      }

      var unrelatedUndone = false;
      history.push(
        ProjectEditUndoAction(
          'Earlier edit',
          () => unrelatedUndone = true,
          () => unrelatedUndone = false,
        ),
        projectId: project.id,
      );
      await selectLasso();
      final panel = find.byType(SelectionTransformSliders);
      expect(panel, findsOneWidget);
      final slider = find
          .descendant(of: panel, matching: find.byType(Slider))
          .first;

      // onChanged and onChangeEnd can arrive before the next build.
      Future<void> moveX(double dx) async {
        final control = tester.widget<Slider>(slider);
        control.onChanged!(dx);
        control.onChangeEnd!(dx);
        await tester.pumpAndSettle();
      }

      // The selection: 20..40 × 24..44 (its overlay is drawn where it is).
      Future<bool> selectedAt(int x, int y) async {
        // The overlay is made from the mask in the background.
        for (var i = 0; i < 20 && selectionOverlay() == null; i++) {
          await pumpRealAsync(tester, const Duration(milliseconds: 30));
        }
        return (await selectionPixels())[(y * width + x) * 4 + 3] != 0;
      }

      expect(await selectedAt(22, 30), isTrue);
      await moveX(8);
      expect(alpha(27, 30), 0);
      expect(alpha(35, 30), 255);
      expect(
        alpha(41, 38),
        255,
        reason: 'pixels moved past the old selection are not cut off',
      );
      await pumpRealAsync(tester, const Duration(milliseconds: 120));
      expect(await selectedAt(22, 30), isFalse, reason: 'the selection moved');
      expect(await selectedAt(45, 30), isTrue);
      await moveX(8);
      expect(alpha(35, 30), 0);
      expect(alpha(43, 30), 255, reason: 'the far destination too');
      expect(alpha(80, 70), 255);
      history.undo(projectId: project.id);
      await tester.pumpAndSettle();
      expect(alpha(35, 30), 255);
      await pumpRealAsync(tester, const Duration(milliseconds: 120));
      expect(await selectedAt(45, 30), isTrue);
      expect(
        await selectedAt(50, 30),
        isFalse,
        reason: 'undo puts the selection back too',
      );
      history.redo(projectId: project.id);
      await tester.pumpAndSettle();
      expect(alpha(35, 30), 0);
      await pumpRealAsync(tester, const Duration(milliseconds: 120));
      expect(await selectedAt(50, 30), isTrue);

      await moveX(-8);
      expect(alpha(35, 30), 255);
      await moveX(-8);
      expect(alpha(27, 30), 255);
      expect(alpha(33, 38), 255);

      // Moved wholly off the canvas, the pixels can still be brought back.
      await moveX(48);
      await moveX(48);
      expect(alpha(27, 30), 0);
      expect(alpha(75, 30), 0);
      await moveX(-48);
      await moveX(-48);
      expect(alpha(27, 30), 255);
      expect(alpha(33, 38), 255);

      final control = find
          .descendant(of: panel, matching: find.byType(EditableSliderValue))
          .first;
      // 選択ツールの窓は小さく始まり、下の端のボタンから見せるので、数値の
      // スライダーはスクロールして出す。
      await tester.ensureVisible(control);
      await tester.pumpAndSettle();
      await tester.tap(control);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '5');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(alpha(32, 30), 255);
      Future<void> moveHandle() async {
        final handle = await tester.startGesture(
          at(30, 34),
          kind: PointerDeviceKind.mouse,
        );
        await handle.moveTo(at(30, 40));
        await tester.pump();
        await handle.up();
        await tester.pumpAndSettle();
      }

      await moveHandle();
      expect(alpha(32, 42), 255);
      expect(alpha(38, 44), 255, reason: 'dragged past the old selection');
      history.undo(projectId: project.id);
      await tester.pumpAndSettle();
      expect(alpha(32, 30), 255);
      await moveHandle();
      expect(alpha(32, 42), 255);

      await pumpRealAsync(tester, const Duration(milliseconds: 240));
      expect(await thumbnailPixels(), isNot(orderedEquals(initialThumbnail)));

      // 数値のスライダーへ送った窓の中を、ボタンまで戻す。
      await tester.ensureVisible(find.text(l10n.canvasSelectionRevertButton));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(l10n.canvasSelectionRevertButton).hitTestable(),
      );
      await tester.pumpAndSettle();
      await pumpRealAsync(tester, const Duration(milliseconds: 240));
      expect(await thumbnailPixels(), orderedEquals(initialThumbnail));
      expect(alpha(32, 42), 0);
      expect(alpha(27, 30), 255);
      expect(alpha(33, 38), 255);
      expect(alpha(80, 70), 255);
      expect(history.undoCount, 1);
      history.undo(projectId: project.id);
      expect(unrelatedUndone, isTrue);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.byIcon(Icons.highlight_alt).first);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.highlight_alt).hitTestable().first);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await selectLasso();
      await pumpRealAsync(tester, const Duration(milliseconds: 160));
      final originalMask = await selectionPixels();
      final originalDrawing = Uint8List.fromList(tiles.getTile(key, 0, 0)!);
      await tester.tap(
        find.text(l10n.canvasSelectionFreeTransform).hitTestable(),
      );
      await tester.pumpAndSettle();
      Future<void> waitForRaster() async {
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 12)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
      }

      await waitForRaster();
      final dynamic areaState = tester.state(find.byType(CanvasArea));
      final points = (areaState.meshControlPoints as List<Offset>);
      expect(points.length, 4);
      expect(points.first.dx, closeTo(20, 1));
      expect(points.first.dy, closeTo(24, 1));
      final corner = points[1];
      final warp = await tester.startGesture(
        at(corner.dx, corner.dy),
        kind: PointerDeviceKind.mouse,
      );
      await warp.moveTo(at(corner.dx - 12, corner.dy + 7));
      await tester.pump();
      await warp.up();
      await tester.pumpAndSettle();
      expect(
        alpha(27, 30),
        255,
        reason: 'mesh preview leaves original pixels intact',
      );
      final apply = find.descendant(
        of: find.byKey(const ValueKey('mesh-transform-action-bar')),
        matching: find.text(l10n.meshTransformApplyButton),
      );
      await tester.tap(apply);
      await tester.pumpAndSettle();
      await waitForRaster();
      expect(alpha(80, 70), 255, reason: 'unselected artwork is kept');
      final warped = tiles.getTile(key, 0, 0)!;
      final expected = pixels[(30 * width + 27) * 4 + 3];
      expect(
        warped[(30 * TileManager.tileSize + 27) * 4 + 3],
        lessThan(expected),
      );
      for (var i = 0; i < width * height; i++) {
        if (originalMask[i * 4 + 3] != 0) continue;
        final p = (i ~/ width * TileManager.tileSize + i % width) * 4;
        expect(warped.sublist(p, p + 4), originalDrawing.sublist(p, p + 4));
      }
      final warpedDrawing = Uint8List.fromList(warped);
      // 適用 keeps the selection, warped as the picture was, and goes back
      // to the selection tool (owner's request, 2026-12-06; it ended the
      // selection from 2026-12-02).
      expect(selectionOverlay(), isNotNull, reason: '適用 keeps the selection');
      final warpedMask = await selectionPixels();
      expect(warpedMask, isNot(orderedEquals(originalMask)));
      expect(
        tester.widget<CanvasArea>(find.byType(CanvasArea)).currentTool,
        DrawingTool.selectLasso,
      );
      // Undo puts the picture and the selection back together.
      await historyKey(LogicalKeyboardKey.keyZ);
      expect(tiles.getTile(key, 0, 0), orderedEquals(originalDrawing));
      await pumpRealAsync(tester, const Duration(milliseconds: 160));
      expect(await selectionPixels(), orderedEquals(originalMask));
      await historyKey(LogicalKeyboardKey.keyY);
      expect(tiles.getTile(key, 0, 0), orderedEquals(warpedDrawing));
      await pumpRealAsync(tester, const Duration(milliseconds: 160));
      expect(await selectionPixels(), orderedEquals(warpedMask));

      // Closing the selection window ends the selection and the tool.
      await tester.tap(
        find.byKey(const ValueKey('focus-mode-menu-close')).hitTestable(),
      );
      await tester.pumpAndSettle();
      expect(selectionOverlay(), isNull);

      tester.widget<ToolbarWidget>(find.byType(ToolbarWidget)).onShapeTap();
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.canvasShapeRect).hitTestable());
      await tester.pumpAndSettle();

      // With the selection ended, a shape outside where it was is drawn.
      final undoBeforeOutside = history.undoCount;
      final outside = await tester.startGesture(
        at(46, 61),
        kind: PointerDeviceKind.mouse,
      );
      await outside.moveTo(at(65, 80));
      await outside.up();
      await pumpRealAsync(tester, const Duration(milliseconds: 160));
      expect(history.undoCount, undoBeforeOutside + 1);
      expect(tiles.getTile(key, 0, 0), isNot(orderedEquals(warpedDrawing)));

      final rect1 = await tester.startGesture(
        at(11, 29),
        kind: PointerDeviceKind.mouse,
      );
      await rect1.moveTo(at(34, 38));
      await rect1.up();
      await pumpRealAsync(tester, const Duration(milliseconds: 160));
      final firstRectangle = Uint8List.fromList(tiles.getTile(key, 0, 0)!);
      expect(firstRectangle, isNot(orderedEquals(warpedDrawing)));
      final undoBeforeSecond = history.undoCount;
      final rect2 = await tester.startGesture(
        at(26, 27),
        kind: PointerDeviceKind.mouse,
      );
      await rect2.moveTo(at(45, 37));
      await tester.pump();
      await historyKey(LogicalKeyboardKey.keyZ);
      expect(history.undoCount, undoBeforeSecond);
      expect(tiles.getTile(key, 0, 0), orderedEquals(firstRectangle));
      await rect2.moveTo(at(46, 34));
      await rect2.up();
      await pumpRealAsync(tester, const Duration(milliseconds: 160));
      final bothRectangles = Uint8List.fromList(tiles.getTile(key, 0, 0)!);
      expect(bothRectangles, isNot(orderedEquals(firstRectangle)));
      expect(history.undoCount, undoBeforeSecond + 1);
      await historyKey(LogicalKeyboardKey.keyZ);
      expect(tiles.getTile(key, 0, 0), orderedEquals(firstRectangle));
      await historyKey(LogicalKeyboardKey.keyY);
      expect(tiles.getTile(key, 0, 0), orderedEquals(bothRectangles));
      expect(history.canUndoFor(project.id), isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
