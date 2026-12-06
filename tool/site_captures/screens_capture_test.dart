// Screens of the website's feature pages, taken in the real app (not part of
// the test suite). One mode per run, chosen with CAP_MODE:
//
//   widgets  The home screen widget pictures the app bakes for the launcher
//            (CAP_WIDGETS="name:kind:shape[:bgARGB:fgARGB];…").
//   themes   The work's detail screen in several built-in themes and the
//            theme settings (CAP_THEMES="default_light,blue_dark,…",
//            CAP_ART=a 512×512 picture put on the work's frames).
//   saves    A branching save tree and the save slots (CAP_STAGE_DIR holds
//            one 512×512 picture per stage of the drawing; CAP_SAVES and
//            CAP_SLOTS name the saves, see below).
//   speech   The PC timeline of a work with a read-aloud clip (a real speech
//            WAV, CAP_WAV, its waveform drawn by the app through the system
//            ffmpeg) and timestamps (CAP_MARKERS="frame:name,…").
//
// Run with, for example:
//   CAP_MODE=themes CAP_LANG=fr CAP_ART=art512.png \
//   flutter test tool/site_captures/screens_capture_test.dart
// The PNGs go to CAP_OUT (default build/site-captures/screens/<lang>).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/models/material_asset.dart' as ma;
import 'package:niarim/router.dart';
import 'package:niarim/services/home_widget_refresh.dart';
import 'package:niarim/services/home_widget_service.dart';
import 'package:niarim/services/material_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:niarim/services/shortcut_widget_renderer.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers/first_use_tooltips.dart';
import '../../test/helpers/load_app_fonts.dart';
import 'capture_support.dart';

const _ffmpegChannel = MethodChannel('flutter.arthenica.com/ffmpeg_kit');
const _ffmpegEventChannel = EventChannel(
  'flutter.arthenica.com/ffmpeg_kit_event',
);

/// Answers the app's FFmpegKit calls with the system ffmpeg, so the
/// waveform of a sound is drawn from the real file.
void _useSystemFfmpeg() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  var arguments = const <String>[];
  var exitCode = 1;
  var output = '';
  messenger.setMockMethodCallHandler(_ffmpegChannel, (call) async {
    switch (call.method) {
      case 'ffmpegSession':
        arguments = List<String>.from(
          (call.arguments as Map<Object?, Object?>)['arguments']! as List,
        );
        final now = DateTime.now().millisecondsSinceEpoch;
        return <String, Object?>{
          'sessionId': arguments.hashCode,
          'createTime': now,
          'startTime': now,
          'command': arguments.join(' '),
        };
      case 'ffmpegSessionExecute':
        final run = Process.runSync('ffmpeg', [
          '-hide_banner',
          '-loglevel',
          'error',
          ...arguments,
        ]);
        exitCode = run.exitCode;
        output = '${run.stdout}${run.stderr}';
        return null;
      case 'abstractSessionGetReturnCode':
        return exitCode;
      case 'abstractSessionGetOutput':
      case 'abstractSessionGetAllLogsAsString':
        return output;
      case 'getArch':
        return 'arm64-v8a';
      case 'getPlatform':
        return 'android';
      case 'getPackageName':
        return 'video';
      case 'isLTSBuild':
        return false;
    }
    return null;
  });
  messenger.setMockStreamHandler(
    _ffmpegEventChannel,
    MockStreamHandler.inline(onListen: (_, _) {}),
  );
  addTearDown(() {
    messenger.setMockMethodCallHandler(_ffmpegChannel, null);
    messenger.setMockStreamHandler(_ffmpegEventChannel, null);
  });
}

/// A 512×512 picture as opaque straight RGBA (the paper is white).
Uint8List _picture512(String path) {
  final decoded = img.decodeImage(File(path).readAsBytesSync())!;
  final sized = decoded.width == 512 && decoded.height == 512
      ? decoded
      : img.copyResize(decoded, width: 512, height: 512);
  final pixels = Uint8List(512 * 512 * 4);
  for (var y = 0; y < 512; y++) {
    for (var x = 0; x < 512; x++) {
      final p = sized.getPixel(x, y);
      final a = p.a / p.maxChannelValue;
      final i = (y * 512 + x) * 4;
      pixels[i] = (p.r * a + 255 * (1 - a)).round();
      pixels[i + 1] = (p.g * a + 255 * (1 - a)).round();
      pixels[i + 2] = (p.b * a + 255 * (1 - a)).round();
      pixels[i + 3] = 255;
    }
  }
  return pixels;
}

