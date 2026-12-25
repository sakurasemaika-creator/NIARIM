import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/autofill_reference_decision.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/screens/autofill/reference_image_panel.dart';

void main() {
  group('reference image setup data', () {
    test('round-trips locally and stays out of shared files', () {
      const preset = AutofillPreset(
        id: 'preset1',
        name: 'キャラ',
        referenceImagePath: '/device/reference.png',
        parts: [
          AutofillPart(
            id: 'face',
            name: '顔',
            color: 0xFFFFD5B0,
            referenceX: 0.5,
            referenceY: 0.3,
          ),
        ],
      );
      final restored = AutofillPreset.fromJson(preset.toJson());
      expect(restored.referenceImagePath, '/device/reference.png');
      expect(restored.parts.single.referenceX, 0.5);
      expect(restored.parts.single.referenceY, 0.3);

      final shared = AutofillPreset.fromJson(preset.toSharedJson());
      expect(shared.referenceImagePath, isNull);
      expect(shared.parts.single.referenceX, isNull);
      expect(shared.parts.single.referenceY, isNull);
      // The same preset received back still counts as already held.
      expect(preset.holdsSharedContentOf(shared), isTrue);
    });

    test('old saves without reference data still load', () {
      final restored = AutofillPreset.fromJson({
        'id': 'old',
        'name': '旧',
        'parts': [
          {'id': 'p', 'name': '髪', 'color': 0xFF000000},
        ],
      });
      expect(restored.referenceImagePath, isNull);
      expect(restored.parts.single.referenceX, isNull);
    });
  });

  testWidgets('tapped area paints and name sits beside the image', (
    tester,
  ) async {
    // A transparent line drawing: one closed box in the middle.
    final file = File('${Directory.systemTemp.path}/niarim_reference_test.png');
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(25, 25, 50, 50),
        Paint()
          ..color = const Color(0xFF000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      final image = await recorder.endRecording().toImage(100, 100);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await file.writeAsBytes(png!.buffer.asUint8List());
    });

    double? tappedX;
    double? tappedY;
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReferenceImagePanel(
              imagePath: file.path,
              parts: const [
                AutofillPart(
                  id: 'face',
                  name: '顔',
                  color: 0xFFFF0000,
                  referenceX: 0.5,
                  referenceY: 0.5,
                ),
              ],
              partName: (part) => part.name,
              onTapImage: (x, y) {
                tappedX = x;
                tappedY = y;
              },
              onTapPart: (_) {},
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    await tester.pump();
    // Real file/image decoding needs real async time, interleaved
    // with frames so codec callbacks can land.
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }

    // The part name is beside the image, on a leader line from the tap.
    expect(find.text('顔'), findsOneWidget);
    final label = tester.getTopLeft(
      find.byKey(const ValueKey('autofill-reference-label-face')),
    );
    final imageBox = tester.getRect(
      find.byKey(const ValueKey('autofill-reference-image')),
    );
    expect(label.dx, greaterThan(imageBox.center.dx));

    await tester.tapAt(imageBox.center);
    await tester.pump();
    expect(tappedX, closeTo(0.5, 0.05));
    expect(tappedY, closeTo(0.5, 0.05));

    // Tapping a non-transparent line shows the speech bubble instead of
    // placing a part. The box edge is at image x = 0.25.
    tappedX = null;
    final fittedWidth = 284.0;
    final fittedLeft = (imageBox.width - fittedWidth) / 2;
    await tester.tapAt(
      Offset(imageBox.left + fittedLeft + fittedWidth * 0.25, 150),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('autofill-reference-transparent-bubble')),
      findsOneWidget,
    );
    expect(tappedX, isNull);

    // The + button zooms; the centre still maps to the image centre.
    await tester.tap(find.byKey(const ValueKey('autofill-reference-zoom-in')));
    await tester.pump();
    await tester.tapAt(imageBox.center);
    await tester.pump();
    expect(tappedX, closeTo(0.5, 0.05));
    expect(tappedY, closeTo(0.5, 0.05));

    // The hand button toggles move-only mode: taps place nothing, and
    // a drag moves the view without placing either.
    await tester.tap(find.byKey(const ValueKey('autofill-reference-pan')));
    await tester.pump();
    tappedX = null;
    await tester.tapAt(imageBox.center);
    await tester.pump();
    expect(tappedX, isNull);
    await tester.drag(
      find.byKey(const ValueKey('autofill-reference-image')),
      const Offset(60, 30),
    );
    await tester.pump();
    expect(tappedX, isNull);

    // Hand off again and zoom back out with the − button.
    await tester.tap(find.byKey(const ValueKey('autofill-reference-pan')));
    await tester.tap(find.byKey(const ValueKey('autofill-reference-zoom-out')));
    await tester.pump();
    await tester.tapAt(imageBox.center);
    await tester.pump();
    expect(tappedX, isNotNull);
    // Mouse wheel zooms at the cursor, right-drag moves the view, and
    // the keyboard zooms and resets — pen-tablet / monitor operation.
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: imageBox.center,
        scrollDelta: const Offset(0, -120),
      ),
    );
    await tester.pump();
    tappedX = null;
    await tester.tapAt(imageBox.center);
    await tester.pump();
    expect(tappedX, closeTo(0.5, 0.05));

    final rightDrag = await tester.startGesture(
      imageBox.center,
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await rightDrag.moveBy(const Offset(50, 0));
    await rightDrag.up();
    await tester.pump();
    tappedX = null;
    await tester.tapAt(imageBox.center);
    await tester.pump();
    // The view moved right, so the centre now shows a point left of
    // the image centre.
    expect(tappedX, lessThan(0.45));

    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.pump();
    tappedX = null;
    await tester.tapAt(imageBox.center);
    await tester.pump();
    expect(tappedX, closeTo(0.5, 0.05));

    // Let the speech-bubble timer finish.
    await tester.pump(const Duration(seconds: 3));
  });

  group('reference preview decision', () {
    test('tapped parts paint their enclosed areas', () {
      const width = 60;
      const height = 60;
      final boundary = Uint8List(width * height);
      for (var x = 10; x <= 50; x++) {
        boundary[10 * width + x] = 255;
        boundary[30 * width + x] = 255;
        boundary[50 * width + x] = 255;
      }
      for (var y = 10; y <= 50; y++) {
        boundary[y * width + 10] = 255;
        boundary[y * width + 50] = 255;
      }
      final result = AutofillReferenceDecision.decide(
        ReferenceDecisionInput(
          width: width,
          height: height,
          boundary: boundary,
          labelCount: 3,
          seeds: [
            ReferenceDecisionSeed(
              label: 1,
              points: Float32List.fromList([30, 20]),
              radius: 1.5,
            ),
            ReferenceDecisionSeed(
              label: 2,
              points: Float32List.fromList([30, 40]),
              radius: 1.5,
            ),
          ],
        ),
      );
      expect(result.labels[20 * width + 30], 1);
      expect(result.labels[40 * width + 30], 2);
      expect(result.labels[2 * width + 2], 0);
    });
  });
}
