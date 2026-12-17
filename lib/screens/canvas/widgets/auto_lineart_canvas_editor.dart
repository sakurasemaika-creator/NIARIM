import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../engine/auto_lineart_engine.dart';

/// What a touch on auto line art's control points does.
enum AutoLineartControlMode { move, add, delete }

/// Auto line art's control points, edited on the canvas itself (over the
/// filter's preview, which the canvas already shows in the layer's place)
/// rather than in a small preview inside the filter panel.
///
/// The filter panel owns the graph and publishes one of these while auto
/// line art is being adjusted; the canvas draws the points over its
/// preview — following zoom, pan, rotation and the display flip, because
/// they are painted inside the same view transform as the picture — and
/// reports edits back through the callbacks, which are the panel's
/// existing paths (the moved graph is what Apply draws, and one touch is
/// one step of the filter's Undo).
class AutoLineartCanvasEditor {
  const AutoLineartCanvasEditor({
    required this.graph,
    required this.mode,
    required this.onPointMoved,
    required this.onGraphChanged,
    required this.onEditStart,
    required this.onEditEnd,
  });

  /// The control points, in canvas pixels.
  final AutoLineartGraph graph;
  final AutoLineartControlMode mode;

  /// A point dragged to a new place (canvas pixels).
  final void Function(int pathIndex, int pointIndex, AutoLineartPoint point)
  onPointMoved;

  /// The whole graph after a point was added or deleted.
  final ValueChanged<AutoLineartGraph> onGraphChanged;

  /// A touch that edits the points began / ended (its pointer id), so the
  /// panel can group it into one Undo step, as it does for its own
  /// controls.
  final ValueChanged<int> onEditStart;
  final ValueChanged<int> onEditEnd;
}

/// How near (in screen pixels, whatever the zoom) a touch must land to a
/// control point to grab it, and to a line to add a point on it. The
/// canvas converts these to canvas pixels through the current view, so
/// the targets stay finger-sized while zooming.
const double kAutoLineartPointHitScreenRadius = 24;
const double kAutoLineartSegmentHitScreenRadius = 16;

/// How far a finger may move (screen pixels) and still be tapping: a tap
/// on a point asks to delete it, a drag moves it.
const double kAutoLineartTapSlop = 4;

/// The control point nearest [canvasPos] (canvas pixels) within
/// [tolerance] canvas pixels, as (path, point), or null.
(int, int)? autoLineartHitPoint(
  AutoLineartGraph graph,
  Offset canvasPos,
  double tolerance,
) {
  var best = tolerance * tolerance;
  (int, int)? result;
  for (var p = 0; p < graph.paths.length; p++) {
    final points = graph.paths[p].points;
    for (var i = 0; i < points.length; i++) {
      final dx = points[i].x - canvasPos.dx;
      final dy = points[i].y - canvasPos.dy;
      final d = dx * dx + dy * dy;
      if (d <= best) {
        best = d;
        result = (p, i);
      }
    }
  }
  return result;
}

/// The line segment nearest [canvasPos] (canvas pixels) within
/// [tolerance] canvas pixels, as (path, index the new point takes), or
/// null.
(int, int)? autoLineartHitSegment(
  AutoLineartGraph graph,
  Offset canvasPos,
  double tolerance,
) {
  var best = tolerance * tolerance;
  (int, int)? result;
  for (var p = 0; p < graph.paths.length; p++) {
    final points = graph.paths[p].points;
    for (var i = 0; i < points.length - 1; i++) {
      final a = Offset(points[i].x, points[i].y);
      final b = Offset(points[i + 1].x, points[i + 1].y);
      final ab = b - a;
      final length2 = ab.dx * ab.dx + ab.dy * ab.dy;
      if (length2 <= 0) continue;
      final ap = canvasPos - a;
      final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / length2).clamp(0.0, 1.0);
      final d = (a + ab * t - canvasPos).distanceSquared;
      if (d <= best) {
        best = d;
        result = (p, i + 1);
      }
    }
  }
  return result;
}

/// [point] kept inside the graph's canvas.
AutoLineartPoint autoLineartClampPoint(AutoLineartGraph graph, Offset point) =>
    AutoLineartPoint(
      point.dx.clamp(0.0, math.max(0, graph.width - 1).toDouble()),
      point.dy.clamp(0.0, math.max(0, graph.height - 1).toDouble()),
    );

/// [graph] with [point] inserted at ([pathIndex], [pointIndex]).
AutoLineartGraph autoLineartGraphWithPointInserted(
  AutoLineartGraph graph,
  int pathIndex,
  int pointIndex,
  AutoLineartPoint point,
) {
  final paths = List<AutoLineartPath>.from(graph.paths);
  final old = paths[pathIndex];
  final points = List<AutoLineartPoint>.from(old.points)
    ..insert(pointIndex, point);
  paths[pathIndex] = AutoLineartPath(
    points: points,
    startIsJunction: old.startIsJunction,
    endIsJunction: old.endIsJunction,
    persistence: old.persistence,
    dotRadius: old.dotRadius,
    corners: [for (final c in old.corners) c < pointIndex ? c : c + 1],
  );
  return AutoLineartGraph(
    width: graph.width,
    height: graph.height,
    paths: paths,
    analysisWidth: graph.analysisWidth,
    analysisHeight: graph.analysisHeight,
  );
}

