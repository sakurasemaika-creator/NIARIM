// プレビュー・サムネイル・フレーム一覧は、既定でキャンバス全体が収まる
// （所有者の依頼、2026-12-06「プレビューやサムネイル、フレーム一覧、メイキング
// などプレビュー系は全てデフォルトでキャンバス全体が収まるようにしてください」）。
// カメラの見え方（書き出す範囲・カメラの動き）は、プレビューの右下のボタンで
// 切り替える。
//
// 見本の作品は書き出し160×90・描画範囲2倍（キャンバス320×180）で、書き出す
// 範囲の外（キャンバスの左上の40×40）に赤い四角を描く。キャンバス全体なら
// 絵の左上が赤く、書き出す範囲だけなら赤は出ない。
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide MaterialType;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/camera_engine.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/camera_keyframe.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/frame_thumbnail_renderer.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/preview_view_mode.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

void main() {
  tearDown(() => previewShowsCameraView.value = false);

  Future<({ProjectService ps, String id})> openApp(
    WidgetTester tester, {
    double drawingAreaScale = 2,
    bool redCorner = true,
  }) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 0,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final directory = Directory.systemTemp.createTempSync('whole-canvas-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appRouter.go('/');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final ps = tester
        .element(find.byType(MaterialApp).first)
        .read<ProjectService>();
    final id = (await tester.runAsync(() async {
      final project = await ps.createProject(
        name: 'whole',
        fps: 10,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
        drawingAreaScale: drawingAreaScale,
      );
      if (redCorner) {
        final sceneId = ps.scenesOf(project.id).first.id;
        final layer = ps.layersOf(project.id, sceneId, 0).first;
        final tm = ps.tileManagerOf(project.id);
        final pixels = Uint8List(tm.canvasWidth * tm.canvasHeight * 4);
        for (var y = 0; y < 40; y++) {
          for (var x = 0; x < 40; x++) {
            final i = (y * tm.canvasWidth + x) * 4;
            pixels[i] = 255;
            pixels[i + 3] = 255;
          }
        }
        ps.replaceLayerPixels(
          projectId: project.id,
          sceneId: sceneId,
          frameIndex: 0,
          layerId: layer.id,
          pixels: pixels,
        );
      }
      return project.id;
    }))!;
    return (ps: ps, id: id);
  }

  /// The RGBA of [image]'s pixel at ([x], [y]).
  Future<List<int>> pixelAt(
    WidgetTester tester,
    ui.Image image,
    int x,
    int y,
  ) async {
    final data = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final i = (y * image.width + x) * 4;
    final bytes = data!.buffer.asUint8List();
    return [bytes[i], bytes[i + 1], bytes[i + 2], bytes[i + 3]];
  }

  bool isRed(List<int> rgba) => rgba[0] > 200 && rgba[1] < 60 && rgba[3] > 200;

  testWidgets('the timeline preview shows the whole canvas and switches to '
      'the camera view', (tester) async {
    final (ps: _, :id) = await openApp(tester);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    appRouter.go('/timeline/$id');
    await pumpRealAsync(tester, const Duration(milliseconds: 800));

    ui.Image shown() => tester
        .widget<RawImage>(find.byKey(const Key('timelinePreviewPicture')))
        .image!;
    // The whole canvas: 320×180, with the red corner outside the export.
    expect(shown().width, 320);
    expect(isRed(await pixelAt(tester, shown(), 5, 5)), isTrue);
    expect(
      find.byKey(const Key('timelinePreviewCameraFrame')),
      findsOneWidget,
      reason: 'a line around what is exported',
    );
    // Every frame cell's picture is the whole canvas too.
    final cells = find.byWidgetPredicate(
      (w) => w is RawImage && w.image?.width == 64,
    );
    expect(cells, findsWidgets);
    final cell = tester.widget<RawImage>(cells.first);
    expect(cell.fit, BoxFit.contain);
    expect(isRed(await pixelAt(tester, cell.image!, 2, 2)), isTrue);

    final toggle = find.byKey(const Key('timelinePreviewCameraViewButton'));
    expect(toggle, findsOneWidget);
    expect(find.byTooltip(l10n.previewShowCameraView), findsOneWidget);
    await tester.tap(toggle);
    await pumpRealAsync(tester, const Duration(milliseconds: 600));
    // The camera view: the exported frame, without the corner.
    expect(shown().width, 160);
    expect(isRed(await pixelAt(tester, shown(), 5, 5)), isFalse);
    expect(find.byKey(const Key('timelinePreviewCameraFrame')), findsNothing);
    expect(find.byTooltip(l10n.previewShowWholeCanvas), findsOneWidget);

    // Back to the whole canvas.
    await tester.tap(toggle);
    await pumpRealAsync(tester, const Duration(milliseconds: 600));
    expect(shown().width, 320);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with nothing past the exported frame and no camera, there is '
      'nothing to switch', (tester) async {
    final (ps: _, :id) = await openApp(tester, drawingAreaScale: 1);
    appRouter.go('/timeline/$id');
    await pumpRealAsync(tester, const Duration(milliseconds: 800));
    expect(
      find.byKey(const Key('timelinePreviewCameraViewButton')),
      findsNothing,
    );
    expect(find.byKey(const Key('timelinePreviewCameraFrame')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a camera move alone offers the camera view', (tester) async {
    final (:ps, :id) = await openApp(tester, drawingAreaScale: 1);
    final sceneId = ps.scenesOf(id).first.id;
    ps.addCameraKeyframe(
      id,
      sceneId,
      const CameraKeyframe(frameIndex: 0, zoom: 2),
    );
    appRouter.go('/timeline/$id');
    await pumpRealAsync(tester, const Duration(milliseconds: 800));
    expect(
      find.byKey(const Key('timelinePreviewCameraViewButton')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('timelinePreviewCameraFrame')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the project detail preview shows the whole canvas and switches '
      'to the camera view', (tester) async {
    final (ps: _, :id) = await openApp(tester);
    appRouter.go('/project/$id');
    await pumpRealAsync(tester, const Duration(milliseconds: 800));
    ui.Image shown() => tester
        .widget<RawImage>(
          find.descendant(
            of: find.byKey(const Key('projectDetailPreviewArtwork')),
            matching: find.byType(RawImage),
          ),
        )
        .image!;
    expect(shown().width, 320);
    expect(isRed(await pixelAt(tester, shown(), 5, 5)), isTrue);
    expect(
      find.byKey(const Key('projectDetailPreviewCameraFrame')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('projectDetailCameraViewButton')));
    await pumpRealAsync(tester, const Duration(milliseconds: 600));
    expect(shown().width, 160);
    expect(isRed(await pixelAt(tester, shown(), 5, 5)), isFalse);
    expect(previewShowsCameraView.value, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the canvas frame list shows the whole canvas', (tester) async {
    final (ps: _, :id) = await openApp(tester);
    appRouter.go('/canvas/$id');
    await pumpRealAsync(tester, const Duration(milliseconds: 1200));
    final cells = find.byWidgetPredicate(
      (w) => w is RawImage && w.image?.width == 96,
    );
    expect(cells, findsWidgets);
    final cell = tester.widget<RawImage>(cells.first);
    expect(isRed(await pixelAt(tester, cell.image!, 3, 3)), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a frame picture is the whole canvas, the home screen widget '
      "keeps the exported frame", (tester) async {
    final (:ps, :id) = await openApp(tester);
    final whole = await tester.runAsync(
      () => compositeFrameThumbnail(ps, projectId: id, maxSize: 64),
    );
    expect(whole!.width, 64);
    expect(isRed(await pixelAt(tester, whole, 1, 1)), isTrue);
    final exported = await tester.runAsync(
      () => compositeFrameThumbnail(
        ps,
        projectId: id,
        maxSize: 64,
        wholeCanvas: false,
      ),
    );
    expect(isRed(await pixelAt(tester, exported!, 1, 1)), isFalse);
    whole.dispose();
    exported.dispose();
  });

  test('the camera frame is where the export takes its picture from', () {
    // Each corner of the output, taken back through the export's transform
    // (the centred crop, then CameraEngine.apply), is a corner of the frame.
    const drawW = 320, drawH = 180, outW = 160, outH = 90;
    for (final kf in const [
      CameraKeyframe(frameIndex: 0),
      CameraKeyframe(frameIndex: 0, x: 30, y: -12),
      CameraKeyframe(frameIndex: 0, zoom: 2),
      CameraKeyframe(frameIndex: 0, x: -20, y: 8, zoom: 1.5, rotation: 30),
    ]) {
      final corners = cameraFrameCorners(
        drawingWidth: drawW,
        drawingHeight: drawH,
        outputWidth: outW,
        outputHeight: outH,
        camera: kf,
      );
      final outputs = [
        const Offset(0, 0),
        const Offset(outW * 1.0, 0),
        const Offset(outW * 1.0, outH * 1.0),
        const Offset(0, outH * 1.0),
      ];
      for (var i = 0; i < 4; i++) {
        // Forward: drawing point → output point, as the export draws it.
        final d = corners[i];
        final crop = Offset((drawW - outW) / 2, (drawH - outH) / 2);
        final p = d - crop; // on the output canvas before the camera
        const c = Offset(outW / 2, outH / 2);
        final zoom = kf.zoom == 0 ? 1.0 : kf.zoom;
        final r = kf.rotation * math.pi / 180;
        final v = (p - c - Offset(kf.x, kf.y)) * zoom;
        final o = Offset(
          c.dx + v.dx * math.cos(r) - v.dy * math.sin(r),
          c.dy + v.dx * math.sin(r) + v.dy * math.cos(r),
        );
        expect(o.dx, closeTo(outputs[i].dx, 1e-6), reason: '$kf corner $i');
        expect(o.dy, closeTo(outputs[i].dy, 1e-6), reason: '$kf corner $i');
      }
      // The same engine the export uses agrees on the camera at a frame.
      expect(CameraEngine().valueAt([kf], 0).zoom, kf.zoom);
    }
  });
}
