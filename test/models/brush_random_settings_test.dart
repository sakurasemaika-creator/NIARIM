import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/models/brush_random_settings.dart';

Brush _brush(String id) => Brush(
  id: id,
  name: id,
  size: 20,
  opacity: 80,
  spacing: 10,
  stabilization: false,
  stabilizationStrength: 50,
  pixelMode: false,
  fadeMode: FadeMode.off,
  strokeDecay: false,
);

void main() {
  group('Brush random variation settings', () {
    test('older brushes default to no random variation', () {
      final brush = _brush('random-defaults');
      expect(brush.randomSettings, BrushRandomSettings.defaults);
      expect(brush.toJson().containsKey('randomSettings'), isTrue);
    });

    test('all random variation values survive brush JSON round trip', () {
      final original = _brush('random-roundtrip').copyWith(
        randomSettings: const BrushRandomSettings(
          sizeJitter: 25,
          opacityJitter: 40,
          rotationJitter: 135,
          positionXJitter: 12,
          positionYJitter: 34,
          hueJitter: 75,
          saturationJitter: 56,
          brightnessJitter: 78,
        ),
      );

      final restored = Brush.fromJson(original.toJson());

      expect(restored.randomSettings, original.randomSettings);
    });

    test('imported values are clamped to the supported ranges', () {
      final restored = BrushRandomSettings.fromJson({
        'sizeJitter': -1,
        'opacityJitter': 101,
        'rotationJitter': 999,
        'positionXJitter': 300,
        'positionYJitter': 7.6,
        'hueJitter': -20,
        'saturationJitter': double.infinity,
        'brightnessJitter': 'invalid',
      });

      expect(restored.sizeJitter, 0);
      expect(restored.opacityJitter, 100);
      expect(restored.rotationJitter, 180);
      expect(restored.positionXJitter, 100);
      expect(restored.positionYJitter, 8);
      expect(restored.hueJitter, 0);
      expect(restored.saturationJitter, 0);
      expect(restored.brightnessJitter, 0);
    });

    test('copyWith clamps manually supplied values', () {
      final settings = BrushRandomSettings.defaults.copyWith(
        sizeJitter: 120,
        rotationJitter: -4,
        hueJitter: 240,
      );

      expect(settings.sizeJitter, 100);
      expect(settings.rotationJitter, 0);
      expect(settings.hueJitter, 180);
    });
  });
}
