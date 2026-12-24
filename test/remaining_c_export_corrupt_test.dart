// 残作業C（2026-12-15）後半: 実エンコード中書き出し操作と破損データ新規組み合わせ。
// GIFはcompute isolateの実エンコード、PNG連番も実書き出し。MP4/WebM/AVIの
// 最終エンコードは端末ハードウェア/FFmpeg依存でLinuxでは実行できないため、
// フレーム描画段階での取消までを実操作し、最終段階は範囲外として報告する。
@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/custom_scatter_settings.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/save_node.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/screens/export/export_screen.dart';
import 'package:niarim/services/custom_scatter_preset_service.dart';
import 'package:niarim/services/export_storage.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/shared_asset_card_codec.dart';
import 'package:niarim/services/shared_asset_card_service.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_path_provider.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';
import 'helpers/pump_real_async.dart';

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

/// 毎コマ色が変わるシーン（同一コマ再利用で短絡しない）。
({List<Scene> scenes, TileManager tiles}) _scene(int frames, int w, int h) {
  const layer = Layer(id: 'Layer0001', name: 'L', type: LayerType.normal);
  final scenes = [
    Scene(
      id: 'Scene0001',
      index: 0,
      frames: [
        for (var i = 0; i < frames; i++) Frame(index: i, layers: const [layer]),
      ],
    ),
  ];
  final tiles = TileManager(canvasWidth: w, canvasHeight: h);
  for (var f = 0; f < frames; f++) {
    final pixels = Uint8List(w * h * 4);
    for (var i = 0; i < pixels.length; i += 4) {
      final p = i ~/ 4;
      pixels[i] = (p + f * 37) % 256;
      pixels[i + 1] = (p * 3 + f * 91) % 256;
      pixels[i + 2] = (p * 7 + f * 53) % 256;
      pixels[i + 3] = 255;
    }
    tiles.replaceLayerPixels(frameLayerKey('Scene0001', f, layer.id), pixels);
  }
  return (scenes: scenes, tiles: tiles);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  group('real encode export operations', () {
    late Directory root;
    late Directory documents;
    setUp(() async {
      root = await Directory.systemTemp.createTemp('niarim-remain-c-');
      documents = Directory('${root.path}/documents')..createSync();
      // Linuxではpath_provider_linuxがDart実装でMethodChannelのモックが
      // 効かないため、プラットフォーム実装そのものを差し替える。
      installFakePathProvider(() => documents.path);
      ExportStorage.invalidate();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pathChannel, (call) async {
            if (call.method == 'getApplicationDocumentsDirectory') {
              return documents.path;
            }
            return root.path;
          });
    });
    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pathChannel, null);
      ExportStorage.invalidate();
      if (await root.exists()) await root.delete(recursive: true);
    });

    List<File> exported(String ext) {
      final dir = ExportStorage.managedDirectoryIn(documents);
      if (!dir.existsSync()) return const [];
      return dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith(ext))
          .toList();
    }

    test('cancel during real GIF encoding stage publishes nothing', () async {
      final s = _scene(24, 160, 90);
      addTearDown(s.tiles.dispose);
      final token = ExportCancelToken();
      var sawEncoding = false;
      await expectLater(
        ExportEngine().exportGif(
          projectName: '取消🎉',
          scenes: s.scenes,
          tileManager: s.tiles,
          fps: 12,
          drawingWidth: 160,
          drawingHeight: 90,
          width: 160,
          height: 90,
          backgroundColor: 0xFFFFFFFF,
          cancelToken: token,
          onStage: (stage) {
            if (stage == ExportStage.encoding) {
              sawEncoding = true;
              // 実エンコード（compute）開始直後に取消連打。
              for (var i = 0; i < 5; i++) {
                token.cancel();
              }
            }
          },
        ),
        throwsA(isA<ExportCancelledException>()),
      );
      expect(sawEncoding, isTrue);
      expect(exported('.gif'), isEmpty, reason: 'cancelled GIF not published');
    });

    test(
      'two real GIF exports same name at once, cancel one, other completes',
      () async {
        final a = _scene(18, 128, 72);
        final b = _scene(18, 128, 72);
        addTearDown(a.tiles.dispose);
        addTearDown(b.tiles.dispose);
        final tokenA = ExportCancelToken();
        final futureA = ExportEngine().exportGif(
          projectName: '同時',
          scenes: a.scenes,
          tileManager: a.tiles,
          fps: 12,
          drawingWidth: 128,
          drawingHeight: 72,
          width: 128,
          height: 72,
          backgroundColor: 0xFFFFFFFF,
          cancelToken: tokenA,
          onProgress: (current, total) {
            if (current >= 3) tokenA.cancel();
          },
        );
        final futureB = ExportEngine().exportGif(
          projectName: '同時',
          scenes: b.scenes,
          tileManager: b.tiles,
          fps: 12,
          drawingWidth: 128,
          drawingHeight: 72,
          width: 128,
          height: 72,
          backgroundColor: 0xFFFFFFFF,
        );
        await expectLater(futureA, throwsA(isA<ExportCancelledException>()));
        final outputB = await futureB;
        expect(File(outputB).existsSync(), isTrue);
        expect(File(outputB).lengthSync(), greaterThan(100));
        // GIFヘッダの実在確認（実エンコード結果）。
        final head = File(outputB).readAsBytesSync().sublist(0, 6);
        expect(String.fromCharCodes(head), startsWith('GIF8'));
        expect(exported('.gif').length, 1);
      },
    );

    test(
      'cancel during MP4/AVI frame rendering leaves no partial file',
      () async {
        for (final format in const ['mp4', 'avi']) {
          final s = _scene(20, 128, 72);
          final token = ExportCancelToken();
          final engine = ExportEngine();
          final future = format == 'mp4'
              ? engine.exportMp4(
                  projectName: '途中取消',
                  scenes: s.scenes,
                  tileManager: s.tiles,
                  fps: 12,
                  drawingWidth: 128,
                  drawingHeight: 72,
                  width: 128,
                  height: 72,
                  backgroundColor: 0xFFFFFFFF,
                  cancelToken: token,
                  onProgress: (current, total) {
                    if (current >= 2) token.cancel();
                  },
                )
              : engine.exportAvi(
                  projectName: '途中取消',
                  scenes: s.scenes,
                  tileManager: s.tiles,
                  fps: 12,
                  drawingWidth: 128,
                  drawingHeight: 72,
                  width: 128,
                  height: 72,
                  backgroundColor: 0xFFFFFFFF,
                  cancelToken: token,
                  onProgress: (current, total) {
                    if (current >= 2) token.cancel();
                  },
                );
          await expectLater(
            future,
            throwsA(isA<ExportCancelledException>()),
            reason: format,
          );
          s.tiles.dispose();
          expect(exported('.$format'), isEmpty, reason: format);
        }
      },
    );

    test('PNG sequence real export cancelled mid-way leaves nothing, '
        'then a full run succeeds', () async {
      final s = _scene(16, 96, 54);
      addTearDown(s.tiles.dispose);
      final token = ExportCancelToken();
      await expectLater(
        ExportEngine().exportFrameSequence(
          projectName: '連番',
          scenes: s.scenes,
          tileManager: s.tiles,
          drawingWidth: 96,
          drawingHeight: 54,
          width: 96,
          height: 54,
          backgroundColor: 0xFFFFFFFF,
          sourceFps: 12,
          cancelToken: token,
          onProgress: (current, total) {
            if (current >= 3) token.cancel();
          },
        ),
        throwsA(isA<ExportCancelledException>()),
      );
      expect(exported('.png'), isEmpty);
      final paths = await ExportEngine().exportFrameSequence(
        projectName: '連番',
        scenes: s.scenes,
        tileManager: s.tiles,
        drawingWidth: 96,
        drawingHeight: 54,
        width: 96,
        height: 54,
        backgroundColor: 0xFFFFFFFF,
        sourceFps: 12,
      );
      expect(paths.length, 16);
      for (final path in paths) {
        expect(File(path).existsSync(), isTrue);
      }
    });
  });

  testWidgets(
    'export screen real GIF: back spam + resize + cancel spam during encode',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
        'language': 'ja',
        'export_format': 'gif',
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final providers = (await tester.runAsync(buildAppProviders))!;
      final locale = ValueNotifier<Locale>(const Locale('ja'));
      addTearDown(locale.dispose);
      late ProjectService projects;
      String? projectId;
      final open = ValueNotifier<bool>(false);
      addTearDown(open.dispose);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => ValueListenableBuilder<bool>(
              valueListenable: open,
              builder: (_, show, _) => show && projectId != null
                  ? ExportScreen(projectId: projectId)
                  : const SizedBox.expand(),
            ),
          ),
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: SizedBox.expand()),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: providers,
          child: Builder(
            builder: (context) {
              projects = context.read<ProjectService>();
              return ValueListenableBuilder<Locale>(
                valueListenable: locale,
                builder: (_, loc, _) => MaterialApp.router(
                  routerConfig: router,
                  locale: loc,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                ),
              );
            },
          ),
        ),
      );
      final project = (await tester.runAsync(
        () => projects.createProject(
          name: '実書き出し',
          exportWidth: 320,
          exportHeight: 180,
          fps: 12,
          durationSeconds: 3,
          backgroundColor: 0xFFFFFFFF,
        ),
      ))!;
      projectId = project.id;
      open.value = true;
      await pumpRealAsync(tester, const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);

      // 書き出し開始ボタンを探して押す（画面下部の主ボタン）。
      final start = find.byType(FilledButton);
      expect(start.evaluate(), isNotEmpty);
      await tester.ensureVisible(start.last);
      await tester.pump();
      await tester.tap(start.last, warnIfMissed: false);
      var sawProgress = false;
      // 実エンコード中: 戻る連打＋リサイズ＋言語切替＋取消連打。
      for (var i = 0; i < 8; i++) {
        await pumpRealAsync(tester, const Duration(milliseconds: 120));
        await tester.binding.handlePopRoute();
        tester.view.physicalSize = i.isEven
            ? const Size(844, 390)
            : const Size(320, 844);
        locale.value = _localesForExport[i % _localesForExport.length];
        await tester.pump();
        final cancel = find.text(
          lookupAppLocalizations(locale.value).commonCancel,
        );
        if (cancel.evaluate().isNotEmpty) {
          await tester.tap(cancel.first, warnIfMissed: false);
          await tester.pump();
        }
        if (find.byType(LinearProgressIndicator).evaluate().isNotEmpty) {
          sawProgress = true;
        }
        if (find.byType(AlertDialog).evaluate().isEmpty &&
            find.byType(LinearProgressIndicator).evaluate().isEmpty) {
          break;
        }
      }
      // 終わるまで待つ（完了ダイアログ or 取消スナックバー or 画面復帰）。
      for (var i = 0; i < 60; i++) {
        await pumpRealAsync(tester, const Duration(milliseconds: 250));
        if (find.byType(LinearProgressIndicator).evaluate().isEmpty) break;
      }
      expect(sawProgress, isTrue, reason: 'real export progress was shown');
      expect(tester.takeException(), isNull);
      // ダイアログが残っていたら閉じる。
      await tester.tapAt(const Offset(4, 4));
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      open.value = false;
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  group('corrupt data, new combinations', () {
    test('share card: truncated / wrong kind / corrupt zip / huge name', () {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
      );
      Uint8List zipOf(String json) {
        final bytes = utf8.encode(json);
        final archive = Archive()
          ..addFile(ArchiveFile('data.json', bytes.length, bytes));
        return Uint8List.fromList(ZipEncoder().encode(archive)!);
      }

      final good = SharedAssetCardCodec.embed(
        png: png,
        kind: CustomScatterPresetService.shareCardKind,
        name: '🎉\n${'長' * 2000}',
        data: zipOf(
          jsonEncode(
            const CustomScatterPreset(
              name: 'x',
              settings: CustomScatterSettings(density: 42),
            ).toJson(),
          ),
        ),
      );
      // 正常系は読める。
      final (raw, _) = SharedAssetCardService.decodeSettingsCard(
        good,
        kind: CustomScatterPresetService.shareCardKind,
      );
      expect(jsonDecode(raw), isA<Map>());
      // 別種として読む・切断・ゴミ・空は例外か空で、クラッシュしない。
      for (final bad in <Uint8List>[
        good.sublist(0, good.length ~/ 2),
        good.sublist(0, 16),
        Uint8List(0),
        Uint8List.fromList(List.filled(4096, 0xAB)),
        png,
      ]) {
        var threw = false;
        try {
          SharedAssetCardService.decodeSettingsCard(
            bad,
            kind: CustomScatterPresetService.shareCardKind,
          );
        } catch (_) {
          threw = true;
        }
        expect(threw, isTrue, reason: 'corrupt card must be rejected');
      }
      expect(
        () => SharedAssetCardService.decodeSettingsCard(
          good,
          kind: 'somethingElse',
        ),
        throwsA(anything),
      );
      // 中身ZIPが壊れたカード。
      final corruptZip = SharedAssetCardCodec.embed(
        png: png,
        kind: CustomScatterPresetService.shareCardKind,
        name: '壊',
        data: Uint8List.fromList(List.filled(256, 0x5A)),
      );
      expect(
        () => SharedAssetCardService.decodeSettingsCard(
          corruptZip,
          kind: CustomScatterPresetService.shareCardKind,
        ),
        throwsA(anything),
      );
    });

    test(
      'preset save spam: same name x10 concurrent + extreme names',
      () async {
        SharedPreferences.setMockInitialValues({});
        final names = <String>['🎉絵文字', '改行\n入り', '長' * 500, '  前後空白  ', '同名'];
        await Future.wait([
          for (var i = 0; i < 10; i++)
            CustomScatterPresetService.save(
              '同名',
              CustomScatterSettings(density: i.toDouble()),
            ),
          for (final name in names)
            CustomScatterPresetService.save(
              name,
              const CustomScatterSettings(density: 7),
            ),
          // 空・空白のみは保存されない。
          CustomScatterPresetService.save(
            '',
            const CustomScatterSettings(density: 1),
          ),
          CustomScatterPresetService.save(
            '   ',
            const CustomScatterSettings(density: 1),
          ),
        ]);
        final loaded = await CustomScatterPresetService.load();
        final byName = {for (final p in loaded) p.name: p};
        expect(byName.keys.where((n) => n == '同名').length, 1);
        expect(byName.containsKey(''), isFalse);
        expect(byName.containsKey('   '), isFalse);
        for (final name in names) {
          expect(byName.containsKey(name), isTrue, reason: name);
        }
        // 削除連打＋再保存。
        await Future.wait([
          for (var i = 0; i < 5; i++) CustomScatterPresetService.delete('同名'),
        ]);
        await CustomScatterPresetService.save(
          '同名',
          const CustomScatterSettings(density: 99),
        );
        final again = await CustomScatterPresetService.load();
        expect(again.where((p) => p.name == '同名').single.settings.density, 99);
      },
    );

    test('save node corrupt ids, slots, dates and parent cycles', () {
      SaveNode? parse(Object? json) => SaveNode.fromJson(json, projectId: 'p1');
      const at = '2026-12-15T00:00:00.000Z';
      for (final bad in <Object?>[
        null,
        'x',
        42,
        {'id': '', 'savedAt': at},
        {'id': '../escape', 'savedAt': at},
        {'id': r'a\b', 'savedAt': at},
        {'id': 'a\x00b', 'savedAt': at},
        {'id': 'ok', 'savedAt': 'not-a-date'},
        {'id': 'ok'},
        {'savedAt': at},
      ]) {
        expect(parse(bad), isNull, reason: '$bad');
      }
      // 型違いスロット・親・コメントは既定へ落ちる。
      final node = parse({
        'id': 'ok',
        'savedAt': at,
        'slotIndex': 'three',
        'parentId': 42,
        'comment': ['x'],
      })!;
      expect(node.slotIndex, -1);
      expect(node.parentId, isNull);
      expect(node.comment, isNull);
      // 極端スロット値でも往復できる。
      for (final slot in const [-999999, -1, 0, 999999]) {
        final n = parse({'id': 's$slot', 'savedAt': at, 'slotIndex': slot})!;
        expect(parse(n.toJson())!.slotIndex, slot);
      }
    });
  });
}

const _localesForExport = <Locale>[
  Locale('ja'),
  Locale('en'),
  Locale('fr'),
  Locale('ko'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
];
