import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/autofill_batch_runner.dart';
import 'package:niarim/engine/autofill_engine.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/autofill_gradient.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/models/layer.dart';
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

const _size = 12;
const _scene = 'Scene0001';
const _red = 0xFFFF0000;
const _black = 0xFF000000;
const _fill = 0xFF22AA44;

/// A closed square of black lines with a half-covered (anti-aliased) edge.
Uint8List _blackSquare() {
  final pixels = Uint8List(_size * _size * 4);
  void ink(int x, int y, int alpha) => pixels[(y * _size + x) * 4 + 3] = alpha;
  for (var i = 2; i <= 9; i++) {
    ink(i, 2, 255);
    ink(i, 9, 255);
    ink(2, i, 255);
    ink(9, i, 255);
  }
  for (var i = 3; i <= 8; i++) {
    ink(i, 1, 128);
  }
  return pixels;
}

AutofillPreset _preset(int lineColor) => AutofillPreset(
  id: 'reset',
  name: 'reset',
  parts: [
    AutofillPart(
      id: 'reset_part',
      name: 'reset',
      color: _fill,
      lineColor: lineColor,
      lineOpacity: 80,
    ),
  ],
);

Future<Uint8List> _pixels(TileManager tm, String key) async {
  final image = await tm.compositeLayerToImage(key);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// The layer state that a run could change, to compare between runs.
List<Object?> _state(Layer l) => [
  l.id,
  l.type,
  l.name,
  l.opacity,
  l.blendMode,
  l.isVisible,
  l.isLocked,
  l.opacityLocked,
  l.hasClipping,
  l.parentFolderId,
  l.needsAutofillUpdate,
  l.partId,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final mode in AutofillMode.values) {
    test('line colour changed to red and back to black leaves the lines '
        'black ($mode)', () async {
      SharedPreferences.setMockInitialValues({});
      PathProviderPlatform.instance = _FakePathProvider(
        '/tmp/niarim_autofill_line_reset_${mode.name}',
      );
      final ps = ProjectService();
      final project = await ps.createProject(
        name: 'line colour reset',
        fps: 1,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _size,
        exportHeight: _size,
      );
      final created = ps.addLayer(
        projectId: project.id,
        sceneId: _scene,
        frameIndex: 0,
        type: LayerType.autoFillLineart,
        name: 'lineart',
      );
      ps.assignAutofillPart(
        projectId: project.id,
        sceneId: _scene,
        frameIndex: 0,
        lineartLayerId: created.id,
        partId: 'reset_part',
        lineartName: 'reset',
        fillName: 'reset',
      );
      final tm = ps.tileManagerOf(project.id);
      final lineKey = frameLayerKey(_scene, 0, created.id);
      final drawn = _blackSquare();
      tm.replaceLayerPixels(lineKey, drawn);

      final presets = AutofillPresetService();
      await presets.init();
      await presets.addPreset(_preset(_black));

      Future<void> run(AutofillMode m) async {
        final lineart = ps
            .layersOf(project.id, _scene, 0)
            .firstWhere((l) => l.id == created.id);
        expect(
          await runAutofillForLayer(
            projectService: ps,
            presetService: presets,
            toneService: ToneService(),
            projectId: project.id,
            sceneId: _scene,
            frameIndex: 0,
            lineartLayer: lineart,
            mode: m,
          ),
          AutofillBatchResult.applied,
        );
      }

      // The first run makes the autofill layer (always from the lines).
      await run(AutofillMode.repaint);

      await presets.updatePreset(_preset(_red));
      await run(mode);
      final red = await _pixels(tm, lineKey);
      for (var i = 0; i < red.length; i += 4) {
        final a = drawn[i + 3];
        expect(red[i + 3], a, reason: 'pixel ${i ~/ 4} keeps its opacity');
        expect(red.sublist(i, i + 3), [
          (255 * a + 127) ~/ 255,
          0,
          0,
        ], reason: 'pixel ${i ~/ 4} is red');
      }
      final layersAfterRed = ps.layersOf(project.id, _scene, 0);
      final fillAfterRed = layersAfterRed[1];
      expect(fillAfterRed.type, LayerType.autoFill);
      final fillPixelsAfterRed = await _pixels(
        tm,
        frameLayerKey(_scene, 0, fillAfterRed.id),
      );

      await presets.updatePreset(_preset(_black));
      await run(mode);

      // The lines are black again, with their shape and opacity unchanged.
      expect(await _pixels(tm, lineKey), drawn);
      // Nothing else changed: the layers, their settings and the fill.
      final layersAfterBlack = ps.layersOf(project.id, _scene, 0);
      expect(
        layersAfterBlack.map(_state).toList(),
        layersAfterRed.map(_state).toList(),
      );
      expect(layersAfterBlack[0].opacity, 80);
      expect(
        await _pixels(tm, frameLayerKey(_scene, 0, fillAfterRed.id)),
        fillPixelsAfterRed,
      );
      final centre = (5 * _size + 5) * 4;
      expect(fillPixelsAfterRed.sublist(centre, centre + 4), [
        0x22,
        0xAA,
        0x44,
        0xFF,
      ]);
    });
  }

  group('recolorLineartIfNeeded', () {
    final engine = AutofillEngine();
    Uint8List? recolour(Uint8List lines, AutofillPart part) =>
        engine.recolorLineartIfNeeded(
          lineartData: lines,
          width: _size,
          height: _size,
          part: part,
        );
    const black = AutofillPart(id: 'p', name: 'p', color: _fill);
    const red = AutofillPart(id: 'p', name: 'p', color: _fill, lineColor: _red);

    test('leaves lines alone when they already have the colour', () {
      final lines = _blackSquare();
      expect(recolour(lines, black), isNull);
      final redLines = recolour(lines, red)!;
      expect(recolour(redLines, red), isNull);
      const sameAsFill = AutofillPart(
        id: 'p',
        name: 'p',
        color: _fill,
        lineColorMode: AutofillLineColorMode.sameAsFill,
      );
      expect(recolour(recolour(lines, sameAsFill)!, sameAsFill), isNull);
      const trace = AutofillPart(
        id: 'p',
        name: 'p',
        color: _fill,
        lineColorMode: AutofillLineColorMode.traceAdjust,
        traceLightness: -20,
      );
      expect(recolour(recolour(lines, trace)!, trace), isNull);
    });

    test('recolours lines that are not in the colour, black included', () {
      final lines = _blackSquare();
      final redLines = recolour(lines, red)!;
      expect(redLines, isNot(lines));
      expect(recolour(redLines, black), lines);
      expect(
        engine.recolorLineart(
          lineartData: redLines,
          width: _size,
          height: _size,
          part: black,
        ),
        lines,
      );
      // A line colour that follows a gradient is always worked out.
      final gradient = AutofillPart(
        id: 'p',
        name: 'p',
        color: _fill,
        lineColorMode: AutofillLineColorMode.sameAsFill,
        gradient: AutofillGradient(
          colors: const [_red, _fill],
          stops: const [0, 1],
        ),
      );
      expect(recolour(lines, gradient), isNotNull);
    });
  });
}
