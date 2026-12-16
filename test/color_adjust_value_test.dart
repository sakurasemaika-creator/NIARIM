import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/engine/filter_preview.dart';
import 'package:niarim/models/effect_filter_instance.dart';
import 'package:niarim/models/filter_def.dart';

/// 色調調整のバリュー（白黒にしたときの輝度への倍率）：黒は黒のまま、
/// 色相を保って輝度だけが倍率で変わる。飽和色は白へ寄せて輝度を
/// 上げる。明度（加算）との違いが要点。
void main() {
  Uint8List adjust(
    List<int> pixels, {
    double saturation = 0,
    double brightness = 0,
    double contrast = 0,
    double value = 0,
  }) => FilterEngine().applyColorAdjust(
    Uint8List.fromList(pixels),
    pixels.length ~/ 4,
    1,
    saturation: saturation,
    brightness: brightness,
    contrast: contrast,
    value: value,
  );

  test('value 0 (the default) changes nothing', () {
    const pixels = [0, 0, 0, 255, 200, 100, 50, 255, 60, 40, 20, 64];
    expect(adjust(pixels), pixels);
    expect(
      FilterEngine().applyColorAdjust(
        Uint8List.fromList(pixels),
        3,
        1,
        saturation: 0,
        brightness: 0,
        contrast: 0,
      ),
      pixels,
    );
  });

  test('black stays black and white scales, unlike brightness', () {
    // +100 doubles: black is still black, mid grey reaches white.
    expect(adjust([0, 0, 0, 255, 128, 128, 128, 255], value: 100), [
      0, 0, 0, 255, //
      255, 255, 255, 255,
    ]);
    // The additive brightness lifts black instead.
    expect(adjust([0, 0, 0, 255], brightness: 100).first, 255);
    // -100 is 0x: everything painted becomes black, alpha kept.
    expect(adjust([200, 100, 50, 255, 60, 40, 20, 64], value: -100), [
      0, 0, 0, 255, //
      0, 0, 0, 64,
    ]);
  });

  test('hue is kept and luminance scales by the factor', () {
    // Halving keeps the 4:2:1 ratio (same hue, same saturation).
    expect(adjust([200, 100, 50, 255], value: -50), [100, 50, 25, 255]);
    // +50 raises the Rec.601 luminance 1.5x by scaling the channels
    // while they stay inside the gamut.
    expect(adjust([100, 60, 20, 255], value: 50), [150, 90, 30, 255]);
  });

  test('saturated colours move toward white to reach the luminance', () {
    double luminance(List<int> px) =>
        px[0] * 0.299 + px[1] * 0.587 + px[2] * 0.114;
    // Pure red is already at 255 in one channel, so channel scaling
    // alone (the old HSV-V behaviour) could not brighten it at all.
    // Value +40 raises its luminance 1.4x by moving toward white,
    // keeping the hue (green and blue stay equal).
    final red = adjust([255, 0, 0, 255], value: 40);
    expect(red, [255, 44, 44, 255]);
    expect(luminance(red), closeTo(luminance([255, 0, 0]) * 1.4, 1));
    // Pure blue is dark in luminance, so +100 doubles it the same way.
    final blue = adjust([0, 0, 255, 255], value: 100);
    expect(blue, [33, 33, 255, 255]);
    expect(luminance(blue), closeTo(luminance([0, 0, 255]) * 2, 1));
    // A colour that only partly fits scales to the gamut edge first,
    // then moves toward white for the rest: hue is kept throughout
    // (channel differences keep their ratio).
    final mixed = adjust([200, 100, 50, 255], value: 40);
    expect(mixed, [255, 148, 94, 255]);
    expect(luminance(mixed), closeTo(luminance([200, 100, 50]) * 1.4, 1));
    // Doubling a mid colour's luminance lands near white, not clipped
    // at the old channel cap.
    expect(adjust([200, 100, 50, 255], value: 100), [255, 246, 242, 255]);
  });

  test('translucent paint responds like solid paint and stays valid', () {
    final out = adjust([240, 160, 80, 255, 60, 40, 20, 64], value: -50);
    expect(out.sublist(0, 4), [120, 80, 40, 255]);
    expect(out[7], 64);
    for (var channel = 0; channel < 3; channel++) {
      expect(out[4 + channel], lessThanOrEqualTo(out[7]));
      expect(out[4 + channel] * 255 / 64, closeTo(out[channel], 6));
    }
    // Fully transparent pixels are untouched.
    expect(adjust([10, 20, 30, 0], value: 100), [10, 20, 30, 0]);
  });

  test('value applies after saturation, brightness and contrast', () {
    // Brightness first lifts black to 128, then value -100 takes it to
    // black again; the other order would leave it grey.
    expect(adjust([0, 0, 0, 255], brightness: 50, value: -100), [0, 0, 0, 255]);
    // Out-of-range values never invert colours.
    expect(adjust([200, 100, 50, 255], value: -300), [0, 0, 0, 255]);
  });

  test('caValue survives copy, JSON and a share-card round trip', () {
    const filter = FilterDef(
      id: 'x',
      name: '色調調整',
      kind: FilterKind.colorAdjust,
      caSaturation: 10,
      caBrightness: -20,
      caContrast: 30,
      caValue: -45,
    );
    expect(filter.copyWith(name: '複製').caValue, -45);
    expect(filter.copyWith(caValue: 60).caValue, 60);
    // Presets and share cards both carry FilterDef.toJson().
    final restored = FilterDef.fromJson(
      jsonDecode(jsonEncode(filter.toJson())) as Map<String, dynamic>,
    );
    expect(restored.caValue, -45);
    // A save from before the value slider has no caValue: 0, same picture.
    final old = filter.toJson()..remove('caValue');
    expect(FilterDef.fromJson(old).caValue, 0);
  });

  test('draw-filter preview and apply agree on value', () {
    const filter = FilterDef(
      id: 'x',
      name: '色調調整',
      kind: FilterKind.colorAdjust,
      caSaturation: 15,
      caBrightness: -10,
      caContrast: 20,
      caValue: -40,
    );
    final data = Uint8List.fromList([
      0, 0, 0, 255, 200, 100, 50, 255, //
      30, 180, 90, 255, 60, 40, 20, 64,
    ]);
    final preview = runFilterPreview((
      filter: filter,
      data: data,
      width: 4,
      height: 1,
      scale: 1,
      canvasWidth: 4,
      canvasHeight: 1,
      mask: null,
      background: null,
      frameIndex: 0,
    ));
    final applied = applyDrawFilterInIsolate((data, 4, 1, filter, null));
    expect(preview, applied);
    // And it is not the picture without the value slider.
    final withoutValue = applyDrawFilterInIsolate((
      data,
      4,
      1,
      filter.copyWith(caValue: 0),
      null,
    ));
    expect(applied, isNot(withoutValue));
  });

  test('effect filter value rides in param4; old saves keep the picture', () {
    final data = Uint8List.fromList([0, 0, 0, 255, 200, 100, 50, 255]);
    EffectFilterInstance effect({double? param4}) => EffectFilterInstance(
      id: 'e',
      type: EffectFilterType.colorAdjust,
      startFrame: 0,
      endFrame: 11,
      param1: 0,
      param2: 0,
      param3: 0,
      param4: param4 ?? 0,
    );
    final engine = FilterEngine();
    // param4 defaults to 0, as in a project saved before the slider.
    expect(engine.applyEffectFilters(data, 2, 1, [effect()], 0), data);
    expect(engine.applyEffectFilters(data, 2, 1, [effect(param4: -50)], 0), [
      0,
      0,
      0,
      255,
      100,
      50,
      25,
      255,
    ]);
    // Preview and export share applyEffectFilters, so this is both.
    expect(effect(param4: 25).copyWith(param4: -25).param4, -25);
  });
}
