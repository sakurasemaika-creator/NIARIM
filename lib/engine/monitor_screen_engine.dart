import 'dart:math' as math;
import 'dart:typed_data';

/// The モニター風 filter's settings at first (0 to 100 each): screen pixels
/// a little coarser than a PC monitor's, seen from close by.
const double kMonitorDefaultSize = 30;
const double kMonitorDefaultDistance = 35;
const double kMonitorDefaultGlow = 45;
const double kMonitorDefaultVignette = 30;

/// The effect filter's flicker at first (the drawing filter has none).
const double kMonitorDefaultFlicker = 30;

/// Shared pixel engine of the モニター風 drawing and effect filters: the
/// picture as if shown on a screen and seen (or filmed) from some distance.
///
/// The screen has its own pixels ([size]: from a fine PC/TV panel, whose
/// pixels are red, green and blue stripes, to the coarse LED wall of a live
/// venue, whose pixels are separate round red-green-blue dots on a black
/// face, in panel modules with faint seams). Each screen pixel shows the
/// average colour of the canvas under it. [distance] is how far away it is
/// seen from: close by, the stripes or dots and the dark gaps between them
/// are sharp and the colours split into red, green and blue; from far away
/// they blur into a smooth picture, bright parts glow more widely, the black
/// lifts and a camera's banding and moiré appear. [glow] is how much the
/// light spreads, [vignette] how much the corners darken, and [flicker] (the
/// effect filter) a band rolling slowly down the screen and a slight
/// flicker, which change with [frameIndex].
///
/// All of it is measured against the canvas's shorter side, so a setting
/// looks the same on a 1080p canvas, a small one and a scaled preview. The
/// result depends only on the input and the settings (and [frameIndex]), so
/// the preview, the export and a replay agree. Alpha is kept: a layer's
/// transparent parts stay transparent, and the colour channels never exceed
/// alpha (premultiplied RGBA in and out).
class MonitorScreenEngine {
  const MonitorScreenEngine._();

  /// Screen pixel rows along the canvas's shorter side at size 0 and 100.
  static const double _finestRows = 360;
  static const double _coarsestRows = 54;

  /// LED cells per panel module side.
  static const int _moduleCells = 8;

