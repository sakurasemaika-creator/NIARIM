// 選択範囲の見せ方（所有者の指定、2026-12-17）：
//
// - 選択レイヤーを選んでいる間は、ストローク中も離した後も薄い青の
//   半透明の塗りのまま（下の絵が見える）。赤白に変えない。
// - 選択レイヤー以外のレイヤーを選んでいるときは塗りつぶさず、選択範囲を
//   縁取る動く点線（マーチングアンツ）だけ。選択ツールを選択レイヤー以外
//   で使うときも同じで、選択レイヤー以外では薄い青の塗りはしない。
// - 点線の太さ・間隔は画面のpxで固定し、キャンバスの拡大縮小・回転で
//   変わらない（輪郭の位置だけがキャンバスに追随する）。
import 'dart:typed_data';
import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/selection_outline.dart';

void main() {
  group('selectionDisplayMode', () {
    test('no selection shows nothing, on any layer', () {
      expect(
        selectionDisplayMode(hasSelection: false, editingSelectionLayer: true),
        SelectionDisplayMode.none,
      );
      expect(
        selectionDisplayMode(hasSelection: false, editingSelectionLayer: false),
        SelectionDisplayMode.none,
      );
    });

    test('the selection layer keeps the see-through blue fill', () {
      expect(
        selectionDisplayMode(hasSelection: true, editingSelectionLayer: true),
        SelectionDisplayMode.fill,
      );
    });

    test('any other layer shows only the moving dashed edge', () {
      // Which tool is in use is not an input: the selection tools on a
      // drawing layer get the dashed edge too, never the blue fill.
      expect(
        selectionDisplayMode(hasSelection: true, editingSelectionLayer: false),
        SelectionDisplayMode.marchingAnts,
      );
    });
  });

  group('selectionContourLoops', () {
    Uint8List mask(int width, int height, List<(int, int)> selected) {
      final out = Uint8List(width * height);
      for (final (x, y) in selected) {
        out[y * width + x] = 255;
      }
      return out;
    }

    test('an empty selection has no edge', () {
      expect(selectionContourLoops(Uint8List(6 * 4), 6, 4), isEmpty);
      expect(
        selectionContourPath(Uint8List(6 * 4), 6, 4).getBounds().isEmpty,
        isTrue,
      );
    });

    test('a selection covering the whole canvas is outlined at its edge', () {
      final m = Uint8List(4 * 3)..fillRange(0, 12, 1);
      expect(selectionContourLoops(m, 4, 3), [
        [
          const Offset(0, 0),
          const Offset(4, 0),
          const Offset(4, 3),
          const Offset(0, 3),
        ],
      ]);
    });

    test('one pixel is outlined on its four sides, clockwise', () {
      expect(selectionContourLoops(mask(5, 5, [(2, 3)]), 5, 5), [
        [
          const Offset(2, 3),
          const Offset(3, 3),
          const Offset(3, 4),
          const Offset(2, 4),
        ],
      ]);
    });

    test(
      'collinear points merge: a rectangle is four points however large',
      () {
        final m = Uint8List(100 * 80);
        for (var y = 10; y < 70; y++) {
          for (var x = 20; x < 90; x++) {
            m[y * 100 + x] = 255;
          }
        }
        final loops = selectionContourLoops(m, 100, 80);
        expect(loops, hasLength(1));
        expect(loops.single, hasLength(4));
        expect(
          selectionContourPath(m, 100, 80).getBounds(),
          const Offset(20, 10) & const Size(70, 60),
        );
      },
    );

    test('a hole gets its own loop, running the other way', () {
      // A 5x5 block with the middle pixel left out.
      final selected = <(int, int)>[
        for (var y = 1; y <= 5; y++)
          for (var x = 1; x <= 5; x++)
            if (x != 3 || y != 3) (x, y),
      ];
      final loops = selectionContourLoops(mask(7, 7, selected), 7, 7);
      expect(loops, hasLength(2));
      final hole = loops.firstWhere(
        (loop) => loop.contains(const Offset(3, 3)),
      );
      // Round the hole the other way: along its top from right to left.
      expect(hole, [
        const Offset(4, 3),
        const Offset(3, 3),
        const Offset(3, 4),
        const Offset(4, 4),
      ]);
    });

    test('an L shape follows its notch', () {
      final m = mask(3, 3, [(0, 0), (0, 1), (0, 2), (1, 2), (2, 2)]);
      expect(selectionContourLoops(m, 3, 3), [
        [
          const Offset(0, 0),
          const Offset(1, 0),
          const Offset(1, 2),
          const Offset(3, 2),
          const Offset(3, 3),
          const Offset(0, 3),
        ],
      ]);
    });

    test('pixels touching only at a corner keep separate loops', () {
      final loops = selectionContourLoops(mask(2, 2, [(0, 0), (1, 1)]), 2, 2);
      expect(loops, hasLength(2));
      for (final loop in loops) {
        expect(loop, hasLength(4));
        expect(loop, contains(const Offset(1, 1)));
      }
    });

    test('separate shapes get separate loops', () {
      final loops = selectionContourLoops(
        mask(6, 3, [(0, 0), (1, 0), (4, 2), (5, 2)]),
        6,
        3,
      );
      expect(loops, hasLength(2));
    });

    test('any non-zero byte is selected, as the mask is written', () {
      final m = Uint8List.fromList([0, 1, 0, 0, 255, 0, 0, 128, 0]);
      // A vertical bar of three.
      expect(selectionContourLoops(m, 3, 3), [
        [
          const Offset(1, 0),
          const Offset(2, 0),
          const Offset(2, 3),
          const Offset(1, 3),
        ],
      ]);
    });

    test('a mask shorter than the canvas has no edge', () {
      expect(selectionContourLoops(Uint8List(3), 4, 4), isEmpty);
      expect(selectionContourLoops(Uint8List(16), 0, 4), isEmpty);
    });
  });

  group('the dashed edge is fixed on the screen', () {
    test('thickness and dash length do not follow the canvas zoom', () {
      // Screen logical pixels per canvas pixel, from far out to far in:
      // whatever it is, the line comes out the same size on the screen.
      for (final scale in [0.02, 0.1, 0.5, 1.0, 2.5, 10.0, 40.0]) {
        expect(
          selectionAntsStrokeCanvasPx(scale) * scale,
          closeTo(kSelectionAntsStrokeScreenPx, 1e-9),
          reason: 'thickness at scale $scale',
        );
        expect(
          selectionAntsDashCanvasPx(scale) * scale,
          closeTo(kSelectionAntsDashScreenPx, 1e-9),
          reason: 'dash length at scale $scale',
        );
      }
      expect(kSelectionAntsStrokeScreenPx, 1.5);
      expect(kSelectionAntsDashScreenPx, 4.0);
    });

    test('a broken scale falls back instead of vanishing', () {
      for (final scale in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          selectionAntsStrokeCanvasPx(scale),
          kSelectionAntsStrokeScreenPx,
        );
        expect(selectionAntsDashCanvasPx(scale), kSelectionAntsDashScreenPx);
      }
    });

    test('the dashes step along the edge, not every frame', () {
      expect(kSelectionAntsStepInterval, const Duration(milliseconds: 150));
      expect(kSelectionAntsStepScreenPx, 1.5);
      // A whole black-and-white period is stepped through in well under
      // a second, so the movement reads as marching.
      final stepsPerPeriod =
          kSelectionAntsDashScreenPx * 2 / kSelectionAntsStepScreenPx;
      expect(
        kSelectionAntsStepInterval * stepsPerPeriod,
        lessThan(const Duration(seconds: 1)),
      );
    });
  });
}
