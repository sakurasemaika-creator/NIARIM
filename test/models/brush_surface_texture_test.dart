import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/brush.dart';

Brush _brush(String id) => Brush(
  id: id,
  name: id,
  size: 16,
  opacity: 100,
  spacing: 4,
  stabilization: false,
  stabilizationStrength: 0,
  pixelMode: false,
  fadeMode: FadeMode.off,
  strokeDecay: false,
);

void main() {
  group('brush surface texture settings', () {
    test('surface texture is disabled when no image is assigned', () {
      final brush = _brush('surface-default');
      expect(brush.surfaceTexturePath, isNull);
      expect(brush.surfaceTextureStrength, 50);
      expect(brush.surfaceTextureScale, 1);
    });

    test('surface texture settings survive brush JSON round trip', () {
      final original = _brush('surface-roundtrip').copyWith(
        surfaceTexturePath: '/brushes/paper-grain.png',
        surfaceTextureStrength: 73,
        surfaceTextureScale: 2.4,
      );
      final restored = Brush.fromJson(original.toJson());
      expect(restored.surfaceTexturePath, original.surfaceTexturePath);
      expect(restored.surfaceTextureStrength, 73);
      expect(restored.surfaceTextureScale, 2.4);
    });

    test('legacy brush data has no surface texture and remains inert', () {
      final json = _brush('surface-legacy').toJson()
        ..remove('surfaceTexturePath')
        ..remove('surfaceTextureStrength')
        ..remove('surfaceTextureScale');
      final restored = Brush.fromJson(json);
      expect(restored.surfaceTexturePath, isNull);
      expect(restored.surfaceTextureStrength, 50);
      expect(restored.surfaceTextureScale, 1);
    });

    test('surface texture strength and scale are clamped', () {
      final brush = _brush('surface-clamp').copyWith(
        surfaceTextureStrength: 150,
        surfaceTextureScale: 40,
      );
      expect(brush.surfaceTextureStrength, 100);
      expect(brush.surfaceTextureScale, 20);
    });

    test('clearSurfaceTexture removes the image path but keeps preferences', () {
      final brush = _brush('surface-clear').copyWith(
        surfaceTexturePath: '/brushes/paper-grain.png',
        surfaceTextureStrength: 83,
        surfaceTextureScale: 3.2,
      );
      final cleared = brush.copyWith(clearSurfaceTexture: true);
      expect(cleared.surfaceTexturePath, isNull);
      expect(cleared.surfaceTextureStrength, 83);
      expect(cleared.surfaceTextureScale, 3.2);
    });
  });
}
