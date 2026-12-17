import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Upper bounds for decoding an image the user (or another person's file)
/// supplied.
///
/// A tiny compressed file can declare enormous dimensions (a
/// 20000x20000 PNG is a few hundred kilobytes but 1.6 GB as RGBA), and
/// decoding it at full size kills the app with a native out-of-memory
/// error that no `catch` can intercept. Every import path therefore
/// decodes through [decodeBoundedImage] (or rejects through
/// [ensureImageWithinLimits]) instead of `ui.instantiateImageCodec`
/// directly.
///
/// The bounds are sized so ordinary illustration work is untouched:
/// artwork a few thousand pixels on a side decodes at its original
/// size, and only images past the bound are scaled down to fit it
/// (never rejected, except where a format already had a hard limit).
/// [maxPixels] is the memory bound: at 4 bytes per pixel,
/// 16 Mi pixels is 64 MiB of RGBA, which a low-end phone can hold
/// beside the canvas; the previous unbounded decode had no ceiling
/// at all. [maxEdge] additionally keeps a very wide or tall strip
/// (e.g. 100000x100) from producing a texture no GPU accepts, and
/// matches the sizes the app already used elsewhere: 4096 is the
/// shared-asset-card limit, 2048 the square-crop decode limit, and
/// 8192 twice the card limit for artwork placed on a canvas (canvas
/// creation itself caps at 1920, times a scale of at most 10).
class ImageDecodeLimits {
  const ImageDecodeLimits({required this.maxEdge, required this.maxPixels});

  /// Artwork brought onto a canvas or stored as a brush/stamp/tone:
  /// kept at original size up to 8192px on a side and 16 Mi pixels
  /// (64 MiB RGBA), scaled down past that.
  static const artwork = ImageDecodeLimits(
    maxEdge: 8192,
    maxPixels: 16 * 1024 * 1024,
  );

  /// A reference picture shown beside the canvas for looking at
  /// (zoomed at most 6x in a window at most 520px wide): 4096px on a
  /// side, 8 Mi pixels (32 MiB RGBA).
  static const reference = ImageDecodeLimits(
    maxEdge: 4096,
    maxPixels: 8 * 1024 * 1024,
  );

  /// Small previews and colour picking, where the picture is only
  /// ever shown a few hundred pixels wide: 2048px on a side (the
  /// square-crop dialog's existing decode limit), 4 Mi pixels
  /// (16 MiB RGBA).
  static const preview = ImageDecodeLimits(
    maxEdge: 2048,
    maxPixels: 4 * 1024 * 1024,
  );

  /// Watermarks and shared-asset-card source images, which already
  /// had a hard 4096px-per-side limit: the same edge, with the pixel
  /// bound 4096x4096 implies.
  static const watermark = ImageDecodeLimits(
    maxEdge: 4096,
    maxPixels: 16 * 1024 * 1024,
  );

  final int maxEdge;
  final int maxPixels;

  bool contains(int width, int height) =>
      width > 0 &&
      height > 0 &&
      width <= maxEdge &&
      height <= maxEdge &&
      width.toDouble() * height <= maxPixels;

  /// The size an image of [width]x[height] is decoded at: itself when
  /// within bounds, otherwise scaled down (aspect kept) to fit both.
  (int, int) targetSize(int width, int height) {
    if (contains(width, height)) return (width, height);
    final scale = math.min(
      maxEdge / math.max(width, height),
      math.sqrt(maxPixels / (width.toDouble() * height)),
    );
    return (
      math.max(1, (width * scale).floor()),
      math.max(1, (height * scale).floor()),
    );
  }
}

/// Largest image file read into memory whole. Dimension bounds stop
/// the decode from exploding, but the compressed bytes themselves are
/// also held; 128 MiB matches the single-entry bound the archive
/// security limits already use for received files, and is far above
/// any ordinary illustration file (thumbnails cap at 10 MiB).
const int maxImageFileBytes = 128 * 1024 * 1024;

/// The dimensions declared in [bytes]' header, without decoding any
/// pixels, or null when the format is not one whose header is parsed
/// here (PNG, JPEG, GIF, WebP, BMP — the formats the pickers offer).
/// Callers must still bound the decode for a null result:
/// [decodeBoundedImage] does.
(int, int)? imageDimensionsFromHeader(Uint8List bytes) {
  if (bytes.length < 10) return null;
  // PNG: 8-byte signature, then the IHDR chunk (length, type, w, h).
  if (bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4e &&
      bytes[3] == 0x47) {
    if (bytes.length < 24) return null;
    return (_be32(bytes, 16), _be32(bytes, 20));
  }
  // GIF: "GIF8" then logical screen width/height, little-endian.
  if (bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) {
    return (_le16(bytes, 6), _le16(bytes, 8));
  }
  // BMP: "BM", then a DIB header whose size says where w/h live.
  if (bytes[0] == 0x42 && bytes[1] == 0x4d && bytes.length >= 26) {
    final dibSize = _le32(bytes, 14);
    if (dibSize >= 40) {
      return (_le32(bytes, 18).abs(), _le32(bytes, 22).abs());
    }
    if (dibSize == 12) return (_le16(bytes, 18), _le16(bytes, 20));
    return null;
  }
  // WebP: "RIFF"...."WEBP" then a VP8 / VP8L / VP8X chunk.
  if (bytes.length >= 30 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    final chunk = String.fromCharCodes(bytes.sublist(12, 16));
    if (chunk == 'VP8X') {
      return (1 + _le24(bytes, 24), 1 + _le24(bytes, 27));
    }
    if (chunk == 'VP8L' && bytes[20] == 0x2f) {
      final width = 1 + (((bytes[22] & 0x3f) << 8) | bytes[21]);
      final height =
          1 +
          (((bytes[24] & 0x0f) << 10) | (bytes[23] << 2) | (bytes[22] >> 6));
      return (width, height);
    }
    if (chunk == 'VP8 ' &&
        bytes[23] == 0x9d &&
        bytes[24] == 0x01 &&
        bytes[25] == 0x2a) {
      return (_le16(bytes, 26) & 0x3fff, _le16(bytes, 28) & 0x3fff);
    }
    return null;
  }
  // JPEG: walk the marker segments to the start-of-frame, which
  // carries the dimensions. Entropy data (after SOS) is never read.
  if (bytes[0] == 0xff && bytes[1] == 0xd8) {
    var pos = 2;
    while (pos + 4 <= bytes.length) {
      if (bytes[pos] != 0xff) return null;
      var marker = bytes[pos + 1];
      // Skip padding 0xff bytes before the marker code.
      while (marker == 0xff && pos + 2 < bytes.length) {
        pos++;
        marker = bytes[pos + 1];
      }
      // Standalone markers carry no length; SOS starts the scan data,
      // so dimensions after it are not in a header any more.
      if (marker == 0xd8 ||
          marker == 0x01 ||
          (0xd0 <= marker && marker <= 0xd7)) {
        pos += 2;
        continue;
      }
      if (marker == 0xda || marker == 0xd9) return null;
      final length = (bytes[pos + 2] << 8) | bytes[pos + 3];
      if (length < 2) return null;
      final isStartOfFrame =
          0xc0 <= marker &&
          marker <= 0xcf &&
          marker != 0xc4 &&
          marker != 0xc8 &&
          marker != 0xcc;
      if (isStartOfFrame) {
        if (pos + 9 > bytes.length) return null;
        final height = (bytes[pos + 5] << 8) | bytes[pos + 6];
        final width = (bytes[pos + 7] << 8) | bytes[pos + 8];
        return (width, height);
      }
      pos += 2 + length;
    }
    return null;
  }
  return null;
}

/// Decodes the first frame of [bytes], scaled down to [limits] when
/// the declared dimensions exceed them, so the decoded RGBA never
/// grows past the bound however small the compressed file is. An
/// image within bounds decodes at its original size. Throws whatever
/// the codec throws for a file that is not a readable image.
Future<ui.Image> decodeBoundedImage(
  Uint8List bytes,
  ImageDecodeLimits limits,
) async {
  final dimensions = imageDimensionsFromHeader(bytes);
  final ui.Codec codec;
  if (dimensions == null) {
    // A format whose header is not parsed above: let the codec scale
    // into a square box (aspect kept, never upscaled, as the
    // square-crop dialog already does). The box side is the smaller
    // of the edge bound and the pixel bound's square root, so both
    // bounds hold even without knowing the declared size.
    final box = math.min(limits.maxEdge, math.sqrt(limits.maxPixels).floor());
    codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: box,
      targetHeight: box,
      allowUpscaling: false,
    );
  } else if (limits.contains(dimensions.$1, dimensions.$2)) {
    codec = await ui.instantiateImageCodec(bytes);
  } else {
    final (targetWidth, targetHeight) = limits.targetSize(
      dimensions.$1,
      dimensions.$2,
    );
    codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      allowUpscaling: false,
    );
  }
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

