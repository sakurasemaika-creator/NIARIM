// タイムラインの列まわり（2026-12-17 所有者依頼）：
// ・ヘッダーだけ固定し、それより下全部が1つのスクロールで動く
// ・素材種別名の左に列入れ替えのハンドル、右に名称変更のペン
// ・素材そのものの長押し移動は左右＋上下（上下は列の移動で、
//   行き先で重なるときは列を変えない）
// ・素材詳細のボタンは幅で折り返し、PC版だけスライダーが詰まる
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/timeline_row_kind.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/labeled_slider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

Future<({ProjectService ps, String projectId, String sceneId})> _open(
  WidgetTester tester, {
  required Size size,
  required bool pc,
  required void Function(ProjectService ps, String projectId, String sceneId)
  setup,
}) async {
  SharedPreferences.setMockInitialValues({
    'timeline_preview_height_fraction': 0.42,
    'first_launch': false,
    'language': 'ja',
    'force_pc_mode': pc ? 1 : 0,
    firstUseTooltipsSeenKey: [for (final key in kAllFirstUseTooltipKeys) key],
  });
  final directory = Directory.systemTemp.createTempSync('timeline-row-');
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
  addTearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });
  tester.view.physicalSize = size;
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
      name: 'row-reorder',
      fps: 10,
      durationSeconds: 3,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 160,
      exportHeight: 90,
    );
    projectId = project.id;
    sceneId = ps.scenesOf(projectId).first.id;
    setup(ps, projectId, sceneId);
  });

  appRouter.go('/timeline/$projectId');
  await pumpRealAsync(tester, const Duration(milliseconds: 600));
  return (ps: ps, projectId: projectId, sceneId: sceneId);
}

void _audioRows(
  ProjectService ps,
  String projectId,
  String sceneId,
  List<AudioClip> clips,
) {
  final rows = clips.map((c) => c.trackRow).fold(0, (a, b) => a > b ? a : b);
  for (var i = 0; i < rows; i++) {
    ps.addTrackRow(projectId, sceneId, TimelineRowKind.audio);
  }
  for (final clip in clips) {
    ps.addAudioClip(projectId, sceneId, clip);
  }
}

AudioClip _clip(String id, int row, {int start = 0, int length = 4}) =>
    AudioClip(
      id: id,
      label: id.toUpperCase(),
      startFrame: start,
      lengthFrames: length,
      volume: 1,
      trackRow: row,
    );

void _picture(ProjectService ps, String projectId, String sceneId) {
  final layer = ps.addLayer(
    projectId: projectId,
    sceneId: sceneId,
    frameIndex: 0,
    type: LayerType.timelineImage,
    name: 'picture',
  );
  ps.updateLayer(
    projectId: projectId,
    sceneId: sceneId,
    frameIndex: 0,
    layer: layer.copyWith(
      rangeMode: LayerRangeMode.frameRange,
      rangeStart: 1,
      rangeEnd: 6,
    ),
  );
}