/// [graph] without the point at ([pathIndex], [pointIndex]); a line left
/// with fewer than two points goes away with it.
AutoLineartGraph autoLineartGraphWithPointDeleted(
  AutoLineartGraph graph,
  int pathIndex,
  int pointIndex,
) {
  final paths = List<AutoLineartPath>.from(graph.paths);
  final old = paths[pathIndex];
  final points = List<AutoLineartPoint>.from(old.points)..removeAt(pointIndex);
  if (points.length < 2) {
    paths.removeAt(pathIndex);
  } else {
    paths[pathIndex] = AutoLineartPath(
      points: points,
      startIsJunction: pointIndex == 0 ? false : old.startIsJunction,
      endIsJunction: pointIndex == old.points.length - 1
          ? false
          : old.endIsJunction,
      persistence: old.persistence,
      dotRadius: old.dotRadius,
      corners: [
        for (final c in old.corners)
          if (c != pointIndex &&
              (c < pointIndex ? c : c - 1) > 0 &&
              (c < pointIndex ? c : c - 1) < points.length - 1)
            c < pointIndex ? c : c - 1,
      ],
    );
  }
  return AutoLineartGraph(
    width: graph.width,
    height: graph.height,
    paths: paths,
    analysisWidth: graph.analysisWidth,
    analysisHeight: graph.analysisHeight,
  );
}

/// Paints auto line art's control points and the lines between them over
/// the canvas preview. [drawingRect] is where the canvas picture sits in
/// the painter's coordinates (before the view transform the canvas
/// applies around it), and [viewTransform] is that transform: line widths
/// and point sizes are divided by its scale so they look the same size
/// on screen at any zoom, and only what is on screen is drawn.
class AutoLineartControlPainter extends CustomPainter {
  const AutoLineartControlPainter({
    required this.graph,
    required this.drawingRect,
    required this.viewTransform,
    required this.color,
    required this.outlineColor,
    this.activePoint,
  });

  final AutoLineartGraph graph;
  final Rect drawingRect;
  final Matrix4 viewTransform;
  final Color color;
  final Color outlineColor;

  /// The point being dragged, drawn larger, as (path, point).
  final (int, int)? activePoint;

  Offset _screen(AutoLineartPoint point) => Offset(
    drawingRect.left + point.x / math.max(1, graph.width) * drawingRect.width,
    drawingRect.top + point.y / math.max(1, graph.height) * drawingRect.height,
  );

  @override
  void paint(Canvas canvas, Size size) {
    if (graph.paths.isEmpty) return;
    final zoom = _viewScale(viewTransform);
    // Painter units per screen pixel: sizes below are screen pixels.
    final px = 1 / zoom;
    // What is on screen, in painter coordinates (the inverse view of the
    // widget), with a margin for the points' own size. Zoomed far in,
    // most of a dense graph is off screen and is not drawn.
    final visible = _visibleRect(size, viewTransform).inflate(16 * px);

    final linePaint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * px
      ..strokeJoin = StrokeJoin.round;
    final pointPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final ringPaint = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * px;

    for (var p = 0; p < graph.paths.length; p++) {
      final points = graph.paths[p].points;
      if (points.length < 2) continue;
      final screen = [for (final point in points) _screen(point)];
      final line = Path();
      var penDown = false;
      for (var i = 0; i < screen.length - 1; i++) {
        final a = screen[i];
        final b = screen[i + 1];
        if (!visible.contains(a) && !visible.contains(b)) {
          penDown = false;
          continue;
        }
        if (!penDown) {
          line.moveTo(a.dx, a.dy);
          penDown = true;
        }
        line.lineTo(b.dx, b.dy);
      }
      canvas.drawPath(line, linePaint);
      for (var i = 0; i < screen.length; i++) {
        final at = screen[i];
        if (!visible.contains(at)) continue;
        final active = activePoint == (p, i);
        final radius = (active ? 8.0 : 5.0) * px;
        canvas.drawCircle(at, radius, pointPaint);
        canvas.drawCircle(at, radius, ringPaint);
      }
    }
  }

  static double _viewScale(Matrix4 view) {
    final x = view.entry(0, 0);
    final y = view.entry(1, 0);
    final scale = math.sqrt(x * x + y * y);
    return scale.isFinite && scale > 0 ? scale : 1;
  }

  static Rect _visibleRect(Size size, Matrix4 view) {
    final inverted = Matrix4.copy(view);
    if (inverted.invert() == 0) return Offset.zero & size;
    final corners = [
      MatrixUtils.transformPoint(inverted, Offset.zero),
      MatrixUtils.transformPoint(inverted, Offset(size.width, 0)),
      MatrixUtils.transformPoint(inverted, Offset(0, size.height)),
      MatrixUtils.transformPoint(inverted, Offset(size.width, size.height)),
    ];
    var rect = Rect.fromPoints(corners[0], corners[0]);
    for (final corner in corners.skip(1)) {
      rect = rect.expandToInclude(Rect.fromPoints(corner, corner));
    }
    return rect;
  }

  @override
  bool shouldRepaint(covariant AutoLineartControlPainter oldDelegate) =>
      !identical(oldDelegate.graph, graph) ||
      oldDelegate.drawingRect != drawingRect ||
      oldDelegate.viewTransform != viewTransform ||
      oldDelegate.color != color ||
      oldDelegate.outlineColor != outlineColor ||
      oldDelegate.activePoint != activePoint;
}
