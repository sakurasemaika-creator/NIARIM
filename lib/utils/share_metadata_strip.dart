import 'dart:typed_data';

/// Removes personal metadata (EXIF GPS position, capture time, camera
/// make/model, XMP, IPTC, PNG text chunks, container title/location tags
/// and the like) from a file that is about to be handed to another
/// person: bundled materials in a `.niashare`, brush/tone/stamp images,
/// shared-asset cards and transfer (`.niatra`) images.
///
/// The removal is byte-level surgery, never a re-encode, so image and
/// audio quality and file size class stay exactly as they were:
///
/// - JPEG: APP1 (EXIF/XMP), APP12/APP13 (Ducky/Photoshop IPTC), other
///   APPn except JFIF (APP0), ICC profile (APP2) and Adobe (APP14), and
///   COM segments are dropped; the compressed scan is copied verbatim.
/// - PNG: `eXIf`, `tEXt`, `zTXt`, `iTXt` and `tIME` chunks are dropped.
/// - WebP: `EXIF` and `XMP ` chunks are dropped and the VP8X feature
///   flags cleared.
/// - GIF: comment, plain-text and application extensions other than the
///   NETSCAPE/ANIMEXTS looping extension are dropped.
/// - MP4/MOV/M4A family: `udta`/`meta` boxes under `moov`/`trak` and
///   top-level/`moov` `uuid` boxes are turned into same-size `free`
///   boxes with zeroed payload, so every `stco`/`co64` offset stays
///   valid and the media data is untouched. (Creation times in
///   `mvhd`/`tkhd`/`mdhd` remain; they are needed for playback timing
///   displays and carry no position.)
/// - MP3: ID3v2, APEv2 and ID3v1 tags are dropped.
/// - FLAC: metadata blocks other than STREAMINFO and SEEKTABLE are
///   dropped (Vorbis comments, pictures, application data).
/// - WAV: `LIST`, `bext`, `iXML`, `ID3 ` and similar info chunks are
///   dropped. AIFF: NAME/AUTH/copyright/annotation/comment chunks are
///   dropped.
/// - BMP carries no EXIF-style metadata and is returned as-is.
///
/// Orientation is the one EXIF field that changes how the picture
/// looks, so when a JPEG/PNG/WebP carries an orientation other than 1
/// a minimal EXIF block holding only that orientation value is kept in
/// place of the original. Orientation alone identifies nobody.
///
/// Formats whose metadata cannot be removed without re-encoding or
/// rewriting internal offsets — HEIC/HEIF/AVIF (the `meta` box is the
/// image directory), TIFF, OGG/Opus (comment header inside CRC'd
/// pages), MKV/WebM and WMA — are returned unchanged. Callers and the
/// privacy documentation must not claim those are stripped.
///
/// A file that does not parse as its sniffed format is returned
/// unchanged rather than corrupted: a broken material stays broken in
/// the same way on the receiving side instead of becoming a different
/// broken file. The format is sniffed from magic bytes, not from the
/// file name, so a renamed photo is still stripped.
Uint8List stripShareMetadata(Uint8List bytes) {
  final stripped = _stripShareMetadata(bytes);
  // Nothing was removed: hand back the very same bytes, so callers
  // that keep an already-normalized file byte for byte (and check
  // identity) are not handed a needless copy.
  if (stripped.length == bytes.length) {
    var same = true;
    for (var i = 0; i < bytes.length; i++) {
      if (stripped[i] != bytes[i]) {
        same = false;
        break;
      }
    }
    if (same) return bytes;
  }
  return stripped;
}

Uint8List _stripShareMetadata(Uint8List bytes) {
  try {
    if (_startsWith(bytes, const [0xFF, 0xD8])) return _stripJpeg(bytes);
    if (_startsWith(bytes, const [0x89, 0x50, 0x4E, 0x47])) {
      return _stripPng(bytes);
    }
    if (_asciiAt(bytes, 0, 'RIFF') && _asciiAt(bytes, 8, 'WEBP')) {
      return _stripWebp(bytes);
    }
    if (_asciiAt(bytes, 0, 'GIF8')) return _stripGif(bytes);
    if (_asciiAt(bytes, 4, 'ftyp')) return _stripMp4Family(bytes);
    if (_asciiAt(bytes, 0, 'ID3') || _isMp3Frame(bytes)) {
      return _stripMp3(bytes);
    }
    if (_asciiAt(bytes, 0, 'fLaC')) return _stripFlac(bytes);
    if (_asciiAt(bytes, 0, 'RIFF') && _asciiAt(bytes, 8, 'WAVE')) {
      return _stripWav(bytes);
    }
    if (_asciiAt(bytes, 0, 'FORM') &&
        (_asciiAt(bytes, 8, 'AIFF') || _asciiAt(bytes, 8, 'AIFC'))) {
      return _stripAiff(bytes);
    }
  } on _ParseFailure {
    return bytes;
  }
  return bytes;
}

