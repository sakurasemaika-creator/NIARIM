import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';

/// How far the shown canvas moves its paper up from the middle of the canvas
/// ([CanvasArea.paperLift]; the phone canvas fills the screen and puts the
/// paper between the top bar and the bars below). Pass it to
/// `canvasDrawingRectFor(size, project, lift: …)` to find the paper.
double canvasPaperLift(WidgetTester tester) {
  final areas = find.byType(CanvasArea);
  if (areas.evaluate().isEmpty) return 0;
  return tester.widget<CanvasArea>(areas.first).paperLift;
}

/// The shown canvas's rect (global) without the room its lifted paper leaves
/// at the bottom: the paper sits in the middle of this rect, fitted by its
/// aspect. For tests that place points on the paper from the middle of a
/// rect.
Rect canvasPaperBox(WidgetTester tester) {
  final finder = find.byType(CanvasArea).first;
  final area = tester.getRect(finder);
  final widget = tester.widget<CanvasArea>(finder);
  final paper = canvasDrawingRectFor(
    area.size,
    widget.project,
    lift: widget.paperLift,
  );
  final raise = area.height / 2 - paper.center.dy;
  return Rect.fromLTRB(
    area.left,
    area.top,
    area.right,
    area.bottom - 2 * raise,
  );
}