  static Uint8List apply(
    Uint8List data,
    int width,
    int height, {
    double size = kMonitorDefaultSize,
    double distance = kMonitorDefaultDistance,
    double glow = kMonitorDefaultGlow,
    double vignette = kMonitorDefaultVignette,
    double flicker = 0,
    int frameIndex = 0,
  }) {
    final pixels = width * height;
    if (width <= 0 || height <= 0 || data.length < pixels * 4) {
      return Uint8List.fromList(data);
    }
    final s = _unit(size / 100);
    final far = _unit(distance / 100);
    final g = _unit(glow / 100);
    final vig = _unit(vignette / 100);
    final fl = _unit(flicker / 100);

    final shortSide = math.min(width, height).toDouble();
    final rows =
        _finestRows * math.pow(_coarsestRows / _finestRows, s).toDouble();
    // How far the screen's pixels are LED dots rather than LCD stripes.
    final led = _smoothstep(0.35, 0.8, s);
    // A screen pixel spans a whole number of canvas pixels, at least three:
    // a pattern that does not repeat on the canvas's own pixel grid beats
    // against it into broad colour bands. While the LCD's stripes show,
    // every stripe spans whole canvas pixels (a pixel a multiple of three
    // wide): a canvas pixel shared by two stripes would be rounded off by
    // the brighter one and tint the picture.
    final exact = math.max(3.0, shortSide / rows);
    final pitch = led < 1
        ? math.max(3.0, (exact / 3).roundToDouble() * 3)
        : exact.roundToDouble();

    // The screen's pixel grid, centred on the canvas.
    final nx = (width / pitch).ceil();
    final ny = (height / pitch).ceil();
    final ox = (width - nx * pitch) / 2;
    final oy = (height - ny * pitch) / 2;
    final cellOfColumn = Int32List(width);
    for (var x = 0; x < width; x++) {
      final i = ((x + 0.5 - ox) / pitch).floor();
      cellOfColumn[x] = i < 0 ? 0 : (i >= nx ? nx - 1 : i);
    }
    final cellOfRow = Int32List(height);
    for (var y = 0; y < height; y++) {
      final j = ((y + 0.5 - oy) / pitch).floor();
      cellOfRow[y] = j < 0 ? 0 : (j >= ny ? ny - 1 : j);
    }

    // What each screen pixel shows: the average of the canvas under it, in
    // linear light, premultiplied (with its coverage).
    final cells = nx * ny;
    final cellR = Float64List(cells);
    final cellG = Float64List(cells);
    final cellB = Float64List(cells);
    final cellA = Float64List(cells);
    final count = Float64List(cells);
    final toLinear = _toLinear;
    final unitOf = _unitOfByte;
    for (var y = 0; y < height; y++) {
      final rowBase = cellOfRow[y] * nx;
      var i = y * width * 4;
      for (var x = 0; x < width; x++, i += 4) {
        final cell = rowBase + cellOfColumn[x];
        count[cell] += 1;
        final a = data[i + 3];
        if (a == 0) continue;
        if (a == 255) {
          cellR[cell] += toLinear[data[i]];
          cellG[cell] += toLinear[data[i + 1]];
          cellB[cell] += toLinear[data[i + 2]];
          cellA[cell] += 1;
        } else {
          final w = unitOf[a];
          final half = a >> 1;
          cellR[cell] += toLinear[_straight(data[i], a, half)] * w;
          cellG[cell] += toLinear[_straight(data[i + 1], a, half)] * w;
          cellB[cell] += toLinear[_straight(data[i + 2], a, half)] * w;
          cellA[cell] += w;
        }
      }
    }
    for (var c = 0; c < cells; c++) {
      final n = count[c];
      if (n > 0) {
        final inv = 1 / n;
        cellR[c] *= inv;
        cellG[c] *= inv;
        cellB[c] *= inv;
        cellA[c] *= inv;
      }
    }

    // The glow: the screen's light spread a little (glare) and widely
    // (halation), more from bright parts, wider and stronger from afar.
    final glowAmount = g * (0.5 + 0.9 * far);
    final bloomR = Float64List(cells);
    final bloomG = Float64List(cells);
    final bloomB = Float64List(cells);
    if (glowAmount > 0) {
      final srcR = Float64List(cells);
      final srcG = Float64List(cells);
      final srcB = Float64List(cells);
      for (var c = 0; c < cells; c++) {
        final r = cellR[c], gg = cellG[c], b = cellB[c];
        final luma = 0.2126 * r + 0.7152 * gg + 0.0722 * b;
        final w = 0.25 + 0.75 * (luma > 1 ? 1.0 : luma);
        srcR[c] = r * w;
        srcG[c] = gg * w;
        srcB[c] = b * w;
      }
      final tightSigma = math.max(
        0.7,
        shortSide * (0.003 + 0.006 * far) / pitch,
      );
      final wideSigma = shortSide * (0.02 + 0.05 * far) / pitch;
      for (final (src, out) in [
        (srcR, bloomR),
        (srcG, bloomG),
        (srcB, bloomB),
      ]) {
        final tight = _gaussian(src, nx, ny, tightSigma);
        final wide = _gaussian(src, nx, ny, wideSigma);
        for (var c = 0; c < cells; c++) {
          out[c] = (0.45 * tight[c] + 0.4 * wide[c]) * glowAmount;
        }
      }
    }

    // The mask: how much of each colour the screen lets through at each
    // canvas pixel. LCD stripes (red, green and blue side by side, a thin
    // dark line between rows) turn into LED dots (three round dies close
    // together on a black face, with a soft halo) as the pixels grow. Each
    // pixel takes the average over its own area, widened by the blur of the
    // distance.
    final blur = 0.75 * far;
    final reach = 0.5 / pitch + blur / 2;
    // An LED dot's three dies show apart only up close; from a little
    // further they read as one dot of the pixel's colour, as on a real
    // panel (whose dies sit within a fraction of a millimetre).
    final split = 1 - _smoothstep(0, 0.3, far);
    final masks = _MaskShapes(split: split, far: far, glow: g);
    final colSR = Float64List(width), colSG = Float64List(width);
    final colSB = Float64List(width);
    final colDR = Float64List(width), colDG = Float64List(width);
    final colDB = Float64List(width), colHalo = Float64List(width);
    for (var x = 0; x < width; x++) {
      final u = (x + 0.5 - ox) / pitch;
      final u0 = u - reach, u1 = u + reach;
      colSR[x] = _stripes[0].average(u0, u1);
      colSG[x] = _stripes[1].average(u0, u1);
      colSB[x] = _stripes[2].average(u0, u1);
      final centred = _dieCentre.average(u0, u1);
      colDR[x] = centred + (_dieLeft.average(u0, u1) - centred) * split;
      colDG[x] = centred + (_dieRight.average(u0, u1) - centred) * split;
      colDB[x] = centred + (_dieMiddle.average(u0, u1) - centred) * split;
      colHalo[x] = _haloAcross.average(u0, u1);
    }
    final rowS = Float64List(height), rowHalo = Float64List(height);
    final rowDTop = Float64List(height), rowDBottom = Float64List(height);
    for (var y = 0; y < height; y++) {
      final u = (y + 0.5 - oy) / pitch;
      final u0 = u - reach, u1 = u + reach;
      rowS[y] = _rowLine.average(u0, u1);
      final centred = _dieCentre.average(u0, u1);
      rowDTop[y] = centred + (_dieTop.average(u0, u1) - centred) * split;
      rowDBottom[y] = centred + (_dieBottom.average(u0, u1) - centred) * split;
      rowHalo[y] = _haloDown.average(u0, u1);
    }
    // Each mask lets a little light through its dark parts and is
    // brightened like a camera exposing for the screen: up close for the lit
    // stripes or dots (which may go a little over, rounded off), from afar,
    // where the mask has blurred even, for the whole picture. Between the
    // LCD and the LED, the two are each exposed and rounded off on their
    // own, then blended (stacked into one mask, a dot over a green stripe
    // would round off the green more than the red and blue, and tint the
    // picture).
    final stats = masks.statistics(reach);
    const lcdLeak = 0.05, ledLeak = 0.008;
    final lcdExposure = math.min(
      1 / (lcdLeak + (1 - lcdLeak) * stats.lcdMean),
      2.8 / (lcdLeak + (1 - lcdLeak) * stats.lcdPeak),
    );
    final ledExposure = math.min(
      1 / (ledLeak + (1 - ledLeak) * stats.ledMean),
      2.0 / (ledLeak + (1 - ledLeak) * stats.ledPeak),
    );
    final lcdBase = lcdExposure * lcdLeak;
    final lcdSpan = lcdExposure * (1 - lcdLeak);
    final ledBase = ledExposure * ledLeak;
    final ledSpan = ledExposure * (1 - ledLeak);
    final haloSpan = ledSpan * masks.halo;
    final dieLow = masks.cutLow, dieHigh = masks.cutHigh;
    final dieOpen = masks.open;
    final lcdShare = 1 - led;
    // From a little way off the three dies share one centre: one cut serves
    // all three colours.
    final concentric = split == 0;

    // Where on the screen each canvas pixel looks: the nearest screen pixel
    // up close, blending smoothly into its neighbours from afar. Red and
    // blue are taken a little in and out from the centre (the lens's colour
    // fringe).
    final sharpness =
        1 + 30 * math.pow(1 - _smoothstep(0, 0.85, far), 2).toDouble();
    final halfDiagonal = math.sqrt(width * width + height * height) / 2;
    final fringe = shortSide * 0.0016 / halfDiagonal;
    final cx = width / 2, cy = height / 2;
    final redX = _Lookup.along(width, nx, ox, pitch, cx, 1 - fringe, sharpness);
    final greenX = _Lookup.along(width, nx, ox, pitch, cx, 1, sharpness);
    final blueX = _Lookup.along(
      width,
      nx,
      ox,
      pitch,
      cx,
      1 + fringe,
      sharpness,
    );
    final redY = _Lookup.along(
      height,
      ny,
      oy,
      pitch,
      cy,
      1 - fringe,
      sharpness,
    );
    final greenY = _Lookup.along(height, ny, oy, pitch, cy, 1, sharpness);
    final blueY = _Lookup.along(
      height,
      ny,
      oy,
      pitch,
      cy,
      1 + fringe,
      sharpness,
    );

    // LED panel modules: each a little brighter or darker and warmer or
    // cooler than the next, with a faint dark seam between them.
    final moduleAmount = led;
    final modulesX = (nx + _moduleCells - 1) ~/ _moduleCells;
    final modulesY = (ny + _moduleCells - 1) ~/ _moduleCells;
    final moduleR = Float64List(modulesX * modulesY);
    final moduleG = Float64List(modulesX * modulesY);
    final moduleB = Float64List(modulesX * modulesY);
    for (var j = 0; j < modulesY; j++) {
      for (var i = 0; i < modulesX; i++) {
        final m = j * modulesX + i;
        final h = _hash(i * 73856093 ^ j * 19349663);
        final level = (_unitOf(h) * 2 - 1) * 0.05 * moduleAmount;
        final warm = (_unitOf(_hash(h ^ 0x5bd1e995)) * 2 - 1) * 0.025;
        final green = (_unitOf(_hash(h ^ 0x27d4eb2d)) * 2 - 1) * 0.015;
        moduleR[m] = 1 + level + warm * moduleAmount;
        moduleG[m] = 1 + level + green * moduleAmount;
        moduleB[m] = 1 + level - warm * moduleAmount;
      }
    }
    final moduleOfColumn = Int32List(width);
    for (var x = 0; x < width; x++) {
      moduleOfColumn[x] = cellOfColumn[x] ~/ _moduleCells;
    }
    final seamAmount = 0.6 * led * (1 - 0.7 * far);
    final seamWidth = math.max(0.8, 0.1 * pitch);
    final seamX = _seams(width, ox, pitch, seamAmount, seamWidth);
    final seamY = _seams(height, oy, pitch, seamAmount, seamWidth);

    // Rows: a camera's banding (from afar, and with the flicker), the band
    // that rolls down the screen and the flicker over time.
    final bandAmount = 0.1 * _smoothstep(0.45, 1, far) + 0.07 * fl;
    final bandPeriod = height / 3.2;
    final bandPhase = frameIndex * 0.017;
    final rollCentre =
        (_fraction(frameIndex / 96 + 0.25) * 1.3 - 0.15) * height;
    final rollWidth = 0.09 * height;
    final shimmer = 1 + fl * 0.05 * (_unitOf(_hash(frameIndex)) * 2 - 1);
    final rowR = Float64List(height);
    final rowG = Float64List(height);
    final rowB = Float64List(height);
    for (var y = 0; y < height; y++) {
      final t = (y + 0.5) / bandPeriod + bandPhase;
      double band(double offset) =>
          1 - bandAmount * (0.5 - 0.5 * math.cos(2 * math.pi * (t + offset)));
      final dy = (y + 0.5 - rollCentre) / rollWidth;
      final roll = 1 + fl * 0.35 * math.exp(-dy * dy);
      final common = roll * shimmer * seamY[y];
      rowR[y] = band(0) * common;
      rowG[y] = band(0.04) * common;
      rowB[y] = band(0.08) * common;
    }

    // From afar, a camera's moiré: faint curved colour bands.
    final moire = 0.045 * _smoothstep(0.55, 1, far);
    final moireXR = Float64List(width), moireXG = Float64List(width);
    final moireXB = Float64List(width);
    final moireY = Float64List(height);
    if (moire > 0) {
      for (var x = 0; x < width; x++) {
        final u = (x + 0.5 - cx) / shortSide;
        final phase = 2 * math.pi * (3.2 * u + 1.4 * u * u * u);
        moireXR[x] = moire * math.cos(phase);
        moireXG[x] = moire * math.cos(phase + 2 * math.pi / 3);
        moireXB[x] = moire * math.cos(phase + 4 * math.pi / 3);
      }
      for (var y = 0; y < height; y++) {
        final u = (y + 0.5 - cy) / shortSide;
        moireY[y] = math.cos(2 * math.pi * (2.6 * u + 1.1 * u * u * u) + 0.7);
      }
    }

    // The corners darken.
    final vignetteX = Float64List(width);
    for (var x = 0; x < width; x++) {
      final u = (x + 0.5 - cx) / cx;
      vignetteX[x] = 0.5 * u * u;
    }
    final vignetteY = Float64List(height);
    for (var y = 0; y < height; y++) {
      final u = (y + 0.5 - cy) / cy;
      vignetteY[y] = 0.5 * u * u;
    }
    final vigNear = 0.3 * vig, vigFar = 0.5 * vig;

    // A lit screen never shows true black, the less so from afar.
    final lift = (0.0015 + 0.011 * far) * (0.4 + 0.6 * g);
    final liftR = lift * 0.85, liftG = lift * 0.93, liftB = lift;

    final toSrgb = _toSrgb;
    final out = Uint8List(data.length);
    final rI0 = redX.first, rF = redX.fraction;
    final gI0 = greenX.first, gF = greenX.fraction;
    final bI0 = blueX.first, bF = blueX.fraction;
    final gB = greenX.plain;
    final rJ0 = redY.first, rFy = redY.fraction;
    final gJ0 = greenY.first, gFy = greenY.fraction;
    final bJ0 = blueY.first, bFy = blueY.fraction;
    final gBy = greenY.plain;
    final stepY = ny > 1 ? nx : 0;
    // A canvas covered everywhere (a whole frame) needs no division by the
    // coverage.
    var covered = true;
    for (var c = 0; c < cells && covered; c++) {
      if (cellA[c] != 1) covered = false;
    }
    // Each row first blends the two rows of screen pixels it lies between;
    // each canvas pixel then blends two neighbours along the row (one more
    // than the screen's width, so the last one has a right neighbour).
    final lineR = Float64List(nx + 1), lineG = Float64List(nx + 1);
    final lineB = Float64List(nx + 1), lineA = Float64List(nx + 1);
    final glowR = Float64List(nx + 1), glowG = Float64List(nx + 1);
    final glowB = Float64List(nx + 1);
    void blendRows(Float64List src, Float64List dst, int top, double t) {
      final bottom = top + stepY;
      for (var c = 0; c < nx; c++) {
        final upper = src[top + c];
        dst[c] = upper + (src[bottom + c] - upper) * t;
      }
      dst[nx] = dst[nx - 1];
    }

    for (var y = 0; y < height; y++) {
      final rowOut = y * width * 4;
      final greenTop = gJ0[y] * nx;
      blendRows(cellR, lineR, rJ0[y] * nx, rFy[y]);
      blendRows(cellG, lineG, greenTop, gFy[y]);
      blendRows(cellB, lineB, bJ0[y] * nx, bFy[y]);
      if (!covered) blendRows(cellA, lineA, greenTop, gFy[y]);
      if (glowAmount > 0) {
        final t = gBy[y];
        blendRows(bloomR, glowR, greenTop, t);
        blendRows(bloomG, glowG, greenTop, t);
        blendRows(bloomB, glowB, greenTop, t);
      }
      final sRow = rowS[y], dTop = rowDTop[y], dBottom = rowDBottom[y];
      final hRow = rowHalo[y];
      final bandR = rowR[y], bandG = rowG[y], bandB = rowB[y];
      final vy = vignetteY[y];
      final my = moireY[y];
      final moduleRow = (cellOfRow[y] ~/ _moduleCells) * modulesX;
      for (var x = 0; x < width; x++) {
        final i = rowOut + x * 4;
        final a = data[i + 3];
        if (a == 0) continue;

        // The colour the screen shows here (read straight through the
        // coverage at the green sample).
        final g0 = gI0[x];
        final gfx = gF[x];
        final r0 = rI0[x];
        final b0 = bI0[x];
        var red = lineR[r0] + (lineR[r0 + 1] - lineR[r0]) * rF[x];
        var green = lineG[g0] + (lineG[g0 + 1] - lineG[g0]) * gfx;
        var blue = lineB[b0] + (lineB[b0 + 1] - lineB[b0]) * bF[x];
        if (!covered) {
          final coverage = lineA[g0] + (lineA[g0 + 1] - lineA[g0]) * gfx;
          final inverse = coverage > 1e-6 ? 1 / coverage : 0.0;
          red *= inverse;
          green *= inverse;
          blue *= inverse;
        }

        // The glow and the lifted black, and what the panel and the camera
        // keep of the light: modules, seams, bands, vignette and moiré.
        var addR = liftR, addG = liftG, addB = liftB;
        if (glowAmount > 0) {
          final bx = gB[x];
          addR += glowR[g0] + (glowR[g0 + 1] - glowR[g0]) * bx;
          addG += glowG[g0] + (glowG[g0 + 1] - glowG[g0]) * bx;
          addB += glowB[g0] + (glowB[g0 + 1] - glowB[g0]) * bx;
        }
        final r2 = vignetteX[x] + vy;
        final shade = 1 - (vigNear * r2 + vigFar * r2 * r2);
        var keepR = bandR * shade, keepG = bandG * shade;
        var keepB = bandB * shade;
        if (led > 0) {
          final m = moduleRow + moduleOfColumn[x];
          final seam = seamX[x];
          keepR *= moduleR[m] * seam;
          keepG *= moduleG[m] * seam;
          keepB *= moduleB[m] * seam;
        }
        if (moire > 0) {
          keepR *= 1 + moireXR[x] * my;
          keepG *= 1 + moireXG[x] * my;
          keepB *= 1 + moireXB[x] * my;
        }

        // Through the screen's mask, rounded off above [_knee], with the
        // glow, and clipped at full light: the LCD's stripes and the LED's
        // dots each on their own, then blended. Stacked into one picture, a
        // dot over a green stripe would be cut off more in the green than in
        // the red and blue, and tint the picture.
        var outR = 0.0, outG = 0.0, outB = 0.0;
        if (lcdShare > 0) {
          final lit = lcdSpan * sRow;
          final r = red * (lcdBase + lit * colSR[x]);
          final gg = green * (lcdBase + lit * colSG[x]);
          final b = blue * (lcdBase + lit * colSB[x]);
          final brightest = r > gg ? (r > b ? r : b) : (gg > b ? gg : b);
          final scale = brightest > _knee ? _rollOffScale(brightest) : 1.0;
          final vr = (r * scale + addR) * keepR;
          final vg = (gg * scale + addG) * keepG;
          final vb = (b * scale + addB) * keepB;
          outR = lcdShare * (vr < 1 ? vr : 1.0);
          outG = lcdShare * (vg < 1 ? vg : 1.0);
          outB = lcdShare * (vb < 1 ? vb : 1.0);
        }
        if (led > 0) {
          final halo = ledBase + haloSpan * colHalo[x] * hRow;
          final double r, gg, b;
          if (concentric) {
            final lit =
                halo +
                ledSpan * _cut(colDR[x] * dTop, dieLow, dieHigh, dieOpen);
            r = red * lit;
            gg = green * lit;
            b = blue * lit;
          } else {
            r =
                red *
                (halo +
                    ledSpan * _cut(colDR[x] * dTop, dieLow, dieHigh, dieOpen));
            gg =
                green *
                (halo +
                    ledSpan * _cut(colDG[x] * dTop, dieLow, dieHigh, dieOpen));
            b =
                blue *
                (halo +
                    ledSpan *
                        _cut(colDB[x] * dBottom, dieLow, dieHigh, dieOpen));
          }
          final brightest = r > gg ? (r > b ? r : b) : (gg > b ? gg : b);
          final scale = brightest > _knee ? _rollOffScale(brightest) : 1.0;
          final vr = (r * scale + addR) * keepR;
          final vg = (gg * scale + addG) * keepG;
          final vb = (b * scale + addB) * keepB;
          outR += led * (vr < 1 ? vr : 1.0);
          outG += led * (vg < 1 ? vg : 1.0);
          outB += led * (vb < 1 ? vb : 1.0);
        }
        red = outR;
        green = outG;
        blue = outB;

        var sr = toSrgb[_lutIndex(red)];
        var sg = toSrgb[_lutIndex(green)];
        var sb = toSrgb[_lutIndex(blue)];
        if (a != 255) {
          sr = (sr * a + 127) ~/ 255;
          sg = (sg * a + 127) ~/ 255;
          sb = (sb * a + 127) ~/ 255;
        }
        out[i] = sr;
        out[i + 1] = sg;
        out[i + 2] = sb;
        out[i + 3] = a;
      }
    }
    return out;
  }

