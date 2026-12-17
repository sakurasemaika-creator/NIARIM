import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show FlutterError, compute;
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;

import 'bounded_image_decode.dart';
import 'share_metadata_strip.dart';

/// Reads the original creative asset image from either the app bundle or a user file.
Future<Uint8List?> readCreativeImageSource(String path) async {
  if (path.startsWith('assets/')) {
    try {
      final data = await rootBundle.load(path);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } on FlutterError {
      return null;
    }
  }
  final file = File(path);
  if (!await file.exists()) return null;
  // Never hold an unbounded file in memory whole.
  if (await file.length() > maxImageFileBytes) return null;
  return file.readAsBytes();
}

/// [readCreativeImageSource] for a file that leaves this device
/// (brush/tone/stamp export, shared-asset card, transfer bundle):
/// personal metadata such as EXIF position is stripped byte-level,
/// keeping only the orientation value so the picture looks the same
/// on the receiving side. See [stripShareMetadata].
Future<Uint8List?> readCreativeImageForShare(String path) async {
  final bytes = await readCreativeImageSource(path);
  return bytes == null ? null : stripShareMetadata(bytes);
}

/// Stores imported artwork as RGBA PNG, preserving its original colors and alpha.
Future<void> copyCreativeImageAsPng(String source, String destination) async {
  final bytes = await readCreativeImageSource(source);
  if (bytes == null) throw const FormatException('Image file not found');
  await File(destination).writeAsBytes(await encodeCreativePng(bytes));
}

/// Already-normalized PNGs can be kept byte for byte — but only
/// within the artwork bound: a dimension-bomb PNG kept as-is would
/// be stored and decoded at full size later, so past the bound it
/// goes through the bounded decode and is stored scaled down.
Future<Uint8List> encodeCreativePng(Uint8List bytes) async {
  if (bytes.length > maxImageFileBytes) {
    throw const FormatException('Image file is too large');
  }
  final dimensions = imageDimensionsFromHeader(bytes);
  if (bytes.length > 26 &&
      img.PngDecoder().isValidFile(bytes) &&
      (bytes[25] == 6 || bytes[25] == 4) &&
      dimensions != null &&
      ImageDecodeLimits.artwork.contains(dimensions.$1, dimensions.$2)) {
    // Kept byte for byte apart from personal metadata: a PNG text or
    // eXIf chunk from the source photo must not be stored and later
    // handed on when the asset is shared.
    return stripShareMetadata(bytes);
  }
  final image = await decodeBoundedImage(bytes, ImageDecodeLimits.artwork);
  try {
    final rgba = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    if (rgba == null) {
      throw const FormatException('Image could not be decoded');
    }
    // PNG encoding a multi-megapixel image synchronously froze the
    // UI; run it off the UI isolate.
    return await compute(_encodePngOffUiIsolate, (
      rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes),
      image.width,
      image.height,
    ));
  } finally {
    image.dispose();
  }
}

Uint8List _encodePngOffUiIsolate((Uint8List, int, int) input) =>
    creativePngFromRgba(input.$1, input.$2, input.$3);

Uint8List creativePngFromRgba(Uint8List rgba, int width, int height) =>
    img.encodePng(
      img.Image.fromBytes(
        width: width,
        height: height,
        bytes: rgba.buffer,
        bytesOffset: rgba.offsetInBytes,
        numChannels: 4,
      ),
    );

/// Reads old exports without dropping the asset if its image cannot be decoded.
Future<String> restoreCreativeImage(
  List<int> original,
  String destinationWithoutExtension,
  String originalExtension,
) async {
  final (bytes, extension) = await normalizeRestoredCreativeImage(
    original,
    originalExtension,
  );
  final file = File('$destinationWithoutExtension.$extension');
  await file.writeAsBytes(bytes);
  return file.path;
}

Future<(List<int>, String)> normalizeRestoredCreativeImage(
  List<int> original,
  String originalExtension,
) async {
  try {
    return (await encodeCreativePng(Uint8List.fromList(original)), 'png');
  } on Exception {
    return (original, originalExtension);
  }
}

/// Normalizes legacy user files when they are readable. A failed conversion
/// leaves both the original reference and original file intact.
Future<String> migrateCreativeImage(String path) async {
  if (path.startsWith('assets/') || path.endsWith('.rgba.png')) return path;
  try {
    final original = await readCreativeImageSource(path);
    if (original == null) return path;
    final png = await encodeCreativePng(original);
    if (identical(original, png) && path.toLowerCase().endsWith('.png')) {
      return path;
    }
    final destination = File('$path.rgba.png');
    await destination.writeAsBytes(png, flush: true);
    return destination.path;
  } on Exception {
    return path;
  }
}
