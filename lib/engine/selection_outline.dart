import 'dart:typed_data';
import 'dart:ui' show Offset, Path;

/// How the selection is shown on the canvas (the owner's instruction,
/// 2026-12-17).
///
/// While the selection layer itself is chosen, the selection stays the
/// see-through blue fill it is drawn with, so the picture under it shows.
/// On any other layer — the selection tools included — there is no fill:
/// only the selection's edge, as the moving black-and-white dashed line
/// ("marching ants") other drawing apps draw, so the picture inside the
/// selection is never covered.
enum SelectionDisplayMode {
  /// No selection: nothing is drawn.
  none,

  /// The selection layer is chosen: the see-through blue fill.
  fill,

  /// Another layer is chosen: the moving dashed edge only.
  marchingAnts,
}

/// The display mode for a selection of [hasSelection] while
/// [editingSelectionLayer] says whether the selection layer is the one
/// chosen. Which tool is in use does not change it: the selection tools on
/// a drawing layer show the dashed edge too.
SelectionDisplayMode selectionDisplayMode({
  required bool hasSelection,
  required bool editingSelectionLayer,
}) {
  if (!hasSelection) return SelectionDisplayMode.none;
  return editingSelectionLayer
      ? SelectionDisplayMode.fill
      : SelectionDisplayMode.marchingAnts;
}

/// The dashed edge's thickness on the screen, in logical pixels. It is
/// fixed on the screen, not in canvas pixels: zooming the canvas in or
/// out (or turning it) does not change it (the owner's instruction,
/// 2026-12-17).
const double kSelectionAntsStrokeScreenPx = 1.5;

/// One black run (and one white run) of the dashed edge along the edge,
/// in screen logical pixels, fixed on the screen at any zoom.
const double kSelectionAntsDashScreenPx = 4.0;

/// How often the dashes step along the edge, and by how much (screen
/// logical pixels along the edge). The step is deliberately not every
/// frame: the whole canvas repaints for it, and a step a few times a
/// second is how the dashed edge of other drawing apps moves anyway.
const Duration kSelectionAntsStepInterval = Duration(milliseconds: 150);
const double kSelectionAntsStepScreenPx = 1.5;

/// The stroke width, in canvas pixels, that is
/// [kSelectionAntsStrokeScreenPx] on the screen when one canvas pixel is
/// [screenPxPerCanvasPx] screen logical pixels (the view zoom times the
/// drawing rect's scale, times any transform the selection itself is
/// being dragged with).
double selectionAntsStrokeCanvasPx(double screenPxPerCanvasPx) =>
    kSelectionAntsStrokeScreenPx / _positiveScale(screenPxPerCanvasPx);

/// One dash run's length in canvas pixels, likewise fixed on the screen.
double selectionAntsDashCanvasPx(double screenPxPerCanvasPx) =>
    kSelectionAntsDashScreenPx / _positiveScale(screenPxPerCanvasPx);

double _positiveScale(double scale) =>
    scale.isFinite && scale > 0 ? scale : 1.0;

/// The selection's edge as closed loops of points in canvas pixels,
/// along the grid lines between selected and unselected pixels (the
/// outside of the canvas counts as unselected, so a selection reaching
/// the edge is outlined there too). Each loop runs clockwise round its
/// shape as seen on the screen — a hole's loop runs the other way — and
/// collinear points are merged, so a rectangular selection is one loop of
/// four points however large it is.
///
/// This is worked out once when the selection changes and cached by the
/// caller; the animation only moves the dash phase along the loops.
List<List<Offset>> selectionContourLoops(
  Uint8List mask,
  int width,
  int height,
) {
  if (width <= 0 || height <= 0 || mask.length < width * height) {
    return const [];
  }
  bool selected(int x, int y) =>
      x >= 0 && x < width && y >= 0 && y < height && mask[y * width + x] != 0;

  // Directed unit edges round the selected pixels, clockwise on screen
  // (the selected side stays on the right of the direction of travel):
  // direction 0 east, 1 south, 2 west, 3 north. Keyed by the grid point
  // the edge starts at, (width + 1) points to a row.
  final stride = width + 1;
  final outgoing = <int, List<int>>{};
  var edgeCount = 0;
  void addEdge(int x, int y, int direction) {
    outgoing.putIfAbsent(y * stride + x, () => []).add(direction);
    edgeCount++;
  }

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (!selected(x, y)) continue;
      if (!selected(x, y - 1)) addEdge(x, y, 0);
      if (!selected(x + 1, y)) addEdge(x + 1, y, 1);
      if (!selected(x, y + 1)) addEdge(x + 1, y + 1, 2);
      if (!selected(x - 1, y)) addEdge(x, y + 1, 3);
    }
  }

  const stepX = [1, 0, -1, 0];
  const stepY = [0, 1, 0, -1];
  final loops = <List<Offset>>[];
  while (outgoing.isNotEmpty) {
    final startPoint = outgoing.keys.first;
    final points = <Offset>[];
    var point = startPoint;
    var direction = -1;
    // Follow the edges back to the start. At a point where two shapes
    // touch only at a corner there are two ways on; turning as right as
    // possible keeps each shape's loop its own (the wall-follower rule).
    for (var steps = 0; steps <= edgeCount; steps++) {
      final x = point % stride;
      final y = point ~/ stride;
      points.add(Offset(x.toDouble(), y.toDouble()));
      final options = outgoing[point];
      if (options == null || options.isEmpty) break;
      var chosen = options.first;
      if (direction >= 0) {
        for (final turn in [1, 0, 3, 2]) {
          final wanted = (direction + turn) % 4;
          if (options.contains(wanted)) {
            chosen = wanted;
            break;
          }
        }
      }
      options.remove(chosen);
      if (options.isEmpty) outgoing.remove(point);
      direction = chosen;
      point = (y + stepY[chosen]) * stride + (x + stepX[chosen]);
      if (point == startPoint) break;
    }
    if (points.length < 4) continue;
    // Merge collinear points: keep only where the loop turns.
    final merged = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final before = points[(i - 1 + points.length) % points.length];
      final here = points[i];
      final after = points[(i + 1) % points.length];
      final straight =
          (here.dx - before.dx) * (after.dy - here.dy) ==
          (here.dy - before.dy) * (after.dx - here.dx);
      if (!straight) merged.add(here);
    }
    if (merged.length >= 4) loops.add(merged);
  }
  return loops;
}

/// [selectionContourLoops] as one closed path in canvas pixels, ready to
/// stroke. Empty when the selection is empty.
Path selectionContourPath(Uint8List mask, int width, int height) {
  final path = Path();
  for (final loop in selectionContourLoops(mask, width, height)) {
    path.moveTo(loop.first.dx, loop.first.dy);
    for (final point in loop.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    path.close();
  }
  return path;
}
