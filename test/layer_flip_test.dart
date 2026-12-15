import 'helpers/project_storage.dart';

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

// Not a multiple of the tile size, so the mirror crosses tile edges and the
// last tiles are partly outside the canvas.
const _w = 300;
const _h = 200;

/// レイヤーの︙の「左右反転」「上下反転」（所有者の依頼、2026-12-04「実際に
/// 反転するのはレイヤーパレット内とかでいい」）：今のコマのそのレイヤーの絵を
/// キャンバスの真ん中で鏡に映し、1手で取り消せる。
void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// A pattern with opaque, half-transparent and empty pixels, in valid
  /// premultiplied form (no channel above alpha), different everywhere.
  Uint8List pattern() {
    final rgba = Uint8List(_w * _h * 4);
    for (var y = 0; y < _h; y++) {
      for (var x = 0; x < _w; x++) {
        final i = (y * _w + x) * 4;
        if ((x + y) % 7 == 0) continue; // transparent
        final a = (x * 3 + y) % 5 == 0 ? 128 : 255;
        rgba[i] = (x * 255 ~/ _w) * a ~/ 255;
        rgba[i + 1] = (y * 255 ~/ _h) * a ~/ 255;
        rgba[i + 2] = ((x ^ y) & 0xFF) * a ~/ 255;
        rgba[i + 3] = a;
      }
    }
    return rgba;
  }

  Uint8List mirrored(Uint8List rgba, {required bool horizontal}) {
    final out = Uint8List(rgba.length);
    for (var y = 0; y < _h; y++) {
      for (var x = 0; x < _w; x++) {
        final sx = horizontal ? _w - 1 - x : x;
        final sy = horizontal ? y : _h - 1 - y;
        final from = (sy * _w + sx) * 4;
        out.setRange((y * _w + x) * 4, (y * _w + x) * 4 + 4, rgba, from);
      }
    }
    return out;
  }

  Uint8List layerBytes(TileManager tm, String key) {
    final out = Uint8List(_w * _h * 4);
    const size = TileManager.tileSize;
    for (var ty = 0; ty * size < _h; ty++) {
      for (var tx = 0; tx * size < _w; tx++) {
        final tile = tm.getTile(key, tx, ty);
        if (tile == null) continue;
        for (var y = ty * size; y < _h && y < (ty + 1) * size; y++) {
          final x1 = (tx + 1) * size < _w ? (tx + 1) * size : _w;
          final row = (y - ty * size) * size * 4;
          out.setRange((y * _w + tx * size) * 4, (y * _w + x1) * 4, tile, row);
        }
      }
    }
    return out;
  }

  Future<
    ({
      ProjectService projects,
      app_undo.UndoManager undo,
      String projectId,
      String sceneId,
      Layer layer,
      String key,
      TileManager tm,
    })
  >
  setUpProject(WidgetTester tester) async {
    final projects = ProjectService();
    final undo = app_undo.UndoManager();
    projects.setUndoManager(undo);
    final p = (await tester.runAsync(
      () => projects.createProject(
        name: 'layer-flip',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _w,
        exportHeight: _h,
      ),
    ))!;
    final scene = projects.scenesOf(p.id).first;
    final layer = projects.layersOf(p.id, scene.id, 0).first;
    final key = projects.tileKeyFor(p.id, scene.id, 0, layer.id);
    final tm = projects.tileManagerOf(p.id);
    tm.replaceLayerPixels(key, pattern());
    tm.consumeMakingDirtyTiles();
    return (
      projects: projects,
      undo: undo,
      projectId: p.id,
      sceneId: scene.id,
      layer: layer,
      key: key,
      tm: tm,
    );
  }

  bool flip(
    ({
      ProjectService projects,
      app_undo.UndoManager undo,
      String projectId,
      String sceneId,
      Layer layer,
      String key,
      TileManager tm,
    })
    s, {
    required bool horizontal,
    String? layerId,
  }) => s.projects.flipLayerPixels(
    projectId: s.projectId,
    sceneId: s.sceneId,
    frameIndex: 0,
    layerId: layerId ?? s.layer.id,
    horizontal: horizontal,
  );

  testWidgets('mirrors the layer exactly, as one undo step', (tester) async {
    final s = await setUpProject(tester);
    final original = pattern();
    final contentChanges = <String>[];
    void onContent(String layerId) => contentChanges.add(layerId);
    s.tm.addLayerContentListener(onContent);
    addTearDown(() => s.tm.removeLayerContentListener(onContent));

    expect(flip(s, horizontal: true), isTrue);
    expect(
      layerBytes(s.tm, s.key),
      mirrored(original, horizontal: true),
      reason: 'left and right swap around the middle of the canvas',
    );
    expect(contentChanges, contains(s.key), reason: 'the canvas redraws');
    expect(
      s.tm.consumeMakingDirtyTiles(),
      isNotEmpty,
      reason: 'the making recorder and autosave see the changed tiles',
    );
    expect(s.undo.canUndo, isTrue);

    s.undo.undo();
    expect(layerBytes(s.tm, s.key), original, reason: 'one undo restores it');
    expect(s.undo.canUndo, isFalse, reason: 'it was a single step');
    s.undo.redo();
    expect(layerBytes(s.tm, s.key), mirrored(original, horizontal: true));
    s.undo.undo();

    expect(flip(s, horizontal: false), isTrue);
    expect(layerBytes(s.tm, s.key), mirrored(original, horizontal: false));
    // Both ways is a half turn; twice the same way is the original.
    expect(flip(s, horizontal: true), isTrue);
    expect(
      layerBytes(s.tm, s.key),
      mirrored(mirrored(original, horizontal: false), horizontal: true),
    );
    expect(flip(s, horizontal: true), isTrue);
    expect(flip(s, horizontal: false), isTrue);
    expect(layerBytes(s.tm, s.key), original);
  });

  testWidgets('a locked layer is refused, an opacity-locked one flips', (
    tester,
  ) async {
    final s = await setUpProject(tester);
    final original = pattern();
    s.projects.updateLayer(
      projectId: s.projectId,
      sceneId: s.sceneId,
      frameIndex: 0,
      layer: s.layer.copyWith(isLocked: true),
      recordUndo: false,
    );
    expect(
      () => flip(s, horizontal: true),
      throwsA(isA<LayerLockedException>()),
    );
    expect(layerBytes(s.tm, s.key), original);
    expect(s.undo.canUndo, isFalse);

    // Opacity lock keeps painting inside what is drawn; a flip moves what is
    // drawn (like the move tool), so it is not clipped to the old shape.
    s.projects.updateLayer(
      projectId: s.projectId,
      sceneId: s.sceneId,
      frameIndex: 0,
      layer: s.layer.copyWith(isLocked: false, opacityLocked: true),
      recordUndo: false,
    );
    expect(flip(s, horizontal: false), isTrue);
    expect(layerBytes(s.tm, s.key), mirrored(original, horizontal: false));
  });

  testWidgets('layers drawn from their own data are not flipped', (
    tester,
  ) async {
    final s = await setUpProject(tester);
    final text = s.projects.addTextLayer(
      projectId: s.projectId,
      sceneId: s.sceneId,
      frameIndex: 0,
      text: 'A',
      position: const Offset(10, 10),
      nameFor: (n) => 'text $n',
    );
    expect(flip(s, horizontal: true, layerId: text.id), isFalse);
    expect(flip(s, horizontal: true, layerId: 'no-such-layer'), isFalse);
    for (final type in LayerType.values) {
      final flippable = ProjectService.canFlipLayerPixels(type);
      final ownData =
          type == LayerType.folder ||
          type == LayerType.nullObject ||
          type == LayerType.text ||
          type == LayerType.watermark ||
          isTimelineMaterialLayerType(type);
      expect(flippable, !ownData, reason: '$type');
    }
    expect(ProjectService.canFlipLayerPixels(LayerType.normal), isTrue);
  });

  for (final (locale, scale) in [
    ('ja', 1.0),
    ('ja', 2.0),
    ('fr', 1.0),
    ('fr', 2.0),
    ('ko', 1.0),
    ('ko', 2.0),
  ]) {
    testWidgets('the layer menu flips the layer ($locale, text x$scale)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'language': locale});
      tester.view.physicalSize = const Size(1080, 2280);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadAppFonts(tester);

      final providers = (await tester.runAsync(buildAppProviders))!;
      final shot = GlobalKey();
      Widget app(Widget body) => MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            theme: context.watch<ThemeService>().themeData,
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => RepaintBoundary(
              key: shot,
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
            ),
            home: Scaffold(body: body),
          ),
        ),
      );
      await tester.pumpWidget(app(const SizedBox()));
      await tester.pumpAndSettle();
      final service = tester
          .element(find.byType(Scaffold))
          .read<ProjectService>();
      final project = (await tester.runAsync(
        () => service.createProject(
          name: 'layer-flip-menu',
          fps: 12,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: _w,
          exportHeight: _h,
        ),
      ))!;
      final sceneId = service.scenesOf(project.id).first.id;
      final layer = service.layersOf(project.id, sceneId, 0).first;
      final key = service.tileKeyFor(project.id, sceneId, 0, layer.id);
      final tm = service.tileManagerOf(project.id);
      tm.replaceLayerPixels(key, pattern());
      final text = service.addTextLayer(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: 0,
        text: 'A',
        position: const Offset(10, 10),
        nameFor: (n) => 'text $n',
      );

      await tester.pumpWidget(
        app(
          SizedBox(
            width: 360,
            height: 700,
            child: LayerPanel(
              onClose: () {},
              projectId: project.id,
              sceneId: sceneId,
              frameIndex: 0,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> openMenu(String layerId) async {
        final menu = find.byKey(ValueKey('canvasLayerMenu_$layerId'));
        await tester.ensureVisible(menu);
        await tester.tap(menu);
        await tester.pumpAndSettle();
      }

      Future<void> capture(String name) async {
        final dir = Directory('build/layer-flip')..createSync(recursive: true);
        await tester.runAsync(() async {
          final render =
              shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: 1);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File(
            '${dir.path}/$name.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
        });
      }

      const flipH = ValueKey('layerOptionsFlipHorizontal');
      const flipV = ValueKey('layerOptionsFlipVertical');
      final tag = '${locale}_x${scale.toStringAsFixed(0)}';

      // A text layer has no flip items.
      await openMenu(text.id);
      expect(find.byKey(flipH), findsNothing);
      expect(find.byKey(flipV), findsNothing);
      Navigator.of(tester.element(find.byType(BottomSheet).last)).pop();
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);

      await openMenu(layer.id);
      await tester.ensureVisible(find.byKey(flipH));
      await tester.pumpAndSettle();
      expect(find.byKey(flipH), findsOneWidget);
      expect(find.byKey(flipV), findsOneWidget);
      for (final item in [flipH, flipV]) {
        final size = tester.getSize(find.byKey(item));
        expect(size.width, greaterThan(200));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);
      await capture('layer_menu_$tag');

      await tester.tap(find.byKey(flipH));
      await tester.pumpAndSettle();
      expect(
        layerBytes(tm, key),
        mirrored(pattern(), horizontal: true),
        reason: 'the menu flips the layer',
      );

      // A locked layer says so and stays as it is.
      service.updateLayer(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: 0,
        layer: service
            .layersOf(project.id, sceneId, 0)
            .firstWhere((l) => l.id == layer.id)
            .copyWith(isLocked: true),
        recordUndo: false,
      );
      await tester.pumpAndSettle();
      await openMenu(layer.id);
      await tester.ensureVisible(find.byKey(flipV));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(flipV));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SnackBar), findsOneWidget);
      expect(layerBytes(tm, key), mirrored(pattern(), horizontal: true));
      await capture('layer_locked_notice_$tag');
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });
  }
}
