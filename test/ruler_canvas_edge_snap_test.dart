import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/utils/ruler_canvas_edge_snap.dart';

void main() {
  test('control points snap to canvas boundaries only inside tolerance', () {
    expect(
      snapPointToCanvasEdges(
        const Offset(7, 794),
        canvasWidth: 1200,
        canvasHeight: 800,
        tolerance: 8,
      ),
      const Offset(0, 800),
    );
    expect(
      snapPointToCanvasEdges(
        const Offset(9, 790),
        canvasWidth: 1200,
        canvasHeight: 800,
        tolerance: 8,
      ),
      const Offset(9, 790),
    );
  });

  test(
    'ellipse bounds snap on horizontal or vertical page edges at quarter turns',
    () {
      expect(
        snapCenteredBoundsToCanvasEdges(
          const Offset(108, 400),
          width: 200,
          height: 100,
          rotation: 0,
          canvasWidth: 1200,
          canvasHeight: 800,
          tolerance: 10,
        ),
        const Offset(110, 400),
      );
      expect(
        snapCenteredBoundsToCanvasEdges(
          const Offset(55, 105),
          width: 200,
          height: 100,
          rotation: math.pi / 2,
          canvasWidth: 1200,
          canvasHeight: 800,
          tolerance: 10,
        ),
        const Offset(50, 100),
      );
    },
  );

  test('an oblique ellipse does not snap its bounding box to the page', () {
    const center = Offset(55, 55);
    expect(
      snapCenteredBoundsToCanvasEdges(
        center,
        width: 200,
        height: 100,
        rotation: math.pi / 4,
        canvasWidth: 1200,
        canvasHeight: 800,
        tolerance: 10,
      ),
      center,
    );
  });

  test('fisheye circle radius snaps to the nearest canvas edge', () {
    expect(
      snapCircleRadiusToCanvasEdges(
        const Offset(300, 400),
        293,
        canvasWidth: 1200,
        canvasHeight: 800,
        tolerance: 8,
      ),
      300,
    );
    expect(
      snapCircleRadiusToCanvasEdges(
        const Offset(300, 400),
        280,
        canvasWidth: 1200,
        canvasHeight: 800,
        tolerance: 8,
      ),
      280,
    );
  });

  test('ellipse axis radius snaps to its aligned canvas edge', () {
    expect(snapRadiusToCanvasAxisEdges(300, 294, 600, tolerance: 8), 300);
  });
}