class _ParseFailure implements Exception {
  const _ParseFailure();
}

bool _startsWith(Uint8List bytes, List<int> magic) {
  if (bytes.length < magic.length) return false;
  for (var i = 0; i < magic.length; i++) {
    if (bytes[i] != magic[i]) return false;
  }
  return true;
}

bool _asciiAt(Uint8List bytes, int offset, String text) {
  if (bytes.length < offset + text.length) return false;
  for (var i = 0; i < text.length; i++) {
    if (bytes[offset + i] != text.codeUnitAt(i)) return false;
  }
  return true;
}

int _u16be(Uint8List b, int o) => (b[o] << 8) | b[o + 1];
int _u32be(Uint8List b, int o) =>
    (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
int _u32le(Uint8List b, int o) =>
    b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);

/// The EXIF orientation (1-8) in a TIFF block, or null when absent or
/// unreadable.
int? _tiffOrientation(Uint8List tiff, int start, int end) {
  if (end - start < 8) return null;
  final littleEndian = tiff[start] == 0x49 && tiff[start + 1] == 0x49;
  final bigEndian = tiff[start] == 0x4D && tiff[start + 1] == 0x4D;
  if (!littleEndian && !bigEndian) return null;
  int u16(int o) => littleEndian
      ? tiff[o] | (tiff[o + 1] << 8)
      : (tiff[o] << 8) | tiff[o + 1];
  int u32(int o) => littleEndian
      ? tiff[o] | (tiff[o + 1] << 8) | (tiff[o + 2] << 16) | (tiff[o + 3] << 24)
      : _u32be(tiff, o);
  if (u16(start + 2) != 42) return null;
  final ifd = start + u32(start + 4);
  if (ifd + 2 > end) return null;
  final count = u16(ifd);
  for (var i = 0; i < count; i++) {
    final entry = ifd + 2 + i * 12;
    if (entry + 12 > end) return null;
    if (u16(entry) == 0x0112 && u16(entry + 2) == 3) {
      final value = u16(entry + 8);
      return value >= 1 && value <= 8 ? value : null;
    }
  }
  return null;
}

/// A 26-byte little-endian TIFF block whose only entry is Orientation.
Uint8List _orientationOnlyTiff(int orientation) {
  final tiff = Uint8List(26);
  tiff.setAll(0, const [0x49, 0x49, 42, 0, 8, 0, 0, 0]);
  tiff[8] = 1; // one IFD entry
  tiff[10] = 0x12;
  tiff[11] = 0x01; // tag 0x0112
  tiff[12] = 3; // type SHORT
  tiff[14] = 1; // count 1
  tiff[18] = orientation;
  return tiff;
}

// ─── JPEG ────────────────────────────────────────────────────────────────

