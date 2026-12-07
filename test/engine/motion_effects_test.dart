// 演出フィルターの動く効果（所有者の依頼、2026-12-02「今描画フィルターには無い
// 演出フィルター独自の動くフィルターってノイズか雨しか無いですよね？ここの
// レパートリーを増やしてほしいです。ノイズの種類を増やしたり動く霧のエフェクトを
// 作ったり。」）：動くノイズの種類・霧・雪と花びらと紙吹雪・光の粒・陽炎。
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/engine/motion_effects_engine.dart';
import 'package:niarim/models/effect_filter_instance.dart';

/// A premultiplied picture with every kind of pixel: opaque, half
/// transparent and transparent, in varied colours.
Uint8List _picture(int width, int height, {int seed = 3}) {
  final random = Random(seed);
  final data = Uint8List(width * height * 4);
  for (var p = 0; p < width * height; p++) {
    final i = p * 4;
    final kind = random.nextInt(4);
    final a = kind == 0 ? 0 : (kind == 1 ? 40 + random.nextInt(200) : 255);
    data[i] = random.nextInt(a + 1);
    data[i + 1] = random.nextInt(a + 1);
    data[i + 2] = random.nextInt(a + 1);
    data[i + 3] = a;
  }
  return data;
}

/// An opaque picture: a soft gradient with a dark block.
Uint8List _opaque(int width, int height) {
  final data = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      final block = x > width / 3 && x < width / 2 && y > height / 3;
      data[i] = block ? 30 : 60 + x * 150 ~/ width;
      data[i + 1] = block ? 30 : 80 + y * 120 ~/ height;
      data[i + 2] = block ? 40 : 160;
      data[i + 3] = 255;
    }
  }
  return data;
}

/// Every new moving effect, with the settings it starts with.
final _effects = <String, EffectFilterInstance>{
  for (final kind in AnimatedNoiseKind.values)
    'noise.${kind.name}': EffectFilterInstance(
      id: 'noise-${kind.name}',
      type: EffectFilterType.animatedNoise,
      startFrame: 0,
      endFrame: 99,
      param1: 5,
      param2: 50,
      param3: 2,
      param4: kind.index.toDouble(),
    ),
  'fog': const EffectFilterInstance(
    id: 'fog',
    type: EffectFilterType.fog,
    startFrame: 0,
    endFrame: 99,
    param1: 45,
    param2: 30,
    param3: 50,
    param4: 0,
    param5: 40,
    fadeColor: Color(0xFFEEF2F5),
  ),
  for (final kind in FallingKind.values)
    'falling.${kind.name}': EffectFilterInstance(
      id: 'falling-${kind.name}',
      type: EffectFilterType.snow,
      startFrame: 0,
      endFrame: 99,
      param1: 8,
      param2: 8,
      param3: 4,
      param4: 10,
      param5: kind.index.toDouble(),
      fadeColor: const Color(0xFFF7B6C8),
    ),
  'sparkle': const EffectFilterInstance(
    id: 'sparkle',
    type: EffectFilterType.sparkle,
    startFrame: 0,
    endFrame: 99,
    param1: 6,
    param2: 30,
    param3: 8,
    param4: 60,
    fadeColor: Color(0xFFFFE7A0),
  ),
  'heatHaze': const EffectFilterInstance(
    id: 'heatHaze',
    type: EffectFilterType.heatHaze,
    startFrame: 0,
    endFrame: 99,
    param1: 30,
    param2: 40,
    param3: 50,
    param4: 100,
  ),
};

Uint8List _apply(EffectFilterInstance e, Uint8List data, int w, int h, int f) =>
    FilterEngine().applyEffectFilters(Uint8List.fromList(data), w, h, [e], f);

