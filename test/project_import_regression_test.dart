// A received work must be durable when the import reports success, and the
// sender's own organization (folders, star, cover file on their device)
// must not arrive with it.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/services/project_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

Project _senderProject() => Project(
  id: 'sender-project',
  name: '受け取った作品',
  fps: 12,
  durationSeconds: 1,
  backgroundColor: 0xFFFFFFFF,
  exportWidth: 64,
  exportHeight: 64,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  totalWorkSeconds: 0,
  folderId: 'sender-folder',
  sharedFolderId: 'sender-shared-folder',
  isFavorite: true,
  thumbnailPath: '/sender/device/cover.png',
  thumbnailMode: 'custom',
  tags: const ['線画'],
);

NiaproData _incoming({Map<String, Uint8List> materialFiles = const {}}) =>
    NiaproData(
      project: _senderProject(),
      scenes: const [
        Scene(id: 'Scene0001', index: 0, frames: [Frame(index: 0)]),
      ],
      tileData: const {},
      materialFiles: materialFiles,
    );

void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('a received work arrives unfiled, unstarred, with a local cover, '
      'and is already saved when the import returns', () async {
    final service = ProjectService();
    await service.init();

    final imported = await service.importSharedProject(_incoming());

    expect(imported.folderId, isNull);
    expect(imported.sharedFolderId, isNull);
    expect(imported.isFavorite, isFalse);
    expect(imported.thumbnailPath, isNot('/sender/device/cover.png'));
    final listed = service.projects.singleWhere((p) => p.id == imported.id);
    expect(listed.thumbnailPath, isNotNull);
    expect(File(listed.thumbnailPath!).existsSync(), isTrue);

    // No extra save: a fresh launch already finds the work as imported.
    final restarted = ProjectService();
    await restarted.init();
    final restored = restarted.projects.singleWhere((p) => p.id == imported.id);
    expect(restored.isSharedImport, isTrue);
    expect(restored.folderId, isNull);
    expect(restored.sharedFolderId, isNull);
    expect(restored.isFavorite, isFalse);
    expect(restored.thumbnailPath, listed.thumbnailPath);
  });

  test('a failed material restore leaves no ghost work in the list', () async {
    final service = ProjectService();
    await service.init();

    await expectLater(
      service.importSharedProject(
        _incoming(
          materialFiles: {
            'nested/cover.png': Uint8List.fromList([1]),
          },
        ),
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(service.projects, isEmpty);
    expect(service.shared, isEmpty);
  });

  test('a transfer import keeps its folder and star but not the other '
      "device's cover path", () async {
    final service = ProjectService();
    await service.init();
    final folder = await service.createFolder('自分のフォルダ');
    final data = NiaproData(
      project: _senderProject().copyWith(folderId: folder.id),
      scenes: _incoming().scenes,
      tileData: const {},
    );

    final imported = await service.importSharedProject(
      data,
      isSharedImport: false,
    );

    expect(imported.folderId, folder.id);
    expect(imported.isFavorite, isTrue);
    expect(imported.thumbnailPath, isNot('/sender/device/cover.png'));
    final listed = service.projects.singleWhere((p) => p.id == imported.id);
    expect(listed.thumbnailPath, isNotNull);
    expect(File(listed.thumbnailPath!).existsSync(), isTrue);
  });
}
