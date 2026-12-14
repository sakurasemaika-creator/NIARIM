// 再監査・領域C（2026-12-14）: 未実施の組み合わせ。
// カスタム散らし全パラメータ同時極端値 × 7言語 × 幅21（境界±1）、
// 書き出し画面 × 7言語 × 代表幅＋境界、連続操作（Undo/Redo高速、
// 保存中編集・並行保存、リサイズ中連打）、破損×プリセット/共有カード/
// フィルター重ね。キャプチャは REAUDIT_CAPTURE_DIR 指定時のみ書き出す。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' hide Layer;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/custom_scatter_settings.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/screens/export/export_screen.dart';
import 'package:niarim/screens/timeline/widgets/custom_scatter_params.dart';
import 'package:niarim/services/custom_scatter_preset_service.dart';
import 'package:niarim/services/shared_asset_card_codec.dart';
import 'package:niarim/services/shared_asset_card_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

const _locales = <Locale>[
  Locale('ja'),
  Locale('en'),
  Locale('es'),
  Locale('fr'),
  Locale('ko'),
  Locale('zh'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
];

String _localeName(Locale l) =>
    l.scriptCode == null ? l.languageCode : '${l.languageCode}_${l.scriptCode}';

const _widths = <double>[
  319, 320, 321, 359, 360, 361, 389, 390, 391, 833, 834, 835, //
  843, 844, 845, 1023, 1024, 1025, 1439, 1440, 1441,
];

Size _sizeFor(double width) {
  if (width >= 843 && width <= 845) return Size(width, 390); // 横向き
  if (width >= 1023) return Size(width, 900);
  if (width >= 833) return Size(width, 1112);
  return Size(width, 844);
}

/// 全パラメータ同時・極端値（スライダー上限/下限、トグル混在）。
const _extremeScatter = CustomScatterSettings(
  density: 200,
  speed: 100,
  randomness: 100,
  twinkle: 100,
  twinkleSpeed: 100,
  sway: 100,
  direction: -180,
  size: 60,
  sizeVariation: 100,
  rotation: 180,
  rotationSpeed: -100,
  opacity: 0,
  areaWidth: 5,
  areaHeight: 5,
  areaCenterX: 0,
  areaCenterY: 100,
  lifetime: 600,
  gravity: -100,
  wind: 100,
  hueShift: 100,
  colorVariation: 100,
  flipRandom: 1,
  blendAdd: 1,
  seed: 999999,
  moveEnabled: 0,
  randomnessEnabled: 0,
  swayEnabled: 0,
  twinkleEnabled: 0,
  rotationEnabled: 0,
  sizeVariationEnabled: 0,
  areaEnabled: 0,
  lifetimeEnabled: 0,
  gravityEnabled: 0,
  windEnabled: 0,
  hueEnabled: 0,
);

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  final dir = Platform.environment['REAUDIT_CAPTURE_DIR'];
  if (dir == null || dir.isEmpty) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// 共有カードの中身は data.json を入れたZIP（本番の書き出しと同じ形）。
Uint8List _cardData(String json) {
  final bytes = utf8.encode(json);
  final archive = Archive()
    ..addFile(ArchiveFile('data.json', bytes.length, bytes));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

class _CountAction extends UndoAction {
  _CountAction(this.box, this.delta, {this.throwOnUndo = false});
  final List<int> box;
  final int delta;
  final bool throwOnUndo;
  @override
  void undo() {
    if (throwOnUndo) throw StateError('undo failed');
    box[0] -= delta;
  }

  @override
  void redo() => box[0] += delta;
  @override
  String get description => 'count';
}

Project _project(String id, String name) {
  final at = DateTime.utc(2026, 12, 14);
  return Project(
    id: id,
    name: name,
    fps: 12,
    durationSeconds: 1,
    backgroundColor: 0xFFFFFFFF,
    createdAt: at,
    updatedAt: at,
    totalWorkSeconds: 0,
    exportWidth: 320,
    exportHeight: 180,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  testWidgets('scatter all-params extreme renders in 7 locales x 21 widths, '
      'with rapid toggles and mid-scroll resize', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final boundaryKey = GlobalKey();
    var settings = _extremeScatter;
    var changes = 0;

    Future<void> pumpAt(Locale locale, double width) async {
      tester.view.physicalSize = _sizeFor(width);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: RepaintBoundary(
              key: boundaryKey,
              child: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (context, setState) => CustomScatterParams(
                    settings: settings,
                    name: '散らし🎉\n改行入りとても長い名前のプリセットです',
                    onChanged: (s) => setState(() {
                      settings = s;
                      changes++;
                    }),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: '${_localeName(locale)} width=$width',
      );
    }

    for (final locale in _locales) {
      for (final width in _widths) {
        settings = _extremeScatter;
        await pumpAt(locale, width);
        // 代表幅では連打＋途中リサイズ（回転相当）も行う。
        if (width == 320 || width == 390 || width == 844 || width == 1440) {
          for (final key in const [
            'scatterFlip',
            'scatterBlendAdd',
            'scatterReshuffle',
          ]) {
            final finder = find.byKey(ValueKey(key));
            if (finder.evaluate().isEmpty) continue;
            await tester.ensureVisible(finder);
            await tester.pump();
            for (var i = 0; i < 5; i++) {
              await tester.tap(finder, warnIfMissed: false);
            }
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: '${_localeName(locale)} width=$width key=$key 連打',
            );
          }
          // リサイズ中操作: 幅を変えながらスイッチを押す。
          final moveSwitch = find.byKey(const ValueKey('scatterMoveSwitch'));
          if (moveSwitch.evaluate().isNotEmpty) {
            await tester.ensureVisible(moveSwitch);
            await tester.pump();
            for (final w in const [844.0, 320.0, 1440.0, 390.0]) {
              tester.view.physicalSize = _sizeFor(w);
              await tester.pump();
              await tester.tap(moveSwitch, warnIfMissed: false);
              await tester.pump();
              expect(
                tester.takeException(),
                isNull,
                reason: '${_localeName(locale)} resize→$w 中の操作',
              );
            }
          }
          await pumpAt(locale, width);
          if ((locale.languageCode == 'ja' &&
                  (width == 320 ||
                      width == 390 ||
                      width == 844 ||
                      width == 1440)) ||
              (locale.languageCode == 'fr' && width == 320) ||
              (locale.languageCode == 'ko' && width == 390) ||
              (locale.scriptCode == 'Hant' && width == 390)) {
            await _capture(
              tester,
              boundaryKey,
              'scatter_${_localeName(locale)}_${width.toInt()}',
            );
          }
        }
      }
    }
    expect(changes, greaterThan(0));
  });

  testWidgets(
    'export screen in 7 locales x representative widths, rapid setting '
    'changes with resize',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'ja'});
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final boundaryKey = GlobalKey();
      final providers = (await tester.runAsync(buildAppProviders))!;

      Future<void> pumpAt(Locale locale, double width) async {
        tester.view.physicalSize = _sizeFor(width);
        await tester.pumpWidget(
          MultiProvider(
            providers: providers,
            child: Builder(
              builder: (context) => MaterialApp(
                theme: context.watch<ThemeService>().themeDataFor(locale),
                locale: locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: RepaintBoundary(
                  key: boundaryKey,
                  child: const ExportScreen(projectId: 'missing-reaudit-c'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.takeException(),
          isNull,
          reason: 'export ${_localeName(locale)} width=$width',
        );
      }

      for (final locale in _locales) {
        for (final width in const [320.0, 390.0, 844.0, 1440.0]) {
          await pumpAt(locale, width);
          // 書き出し中設定変更相当: 品質・範囲・サイズを高速切替＋リサイズ。
          for (final key in const [
            'exportQuality-small',
            'exportQuality-high',
            'exportQuality-standard',
            'exportRangeAll',
            'exportRangeFrames',
            'exportUseWorkFps',
          ]) {
            final finder = find.byKey(ValueKey(key));
            if (finder.evaluate().isEmpty) continue;
            await tester.ensureVisible(finder);
            await tester.pump();
            await tester.tap(finder, warnIfMissed: false);
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: 'export ${_localeName(locale)} width=$width key=$key',
            );
          }
          tester.view.physicalSize = _sizeFor(width == 844 ? 390 : 844);
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'export ${_localeName(locale)} resize from $width',
          );
          if ((locale.languageCode == 'ja' && (width == 390 || width == 844)) ||
              (locale.languageCode == 'fr' && width == 320)) {
            await pumpAt(locale, width);
            await _capture(
              tester,
              boundaryKey,
              'export_${_localeName(locale)}_${width.toInt()}',
            );
          }
        }
      }
      // ja/fr の境界±1。
      for (final locale in const [Locale('ja'), Locale('fr')]) {
        for (final width in const [
          319.0, 321.0, 359.0, 361.0, 389.0, 391.0, //
          833.0, 835.0, 843.0, 845.0, 1023.0, 1025.0, 1439.0, 1441.0,
        ]) {
          await pumpAt(locale, width);
        }
      }
    },
  );

  test('undo/redo rapid fire, max shrink, and a throwing action', () {
    final manager = UndoManager()..selectProject('p1');
    final box = [0];
    for (var i = 0; i < 200; i++) {
      box[0]++;
      manager.push(_CountAction(box, 1));
    }
    expect(manager.undoCount, 50); // 既定上限
    for (var i = 0; i < 300; i++) {
      manager.undo();
      manager.redo();
    }
    expect(box[0], 200);
    // 上限を縮めてから redo 連打しても上限を超えないこと。
    for (var i = 0; i < 50; i++) {
      manager.undo();
    }
    manager.setMaxUndoCount(5);
    for (var i = 0; i < 50; i++) {
      manager.redo();
    }
    expect(manager.undoCount, lessThanOrEqualTo(5));
    // 空で連打しても例外にならない。
    for (var i = 0; i < 100; i++) {
      manager.undo();
    }
    for (var i = 0; i < 100; i++) {
      manager.undo();
    }
    expect(manager.canUndo, isFalse);
    // 例外を投げるアクション: 履歴から消えず、再試行できること。
    final throwing = UndoManager()..selectProject('p2');
    throwing.push(_CountAction(box, 1, throwOnUndo: true));
    expect(() => throwing.undo(), throwsStateError);
    expect(throwing.canUndo, isTrue, reason: 'undoが失敗したアクションが履歴から消えてはいけない');
  });

  test('concurrent saves to one path and editing between saves', () async {
    final dir = await Directory.systemTemp.createTemp('reaudit-c-');
    addTearDown(() => dir.delete(recursive: true));
    final tiles = TileManager(canvasWidth: 320, canvasHeight: 180);
    addTearDown(tiles.dispose);
    List<Scene> scenes(String layerName) => [
      Scene(
        id: 'Scene0001',
        index: 0,
        frames: [
          Frame(
            index: 0,
            layers: [
              Layer(
                id: 'Layer0001',
                name: layerName,
                type: LayerType.normal,
                opacity: 100,
              ),
            ],
          ),
        ],
      ),
    ];
    final path = '${dir.path}/work.niapro';
    // 同一パスへ並行保存×4（保存中編集相当に内容を変えながら）。
    await Future.wait([
      for (var i = 0; i < 4; i++)
        NiaproSerializer.saveToPath(
          filePath: path,
          project: _project('p1', '作品$i'),
          scenes: scenes('レイヤー$i'),
          tileManager: tiles,
        ),
    ]);
    final loaded = await NiaproSerializer.load(path);
    expect(loaded.project.name, matches(RegExp(r'^作品[0-3]$')));
    // 保存直後に編集して再保存 → 最新内容で読める。
    await NiaproSerializer.saveToPath(
      filePath: path,
      project: _project('p1', '編集後'),
      scenes: scenes('編集後レイヤー'),
      tileManager: tiles,
    );
    final reloaded = await NiaproSerializer.load(path);
    expect(reloaded.project.name, '編集後');
  });

  test('all-corrupt scatter settings survive preset and share card', () {
    final corrupt = <String, Object?>{
      for (final key in const CustomScatterSettings().toJson().keys)
        key: switch (key) {
          'imageBase64' => '!!!not-base64!!!',
          'colorArgb' => 'red',
          _ => double.infinity,
        },
    };
    final settings = CustomScatterSettings.fromJson(corrupt);
    for (final value in settings.toJson().values) {
      if (value is num) expect(value.isFinite, isTrue);
    }
    final preset = CustomScatterPreset(
      name: '🎉\n${'長' * 500}',
      settings: settings,
    );
    final restored = CustomScatterPreset.fromJson(
      jsonDecode(jsonEncode(preset.toJson())) as Map<String, dynamic>,
    );
    expect(restored.settings.toJson(), settings.toJson());

    // 共有カード往復（全パラメータ極端値）。
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
    );
    final data = _cardData(
      jsonEncode(
        CustomScatterPreset(name: '極端', settings: _extremeScatter).toJson(),
      ),
    );
    final card = SharedAssetCardCodec.embed(
      png: png,
      kind: CustomScatterPresetService.shareCardKind,
      name: '極端',
      data: data,
    );
    final (raw, _) = SharedAssetCardService.decodeSettingsCard(
      card,
      kind: CustomScatterPresetService.shareCardKind,
    );
    final back = CustomScatterPreset.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    expect(back.settings.toJson(), _extremeScatter.toJson());
  });

  test('stacked filters with corrupt params round-trip finite', () {
    // 重ねたフィルター全種の数値パラメータを同時に破損させる。
    for (final kind in FilterKind.values) {
      final base = FilterDef(id: 'F-${kind.name}', name: kind.name, kind: kind);
      final json = base.toJson();
      for (final key in json.keys.toList()) {
        final value = json[key];
        if (value is double) json[key] = double.infinity;
        if (value is List && value.isNotEmpty && value.first is num) {
          json[key] = [double.infinity, double.nan, -1e308, 'x', null];
        }
      }
      final restored = FilterDef.fromJson(json);
      final out = jsonEncode(restored.toJson());
      final decoded = jsonDecode(out) as Map<String, dynamic>;
      void checkFinite(Object? v) {
        if (v is num) expect(v.isFinite, isTrue, reason: kind.name);
        if (v is List) v.forEach(checkFinite);
        if (v is Map) v.values.forEach(checkFinite);
      }

      checkFinite(decoded);
    }
  });

  // ── 3つ以上の操作組み合わせ ──────────────────────────────

  testWidgets('combo: scatter all-params + rotation resize + undo/redo rapid + '
      'locale switch', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final manager = UndoManager()..selectProject('combo');
    var settings = _extremeScatter;
    final history = <CustomScatterSettings>[settings];
    for (final locale in _locales) {
      for (final width in const [390.0, 844.0, 320.0, 1440.0]) {
        tester.view.physicalSize = _sizeFor(width);
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (context, setState) => CustomScatterParams(
                    settings: settings,
                    onChanged: (s) => setState(() {
                      final before = settings;
                      settings = s;
                      history.add(s);
                      manager.push(
                        _SettingsAction(
                          apply: (v) => settings = v,
                          before: before,
                          after: s,
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final flip = find.byKey(const ValueKey('scatterFlip'));
        await tester.ensureVisible(flip);
        await tester.pump();
        for (var i = 0; i < 10; i++) {
          await tester.tap(flip, warnIfMissed: false);
          manager.undo();
          manager.redo();
        }
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: 'combo scatter ${_localeName(locale)} width=$width',
        );
      }
    }
    expect(history.length, greaterThan(10));
  });

  testWidgets('combo: corrupt filter stack + preset save + share-card import + '
      'locale switch render', (tester) async {
    SharedPreferences.setMockInitialValues({});
    // 1) 破損フィルター重ねを読み直す。
    final stacked = [
      for (final kind in FilterKind.values.take(8))
        FilterDef.fromJson({
          ...FilterDef(
            id: 'S-${kind.name}',
            name: kind.name,
            kind: kind,
          ).toJson(),
          'strength': double.infinity,
        }),
    ];
    expect(stacked.every((f) => f.strength.isFinite), isTrue);
    // 2) 散らしプリセット保存（同名連打）→ 3) 共有カード取込。
    for (var i = 0; i < 5; i++) {
      await CustomScatterPresetService.save('同名', _extremeScatter);
    }
    final loaded = await CustomScatterPresetService.load();
    expect(loaded.where((p) => p.name == '同名').length, 1);
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
    );
    final card = SharedAssetCardCodec.embed(
      png: png,
      kind: CustomScatterPresetService.shareCardKind,
      name: '同名',
      data: _cardData(jsonEncode(loaded.single.toJson())),
    );
    final (raw, _) = SharedAssetCardService.decodeSettingsCard(
      card,
      kind: CustomScatterPresetService.shareCardKind,
    );
    final imported = CustomScatterPreset.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    // 4) 言語切替しながら取り込んだ設定で描画。
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final locale in _locales) {
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: CustomScatterParams(
                settings: imported.settings,
                name: imported.name,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: 'combo preset/card ${_localeName(locale)} width=390',
      );
    }
  });

  testWidgets('combo: export + rapid setting change + back spam + resize', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ja'});
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(390, 844);
    final providers = (await tester.runAsync(buildAppProviders))!;
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            navigatorKey: navigatorKey,
            theme: context.watch<ThemeService>().themeDataFor(
              const Locale('ja'),
            ),
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: Text('home')),
          ),
        ),
      ),
    );
    await tester.pump();
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const ExportScreen(projectId: 'missing-reaudit-c'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    for (final key in const [
      'exportQuality-small',
      'exportQuality-high',
      'exportRangeFrames',
      'exportRangeAll',
    ]) {
      final finder = find.byKey(ValueKey(key));
      if (finder.evaluate().isEmpty) continue;
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder, warnIfMissed: false);
      await tester.pump();
    }
    // リサイズしながら戻る連打（2回目以降はホームで止まること）。
    tester.view.physicalSize = const Size(844, 390);
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      final back = find.byType(BackButton);
      if (back.evaluate().isNotEmpty) {
        await tester.tap(back.first, warnIfMissed: false);
      } else {
        navigatorKey.currentState!.maybePop();
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('home'), findsOneWidget);
  });

  test(
    'combo: concurrent saves + project switch + undo rapid across projects',
    () async {
      final dir = await Directory.systemTemp.createTemp('reaudit-c2-');
      addTearDown(() => dir.delete(recursive: true));
      final tiles = TileManager(canvasWidth: 320, canvasHeight: 180);
      addTearDown(tiles.dispose);
      final manager = UndoManager();
      final box = [0];
      final saves = <Future<File>>[];
      for (var i = 0; i < 6; i++) {
        // アカウント/プロジェクト切替相当: 保存中に操作対象を切り替える。
        manager.selectProject('p${i % 2}');
        box[0]++;
        manager.push(_CountAction(box, 1));
        manager.undo();
        manager.redo();
        saves.add(
          NiaproSerializer.saveToPath(
            filePath: '${dir.path}/p${i % 2}.niapro',
            project: _project('p${i % 2}', '作品$i'),
            scenes: [
              Scene(
                id: 'Scene0001',
                index: 0,
                frames: [Frame(index: 0, layers: const [])],
              ),
            ],
            tileManager: tiles,
          ),
        );
      }
      await Future.wait(saves);
      for (final id in const ['p0', 'p1']) {
        final loaded = await NiaproSerializer.load('${dir.path}/$id.niapro');
        expect(loaded.project.id, id);
      }
      expect(box[0], 6);
    },
  );

  // ── 2手の未実施組み合わせ ────────────────────────────────

  test('2-hand: layer add/remove rapid + undo/redo spam, last layer', () {
    final layers = <String>['L0'];
    final manager = UndoManager()..selectProject('layers');
    void add(String id, int index) {
      if (!layers.contains(id)) {
        layers.insert(index.clamp(0, layers.length), id);
      }
    }

    void remove(String id) => layers.remove(id);
    for (var i = 1; i <= 100; i++) {
      final id = 'L$i';
      add(id, layers.length);
      manager.push(
        LayerAddUndoAction(
          projectId: 'layers',
          sceneId: 'S1',
          frameIndex: 0,
          layerId: id,
          insertIndex: i,
          doAdd: (_, _, _, layerId, index) => add(layerId, index),
          doRemove: (_, _, _, layerId) => remove(layerId),
        ),
      );
    }
    expect(layers.length, 101); // 履歴上限50件でも実レイヤーは残る
    expect(manager.undoCount, 50);
    for (var i = 0; i < 200; i++) {
      manager.undo();
      manager.redo();
    }
    expect(layers.toSet().length, layers.length); // 重複なし
    // 最後の1枚まで削除＋Undo連打。
    while (layers.length > 1) {
      final id = layers.last;
      final index = layers.length - 1;
      remove(id);
      manager.push(
        LayerRemoveUndoAction(
          projectId: 'layers',
          sceneId: 'S1',
          frameIndex: 0,
          layerId: id,
          removedIndex: index,
          doAdd: (_, _, _, layerId, at) => add(layerId, at),
          doRemove: (_, _, _, layerId) => remove(layerId),
        ),
      );
    }
    expect(layers.length, 1);
    for (var i = 0; i < 100; i++) {
      manager.undo();
    }
    expect(layers.toSet().length, layers.length);
  });

  test('2-hand: export size odd/boundary shares stay positive', () {
    for (final share in const [0.0, -1.0, 0.01, 0.5, 1.0, 2.0, 100.0]) {
      final size = ExportScreen.debugSizeAt(
        _project('p', 'x'),
        share,
        evenSides: true,
      );
      expect(size.width, greaterThan(0), reason: 'share=$share');
      expect(size.height, greaterThan(0), reason: 'share=$share');
      expect(size.width.isEven, isTrue, reason: 'share=$share');
      expect(size.height.isEven, isTrue, reason: 'share=$share');
    }
  });
}

class _SettingsAction extends UndoAction {
  _SettingsAction({
    required this.apply,
    required this.before,
    required this.after,
  });
  final void Function(CustomScatterSettings) apply;
  final CustomScatterSettings before;
  final CustomScatterSettings after;
  @override
  void undo() => apply(before);
  @override
  void redo() => apply(after);
  @override
  String get description => 'scatter settings';
}
