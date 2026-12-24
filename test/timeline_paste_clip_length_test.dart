// 貼り付け先がシーンの末尾をはみ出すときは、シーンの中へ収める（複製と
// 同じ）。以前は開始位置だけを0以上に抑え、末尾を越える分はそのまま
// 保存され、クリップのバーがトラック末尾をはみ出した。収めた位置が
// 同じ行の既存クリップと重なる場合は、空き行へ移す。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/screens/timeline/widgets/track_label.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/utils/scene_label.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';
import 'helpers/fake_path_provider.dart';

Future<({ProjectService ps, String projectId, String sceneId})>
openTimelineWithAudio(
  WidgetTester tester,
  List<AudioClip> clips, {
  String? language,
}) async {
  SharedPreferences.setMockInitialValues({
    'timeline_preview_height_fraction': 0.42,
    'first_launch': false,
    'language': language ?? Platform.environment['PAIRS_LANG'] ?? 'ja',
    firstUseTooltipsSeenKey: [for (final key in kAllFirstUseTooltipKeys) key],
  });
  final directory = Directory.systemTemp.createTempSync('timeline-paste-clip-');
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
  installFakePathProvider(() => directory.path);
  addTearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });
  tester.view.physicalSize = Size(
    double.tryParse(Platform.environment['PAIRS_WIDTH'] ?? '') ?? 390,
    double.tryParse(Platform.environment['PAIRS_HEIGHT'] ?? '') ?? 844,
  );
  tester.view.devicePixelRatio = 1;
  final textScale = double.tryParse(Platform.environment['PAIRS_SCALE'] ?? '');
  if (textScale != null) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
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
      name: 'paste-clip',
      fps: 10,
      durationSeconds: 3,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 160,
      exportHeight: 90,
    );
    projectId = project.id;
    sceneId = ps.scenesOf(projectId).first.id;
    for (final clip in clips) {
      ps.addAudioClip(projectId, sceneId, clip);
    }
  });
  expect(ps.frameCount(projectId, sceneId), 30);

  appRouter.go('/timeline/$projectId');
  await pumpRealAsync(tester, const Duration(milliseconds: 600));
  return (ps: ps, projectId: projectId, sceneId: sceneId);
}

/// クリップを選んでコピーし、再生ヘッドを [targetFrame]（0始まり）へ動かす。
/// クリップの選択は、ツールバーの「選択」→「素材クリップ」で複数選択
/// モードに入ってから行う（クリップを直接押すと編集シートが開く）。
AppLocalizations timelineL10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(TimelineScreen)))!;

Future<void> copyClipAndSeek(
  WidgetTester tester,
  String clipId,
  int targetFrame,
) => copyClipsAndSeek(tester, [clipId], targetFrame);

