import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/autofill_engine.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/screens/timeline/widgets/autofill_run_dialog.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

/// The timeline's 自動塗り実行 dialog: 現在のフレームのみ first, and a range
/// of the current scene's frames (numbered from 1 as the timeline shows
/// them) chosen with two number fields. The range last
/// chosen is remembered for each project and fitted into the scene.
void main() {
  final l10n = lookupAppLocalizations(const Locale('ja'));

  /// Opens the dialog for a scene of [frames] frames and returns what it
  /// closes with (set when it closes).
  Future<AutofillRunChoice? Function()> open(
    WidgetTester tester, {
    int frames = 24,
    (int, int)? remembered,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AutofillRunChoice? choice;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  choice = await showDialog<AutofillRunChoice>(
                    context: context,
                    builder: (_) => AutofillRunDialog(
                      frameCount: frames,
                      rememberedRange: remembered,
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return () => choice;
  }

  Future<void> chooseRange(WidgetTester tester) async {
    final range = find.byKey(const ValueKey('autofillScopeFrameRange'));
    await tester.ensureVisible(range);
    await tester.tap(range);
    await tester.pumpAndSettle();
  }

  String field(WidgetTester tester, String key) =>
      tester.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;

  Future<void> type(WidgetTester tester, String key, String text) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
    await tester.enterText(finder, text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  Future<void> run(WidgetTester tester) async {
    await tester.tap(
      find.widgetWithText(FilledButton, l10n.layerPanelExecuteButton),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the current frame is chosen first; the range shows on demand', (
    tester,
  ) async {
    final result = await open(tester);
    expect(find.byKey(const ValueKey('autofillRangeFirst')), findsNothing);
    expect(find.text(l10n.timelineAutofillScopeFrameRange), findsOneWidget);
    await run(tester);
    expect(result()!.scope, AutofillRunScope.currentFrame);
    expect(result()!.mode, AutofillMode.repaint);
  });

  testWidgets('smart fill can be chosen and hides the classic modes', (
    tester,
  ) async {
    final result = await open(tester);
    expect(find.text(l10n.smartAutofillMethodTitle), findsOneWidget);
    expect(find.text(l10n.layerPanelAutofillRepaintTitle), findsOneWidget);
    await tester.tap(find.text(l10n.smartAutofillMethodTitle));
    await tester.pumpAndSettle();
    expect(find.text(l10n.layerPanelAutofillRepaintTitle), findsNothing);
    await run(tester);
    expect(result()!.method, AutofillRunMethod.smart);
    expect(result()!.scope, AutofillRunScope.currentFrame);
  });

  testWidgets('the range starts from the whole scene and returns the frames', (
    tester,
  ) async {
    final result = await open(tester);
    await chooseRange(tester);
    expect(field(tester, 'autofillRangeFirst'), '1');
    expect(field(tester, 'autofillRangeLast'), '24');
    expect(find.text(l10n.timelineAutofillRangeHint(24)), findsOneWidget);
    await type(tester, 'autofillRangeFirst', '5');
    await type(tester, 'autofillRangeLast', '12');
    // The range is chosen with the two fields only (no slider).
    expect(find.byType(RangeSlider), findsNothing);
    expect(find.byType(Slider), findsNothing);
    await run(tester);
    expect(result()!.scope, AutofillRunScope.frameRange);
    expect((result()!.firstFrame, result()!.lastFrame), (5, 12));
  });

  testWidgets('typed frames are kept inside the scene and in order', (
    tester,
  ) async {
    final result = await open(tester);
    await chooseRange(tester);
    // Past the scene: back to its last frame, and the end follows the start.
    await type(tester, 'autofillRangeLast', '10');
    await type(tester, 'autofillRangeFirst', '99');
    expect(field(tester, 'autofillRangeFirst'), '24');
    expect(field(tester, 'autofillRangeLast'), '24');
    // An end before the start takes the start with it.
    await type(tester, 'autofillRangeLast', '3');
    expect(field(tester, 'autofillRangeFirst'), '3');
    expect(field(tester, 'autofillRangeLast'), '3');
    // 0 is no frame: the first one.
    await type(tester, 'autofillRangeFirst', '0');
    expect(field(tester, 'autofillRangeFirst'), '1');
    // Only digits can be typed.
    await type(tester, 'autofillRangeLast', '7a-');
    expect(field(tester, 'autofillRangeLast'), '7');
    // A number typed without Enter is taken when the dialog runs.
    final last = find.byKey(const ValueKey('autofillRangeLast'));
    await tester.enterText(last, '9');
    await tester.pump();
    await run(tester);
    expect((result()!.firstFrame, result()!.lastFrame), (1, 9));
  });

  testWidgets('a remembered range is fitted into the scene', (tester) async {
    final result = await open(tester, frames: 10, remembered: (6, 40));
    await chooseRange(tester);
    expect(field(tester, 'autofillRangeFirst'), '6');
    expect(field(tester, 'autofillRangeLast'), '10');
    await run(tester);
    expect((result()!.firstFrame, result()!.lastFrame), (6, 10));
  });

  testWidgets('a one-frame scene ranges from 1 to 1', (tester) async {
    await open(tester, frames: 1, remembered: (3, 5));
    await chooseRange(tester);
    expect(field(tester, 'autofillRangeFirst'), '1');
    expect(field(tester, 'autofillRangeLast'), '1');
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (const Size(360, 740), 2.0),
    (const Size(320, 640), 1.0),
  ]) {
    testWidgets('fits ${size.width.round()} px at ${scale}x text', (
      tester,
    ) async {
      await open(tester, size: size, textScale: scale);
      await chooseRange(tester);
      expect(tester.takeException(), isNull);
      for (final key in [
        'autofillRangeFirst',
        'autofillRangeLast',
        'autofillRangeHint',
      ]) {
        final finder = find.byKey(ValueKey(key));
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        final rect = tester.getRect(finder);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(size.width));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the timeline runs auto-fill on the range and remembers it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 0,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final directory = Directory.systemTemp.createTempSync('autofill-range-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final root = tester.element(find.byType(MaterialApp).first);
    final projects = root.read<ProjectService>();
    final presets = root.read<AutofillPresetService>();
    final settings = root.read<SettingsService>();
    await tester.runAsync(
      () => presets.addPreset(
        const AutofillPreset(
          id: 'range-preset',
          name: 'Range preset',
          parts: [
            AutofillPart(id: 'range-part', name: 'Fill', color: 0xFF12AB34),
          ],
        ),
      ),
    );
    final created = await tester.runAsync(
      () => projects.createProject(
        name: 'range',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 16,
        exportHeight: 16,
      ),
    );
    final id = created!.id;
    final scene = projects.scenesOf(id).single.id;
    for (var frame = 0; frame < 4; frame++) {
      final lineart = Uint8List(16 * 16 * 4);
      for (var y = 2; y <= 13; y++) {
        for (var x = 2; x <= 13; x++) {
          if (x == 2 || x == 13 || y == 2 || y == 13) {
            lineart[(y * 16 + x) * 4 + 3] = 255;
          }
        }
      }
      final layer = projects.addLayer(
        projectId: id,
        sceneId: scene,
        frameIndex: frame,
        type: LayerType.autoFillLineart,
        name: 'Line art',
      );
      projects.assignAutofillPart(
        projectId: id,
        sceneId: scene,
        frameIndex: frame,
        lineartLayerId: layer.id,
        partId: 'range-part',
        lineartName: 'Fill',
        fillName: 'Fill',
      );
      projects
          .tileManagerOf(id)
          .replaceLayerPixels(frameLayerKey(scene, frame, layer.id), lineart);
    }
    appRouter.go('/timeline/$id');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(TimelineScreen), findsOneWidget);

    Future<void> openDialog() async {
      await tester.tap(find.byIcon(Icons.more_vert).hitTestable().first);
      await pumpRealAsync(tester, const Duration(milliseconds: 400));
      await tester.tap(find.text(l10n.layerPanelMenuRunAutofill).hitTestable());
      await pumpRealAsync(tester, const Duration(milliseconds: 400));
    }

    await openDialog();
    await chooseRange(tester);
    await type(tester, 'autofillRangeFirst', '2');
    await type(tester, 'autofillRangeLast', '3');
    await tester.tap(
      find.widgetWithText(FilledButton, l10n.layerPanelExecuteButton),
    );
    await tester.pump();
    final done = find.text(l10n.timelineAutofillCompleteSnackbar(2));
    for (var i = 0; done.evaluate().isEmpty && i < 120; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 50));
    }
    expect(done, findsOneWidget);
    expect(
      [
        for (var frame = 0; frame < 4; frame++)
          projects
              .layersOf(id, scene, frame)
              .any((l) => l.type == LayerType.autoFill),
      ],
      [false, true, true, false],
    );
    expect(settings.autofillFrameRangeOf(id), (2, 3));
    final saved = (await tester.runAsync(SharedPreferences.getInstance))!;
    expect(saved.getString('autofill_frame_ranges_v1'), contains(id));

    // Opened again, the dialog starts from the range chosen last time.
    await pumpRealAsync(tester, const Duration(seconds: 5));
    await openDialog();
    await chooseRange(tester);
    expect(field(tester, 'autofillRangeFirst'), '2');
    expect(field(tester, 'autofillRangeLast'), '3');
    await tester.tap(find.text(l10n.commonCancel));
    await pumpRealAsync(tester, const Duration(milliseconds: 400));
  });

  testWidgets('layers without a part are reported instead of a bare zero', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 0,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final directory = Directory.systemTemp.createTempSync('autofill-partless-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final root = tester.element(find.byType(MaterialApp).first);
    final projects = root.read<ProjectService>();
    final created = await tester.runAsync(
      () => projects.createProject(
        name: 'partless',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 16,
        exportHeight: 16,
      ),
    );
    final id = created!.id;
    final scene = projects.scenesOf(id).single.id;
    // パーツを選ばずに足した線画（設定が無いときに選べる道）と、
    // パーツの無い自動塗りレイヤー。
    projects.addLayer(
      projectId: id,
      sceneId: scene,
      frameIndex: 0,
      type: LayerType.autoFill,
      name: 'Fill',
    );
    projects.addLayer(
      projectId: id,
      sceneId: scene,
      frameIndex: 0,
      type: LayerType.autoFillLineart,
      name: 'Line art',
    );
    projects.addLayer(
      projectId: id,
      sceneId: scene,
      frameIndex: 0,
      type: LayerType.normal,
      name: 'Between',
    );
    projects.addLayer(
      projectId: id,
      sceneId: scene,
      frameIndex: 0,
      type: LayerType.autoFill,
      name: 'Loose fill',
    );
    appRouter.go('/timeline/$id');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.byIcon(Icons.more_vert).hitTestable().first);
    await pumpRealAsync(tester, const Duration(milliseconds: 400));
    await tester.tap(find.text(l10n.layerPanelMenuRunAutofill).hitTestable());
    await pumpRealAsync(tester, const Duration(milliseconds: 400));
    await tester.tap(
      find.widgetWithText(FilledButton, l10n.layerPanelExecuteButton),
    );
    await tester.pump();
    // 線画と、線画の上に無い自動塗りレイヤー（線画の下の塗りは線画と
    // 一緒に塗るので数えない）。
    final told = find.textContaining(l10n.timelineAutofillPartlessLayers(2));
    for (var i = 0; told.evaluate().isEmpty && i < 120; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 50));
    }
    expect(told, findsOneWidget);
    expect(
      find.textContaining(l10n.timelineAutofillCompleteSnackbar(0)),
      findsOneWidget,
    );
    await pumpRealAsync(tester, const Duration(seconds: 5));
  });
}
