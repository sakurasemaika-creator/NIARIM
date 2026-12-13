import 'dart:math' as math;
import 'dart:typed_data';

/// The kinds of the moving-noise effect filter (`param4` of
/// `EffectFilterType.animatedNoise`). [filmGrain] is the noise the filter
/// always drew, so effects saved before the kinds existed (param4 = 0) look
/// the same.
enum AnimatedNoiseKind {
  /// Film grain: soft grey grains that change every frame.
  filmGrain,

  /// TV static: grey snow over the picture with a bright band rolling down.
  staticSnow,

  /// Coloured noise: red, green and blue grains of their own.
  colorNoise,

  /// Old film: dust specks, hairs, vertical scratches and a flickering
  /// brightness.
  oldFilm,

  /// Digital glitch: horizontal slices torn sideways with the colours split.
  glitch;

  static AnimatedNoiseKind fromParam(double value) =>
      values[_index(value, values.length)];
}

/// Noise variants offered for new timeline effects. The older film-grain and
/// coloured-noise values remain readable by [AnimatedNoiseKind.fromParam] so
/// projects saved before their retirement continue to render unchanged.
const List<AnimatedNoiseKind> kSelectableAnimatedNoiseKinds = [
  AnimatedNoiseKind.staticSnow,
  AnimatedNoiseKind.oldFilm,
  AnimatedNoiseKind.glitch,
];

/// What the falling-particles effect filter drops (`param5` of
/// `EffectFilterType.snow`).
enum FallingKind {
  snow,
  petals,
  confetti;

  static FallingKind fromParam(double value) =>
      values[_index(value, values.length)];
}

int _index(double value, int count) {
  if (!value.isFinite) return 0;
  final i = value.round();
  return i < 0 ? 0 : (i >= count ? count - 1 : i);
}

/// The moving effect filters of the timeline: more noise kinds, drifting fog,
/// falling snow/petals/confetti, floating sparkles and heat haze.
///
/// Every effect is decided by the frame index and the effect's seed alone
/// (no `Random()` per run), so the timeline preview, the preview isolate and
/// the export draw the same picture, and returning to a frame shows it the
/// same way. Particles keep their identity from frame to frame (each one is
/// worked out from its own index), so they move instead of jumping.
///
/// Sizes and speeds are measured against the short side of the frame
/// (1080 px = 1), so a work looks the same at any canvas size.
///
/// The pixels are premultiplied RGBA; every result keeps each colour channel
/// at or below its alpha.
class MotionEffects {
  const MotionEffects._();

  // ── Hashing ──────────────────────────────────────────────────────────

  /// A 32-bit integer hash (lowbias32).
  @pragma('vm:prefer-inline')
  static int _hash(int x) {
    x &= 0xffffffff;
    x ^= x >> 16;
    x = (x * 0x7feb352d) & 0xffffffff;
    x ^= x >> 15;
    x = (x * 0x846ca68b) & 0xffffffff;
    x ^= x >> 16;
    return x;
  }

  @pragma('vm:prefer-inline')
  static int _hash3(int a, int b, int c) =>
      _hash((a * 0x9E3779B1) ^ _hash((b * 0x85EBCA77) ^ _hash(c)));

  /// [h] in 0 (inclusive) to 1 (exclusive).
  @pragma('vm:prefer-inline')
  static double _unit(int h) => h * (1 / 4294967296.0);

  @pragma('vm:prefer-inline')
  static double _smooth(double edge0, double edge1, double x) {
    var t = (x - edge0) / (edge1 - edge0);
    t = t < 0 ? 0.0 : (t > 1 ? 1.0 : t);
    return t * t * (3 - 2 * t);
  }

  @pragma('vm:prefer-inline')
  static int _byte(double v) {
    final i = (v + 0.5).toInt();
    return i < 0 ? 0 : (i > 255 ? 255 : i);
  }

  /// The random value of a lattice point (one hash).
  @pragma('vm:prefer-inline')
  static int _lattice(int x, int y, int seed) =>
      _hash((x * 0x8da6b343) ^ (y * 0xd8163841) ^ seed);

  /// Smooth value noise in 0..1 with a lattice of 1.
  static double _valueNoise(double x, double y, int seed) {
    final xf = x.floorToDouble();
    final yf = y.floorToDouble();
    final xi = xf.toInt();
    final yi = yf.toInt();
    final fx = x - xf;
    final fy = y - yf;
    final sx = fx * fx * (3 - 2 * fx);
    final sy = fy * fy * (3 - 2 * fy);
    final a = _unit(_lattice(xi, yi, seed));
    final b = _unit(_lattice(xi + 1, yi, seed));
    final c = _unit(_lattice(xi, yi + 1, seed));
    final d = _unit(_lattice(xi + 1, yi + 1, seed));
    final top = a + (b - a) * sx;
    final bottom = c + (d - c) * sx;
    return top + (bottom - top) * sy;
  }

  /// Three octaves of [_valueNoise], 0..1 (mostly 0.25..0.75).
  static double _fbm(double x, double y, int seed) =>
      _valueNoise(x, y, seed) * 0.57 +
      _valueNoise(x * 2.03 + 17.1, y * 2.03 + 3.7, seed + 1) * 0.29 +
      _valueNoise(x * 4.07 + 5.3, y * 4.07 + 29.9, seed + 2) * 0.14;

  /// The short side of the frame against 1080 px.
  static double _unitOf(int width, int height) =>
      math.min(width, height) / 1080.0;

  // ── A field worked out on a coarse grid ──────────────────────────────

  /// The grid step for fields worked out coarsely and spread over the frame
  /// (fog, heat haze): about 8 px on a 1080 px short side.
  static int _cellOf(int width, int height) =>
      math.max(4, (math.min(width, height) / 135).round());

  // ── Noise kinds ──────────────────────────────────────────────────────

  /// The moving noise of [kind] (not [AnimatedNoiseKind.filmGrain], which
  /// `FilterEngine.applyAnimatedNoise` draws). [strength] and [amount] are
  /// 0..1, [size] is the grain size (1..8 px on a 1080 px short side).
  static Uint8List noise(
    Uint8List data,
    int width,
    int height,
    int frame, {
    required AnimatedNoiseKind kind,
    required double strength,
    required double amount,
    required int size,
    required int seed,
  }) {
    final out = Uint8List.fromList(data);
    if (width <= 0 || height <= 0 || data.length < width * height * 4) {
      return out;
    }
    final s = strength.clamp(0.0, 1.0);
    final amt = amount.clamp(0.0, 1.0);
    if (s <= 0) return out;
    final grain = size.clamp(1, 8);
    switch (kind) {
      case AnimatedNoiseKind.filmGrain:
        return out;
      case AnimatedNoiseKind.staticSnow:
        _staticSnow(out, width, height, frame, s, amt, grain, seed);
      case AnimatedNoiseKind.colorNoise:
        _colorNoise(out, width, height, frame, s, amt, grain, seed);
      case AnimatedNoiseKind.oldFilm:
        _oldFilm(out, width, height, frame, s, amt, grain, seed);
      case AnimatedNoiseKind.glitch:
        return _glitch(data, out, width, height, frame, s, amt, grain, seed);
    }
    return out;
  }

