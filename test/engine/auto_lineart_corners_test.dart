import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/engine/auto_lineart_engine.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/models/filter_def.dart';

/// 自動線画の角と曲線（所有者の指摘、2026-12-04「ブラシが太いと角がある
/// ストロークでも丸みを帯びたカーブになっている」）。太いペンで描いた角は
/// 線画でも角のまま（描いた角の点を1px以内で通り、角のそばで描いた線から
/// 外へふくらまず、1本の線のまま両方の腕へ続く）、円・弧・S字・大きく丸めて
/// 曲げた線は角を作らず、描いた線の近くを通る。見た目は
/// build/auto-lineart-corners/ に撮る。
void main() {
  test("a thick pen's corner stays a corner in the lineart", () async {
    const widths = [6.0, 10.0, 14.0, 20.0, 24.0];
    const turns = [30.0, 45.0, 60.0, 75.0, 90.0, 120.0, 150.0];
    final problems = <String>[];
    for (final wobble in [0.0, 1.0]) {
      // The rough width set to the pen's own, and to 12 px with a pen as
      // thick or thicker.
      for (final roughMode in ['pen', '12']) {
        const cell = 96, zoom = 3;
        final sheet = img.Image(
          width: cell * zoom * widths.length,
          height: cell * zoom * turns.length,
        );
        img.fill(sheet, color: img.ColorRgb8(255, 255, 255));
        for (final (row, turn) in turns.indexed) {
          for (final (col, pen) in widths.indexed) {
            if (roughMode == '12' && pen < 10) continue;
            final shape = cornerShape(turn, 85);
            final drawn = wobble == 0
                ? densePolyline(shape.line)
                : wobbled(densePolyline(shape.line), wobble, 3);
            final vertex = nearestOf(drawn, shape.vertex);
            final rough = await penStrokes([drawn], pen);
            final roughWidth = roughMode == 'pen' ? pen : 12.0;
            final lines = renderedLines(
              AutoLineartEngine.prepareEditableGraph(
                AutoLineartEngine.analyze(
                  rough,
                  canvasSize,
                  canvasSize,
                  roughWidthPx: roughWidth,
                ),
                smoothingLevel: 5,
              ),
            );
            final m = measureCorner(lines, drawn, shape, vertex, pen);
            final name =
                'turn ${turn.round()} pen ${pen.round()} rough $roughMode '
                'wobble $wobble';
            if (m.gap > 1.0) {
              problems.add('$name: misses the corner by ${m.gap}');
            }
            if (m.bulge > 2.5) {
              problems.add('$name: bulges ${m.bulge} off the stroke');
            }
            if (m.armMiss > 3 && !_knownY.contains(name)) {
              problems.add('$name: the line through the corner leaves an arm');
            }
            paintCell(
              sheet,
              rough,
              autoLineart(rough, roughWidth),
              vertex,
              col * cell * zoom,
              row * cell * zoom,
              cell,
              zoom,
            );
          }
        }
        final dir = Directory('build/auto-lineart-corners')
          ..createSync(recursive: true);
        File(
          '${dir.path}/corners_wobble${wobble}_rough$roughMode.png',
        ).writeAsBytesSync(img.encodePng(sheet));
      }
    }
    expect(problems, isEmpty);
  });

  test('circles, arcs and curves stay round', () async {
    final problems = <String>[];
    for (final pen in [4.0, 8.0, 14.0, 20.0, 24.0]) {
      for (final wobble in [0.0, 1.0]) {
        for (final MapEntry(key: name, value: line) in roundShapes(
          pen,
        ).entries) {
          final drawn = wobble == 0 ? line : wobbled(line, wobble, 5);
          final rough = await penStrokes([drawn], pen);
          final graph = AutoLineartEngine.prepareEditableGraph(
            AutoLineartEngine.analyze(
              rough,
              canvasSize,
              canvasSize,
              roughWidthPx: pen,
            ),
            smoothingLevel: 5,
          );
          final corners = graph.paths.fold(0, (a, p) => a + p.corners.length);
          final deviation = deviationFrom(
            renderedLines(graph),
            drawn,
            pen * 1.5,
          );
          final where = '$name pen ${pen.round()} wobble $wobble';
          if (wobble == 0 && corners > 0) {
            problems.add('$where: $corners corners');
          }
          if (deviation > 2 + .06 * pen) {
            problems.add('$where: strays $deviation px');
          }
        }
      }
    }
    expect(problems, isEmpty);
  });
}

