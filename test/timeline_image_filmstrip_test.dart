// 画像クリップはただの色帯ではなく、その時表示される画を帯いっぱいに
// 並べる（動画のフィルムストリップと同じ考え方）。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/timeline/widgets/video_filmstrip.dart';

// 1x1の赤いPNG。
const _redPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFAAH/q842iQAAAABJRU5ErkJggg==';

void main() {
  testWidgets('an image clip shows its picture repeated along the band', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('niarim-image-strip-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/picture.png')
      ..writeAsBytesSync(base64Decode(_redPngBase64));
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 40,
            child: ImageFilmstrip(filePath: file.path, lengthFrames: 24),
          ),
        ),
      ),
    );
    await tester.pump();

    // 320px幅・40px高さなら、動画と同じ規則で8コマ並ぶ。
    expect(find.byKey(const ValueKey('imageFilmstripSlot0')), findsOneWidget);
    expect(find.byKey(const ValueKey('imageFilmstripSlot7')), findsOneWidget);
    expect(find.byKey(const ValueKey('imageFilmstripSlot8')), findsNothing);
    expect(find.byType(Image), findsNWidgets(8));
    // 全スロットが同じ小さなデコード（帯の高さ）を共有する。
    for (final image in tester.widgetList<Image>(find.byType(Image))) {
      final provider = image.image as ResizeImage;
      expect(provider.height, 40);
    }
  });

  testWidgets('a missing picture leaves the plain band, without an error', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 40,
            child: ImageFilmstrip(
              filePath: '/no/such/picture.png',
              lengthFrames: 24,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