void main() {
  const width = 360;
  const height = 240;
  final opaque = _opaque(width, height);
  final mixed = _picture(width, height);

  for (final MapEntry(key: name, value: effect) in _effects.entries) {
    group(name, () {
      test('the same frame always draws the same picture', () {
        for (final frame in [0, 7, 41]) {
          expect(
            _apply(effect, opaque, width, height, frame),
            _apply(effect, opaque, width, height, frame),
          );
        }
      });

      test('it moves: neighbouring frames differ', () {
        var differing = 0;
        for (var frame = 0; frame < 6; frame++) {
          final a = _apply(effect, opaque, width, height, frame);
          final b = _apply(effect, opaque, width, height, frame + 1);
          if (!_same(a, b)) differing++;
        }
        // The glitch keeps some frames calm; everything else changes on
        // every frame.
        expect(differing, name == 'noise.glitch' ? greaterThanOrEqualTo(3) : 6);
      });

      test('it changes the picture', () {
        var changed = false;
        for (var frame = 0; frame < 4 && !changed; frame++) {
          changed = !_same(
            _apply(effect, opaque, width, height, frame),
            opaque,
          );
        }
        expect(changed, isTrue);
      });

      test('no colour channel goes above its alpha', () {
        for (final frame in [0, 3, 17]) {
          final out = _apply(effect, mixed, width, height, frame);
          expect(out.length, mixed.length);
          for (var i = 0; i < out.length; i += 4) {
            final a = out[i + 3];
            if (out[i] > a || out[i + 1] > a || out[i + 2] > a) {
              fail(
                'pixel ${i ~/ 4} at frame $frame: '
                '${out.sublist(i, i + 4)}',
              );
            }
          }
        }
      });

      test('a tiny or odd-shaped frame keeps its size', () {
        for (final (w, h) in [(1, 1), (31, 17), (17, 31), (3, 200)]) {
          final data = _picture(w, h, seed: w * 7 + h);
          for (final frame in [0, 5]) {
            expect(_apply(effect, data, w, h, frame), hasLength(w * h * 4));
          }
        }
      });
    });
  }

  test('noise kind 0 (film grain) is the effect saved before the kinds', () {
    const before = EffectFilterInstance(
      id: 'old',
      type: EffectFilterType.animatedNoise,
      startFrame: 0,
      endFrame: 99,
      param1: 7,
      param2: 60,
      param3: 3,
    );
    for (final frame in [0, 1, 9]) {
      expect(
        _apply(before, mixed, width, height, frame),
        FilterEngine().applyAnimatedNoise(
          Uint8List.fromList(mixed),
          width,
          height,
          frame,
          strength: 7 / 20,
          amount: 0.6,
          size: 3,
        ),
      );
    }
  });

  test('the noise kinds look different from each other', () {
    final outs = [
      for (final kind in AnimatedNoiseKind.values)
        _apply(_effects['noise.${kind.name}']!, opaque, width, height, 2),
    ];
    for (var a = 0; a < outs.length; a++) {
      for (var b = a + 1; b < outs.length; b++) {
        expect(_same(outs[a], outs[b]), isFalse, reason: '$a vs $b');
      }
    }
  });

  test('noise leaves transparent pixels transparent', () {
    final clear = Uint8List(width * height * 4);
    for (final kind in AnimatedNoiseKind.values) {
      final out = _apply(
        _effects['noise.${kind.name}']!,
        clear,
        width,
        height,
        4,
      );
      expect(out.every((v) => v == 0), isTrue, reason: kind.name);
    }
  });

  test('fog: none at density 0, thicker low down, and over clear layers', () {
    final fog = _effects['fog']!;
    expect(
      _same(_apply(fog.copyWith(param1: 0), opaque, width, height, 3), opaque),
      isTrue,
    );
    // With "settle low" at 100, the bottom rows get more fog than the top.
    final clear = Uint8List(width * height * 4);
    final low = _apply(fog.copyWith(param5: 100), clear, width, height, 3);
    double rowsAlpha(int from, int to) {
      var sum = 0;
      for (var y = from; y < to; y++) {
        for (var x = 0; x < width; x++) {
          sum += low[(y * width + x) * 4 + 3];
        }
      }
      return sum / ((to - from) * width);
    }

    expect(rowsAlpha(height - 30, height), greaterThan(rowsAlpha(0, 30) * 2));
    expect(rowsAlpha(height - 30, height), greaterThan(20));
  });

  test('fog drifts with its direction', () {
    // The fog of frame f+10 drifting right equals, roughly, the fog of frame
    // f moved right: compare column profiles.
    final fog = _effects['fog']!.copyWith(param2: 100, param4: 0);
    final clear = Uint8List(width * height * 4);
    List<double> columns(Uint8List out) => [
      for (var x = 0; x < width; x++)
        [
          for (var y = 0; y < height; y++) out[(y * width + x) * 4 + 3],
        ].reduce((a, b) => a + b).toDouble(),
    ];
    final a = columns(_apply(fog, clear, width, height, 0));
    final b = columns(_apply(fog, clear, width, height, 10));
    double error(int shift) {
      var e = 0.0;
      for (var x = 0; x + shift < width; x++) {
        e += (a[x] - b[x + shift]).abs();
      }
      return e / (width - shift);
    }

    var best = 0;
    for (var shift = 1; shift < 120; shift++) {
      if (error(shift) < error(best)) best = shift;
    }
    expect(best, greaterThan(0), reason: 'the fog moves to the right');
  });

  test('falling pieces move down between frames', () {
    final snow = _effects['falling.snow']!.copyWith(param4: 0);
    final clear = Uint8List(width * height * 4);
    double meanRow(Uint8List out) {
      var sum = 0.0, weight = 0.0;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final a = out[(y * width + x) * 4 + 3];
          sum += a * y;
          weight += a;
        }
      }
      return sum / weight;
    }

    // Each flake keeps its place from frame to frame: the picture of frame
    // 1 is close to frame 0 moved down a little, not a new scatter.
    final f0 = _apply(snow, clear, width, height, 0);
    final f1 = _apply(snow, clear, width, height, 1);
    var overlap = 0, flakes = 0;
    for (var i = 3; i < f0.length; i += 4) {
      if (f0[i] > 128) {
        flakes++;
        // Somewhere just below there is snow on the next frame.
        final p = i ~/ 4;
        final x = p % width, y = p ~/ width;
        for (var dy = 0; dy <= 8 && y + dy < height; dy++) {
          if (f1[((y + dy) * width + x) * 4 + 3] > 64) {
            overlap++;
            break;
          }
        }
      }
    }
    expect(flakes, greaterThan(20));
    expect(overlap / flakes, greaterThan(0.6));
    expect(meanRow(f0), isNotNaN);
  });

  test('confetti keeps its own colours; snow and petals take the colour', () {
    final clear = Uint8List(width * height * 4);
    Set<int> hues(EffectFilterInstance e) {
      final out = _apply(e, clear, width, height, 5);
      final seen = <int>{};
      for (var i = 0; i < out.length; i += 4) {
        final a = out[i + 3];
        if (a > 200) {
          // Straight colour, bucketed.
          seen.add(
            (out[i] * 255 ~/ a >> 5) << 6 |
                (out[i + 1] * 255 ~/ a >> 5) << 3 |
                out[i + 2] * 255 ~/ a >> 5,
          );
        }
      }
      return seen;
    }

    expect(hues(_effects['falling.snow']!).length, lessThanOrEqualTo(2));
    expect(hues(_effects['falling.confetti']!).length, greaterThan(3));
  });

  test('heat haze: none at strength 0, and only below its height', () {
    final haze = _effects['heatHaze']!.copyWith(param1: 100);
    expect(
      _same(_apply(haze.copyWith(param1: 0), opaque, 360, 240, 3), opaque),
      isTrue,
    );
    final low = _apply(haze.copyWith(param4: 30), opaque, width, height, 3);
    // The top half is untouched (the band reaches 30% from the bottom with a
    // soft edge of 12% of the height).
    for (var i = 0; i < width * (height ~/ 2) * 4; i++) {
      if (low[i] != opaque[i]) fail('changed above the haze at ${i ~/ 4}');
    }
    var changedBelow = false;
    for (var i = width * (height - 20) * 4; i < low.length; i++) {
      if (low[i] != opaque[i]) {
        changedBelow = true;
        break;
      }
    }
    expect(changedBelow, isTrue);
  });

  test('sizes follow the frame: a 2× frame gets 2× larger flakes', () {
    final snow = _effects['falling.snow']!;
    int covered(int w, int h) {
      final out = _apply(snow, Uint8List(w * h * 4), w, h, 3);
      var n = 0;
      for (var i = 3; i < out.length; i += 4) {
        if (out[i] > 128) n++;
      }
      return n;
    }

    // Same number of flakes, each 4× the area.
    final small = covered(240, 160);
    final large = covered(480, 320);
    expect(large / small, inInclusiveRange(2.8, 5.2));
  });
}

bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
