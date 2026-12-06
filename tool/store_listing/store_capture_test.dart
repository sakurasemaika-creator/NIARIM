import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/onion_skin_panel.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers/first_use_tooltips.dart';
import '../../test/helpers/load_app_fonts.dart';
import '../site_captures/capture_support.dart';

/// The app's own screens for the store listing (screenshots and the promo
/// video), with the sample work of `art.py`: a windmill on a hill, eight
/// frames in three layers. Not part of the test suite.
///
///   python3 tool/store_listing/art.py build/store-art
///   node tool/store_listing/render_svg.cjs build/store-art
///   CAP_LANG=ja CAP_SET=phone ART_DIR=build/store-art \
///     flutter test tool/store_listing/store_capture_test.dart
///
/// `CAP_SET`, one per Google Play device type: `phone` (360×640 at 3×),
/// `tablet7` (a 7-inch tablet in portrait, 600×960 at 2×, the phone layout
/// it shows with touch), `tablet10` (a 10-inch tablet in landscape with a
/// pen, 1280×800 at 2×, the PC work screen), `chromebook` (1280×720 at 2×
/// with a mouse, the PC work screen), and `video` (the phone at 2×, the
/// steps the promo video shows). The PNGs go to `CAP_OUT`
/// (default `build/store-capture/<set>/<lang>`). A premium member's screens:
/// no banner ad.

class _StorePremiumService extends PremiumService {
  @override
  bool get isPremium => true;
}

/// The paper (sky) of the main work, and of the other works in the list.
const _sky = 0xFFCDE8F6;
const _sunsetSky = 0xFFF7C49E;
const _nightSky = 0xFF27315C;
const _sketchPaper = 0xFFFFFFFF;

/// The words of the captured works in each language. The names use only
/// letters the app's own fonts carry, so no system font shows in a capture.
const _words =
    <
      String,
      ({
        String work,
        String sunset,
        String night,
        String sketch,
        String lines,
        String colours,
        String shade,
        List<String> saves,
        String audio,
      })
    >{
      'ja': (
        work: '風車の丘',
        sunset: '風車の丘（夕焼け）',
        night: '風車の丘（夜）',
        sketch: '線画の練習',
        lines: '線画',
        colours: '色塗り',
        shade: '影',
        saves: ['線画', '色塗り', '影をつける', '別案：夕焼け'],
        audio: '風の音',
      ),
      'en': (
        work: 'Windmill hill',
        sunset: 'Windmill hill (sunset)',
        night: 'Windmill hill (night)',
        sketch: 'Line practice',
        lines: 'Line art',
        colours: 'Colours',
        shade: 'Shading',
        saves: ['Line art', 'Colours', 'Shading', 'Sunset version'],
        audio: 'Wind',
      ),
      'es': (
        work: 'La colina del molino',
        sunset: 'La colina del molino (atardecer)',
        night: 'La colina del molino (noche)',
        sketch: 'Práctica de líneas',
        lines: 'Líneas',
        colours: 'Color',
        shade: 'Sombras',
        saves: ['Líneas', 'Color', 'Sombras', 'Versión atardecer'],
        audio: 'Viento',
      ),
      'fr': (
        work: 'La colline au moulin',
        sunset: 'La colline au moulin (soir)',
        night: 'La colline au moulin (nuit)',
        sketch: 'Exercice de traits',
        lines: 'Encrage',
        colours: 'Couleurs',
        shade: 'Ombres',
        saves: ['Encrage', 'Couleurs', 'Ombres', 'Version du soir'],
        audio: 'Le vent',
      ),
      'ko': (
        work: '풍차 마을',
        sunset: '풍차 마을 (노을)',
        night: '풍차 마을 (야경)',
        sketch: '선화 연습',
        lines: '선화',
        colours: '채색',
        shade: '그림자',
        saves: ['선화', '채색', '그림자', '다른 안: 노을'],
        audio: '바람 소리',
      ),
      'zh': (
        work: '风景',
        sunset: '风景（日落）',
        night: '风景（夜景）',
        sketch: '线稿练习',
        lines: '线稿',
        colours: '上色',
        shade: '阴影',
        saves: ['线稿', '上色', '加阴影', '另一版：日落'],
        audio: '风声',
      ),
      'zh_Hant': (
        work: '風景',
        sunset: '風景（日落）',
        night: '風景（夜景）',
        sketch: '線稿練習',
        lines: '線稿',
        colours: '上色',
        shade: '陰影',
        saves: ['線稿', '上色', '加陰影', '另一版：日落'],
        audio: '風聲',
      ),
    };

