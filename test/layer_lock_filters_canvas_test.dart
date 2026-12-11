import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

/// キャンバスの画面で、フィルターと明度で透過がレイヤーのロックを守る
/// （サービスの決まりは`layer_lock_filters_test`）。
///
/// * 不透明度ロックのレイヤーにガウスぼかしを適用すると、四角の外の透明な所へ
///   広がらず、四角の中の色だけが混ざる（以前は外へ広がった）。
/// * レイヤーの三点メニューの「明度で透過」は、ロックしたレイヤーでは
///   ロックの知らせ、不透明度ロックのレイヤーでは不透明度ロックの知らせを
///   出し、絵を変えない（以前はどちらも絵を変えた）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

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

  const width = 64;
  const height = 48;

  /// The canvas of a new 64×48 work in the PC workspace (1440×900), with a
  /// red and blue square on the current layer.
  Future<({ProjectService ps, String id, String scene, String layer})>
  openCanvas(WidgetTester tester) async {
    tempDir = Directory.systemTemp.createTempSync('niarim_lock_filters_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 1,
    });
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settle(tester, 4);
    final ps = tester.element(find.byType(HomeScreen)).read<ProjectService>();
    final project = (await tester.runAsync(
      () => ps.createProject(
        name: 'locks',
        fps: 4,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: width,
        exportHeight: height,
      ),
    ))!;
    appRouter.push('/canvas/${project.id}');
    await settle(tester, 12);
    final scene = ps.scenesOf(project.id).first.id;
    final layer = tester
        .widget<CanvasArea>(find.byType(CanvasArea))
        .currentLayerId!;
    final picture = Uint8List(width * height * 4);
    for (var y = 12; y < 36; y++) {
      for (var x = 16; x < 48; x++) {
        final i = (y * width + x) * 4;
        picture[x < 32 ? i : i + 2] = 230;
        picture[i + 3] = 255;
      }
    }
    ps.replaceLayerPixels(
      projectId: project.id,
      sceneId: scene,
      frameIndex: 0,
      layerId: layer,
      pixels: picture,
    );
    await settle(tester, 2);
    return (ps: ps, id: project.id, scene: scene, layer: layer);
  }

  Future<Uint8List> pixelsOf(
    WidgetTester tester,
    ProjectService ps,
    String id,
    String scene,
    String layer,
  ) async {
    final key = ps.tileKeyFor(id, scene, 0, layer);
    return (await tester.runAsync(
      () => ps.tileManagerOf(id).readLayerPixels(key),
    ))!;
  }

  void lock(
    ProjectService ps,
    String id,
    String scene,
    String layer, {
    bool locked = false,
    bool opacity = false,
  }) {
    final current = ps.layersOf(id, scene, 0).singleWhere((l) => l.id == layer);
    ps.updateLayer(
      projectId: id,
      sceneId: scene,
      frameIndex: 0,
      layer: current.copyWith(isLocked: locked, opacityLocked: opacity),
      recordUndo: false,
    );
  }

  testWidgets('a blur applied to an opacity-locked layer stays inside its '
      'opaque pixels', (tester) async {
    final (:ps, :id, :scene, :layer) = await openCanvas(tester);
    lock(ps, id, scene, layer, opacity: true);
    final before = await pixelsOf(tester, ps, id, scene, layer);

    final l10n = AppLocalizations.of(tester.element(find.byType(CanvasArea)))!;
    await tester.tap(find.byIcon(Icons.settings).first);
    await settle(tester, 3);
    final filterItem = find.byKey(const ValueKey('canvasEditMenuFilter'));
    await tester.scrollUntilVisible(
      filterItem,
      200,
      scrollable: find
          .ancestor(of: filterItem, matching: find.byType(Scrollable))
          .first,
    );
    await settle(tester, 2);
    await tester.tap(filterItem);
    await settle(tester, 4);
    final grid = find.byKey(const ValueKey('filter-tile-grid'));
    final tile = find.descendant(
      of: grid,
      matching: find.text(l10n.filterNameGaussianBlur),
    );
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.descendant(of: grid, matching: find.byType(Scrollable)),
    );
    await tester.ensureVisible(tile);
    await tester.pump();
    await tester.tap(tile, warnIfMissed: false);
    await settle(tester, 6);
    final filters = tester
        .element(find.byType(FilterPanel))
        .read<FilterService>();
    expect(filters.currentFilter, isNotNull, reason: 'the blur is open');
    final apply = find.byKey(const ValueKey('filter-apply-button'));
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await settle(tester, 12);

    final after = await pixelsOf(tester, ps, id, scene, layer);
    var colourChanged = 0;
    for (var i = 0; i < after.length; i += 4) {
      expect(
        after[i + 3],
        before[i + 3],
        reason: 'the opacity of pixel ${i ~/ 4} changed',
      );
      if (after[i] != before[i]) colourChanged++;
    }
    expect(colourChanged, greaterThan(0), reason: 'the blur was not applied');
    expect(tester.takeException(), isNull);
  });

  for (final opacity in [false, true]) {
    testWidgets('Transparency from Brightness on a '
        '${opacity ? 'opacity-locked' : 'locked'} layer says why and leaves '
        'the picture', (tester) async {
      final (:ps, :id, :scene, :layer) = await openCanvas(tester);
      lock(ps, id, scene, layer, locked: !opacity, opacity: opacity);
      final before = await pixelsOf(tester, ps, id, scene, layer);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(CanvasArea)),
      )!;
      final menu = find.byKey(ValueKey('canvasLayerMenu_$layer'));
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await settle(tester, 3);
      final colour = find.text(l10n.layerPanelBrightnessToAlphaColorButton);
      await tester.ensureVisible(colour);
      await tester.pump();
      await tester.tap(colour);
      await settle(tester, 6);
      expect(
        find.text(
          opacity
              ? l10n.layerPanelBrightnessToAlphaOpacityLocked
              : l10n.canvasLayerLockedNotice,
        ),
        findsOneWidget,
      );
      expect(
        await pixelsOf(tester, ps, id, scene, layer),
        orderedEquals(before),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
