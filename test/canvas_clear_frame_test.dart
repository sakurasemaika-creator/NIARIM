// フレーム全消し（キャンバス上部バーの反転ボタンの隣・設定/編集メニュー）と
// レイヤーごとの全消しの確認。
//
// - フレーム全消しは、そのフレーム自身の描画レイヤー（通常・自動塗り・
//   自動塗り用線画、非表示のものも含む）の絵をまとめて消し、1手で
//   取り消せる。ロック・不透明度ロックのレイヤー、共通レイヤー、文字は
//   残る。ほかのフレームは変わらない。
// - 消せる絵が無ければ何もせず、履歴にも積まない。
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/models/layer.dart';
import 'package:niarim/services/project_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

const _w = 240;
const _h = 160;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  Uint8List layerBytes(TileManager tm, String key) {
    final out = Uint8List(_w * _h * 4);
    const size = TileManager.tileSize;
    for (var ty = 0; ty * size < _h; ty++) {
      for (var tx = 0; tx * size < _w; tx++) {
        final tile = tm.getTile(key, tx, ty);
        if (tile == null) continue;
        for (var y = ty * size; y < _h && y < (ty + 1) * size; y++) {
          final x1 = (tx + 1) * size < _w ? (tx + 1) * size : _w;
          final row = (y - ty * size) * size * 4;
          out.setRange((y * _w + tx * size) * 4, (y * _w + x1) * 4, tile, row);
        }
      }
    }
    return out;
  }

  Uint8List painted(int r, int g, int b) {
    final rgba = Uint8List(_w * _h * 4);
    for (var i = 0; i < _w * _h; i++) {
      rgba.setAll(i * 4, [r, g, b, 255]);
    }
    return rgba;
  }

  Future<
    ({
      ProjectService projects,
      app_undo.UndoManager undo,
      String projectId,
      String sceneId,
    })
  >
  openProject(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final projects = ProjectService();
    final undo = app_undo.UndoManager();
    projects.setUndoManager(undo);
    final project = (await tester.runAsync(
      () => projects.createProject(
        name: 'clear frame',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _w,
        exportHeight: _h,
      ),
    ))!;
    return (
      projects: projects,
      undo: undo,
      projectId: project.id,
      sceneId: projects.scenesOf(project.id).first.id,
    );
  }

  testWidgets(
    'clears the frame drawing layers (hidden included) as one undo step; '
    'locked, common and text layers and other frames stay',
    (tester) async {
      final s = await openProject(tester);
      final projects = s.projects;
      final tm = projects.tileManagerOf(s.projectId);

      Layer add(LayerType type, String name) => projects.addLayer(
        projectId: s.projectId,
        sceneId: s.sceneId,
        frameIndex: 0,
        type: type,
        name: name,
      );
      void setFlags(Layer layer, {bool? visible, bool? locked, bool? opacity}) {
        projects.updateLayer(
          projectId: s.projectId,
          sceneId: s.sceneId,
          frameIndex: 0,
          layer: layer.copyWith(
            isVisible: visible,
            isLocked: locked,
            opacityLocked: opacity,
          ),
          recordUndo: false,
        );
      }

      final base = projects.layersOf(s.projectId, s.sceneId, 0).first;
      final hidden = add(LayerType.normal, 'hidden');
      setFlags(hidden, visible: false);
      final autofill = add(LayerType.autoFill, 'autofill');
      final locked = add(LayerType.normal, 'locked');
      setFlags(locked, locked: true);
      final opacityLocked = add(LayerType.normal, 'opacity locked');
      setFlags(opacityLocked, opacity: true);
      final common = add(LayerType.common, 'common');
      final text = projects.addTextLayer(
        projectId: s.projectId,
        sceneId: s.sceneId,
        frameIndex: 0,
        text: 'A',
        position: const Offset(10, 10),
        nameFor: (n) => 'text $n',
      );

      // A second frame with its own drawing.
      projects.addFrame(s.projectId, s.sceneId);
      final otherFrameLayer = projects
          .storedLayersOf(s.projectId, s.sceneId, 1)
          .first;

      final paint = <String, Uint8List>{};
      void paintLayer(Layer layer, int frameIndex, int r, int g, int b) {
        final key = projects.tileKeyFor(
          s.projectId,
          s.sceneId,
          frameIndex,
          layer.id,
        );
        paint[key] = painted(r, g, b);
        tm.replaceLayerPixels(key, paint[key]!);
      }

      paintLayer(base, 0, 200, 20, 30);
      paintLayer(hidden, 0, 20, 200, 30);
      paintLayer(autofill, 0, 20, 30, 200);
      paintLayer(locked, 0, 200, 200, 30);
      paintLayer(opacityLocked, 0, 200, 30, 200);
      paintLayer(common, 0, 30, 200, 200);
      paintLayer(text, 0, 90, 90, 90);
      paintLayer(otherFrameLayer, 1, 10, 10, 10);

      String keyOf(Layer layer, [int frameIndex = 0]) =>
          projects.tileKeyFor(s.projectId, s.sceneId, frameIndex, layer.id);
      bool isClear(Layer layer, [int frameIndex = 0]) =>
          layerBytes(tm, keyOf(layer, frameIndex)).every((b) => b == 0);
      bool isPainted(Layer layer, [int frameIndex = 0]) => listEquals(
        layerBytes(tm, keyOf(layer, frameIndex)),
        paint[keyOf(layer, frameIndex)],
      );

      final summary = projects.frameClearSummary(
        projectId: s.projectId,
        sceneId: s.sceneId,
        frameIndex: 0,
      );
      expect(summary.clearableLayers, 3, reason: 'base, hidden, autofill');
      expect(summary.lockedLayers, 2, reason: 'locked and opacity-locked');

      s.undo.clear();
      final result = projects.clearFramePixels(
        projectId: s.projectId,
        sceneId: s.sceneId,
        frameIndex: 0,
      );
      expect(result.clearedLayers, 3);
      expect(result.lockedLayers, 2);
      expect(isClear(base), isTrue);
      expect(isClear(hidden), isTrue, reason: 'hidden layers are cleared too');
      expect(isClear(autofill), isTrue);
      expect(isPainted(locked), isTrue, reason: 'locked stays');
      expect(isPainted(opacityLocked), isTrue, reason: 'opacity-locked stays');
      expect(isPainted(common), isTrue, reason: 'common is shared, stays');
      expect(isPainted(text), isTrue, reason: 'text redraws itself, stays');
      expect(
        isPainted(otherFrameLayer, 1),
        isTrue,
        reason: 'the other frame is untouched',
      );
      expect(s.undo.undoCount, 1, reason: 'one step for the whole frame');

      s.undo.undo();
      expect(isPainted(base), isTrue);
      expect(isPainted(hidden), isTrue);
      expect(isPainted(autofill), isTrue);
      expect(s.undo.canUndo, isFalse);

      s.undo.redo();
      expect(isClear(base), isTrue);
      expect(isClear(hidden), isTrue);
      expect(isClear(autofill), isTrue);
      expect(isPainted(locked), isTrue);
    },
  );

  testWidgets('nothing to clear: no change and no undo step', (tester) async {
    final s = await openProject(tester);
    final projects = s.projects;
    final base = projects.layersOf(s.projectId, s.sceneId, 0).first;

    // An empty frame.
    s.undo.clear();
    expect(
      projects
          .frameClearSummary(
            projectId: s.projectId,
            sceneId: s.sceneId,
            frameIndex: 0,
          )
          .clearableLayers,
      0,
    );
    expect(
      projects
          .clearFramePixels(
            projectId: s.projectId,
            sceneId: s.sceneId,
            frameIndex: 0,
          )
          .clearedLayers,
      0,
    );
    expect(s.undo.canUndo, isFalse);

    // Only a locked layer has a drawing.
    final tm = projects.tileManagerOf(s.projectId);
    tm.replaceLayerPixels(
      projects.tileKeyFor(s.projectId, s.sceneId, 0, base.id),
      painted(1, 2, 3),
    );
    projects.updateLayer(
      projectId: s.projectId,
      sceneId: s.sceneId,
      frameIndex: 0,
      layer: base.copyWith(isLocked: true),
      recordUndo: false,
    );
    final summary = projects.frameClearSummary(
      projectId: s.projectId,
      sceneId: s.sceneId,
      frameIndex: 0,
    );
    expect(summary.clearableLayers, 0);
    expect(summary.lockedLayers, 1);
    expect(
      projects
          .clearFramePixels(
            projectId: s.projectId,
            sceneId: s.sceneId,
            frameIndex: 0,
          )
          .clearedLayers,
      0,
    );
    expect(s.undo.canUndo, isFalse);
  });
}
