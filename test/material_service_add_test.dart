// MaterialService.addMaterial: a material file is copied by streaming
// (a video material can be gigabytes; reading it whole into memory
// used to risk the app being killed), identical content is reused,
// and no staging file is left behind.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/material_asset.dart';
import 'package:niarim/services/material_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late MaterialService service;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('niarim-material-add-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    service = MaterialService(readMediaDuration: (_) async => null);
  });

  tearDown(() async {
    service.dispose();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Future<File> source(String name, int seed, int length) async {
    final file = File('${dir.path}/$name');
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = (i * 31 + seed) % 256;
    }
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Directory materialsDir() =>
      Directory('${dir.path}/niarim/projects/p1/Materials');

  test('adds a material by copying it, leaving no staging file', () async {
    final file = await source('clip.mp4', 7, 5 * 1024 * 1024 + 13);
    final asset = await service.addMaterial(
      projectId: 'p1',
      sourcePath: file.path,
      type: MaterialType.video,
    );
    expect(asset.sizeBytes, 5 * 1024 * 1024 + 13);
    final stored = File('${materialsDir().path}/${asset.storageName}');
    expect(await stored.length(), asset.sizeBytes);
    expect(
      materialsDir().listSync().where((e) => e.path.endsWith('.tmp')).toList(),
      isEmpty,
    );
  });

  test(
    'identical content is reused, same-size different content is not',
    () async {
      final first = await source('a.mp3', 3, 100000);
      final same = await source('b.mp3', 3, 100000);
      final different = await source('c.mp3', 4, 100000);

      final added = await service.addMaterial(
        projectId: 'p1',
        sourcePath: first.path,
        type: MaterialType.audio,
      );
      final reused = await service.addMaterial(
        projectId: 'p1',
        sourcePath: same.path,
        type: MaterialType.audio,
      );
      expect(reused.id, added.id);
      expect(service.materialsOf('p1'), hasLength(1));

      final other = await service.addMaterial(
        projectId: 'p1',
        sourcePath: different.path,
        type: MaterialType.audio,
      );
      expect(other.id, isNot(added.id));
      expect(service.materialsOf('p1'), hasLength(2));
    },
  );

  test('a missing source fails and leaves no staging file', () async {
    await expectLater(
      service.addMaterial(
        projectId: 'p1',
        sourcePath: '${dir.path}/no-such.mp4',
        type: MaterialType.video,
      ),
      throwsA(isA<FileSystemException>()),
    );
    if (await materialsDir().exists()) {
      expect(
        materialsDir()
            .listSync()
            .where((e) => e.path.endsWith('.tmp'))
            .toList(),
        isEmpty,
      );
    }
  });
}
