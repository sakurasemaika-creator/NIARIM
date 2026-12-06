// スマホのキャンバスで、ツールを実際に使っている状態を1つずつ撮る
// （`build/ux-canvas/`）。目で見て、重なり・分かりにくい印・押しにくい所を
// 探すための画像。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/canvas_paper.dart';
import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final out = Directory(
    Platform.environment['UX_CANVAS_OUT'] ?? 'build/ux-canvas',
  );
  late Directory tempDir;
  final rootKey = GlobalKey();

  setUpAll(() => out.createSync(recursive: true));

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_ux_canvas_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': Platform.environment['UX_LANG'] ?? 'ja',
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
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await settle(tester, 3);
    await tester.runAsync(() async {
      final boundary =
          rootKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '${out.path}/$name.png',
      ).writeAsBytes(data!.buffer.asUint8List(), flush: true);
      image.dispose();
    });
  }

  Future<String> open(WidgetTester tester, Size size, double scale) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await loadAppFonts(tester);
    debugDisableShadows = false;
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
      final project = await service.createProject(
        name: 'UX',
        fps: 4,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 400,
        exportHeight: 300,
      );
      id = project.id;
    });
    appRouter.push('/canvas/$id');
    await settle(tester, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);
    return id;
  }

  Rect paper(WidgetTester tester) {
    final finder = find.byType(CanvasArea).first;
    final area = tester.getRect(finder);
    final widget = tester.widget<CanvasArea>(finder);
    return canvasDrawingRectFor(
      area.size,
      widget.project,
      lift: canvasPaperLift(tester),
    ).shift(area.topLeft);
  }

  Future<TestGesture> drag(
    WidgetTester tester,
    List<Offset> points, {
    bool release = true,
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) async {
    final gesture = await tester.startGesture(points.first, kind: kind);
    for (final p in points.skip(1)) {
      await gesture.moveTo(p);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 8)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    if (release) {
      await gesture.up();
      await settle(tester, 10);
    }
    return gesture;
  }

  List<Offset> line(Offset a, Offset b, [int n = 12]) => [
    for (var i = 0; i <= n; i++) Offset.lerp(a, b, i / n)!,
  ];

  Future<void> closeTop(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester, 4);
  }

  Future<void> closePanel(WidgetTester tester) async {
    final close = find.byIcon(Icons.close);
    if (close.evaluate().isNotEmpty) {
      await tester.tap(close.last, warnIfMissed: false);
      await settle(tester, 4);
    }
  }

  final lang = Platform.environment['UX_LANG'] ?? 'ja';
  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(360, 640), 1.0),
    if (Platform.environment['UX_BIG'] == '1') (const Size(360, 640), 2.0),
  ]) {
    final tag =
        '${size.width.round()}x${size.height.round()}_x${scale.round()}_$lang';

    testWidgets('tools in use $tag', (tester) async {
      await open(tester, size, scale);
      await shot(tester, '${tag}_a00_bare');
      final p = paper(tester);
      await drag(
        tester,
        line(p.topLeft + const Offset(70, 30), p.center + const Offset(30, 10)),
      );
      await drag(
        tester,
        line(
          p.bottomLeft + const Offset(70, -30),
          p.topRight + const Offset(-70, 40),
        ),
      );
      await shot(tester, '${tag}_a01_after_strokes');

      // ペンの長押し：サブツールの窓。
      await tester.longPress(find.byIcon(Icons.brush).first);
      await settle(tester, 6);
      await shot(tester, '${tag}_a02_pen_subtool');
      await closePanel(tester);
      await tester.tap(find.byIcon(Icons.brush).first);
      await settle(tester, 4);
      await shot(tester, '${tag}_a03_after_pen_tap');

      // 色。
      await tester.tap(find.byKey(const ValueKey('canvasColorSwatch')));
      await settle(tester, 6);
      await shot(tester, '${tag}_a04_color');
      await closePanel(tester);

      // レイヤー。
      await tester.tap(find.byIcon(Icons.layers).first);
      await settle(tester, 6);
      await shot(tester, '${tag}_a05_layer_panel');
      final more = find.byIcon(Icons.more_vert);
      if (more.evaluate().isNotEmpty) {
        await tester.tap(more.first);
        await settle(tester, 6);
        await shot(tester, '${tag}_a06_layer_options');
        await closeTop(tester);
      }
      await closePanel(tester);
      await shot(tester, '${tag}_a07_after_layer_close');

      // 消しゴム。
      final eraser = find.byTooltip('消しゴム');
      if (eraser.evaluate().isNotEmpty) {
        await tester.tap(eraser.first);
        await settle(tester, 4);
        await shot(tester, '${tag}_a08_eraser');
      }

      // スポイト。
      await tester.tap(find.byIcon(Icons.colorize).first);
      await settle(tester, 4);
      await shot(tester, '${tag}_a09_eyedropper');
      final gesture = await tester.startGesture(
        p.center + const Offset(30, 10),
      );
      await settle(tester, 3);
      await shot(tester, '${tag}_a10_eyedropper_down');
      await gesture.up();
      await settle(tester, 4);

      // バケツの長押し。
      await tester.longPress(find.byIcon(Icons.format_color_fill).first);
      await settle(tester, 6);
      await shot(tester, '${tag}_a11_bucket_menu');
      await closeTop(tester);

      // 指先。
      await tester.ensureVisible(find.byIcon(Icons.pan_tool_alt).first);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.pan_tool_alt).first);
      await settle(tester, 4);
      await shot(tester, '${tag}_a12_finger');
      await tester.longPress(find.byIcon(Icons.pan_tool_alt).first);
      await settle(tester, 6);
      await shot(tester, '${tag}_a13_finger_menu');
      await tester.tap(find.byIcon(Icons.blur_on).last);
      await settle(tester, 6);
      await shot(tester, '${tag}_a14_blur');

      // 図形。
      await tester.ensureVisible(find.byIcon(Icons.category).first);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.category).first);
      await settle(tester, 6);
      await shot(tester, '${tag}_a15_shape_menu');
      await tester.tap(find.byIcon(Icons.crop_square).last);
      await settle(tester, 6);
      await shot(tester, '${tag}_a16_shape_rect');
      final shapeDrag = await drag(
        tester,
        line(p.center - const Offset(60, 40), p.center + const Offset(40, 30)),
        release: false,
      );
      await shot(tester, '${tag}_a17_shape_dragging');
      await shapeDrag.up();
      await settle(tester, 8);
      await shot(tester, '${tag}_a17b_shape_done');

      // テキスト。
      await tester.ensureVisible(find.byIcon(Icons.text_fields).first);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.text_fields).first);
      await settle(tester, 4);
      await shot(tester, '${tag}_a18_text_tool');
      await tester.tapAt(p.center + const Offset(-40, 30));
      await settle(tester, 8);
      await shot(tester, '${tag}_a19_text_dialog');
      await closeTop(tester);

      // 定規。
      await tester.ensureVisible(find.byIcon(Icons.straighten).first);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.straighten).first);
      await settle(tester, 6);
      await shot(tester, '${tag}_a20_ruler');

      await closePanel(tester);
      await shot(tester, '${tag}_a20b_ruler_on_canvas');
      // 早替えの長押し。
      await tester.ensureVisible(find.byIcon(Icons.loop).first);
      await tester.pump();
      await tester.longPress(find.byIcon(Icons.loop).first);
      await settle(tester, 6);
      await shot(tester, '${tag}_a21_quick_tool');
      await closePanel(tester);
      // 設定/編集メニュー。
      await tester.tap(find.byIcon(Icons.settings).first);
      await settle(tester, 6);
      await shot(tester, '${tag}_a22_edit_menu');
      await tester.tap(find.text('オニオンスキン').last);
      await settle(tester, 6);
      await shot(tester, '${tag}_a23_onion');
      await closePanel(tester);
      await tester.tap(find.byIcon(Icons.settings).first);
      await settle(tester, 6);
      await tester.ensureVisible(find.text('フィルター').last);
      await tester.tap(find.text('フィルター').last);
      await settle(tester, 8);
      await shot(tester, '${tag}_a24_filter');
      expect(tester.takeException(), isNull);
      debugDisableShadows = true;
    });

    testWidgets('frames and select $tag', (tester) async {
      await open(tester, size, scale);
      final p = paper(tester);
      await drag(
        tester,
        line(p.topLeft + const Offset(70, 30), p.center + const Offset(30, 10)),
      );
      // フレームの長押し。
      final cell = find.byKey(const ValueKey('frameStripCell0'));
      if (cell.evaluate().isNotEmpty) {
        await tester.longPress(cell);
        await settle(tester, 6);
        await shot(tester, '${tag}_b00_frame_menu');
        await closeTop(tester);
      }
      await shot(tester, '${tag}_b01_after_frame_menu');
      // 選択（長押しで矩形）。
      final sel = find.byIcon(Icons.highlight_alt);
      final lasso = find.byIcon(Icons.gesture);
      final selectButton = sel.evaluate().isNotEmpty ? sel : lasso;
      await tester.ensureVisible(selectButton.first);
      await tester.pump();
      await tester.longPress(selectButton.first);
      await settle(tester, 6);
      await shot(tester, '${tag}_b02_select_menu');
      await tester.tap(find.byIcon(Icons.highlight_alt).last);
      await settle(tester, 6);
      await shot(tester, '${tag}_b03_select_rect_tool');
      final selDrag = await drag(
        tester,
        line(p.center - const Offset(70, 50), p.center + const Offset(50, 40)),
        release: false,
      );
      await shot(tester, '${tag}_b04_select_dragging');
      await selDrag.up();
      await settle(tester, 8);
      await shot(tester, '${tag}_b05_selected');
      expect(tester.takeException(), isNull);
      debugDisableShadows = true;
    });
  }
}
