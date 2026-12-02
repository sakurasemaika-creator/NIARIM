import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/custom_automation_executor.dart';
import 'package:niarim/engine/custom_automation_filter_runner.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/models/custom_automation.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/recorded_filter_apply_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

/// フィルター・色調整・明度で透過も、レイヤーのロックと不透明度ロックを守る
/// （レイヤーの仕様：ロックは移動・描画・編集を禁止、不透明度ロックは透明な
/// 所へ描かない）。以前はキャンバスのツールだけが守り、フィルターの適用・
/// 自動操作の再生・記録したフィルターの再生は、不透明度ロックのレイヤーの
/// 透明な所へぼかしを広げ、明度で透過はロックしたレイヤーの絵も変えた。
///
/// 絵は32×32の透明な紙の真ん中に、左が赤・右が青の不透明な四角。ぼかしは
/// 四角の外へ広がり（不透明度が変わる）、2色を混ぜる（色が変わる）。
const _size = 32;
const _scene = 'Scene0001';

Uint8List _picture() {
  final out = Uint8List(_size * _size * 4);
  for (var y = 8; y < 24; y++) {
    for (var x = 8; x < 24; x++) {
      final i = (y * _size + x) * 4;
      if (x < 16) {
        out
          ..[i] = 230
          ..[i + 3] = 255;
      } else {
        out
          ..[i + 2] = 230
          ..[i + 3] = 255;
      }
    }
  }
  return out;
}

const _blur = FilterDef(
  id: 'lock-test-blur',
  name: 'Blur',
  kind: FilterKind.gaussianBlur,
  strength: 6,
);

class _Work {
  _Work(this.projects, this.id, this.layerId);

  final ProjectService projects;
  final String id;
  final String layerId;

  String get key => projects.tileKeyFor(id, _scene, 0, layerId);

  Layer get layer =>
      projects.layersOf(id, _scene, 0).singleWhere((l) => l.id == layerId);

  void lock({bool locked = false, bool opacity = false}) {
    projects.updateLayer(
      projectId: id,
      sceneId: _scene,
      frameIndex: 0,
      layer: layer.copyWith(isLocked: locked, opacityLocked: opacity),
      recordUndo: false,
    );
  }

  Future<Uint8List> pixels() async {
    final image = await projects.tileManagerOf(id).compositeLayerToImage(key);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return Uint8List.fromList(data!.buffer.asUint8List());
  }
}

Future<_Work> _work({UndoManager? undo}) async {
  SharedPreferences.setMockInitialValues({});
  final projects = ProjectService();
  if (undo != null) projects.setUndoManager(undo);
  addTearDown(projects.dispose);
  final project = await projects.createProject(
    name: 'lock',
    fps: 1,
    durationSeconds: 1,
    backgroundColor: 0,
    exportWidth: _size,
    exportHeight: _size,
  );
  final layer = projects.layersOf(project.id, _scene, 0).single;
  final work = _Work(projects, project.id, layer.id);
  projects.tileManagerOf(project.id).replaceLayerPixels(work.key, _picture());
  return work;
}

/// The ways a filter changes a layer's picture in place.
final _ways = <String, Future<void> Function(_Work work)>{
  'filter panel (replaceLayerPixels)': (work) async {
    // The panel computes the filter and writes it with the layer's locks.
    final result = applyDrawFilterForFrameInIsolate((
      await work.pixels(),
      _size,
      _size,
      _blur,
      null,
      0,
    ));
    work.projects.replaceLayerPixels(
      projectId: work.id,
      sceneId: _scene,
      frameIndex: 0,
      layerId: work.layerId,
      pixels: result,
      honorLayerLocks: true,
    );
  },
  'recorded filter replay': (work) => RecordedFilterApplyService.apply(
    projectService: work.projects,
    projectId: work.id,
    sceneId: _scene,
    frameIndex: 0,
    layerId: work.layerId,
    filterSnapshot: _blur.toJson(),
  ),
  'automation filter step': (work) => CustomAutomationFilterRunner.apply(
    projectService: work.projects,
    projectId: work.id,
    sceneId: _scene,
    frameIndex: 0,
    sourceLayerId: work.layerId,
    filter: _blur,
  ),
  'automation playback': (work) => CustomAutomationExecutor.executeCanvas(
    automation: _automation('canvas.filterApply', {'filter': _blur.toJson()}),
    scope: CustomAutomationExecutionScope.currentFrame,
    projectService: work.projects,
    projectId: work.id,
    sceneId: _scene,
    currentFrame: 0,
    currentLayerId: work.layerId,
    handleCanvasStateCommand: (_, _) async {},
  ),
};