  /// TV static: each grain cell takes a grey of its own (more dark than
  /// light), mixed over the picture by [s]; a brighter band rolls down the
  /// screen and a few rows flash.
  static void _staticSnow(
    Uint8List out,
    int width,
    int height,
    int frame,
    double s,
    double amt,
    int grain,
    int seed,
  ) {
    final cell = math.max(1, (grain * _unitOf(width, height)).round());
    // The rolling band: its centre goes down the screen and comes round.
    final phase = _unit(_hash(seed ^ 0x2c1b3c6d));
    final bandCentre = ((frame * 0.045 + phase) % 1.0) * 1.4 - 0.2;
    const bandWidth = 0.1;
    final frameSeed = _hash3(frame, seed, 0x51ed270b);
    final threshold = (amt * 4294967296.0).toInt();
    final everyCell = amt >= 1;
    final cellOf = _cellIndexTable(width, cell);
    final columns = cellOf[width - 1] + 1;
    // The grey of each cell in the current row of cells (-1: no snow).
    final greys = Int32List(columns);
    for (var cy = 0, y0 = 0; y0 < height; cy++, y0 += cell) {
      final y1 = math.min(y0 + cell, height);
      final rowHash = _hash3(cy, frameSeed, 1);
      final rowFlash = _unit(rowHash) < 0.05 ? 0.35 : 0.0;
      final yn = (y0 + cell * 0.5) / height - bandCentre;
      final band = math.exp(-(yn * yn) / (bandWidth * bandWidth));
      final mix = math.min(1.0, s * 1.4 * (0.7 + 0.6 * band) + rowFlash * s);
      final lift = band * 40 + rowFlash * 60;
      final m = (mix * 256).round();
      if (m <= 0) continue;
      for (var cx = 0; cx < columns; cx++) {
        final h = _hash3(cx, cy, frameSeed);
        if (!everyCell && h >= threshold) {
          greys[cx] = -1;
          continue;
        }
        final l = _unit(_hash(h ^ 0x68e31da4));
        greys[cx] = _byte(math.min(255.0, _smooth(0.15, 0.85, l) * 255 + lift));
      }
      for (var y = y0; y < y1; y++) {
        var i = y * width * 4;
        for (var x = 0; x < width; x++, i += 4) {
          final grey = greys[cellOf[x]];
          if (grey < 0) continue;
          final a = out[i + 3];
          if (a == 0) continue;
          final target = a == 255 ? grey : (grey * a + 127) ~/ 255;
          final r = out[i];
          final g = out[i + 1];
          final b = out[i + 2];
          out[i] = r + (((target - r) * m) >> 8);
          out[i + 1] = g + (((target - g) * m) >> 8);
          out[i + 2] = b + (((target - b) * m) >> 8);
        }
      }
    }
  }

  /// The grain cell (of [cell] px) each column of a [width]-px row falls in.
  static Int32List _cellIndexTable(int width, int cell) {
    final table = Int32List(width);
    for (var x = 0; x < width; x++) {
      table[x] = x ~/ cell;
    }
    return table;
  }

  /// Coloured noise: red, green and blue move apart in each grain cell.
  static void _colorNoise(
    Uint8List out,
    int width,
    int height,
    int frame,
    double s,
    double amt,
    int grain,
    int seed,
  ) {
    final cell = math.max(1, (grain * _unitOf(width, height)).round());
    final frameSeed = _hash3(frame, seed, 0x3c6ef372);
    final threshold = (amt * 4294967296.0).toInt();
    final reach = s * 255 * 0.7;
    final everyCell = amt >= 1;
    final cellOf = _cellIndexTable(width, cell);
    final columns = cellOf[width - 1] + 1;
    final active = Uint8List(columns);
    final shifts = Int32List(columns * 3);
    for (var cy = 0, y0 = 0; y0 < height; cy++, y0 += cell) {
      final y1 = math.min(y0 + cell, height);
      for (var cx = 0; cx < columns; cx++) {
        final h = _hash3(cx, cy, frameSeed);
        if (!everyCell && h >= threshold) {
          active[cx] = 0;
          continue;
        }
        active[cx] = 1;
        final h1 = _hash(h ^ 0x1b873593);
        final h2 = _hash(h1 ^ 0x1b873593);
        final h3 = _hash(h2 ^ 0x1b873593);
        final h4 = _hash(h3 ^ 0x1b873593);
        // Two uniforms per channel make a softer, bell-like spread.
        shifts[cx * 3] = ((_unit(h1) + _unit(h2 >> 1 << 1) - 1) * reach)
            .round();
        shifts[cx * 3 + 1] = ((_unit(h3) + _unit(h1 ^ h4) - 1) * reach).round();
        shifts[cx * 3 + 2] = ((_unit(h4) + _unit(h2 ^ h3) - 1) * reach).round();
      }
      for (var y = y0; y < y1; y++) {
        var i = y * width * 4;
        for (var x = 0; x < width; x++, i += 4) {
          final cx = cellOf[x];
          if (active[cx] == 0) continue;
          final a = out[i + 3];
          if (a == 0) continue;
          final k = cx * 3;
          // The noise is scaled by the pixel's alpha (premultiplied).
          if (a == 255) {
            out[i] = _clampTo(out[i] + shifts[k], 255);
            out[i + 1] = _clampTo(out[i + 1] + shifts[k + 1], 255);
            out[i + 2] = _clampTo(out[i + 2] + shifts[k + 2], 255);
          } else {
            out[i] = _clampTo(out[i] + shifts[k] * a ~/ 255, a);
            out[i + 1] = _clampTo(out[i + 1] + shifts[k + 1] * a ~/ 255, a);
            out[i + 2] = _clampTo(out[i + 2] + shifts[k + 2] * a ~/ 255, a);
          }
        }
      }
    }
  }

  @pragma('vm:prefer-inline')
  static int _clampTo(int v, int top) => v < 0 ? 0 : (v > top ? top : v);

