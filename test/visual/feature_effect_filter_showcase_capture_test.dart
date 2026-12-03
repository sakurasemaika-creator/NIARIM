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

  test('render feature samples with the production FilterEngine and ToneEngine',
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
      for (final sample in <({
        AnimatedNoiseKind kind,
        double strength,
        double amount,
        double size,
      })>[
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
          File('${directory.path}/frame-${frame.toString().padLeft(3, '0')}.png'),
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
    await _writePng(
      explicitPixelArt,
      pixelSource.width,
      pixelSource.height,
      File('$_effectOutput/dot-color-explicit.png'),
    );

    // The base line art is shared with the analog tone comparison samples.
    // Each 1-bit texture is generated by NIARIM's own built-in pixel-pattern
    // definitions and drawn by the production ToneEngine in pixel mode.
    final toneSource = await _decodeAsset(
      'assets/tips/captures/feature-tone-lineart.webp',
      width: 346,
      height: 464,
    );
    // The halftone reference is the former source of the selection mask.
    // It only contains sparse dots, so using its alpha difference as a mask
    // accidentally restricted the pixel tones to those dots. Instead, trace
    // the filled areas shown by the crosshatch sample: the hair, neck patch
    // and right-side garment panel. ToneEngine then repeats each pixel
    // pattern evenly across every pixel inside those regions.
    final toneSelectionMask = Uint8List(toneSource.width * toneSource.height);
    final toneRegions = <ui.Path>[
      // Hair cap, inside the outer hair contour and along the zig-zag fringe.
      ui.Path()
        ..moveTo(54, 158)
        ..lineTo(51, 121)
        ..lineTo(56, 86)
        ..lineTo(70, 56)
        ..lineTo(88, 36)
        ..lineTo(116, 24)
        ..lineTo(151, 20)
        ..lineTo(192, 20)
        ..lineTo(235, 23)
        ..lineTo(269, 33)
        ..lineTo(291, 55)
        ..lineTo(300, 85)
        ..lineTo(301, 122)
        ..lineTo(297, 163)
        ..lineTo(233, 101)
        ..lineTo(171, 143)
        ..lineTo(130, 100)
        ..close(),
      // Narrow shaded strands under the fringe at both temples.
      ui.Path()
        ..moveTo(55, 160)
        ..lineTo(77, 176)
        ..lineTo(94, 199)
        ..lineTo(87, 205)
        ..lineTo(69, 190)
        ..lineTo(56, 175)
        ..close(),
      ui.Path()
        ..moveTo(298, 164)
        ..lineTo(286, 183)
        ..lineTo(274, 198)
        ..lineTo(265, 199)
        ..lineTo(278, 180)
        ..lineTo(292, 167)
        ..close(),
      // The triangular neck shadow below the face.
      ui.Path()
        ..moveTo(132, 264)
        ..lineTo(211, 264)
        ..lineTo(171, 290)
        ..close(),
      // Crosshatched panel on the right side of the garment.
      ui.Path()
        ..moveTo(230, 266)
        ..lineTo(272, 266)
        ..lineTo(329, 404)
        ..lineTo(256, 417)
        ..close(),
    ];
    for (var y = 0; y < toneSource.height; y++) {
      for (var x = 0; x < toneSource.width; x++) {
        final point = Offset(x + 0.5, y + 0.5);
        if (toneRegions.any((region) => region.contains(point))) {
          toneSelectionMask[y * toneSource.width + x] = 255;
        }
      }
    }
    final selectedTonePixels = toneSelectionMask.where((value) => value != 0).length;
    final selectedRatio = selectedTonePixels / toneSelectionMask.length;
    if (selectedRatio < 0.08 || selectedRatio > 0.35) {
      throw StateError(
        'Expected the crosshatch-shaped tone regions, got ${(selectedRatio * 100).toStringAsFixed(1)}% of the image',
      );
    }
    final toneEngine = ToneEngine();
    const pixelTones = <({
      String name,
      String id,
      String pattern,
      String label,
    })>[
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
      (
        name: 'brick',
        id: 'Tone0054',
        pattern: 'ピクセルレンガ',
        label: 'レンガ',
      ),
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
        points: [Offset(toneSource.width / 2, toneSource.height / 2)],
        brushSize: math.sqrt(
              toneSource.width * toneSource.width +
                  toneSource.height * toneSource.height,
            ) *
            2.1,
        color: const Color(0xFF302440),
        canvasData: Uint8List.fromList(toneSource.rgba),
        canvasWidth: toneSource.width,
        canvasHeight: toneSource.height,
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
          if (output[i + channel] != toneSource.rgba[i + channel]) {
            throw StateError('Pixel tone escaped its selected areas at pixel $pixel');
          }
        }
      }
      await _writePng(
        output,
        toneSource.width,
        toneSource.height,
        File('$_toneOutput/pixel-tone-${item.name}.png'),
      );
    }

    effectSource.image.dispose();
    pixelSource.image.dispose();
    toneSource.image.dispose();
    // ignore: avoid_print
    print(
      'Rendered ${videos.length} FilterEngine animations, '
      'one 48px-square explicit-palette pixel-art sample and ${pixelTones.length} '
      'ToneEngine pixel-mode tone samples.',
    );
  });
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

Future<void> _writePng(
  Uint8List rgba,
  int width,
  int height,
  File file,
) async {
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
