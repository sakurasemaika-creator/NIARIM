import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/export_audio.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/engine/filter_preview.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/models/effect_filter_instance.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/services/export_storage.dart';

/// Regressions from the canvas / timeline / filter / export debug pass
/// (2026-12-13): an export starting part-way through a clip restarted its
/// fades, and the unsharp-mask preview used its canvas-pixel radius
/// unscaled on the smaller preview.
void main() {
  group('export sound fades', () {
    late Directory dir;
    late String file;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('niarim-fade-window-');
      file = (File('${dir.path}/a.wav')..writeAsBytesSync([0])).path;
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('a window starting mid-clip keeps the fades where they are', () async {
      // 10 fps; the clip runs frames 0-49 (5 s), fading in over 0.5 s and
      // out over the last 1 s. Exporting frames 45-49 starts 4.5 s into
      // the clip, half-way through its fade-out.
      final scene = Scene(
        id: 's1',
        index: 0,
        frames: [for (var f = 0; f < 50; f++) Frame(index: f)],
        audioClips: const [
          AudioClip(
            id: 'c1',
            label: 'a',
            materialId: 'a',
            startFrame: 0,
            lengthFrames: 50,
            volume: 0.8,
            fadeIn: 0.5,
            fadeOut: 1,
          ),
        ],
      );
      final plan = await buildExportAudioPlan(
        scenes: [scene],
        sourceFps: 10,
        window: const ExportWindow(sceneId: 's1', start: 45, end: 49),
        pathOf: (_) async => file,
      );
      final source = plan.sources.single;
      expect(source.startSeconds, closeTo(0, 1e-9));
      expect(source.sourceSeconds, closeTo(4.5, 1e-9));
      expect(source.durationSeconds, closeTo(0.5, 1e-9));
      expect(source.elapsedSeconds, closeTo(4.5, 1e-9));
      // The preview's gain there is 0.8 * (5 - 4.5) / 1 = 0.4, falling to
      // silence; the export's filters must say the same, not restart the
      // fade-in from silence and never reach the fade-out.
      final filters = AudioClipEnvelope.ffmpegFilters(
        clipSeconds: source.clipSeconds,
        durationSeconds: source.durationSeconds,
        volume: source.volume,
        fadeInSeconds: source.fadeInSeconds,
        fadeOutSeconds: source.fadeOutSeconds,
        elapsedSeconds: source.elapsedSeconds,
      );
      expect(filters, hasLength(1));
      expect(filters.single, contains("volume='0.800000*"));
      expect(filters.single, contains('min(1,(4.500000+t)/0.500000)'));
      expect(filters.single, contains('max(0,min(1,(0.500000-t)/1.000000))'));
      expect(filters.single, contains(':eval=frame'));
      expect(
        AudioClipEnvelope.gainAt(
          elapsedSeconds: 4.5,
          clipSeconds: 5,
          volume: 0.8,
          fadeInSeconds: 0.5,
          fadeOutSeconds: 1,
        ),
        closeTo(0.4, 1e-9),
      );
    });

    test('a clip that began before its scene is already fading in', () async {
      final scene = Scene(
        id: 's1',
        index: 0,
        frames: [for (var f = 0; f < 20; f++) Frame(index: f)],
        audioClips: const [
          AudioClip(
            id: 'c1',
            label: 'a',
            materialId: 'a',
            startFrame: -5,
            lengthFrames: 20,
            volume: 1,
            fadeIn: 1,
          ),
        ],
      );
      final plan = await buildExportAudioPlan(
        scenes: [scene],
        sourceFps: 10,
        pathOf: (_) async => file,
      );
      final source = plan.sources.single;
      expect(source.elapsedSeconds, closeTo(0.5, 1e-9));
      final args = exportAudioSourceArguments(source, '/out.wav');
      final filters = args[args.indexOf('-af') + 1];
      expect(filters, contains('min(1,(0.500000+t)/1.000000)'));
      expect(filters, isNot(contains('afade=t=in')));
    });
  });

  group('filter preview', () {
    test('unsharp mask radius scales with the preview like the blur', () {
      // A step edge; at scale 0.25 a canvas radius of 8 is a preview
      // radius of 2, so the preview must match applying radius 2 to the
      // preview pixels, not radius 8.
      const width = 32;
      const height = 4;
      final data = Uint8List(width * height * 4);
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final i = (y * width + x) * 4;
          final v = x < width ~/ 2 ? 40 : 210;
          data[i] = v;
          data[i + 1] = v;
          data[i + 2] = v;
          data[i + 3] = 255;
        }
      }
      const filter = FilterDef(
        id: 'unsharp',
        name: 'unsharp',
        kind: FilterKind.unsharpMask,
        strength: 8,
        edgeStrength: 1.5,
      );
      final preview = runFilterPreview((
        filter: filter,
        data: Uint8List.fromList(data),
        width: width,
        height: height,
        scale: 0.25,
        canvasWidth: width * 4,
        canvasHeight: height * 4,
        mask: null,
        background: null,
        frameIndex: 0,
      ));
      final expected = FilterEngine().applyUnsharpMask(
        Uint8List.fromList(data),
        width,
        height,
        2,
        1.5,
      );
      final unscaled = FilterEngine().applyUnsharpMask(
        Uint8List.fromList(data),
        width,
        height,
        8,
        1.5,
      );
      expect(preview, expected);
      expect(preview, isNot(unscaled));
    });
  });

  group('video export repeated frames', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    const hwChannel = MethodChannel('com.niarim.niarim/hw_video_encoder');
    late Directory root;
    late List<List<int>> handedFrames;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('niarim-noise-repeat-');
      handedFrames = [];
      ExportStorage.invalidate();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(pathChannel, (_) async => root.path);
      messenger.setMockMethodCallHandler(hwChannel, (call) async {
        final args = Map<Object?, Object?>.from(call.arguments as Map);
        handedFrames = [
          for (final path in (args['framePaths']! as List).cast<String>())
            File(path).readAsBytesSync(),
        ];
        File(args['outputPath']! as String).writeAsBytesSync([0, 0, 0, 0]);
        return null;
      });
    });
    tearDown(() async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(pathChannel, null);
      messenger.setMockMethodCallHandler(hwChannel, null);
      ExportStorage.invalidate();
      if (await root.exists()) await root.delete(recursive: true);
    });

    test('MP4 redraws a repeated frame when a noise effect is on', () async {
      // One source frame at 2 fps exported at 8 fps is four output frames
      // of the same drawing; the noise effect draws fresh noise each
      // time (as the GIF export already did), so no two handed frames
      // are the same picture.
      const w = 64, h = 36;
      const layer = Layer(id: 'Layer0001', name: 'L', type: LayerType.normal);
      final tiles = TileManager(canvasWidth: w, canvasHeight: h);
      addTearDown(tiles.dispose);
      final pixels = Uint8List(w * h * 4);
      for (var i = 0; i < pixels.length; i += 4) {
        pixels
          ..[i] = 128
          ..[i + 1] = 128
          ..[i + 2] = 128
          ..[i + 3] = 255;
      }
      tiles.replaceLayerPixels(frameLayerKey('Scene0001', 0, layer.id), pixels);
      await ExportEngine().exportMp4(
        projectName: 'Clip',
        scenes: const [
          Scene(
            id: 'Scene0001',
            index: 0,
            frames: [
              Frame(index: 0, layers: [layer]),
            ],
            effectFilters: [
              EffectFilterInstance(
                id: 'Noise',
                type: EffectFilterType.noise,
                startFrame: 0,
                endFrame: 0,
                param1: 10,
              ),
            ],
          ),
        ],
        tileManager: tiles,
        fps: 8,
        sourceFps: 2,
        drawingWidth: w,
        drawingHeight: h,
        width: w,
        height: h,
        backgroundColor: 0xFFFFFFFF,
      );
      expect(handedFrames, hasLength(4));
      for (var i = 1; i < handedFrames.length; i++) {
        expect(handedFrames[i], isNot(handedFrames[i - 1]));
      }
    });
  });
}
