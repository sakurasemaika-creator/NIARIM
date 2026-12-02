// モニター風（所有者の依頼、2026-11-30「描画フィルターと演出フィルターにモニター風
// というものを追加してください。モニター越しの映像のような質感にするフィルターです。」
// 「モニターフィルター自体は1つにして距離によって変わる見え方をスライダーで調整
// できるようにしてください。ledの粒の大きさもスライダーにしましょう」）。
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/engine/filter_preview.dart';
import 'package:niarim/engine/monitor_screen_engine.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/effect_filter_instance.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/utils/filter_display_name.dart';

/// An opaque picture: a colour sweep across, light to dark down.
Uint8List _picture(int w, int h) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final t = x / (w - 1), v = 1 - y / (h - 1) * 0.8;
      out[i] = (255 * v * (1 - t)).round();
      out[i + 1] = (255 * v * (t < 0.5 ? t * 2 : 2 - t * 2)).round();
      out[i + 2] = (255 * v * t).round();
      out[i + 3] = 255;
    }
  }
  return out;
}

Uint8List _flat(int w, int h, int r, int g, int b) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = 255;
  }
  return out;
}

/// A layer: transparent around an orange disc whose edge fades out
/// (premultiplied).
Uint8List _layer(int w, int h) {
  final out = Uint8List(w * h * 4);
  final cx = w / 2, cy = h / 2, r = h * 0.35;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final dx = x + 0.5 - cx, dy = y + 0.5 - cy;
      final d = (dx * dx + dy * dy) / (r * r);
      final a = d < 0.7 ? 255 : (d < 1 ? (255 * (1 - d) / 0.3).round() : 0);
      final i = (y * w + x) * 4;
      out[i] = (240 * a / 255).round();
      out[i + 1] = (150 * a / 255).round();
      out[i + 2] = (40 * a / 255).round();
      out[i + 3] = a;
    }
  }
  return out;
}

double _luma(Uint8List p, int i) =>
    0.2126 * p[i] + 0.7152 * p[i + 1] + 0.0722 * p[i + 2];

double _meanDifference(Uint8List a, Uint8List b) {
  var sum = 0;
  for (var i = 0; i < a.length; i++) {
    sum += (a[i] - b[i]).abs();
  }
  return sum / a.length;
}

