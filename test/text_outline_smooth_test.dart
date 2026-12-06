import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/engine/text_render.dart';
import 'package:niarim/models/text_object.dart';

import 'helpers/load_app_fonts.dart';

/// 文字の縁取りの縁がなめらかなこと（文字から縁取りの幅だけ離れた所で、
/// 欠けも出っ張りも無く終わること）を、以前の描き方（文字を8方向へずらして
/// 8回重ねる）と比べて数で確かめ、両方の絵を`build/text-outline/`へ焼く。
///
/// 測り方：縁取りの無い文字の形（不透明度が半分以上の画素）から、各画素の
/// 中心までの距離を正確に求める。理想の縁取りは「文字から縁取りの幅以内」の
/// 所なので、
/// - 欠け：文字から（幅−1）px以内なのに塗られていない画素の数
/// - 出っ張り：文字から（幅＋1.5）px以上離れているのに塗られた画素の数
/// - 縁のずれ：塗られた所の縁（不透明度が半分をまたぐ所）の、理想の距離
///   からのずれの最大
const _canvasWidth = 640;
const _canvasHeight = 240;
const _sample = '縁取りあA';

TextObject _text(String family, double width, {bool outline = true}) =>
    TextObject(
      id: 'outline-sample',
      text: _sample,
      fontFamily: family,
      fontSize: 104,
      color: const ui.Color(0xFFFFFFFF),
      lineHeight: 1.2,
      position: const ui.Offset(24, 40),
      outline: outline
          ? TextOutline(
              enabled: true,
              color: const ui.Color(0xFF000000),
              width: width,
            )
          : null,
    );

/// 以前の描き方（比べるための写し）：文字を縁取りの色で8方向へずらして重ね、
/// 上に本文を描く。
Future<Uint8List> _legacyOutline(TextObject text) async {
  final outline = text.outline!;
  ui.Paragraph build(ui.Color color, double width) {
    final builder =
        ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: text.align))
          ..pushStyle(
            ui.TextStyle(
              color: color,
              fontSize: text.fontSize,
              fontFamily: text.fontFamily,
              letterSpacing: text.letterSpacing,
              height: text.lineHeight,
            ),
          )
          ..addText(text.text);
    return builder.build()..layout(ui.ParagraphConstraints(width: width));
  }

  final probe = build(text.color, 2000);
  final blockWidth = probe.longestLine.ceilToDouble() + 1;
  final body = build(text.color, blockWidth);
  final rim = build(outline.color, blockWidth);
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.translate(text.position.dx, text.position.dy);
  const steps = 8;
  for (var i = 0; i < steps; i++) {
    final angle = i / steps * 2 * math.pi;
    canvas.drawParagraph(
      rim,
      ui.Offset(
        outline.width * math.cos(angle),
        outline.width * math.sin(angle),
      ),
    );
  }
  canvas.drawParagraph(body, ui.Offset.zero);
  final image = await recorder.endRecording().toImage(
    _canvasWidth,
    _canvasHeight,
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// 不透明度が半分以上の画素の中心までの正確な距離（Felzenszwalbの距離変換）。
Float64List _distanceToShape(Uint8List rgba) {
  const inf = 1e20;
  final w = _canvasWidth, h = _canvasHeight;
  final grid = Float64List(w * h);
  for (var i = 0; i < w * h; i++) {
    grid[i] = rgba[i * 4 + 3] >= 128 ? 0 : inf;
  }
  Float64List pass(Float64List f) {
    final n = f.length;
    final d = Float64List(n);
    final v = Int32List(n);
    final z = Float64List(n + 1);
    var k = 0;
    v[0] = 0;
    z[0] = -inf;
    z[1] = inf;
    for (var q = 1; q < n; q++) {
      var s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]);
      while (s <= z[k]) {
        k--;
        s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]);
      }
      k++;
      v[k] = q;
      z[k] = s;
      z[k + 1] = inf;
    }
    k = 0;
    for (var q = 0; q < n; q++) {
      while (z[k + 1] < q) {
        k++;
      }
      d[q] = (q - v[k]) * (q - v[k]) + f[v[k]];
    }
    return d;
  }

  for (var x = 0; x < w; x++) {
    final column = Float64List(h);
    for (var y = 0; y < h; y++) {
      column[y] = grid[y * w + x];
    }
    final out = pass(column);
    for (var y = 0; y < h; y++) {
      grid[y * w + x] = out[y];
    }
  }
  for (var y = 0; y < h; y++) {
    final row = Float64List.sublistView(grid, y * w, (y + 1) * w);
    final out = pass(Float64List.fromList(row));
    for (var x = 0; x < w; x++) {
      grid[y * w + x] = math.sqrt(out[x]);
    }
  }
  return grid;
}

class _EdgeReport {
  final int holes;
  final int spurs;
  final double worstEdge;
  final double meanEdge;
  const _EdgeReport(this.holes, this.spurs, this.worstEdge, this.meanEdge);

  @override
  String toString() =>
      'holes=$holes spurs=$spurs worstEdge=${worstEdge.toStringAsFixed(2)}'
      'px meanEdge=${meanEdge.toStringAsFixed(2)}px';
}

_EdgeReport _measure(Uint8List rgba, Float64List distance, double width) {
  final w = _canvasWidth, h = _canvasHeight;
  bool painted(int i) => rgba[i * 4 + 3] >= 128;
  var holes = 0, spurs = 0;
  var worst = 0.0, sum = 0.0, edges = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      final d = distance[i];
      if (d <= width - 1 && !painted(i)) holes++;
      if (d >= width + 1.5 && painted(i)) spurs++;
      if (!painted(i) || x + 1 >= w || y + 1 >= h) continue;
      // The edge between a painted pixel and an unpainted neighbour lies
      // about half way between their centres.
      for (final j in [i + 1, i + w]) {
        if (painted(j)) continue;
        final edge = (d + distance[j]) / 2;
        // The shape's own edge is about half a pixel outside the centres of
        // its pixels, so the ideal outline edge is at about width + 0.5.
        final off = (edge - (width + 0.5)).abs();
        worst = math.max(worst, off);
        sum += off;
        edges++;
      }
    }
  }
  return _EdgeReport(holes, spurs, worst, edges == 0 ? 0 : sum / edges);
}

