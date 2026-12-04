// テキストツールで置いた文字のレイヤーには、ペンなどで描かない。
//
// 利用者の動きで見つかった（2026-12-01）：文字を置いてテキストツールで動かすと、
// 今のレイヤーが文字のレイヤーに変わった。続けてペンで描いた線は文字のレイヤーに
// 入り、文字を直すと（文字のレイヤーの絵は文字から作り直す）何も言わずに消えた。
// テキストツールで押す・動かすときは今のレイヤーを変えず、文字のレイヤーを自分で
// 選んで描こうとしたときは描かずに理由を知らせる。
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/text_render.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_canvas_text_');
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

  Future<void> settleIo(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  const notice =
      'このレイヤーはテキストツールで置いた文字のため、ペンなどでは編集できません。'
      '文字はテキストツールで押して直し、絵はほかのレイヤーに描いてください。';

  /// A 320×180 work whose first frame has a text placed with the text tool
  /// at the canvas centre (and, unless [onlyText], the drawing layer under
  /// it), opened on the canvas.
  Future<
    ({
      app_undo.UndoManager undo,
      Rect area,
      ProjectService service,
      String textKey,
      String? drawingKey,
    })
  >
  open(WidgetTester tester, {bool onlyText = false}) async {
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
        name: '文字',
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
    final text = service.addTextLayer(
      projectId: id,
      sceneId: scene.id,
      frameIndex: 0,
      text: 'NIARIM',
      position: const Offset(130, 80),
      nameFor: (n) => 'Text $n',
    );
    final object = text.textObject!.copyWith(fontSize: 40);
    final bytes = await tester.runAsync(
      () => rasterizeTextObject(object, 320, 180),
    );
    final tiles = service.tileManagerOf(id);
    final textKey = service.tileKeyFor(id, scene.id, 0, text.id);
    tiles.replaceLayerPixels(textKey, bytes!);
    service.updateLayer(
      projectId: id,
      sceneId: scene.id,
      frameIndex: 0,
      layer: text.copyWith(textObject: object),
    );
    if (onlyText) {
      service.removeLayer(
        projectId: id,
        sceneId: scene.id,
        frameIndex: 0,
        layerId: drawing.id,
      );
    }
    expect(service.layersOf(id, scene.id, 0).first.id, text.id);
    undo.clear();

    appRouter.push('/canvas/$id');
    await settleIo(tester, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);
    return (
      undo: undo,
      area: tester.getRect(find.byType(CanvasArea)),
      service: service,
      textKey: textKey,
      drawingKey: onlyText
          ? null
          : service.tileKeyFor(id, scene.id, 0, drawing.id),
    );
  }

  /// The canvas pixel at the work's (x, y) on screen.
  Offset onCanvas(Rect area, double x, double y) {
    final scale = area.width / 320 < area.height / 180
        ? area.width / 320
        : area.height / 180;
    final origin = area.center - Offset(160 * scale, 90 * scale);
    return origin + Offset(x * scale, y * scale);
  }

  Future<void> drag(
    WidgetTester tester,
    Offset from,
    Offset to, {
    int steps = 8,
  }) async {
    // マウスで動かす（画面端の前後フレーム用の帯を避けるため）。
    final gesture = await tester.startGesture(
      from,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    for (var i = 1; i <= steps; i++) {
      await gesture.moveTo(Offset.lerp(from, to, i / steps)!);
      await tester.pump();
    }
    await gesture.up();
    await settleIo(tester, 4);
  }

  Future<void> chooseTool(WidgetTester tester, IconData icon) async {
    final button = find.byIcon(icon).first;
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await settleIo(tester, 2);
  }

  Map<String, Object?> layerTiles(ProjectService service, String key) => {
    for (final e
        in (service
                    .tileManagerOf(service.projects.single.id)
                    .exportAll()[key] ??
                const {})
            .entries)
      e.key: List<int>.of(e.value as List<int>),
  };

  testWidgets('after moving a text with the text tool, the pen draws on the '
      'drawing layer and the text keeps its pixels', (tester) async {
    final opened = await open(tester);
    await chooseTool(tester, Icons.text_fields);
    // つかんで動かす（文字の真ん中から右下へ）。
    await drag(
      tester,
      onCanvas(opened.area, 190, 95),
      onCanvas(opened.area, 210, 120),
    );
    final textAfterMove = layerTiles(opened.service, opened.textKey);
    expect(textAfterMove, isNotEmpty);

    await chooseTool(tester, Icons.brush);
    await drag(
      tester,
      onCanvas(opened.area, 20, 30),
      onCanvas(opened.area, 300, 40),
    );
    expect(
      layerTiles(opened.service, opened.drawingKey!),
      isNotEmpty,
      reason: 'the line goes on the drawing layer',
    );
    expect(
      layerTiles(opened.service, opened.textKey),
      textAfterMove,
      reason:
          'nothing is drawn into the text, which is made again from '
          'the text when it is edited',
    );
    expect(find.text(notice), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drawing on a text layer says why nothing is drawn', (
    tester,
  ) async {
    final opened = await open(tester, onlyText: true);
    final before = layerTiles(opened.service, opened.textKey);
    await chooseTool(tester, Icons.brush);
    await drag(
      tester,
      onCanvas(opened.area, 20, 30),
      onCanvas(opened.area, 300, 40),
    );
    expect(find.text(notice), findsOneWidget);
    expect(opened.undo.canUndo, isFalse, reason: 'nothing was drawn');
    expect(layerTiles(opened.service, opened.textKey), before);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(notice), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('a first text starts at a size the canvas is shown at', () {
    expect(defaultCanvasTextSize(1920, 1080), 54);
    expect(defaultCanvasTextSize(1080, 1920), 54);
    expect(defaultCanvasTextSize(640, 480), 24);
    expect(defaultCanvasTextSize(160, 90), 8);
    expect(defaultCanvasTextSize(7680, 4320), 200);
  });
}