  /// Old film: the whole frame flickers a little and has a fine grain, dust
  /// specks and hairs fall on single frames, and vertical scratches run down
  /// the film for a few frames at a time.
  static void _oldFilm(
    Uint8List out,
    int width,
    int height,
    int frame,
    double s,
    double amt,
    int grain,
    int seed,
  ) {
    final u = _unitOf(width, height);
    final frameSeed = _hash3(frame, seed, 0x7a5c2f31);
    // How strongly the specks, hairs and scratches show (the default
    // strength already shows them clearly).
    final look = math.min(1.0, s * 2.5);
    // Flicker and grain over the whole frame.
    final flicker = 1 + (_unit(_hash(frameSeed ^ 9)) - 0.5) * 0.22 * s;
    final grainReach = (22 * s).round();
    final scale = (flicker * 256).round();
    for (var y = 0; y < height; y++) {
      // A xorshift run per row: cheap, and the same for the same frame.
      var state = _hash3(y, frameSeed, 0x13) | 1;
      var i = y * width * 4;
      for (var x = 0; x < width; x++, i += 4) {
        state ^= (state << 13) & 0xffffffff;
        state ^= state >> 17;
        state ^= (state << 5) & 0xffffffff;
        final a = out[i + 3];
        if (a == 0) continue;
        var g = (((state & 0xff) - 128) * grainReach) >> 8;
        if (a != 255) g = g * a ~/ 255;
        out[i] = _clampTo(((out[i] * scale) >> 8) + g, a);
        out[i + 1] = _clampTo(((out[i + 1] * scale) >> 8) + g, a);
        out[i + 2] = _clampTo(((out[i + 2] * scale) >> 8) + g, a);
      }
    }

    final aspect =
        width *
        height /
        (math.min(width, height) * 1.0) /
        math.min(width, height);
    // Dust: blobs of two discs, mostly dark, on this frame only.
    final dust = (amt * 60 * look * aspect).round();
    for (var k = 0; k < dust; k++) {
      final h = _hash3(k, frameSeed, 0x11);
      final cx = _unit(h) * width;
      final cy = _unit(_hash(h ^ 1)) * height;
      final r0 = _unit(_hash(h ^ 2));
      final radius = (0.6 + 2.4 * r0 * r0) * grain * u + 0.5;
      final dark = _unit(_hash(h ^ 3)) < 0.75;
      final opacity = (0.55 + 0.4 * _unit(_hash(h ^ 4))) * look;
      final ox = (_unit(_hash(h ^ 5)) - 0.5) * radius * 1.6;
      final oy = (_unit(_hash(h ^ 6)) - 0.5) * radius * 1.6;
      _speck(out, width, height, cx, cy, radius, opacity, dark);
      _speck(out, width, height, cx + ox, cy + oy, radius * 0.7, opacity, dark);
    }
    // Hairs: a thin dark curve now and then.
    final hairChance = amt * 1.5 * look;
    final hairs =
        hairChance.floor() +
        (_unit(_hash(frameSeed ^ 0x48)) < hairChance - hairChance.floor()
            ? 1
            : 0);
    for (var k = 0; k < hairs; k++) {
      final h = _hash3(k, frameSeed, 0x4a);
      final x0 = _unit(h) * width;
      final y0 = _unit(_hash(h ^ 1)) * height;
      final length = (40 + 80 * _unit(_hash(h ^ 2))) * u;
      final angle = _unit(_hash(h ^ 3)) * math.pi * 2;
      final bend = (_unit(_hash(h ^ 4)) - 0.5) * length * 0.8;
      final x2 = x0 + math.cos(angle) * length;
      final y2 = y0 + math.sin(angle) * length;
      final mx = (x0 + x2) / 2 - math.sin(angle) * bend;
      final my = (y0 + y2) / 2 + math.cos(angle) * bend;
      final steps = math.max(2, (length * 2).round());
      final radius = math.max(0.55, 0.65 * u);
      final opacity = 0.7 * look;
      for (var t = 0; t <= steps; t++) {
        final f = t / steps;
        final g = 1 - f;
        final px = g * g * x0 + 2 * g * f * mx + f * f * x2;
        final py = g * g * y0 + 2 * g * f * my + f * f * y2;
        _speck(out, width, height, px, py, radius, opacity * 0.35, true);
      }
    }
    // Scratches: up to three, each staying for 7 frames, jittering sideways.
    for (var k = 0; k < 3; k++) {
      final segment = (frame + k * 3) ~/ 7;
      final h = _hash3(segment, k, seed ^ 0x5c);
      if (_unit(h) >= amt * 0.9) continue;
      final jitter = (_unit(_hash3(frame, k, seed ^ 0x5d)) - 0.5) * 3 * u;
      final cx = _unit(_hash(h ^ 1)) * width + jitter;
      final half = (0.4 + 0.6 * _unit(_hash(h ^ 2))) * math.max(0.6, u);
      final light = _unit(_hash(h ^ 3)) < 0.6;
      final wave = _unit(_hash(h ^ 4)) * math.pi * 2;
      final x0 = math.max(0, (cx - half - 1).floor());
      final x1 = math.min(width - 1, (cx + half + 1).ceil());
      for (var y = 0; y < height; y++) {
        final along =
            0.45 + 0.35 * math.sin(y * 0.011 / math.max(u, 0.2) + wave);
        final o = along * look * 0.9;
        for (var x = x0; x <= x1; x++) {
          final cover = (half + 0.5 - (x + 0.5 - cx).abs()).clamp(0.0, 1.0);
          if (cover <= 0) continue;
          _shade(out, (y * width + x) * 4, cover * o, !light);
        }
      }
    }
  }

  /// An anti-aliased round speck: darkens ([dark]) or lightens the picture.
  static void _speck(
    Uint8List out,
    int width,
    int height,
    double cx,
    double cy,
    double radius,
    double opacity,
    bool dark,
  ) {
    final x0 = math.max(0, (cx - radius - 1).floor());
    final x1 = math.min(width - 1, (cx + radius + 1).ceil());
    final y0 = math.max(0, (cy - radius - 1).floor());
    final y1 = math.min(height - 1, (cy + radius + 1).ceil());
    for (var y = y0; y <= y1; y++) {
      final dy = y + 0.5 - cy;
      for (var x = x0; x <= x1; x++) {
        final dx = x + 0.5 - cx;
        final d = math.sqrt(dx * dx + dy * dy);
        final cover = radius + 0.5 - d;
        if (cover <= 0) continue;
        _shade(
          out,
          (y * width + x) * 4,
          (cover > 1 ? 1 : cover) * opacity,
          dark,
        );
      }
    }
  }

  /// Moves the pixel at [i] towards black ([dark]) or towards white (its own
  /// alpha, premultiplied) by [o] (0..1). Transparent pixels stay.
  @pragma('vm:prefer-inline')
  static void _shade(Uint8List out, int i, double o, bool dark) {
    final a = out[i + 3];
    if (a == 0 || o <= 0) return;
    final m = (o * 256).round();
    for (var c = 0; c < 3; c++) {
      final v = out[i + c];
      out[i + c] = dark ? v - ((v * m) >> 8) : v + (((a - v) * m) >> 8);
    }
  }

  /// Digital glitch: on most frames a few horizontal slices are torn sideways
  /// with red and blue pulled apart, and a block or two is copied out of
  /// place in a tinted colour.
  static Uint8List _glitch(
    Uint8List src,
    Uint8List out,
    int width,
    int height,
    int frame,
    double s,
    double amt,
    int grain,
    int seed,
  ) {
    final u = _unitOf(width, height);
    final frameSeed = _hash3(frame, seed, 0x2b1d9a77);
    // Some frames are calm: the more there is, the fewer of them.
    if (_unit(frameSeed) >= 0.45 + 0.5 * amt) return out;
    final burst = 0.45 + 0.55 * _unit(_hash(frameSeed ^ 1));
    final slices = 2 + (amt * 8 * _unit(_hash(frameSeed ^ 2))).round();
    final push = math.min(1.0, s * 2);
    for (var k = 0; k < slices; k++) {
      final h = _hash3(k, frameSeed, 0x31);
      final y0 = (_unit(h) * height).floor();
      final rows = math.max(
        1,
        (grain * u * (4 + 22 * _unit(_hash(h ^ 1)))).round(),
      );
      final shift =
          ((_unit(_hash(h ^ 2)) * 2 - 1) * push * burst * 0.16 * width).round();
      final split = (push * burst * 0.014 * width * _unit(_hash(h ^ 3)))
          .round();
      final y1 = math.min(height, y0 + rows);
      for (var y = y0; y < y1; y++) {
        final row = y * width;
        for (var x = 0; x < width; x++) {
          final sx = _clampTo(x - shift, width - 1);
          final o = (row + x) * 4;
          final si = (row + sx) * 4;
          final a = src[si + 3];
          final r = src[(row + _clampTo(sx + split, width - 1)) * 4];
          final b = src[(row + _clampTo(sx - split, width - 1)) * 4 + 2];
          out[o] = r > a ? a : r;
          out[o + 1] = src[si + 1];
          out[o + 2] = b > a ? a : b;
          out[o + 3] = a;
        }
      }
    }
    // Blocks copied out of place with one channel pushed up.
    final blocks = (amt * 3 * burst * _unit(_hash(frameSeed ^ 4)) + 0.5)
        .floor();
    for (var k = 0; k < blocks; k++) {
      final h = _hash3(k, frameSeed, 0x47);
      final bw = math.max(
        2,
        (grain * u * (14 + 40 * _unit(_hash(h ^ 1)))).round(),
      );
      final bh = math.max(
        2,
        (grain * u * (5 + 14 * _unit(_hash(h ^ 2)))).round(),
      );
      final bx = (_unit(h) * math.max(1, width - bw)).floor();
      final by = (_unit(_hash(h ^ 3)) * math.max(1, height - bh)).floor();
      final dx = ((_unit(_hash(h ^ 4)) * 2 - 1) * width * 0.08 * push).round();
      final dy = ((_unit(_hash(h ^ 5)) * 2 - 1) * height * 0.04 * push).round();
      final channel = _hash(h ^ 6) % 3;
      for (var y = by; y < math.min(height, by + bh); y++) {
        final sy = _clampTo(y + dy, height - 1);
        for (var x = bx; x < math.min(width, bx + bw); x++) {
          final sx = _clampTo(x + dx, width - 1);
          final si = (sy * width + sx) * 4;
          final o = (y * width + x) * 4;
          final a = src[si + 3];
          out[o] = src[si];
          out[o + 1] = src[si + 1];
          out[o + 2] = src[si + 2];
          out[o + 3] = a;
          final v = out[o + channel];
          out[o + channel] = v + (((a - v) * 150) >> 8);
        }
      }
    }
    return out;
  }

