// 「画像読み込み」で選んだ画像は、すぐには書かずにキャンバスへ出し、
// 「適用」を押すまで選択範囲と同じハンドルで動かす・大きさを変える・回す
// ことができる（集中モードの窓「画像の配置」）。「キャンセル」は画像を
// 選び直してもらい、選ぶのをやめたら読み込む前のまま。各段階を
// build/image-placement/ へ撮る。

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' hide UndoManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/image_placement.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/color_channels.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/pump_real_async.dart';

/// Answers the file choosers in turn: a path is a picked file, null is
/// backing out.
class _QueuedPicker extends FilePicker {
  _QueuedPicker(this.answers);
  final List<String?> answers;
  int asked = 0;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    @Deprecated('unused') bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    final path = answers[asked++];
    if (path == null) return null;
    return FilePickerResult([
      PlatformFile(
        path: path,
        name: path.split('/').last,
        size: File(path).lengthSync(),
      ),
    ]);
  }
}

final _out = Directory('build/image-placement');

void main() {
  late Directory directory;
  final rootKey = GlobalKey();

  setUpAll(() => _out.createSync(recursive: true));

  /// A 40×20 picture, red on the left half and blue on the right.
  String writeHalves(String name) {
    final picture = img.Image(width: 40, height: 20);
    for (var y = 0; y < 20; y++) {
      for (var x = 0; x < 40; x++) {
        picture.setPixelRgba(x, y, x < 20 ? 255 : 0, 0, x < 20 ? 0 : 255, 255);
      }
    }
    final path = '${directory.path}/$name';
    File(path).writeAsBytesSync(img.encodePng(picture));
    return path;
  }

  Future<({ProjectService ps, String id, String scene, AppLocalizations l10n})>
  openCanvas(WidgetTester tester, {required bool pc, Size? size}) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': pc ? 1 : 0,
      'default_docked_panels': ['layer'],
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    directory = Directory.systemTemp.createTempSync('image-placement-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = size ?? const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadAppFonts(tester);
    appRouter.go('/home');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      RepaintBoundary(
        key: rootKey,
        child: MultiProvider(providers: providers!, child: const NiarimApp()),
      ),
    );
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    final ps = tester
        .element(find.byType(MaterialApp).first)
        .read<ProjectService>();
    final project = (await tester.runAsync(
      () => ps.createProject(
        name: 'placement',
        fps: 4,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 64,
        exportHeight: 48,
      ),
    ))!;
    final scene = ps.scenesOf(project.id).first.id;
    ps.addLayer(
      projectId: project.id,
      sceneId: scene,
      frameIndex: 0,
      type: LayerType.normal,
      name: 'Ink',
    );
    await tester.runAsync(() => ps.saveProject(project.id));
    appRouter.push('/canvas/${project.id}');
    await pumpRealAsync(tester, const Duration(milliseconds: 500));
    final l10n = AppLocalizations.of(
      tester.element(find.byType(CanvasScreen)),
    )!;
    return (ps: ps, id: project.id, scene: scene, l10n: l10n);
  }

  Future<void> settle(WidgetTester tester) =>
      pumpRealAsync(tester, const Duration(milliseconds: 400));

  Future<void> capture(WidgetTester tester, String name) async {
    await tester.pump();
    await tester.runAsync(() async {
      final boundary =
          rootKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '${_out.path}/$name.png',
      ).writeAsBytes(png!.buffer.asUint8List());
      image.dispose();
    });
  }

  /// Chooses "Import image" and one of its ways in the layer panel.
  Future<void> chooseImport(
    WidgetTester tester,
    AppLocalizations l10n,
    String choice,
  ) async {
    final button = find.byTooltip(l10n.layerPanelImportImageButton).first;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await settle(tester);
    await tester.tap(find.byKey(ValueKey(choice)));
    await settle(tester);
  }

  ImagePlacement? placementOf(WidgetTester tester) =>
      tester.widget<CanvasArea>(find.byType(CanvasArea)).imagePlacement;

  /// The view the canvas is shown with.
  Matrix4 viewOf(WidgetTester tester) =>
      tester.state<CanvasAreaState>(find.byType(CanvasArea)).shownView;

  /// Where canvas pixel [p] is on the screen (through the canvas's view).
  Offset onScreen(WidgetTester tester, Offset p) {
    final finder = find.byType(CanvasArea);
    final area = tester.getRect(finder);
    final widget = tester.widget<CanvasArea>(finder);
    final paper = canvasDrawingRectFor(
      area.size,
      widget.project,
      lift: widget.paperLift,
    );
    final k = paper.width / canvasPixelSizeOf(widget.project).width;
    return area.topLeft +
        MatrixUtils.transformPoint(viewOf(tester), paper.topLeft + p * k);
  }

  /// The turn handle of [bounds], in canvas pixels (as the canvas works it
  /// out at this zoom).
  Offset turnHandle(WidgetTester tester, Rect bounds) {
    final finder = find.byType(CanvasArea);
    final area = tester.getRect(finder);
    final widget = tester.widget<CanvasArea>(finder);
    final paper = canvasDrawingRectFor(
      area.size,
      widget.project,
      lift: widget.paperLift,
    );
    final view = viewOf(tester);
    final k =
        paper.width /
        canvasPixelSizeOf(widget.project).width *
        canvasViewScaleOf(view);
    return selectionRotateHandleOf(
      bounds,
      selectionHandleRadiusFor(k),
      rotateRadius: selectionRotateHandleRadiusFor(k),
      reachable: reachableCanvasRectFor(
        visibleWidgetRectFor(area.size, view),
        paper,
        widget.project,
      ),
    );
  }

  /// Drags with the mouse through canvas pixels [points].
  Future<void> drag(WidgetTester tester, List<Offset> points) async {
    final gesture = await tester.startGesture(
      onScreen(tester, points.first),
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    for (final p in points.skip(1)) {
      await gesture.moveTo(onScreen(tester, p));
      await tester.pump();
    }
    await gesture.up();
    await tester.pump();
    await gesture.removePointer();
  }

  /// The placed image's corner handles are on the canvas, clear of its edges
  /// and of the window with the placement's controls.
  void expectHandlesClear(WidgetTester tester) {
    final placement = placementOf(tester)!;
    final area = tester.getRect(find.byType(CanvasArea));
    final controls = tester.getRect(find.byType(ImagePlacementControls));
    // The window's header row sits above the controls.
    final window = Rect.fromLTRB(
      controls.left,
      controls.top - 48,
      controls.right,
      controls.bottom,
    );
    for (final corner in selectionScaleHandlesOf(placement.bounds)) {
      final at = onScreen(tester, corner);
      expect(
        area.deflate(kSelectionHandleScreenRadius).contains(at),
        isTrue,
        reason: 'corner $corner at $at is not on the canvas $area',
      );
      expect(
        window.inflate(kSelectionHandleScreenRadius).contains(at),
        isFalse,
        reason: 'corner $corner at $at is under the window $window',
      );
    }
  }

  void expectBounds(Rect actual, Rect expected) {
    expect(actual.left, closeTo(expected.left, 0.6), reason: '$actual');
    expect(actual.top, closeTo(expected.top, 0.6), reason: '$actual');
    expect(actual.right, closeTo(expected.right, 0.6), reason: '$actual');
    expect(actual.bottom, closeTo(expected.bottom, 0.6), reason: '$actual');
  }

  Color? pixel(
    ProjectService ps,
    String id,
    String scene,
    String layer,
    int x,
    int y,
  ) => ps
      .tileManagerOf(id)
      .getPixelColorAt(ps.tileKeyFor(id, scene, 0, layer), x, y);

  testWidgets('the picked image waits on the canvas: its handles move, resize '
      'and turn it, and Apply writes it as one undo step', (tester) async {
    final (:ps, :id, :scene, :l10n) = await openCanvas(tester, pc: true);
    final picker = _QueuedPicker([writeHalves('halves.png')]);
    FilePicker.platform = picker;
    final undo = tester.element(find.byType(CanvasScreen)).read<UndoManager>();
    final before = ps.layersOf(id, scene, 0).map((l) => l.id).toList();

    await chooseImport(tester, l10n, 'layerImportFit');
    final placement = placementOf(tester);
    expect(placement, isNotNull);
    expect(
      find.byKey(const ValueKey('image-placement-focus-menu')),
      findsOneWidget,
    );
    expect(find.text(l10n.canvasImagePlacementTitle), findsOneWidget);
    // Nothing is written yet, and the layer dock gives the canvas its room.
    expect(ps.layersOf(id, scene, 0).map((l) => l.id), before);
    expect(find.byType(LayerPanel), findsNothing);
    // Fitted: 40×20 at 1.6 times, across the 64×48 canvas.
    expectBounds(placement!.bounds, const Rect.fromLTRB(0, 8, 64, 40));
    expectHandlesClear(tester);
    await capture(tester, '01_pc_placing');

    // Undo waits until the image is applied or cancelled.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(placementOf(tester), same(placement));
    expect(ps.layersOf(id, scene, 0).map((l) => l.id), before);

    // A corner resizes it about its middle: half the size. (The focus window
    // starts at the bottom right of the canvas, so this uses the top left.)
    await drag(tester, const [Offset(0, 8), Offset(8, 12), Offset(16, 16)]);
    expectBounds(placement.bounds, const Rect.fromLTRB(16, 16, 48, 32));
    // The image itself moves it.
    await drag(tester, const [Offset(24, 24), Offset(16, 16), Offset(8, 8)]);
    expectBounds(placement.bounds, const Rect.fromLTRB(0, 0, 32, 16));
    await capture(tester, '02_pc_resized_moved');

    // The turn handle turns it about its middle: half a turn swaps the halves.
    final centre = placement.bounds.center;
    final handle = turnHandle(tester, placement.bounds);
    final arm = handle - centre;
    Offset turned(double turn) {
      final angle = turn * 2 * math.pi;
      return centre +
          Offset(
            arm.dx * math.cos(angle) - arm.dy * math.sin(angle),
            arm.dx * math.sin(angle) + arm.dy * math.cos(angle),
          );
    }

    await drag(tester, [
      handle,
      for (var step = 1; step <= 6; step++) turned(step / 12),
    ]);
    expectBounds(placement.bounds, const Rect.fromLTRB(0, 0, 32, 16));
    await capture(tester, '03_pc_turned');

    await tester.tap(find.byKey(imagePlacementApplyKey));
    await settle(tester);
    expect(placementOf(tester), isNull);
    expect(
      find.byKey(const ValueKey('image-placement-focus-menu')),
      findsNothing,
    );
    expect(find.byType(LayerPanel), findsOneWidget);
    final after = ps.layersOf(id, scene, 0);
    expect(after, hasLength(before.length + 1));
    final added = after.singleWhere((l) => !before.contains(l.id));
    expect(added.name, 'halves');
    // Turned half a turn: blue on the left, red on the right.
    final left = pixel(ps, id, scene, added.id, 4, 8)!;
    final right = pixel(ps, id, scene, added.id, 28, 8)!;
    expect((left.alpha8, left.red8, left.blue8), (255, 0, 255));
    expect((right.alpha8, right.red8, right.blue8), (255, 255, 0));
    // Outside where it was put, nothing.
    expect(pixel(ps, id, scene, added.id, 40, 8)?.alpha8 ?? 0, 0);
    expect(pixel(ps, id, scene, added.id, 8, 30)?.alpha8 ?? 0, 0);
    await capture(tester, '04_pc_applied');

    // One undo step takes the whole import back, and redo brings it again.
    undo.undo(projectId: id);
    await settle(tester);
    expect(ps.layersOf(id, scene, 0).map((l) => l.id), before);
    undo.redo(projectId: id);
    await settle(tester);
    expect(ps.layersOf(id, scene, 0), hasLength(before.length + 1));
    expect(picker.asked, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cancel asks for another image; backing out of it, the close '
      'button and Esc leave the work as it was', (tester) async {
    final (:ps, :id, :scene, :l10n) = await openCanvas(tester, pc: true);
    final first = writeHalves('first.png');
    final second = writeHalves('second.png');
    final picker = _QueuedPicker([first, null, first, second, first, first]);
    FilePicker.platform = picker;
    final undo = tester.element(find.byType(CanvasScreen)).read<UndoManager>();
    final before = ps.layersOf(id, scene, 0).map((l) => l.id).toList();
    final undoSteps = undo.undoCount;

    // Cancel, then back out of choosing again: as before the import.
    await chooseImport(tester, l10n, 'layerImportFill');
    expect(placementOf(tester), isNotNull);
    await tester.tap(find.byKey(imagePlacementCancelKey));
    await settle(tester);
    expect(picker.asked, 2);
    expect(placementOf(tester), isNull);
    expect(
      find.byKey(const ValueKey('image-placement-focus-menu')),
      findsNothing,
    );
    expect(find.byType(LayerPanel), findsOneWidget);
    expect(ps.layersOf(id, scene, 0).map((l) => l.id), before);
    expect(undo.undoCount, undoSteps);

    // Cancel, then choose another image: it is placed the same way.
    await chooseImport(tester, l10n, 'layerImportFit');
    await tester.tap(find.byKey(imagePlacementCancelKey));
    await settle(tester);
    expect(picker.asked, 4);
    final again = placementOf(tester);
    expect(again?.name, 'second');
    expect(again?.fill, isFalse);
    expectBounds(again!.bounds, const Rect.fromLTRB(0, 8, 64, 40));
    await capture(tester, '05_pc_chosen_again');
    await tester.tap(find.byKey(imagePlacementApplyKey));
    await settle(tester);
    final after = ps.layersOf(id, scene, 0);
    expect(after, hasLength(before.length + 1));
    expect(after.where((l) => !before.contains(l.id)).single.name, 'second');
    final placed = after.map((l) => l.id).toList();

    // The window's close button: nothing is written, nothing asked again.
    await chooseImport(tester, l10n, 'layerImportFit');
    expect(placementOf(tester), isNotNull);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('image-placement-focus-menu')),
        matching: find.byTooltip(l10n.commonClose),
      ),
    );
    await settle(tester);
    expect(placementOf(tester), isNull);
    expect(picker.asked, 5);
    expect(ps.layersOf(id, scene, 0).map((l) => l.id), placed);

    // Esc: the same.
    await chooseImport(tester, l10n, 'layerImportFit');
    expect(placementOf(tester), isNotNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(placementOf(tester), isNull);
    expect(picker.asked, 6);
    expect(ps.layersOf(id, scene, 0).map((l) => l.id), placed);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a file that is not an image says so and places nothing', (
    tester,
  ) async {
    final (:ps, :id, :scene, :l10n) = await openCanvas(tester, pc: true);
    final path = '${directory.path}/broken.png';
    File(path).writeAsStringSync('not a picture');
    FilePicker.platform = _QueuedPicker([path]);
    final before = ps.layersOf(id, scene, 0).map((l) => l.id).toList();

    await chooseImport(tester, l10n, 'layerImportFit');
    expect(placementOf(tester), isNull);
    expect(find.text(l10n.canvasImagePlacementUnreadable), findsOneWidget);
    expect(ps.layersOf(id, scene, 0).map((l) => l.id), before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('on a phone the layer panel steps aside while the image is '
      'placed and comes back after Apply', (tester) async {
    final (:ps, :id, :scene, :l10n) = await openCanvas(
      tester,
      pc: false,
      size: const Size(390, 844),
    );
    FilePicker.platform = _QueuedPicker([writeHalves('phone.png')]);
    final before = ps.layersOf(id, scene, 0).length;

    final layers = find.byTooltip(l10n.toolbarLayerTooltip).first;
    await tester.ensureVisible(layers);
    await tester.tap(layers);
    await settle(tester);
    expect(find.byType(LayerPanel), findsOneWidget);

    final viewBefore = viewOf(tester).clone();
    await chooseImport(tester, l10n, 'layerImportFill');
    expect(placementOf(tester), isNotNull);
    expect(find.byType(LayerPanel), findsNothing);
    expect(
      find.byKey(const ValueKey('image-placement-focus-menu')),
      findsOneWidget,
    );
    // Filling the canvas, the corners were at the screen's edges and under
    // the window: the view steps back so every handle can be reached.
    expect(canvasViewScaleOf(viewOf(tester)), lessThan(1));
    expectHandlesClear(tester);
    await capture(tester, '06_phone_placing');

    // The image moves under a finger too.
    final placement = placementOf(tester)!;
    final start = placement.bounds;
    final from = onScreen(tester, start.center + const Offset(-20, 0));
    final gesture = await tester.startGesture(from);
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(placement.bounds.top, greaterThan(start.top));
    expect(placement.bounds.left, closeTo(start.left, 0.01));

    await tester.tap(find.byKey(imagePlacementApplyKey));
    await settle(tester);
    expect(placementOf(tester), isNull);
    expect(find.byType(LayerPanel), findsOneWidget);
    expect(ps.layersOf(id, scene, 0), hasLength(before + 1));
    // The view the image was placed with goes back to the one before it.
    expect(viewOf(tester), viewBefore);
    await capture(tester, '07_phone_applied');
    expect(tester.takeException(), isNull);
  });

  group('ImagePlacement', () {
    testWidgets('starts fitted or filling, and the sliders adjust it about '
        'its middle', (tester) async {
      final image = (await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawRect(
          const Rect.fromLTWH(0, 0, 40, 20),
          Paint()..color = const Color(0xFFFF0000),
        );
        final picture = recorder.endRecording();
        final made = await picture.toImage(40, 20);
        picture.dispose();
        return made;
      }))!;
      ImagePlacement make({required bool fill}) => ImagePlacement(
        image: image.clone(),
        name: 'red',
        sceneId: 's',
        frameIndex: 0,
        canvasWidth: 64,
        canvasHeight: 48,
        fill: fill,
      );
      final fitted = make(fill: false);
      final filled = make(fill: true);
      addTearDown(() {
        fitted.dispose();
        filled.dispose();
        image.dispose();
      });
      expectBounds(fitted.bounds, const Rect.fromLTRB(0, 8, 64, 40));
      expectBounds(filled.bounds, const Rect.fromLTRB(-16, 0, 80, 48));
      expect(fitted.contains(const Offset(32, 24)), isTrue);
      expect(fitted.contains(const Offset(32, 4)), isFalse);

      // A slider shows its change at once, and it is kept on release.
      fitted.previewAdjust(moveX: 4, moveY: -2, scale: 0.5, rotateDeg: 0);
      expectBounds(fitted.bounds, const Rect.fromLTRB(20, 14, 52, 30));
      fitted.keepAdjust();
      fitted.previewAdjust(moveX: 0, moveY: 0, scale: 1, rotateDeg: 90);
      expectBounds(fitted.bounds, const Rect.fromLTRB(28, 6, 44, 38));
      fitted.keepAdjust();

      final pixels = await tester.runAsync(fitted.render);
      int alphaAt(int x, int y) => pixels![(y * 64 + x) * 4 + 3];
      expect(pixels, hasLength(64 * 48 * 4));
      expect(alphaAt(36, 22), 255);
      expect(alphaAt(20, 22), 0);
      expect(alphaAt(36, 2), 0);
    });
  });
}
