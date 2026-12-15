import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/smart_autofill_runner.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/smart_autofill.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePathProvider extends PathProviderPlatform {
  final String path;
  _FakePathProvider(this.path);
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

Uint8List _lineArt(int size, double shiftX) {
  final pixels = Uint8List(size * size * 4);
  void black(double x, double y) {
    final px = x.round();
    final py = y.round();
    if (px < 0 || px >= size || py < 0 || py >= size) return;
    pixels[(py * size + px) * 4 + 3] = 255;
  }

  // One natural line-art layer: an outline and the fringe line once.
  for (var a = 0.0; a < math.pi * 2; a += 0.01) {
    black(32 + shiftX + math.cos(a) * 24, 32 + math.sin(a) * 24);
  }
  for (var x = 9; x <= 55; x++) {
    black(x + shiftX, 28.0);
  }
  // A hair-bundle line inside the hair.
  for (var y = 9; y <= 28; y++) {
    black(32 + shiftX, y.toDouble());
  }
  return pixels;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('smart autofill fills parts across frames from one anchor', () async {
    SharedPreferences.setMockInitialValues({});
    PathProviderPlatform.instance = _FakePathProvider(
      '/tmp/niarim_smart_autofill_test',
    );
    final projectService = ProjectService();
    final project = await projectService.createProject(
      name: 'smart autofill',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 64,
      exportHeight: 64,
    );
    final sceneId = projectService.scenesOf(project.id).single.id;
    final tm = projectService.tileManagerOf(project.id);
    String? lineLayerId;
    for (var frame = 0; frame < 2; frame++) {
      final layer = projectService.addLayer(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: frame,
        type: LayerType.normal,
        name: 'line art',
      );
      lineLayerId ??= layer.id;
      tm.replaceLayerPixels(
        frameLayerKey(sceneId, frame, layer.id),
        _lineArt(64, frame * 3.0),
      );
    }

    final presetService = AutofillPresetService();
    await presetService.init();
    await presetService.addPreset(
      const AutofillPreset(
        id: 'smart-preset',
        name: 'smart',
        parts: [
          AutofillPart(id: 'smart-hair', name: 'hair', color: 0xFFAA3322),
          AutofillPart(id: 'smart-skin', name: 'skin', color: 0xFFFFD9B0),
        ],
      ),
    );

    final guide =
        SmartAutofillGuide(
          referenceLayerIds: [lineLayerId!],
          partIds: const ['smart-hair', 'smart-skin'],
        ).withAnchor(
          SmartAutofillAnchor(
            sceneId: sceneId,
            frameIndex: 0,
            strokes: const [
              SmartAutofillStroke(
                partId: 'smart-hair',
                points: [0.36, 0.28, 0.42, 0.28],
              ),
              SmartAutofillStroke(
                partId: 'smart-skin',
                points: [0.46, 0.66, 0.54, 0.66],
              ),
            ],
          ),
        );

    final report = await runSmartAutofill(
      projectService: projectService,
      presetService: presetService,
      toneService: ToneService(),
      projectId: project.id,
      guide: guide,
      targets: [(sceneId, 0), (sceneId, 1)],
    );
    expect(report.appliedFrames, 2);
    expect(report.skippedFrames, 0);
    expect(report.cancelled, isFalse);

    for (var frame = 0; frame < 2; frame++) {
      final layers = projectService.layersOf(project.id, sceneId, frame);
      final lineIndex = layers.indexWhere((l) => l.name == 'line art');
      final smart = layers.where((l) => l.smartAutofill).toList();
      expect(smart.length, 2, reason: 'frame $frame part layers');
      for (final layer in smart) {
        expect(
          layers.indexOf(layer),
          greaterThan(lineIndex),
          reason: 'fill sits below the line art',
        );
        expect(layer.type, LayerType.autoFill);
      }
      Future<List<int>> pixelAt(String partId, int x, int y) async {
        final layer = smart.singleWhere((l) => l.partId == partId);
        final image = await tm.compositeLayerToImage(
          frameLayerKey(sceneId, frame, layer.id),
        );
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        final bytes = data!.buffer.asUint8List();
        final i = (y * 64 + x) * 4;
        return bytes.sublist(i, i + 4);
      }

      final shift = frame * 3;
      expect(await pixelAt('smart-hair', 24 + shift, 18), [
        0xAA,
        0x33,
        0x22,
        0xFF,
      ], reason: 'hair in frame $frame');
      expect(await pixelAt('smart-hair', 42 + shift, 18), [
        0xAA,
        0x33,
        0x22,
        0xFF,
      ], reason: 'the other hair bundle in frame $frame');
      expect(await pixelAt('smart-skin', 32 + shift, 42), [
        0xFF,
        0xD9,
        0xB0,
        0xFF,
      ], reason: 'skin in frame $frame');
      expect(
        (await pixelAt('smart-hair', 2, 2))[3],
        0,
        reason: 'background stays empty in frame $frame',
      );
    }

    // The guide and the smart flag survive the work-file format.
    projectService.setSmartAutofillGuide(project.id, guide);
    final saved = projectService.projects.singleWhere(
      (p) => p.id == project.id,
    );
    expect(saved.smartAutofillGuide?.partIds, ['smart-hair', 'smart-skin']);
    final signature = NiaproSerializer.contentSignature(
      saved,
      projectService.scenesOf(project.id),
    );
    expect(signature, contains('smartAutofillGuide'));
    final smartLayer = projectService
        .layersOf(project.id, sceneId, 0)
        .firstWhere((l) => l.smartAutofill);
    final restored = NiaproSerializer.layerFromJson(
      NiaproSerializer.layerToJson(smartLayer),
    );
    expect(restored.smartAutofill, isTrue);
    expect(restored.partId, smartLayer.partId);
  });
}