  /// Straight value of premultiplied channel [value] at alpha [a] (1–254;
  /// [half] is `a >> 1`), at most 255.
  @pragma('vm:prefer-inline')
  static int _straight(int value, int a, int half) {
    final v = (value * 255 + half) ~/ a;
    return v > 255 ? 255 : v;
  }

  /// Above [_knee], light is rounded off towards 1 (no hard clipping
  /// edge); the colour is scaled as a whole by its brightest channel, so it
  /// keeps its hue.
  static const double _knee = 0.85;

  /// What a colour whose brightest channel is [v] (above [_knee]) is
  /// multiplied by: `k + (1 − k)·t / (1 + t)` with `t = (v − k) / (1 − k)`,
  /// divided by [v], which comes to `(v − k²) / (v·(1 − 2k + v))`.
  @pragma('vm:prefer-inline')
  static double _rollOffScale(double v) =>
      (v - _knee * _knee) / (v * (1 - 2 * _knee + v));

  @pragma('vm:prefer-inline')
  static int _lutIndex(double v) {
    if (!(v > 0)) return 0;
    if (v >= 1) return _lutSize;
    return (v * _lutSize + 0.5).toInt();
  }

  static double _unit(double v) => v.isNaN ? 0 : (v < 0 ? 0 : (v > 1 ? 1 : v));