  // ── Fog ──────────────────────────────────────────────────────────────

  /// Drifting fog in [color] (ARGB, its alpha ignored). [density], [speed],
  /// [size] and [ground] are 0..100: how much fog, how fast it drifts, how
  /// large its billows are, and how much more of it lies low in the frame.
  /// [direction] is where it drifts to, in degrees (0 = right, 90 = down).
  ///
  /// Two layers of soft cloud noise drift at different speeds and slightly
  /// different headings, so the fog changes shape while it flows. The fog's
  /// cover is worked out on a coarse grid (about 8 px) and spread smoothly
  /// over the frame, then laid over the picture (also over transparent
  /// pixels, which it makes partly opaque).
  static Uint8List fog(
    Uint8List data,
    int width,
    int height,
    int frame, {
    required double density,
    required double speed,
    required double size,
    required double direction,
    required double ground,
    required int color,
    required int seed,
  }) {
    final out = Uint8List.fromList(data);
    if (width <= 0 || height <= 0 || data.length < width * height * 4) {
      return out;
    }
    final cover = (density / 100).clamp(0.0, 1.0);
    if (cover <= 0) return out;
    final short = math.min(width, height).toDouble();
    final cell = _cellOf(width, height);
    final gw = width ~/ cell + 2;
    final gh = height ~/ cell + 2;
    final feature = short * (0.18 + 0.9 * (size / 100).clamp(0.0, 1.0));
    final v = short * 0.014 * (speed / 100).clamp(0.0, 1.0);
    final theta = direction * math.pi / 180;
    final t = frame.toDouble();
    final ax = -math.cos(theta) * v * t;
    final ay = -math.sin(theta) * v * t;
    final theta2 = theta + 0.45;
    final bx = -math.cos(theta2) * v * 1.7 * t;
    final by = -math.sin(theta2) * v * 1.7 * t;
    final invA = 1 / feature;
    final invB = 2 / feature;
    // Layer B is turned by 30° so the two lattices never line up.
    const cosB = 0.8660254037844387;
    const sinB = 0.5;
    final low = (ground / 100).clamp(0.0, 1.0);
    final base = cover * 0.3;
    final t0 = 0.62 - 0.34 * cover;
    final gain = 0.3 + 0.62 * cover;
    final seedA = seed & 0x7fffffff;
    final seedB = (seed ^ 0x5bd1e995) & 0x7fffffff;

    final grid = Float64List(gw * gh);
    for (var j = 0; j < gh; j++) {
      final py = (j * cell).toDouble();
      final yn = (py / height).clamp(0.0, 1.0);
      final weight = (1 - low) + low * (0.12 + 0.88 * math.pow(yn, 1.3));
      for (var i = 0; i < gw; i++) {
        final px = (i * cell).toDouble();
        final a = _fbm((px + ax) * invA, (py + ay) * invA, seedA);
        final qx = (px + bx) * invB;
        final qy = (py + by) * invB;
        final b = _fbm(qx * cosB - qy * sinB, qx * sinB + qy * cosB, seedB);
        final n = 0.62 * a + 0.38 * b;
        final wisp = _smooth(t0, t0 + 0.3, n);
        var alpha = (base + wisp * gain) * weight;
        if (alpha > 0.96) alpha = 0.96;
        grid[j * gw + i] = alpha * 255;
      }
    }

    final fr = (color >> 16) & 0xff;
    final fg = (color >> 8) & 0xff;
    final fb = color & 0xff;
    // Spread the grid over the frame (bilinear) and lay the fog over the
    // picture, row by row.
    final columns = Int32List(width);
    final fractions = Float64List(width);
    for (var x = 0; x < width; x++) {
      columns[x] = x ~/ cell;
      fractions[x] = (x % cell) / cell;
    }
    final row = Float64List(gw);
    for (var y = 0; y < height; y++) {
      final j = y ~/ cell;
      final fy = (y % cell) / cell;
      final top = j * gw;
      final bottom = top + gw;
      var any = false;
      for (var i = 0; i < gw; i++) {
        final value = grid[top + i] + (grid[bottom + i] - grid[top + i]) * fy;
        row[i] = value;
        if (value >= 0.5) any = true;
      }
      if (!any) continue;
      var o = y * width * 4;
      for (var x = 0; x < width; x++, o += 4) {
        final ci = columns[x];
        final left = row[ci];
        final ai = (left + (row[ci + 1] - left) * fractions[x] + 0.5).toInt();
        if (ai <= 0) continue;
        final inv = 255 - ai;
        out[o] = (fr * ai + out[o] * inv + 127) ~/ 255;
        out[o + 1] = (fg * ai + out[o + 1] * inv + 127) ~/ 255;
        out[o + 2] = (fb * ai + out[o + 2] * inv + 127) ~/ 255;
        out[o + 3] = (255 * ai + out[o + 3] * inv + 127) ~/ 255;
      }
    }
    return out;
  }

  // ── Falling snow, petals and confetti ────────────────────────────────

