import 'dart:math' as math;
import 'dart:ui';

/// A corner or control point close to a canvas edge is aligned exactly to it.
/// The tolerance is measured in canvas pixels and should be derived from the
/// current view zoom so the magnet feels equally strong at every zoom level.
Offset snapPointToCanvasEdges(
  Offset point, {
  required double canvasWidth,
  required double canvasHeight,
  required double tolerance,
}) {
  return Offset(
    _snapCoordinate(point.dx, canvasWidth, tolerance),
    _snapCoordinate(point.dy, canvasHeight, tolerance),
  );
}

double _snapCoordinate(double value, double extent, double tolerance) {
  final toStart = value.abs();
  final toEnd = (value - extent).abs();
  if (toStart > tolerance && toEnd > tolerance) return value;
  return toStart <= toEnd ? 0 : extent;
}

/// Aligns the outside bounds of a centered, axis-aligned rectangle to the
/// nearest canvas edges. Rotated rectangles are supported only at 90-degree
/// increments, where their sides are still parallel to the canvas edges.
Offset snapCenteredBoundsToCanvasEdges(
  Offset center, {
  required double width,
  required double height,
  required double rotation,
  required double canvasWidth,
  required double canvasHeight,
  required double tolerance,
}) {
  final quarterTurns = axisAlignedRulerQuarterTurns(rotation);
  if (quarterTurns == null) return center;

  final boundsWidth = quarterTurns.isOdd ? height : width;
  final boundsHeight = quarterTurns.isOdd ? width : height;
  final left = center.dx - boundsWidth / 2;
  final right = center.dx + boundsWidth / 2;
  final top = center.dy - boundsHeight / 2;
  final bottom = center.dy + boundsHeight / 2;

  final dx = _nearestEdgeTranslation(
    first: left,
    second: right,
    extent: canvasWidth,
    tolerance: tolerance,
  );
  final dy = _nearestEdgeTranslation(
    first: top,
    second: bottom,
    extent: canvasHeight,
    tolerance: tolerance,
  );
  return center + Offset(dx, dy);
}

double _nearestEdgeTranslation({
  required double first,
  required double second,
  required double extent,
  required double tolerance,
}) {
  final candidates = <double>[
    if (first.abs() <= tolerance) -first,
    if ((second - extent).abs() <= tolerance) extent - second,
  ];
  if (candidates.isEmpty) return 0;
  candidates.sort((a, b) => a.abs().compareTo(b.abs()));
  return candidates.first;
}

/// Snaps one radius when either end of its axis is close to a canvas edge.
double snapRadiusToCanvasAxisEdges(
  double center,
  double radius,
  double extent, {
  required double tolerance,
}) {
  final candidates = <double>[center, extent - center].where(
    (candidate) => candidate > 0 && (candidate - radius).abs() <= tolerance,
  );
  if (candidates.isEmpty) return radius;
  return candidates.reduce(
    (a, b) => (a - radius).abs() <= (b - radius).abs() ? a : b,
  );
}

/// Adjusts a circular ruler's radius when its circumference is close to a
/// canvas edge. It is useful for fitting a fisheye lens to the page boundary.
double snapCircleRadiusToCanvasEdges(
  Offset center,
  double radius, {
  required double canvasWidth,
  required double canvasHeight,
  required double tolerance,
}) {
  final candidates =
      <double>[
        center.dx,
        canvasWidth - center.dx,
        center.dy,
        canvasHeight - center.dy,
      ].where(
        (candidate) => candidate > 0 && (candidate - radius).abs() <= tolerance,
      );
  if (candidates.isEmpty) return radius;
  return candidates.reduce(
    (a, b) => (a - radius).abs() <= (b - radius).abs() ? a : b,
  );
}

/// Returns the nearest quarter turn when the rotation is close enough for
/// opposite ruler edges to be parallel to the canvas. Arbitrary rotations are
/// intentionally not snapped to avoid visibly shearing an angled guide.
int? axisAlignedRulerQuarterTurns(double rotation, {double tolerance = 0.012}) {
  final quarterTurns = (rotation / (math.pi / 2)).round();
  if ((rotation - quarterTurns * math.pi / 2).abs() > tolerance) return null;
  return ((quarterTurns % 4) + 4) % 4;
}