  static double _smoothstep(double edge0, double edge1, double v) {
    final t = _unit((v - edge0) / (edge1 - edge0));
    return t * t * (3 - 2 * t);
  }

  static double _fraction(double v) => v - v.floorToDouble();

  /// Dark seams [amount] deep and [width] px wide where the canvas crosses
  /// the edges of the LED panel modules.
  static Float64List _seams(
    int length,
    double origin,
    double pitch,
    double amount,
    double width,
  ) {
    final out = Float64List(length)..fillRange(0, length, 1.0);
    if (amount <= 0) return out;
    final module = pitch * _moduleCells;
    for (var p = 0; p < length; p++) {
      final along = (p + 0.5 - origin) / module;
      final nearest = along.roundToDouble();
      if (nearest <= 0) continue;
      final distance = (along - nearest).abs() * module;
      final t = 1 - distance / width;
      if (t > 0) out[p] = 1 - amount * t;
    }
    return out;
  }

  /// [src] (an [nx] × [ny] grid) blurred by a Gaussian of [sigma] cells
  /// (three box passes each way, the edges held).
  static Float64List _gaussian(Float64List src, int nx, int ny, double sigma) {
    var work = Float64List.fromList(src);
    if (sigma < 0.5) return work;
    var tmp = Float64List(src.length);
    for (final radius in _boxRadii(sigma)) {
      if (radius <= 0) continue;
      _boxRows(work, tmp, nx, ny, radius);
      _boxColumns(tmp, work, nx, ny, radius);
    }
    return work;
  }

