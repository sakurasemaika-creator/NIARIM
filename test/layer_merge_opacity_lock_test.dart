// 下のレイヤーと結合しても見え方が変わらないこと・ロックしたレイヤーへは
// 結合しないこと。スポイトは見えている色を拾うこと。
//
// 利用者の動きで見つかった（2026-12-01）：不透明度50%のレイヤーへ上の
// レイヤーを結合すると、下の絵の不透明度が2回かかって25%に、上の絵も50%に
// 薄くなった。ロックしたレイヤーへも何も言わずに結合した。スポイトで薄い
// 線を拾うと、乗算済みの値をそのまま色にしてほとんど黒になった。
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/services/project_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const w = 64;
  const h = 64;

  Future<
    ({ProjectService ps, String id, String sceneId, Layer bottom, Layer top})
  >
  twoLayers({bool lockBottom = false}) async {
    final ps = ProjectService();
    final history = UndoManager();
    ps.setUndoManager(history);
    await ps.init();
    final project = await ps.createProject(
      name: 'merge',
      fps: 1,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: w,
      exportHeight: h,
    );
    final sceneId = ps.scenesOf(project.id).single.id;
    var bottom = ps.layersOf(project.id, sceneId, 0).first;
    final top = ps.addLayer(
      projectId: project.id,
      sceneId: sceneId,
      frameIndex: 0,
      type: LayerType.normal,
      name: 'top',
    );
    bottom = bottom.copyWith(opacity: 50, isLocked: lockBottom);
    ps.updateLayer(
      projectId: project.id,
      sceneId: sceneId,
      frameIndex: 0,
      layer: bottom,
    );
    final tiles = ps.tileManagerOf(project.id);
    // Bottom: opaque grey on the left half. Top: opaque red on the right.
    final grey = Uint8List(w * h * 4);
    final red = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = (y * w + x) * 4;
        if (x < w ~/ 2) {
          grey.setAll(p, [128, 128, 128, 255]);
        } else {
          red.setAll(p, [255, 0, 0, 255]);
        }
      }
    }
    tiles.replaceLayerPixels(
      ps.tileKeyFor(project.id, sceneId, 0, bottom.id),
      grey,
    );
    tiles.replaceLayerPixels(
      ps.tileKeyFor(project.id, sceneId, 0, top.id),
      red,
    );
    return (ps: ps, id: project.id, sceneId: sceneId, bottom: bottom, top: top);
  }

  Future<Uint8List> pixels(ProjectService ps, String key) async {
    final image = await ps
        .tileManagerOf(ps.projects.single.id)
        .compositeLayerToImage(key);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  test(
    'merging onto a half-opaque layer keeps how the picture looks',
    () async {
      final c = await twoLayers();
      final merged = await c.ps.mergeLayers(
        projectId: c.id,
        sceneId: c.sceneId,
        frameIndex: 0,
        layerIds: [c.top.id, c.bottom.id],
      );
      expect(merged, isTrue);
      final layers = c.ps.layersOf(c.id, c.sceneId, 0);
      expect(layers, hasLength(1));
      final result = layers.single;
      expect(result.id, c.bottom.id);
      expect(result.opacity, 100, reason: 'the 50% is baked in once');
      final px = await pixels(
        c.ps,
        c.ps.tileKeyFor(c.id, c.sceneId, 0, result.id),
      );
      final left = (32 * w + 8) * 4;
      final right = (32 * w + 56) * 4;
      // The grey was shown at 50%: it stays 50% (alpha 128), not 25%.
      expect(px[left + 3], closeTo(128, 1));
      // The red was shown fully: it stays fully opaque.
      expect(px[right + 3], 255);
      expect(px[right], 255);
    },
  );

  test('a locked layer is not merged into', () async {
    final c = await twoLayers(lockBottom: true);
    final merged = await c.ps.mergeLayers(
      projectId: c.id,
      sceneId: c.sceneId,
      frameIndex: 0,
      layerIds: [c.top.id, c.bottom.id],
    );
    expect(merged, isFalse);
    expect(c.ps.layersOf(c.id, c.sceneId, 0), hasLength(2));
  });

  test('the eyedropper picks the colour that is seen', () {
    // A red stroke at 25%, premultiplied: (64, 0, 0, 64).
    final picked = eyedropperColor(64, 0, 0, 64);
    expect((picked.a * 255).round(), 64);
    expect((picked.r * 255).round(), 255);
    expect((picked.g * 255).round(), 0);
    // Nothing there: transparent.
    expect(eyedropperColor(0, 0, 0, 0).a, 0);
  });
}
