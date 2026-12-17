import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/utils/bounded_image_decode.dart';
import 'package:niarim/utils/creative_image_source.dart';

Uint8List _pngHeader(int width, int height) {
  final bytes = Uint8List(33);
  bytes.setAll(0, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  bytes.setAll(8, [0, 0, 0, 13]);
  bytes.setAll(12, 'IHDR'.codeUnits);
  ByteData.sublistView(bytes).setUint32(16, width);
  ByteData.sublistView(bytes).setUint32(20, height);
  return bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('imageDimensionsFromHeader', () {
    test('reads PNG dimensions without decoding pixels', () {
      expect(imageDimensionsFromHeader(_pngHeader(20000, 20000)), (
        20000,
        20000,
      ));
    });

    test('reads GIF, BMP, WebP and JPEG dimensions', () {
      final gif = Uint8List(10)
        ..setAll(0, 'GIF89a'.codeUnits)
        ..[6] = 0x40
        ..[7] =
            0x1f // 8000 little-endian
        ..[8] = 0xd0
        ..[9] = 0x07; // 2000
      expect(imageDimensionsFromHeader(gif), (8000, 2000));

      final bmp = Uint8List(26)
        ..setAll(0, 'BM'.codeUnits)
        ..[14] = 40;
      ByteData.sublistView(bmp).setInt32(18, 9000, Endian.little);
      ByteData.sublistView(bmp).setInt32(22, -3000, Endian.little);
      expect(imageDimensionsFromHeader(bmp), (9000, 3000));

      final webp = Uint8List(30)
        ..setAll(0, 'RIFF'.codeUnits)
        ..setAll(8, 'WEBP'.codeUnits)
        ..setAll(12, 'VP8X'.codeUnits);
      // Stored as dimension - 1, 24-bit little-endian.
      webp[24] = 19999 & 0xff;
      webp[25] = (19999 >> 8) & 0xff;
      webp[26] = (19999 >> 16) & 0xff;
      webp[27] = 9999 & 0xff;
      webp[28] = (9999 >> 8) & 0xff;
      webp[29] = (9999 >> 16) & 0xff;
      expect(imageDimensionsFromHeader(webp), (20000, 10000));

      final jpeg = Uint8List.fromList([
        0xff, 0xd8, // SOI
        0xff, 0xe0, 0x00, 0x10, // APP0, 16 bytes
        ...List.filled(14, 0),
        0xff, 0xc0, 0x00, 0x11, 0x08, // SOF0, precision 8
        0x1b, 0x58, // height 7000
        0x2e, 0xe0, // width 12000
        0x03, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      ]);
      expect(imageDimensionsFromHeader(jpeg), (12000, 7000));
    });

    test('returns null for unknown or truncated data', () {
      expect(imageDimensionsFromHeader(Uint8List(0)), isNull);
      expect(
        imageDimensionsFromHeader(Uint8List.fromList('not an image'.codeUnits)),
        isNull,
      );
    });
  });

  group('ImageDecodeLimits', () {
    test('ordinary illustration sizes stay at original size', () {
      expect(ImageDecodeLimits.artwork.contains(4000, 3000), isTrue);
      expect(ImageDecodeLimits.artwork.targetSize(4000, 3000), (4000, 3000));
      expect(ImageDecodeLimits.preview.contains(1920, 1080), isTrue);
    });

    test('a dimension bomb is scaled inside both bounds', () {
      for (final limits in [
        ImageDecodeLimits.artwork,
        ImageDecodeLimits.reference,
        ImageDecodeLimits.preview,
        ImageDecodeLimits.watermark,
      ]) {
        final (width, height) = limits.targetSize(20000, 20000);
        expect(width, lessThanOrEqualTo(limits.maxEdge));
        expect(height, lessThanOrEqualTo(limits.maxEdge));
        expect(width * height, lessThanOrEqualTo(limits.maxPixels));
        expect(limits.contains(width, height), isTrue);
      }
      // A wide strip is bounded by the edge, not only by pixels.
      final (stripWidth, stripHeight) = ImageDecodeLimits.artwork.targetSize(
        100000,
        100,
      );
      expect(stripWidth, lessThanOrEqualTo(8192));
      expect(stripHeight, greaterThan(0));
    });

    test('ensureImageWithinLimits rejects a bomb from its header', () {
      expect(
        () => ensureImageWithinLimits(
          _pngHeader(20000, 20000),
          ImageDecodeLimits.watermark,
          errorMessage: 'too large',
        ),
        throwsFormatException,
      );
      ensureImageWithinLimits(
        _pngHeader(4096, 4096),
        ImageDecodeLimits.watermark,
        errorMessage: 'too large',
      );
    });
  });

  group('decodeBoundedImage', () {
    test('decodes an in-bounds image at original size', () async {
      final png = img.encodePng(img.Image(width: 64, height: 32));
      final image = await decodeBoundedImage(png, ImageDecodeLimits.artwork);
      addTearDown(image.dispose);
      expect((image.width, image.height), (64, 32));
    });

    test('scales an over-bounds image down instead of full size', () async {
      final png = img.encodePng(img.Image(width: 9000, height: 100));
      final image = await decodeBoundedImage(png, ImageDecodeLimits.artwork);
      addTearDown(image.dispose);
      expect(image.width, lessThanOrEqualTo(8192));
      expect(image.width * image.height, lessThanOrEqualTo(16 * 1024 * 1024));
    });

    test('preview bound scales a large photo down', () async {
      final png = img.encodePng(img.Image(width: 3000, height: 2000));
      final image = await decodeBoundedImage(png, ImageDecodeLimits.preview);
      addTearDown(image.dispose);
      expect(image.width, lessThanOrEqualTo(2048));
      expect(image.height, lessThanOrEqualTo(2048));
    });
  });

  group('encodeCreativePng', () {
    test('keeps an in-bounds RGBA PNG byte for byte', () async {
      // numChannels: 4 makes it an RGBA PNG (colour type 6); the
      // default 3-channel image encodes as RGB and is re-encoded.
      final png = img.encodePng(
        img.Image(width: 40, height: 20, numChannels: 4),
      );
      expect(await encodeCreativePng(png), same(png));
    });

    test('stores an over-bounds PNG scaled down, not as-is', () async {
      final png = img.encodePng(img.Image(width: 9000, height: 10));
      final stored = await encodeCreativePng(png);
      expect(stored, isNot(same(png)));
      final dimensions = imageDimensionsFromHeader(stored)!;
      expect(
        ImageDecodeLimits.artwork.contains(dimensions.$1, dimensions.$2),
        isTrue,
      );
    });
  });
}