Uint8List _stripJpeg(Uint8List bytes) {
  final out = BytesBuilder()..add(const [0xFF, 0xD8]);
  int? orientation;
  var app0End = 2;
  var i = 2;
  while (i < bytes.length) {
    // Find the next marker. Between segments there may be fill bytes.
    if (bytes[i] != 0xFF) throw const _ParseFailure();
    var markerAt = i;
    while (markerAt < bytes.length && bytes[markerAt] == 0xFF) {
      markerAt++;
    }
    if (markerAt >= bytes.length) throw const _ParseFailure();
    final marker = bytes[markerAt];
    i = markerAt + 1;
    if (marker == 0xD9) {
      // EOI. Anything after it (trailers, second images) is dropped:
      // it is not part of the displayed picture and can carry metadata.
      out.add(const [0xFF, 0xD9]);
      final stripped = out.toBytes();
      if (orientation == null || orientation == 1) return stripped;
      // The orientation-only EXIF goes right after the JFIF header
      // (or after SOI when there is none), the position readers
      // expect APP1 in. It can only be placed now: the original EXIF
      // usually sits after APP0, so the value was not known then.
      final segment = _jpegOrientationSegment(orientation);
      return Uint8List.fromList([
        ...Uint8List.sublistView(stripped, 0, app0End),
        ...segment,
        ...Uint8List.sublistView(stripped, app0End),
      ]);
    }
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD8)) {
      out.add([0xFF, marker]);
      continue;
    }
    if (i + 2 > bytes.length) throw const _ParseFailure();
    final length = _u16be(bytes, i);
    if (length < 2 || i + length > bytes.length) {
      throw const _ParseFailure();
    }
    final segmentEnd = i + length;
    final payload = i + 2;
    if (marker == 0xDA) {
      // SOS: header, then entropy-coded data up to the next real marker
      // (FF00 is a stuffed data byte, FFD0-D7 are restart markers).
      out.add([0xFF, marker]);
      out.add(Uint8List.sublistView(bytes, i, segmentEnd));
      var scan = segmentEnd;
      while (scan < bytes.length) {
        if (bytes[scan] != 0xFF) {
          scan++;
          continue;
        }
        if (scan + 1 >= bytes.length) throw const _ParseFailure();
        final next = bytes[scan + 1];
        if (next == 0x00 || (next >= 0xD0 && next <= 0xD7)) {
          scan += 2;
          continue;
        }
        break;
      }
      out.add(Uint8List.sublistView(bytes, segmentEnd, scan));
      i = scan;
      continue;
    }
    final keep = switch (marker) {
      0xE0 =>
        _asciiAt(bytes, payload, 'JFIF\x00') ||
            _asciiAt(bytes, payload, 'JFXX\x00'),
      0xE2 => _asciiAt(bytes, payload, 'ICC_PROFILE\x00'),
      0xEE => _asciiAt(bytes, payload, 'Adobe'),
      >= 0xE1 && <= 0xEF => false, // EXIF/XMP/IPTC and friends
      0xFE => false, // COM
      _ => true,
    };
    if (marker == 0xE1 && _asciiAt(bytes, payload, 'Exif\x00\x00')) {
      orientation ??= _tiffOrientation(bytes, payload + 6, segmentEnd);
    }
    if (keep) {
      out.add([0xFF, marker]);
      out.add(Uint8List.sublistView(bytes, i, segmentEnd));
      if (marker == 0xE0) app0End = out.length;
    }
    i = segmentEnd;
  }
  throw const _ParseFailure();
}

Uint8List _jpegOrientationSegment(int orientation) {
  final tiff = _orientationOnlyTiff(orientation);
  final segment = Uint8List(2 + 2 + 6 + tiff.length);
  segment[0] = 0xFF;
  segment[1] = 0xE1;
  final length = segment.length - 2;
  segment[2] = length >> 8;
  segment[3] = length & 0xFF;
  segment.setAll(4, 'Exif\x00\x00'.codeUnits);
  segment.setAll(10, tiff);
  return segment;
}

// ─── PNG ─────────────────────────────────────────────────────────────────

Uint8List _stripPng(Uint8List bytes) {
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (!_startsWith(bytes, signature)) throw const _ParseFailure();
  final chunks = <(String, int, int)>[]; // type, start, end (whole chunk)
  int? orientation;
  var i = 8;
  var sawIend = false;
  while (i + 12 <= bytes.length) {
    final length = _u32be(bytes, i);
    final type = String.fromCharCodes(bytes.sublist(i + 4, i + 8));
    final end = i + 12 + length;
    if (length < 0 || end > bytes.length) throw const _ParseFailure();
    if (type == 'eXIf') {
      orientation ??= _tiffOrientation(bytes, i + 8, i + 8 + length);
    }
    chunks.add((type, i, end));
    i = end;
    if (type == 'IEND') {
      sawIend = true;
      break;
    }
  }
  if (!sawIend || chunks.isEmpty || chunks.first.$1 != 'IHDR') {
    throw const _ParseFailure();
  }
  const dropped = {'eXIf', 'tEXt', 'zTXt', 'iTXt', 'tIME'};
  final out = BytesBuilder()..add(signature);
  for (final (type, start, end) in chunks) {
    if (dropped.contains(type)) continue;
    out.add(Uint8List.sublistView(bytes, start, end));
    if (type == 'IHDR' && orientation != null && orientation != 1) {
      out.add(_pngChunk('eXIf', _orientationOnlyTiff(orientation)));
    }
  }
  return out.toBytes();
}