  /// Snow, petals or confetti falling through the frame. [amount] is 1..20
  /// (how many), [speed] 1..40, [size] 1..10, [windDeg] -60..60 (0 = straight
  /// down). [color] (ARGB) colours snow and petals; confetti takes its own
  /// colours. Each piece has a depth: nearer pieces are larger, faster and
  /// more opaque. Snow sways gently, petals sway wider while they turn over,
  /// confetti spins.
  static Uint8List falling(
    Uint8List data,
    int width,
    int height,
    int frame, {
    required FallingKind kind,
    required double amount,
    required double speed,
    required double size,
    required double windDeg,
    required int color,
    required int seed,
  }) {
    final out = Uint8List.fromList(data);
    if (width <= 0 || height <= 0 || data.length < width * height * 4) {
      return out;
    }
    final u = _unitOf(width, height);
    final short = math.min(width, height).toDouble();
    final area = width * height / (short * short);
    final perAmount = switch (kind) {
      FallingKind.snow => 22.0,
      FallingKind.petals => 9.0,
      FallingKind.confetti => 14.0,
    };
    final count = math.max(
      1,
      (amount.clamp(1.0, 20.0) * perAmount * area).round(),
    );
    final sizeScale = switch (kind) {
      FallingKind.snow => 1.25,
      FallingKind.petals => 3.2,
      FallingKind.confetti => 2.4,
    };
    final fall = switch (kind) {
      FallingKind.snow => 0.55,
      FallingKind.petals => 0.6,
      FallingKind.confetti => 0.8,
    };
    final swayBase = switch (kind) {
      FallingKind.snow => 6.0,
      FallingKind.petals => 22.0,
      FallingKind.confetti => 10.0,
    };
    final wind = math.tan(windDeg.clamp(-60.0, 60.0) * math.pi / 180);
    final sp = speed.clamp(1.0, 40.0);
    final sz = size.clamp(1.0, 10.0);
    final t = frame.toDouble();
    final cr = (color >> 16) & 0xff;
    final cg = (color >> 8) & 0xff;
    final cb = color & 0xff;
    const confettiColours = [
      0xFFFF5C7A,
      0xFFFFC94A,
      0xFF4FC3F7,
      0xFF7BD88F,
      0xFFFF9248,
      0xFFB388FF,
      0xFFFFFFFF,
    ];

    for (var k = 0; k < count; k++) {
      final h = _hash3(k, seed, 0x6f);
      final z = 0.35 + 0.65 * _unit(h);
      final radius = sz * u * (0.55 + 0.75 * z) * sizeScale;
      final swayAmp = swayBase * u * (0.5 + 0.5 * z);
      final margin = radius * 3 + swayAmp + 4;
      final spanW = width + margin * 2;
      final spanH = height + margin * 2;
      final vy = sp * u * (0.3 + 0.7 * z) * fall;
      final vx = vy * wind;
      final swayFreq = 0.05 + 0.08 * _unit(_hash(h ^ 3));
      final phase = _unit(_hash(h ^ 4)) * math.pi * 2;
      final y = (_unit(_hash(h ^ 1)) * spanH + vy * t) % spanH - margin;
      final x =
          (_unit(_hash(h ^ 2)) * spanW +
                  vx * t +
                  swayAmp * math.sin(phase + swayFreq * t)) %
              spanW -
          margin;
      switch (kind) {
        case FallingKind.snow:
          final soft = 0.6 + radius * 0.35;
          final opacity = 0.55 + 0.4 * z;
          final reach = radius + soft;
          _stamp(
            out,
            width,
            height,
            x,
            y,
            reach,
            (dx, dy) {
              final d = math.sqrt(dx * dx + dy * dy);
              return _smooth(radius + soft * 0.5, radius - soft * 0.5, d) *
                  opacity;
            },
            cr,
            cg,
            cb,
          );
        case FallingKind.petals:
        case FallingKind.confetti:
          final petal = kind == FallingKind.petals;
          final spin =
              (petal ? 0.03 : 0.08) +
              (petal ? 0.07 : 0.14) * _unit(_hash(h ^ 5));
          final turn = _unit(_hash(h ^ 6)) < 0.5 ? -spin : spin;
          final angle = _unit(_hash(h ^ 7)) * math.pi * 2 + turn * t;
          final flipRate = 0.04 + 0.08 * _unit(_hash(h ^ 8));
          final flip =
              (petal ? 0.4 : 0.3) +
              (petal ? 0.6 : 0.7) *
                  math
                      .cos(_unit(_hash(h ^ 9)) * math.pi * 2 + flipRate * t)
                      .abs();
          final rx = radius * (petal ? 1.0 : 0.9);
          final ry = radius * (petal ? 0.66 : 0.5) * flip;
          final ca = math.cos(angle);
          final sa = math.sin(angle);
          int r, g, b;
          if (petal) {
            // A little lighter or darker than the chosen colour.
            final shade = (_unit(_hash(h ^ 10)) - 0.35) * 0.35;
            r = _byte(shade >= 0 ? cr + (255 - cr) * shade : cr * (1 + shade));
            g = _byte(shade >= 0 ? cg + (255 - cg) * shade : cg * (1 + shade));
            b = _byte(shade >= 0 ? cb + (255 - cb) * shade : cb * (1 + shade));
          } else {
            final c = confettiColours[_hash(h ^ 10) % confettiColours.length];
            r = (c >> 16) & 0xff;
            g = (c >> 8) & 0xff;
            b = c & 0xff;
          }
          final opacity = 0.75 + 0.22 * z;
          final minor = math.max(0.3, math.min(rx, ry));
          _stamp(
            out,
            width,
            height,
            x,
            y,
            math.max(rx, ry) + 1.5,
            (dx, dy) {
              final lx = dx * ca + dy * sa;
              final ly = -dx * sa + dy * ca;
              double edge;
              if (petal) {
                // An egg shape, pointed towards +x.
                final bend = lx > 0 ? 1 + lx / rx * 0.35 : 1.0;
                final nx = lx / rx;
                final ny = ly * bend / ry;
                edge = (math.sqrt(nx * nx + ny * ny) - 1) * minor;
              } else {
                edge = math.max(lx.abs() - rx, ly.abs() - ry);
              }
              final c = 0.5 - edge;
              return (c <= 0 ? 0.0 : (c >= 1 ? 1.0 : c)) * opacity;
            },
            r,
            g,
            b,
          );
      }
    }
    return out;
  }

  /// Lays colour ([r], [g], [b]) over the pixels within [reach] of
  /// ([cx], [cy]) with the cover [coverAt] gives for each pixel's offset.
  static void _stamp(
    Uint8List out,
    int width,
    int height,
    double cx,
    double cy,
    double reach,
    double Function(double dx, double dy) coverAt,
    int r,
    int g,
    int b,
  ) {
    final x0 = math.max(0, (cx - reach).floor());
    final x1 = math.min(width - 1, (cx + reach).ceil());
    final y0 = math.max(0, (cy - reach).floor());
    final y1 = math.min(height - 1, (cy + reach).ceil());
    if (x0 > x1 || y0 > y1) return;
    for (var y = y0; y <= y1; y++) {
      final dy = y + 0.5 - cy;
      var i = (y * width + x0) * 4;
      for (var x = x0; x <= x1; x++, i += 4) {
        final cover = coverAt(x + 0.5 - cx, dy);
        if (cover <= 0.002) continue;
        final ai = (cover * 255 + 0.5).toInt();
        if (ai <= 0) continue;
        final inv = 255 - ai;
        out[i] = (r * ai + out[i] * inv + 127) ~/ 255;
        out[i + 1] = (g * ai + out[i + 1] * inv + 127) ~/ 255;
        out[i + 2] = (b * ai + out[i + 2] * inv + 127) ~/ 255;
        out[i + 3] = (255 * ai + out[i + 3] * inv + 127) ~/ 255;
      }
    }
  }

  // ── Sparkles ─────────────────────────────────────────────────────────

