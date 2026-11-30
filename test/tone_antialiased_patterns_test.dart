import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/procedural_texture.dart';
import 'package:niarim/models/tone.dart';

/// 網点・同心円・波線は縁を画素の中の覆う割合で描く。網点のインクの量は
/// 名前の割合（所有者の判断、2026-11-28「網点の濃さは名前の通りにして」）。
///
/// 以前は画素の角で内外を決めた2値で、網点は点が半画素ずれて左右非対称、
/// 縁は段になっていた。縁をなめらかにしたときはインクの量を以前の2値の網点に
/// 合わせていて、「網点 50%」のインクは約35%だった。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  double ink(Uint8List rgba) {
    var sum = 0;
    for (var i = 3; i < rgba.length; i += 4) {
      sum += rgba[i];
    }
    return sum / 255 / (rgba.length / 4);
  }

  bool hasSoftEdges(Uint8List rgba) {
    for (var i = 3; i < rgba.length; i += 4) {
      if (rgba[i] > 0 && rgba[i] < 255) return true;
    }
    return false;
  }

  test('網点のインクの量は名前の割合（10%〜90%）', () {
    for (var percent = 10; percent <= 90; percent += 10) {
      final rgba = generateBuiltInToneTexture(
        Tone(id: 'd$percent', name: '網点 $percent%'),
      );
      expect(ink(rgba), closeTo(percent / 100, 0.01), reason: '$percent%');
      expect(hasSoftEdges(rgba), isTrue, reason: '$percent%');
    }
  });

  test('網点の点はセルの真ん中にあり、上下左右に対称', () {
    final tone = const Tone(id: 'd', name: '網点 40%');
    final size = toneTileSize(tone);
    final rgba = generateBuiltInToneTexture(tone);
    int a(int x, int y) => rgba[(y * size + x) * 4 + 3];
    const cell = 16;
    for (var y = 0; y < cell; y++) {
      for (var x = 0; x < cell; x++) {
        expect(a(x, y), a(cell - 1 - x, y), reason: '($x, $y)');
        expect(a(x, y), a(x, cell - 1 - y), reason: '($x, $y)');
      }
    }
  });

  test('70%までは点が離れ、80%からは隣とつながって白い穴が残る', () {
    // A disc fills π/4 (about 78.5%) of its cell when it touches the edges.
    int a(Uint8List rgba, int x, int y) => rgba[(y * 64 + x) * 4 + 3];
    for (final percent in [10, 50, 70]) {
      final rgba = generateBuiltInToneTexture(
        Tone(id: 'd', name: '網点 $percent%'),
      );
      // Between two dots, the middle of a cell edge stays paper (at 70% the
      // dots almost touch, so only the dot's soft edge reaches it).
      final gap = percent <= 50 ? 0 : 254;
      expect(a(rgba, 0, 8), lessThanOrEqualTo(gap), reason: '$percent%');
      expect(a(rgba, 8, 0), lessThanOrEqualTo(gap), reason: '$percent%');
    }
    for (final percent in [80, 90]) {
      final rgba = generateBuiltInToneTexture(
        Tone(id: 'd', name: '網点 $percent%'),
      );
      // Neighbouring dots join at the edge middles; the cell corners, half
      // way between four dots, stay paper.
      expect(a(rgba, 0, 8), 255, reason: '$percent%');
      expect(a(rgba, 8, 0), 255, reason: '$percent%');
      expect(a(rgba, 0, 0), 0, reason: '$percent%');
    }
  });

  test('同心円と波線の縁はなめらかで、波線は傾いた所も同じ太さ', () {
    for (final name in ['同心円', '波線']) {
      final rgba = generateBuiltInToneTexture(Tone(id: name, name: name));
      expect(hasSoftEdges(rgba), isTrue, reason: name);
    }
    final wave = generateBuiltInToneTexture(const Tone(id: 'w', name: '波線'));
    // Ink across each column: the line is about 2px thick measured across
    // the curve, so a column through a steep part holds more ink, but never
    // the 2px-per-line of a line measured straight down.
    const size = 64;
    for (final x in [0, 4, 8, 12]) {
      var sum = 0.0;
      for (var y = 0; y < size; y++) {
        sum += wave[(y * size + x) * 4 + 3] / 255;
      }
      final perLine = sum / (size / 8);
      expect(perLine, greaterThan(1.9), reason: 'column $x');
      expect(perLine, lessThan(3.4), reason: 'column $x');
    }
  });
}
