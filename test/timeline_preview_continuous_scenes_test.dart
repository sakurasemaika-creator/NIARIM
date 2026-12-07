import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

/// The timeline preview plays through all scenes in a row, as the export
/// does (2026-12-07, owner decision): when a scene ends, the next one
/// starts by itself, and after the last scene it loops back to the first.
/// Tapping another scene's tab while playing keeps playing from that scene.
void main() {
  /// Opens the timeline for a work with two scenes: A has 3 frames, B has
  /// 2 frames (fps 3, so one timer tick is about 334ms).
  Future<String> openTimeline(
    WidgetTester tester, {
    void Function(ProjectService, String)? setUpProject,
  }) async {
    await tester.pumpWidget(const SizedBox.shrink());
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 0,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final directory = Directory.systemTemp.createTempSync(
      'timeline-continuous-',
    );
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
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
    final created = await tester.runAsync(
      () => ps.createProject(
        name: 'continuous',
        fps: 3,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      ),
    );
    if (setUpProject != null) {
      await tester.runAsync(() async => setUpProject(ps, created!.id));
    }
    appRouter.go('/timeline/${created!.id}');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    return created.id;
  }

  void twoScenes(ProjectService ps, String id) {
    final second = ps.addScene(id);
    ps.addFrame(id, second.id);
    ps.renameScene(id, ps.scenesOf(id).first.id, 'A');
    ps.renameScene(id, second.id, 'B');
  }

  String frameCountText(WidgetTester tester) {
    final text = tester.widget<Text>(
      find.byKey(const Key('timelinePreviewFrameCount')),
    );
    return text.data!;
  }

  bool chipSelected(WidgetTester tester, String label) => tester
      .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
      .selected;

  Future<void> play(WidgetTester tester) async {
    final l10n = AppLocalizations.of(
      tester.element(find.byType(TimelineScreen)),
    )!;
    await tester.tap(find.byTooltip(l10n.commonPlay).first);
    await tester.pump();
  }

  /// One timer tick at fps 3.
  Future<void> tick(WidgetTester tester) =>
      tester.pump(const Duration(milliseconds: 334));

  testWidgets('playing past a scene moves the preview to the next scene', (
    tester,
  ) async {
    await openTimeline(tester, setUpProject: twoScenes);
    expect(chipSelected(tester, 'A'), isTrue);
    expect(frameCountText(tester), '1/3');

    await play(tester);
    await tick(tester); // A frame 1
    expect(frameCountText(tester), '2/3');
    await tick(tester); // A frame 2
    expect(frameCountText(tester), '3/3');
    await tick(tester); // B frame 0: the scene changed by itself.
    expect(chipSelected(tester, 'B'), isTrue);
    expect(frameCountText(tester), '1/2');
    await tick(tester); // B frame 1
    expect(chipSelected(tester, 'B'), isTrue);
    expect(frameCountText(tester), '2/2');
  });

  testWidgets('playing past the last scene loops back to the first scene', (
    tester,
  ) async {
    await openTimeline(tester, setUpProject: twoScenes);
    await play(tester);
    for (var i = 0; i < 5; i++) {
      await tick(tester);
    }
    // A0 -> A1 -> A2 -> B0 -> B1 -> A0.
    expect(chipSelected(tester, 'A'), isTrue);
    expect(frameCountText(tester), '1/3');
    await tick(tester);
    expect(frameCountText(tester), '2/3');
  });

  testWidgets('tapping a scene tab while playing keeps playing from it', (
    tester,
  ) async {
    await openTimeline(tester, setUpProject: twoScenes);
    final l10n = AppLocalizations.of(
      tester.element(find.byType(TimelineScreen)),
    )!;
    await play(tester);
    await tick(tester); // A frame 1
    expect(frameCountText(tester), '2/3');

    await tester.tap(find.widgetWithText(ChoiceChip, 'B'));
    await tester.pump();
    // Still playing, now on B frame 0.
    expect(chipSelected(tester, 'B'), isTrue);
    expect(find.byTooltip(l10n.commonPause), findsOneWidget);
    expect(frameCountText(tester), '1/2');
    await tick(tester); // B frame 1: playback went on from B.
    expect(chipSelected(tester, 'B'), isTrue);
    expect(frameCountText(tester), '2/2');
  });
}