const canvasSize = 256;

/// A 150° turn drawn with a 20 px pen by a shaky hand: thinning puts a
/// junction about 5 px below the tip whose ink is 1.39 times one line wide,
/// under the 1.4 at which two lines count as merged, so one arm meets the
/// other there as a Y instead of running on through the tip. The rendered V
/// is whole (the corner and the bulge are within bounds); the engine did the
/// same before corners were measured from the outline.
const _knownY = {
  'turn 150 pen 20 rough pen wobble 1.0',
  'turn 150 pen 20 rough 12 wobble 1.0',
};
typedef Pt = (double, double);

/// [poly] with a point every pixel or so along it.
List<Pt> densePolyline(List<Pt> poly) {
  final out = <Pt>[poly.first];
  for (var k = 0; k + 1 < poly.length; k++) {
    final (ax, ay) = poly[k];
    final (bx, by) = poly[k + 1];
    final n = math.max(1, _length(ax, ay, bx, by).round());
    for (var s = 1; s <= n; s++) {
      out.add((ax + (bx - ax) * s / n, ay + (by - ay) * s / n));
    }
  }
  return out;
}

/// [line] moved sideways by up to [amount] px in two slow waves (a hand's
/// waver).
List<Pt> wobbled(List<Pt> line, double amount, int seed) {
  var travelled = 0.0;
  return [
    for (var k = 0; k < line.length; k++)
      () {
        final (x, y) = line[k];
        final (px, py) = line[math.max(0, k - 1)];
        final (nx, ny) = line[math.min(line.length - 1, k + 1)];
        travelled += _length(px, py, x, y);
        var tx = nx - px, ty = ny - py;
        final l = math.sqrt(tx * tx + ty * ty);
        if (l > 0) {
          tx /= l;
          ty /= l;
        }
        final off =
            amount *
            (math.sin(travelled / 9 + seed) * .6 +
                math.sin(travelled / 23 + seed * 2.3) * .4);
        return (x - ty * off, y + tx * off);
      }(),
  ];
}

/// [lines] drawn [width] px wide with round joins and caps, as a pen does.
Future<Uint8List> penStrokes(List<List<Pt>> lines, double width) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()
    ..color = const ui.Color(0xff242739)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = ui.StrokeJoin.round
    ..strokeCap = ui.StrokeCap.round;
  for (final line in lines) {
    final path = ui.Path()..moveTo(line.first.$1, line.first.$2);
    for (final (x, y) in line.skip(1)) {
      path.lineTo(x, y);
    }
    canvas.drawPath(path, paint);
  }
  final image = await recorder.endRecording().toImage(canvasSize, canvasSize);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Two straight arms [arm] px long turning by [turnDeg] at the vertex,
/// centred on the canvas.
({List<Pt> line, Pt vertex}) cornerShape(double turnDeg, double arm) {
  final t = turnDeg * math.pi / 180;
  final a = (-arm * math.cos(-t / 2), -arm * math.sin(-t / 2));
  final b = (arm * math.cos(t / 2), arm * math.sin(t / 2));
  final xs = [a.$1, 0.0, b.$1], ys = [a.$2, 0.0, b.$2];
  final cx = (xs.reduce(math.min) + xs.reduce(math.max)) / 2;
  final cy = (ys.reduce(math.min) + ys.reduce(math.max)) / 2;
  Pt placed(Pt p) => (p.$1 - cx + canvasSize / 2, p.$2 - cy + canvasSize / 2);
  return (line: [placed(a), placed((0, 0)), placed(b)], vertex: placed((0, 0)));
}

/// The point of [line] nearest [p].
Pt nearestOf(List<Pt> line, Pt p) {
  var best = line.first;
  var bestDistance = double.infinity;
  for (final q in line) {
    final d = _length(q.$1, q.$2, p.$1, p.$2);
    if (d < bestDistance) {
      bestDistance = d;
      best = q;
    }
  }
  return best;
}

/// The centre lines the lineart draws (at the filter's usual smoothing).
List<List<AutoLineartPoint>> renderedLines(AutoLineartGraph graph) => [
  for (final p in graph.paths) AutoLineartEngine.debugRenderedCentreLine(p),
];

