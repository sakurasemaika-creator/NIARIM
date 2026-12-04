import 'dart:typed_data';

import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/filter_engine.dart'
    show EffectFilterType, FilterEngine;
import 'package:niarim/models/effect_filter_instance.dart';

void main() {
  const width = 1;
  const height = 1;
  const original = [200, 100, 50, 255];
  const fadeColor = Color(0xFF0000FF);

  Uint8List render(EffectFilterInstance effect, int frame) {
    return FilterEngine().applyEffectFilters(
      Uint8List.fromList(original),
      width,
      height,
      [effect],
      frame,
    );
  }

  test(
    'fade-in reveals the original picture over its configured frame length',
    () {
      const effect = EffectFilterInstance(
        id: 'fade-in',
        type: EffectFilterType.fadeIn,
        startFrame: 2,
        endFrame: 7,
        param1: 3,
        fadeColor: fadeColor,
      );

      expect(render(effect, 2), [0, 0, 255, 255]);
      expect(render(effect, 3), [100, 50, 153, 255]);
      expect(render(effect, 4), original);
      expect(render(effect, 7), original);
    },
  );

  test('fade-out reaches the configured colour over its final frames', () {
    const effect = EffectFilterInstance(
      id: 'fade-out',
      type: EffectFilterType.fadeOut,
      startFrame: 2,
      endFrame: 7,
      param1: 3,
      fadeColor: fadeColor,
    );

    expect(render(effect, 2), original);
    expect(render(effect, 4), original);
    expect(render(effect, 5), original);
    expect(render(effect, 6), [100, 50, 153, 255]);
    expect(render(effect, 7), [0, 0, 255, 255]);
  });

  test('fade length is capped to the selected effect range', () {
    const fadeIn = EffectFilterInstance(
      id: 'long-fade-in',
      type: EffectFilterType.fadeIn,
      startFrame: 4,
      endFrame: 6,
      param1: 99,
      fadeColor: fadeColor,
    );
    const fadeOut = EffectFilterInstance(
      id: 'long-fade-out',
      type: EffectFilterType.fadeOut,
      startFrame: 4,
      endFrame: 6,
      param1: 99,
      fadeColor: fadeColor,
    );

    expect(render(fadeIn, 4), [0, 0, 255, 255]);
    expect(render(fadeIn, 6), original);
    expect(render(fadeOut, 4), original);
    expect(render(fadeOut, 6), [0, 0, 255, 255]);
  });

  test(
    'legacy fade entries keep their saved direction and full-range behaviour',
    () {
      const fadeOut = EffectFilterInstance(
        id: 'legacy-fade-out',
        type: EffectFilterType.fade,
        startFrame: 0,
        endFrame: 2,
        fadeColor: fadeColor,
      );
      const fadeIn = EffectFilterInstance(
        id: 'legacy-fade-in',
        type: EffectFilterType.fade,
        startFrame: 0,
        endFrame: 2,
        fadeColor: fadeColor,
        fadeIn: true,
      );

      expect(render(fadeOut, 0), original);
      expect(render(fadeOut, 2), [0, 0, 255, 255]);
      expect(render(fadeIn, 0), [0, 0, 255, 255]);
      expect(render(fadeIn, 2), original);
    },
  );
}
