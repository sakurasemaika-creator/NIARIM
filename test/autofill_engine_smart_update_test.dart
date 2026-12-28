import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/autofill_engine.dart';
import 'package:niarim/engine/perceptual_color_mixer.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/models/autofill_gradient.dart';

void main() {
  const width = 9;
  const height = 9;
  const part = AutofillPart(id: 'part', name: 'part', color: 0xFF00CC66);

  Uint8List lineartRect(int left, int top, int right, int bottom) {
    final data = Uint8List(width * height * 4);
    void setLine(int x, int y) {
      data[(y * width + x) * 4 + 3] = 255;
    }

    for (var x = left; x <= right; x++) {
      setLine(x, top);
      setLine(x, bottom);
    }
    for (var y = top; y <= bottom; y++) {
      setLine(left, y);
      setLine(right, y);
    }
    return data;
  }

  void setRgba(Uint8List data, int x, int y, int r, int g, int b, int a) {
    final i = (y * width + x) * 4;
    data[i] = r;
    data[i + 1] = g;
    data[i + 2] = b;
    data[i + 3] = a;
  }

  List<int> rgba(Uint8List data, int x, int y) {
    final i = (y * width + x) * 4;
    return data.sublist(i, i + 4);
  }

  test('a small part uses both gradient ends during repaint and recolor', () {
    final lineart = lineartRect(2, 3, 6, 5);
    final gradient = AutofillGradient.defaultTwoColor(0xFFFF0000, 0xFF0000FF);
    final paint = part.copyWith(gradient: gradient);
    final engine = AutofillEngine();
    final fill = engine.repaint(
      lineartData: lineart,
      width: width,
      height: height,
      part: paint,
    );
    expect(rgba(fill, 3, 4), [255, 0, 0, 255]);
    // The middle mixes like paint (the oil/watercolour mixing), not by
    // straight RGB interpolation.
    final middle = mixPerceptualColor(
      const ui.Color(0xFFFF0000),
      const ui.Color(0xFF0000FF),
      0.5,
    ).toARGB32();
    expect(rgba(fill, 4, 4), [
      (middle >> 16) & 0xFF,
      (middle >> 8) & 0xFF,
      middle & 0xFF,
      255,
    ]);
    expect(rgba(fill, 5, 4), [0, 0, 255, 255]);
    expect(rgba(fill, 2, 4), [0, 0, 0, 0]);
    final recolored = engine.colorUpdate(
      existingData: fill,
      width: width,
      height: height,
      part: part.copyWith(gradient: gradient.copyWith(angle: 180)),
    );
    expect(rgba(recolored, 3, 4), [0, 0, 255, 255]);
    expect(rgba(recolored, 5, 4), [255, 0, 0, 255]);
  });

  test(
    'radial gradient reaches its stops within a small part in both directions',
    () {
      final lineart = lineartRect(2, 2, 6, 6);
      final gradient = AutofillGradient.defaultTwoColor(0xFFFF0000, 0xFF0000FF);
      for (final type in [
        AutofillGradientType.radialCenterOut,
        AutofillGradientType.radialOutCenter,
      ]) {
        final fill = AutofillEngine().repaint(
          lineartData: lineart,
          width: width,
          height: height,
          part: part.copyWith(gradient: gradient.copyWith(type: type)),
        );
        final outward = type == AutofillGradientType.radialCenterOut;
        expect(rgba(fill, 4, 4), outward ? [255, 0, 0, 255] : [0, 0, 255, 255]);
        expect(rgba(fill, 3, 3), outward ? [0, 0, 255, 255] : [255, 0, 0, 255]);
      }
    },
  );

  test('blue to yellow gradient passes through green, not grey', () {
    final lineart = lineartRect(2, 3, 6, 5);
    final gradient = AutofillGradient.defaultTwoColor(0xFF0000FF, 0xFFFFFF00);
    final fill = AutofillEngine().repaint(
      lineartData: lineart,
      width: width,
      height: height,
      part: part.copyWith(gradient: gradient),
    );
    expect(rgba(fill, 3, 4), [0, 0, 255, 255]);
    expect(rgba(fill, 5, 4), [255, 255, 0, 255]);
    final middle = rgba(fill, 4, 4);
    // Paint-like mixing: green leads and the colour stays vivid, where
    // straight RGB interpolation would give a muddy grey (128, 128, 128).
    expect(middle[1], greaterThan(middle[0]));
    expect(middle[1], greaterThan(middle[2]));
    final spread =
        [middle[0], middle[1], middle[2]].reduce((a, b) => a > b ? a : b) -
        [middle[0], middle[1], middle[2]].reduce((a, b) => a < b ? a : b);
    expect(spread, greaterThan(60));
    expect(middle[3], 255);
  });

  test('smart update preserves edited overlap and fills newly added area', () {
    final lineart = lineartRect(1, 1, 7, 7);
    final existing = Uint8List(width * height * 4);

    // Existing manually adjusted fill occupies only the old center region.
    for (var y = 3; y <= 5; y++) {
      for (var x = 3; x <= 5; x++) {
        setRgba(existing, x, y, 210, 40, 70, 255);
      }
    }

    final result = AutofillEngine().smartUpdate(
      lineartData: lineart,
      existingData: existing,
      width: width,
      height: height,
      part: part,
    );

    // Existing manual color survives where old and new shapes overlap.
    expect(rgba(result, 4, 4), [210, 40, 70, 255]);
    // Newly exposed area uses the current part color.
    expect(rgba(result, 2, 2), [0, 204, 102, 255]);
    // Outside the current lineart remains transparent.
    expect(rgba(result, 0, 0), [0, 0, 0, 0]);
  });

  test('updating one part leaves a different part byte-for-byte unchanged', () {
    final lineart = lineartRect(1, 1, 7, 7);
    final editedPart = Uint8List(width * height * 4);
    final untouchedPart = Uint8List(width * height * 4);

    setRgba(editedPart, 4, 4, 210, 40, 70, 255);
    setRgba(untouchedPart, 2, 2, 25, 90, 230, 255);
    setRgba(untouchedPart, 6, 6, 12, 180, 90, 180);
    final untouchedBefore = Uint8List.fromList(untouchedPart);

    final updatedPart = AutofillEngine().execute(
      mode: AutofillMode.smartUpdate,
      lineartData: lineart,
      existingData: editedPart,
      width: width,
      height: height,
      part: part,
    )!;

    expect(rgba(updatedPart, 4, 4), [210, 40, 70, 255]);
    expect(
      untouchedPart,
      untouchedBefore,
      reason: 'smart update must not mutate buffers belonging to another part',
    );
  });

  test(
    'smart update removes paint that is no longer inside current lineart',
    () {
      final lineart = lineartRect(2, 2, 6, 6);
      final existing = Uint8List(width * height * 4);
      setRgba(existing, 1, 1, 210, 40, 70, 255);
      setRgba(existing, 4, 4, 210, 40, 70, 255);

      final result = AutofillEngine().execute(
        mode: AutofillMode.smartUpdate,
        lineartData: lineart,
        existingData: existing,
        width: width,
        height: height,
        part: part,
      )!;

      expect(rgba(result, 1, 1), [0, 0, 0, 0]);
      expect(rgba(result, 4, 4), [210, 40, 70, 255]);
    },
  );
}