  /// The radii of three box blurs that together approximate a Gaussian of
  /// [sigma] (Kovesi's construction).
  static List<int> _boxRadii(double sigma) {
    const n = 3;
    final ideal = math.sqrt(12 * sigma * sigma / n + 1);
    var lower = ideal.floor();
    if (lower.isEven) lower--;
    final upper = lower + 2;
    final m =
        ((12 * sigma * sigma - n * lower * lower - 4 * n * lower - 3 * n) /
                (-4 * lower - 4))
            .round();
    return [for (var i = 0; i < n; i++) ((i < m ? lower : upper) - 1) ~/ 2];
  }

  static void _boxRows(
    Float64List src,
    Float64List dst,
    int nx,
    int ny,
    int radius,
  ) {
    final scale = 1 / (2 * radius + 1);
    for (var y = 0; y < ny; y++) {
      final base = y * nx;
      final first = src[base], last = src[base + nx - 1];
      var sum = first * (radius + 1);
      for (var k = 1; k <= radius; k++) {
        sum += src[base + (k < nx ? k : nx - 1)];
      }
      for (var x = 0; x < nx; x++) {
        dst[base + x] = sum * scale;
        final add = x + radius + 1;
        final drop = x - radius;
        sum +=
            (add < nx ? src[base + add] : last) -
            (drop > 0 ? src[base + drop] : first);
      }
    }
  }

