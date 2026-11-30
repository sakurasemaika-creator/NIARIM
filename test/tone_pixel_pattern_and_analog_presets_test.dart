import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/procedural_texture.dart';
import 'package:niarim/models/tone.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  int alpha(Uint8List pixels, int size, int x, int y) =>
      pixels[(y * size + x) * 4 + 3];

  test('Pixel scatter is isolated dots with one-pixel gaps on both axes', () {
    const size = 8;
    final pixels = generateBuiltInToneTexture(
      const Tone(id: 'Tone0009', name: 'ピクセル散らし（1px）'),
      size: size,
    );
    var filled = 0;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final expected = x.isEven && y.isEven ? 255 : 0;
        expect(
          alpha(pixels, size, x, y),
          expected,
          reason: 'one-dot one-gap at pixel ($x, $y)',
        );
        if (expected != 0) filled++;
      }
    }
    expect(filled, size * size ~/ 4);
  });

  test(
    'Diamond mesh is crossed 1px diagonal lines, not checker or stripes',
    () async {
      final service = ToneService();
      await service.init();
      final mesh = service.tones.singleWhere((t) => t.id == 'Tone0065');
      expect(mesh.name, 'ピクセル斜め格子（1px）');
      final pixels = generateBuiltInToneTexture(mesh, size: 32);
      final checker = generateBuiltInToneTexture(
        const Tone(id: 'Tone0007', name: 'ピクセル市松（1px）'),
        size: 32,
      );
      final stripe = generateBuiltInToneTexture(
        const Tone(id: 'Tone0050', name: 'ピクセル斜め縞（1px）'),
        size: 32,
      );
      expect(pixels, isNot(equals(checker)));
      expect(pixels, isNot(equals(stripe)));
      for (var y = 0; y < 32; y++) {
        for (var x = 0; x < 32; x++) {
          expect(
            alpha(pixels, 32, x, y),
            (x + y) % 4 == 0 || (x - y) % 4 == 0 ? 255 : 0,
            reason: 'diamond mesh at ($x, $y)',
          );
        }
      }
      service.dispose();
    },
  );

  test('Normal 1px grid, checker, border and stripe are distinct masks', () {
    const size = 8;
    final specs = [
      (name: 'ピクセル格子（1px）', matches: (int x, int y) => x.isEven || y.isEven),
      (name: 'ピクセル市松（1px）', matches: (int x, int y) => (x + y).isEven),
      (name: 'ピクセルボーダー（横1px）', matches: (int x, int y) => y.isEven),
      (name: 'ピクセルストライプ（縦1px）', matches: (int x, int y) => x.isEven),
    ];
    for (final spec in specs) {
      final pixels = generateBuiltInToneTexture(
        Tone(id: spec.name, name: spec.name),
        size: size,
      );
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          expect(
            alpha(pixels, size, x, y) != 0,
            spec.matches(x, y),
            reason: '${spec.name}: ($x,$y)',
          );
        }
      }
    }
  });

  test(
    'All six stocking and tights deniers remain registered and distinct',
    () async {
      final service = ToneService();
      await service.init();
      final patterns = <String>{};
      for (final denier in [10, 20, 30, 40, 60, 80]) {
        final tone = service.tones.singleWhere(
          (t) => t.name.contains('$denierデニール'),
        );
        final pixels = generateBuiltInToneTexture(tone, size: 64);
        patterns.add(
          String.fromCharCodes([
            // The yarn is antialiased: same mesh, different thickness.
            for (var i = 3; i < pixels.length; i += 4) pixels[i],
          ]),
        );
      }
      expect(patterns.length, 6);
      expect(service.tones.any((t) => t.id == 'Tone0009'), isTrue);
      expect(service.tones.any((t) => t.id == 'Tone0063'), isFalse);
      expect(service.tones.any((t) => t.id == 'Tone0064'), isFalse);
      service.dispose();
    },
  );

  test(
    'Unedited legacy inverses retire but personalized copies survive',
    () async {
      for (final retired in [
        const Tone(id: 'Tone0063', name: 'ピクセル格子反転（1px）'),
        const Tone(id: 'Tone0064', name: 'ピクセル市松反転（1px）'),
      ]) {
        SharedPreferences.setMockInitialValues({
          'tones': [jsonEncode(retired.toJson())],
        });
        final stock = ToneService();
        await stock.init();
        expect(stock.tones.any((t) => t.id == retired.id), isFalse);
        expect(stock.tones.any((t) => t.id == 'Tone0009'), isTrue);
        stock.dispose();

        SharedPreferences.setMockInitialValues({
          'tones': [jsonEncode(retired.copyWith(isFavorite: true).toJson())],
        });
        final favorite = ToneService();
        await favorite.init();
        expect(
          favorite.tones.any((t) => t.id == retired.id && t.isFavorite),
          isTrue,
        );
        favorite.dispose();

        SharedPreferences.setMockInitialValues({
          'tones': [
            jsonEncode(
              retired.copyWith(name: 'カスタム反転模様', tags: ['custom']).toJson(),
            ),
          ],
        });
        final renamed = ToneService();
        await renamed.init();
        expect(
          renamed.tones.any((t) => t.id == retired.id && t.name == 'カスタム反転模様'),
          isTrue,
        );
        renamed.dispose();
      }
    },
  );

  test('Charcoal, gouache, 4B pencil and pastel have real grain settings', () {
    final brushes = {for (final b in BrushService.builtInBrushes) b.id: b};
    // Grain leaves paper between the pigment; where pigment lands it is the
    // chosen colour (opacity 100), so the grain is lighter than it was when
    // these brushes were also see-through. Gouache is an opaque, matte
    // paint: no paper shows inside it at a usual pressure (only its edge
    // is a little dry, from its edge jitter and bristle marks).
    final types = <String, int>{
      'Brush0026': 55,
      'Brush0027': 0,
      'Brush0028': 35,
      'Brush0029': 45,
    };
    for (final entry in types.entries) {
      final brush = brushes[entry.key];
      expect(brush, isNotNull, reason: entry.key);
      expect(brush!.grainStrength, entry.value, reason: brush.name);
      expect(brush.pressureOff.edgeJitter.enabled, isTrue);
    }
  });
}