  /// Points of light floating up and twinkling (fireflies, dust in light,
  /// magic). [amount] is 1..20, [speed] 0..100 (how fast they rise and
  /// wander), [size] 1..20, [twinkle] 0..100 (how much they brighten and
  /// fade). [color] (ARGB) is the light's colour. The light is added like a
  /// screen blend, so it brightens what is under it; near points also get a
  /// faint four-pointed glint.
  static Uint8List sparkle(
    Uint8List data,
    int width,
    int height,
    int frame, {
    required double amount,
    required double speed,
    required double size,
    required double twinkle,
    required int color,
    required int seed,
  }) {
    final out = Uint8List.fromList(data);
    if (width <= 0 || height <= 0 || data.length < width * height * 4) {
      return out;
    }
    final u = _unitOf(width, height);
    final short = math.min(width, height).toDouble();
    final area = width * height / (short * short);
    final count = math.max(1, (amount.clamp(1.0, 20.0) * 7 * area).round());
    final rise = (speed / 100).clamp(0.0, 1.0);
    final tw = (twinkle / 100).clamp(0.0, 1.0);
    final sz = size.clamp(1.0, 20.0);
    final t = frame.toDouble();
    final cr = (color >> 16) & 0xff;
    final cg = (color >> 8) & 0xff;
    final cb = color & 0xff;
    for (var k = 0; k < count; k++) {
      final h = _hash3(k, seed, 0x73);
      final z = 0.4 + 0.6 * _unit(h);
      final core = math.max(0.7, sz * u * 0.7 * (0.5 + 0.7 * z));
      final halo = core * 4.5;
      final glint = z > 0.72;
      final reach = glint ? halo * 1.7 : halo;
      final wander = 18 * u * z * (0.4 + rise);
      final margin = reach + wander + 4;
      final spanW = width + margin * 2;
      final spanH = height + margin * 2;
      final vy = -rise * u * 4 * (0.4 + 0.6 * z);
      final fw = (0.03 + 0.05 * _unit(_hash(h ^ 3))) * (0.4 + rise);
      final p1 = _unit(_hash(h ^ 4)) * math.pi * 2;
      final p2 = _unit(_hash(h ^ 5)) * math.pi * 2;
      final ft = 0.15 + 0.35 * _unit(_hash(h ^ 6));
      final x =
          (_unit(_hash(h ^ 1)) * spanW + wander * math.sin(t * fw + p1)) %
              spanW -
          margin;
      final y =
          (_unit(_hash(h ^ 2)) * spanH +
                  vy * t +
                  wander * 0.6 * math.cos(t * fw * 0.7 + p2)) %
              spanH -
          margin;
      final wave = 0.5 + 0.5 * math.sin(t * ft + p2 * 1.3);
      final bright = (1 - tw) + tw * wave * wave;
      if (bright < 0.02) continue;
      final x0 = math.max(0, (x - reach).floor());
      final x1 = math.min(width - 1, (x + reach).ceil());
      final y0 = math.max(0, (y - reach).floor());
      final y1 = math.min(height - 1, (y + reach).ceil());
      final haloScale = 4.5 / (halo * halo);
      final glintWidth = core * 0.35;
      final glintLength = halo * 1.7;
      for (var py = y0; py <= y1; py++) {
        final dy = py + 0.5 - y;
        var i = (py * width + x0) * 4;
        for (var px = x0; px <= x1; px++, i += 4) {
          final dx = px + 0.5 - x;
          final d2 = dx * dx + dy * dy;
          final d = math.sqrt(d2);
          var light =
              _smooth(core, core * 0.35, d) + math.exp(-d2 * haloScale) * 0.75;
          if (glint) {
            final ax = dx.abs();
            final ay = dy.abs();
            final h1 = ax < glintLength
                ? math.exp(-(ay * ay) / (glintWidth * glintWidth)) *
                      (1 - ax / glintLength)
                : 0.0;
            final v1 = ay < glintLength
                ? math.exp(-(ax * ax) / (glintWidth * glintWidth)) *
                      (1 - ay / glintLength)
                : 0.0;
            light += (h1 + v1) * 0.5;
          }
          light *= bright;
          if (light > 1) light = 1;
          if (light < 0.004) continue;
          // Screen in premultiplied colour: s + d - s·d.
          final sa = light * 255;
          final s0 = cr * light;
          final s1 = cg * light;
          final s2 = cb * light;
          final d0 = out[i];
          final d1 = out[i + 1];
          final dd2 = out[i + 2];
          final da = out[i + 3];
          out[i] = _byte(s0 + d0 - s0 * d0 / 255);
          out[i + 1] = _byte(s1 + d1 - s1 * d1 / 255);
          out[i + 2] = _byte(s2 + dd2 - s2 * dd2 / 255);
          out[i + 3] = _byte(sa + da - sa * da / 255);
        }
      }
    }
    return out;
  }

  // ── Custom scatter ───────────────────────────────────────────────────