  static void _boxColumns(
    Float64List src,
    Float64List dst,
    int nx,
    int ny,
    int radius,
  ) {
    final scale = 1 / (2 * radius + 1);
    final sums = Float64List(nx);
    for (var x = 0; x < nx; x++) {
      var sum = src[x] * (radius + 1);
      for (var k = 1; k <= radius; k++) {
        sum += src[(k < ny ? k : ny - 1) * nx + x];
      }
      sums[x] = sum;
    }
    final lastRow = (ny - 1) * nx;
    for (var y = 0; y < ny; y++) {
      final base = y * nx;
      final add = y + radius + 1;
      final addRow = add < ny ? add * nx : lastRow;
      final drop = y - radius;
      final dropRow = drop > 0 ? drop * nx : 0;
      for (var x = 0; x < nx; x++) {
        dst[base + x] = sums[x] * scale;
        sums[x] += src[addRow + x] - src[dropRow + x];
      }
    }
  }

  static int _hash(int value) {
    var x = value & 0x7fffffff;
    x = ((x ^ (x >> 16)) * 0x45d9f3b) & 0x7fffffff;
    x = ((x ^ (x >> 16)) * 0x45d9f3b) & 0x7fffffff;
    return (x ^ (x >> 16)) & 0x7fffffff;
  }

