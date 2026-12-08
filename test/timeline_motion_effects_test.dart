// 演出フィルターの動く効果（動くノイズの種類・霧・雪と花びら・光の粒・陽炎）を
// タイムラインで足して変え、保存し、書き出しとプレビューで同じ絵になることを
// 確かめる（所有者の依頼、2026-12-02「ノイズの種類を増やしたり動く霧の
// エフェクトを作ったり」）。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/engine/motion_effects_engine.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/timeline_frame_renderer.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/effect_filter_instance.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

const _moving = [
  EffectFilterInstance(
    id: 'glitch',
    type: EffectFilterType.animatedNoise,
    startFrame: 0,
    endFrame: 5,
    param1: 9,
    param2: 80,
    param3: 3,
    param4: 4,
  ),
  EffectFilterInstance(
    id: 'fog',
    type: EffectFilterType.fog,
    startFrame: 0,
    endFrame: 5,
    param1: 60,
    param2: 40,
    param3: 30,
    param4: -35,
    param5: 70,
    fadeColor: Color(0xFFDDE4EE),
  ),
  EffectFilterInstance(
    id: 'petals',
    type: EffectFilterType.snow,
    startFrame: 0,
    endFrame: 5,
    param1: 12,
    param2: 9,
    param3: 5,
    param4: 20,
    param5: 1,
    fadeColor: Color(0xFFF7B6C8),
  ),
  EffectFilterInstance(
    id: 'sparkle',
    type: EffectFilterType.sparkle,
    startFrame: 0,
    endFrame: 5,
    param1: 9,
    param2: 50,
    param3: 10,
    param4: 80,
    fadeColor: Color(0xFFFFE7A0),
  ),
  EffectFilterInstance(
    id: 'haze',
    type: EffectFilterType.heatHaze,
    startFrame: 0,
    endFrame: 5,
    param1: 70,
    param2: 50,
    param3: 60,
    param4: 60,
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the preview shows the export’s frame with the moving effects',
    () async {
      const width = 192;
      const height = 120;
      final tiles = TileManager(canvasWidth: width, canvasHeight: height);
      addTearDown(tiles.dispose);
      const layer = Layer(id: 'Ink', name: 'Ink', type: LayerType.normal);
      for (var frame = 0; frame < 3; frame++) {
        final tile = tiles.getOrCreateTile(
          frameLayerKey('S', frame, layer.id),
          0,
          0,
        );
        for (var i = 0; i < tile.length; i += 4) {
          final p = i ~/ 4;
          if ((p ~/ 256 + frame * 7) % 9 < 4) {
            tile[i] = 40;
            tile[i + 1] = 60;
            tile[i + 2] = 120;
            tile[i + 3] = 255;
          }
        }
      }
      final renderer = TimelineFrameRenderer();
      TimelineFrameRequest request(int frame, List<EffectFilterInstance> e) =>
          TimelineFrameRequest(
            tileManager: tiles,
            layers: const [layer],
            keyOf: (l) => frameLayerKey('S', frame, l.id),
            frameIndex: frame,
            drawingWidth: width,
            drawingHeight: height,
            outputWidth: width,
            outputHeight: height,
            backgroundColor: 0xFF223355,
            effectFilters: e,
          );
      Future<Uint8List> previewBytes(TimelineFrameRequest r) async {
        final image = await renderer.renderImage(r);
        try {
          final data = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          return data!.buffer.asUint8List();
        } finally {
          image.dispose();
        }
      }

      for (final effect in _moving) {
        var changed = false;
        for (var frame = 0; frame < 3; frame++) {
          final exported = await renderer.renderRgba(request(frame, [effect]));
          final shown = await previewBytes(request(frame, [effect]));
          expect(shown, exported, reason: '${effect.id} frame $frame');
          final plain = await renderer.renderRgba(request(frame, const []));
          if (!listEquals(exported, plain)) changed = true;
        }
        // (The glitch keeps some frames calm, so not every frame changes.)
        expect(changed, isTrue, reason: '${effect.id} changes the frames');
      }
      // All of them at once, in the timeline order.
      expect(
        await previewBytes(request(2, _moving)),
        await renderer.renderRgba(request(2, _moving)),
      );
    },
  );

  test('the moving effects and their kinds are saved with the scene', () async {
    final dir = await Directory.systemTemp.createTemp('niarim-motion-');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final now = DateTime.utc(2026, 12, 2);
    final project = Project(
      id: 'motion',
      name: 'Motion',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      createdAt: now,
      updatedAt: now,
      totalWorkSeconds: 0,
    );
    final scene = Scene(
      id: 'Scene0001',
      index: 0,
      frames: const [Frame(index: 0, layers: [])],
      effectFilters: _moving,
    );
    final path = '${dir.path}/motion.niapro';
    await NiaproSerializer.saveToPath(
      filePath: path,
      project: project,
      scenes: [scene],
      tileManager: TileManager(canvasWidth: 4, canvasHeight: 4),
    );
    final loaded = {
      for (final e in (await NiaproSerializer.load(
        path,
      )).scenes.single.effectFilters)
        e.id: e,
    };
    for (final e in _moving) {
      final back = loaded[e.id]!;
      expect(back.type, e.type);
      expect(
        [back.param1, back.param2, back.param3, back.param4, back.param5],
        [e.param1, e.param2, e.param3, e.param4, e.param5],
      );
      expect(back.fadeColor, e.fadeColor);
      // The same effect draws the same picture after loading.
      final picture = Uint8List(32 * 24 * 4)..fillRange(0, 32 * 24 * 4, 200);
      expect(
        FilterEngine().applyEffectFilters(picture, 32, 24, [back], 3),
        FilterEngine().applyEffectFilters(Uint8List.fromList(picture), 32, 24, [
          e,
        ], 3),
      );
    }
  });

  testWidgets('the timeline adds the moving effects and switches their kinds', (
    tester,
  ) async {
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    SharedPreferences.setMockInitialValues({
      // 初回起動チュートリアル（AppTutorial、barrierDismissible: false）
      // が出たままだと、タイムラインの「演出フィルター」ボタンが幕の下に
      // なり、触れるものが無くなる。初回起動ではないことにする。
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final temp = Directory.systemTemp.createTempSync('niarim_motion_timeline');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (_) async => temp.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, null);
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> settle({int rounds = 6}) async {
      for (var i = 0; i < rounds; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump();
      }
    }

    appRouter.go('/home');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await settle();
    final projects = tester
        .element(find.byType(MaterialApp).first)
        .read<ProjectService>();
    final project = (await tester.runAsync(
      () => projects.createProject(
        name: 'motion-timeline',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      ),
    ))!;
    final sceneId = projects.scenesOf(project.id).first.id;
    appRouter.go('/timeline/${project.id}');
    await settle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold).last),
    )!;
    List<EffectFilterInstance> effects() =>
        projects.effectFiltersOf(project.id, sceneId);

    // 同じ tooltip のボタンは PC 用のツールバーにもあり、先頭のものは
    // 隠れた方（当たらない）。触れるものを押す。
    await tester.tap(
      find.byTooltip(l10n.timelineEffectFilterLabel).hitTestable().first,
    );
    await settle(rounds: 3);

    Future<void> add(String name) async {
      await tester.tap(find.widgetWithText(FilledButton, l10n.commonAdd));
      await settle(rounds: 3);
      final dialog = find.widgetWithText(
        AlertDialog,
        l10n.timelineAddFilterDialogTitle,
      );
      final option = find.descendant(
        of: dialog,
        matching: find.widgetWithText(ListTile, name),
      );
      await tester.scrollUntilVisible(
        option,
        200,
        scrollable: find.descendant(
          of: dialog,
          matching: find.byType(Scrollable),
        ),
      );
      // 一覧の下の端は前の追加の知らせ（トースト）に重なることがあるので、
      // 選ぶ行を一覧の上の方へ送ってから押す。
      await Scrollable.ensureVisible(tester.element(option), alignment: 0.2);
      await tester.pump();
      await tester.tap(option);
      await settle(rounds: 3);
    }

    // Each new effect starts with its own settings.
    // (The noise first: its row stays at the top of the list.)
    for (final (name, type) in [
      (l10n.timelineEffectTypeAnimatedNoise, EffectFilterType.animatedNoise),
      (l10n.timelineEffectTypeFog, EffectFilterType.fog),
      (l10n.timelineEffectTypeSnow, EffectFilterType.snow),
      (l10n.timelineEffectTypeSparkle, EffectFilterType.sparkle),
      (l10n.timelineEffectTypeHeatHaze, EffectFilterType.heatHaze),
      (l10n.timelineFadeFromColor, EffectFilterType.fadeIn),
      (l10n.timelineFadeToColor, EffectFilterType.fadeOut),
    ]) {
      await add(name);
      expect(effects().last.type, type);
    }
    final byType = {for (final e in effects()) e.type: e};
    expect(byType[EffectFilterType.fadeIn]!.param1, 12);
    expect(byType[EffectFilterType.fadeOut]!.param1, 12);
    expect(byType[EffectFilterType.fadeIn]!.fadeColor, const Color(0xFF000000));
    expect(
      byType[EffectFilterType.fadeOut]!.fadeColor,
      const Color(0xFF000000),
    );
    expect(byType[EffectFilterType.fog]!.param1, 45);
    expect(byType[EffectFilterType.fog]!.param5, 40);
    expect(byType[EffectFilterType.snow]!.param3, 4);
    expect(
      FallingKind.fromParam(byType[EffectFilterType.snow]!.param5),
      FallingKind.snow,
    );
    expect(byType[EffectFilterType.sparkle]!.param4, 60);
    expect(byType[EffectFilterType.heatHaze]!.param4, 100);
    expect(
      AnimatedNoiseKind.fromParam(
        byType[EffectFilterType.animatedNoise]!.param4,
      ),
      AnimatedNoiseKind.filmGrain,
    );

    // The sheet opens at 0.45 of a 360x760 screen, so only the first
    // rows are built: ensureVisible throws "No element" for rows below
    // the fold. Scroll the sheet's list until the row exists instead.
    Future<void> scrollToEffect(Finder finder) async {
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pump();
    }

    // The noise's kind: open its settings and choose the old film.
    final noiseRow = find.widgetWithText(
      ExpansionTile,
      l10n.timelineEffectTypeAnimatedNoise,
    );
    await scrollToEffect(noiseRow);
    await tester.pump();
    await tester.tap(
      find
          .descendant(
            of: noiseRow,
            matching: find.text(l10n.timelineEffectTypeAnimatedNoise),
          )
          .first,
    );
    await settle(rounds: 3);
    final oldFilm = find.byKey(const ValueKey('effectKind.oldFilm'));
    await scrollToEffect(oldFilm);
    await tester.pump();
    expect(find.text(l10n.timelineEffectNoiseHintFilmGrain), findsOneWidget);
    await tester.tap(oldFilm);
    await settle(rounds: 2);
    EffectFilterInstance noise() =>
        effects().firstWhere((e) => e.type == EffectFilterType.animatedNoise);
    expect(
      AnimatedNoiseKind.fromParam(noise().param4),
      AnimatedNoiseKind.oldFilm,
    );
    expect(find.text(l10n.timelineEffectNoiseHintOldFilm), findsOneWidget);

    // Fade-in and fade-out are separate effects. Each exposes a dedicated
    // frame-length slider and a colour swatch, without the old direction chips.
    final fadeInRow = find.widgetWithText(
      ExpansionTile,
      l10n.timelineFadeFromColor,
    );
    // The list builds only the rows near the screen: the opened noise row
    // pushes the fade rows below it out of the built range.
    // (Take the list now: the noise row leaves it while scrolling.)
    final list = tester.element(
      find.ancestor(of: noiseRow, matching: find.byType(Scrollable)).first,
    );
    await tester.scrollUntilVisible(
      fadeInRow,
      200,
      scrollable: find.byElementPredicate((element) => element == list),
    );
    await tester.pump();
    await tester.tap(
      find
          .descendant(
            of: fadeInRow,
            matching: find.text(l10n.timelineFadeFromColor),
          )
          .first,
    );
    await settle(rounds: 3);
    expect(find.text(l10n.timelineEffectFadeLengthLabel), findsOneWidget);
    expect(
      find.byKey(
        ValueKey('fadeColorSwatch-${byType[EffectFilterType.fadeIn]!.id}'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('fadeDirection-in')), findsNothing);

    expect(tester.takeException(), isNull);
  });
}