  /// The user's own picture scattered over the frame: [count] copies
  /// (density 1 is exactly one) travelling in [directionDeg] with each
  /// copy's speed and heading straying by [randomness], wandering sideways
  /// by [sway], pulled by [gravity] and [wind], spinning, twinkling
  /// (明滅) and optionally living for [lifetime] frames before fading out
  /// and starting again inside the spawning area.
  ///
  /// [sprite] is premultiplied RGBA of [spriteWidth]×[spriteHeight], or
  /// null for the built-in star drawn in [color]. Everything is decided by
  /// [frame] (frames since the effect started) and [seed] alone, so the
  /// preview and the export draw the same picture. The copy count is
  /// capped and each copy is stamped with bilinear sampling only over its
  /// own box, keeping low-end devices in mind.
  static Uint8List customScatter(
    Uint8List data,
    int width,
    int height,
    int frame, {
    required Uint8List? sprite,
    required int spriteWidth,
    required int spriteHeight,
    required int color,
    required int seed,
    required double density,
    required double speed,
    required double randomness,
    required double twinkle,
    required double twinkleSpeed,
    required double sway,
    required double directionDeg,
    required double size,
    required double sizeVariation,
    required double rotationDeg,
    required double rotationSpeed,
    required double opacity,
    required double areaWidth,
    required double areaHeight,
    required double areaCenterX,
    required double areaCenterY,
    required double lifetime,
    required double gravity,
    required double wind,
    required double hueShift,
    required double colorVariation,
    required bool flipRandom,
    required bool blendAdd,
  }) {
    final out = Uint8List.fromList(data);
    if (width <= 0 || height <= 0 || data.length < width * height * 4) {
      return out;
    }
    // Clamp before rounding: a huge or infinite density (a hand-edited
    // file) must not overflow the round.
    final count = (density.isFinite ? density : 1).clamp(1, 200).round();
    final u = _unitOf(width, height);
    final short = math.min(width, height).toDouble();
    final baseSize = short * size.clamp(0.5, 60.0) / 100;
    final rand = (randomness / 100).clamp(0.0, 1.0);
    final tw = (twinkle / 100).clamp(0.0, 1.0);
    final twRate = 0.02 + 0.5 * (twinkleSpeed / 100).clamp(0.0, 1.0);
    final swayAmp = sway.clamp(0.0, 100.0) / 100 * short * 0.08;
    final dirRad = directionDeg * math.pi / 180;
    final baseVx = math.cos(dirRad);
    final baseVy = math.sin(dirRad);
    final travel = speed.clamp(0.0, 100.0) / 100 * short * 0.012;
    final grav = gravity.clamp(-100.0, 100.0) / 100 * u * 0.06;
    final windAcc = wind.clamp(-100.0, 100.0) / 100 * u * 0.06;
    final areaW = width * areaWidth.clamp(1.0, 200.0) / 100;
    final areaH = height * areaHeight.clamp(1.0, 200.0) / 100;
    final areaX = width * areaCenterX.clamp(-50.0, 150.0) / 100 - areaW / 2;
    final areaY = height * areaCenterY.clamp(-50.0, 150.0) / 100 - areaH / 2;
    final life = (lifetime.isFinite ? lifetime : 0).clamp(0, 600).round();
    final t = frame.toDouble();
    final cr = (color >> 16) & 0xff;
    final cg = (color >> 8) & 0xff;
    final cb = color & 0xff;
    final aspect = sprite != null && spriteHeight > 0
        ? spriteWidth / spriteHeight
        : 1.0;

    for (var k = 0; k < count; k++) {
      final h = _hash3(k, seed, 0x5ca7);
      double rnd(int salt) => _unit(_hash(h ^ salt));
      // Age inside this copy's own lifetime cycle (staggered starts).
      final cycle = life > 0 ? life.toDouble() : 0.0;
      final age = cycle > 0 ? (t + rnd(21) * cycle) % cycle : t;
      final lifeFade = cycle > 0
          ? _smooth(0, cycle * 0.15, age) * _smooth(cycle, cycle * 0.8, age)
          : 1.0;
      if (lifeFade <= 0.003) continue;
      // Heading and speed stray by the randomness setting.
      final heading = dirRad + (rnd(1) - 0.5) * 2 * rand * math.pi;
      final speedMul = 1 + (rnd(2) - 0.5) * 2 * rand * 0.9;
      final vx = math.cos(heading) * travel * speedMul;
      final vy = math.sin(heading) * travel * speedMul;
      // Spawn inside the area; without a lifetime copies wrap around the
      // area (plus a margin) so the density stays constant.
      final margin = baseSize;
      final spanW = areaW + margin * 2;
      final spanH = areaH + margin * 2;
      double px, py;
      if (cycle > 0) {
        // Each cycle spawns at a fresh place (cycle number in the hash).
        final cycleIndex = ((t + rnd(21) * cycle) / cycle).floor();
        final ch = _hash3(k, seed ^ cycleIndex, 0x5ca8);
        px = areaX + _unit(_hash(ch ^ 1)) * areaW;
        py = areaY + _unit(_hash(ch ^ 2)) * areaH;
        px += vx * age + 0.5 * windAcc * age * age;
        py += vy * age + 0.5 * grav * age * age;
      } else {
        px =
            areaX -
            margin +
            (rnd(3) * spanW + vx * t + 0.5 * windAcc * t * t) % spanW;
        py =
            areaY -
            margin +
            (rnd(4) * spanH + vy * t + 0.5 * grav * t * t) % spanH;
      }
      // ゆらぎ: wander across the direction of travel.
      final swayPhase = rnd(5) * math.pi * 2;
      final swayFreq = 0.03 + 0.09 * rnd(6);
      final swayOff = swayAmp * math.sin(swayPhase + swayFreq * t);
      px += -baseVy * swayOff;
      py += baseVx * swayOff;
      // Size, spin, twinkle.
      final sizeMul =
          1 +
          (rnd(7) - 0.5) * 2 * (sizeVariation.clamp(0.0, 100.0) / 100) * 0.8;
      final drawH = math.max(1.0, baseSize * sizeMul);
      final drawW = drawH * aspect;
      final angle =
          rotationDeg * math.pi / 180 +
          (rnd(8) - 0.5) * 2 * rand * math.pi +
          rotationSpeed.clamp(-100.0, 100.0) / 100 * 0.12 * t * (0.5 + rnd(9));
      final wave = 0.5 + 0.5 * math.sin(t * twRate + rnd(10) * math.pi * 2);
      final alphaMul =
          (opacity.clamp(0.0, 100.0) / 100) *
          ((1 - tw) + tw * wave * wave) *
          lifeFade;
      if (alphaMul <= 0.003) continue;
      final flip = flipRandom && rnd(11) < 0.5 ? -1.0 : 1.0;
      // Hue: a per-copy spread plus a slow turn over time.
      final hueTurns =
          (rnd(12) - 0.5) * (colorVariation.clamp(0.0, 100.0) / 100) +
          (hueShift.clamp(0.0, 100.0) / 100) * t / 240;
      final ca = math.cos(angle);
      final sa = math.sin(angle);
      final reach = math.sqrt(drawW * drawW + drawH * drawH) / 2 + 1;
      final x0 = math.max(0, (px - reach).floor());
      final x1 = math.min(width - 1, (px + reach).ceil());
      final y0 = math.max(0, (py - reach).floor());
      final y1 = math.min(height - 1, (py + reach).ceil());
      if (x0 > x1 || y0 > y1) continue;
      for (var y = y0; y <= y1; y++) {
        final dy = y + 0.5 - py;
        var i = (y * width + x0) * 4;
        for (var x = x0; x <= x1; x++, i += 4) {
          final dx = x + 0.5 - px;
          // Into the copy's own coordinates, -0.5..0.5 across it.
          final lx = (dx * ca + dy * sa) * flip / drawW;
          final ly = (-dx * sa + dy * ca) / drawH;
          if (lx < -0.5 || lx > 0.5 || ly < -0.5 || ly > 0.5) continue;
          int sr, sg, sb, sa255;
          if (sprite != null && spriteWidth > 0 && spriteHeight > 0) {
            final sx = (lx + 0.5) * (spriteWidth - 1);
            final sy = (ly + 0.5) * (spriteHeight - 1);
            final ix = sx.floor().clamp(0, spriteWidth - 1);
            final iy = sy.floor().clamp(0, spriteHeight - 1);
            final jx = math.min(spriteWidth - 1, ix + 1);
            final jy = math.min(spriteHeight - 1, iy + 1);
            final fx = sx - ix;
            final fy = sy - iy;
            int chan(int c) {
              final a = sprite[(iy * spriteWidth + ix) * 4 + c];
              final b = sprite[(iy * spriteWidth + jx) * 4 + c];
              final cc = sprite[(jy * spriteWidth + ix) * 4 + c];
              final d = sprite[(jy * spriteWidth + jx) * 4 + c];
              return ((a * (1 - fx) + b * fx) * (1 - fy) +
                      (cc * (1 - fx) + d * fx) * fy)
                  .round();
            }

            sr = chan(0);
            sg = chan(1);
            sb = chan(2);
            sa255 = chan(3);
          } else {
            // Built-in star in the effect colour.
            final cover = _starCover(lx * 2, ly * 2);
            if (cover <= 0) continue;
            sa255 = (cover * 255).round();
            sr = cr * sa255 ~/ 255;
            sg = cg * sa255 ~/ 255;
            sb = cb * sa255 ~/ 255;
          }
          if (sa255 <= 0) continue;
          if (hueTurns.abs() > 0.001) {
            final rotated = _rotateHue(sr, sg, sb, sa255, hueTurns);
            sr = rotated.$1;
            sg = rotated.$2;
            sb = rotated.$3;
          }
          final ai = (sa255 * alphaMul).round().clamp(0, 255);
          if (ai <= 0) continue;
          // Premultiplied source scaled by the copy's opacity.
          final pr = sr * alphaMul;
          final pg = sg * alphaMul;
          final pb = sb * alphaMul;
          if (blendAdd) {
            out[i] = _byte(out[i] + pr * (255 - out[i]) / 255);
            out[i + 1] = _byte(out[i + 1] + pg * (255 - out[i + 1]) / 255);
            out[i + 2] = _byte(out[i + 2] + pb * (255 - out[i + 2]) / 255);
            out[i + 3] = _byte(out[i + 3] + ai * (255 - out[i + 3]) / 255);
          } else {
            final inv = 255 - ai;
            out[i] = (pr + out[i] * inv / 255).round().clamp(0, 255);
            out[i + 1] = (pg + out[i + 1] * inv / 255).round().clamp(0, 255);
            out[i + 2] = (pb + out[i + 2] * inv / 255).round().clamp(0, 255);
            out[i + 3] = (ai + out[i + 3] * inv / 255).round().clamp(0, 255);
          }
        }
      }
    }
    return out;
  }

  /// Cover of a five-pointed star in -1..1 coordinates (1 inside).
  static double _starCover(double x, double y) {
    bool inside(double scale) {
      // Point-in-polygon over the ten star vertices (point up).
      var inside = false;
      var j = 9;
      for (var i = 0; i < 10; i++) {
        final ai = -math.pi / 2 + i * math.pi / 5;
        final aj = -math.pi / 2 + j * math.pi / 5;
        final ri = (i.isEven ? 1.0 : 0.45) * scale;
        final rj = (j.isEven ? 1.0 : 0.45) * scale;
        final xi = math.cos(ai) * ri;
        final yi = math.sin(ai) * ri;
        final xj = math.cos(aj) * rj;
        final yj = math.sin(aj) * rj;
        if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
          inside = !inside;
        }
        j = i;
      }
      return inside;
    }