/// How near the lineart passes the drawn corner ([gap]), how far it strays
/// from the drawn stroke round it ([bulge]), and how far the lines passing
/// the corner (one line, or two meeting at its tip) stay from the arms
/// 40 px out ([armMiss]: large where the corner is cut off from an arm).
({double gap, double bulge, double armMiss}) measureCorner(
  List<List<AutoLineartPoint>> lines,
  List<Pt> drawn,
  ({List<Pt> line, Pt vertex}) shape,
  Pt vertex,
  double pen,
) {
  var gap = double.infinity;
  var nearest = -1, nearestAt = 0;
  for (final (li, line) in lines.indexed) {
    for (var k = 0; k + 1 < line.length; k++) {
      final d = _toSegment(line[k], line[k + 1], vertex.$1, vertex.$2);
      if (d < gap) {
        gap = d;
        nearest = li;
        nearestAt = k;
      }
    }
  }
  if (nearest < 0) return (gap: 99, bulge: 99, armMiss: 99);
  final line = lines[nearest];
  final along = <double>[0];
  for (var k = 1; k < line.length; k++) {
    along.add(
      along.last + _length(line[k - 1].x, line[k - 1].y, line[k].x, line[k].y),
    );
  }
  final window = 2 * pen + 12;
  var bulge = 0.0;
  for (var k = 0; k < line.length; k++) {
    if ((along[k] - along[nearestAt]).abs() > window) continue;
    bulge = math.max(bulge, _toPolyline(drawn, line[k].x, line[k].y));
  }
  final through = [
    for (final other in lines)
      if (_toLine(other, vertex.$1, vertex.$2) <= math.max(1.5, gap + .5))
        other,
  ];
  var armMiss = 0.0;
  final (vx, vy) = shape.vertex;
  for (final (ex, ey) in [shape.line.first, shape.line.last]) {
    final l = _length(vx, vy, ex, ey);
    final x = vx + (ex - vx) / l * 40, y = vy + (ey - vy) / l * 40;
    armMiss = math.max(
      armMiss,
      through.fold(double.infinity, (m, o) => math.min(m, _toLine(o, x, y))),
    );
  }
  return (gap: gap, bulge: bulge, armMiss: armMiss);
}

/// The farthest the drawn line and the lineart stray from each other,
/// leaving out [skip] px at an open line's ends.
double deviationFrom(
  List<List<AutoLineartPoint>> lines,
  List<Pt> drawn,
  double skip,
) {
  double toLines(double x, double y) {
    var best = double.infinity;
    for (final line in lines) {
      for (var k = 0; k + 1 < line.length; k++) {
        best = math.min(best, _toSegment(line[k], line[k + 1], x, y));
      }
    }
    return best;
  }

  final (fx, fy) = drawn.first;
  final (lx, ly) = drawn.last;
  final closed = _length(fx, fy, lx, ly) < 1;
  bool nearEnd(double x, double y) =>
      !closed && (_length(x, y, fx, fy) < skip || _length(x, y, lx, ly) < skip);
  var worst = 0.0;
  for (final (x, y) in drawn) {
    if (nearEnd(x, y)) continue;
    worst = math.max(worst, toLines(x, y));
  }
  for (final line in lines) {
    for (final q in line) {
      if (nearEnd(q.x, q.y)) continue;
      worst = math.max(worst, _toPolyline(drawn, q.x, q.y));
    }
  }
  return worst;
}

List<Pt> _arc(double cx, double cy, double r, double from, double to) {
  final n = math.max(8, (r * (to - from).abs() / 1.5).round());
  return [
    for (var k = 0; k <= n; k++)
      (
        cx + r * math.cos(from + (to - from) * k / n),
        cy + r * math.sin(from + (to - from) * k / n),
      ),
  ];
}

/// A line turning [turnDeg] round an arc of radius [r] between straight
/// arms [arm] px long, centred on the canvas.
List<Pt> _roundedTurn(double turnDeg, double r, double arm) {
  final t = turnDeg * math.pi / 180;
  final h0 = -t / 2;
  final a = (arm * math.cos(h0), arm * math.sin(h0));
  final cx = a.$1 - r * math.sin(h0), cy = a.$2 + r * math.cos(h0);
  final arc = _arc(cx, cy, r, h0 - math.pi / 2, h0 - math.pi / 2 + t);
  final e = arc.last;
  final b = (e.$1 + arm * math.cos(t / 2), e.$2 + arm * math.sin(t / 2));
  final pts = [(0.0, 0.0), ...arc, b];
  final xs = pts.map((p) => p.$1), ys = pts.map((p) => p.$2);
  final mx = (xs.reduce(math.min) + xs.reduce(math.max)) / 2;
  final my = (ys.reduce(math.min) + ys.reduce(math.max)) / 2;
  return [
    for (final p in pts)
      (p.$1 - mx + canvasSize / 2, p.$2 - my + canvasSize / 2),
  ];
}

