// レイヤーの一覧は、タイムラインの素材（テキスト・画像・動画）をキャンバスが
// 描く順（シーンの重なり順）に並べる。
//
// 利用者の動きで見つかった（2026-12-01）：3コマにわたる文字の素材は、
// キャンバスではどのコマでも絵の上に描かれるのに、レイヤーの一覧では1コマ目
// だけ絵の上、2・3コマ目は絵の下に並んでいた（素材を持たないコマでは、ほかの
// コマの素材が一覧の最後へ足されるため）。
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/services/project_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'a text material over three frames is listed where it is drawn',
    () async {
      final ps = ProjectService();
      ps.setUndoManager(UndoManager());
      await ps.init();
      final project = await ps.createProject(
        name: 'order',
        fps: 3,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 64,
        exportHeight: 64,
      );
      final sceneId = ps.scenesOf(project.id).single.id;
      final added = ps.addLayer(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: 0,
        type: LayerType.timelineText,
        name: 'THE END',
      );
      ps.updateLayer(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: 0,
        layer: added.copyWith(
          rangeMode: LayerRangeMode.frameRange,
          rangeStart: 1,
          rangeEnd: 3,
          trackRow: 0,
        ),
      );
      final drawing = ps
          .layersOf(project.id, sceneId, 0)
          .firstWhere((l) => l.type == LayerType.normal);

      for (var frame = 0; frame < 3; frame++) {
        final palette = ps.layersOf(project.id, sceneId, frame);
        final drawn = ps.displayLayersOf(project.id, sceneId, frame);
        final ids = [for (final l in drawn) l.id];
        // The canvas draws the text in front of the drawing on every frame.
        expect(
          ids.indexOf(added.id) < ids.indexOf(drawing.id),
          isTrue,
          reason: 'frame ${frame + 1}: drawn order',
        );
        final listed = [
          for (final l in layersInDrawnOrder(palette, drawn)) l.id,
        ];
        expect(
          listed.indexOf(added.id) < listed.indexOf(drawing.id),
          isTrue,
          reason: 'frame ${frame + 1}: listed under the drawing it covers',
        );
        expect(listed.toSet(), {for (final l in palette) l.id});
      }
    },
  );

  test('layers without materials keep the list order', () {
    const a = Layer(id: 'a', name: 'a', type: LayerType.normal);
    const b = Layer(id: 'b', name: 'b', type: LayerType.normal);
    expect(layersInDrawnOrder(const [a, b], const [b, a]), const [a, b]);
  });

  test(
    'a material behind the drawing goes after it; one in a folder stays',
    () {
      const drawing = Layer(id: 'd', name: 'd', type: LayerType.normal);
      const folder = Layer(id: 'f', name: 'f', type: LayerType.folder);
      const behind = Layer(id: 'v', name: 'v', type: LayerType.timelineVideo);
      const inFolder = Layer(
        id: 't',
        name: 't',
        type: LayerType.timelineText,
        parentFolderId: 'f',
      );
      final listed = layersInDrawnOrder(
        const [behind, folder, inFolder, drawing],
        const [inFolder, drawing, behind],
      );
      expect([for (final l in listed) l.id], ['f', 't', 'd', 'v']);
    },
  );
}