  static double _unitOf(int value) => (value & 0x7fffffff) / 0x7fffffff;

  /// The LCD stripes of red, green and blue across a screen pixel, each
  /// with a thin dark gap on either side.
  static final List<_Profile> _stripes = [
    for (var channel = 0; channel < 3; channel++)
      _Profile((u) => _pulse(u, (channel + 0.5) / 3, 1 / 6 - 0.035, 0.04)),
  ];

  /// The LCD rows: lit but for a thin dark line between rows.
  static final _Profile _rowLine = _Profile(
    (u) => 1 - _pulse(u, 0, 0.065, 0.05),
  );

  /// The LED dies across and down a screen pixel: Gaussian, so that the
  /// product of the two is round (cut at a radius by [_MaskShapes]). Up
  /// close, three overlapping discs make one rounded dot: red to the upper
  /// left, green to the upper right, blue below, so the dot's middle mixes
  /// them and its rim splits into the three colours; from further away the
  /// three share one centre ([_dieCentre]). Cut where the Gaussian falls to
  /// a fifth, a dot is about three quarters of the pixel wide (a lit LED
  /// wall's dots, bright enough that the picture keeps its brightness with
  /// dark gaps between them).
  static const double _dieSigma = 0.3;
  static final _Profile _dieLeft = _gaussianProfile(0.44, _dieSigma);
  static final _Profile _dieRight = _gaussianProfile(0.56, _dieSigma);
  static final _Profile _dieMiddle = _gaussianProfile(0.50, _dieSigma);
  static final _Profile _dieTop = _gaussianProfile(0.45, _dieSigma);
  static final _Profile _dieBottom = _gaussianProfile(0.56, _dieSigma);
  static final _Profile _dieCentre = _gaussianProfile(0.5, _dieSigma);

  /// The soft halo around a whole LED dot.
  static final _Profile _haloAcross = _gaussianProfile(0.5, 0.34);
  static final _Profile _haloDown = _gaussianProfile(0.49, 0.34);

  static _Profile _gaussianProfile(double centre, double sigma) =>
      _Profile((u) {
        var d = (u - centre).abs();
        d = d - d.floorToDouble();
        if (d > 0.5) d = 1 - d;
        return math.exp(-(d * d) / (sigma * sigma));
      });

  /// An LED die's light from its Gaussian [v]: cut sharply at the die's edge
  /// (between [low] and [high]) up close, the Gaussian itself as it opens up
  /// ([open], from afar).
  @pragma('vm:prefer-inline')
  static double _cut(double v, double low, double high, double open) {
    double cut;
    if (v <= low) {
      cut = 0;
    } else if (v >= high) {
      cut = 1;
    } else {
      final t = (v - low) / (high - low);
      cut = t * t * (3 - 2 * t);
    }
    return cut + (v - cut) * open;
  }

  /// 1 within [halfWidth] of [centre] (around the screen pixel, which wraps),
  /// 0 beyond, falling off smoothly over [soft].
  static double _pulse(double u, double centre, double halfWidth, double soft) {
    var d = (u - centre).abs();
    d = d - d.floorToDouble();
    if (d > 0.5) d = 1 - d;
    return 1 - _smoothstep(halfWidth - soft / 2, halfWidth + soft / 2, d);
  }

  static const int _lutSize = 4096;

  /// sRGB byte → linear light.
  static final Float64List _toLinear = Float64List.fromList([
    for (var i = 0; i < 256; i++) _decode(i / 255),
  ]);

  /// Linear light (0..1 in [_lutSize] steps) → sRGB byte.
  static final Uint8List _toSrgb = Uint8List.fromList([
    for (var i = 0; i <= _lutSize; i++)
      (_encode(i / _lutSize) * 255 + 0.5).floor().clamp(0, 255),
  ]);

  static final Float64List _unitOfByte = Float64List.fromList([
    for (var i = 0; i < 256; i++) i / 255,
  ]);

  static double _decode(double v) =>
      v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

  static double _encode(double v) => v <= 0.0031308
      ? v * 12.92
      : 1.055 * math.pow(v, 1 / 2.4).toDouble() - 0.055;
}

/// A shape across one screen pixel (0 to 1, repeating), and its average over
/// any stretch (from a table of its running total).
class _Profile {
  static const int _steps = 2048;
  final Float64List _total = Float64List(_steps + 1);

