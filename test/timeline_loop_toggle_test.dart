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

/// The timeline preview's loop switch (2026-12-07, owner decision): the
/// playback controls have a loop toggle, on by default. With loop off,
/// playback stops at the last frame instead of returning to the first scene.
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
    final directory = Directory.systemTemp.createTempSync('timeline-loop-');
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
        name: 'loop',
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

  AppLocalizations l10nOf(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(TimelineScreen)))!;

  Future<void> play(WidgetTester tester) async {
    await tester.tap(find.byTooltip(l10nOf(tester).commonPlay).first);
    await tester.pump();
  }

  Future<void> toggleLoop(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('timelineLoopButton')));
    await tester.pump();
  }

  /// One timer tick at fps 3.
  Future<void> tick(WidgetTester tester) =>
      tester.pump(const Duration(milliseconds: 334));

  testWidgets('the loop switch starts on and toggles off and back on', (
    tester,
  ) async {
    await openTimeline(tester, setUpProject: twoScenes);
    final l10n = l10nOf(tester);

    expect(find.byTooltip(l10n.timelineLoopOnTooltip), findsOneWidget);
    expect(find.byTooltip(l10n.timelineLoopOffTooltip), findsNothing);

    await toggleLoop(tester);
    expect(find.byTooltip(l10n.timelineLoopOnTooltip), findsNothing);
    expect(find.byTooltip(l10n.timelineLoopOffTooltip), findsOneWidget);

    await toggleLoop(tester);
    expect(find.byTooltip(l10n.timelineLoopOnTooltip), findsOneWidget);
    expect(find.byTooltip(l10n.timelineLoopOffTooltip), findsNothing);
  });

  testWidgets('with loop off, playback stops at the last frame', (
    tester,
  ) async {
    await openTimeline(tester, setUpProject: twoScenes);
    final l10n = l10nOf(tester);
    await toggleLoop(tester);
    expect(find.byTooltip(l10n.timelineLoopOffTooltip), findsOneWidget);

    await play(tester);
    for (var i = 0; i < 5; i++) {
      await tick(tester);
    }
    // A0 -> A1 -> A2 -> B0 -> B1, then stop: no return to A.
    expect(frameCountText(tester), '2/2');
    expect(find.byTooltip(l10n.commonPlay), findsOneWidget);
    expect(find.byTooltip(l10n.commonPause), findsNothing);

    // Further ticks do not move the preview or restart playback.
    await tick(tester);
    await tick(tester);
    expect(frameCountText(tester), '2/2');
    expect(find.byTooltip(l10n.commonPlay), findsOneWidget);
  });
}