CustomAutomation _automation(String command, Map<String, Object?> args) =>
    CustomAutomation(
      id: 'lock-test',
      name: 'Lock test',
      steps: [
        CustomAutomationStep(
          id: 'step',
          surface: CustomAutomationSurface.canvas,
          command: command,
          label: command,
          args: args,
          recordedFrame: 0,
        ),
      ],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

/// The cause of what [body] threw (the automation wraps it).
Future<Object?> _thrown(Future<void> Function() body) async {
  try {
    await body();
  } catch (error) {
    return error is CustomAutomationExecutionException ? error.cause : error;
  }
  return null;
}

void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final MapEntry(key: way, value: apply) in _ways.entries) {
    test('$way: an opacity-locked layer keeps the opacity of every pixel, '
        'and the filter still changes the colours', () async {
      final work = await _work();
      final before = await work.pixels();

      // Unlocked, the blur spreads outside the square (the reference).
      await apply(work);
      final free = await work.pixels();
      var spreadOutside = 0;
      for (var i = 3; i < free.length; i += 4) {
        if (before[i] == 0 && free[i] != 0) spreadOutside++;
      }
      expect(spreadOutside, greaterThan(0), reason: 'the blur did not spread');

      // Opacity-locked.
      work.projects.tileManagerOf(work.id).replaceLayerPixels(work.key, before);
      work.lock(opacity: true);
      await apply(work);
      final locked = await work.pixels();
      var colourChanged = 0;
      for (var i = 0; i < locked.length; i += 4) {
        expect(
          locked[i + 3],
          before[i + 3],
          reason: 'the opacity of pixel ${i ~/ 4} changed',
        );
        if (locked[i] != before[i] || locked[i + 2] != before[i + 2]) {
          colourChanged++;
        }
      }
      expect(
        colourChanged,
        greaterThan(0),
        reason: 'the filter did nothing on the opacity-locked layer',
      );
    });

    test('$way: a locked layer is left as it is', () async {
      final work = await _work();
      final before = await work.pixels();
      work.lock(locked: true);
      final error = await _thrown(() => apply(work));
      if (way != 'filter panel (replaceLayerPixels)') {
        expect(error, isA<LayerLockedException>());
        expect((error! as LayerLockedException).opacity, isFalse);
      }
      expect(await work.pixels(), orderedEquals(before));
    });
  }

  test('replaceLayerPixels with the locks says whether it wrote', () async {
    final work = await _work();
    final before = await work.pixels();
    final white = Uint8List(_size * _size * 4)..fillRange(0, _size * 4, 255);
    work.lock(locked: true);
    expect(
      work.projects.replaceLayerPixels(
        projectId: work.id,
        sceneId: _scene,
        frameIndex: 0,
        layerId: work.layerId,
        pixels: white,
        honorLayerLocks: true,
      ),
      isFalse,
    );
    expect(await work.pixels(), orderedEquals(before));
    // A layer drawn again from its own data (a text layer) does not pass
    // the locks and is written.
    expect(
      work.projects.replaceLayerPixels(
        projectId: work.id,
        sceneId: _scene,
        frameIndex: 0,
        layerId: work.layerId,
        pixels: white,
      ),
      isTrue,
    );
    expect(await work.pixels(), orderedEquals(white));
  });

  test('an opacity-locked filter is one Undo step and Undo puts the picture '
      'back', () async {
    final undo = UndoManager();
    final work = await _work(undo: undo);
    final before = await work.pixels();
    work.lock(opacity: true);
    await _ways['recorded filter replay']!(work);
    expect(await work.pixels(), isNot(orderedEquals(before)));
    undo.undo();
    expect(await work.pixels(), orderedEquals(before));
  });

  for (final locks in [
    (locked: true, opacity: false),
    (locked: false, opacity: true),
  ]) {
    final name = locks.locked ? 'locked' : 'opacity-locked';
    test('Transparency from Brightness refuses a $name layer (directly and '
        'in automation playback)', () async {
      final work = await _work();
      final before = await work.pixels();
      work.lock(locked: locks.locked, opacity: locks.opacity);
      final direct = await _thrown(
        () => work.projects.applyBrightnessToAlpha(
          projectId: work.id,
          sceneId: _scene,
          frameIndex: 0,
          layerId: work.layerId,
          grayMode: false,
        ),
      );
      expect(direct, isA<LayerLockedException>());
      expect((direct! as LayerLockedException).opacity, locks.opacity);
      final played = await _thrown(
        () => CustomAutomationExecutor.executeCanvas(
          automation: _automation('canvas.brightnessToAlpha', {
            'grayMode': false,
          }),
          scope: CustomAutomationExecutionScope.currentFrame,
          projectService: work.projects,
          projectId: work.id,
          sceneId: _scene,
          currentFrame: 0,
          currentLayerId: work.layerId,
          handleCanvasStateCommand: (_, _) async {},
        ),
      );
      expect(played, isA<LayerLockedException>());
      expect(await work.pixels(), orderedEquals(before));
    });
  }

  test(
    'Transparency from Brightness still works on a layer without locks',
    () async {
      final work = await _work();
      final white = Uint8List(_size * _size * 4)
        ..fillRange(0, _size * _size * 4, 255);
      work.projects.tileManagerOf(work.id).replaceLayerPixels(work.key, white);
      await work.projects.applyBrightnessToAlpha(
        projectId: work.id,
        sceneId: _scene,
        frameIndex: 0,
        layerId: work.layerId,
        grayMode: true,
      );
      final after = await work.pixels();
      expect(after[3], lessThan(255));
    },
  );
}