/// Rejects [bytes] with a [FormatException] when its declared
/// dimensions exceed [limits], before any pixel is decoded. For
/// formats whose header is not parsed the dimensions are unknown
/// here; the caller must still decode through [decodeBoundedImage]
/// (or a 1x1 validation decode) so nothing unbounded is allocated.
void ensureImageWithinLimits(
  Uint8List bytes,
  ImageDecodeLimits limits, {
  required String errorMessage,
}) {
  final dimensions = imageDimensionsFromHeader(bytes);
  if (dimensions != null && !limits.contains(dimensions.$1, dimensions.$2)) {
    throw FormatException(errorMessage);
  }
}

int _be32(Uint8List bytes, int offset) =>
    (bytes[offset] << 24) |
    (bytes[offset + 1] << 16) |
    (bytes[offset + 2] << 8) |
    bytes[offset + 3];

int _le16(Uint8List bytes, int offset) =>
    bytes[offset] | (bytes[offset + 1] << 8);

int _le24(Uint8List bytes, int offset) =>
    bytes[offset] | (bytes[offset + 1] << 8) | (bytes[offset + 2] << 16);

int _le32(Uint8List bytes, int offset) {
  final value =
      bytes[offset] |
      (bytes[offset + 1] << 8) |
      (bytes[offset + 2] << 16) |
      (bytes[offset + 3] << 24);
  // BMP heights are signed (negative means top-down rows).
  return value >= 0x80000000 ? value - 0x100000000 : value;
}
