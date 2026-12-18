import 'helpers/project_storage.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/services/project_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 素材レイヤーの「描画内容をクリア」は、その1フレームだけ素材が
/// なくなって前後はそのまま（所有者の依頼、2026-12-18）。真ん中では
/// クリップが前後に分かれ、端では範囲が縮み、1フレームだけなら消える。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  late ProjectService ps;
  late UndoManager undo;
  late String id;
  late String scene;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ps = ProjectService();
    await ps.init();
    undo = UndoManager();
    ps.setUndoManager(undo);
    final project = await ps.createProject(
      name: 'clear-material',
      fps: 4,
      durationSeconds: 2,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 32,
      exportHeight: 32,
    );
    id = project.id;
    scene = ps.scenesOf(id).first.id;
  });

  Layer addMaterial({
    LayerType type = LayerType.timelineVideo,
    int rangeStart = 1,
    int rangeEnd = 7,
    LayerRangeMode rangeMode = LayerRangeMode.frameRange,
  }) {
    final layer = ps.addLayer(
      projectId: id,
      sceneId: scene,
      frameIndex: 0,
      type: type,
      name: '素材',
    );
    final placed = layer.copyWith(
      rangeMode: rangeMode,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
      sourceTrimStart: 10,
      sourceTrimEnd: 20,
    );
    ps.updateLayer(
      projectId: id,
      sceneId: scene,
      frameIndex: 0,
      layer: placed,
      recordUndo: false,
    );
    return placed;
  }

  List<Layer> materialsAt(int frame) => [
    for (final l in ps.layersOf(id, scene, frame))
      if (l.name == '素材') l,
  ];

  bool clear(int frame, String layerId) => ps.clearLayerPixels(
    projectId: id,
    sceneId: scene,
    frameIndex: frame,
    layerId: layerId,
  );

  test('真ん中を消すと前後に分かれ、そのフレームだけなくなる', () {
    final material = addMaterial();
    expect(clear(2, material.id), isTrue);
    expect(materialsAt(1), hasLength(1));
    expect(materialsAt(2), isEmpty);
    expect(materialsAt(3), hasLength(1));
    final left = materialsAt(1).single;
    final right = materialsAt(3).single;
    expect(left.id, material.id);
    expect(left.rangeEnd, 2);
    expect(left.sourceTrimEnd, 11);
    expect(right.id, isNot(material.id));
    expect(right.rangeStart, 4);
    expect(right.rangeEnd, 7);
    // 動画の再生位置は前後でつながる（消えたフレームの分だけ進む）。
    expect(right.sourceTrimStart, 13);
    expect(right.sourceTrimEnd, 20);
    // 1手で取り消せる。
    undo.undo(projectId: id);
    expect(materialsAt(2).single.id, material.id);
    expect(materialsAt(3).single.id, material.id);
  });

  test('先頭を消すと範囲が縮み、再生位置が1フレーム進む', () {
    final material = addMaterial();
    expect(clear(0, material.id), isTrue);
    expect(materialsAt(0), isEmpty);
    final rest = materialsAt(1).single;
    expect(rest.id, material.id);
    expect(rest.rangeStart, 2);
    expect(rest.sourceTrimStart, 11);
  });

  test('末尾を消すと範囲が縮む', () {
    final material = addMaterial();
    expect(clear(6, material.id), isTrue);
    expect(materialsAt(6), isEmpty);
    final rest = materialsAt(5).single;
    expect(rest.rangeEnd, 6);
    expect(rest.sourceTrimEnd, 15);
  });

  test('1フレームだけの素材は消える', () {
    final material = addMaterial(rangeStart: 3, rangeEnd: 3);
    expect(clear(2, material.id), isTrue);
    for (var f = 0; f < 8; f++) {
      expect(materialsAt(f), isEmpty, reason: 'frame $f');
    }
    undo.undo(projectId: id);
    expect(materialsAt(2), hasLength(1));
  });

  test('全フレームの透かしはそのフレームだけ外れる', () {
    final material = addMaterial(
      type: LayerType.watermark,
      rangeMode: LayerRangeMode.allFrames,
    );
    expect(clear(3, material.id), isTrue);
    expect(materialsAt(3), isEmpty);
    expect(materialsAt(2).single.id, material.id);
    expect(materialsAt(4).single.id, material.id);
    undo.undo(projectId: id);
    expect(materialsAt(3), hasLength(1));
  });

  test('ロック中は消えず、知らせの例外になる', () {
    final material = addMaterial();
    ps.updateLayer(
      projectId: id,
      sceneId: scene,
      frameIndex: 0,
      layer: material.copyWith(isLocked: true),
      recordUndo: false,
    );
    expect(() => clear(2, material.id), throwsA(isA<LayerLockedException>()));
    expect(materialsAt(2), hasLength(1));
  });
}
