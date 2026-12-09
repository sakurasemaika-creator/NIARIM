import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/export_audio.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/preview_sound.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/models/material_asset.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/services/material_service.dart';

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

File _writePcmWav(String path) {
  const sampleRate = 48000;
  const channels = 1;
  const bitsPerSample = 16;
  const bytesPerSample = bitsPerSample ~/ 8;
  const bytesPerSecond = sampleRate * channels * bytesPerSample;
  const seconds = 1;
  const dataSize = bytesPerSecond * seconds;
  final bytes = Uint8List(44 + dataSize);
  void ascii(int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      bytes[offset + i] = value.codeUnitAt(i);
    }
  }

  final header = ByteData.sublistView(bytes);
  ascii(0, 'RIFF');
  header.setUint32(4, 36 + dataSize, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, channels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, bytesPerSecond, Endian.little);
  header.setUint16(32, channels * bytesPerSample, Endian.little);
  header.setUint16(34, bitsPerSample, Endian.little);
  ascii(36, 'data');
  header.setUint32(40, dataSize, Endian.little);
  final file = File(path);
  file.writeAsBytesSync(bytes, flush: true);
  return file;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory documents;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('irodori-audio-project-');
    documents = Directory('${root.path}/documents')..createSync();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, (call) async {
          if (call.method == 'getApplicationDocumentsDirectory') {
            return documents.path;
          }
          throw MissingPluginException(
            'Unexpected path-provider call: ${call.method}',
          );
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, null);
    if (await root.exists()) await root.delete(recursive: true);
  });

  test(
    'a generated read-aloud WAV material and its dedicated timeline clip survive project reopen and remain exportable',
    () async {
      const projectId = 'irodori-roundtrip';
      const sceneId = 'Scene0001';
      final sourceWav = _writePcmWav('${root.path}/speech.wav');
      final materialService = MaterialService(
        readMediaDuration: (_) async => const Duration(seconds: 1),
      );
      addTearDown(materialService.dispose);

      // This is the same post-synthesis path used by the timeline: copy the
      // generated WAV to Materials/ and persist its materials.json manifest.
      final asset = await materialService.addMaterial(
        projectId: projectId,
        sourcePath: sourceWav.path,
        type: MaterialType.audio,
      );
      expect(asset.type, MaterialType.audio);
      expect(asset.duration, const Duration(seconds: 1));
      final storedPath = await materialService.pathOf(projectId, asset.id);
      expect(storedPath, isNotNull);
      expect(
        await File(storedPath!).readAsBytes(),
        await sourceWav.readAsBytes(),
      );

      // Recreate MaterialService to simulate an app/project reopen. Its
      // manifest must restore the stable material ID and playable file path.
      final reopenedMaterials = MaterialService(
        readMediaDuration: (_) async => const Duration(seconds: 1),
      );
      addTearDown(reopenedMaterials.dispose);
      final reopenedPath = await reopenedMaterials.pathOf(projectId, asset.id);
      expect(reopenedPath, isNotNull);
      expect(
        await File(reopenedPath!).readAsBytes(),
        await sourceWav.readAsBytes(),
      );

      final project = Project(
        id: projectId,
        name: 'Irodori audio round trip',
        fps: 12,
        durationSeconds: 2,
        backgroundColor: 0xFFFFFFFF,
        createdAt: DateTime.utc(2026, 12, 7),
        updatedAt: DateTime.utc(2026, 12, 7),
        totalWorkSeconds: 0,
        exportWidth: 128,
        exportHeight: 128,
      );
      final readAloud = AudioClip(
        id: 'read-aloud-1',
        label: '読み上げ: テスト',
        materialId: asset.id,
        startFrame: 3,
        lengthFrames: 12,
        volume: 0.8,
        fadeIn: 0.2,
        fadeOut: 0.3,
        isReadAloud: true,
      );
      final scene = Scene(
        id: sceneId,
        index: 0,
        frames: [for (var i = 0; i < 24; i++) Frame(index: i)],
        audioClips: [readAloud],
      );
      final tiles = TileManager(canvasWidth: 128, canvasHeight: 128);
      addTearDown(tiles.dispose);
      final projectFile = await NiaproSerializer.saveToPath(
        filePath: '${root.path}/project.niapro',
        project: project,
        scenes: [scene],
        tileManager: tiles,
      );

      final restored = NiaproSerializer.loadFromBytes(
        await projectFile.readAsBytes(),
      );
      final restoredClip = restored.scenes.single.audioClips.single;
      expect(restored.project.id, projectId);
      expect(restoredClip.id, readAloud.id);
      expect(restoredClip.materialId, asset.id);
      expect(restoredClip.isReadAloud, isTrue);
      expect(restoredClip.startFrame, 3);
      expect(restoredClip.lengthFrames, 12);
      expect(restoredClip.volume, 0.8);
      expect(restoredClip.fadeIn, 0.2);
      expect(restoredClip.fadeOut, 0.3);

      // The restored scene and restored Materials/ manifest must resolve to a
      // real sound source for the shared preview/export audio pipeline.
      final exportPlan = await buildExportAudioPlan(
        scenes: restored.scenes,
        sourceFps: restored.project.fps,
        pathOf: (id) => reopenedMaterials.pathOf(projectId, id),
      );
      expect(exportPlan.missing, 0);
      expect(exportPlan.sources, hasLength(1));
      final source = exportPlan.sources.single;
      expect(source.path, reopenedPath);
      expect(source.startSeconds, closeTo(0.25, 1e-9));
      expect(source.durationSeconds, closeTo(1.0, 1e-9));
      expect(source.volume, 0.8);
      expect(source.fadeInSeconds, 0.2);
      expect(source.fadeOutSeconds, 0.3);

      // At frame +4 the preview points to the same source position and gain
      // that the export plan uses for this read-aloud clip.
      final preview = previewAudioClipAt(
        elapsedFrames: 4,
        lengthFrames: restoredClip.lengthFrames,
        sourceStartFrame: restoredClip.sourceStartFrame,
        sourceStartFraction: restoredClip.sourceStartFraction,
        rate: restoredClip.playbackRate,
        pitchSemitones: restoredClip.pitchSemitones,
        volume: restoredClip.volume,
        fadeIn: restoredClip.fadeIn,
        fadeOut: restoredClip.fadeOut,
        framesPerSecond: restored.project.fps.toDouble(),
      );
      expect(preview, isNotNull);
      expect(preview!.sourceSeconds, closeTo(4 / 12, 1e-9));
      expect(preview.rate, source.playbackRate);
      expect(preview.pitchSemitones, source.pitchSemitones);
      expect(preview.gain, closeTo(0.8, 1e-9));
    },
  );
}
