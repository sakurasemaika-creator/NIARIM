import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/models/stamp.dart';
import 'package:niarim/models/tone.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/stamp_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:niarim/utils/app_error_reporter.dart';
import 'package:niarim/utils/portable_file_name.dart';

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// Files handed to another person (.niashare / .niabrush / .niatone /
/// .niastamp) must not carry this device's absolute paths, which on
/// Windows include the user name, and error text copied for a report
/// must not carry purchase tokens or signed-URL signatures.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<Directory> tempDir() async {
    final dir = await Directory.systemTemp.createTemp('niarim-share-privacy-');
    final original = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPaths(dir.path);
    addTearDown(() async {
      PathProviderPlatform.instance = original;
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    return dir;
  }

  Map<String, dynamic> dataJsonOf(File file) {
    final archive = ZipDecoder().decodeBytes(file.readAsBytesSync());
    final entry = archive.findFile('data.json')!;
    return jsonDecode(utf8.decode(entry.content as List<int>))
        as Map<String, dynamic>;
  }

  test(
    'shared brush, tone and stamp carry no device paths or folders',
    () async {
      final dir = await tempDir();
      const secretDir = r'C:\Users\Artist Name\private';
      final image = File('${dir.path}/tip.png')..writeAsBytesSync([1, 2, 3, 4]);

      final brushes = BrushService();
      await brushes.init();
      brushes.addBrush(
        Brush(
          id: 'BrushSharePrivacy',
          name: 'CON',
          size: 10,
          opacity: 100,
          spacing: 2,
          stabilization: false,
          stabilizationStrength: 0,
          pixelMode: false,
          fadeMode: FadeMode.off,
          strokeDecay: false,
          folderId: 'folder-secret',
          customImagePath: image.path,
          customImagePaths: [image.path],
        ),
      );
      final brushFile = await brushes.exportBrush('BrushSharePrivacy');
      expect(brushFile.path, endsWith('_CON.niabrush'));
      final brushJson = dataJsonOf(brushFile);
      expect(brushJson['customImagePath'], isNull);
      expect(brushJson['customImagePaths'], isEmpty);
      expect(brushJson['folderId'], isNull);
      expect(jsonEncode(brushJson), isNot(contains(dir.path)));

      final tones = ToneService();
      await tones.init();
      tones.addTone(
        Tone(
          id: 'ToneSharePrivacy',
          name: 'あ' * 100,
          texturePath: image.path,
          folderId: 'folder-secret',
        ),
      );
      final toneFile = await tones.exportTone('ToneSharePrivacy');
      expect(
        utf8.encode(toneFile.uri.pathSegments.last).length,
        lessThanOrEqualTo(255),
      );
      final toneJson = dataJsonOf(toneFile);
      expect(toneJson['texturePath'], isNull);
      expect(toneJson['folderId'], isNull);

      final stamps = StampService();
      await stamps.init();
      stamps.addStamp(
        Stamp(
          id: 'StampSharePrivacy',
          name: '...',
          imagePath: '$secretDir\\stamp.png',
          folderId: 'folder-secret',
        ),
      );
      final stampFile = await stamps.exportStamp('StampSharePrivacy');
      expect(stampFile.path, endsWith('stamp.niastamp'));
      final stampJson = dataJsonOf(stampFile);
      expect(stampJson['imagePath'], isNull);
      expect(stampJson['folderId'], isNull);
      expect(jsonEncode(stampJson), isNot(contains('Artist Name')));
    },
  );

  test('shared work manifest carries no cover path', () async {
    final dir = await tempDir();
    final at = DateTime(2026, 12, 17);
    final project = Project(
      id: 'p-share-privacy',
      name: 'NUL',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      createdAt: at,
      updatedAt: at,
      totalWorkSeconds: 1,
      thumbnailPath: r'C:\Users\Artist Name\cover.png',
      exportWidth: 64,
      exportHeight: 64,
    );
    final tiles = TileManager(canvasWidth: 64, canvasHeight: 64);
    addTearDown(tiles.dispose);
    final file = await NiaproSerializer.saveShare(
      project: project,
      scenes: [Scene(id: 'Scene0001', index: 0, frames: const [])],
      tileManager: tiles,
      outputDir: dir.path,
    );
    expect(file.path, endsWith('_NUL.niashare'));
    final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
    final manifest = utf8.decode(
      archive.findFile('manifest.json')!.content as List<int>,
    );
    expect(manifest, isNot(contains('Artist Name')));
    expect(jsonDecode(manifest)['thumbnailPath'], isNull);
  });

  test('portable file stems survive reserved, long and empty names', () {
    expect(portableFileStem('CON', fallback: 'x'), '_CON');
    expect(portableFileStem('com1.txt', fallback: 'x'), '_com1.txt');
    expect(portableFileStem('...', fallback: 'x'), 'x');
    expect(portableFileStem('  ', fallback: 'x'), 'x');
    expect(portableFileStem('作品 名', fallback: 'x'), '作品 名');
    final long = portableFileStem('あ' * 100, fallback: 'x');
    expect(utf8.encode(long).length, lessThanOrEqualTo(120));
    expect(long, isNot(contains('\uFFFD')));
  });

  test('error masking covers purchase tokens and signed URLs', () {
    final masked = AppErrorReporter.maskPersonalDetails(
      '{"purchaseToken":"SECRET1","originalTransactionId":"SECRET2",'
      '"obfuscatedAccountId":"SECRET3","customData":"v1.Nabc.nonce1"} '
      'https://x.example/a?X-Amz-Signature=SECRET4&sig=SECRET5&page=2 '
      r'missing: C:\Users\Artist Name\my sketch.niapro (retry) '
      'tokenCount=3',
    );
    for (final secret in [
      'SECRET1',
      'SECRET2',
      'SECRET3',
      'SECRET4',
      'SECRET5',
      'Artist Name',
      'my sketch',
    ]) {
      expect(masked, isNot(contains(secret)), reason: secret);
    }
    expect(masked, contains('page=2'));
    expect(masked, contains('tokenCount=3'));
    expect(masked, contains('(retry)'));
  });
}