void main() {
  testWidgets(
    'only the header is fixed; the row handle swaps rows and the pen renames',
    (tester) async {
      final (:ps, :projectId, :sceneId) = await _open(
        tester,
        size: const Size(390, 844),
        pc: false,
        setup: (ps, projectId, sceneId) {
          _audioRows(ps, projectId, sceneId, [
            for (var row = 0; row < 6; row++) _clip('c$row', row),
          ]);
          ps.renameTrackRow(
            projectId,
            sceneId,
            TimelineRowKind.audio,
            0,
            'ボーカル',
          );
          ps.renameTrackRow(projectId, sceneId, TimelineRowKind.audio, 1, '伴奏');
        },
      );

      final bodyScroll = find.byKey(const Key('timelineBodyScroll'));
      final topBar = find.byKey(const Key('timelineTopBar'));
      final preview = find.byKey(const Key('timelinePreviewArea'));
      expect(bodyScroll, findsOneWidget);
      expect(
        find.descendant(of: bodyScroll, matching: preview),
        findsOneWidget,
      );
      expect(find.descendant(of: bodyScroll, matching: topBar), findsNothing);

      final topBarTop = tester.getRect(topBar).top;
      final previewTop = tester.getRect(preview).top;
      await tester.dragFrom(const Offset(200, 760), const Offset(0, -260));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(topBar).top, closeTo(topBarTop, 0.5));
      expect(tester.getRect(preview).top, lessThan(previewTop - 50));

      // ハンドルは名前の左隣、ペンは右隣。
      final handle = find.byKey(const Key('timelineRowDragHandle-audio-0'));
      await tester.ensureVisible(handle);
      await tester.pump(const Duration(milliseconds: 300));
      final label = find.text('ボーカル');
      final pen = find.byKey(const Key('timelineRowRename-audio-0'));
      expect(handle, findsOneWidget);
      expect(pen, findsOneWidget);
      expect(
        tester.getRect(label).left - tester.getRect(handle).right,
        inInclusiveRange(-0.5, 2),
      );
      expect(
        tester.getRect(pen).left - tester.getRect(label).right,
        inInclusiveRange(-0.5, 2),
      );

      // ペンで名称変更のダイアログが開く。
      await tester.tap(pen);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('行名を変更'), findsOneWidget);
      await tester.tap(find.text('キャンセル'));
      await tester.pump(const Duration(milliseconds: 300));

      // ハンドルを下へ引くと、列の中身と名前ごと入れ替わる。
      // Past half a row (the swap threshold at the default 52px row
      // height), but not far enough to swap a second time.
      await tester.drag(handle, const Offset(0, 40));
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      final clips = {
        for (final c in ps.audioClipsOf(projectId, sceneId)) c.id: c,
      };
      expect(clips['c0']!.trackRow, 1);
      expect(clips['c1']!.trackRow, 0);
      expect(ps.rowNamesOf(projectId, sceneId, TimelineRowKind.audio).take(2), [
        '伴奏',
        'ボーカル',
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a clip long-press drag moves sideways and between rows, '
      'and an overlapping row refuses the move', (tester) async {
    final (:ps, :projectId, :sceneId) = await _open(
      tester,
      size: const Size(390, 844),
      pc: false,
      setup: (ps, projectId, sceneId) {
        _audioRows(ps, projectId, sceneId, [
          _clip('a', 0),
          _clip('b', 1, start: 10),
          _clip('d', 2),
        ]);
      },
    );

    Future<void> dragClipDown(String id) async {
      final clip = find.byKey(Key('timelineClip-$id'));
      await tester.ensureVisible(clip);
      await tester.pump(const Duration(milliseconds: 300));
      final rect = tester.getRect(clip);
      final gesture = await tester.startGesture(
        rect.topLeft + Offset(24, rect.height / 2),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      await gesture.moveBy(Offset(0, rect.height * 0.75));
      await tester.pump();
      await gesture.up();
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
    }

    // 下の列（bの列）へ移る。bとは時間が重ならないので同じ列に入る。
    await dragClipDown('a');
    var clips = {for (final c in ps.audioClipsOf(projectId, sceneId)) c.id: c};
    expect(clips['a']!.trackRow, 1);
    expect(clips['b']!.trackRow, 1);
    expect(clips['d']!.trackRow, 2);

    // さらに下はdと重なるので、列は変わらず案内が出る（消えない）。
    await dragClipDown('a');
    clips = {for (final c in ps.audioClipsOf(projectId, sceneId)) c.id: c};
    expect(clips['a']!.trackRow, 1);
    expect(find.text('同じ列の別のクリップと重なるため、列は変えませんでした。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('material detail buttons wrap by width on the phone, '
      'and its sliders stay full height', (tester) async {
    await _open(tester, size: const Size(320, 640), pc: false, setup: _picture);
    // Picture clips show the picture itself, without a name: tap the clip
    // by its key (the layer id follows the prefix).
    final label = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('timelineClip-'),
    );
    await tester.ensureVisible(label.first);
    await tester.pump(const Duration(milliseconds: 300));
    // Square cells make the clip wider than the phone screen, and the
    // track-label column overlays its left part: tap the centre of the
    // part of the clip that is actually on screen.
    final clipRect = tester.getRect(label.first);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final visible = clipRect.intersect(Offset.zero & screen);
    await tester.tapAt(visible.center);
    await pumpRealAsync(tester, const Duration(milliseconds: 400));

    final chips = find.byType(ChoiceChip);
    expect(chips, findsAtLeastNWidgets(5));
    final tops = {
      for (final e in chips.evaluate())
        tester.getRect(find.byWidget(e.widget)).top.round(),
    };
    expect(tops.length, greaterThan(1), reason: 'chips must wrap');

    await tester.tap(find.widgetWithText(ChoiceChip, '配置'));
    await tester.pump(const Duration(milliseconds: 300));
    final slider = find.widgetWithText(LabeledSlider, 'Y 移動');
    await tester.ensureVisible(slider);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<LabeledSlider>(slider).compact, isFalse);
    expect(tester.getRect(slider).height, greaterThan(55));
    expect(tester.takeException(), isNull);
  });

  testWidgets('PC material detail sliders are compact', (tester) async {
    await _open(tester, size: const Size(1280, 800), pc: true, setup: _picture);
    expect(find.byKey(const Key('timelineBodyScroll')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('timelineBodyScroll')),
        matching: find.byKey(const Key('pcTopBar')),
      ),
      findsNothing,
    );

    final label = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('timelineClip-'),
    );
    await tester.ensureVisible(label.first);
    await tester.pump(const Duration(milliseconds: 300));
    // Square cells make the clip wider than the phone screen, and the
    // track-label column overlays its left part: tap the centre of the
    // part of the clip that is actually on screen.
    final clipRect = tester.getRect(label.first);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final visible = clipRect.intersect(Offset.zero & screen);
    await tester.tapAt(visible.center);
    await pumpRealAsync(tester, const Duration(milliseconds: 400));

    await tester.tap(find.widgetWithText(ChoiceChip, '配置'));
    await tester.pump(const Duration(milliseconds: 300));
    final slider = find.widgetWithText(LabeledSlider, 'Y 移動');
    await tester.ensureVisible(slider);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<LabeledSlider>(slider).compact, isTrue);
    expect(tester.getRect(slider).height, lessThanOrEqualTo(44));
    expect(tester.takeException(), isNull);
  });
}