/// Circles, arcs, an S and a turn rounded off twice as wide as the [pen].
Map<String, List<Pt>> roundShapes(double pen) => {
  for (final r in [20.0, 30.0, 45.0, 60.0, 100.0])
    'circle r$r': densePolyline(_arc(128, 128, r, 0, 2 * math.pi)),
  for (final r in [25.0, 50.0])
    'arc 120 r$r': densePolyline(
      _arc(128, 128 + r / 2, r, -math.pi / 2 - 1.05, -math.pi / 2 + 1.05),
    ),
  'S': densePolyline([
    ..._arc(98, 128, 30, math.pi, 0),
    ..._arc(158, 128, 30, math.pi, 2 * math.pi).skip(1),
  ]),
  'rounded 90': densePolyline(_roundedTurn(90, pen * 2, 70)),
};

/// The auto lineart filter's output over [rough].
Uint8List autoLineart(Uint8List rough, double roughWidth) =>
    applyDrawFilterInIsolate((
      rough,
      canvasSize,
      canvasSize,
      FilterDef(
        id: 'Filter0023',
        name: '自動線画',
        kind: FilterKind.autoLineart,
        autoLineartRoughWidth: roughWidth,
        autoLineartOutputWidth: 2,
        autoLineartTaperLength: 8,
        autoLineartSmoothing: 5,
      ),
      null,
    ));

/// The lineart [out] over the faint [rough] round [vertex] (marked red),
/// [zoom] times, into [sheet] at ([left], [top]).
void paintCell(
  img.Image sheet,
  Uint8List rough,
  Uint8List out,
  Pt vertex,
  int left,
  int top,
  int cell,
  int zoom,
) {
  final ox = (vertex.$1 - cell / 2).round(),
      oy = (vertex.$2 - cell / 3).round();
  for (var y = 0; y < cell * zoom; y++) {
    for (var x = 0; x < cell * zoom; x++) {
      final sx = ox + x ~/ zoom, sy = oy + y ~/ zoom;
      var r = 255, g = 255, b = 255;
      if (sx >= 0 && sy >= 0 && sx < canvasSize && sy < canvasSize) {
        final i = (sy * canvasSize + sx) * 4;
        final gray = (255 - .3 * rough[i + 3]).round();
        r = g = b = ((255 - out[i + 3]) * gray / 255).round();
      }
      final dx = sx - vertex.$1 + .5, dy = sy - vertex.$2 + .5;
      if (dx * dx + dy * dy < 1.2) {
        r = 230;
        g = 30;
        b = 30;
      }
      sheet.setPixelRgb(left + x, top + y, r, g, b);
    }
  }
}

double _length(double ax, double ay, double bx, double by) =>
    math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));

double _toSegment(AutoLineartPoint a, AutoLineartPoint b, double x, double y) {
  final dx = b.x - a.x, dy = b.y - a.y;
  final l2 = dx * dx + dy * dy;
  final t = l2 == 0
      ? 0.0
      : (((x - a.x) * dx + (y - a.y) * dy) / l2).clamp(0.0, 1.0);
  final ex = x - a.x - dx * t, ey = y - a.y - dy * t;
  return math.sqrt(ex * ex + ey * ey);
}

double _toLine(List<AutoLineartPoint> line, double x, double y) {
  var best = double.infinity;
  for (var k = 0; k + 1 < line.length; k++) {
    best = math.min(best, _toSegment(line[k], line[k + 1], x, y));
  }
  return best;
}

double _toPolyline(List<Pt> line, double x, double y) {
  var best = double.infinity;
  for (var k = 0; k + 1 < line.length; k++) {
    best = math.min(
      best,
      _toSegment(
        AutoLineartPoint(line[k].$1, line[k].$2),
        AutoLineartPoint(line[k + 1].$1, line[k + 1].$2),
        x,
        y,
      ),
    );
  }
  return best;
}
