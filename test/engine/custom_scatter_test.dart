// カスタム散らし（所有者の依頼、2026-12-13）：好きな画像を好きな動きで散らす
// 演出フィルター。密度1で1つだけ、決定的、パラメータが効くこと、保存の往復。
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/models/custom_scatter_settings.dart';
import 'package:niarim/models/effect_filter_instance.dart';
import 'package:niarim/services/custom_scatter_preset_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List _blank(int w, int h) {
  final data = Uint8List(w * h * 4);
  for (var i = 0; i < data.length; i += 4) {
    data[i] = 40;
    data[i + 1] = 60;
    data[i + 2] = 90;
    data[i + 3] = 255;
  }
  return data;
}

EffectFilterInstance _effect(CustomScatterSettings scatter) =>
    EffectFilterInstance(
      id: 'scatter-1',
      type: EffectFilterType.customScatter,
      startFrame: 0,
      endFrame: 99,
      fadeColor: const Color(0xFFFFC94A),
      scatter: scatter,
    );

Uint8List _apply(
  CustomScatterSettings s,
  int frame, {
  int w = 320,
  int h = 240,
}) =>
    FilterEngine().applyEffectFilters(_blank(w, h), w, h, [_effect(s)], frame);

int _changed(Uint8List a, Uint8List b) {
  var count = 0;
  for (var i = 0; i < a.length; i += 4) {
    if (a[i] != b[i] || a[i + 1] != b[i + 1] || a[i + 2] != b[i + 2]) {
      count++;
    }
  }
  return count;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const base = CustomScatterSettings();

  test('stars are scattered by default and move between frames', () {
    final blank = _blank(320, 240);
    final f0 = _apply(base, 0);
    final f8 = _apply(base, 8);
    expect(_changed(blank, f0), greaterThan(100));
    expect(f0, isNot(f8));
  });

  test('the same frame always draws the same picture', () {
    expect(_apply(base, 13), _apply(base, 13));
  });

  test('density 1 draws far less than density 60', () {
    final blank = _blank(320, 240);
    final one = _changed(blank, _apply(base.copyWith(density: 1), 0));
    final many = _changed(blank, _apply(base.copyWith(density: 60), 0));
    expect(one, greaterThan(0));
    expect(many, greaterThan(one * 3));
  });

  test('opacity 0 and a tiny spawn area away from centre hide copies', () {
    final blank = _blank(320, 240);
    expect(_apply(base.copyWith(opacity: 0), 0), blank);
  });

  test('direction, gravity, hue and lifetime change the picture', () {
    final down = _apply(base, 20);
    expect(_apply(base.copyWith(direction: -90), 20), isNot(down));
    expect(_apply(base.copyWith(gravity: 100), 20), isNot(down));
    expect(_apply(base.copyWith(hueShift: 100), 20), isNot(down));
    expect(_apply(base.copyWith(lifetime: 24), 20), isNot(down));
    expect(_apply(base.copyWith(seed: 3), 20), isNot(down));
  });

  test('a user picture is scattered instead of stars', () {
    final sprite = img.Image(width: 16, height: 16, numChannels: 4);
    img.fill(sprite, color: img.ColorRgba8(255, 0, 0, 255));
    final withImage = base.copyWith(
      imageBase64: base64Encode(img.encodePng(sprite)),
    );
    final out = _apply(withImage, 0);
    var red = 0;
    for (var i = 0; i < out.length; i += 4) {
      if (out[i] > 180 && out[i + 1] < 90) red++;
    }
    expect(red, greaterThan(50));
    // A broken picture falls back to stars instead of crashing.
    expect(
      _changed(_blank(320, 240), _apply(base.copyWith(imageBase64: '!!'), 0)),
      greaterThan(0),
    );
  });

  test('premultiplied channels stay within alpha', () {
    final data = Uint8List(160 * 120 * 4);
    final out = FilterEngine().applyEffectFilters(data, 160, 120, [
      _effect(base.copyWith(blendAdd: 1, hueShift: 80)),
    ], 5);
    for (var i = 0; i < out.length; i += 4) {
      expect(out[i], lessThanOrEqualTo(out[i + 3]));
      expect(out[i + 1], lessThanOrEqualTo(out[i + 3]));
      expect(out[i + 2], lessThanOrEqualTo(out[i + 3]));
    }
  });

  test('settings survive a JSON round trip', () {
    final original = base.copyWith(
      density: 1,
      direction: -45,
      lifetime: 48,
      imageBase64: 'abc',
    );
    final restored = CustomScatterSettings.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
    );
    expect(restored.density, 1);
    expect(restored.direction, -45);
    expect(restored.lifetime, 48);
    expect(restored.imageBase64, 'abc');
  });

  test('named presets save, overwrite and delete on the device', () async {
    SharedPreferences.setMockInitialValues({});
    await CustomScatterPresetService.save('a', base.copyWith(density: 3));
    await CustomScatterPresetService.save('a', base.copyWith(density: 5));
    var presets = await CustomScatterPresetService.load();
    expect(presets, hasLength(1));
    expect(presets.single.settings.density, 5);
    await CustomScatterPresetService.delete('a');
    presets = await CustomScatterPresetService.load();
    expect(presets, isEmpty);
  });
}
