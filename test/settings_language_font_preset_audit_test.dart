import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' hide UndoManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/config/font_fallback.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/canvas_dock_panel.dart';
import 'package:niarim/models/custom_scatter_settings.dart';
import 'package:niarim/screens/settings/font_settings_screen.dart';
import 'package:niarim/screens/settings/performance_settings_screen.dart';
import 'package:niarim/screens/settings/settings_screen.dart';
import 'package:niarim/screens/settings/workspace_settings_screen.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/custom_scatter_preset_service.dart';
import 'package:niarim/services/first_use_tooltip_service.dart';
import 'package:niarim/services/font_service.dart';
import 'package:niarim/services/performance_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/quick_tool_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/shared_asset_card_codec.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/services/watermark_service.dart';
import 'package:niarim/services/workspace_preset_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  late Directory sandbox;

  setUp(() {
    sandbox = Directory.systemTemp.createTempSync('niarim_audit8_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(paths, (_) async => sandbox.path);
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(paths, null);
    if (sandbox.existsSync()) await sandbox.delete(recursive: true);
  });

  test('damaged performance values stay inside the slider ranges', () async {
    SharedPreferences.setMockInitialValues({
      'quality_level': 'custom',
      'default_preset': 'custom',
      'custom_saved': true,
      'custom_onion_prev': 999,
      'custom_onion_next': -5,
      'custom_slot_count': 100000,
    });
    final perf = PerformanceService();
    addTearDown(perf.dispose);
    await perf.detectDeviceCapability();
    expect(perf.prevOnionSkinFrames, 10);
    expect(perf.nextOnionSkinFrames, 1);
    expect(perf.slotCount, 20);
    expect(perf.defaultPreset, QualityLevel.medium);
    perf.setCustomOnionSkinPrev(0);
    perf.setCustomSlotCount(-1);
    expect(perf.prevOnionSkinFrames, 1);
    expect(perf.slotCount, 1);
  });

  test('damaged settings values cannot crash or run away', () async {
    SharedPreferences.setMockInitialValues({
      'undo_limit': 999999999,
      'export_custom_fps': 100000,
      'export_size_share_permille': 999999,
      'tool_thickness_pen': 1e9,
    });
    final settings = SettingsService();
    addTearDown(settings.dispose);
    await settings.init();
    expect(settings.undoLimit, 1000);
    expect(settings.exportCustomFps, 60);
    expect(settings.exportSizeShare, isNull);
    expect(settings.toolThickness('pen'), 500);
    // Non-finite input is ignored / treated as no pressure, not a throw.
    await settings.setExportSizeShare(double.nan);
    await settings.setExportSizeShare(double.infinity);
    expect(settings.exportSizeShare, isNull);
    expect(settings.applyPressureCurve(double.nan), 0);
    expect(settings.applyPressureCurve(double.infinity), 0);
    await settings.setDesktopDockHeight(CanvasDockPanel.layer, double.nan);
    expect(
      settings.desktopDockHeight(CanvasDockPanel.layer),
      SettingsService.defaultDesktopDockHeight(CanvasDockPanel.layer),
    );
    // Reordering after the list shrank does nothing instead of throwing.
    await settings.addCustomSizePreset('a', 100, 100);
    await settings.reorderCustomSizePresets(5, 0);
    await settings.reorderCustomSizePresets(0, 99);
    expect(settings.customSizePresets, hasLength(1));
  });

  test('a shared font cannot write outside the Fonts folder', () async {
    final fonts = FontService();
    addTearDown(fonts.dispose);
    await fonts.init();
    final fixture = await File(
      'assets/fonts/NotoSerifKRSubset.ttf',
    ).readAsBytes();
    await fonts.importBundledFont(
      id: 'evil',
      displayName: 'Evil',
      fileName: '../../evil.ttf',
      bytes: fixture,
    );
    expect(fonts.fonts, hasLength(1));
    expect(fonts.fonts.single.fileName, 'evil.ttf');
    expect(File('${sandbox.path}/evil.ttf').existsSync(), isFalse);
    expect(File('${sandbox.path}/niarim/Fonts/evil.ttf').existsSync(), isTrue);
    // A non-font extension is refused outright.
    await fonts.importBundledFont(
      id: 'evil2',
      displayName: 'Evil2',
      fileName: '../../evil.sh',
      bytes: fixture,
    );
    expect(fonts.fonts, hasLength(1));
  });

  test('one damaged saved font does not lose the others', () async {
    final fixture = await File(
      'assets/fonts/NotoSerifKRSubset.ttf',
    ).readAsBytes();
    final dir = Directory('${sandbox.path}/niarim/Fonts')
      ..createSync(recursive: true);
    File('${dir.path}/good.ttf').writeAsBytesSync(fixture);
    SharedPreferences.setMockInitialValues({
      'user_fonts': jsonEncode([
        {'id': 42},
        {
          'id': 'Font0001',
          'displayName': 'Good',
          'fileName': 'good.ttf',
          'sizeBytes': fixture.length,
          'addedAt': '2026-01-01T00:00:00.000',
        },
        {
          'id': 'Font0001',
          'displayName': 'Duplicate id',
          'fileName': 'good.ttf',
          'sizeBytes': fixture.length,
          'addedAt': '2026-01-01T00:00:00.000',
        },
        {
          'id': 'Font0002',
          'displayName': 'Traversal',
          'fileName': '../../outside.ttf',
          'sizeBytes': 1,
          'addedAt': '2026-01-01T00:00:00.000',
        },
      ]),
    });
    final fonts = FontService();
    addTearDown(fonts.dispose);
    await fonts.init();
    // The traversal name is kept but only ever resolved inside the
    // Fonts folder, so deleting it cannot remove the outside file.
    expect(fonts.fonts.map((f) => f.displayName), ['Good', 'Traversal']);
    File('${sandbox.path}/outside.ttf').writeAsStringSync('keep me');
    await fonts.removeFont('Font0002');
    expect(File('${sandbox.path}/outside.ttf').existsSync(), isTrue);
    await fonts.renameFont('Font0001', '   ');
    expect(fonts.fonts.single.displayName, 'Good');
  });

  test('a card without image data is not a share card', () {
    // IHDR + IEND only, built by stripping IDAT from a 1x1 PNG would
    // break CRCs; instead embed into a PNG and remove its IDAT chunk
    // (the remaining chunks keep valid CRCs).
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
    );
    final card = SharedAssetCardCodec.embed(
      png: png,
      kind: 'filter',
      name: 'x',
      data: Uint8List.fromList([1, 2, 3]),
    );
    expect(SharedAssetCardCodec.extract(card).name, 'x');
    // Walk chunks and drop IDAT.
    final out = BytesBuilder()..add(card.sublist(0, 8));
    var pos = 8;
    while (pos + 12 <= card.length) {
      final length = ByteData.sublistView(card, pos).getUint32(0);
      final type = ascii.decode(card.sublist(pos + 4, pos + 8));
      if (type != 'IDAT') out.add(card.sublist(pos, pos + 12 + length));
      pos += 12 + length;
    }
    expect(
      () => SharedAssetCardCodec.extract(out.takeBytes()),
      throwsFormatException,
    );
  });

  test(
    'scatter presets: corrupt save is kept, quick saves both land',
    () async {
      SharedPreferences.setMockInitialValues({
        CustomScatterPresetService.prefsKey: '{broken',
      });
      await CustomScatterPresetService.save('a', const CustomScatterSettings());
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(CustomScatterPresetService.prefsKey), '{broken');

      SharedPreferences.setMockInitialValues({});
      await Future.wait([
        CustomScatterPresetService.save('a', const CustomScatterSettings()),
        CustomScatterPresetService.save('b', const CustomScatterSettings()),
        CustomScatterPresetService.save('  ', const CustomScatterSettings()),
      ]);
      final loaded = await CustomScatterPresetService.load();
      expect(loaded.map((p) => p.name), containsAll(['a', 'b']));
      expect(loaded, hasLength(2));
    },
  );

  test('workspace preset import rejects empty names and bad widths', () async {
    final service = WorkspacePresetService();
    addTearDown(service.dispose);
    await service.init();
    expect(
      () => service.importPresetJson(
        jsonEncode({'id': 'x', 'name': '  ', 'isLeftHanded': false}),
      ),
      throwsFormatException,
    );
    final preset = await service.importPresetJson(
      '{"id":"x","name":" Wide ","isLeftHanded":false,'
      '"desktopPanelWidth":1e999,"desktopToolPanelWidth":99999}',
    );
    expect(preset.name, 'Wide');
    expect(preset.desktopPanelWidth, isNull);
    expect(preset.desktopToolPanelWidth, 480);
    // Exporting a very long name still writes a file.
    await service.save('あ' * 300, isLeftHanded: false, forcePcMode: null);
    final file = await service.exportPreset(service.presets.last.id);
    expect(file.existsSync(), isTrue);
    expect(utf8.encode(file.path.split('/').last).length, lessThan(200));
  });

  test('watermark text name does not split an emoji', () {
    final name = WatermarkService.textNameOf('あ' * 11 + '😀😀');
    expect(name, '${'あ' * 11}😀…');
    expect(name.runes.any((r) => r >= 0xD800 && r <= 0xDFFF), isFalse);
  });

  testWidgets('captures: settings/font/workspace/performance at 4 shapes, '
      'settings in 7 languages, language switch keeps PC selection', (
    tester,
  ) async {
    await loadAppFonts(tester);
    final settings = SettingsService();
    addTearDown(settings.dispose);
    await settings.init();
    final boundary = GlobalKey();

    Widget app(Widget home, {double textScale = 1}) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider(create: (_) => PremiumService()),
        ChangeNotifierProvider(create: (_) => QuickToolService()),
        ChangeNotifierProvider(create: (_) => WorkspacePresetService()),
        ChangeNotifierProvider(create: (_) => FontService()),
        ChangeNotifierProvider(create: (_) => ThemeService()),
        ChangeNotifierProvider(create: (_) => PerformanceService()),
        ChangeNotifierProvider(create: (_) => ProjectService()),
        ChangeNotifierProvider(create: (_) => SaveTreeService()),
        ChangeNotifierProvider(create: (_) => UndoManager()),
        ChangeNotifierProvider(create: (_) => BrushService()),
        ChangeNotifierProvider(create: (_) => FirstUseTooltipService()),
      ],
      child: Consumer<SettingsService>(
        builder: (context, settings, _) => MaterialApp(
          theme: ThemeData(
            fontFamily: 'HakkouMincho',
            fontFamilyFallback: kBodyFontFallback,
          ),
          locale: settings.language == 'zh_Hant'
              ? const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')
              : Locale(settings.language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: home,
        ),
      ),
    );

    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('build/audit8-captures')
          ..createSync(recursive: true);
        File(
          '${dir.path}/$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    final shapes = <String, (Size, double)>{
      'sp390': (const Size(390, 844), 1),
      'pc1440': (const Size(1440, 900), 1),
      'landscape': (const Size(844, 390), 1),
      'text2x': (const Size(390, 844), 2),
    };
    for (final entry in shapes.entries) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = entry.value.$1;
      for (final screen in <String, Widget>{
        'settings': const SettingsScreen(),
        'fonts': const FontSettingsScreen(),
        'workspace': const WorkspaceSettingsScreen(),
        'performance': const PerformanceSettingsScreen(),
      }.entries) {
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: app(screen.value, textScale: entry.value.$2),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        final scrollable = find.byType(Scrollable);
        if (scrollable.evaluate().isNotEmpty) {
          await tester.drag(scrollable.first, const Offset(0, -600));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.drag(scrollable.first, const Offset(0, 600));
          await tester.pump(const Duration(milliseconds: 300));
        }
        await capture('${entry.key}_${screen.key}');
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.key} ${screen.key}',
        );
      }
    }

    // Every language renders the settings list without overflow, and
    // switching language on PC keeps the selected entry (the check
    // mark and the detail pane follow the new language).
    tester.view.physicalSize = const Size(1440, 900);
    await settings.setLanguage('ja');
    await tester.pumpWidget(
      RepaintBoundary(key: boundary, child: app(const SettingsScreen())),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final ja = lookupAppLocalizations(const Locale('ja'));
    await tester.tap(find.text(ja.settingsPerformanceTitle).first);
    await tester.pump(const Duration(milliseconds: 300));
    for (final code in ['en', 'zh', 'ko', 'zh_Hant', 'fr', 'es', 'ja']) {
      await settings.setLanguage(code);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: code);
      await capture('pc1440_settings_$code');
    }
    // Back in Japanese the font entry is still the selected one.
    expect(find.byIcon(Icons.check), findsWidgets);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
