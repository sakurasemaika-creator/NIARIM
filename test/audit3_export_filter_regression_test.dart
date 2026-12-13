import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/export_audio.dart';
import 'package:niarim/engine/export_window.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/models/custom_scatter_settings.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/screens/export/export_screen.dart';
import 'package:niarim/screens/timeline/widgets/custom_scatter_params.dart';
import 'package:niarim/services/custom_scatter_preset_service.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/services/shared_asset_card_codec.dart';
import 'package:niarim/services/shared_asset_card_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 監査順位3（書き出し・フィルター・カスタム散らし）の回帰：
/// 散らし共有カードが必ず失敗したこと、奇数キャンバスのMP4、
/// 破損・巨大な散らし設定、無限大のフェードと演出パラメータ、
/// 保存済み一覧への通常フィルター混入。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
  );

  Uint8List scatterCard() {
    final settings = utf8.encode(
      jsonEncode({
        'name': 'カスタム散らし',
        'settings': const CustomScatterSettings(density: 42).toJson(),
        'isFavorite': false,
      }),
    );
    final archive = Archive()
      ..addFile(ArchiveFile('data.json', settings.length, settings));
    return SharedAssetCardCodec.embed(
      png: png,
      kind: CustomScatterPresetService.shareCardKind,
      name: 'カスタム散らし',
      data: Uint8List.fromList(ZipEncoder().encode(archive)!),
    );
  }

  test('a custom-scatter share card exports and imports again', () {
    final card = scatterCard();
    final (raw, image) = SharedAssetCardService.decodeSettingsCard(
      card,
      kind: CustomScatterPresetService.shareCardKind,
    );
    expect(image, isNull);
    final preset = CustomScatterPreset.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    expect(preset.settings.density, 42);
    // The same card in another list is refused as the wrong kind.
    expect(
      () => SharedAssetCardService.decodeSettingsCard(card, kind: 'filter'),
      throwsFormatException,
    );
  });

  test('the scatter card is labelled as scatter, not as a stamp', () {
    final l10n = lookupAppLocalizations(const Locale('ja'));
    final texts = SharedAssetCardService.debugCardTextLayout(
      l10n,
      kind: CustomScatterPresetService.shareCardKind,
      name: 'カスタム散らし',
      sourceImageCount: 0,
      strokeRendered: false,
    ).map((block) => block.text).join('\n');
    expect(texts, contains('カスタム散らし'));
    expect(texts, isNot(contains('スタンプ')));
    // A scatter card picked in the brush list no longer claims to be a
    // stamp card either.
    expect(l10n.shareCardWrongKind('customScatter'), isNot(contains('スタンプ')));
    expect(l10n.shareCardWrongKind('stamp'), contains('スタンプ'));
  });

  test('scatter settings from a file stay inside the sliders', () {
    final settings = CustomScatterSettings.fromJson({
      'density': 300,
      'lifetime': 3600,
      'areaCenterX': -50,
      'seed': double.infinity,
      'speed': 'fast',
      'imageBase64': 'a' * (CustomScatterSettings.maxImageBase64Length + 1),
    });
    expect(settings.density, 200);
    expect(settings.lifetime, 600);
    expect(settings.areaCenterX, 0);
    expect(settings.seed, 0);
    expect(settings.speed, const CustomScatterSettings().speed);
    expect(settings.imageBase64, isNull);
  });

  testWidgets('a damaged scatter picture does not break the sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: CustomScatterParams(
              settings: const CustomScatterSettings(
                imageBase64: 'not base64!!',
                density: 300,
              ),
              onChanged: (_) {},
              colorRow: const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The density shows at the slider's end, not past it.
    expect(find.text('200'), findsWidgets);
    expect(find.text('300'), findsNothing);
  });

  test('an odd canvas is evened for MP4 only, at 100% too', () {
    final project = Project(
      id: 'p',
      name: 'odd',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      totalWorkSeconds: 0,
      exportWidth: 63,
      exportHeight: 35,
    );
    expect(ExportScreen.debugSizeAt(project, 1, evenSides: true), (
      width: 64,
      height: 36,
    ));
    expect(ExportScreen.debugSizeAt(project, 1), (width: 63, height: 35));
    expect(ExportScreen.debugSizeAt(project, 1 / 2, evenSides: true), (
      width: 32,
      height: 18,
    ));
    expect(ExportScreen.debugSizeAt(project, 1 / 2), (width: 32, height: 18));
  });

  test('filter settings survive wrong types and infinite numbers', () {
    final filter = FilterDef.fromJson({
      'id': 'x',
      'name': '色調調整',
      'kind': 'colorAdjust',
      'strength': 'strong',
      'caSaturation': double.infinity,
      'caBrightness': 1e308,
      'colorLevels': 6.0,
      'isFavorite': 'yes',
      'toneCurvePoints': ['a', 0.5, double.infinity, 1],
      'pixelExplicitColors': ['a', 0xFF112233],
      'noiseSeed': double.infinity,
    });
    expect(filter.strength, 8);
    expect(filter.caSaturation, 0);
    expect(filter.caBrightness, 1000000);
    expect(filter.colorLevels, 6);
    expect(filter.isFavorite, isFalse);
    expect(filter.toneCurvePoints, [0.5, 1.0]);
    expect(filter.pixelExplicitColors, [0xFF112233]);
    expect(filter.noiseSeed, 1984);
    expect(
      () => FilterDef.fromJson({'id': 3, 'name': 'x', 'kind': 'colorAdjust'}),
      throwsFormatException,
    );
    expect(FilterDef.hasKnownKind({'kind': 3}), isFalse);
  });

  test('an infinite fade never reaches the FFmpeg filter text', () {
    for (final elapsed in [0.0, 1.0]) {
      final filters = AudioClipEnvelope.ffmpegFilters(
        clipSeconds: 10,
        durationSeconds: 10,
        volume: double.nan,
        fadeInSeconds: double.infinity,
        fadeOutSeconds: double.infinity,
        elapsedSeconds: elapsed,
      ).join(',');
      expect(filters, isNot(contains('Infinity')));
      expect(filters, isNot(contains('NaN')));
    }
    expect(
      AudioClipEnvelope.gainAt(
        elapsedSeconds: 1,
        clipSeconds: 10,
        volume: 0.5,
        fadeInSeconds: double.infinity,
      ),
      0.5,
    );
  });

  test('a range export keeps the fade it starts in the middle of', () async {
    final dir = Directory.systemTemp.createTempSync('niarim-audit3-audio-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/a.wav')..writeAsBytesSync([0]);
    final scene = Scene(
      id: 's1',
      index: 0,
      frames: [for (var f = 0; f < 100; f++) Frame(index: f, layers: const [])],
      audioClips: const [
        AudioClip(
          id: 'c1',
          label: 'a',
          materialId: 'a',
          startFrame: 0,
          lengthFrames: 100,
          fadeIn: 5,
        ),
      ],
    );
    final plan = await buildExportAudioPlan(
      scenes: [scene],
      sourceFps: 10,
      window: const ExportWindow(sceneId: 's1', start: 25, end: 99),
      pathOf: (_) async => file.path,
    );
    final source = plan.sources.single;
    expect(source.elapsedSeconds, closeTo(2.5, 1e-9));
    expect(source.fadeInSeconds, 5);
    final filters = AudioClipEnvelope.ffmpegFilters(
      clipSeconds: source.clipSeconds,
      durationSeconds: source.durationSeconds,
      volume: source.volume,
      fadeInSeconds: source.fadeInSeconds,
      fadeOutSeconds: source.fadeOutSeconds,
      elapsedSeconds: source.elapsedSeconds,
    ).join(',');
    // Half-way through the fade at the first exported frame, not
    // restarted from silence.
    expect(filters, contains('(2.500000+t)/5.000000'));
  });

  test('the saved-settings list holds presets only', () async {
    SharedPreferences.setMockInitialValues({});
    final service = FilterService();
    await service.init();
    addTearDown(service.dispose);
    service.addFilter(
      const FilterDef(
        id: 'custom_dup',
        name: '複製したぼかし',
        kind: FilterKind.gaussianBlur,
      ),
      select: false,
    );
    expect(service.savedSettingsFor(FilterKind.gaussianBlur), isEmpty);
    await service.saveSettingsPreset(
      const FilterDef(id: 'x', name: 'ガウスぼかし', kind: FilterKind.gaussianBlur),
      '弱いぼかし',
    );
    expect(
      service.savedSettingsFor(FilterKind.gaussianBlur).single.name,
      '弱いぼかし',
    );
  });
}
