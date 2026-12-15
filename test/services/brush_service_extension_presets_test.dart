import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/services/brush_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('first launch includes extension built-in presets', () async {
    final service = BrushService();
    await service.init();

    final byId = {for (final brush in service.brushes) brush.id: brush};
    expect(byId.containsKey('Brush0022'), isTrue);
    expect(byId.containsKey('Brush0023'), isTrue);
    expect(byId['Brush0022']!.name, 'ネット');
    expect(byId['Brush0023']!.name, 'ウェーブヘア（俯瞰）');
    expect(service.isBuiltIn('Brush0022'), isTrue);
    expect(service.isBuiltIn('Brush0023'), isTrue);
    expect(byId.containsKey('Brush0024'), isTrue);
    expect(byId['Brush0024']!.name, '前髪');
    expect(service.isBuiltIn('Brush0024'), isTrue);
    expect(byId.containsKey('Brush0025'), isTrue);
    expect(byId['Brush0025']!.name, '四コマ漫画');
    expect(byId['Brush0025']!.tipShape, BrushTipShape.hollowSquare);
    expect(byId['Brush0025']!.lateralRepeatEnabled, isFalse);
    expect(byId['Brush0025']!.lateralRepeatCount, 1);
    expect(byId['Brush0025']!.tipSpacingFactor, greaterThan(1));
    expect(service.isBuiltIn('Brush0025'), isTrue);
  });

  test(
    'existing saved brush list receives missing extension presets',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'brushes': <String>[],
      });
      final service = BrushService();
      await service.init();

      final ids = service.brushes.map((brush) => brush.id).toSet();
      expect(
        ids,
        containsAll(<String>{
          'Brush0022',
          'Brush0023',
          'Brush0024',
          'Brush0025',
        }),
      );
    },
  );

  test(
    'saved hair presets receive updated tapers while custom copies keep their settings',
    () async {
      final first = BrushService();
      await first.init();
      final hair = first.brushes.singleWhere((b) => b.id == 'Brush0023');
      final bangs = first.brushes.singleWhere((b) => b.id == 'Brush0024');
      final oldHair = hair.copyWith(
        taperMode: FadeMode.weak,
        isFavorite: true,
        folderId: 'my-folder',
        tags: ['my-hair-tag'],
      );
      final custom = oldHair.copyWith(id: 'CustomHair');
      SharedPreferences.setMockInitialValues({
        'brushes': [
          jsonEncode(oldHair.toJson()),
          jsonEncode(bangs.copyWith(taperMode: FadeMode.weak).toJson()),
          jsonEncode(custom.toJson()),
        ],
      });
      final restored = BrushService();
      await restored.init();
      final updated = restored.brushes.singleWhere((b) => b.id == hair.id);
      expect(updated.taperMode, FadeMode.custom);
      expect(updated.taperOut.value, 0);
      expect(updated.folderId, 'my-folder');
      expect(updated.tags, ['my-hair-tag']);
      expect(
        restored.brushes.singleWhere((b) => b.id == bangs.id).taperMode,
        FadeMode.off,
      );
      expect(
        restored.brushes.singleWhere((b) => b.id == hair.id).isFavorite,
        isTrue,
      );
      expect(
        restored.brushes.singleWhere((b) => b.id == custom.id).taperMode,
        FadeMode.weak,
      );
      first.dispose();
      restored.dispose();
    },
  );

  test(
    'the stock catalog has one overhead wave and ribbons start red',
    () async {
      final service = BrushService();
      addTearDown(service.dispose);
      await service.init();

      expect(
        service.brushes.where((b) => b.name == 'ウェーブヘア（俯瞰）'),
        hasLength(1),
      );
      service.selectBrush('Brush0036');
      expect(service.currentColor.toARGB32(), 0xffdb424b);
    },
  );

  test(
    'duplicate and persistence preserve multiple texture settings',
    () async {
      final service = BrushService();
      await service.init();
      final base = service.brushes.firstWhere(
        (brush) => brush.id == 'Brush0024',
      );
      final original = base.copyWith(
        id: 'MultiTextureLifecycle',
        name: 'Multi texture lifecycle',
        customImagePaths: const ['a.png', 'b.png', 'c.png'],
        customImageSelectionMode: BrushImageSelectionMode.sequential,
      );
      service.addBrush(original);

      service.duplicateBrush(original.id);
      final duplicate = service.brushes.singleWhere(
        (brush) =>
            brush.id != original.id && brush.name == '${original.name} (コピー)',
      );
      expect(duplicate.customImagePaths, original.customImagePaths);
      expect(
        duplicate.customImageSelectionMode,
        BrushImageSelectionMode.sequential,
      );

      await Future<void>.delayed(Duration.zero);
      final reloaded = BrushService();
      await reloaded.init();
      final restored = reloaded.brushes.singleWhere(
        (brush) => brush.id == original.id,
      );
      expect(restored.customImagePaths, original.customImagePaths);
      expect(
        restored.customImageSelectionMode,
        BrushImageSelectionMode.sequential,
      );
    },
  );

  test('niabrush round trip preserves multiple texture variants', () async {
    final service = BrushService();
    await service.init();

    final sourceDir = await Directory.systemTemp.createTemp(
      'niarim-brush-textures-',
    );
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getApplicationDocumentsDirectory') {
            return sourceDir.path;
          }
          throw MissingPluginException(
            'Unexpected path lookup: ${call.method}',
          );
        });
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, null);
      await sourceDir.delete(recursive: true);
    });
    final paths = <String>[];
    for (var i = 0; i < 3; i++) {
      final file = File('${sourceDir.path}/variant_$i.png');
      await file.writeAsBytes(<int>[i + 1, i + 2, i + 3]);
      paths.add(file.path);
    }

    final base = service.brushes.firstWhere((brush) => brush.id == 'Brush0024');
    final custom = base.copyWith(
      id: 'RoundTripMultiTexture',
      customImagePath: null,
      customImagePaths: paths,
      customImageSelectionMode: BrushImageSelectionMode.sequential,
      dualBrushPath: paths[1],
      surfaceTexturePath: paths.first,
      surfaceTextureStrength: 63,
      surfaceTextureScale: 2.5,
    );
    service.addBrush(custom);

    final bundle = await service.exportBrush(custom.id);
    final archive = ZipDecoder().decodeBytes(await bundle.readAsBytes());
    expect(
      archive.files.where((file) => file.name.startsWith('images/')).length,
      paths.length,
    );
    expect(
      archive.files.any((file) => file.name == 'surface-texture.png'),
      isTrue,
    );
    final dataFile = archive.findFile('data.json');
    expect(dataFile, isNotNull);
    final brushJson = jsonDecode(utf8.decode(dataFile!.content as List<int>))
        as Map<String, dynamic>;
    expect(brushJson['dualBrushPath'], isNull);
    expect(brushJson['dualBrushImageIndex'], 1);

    final imported = await service.importBrushFile(bundle.path);
    expect(imported.customImagePaths.length, paths.length);
    expect(imported.dualBrushPath, imported.customImagePaths[1]);
    expect(
      imported.customImageSelectionMode,
      BrushImageSelectionMode.sequential,
    );
    expect(imported.surfaceTexturePath, isNotNull);
    expect(imported.surfaceTextureStrength, 63);
    expect(imported.surfaceTextureScale, 2.5);
    expect(File(imported.surfaceTexturePath!).existsSync(), isTrue);
    for (final path in imported.customImagePaths) {
      expect(File(path).existsSync(), isTrue);
    }
  });
}