/// The save dialogs' thumbnail of a picture (200 px).
Uint8List _thumbnail(String path) {
  final decoded = img.decodeImage(File(path).readAsBytesSync())!;
  return Uint8List.fromList(
    img.encodePng(img.copyResize(decoded, width: 200, height: 200)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final env = Platform.environment;
  final lang = captureLanguage();
  final mode = env['CAP_MODE'] ?? 'themes';
  final out = captureOutput('screens', lang);

  testWidgets('$mode ($lang)', (tester) async {
    final size = RegExp(
      r'(\d+)x(\d+)@([\d.]+)',
    ).firstMatch(env['CAP_SIZE'] ?? '360x720@2')!;
    final width = double.parse(size.group(1)!);
    final height = double.parse(size.group(2)!);
    final ratio = double.parse(size.group(3)!);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': lang,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      if (env['CAP_PC'] != null) 'force_pc_mode': int.parse(env['CAP_PC']!),
    });
    FilePicker.platform = NoFilePicker();
    usePrivateFolders();
    _useSystemFfmpeg();
    useWindow(tester, width, height, ratio: ratio);
    final shadows = debugDisableShadows;
    debugDisableShadows = false;
    await loadAppFonts(tester);
    appRouter.go('/');
    final providers = (await tester.runAsync(buildAppProviders))!;
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MultiProvider(providers: providers, child: const NiarimApp()),
      ),
    );
    await settleReal(tester);
    final ctx = tester.element(find.byType(MaterialApp).first);
    final words = wordsOf(lang);

    Future<void> capture(String name, {int rounds = 14}) async {
      await settleReal(tester, rounds: rounds);
      expectNoException(tester, name);
      final png = await boundaryPng(tester, boundary, ratio: ratio);
      await writeCapture(tester, File('${out.path}/$name.png'), png);
      debugPrint('captured $lang $name');
    }

    if (mode == 'widgets') {
      // The same pictures the app hands the launcher (home_widget_refresh),
      // for the theme's colours and for colours picked in the settings.
      final widgets = ctx.read<HomeWidgetService>();
      final themes = ctx.read<ThemeService>();
      for (final spec in env['CAP_WIDGETS']!.split(';')) {
        final p = spec.split(':');
        final kind = HomeWidgetKind.values.byName(p[1]);
        final shape = ShortcutWidgetShape.values.byName(p[2]);
        await tester.runAsync(
          () => widgets.setBackgroundColor(
            kind,
            p.length > 3 ? int.parse(p[3], radix: 16) : null,
          ),
        );
        await tester.runAsync(
          () => widgets.setForegroundColor(
            kind,
            p.length > 4 ? int.parse(p[4], radix: 16) : null,
          ),
        );
        final png = (await tester.runAsync(() async {
          final logo = kind == HomeWidgetKind.artwork
              ? await ShortcutWidgetLogo.load()
              : null;
          final image = await renderShortcutWidgetImage(
            icon: shortcutWidgetIcon(kind),
            logo: logo,
            label: shortcutWidgetLabel(words, kind),
            subLabel: shortcutWidgetSubLabel(words, kind),
            locale: Locale(words.localeName.split('_').first),
            colors: shortcutWidgetColors(widgets, kind),
            foreground: shortcutWidgetForeground(widgets, themes, kind),
            shape: shape,
            scale: 2,
          );
          logo?.dispose();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          return data!.buffer.asUint8List();
        }))!;
        await writeCapture(tester, File('${out.path}/widget-${p[0]}.png'), png);
        debugPrint('captured $lang widget-${p[0]}');
      }
      debugDisableShadows = shadows;
      return;
    }

    final ps = ctx.read<ProjectService>();
    final project = (await tester.runAsync(
      () => ps.createProject(
        name: env['CAP_PROJECT'] ?? 'おはよう',
        fps: int.parse(env['CAP_FPS'] ?? '12'),
        durationSeconds: 3,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 512,
        exportHeight: 512,
      ),
    ))!;
    final scene = ps.scenesOf(project.id).first;
    void putPicture(String projectId, String sceneId, int frame, Uint8List px) {
      final layer = ps.layersOf(projectId, sceneId, frame).first;
      ps.replaceLayerPixels(
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: frame,
        layerId: layer.id,
        pixels: px,
      );
    }

    final art = env['CAP_ART'];
    if (art != null) {
      final pixels = _picture512(art);
      final frames = int.parse(env['CAP_ART_FRAMES'] ?? '1');
      for (var f = 0; f < frames; f++) {
        putPicture(project.id, scene.id, f, pixels);
      }
    }

    if (mode == 'themes') {
      for (final theme in env['CAP_THEMES']!.split(',')) {
        ctx.read<ThemeService>().applyPreset(theme);
        await settleReal(tester);
        for (final route in ['/project/${project.id}', '/settings/theme']) {
          appRouter.go(route);
          await capture(
            '${route.startsWith('/project') ? 'project' : 'theme-settings'}'
            '-$theme',
            rounds: 16,
          );
        }
      }
      debugDisableShadows = shadows;
      return;
    }

    if (mode == 'saves') {
      // Each stage of the drawing is put on the frame, then saved with a
      // thumbnail of that stage (as the save dialogs do).
      // CAP_SAVES="name|file|parent;…" (a branching tree),
      // CAP_SLOTS="name|file;…" (a second work's saves, shown as slots).
      final saves = ctx.read<SaveTreeService>();
      final dir = env['CAP_STAGE_DIR']!;
      final ids = <String, String>{};
      saves.setTreeMode(true);
      for (final spec in env['CAP_SAVES']!.split(';')) {
        final parts = spec.split('|');
        putPicture(project.id, scene.id, 0, _picture512('$dir/${parts[1]}'));
        final node = (await tester.runAsync(
          () => saves.saveAsChild(
            projectId: project.id,
            project: ps.projects.firstWhere((p) => p.id == project.id),
            scenes: ps.scenesOf(project.id),
            tileManager: ps.tileManagerOf(project.id),
            parentId: parts.length > 2 && parts[2].isNotEmpty
                ? ids[parts[2]]
                : null,
            comment: parts[0],
            thumbnailPngBytes: _thumbnail('$dir/${parts[1]}'),
          ),
        ))!;
        ids[parts[0]] = node.id;
        // Saves made in the same second would show the same time.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 1100)),
        );
      }
      appRouter.go('/save-tree/${project.id}');
      await capture('saves-tree', rounds: 16);

      final slots = env['CAP_SLOTS'];
      if (slots != null) {
        // A second work saved a few times; switching to the slot method
        // puts its saves into the slots, oldest first (as the app does).
        appRouter.go('/settings');
        await settleReal(tester, rounds: 4);
        final second = (await tester.runAsync(
          () => ps.createProject(
            name: env['CAP_PROJECT2'] ?? 'ハル',
            fps: 12,
            durationSeconds: 3,
            backgroundColor: 0xFFFFFFFF,
            exportWidth: 512,
            exportHeight: 512,
          ),
        ))!;
        final scene2 = ps.scenesOf(second.id).first;
        for (final spec in slots.split(';')) {
          final parts = spec.split('|');
          putPicture(second.id, scene2.id, 0, _picture512('$dir/${parts[1]}'));
          await tester.runAsync(
            () => saves.saveAsChild(
              projectId: second.id,
              project: ps.projects.firstWhere((p) => p.id == second.id),
              scenes: ps.scenesOf(second.id),
              tileManager: ps.tileManagerOf(second.id),
              comment: parts[0],
              thumbnailPngBytes: _thumbnail('$dir/${parts[1]}'),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 1100)),
          );
        }
        saves.setSlotMax(int.parse(env['CAP_SLOT_MAX'] ?? '5'));
        saves.setTreeMode(false);
        await settleReal(tester);
        appRouter.go('/save-tree/${second.id}');
        await capture('saves-slots', rounds: 16);
      }
      debugDisableShadows = shadows;
      return;
    }

    // speech: a read-aloud clip and timestamps on the timeline.
    final materials = ctx.read<MaterialService>();
    final asset = (await tester.runAsync(
      () => materials.addMaterial(
        projectId: project.id,
        sourcePath: env['CAP_WAV']!,
        type: ma.MaterialType.audio,
      ),
    ))!;
    ps.addAudioClip(
      project.id,
      scene.id,
      AudioClip(
        id: 'speech_web',
        label: env['CAP_LINE']!,
        materialId: asset.id,
        startFrame: int.parse(env['CAP_START'] ?? '2'),
        lengthFrames: int.parse(env['CAP_LEN']!),
        isReadAloud: true,
      ),
    );
    for (final spec in env['CAP_MARKERS']!.split(',')) {
      final i = spec.indexOf(':');
      ps.addTimelineMarker(
        project.id,
        scene.id,
        int.parse(spec.substring(0, i)),
        spec.substring(i + 1),
      );
    }
    await settleReal(tester);
    appRouter.go('/timeline/${project.id}');
    await settleReal(tester, rounds: 20);
    final tapText = env['CAP_TAP_TEXT'];
    if (tapText != null) {
      // Select a timestamp, as in the page's text.
      final target = find.textContaining(tapText);
      await tester.tap(target.at(int.parse(env['CAP_TAP_INDEX'] ?? '0')));
      await settleReal(tester, rounds: 8);
      final at = (env['CAP_DISMISS_AT'] ?? '1000,740')
          .split(',')
          .map(double.parse)
          .toList();
      if (env['CAP_DISMISS'] == '1') {
        await tester.tapAt(Offset(at[0], at[1]));
        await settleReal(tester, rounds: 6);
      }
    }
    await capture('speech-timeline');
    debugDisableShadows = shadows;
  }, timeout: const Timeout(Duration(minutes: 10)));
}