Uint8List _pngChunk(String type, Uint8List data) {
  final chunk = Uint8List(12 + data.length);
  final view = ByteData.view(chunk.buffer);
  view.setUint32(0, data.length);
  chunk.setAll(4, type.codeUnits);
  chunk.setAll(8, data);
  view.setUint32(8 + data.length, _crc32(chunk, 4, 8 + data.length));
  return chunk;
}

int _crc32(Uint8List bytes, int start, int end) {
  var crc = 0xFFFFFFFF;
  for (var i = start; i < end; i++) {
    crc ^= bytes[i];
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

// ─── WebP ────────────────────────────────────────────────────────────────

Uint8List _stripWebp(Uint8List bytes) {
  if (bytes.length < 12) throw const _ParseFailure();
  final chunks = <(String, int, int)>[]; // fourcc, start, end (with padding)
  int? orientation;
  var i = 12;
  while (i + 8 <= bytes.length) {
    final fourcc = String.fromCharCodes(bytes.sublist(i, i + 4));
    final size = _u32le(bytes, i + 4);
    final end = i + 8 + size + (size.isOdd ? 1 : 0);
    if (size < 0 || end > bytes.length) throw const _ParseFailure();
    if (fourcc == 'EXIF') {
      orientation ??= _tiffOrientation(bytes, i + 8, i + 8 + size);
    }
    chunks.add((fourcc, i, end));
    i = end;
  }
  if (chunks.isEmpty) throw const _ParseFailure();
  final keepOrientation = orientation != null && orientation != 1;
  final body = BytesBuilder();
  for (final (fourcc, start, end) in chunks) {
    if (fourcc == 'EXIF' || fourcc == 'XMP ') continue;
    if (fourcc == 'VP8X') {
      final chunk = Uint8List.fromList(
        Uint8List.sublistView(bytes, start, end),
      );
      // VP8X flags byte: ICC 0x20, alpha 0x10, EXIF 0x08, XMP 0x04,
      // animation 0x02. XMP is gone; EXIF remains only as the
      // orientation-only block re-added below.
      chunk[8] = (chunk[8] & ~0x04) & ~0x08;
      if (keepOrientation) chunk[8] |= 0x08;
      body.add(chunk);
    } else {
      body.add(Uint8List.sublistView(bytes, start, end));
    }
  }
  if (keepOrientation) {
    final tiff = _orientationOnlyTiff(orientation);
    final chunk = Uint8List(8 + tiff.length + (tiff.length.isOdd ? 1 : 0));
    chunk.setAll(0, 'EXIF'.codeUnits);
    ByteData.view(chunk.buffer).setUint32(4, tiff.length, Endian.little);
    chunk.setAll(8, tiff);
    body.add(chunk);
  }
  final bodyBytes = body.toBytes();
  final out = Uint8List(12 + bodyBytes.length);
  out.setAll(0, 'RIFF'.codeUnits);
  ByteData.view(out.buffer).setUint32(4, 4 + bodyBytes.length, Endian.little);
  out.setAll(8, 'WEBP'.codeUnits);
  out.setAll(12, bodyBytes);
  return out;
}

// ─── GIF ─────────────────────────────────────────────────────────────────

Uint8List _stripGif(Uint8List bytes) {
  if (bytes.length < 13) throw const _ParseFailure();
  final out = BytesBuilder();
  var i = 0;
  void copy(int count) {
    if (i + count > bytes.length) throw const _ParseFailure();
    out.add(Uint8List.sublistView(bytes, i, i + count));
    i += count;
  }

  int subBlocks({required bool keep}) {
    // Returns total bytes consumed; copies when [keep].
    var total = 0;
    while (true) {
      if (i >= bytes.length) throw const _ParseFailure();
      final size = bytes[i];
      if (keep) {
        copy(1 + size);
      } else {
        if (i + 1 + size > bytes.length) throw const _ParseFailure();
        i += 1 + size;
      }
      total += 1 + size;
      if (size == 0) return total;
    }
  }

  copy(13); // header + logical screen descriptor
  final packed = bytes[10];
  if (packed & 0x80 != 0) copy(3 * (1 << ((packed & 0x07) + 1)));
  while (i < bytes.length) {
    final introducer = bytes[i];
    if (introducer == 0x3B) {
      copy(1);
      return out.toBytes();
    }
    if (introducer == 0x2C) {
      if (i + 10 > bytes.length) throw const _ParseFailure();
      final imagePacked = bytes[i + 9];
      copy(10);
      if (imagePacked & 0x80 != 0) {
        copy(3 * (1 << ((imagePacked & 0x07) + 1)));
      }
      copy(1); // LZW minimum code size
      subBlocks(keep: true);
      continue;
    }
    if (introducer == 0x21) {
      if (i + 2 > bytes.length) throw const _ParseFailure();
      final label = bytes[i + 1];
      if (label == 0xF9) {
        copy(2);
        subBlocks(keep: true);
        continue;
      }
      if (label == 0xFF) {
        // Application extension: keep only the looping extensions.
        final idStart = i + 3;
        final keep =
            _asciiAt(bytes, idStart, 'NETSCAPE') ||
            _asciiAt(bytes, idStart, 'ANIMEXTS');
        if (keep) copy(2);
        if (!keep) i += 2;
        subBlocks(keep: keep);
        continue;
      }
      // Comment (0xFE), plain text (0x01) and anything else: dropped.
      i += 2;
      subBlocks(keep: false);
      continue;
    }
    throw const _ParseFailure();
  }
  throw const _ParseFailure();
}

// ─── MP4 / MOV / M4A family ──────────────────────────────────────────────

Uint8List _stripMp4Family(Uint8List bytes) {
  if (bytes.length < 16) throw const _ParseFailure();
  final brand = String.fromCharCodes(bytes.sublist(8, 12));
  // HEIF/AVIF keep the image directory itself in `meta`; freeing it
  // would destroy the picture. Those are returned unchanged.
  const imageBrands = {
    'heic',
    'heix',
    'hevc',
    'hevx',
    'heim',
    'heis',
    'hevm',
    'hevs',
    'mif1',
    'mif2',
    'msf1',
    'avif',
    'avis',
    'jpeg',
    'jp2 ',
  };
  if (imageBrands.contains(brand)) return bytes;
  final out = Uint8List.fromList(bytes);
  _freeMetadataBoxes(out, 0, bytes.length, depth: 0);
  return out;
}

/// Walks boxes in [start, end) of [out] (a mutable copy) and turns
/// metadata boxes into same-size zeroed `free` boxes in place.
void _freeMetadataBoxes(
  Uint8List out,
  int start,
  int end, {
  required int depth,
}) {
  var i = start;
  while (i + 8 <= end) {
    var size = _u32be(out, i);
    final type = String.fromCharCodes(out.sublist(i + 4, i + 8));
    var header = 8;
    if (size == 1) {
      if (i + 16 > end) throw const _ParseFailure();
      final high = _u32be(out, i + 8);
      final low = _u32be(out, i + 12);
      if (high != 0) throw const _ParseFailure();
      size = low;
      header = 16;
    } else if (size == 0) {
      size = end - i; // extends to end of file (mdat)
    }
    if (size < header || i + size > end) throw const _ParseFailure();
    final boxEnd = i + size;
    final isMetadata = type == 'udta' || type == 'meta' || type == 'uuid';
    if (isMetadata && depth <= 2) {
      out.setAll(i + 4, 'free'.codeUnits);
      out.fillRange(i + header, boxEnd, 0);
    } else if ((type == 'moov' || type == 'trak') && depth < 2) {
      _freeMetadataBoxes(out, i + header, boxEnd, depth: depth + 1);
    }
    i = boxEnd;
  }
  // A few trailing padding bytes after the last box are tolerated;
  // they were already copied into the output unchanged.
}

// ─── MP3 ─────────────────────────────────────────────────────────────────

bool _isMp3Frame(Uint8List bytes) =>
    bytes.length >= 2 && bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0;

Uint8List _stripMp3(Uint8List bytes) {
  var start = 0;
  var end = bytes.length;
  // ID3v2 at the head (possibly several in a row).
  while (_asciiAt(bytes, start, 'ID3') && start + 10 <= end) {
    final flags = bytes[start + 5];
    final size =
        ((bytes[start + 6] & 0x7F) << 21) |
        ((bytes[start + 7] & 0x7F) << 14) |
        ((bytes[start + 8] & 0x7F) << 7) |
        (bytes[start + 9] & 0x7F);
    final tagEnd = start + 10 + size + (flags & 0x10 != 0 ? 10 : 0);
    if (tagEnd > end) throw const _ParseFailure();
    start = tagEnd;
  }
  // ID3v1 / APEv2 at the tail, in either order.
  var changed = true;
  while (changed) {
    changed = false;
    if (end - start >= 128 && _asciiAt(bytes, end - 128, 'TAG')) {
      end -= 128;
      changed = true;
    }
    if (end - start >= 32 && _asciiAt(bytes, end - 32, 'APETAGEX')) {
      // Footer: preamble, version, tag size (items + footer), count,
      // flags (bit 31: header present), reserved.
      final tagSize = _u32le(bytes, end - 32 + 12);
      final hasHeader = bytes[end - 32 + 23] & 0x80 != 0;
      final total = tagSize + (hasHeader ? 32 : 0);
      if (tagSize >= 32 && end - total >= start) {
        end -= total;
        changed = true;
      }
    }
  }
  if (start == 0 && end == bytes.length) return bytes;
  return Uint8List.sublistView(bytes, start, end);
}

// ─── FLAC ────────────────────────────────────────────────────────────────

Uint8List _stripFlac(Uint8List bytes) {
  var i = 4;
  final kept = <(int, int)>[]; // start, end of whole metadata block
  var last = false;
  while (!last) {
    if (i + 4 > bytes.length) throw const _ParseFailure();
    last = bytes[i] & 0x80 != 0;
    final type = bytes[i] & 0x7F;
    final length = (bytes[i + 1] << 16) | (bytes[i + 2] << 8) | bytes[i + 3];
    final blockEnd = i + 4 + length;
    if (blockEnd > bytes.length) throw const _ParseFailure();
    // STREAMINFO (0) is required; SEEKTABLE (3) only speeds seeking.
    // PADDING (1), APPLICATION (2), VORBIS_COMMENT (4), CUESHEET (5)
    // and PICTURE (6) go.
    if (type == 0 || type == 3) kept.add((i, blockEnd));
    i = blockEnd;
  }
  if (kept.isEmpty) throw const _ParseFailure();
  final out = BytesBuilder()..add('fLaC'.codeUnits);
  for (var k = 0; k < kept.length; k++) {
    final (start, end) = kept[k];
    final block = Uint8List.fromList(Uint8List.sublistView(bytes, start, end));
    block[0] = (block[0] & 0x7F) | (k == kept.length - 1 ? 0x80 : 0);
    out.add(block);
  }
  out.add(Uint8List.sublistView(bytes, i));
  return out.toBytes();
}

// ─── WAV / AIFF ──────────────────────────────────────────────────────────

Uint8List _stripWav(Uint8List bytes) {
  // `cue ` holds only sample positions and is kept; the labels that
  // can hold user text live in the dropped LIST chunk.
  const dropped = {
    'LIST',
    'INFO',
    'bext',
    'iXML',
    'ID3 ',
    'id3 ',
    'axml',
    '_PMX',
  };
  return _stripRiffLike(bytes, keep: (fourcc) => !dropped.contains(fourcc));
}

Uint8List _stripAiff(Uint8List bytes) {
  const dropped = {'NAME', 'AUTH', '(c) ', 'ANNO', 'COMT'};
  return _stripRiffLike(
    bytes,
    bigEndian: true,
    keep: (fourcc) => !dropped.contains(fourcc),
  );
}

/// Shared RIFF (little-endian) / FORM (big-endian) chunk filtering.
/// The outer size field is rewritten; chunk payloads are copied raw.
Uint8List _stripRiffLike(
  Uint8List bytes, {
  bool bigEndian = false,
  required bool Function(String fourcc) keep,
}) {
  if (bytes.length < 12) throw const _ParseFailure();
  final body = BytesBuilder();
  var i = 12;
  while (i + 8 <= bytes.length) {
    final fourcc = String.fromCharCodes(bytes.sublist(i, i + 4));
    final size = bigEndian ? _u32be(bytes, i + 4) : _u32le(bytes, i + 4);
    final end = i + 8 + size + (size.isOdd ? 1 : 0);
    if (size < 0 || end > bytes.length) throw const _ParseFailure();
    if (keep(fourcc)) body.add(Uint8List.sublistView(bytes, i, end));
    i = end;
  }
  final bodyBytes = body.toBytes();
  final out = Uint8List(12 + bodyBytes.length);
  out.setAll(0, Uint8List.sublistView(bytes, 0, 12));
  ByteData.view(
    out.buffer,
  ).setUint32(4, 4 + bodyBytes.length, bigEndian ? Endian.big : Endian.little);
  out.setAll(12, bodyBytes);
  return out;
}