Future<void> copyClipsAndSeek(
  WidgetTester tester,
  List<String> clipIds,
  int targetFrame,
) async {
  await tester.tap(find.byKey(const Key('timelineSelectionMenu')));
  await pumpRealAsync(tester, const Duration(milliseconds: 300));
  await tester.tap(find.text(timelineL10n(tester).timelineSelectionClips).last);
  await pumpRealAsync(tester, const Duration(milliseconds: 300));

  // The frame strip and track area scroll together. Scroll until each clip
  // exists, then tap its center so two or more clips remain selected at once.
  // 実時間のintegrationではドラッグがflingになり、吸着で先頭/末尾へ
  // 飛んで途中のクリップが生成される位置に静止しない。フレーム帯の
  // ScrollControllerを直接jumpToして、決まった位置に止める（連動する
  // トラックも同じ位置へ付いてくる）。
  final frameCell = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('timelineFrameCell'),
  );
  final stripController = tester
      .widget<ListView>(
        find
            .ancestor(of: frameCell.first, matching: find.byType(ListView))
            .first,
      )
      .controller!;

  Future<void> jumpStrip(double offset) async {
    if (!stripController.hasClients) return;
    final position = stripController.position;
    final target = offset.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target != position.pixels) stripController.jumpTo(target);
    await tester.pump();
    await pumpRealAsync(tester, const Duration(milliseconds: 100));
  }

  Future<void> scrollUntilBuilt(Finder finder) async {
    // Seeking back to frame 0 after selecting clips further right needs
    // the search to start from the left end (full-suite #1940 shard 3:
    // ensureVisible found no cell 0).
    await jumpStrip(stripController.position.minScrollExtent);
    while (finder.evaluate().isEmpty &&
        stripController.position.pixels <
            stripController.position.maxScrollExtent) {
      await jumpStrip(stripController.position.pixels + 120);
    }
    expect(finder, findsWidgets);
  }

  Future<void> scrollCentreIntoView(Finder finder) async {
    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    for (var i = 0; i < 24; i++) {
      final centre = tester.getRect(finder).center;
      final labelRight = find
          .byType(TrackLabel)
          .evaluate()
          .map((e) => tester.getRect(find.byWidget(e.widget)).right)
          .fold<double>(140, (a, b) => a > b ? a : b);
      if (centre.dx >= labelRight + 20 && centre.dx <= width - 20) return;
      // 誤差分だけ動かす（固定量だと左右に振動する）。
      final target = (labelRight + width) / 2;
      final before = stripController.position.pixels;
      await jumpStrip(before + centre.dx - target);
      // 端まで寄せても届かないときは、それ以上動かない。
      if (stripController.position.pixels == before) return;
    }
  }

  var selected = 0;
  for (final clipId in clipIds) {
    final clipFinder = find.byKey(
      ValueKey('timelineClip-$clipId'),
      skipOffstage: false,
    );
    await scrollUntilBuilt(clipFinder);
    await tester.ensureVisible(clipFinder);
    await tester.pump();
    await scrollCentreIntoView(clipFinder);
    final clip = find.byKey(ValueKey('timelineClip-$clipId'));
    selected++;
    // A tap can land on the playhead line or a neighbouring cell instead
    // of the clip, leaving nothing selected and the copy (then paste) a
    // no-op (#1940 shard 3). Confirm the selection count and retry at
    // other points of the clip until it registers.
    for (var attempt = 0; attempt < 4; attempt++) {
      final rect = tester.getRect(clip);
      final point = switch (attempt) {
        0 => rect.center,
        1 => Offset(rect.left + rect.width / 4, rect.center.dy),
        2 => Offset(rect.right - rect.width / 4, rect.center.dy),
        _ => rect.center,
      };
      await tester.tapAt(point);
      await pumpRealAsync(tester, const Duration(milliseconds: 250));
      if (find
          .text(timelineL10n(tester).timelineStackSelectedCount(selected))
          .evaluate()
          .isNotEmpty) {
        break;
      }
      expect(attempt, lessThan(3), reason: 'clip $clipId never selected');
    }
  }
  await tester.tap(find.byTooltip(timelineL10n(tester).commonCopy));
  await pumpRealAsync(tester, const Duration(milliseconds: 300));
  expect(
    find.text(timelineL10n(tester).timelineCopiedSnackbar),
    findsOneWidget,
    reason: 'copy must register before seeking to the paste target',
  );

  // The copy snackbar covers the frame strip at the bottom; dismiss it
  // so the frame cell tap is not swallowed by the toast.
  ScaffoldMessenger.of(
    tester.element(find.byType(TimelineScreen)),
  ).hideCurrentSnackBar();
  // Wait until the toast has actually left, not just started fading: a
  // tap while it still covers the strip is swallowed by it.
  for (var i = 0; i < 40 && find.byType(SnackBar).evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }

  // Move the playhead to the paste target (the frame strip builds its
  // cells lazily, so scroll it until the cell exists).
  final cell = find.byKey(
    ValueKey('timelineFrameCell$targetFrame'),
    skipOffstage: false,
  );
  await scrollUntilBuilt(cell);
  await tester.ensureVisible(cell);
  await tester.pump();
  await scrollCentreIntoView(cell);
  for (var attempt = 0; attempt < 4; attempt++) {
    await tester.tapAt(tester.getRect(cell).center);
    await tester.pump();
    if (find.text('${targetFrame + 1}/30').evaluate().isNotEmpty) break;
    await scrollCentreIntoView(cell);
  }
  expect(find.text('${targetFrame + 1}/30'), findsOneWidget);
}

