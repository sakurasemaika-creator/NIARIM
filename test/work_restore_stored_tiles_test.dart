// 自動保存・手動の保存からの復元、受け取った作品（.niashare）の取り込み、
// ゴミ箱からの復元で、作品の絵（タイル）を全部展開して写さない。
//
// 以前は保存を読むときに全部のタイルを展開し、作品へ入れるときにもう一度
// 全部を写していた（1920×1080で2400枚の作品の自動保存を戻すと、絵の約3倍の
// 約1.7GBを一度に使った）。今は読んだタイルを展開して持てる数（端末の
// メモリから決めた数）までだけ展開し、残りは圧縮したまま、写さずに作品へ
// 入れる（書くときに写す）。ゴミ箱から戻した作品は、ほかの作品と同じく
// 開くまで絵をファイルに残す。
//
// ここでは、展開して持てる数をとても小さくした場合と、全部を展開して写す
// 以前の読み方の場合とで、復元・描く・取り消す・保存・自動保存・書き出し・
// .niashare・取り込み・ゴミ箱から戻すの結果が1バイトも変わらないことを
// 確かめる。
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/services.dart' hide UndoManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/archive_security.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/services/autosave_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/utils/app_error_reporter.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _size = TileManager.tileSize;

Uint8List _tile(int seed) {
  final pixels = Uint8List(_size * _size * 4);
  for (var i = 0; i < _size * _size; i++) {
    final alpha = (i * 7 + seed * 13) % 256;
    pixels[i * 4] = alpha ~/ 2;
    pixels[i * 4 + 1] = (alpha * seed) % (alpha + 1);
    pixels[i * 4 + 2] = alpha;
    pixels[i * 4 + 3] = alpha;
  }
  return pixels;
}

/// Straight colour in a premultiplied tile (as older writers saved it): the
/// reader repairs it.
Uint8List _unrepairedTile() {
  final pixels = _tile(5);
  for (var i = 0; i < _size * _size; i += 3) {
    pixels[i * 4] = 250;
    pixels[i * 4 + 3] = 40;
  }
  return pixels;
}

Map<String, Map<String, Uint8List>> _copy(
  Map<String, Map<String, Uint8List>> tiles,
) => {
  for (final layer in tiles.entries)
    layer.key: {
      for (final tile in layer.value.entries)
        tile.key: Uint8List.fromList(tile.value),
    },
};

/// Every entry of the zip at [path] as stored (the manifest holds the time
/// of the save and the work's id).
Map<String, Map<String, Object?>> _stored(String path) => {
  for (final f in ZipDecoder().decodeBytes(File(path).readAsBytesSync()).files)
    if (f.isFile && f.name != 'manifest.json')
      f.name: {
        'how': f.compressionType,
        'crc': f.crc32,
        'bytes': List<int>.of(f.rawContent!.toUint8List()),
      },
};

int _expandedIn(Iterable<TileManager> managers) {
  final seen = <StoredTile>{};
  var expanded = 0;
  for (final tiles in managers) {
    for (final layer in tiles.structuralSnapshot().values) {
      for (final tile in layer.values) {
        if (seen.add(tile) && TileManager.isExpanded(tile)) expanded++;
      }
    }
  }
  return expanded;
}

