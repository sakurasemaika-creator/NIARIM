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
            referenceParentId: 'hair',
          ),
        ],
      );
      final restored = AutofillPreset.fromJson(preset.toJson());
      expect(restored.referenceImagePath, '/device/reference.png');
      expect(restored.parts.single.referenceX, 0.5);
      expect(restored.parts.single.referenceY, 0.3);
      expect(restored.parts.single.referenceAreaRatio, 0.42);
      expect(restored.parts.single.referenceParentId, 'hair');

      final shared = AutofillPreset.fromJson(preset.toSharedJson());
      expect(shared.referenceImagePath, isNull);
      expect(shared.parts.single.referenceX, isNull);
      expect(shared.parts.single.referenceY, isNull);
      expect(shared.parts.single.referenceAreaRatio, isNull);
      expect(shared.parts.single.referenceParentId, isNull);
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

  group('part order and nesting', () {
    test('relations map tap order and enclosing part by label', () {
      const parts = [
        AutofillPart(
          id: 'face',
          name: '顔',
          color: 0xFFFFD5B0,
          referenceX: 0.5,
          referenceY: 0.4,
        ),
        AutofillPart(
          id: 'eye',
          name: '目',
          color: 0xFF000000,
          referenceX: 0.5,
          referenceY: 0.32,
          referenceParentId: 'face',
        ),
      ];
      final relations = smartAutofillReferenceRelations(parts);
      expect(relations.centers[2], 0.5); // face x
      expect(relations.centers[5], closeTo(0.32, 0.001)); // eye y
      expect(relations.parents[2], 1); // eye inside face
      expect(relations.parents[1], -1);
    });

    test('measureParents finds the eye inside the face only', () {
      const width = 100;
      const height = 100;
      final labels = Uint8List(width * height);
      void rect(int label, int x1, int y1, int x2, int y2) {
        for (var y = y1; y <= y2; y++) {
          for (var x = x1; x <= x2; x++) {
            labels[y * width + x] = label;
          }
        }
      }

      rect(1, 20, 10, 80, 35); // hair above
      rect(2, 20, 36, 80, 75); // face
      rect(3, 40, 45, 60, 55); // eye inside the face
      rect(4, 20, 76, 80, 95); // clothes below
      final parents = SmartAutofillEngine.measureParents(
        labels,
        width,
        height,
        5,
      );
      expect(parents[3], 2, reason: 'eye nested in face');
      expect(parents[1], -1, reason: 'hair is beside, not nested');
      expect(parents[2], -1);
      expect(parents[4], -1, reason: 'clothes below, not nested');
    });

    // Face box with an unseeded inner box, clothes below. With the
    // nesting clue the inner box is the eye; without it, more face.
    SmartAutofillResult nested({required bool withParents}) {
      const width = 120;
      const height = 140;
      final boundary = Uint8List(width * height);
      void rect(int x1, int y1, int x2, int y2) {
        for (var x = x1; x <= x2; x++) {
          boundary[y1 * width + x] = 255;
          boundary[y2 * width + x] = 255;
        }
        for (var y = y1; y <= y2; y++) {
          boundary[y * width + x1] = 255;
          boundary[y * width + x2] = 255;
        }
      }

      rect(20, 15, 100, 90); // face
      rect(45, 35, 75, 55); // eye inside the face
      rect(20, 90, 100, 130); // clothes
      SmartAutofillSeed seed(int label, double x, double y) =>
          SmartAutofillSeed(
            label: label,
            points: Float32List.fromList([x, y]),
            radius: 1.5,
          );
      return SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: width,
          height: height,
          boundary: boundary,
          labelCount: 4,
          seeds: [seed(1, 30, 25), seed(3, 60, 112)],
          referenceCenters: Float32List.fromList([
            -1, -1, // background
            0.5, 0.38, // face
            0.5, 0.32, // eye above the face centre
            0.5, 0.8, // clothes
          ]),
          expectedParents: withParents
              ? Int32List.fromList([-1, -1, 1, -1])
              : null,
        ),
      );
    }

    test('an unseeded area enclosed by the face is the eye', () {
      final result = nested(withParents: true);
      expect(result.labels[45 * 120 + 60], 2, reason: 'eye');
      expect(result.labels[25 * 120 + 60], 1, reason: 'face');
      expect(result.labels[112 * 120 + 60], 3, reason: 'clothes');
    });

    test('without the nesting clue the inner area stays face', () {
      final result = nested(withParents: false);
      expect(result.labels[45 * 120 + 60], 1);
    });

    // A | M | B in a row with C above M. The reference order puts B
    // above C and A below C, and M sits below C, so M belongs with A
    // even though the size ratio favours B. Position (order) first,
    // ratio only as the capped bonus.
    SmartAutofillResult ordered({
      required double seedAx,
      required double seedBx,
      required bool withCenters,
    }) {
      const width = 160;
      const height = 140;
      final boundary = Uint8List(width * height);
      void hline(int y, int x1, int x2) {
        for (var x = x1; x <= x2; x++) {
          boundary[y * width + x] = 255;
        }
      }

      void vline(int x, int y1, int y2) {
        for (var y = y1; y <= y2; y++) {
          boundary[y * width + x] = 255;
        }
      }

      hline(60, 10, 130);
      hline(110, 10, 130);
      for (final x in [10, 50, 90, 130]) {
        vline(x, 60, 110);
      }
      hline(20, 60, 80); // C above M, narrow so it does not claim M
      vline(60, 20, 60);
      vline(80, 20, 60);
      SmartAutofillSeed seed(int label, double x, double y) =>
          SmartAutofillSeed(
            label: label,
            points: Float32List.fromList([x, y]),
            radius: 1.5,
          );
      return SmartAutofillEngine.decide(
        SmartAutofillInput(
          width: width,
          height: height,
          boundary: boundary,
          labelCount: 4,
          expectedAreaRatios: Float32List.fromList([0, 0.05, 0.66, 0]),
          referenceCenters: withCenters
              ? Float32List.fromList([
                  -1, -1,
                  0.19, 0.75, // A below C
                  0.69, 0.2, // B above C
                  0.44, 0.29, // C
                ])
              : null,
          seeds: [seed(1, seedAx, 85), seed(2, seedBx, 85), seed(3, 70, 40)],
        ),
      );
    }

    int middle(SmartAutofillResult r) => r.labels[85 * 160 + 70];

    test('order decides where adjacency is even and ratio disagrees', () {
      expect(
        middle(ordered(seedAx: 30, seedBx: 110, withCenters: false)),
        2,
        reason: 'ratio alone tips the even middle box to B',
      );
      expect(
        middle(ordered(seedAx: 30, seedBx: 110, withCenters: true)),
        1,
        reason: 'M below C follows the order to A',
      );
    });

    test('order never overrides clear adjacency', () {
      // B seeded right beside M, A far away: M stays B however the
      // order reads.
      expect(middle(ordered(seedAx: 15, seedBx: 95, withCenters: true)), 2);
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