void main() {
  testWidgets('pasting a clip near the scene end keeps it inside the scene', (
    tester,
  ) async {
    final (:ps, :projectId, :sceneId) = await openTimelineWithAudio(tester, [
      const AudioClip(
        id: 'a',
        label: 'A',
        startFrame: 1,
        lengthFrames: 6,
        volume: 1,
      ),
    ]);
    await copyClipAndSeek(tester, 'a', 27);

    await tester.tap(find.byKey(const Key('timelinePasteButton')));
    await pumpRealAsync(tester, const Duration(milliseconds: 500));
    final clips = ps.audioClipsOf(projectId, sceneId);
    expect(clips, hasLength(2));
    final pasted = clips.singleWhere((c) => c.id != 'a');
    expect(pasted.startFrame, 24);
    expect(pasted.lengthFrames, 6);
    expect(pasted.trackRow, 0);
    // 音声クリップの波形はffmpegで作る。flutter test環境にはffmpegの
    // プラットフォーム実装が無いため、波形の要求でMissingPluginException
    // が出る（実機では起きない）。アプリの不具合ではないので区別する。
    Object? pending;
    while ((pending = tester.takeException()) != null) {
      expect(pending, isA<MissingPluginException>());
    }
  });

  testWidgets(
    'pasting multiple clips near the scene end preserves their spacing',
    (tester) async {
      final (:ps, :projectId, :sceneId) = await openTimelineWithAudio(tester, [
        const AudioClip(
          id: 'a',
          label: 'A',
          startFrame: 1,
          lengthFrames: 4,
          volume: 1,
        ),
        const AudioClip(
          id: 'b',
          label: 'B',
          startFrame: 8,
          lengthFrames: 4,
          volume: 1,
        ),
      ]);
      await copyClipsAndSeek(tester, ['a', 'b'], 27);

      await tester.tap(find.byKey(const Key('timelinePasteButton')));
      await pumpRealAsync(tester, const Duration(milliseconds: 500));
      expect(find.byType(AlertDialog), findsNothing);

      final clips = ps.audioClipsOf(projectId, sceneId);
      expect(clips, hasLength(4));
      final pasted = clips.where((c) => c.id != 'a' && c.id != 'b').toList()
        ..sort((a, b) => a.startFrame.compareTo(b.startFrame));
      expect(pasted.map((c) => c.startFrame), [19, 26]);
      expect(pasted.map((c) => c.trackRow), [0, 0]);
      expect(
        pasted.last.startFrame + pasted.last.lengthFrames,
        lessThanOrEqualTo(30),
      );
      expect(
        pasted[1].startFrame - pasted[0].startFrame,
        7,
        reason: 'pasted clips keep the spacing of their source clips',
      );

      Object? pending;
      while ((pending = tester.takeException()) != null) {
        expect(pending, isA<MissingPluginException>());
      }
    },
  );

  testWidgets(
    'pasting after a conflicting clip near the end uses a free row inside '
    'the scene',
    (tester) async {
      final (:ps, :projectId, :sceneId) = await openTimelineWithAudio(tester, [
        const AudioClip(
          id: 'a',
          label: 'A',
          startFrame: 20,
          lengthFrames: 6,
          volume: 1,
        ),
        const AudioClip(
          id: 'b',
          label: 'B',
          startFrame: 26,
          lengthFrames: 4,
          volume: 1,
        ),
      ]);
      await copyClipAndSeek(tester, 'a', 26);

      await tester.tap(find.byKey(const Key('timelinePasteButton')));
      await pumpRealAsync(tester, const Duration(milliseconds: 500));
      await tester.tap(
        find.text(timelineL10n(tester).timelineClipOverlapPlaceAfter),
      );
      await pumpRealAsync(tester, const Duration(milliseconds: 500));
      final clips = ps.audioClipsOf(projectId, sceneId);
      expect(clips, hasLength(3));
      final pasted = clips.singleWhere((c) => c.id != 'a' && c.id != 'b');
      expect(pasted.startFrame, 24);
      expect(pasted.lengthFrames, 6);
      final a = clips.singleWhere((c) => c.id == 'a');
      expect(pasted.trackRow, isNot(a.trackRow));
      // 音声クリップの波形はffmpegで作る。flutter test環境にはffmpegの
      // プラットフォーム実装が無いため、波形の要求でMissingPluginException
      // が出る（実機では起きない）。アプリの不具合ではないので区別する。
      Object? pending;
      while ((pending = tester.takeException()) != null) {
        expect(pending, isA<MissingPluginException>());
      }
    },
  );

  testWidgets(
    'pasting multiple clips before conflicts keeps their spacing and scene bounds',
    (tester) async {
      final (:ps, :projectId, :sceneId) = await openTimelineWithAudio(tester, [
        const AudioClip(
          id: 'a',
          label: 'A',
          startFrame: 1,
          lengthFrames: 4,
          volume: 1,
        ),
        const AudioClip(
          id: 'b',
          label: 'B',
          startFrame: 8,
          lengthFrames: 4,
          volume: 1,
        ),
        const AudioClip(
          id: 'c',
          label: 'C',
          startFrame: 16,
          lengthFrames: 4,
          volume: 1,
        ),
        const AudioClip(
          id: 'd',
          label: 'D',
          startFrame: 23,
          lengthFrames: 4,
          volume: 1,
        ),
      ]);
      await copyClipsAndSeek(tester, ['a', 'b'], 16);

      await tester.tap(find.byKey(const Key('timelinePasteButton')));
      await pumpRealAsync(tester, const Duration(milliseconds: 400));
      await tester.tap(
        find.text(timelineL10n(tester).timelineClipOverlapPlaceBefore),
      );
      await pumpRealAsync(tester, const Duration(milliseconds: 500));

      final clips = ps.audioClipsOf(projectId, sceneId);
      expect(clips, hasLength(6));
      final pasted =
          clips.where((c) => !{'a', 'b', 'c', 'd'}.contains(c.id)).toList()
            ..sort((a, b) => a.startFrame.compareTo(b.startFrame));
      expect(pasted.map((c) => c.startFrame), [5, 12]);
      expect(pasted.map((c) => c.lengthFrames), [4, 4]);
      // The first pasted clip (5-9) would overlap the existing b (8-12)
      // on row 0, so it moves to a free row; the second (12-16) fits.
      expect(pasted.map((c) => c.trackRow), [1, 0]);
      expect(pasted[1].startFrame - pasted[0].startFrame, 7);
      expect(pasted.last.startFrame + pasted.last.lengthFrames, 16);

      Object? pending;
      while ((pending = tester.takeException()) != null) {
        expect(pending, isA<MissingPluginException>());
      }
    },
  );

  testWidgets(
    'pasting multiple clips after conflicts keeps their spacing inside the scene',
    (tester) async {
      final (:ps, :projectId, :sceneId) = await openTimelineWithAudio(tester, [
        const AudioClip(
          id: 'a',
          label: 'A',
          startFrame: 1,
          lengthFrames: 4,
          volume: 1,
        ),
        const AudioClip(
          id: 'b',
          label: 'B',
          startFrame: 8,
          lengthFrames: 4,
          volume: 1,
        ),
        const AudioClip(
          id: 'c',
          label: 'C',
          startFrame: 16,
          lengthFrames: 4,
          volume: 1,
        ),
        const AudioClip(
          id: 'd',
          label: 'D',
          startFrame: 23,
          lengthFrames: 4,
          volume: 1,
        ),
      ]);
      await copyClipsAndSeek(tester, ['a', 'b'], 16);

      await tester.tap(find.byKey(const Key('timelinePasteButton')));
      await pumpRealAsync(tester, const Duration(milliseconds: 400));
      await tester.tap(
        find.text(timelineL10n(tester).timelineClipOverlapPlaceAfter),
      );
      await pumpRealAsync(tester, const Duration(milliseconds: 500));

      final clips = ps.audioClipsOf(projectId, sceneId);
      expect(clips, hasLength(6));
      final pasted =
          clips.where((c) => !{'a', 'b', 'c', 'd'}.contains(c.id)).toList()
            ..sort((a, b) => a.startFrame.compareTo(b.startFrame));
      expect(pasted.map((c) => c.startFrame), [19, 26]);
      expect(pasted.map((c) => c.lengthFrames), [4, 4]);
      expect(pasted.every((c) => c.trackRow != 0), isTrue);
      expect(pasted[1].startFrame - pasted[0].startFrame, 7);
      expect(pasted.last.startFrame + pasted.last.lengthFrames, 30);

      Object? pending;
      while ((pending = tester.takeException()) != null) {
        expect(pending, isA<MissingPluginException>());
      }
    },
  );

  for (final language in const [
    'ja',
    'en',
    'ko',
    'zh',
    'zh_Hant',
    'fr',
    'es',
  ]) {
    testWidgets(
      'pasting a clip group longer than the target scene is refused in $language',
      (tester) async {
        final (
          :ps,
          :projectId,
          :sceneId,
        ) = await openTimelineWithAudio(tester, [
          const AudioClip(
            id: 'a',
            label: 'A',
            startFrame: 1,
            lengthFrames: 4,
            volume: 1,
          ),
          const AudioClip(
            id: 'b',
            label: 'B',
            startFrame: 8,
            lengthFrames: 4,
            volume: 1,
          ),
        ], language: language);
        late String shortSceneId;
        await tester.runAsync(() async {
          final shortScene = ps.addScene(projectId);
          shortSceneId = shortScene.id;
          while (ps.frameCount(projectId, shortSceneId) > 8) {
            ps.removeFrame(
              projectId,
              shortSceneId,
              ps.frameCount(projectId, shortSceneId) - 1,
            );
          }
          while (ps.frameCount(projectId, shortSceneId) < 8) {
            ps.addFrame(projectId, shortSceneId);
          }
          await ps.saveProject(projectId);
        });
        await pumpRealAsync(tester, const Duration(milliseconds: 400));

        await copyClipsAndSeek(tester, ['a', 'b'], 0);
        final l10n = timelineL10n(tester);
        final shortSceneChip = find.widgetWithText(
          ChoiceChip,
          sceneLabel(
            l10n,
            ps.scenesOf(projectId).singleWhere((s) => s.id == shortSceneId),
          ),
        );
        await tester.ensureVisible(shortSceneChip);
        await tester.tap(shortSceneChip);
        await pumpRealAsync(tester, const Duration(milliseconds: 400));
        expect(ps.frameCount(projectId, shortSceneId), 8);

        await tester.tap(find.byKey(const Key('timelinePasteButton')).first);
        await pumpRealAsync(tester, const Duration(milliseconds: 500));

        expect(ps.audioClipsOf(projectId, shortSceneId), isEmpty);
        final original = [...ps.audioClipsOf(projectId, sceneId)]
          ..sort((a, b) => a.id.compareTo(b.id));
        expect(original.map((clip) => clip.id), ['a', 'b']);
        expect(original.map((clip) => clip.startFrame), [1, 8]);
        expect(original.map((clip) => clip.lengthFrames), [4, 4]);

        final warning = find.text(l10n.timelineClipPasteTooLong);
        expect(warning, findsOneWidget, reason: 'message in $language');
        expect(
          find.ancestor(of: warning, matching: find.byType(SnackBar)),
          findsOneWidget,
          reason: 'the refusal is a visible notice in $language',
        );
        await tester.ensureVisible(warning);
        final viewport =
            tester.view.physicalSize / tester.view.devicePixelRatio;
        final warningRect = tester.getRect(warning);
        expect(warningRect.left, greaterThanOrEqualTo(0));
        expect(warningRect.right, lessThanOrEqualTo(viewport.width));
        expect(warningRect.top, greaterThanOrEqualTo(0));
        expect(warningRect.bottom, lessThanOrEqualTo(viewport.height));
        expect(find.byType(AlertDialog), findsNothing);

        // The refused paste must leave its clipboard usable. Lengthen the
        // target scene and retry without copying again.
        await tester.runAsync(() async {
          while (ps.frameCount(projectId, shortSceneId) < 30) {
            ps.addFrame(projectId, shortSceneId);
          }
          await ps.saveProject(projectId);
        });
        await pumpRealAsync(tester, const Duration(milliseconds: 400));
        await tester.tap(find.byKey(const Key('timelinePasteButton')).first);
        await pumpRealAsync(tester, const Duration(milliseconds: 500));
        final retried = [...ps.audioClipsOf(projectId, shortSceneId)]
          ..sort((a, b) => a.startFrame.compareTo(b.startFrame));
        expect(retried, hasLength(2));
        expect(retried.map((clip) => clip.startFrame), [0, 7]);
        expect(retried.map((clip) => clip.lengthFrames), [4, 4]);
        expect(original.map((clip) => clip.startFrame), [1, 8]);

        // Widget tests do not load the native FFmpeg waveform plugin.
        // Ignore only that expected platform exception; rendering errors still fail.
        Object? pending;
        while ((pending = tester.takeException()) != null) {
          expect(
            pending,
            isA<MissingPluginException>(),
            reason: 'unexpected exception in $language',
          );
        }
      },
    );
  }
}
