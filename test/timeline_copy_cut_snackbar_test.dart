// タイムラインでコピー／切り取りしたとき、貼り付けボタンの場所を添えた
// 知らせが選択バーの副題に出ること。ホーム画面は同じ知らせを画面下に
// 出すのに、タイムラインは今まで何も出さず、貼り付けボタンが出ただけ
// だった。画面下の知らせにすると一番下の行のクリップが数秒ほど押せ
// なくなるため、タイムラインでは選択バーの副題に出す。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

Future<({ProjectService ps, String projectId, String sceneId})>
openTimelineForClipboardNote(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({
    'timeline_preview_height_fraction': 0.42,
    'first_launch': false,
    'language': 'ja',
    firstUseTooltipsSeenKey: [for (final key in kAllFirstUseTooltipKeys) key],
  });
  final directory = Directory.systemTemp.createTempSync(
    'timeline-clipboard-note-',
  );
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

  late String projectId;
  late String sceneId;
  await tester.runAsync(() async {
    final project = await ps.createProject(
      name: 'clipboard-note',
      fps: 10,
      durationSeconds: 3,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 160,
      exportHeight: 90,
    );
    projectId = project.id;
    sceneId = ps.scenesOf(projectId).first.id;
    ps.addAudioClip(
      projectId,
      sceneId,
      const AudioClip(
        id: 'a',
        label: 'A',
        startFrame: 1,
        lengthFrames: 6,
        volume: 1,
      ),
    );
  });
  expect(ps.frameCount(projectId, sceneId), 30);

  appRouter.go('/timeline/$projectId');
  await pumpRealAsync(tester, const Duration(milliseconds: 600));
  return (ps: ps, projectId: projectId, sceneId: sceneId);
}

/// クリップ複数選択モードに入り、クリップ [clipId] を選ぶ。
Future<void> selectClip(WidgetTester tester, String clipId) async {
  await tester.tap(find.byKey(const Key('timelineSelectionMenu')));
  await pumpRealAsync(tester, const Duration(milliseconds: 300));
  await tester.tap(find.text('素材クリップ').last);
  await pumpRealAsync(tester, const Duration(milliseconds: 300));
  final clip = find.byKey(ValueKey('timelineClip-$clipId'));
  await tester.ensureVisible(
    find.byKey(ValueKey('timelineClip-$clipId'), skipOffstage: false),
  );
  await tester.pump();
  await tester.tapAt(tester.getTopLeft(clip) + const Offset(20, 20));
  await pumpRealAsync(tester, const Duration(milliseconds: 300));
}

void main() {
  testWidgets('copying and cutting a clip shows where to paste it', (
    tester,
  ) async {
    final (:ps, :projectId, :sceneId) = await openTimelineForClipboardNote(
      tester,
    );
    await selectClip(tester, 'a');

    await tester.tap(find.byTooltip('コピー'));
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(find.text('コピーしました。貼り付けボタンで貼り付けできます。'), findsOneWidget);
    // The notice is the toolbar subtitle, not a bottom toast: it must
    // not cover the lowest track row.
    expect(find.byType(SnackBar), findsNothing);

    // Switching the selection kind clears the notice and the subtitle
    // goes back to the count.
    await tester.tap(find.byKey(const Key('timelineSelectionDone')));
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('timelineSelectionMenu')));
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    await tester.tap(find.text('シーン').last);
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(find.text('コピーしました。貼り付けボタンで貼り付けできます。'), findsNothing);
    expect(find.text('0件選択中'), findsOneWidget);
    await tester.tap(find.byKey(const Key('timelineSelectionDone')));
    await pumpRealAsync(tester, const Duration(milliseconds: 300));

    // Cutting a clip leaves the selection mode, so there is no toolbar
    // subtitle to show the notice in. The clip disappearing and the
    // paste button appearing in the main toolbar are the feedback.
    await selectClip(tester, 'a');
    await tester.tap(find.byTooltip('切り取り'));
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(find.text('切り取りました。貼り付けボタンで貼り付けできます。'), findsNothing);
    expect(find.byKey(const Key('timelinePasteButton')), findsOneWidget);
    expect(ps.audioClipsOf(projectId, sceneId), isEmpty);
    Object? pending;
    while ((pending = tester.takeException()) != null) {
      expect(pending, isA<MissingPluginException>());
    }
  });

  testWidgets('copying a scene from its menu only enables the paste button', (
    tester,
  ) async {
    final (:ps, :projectId, :sceneId) = await openTimelineForClipboardNote(
      tester,
    );
    final menu = find.byKey(ValueKey('timelineSceneMenu_$sceneId'));
    await tester.ensureVisible(menu);
    await tester.pump();
    await tester.tap(menu);
    await pumpRealAsync(tester, const Duration(milliseconds: 500));
    await tester.tap(find.text('コピー'));
    await pumpRealAsync(tester, const Duration(milliseconds: 500));
    // No text notice here: the scene menu has no selection toolbar to
    // show it in, and a bottom toast would cover the lowest track row.
    // The paste button appearing is the feedback.
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('コピーしました。貼り付けボタンで貼り付けできます。'), findsNothing);
    expect(find.byKey(const Key('timelinePasteButton')), findsOneWidget);
    expect(ps.scenesOf(projectId), hasLength(1));
    Object? pending;
    while ((pending = tester.takeException()) != null) {
      expect(pending, isA<MissingPluginException>());
    }
  });
}
