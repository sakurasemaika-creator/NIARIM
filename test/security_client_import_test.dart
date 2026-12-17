import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player_windows.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/palette_service.dart';
import 'package:niarim/services/shared_asset_card_codec.dart';
import 'package:niarim/services/shared_asset_card_service.dart';
import 'package:niarim/services/stamp_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:niarim/utils/app_error_reporter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A ZIP whose [entryName] declares an uncompressed size of 1 byte in the
/// central directory while really expanding to its full content: the
/// shape of a ZIP bomb that passes checks which trust declared sizes.
Uint8List _forgedSizeZip(List<ArchiveFile> files, String entryName) {
  final archive = Archive();
  for (final file in files) {
    archive.addFile(file);
  }
  final zip = Uint8List.fromList(ZipEncoder().encode(archive)!);
  const signature = [0x50, 0x4b, 0x01, 0x02];
  var patched = false;
  for (var i = 0; i + 46 <= zip.length; i++) {
    if (zip.sublist(i, i + 4).toString() != signature.toString()) continue;
    final nameLength = ByteData.sublistView(
      zip,
    ).getUint16(i + 28, Endian.little);
    final name = utf8.decode(zip.sublist(i + 46, i + 46 + nameLength));
    if (name != entryName) continue;
    ByteData.sublistView(zip).setUint32(i + 24, 1, Endian.little);
    patched = true;
  }
  expect(patched, isTrue, reason: 'central directory entry for $entryName');
  return zip;
}

ArchiveFile _jsonEntry(Map<String, dynamic> json) {
  final bytes = utf8.encode(jsonEncode(json));
  return ArchiveFile('data.json', bytes.length, bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('forged entry sizes (ZIP bombs) are refused on import', () {
    test('brush file', () async {
      final dir = await Directory.systemTemp.createTemp('niarim-sec-');
      addTearDown(() => dir.delete(recursive: true));
      final zip = _forgedSizeZip([
        _jsonEntry({'id': 'b', 'name': 'bomb'}),
        ArchiveFile(
          'images/000.png',
          1024 * 1024,
          List<int>.filled(1024 * 1024, 0),
        ),
      ], 'images/000.png');
      final file = await File('${dir.path}/bomb.niabrush').writeAsBytes(zip);
      await expectLater(
        BrushService().importBrushFile(file.path, imagesDirectory: dir.path),
        throwsFormatException,
      );
    });

    test('tone file', () async {
      final dir = await Directory.systemTemp.createTemp('niarim-sec-');
      addTearDown(() => dir.delete(recursive: true));
      final zip = _forgedSizeZip([
        _jsonEntry({'id': 't', 'name': 'bomb'}),
        ArchiveFile('image.png', 1024 * 1024, List<int>.filled(1024 * 1024, 0)),
      ], 'image.png');
      final file = await File('${dir.path}/bomb.niatone').writeAsBytes(zip);
      await expectLater(
        ToneService().importToneFile(file.path),
        throwsFormatException,
      );
    });

    test('stamp file', () async {
      final dir = await Directory.systemTemp.createTemp('niarim-sec-');
      addTearDown(() => dir.delete(recursive: true));
      final zip = _forgedSizeZip([
        _jsonEntry({'id': 's', 'name': 'bomb'}),
        ArchiveFile('image.png', 1024 * 1024, List<int>.filled(1024 * 1024, 0)),
      ], 'image.png');
      final file = await File('${dir.path}/bomb.niastamp').writeAsBytes(zip);
      await expectLater(
        StampService().importStampFile(file.path),
        throwsFormatException,
      );
    });

    test('shared asset card PNG', () {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
      );
      final zip = _forgedSizeZip([
        _jsonEntry({'id': 't', 'name': 'bomb'}),
        ArchiveFile('image.png', 1024 * 1024, List<int>.filled(1024 * 1024, 0)),
      ], 'image.png');
      final card = SharedAssetCardCodec.embed(
        png: png,
        kind: 'tone',
        name: 'bomb',
        data: zip,
      );
      expect(
        () => SharedAssetCardService.decodeSettingsCard(card, kind: 'tone'),
        throwsFormatException,
      );
    });
  });

  test(
    'an oversized palette JSON is refused before it is read whole',
    () async {
      final dir = await Directory.systemTemp.createTemp('niarim-sec-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/huge.niapalette');
      // Sparse: only the length matters for the refusal.
      final raf = await file.open(mode: FileMode.write);
      await raf.truncate(16 * 1024 * 1024 + 1);
      await raf.close();
      await expectLater(
        PaletteService().importPaletteFile(file.path),
        throwsFormatException,
      );
    },
  );

  test('error log masking hides a YouTube upload session id', () {
    final masked = AppErrorReporter.maskPersonalDetails(
      'PUT https://www.googleapis.com/upload/youtube/v3/videos'
      '?uploadType=resumable&upload_id=SECRETSESSION failed',
    );
    expect(masked, isNot(contains('SECRETSESSION')));
  });

  test('the Windows player load script JSON-encodes the video id', () {
    expect(
      windowsYoutubeLoadScript('abc";evil()', autoplay: true),
      'window.niarimLoad("abc\\";evil()", true)',
    );
    expect(
      windowsYoutubeLoadScript('dQw4w9WgXcQ', autoplay: false),
      'window.niarimLoad("dQw4w9WgXcQ", false)',
    );
  });
}
