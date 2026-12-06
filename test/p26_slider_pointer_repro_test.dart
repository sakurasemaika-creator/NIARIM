import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/selection_transform_sliders.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';
import 'helpers/pump_real_async.dart';

Future<ProjectService> _pumpCanvas(
  WidgetTester tester,
  ValueNotifier<String?> open,
) async {
  final providers = (await tester.runAsync(buildAppProviders))!;
  late ProjectService projects;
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
  return projects;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  testWidgets(
    'P2-6: real pointer drag/tap on the transform sliders moves pixels',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      });
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final open = ValueNotifier<String?>(null);
      addTearDown(open.dispose);
      final projects = await _pumpCanvas(tester, open);
      const width = 96;
      const height = 96;
      final project = (await tester.runAsync(
        () => projects.createProject(
          name: 'p26 slider repro',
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

      await tester.ensureVisible(find.byIcon(Icons.highlight_alt).first);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.highlight_alt).hitTestable().first);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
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

      final panel = find.byType(SelectionTransformSliders);
      expect(panel, findsOneWidget);
      final slider = find
          .descendant(of: panel, matching: find.byType(Slider))
          .first;
      // 選択ツールの窓は下の端のボタンから見せるので、スライダーまで送る。
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();

      await tester.drag(slider, const Offset(60, 0));
      await tester.pumpAndSettle();
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
      final movedXs = [
        for (var x = 0; x < width; x++)
          if (alpha(x, 30) == 255) x,
      ];
      // ignore: avoid_print
      print(
        'P26 after drag: sliderValue='
        '${tester.widget<Slider>(slider).value} markedXsAtY30=$movedXs',
      );
      expect(alpha(27, 30), 0, reason: 'real drag: pixels moved right');
      expect(movedXs.isNotEmpty, isTrue);
      expect(movedXs.first, greaterThan(27));

      await tester.tap(find.byIcon(Icons.add_circle_outline).first);
      await tester.pumpAndSettle();
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
      final afterPlusXs = [
        for (var x = 0; x < width; x++)
          if (alpha(x, 30) == 255) x,
      ];
      // ignore: avoid_print
      print('P26 after + tap: markedXsAtY30=$afterPlusXs');
      expect(afterPlusXs.isNotEmpty, isTrue);
      expect(
        afterPlusXs.first,
        movedXs.first + 1,
        reason: '+ tap: moved one more px',
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('P2-6: real pointer drag on the transform sliders moves pixels '
      '(512x512 multi-tile canvas)', (tester) async {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final open = ValueNotifier<String?>(null);
    addTearDown(open.dispose);
    final projects = await _pumpCanvas(tester, open);
    const width = 512;
    const height = 512;
    final project = (await tester.runAsync(
      () => projects.createProject(
        name: 'p26 slider repro large',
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
    for (var y = 200; y <= 220; y++) {
      mark(300, y);
    }
    for (var x = 300; x <= 320; x++) {
      mark(x, 220);
    }
    tiles.replaceLayerPixels(key, pixels);
    open.value = project.id;
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    int alpha(int x, int y) =>
        tiles.getTile(
          key,
          x ~/ TileManager.tileSize,
          y ~/ TileManager.tileSize,
        )?[(((y % TileManager.tileSize) * TileManager.tileSize +
                    (x % TileManager.tileSize)) *
                4) +
            3] ??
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

    await tester.ensureVisible(find.byIcon(Icons.highlight_alt).first);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.highlight_alt).hitTestable().first);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    final lasso = await tester.startGesture(
      at(200, 150),
      kind: PointerDeviceKind.mouse,
    );
    for (final point in [
      at(400, 150),
      at(400, 300),
      at(200, 300),
      at(200, 150),
    ]) {
      await lasso.moveTo(point);
      await tester.pump();
    }
    await lasso.up();
    await tester.pumpAndSettle();

    final panel = find.byType(SelectionTransformSliders);
    expect(panel, findsOneWidget);
    final slider = find
        .descendant(of: panel, matching: find.byType(Slider))
        .first;
    // 選択ツールの窓は下の端のボタンから見せるので、スライダーまで送る。
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();

    await tester.drag(slider, const Offset(60, 0));
    await tester.pumpAndSettle();
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    final movedXs = [
      for (var x = 0; x < width; x++)
        if (alpha(x, 210) == 255) x,
    ];
    // ignore: avoid_print
    print(
      'P26 large after drag: sliderValue='
      '${tester.widget<Slider>(slider).value} markedXsAtY210=$movedXs',
    );
    expect(alpha(300, 210), 0, reason: 'large drag: pixels moved right');
    expect(movedXs.isNotEmpty, isTrue);
    expect(movedXs.first, greaterThan(300));

    await tester.tap(find.byIcon(Icons.add_circle_outline).first);
    await tester.pumpAndSettle();
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    final afterPlusXs = [
      for (var x = 0; x < width; x++)
        if (alpha(x, 210) == 255) x,
    ];
    // ignore: avoid_print
    print('P26 large after + tap: markedXsAtY210=$afterPlusXs');
    expect(afterPlusXs.isNotEmpty, isTrue);
    expect(
      afterPlusXs.first,
      movedXs.first + 1,
      reason: 'large + tap: moved one more px',
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'P2-6: a straight-line lasso drag selects nothing (no dead panel)',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      });
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final open = ValueNotifier<String?>(null);
      addTearDown(open.dispose);
      final projects = await _pumpCanvas(tester, open);
      const width = 96;
      const height = 96;
      final project = (await tester.runAsync(
        () => projects.createProject(
          name: 'p26 empty lasso',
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
      for (var y = 30; y <= 38; y++) {
        pixels.setAll((y * width + 27) * 4, [255, 0, 0, 255]);
      }
      tiles.replaceLayerPixels(key, pixels);
      open.value = project.id;
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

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

      await tester.ensureVisible(find.byIcon(Icons.highlight_alt).first);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.highlight_alt).hitTestable().first);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      // A straight diagonal drag: the lasso polygon has no area, so the
      // mask is empty. No transform panel must appear.
      final line = await tester.startGesture(
        at(20, 24),
        kind: PointerDeviceKind.mouse,
      );
      for (final point in [at(30, 34), at(40, 44)]) {
        await line.moveTo(point);
        await tester.pump();
      }
      await line.up();
      await tester.pumpAndSettle();
      expect(find.byType(SelectionTransformSliders), findsNothing);

      // A proper closed loop in the same session still selects.
      final loop = await tester.startGesture(
        at(20, 24),
        kind: PointerDeviceKind.mouse,
      );
      for (final point in [at(40, 24), at(40, 44), at(20, 44), at(20, 24)]) {
        await loop.moveTo(point);
        await tester.pump();
      }
      await loop.up();
      await tester.pumpAndSettle();
      expect(find.byType(SelectionTransformSliders), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );
}
