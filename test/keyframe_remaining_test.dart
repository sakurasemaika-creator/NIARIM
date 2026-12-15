// キーフレーム残り：プロパティ別キー分離・フィルター値KF・ヌル専用・
// メッシュ×クリッピング/マスク。
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/bone_mesh_engine.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/engine/filter_keyframe_engine.dart';
import 'package:niarim/engine/keyframe_ops.dart';
import 'package:niarim/engine/layer_compositor.dart';
import 'package:niarim/engine/layer_keyframe_engine.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/effect_filter_instance.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/layer_keyframe.dart';
import 'package:niarim/models/layer_mask.dart';

void main() {
  group('property-separated keys', () {
    final engine = LayerKeyframeEngine();
    // 位置はF0→F30、不透明度だけF10→F20。
    final keys = [
      const LayerKeyframe(
        frameIndex: 0,
        x: 0,
        properties: {LayerKeyframeProperty.x, LayerKeyframeProperty.y},
      ),
      const LayerKeyframe(
        frameIndex: 30,
        x: 300,
        properties: {LayerKeyframeProperty.x, LayerKeyframeProperty.y},
      ),
      const LayerKeyframe(
        frameIndex: 10,
        opacity: 0,
        properties: {LayerKeyframeProperty.opacity},
      ),
      const LayerKeyframe(
        frameIndex: 20,
        opacity: 1,
        properties: {LayerKeyframeProperty.opacity},
      ),
    ];

    test('each property interpolates on its own timing', () {
      final at5 = engine.valueAt(keys, 5);
      expect(at5.x, closeTo(50, 1e-9));
      // 不透明度の先頭キーより前はその値で固定。
      expect(at5.opacity, 0);
      final at15 = engine.valueAt(keys, 15);
      expect(at15.x, closeTo(150, 1e-9));
      expect(at15.opacity, closeTo(0.5, 1e-9));
      final at25 = engine.valueAt(keys, 25);
      expect(at25.x, closeTo(250, 1e-9));
      expect(at25.opacity, 1);
      // キーの無いプロパティは無変形。
      expect(at15.rotation, 0);
      expect(at15.effectiveScaleX, 1);
    });

    test('same-frame disjoint keys coexist through ops', () {
      final pasted = KeyframeOps.paste(keys, keys, 0);
      expect(pasted.length, 4);
      final looped = KeyframeOps.looped(keys, repeats: 1);
      expect(looped.where((k) => k.frameIndex == 30).length, 1);
      expect(looped.last.frameIndex, 60);
    });

    test('properties round-trip through JSON, legacy stays all', () {
      final restored = LayerKeyframe.fromJson(keys[2].toJson());
      expect(restored.properties, {LayerKeyframeProperty.opacity});
      const legacy = LayerKeyframe(frameIndex: 3, x: 10);
      expect(legacy.toJson().containsKey('properties'), isFalse);
      expect(LayerKeyframe.fromJson(legacy.toJson()).properties, isNull);
      // 未知・空のpropertiesは従来キー扱い。
      expect(
        LayerKeyframe.fromJson({
          'frameIndex': 0,
          'properties': ['nope'],
        }).properties,
        isNull,
      );
    });

    test('graph edit adds the property to a separated key', () {
      final edited = keyframeWithProperty(
        keys[2],
        KeyframeProperty.rotation,
        45,
      );
      expect(edited.rotation, 45);
      expect(edited.hasProperty(LayerKeyframeProperty.rotation), isTrue);
      expect(edited.hasProperty(LayerKeyframeProperty.opacity), isTrue);
    });
  });

  group('filter value keyframes', () {
    EffectFilterInstance blur() => const EffectFilterInstance(
      id: 'e',
      type: EffectFilterType.gaussianBlur,
      startFrame: 0,
      endFrame: 20,
      param1: 2,
    ).withKeyframeRecorded(0).copyWith(param1: 12).withKeyframeRecorded(20);

    test('params interpolate between recorded frames', () {
      final e = blur();
      expect(e.atFrame(0).param1, 2);
      expect(e.atFrame(10).param1, closeTo(7, 1e-9));
      expect(e.atFrame(20).param1, 12);
      expect(e.withoutKeyframeAt(20).atFrame(20).param1, 2);
    });

    test('keyframes round-trip through JSON', () {
      final e = blur();
      final restored = [
        for (final k in e.keyframes) FilterKeyframe.fromJson(k.toJson())!,
      ];
      expect(restored.map((k) => k.frameIndex), [0, 20]);
      expect(restored.last.param1, 12);
      expect(FilterKeyframe.fromJson({'frameIndex': 'x'}), isNull);
    });

    test('applyEffectFilters uses the value at that frame', () {
      // 左半分だけ白い絵：ぼかしが強いほど境界の右側へ白が広がる。
      final data = Uint8List(40 * 10 * 4);
      for (var y = 0; y < 10; y++) {
        for (var x = 0; x < 20; x++) {
          final i = (y * 40 + x) * 4;
          data[i] = data[i + 1] = data[i + 2] = data[i + 3] = 255;
        }
      }
      final engine = FilterEngine();
      int at(Uint8List rgba, int x) => rgba[(5 * 40 + x) * 4];
      final weak = engine.applyEffectFilters(data, 40, 10, [blur()], 0);
      final strong = engine.applyEffectFilters(data, 40, 10, [blur()], 20);
      expect(at(strong, 28), greaterThan(at(weak, 28)));
    });
  });

  group('null layer', () {
    test('null is not drawn and is not a clip source', () {
      expect(pixelLayerTypes.contains(LayerType.nullObject), isFalse);
      expect(isNonDrawingLayerType(LayerType.nullObject), isTrue);
      const clipped = Layer(
        id: 'c',
        name: 'c',
        type: LayerType.normal,
        hasClipping: true,
      );
      const nullLayer = Layer(id: 'n', name: 'n', type: LayerType.nullObject);
      const base = Layer(id: 'b', name: 'b', type: LayerType.normal);
      expect(findClipSourceLayerId([clipped, nullLayer, base], 0), 'b');
      // 保存形式は種別名そのまま（読み込み側は名前で引く）。
      expect(LayerType.nullObject.name, 'nullObject');
    });
  });

  group('mesh with clipping and mask', () {
    const size = 100;
    Uint8List fill(int argb, {int left = 0, int right = size}) {
      final data = Uint8List(size * size * 4);
      for (var y = 0; y < size; y++) {
        for (var x = left; x < right; x++) {
          final i = (y * size + x) * 4;
          data[i] = argb >> 16 & 0xFF;
          data[i + 1] = argb >> 8 & 0xFF;
          data[i + 2] = argb & 0xFF;
          data[i + 3] = argb >>> 24;
        }
      }
      return data;
    }

    // 全体を左へ50px運ぶワープ（1x1グリッド）。
    BoneMeshWarp shiftLeft(double w, double h) => BoneMeshWarp(
      Float32List.fromList([-50, 0, w - 50, 0, -50, h, w - 50, h]),
      Float32List.fromList([0, 0, w, 0, 0, h, w, h]),
      Uint16List.fromList([0, 1, 2, 1, 3, 2]),
    );

    Future<Uint8List> render(
      TileManager tiles,
      List<Layer> layers, {
      ui.Size? rasterSize,
    }) async {
      final image = await LayerCompositor.composite(
        tiles,
        layers,
        (l) => frameLayerKey('s', 0, l.id),
        size,
        size,
        meshOf: (layer, w, h) => layer.id == 'top' ? shiftLeft(w, h) : null,
        rasterSize: rasterSize,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return bytes!.buffer.asUint8List();
    }

    testWidgets('clipped layer is warped before clipping', (tester) async {
      final tiles = TileManager(canvasWidth: size, canvasHeight: size);
      // 上：右半分だけ青（クリッピング）。下：左半分だけ赤（元）。
      tiles.replaceLayerPixels(
        frameLayerKey('s', 0, 'top'),
        fill(0xFF2040E0, left: 50),
      );
      tiles.replaceLayerPixels(
        frameLayerKey('s', 0, 'base'),
        fill(0xFFE03030, right: 50),
      );
      const top = Layer(
        id: 'top',
        name: 'top',
        type: LayerType.normal,
        hasClipping: true,
      );
      const base = Layer(id: 'base', name: 'base', type: LayerType.normal);
      final rgba = (await tester.runAsync(() => render(tiles, [top, base])))!;
      int channel(int x, int c) => rgba[(50 * size + x) * 4 + c];
      // ワープで青が左半分へ運ばれ、クリッピング元の範囲に残る。
      expect(channel(25, 2), greaterThan(150)); // 青
      expect(channel(75, 3), 0); // 右側には何も無い
    });

    testWidgets('masked layer is warped before masking', (tester) async {
      final tiles = TileManager(canvasWidth: size, canvasHeight: size);
      tiles.replaceLayerPixels(
        frameLayerKey('s', 0, 'top'),
        fill(0xFF2040E0, left: 50),
      );
      const top = Layer(
        id: 'top',
        name: 'top',
        type: LayerType.normal,
        mask: LayerMask(centerX: 25, width: 50, height: 100),
      );
      final rgba = (await tester.runAsync(() => render(tiles, [top])))!;
      expect(rgba[(50 * size + 25) * 4 + 2], greaterThan(150));
      expect(rgba[(50 * size + 75) * 4 + 3], 0);
    });

    testWidgets('mesh works at a smaller raster size', (tester) async {
      final tiles = TileManager(canvasWidth: size, canvasHeight: size);
      tiles.replaceLayerPixels(
        frameLayerKey('s', 0, 'top'),
        fill(0xFF2040E0, left: 50),
      );
      const top = Layer(id: 'top', name: 'top', type: LayerType.normal);
      final rgba = (await tester.runAsync(
        () => render(tiles, [top], rasterSize: const ui.Size(50, 50)),
      ))!;
      // 50x50ラスタで、左寄り（x=12）が青、右端（x=45）は透明。
      expect(rgba[(25 * 50 + 12) * 4 + 2], greaterThan(150));
      expect(rgba[(25 * 50 + 45) * 4 + 3], 0);
    });
  });
}