  _Profile(double Function(double u) shape) {
    var sum = 0.0;
    for (var k = 0; k < _steps; k++) {
      sum += shape((k + 0.5) / _steps) / _steps;
      _total[k + 1] = sum;
    }
  }

  double get mean => _total[_steps];

  double _upTo(double u) {
    final whole = u.floorToDouble();
    final t = (u - whole) * _steps;
    final k = t.toInt();
    final next = k + 1 > _steps ? _steps : k + 1;
    return whole * _total[_steps] +
        _total[k] +
        (_total[next] - _total[k]) * (t - k);
  }

  /// The average from [u0] to [u1] (screen pixels).
  double average(double u0, double u1) =>
      u1 > u0 ? (_upTo(u1) - _upTo(u0)) / (u1 - u0) : mean;
}

/// For each canvas column (or row): the screen pixel to its left (above)
/// and how far towards the next one, sharpened towards the nearest one
/// ([fraction]) and as is ([plain]). [scale] moves the place read from in or
/// out from [centre].
class _Lookup {
  final Int32List first;
  final Float64List fraction;
  final Float64List plain;

  _Lookup(this.first, this.fraction, this.plain);

  factory _Lookup.along(
    int length,
    int cells,
    double origin,
    double pitch,
    double centre,
    double scale,
    double sharpness,
  ) {
    final first = Int32List(length);
    final fraction = Float64List(length);
    final plain = Float64List(length);
    final last = cells - 2 < 0 ? 0 : cells - 2;
    for (var p = 0; p < length; p++) {
      final at = centre + (p + 0.5 - centre) * scale;
      final q = (at - origin) / pitch - 0.5;
      var i = q.floor();
      if (i < 0) i = 0;
      if (i > last) i = last;
      var t = q - i;
      t = t < 0 ? 0.0 : (t > 1 ? 1.0 : t);
      if (cells < 2) t = 0;
      first[p] = i;
      plain[p] = t;
      final sharp = (t - 0.5) * sharpness + 0.5;
      fraction[p] = sharp < 0 ? 0.0 : (sharp > 1 ? 1.0 : sharp);
    }
    return _Lookup(first, fraction, plain);
  }
}

/// The LED dies' cut and halo at a distance, and the LCD's and the LED's
/// average and brightest light (for their exposures).
class _MaskShapes {
  final double split;
  final double open;
  final double cutLow;
  final double cutHigh;
  final double halo;

  factory _MaskShapes({
    required double split,
    required double far,
    required double glow,
  }) {
    // A die's edge at the radius where its Gaussian falls to [edge].
    const edge = 0.2;
    final soft = 0.1 + 0.25 * far;
    final open = MonitorScreenEngine._smoothstep(0.15, 0.9, far);
    return _MaskShapes._(
      split,
      open,
      edge - soft / 2,
      edge + soft / 2,
      glow * (0.16 + 0.22 * far),
    );
  }

  _MaskShapes._(this.split, this.open, this.cutLow, this.cutHigh, this.halo);

  /// The LCD's and the LED's average and brightest value over a screen
  /// pixel (green, before the leak), each place averaged over [reach]
  /// either way.
  ({double lcdMean, double lcdPeak, double ledMean, double ledPeak}) statistics(
    double reach,
  ) {
    const steps = 48;
    final across = Float64List(steps * 3);
    final down = Float64List(steps * 3);
    for (var k = 0; k < steps; k++) {
      final u = (k + 0.5) / steps;
      final u0 = u - reach, u1 = u + reach;
      final centred = MonitorScreenEngine._dieCentre.average(u0, u1);
      across[k * 3] = MonitorScreenEngine._stripes[1].average(u0, u1);
      across[k * 3 + 1] =
          centred +
          (MonitorScreenEngine._dieRight.average(u0, u1) - centred) * split;
      across[k * 3 + 2] = MonitorScreenEngine._haloAcross.average(u0, u1);
      down[k * 3] = MonitorScreenEngine._rowLine.average(u0, u1);
      down[k * 3 + 1] =
          centred +
          (MonitorScreenEngine._dieTop.average(u0, u1) - centred) * split;
      down[k * 3 + 2] = MonitorScreenEngine._haloDown.average(u0, u1);
    }
    var lcdSum = 0.0, lcdPeak = 0.0, ledSum = 0.0, ledPeak = 0.0;
    for (var j = 0; j < steps; j++) {
      for (var k = 0; k < steps; k++) {
        final lcd = across[k * 3] * down[j * 3];
        final led =
            MonitorScreenEngine._cut(
              across[k * 3 + 1] * down[j * 3 + 1],
              cutLow,
              cutHigh,
              open,
            ) +
            halo * across[k * 3 + 2] * down[j * 3 + 2];
        lcdSum += lcd;
        ledSum += led;
        if (lcd > lcdPeak) lcdPeak = lcd;
        if (led > ledPeak) ledPeak = led;
      }
    }
    const count = steps * steps;
    return (
      lcdMean: lcdSum / count,
      lcdPeak: lcdPeak,
      ledMean: ledSum / count,
      ledPeak: ledPeak,
    );
  }
}