/// The LED dots crossed along row [y]: where green (one die in each dot)
/// rises above half of the row's brightest.
int _dotsAlongRow(Uint8List p, int w, int y) {
  var top = 0;
  for (var x = 0; x < w; x++) {
    final g = p[(y * w + x) * 4 + 1];
    if (g > top) top = g;
  }
  var dots = 0;
  var lit = false;
  for (var x = 0; x < w; x++) {
    final now = p[(y * w + x) * 4 + 1] * 2 > top;
    if (now && !lit) dots++;
    lit = now;
  }
  return dots;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the built-in モニター風 is in the list, named in every language', () {
    final filter = FilterService.builtInFilters.singleWhere(
      (f) => f.id == FilterService.monitorFilterId,
    );
    expect(filter.kind, FilterKind.monitor);
    expect(filter.name, 'モニター風');
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = lookupAppLocalizations(locale);
      expect(filterDisplayName(l10n, filter), l10n.filterNameMonitor);
      expect(l10n.filterNameMonitor, isNot(l10n.filterNameCrt));
    }
  });

  test('up close, the fine screen splits into red, green and blue stripes, '
      'and the big LED dots sit on dark gaps', () {
    const w = 960, h = 540;
    final grey = _flat(w, h, 170, 170, 170);
    final fine = MonitorScreenEngine.apply(
      grey,
      w,
      h,
      size: 40,
      distance: 0,
      vignette: 0,
    );
    final strongest = [0, 0, 0];
    const y = h ~/ 2;
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final r = fine[i], g = fine[i + 1], b = fine[i + 2];
      strongest[r >= g && r >= b ? 0 : (g >= b ? 1 : 2)]++;
    }
    for (final n in strongest) {
      expect(n, greaterThan(w ~/ 6), reason: '$strongest');
    }

    final white = _flat(w, h, 255, 255, 255);
    final led = MonitorScreenEngine.apply(
      white,
      w,
      h,
      size: 100,
      distance: 0,
      vignette: 0,
      glow: 0,
    );
    var darkest = 255.0, brightest = 0.0;
    for (var i = 0; i < led.length; i += 4) {
      final l = _luma(led, i);
      if (l < darkest) darkest = l;
      if (l > brightest) brightest = l;
    }
    expect(brightest, greaterThan(200));
    expect(darkest, lessThan(brightest * 0.2));
  });

  test('from afar, the grid blends into a smooth picture', () {
    const w = 480, h = 270;
    final grey = _flat(w, h, 150, 150, 150);
    double spread(double distance) {
      final out = MonitorScreenEngine.apply(
        grey,
        w,
        h,
        size: 100,
        distance: distance,
        vignette: 0,
        glow: 0,
      );
      // Away from the edges (the banding of a far camera is slow).
      var sum = 0.0, sum2 = 0.0, n = 0;
      for (var y = h ~/ 3; y < h ~/ 3 + 40; y++) {
        for (var x = w ~/ 3; x < w * 2 ~/ 3; x++) {
          final l = _luma(out, (y * w + x) * 4);
          sum += l;
          sum2 += l * l;
          n++;
        }
      }
      final mean = sum / n;
      return sum2 / n - mean * mean;
    }

    expect(spread(100), lessThan(spread(0) / 9));
  });

  // 所有者の指摘（2026-12-01「画素が30の時虹色に見えて画素が大きいと暗く見える」）
  // と判断（2026-12-02、縞を残して虹色だけ消す案B）。
  test('white stays white everywhere: the stripes neither beat against the '
      "canvas's pixels into colour bands nor tint the picture", () {
    for (final (w, h) in [(960, 540), (400, 400)]) {
      final white = _flat(w, h, 255, 255, 255);
      for (final size in [0.0, 15.0, 30.0, 45.0, 60.0, 80.0, 100.0]) {
        for (final distance in [kMonitorDefaultDistance, 60.0]) {
          final out = MonitorScreenEngine.apply(
            white,
            w,
            h,
            size: size,
            distance: distance,
          );
          // Each block spans whole screen pixels of any stripe width.
          const k = 72;
          for (var by = 0; by + k <= h; by += k) {
            for (var bx = 0; bx + k <= w; bx += k) {
              final sum = [0, 0, 0];
              for (var y = by; y < by + k; y++) {
                for (var x = bx; x < bx + k; x++) {
                  final i = (y * w + x) * 4;
                  for (var c = 0; c < 3; c++) {
                    sum[c] += out[i + c];
                  }
                }
              }
              final mean = (sum[0] + sum[1] + sum[2]) / 3;
              final spread =
                  (sum.reduce((a, b) => a > b ? a : b) -
                      sum.reduce((a, b) => a < b ? a : b)) /
                  mean;
              expect(
                spread,
                lessThan(0.025),
                reason: '${w}x$h size $size distance $distance at $bx,$by',
              );
            }
          }
        }
      }
    }
  });

  test('the screen pixels are measured against the canvas: the same setting '
      'has as many across a 1080p-shaped canvas as a small one', () {
    for (final size in [80.0, 100.0]) {
      int across(int w, int h) {
        final out = MonitorScreenEngine.apply(
          _flat(w, h, 255, 255, 255),
          w,
          h,
          size: size,
          distance: 0,
          glow: 0,
          vignette: 0,
        );
        // Through the middle of a row of dots.
        var best = 0;
        for (var y = h ~/ 2 - 20; y < h ~/ 2 + 20; y++) {
          final n = _dotsAlongRow(out, w, y);
          if (n > best) best = n;
        }
        return best;
      }

      final big = across(1280, 720), small = across(640, 360);
      expect(big, greaterThan(20), reason: 'size $size');
      expect(
        (big - small).abs(),
        lessThanOrEqualTo(big ~/ 10 + 2),
        reason: 'size $size: $big vs $small',
      );
    }
  });

  test('a layer keeps its alpha, and colour never exceeds it', () {
    const w = 160, h = 90;
    final layer = _layer(w, h);
    for (final (size, distance, glow) in [
      (0.0, 0.0, 100.0),
      (kMonitorDefaultSize, kMonitorDefaultDistance, kMonitorDefaultGlow),
      (100.0, 100.0, 100.0),
    ]) {
      final out = MonitorScreenEngine.apply(
        layer,
        w,
        h,
        size: size,
        distance: distance,
        glow: glow,
        vignette: 60,
        flicker: 80,
        frameIndex: 3,
      );
      for (var i = 0; i < out.length; i += 4) {
        final a = layer[i + 3];
        expect(out[i + 3], a);
        expect(out[i], lessThanOrEqualTo(a));
        expect(out[i + 1], lessThanOrEqualTo(a));
        expect(out[i + 2], lessThanOrEqualTo(a));
      }
    }
  });

  test('every slider visibly changes the picture', () {
    const w = 960, h = 540;
    final picture = _picture(w, h);
    Uint8List at({
      double size = kMonitorDefaultSize,
      double distance = kMonitorDefaultDistance,
      double glow = kMonitorDefaultGlow,
      double vignette = kMonitorDefaultVignette,
      double flicker = 0,
    }) => MonitorScreenEngine.apply(
      picture,
      w,
      h,
      size: size,
      distance: distance,
      glow: glow,
      vignette: vignette,
      flicker: flicker,
      frameIndex: 10,
    );
    final checks = {
      'size': (at(size: 0), at(size: 100)),
      'distance': (at(distance: 0), at(distance: 100)),
      'glow': (at(glow: 0), at(glow: 100)),
      'vignette': (at(vignette: 0), at(vignette: 100)),
      'flicker': (at(flicker: 0), at(flicker: 100)),
    };
    for (final MapEntry(key: name, value: (low, high)) in checks.entries) {
      expect(_meanDifference(low, high), greaterThan(2), reason: name);
    }
    expect(_meanDifference(picture, at()), greaterThan(4));
  });

  test('the drawing filter, its preview and the effect filter (with no '
      'flicker) give the same picture', () {
    const w = 200, h = 120;
    final picture = _picture(w, h);
    const filter = FilterDef(
      id: 'm',
      name: 'm',
      kind: FilterKind.monitor,
      monitorSize: 70,
      monitorDistance: 40,
      monitorGlow: 60,
      monitorVignette: 25,
    );
    final applied = applyDrawFilterInIsolate((picture, w, h, filter, null));
    final preview = runFilterPreview((
      filter: filter,
      data: picture,
      width: w,
      height: h,
      scale: 1,
      canvasWidth: w,
      canvasHeight: h,
      mask: null,
      background: null,
      frameIndex: 0,
    ));
    expect(preview, orderedEquals(applied));
    final effect = FilterEngine().applyEffectFilters(picture, w, h, [
      const EffectFilterInstance(
        id: 'e',
        type: EffectFilterType.monitor,
        startFrame: 0,
        endFrame: 30,
        param1: 70,
        param2: 40,
        param3: 60,
        param4: 25,
        param5: 0,
      ),
    ], 12);
    expect(effect, orderedEquals(applied));
  });

  test('the effect filter is the same at the same frame, and its flicker '
      'moves over frames', () {
    const w = 200, h = 120;
    final picture = _picture(w, h);
    const e = EffectFilterInstance(
      id: 'e',
      type: EffectFilterType.monitor,
      startFrame: 0,
      endFrame: 60,
      param1: kMonitorDefaultSize,
      param2: kMonitorDefaultDistance,
      param3: kMonitorDefaultGlow,
      param4: kMonitorDefaultVignette,
      param5: kMonitorDefaultFlicker,
    );
    Uint8List frame(EffectFilterInstance effect, int index) => FilterEngine()
        .applyEffectFilters(Uint8List.fromList(picture), w, h, [effect], index);
    expect(frame(e, 7), orderedEquals(frame(e, 7)));
    expect(_meanDifference(frame(e, 7), frame(e, 31)), greaterThan(0.5));
    // A copy (the timeline's duplicate) draws the same.
    expect(
      frame(e.copyWith(id: 'copy', name: 'Copy'), 31),
      orderedEquals(frame(e, 31)),
    );
    // Without flicker nothing changes over time.
    final still = e.copyWith(param5: 0);
    expect(frame(still, 7), orderedEquals(frame(still, 31)));
  });

  test('the drawing filter settings are saved, and older saves read the '
      'defaults', () {
    const filter = FilterDef(
      id: 'm',
      name: 'm',
      kind: FilterKind.monitor,
      monitorSize: 12,
      monitorDistance: 88,
      monitorGlow: 5,
      monitorVignette: 77,
    );
    final restored = FilterDef.fromJson(filter.toJson());
    expect(restored.kind, FilterKind.monitor);
    expect(restored.monitorSize, 12);
    expect(restored.monitorDistance, 88);
    expect(restored.monitorGlow, 5);
    expect(restored.monitorVignette, 77);
    final older = FilterDef.fromJson(
      filter.toJson()
        ..remove('monitorSize')
        ..remove('monitorDistance')
        ..remove('monitorGlow')
        ..remove('monitorVignette'),
    );
    expect(older.monitorSize, kMonitorDefaultSize);
    expect(older.monitorDistance, kMonitorDefaultDistance);
    expect(older.monitorGlow, kMonitorDefaultGlow);
    expect(older.monitorVignette, kMonitorDefaultVignette);
  });

  test('the effect filter is saved in the work file', () async {
    final dir = await Directory.systemTemp.createTemp('niarim-monitor-');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final now = DateTime.utc(2026, 11, 30);
    final project = Project(
      id: 'monitor',
      name: 'Monitor',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      createdAt: now,
      updatedAt: now,
      totalWorkSeconds: 0,
    );
    const effect = EffectFilterInstance(
      id: 'e',
      type: EffectFilterType.monitor,
      startFrame: 2,
      endFrame: 9,
      param1: 81,
      param2: 13,
      param3: 64,
      param4: 7,
      param5: 55,
    );
    final scene = Scene(
      id: 'Scene0001',
      index: 0,
      frames: const [Frame(index: 0, layers: [])],
      effectFilters: [
        effect,
        effect.copyWith(id: 'copy', name: 'Copy'),
      ],
    );
    final path = '${dir.path}/monitor.niapro';
    await NiaproSerializer.saveToPath(
      filePath: path,
      project: project,
      scenes: [scene],
      tileManager: TileManager(canvasWidth: 4, canvasHeight: 4),
    );
    final loaded = (await NiaproSerializer.load(
      path,
    )).scenes.single.effectFilters;
    expect(loaded.map((e) => e.id), ['e', 'copy']);
    for (final e in loaded) {
      expect(e.type, EffectFilterType.monitor);
      expect(
        [e.startFrame, e.endFrame, e.param1, e.param2, e.param3, e.param4],
        [2, 9, 81, 13, 64, 7],
      );
      expect(e.param5, 55);
    }
    expect(loaded.last.name, 'Copy');
  });
}