Future<void> _savePng(String name, Uint8List rgba) async {
  final dir = Directory('build/text-outline')..createSync(recursive: true);
  final image = img.Image.fromBytes(
    width: _canvasWidth,
    height: _canvasHeight,
    bytes: rgba.buffer,
    numChannels: 4,
  );
  // 灰色の紙の上に置いて、白い文字と黒い縁取りの両方が見えるようにする。
  final paper = img.Image(width: _canvasWidth, height: _canvasHeight)
    ..clear(img.ColorRgb8(150, 160, 170));
  img.compositeImage(paper, image);
  File('${dir.path}/$name.png').writeAsBytesSync(img.encodePng(paper));
  // 縁を見るための拡大（画素の段がそのまま見えるように最近傍で4倍）。
  final zoom = img.copyResize(
    img.copyCrop(paper, x: 20, y: 30, width: 200, height: 150),
    width: 800,
    interpolation: img.Interpolation.nearest,
  );
  File('${dir.path}/${name}_zoom.png').writeAsBytesSync(img.encodePng(zoom));
}

void main() {
  testWidgets('a text outline ends smoothly at its width from the letters', (
    tester,
  ) async {
    await loadAppFonts(tester);
    final rows = <String>[];
    await tester.runAsync(() async {
      for (final family in ['HakkouMincho', 'Kuramubon']) {
        for (final width in [3.0, 8.0, 16.0]) {
          final shape = await rasterizeTextObject(
            _text(family, width, outline: false),
            _canvasWidth,
            _canvasHeight,
          );
          final distance = _distanceToShape(shape!);
          final now = await rasterizeTextObject(
            _text(family, width),
            _canvasWidth,
            _canvasHeight,
          );
          final before = await _legacyOutline(_text(family, width));
          final nowReport = _measure(now!, distance, width);
          final beforeReport = _measure(before, distance, width);
          rows.add(
            '$family width ${width.round()}: before $beforeReport / '
            'now $nowReport',
          );
          final tag = '${family}_w${width.round()}';
          await _savePng('${tag}_before', before);
          await _savePng('${tag}_now', now);

          // No pixel inside the outline is left out, and nothing pokes
          // out beyond it.
          expect(nowReport.holes, 0, reason: '$tag now: $nowReport');
          expect(nowReport.spurs, 0, reason: '$tag now: $nowReport');
          // The outer edge stays at the outline width (the shape measured from
          // pixel centres makes this a pixel and a half at most).
          expect(nowReport.worstEdge, lessThan(1.6), reason: '$tag $nowReport');
          expect(
            nowReport.meanEdge,
            lessThanOrEqualTo(beforeReport.meanEdge),
            reason: '$tag before $beforeReport now $nowReport',
          );
          if (width >= 8) {
            // The eight shifted copies left gaps between their directions
            // (and around thin strokes), which made the edge ragged.
            expect(
              beforeReport.holes,
              greaterThan(0),
              reason: '$tag before: $beforeReport',
            );
            expect(
              beforeReport.worstEdge,
              greaterThan(nowReport.worstEdge),
              reason: '$tag before $beforeReport now $nowReport',
            );
          }
        }
      }
    });
    File(
      'build/text-outline/report.txt',
    ).writeAsStringSync('${rows.join('\n')}\n');
    rows.forEach(debugPrint);
  });

  testWidgets('a see-through outline is as see-through everywhere', (
    tester,
  ) async {
    await loadAppFonts(tester);
    await tester.runAsync(() async {
      final text = _text('Kuramubon', 10).copyWith(
        outline: const TextOutline(
          enabled: true,
          color: ui.Color(0x80000000),
          width: 10,
        ),
        color: const ui.Color(0x00FFFFFF),
      );
      final rgba = await rasterizeTextObject(text, _canvasWidth, _canvasHeight);
      // The stroke and the fill (and the outlines of letters next to each
      // other) overlap; the colour's opacity is applied to them once.
      final alphas = <int>{
        for (var i = 3; i < rgba!.length; i += 4)
          if (rgba[i] > 0) rgba[i],
      };
      expect(alphas.reduce(math.max), inInclusiveRange(127, 129));
    });
  });

  testWidgets('vertical and ruby text get the same smooth outline', (
    tester,
  ) async {
    await loadAppFonts(tester);
    await tester.runAsync(() async {
      for (final variant in [
        _text('HakkouMincho', 8).copyWith(
          direction: TextWritingDirection.vertical,
          text: '縁取り12',
          fontSize: 48,
        ),
        // The ruby is a blank, so the shape is the outlined base letters.
        _text('HakkouMincho', 8).copyWith(text: '{縁|　}取り', fontSize: 72),
      ]) {
        final shape = await rasterizeTextObject(
          variant.copyWith(outline: const TextOutline()),
          _canvasWidth,
          _canvasHeight,
        );
        final distance = _distanceToShape(shape!);
        final now = await rasterizeTextObject(
          variant,
          _canvasWidth,
          _canvasHeight,
        );
        final report = _measure(now!, distance, 8);
        expect(report.holes, 0, reason: '$report');
        expect(report.spurs, 0, reason: '$report');
        expect(report.worstEdge, lessThan(1.6), reason: '$report');
      }
    });
  });
}
