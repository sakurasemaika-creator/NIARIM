import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/models/material_asset.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/material_service.dart';
import 'package:niarim/utils/share_metadata_strip.dart';

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// Files handed to another person must not carry the source photo's
/// EXIF position/capture data or container tags. Stripping is
/// byte-level (no re-encode), and the orientation value alone is kept
/// so the picture does not turn sideways on the receiving side.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  bool contains(Uint8List bytes, String text) =>
      latin1.decode(bytes, allowInvalid: true).contains(text);

  /// TIFF with orientation 6, a Make string and a GPS IFD.
  Uint8List tiffWithGps() {
    final b = BytesBuilder();
    b.add([0x49, 0x49, 42, 0, 8, 0, 0, 0]);
    b.add([3, 0]);
    b.add([0x12, 0x01, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0]); // orientation 6
    b.add([0x0F, 0x01, 2, 0, 9, 0, 0, 0, 50, 0, 0, 0]); // Make at 50
    b.add([0x25, 0x88, 4, 0, 1, 0, 0, 0, 59, 0, 0, 0]); // GPS IFD at 59
    b.add([0, 0, 0, 0]);
    while (b.length < 50) {
      b.addByte(0);
    }
    b.add(latin1.encode('CanonGPS!'));
    b.add([
      2, 0, // two GPS entries
      0, 0, 2, 0, 4, 0, 1, 0, 0, 0, 78, 0, 0, 0, // GPSLatitudeRef N
      2, 0, 5, 0, 3, 0, 0, 0, 80, 0, 0, 0, // GPSLatitude rationals
      0, 0, 0, 0,
    ]);
    return b.toBytes();
  }

  Uint8List jpegSegment(int marker, List<int> payload) {
    final length = payload.length + 2;
    return Uint8List.fromList([
      0xFF,
      marker,
      length >> 8,
      length & 0xFF,
      ...payload,
    ]);
  }

  /// A real decodable JPEG with EXIF (GPS), XMP and a comment spliced in.
  Uint8List jpegWithExif() {
    final image = img.Image(width: 4, height: 2);
    img.fill(image, color: img.ColorRgb8(200, 30, 30));
    final plain = img.encodeJpg(image, quality: 92);
    return Uint8List.fromList([
      ...plain.sublist(0, 2),
      ...jpegSegment(0xE1, [
        ...latin1.encode('Exif\x00\x00'),
        ...tiffWithGps(),
      ]),
      ...jpegSegment(
        0xE1,
        latin1.encode('http://ns.adobe.com/xap/1.0/\x00<x>35.68,139.69</x>'),
      ),
      ...jpegSegment(0xFE, latin1.encode('secret comment')),
      ...plain.sublist(2),
      ...latin1.encode('trailerGPS'),
    ]);
  }

  Uint8List pngChunk(String type, List<int> data) {
    final chunk = BytesBuilder();
    chunk.add([
      (data.length >> 24) & 0xFF,
      (data.length >> 16) & 0xFF,
      (data.length >> 8) & 0xFF,
      data.length & 0xFF,
    ]);
    chunk.add(latin1.encode(type));
    chunk.add(data);
    final crc = getCrc32([...latin1.encode(type), ...data]);
    chunk.add([
      (crc >> 24) & 0xFF,
      (crc >> 16) & 0xFF,
      (crc >> 8) & 0xFF,
      crc & 0xFF,
    ]);
    return chunk.toBytes();
  }

  /// A real decodable PNG with a text chunk and an eXIf chunk.
  Uint8List pngWithMetadata() {
    final image = img.Image(width: 3, height: 3, numChannels: 4);
    img.fill(image, color: img.ColorRgba8(10, 20, 30, 255));
    final plain = img.encodePng(image);
    // Insert after IHDR (8-byte signature + 25-byte IHDR chunk).
    return Uint8List.fromList([
      ...plain.sublist(0, 33),
      ...pngChunk('tEXt', latin1.encode('GPS\x0035.68,139.69')),
      ...pngChunk('eXIf', tiffWithGps()),
      ...plain.sublist(33),
    ]);
  }

  test('JPEG: GPS/XMP/comment dropped, orientation and pixels kept', () {
    final stripped = stripShareMetadata(jpegWithExif());
    expect(contains(stripped, 'CanonGPS'), isFalse);
    expect(contains(stripped, '35.68'), isFalse);
    expect(contains(stripped, 'secret comment'), isFalse);
    expect(contains(stripped, 'trailerGPS'), isFalse);
    final decoded = img.decodeJpg(stripped);
    expect(decoded, isNotNull);
    // The image package bakes the kept orientation into the pixels
    // (4x2 stored, shown 2x4) and clears the value.
    expect(decoded!.width, 2);
    expect(decoded.height, 4);
    // Orientation survives as the only EXIF entry, so the picture
    // still displays turned the same way.
    expect(img.decodeJpgExif(stripped)!.imageIfd.orientation, 6);
    expect(decoded.exif.gpsIfd.isEmpty, isTrue);
  });

  test('PNG: text and eXIf dropped, orientation kept, image decodes', () {
    final stripped = stripShareMetadata(pngWithMetadata());
    expect(contains(stripped, '35.68'), isFalse);
    expect(contains(stripped, 'CanonGPS'), isFalse);
    expect(contains(stripped, 'tEXt'), isFalse);
    expect(contains(stripped, 'eXIf'), isTrue); // orientation-only
    final decoded = img.decodePng(stripped);
    expect(decoded, isNotNull);
    expect(decoded!.width, 3);
  });

  test('WebP: EXIF/XMP chunks dropped and VP8X flags cleared', () {
    Uint8List chunk(String type, List<int> data) {
      final c = BytesBuilder()
        ..add(latin1.encode(type))
        ..add([data.length & 0xFF, (data.length >> 8) & 0xFF, 0, 0])
        ..add(data);
      if (data.length.isOdd) c.addByte(0);
      return c.toBytes();
    }

    final body = [
      ...chunk('VP8X', [0x2E, 0, 0, 0, 2, 0, 0, 1, 0, 0]),
      ...chunk('EXIF', tiffWithGps()),
      ...chunk('XMP ', latin1.encode('<x>35.68</x>')),
      ...chunk('VP8 ', [1, 2, 3, 4]),
    ];
    final webp = Uint8List.fromList([
      ...latin1.encode('RIFF'),
      (4 + body.length) & 0xFF,
      0,
      0,
      0,
      ...latin1.encode('WEBP'),
      ...body,
    ]);
    final stripped = stripShareMetadata(webp);
    expect(contains(stripped, 'CanonGPS'), isFalse);
    expect(contains(stripped, '35.68'), isFalse);
    expect(contains(stripped, 'XMP'), isFalse);
    expect(contains(stripped, 'VP8 '), isTrue);
    expect(stripped[4] | (stripped[5] << 8), stripped.length - 8);
    // VP8X flags: XMP bit cleared, EXIF bit set for orientation only.
    final vp8xAt = latin1.decode(stripped).indexOf('VP8X');
    expect(stripped[vp8xAt + 8] & 0x04, 0);
    expect(stripped[vp8xAt + 8] & 0x08, isNonZero);
  });

  test('GIF: comment dropped, NETSCAPE looping kept', () {
    final gif = Uint8List.fromList([
      ...latin1.encode('GIF89a'),
      1,
      0,
      1,
      0,
      0x70,
      0,
      0,
      0x21,
      0xFF,
      11,
      ...latin1.encode('NETSCAPE2.0'),
      3,
      1,
      0,
      0,
      0,
      0x21,
      0xFE,
      6,
      ...latin1.encode('secret'),
      0,
      0x2C,
      0,
      0,
      0,
      0,
      1,
      0,
      1,
      0,
      0,
      2,
      2,
      0x44,
      0x01,
      0,
      0x3B,
    ]);
    final stripped = stripShareMetadata(gif);
    expect(contains(stripped, 'secret'), isFalse);
    expect(contains(stripped, 'NETSCAPE'), isTrue);
  });

  test('MP4: location udta freed in place, size and media untouched', () {
    Uint8List box(String type, List<int> data) {
      final size = 8 + data.length;
      return Uint8List.fromList([
        (size >> 24) & 0xFF,
        (size >> 16) & 0xFF,
        (size >> 8) & 0xFF,
        size & 0xFF,
        ...latin1.encode(type),
        ...data,
      ]);
    }

    final mp4 = Uint8List.fromList([
      ...box('ftyp', [
        ...latin1.encode('isom'),
        0,
        0,
        2,
        0,
        ...latin1.encode('isomiso2'),
      ]),
      ...box('moov', [
        ...box('mvhd', List.filled(20, 0)),
        ...box('udta', box('\xA9xyz', latin1.encode('+35.68+139.69/'))),
        ...box('trak', box('udta', latin1.encode('secret'))),
      ]),
      ...box('mdat', [1, 2, 3, 4]),
    ]);
    final stripped = stripShareMetadata(mp4);
    expect(contains(stripped, '35.68'), isFalse);
    expect(contains(stripped, 'secret'), isFalse);
    expect(stripped.length, mp4.length);
    expect(contains(stripped, 'mdat'), isTrue);
    expect(contains(stripped, 'free'), isTrue);
  });

  test('MP3/FLAC/WAV: tags and info chunks dropped, audio kept', () {
    final mp3 = Uint8List.fromList([
      ...latin1.encode('ID3'),
      3,
      0,
      0,
      0,
      0,
      0,
      20,
      ...latin1.encode('TIT2secret-location!'),
      0xFF,
      0xFB,
      0x90,
      0,
      1,
      2,
      3,
      ...latin1.encode('TAG'),
      ...List.filled(125, 0),
    ]);
    final strippedMp3 = stripShareMetadata(mp3);
    expect(contains(strippedMp3, 'secret'), isFalse);
    expect(strippedMp3.length, 7);
    expect(strippedMp3[0], 0xFF);

    Uint8List flacBlock(int type, List<int> data, bool last) =>
        Uint8List.fromList([
          (last ? 0x80 : 0) | type,
          (data.length >> 16) & 0xFF,
          (data.length >> 8) & 0xFF,
          data.length & 0xFF,
          ...data,
        ]);
    final flac = Uint8List.fromList([
      ...latin1.encode('fLaC'),
      ...flacBlock(0, List.filled(34, 0), false),
      ...flacBlock(4, latin1.encode('LOCATION=35.68'), true),
      0xFF,
      0xF8,
      1,
      2,
    ]);
    final strippedFlac = stripShareMetadata(flac);
    expect(contains(strippedFlac, '35.68'), isFalse);
    expect(strippedFlac[4] & 0x80, isNonZero); // last-block flag moved
    expect(strippedFlac.length, 4 + 38 + 4);

    Uint8List riffChunk(String type, List<int> data) {
      final c = BytesBuilder()
        ..add(latin1.encode(type))
        ..add([data.length & 0xFF, 0, 0, 0])
        ..add(data);
      if (data.length.isOdd) c.addByte(0);
      return c.toBytes();
    }

    final wavBody = [
      ...riffChunk('fmt ', List.filled(16, 1)),
      ...riffChunk('LIST', latin1.encode('INFOINAMsecret')),
      ...riffChunk('data', [1, 2, 3, 4]),
    ];
    final wav = Uint8List.fromList([
      ...latin1.encode('RIFF'),
      (4 + wavBody.length) & 0xFF,
      0,
      0,
      0,
      ...latin1.encode('WAVE'),
      ...wavBody,
    ]);
    final strippedWav = stripShareMetadata(wav);
    expect(contains(strippedWav, 'secret'), isFalse);
    expect(contains(strippedWav, 'data'), isTrue);
  });

  test('HEIC and unknown formats are returned unchanged', () {
    Uint8List box(String type, List<int> data) {
      final size = 8 + data.length;
      return Uint8List.fromList([
        0,
        0,
        0,
        size,
        ...latin1.encode(type),
        ...data,
      ]);
    }

    final heic = Uint8List.fromList([
      ...box('ftyp', [...latin1.encode('heic'), 0, 0, 0, 0]),
      ...box('meta', latin1.encode('secret')),
    ]);
    // The meta box is the HEIF image directory; freeing it would
    // destroy the picture, so HEIC is documented as not stripped.
    expect(stripShareMetadata(heic), heic);
    expect(stripShareMetadata(Uint8List.fromList([1, 2, 3])), [1, 2, 3]);
  });

  Future<Directory> tempDir() async {
    final dir = await Directory.systemTemp.createTemp('niarim-exif-');
    final original = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPaths(dir.path);
    addTearDown(() async {
      PathProviderPlatform.instance = original;
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    return dir;
  }

  test('bundled material in a share carries no EXIF position', () async {
    final dir = await tempDir();
    final source = File('${dir.path}/photo.jpg')
      ..writeAsBytesSync(jpegWithExif());
    final materials = MaterialService();
    final asset = await materials.addMaterial(
      projectId: 'project-exif',
      sourcePath: source.path,
      type: MaterialType.image,
    );
    final bundle = await materials.buildShareBundle('project-exif', {
      MaterialType.image,
    });
    final bundled = bundle.files[asset.storageName]!;
    expect(contains(bundled, 'CanonGPS'), isFalse);
    expect(contains(bundled, '35.68'), isFalse);
    expect(img.decodeJpgExif(bundled)!.imageIfd.orientation, 6);
    // The manifest size describes the stripped file actually bundled.
    final manifest = jsonDecode(bundle.manifest!) as Map<String, dynamic>;
    final entry = (manifest['materials'] as List).single as Map;
    expect(entry['sizeBytes'], bundled.length);
    // The copy stored on this device keeps the original bytes.
    final stored = await materials.pathOf('project-exif', asset.id);
    expect(contains(await File(stored!).readAsBytes(), 'CanonGPS'), isTrue);
  });

  test('exported brush image carries no PNG text metadata', () async {
    final dir = await tempDir();
    final image = File('${dir.path}/tip.png')
      ..writeAsBytesSync(pngWithMetadata());
    final brushes = BrushService();
    await brushes.init();
    brushes.addBrush(
      Brush(
        id: 'BrushExif',
        name: 'tip',
        size: 10,
        opacity: 100,
        spacing: 2,
        stabilization: false,
        stabilizationStrength: 0,
        pixelMode: false,
        fadeMode: FadeMode.off,
        strokeDecay: false,
        customImagePath: image.path,
      ),
    );
    final exported = await brushes.exportBrushToPath(
      'BrushExif',
      '${dir.path}/tip.niabrush',
    );
    final archive = ZipDecoder().decodeBytes(await exported.readAsBytes());
    final entry = archive.files.singleWhere(
      (f) => f.name.startsWith('images/'),
    );
    final bytes = Uint8List.fromList(entry.content as List<int>);
    expect(contains(bytes, '35.68'), isFalse);
    expect(contains(bytes, 'CanonGPS'), isFalse);
    expect(img.decodePng(bytes), isNotNull);
  });

  test('re-sharing a saved share strips its bundled materials', () async {
    final dir = await tempDir();
    final jpeg = jpegWithExif();
    final archive = Archive()
      ..addFile(ArchiveFile('manifest.json', 2, utf8.encode('{}')))
      ..addFile(
        ArchiveFile(
          'Materials/materials.json',
          0,
          utf8.encode(
            jsonEncode({
              'nextCounter': 1,
              'materials': [
                {
                  'id': 'Material0001',
                  'originalFileName': 'photo.jpg',
                  'type': 'image',
                  'sizeBytes': jpeg.length,
                  'addedAt': '2026-12-17T00:00:00.000',
                  'width': 4,
                  'height': 2,
                  'durationMs': null,
                },
              ],
            }),
          ),
        ),
      )
      ..addFile(ArchiveFile('Materials/Material0001.jpg', jpeg.length, jpeg));
    final file = File('${dir.path}/old.niashare')
      ..writeAsBytesSync(ZipEncoder().encode(archive)!);
    final sanitized = await NiaproSerializer.withoutBundledFontFiles(file);
    expect(sanitized, isNotNull);
    final forwarded = ZipDecoder().decodeBytes(sanitized!);
    final material = forwarded.findFile('Materials/Material0001.jpg')!;
    final bytes = Uint8List.fromList(material.content as List<int>);
    expect(contains(bytes, 'CanonGPS'), isFalse);
    expect(img.decodeJpgExif(bytes)!.imageIfd.orientation, 6);
    final manifest =
        jsonDecode(
              utf8.decode(
                forwarded.findFile('Materials/materials.json')!.content
                    as List<int>,
              ),
            )
            as Map<String, dynamic>;
    final entry = (manifest['materials'] as List).single as Map;
    expect(entry['sizeBytes'], bytes.length);
  });
}
