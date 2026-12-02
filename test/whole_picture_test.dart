import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/widgets/whole_picture.dart';

/// [WholePicture]: a list cover shows the whole picture inside its box (the
/// owner's decision, 2026-12-02), with the paper behind the picture's own
/// rectangle only.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Uint8List png(int width, int height) => img.encodePng(
    img.Image(width: width, height: height)..clear(img.ColorRgb8(200, 30, 30)),
  );

  Future<void> show(
    WidgetTester tester,
    ImageProvider image, {
    double? aspectRatio,
    double cornerRadius = 0,
  }) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: 120,
          height: 80,
          child: WholePicture(
            image: image,
            aspectRatio: aspectRatio,
            cornerRadius: cornerRadius,
            paper: const ColoredBox(
              key: Key('paper'),
              color: Color(0xFFF3EAD6),
            ),
            errorBuilder: (_) =>
                const ColoredBox(key: Key('failed'), color: Color(0xFF000000)),
          ),
        ),
      ),
    ),
  );

  Future<void> decode(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  testWidgets('a wide picture fills the width and is centred, the paper '
      'only behind it', (tester) async {
    await show(tester, MemoryImage(png(200, 50)), aspectRatio: 1);
    await decode(tester);
    final box = tester.getRect(find.byType(WholePicture));
    final paper = tester.getRect(find.byKey(const Key('paper')));
    // 4:1 in a 120×80 box: 120×30, centred.
    expect(paper.size, const Size(120, 30));
    expect(paper.center, box.center);
    final picture = tester.renderObject<RenderImage>(find.byType(RawImage));
    expect(picture.image, isNotNull);
    final fitted = applyBoxFit(
      picture.fit!,
      Size(picture.image!.width.toDouble(), picture.image!.height.toDouble()),
      picture.size,
    );
    expect(fitted.source, const Size(200, 50));
  });

  testWidgets('a tall picture fills the height and is centred', (tester) async {
    await show(tester, MemoryImage(png(50, 100)));
    await decode(tester);
    final paper = tester.getRect(find.byKey(const Key('paper')));
    expect(paper.size, const Size(40, 80));
    expect(paper.center, tester.getRect(find.byType(WholePicture)).center);
  });

  testWidgets('before the picture is decoded, the paper takes the expected '
      'shape', (tester) async {
    await show(tester, MemoryImage(png(200, 50)), aspectRatio: 1.5);
    // Not decoded yet: the work's canvas shape (1.5 → 120×80).
    expect(
      tester.getRect(find.byKey(const Key('paper'))).size,
      const Size(120, 80),
    );
    await decode(tester);
    expect(
      tester.getRect(find.byKey(const Key('paper'))).size,
      const Size(120, 30),
    );
  });

  testWidgets('a picture that cannot be read shows the error over the whole '
      'box', (tester) async {
    await show(
      tester,
      MemoryImage(Uint8List.fromList(List<int>.filled(64, 7))),
      aspectRatio: 1,
    );
    await decode(tester);
    expect(find.byKey(const Key('paper')), findsNothing);
    expect(
      tester.getRect(find.byKey(const Key('failed'))),
      tester.getRect(find.byType(WholePicture)),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the corners are no rounder than a quarter of the shorter side', (
    tester,
  ) async {
    await show(tester, MemoryImage(png(200, 50)), cornerRadius: 10);
    await decode(tester);
    final clip = tester.renderObject<RenderClipRRect>(find.byType(ClipRRect));
    final rrect = clip.clipper!.getClip(clip.size);
    // 120×30: a quarter of 30 is 7.5.
    expect(rrect.tlRadiusX, 7.5);
  });
}
