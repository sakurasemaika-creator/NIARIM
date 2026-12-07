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
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/ruler_panel.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../canvas_top_bar_tap_targets_test.dart' show settleIo;
import '../helpers/color_channels.dart';
import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';

/// The rulers' handles say what dragging them does (owner's request,
/// 2026-12-06: 「定規の向きを変えるドラッグハンドルはただの丸ではなく分かり
/// やすくカーブした矢印や両端に矢印など角度を変えられることが伝わるものに」):
/// a curved double-headed arrow turns the ruler, a straight double-headed
/// arrow along an axis resizes it, a cross of arrows moves it. Takes the
/// canvas with each ruler to build/ruler-handles/ and checks the rotate
/// handle draws its arrow (the outline colour inside the disc) rather than
/// a plain disc.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_ruler_handles_');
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

  testWidgets('ruler handles show what they do', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);
    final boundary = GlobalKey();
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: RepaintBoundary(key: boundary, child: const NiarimApp()),
      ),
    );
    await settleIo(tester, 4);
    final service = tester
        .element(find.byType(HomeScreen))
        .read<ProjectService>();
    late String id;
    await tester.runAsync(() async {
      id = (await service.createProject(
        name: '定規',
        fps: 2,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 1920,
        exportHeight: 1080,
      )).id;
    });
    appRouter.go('/canvas/$id');
    await settleIo(tester, 8);
    final l10n = AppLocalizations.of(tester.element(find.byType(CanvasArea)))!;

    Future<ui.Image> grab() async => (await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return render.toImage(pixelRatio: 2);
    }))!;

    Future<void> save(ui.Image image, String name) async {
      await tester.runAsync(() async {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final out = Directory('build/ruler-handles')
          ..createSync(recursive: true);
        File(
          '${out.path}/$name.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    final ruler = find.descendant(
      of: find.byType(ToolbarWidget),
      matching: find.byIcon(Icons.straighten),
    );
    for (final (name, label) in [
      ('line', l10n.rulerTypeLine),
      ('ellipse', l10n.rulerTypeEllipse),
      ('radial', l10n.rulerTypeRadial),
    ]) {
      // Choosing a ruler closes the panel.
      await tester.ensureVisible(ruler.first);
      await settleIo(tester, 2);
      await tester.tap(ruler.first);
      await settleIo(tester, 3);
      expect(find.byType(RulerPanel), findsOneWidget, reason: name);
      await tester.tap(find.text(label).first);
      await settleIo(tester, 3);
      expect(find.byType(RulerPanel), findsNothing, reason: name);
      final area = tester.widget<CanvasArea>(find.byType(CanvasArea));
      expect(area.activeRuler, isNotNull, reason: name);
      final image = await grab();
      await save(image, name);

      // The rotate handle: a disc of the handle colour with the curved
      // arrow drawn in the outline colour inside it.
      final bytes = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      final areaBox = tester.getRect(find.byType(CanvasArea));
      final canvasPx = area.project;
      final paper = canvasDrawingRectFor(
        areaBox.size,
        canvasPx,
        lift: area.paperLift,
      ).shift(areaBox.topLeft);
      final r = area.activeRuler!;
      final scale = paper.width / 1920;
      final reach = switch (name) {
        'line' => 220.0,
        'ellipse' =>
          (r.settings.radiusX ?? 200) +
              ellipseRulerRotateGap(1920 / paper.width),
        _ => 160.0,
      };
      final handle =
          paper.topLeft +
          (r.position + Offset.fromDirection(r.rotation, reach)) * scale;
      var outlineInk = 0;
      var handleInk = 0;
      for (var dy = -9; dy <= 9; dy++) {
        for (var dx = -9; dx <= 9; dx++) {
          if (dx * dx + dy * dy > 81) continue;
          final x = ((handle.dx + dx) * 2).round();
          final y = ((handle.dy + dy) * 2).round();
          final i = (y * image.width + x) * 4;
          final c = Color.fromARGB(
            bytes.getUint8(i + 3),
            bytes.getUint8(i),
            bytes.getUint8(i + 1),
            bytes.getUint8(i + 2),
          );
          if (c.red8 + c.green8 + c.blue8 > 600) {
            outlineInk++;
          } else {
            handleInk++;
          }
        }
      }
      expect(
        outlineInk,
        greaterThan(20),
        reason: '$name: the rotate handle draws an arrow inside its disc',
      );
      expect(handleInk, greaterThan(60), reason: '$name: the disc is there');
      image.dispose();
    }
    expect(tester.takeException(), isNull);
  });
}
