// 未検証対応C（2026-12-15）: MP4最終エンコード段階の取消。
//
// MP4の最終エンコードはAndroid MediaCodec（hw_video_encoderチャンネル）で、
// Linuxでは実行できない。ここではチャンネルの向こう側を、この計算機の
// ffmpeg（libx264）による実H.264エンコード＋完了前の保持時間で置き換え、
// 「最終エンコードの呼び出しが進行中に取消する」という実操作を
// エンジン経由と書き出し画面経由の両方で行う。MediaCodec自体の挙動は
// 実機でしか確かめられない（報告に明記）。
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' hide Layer;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/screens/export/export_screen.dart';
import 'package:niarim/services/export_storage.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/pump_real_async.dart';

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');
const _hwChannel = MethodChannel('com.niarim.niarim/hw_video_encoder');

/// 最終エンコード（チャンネル呼び出し）の進行状態。
class _FinalEncode {
  final started = Completer<void>();
  final finished = Completer<void>();
  String? outputPath;
  int calls = 0;

  /// エンコード前後の保持時間。取消の窓を確実に作る。
  Duration hold = const Duration(seconds: 2);

  Future<bool> handle(MethodCall call) async {
    calls++;
    final args = Map<Object?, Object?>.from(call.arguments as Map);
    final framePaths = (args['framePaths']! as List).cast<String>();
    final fps = args['fps']! as int;
    outputPath = args['outputPath']! as String;
    if (!started.isCompleted) started.complete();
    // エンコード中（前半）: 出力はまだ無い。
    await Future<void>.delayed(hold);
    // 実H.264エンコード（Linux ffmpeg）。コマの並びはアプリが渡した通り。
    final list = File('$outputPath.concat.txt');
    await list.writeAsString(
      [
        for (final path in framePaths) ...[
          "file '${path.replaceAll("'", r"'\''")}'",
          'duration ${1 / fps}',
        ],
        "file '${framePaths.last.replaceAll("'", r"'\''")}'",
      ].join('\n'),
    );
    final run = await Process.run('ffmpeg', [
      '-hide_banner',
      '-loglevel',
      'error',
      '-y',
      '-f',
      'concat',
      '-safe',
      '0',
      '-i',
      list.path,
      '-c:v',
      'libx264',
      '-pix_fmt',
      'yuv420p',
      '-r',
      '$fps',
      outputPath!,
    ]);
    await list.delete();
    if (run.exitCode != 0) {
      throw PlatformException(
        code: 'ffmpeg',
        message: '${run.stdout}${run.stderr}',
      );
    }
    // 仕上げ中（後半）: 出力ファイルは既に在るが呼び出しは戻っていない。
    await Future<void>.delayed(hold);
    if (!finished.isCompleted) finished.complete();
    return false; // 音声なし
  }
}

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
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory root;
  late Directory documents;
  late _FinalEncode encode;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('niarim-parallel-c-');
    documents = Directory('${root.path}/documents')..createSync();
    encode = _FinalEncode();
    ExportStorage.invalidate();
    messenger.setMockMethodCallHandler(_pathChannel, (call) async {
      return documents.path;
    });
    messenger.setMockMethodCallHandler(_hwChannel, encode.handle);
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(_pathChannel, null);
    messenger.setMockMethodCallHandler(_hwChannel, null);
    ExportStorage.invalidate();
    if (await root.exists()) await root.delete(recursive: true);
  });

  List<File> exportedMp4() {
    final dir = ExportStorage.managedDirectoryIn(documents);
    if (!dir.existsSync()) return const [];
    return dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.mp4'))
        .toList();
  }

  test('engine: cancel during MP4 final encode publishes nothing', () async {
    final s = _scene(24, 160, 90);
    addTearDown(s.tiles.dispose);
    final token = ExportCancelToken();
    final stages = <ExportStage>[];
    final future = ExportEngine().exportMp4(
      projectName: '最終取消',
      scenes: s.scenes,
      tileManager: s.tiles,
      fps: 12,
      drawingWidth: 160,
      drawingHeight: 90,
      width: 160,
      height: 90,
      backgroundColor: 0xFFFFFFFF,
      cancelToken: token,
      onStage: stages.add,
    );
    // 最終エンコードの呼び出しが始まってから取消連打。
    await encode.started.future.timeout(const Duration(seconds: 30));
    expect(stages, contains(ExportStage.encoding));
    for (var i = 0; i < 5; i++) {
      token.cancel();
    }
    await expectLater(future, throwsA(isA<ExportCancelledException>()));
    expect(encode.calls, 1);
    expect(
      exportedMp4(),
      isEmpty,
      reason: 'cancelled during final encode: no MP4 left in works',
    );
  });

  test('engine: no cancel during MP4 final encode keeps a real MP4', () async {
    encode.hold = const Duration(milliseconds: 200);
    final s = _scene(12, 160, 90);
    addTearDown(s.tiles.dispose);
    final path = await ExportEngine().exportMp4(
      projectName: '通常完了',
      scenes: s.scenes,
      tileManager: s.tiles,
      fps: 12,
      drawingWidth: 160,
      drawingHeight: 90,
      width: 160,
      height: 90,
      backgroundColor: 0xFFFFFFFF,
      cancelToken: ExportCancelToken(),
    );
    expect(File(path).existsSync(), isTrue);
    final probe = await Process.run('ffprobe', [
      '-v',
      'error',
      '-select_streams',
      'v:0',
      '-show_entries',
      'stream=codec_name,width,height',
      '-of',
      'csv=p=0',
      path,
    ]);
    expect(probe.stdout.toString().trim(), 'h264,160,90');
  });

  // 書き出し画面からMP4を開始し、最終エンコード中に取消連打＋戻る連打＋
  // リサイズ＋言語切替をしても、取消として終わりMP4が残らないこと。
  // unmount=true では取消後に画面自体を外し、それでも残らないことを見る。
  for (final unmount in [false, true]) {
    testWidgets(
      'export screen MP4: cancel during final encode'
      '${unmount ? ' then screen unmounted' : ' with back/resize/locale spam'}',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
          'language': 'ja',
          'export_format': 'mp4',
        });
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await loadAppFonts(tester);
        final providers = (await tester.runAsync(buildAppProviders))!;
        final locale = ValueNotifier<Locale>(const Locale('ja'));
        addTearDown(locale.dispose);
        late ProjectService projects;
        String? projectId;
        final open = ValueNotifier<bool>(false);
        addTearDown(open.dispose);
        final boundary = GlobalKey();
        final router = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => ValueListenableBuilder<bool>(
                valueListenable: open,
                builder: (_, show, _) => show && projectId != null
                    ? ExportScreen(projectId: projectId)
                    : const Scaffold(body: SizedBox.expand()),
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
          RepaintBoundary(
            key: boundary,
            child: MultiProvider(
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
          ),
        );
        final project = (await tester.runAsync(
          () => projects.createProject(
            name: '最終取消画面',
            exportWidth: 320,
            exportHeight: 180,
            fps: 12,
            durationSeconds: 2,
            backgroundColor: 0xFFFFFFFF,
          ),
        ))!;
        projectId = project.id;
        open.value = true;
        await pumpRealAsync(tester, const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);

        final start = find.byType(FilledButton);
        expect(start.evaluate(), isNotEmpty);
        await tester.ensureVisible(start.last);
        await tester.pump();
        await tester.tap(start.last, warnIfMissed: false);

        // 最終エンコードに入るまで待つ。
        var inFinalEncode = false;
        for (var i = 0; i < 100; i++) {
          await pumpRealAsync(tester, const Duration(milliseconds: 100));
          if (encode.started.isCompleted) {
            inFinalEncode = true;
            break;
          }
        }
        expect(inFinalEncode, isTrue, reason: 'reached final encode stage');
        expect(find.byType(LinearProgressIndicator), findsWidgets);

        Future<void> capture(String name) async {
          await tester.runAsync(() async {
            final render =
                boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await render.toImage(pixelRatio: 1);
            try {
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('build/remaining-parallel-c/captures')
                ..createSync(recursive: true);
              File(
                '${dir.path}/$name.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
        }

        if (!unmount) {
          await capture('mp4_final_encode_progress_ja_390');
        }

        // 最終エンコード中に取消連打。
        final cancelText = lookupAppLocalizations(locale.value).commonCancel;
        for (var i = 0; i < 5; i++) {
          final cancel = find.text(cancelText);
          if (cancel.evaluate().isNotEmpty) {
            await tester.tap(cancel.first, warnIfMissed: false);
          }
          await tester.pump(const Duration(milliseconds: 60));
        }

        if (unmount) {
          // 取消後に画面を外す（ルート差し替え相当）。進捗ダイアログも
          // 一緒に消える想定で、出力の破棄が画面の生存に依存しないか見る。
          open.value = false;
          await pumpRealAsync(tester, const Duration(milliseconds: 300));
        } else {
          // 戻る連打＋リサイズ＋言語切替（最終エンコード継続中）。
          for (var i = 0; i < 4; i++) {
            await tester.binding.handlePopRoute();
            tester.view.physicalSize = i.isEven
                ? const Size(844, 390)
                : const Size(320, 844);
            locale.value = const [
              Locale('en'),
              Locale('fr'),
              Locale('ko'),
              Locale('ja'),
            ][i];
            await pumpRealAsync(tester, const Duration(milliseconds: 150));
          }
          tester.view.physicalSize = const Size(390, 844);
          locale.value = const Locale('ja');
          await tester.pump();
        }

        // 最終エンコード完了＋後処理まで待つ。
        for (var i = 0; i < 80; i++) {
          await pumpRealAsync(tester, const Duration(milliseconds: 250));
          if (encode.finished.isCompleted &&
              find.byType(LinearProgressIndicator).evaluate().isEmpty) {
            break;
          }
        }
        await pumpRealAsync(tester, const Duration(milliseconds: 500));
        expect(encode.finished.isCompleted, isTrue);
        expect(tester.takeException(), isNull);
        expect(
          exportedMp4(),
          isEmpty,
          reason: 'cancelled MP4 must not remain in works list folder',
        );
        if (!unmount) {
          // 取消の知らせが出て、完了ダイアログは出ていない。
          final l10n = lookupAppLocalizations(const Locale('ja'));
          expect(find.text(l10n.exportCancelledSnackbar), findsWidgets);
          await capture('mp4_final_encode_cancelled_ja_390');
        }
        open.value = false;
        await pumpRealAsync(tester, const Duration(milliseconds: 300));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
      timeout: const Timeout(Duration(minutes: 4)),
    );
  }
}
