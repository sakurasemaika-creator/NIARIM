// スマホのキャンバスのツールバー：持ち替えは押してすぐ効き（2回押しを待た
// ない）、2回押しでは今までどおり名前を出す。今の種類（ぼかし・モザイク・
// 図形の形・投げ縄塗り）がボタンとメニューから分かる。図形を描くときも
// 太さ・不透明度の行が出て、引いている間の図形は仕上がりと同じ色・太さで
// 見える。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/brush_size_slider.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/app_toast_messenger.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/color_channels.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final l10n = lookupAppLocalizations(const Locale('ja'));
  late Directory tempDir;
  final rootKey = GlobalKey();

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_tool_tap_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openCanvas(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      RepaintBoundary(
        key: rootKey,
        child: MultiProvider(providers: providers, child: const NiarimApp()),
      ),
    );
    await settle(tester, 4);
    final service = tester
        .element(find.byType(HomeScreen))
        .read<ProjectService>();
    late String id;
    await tester.runAsync(() async {
      id = (await service.createProject(
        name: 'T',
        fps: 4,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 400,
        exportHeight: 300,
      )).id;
    });
    appRouter.push('/canvas/$id');
    await settle(tester, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);
  }

  DrawingTool tool(WidgetTester tester) =>
      tester.widget<CanvasArea>(find.byType(CanvasArea)).currentTool;

  Future<void> tapTool(WidgetTester tester, Finder button) async {
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    // 1フレームだけ進める（2回押しを待つ0.3秒より前）。
    await tester.pump(const Duration(milliseconds: 16));
  }

  List<String?> toasts(WidgetTester tester) => [
    for (final e in find.byType(SnackBar).evaluate())
      switch (toastContentOf(e.widget as SnackBar)) {
        final Text text => text.data,
        _ => null,
      },
  ];

  Finder eraserButton() => find.byTooltip(l10n.toolbarItemEraser);

  testWidgets('a tool button takes effect at once, not after 0.3 s', (
    tester,
  ) async {
    await openCanvas(tester);
    expect(tool(tester), DrawingTool.pen);
    for (final (finder, expected) in [
      (eraserButton(), DrawingTool.eraser),
      (find.byIcon(Icons.colorize), DrawingTool.eyedropper),
      (find.byIcon(Icons.format_color_fill), DrawingTool.bucket),
      (find.byIcon(Icons.pan_tool_alt), DrawingTool.finger),
      (find.byIcon(Icons.text_fields), DrawingTool.text),
      (find.byIcon(Icons.brush), DrawingTool.pen),
    ]) {
      await tapTool(tester, finder.first);
      expect(tool(tester), expected, reason: '$expected');
      await tester.pump(const Duration(milliseconds: 400));
    }
    // 選択のボタンも同じ（前に使った選択ツール、初めは投げ縄に持ち替える）。
    await tapTool(tester, find.byTooltip(l10n.toolbarSelectTooltip).first);
    expect(tool(tester), DrawingTool.selectLasso);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('two quick taps still show the tool name', (tester) async {
    await openCanvas(tester);
    final button = eraserButton().first;
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tool(tester), DrawingTool.eraser);
    await tester.pump(const Duration(milliseconds: 300));
    expect(toasts(tester), [l10n.toolbarItemEraser]);
    // 間を空けた2回の押下は名前を出さない。
    await tester.pump(const Duration(seconds: 5));
    final pen = find.byIcon(Icons.brush).first;
    await tester.ensureVisible(pen);
    await tester.pump();
    await tester.tap(pen);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(pen);
    await tester.pump(const Duration(milliseconds: 300));
    expect(toasts(tester), isNot(contains(l10n.toolbarPenTooltip)));
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the finger button shows blur and mosaic when they are chosen', (
    tester,
  ) async {
    await openCanvas(tester);
    final finger = find.byIcon(Icons.pan_tool_alt).first;
    await tester.ensureVisible(finger);
    await tester.pump();
    for (final (icon, expected) in [
      (Icons.blur_on, DrawingTool.blur),
      (Icons.grid_4x4, DrawingTool.mosaic),
    ]) {
      final button = find.byTooltip(l10n.toolbarItemFinger).first;
      await tester.longPress(button);
      await settle(tester, 4);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byIcon(icon),
        ),
      );
      await settle(tester, 4);
      expect(tool(tester), expected);
      expect(
        find.descendant(
          of: find.byTooltip(l10n.toolbarItemFinger),
          matching: find.byIcon(icon),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the shape button shows the shape; its size row shows; the dragged '
    'shape has the pen colour and width',
    (tester) async {
      await openCanvas(tester);
      final context = tester.element(find.byType(CanvasScreen));
      final brushes = context.read<BrushService>();
      brushes.setCurrentColor(const Color(0xFFE02020));
      brushes.updateCurrentBrushSize(14, remember: false);
      await tester.pump();

      final shape = find.byTooltip(l10n.toolbarShapeTooltip).first;
      await tester.ensureVisible(shape);
      await tester.pump();
      await tester.tap(shape);
      await settle(tester, 5);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(l10n.canvasShapeRect),
        ),
      );
      await settle(tester, 5);
      expect(tool(tester), DrawingTool.shape);
      expect(
        find.descendant(
          of: find.byTooltip(l10n.toolbarShapeTooltip),
          matching: find.byIcon(Icons.crop_square),
        ),
        findsOneWidget,
      );
      // 図形はペンのブラシで描くので、太さ・不透明度の行が見える。
      final slider = find.byType(BrushSizeSlider);
      expect(slider, findsOneWidget);
      expect(
        tester
            .widget<Visibility>(
              find
                  .ancestor(of: slider, matching: find.byType(Visibility))
                  .first,
            )
            .visible,
        isTrue,
      );

      // 図形を引いている間の見え方。
      final area = tester.getRect(find.byType(CanvasArea));
      final widget = tester.widget<CanvasArea>(find.byType(CanvasArea));
      final paper = canvasDrawingRectFor(
        area.size,
        widget.project,
        lift: canvasPaperLift(tester),
      ).shift(area.topLeft);
      final start = paper.center - const Offset(80, 60);
      final end = paper.center + const Offset(80, 60);
      final gesture = await tester.startGesture(start);
      for (var i = 1; i <= 10; i++) {
        await gesture.moveTo(Offset.lerp(start, end, i / 10)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();
      final shot = (await tester.runAsync(() async {
        final boundary =
            rootKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final width = image.width;
        image.dispose();
        return (data!, width);
      }))!;
      Color at(Offset p) {
        final i = (p.dy.round() * shot.$2 + p.dx.round()) * 4;
        final b = shot.$1;
        return Color.fromARGB(
          b.getUint8(i + 3),
          b.getUint8(i),
          b.getUint8(i + 1),
          b.getUint8(i + 2),
        );
      }

      // 左の辺の上（辺そのものと、その4px内側）が選んだ赤。以前はテーマの
      // 文字色の2pxの線だった。
      final scale = paper.width / 400;
      expect(14 * scale / 2, greaterThan(5));
      for (final dx in [0.0, 4.0]) {
        final colour = at(Offset(start.dx + dx, paper.center.dy));
        expect(colour.red8, greaterThan(180), reason: 'dx $dx: $colour');
        expect(colour.green8, lessThan(90), reason: 'dx $dx: $colour');
        expect(colour.blue8, lessThan(90), reason: 'dx $dx: $colour');
      }
      await gesture.up();
      await settle(tester, 4);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the bucket menu marks lasso fill while it is used', (
    tester,
  ) async {
    await openCanvas(tester);
    ListTile row(String title) => tester.widget<ListTile>(
      find.ancestor(
        of: find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(title),
        ),
        matching: find.byType(ListTile),
      ),
    );
    final bucket = find.byIcon(Icons.format_color_fill).first;
    await tester.ensureVisible(bucket);
    await tester.pump();
    await tester.longPress(bucket);
    await settle(tester, 5);
    expect(row(l10n.toolbarBucketFlatFill).selected, isTrue);
    expect(row(l10n.penSubToolTabLassoFill).selected, isFalse);
    await tester.tap(find.text(l10n.penSubToolTabLassoFill));
    await settle(tester, 5);
    // 投げ縄塗りのトーンのシートを閉じる。
    await tester.binding.handlePopRoute();
    await settle(tester, 5);
    expect(tool(tester), DrawingTool.lasso);
    await tester.pump(const Duration(seconds: 5));

    await tester.longPress(find.byIcon(Icons.gesture).first);
    await settle(tester, 5);
    expect(row(l10n.toolbarBucketFlatFill).selected, isFalse);
    expect(row(l10n.penSubToolTabLassoFill).selected, isTrue);
    await tester.binding.handlePopRoute();
    await settle(tester, 4);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });
}
