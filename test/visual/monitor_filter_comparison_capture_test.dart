import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/monitor_screen_engine.dart';

const _sourcePath = String.fromEnvironment('MONITOR_SOURCE_PATH');

/// The comparisons are made on the artwork spread over a 1080×1080 canvas,
/// a usual canvas in the app: the screen's pixels are measured against the
/// canvas, and at the website's 400 px a few settings would leave them finer
/// than a canvas pixel can draw (sizes 0 and 30 come out the same). Each
/// comparison shows the left eye and the hair's edge at twice the canvas's
/// pixels, so the stripes and dots stay visible at the page's small sizes.
const int _canvasSide = 1080;
const int _cropLeft = 240, _cropTop = 300, _cropSide = 200, _zoom = 2;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'capture monitor draw-filter slider values from the website original artwork',
    (tester) async {
      await tester.runAsync(() async {
        if (_sourcePath.isEmpty) {
          throw StateError(
            'Pass --dart-define=MONITOR_SOURCE_PATH=<website image path>.',
          );
        }
        final sourceFile = File(_sourcePath);
        if (!sourceFile.existsSync()) {
          throw StateError('Website source artwork not found: $_sourcePath');
        }

        final codec = await ui.instantiateImageCodec(
          await sourceFile.readAsBytes(),
        );
        final frame = await codec.getNextFrame();
        final sourceImage = frame.image;
        final sourceBytes = await sourceImage.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        if (sourceBytes == null) {
          sourceImage.dispose();
          codec.dispose();
          throw StateError('Could not decode website source artwork.');
        }
        final width = sourceImage.width;
        final height = sourceImage.height;
        final original = Uint8List.fromList(
          sourceBytes.buffer.asUint8List(
            sourceBytes.offsetInBytes,
            sourceBytes.lengthInBytes,
          ),
        );

        final output = Directory('build/monitor-filter-captures')
          ..createSync(recursive: true);
        await File('${output.path}/monitor-original.png').writeAsBytes(
          (await sourceImage.toByteData(
            format: ui.ImageByteFormat.png,
          ))!.buffer.asUint8List(),
        );

        // The whole artwork at the defaults, for the list of filters.
        await _writePng(
          MonitorScreenEngine.apply(
            Uint8List.fromList(original),
            width,
            height,
            flicker: 0,
            frameIndex: 0,
          ),
          width,
          height,
          '${output.path}/monitor-overview.png',
        );

        final canvas = await _spread(sourceImage, _canvasSide);

        const controls = <_Control>[
          _Control(
            key: 'size',
            label: '画素の大きさ',
            values: [0, kMonitorDefaultSize, 100],
          ),
          _Control(
            key: 'distance',
            label: '見る距離',
            values: [0, kMonitorDefaultDistance, 100],
          ),
          _Control(
            key: 'glow',
            label: '光のにじみ',
            values: [0, kMonitorDefaultGlow, 100],
          ),
          _Control(
            key: 'vignette',
            label: '周辺減光',
            values: [0, kMonitorDefaultVignette, 100],
          ),
        ];

        final manifest = <String, Object?>{
          'source': _sourcePath,
          'engine': 'MonitorScreenEngine.apply',
          'canvas': [_canvasSide, _canvasSide],
          'shown': {
            'crop': [_cropLeft, _cropTop, _cropSide, _cropSide],
            'zoom': _zoom,
          },
          'overview': 'monitor-overview.png (the 400 px artwork, defaults)',
          'otherSettings': {
            'size': kMonitorDefaultSize,
            'distance': kMonitorDefaultDistance,
            'glow': kMonitorDefaultGlow,
            'vignette': kMonitorDefaultVignette,
            'flicker': 0,
          },
          'comparisons': <Map<String, Object?>>[],
        };

        for (final control in controls) {
          for (final value in control.values) {
            final transformed = MonitorScreenEngine.apply(
              Uint8List.fromList(canvas),
              _canvasSide,
              _canvasSide,
              size: control.key == 'size' ? value : kMonitorDefaultSize,
              distance: control.key == 'distance'
                  ? value
                  : kMonitorDefaultDistance,
              glow: control.key == 'glow' ? value : kMonitorDefaultGlow,
              vignette: control.key == 'vignette'
                  ? value
                  : kMonitorDefaultVignette,
              flicker: 0,
              frameIndex: 0,
            );
            final shown = _zoomedCrop(transformed);
            expect(
              shown,
              isNot(orderedEquals(_zoomedCrop(canvas))),
              reason: '${control.key} at $value must change the source image',
            );
            final filename = 'monitor-${control.key}-${value.toInt()}.png';
            await _writePng(
              shown,
              _cropSide * _zoom,
              _cropSide * _zoom,
              '${output.path}/$filename',
            );
            (manifest['comparisons']! as List<Map<String, Object?>>).add({
              'control': control.key,
              'label': control.label,
              'value': value,
              'filename': filename,
              'otherControls': 'defaults',
            });
          }
        }

        await File(
          '${output.path}/manifest.json',
        ).writeAsString(const JsonEncoder.withIndent('  ').convert(manifest));
        sourceImage.dispose();
        codec.dispose();
      });
    },
    timeout: const Timeout(Duration(minutes: 5)),
    // Webサイトの元の絵を--dart-define=MONITOR_SOURCE_PATH=<画像の場所>で
    // 渡したときだけ撮る（ほかの撮影のtestと同じく、渡さない全件のtestでは
    // 流さない）。
    skip: _sourcePath.isEmpty,
  );
}

/// [image] drawn over a [side]×[side] canvas (smoothly scaled), as RGBA.
Future<Uint8List> _spread(ui.Image image, int side) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImageRect(
    image,
    ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()),
    ui.Paint()..filterQuality = ui.FilterQuality.high,
  );
  final picture = recorder.endRecording();
  final spread = await picture.toImage(side, side);
  picture.dispose();
  final bytes = await spread.toByteData(format: ui.ImageByteFormat.rawRgba);
  spread.dispose();
  return Uint8List.fromList(
    bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
  );
}

/// The shown part of a canvas's [rgba]: the crop, each pixel [_zoom] times.
Uint8List _zoomedCrop(Uint8List rgba) {
  const out = _cropSide * _zoom;
  final shown = Uint8List(out * out * 4);
  for (var y = 0; y < out; y++) {
    final row = (_cropTop + y ~/ _zoom) * _canvasSide;
    for (var x = 0; x < out; x++) {
      final from = (row + _cropLeft + x ~/ _zoom) * 4;
      final to = (y * out + x) * 4;
      for (var c = 0; c < 4; c++) {
        shown[to + c] = rgba[from + c];
      }
    }
  }
  return shown;
}

Future<void> _writePng(
  Uint8List rgba,
  int width,
  int height,
  String path,
) async {
  final image = await _imageFromRgba(rgba, width, height);
  try {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) throw StateError('Could not encode $path');
    await File(path).writeAsBytes(
      png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
    );
  } finally {
    image.dispose();
  }
}

Future<ui.Image> _imageFromRgba(Uint8List rgba, int width, int height) {
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    width,
    height,
    ui.PixelFormat.rgba8888,
    completer.complete,
    rowBytes: width * 4,
  );
  return completer.future;
}

class _Control {
  const _Control({
    required this.key,
    required this.label,
    required this.values,
  });

  final String key;
  final String label;
  final List<double> values;
}
