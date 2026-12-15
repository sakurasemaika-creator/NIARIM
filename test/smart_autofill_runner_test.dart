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
    for (var frame = 0; frame < 2; frame++) {
      final layer = projectService.addLayer(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: frame,
        type: LayerType.normal,
        name: 'line art',
      );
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

  test('reference layers are every autofill line art, without a cap', () {
    Layer layer(String id, LayerType type, {bool visible = true}) =>
        Layer(id: id, name: id, type: type, isVisible: visible);
    final lineart = [
      for (var i = 0; i < 15; i++)
        layer('line$i', LayerType.autoFillLineart, visible: i.isEven),
    ];
    expect(
      smartAutofillReferenceLayers([
        ...lineart,
        layer('normal', LayerType.normal),
        layer('fill', LayerType.autoFill),
        layer('common', LayerType.common),
      ]).map((l) => l.id),
      [for (var i = 0; i < 15; i++) 'line$i'],
    );

    final normal = [
      for (var i = 0; i < 15; i++) layer('normal$i', LayerType.normal),
    ];
    expect(
      smartAutofillReferenceLayers([
        ...normal,
        layer('hidden', LayerType.normal, visible: false),
        layer('common', LayerType.common),
      ]).map((l) => l.id),
      [for (var i = 0; i < 15; i++) 'normal$i'],
    );
  });

  test('smart autofill fills each part pair below its line art', () async {
    SharedPreferences.setMockInitialValues({});
    PathProviderPlatform.instance = _FakePathProvider(
      '/tmp/niarim_smart_autofill_pair_test',
    );
    final projectService = ProjectService();
    final project = await projectService.createProject(
      name: 'smart autofill pairs',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 64,
      exportHeight: 64,
    );
    final sceneId = projectService.scenesOf(project.id).single.id;
    final tm = projectService.tileManagerOf(project.id);

    Uint8List pixelsWhere(bool Function(int x, int y) line) {
      final pixels = Uint8List(64 * 64 * 4);
      for (var y = 0; y < 64; y++) {
        for (var x = 0; x < 64; x++) {
          if (line(x, y)) pixels[(y * 64 + x) * 4 + 3] = 255;
        }
      }
      return pixels;
    }

    // Neither part layer closes on its own: the hair layer has the
    // outline, the skin layer has the fringe and bundle lines.
    final hairPixels = pixelsWhere((x, y) {
      final dx = x - 32;
      final dy = y - 32;
      final distance = math.sqrt(dx * dx + dy * dy);
      return (distance - 24).abs() < 0.8;
    });
    final skinPixels = pixelsWhere(
      (x, y) =>
          (y == 28 && x >= 9 && x <= 55) || (x == 32 && y >= 9 && y <= 28),
    );

    Layer add(
      int frame,
      int index,
      LayerType type,
      String name, {
      String? partId,
      bool smartAutofill = false,
    }) => projectService.addLayer(
      projectId: project.id,
      sceneId: sceneId,
      frameIndex: frame,
      type: type,
      name: name,
      insertIndex: index,
      partId: partId,
      smartAutofill: smartAutofill,
    );

    // Frame 0: hair already has its pair fill, skin has none. The skin
    // line art is hidden, faded, and blended, but still forms boundary.
    final hairLine = add(
      0,
      0,
      LayerType.autoFillLineart,
      'hair line',
      partId: 'pair-hair',
    );
    final hairFill = add(
      0,
      1,
      LayerType.autoFill,
      'existing hair fill',
      partId: 'pair-hair',
    );
    final skinLine = add(
      0,
      2,
      LayerType.autoFillLineart,
      'skin line',
      partId: 'pair-skin',
    );
    add(0, 3, LayerType.normal, 'below');
    tm.replaceLayerPixels(frameLayerKey(sceneId, 0, hairLine.id), hairPixels);
    tm.replaceLayerPixels(frameLayerKey(sceneId, 0, skinLine.id), skinPixels);
    projectService.updateLayer(
      projectId: project.id,
      sceneId: sceneId,
      frameIndex: 0,
      layer: skinLine.copyWith(
        isVisible: false,
        opacity: 10,
        blendMode: LayerBlendMode.multiply,
      ),
    );

    // Frame 1: an earlier run left dedicated smart fills below all the
    // line art; they move under their own line art instead of multiplying.
    final hairLine1 = add(
      1,
      0,
      LayerType.autoFillLineart,
      'hair line',
      partId: 'pair-hair',
    );
    final skinLine1 = add(
      1,
      1,
      LayerType.autoFillLineart,
      'skin line',
      partId: 'pair-skin',
    );
    final oldHairFill = add(
      1,
      2,
      LayerType.autoFill,
      'old hair smart fill',
      partId: 'pair-hair',
      smartAutofill: true,
    );
    final oldSkinFill = add(
      1,
      3,
      LayerType.autoFill,
      'old skin smart fill',
      partId: 'pair-skin',
      smartAutofill: true,
    );
    tm.replaceLayerPixels(frameLayerKey(sceneId, 1, hairLine1.id), hairPixels);
    tm.replaceLayerPixels(frameLayerKey(sceneId, 1, skinLine1.id), skinPixels);

    final presetService = AutofillPresetService();
    await presetService.init();
    await presetService.addPreset(
      const AutofillPreset(
        id: 'pair-preset',
        name: 'pairs',
        parts: [
          AutofillPart(id: 'pair-hair', name: 'hair', color: 0xFFAA3322),
          AutofillPart(id: 'pair-skin', name: 'skin', color: 0xFFFFD9B0),
        ],
      ),
    );
    final guide = SmartAutofillGuide(partIds: const ['pair-hair', 'pair-skin'])
        .withAnchor(
          SmartAutofillAnchor(
            sceneId: sceneId,
            frameIndex: 0,
            strokes: const [
              SmartAutofillStroke(
                partId: 'pair-hair',
                points: [0.36, 0.28, 0.42, 0.28],
              ),
              SmartAutofillStroke(
                partId: 'pair-skin',
                points: [0.46, 0.66, 0.54, 0.66],
              ),
            ],
          ),
        );

    for (var run = 0; run < 2; run++) {
      final report = await runSmartAutofill(
        projectService: projectService,
        presetService: presetService,
        toneService: ToneService(),
        projectId: project.id,
        guide: guide,
        targets: [(sceneId, 0), (sceneId, 1)],
      );
      expect(report.appliedFrames, 2, reason: 'run $run');
    }

    final frame0 = projectService.storedLayersOf(project.id, sceneId, 0);
    expect(frame0.take(4).map((l) => l.name), [
      'hair line',
      'existing hair fill',
      'skin line',
      'skin',
    ]);
    expect(frame0[1].id, hairFill.id);
    expect(frame0[3].type, LayerType.autoFill);
    expect(frame0[3].partId, 'pair-skin');
    expect(frame0.where((l) => l.type == LayerType.autoFill).length, 2);

    final frame1 = projectService.storedLayersOf(project.id, sceneId, 1);
    expect(frame1.take(4).map((l) => l.id), [
      hairLine1.id,
      oldHairFill.id,
      skinLine1.id,
      oldSkinFill.id,
    ]);
    expect(frame1.where((l) => l.type == LayerType.autoFill).length, 2);

    Future<List<int>> pixelAt(Layer layer, int frame, int x, int y) async {
      final image = await tm.compositeLayerToImage(
        frameLayerKey(sceneId, frame, layer.id),
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      final bytes = data!.buffer.asUint8List();
      final i = (y * 64 + x) * 4;
      return bytes.sublist(i, i + 4);
    }

    expect(await pixelAt(frame0[1], 0, 24, 18), [0xAA, 0x33, 0x22, 0xFF]);
    expect(await pixelAt(frame0[3], 0, 32, 42), [0xFF, 0xD9, 0xB0, 0xFF]);
    expect(await pixelAt(frame1[1], 1, 24, 18), [0xAA, 0x33, 0x22, 0xFF]);
    expect(await pixelAt(frame1[3], 1, 32, 42), [0xFF, 0xD9, 0xB0, 0xFF]);
  });
}
