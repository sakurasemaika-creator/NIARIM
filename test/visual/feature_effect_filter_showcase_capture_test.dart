import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show Color, Offset;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/filter_engine.dart'
    show EffectFilterType, FilterEngine;
import 'package:niarim/engine/motion_effects_engine.dart'
    show AnimatedNoiseKind, FallingKind;
import 'package:niarim/engine/procedural_texture.dart'
    show ensureToneTextureLoaded, generateBuiltInToneTexture, toneTileSize;
import 'package:niarim/engine/tone_engine.dart' show ToneEngine;
import 'package:niarim/models/effect_filter_instance.dart';
import 'package:niarim/models/pixel_color_mode.dart';
import 'package:niarim/models/tone.dart';

const _frameWidth = 480;
const _frameHeight = 320;
const _frameCount = 24;
const _effectOutput = 'build/feature-effect-captures';
const _toneOutput = 'build/feature-tone-captures';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'render feature samples with the production FilterEngine and ToneEngine',
    () async {
      final effectSource = await _decodeAsset(
        'assets/moonlit_valley.webp',
        width: _frameWidth,
        height: _frameHeight,
      );
      final engine = FilterEngine();
      final videos = <({String name, EffectFilterInstance effect})>[
        (
          name: 'fade',
          effect: _effect(
            'feature-fade',
            EffectFilterType.fade,
            fadeColor: const Color(0xFF11162D),
          ),
        ),
        (
          name: 'rain',
          effect: _effect(
            'feature-rain',
            EffectFilterType.rain,
            param1: 20,
            param2: 40,
            param3: 1,
            param4: -8,
          ),
        ),
        (
          name: 'fog',
          effect: _effect(
            'feature-fog',
            EffectFilterType.fog,
            param1: 45,
            param2: 30,
            param3: 50,
            param4: 0,
            param5: 40,
            fadeColor: const Color(0xFFEEF2F5),
          ),
        ),
        for (final sample
            in <
              ({
                AnimatedNoiseKind kind,
                double strength,
                double amount,
                double size,
              })
            >[
              (
                kind: AnimatedNoiseKind.staticSnow,
                strength: 5,
                amount: 30,
                size: 2,
              ),
              (
                kind: AnimatedNoiseKind.oldFilm,
                strength: 5,
                amount: 40,
                size: 2,
              ),
              (
                kind: AnimatedNoiseKind.glitch,
                strength: 6,
                amount: 30,
                size: 2,
              ),
            ])
          (
            name: 'noise-${sample.kind.name}',
            effect: _effect(
              'feature-noise-${sample.kind.name}',
              EffectFilterType.animatedNoise,
              param1: sample.strength,
              param2: sample.amount,
              param3: sample.size,
              param4: sample.kind.index.toDouble(),
            ),
          ),
        for (final kind in FallingKind.values)
          (
            name: 'falling-${kind.name}',
            effect: _effect(
              'feature-falling-${kind.name}',
              EffectFilterType.snow,
              param1: 8,
              param2: 8,
              param3: 4,
              param4: 10,
              param5: kind.index.toDouble(),
              fadeColor: const Color(0xFFF7B6C8),
            ),
          ),
        (
          name: 'sparkle',
          effect: _effect(
            'feature-sparkle',
            EffectFilterType.sparkle,
            param1: 6,
            param2: 30,
            param3: 8,
            param4: 60,
            fadeColor: const Color(0xFFFFE7A0),
          ),
        ),
        (
          name: 'heat-haze',
          effect: _effect(
            'feature-heat-haze',
            EffectFilterType.heatHaze,
            param1: 80,
            param2: 60,
            param3: 45,
            param4: 70,
          ),
        ),
      ];

      final effectRoot = Directory(_effectOutput);
      if (effectRoot.existsSync()) effectRoot.deleteSync(recursive: true);
      effectRoot.createSync(recursive: true);

      for (final sample in videos) {
        final directory = Directory('$_effectOutput/${sample.name}');
        directory.createSync(recursive: true);
        for (var frame = 0; frame < _frameCount; frame++) {
          final output = engine.applyEffectFilters(
            Uint8List.fromList(effectSource.rgba),
            effectSource.width,
            effectSource.height,
            [sample.effect],
            frame,
          );
          await _writePng(
            output,
            effectSource.width,
            effectSource.height,
            File(
              '${directory.path}/frame-${frame.toString().padLeft(3, '0')}.png',
            ),
          );
        }
      }

      // Process the exact dot-count source at 384 x 384 with 8px cells. The
      // generated canvas therefore contains exactly 48 x 48 colour blocks;
      // the website publishes it at one image pixel per block (48 x 48).
      const palette = <int>[
        0xFF232943,
        0xFF55506C,
        0xFF9A6481,
        0xFFD48B8F,
        0xFFF2BF9D,
        0xFFFAE3B0,
      ];
      // Use the exact same source artwork as the website's
      // "ドット絵：ドット数を指定" comparison (filter-original.webp).
      final pixelSource = await _decodeAsset(
        'assets/tips/captures/feature-pixel-color-source.webp',
        width: 384,
        height: 384,
      );
      final explicitPixelArt = engine.applyEffectFilters(
        Uint8List.fromList(pixelSource.rgba),
        pixelSource.width,
        pixelSource.height,
        [
          _effect(
            'feature-explicit-six-colour-pixel-art',
            EffectFilterType.pixelate,
            param1: 8,
            param2: 6,
            pixelColorMode: PixelColorMode.explicit,
            pixelExplicitColors: palette,
            pixelDither: false,
          ),
        ],
        0,
      );
      // Capture one source pixel from the centre of each 8px cell. The
      // FilterEngine has already made every cell a single square pixel; this
      // only writes that 48x48 result at one image pixel per app-generated dot.
      final explicitPixelDots = _samplePixelGrid(
        explicitPixelArt,
        pixelSource.width,
        pixelSource.height,
        cellSize: 8,
      );
      await _writePng(
        explicitPixelDots,
        48,
        48,
        File('$_effectOutput/dot-color-explicit.png'),
      );

      // Render the tone examples on the same 48x48 dot grid used by the
      // pixel-art filter examples. Fit the original portrait artwork into a
      // square 384x384 canvas (36x48 dots, centred), then use NIARIM's actual
      // FilterEngine to turn each 8x8 source cell into one solid pixel-art dot.
      final toneArtwork = await _decodeAsset(
        'assets/tips/captures/feature-tone-lineart.webp',
        width: 288,
        height: 384,
      );
      final squareToneCanvas = Uint8List(384 * 384 * 4);
      for (var y = 0; y < 384; y++) {
        final sourceStart = y * 288 * 4;
        final targetStart = (y * 384 + 48) * 4;
        squareToneCanvas.setRange(
          targetStart,
          targetStart + 288 * 4,
          toneArtwork.rgba,
          sourceStart,
        );
      }
      final pixelatedToneCanvas = engine.applyPixelate(
        squareToneCanvas,
        384,
        384,
        mosaicSize: 8,
        colorMode: PixelColorMode.none,
        dither: false,
      );
      final pixelToneBase = _samplePixelGrid(
        pixelatedToneCanvas,
        384,
        384,
        cellSize: 8,
      );

      // The selection regions are the same hair, neck shadow and garment panel
      // used by the analogue tone examples, mapped onto the 48x48 dot grid.
      // Every pattern itself still comes from the built-in tone definition and
      // is drawn by the production ToneEngine below.
      const sx = 36.0 / 346;
      const sy = 48.0 / 464;
      ui.Path scaledRegion(List<Offset> points) {
        final scaled = points
            .map((point) => Offset(6 + point.dx * sx, point.dy * sy))
            .toList(growable: false);
        return ui.Path()..addPolygon(scaled, true);
      }

      final toneRegions = <ui.Path>[
        scaledRegion([
          Offset(54, 158),
          Offset(51, 121),
          Offset(56, 86),
          Offset(70, 56),
          Offset(88, 36),
          Offset(116, 24),
          Offset(151, 20),
          Offset(192, 20),
          Offset(235, 23),
          Offset(269, 33),
          Offset(291, 55),
          Offset(300, 85),
          Offset(301, 122),
          Offset(297, 163),
          Offset(233, 101),
          Offset(171, 143),
          Offset(130, 100),
        ]),
        scaledRegion([
          Offset(55, 160),
          Offset(77, 176),
          Offset(94, 199),
          Offset(87, 205),
          Offset(69, 190),
          Offset(56, 175),
        ]),
        scaledRegion([
          Offset(298, 164),
          Offset(286, 183),
          Offset(274, 198),
          Offset(265, 199),
          Offset(278, 180),
          Offset(292, 167),
        ]),
        scaledRegion([Offset(132, 264), Offset(211, 264), Offset(171, 290)]),
        scaledRegion([
          Offset(230, 266),
          Offset(272, 266),
          Offset(329, 404),
          Offset(256, 417),
        ]),
      ];
      // Keep the face completely free of tone. The previous hair polygon
      // extended below the fringe and selected the eyes/cheeks on some patterns.
      // This exclusion follows the face contour on the 48x48 dot grid: it starts
      // just below the fringe and includes the eyes, cheeks, mouth and jaw.
      // Hair above the fringe and the separate garment/neck regions stay toned.
      final faceExclusion = ui.Path()
        ..addPolygon([
          const Offset(12, 15),
          const Offset(15, 15),
          const Offset(17, 16),
          const Offset(19, 16),
          const Offset(21, 17),
          const Offset(23, 18),
          const Offset(25, 17),
          const Offset(27, 16),
          const Offset(29, 16),
          const Offset(32, 15),
          const Offset(36, 15),
          const Offset(36, 19),
          const Offset(35, 22),
          const Offset(33, 25),
          const Offset(30, 27),
          const Offset(18, 27),
          const Offset(15, 25),
          const Offset(13, 22),
          const Offset(12, 19),
        ], true);
      final toneSelectionMask = Uint8List(48 * 48);
      var selectedFacePixels = 0;
      for (var y = 0; y < 48; y++) {
        for (var x = 0; x < 48; x++) {
          final point = Offset(x + 0.5, y + 0.5);
          final isFace = faceExclusion.contains(point);
          if (isFace) selectedFacePixels++;
          if (!isFace && toneRegions.any((region) => region.contains(point))) {
            toneSelectionMask[y * 48 + x] = 255;
          }
        }
      }
      final selectedTonePixels = toneSelectionMask
          .where((value) => value != 0)
          .length;
      const faceEdgeDots = <Offset>[
        Offset(12.5, 15.5),
        Offset(35.5, 15.5),
        Offset(12.5, 17.5),
        Offset(12.5, 18.5),
        Offset(13.5, 18.5),
        Offset(35.5, 18.5),
        Offset(13.5, 19.5),
        Offset(14.5, 19.5),
        Offset(34.5, 19.5),
        Offset(14.5, 20.5),
        Offset(15.5, 20.5),
      ];
      final faceEdgeHasTone = faceEdgeDots.any((point) {
        final index = point.dy.floor() * 48 + point.dx.floor();
        return !faceExclusion.contains(point) || toneSelectionMask[index] != 0;
      });
      if (selectedFacePixels < 80 ||
          faceEdgeHasTone ||
          toneSelectionMask[18 * 48 + 19] != 0 ||
          toneSelectionMask[19 * 48 + 30] != 0 ||
          toneSelectionMask[23 * 48 + 23] != 0) {
        throw StateError(
          'Pixel tone selection leaked into the face region '
          '($selectedFacePixels face dots excluded).',
        );
      }
      final selectedRatio = selectedTonePixels / toneSelectionMask.length;
      if (selectedRatio < 0.08 || selectedRatio > 0.35) {
        throw StateError(
          'Expected the crosshatch-shaped tone regions, got ${(selectedRatio * 100).toStringAsFixed(1)}% of the image',
        );
      }
      final toneEngine = ToneEngine();
      const pixelTones =
          <({String name, String id, String pattern, String label})>[
            (
              name: 'checker',
              id: 'Tone0007',
              pattern: 'ピクセル市松（1px）',
              label: '市松（1px）',
            ),
            (
              name: 'grid',
              id: 'Tone0008',
              pattern: 'ピクセル格子（1px）',
              label: '格子（1px）',
            ),
            (
              name: 'scatter',
              id: 'Tone0009',
              pattern: 'ピクセル散らし（1px）',
              label: '散らし（1px）',
            ),
            (
              name: 'stripe',
              id: 'Tone0048',
              pattern: 'ピクセルボーダー（横1px）',
              label: '横縞（1px）',
            ),
            (
              name: 'stripe-vertical',
              id: 'Tone0049',
              pattern: 'ピクセルストライプ（縦1px）',
              label: '縦縞（1px）',
            ),
            (
              name: 'stripe-diagonal',
              id: 'Tone0050',
              pattern: 'ピクセル斜め縞（1px）',
              label: '斜め縞（1px）',
            ),
            (
              name: 'diagonal',
              id: 'Tone0065',
              pattern: 'ピクセル斜め格子（1px）',
              label: '斜め格子（1px）',
            ),
            (name: 'brick', id: 'Tone0054', pattern: 'ピクセルレンガ', label: 'レンガ'),
            (
              name: 'dither',
              id: 'Tone0057',
              pattern: 'ピクセルディザ（細目・8×8・31%）',
              label: 'ディザ（8×8・31%）',
            ),
            (
              name: 'sand',
              id: 'Tone0052',
              pattern: 'ピクセル砂目 50%',
              label: '砂目（50%）',
            ),
          ];
      final toneDir = Directory(_toneOutput);
      if (toneDir.existsSync()) toneDir.deleteSync(recursive: true);
      toneDir.createSync(recursive: true);

      for (final item in pixelTones) {
        final tone = Tone(
          id: item.id,
          name: item.pattern,
          texturePath: 'assets/tones/${item.id}.png',
          pixelMode: true,
        );
        await ensureToneTextureLoaded(tone);
        final size = toneTileSize(tone);
        final texture = generateBuiltInToneTexture(tone, size: size);
        final output = toneEngine.drawToneStroke(
          points: [const Offset(24, 24)],
          brushSize: math.sqrt(48 * 48 + 48 * 48) * 2.1,
          color: const Color(0xFF302440),
          canvasData: Uint8List.fromList(pixelToneBase),
          canvasWidth: 48,
          canvasHeight: 48,
          toneTexture: texture,
          toneWidth: size,
          toneHeight: size,
          selectionMask: toneSelectionMask,
          opacity: 100,
        );
        // The mask limits changes to the exact regions used by the analogue
        // halftone/crosshatch comparison; everything outside stays untouched.
        for (var pixel = 0; pixel < toneSelectionMask.length; pixel++) {
          if (toneSelectionMask[pixel] != 0) continue;
          final i = pixel * 4;
          for (var channel = 0; channel < 4; channel++) {
            if (output[i + channel] != pixelToneBase[i + channel]) {
              throw StateError(
                'Pixel tone escaped its selected areas at pixel $pixel',
              );
            }
          }
        }
        await _writePng(
          output,
          48,
          48,
          File('$_toneOutput/pixel-tone-${item.name}.png'),
        );
      }

      effectSource.image.dispose();
      pixelSource.image.dispose();
      toneArtwork.image.dispose();
      // ignore: avoid_print
      print(
        'Rendered ${videos.length} FilterEngine animations, '
        'one 48px-square explicit-palette pixel-art sample and ${pixelTones.length} '
        'ToneEngine pixel-mode tone samples.',
      );
    },
  );
}

