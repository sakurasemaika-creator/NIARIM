import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/services/export_storage.dart';
import 'fake_path_provider.dart';

/// 投稿画面のテスト用に、作品一覧（アプリ管理下のexports）へ書き出し済み
/// 動画を1件置く。投稿動画はNIARIMで書き出した動画だけ選べるため、
/// OSのファイル選択を差し替える代わりにこの形で用意する。
Future<File> seedCommunityPostExportedVideo(
  WidgetTester tester, {
  String name = 'film.mp4',
  List<int> bytes = const [0, 1],
}) async {
  final directory = Directory.systemTemp.createTempSync(
    'community_post_exported_video_',
  );
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (_) async => directory.path);
  installFakePathProvider(() => directory.path);
  addTearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    ExportStorage.invalidate();
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });
  final exports = Directory('${directory.path}/niarim/exports')
    ..createSync(recursive: true);
  final file = File('${exports.path}/$name')..writeAsBytesSync(bytes);
  ExportStorage.invalidate();
  await tester.runAsync(() => ExportEngine.listExportedFileMetadata());
  return file;
}

/// [seedCommunityPostExportedVideo] で置いた動画の行。
Finder communityPostExportedVideo(String name) => find.byWidgetPredicate(
  (widget) =>
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith(
        'communityPostExportedVideo:',
      ) &&
      (widget.key! as ValueKey<String>).value.endsWith('/$name'),
);
