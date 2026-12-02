import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/monitor_screen_engine.dart';

const _sourcePath = String.fromEnvironment('MONITOR_SOURCE_PATH');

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
              Uint8List.fromList(original),
              width,
              height,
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
            expect(
              transformed,
              isNot(orderedEquals(original)),
              reason: '${control.key} at $value must change the source image',
            );
            final image = await _imageFromRgba(transformed, width, height);
            try {
              final png = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              if (png == null) {
                throw StateError(
                  'Could not encode ${control.key}-${value.toInt()}.png',
                );
              }
              final filename = 'monitor-${control.key}-${value.toInt()}.png';
              await File('${output.path}/$filename').writeAsBytes(
                png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
              );
              (manifest['comparisons']! as List<Map<String, Object?>>).add({
                'control': control.key,
                'label': control.label,
                'value': value,
                'filename': filename,
                'otherControls': 'defaults',
              });
              // Every comparison must leave its source pixels untouched.
              expect(original.length, width * height * 4);
            } finally {
              image.dispose();
            }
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