/// Lets the tile manager compress the tiles past the budget.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory temp;
  late Directory root;

  void useRoot(Directory dir) {
    root = dir;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => dir.path);
  }

  setUp(() {
    temp = Directory.systemTemp.createTempSync('niarim-restore-stored-');
    SharedPreferences.setMockInitialValues({});
    TileManager.debugExpandedTileBudget = null;
    NiaproSerializer.debugShareIdenticalTiles = true;
  });
  tearDown(() {
    TileManager.debugExpandedTileBudget = null;
    NiaproSerializer.debugShareIdenticalTiles = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  String workFile(String id) => '${root.path}/niarim/projects/$id/$id.niapro';

  /// A 1024×512 work of 4 frames (copied and partly redrawn) whose saved
  /// version `save.niapro` (with an entry stored uncompressed and a tile
  /// repaired on reading) differs from its work file.
  Future<({String id, String scene, ProjectService? service})> savedWork(
    Directory dir, {
    bool keepService = false,
  }) async {
    useRoot(dir);
    final service = ProjectService();
    await service.init();
    final project = await service.createProject(
      name: '大きな作品',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 1024,
      exportHeight: 512,
    );
    final id = project.id;
    final sceneId = service.scenesOf(id).first.id;
    service.addLayer(
      projectId: id,
      sceneId: sceneId,
      frameIndex: 0,
      type: LayerType.normal,
      name: 'old',
    );
    String key(int frame, {required bool old}) {
      final layer = service
          .scenesOf(id)
          .first
          .frames[frame]
          .layers
          .firstWhere(
            (l) => l.type == LayerType.normal && (l.name == 'old') == old,
          );
      return service.tileKeyFor(id, sceneId, frame, layer.id);
    }

    final tiles = service.tileManagerOf(id);
    for (var t = 0; t < 8; t++) {
      tiles
          .getOrCreateTile(key(0, old: false), t % 4, t ~/ 4)
          .setAll(0, _tile(t + 1));
    }
    tiles.getOrCreateTile(key(0, old: true), 0, 0).setAll(0, _unrepairedTile());
    tiles.getOrCreateTile(key(0, old: true), 3, 1).setAll(0, _tile(40));
    final frames = service.scenesOf(id).first.frames.length;
    for (var f = frames - 1; f >= 1; f--) {
      service.removeFrame(id, sceneId, f);
    }
    for (var f = 0; f < 3; f++) {
      service.duplicateFrame(id, sceneId, f);
      tiles
          .getOrCreateTile(key(f + 1, old: false), f, 1)
          .setAll(0, _tile(20 + f));
    }
    await service.saveProject(id);
    await service.settleWrites();

    // The saved version: one entry stored as it is (uncompressed).
    final layerId = parseFrameLayerKey(key(1, old: false))!.layerId;
    final uncompressed = 'Tiles/$sceneId/1/${layerId}_1,0.bin';
    final source = ZipDecoder().decodeBytes(
      File(workFile(id)).readAsBytesSync(),
    );
    final out = Archive();
    for (final f in source.files) {
      if (!f.isFile) continue;
      final bytes = f.content as List<int>;
      out.addFile(
        f.name == uncompressed
            ? ArchiveFile.noCompress(f.name, bytes.length, bytes)
            : ArchiveFile(f.name, bytes.length, bytes),
      );
    }
    File('${dir.path}/save.niapro').writeAsBytesSync(ZipEncoder().encode(out)!);

    // The work drawn on since.
    for (var t = 0; t < 4; t++) {
      tiles
          .getOrCreateTile(key(t % 4, old: false), t, 0)
          .setAll(0, _tile(60 + t));
    }
    await service.saveProject(id);
    await service.settleWrites();
    if (keepService) return (id: id, scene: sceneId, service: service);
    service.dispose();
    return (id: id, scene: sceneId, service: null);
  }

  test('a save read whole keeps the tiles past the budget compressed, and '
      'the work\'s own tiles read while it is held count its tiles', () async {
    // First in this file, every manager held: nothing is let go while the
    // tiles are counted.
    final work = await savedWork(temp, keepService: true);
    final path = '${temp.path}/save.niapro';
    final expanded = NiaproSerializer.loadFromBytes(
      File(path).readAsBytesSync(),
      limits: ArchiveLimits.ownWork,
    ).tileData;
    TileManager.debugExpandedTileBudget = 1 << 20;
    final held = (1 << 20) - TileManager.expandedTileRoom();
    TileManager.debugExpandedTileBudget = held + 3;

    final data = await NiaproSerializer.load(
      path,
      limits: ArchiveLimits.ownWork,
      storeTiles: true,
    );
    expect(TileManager.expandedTileRoom(), 0);
    // As a restore does: the work's own tiles are read while the save is
    // held (none is kept expanded: the save's take the room), then the save
    // goes into a manager.
    final service = ProjectService();
    await service.init();
    service.readTilesNow(work.id);
    final own = service.tileManagerOf(work.id);
    expect(_expandedIn([own]), 0);
    final tiles = TileManager(canvasWidth: 1024, canvasHeight: 512)
      ..importAll(data.tileData);
    expect(_expandedIn([tiles]), 3);
    final distinct = <StoredTile>{
      for (final layer in tiles.structuralSnapshot().values) ...layer.values,
    };
    expect(distinct.length, greaterThan(10));
    expect(_copy(data.tileData), _copy(expanded));
    expect(_copy(tiles.exportAll()), _copy(expanded));
    expect(_copy(own.exportAll()), isNot(_copy(expanded)));
    // Reading through the data or the manager expands nothing to keep.
    expect(_expandedIn([own, tiles]), 3);
    service.dispose();
    work.service!.dispose();
  });

  test(
    'restoring a save, drawing, undo, saving, exporting, a .niashare, '
    'adding it and restoring it from the Trash give the same bytes whether '
    'the tiles are read within a tiny budget or all expanded and copied',
    () async {
      final template = Directory('${temp.path}/template')..createSync();
      final work = await savedWork(template);

      Future<Map<String, Object>> run(
        String name, {
        required bool stored,
        int? budget,
      }) async {
        final dir = Directory('${temp.path}/run-$name')..createSync();
        for (final entity in template.listSync(recursive: true)) {
          if (entity is! File) continue;
          final relative = entity.path.substring(template.path.length);
          File('${dir.path}$relative')
            ..createSync(recursive: true)
            ..writeAsBytesSync(entity.readAsBytesSync());
        }
        useRoot(dir);
        SharedPreferences.setMockInitialValues({});
        TileManager.debugExpandedTileBudget = budget;
        final results = <String, Object>{};
        final autosaves = AutosaveService();
        await autosaves.init();
        final service = ProjectService(autosaves);
        await service.init();
        final undo = UndoManager();
        service.setUndoManager(undo);
        undo.selectProject(work.id);
        final id = work.id;

        Future<NiaproData> read(String path, ArchiveLimits limits) async =>
            stored
            ? NiaproSerializer.load(path, limits: limits, storeTiles: true)
            // The way every save was read before: every tile expanded, then
            // copied into the work.
            : NiaproSerializer.loadFromBytes(
                File(path).readAsBytesSync(),
                limits: limits,
              );

        final saved = await read(
          '${dir.path}/save.niapro',
          ArchiveLimits.ownWork,
        );
        expect(saved.tileData is StoredTileData, stored);
        final savedPixels = _copy(saved.tileData);
        results['read'] = savedPixels;
        service.useSavedVersion(id, saved);
        await service.settleWrites();
        await _settle();
        final tiles = service.tileManagerOf(id);
        results['restored'] = _copy(tiles.exportAll());
        if (budget != null) {
          expect(_expandedIn([tiles]), lessThanOrEqualTo(budget));
        }
        results['restored file'] = _stored(workFile(id));

        String keyOf(int frame) {
          final layer = service
              .scenesOf(id)
              .first
              .frames[frame]
              .layers
              .firstWhere((l) => l.type == LayerType.normal && l.name != 'old');
          return service.tileKeyFor(id, work.scene, frame, layer.id);
        }

        Future<void> stroke(int frame, List<int> colour) async {
          final key = keyOf(frame);
          tiles.beginUndoRecording(key);
          tiles.getOrCreateTile(key, 0, 0).setRange(400, 404, colour);
          tiles.getOrCreateTile(key, 3, 1).setRange(800, 804, colour);
          final recorded = tiles.endUndoRecording();
          undo.push(
            TileUndoAction(
              tileManager: tiles,
              layerId: key,
              before: recorded.before,
              after: recorded.after,
              onApply: () {},
            ),
            projectId: id,
          );
          await _settle();
        }

        await stroke(1, [9, 8, 7, 255]);
        await stroke(2, [1, 1, 200, 255]);
        results['drawn'] = _copy(tiles.exportAll());
        // Drawing on the restored tiles leaves the save read as it was.
        expect(_copy(saved.tileData), savedPixels);
        undo.undo(projectId: id);
        undo.undo(projectId: id);
        await _settle();
        results['undone strokes'] = _copy(tiles.exportAll());
        undo.undo(projectId: id);
        await _settle();
        results['undone restore'] = _copy(tiles.exportAll());
        undo.redo(projectId: id);
        await _settle();
        results['redone restore'] = _copy(tiles.exportAll());
        undo.redo(projectId: id);
        undo.redo(projectId: id);
        await _settle();
        results['redone'] = _copy(tiles.exportAll());

        service.duplicateFrame(id, work.scene, 2);
        await stroke(3, [50, 60, 70, 255]);
        results['copied frame'] = _copy(tiles.exportAll());

        await autosaves.save(id, service, skipUnchanged: true);
        results['autosave'] = _stored(
          '${dir.path}/niarim/projects/$id/autosave/'
          'slot_${autosaves.slots.last.slotIndex}.niapro',
        );
        await service.saveProject(id);
        await service.settleWrites();
        results['saved'] = _stored(workFile(id));

        final project = service.projects.singleWhere((p) => p.id == id);
        final exported = <String, Uint8List>{};
        for (final scene in service.scenesOf(id)) {
          for (final frame in scene.frames) {
            exported['${scene.id}#${frame.index}'] = await ExportEngine()
                .renderFrame(
                  layers: frame.layers,
                  tileManager: tiles,
                  sceneId: scene.id,
                  frameIndex: frame.index,
                  drawingWidth: project.drawingWidth,
                  drawingHeight: project.drawingHeight,
                  width: project.exportWidth,
                  height: project.exportHeight,
                  backgroundColor: project.backgroundColor,
                  layerHomes: service.layerHomesOf(id),
                  scene: scene,
                );
          }
        }
        results['exported'] = exported;
        final share = await NiaproSerializer.saveShare(
          project: project,
          scenes: service.scenesOf(id),
          tileManager: tiles,
          outputDir: dir.path,
        );
        results['niashare'] = _stored(share.path);

        // A received work added.
        final received = await read(share.path, ArchiveLimits.receivedWork);
        final added = await service.importSharedProject(received);
        await service.settleWrites();
        await _settle();
        final addedTiles = service.tileManagerOf(added.id);
        results['added'] = _copy(addedTiles.exportAll());
        if (budget != null) {
          expect(_expandedIn([tiles, addedTiles]), lessThanOrEqualTo(budget));
        }
        results['added file'] = _stored(workFile(added.id));
        // Drawing on the added work leaves the received work as it was read.
        final receivedPixels = _copy(received.tileData);
        addedTiles.getOrCreateTile(keyOf(1), 0, 0).setRange(0, 4, [
          200,
          100,
          50,
          255,
        ]);
        expect(_copy(received.tileData), receivedPixels);
        results['added, drawn'] = _copy(addedTiles.exportAll());

        // The added work through the Trash and back: its picture stays in the
        // file until it is used.
        await service.deleteProject(added.id);
        await service.settleWrites();
        await service.restoreProject(added.id);
        await service.settleWrites();
        if (stored) expect(service.tilesRead(added.id), isFalse);
        results['back from the trash'] = _copy(
          service.tileManagerOf(added.id).exportAll(),
        );
        final backTiles = service.tileManagerOf(added.id);
        backTiles.getOrCreateTile(keyOf(0), 1, 1).setRange(64, 68, [
          3,
          2,
          1,
          255,
        ]);
        await service.saveProject(added.id);
        await service.settleWrites();
        results['back from the trash, drawn and saved'] = _stored(
          workFile(added.id),
        );

        service.dispose();
        autosaves.dispose();
        final reopened = ProjectService();
        await reopened.init();
        results['reopened'] = _copy(reopened.tileManagerOf(id).exportAll());
        results['reopened added'] = _copy(
          reopened.tileManagerOf(added.id).exportAll(),
        );
        reopened.dispose();
        return results;
      }

      final before = await run('before', stored: false);
      final budgeted = await run('budget', stored: true, budget: 3);
      final roomy = await run('roomy', stored: true);
      final unshared = await () async {
        NiaproSerializer.debugShareIdenticalTiles = false;
        try {
          return await run('unshared', stored: true, budget: 3);
        } finally {
          NiaproSerializer.debugShareIdenticalTiles = true;
        }
      }();
      for (final other in [budgeted, roomy, unshared]) {
        expect(other.keys, before.keys);
        for (final step in before.keys) {
          expect(other[step], before[step], reason: step);
        }
      }
      // The steps did change the picture.
      expect(before['restored'], isNot(before['undone restore']));
      expect(before['drawn'], isNot(before['restored']));
      expect(before['undone strokes'], before['restored']);
      expect(before['redone restore'], before['restored']);
      expect(before['redone'], before['drawn']);
      expect(before['added'], before['copied frame']);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test('a save is read in a background isolate: the screen\'s isolate '
      'compresses none of its tiles, counts the ones kept expanded, gets the '
      'same pixels and the errors recorded while reading', () async {
    final work = await savedWork(temp, keepService: true);
    final path = '${temp.path}/save.niapro';
    final expanded = NiaproSerializer.loadFromBytes(
      File(path).readAsBytesSync(),
      limits: ArchiveLimits.ownWork,
    ).tileData;
    TileManager.debugExpandedTileBudget = 1 << 20;
    final held = (1 << 20) - TileManager.expandedTileRoom();
    TileManager.debugExpandedTileBudget = held + 3;
    final compressions = TileManager.debugCompressions;

    final data = await NiaproSerializer.load(
      path,
      limits: ArchiveLimits.ownWork,
      storeTiles: true,
    );
    // Reading it in place compressed every tile past the room here (one per
    // tile, while the screen waited): now none is compressed in this isolate.
    expect(TileManager.debugCompressions, compressions);
    // The 3 tiles kept expanded in the background count here.
    expect(TileManager.expandedTileRoom(), 0);
    final tiles = TileManager(canvasWidth: 1024, canvasHeight: 512)
      ..importAll(data.tileData);
    expect(_expandedIn([tiles]), 3);
    expect(_copy(data.tileData), _copy(expanded));
    expect(_copy(tiles.exportAll()), _copy(expanded));

    // A bundled autofill setting that cannot be read is recorded, as when
    // the file was read in place.
    final source = ZipDecoder().decodeBytes(File(path).readAsBytesSync());
    final out = Archive();
    for (final f in source.files) {
      if (!f.isFile) continue;
      final bytes = f.content as List<int>;
      out.addFile(ArchiveFile(f.name, bytes.length, bytes));
    }
    const broken = 'not json';
    out.addFile(
      ArchiveFile(
        NiaproSerializer.autofillPresetsEntry,
        broken.length,
        broken.codeUnits,
      ),
    );
    final share = '${temp.path}/broken.niashare';
    File(share).writeAsBytesSync(ZipEncoder().encode(out)!);
    AppErrorReporter.recentErrors.clear();
    final received = await NiaproSerializer.loadShare(share);
    expect(received.autofillPresets, isEmpty);
    expect(AppErrorReporter.recentErrors, hasLength(1));
    expect(AppErrorReporter.recentErrors.single, contains('FormatException'));
    AppErrorReporter.recentErrors.clear();
    work.service!.dispose();
  });
}