EffectFilterInstance _effect(
  String id,
  EffectFilterType type, {
  double param1 = 5,
  double param2 = 50,
  double param3 = 2,
  double param4 = 0,
  double param5 = 255,
  Color fadeColor = const Color(0xFF000000),
  PixelColorMode pixelColorMode = PixelColorMode.count,
  List<int> pixelExplicitColors = const [0xFF000000],
  bool pixelDither = true,
}) {
  return EffectFilterInstance(
    id: id,
    type: type,
    startFrame: 0,
    endFrame: _frameCount - 1,
    param1: param1,
    param2: param2,
    param3: param3,
    param4: param4,
    param5: param5,
    fadeColor: fadeColor,
    pixelColorMode: pixelColorMode,
    pixelExplicitColors: pixelExplicitColors,
    pixelDither: pixelDither,
  );
}

Uint8List _samplePixelGrid(
  Uint8List rgba,
  int width,
  int height, {
  required int cellSize,
}) {
  if (width <= 0 ||
      height <= 0 ||
      cellSize <= 0 ||
      width % cellSize != 0 ||
      height % cellSize != 0 ||
      rgba.length != width * height * 4) {
    throw ArgumentError('The pixel-art canvas must divide into whole cells.');
  }
  final columns = width ~/ cellSize;
  final rows = height ~/ cellSize;
  final result = Uint8List(columns * rows * 4);
  final half = cellSize ~/ 2;
  for (var cellY = 0; cellY < rows; cellY++) {
    for (var cellX = 0; cellX < columns; cellX++) {
      final source =
          ((cellY * cellSize + half) * width + cellX * cellSize + half) * 4;
      final target = (cellY * columns + cellX) * 4;
      for (var channel = 0; channel < 4; channel++) {
        final value = rgba[source + channel];
        result[target + channel] = value;
        // The app filter promises one flat colour/alpha per dot. Fail the
        // capture rather than publishing a jagged or partially mixed cell.
        for (var y = 0; y < cellSize; y++) {
          for (var x = 0; x < cellSize; x++) {
            final i =
                ((cellY * cellSize + y) * width + cellX * cellSize + x) * 4 +
                channel;
            if (rgba[i] != value) {
              throw StateError(
                'FilterEngine did not produce a solid pixel cell at '
                '($cellX, $cellY).',
              );
            }
          }
        }
      }
    }
  }
  return result;
}

Future<({Uint8List rgba, int width, int height, ui.Image image})> _decodeAsset(
  String path, {
  required int width,
  required int height,
}) async {
  final data = await rootBundle.load(path);
  final codec = await ui.instantiateImageCodec(
    data.buffer.asUint8List(),
    targetWidth: width,
    targetHeight: height,
  );
  final frame = await codec.getNextFrame();
  codec.dispose();
  final bytes = await frame.image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  );
  if (bytes == null) {
    frame.image.dispose();
    throw StateError('Could not decode RGBA bytes from $path');
  }
  return (
    rgba: Uint8List.fromList(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    ),
    width: frame.image.width,
    height: frame.image.height,
    image: frame.image,
  );
}

Future<void> _writePng(Uint8List rgba, int width, int height, File file) async {
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    width,
    height,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  final image = await completer.future;
  try {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) throw StateError('Could not encode ${file.path}');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(
      png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      flush: true,
    );
  } finally {
    image.dispose();
  }
}
