import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/effect_filter_instance.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';

/// 質感変更「自動立体」トグル（ユーザー決定 2026-12-17）：
/// オフ（既定）では勝手に陰影を付けず、元絵の輝度だけで色が決まる
/// （グラデーションマップ）。オンでは従来どおり形から立体を読み、
/// 自動で陰影を付ける。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final engine = FilterEngine();

  Uint8List texture(
    Uint8List data,
    int width,
    int height, {
    required AuroraHologramPreset preset,
    bool autoRelief = false,
    bool keepLines = false,
  }) => engine.applyAuroraHologram(
    data,
    width,
    height,
    strength: 100,
    brightness: 0,
    saturation: 0,
    preset: preset,
    keepLines: keepLines,
    autoRelief: autoRelief,
  );

  /// A flat, uniformly coloured disc on transparency: it has no shading
  /// of its own, so any light and dark in the result was invented.
  Uint8List disc() {
    const w = 96, h = 96;
    final d = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final dx = x - 48, dy = y - 48;
        if (dx * dx + dy * dy > 40 * 40) continue;
        d.setAll((y * w + x) * 4, const [150, 150, 150, 255]);
      }
    }
    return d;
  }

  test('off (the default): a flat shape stays one colour, no invented '
      'shading, for every preset', () {
    final d = disc();
    for (final preset in AuroraHologramPreset.values) {
      final out = texture(d, 96, 96, preset: preset);
      (int, int, int)? colour;
      for (var p = 0; p < 96 * 96; p++) {
        final i = p * 4;
        if (d[i + 3] == 0) {
          expect(out[i + 3], 0, reason: '${preset.name}: alpha kept');
          continue;
        }
        expect(out[i + 3], 255, reason: preset.name);
        colour ??= (out[i], out[i + 1], out[i + 2]);
        expect(
          (out[i], out[i + 1], out[i + 2]),
          colour,
          reason: '${preset.name}: same luminance, same colour everywhere',
        );
      }
    }
  });

  test('on: the relief shading of before is still there', () {
    final d = disc();
    for (final preset in AuroraHologramPreset.values) {
      final off = texture(d, 96, 96, preset: preset);
      final on = texture(d, 96, 96, preset: preset, autoRelief: true);
      var differs = false;
      final colours = <(int, int, int)>{};
      for (var p = 0; p < 96 * 96; p++) {
        final i = p * 4;
        if (d[i + 3] == 0) continue;
        colours.add((on[i], on[i + 1], on[i + 2]));
        if (on[i] != off[i] ||
            on[i + 1] != off[i + 1] ||
            on[i + 2] != off[i + 2]) {
          differs = true;
        }
      }
      expect(differs, isTrue, reason: '${preset.name}: on differs from off');
      expect(
        colours.length,
        greaterThan(1),
        reason: '${preset.name}: on shades the flat disc',
      );
    }
  });

  test('off: the colour depends on luminance alone, not on place, shape '
      'or neighbours', () {
    // A shaded strip whose luminance rises across, beside a separate
    // block of one of the strip's colours: the block must come out the
    // strip's colour at that luminance, and each strip pixel the colour
    // it gets on its own.
    const w = 64, h = 32;
    final d = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        if (x < 48) {
          final v = 20 + x * 4;
          d.setAll(i, [v, v, v, 255]);
        } else if (y >= 8 && y < 24) {
          // Same luminance as the strip at x = 20 (v = 100), another hue.
          d.setAll(i, const [200, 40, 90, 255]);
        }
      }
    }
    // (200, 40, 90) luminance: 200*.299 + 40*.587 + 90*.114 = 93.54, not
    // 100; use the strip column of the same rounded luminance instead.
    for (final preset in AuroraHologramPreset.values) {
      final out = texture(d, w, h, preset: preset);
      (int, int, int) at(int x, int y) {
        final i = (y * w + x) * 4;
        return (out[i], out[i + 1], out[i + 2]);
      }

      // The separate block is one colour throughout.
      final block = at(56, 16);
      for (var y = 8; y < 24; y++) {
        for (var x = 48; x < 64; x++) {
          expect(at(x, y), block, reason: '${preset.name} block ($x, $y)');
        }
      }
      // And it equals that colour filtered on its own, as does every
      // strip pixel: context changes nothing.
      final alone = texture(
        Uint8List.fromList(const [200, 40, 90, 255]),
        1,
        1,
        preset: preset,
      );
      expect(block, (alone[0], alone[1], alone[2]), reason: preset.name);
      for (final x in [0, 10, 20, 30, 47]) {
        final v = 20 + x * 4;
        final single = texture(
          Uint8List.fromList([v, v, v, 255]),
          1,
          1,
          preset: preset,
        );
        expect(at(x, 16), (
          single[0],
          single[1],
          single[2],
        ), reason: '${preset.name} strip x=$x');
      }
    }
  });

  test('off by default, saved and restored, and off for older filters', () {
    const filter = FilterDef(
      id: 'texture',
      name: 'texture',
      kind: FilterKind.auroraHologram,
      strength: 100,
    );
    expect(filter.hologramAutoRelief, isFalse);
    final on = filter.copyWith(hologramAutoRelief: true);
    expect(FilterDef.fromJson(on.toJson()).hologramAutoRelief, isTrue);
    final old = filter.toJson()..remove('hologramAutoRelief');
    expect(FilterDef.fromJson(old).hologramAutoRelief, isFalse);
    // The applied drawing filter follows the switch.
    final d = disc();
    final offOut = applyDrawFilterInIsolate((d, 96, 96, filter, null));
    final onOut = applyDrawFilterInIsolate((d, 96, 96, on, null));
    expect(onOut, isNot(equals(offOut)));
  });

  test('the effect filter follows the switch and saves it', () async {
    const effect = EffectFilterInstance(
      id: 'fx',
      type: EffectFilterType.auroraHologram,
      startFrame: 0,
      endFrame: 0,
      param1: 100,
    );
    expect(effect.hologramAutoRelief, isFalse);
    final d = disc();
    final offOut = engine.applyEffectFilters(d, 96, 96, [effect], 0);
    final onOut = engine.applyEffectFilters(d, 96, 96, [
      effect.copyWith(hologramAutoRelief: true),
    ], 0);
    expect(onOut, isNot(equals(offOut)));

    final dir = await Directory.systemTemp.createTemp('niarim-relief-');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final now = DateTime.utc(2026, 1, 1);
    final project = Project(
      id: 'relief',
      name: 'Relief',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      createdAt: now,
      updatedAt: now,
      totalWorkSeconds: 0,
    );
    final scene = Scene(
      id: 'Scene0001',
      index: 0,
      frames: const [Frame(index: 0, layers: [])],
      effectFilters: [
        effect.copyWith(id: 'on', hologramAutoRelief: true),
        effect.copyWith(id: 'off'),
      ],
    );
    final path = '${dir.path}/relief.niapro';
    await NiaproSerializer.saveToPath(
      filePath: path,
      project: project,
      scenes: [scene],
      tileManager: TileManager(canvasWidth: 4, canvasHeight: 4),
    );
    final loaded = {
      for (final e in (await NiaproSerializer.load(
        path,
      )).scenes.single.effectFilters)
        e.id: e,
    };
    expect(loaded['on']!.hologramAutoRelief, isTrue);
    expect(loaded['off']!.hologramAutoRelief, isFalse);
  });
}