/// A PNG as premultiplied RGBA, the format a layer's pixels use. Decoded in
/// Dart: the engine's decoder can wait forever inside a widget test.
Uint8List _pixelsOf(File file) {
  final image = img.decodePng(file.readAsBytesSync())!.convert(numChannels: 4);
  final rgba = image.getBytes(order: img.ChannelOrder.rgba);
  for (var i = 0; i < rgba.length; i += 4) {
    final a = rgba[i + 3];
    if (a == 255) continue;
    rgba[i] = (rgba[i] * a + 127) ~/ 255;
    rgba[i + 1] = (rgba[i + 1] * a + 127) ~/ 255;
    rgba[i + 2] = (rgba[i + 2] * a + 127) ~/ 255;
  }
  return rgba;
}

/// A 200 px high thumbnail of a PNG on [paper], for a save or a cover.
Uint8List _thumbnailOf(File file, int paper) {
  final art = img.decodePng(file.readAsBytesSync())!;
  final small = img.copyResize(
    art,
    height: 200,
    interpolation: img.Interpolation.average,
  );
  final out = img.Image(width: small.width, height: small.height)
    ..clear(
      img.ColorRgb8((paper >> 16) & 0xFF, (paper >> 8) & 0xFF, paper & 0xFF),
    );
  img.compositeImage(out, small);
  return img.encodePng(out);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final env = Platform.environment;
  final lang = captureLanguage();
  final set = env['CAP_SET'] ?? 'phone';
  final art = Directory(env['ART_DIR'] ?? 'build/store-art');
  final words = wordsOf(lang);
  final work = _words[lang]!;
  final out = Directory(env['CAP_OUT'] ?? 'build/store-capture/$set/$lang')
    ..createSync(recursive: true);
  final boundary = GlobalKey();
  // Each Google Play device type, with the layout that device shows: a
  // touch-only tablet in portrait has the phone layout, a tablet with a pen
  // and a Chromebook with a mouse have the PC work screen in landscape.
  final device = switch (set) {
    'phone' => (width: 360.0, height: 640.0, ratio: 3.0, wide: false),
    'tablet7' => (width: 600.0, height: 960.0, ratio: 2.0, wide: false),
    'tablet10' => (width: 1280.0, height: 800.0, ratio: 2.0, wide: true),
    'chromebook' => (width: 1280.0, height: 720.0, ratio: 2.0, wide: true),
    'video' => (width: 360.0, height: 640.0, ratio: 2.0, wide: false),
    _ => throw ArgumentError('CAP_SET: $set'),
  };
  final pc = device.wide;
  final ratio = device.ratio;
  final pointer = switch (set) {
    'tablet10' => PointerDeviceKind.stylus,
    'chromebook' => PointerDeviceKind.mouse,
    _ => PointerDeviceKind.touch,
  };

  setUp(() {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'is_premium': true,
      'first_launch': false,
      'language': lang,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      if (pc) 'force_pc_mode': 1,
    });
    appRouter.go('/');
    FilePicker.platform = NoFilePicker();
  });

  BuildContext screen(WidgetTester tester) =>
      tester.element(find.byType(Scaffold).first);

  /// Many short turns of real time and frames: the canvas decodes its
  /// tiles a few at a time, one batch per frame.
  Future<void> churn(WidgetTester tester, [int turns = 60]) async {
    for (var k = 0; k < turns; k++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> capture(
    WidgetTester tester,
    String name, {
    int rounds = 4,
  }) async {
    final app = tester.element(find.byType(NiarimApp));
    expect(app.read<AdvertisingService>().shouldShowAds, isFalse);
    // The canvas, the strip and the preview draw with real time: take the
    // picture once two in a row are the same and nothing is loading.
    await settleReal(tester, rounds: rounds);
    await churn(tester, 120);
    var png = await boundaryPng(tester, boundary, ratio: ratio);
    var steady = 0;
    for (var k = 0; k < 40 && steady < 2; k++) {
      await churn(tester);
      final next = await boundaryPng(tester, boundary, ratio: ratio);
      final loading = find
          .byType(CircularProgressIndicator)
          .evaluate()
          .isNotEmpty;
      steady = listEquals(next, png) && !loading ? steady + 1 : 0;
      png = next;
    }
    await writeCapture(tester, File('${out.path}/$name.png'), png);
    expectNoException(tester, name);
    debugPrint('captured $set $lang $name');
  }

  Future<void> boot(WidgetTester tester) async {
    useWindow(tester, device.width, device.height, ratio: ratio);
    usePrivateFolders();
    await loadAppFonts(tester);
    final providers = await tester.runAsync(buildAppProviders);
    final premium = _StorePremiumService();
    addTearDown(premium.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MultiProvider(
          providers: [
            for (final provider in providers!)
              if (provider is ChangeNotifierProvider<PremiumService>)
                ChangeNotifierProvider<PremiumService>.value(value: premium)
              else
                provider,
          ],
          child: const NiarimApp(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expectNoException(tester, 'start');
    screen(tester).read<SettingsService>().notifyPointerDeviceSeen(pointer);
    appRouter.go('/home');
    await tester.pump(const Duration(milliseconds: 700));
    expectNoException(tester, 'home');
  }

  Future<void> putPixels(
    WidgetTester tester,
    ProjectService ps,
    String projectId,
    String sceneId,
    int frame,
    String layerId,
    String file,
  ) async {
    final pixels = _pixelsOf(File('${art.path}/$file'));
    ps.replaceLayerPixels(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: frame,
      layerId: layerId,
      pixels: pixels,
    );
  }

  /// Waits for [work], started on the test's clock, by letting real time and
  /// the test's clock run in turn: a save queued on one waits on the other.
  Future<T> drive<T>(WidgetTester tester, Future<T> work) async {
    var done = false;
    T? value;
    Object? error;
    work.then(
      (v) {
        value = v;
        done = true;
      },
      onError: (Object e) {
        error = e;
        done = true;
      },
    );
    for (var k = 0; k < 3000 && !done; k++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    if (error != null) throw error!;
    expect(done, isTrue, reason: 'still waiting');
    return value as T;
  }

  /// The work's cover in the project list. Made from the art here: the
  /// app's own cover making waits on frames a widget test does not draw.
  Future<void> setCover(
    WidgetTester tester,
    ProjectService ps,
    String projectId,
    String file,
    int paper,
  ) async {
    final cover = _thumbnailOf(File('${art.path}/$file'), paper);
    await drive(
      tester,
      ps.setProjectThumbnail(projectId, mode: 'custom', customBytes: cover),
    );
  }

  /// A one-frame work with one layer, for the project list.
  Future<void> makeSideWork(
    WidgetTester tester,
    ProjectService ps,
    String name,
    String file,
    int paper,
  ) async {
    debugPrint('side work $name');
    final project = await drive(
      tester,
      ps.createProject(
        name: name,
        fps: 12,
        durationSeconds: 3,
        backgroundColor: paper,
        exportWidth: 1080,
        exportHeight: 1350,
      ),
    );
    debugPrint('  created');
    final sceneId = ps.scenesOf(project.id).first.id;
    final layer = ps
        .layersOf(project.id, sceneId, 0)
        .firstWhere((l) => l.type == LayerType.normal);
    await putPixels(tester, ps, project.id, sceneId, 0, layer.id, file);
    await setCover(tester, ps, project.id, file, paper);
    // Works made a second apart keep their order in the list.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
  }

  /// The ids of the main work and its three layers.
  late String projectId;
  late String sceneId;
  late String linesId;
  late String coloursId;
  late String shadeId;

  /// Moves the canvas to [frame] along the frame strip.
  Future<void> showFrame(WidgetTester tester, int frame) async {
    final cell = find.byKey(ValueKey('frameStripCell$frame'));
    if (cell.evaluate().isEmpty) return;
    await tester.ensureVisible(cell);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(cell, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
    await churn(tester, 120);
  }

  /// Makes the works and opens the main one's canvas on [frame]. With
  /// [blank], the main work's frame 0 starts empty (the video draws it).
  Future<void> makeWorks(
    WidgetTester tester, {
    int frame = 0,
    bool blank = false,
  }) async {
    await boot(tester);
    final ps = screen(tester).read<ProjectService>();
    await makeSideWork(tester, ps, work.sketch, 'var_lines.png', _sketchPaper);
    await makeSideWork(tester, ps, work.night, 'var_night.png', _nightSky);
    await makeSideWork(tester, ps, work.sunset, 'var_sunset.png', _sunsetSky);

    final project = await drive(
      tester,
      ps.createProject(
        name: work.work,
        fps: 8,
        durationSeconds: 1,
        backgroundColor: _sky,
        exportWidth: 1080,
        exportHeight: 1350,
      ),
    );
    projectId = project.id;
    sceneId = ps.scenesOf(projectId).first.id;
    final first = ps
        .layersOf(projectId, sceneId, 0)
        .firstWhere((l) => l.type == LayerType.normal);
    coloursId = first.id;
    shadeId = '${coloursId}_shade';
    linesId = '${coloursId}_lines';
    // The work is the 8 frames of the loop; every frame has the same
    // three layers, as frames made on the canvas do.
    for (var i = 0; i < 8; i++) {
      ps.updateLayer(
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: i,
        layer: ps
            .layersOf(projectId, sceneId, i)
            .firstWhere((l) => l.id == coloursId)
            .copyWith(name: work.colours),
        recordUndo: false,
      );
      for (final (id, name) in [(shadeId, work.shade), (linesId, work.lines)]) {
        ps.addLayer(
          projectId: projectId,
          sceneId: sceneId,
          frameIndex: i,
          type: LayerType.normal,
          name: name,
          id: id,
        );
      }
    }
    for (var i = 0; i < 8; i++) {
      debugPrint('frame $i');
      if (blank && i == 0) continue;
      await putPixels(
        tester,
        ps,
        projectId,
        sceneId,
        i,
        coloursId,
        'f${i}_colours.png',
      );
      await putPixels(
        tester,
        ps,
        projectId,
        sceneId,
        i,
        shadeId,
        'f${i}_shade.png',
      );
      await putPixels(
        tester,
        ps,
        projectId,
        sceneId,
        i,
        linesId,
        'f${i}_lines.png',
      );
    }
    ps.addAudioClip(
      projectId,
      sceneId,
      AudioClip(
        id: 'store_audio',
        label: work.audio,
        startFrame: 0,
        lengthFrames: 8,
        volume: 0.8,
      ),
    );

    final saves = screen(tester).read<SaveTreeService>()..setTreeMode(true);
    final tm = ps.tileManagerOf(projectId);
    Future<String> save(
      String comment,
      String file, {
      String? parentId,
      int paper = _sky,
    }) async {
      debugPrint('save $comment');
      final thumbnail = _thumbnailOf(File('${art.path}/$file'), paper);
      final node = await drive(
        tester,
        saves.saveAsChild(
          projectId: projectId,
          project: ps.projects.firstWhere((p) => p.id == projectId),
          scenes: ps.scenesOf(projectId),
          tileManager: tm,
          parentId: parentId,
          comment: comment,
          thumbnailPngBytes: thumbnail,
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1100)),
      );
      return node.id;
    }

    if (!blank) {
      final lines = await save(work.saves[0], 'var_lines.png');
      final colours = await save(work.saves[1], 'f0_art.png', parentId: lines);
      await save(work.saves[2], 'f0_art.png', parentId: colours);
      await save(
        work.saves[3],
        'var_sunset.png',
        parentId: lines,
        paper: _sunsetSky,
      );
    }
    await setCover(tester, ps, projectId, 'f0_art.png', _sky);

    debugPrint('open canvas');
    GoRouter.of(screen(tester)).go('/canvas/$projectId?frame=$frame');
    await tester.pump(const Duration(milliseconds: 900));
    expectNoException(tester, 'canvas');
    await settleReal(tester, rounds: 6);
    await churn(tester, 200);
  }

  Future<void> tapByTooltip(WidgetTester tester, String tooltip) async {
    final target = find.byTooltip(tooltip, skipOffstage: false);
    expect(target, findsWidgets, reason: tooltip);
    await tester.ensureVisible(target.last);
    await tester.pump(const Duration(milliseconds: 180));
    await tester.tap(target.last, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<void> closeOverlay(WidgetTester tester) async {
    final close = find.byIcon(Icons.close);
    if (close.evaluate().isEmpty) return;
    await tester.tap(close.last, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 350));
    expectNoException(tester, 'close');
  }

  Future<void> onionSkin(WidgetTester tester) async {
    await tapByTooltip(tester, words.canvasSettingsMenuTooltip);
    final onion = find.ancestor(
      of: find.text(words.onionSkinTitle, skipOffstage: false).first,
      matching: find.byType(ListTile),
    );
    expect(onion, findsOneWidget);
    await tester.ensureVisible(onion);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(onion);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    final onionSwitch = find.descendant(
      of: find.byType(OnionSkinPanel),
      matching: find.byType(Switch),
    );
    expect(onionSwitch, findsWidgets);
    await tester.tap(onionSwitch.first);
    await tester.pump(const Duration(milliseconds: 350));
    if (!pc) await closeOverlay(tester);
    await settleReal(tester, rounds: 8);
  }

  Future<void> openTimeline(WidgetTester tester) async {
    GoRouter.of(screen(tester)).go('/timeline/$projectId');
    await tester.pump(const Duration(milliseconds: 700));
    await settleReal(tester, rounds: 20);
    expectNoException(tester, 'timeline');
  }

  Future<void> timelineFrame(WidgetTester tester, int frame) async {
    final cell = find.byKey(ValueKey('timelineFrameCell$frame'));
    expect(cell, findsWidgets, reason: 'timeline frame $frame');
    await tester.ensureVisible(cell.first);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(cell.first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
    await settleReal(tester, rounds: 6);
  }

  if (!pc && set != 'video') {
    testWidgets('$set screenshots ($lang)', (tester) async {
      await makeWorks(tester);
      await capture(tester, 'canvas', rounds: 8);

      await tapByTooltip(tester, words.toolbarLayerTooltip);
      await capture(tester, 'layers');
      await closeOverlay(tester);

      // The brush window opens with a long press on the pen; wait out the
      // pen's name the long press shows before taking the picture.
      final pen = find.byTooltip(words.toolbarPenTooltip, skipOffstage: false);
      await tester.ensureVisible(pen.last);
      await tester.pump(const Duration(milliseconds: 180));
      await tester.longPress(pen.last, warnIfMissed: false);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await capture(tester, 'brushes');
      await closeOverlay(tester);

      await tester.tap(find.byKey(const ValueKey('canvasColorSwatch')));
      await tester.pump(const Duration(milliseconds: 400));
      await capture(tester, 'colours');
      await closeOverlay(tester);

      await showFrame(tester, 2);
      await onionSkin(tester);
      await capture(tester, 'onion', rounds: 8);

      await tapByTooltip(tester, words.toolbarSaveTooltip);
      await tester.pump(const Duration(milliseconds: 550));
      await capture(tester, 'save_tree', rounds: 8);

      GoRouter.of(screen(tester)).go('/canvas/$projectId');
      await tester.pump(const Duration(milliseconds: 700));
      await openTimeline(tester);
      await timelineFrame(tester, 0);
      await capture(tester, 'timeline', rounds: 8);

      GoRouter.of(screen(tester)).push('/export/$projectId');
      await tester.pump(const Duration(milliseconds: 700));
      await capture(tester, 'export', rounds: 6);

      GoRouter.of(screen(tester)).go('/home');
      await tester.pump(const Duration(milliseconds: 700));
      await capture(tester, 'home', rounds: 12);
    }, timeout: const Timeout(Duration(minutes: 20)));
  }

  if (pc) {
    testWidgets('$set screenshots ($lang)', (tester) async {
      await makeWorks(tester);
      await capture(tester, 'pc_canvas', rounds: 10);

      await showFrame(tester, 2);
      await onionSkin(tester);
      await capture(tester, 'pc_onion', rounds: 8);

      await tapByTooltip(tester, words.toolbarSaveTooltip);
      await tester.pump(const Duration(milliseconds: 550));
      await capture(tester, 'pc_save_tree', rounds: 8);

      GoRouter.of(screen(tester)).go('/canvas/$projectId');
      await tester.pump(const Duration(milliseconds: 700));
      await openTimeline(tester);
      await timelineFrame(tester, 0);
      await capture(tester, 'pc_timeline', rounds: 8);

      GoRouter.of(screen(tester)).push('/export/$projectId');
      await tester.pump(const Duration(milliseconds: 700));
      await capture(tester, 'pc_export', rounds: 6);

      GoRouter.of(screen(tester)).go('/home');
      await tester.pump(const Duration(milliseconds: 700));
      await capture(tester, 'pc_home', rounds: 12);
    }, timeout: const Timeout(Duration(minutes: 20)));
  }

  if (set == 'video') {
    testWidgets('video steps ($lang)', (tester) async {
      await makeWorks(tester, blank: true);
      final ps = screen(tester).read<ProjectService>();
      await capture(tester, 'v_draw00', rounds: 6);
      // Drawing frame 0: the lines stroke by stroke, then colour, then shade.
      final steps =
          art
              .listSync()
              .map((f) => f.uri.pathSegments.last)
              .where((n) => n.startsWith('draw') && n.endsWith('_lines.png'))
              .toList()
            ..sort();
      for (final (k, name) in steps.indexed) {
        await putPixels(tester, ps, projectId, sceneId, 0, linesId, name);
        await capture(tester, 'v_draw${(k + 1).toString().padLeft(2, '0')}');
      }
      await putPixels(
        tester,
        ps,
        projectId,
        sceneId,
        0,
        coloursId,
        'f0_colours.png',
      );
      await capture(tester, 'v_colour');
      await putPixels(
        tester,
        ps,
        projectId,
        sceneId,
        0,
        shadeId,
        'f0_shade.png',
      );
      await capture(tester, 'v_shade');
      // Every frame on the canvas, in turn.
      for (var i = 0; i < 8; i++) {
        await showFrame(tester, i);
        await capture(tester, 'v_frame$i', rounds: 5);
      }
      await showFrame(tester, 2);
      await onionSkin(tester);
      await capture(tester, 'v_onion', rounds: 8);

      await openTimeline(tester);
      for (var i = 0; i < 8; i++) {
        await timelineFrame(tester, i);
        await capture(tester, 'v_timeline$i');
      }
      GoRouter.of(screen(tester)).push('/export/$projectId');
      await tester.pump(const Duration(milliseconds: 700));
      await capture(tester, 'v_export', rounds: 6);
    }, timeout: const Timeout(Duration(minutes: 30)));
  }
}
