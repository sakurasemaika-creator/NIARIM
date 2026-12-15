import 'package:flutter/material.dart';

import '../models/brush_pressure_curve.dart';

/// A compact five-point response graph. The two endpoints stay anchored; the
/// three inner points can be dragged vertically to shape the brush response.
class BrushPressureCurveEditor extends StatefulWidget {
  final BrushPressureCurve curve;
  final ValueChanged<BrushPressureCurve> onChanged;
  const BrushPressureCurveEditor({
    super.key,
    required this.curve,
    required this.onChanged,
  });

  @override
  State<BrushPressureCurveEditor> createState() =>
      _BrushPressureCurveEditorState();
}

class _BrushPressureCurveEditorState extends State<BrushPressureCurveEditor> {
  int? _activePoint;

  Rect _plotRect(Size size) => Rect.fromLTRB(
    18,
    10,
    size.width - 18,
    size.height - 10,
  );

  int _nearestEditablePoint(double x, Rect plot) {
    final position = ((x - plot.left) / plot.width * 4).round();
    return position.clamp(1, 3).toInt();
  }

  void _movePoint(Offset localPosition, Size size) {
    final plot = _plotRect(size);
    final index = _activePoint;
    if (index == null || plot.width <= 0 || plot.height <= 0) return;
    final next = (1 - (localPosition.dy - plot.top) / plot.height)
        .clamp(0.0, 1.0)
        .toDouble();
    final values = widget.curve.values.toList();
    values[index] = next;
    widget.onChanged(widget.curve.copyWith(values: values));
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 320,
          124,
        );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (details) {
            final plot = _plotRect(size);
            setState(() {
              _activePoint = _nearestEditablePoint(
                details.localPosition.dx,
                plot,
              );
            });
            _movePoint(details.localPosition, size);
          },
          onPanUpdate: (details) => _movePoint(details.localPosition, size),
          onPanEnd: (_) => setState(() => _activePoint = null),
          onPanCancel: () => setState(() => _activePoint = null),
          child: SizedBox(
            height: size.height,
            width: double.infinity,
            child: CustomPaint(
              painter: _BrushPressureCurvePainter(
                values: widget.curve.values,
                lineColor: color.primary,
                gridColor: color.outlineVariant,
                pointColor: color.surface,
                activePointColor: color.primary,
                activePoint: _activePoint,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BrushPressureCurvePainter extends CustomPainter {
  final List<double> values;
  final Color lineColor;
  final Color gridColor;
  final Color pointColor;
  final Color activePointColor;
  final int? activePoint;

  const _BrushPressureCurvePainter({
    required this.values,
    required this.lineColor,
    required this.gridColor,
    required this.pointColor,
    required this.activePointColor,
    required this.activePoint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length != 5) return;
    final plot = Rect.fromLTRB(18, 10, size.width - 18, size.height - 10);
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawRect(plot, grid..style = PaintingStyle.stroke);
    grid.style = PaintingStyle.stroke;
    for (var i = 1; i < 4; i++) {
      final x = plot.left + plot.width * i / 4;
      final y = plot.top + plot.height * i / 4;
      canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), grid);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
    }

    Offset pointAt(int index) => Offset(
      plot.left + plot.width * index / 4,
      plot.bottom -
          plot.height * values[index].clamp(0.0, 1.0).toDouble(),
    );
    final curve = Path()..moveTo(pointAt(0).dx, pointAt(0).dy);
    for (var i = 1; i < 5; i++) {
      curve.lineTo(pointAt(i).dx, pointAt(i).dy);
    }
    canvas.drawPath(
      curve,
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    for (var i = 0; i < 5; i++) {
      final active = activePoint == i;
      canvas.drawCircle(
        pointAt(i),
        active ? 6 : 4.5,
        Paint()..color = active ? activePointColor : pointColor,
      );
      canvas.drawCircle(
        pointAt(i),
        active ? 6 : 4.5,
        Paint()
          ..color = lineColor
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_BrushPressureCurvePainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.pointColor != pointColor ||
      oldDelegate.activePointColor != activePointColor ||
      oldDelegate.activePoint != activePoint;
}
