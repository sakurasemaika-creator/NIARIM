// クリップ追加ダイアログの「長さ」は、開始位置からシーンの末尾までの
// 残りに収まること（テキスト追加と同じ）。以前はシーン全体の長さまで
// 選べ、開始位置が末尾に近いとシーンをはみ出すクリップが作られた。
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this.file);

  final File file;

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
  }) async => FilePickerResult([
    PlatformFile(name: 'test.mp3', size: 4, path: file.path),
  ]);
}

void main() {
  testWidgets('adding a clip near the scene end keeps it inside the scene', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'timeline_preview_height_fraction': 0.42,
      'first_launch': false,
      'language': 'ja',
      firstUseTooltipsSeenKey: [for (final key in kAllFirstUseTooltipKeys) key],
    });
    final directory = Directory.systemTemp.createTempSync(
      'timeline-add-clip-length-',
    );
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final picked = File('${directory.path}/test.mp3')
      ..writeAsBytesSync([0, 1, 2, 3]);
    FilePicker.platform = _FakeFilePicker(picked);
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
        name: 'add-clip-length',
        fps: 10,
        durationSeconds: 3,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      );
      projectId = project.id;
      sceneId = ps.scenesOf(projectId).first.id;
    });
    expect(ps.frameCount(projectId, sceneId), 30);

    appRouter.go('/timeline/$projectId');
    await pumpRealAsync(tester, const Duration(milliseconds: 600));

    // Move to F28: only 3 frames remain in the 30-frame scene. The frame
    // strip builds its cells lazily, so scroll it until the cell exists.
    final stripCenter = tester.getCenter(
      find.byKey(const ValueKey('timelineFrameCell0')),
    );
    final cell27 = find.byKey(
      const ValueKey('timelineFrameCell27'),
      skipOffstage: false,
    );
    for (var i = 0; i < 8 && cell27.evaluate().isEmpty; i++) {
      await tester.dragFrom(stripCenter, const Offset(-400, 0));
      await tester.pump();
    }
    await tester.ensureVisible(cell27);
    await tester.pump();
    await tester.tap(cell27);
    await tester.pump();
    expect(find.text('28/30'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('timelineAddMaterialMenu')));
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    await tester.tap(find.text('+ 音源'));
    // 素材のコピーは実ファイルI/Oを伴うため、ダイアログが出るまで待つ。
    for (var i = 0; i < 10 && find.text('音声クリップを追加').evaluate().isEmpty; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
    }
    expect(find.text('音声クリップを追加'), findsOneWidget);
    // The length starts at the 3 remaining frames, not the usual 12.
    expect(find.text('3F'), findsOneWidget);
    expect(find.text('F28'), findsOneWidget);

    await tester.tap(find.text('追加'));
    for (
      var i = 0;
      i < 10 && ps.audioClipsOf(projectId, sceneId).isEmpty;
      i++
    ) {
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
    }
    final clips = ps.audioClipsOf(projectId, sceneId);
    expect(clips, hasLength(1));
    expect(clips.single.startFrame, 27);
    expect(clips.single.lengthFrames, 3);
    // 音声クリップの波形はffmpegで作る。flutter test環境にはffmpegの
    // プラットフォーム実装が無いため、波形の要求でMissingPluginException
    // が出る（実機では起きない）。アプリの不具合ではないので区別する。
    final pending = tester.takeException();
    expect(pending == null || pending is MissingPluginException, isTrue);
  });
}
