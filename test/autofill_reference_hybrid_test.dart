import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/smart_autofill_engine.dart';
import 'package:niarim/engine/smart_autofill_runner.dart';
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
            referenceAreaRatio: 0.42,
          ),
        ],
      );
      final restored = AutofillPreset.fromJson(preset.toJson());
      expect(restored.referenceImagePath, '/device/reference.png');
      expect(restored.parts.single.referenceX, 0.5);
      expect(restored.parts.single.referenceY, 0.3);
      expect(restored.parts.single.referenceAreaRatio, 0.42);

      final shared = AutofillPreset.fromJson(preset.toSharedJson());
      expect(shared.referenceImagePath, isNull);
      expect(shared.parts.single.referenceX, isNull);
      expect(shared.parts.single.referenceY, isNull);
      expect(shared.parts.single.referenceAreaRatio, isNull);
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

  group('position first, size ratio never overrides', () {
    // Face on top, neck shadow directly below it, clothes below that.
    // The shadow band's height varies (small / medium / large scene);
    // adjacency to the face and being below it must keep it face-side
    // however large it grows.
    for (final shadowBottom in [62, 78, 98]) {
      test('neck shadow to y=$shadowBottom stays face-side', () {
        const width = 120;
        const height = 140;
        final boundary = Uint8List(width * height);
        void hline(int y) {
          for (var x = 30; x <= 90; x++) {
            boundary[y * width + x] = 255;
          }
        }

        void vline(int x, int y1, int y2) {
          for (var y = y1; y <= y2; y++) {
            boundary[y * width + x] = 255;
          }
        }

        hline(20); // top of face
        hline(50); // jaw / top of neck shadow
        hline(shadowBottom); // bottom of shadow / top of clothes
        hline(125); // bottom of clothes
        vline(30, 20, 125);
        vline(90, 20, 125);

        SmartAutofillSeed seed(int label, double y, {int cost = 0}) =>
            SmartAutofillSeed(
              label: label,
              points: Float32List.fromList([60, y]),
              radius: 1.5,
              initialCost: cost,
            );
        final result = SmartAutofillEngine.decide(
          SmartAutofillInput(
            width: width,
            height: height,
            boundary: boundary,
            labelCount: 4,
            seeds: [
              seed(1, 35), // face
              // Shadow: only its reference position (below the face) is
              // known, priced as the weak prior the runner gives it.
              seed(2, 56, cost: 96),
              seed(3, 112), // clothes
            ],
          ),
        );
        int at(int x, int y) => result.labels[y * width + x];
        expect(at(60, 35), 1, reason: 'face');
        expect(
          at(60, (50 + shadowBottom) ~/ 2),
          2,
          reason: 'shadow below the face, whatever its size',
        );
        expect(at(60, 112), 3, reason: 'clothes');
      });
    }

    test('reference seeds are weak and skip hand-seeded parts', () {
      const parts = [
        AutofillPart(
          id: 'face',
          name: '顔',
          color: 0xFFFFD5B0,
          referenceX: 0.5,
          referenceY: 0.3,
        ),
        AutofillPart(id: 'hair', name: '髪', color: 0xFF000000),
      ];
      final seeds = smartAutofillReferenceSeeds(parts, 100, 100);
      expect(seeds, hasLength(1));
      expect(seeds.single.label, 1);
      expect(seeds.single.initialCost, greaterThan(40));
      expect(
        smartAutofillReferenceSeeds(parts, 100, 100, seededLabels: {1}),
        isEmpty,
      );
    });
  });

  group('size ratio only tips nearly-even position', () {
    // Three boxes in a row: A | M | B. M is unseeded; its positional
    // evidence is the geodesic share from the A and B seeds.
    SmartAutofillResult run({
      required double seedAx,
      required double seedBx,
      Float32List? ratios,
    }) {
      const width = 160;
      const height = 100;
      final boundary = Uint8List(width * height);
      void hline(int y) {
        for (var x = 10; x <= 130; x++) {
          boundary[y * width + x] = 255;
        }
      }

      void vline(int x) {
        for (var y = 20; y <= 80; y++) {
          boundary[y * width + x] = 255;
        }
      }

      hline(20);
      hline(80);
      for (final x in [10, 50, 90, 130]) {
        vline(x);
      }
      return SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: width,
          height: height,
          boundary: boundary,
          labelCount: 3,
          expectedAreaRatios: ratios,
          seeds: [
            SmartAutofillSeed(
              label: 1,
              points: Float32List.fromList([seedAx, 50]),
              radius: 1.5,
            ),
            SmartAutofillSeed(
              label: 2,
              points: Float32List.fromList([seedBx, 50]),
              radius: 1.5,
            ),
          ],
        ),
      );
    }

    int middle(SmartAutofillResult r) => r.labels[50 * 160 + 70];

    test('even position: the ratio tips the middle box to B', () {
      // Seeds equidistant from the middle box; B is expected to be most
      // of the object and A only a sliver, so the capped bonus decides.
      final result = run(
        seedAx: 20,
        seedBx: 120,
        ratios: Float32List.fromList([0, 0.05, 0.66]),
      );
      expect(middle(result), 2);
    });

    test('clear adjacency is never overridden by the ratio', () {
      // The A seed sits right beside the middle box, B far away: even a
      // ratio strongly favouring B must not move it across.
      final result = run(
        seedAx: 45,
        seedBx: 125,
        ratios: Float32List.fromList([0, 0.05, 0.66]),
      );
      expect(middle(result), 1);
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
}