    if (inside(0.96)) return 1;
    if (!inside(1.04)) return 0;
    return 0.5;
  }

  /// Rotates the hue of a premultiplied colour by [turns] of a full turn.
  static (int, int, int) _rotateHue(int r, int g, int b, int a, double turns) {
    if (a <= 0) return (r, g, b);
    final angle = turns * math.pi * 2;
    final cosA = math.cos(angle);
    final sinA = math.sin(angle);
    // YIQ rotation matrix (the usual hue-rotate approximation).
    final m00 = 0.299 + 0.701 * cosA + 0.168 * sinA;
    final m01 = 0.587 - 0.587 * cosA + 0.330 * sinA;
    final m02 = 0.114 - 0.114 * cosA - 0.5 * sinA;
    final m10 = 0.299 - 0.299 * cosA - 0.328 * sinA;
    final m11 = 0.587 + 0.413 * cosA + 0.035 * sinA;
    final m12 = 0.114 - 0.114 * cosA + 0.292 * sinA;
    final m20 = 0.299 - 0.299 * cosA + 0.5 * sinA;
    final m21 = 0.587 - 0.587 * cosA - 0.330 * sinA;
    final m22 = 0.114 + 0.886 * cosA - 0.168 * sinA;
    int clampA(double v) => v.round().clamp(0, a);
    return (
      clampA(m00 * r + m01 * g + m02 * b),
      clampA(m10 * r + m11 * g + m12 * b),
      clampA(m20 * r + m21 * g + m22 * b),
    );
  }

  // ── Heat haze ────────────────────────────────────────────────────────

  /// Heat haze: the picture wavers as if seen through hot air. [strength]
  /// (0..100) is how far it is pushed (up to about 9 px on a 1080 px short
  /// side), [speed] (0..100) how fast the ripples move, [fineness] (0..100)
  /// how close together they are, [range] (0..100) how much of the frame,
  /// from the bottom up, wavers (100 = all of it).
  ///
  /// The shift is worked out on a coarse grid and spread smoothly, and every
  /// pixel is read back from the shifted place with bilinear filtering (all
  /// four premultiplied channels together, so the result stays valid).
  static Uint8List heatHaze(
    Uint8List data,
    int width,
    int height,
    int frame, {
    required double strength,
    required double speed,
    required double fineness,
    required double range,
    required int seed,
  }) {
    if (width <= 0 || height <= 0 || data.length < width * height * 4) {
      return Uint8List.fromList(data);
    }
    final u = _unitOf(width, height);
    final push = (strength / 100).clamp(0.0, 1.0) * u * 9;
    final reachFraction = (range / 100).clamp(0.0, 1.0);
    if (push < 0.05 || reachFraction <= 0) return Uint8List.fromList(data);
    final sp = (speed / 100).clamp(0.0, 1.0);
    final wavelength = u * (150 - 125 * (fineness / 100).clamp(0.0, 1.0));
    final omega = 0.06 + 0.5 * sp;
    final riseRate = u * 1.5 * (0.3 + sp);
    final t = frame.toDouble();
    final top = height * (1 - reachFraction);
    final feather = height * 0.12;
    double weightAt(double y) =>
        reachFraction >= 0.999 ? 1.0 : _smooth(top - feather, top + feather, y);

    final cell = _cellOf(width, height);
    final gw = width ~/ cell + 2;
    final gh = height ~/ cell + 2;
    final shiftX = Float64List(gw * gh);
    final shiftY = Float64List(gw * gh);
    final noiseScale = 1 / (wavelength * 3);
    final seedA = seed & 0x7fffffff;
    final seedB = (seed ^ 0x2545f491) & 0x7fffffff;
    const tau = math.pi * 2;
    final rowWeight = Float64List(gh);
    for (var j = 0; j < gh; j++) {
      final py = (j * cell).toDouble();
      final w = weightAt(py);
      rowWeight[j] = w;
      if (w <= 0) continue;
      final ny = (py + t * riseRate) * noiseScale;
      for (var i = 0; i < gw; i++) {
        final px = (i * cell).toDouble();
        final nx = px * noiseScale;
        final n1 = _valueNoise(nx, ny, seedA);
        final n2 = _valueNoise(nx + 7.3, ny + 2.1, seedB);
        final index = j * gw + i;
        shiftX[index] =
            push * w * math.sin(tau * py / wavelength - omega * t + tau * n1);
        shiftY[index] =
            push *
            0.4 *
            w *
            math.sin(
              tau * px / (wavelength * 1.6) + omega * 0.7 * t + tau * n2,
            );
      }
    }

    final out = Uint8List.fromList(data);
    // Everything per pixel is in fixed point (1/256 px).
    final columns = Int32List(width);
    final fractions = Int32List(width);
    for (var x = 0; x < width; x++) {
      columns[x] = x ~/ cell;
      fractions[x] = (x % cell) * 256 ~/ cell;
    }
    final rowX = Int32List(gw);
    final rowY = Int32List(gw);
    final maxX = (width - 1) << 8;
    final maxY = (height - 1) << 8;
    for (var y = 0; y < height; y++) {
      final j = y ~/ cell;
      if (rowWeight[j] <= 0 && rowWeight[j + 1] <= 0) continue;
      final fy = (y % cell) / cell;
      final topRow = j * gw;
      final bottomRow = topRow + gw;
      for (var i = 0; i < gw; i++) {
        rowX[i] =
            ((shiftX[topRow + i] +
                        (shiftX[bottomRow + i] - shiftX[topRow + i]) * fy) *
                    256)
                .round();
        rowY[i] =
            ((shiftY[topRow + i] +
                        (shiftY[bottomRow + i] - shiftY[topRow + i]) * fy) *
                    256)
                .round();
      }
      var o = y * width * 4;
      final yFixed = y << 8;
      for (var x = 0; x < width; x++, o += 4) {
        final ci = columns[x];
        final f = fractions[x];
        final left = rowX[ci];
        final dx = left + (((rowX[ci + 1] - left) * f) >> 8);
        final up = rowY[ci];
        final dy = up + (((rowY[ci + 1] - up) * f) >> 8);
        if (dx == 0 && dy == 0) continue;
        var sx = (x << 8) + dx;
        var sy = yFixed + dy;
        if (sx < 0) sx = 0;
        if (sx > maxX) sx = maxX;
        if (sy < 0) sy = 0;
        if (sy > maxY) sy = maxY;
        final x0 = sx >> 8;
        final y0 = sy >> 8;
        final x1 = sx < maxX ? x0 + 1 : x0;
        final y1 = sy < maxY ? y0 + 1 : y0;
        // Fixed-point bilinear weights (8 bits each), all four channels.
        final fx = sx & 0xff;
        final fy2 = sy & 0xff;
        final i00 = (y0 * width + x0) * 4;
        final i10 = (y0 * width + x1) * 4;
        final i01 = (y1 * width + x0) * 4;
        final i11 = (y1 * width + x1) * 4;
        final w00 = (256 - fx) * (256 - fy2);
        final w10 = fx * (256 - fy2);
        final w01 = (256 - fx) * fy2;
        final w11 = fx * fy2;
        out[o] =
            (data[i00] * w00 +
                data[i10] * w10 +
                data[i01] * w01 +
                data[i11] * w11 +
                32768) >>
            16;
        out[o + 1] =
            (data[i00 + 1] * w00 +
                data[i10 + 1] * w10 +
                data[i01 + 1] * w01 +
                data[i11 + 1] * w11 +
                32768) >>
            16;
        out[o + 2] =
            (data[i00 + 2] * w00 +
                data[i10 + 2] * w10 +
                data[i01 + 2] * w01 +
                data[i11 + 2] * w11 +
                32768) >>
            16;
        out[o + 3] =
            (data[i00 + 3] * w00 +
                data[i10 + 3] * w10 +
                data[i01 + 3] * w01 +
                data[i11 + 3] * w11 +
                32768) >>
            16;
      }
    }
    return out;
  }
}
