import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/services/export_storage.dart';

/// GIF (and video) exports stage their frames on disk while rendering.
/// The staging folder must live under the managed exports directory (real
/// disk), not under `getTemporaryDirectory()`: on Linux that is a 512MB
/// tmpfs, and one 1920x1080 RGBA frame is ~8MB, so a 120-frame export
/// (~1GB) fills it and fails with "ファイルを読み書きできませんでした".
/// This test runs a small GIF export and records every file the export
/// opens, then checks where the `gif_export_frames` staging folder landed.
final class _PathProbe extends IOOverrides {
  final created = <String>[];

  @override
  File createFile(String path) {
    created.add(path);
    return super.createFile(path);
  }
}

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  late Directory documents;

  Directory exportsDir() => ExportStorage.managedDirectoryIn(documents);

  setUp(() async {
    root = await Directory.systemTemp.createTemp('niarim-gif-frames-dir-');
    documents = Directory('${root.path}/documents')..createSync();
    ExportStorage.invalidate();
    messenger.setMockMethodCallHandler(_pathChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return documents.path;
      }
      return root.path;
    });
  });

  tearDown(() async {
    IOOverrides.global = null;
    messenger.setMockMethodCallHandler(_pathChannel, null);
    ExportStorage.invalidate();
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('GIF frames are staged under the managed exports directory, '
      'not the temporary directory', () async {
    const w = 8;
    const h = 8;
    const layer = Layer(id: 'Layer0001', name: 'L', type: LayerType.normal);
    const scenes = [
      Scene(
        id: 'Scene0001',
        index: 0,
        frames: [
          Frame(index: 0, layers: [layer]),
          Frame(index: 1, layers: [layer]),
        ],
      ),
    ];
    final tiles = TileManager(canvasWidth: w, canvasHeight: h);
    addTearDown(tiles.dispose);
    final pixels = Uint8List(w * h * 4);
    for (var i = 0; i < pixels.length; i += 4) {
      pixels
        ..[i] = 30
        ..[i + 1] = 120
        ..[i + 2] = 200
        ..[i + 3] = 255;
    }
    for (final frame in scenes.single.frames) {
      tiles.replaceLayerPixels(
        frameLayerKey('Scene0001', frame.index, layer.id),
        pixels,
      );
    }

    final probe = _PathProbe();
    IOOverrides.global = probe;
    final output = await ExportEngine().exportGif(
      scenes: scenes,
      tileManager: tiles,
      fps: 2,
      drawingWidth: w,
      drawingHeight: h,
      width: w,
      height: h,
      backgroundColor: 0xFFFFFFFF,
    );
    IOOverrides.global = null;

    expect(File(output).existsSync(), isTrue);

    final staged = probe.created
        .where((path) => path.contains('gif_export_frames'))
        .toList();
    expect(staged, isNotEmpty, reason: 'no staging file was opened');
    for (final path in staged) {
      expect(
        path.startsWith('${exportsDir().path}/'),
        isTrue,
        reason: 'staging file $path is not under the exports directory',
      );
      expect(
        path.startsWith('${root.path}/gif_export_frames'),
        isFalse,
        reason: 'staging file $path is under the temporary directory',
      );
    }
  });
}
