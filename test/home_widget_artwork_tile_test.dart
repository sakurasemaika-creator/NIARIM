import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/home_widget_service.dart';
import 'package:niarim/services/shortcut_widget_renderer.dart';

import 'helpers/load_app_fonts.dart';

/// 作品のフレームを表示するウィジェット（「作品を選ぶ」）は、意匠と同じ
/// 角丸のタイルいっぱいにフレームを敷き、下の左右の真ん中に縁取りした文を
/// 置く（所有者の依頼、2026-12-02「ウィジェットの領域いっぱいにその画像を
/// 表示するようにしてください。文字は左右中央下側に縁取り付きで表示して、
/// 起動画面のウィジェットはアイコンを表示するのでなくNIARIMという文字を
/// 下側に表示してください」）。
void main() {
  testWidgets('the artwork tile is filled by the frame, rounded like the '
      'design, with an outlined label at the bottom centre', (tester) async {
    await loadAppFonts(tester);
    const scale = 3.0;
    const red = Color(0xFFE53935);
    const white = Color(0xFFFFFFFF);
    final out = Directory('build/home-widget-artwork-tile')
      ..createSync(recursive: true);
    final logo = (await tester.runAsync(ShortcutWidgetLogo.load))!;
    addTearDown(logo.dispose);

    for (final launch in [false, true]) {
      for (final shape in ShortcutWidgetShape.values) {
        for (final frameSize in const [Size(160, 90), Size(90, 160)]) {
          final result = await tester.runAsync(() async {
            final recorder = ui.PictureRecorder();
            Canvas(
              recorder,
            ).drawRect(Offset.zero & frameSize, Paint()..color = red);
            final frame = await recorder.endRecording().toImage(
              frameSize.width.toInt(),
              frameSize.height.toInt(),
            );
            final image = await renderArtworkWidgetImage(
              frame: frame,
              caption: '作品をつくる',
              icon: launch ? null : Icons.brush_outlined,
              logo: launch ? logo : null,
              locale: const Locale('ja'),
              colors: const [Color(0xFF2E7D32), Color(0xFF81C784)],
              foreground: white,
              shape: shape,
              scale: scale,
            );
            frame.dispose();
            final rgba = await image.toByteData();
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            final width = image.width;
            image.dispose();
            File(
              '${out.path}/${launch ? 'launch' : 'create'}_${shape.name}_'
              '${frameSize.width.toInt()}x${frameSize.height.toInt()}.png',
            ).writeAsBytesSync(png!.buffer.asUint8List());
            return (rgba!.buffer.asUint8List(), width);
          });
          final (bytes, width) = result!;
          Color at(double x, double y) {
            final i = ((y * scale).round() * width + (x * scale).round()) * 4;
            return Color.fromARGB(
              bytes[i + 3],
              bytes[i],
              bytes[i + 1],
              bytes[i + 2],
            );
          }

          bool isRed(Color c) =>
              (c.r * 255 - 0xE5).abs() < 6 &&
              (c.g * 255 - 0x39).abs() < 6 &&
              (c.b * 255 - 0x35).abs() < 6;
          const margin = ShortcutWidgetDesign.shadowMargin;
          final size = ShortcutWidgetDesign.tileSizeOf(shape);
          final tile = Rect.fromLTWH(margin, margin, size.width, size.height);
          final label = '${launch ? 'launch' : 'create'} $shape $frameSize';
          // The corner is cut round like the other looks.
          expect(
            at(tile.left + 1, tile.top + 1).a,
            lessThan(0.5),
            reason: label,
          );
          // The frame fills the tile: its edges and middle are the picture.
          for (final p in [
            Offset(tile.center.dx, tile.top + 2),
            Offset(tile.left + 2, tile.center.dy),
            Offset(tile.right - 2, tile.center.dy),
            tile.center,
          ]) {
            expect(isRed(at(p.dx, p.dy)), isTrue, reason: '$label $p');
          }
          // The label is drawn at the bottom centre, in the foreground with a
          // dark outline around it.
          var light = 0, dark = 0, lightLeft = 0, lightRight = 0;
          final bottom = tile.bottom - ArtworkWidgetDesign.padding;
          for (var y = bottom - 22; y < bottom + 2; y += 1 / scale) {
            for (var x = tile.left; x < tile.right; x += 1 / scale) {
              final c = at(x, y);
              if (c.r > 0.95 && c.g > 0.95 && c.b > 0.95) {
                light++;
                if (x < tile.center.dx) lightLeft++;
                if (x >= tile.center.dx) lightRight++;
              } else if (c.r < 0.3 && c.g < 0.3 && c.b < 0.3) {
                dark++;
              }
            }
          }
          expect(light, greaterThan(40), reason: label);
          expect(dark, greaterThan(40), reason: label);
          // Centred: about as much of the label on each side of the middle.
          final share = lightLeft / (lightLeft + lightRight);
          expect(share, inInclusiveRange(0.35, 0.65), reason: label);
        }
      }
    }
  });
}
