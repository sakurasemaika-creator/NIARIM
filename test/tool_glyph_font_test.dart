// ツールバーの消しゴム・バケツ塗り・図形の印は、同梱の小さな書体
// （assets/fonts/NiarimToolGlyphs.otf、Font Awesome Free 7 Solidの3字だけ）で
// 描く。以前はfont_awesome_flutterのパッケージを入れていて、1字も使わない
// Brands・Regularの書体（約0.3MB）もアプリに入っていた。
//
// 印は前と同じ形・大きさで描かれること（字の幅＝送り幅、高さ＝大きさ）、
// 書体に3字だけが入っていること、パッケージがもう入っていないことを見張る。
// 前のFaIconと画素が同じことは、置き換えたときにパッケージの書体と並べて
// 3字×5つの大きさ×3つの色で確かめた（2026-12-02）。
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/toolbar_item.dart';
import 'package:niarim/widgets/tool_glyph.dart';

import 'helpers/load_app_fonts.dart';

/// The Unicode code points the font's cmap maps (format 4 and 12 subtables of
/// the Unicode and Windows Unicode platforms).
Set<int> _mappedCodePoints(Uint8List font) {
  final data = ByteData.sublistView(font);
  final tables = data.getUint16(4);
  var cmap = -1;
  for (var i = 0; i < tables; i++) {
    final record = 12 + i * 16;
    final tag = String.fromCharCodes(font.sublist(record, record + 4));
    if (tag == 'cmap') cmap = data.getUint32(record + 8);
  }
  expect(cmap, isNonNegative);
  final points = <int>{};
  final subtables = data.getUint16(cmap + 2);
  for (var i = 0; i < subtables; i++) {
    final platform = data.getUint16(cmap + 4 + i * 8);
    final encoding = data.getUint16(cmap + 6 + i * 8);
    if (!(platform == 0 ||
        (platform == 3 && (encoding == 1 || encoding == 10)))) {
      continue;
    }
    final at = cmap + data.getUint32(cmap + 8 + i * 8);
    final format = data.getUint16(at);
    if (format == 4) {
      final segments = data.getUint16(at + 6) ~/ 2;
      final ends = at + 14;
      final starts = ends + segments * 2 + 2;
      for (var s = 0; s < segments; s++) {
        final end = data.getUint16(ends + s * 2);
        final start = data.getUint16(starts + s * 2);
        if (start == 0xFFFF) continue;
        for (var c = start; c <= end; c++) {
          points.add(c);
        }
      }
    } else if (format == 12) {
      final groups = data.getUint32(at + 12);
      for (var g = 0; g < groups; g++) {
        final start = data.getUint32(at + 16 + g * 12);
        final end = data.getUint32(at + 20 + g * 12);
        for (var c = start; c <= end; c++) {
          points.add(c);
        }
      }
    }
  }
  return points;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the tool glyph font holds just the three marks', () {
    final font = File('assets/fonts/NiarimToolGlyphs.otf').readAsBytesSync();
    expect(font.length, lessThan(8 * 1024));
    expect(_mappedCodePoints(font), {
      ToolGlyphs.eraser.data.codePoint,
      ToolGlyphs.fillDrip.data.codePoint,
      ToolGlyphs.shapes.data.codePoint,
    });
    for (final glyph in [
      ToolGlyphs.eraser,
      ToolGlyphs.fillDrip,
      ToolGlyphs.shapes,
    ]) {
      expect(glyph.data.fontFamily, 'NiarimToolGlyphs');
      expect(glyph.data.fontPackage, isNull);
    }
    // The Font Awesome package (and its unused Brands and Regular fonts) is no
    // longer part of the app.
    expect(
      File('pubspec.yaml').readAsStringSync(),
      isNot(contains('font_awesome')),
    );
    expect(
      File('pubspec.lock').readAsStringSync(),
      isNot(contains('font_awesome')),
    );
  });

  testWidgets(
    'each mark is drawn at its own width and the size tall, with ink',
    (tester) async {
      await loadAppFonts(tester);
      // Advance widths of the font (units per em 512).
      const advances = {0xf12d: 576, 0xf576: 576, 0xf61f: 512};
      final key = GlobalKey();
      for (final glyph in [
        ToolGlyphs.eraser,
        ToolGlyphs.fillDrip,
        ToolGlyphs.shapes,
      ]) {
        for (final size in [15.0, 18.0, 20.0, 24.0]) {
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: RepaintBoundary(
                  key: key,
                  child: ColoredBox(
                    color: const Color(0xFFFFFFFF),
                    child: ToolGlyph(
                      glyph,
                      size: size,
                      color: const Color(0xFF000000),
                    ),
                  ),
                ),
              ),
            ),
          );
          final box = tester.getSize(find.byType(ToolGlyph));
          expect(
            box.width,
            closeTo(size * advances[glyph.data.codePoint]! / 512, 0.01),
          );
          expect(box.height, closeTo(size, 0.01));
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          late Uint8List pixels;
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final data = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            pixels = data!.buffer.asUint8List();
            image.dispose();
          });
          var inked = 0;
          for (var i = 0; i < pixels.length; i += 4) {
            if (pixels[i] < 128) inked++;
          }
          // A real glyph, not an empty box or a square tofu.
          expect(
            inked,
            greaterThan(pixels.length ~/ 4 ~/ 8),
            reason: '$glyph $size',
          );
          expect(
            inked,
            lessThan(pixels.length ~/ 4 * 9 ~/ 10),
            reason: '$glyph $size',
          );
        }
      }
    },
  );

  testWidgets('the toolbar draws the eraser, bucket and shape marks with it', (
    tester,
  ) async {
    for (final (id, glyph) in [
      (ToolbarItemId.eraser, ToolGlyphs.eraser),
      (ToolbarItemId.bucket, ToolGlyphs.fillDrip),
      (ToolbarItemId.shape, ToolGlyphs.shapes),
    ]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: id.buildIcon(size: 24),
        ),
      );
      final drawn = tester.widget<ToolGlyph>(find.byType(ToolGlyph));
      expect(drawn.icon, glyph.data);
    }
  });
}
