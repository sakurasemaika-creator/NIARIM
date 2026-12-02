import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/home_widget_service.dart';
import 'package:niarim/services/shortcut_widget_renderer.dart';

import 'helpers/load_app_fonts.dart';

/// 作品のフレームを表示するウィジェット（「作品を選ぶ」）も、意匠と同じ
/// 角丸のタイルに焼く（所有者の依頼、2026-12-02「ウィジェットように作品と
/// サムネを選んだ時にも他の選択肢と同じく角丸にしてください」）。
void main() {
  testWidgets('the artwork tile is rounded like the design, shows the whole '
      'frame with rounded corners and the caption below it', (tester) async {
    await loadAppFonts(tester);
    const scale = 3.0;
    const red = Color(0xFFE53935);
    const start = Color(0xFF2E7D32);
    const end = Color(0xFF81C784);
    const white = Color(0xFFFFFFFF);
    final out = Directory('build/home-widget-artwork-tile')
      ..createSync(recursive: true);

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
            icon: Icons.brush_outlined,
            locale: const Locale('ja'),
            colors: const [start, end],
            foreground: white,
            shape: shape,
            scale: scale,
          );
          frame.dispose();
          final rgba = await image.toByteData();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          final size = (image.width, image.height);
          image.dispose();
          File(
            '${out.path}/${shape.name}_${frameSize.width.toInt()}x'
            '${frameSize.height.toInt()}.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
          return (rgba!.buffer.asUint8List(), size);
        });
        final (bytes, (width, height)) = result!;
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
        final tile = Rect.fromLTWH(
          margin,
          margin,
          ShortcutWidgetDesign.tileSizeOf(shape).width,
          ShortcutWidgetDesign.tileSizeOf(shape).height,
        );
        final label = '$shape $frameSize';
        // The tile's corner is cut round (as transparent as outside the tile).
        expect(at(tile.left + 1, tile.top + 1).a, lessThan(0.5), reason: label);
        // The middle of the tile's top edge is the gradient, not the frame.
        expect(isRed(at(tile.center.dx, tile.top + 3)), isFalse, reason: label);
        // The whole frame is shown, fitted into the space above the caption.
        final frameRect = ArtworkWidgetDesign.frameRect(
          tile,
          frameSize,
          ArtworkWidgetDesign.iconSize,
        );
        expect(
          isRed(at(frameRect.center.dx, frameRect.center.dy)),
          isTrue,
          reason: label,
        );
        expect(
          frameRect.width / frameRect.height,
          closeTo(frameSize.aspectRatio, 0.01),
          reason: label,
        );
        // Its corners are rounded too.
        expect(
          isRed(at(frameRect.left + 1, frameRect.top + 1)),
          isFalse,
          reason: label,
        );
        expect(
          isRed(at(frameRect.left + 1, frameRect.center.dy)),
          isTrue,
          reason: label,
        );
        // The caption is drawn in the foreground below the frame.
        var light = 0;
        final captionTop = tile.bottom - ArtworkWidgetDesign.padding - 16;
        for (
          var y = captionTop;
          y < tile.bottom - ArtworkWidgetDesign.padding;
          y += 1 / scale
        ) {
          for (var x = tile.left + 12; x < tile.right - 12; x += 1 / scale) {
            final c = at(x, y);
            if (c.r > 0.95 && c.g > 0.95 && c.b > 0.95) light++;
          }
        }
        expect(light, greaterThan(40), reason: label);
      }
    }
  });
}
