import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/models/audio_clip.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/onion_skin_panel.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/ad_banner_mock_widget.dart';
import 'package:niarim/widgets/ad_banner_widget.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers/first_use_tooltips.dart';
import '../../test/helpers/load_app_fonts.dart';
import 'capture_support.dart';

/// The app screens of the website's gallery (public/assets/images/app-captures
/// in niarim-web): 9 screens, each in 4 colour variants, on a phone
/// (320×569 logical, saved at 2×) and on a PC/DeX window (1440×900), in the
/// language `CAP_LANG`.
///
/// Run from the repository root, once per language:
/// CAP_LANG=fr flutter test tool/site_captures/gallery_capture_test.dart
///
/// The PNGs are `webref_[pc_]<screen>[_v2.._v4].png` in `CAP_OUT`
/// (default `build/site-captures/gallery/<lang>`); `convert_gallery.py` turns
/// them into the website's webp/avif files.
///
/// The work shown is a five-frame bouncing ball drawn exactly like frames 3-7
/// of the ball strip on the website's home page, with a branching save tree.

// Reference screenshots show the paid-member layout. Production
// PremiumService rightly rejects editable local flags, so this run supplies
// an in-memory stand-in rather than bypassing Play checks.
class _ScreenshotPremiumService extends PremiumService {
  @override
  bool get isPremium => true;
}

/// The words of the captured work in each language: the project's name, the
/// four saves' comments and the sound clip's name.
const _workWords =
    <String, ({String project, List<String> saves, String audio})>{
      'ja': (
        project: 'ボールのバウンド',
        saves: ['ラフ', 'つぶれを強く', '影を足す', '別案：低く弾む'],
        audio: '比較用音声',
      ),
      'en': (
        project: 'Bouncing ball',
        saves: ['Rough', 'Squash', 'Shadow', 'Low bounce'],
        audio: 'Sample sound',
      ),
      'es': (
        project: 'Pelota que rebota',
        saves: ['Boceto', 'Aplastar', 'Sombra', 'Rebote bajo'],
        audio: 'Sonido de muestra',
      ),
      'fr': (
        project: 'Balle qui rebondit',
        saves: ['Croquis', 'Écraser', 'Ombre', 'Rebond bas'],
        audio: 'Son d’exemple',
      ),
      'ko': (
        project: '공 튀기기',
        saves: ['러프', '납작하게', '그림자', '낮은 반동'],
        audio: '비교용 음성',
      ),
      'zh': (project: '弹跳的球', saves: ['草稿', '压扁', '加影子', '低弹跳'], audio: '示例音频'),
      'zh_Hant': (
        project: '彈跳的球',
        saves: ['草稿', '壓扁', '加影子', '低彈跳'],
        audio: '範例音訊',
      ),
    };

/// Frames 3-7 of the website's ball strip (niarim-web public/index.html,
/// `.nr-flip`), in its 120×90 view box: where the ball is, how it is turned
/// and stretched (`scaleFirst` is the squash, scaled before it is turned) and
/// the half width of its shadow.
const _ballFrames =
    <
      ({
        double x,
        double y,
        double turn,
        double sx,
        double sy,
        bool scaleFirst,
        double shadow,
      })
    >[
      (
        x: 43,
        y: 49,
        turn: -16,
        sx: .92,
        sy: 1.12,
        scaleFirst: false,
        shadow: 7.5,
      ),
      (x: 53, y: 64, turn: -6, sx: .92, sy: 1.1, scaleFirst: false, shadow: 9),
      (
        x: 62,
        y: 73.4,
        turn: 8,
        sx: 1.45,
        sy: .66,
        scaleFirst: true,
        shadow: 15,
      ),
      (x: 72, y: 60, turn: 20, sx: .92, sy: 1.12, scaleFirst: false, shadow: 9),
      (x: 84, y: 44, turn: 34, sx: .96, sy: 1.05, scaleFirst: false, shadow: 7),
    ];

const _ink = Color(0xFF282838);

/// Draws frame [i] of the ball on a [width]×[height] transparent canvas: the
/// strip's view box fitted into the canvas and centred. Lines keep the same
/// width however the ball is stretched, as the strip's non-scaling strokes.
void _drawBallFrame(Canvas c, int width, int height, int i) {
  final f = _ballFrames[i];
  final k = math.min(width / 120, height / 90);
  // Line widths are the strip's own, in its view-box units.
  const line = 1.0;
  c.save();
  c.translate((width - 120 * k) / 2, (height - 90 * k) / 2);
  c.scale(k);
  final stroke = Paint()
    ..color = _ink
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  // The ground and its two tufts.
  c.drawLine(
    const Offset(4, 80),
    const Offset(116, 80),
    stroke
      ..strokeWidth = 1.2 * line
      ..strokeCap = StrokeCap.butt,
  );
  stroke
    ..strokeWidth = .8 * line
    ..strokeCap = StrokeCap.round;
  for (final x in const [14.0, 100.0]) {
    c.drawLine(Offset(x, 80), Offset(x - 1.5, 77), stroke);
    c.drawLine(Offset(x + 2, 80), Offset(x + 2, 76.6), stroke);
    c.drawLine(Offset(x + 4, 80), Offset(x + 5.5, 77), stroke);
  }

  // The shadow on the ground.
  c.drawOval(
    Rect.fromCenter(center: Offset(f.x, 81), width: f.shadow * 2, height: 3.2),
    Paint()..color = const Color.fromRGBO(40, 36, 44, .14),
  );

  // The ball's own transform: moved, turned and stretched.
  final turn = f.turn * math.pi / 180;
  final place = Matrix4.translationValues(f.x, f.y, 0);
  final body = f.scaleFirst
      ? (place.clone()
          ..scaleByDouble(f.sx, f.sy, 1, 1)
          ..rotateZ(turn))
      : (place.clone()
          ..rotateZ(turn)
          ..scaleByDouble(f.sx, f.sy, 1, 1));
  final outline = Path()
    ..addOval(Rect.fromCircle(center: Offset.zero, radius: 10));
  final shape = outline.transform(body.storage);

  c.save();
  c.transform(body.storage);
  c.drawCircle(Offset.zero, 10, Paint()..color = const Color(0xFFF06858));
  c.save();
  c.clipPath(outline);
  c.drawRect(
    const Rect.fromLTWH(-3.4, -14, 6.8, 28),
    Paint()..color = const Color(0xFFF8E0A0),
  );
  c.restore();
  c.restore();

  // The band's two lines, clipped to the ball, at their own width.
  c.save();
  c.clipPath(shape);
  final band = Path()
    ..moveTo(-3.4, -14)
    ..lineTo(-3.4, 14)
    ..moveTo(3.4, -14)
    ..lineTo(3.4, 14);
  c.drawPath(
    band.transform(body.storage),
    stroke
      ..strokeWidth = 1.1 * line
      ..strokeCap = StrokeCap.butt,
  );
  c.restore();

  c.save();
  c.transform(body.storage);
  c.drawOval(
    Rect.fromCenter(center: const Offset(-5, -4.6), width: 5.6, height: 2.6),
    Paint()..color = const Color(0x99FFFFFF),
  );
  c.restore();

  c.drawPath(shape, stroke..strokeWidth = 1.6 * line);
  c.restore();
}

/// Frame [i] as premultiplied RGBA, the format a layer's pixels use.
Future<Uint8List> _ballFramePixels(int width, int height, int i) async {
  final recorder = ui.PictureRecorder();
  _drawBallFrame(Canvas(recorder), width, height, i);
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// A small PNG of frame [i] on white paper, for a save's thumbnail.
Future<Uint8List> _ballThumbnail(int width, int height, int i) async {
  final scale = 200 / math.max(width, height);
  final tw = (width * scale).round();
  final th = (height * scale).round();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(
      Rect.fromLTWH(0, 0, tw.toDouble(), th.toDouble()),
      Paint()..color = const Color(0xFFFFFFFF),
    )
    ..scale(scale);
  _drawBallFrame(canvas, width, height, i);
  final image = await recorder.endRecording().toImage(tw, th);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

const _screens = <String>[
  '01_canvas_default',
  '02_canvas_layer_panel',
  '03_canvas_onion_skin',
  '04_timeline_default',
  '05_timeline_audio_editor',
  '06_save_tree',
  '07_export',
  '08_workspace',
  '09_widget',
];

/// The base colours of each screen's captures (the website frames each
/// screen in its own colour; the variants change the accent and surfaces).
AppThemePreset _screenTheme(String name) {
  const themes = <String, AppThemePreset>{
    '01_canvas_default': AppThemePreset(
      id: 'web_canvas',
      name: 'Web Canvas',
      accentColor: Color(0xFF3AA6FF),
      textColor: Color(0xFF16232E),
      buttonTextColor: Color(0xFFFFFFFF),
      menuTextColor: Color(0xFF16232E),
      selectionTextColor: Color(0xFFFFFFFF),
      panelBgColor: Color(0xFFF1F7FC),
      menuBgColor: Color(0xFFFFFFFF),
      selectionColor: Color(0xFF3AA6FF),
      updateMarkColor: Color(0xFF7C4DFF),
    ),
    '04_timeline_default': AppThemePreset(
      id: 'web_timeline',
      name: 'Web Timeline',
      accentColor: Color(0xFFF2B90F),
      textColor: Color(0xFF2E2A12),
      buttonTextColor: Color(0xFF17161C),
      menuTextColor: Color(0xFF2E2A12),
      selectionTextColor: Color(0xFF17161C),
      panelBgColor: Color(0xFFFFFBEA),
      menuBgColor: Color(0xFFFFFFFF),
      selectionColor: Color(0xFFF2B90F),
      updateMarkColor: Color(0xFFFF8A3D),
    ),
    '02_canvas_layer_panel': AppThemePreset(
      id: 'web_layers',
      name: 'Web Layers',
      accentColor: Color(0xFFB15CFF),
      textColor: Color(0xFF2B2033),
      buttonTextColor: Color(0xFFFFFFFF),
      menuTextColor: Color(0xFF2B2033),
      selectionTextColor: Color(0xFFFFFFFF),
      panelBgColor: Color(0xFFF8F1FC),
      menuBgColor: Color(0xFFFFFFFF),
      selectionColor: Color(0xFFB15CFF),
      updateMarkColor: Color(0xFFFF7EB3),
    ),
    '03_canvas_onion_skin': AppThemePreset(
      id: 'web_onion',
      name: 'Web Onion',
      accentColor: Color(0xFF10B981),
      textColor: Color(0xFF13291F),
      buttonTextColor: Color(0xFFFFFFFF),
      menuTextColor: Color(0xFF13291F),
      selectionTextColor: Color(0xFFFFFFFF),
      panelBgColor: Color(0xFFECFAF4),
      menuBgColor: Color(0xFFFFFFFF),
      selectionColor: Color(0xFF10B981),
      updateMarkColor: Color(0xFFF2B90F),
    ),
    '05_timeline_audio_editor': AppThemePreset(
      id: 'web_audio',
      name: 'Web Audio',
      accentColor: Color(0xFFFF8A3D),
      textColor: Color(0xFF2E2013),
      buttonTextColor: Color(0xFF17161C),
      menuTextColor: Color(0xFF2E2013),
      selectionTextColor: Color(0xFF17161C),
      panelBgColor: Color(0xFFFFF6EE),
      menuBgColor: Color(0xFFFFFFFF),
      selectionColor: Color(0xFFFF8A3D),
      updateMarkColor: Color(0xFFFF5C7A),
    ),
    '06_save_tree': AppThemePreset(
      id: 'web_save',
      name: 'Web Save',
      accentColor: Color(0xFF5C6BFF),
      textColor: Color(0xFF1E2033),
      buttonTextColor: Color(0xFFFFFFFF),
      menuTextColor: Color(0xFF1E2033),
      selectionTextColor: Color(0xFFFFFFFF),
      panelBgColor: Color(0xFFF3F3FC),
      menuBgColor: Color(0xFFFFFFFF),
      selectionColor: Color(0xFF5C6BFF),
      updateMarkColor: Color(0xFF90CAF9),
    ),
    '08_workspace': AppThemePreset(
      id: 'web_workspace',
      name: 'Web Workspace',
      accentColor: Color(0xFFD8A0A6),
      textColor: Color(0xFF2E2325),
      buttonTextColor: Color(0xFF17161C),
      menuTextColor: Color(0xFF2E2325),
      selectionTextColor: Color(0xFF17161C),
      panelBgColor: Color(0xFFFAF2F2),
      menuBgColor: Color(0xFFFFFFFF),
      selectionColor: Color(0xFFD8A0A6),
      updateMarkColor: Color(0xFF8FB89D),
    ),
    '07_export': AppThemePreset(
      id: 'web_export',
      name: 'Web Export',
      accentColor: Color(0xFF8DA9C4),
      textColor: Color(0xFF212B33),
      buttonTextColor: Color(0xFF17161C),
      menuTextColor: Color(0xFF212B33),
      selectionTextColor: Color(0xFF17161C),
      panelBgColor: Color(0xFFF1F5F9),
      menuBgColor: Color(0xFFFFFFFF),
      selectionColor: Color(0xFF8DA9C4),
      updateMarkColor: Color(0xFFFF7EB3),
    ),
  };
  return themes[name] ?? AppThemePreset.defaultLight;
}

/// The accents of the four variants of each screen, in [_screens] order (the
/// website's palette buttons use the same colours).
const _accents = <Color>[
  Color(0xFF3AA6FF),
  Color(0xFFF2B90F),
  Color(0xFFB15CFF),
  Color(0xFF10B981),
  Color(0xFFFF8A3D),
  Color(0xFF5C6BFF),
  Color(0xFFD8A0A6),
  Color(0xFF8DA9C4),
  Color(0xFFE85D75),
  Color(0xFF00A6A6),
  Color(0xFFCA7A18),
  Color(0xFF7A6FF0),
  Color(0xFF2E9B4F),
  Color(0xFFD45AA6),
  Color(0xFF567D46),
  Color(0xFFEF6C57),
  Color(0xFF4B8FDC),
  Color(0xFFA46B3C),
  Color(0xFF8E62B6),
  Color(0xFF2F9D8F),
  Color(0xFFC15F35),
  Color(0xFF6678B8),
  Color(0xFFB36B86),
  Color(0xFF6F8F3D),
  Color(0xFF0086C9),
  Color(0xFFE08B00),
  Color(0xFF9A4FD0),
  Color(0xFF00A36C),
  Color(0xFFE65F2B),
  Color(0xFF485CC7),
  Color(0xFFC76C8A),
  Color(0xFF607D2D),
  Color(0xFF00796B),
  Color(0xFFAD5A00),
  Color(0xFF6D5BD0),
  Color(0xFFB04A72),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lang = captureLanguage();
  final words = wordsOf(lang);
  final work = _workWords[lang]!;
  final out = captureOutput('gallery', lang);
  final boundary = GlobalKey();

  setUp(() {
    // A fresh install with these settings (this file runs under flutter test).
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'is_premium': true,
      'first_launch': false,
      'language': lang,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    appRouter.go('/');
    FilePicker.platform = NoFilePicker();
  });

  BuildContext screen(WidgetTester tester) =>
      tester.element(find.byType(Scaffold).first);

  Future<void> capture(WidgetTester tester, String name) async {
    final app = tester.element(find.byType(NiarimApp));
    expect(app.read<PremiumService>().isPremium, isTrue);
    expect(app.read<AdvertisingService>().shouldShowAds, isFalse);
    final index = _screens.indexOf(name);
    expect(index, isNonNegative);
    final base = _screenTheme(name);

    Future<void> useVariant(int variant) async {
      final accent = _accents[index * 4 + variant];
      // Each variant is the app re-themed: the accent and, faintly, the
      // large surfaces, so the capture belongs to its website frame.
      app.read<ThemeService>().restoreCurrent(
        base.copyWith(
          id: '${base.id}_v${variant + 1}',
          name: '${base.name} ${variant + 1}',
          accentColor: accent,
          selectionColor: accent,
          panelBgColor: Color.alphaBlend(
            accent.withValues(alpha: 0.08),
            const Color(0xFFFFFFFF),
          ),
          menuBgColor: Color.alphaBlend(
            accent.withValues(alpha: 0.12),
            const Color(0xFFFFFFFF),
          ),
          updateMarkColor: accent,
        ),
      );
      // The theme animates from the previous variant: let it finish.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await settleReal(tester, rounds: 6);
      expect(Theme.of(screen(tester)).colorScheme.primary, accent);
      expect(find.byType(AdBannerWidget, skipOffstage: false), findsNothing);
      expect(
        find.byType(AdBannerMockWidget, skipOffstage: false),
        findsNothing,
      );
    }

    String suffix(int variant) => variant == 0 ? '' : '_v${variant + 1}';

    for (var variant = 0; variant < 4; variant++) {
      await useVariant(variant);
      await writeCapture(
        tester,
        File('${out.path}/webref_$name${suffix(variant)}.png'),
        await boundaryPng(tester, boundary, ratio: 2),
      );
      expectNoException(tester, '$name${suffix(variant)}');
    }

    // The same route and colours in a PC/DeX window (landscape, a mouse
    // connected): the PC workspace.
    final phoneSize = tester.view.physicalSize;
    final phoneRatio = tester.view.devicePixelRatio;
    try {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pump(const Duration(milliseconds: 300));
      await settleReal(tester, rounds: 6);
      for (var variant = 0; variant < 4; variant++) {
        await useVariant(variant);
        await writeCapture(
          tester,
          File('${out.path}/webref_pc_$name${suffix(variant)}.png'),
          await boundaryPng(tester, boundary, ratio: 1),
        );
        expectNoException(tester, 'pc $name${suffix(variant)}');
      }
    } finally {
      tester.view.physicalSize = phoneSize;
      tester.view.devicePixelRatio = phoneRatio;
      await tester.pump(const Duration(milliseconds: 300));
      await settleReal(tester, rounds: 4);
    }
    debugPrint('captured $lang $name');
  }

  Future<void> bootToHome(WidgetTester tester) async {
    useWindow(tester, 320, 569, ratio: 3);
    usePrivateFolders();
    await loadAppFonts(tester);
    final providers = await tester.runAsync(buildAppProviders);
    final premium = _ScreenshotPremiumService();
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
    // A mouse is connected, as with DeX or a PC: a landscape window shows
    // the PC workspace, the portrait phone window the phone screens.
    screen(
      tester,
    ).read<SettingsService>().notifyPointerDeviceSeen(PointerDeviceKind.mouse);
    appRouter.go('/home');
    await tester.pump(const Duration(milliseconds: 700));
    expectNoException(tester, 'home');
  }

  /// Makes the bouncing ball work, draws its frames, keeps a small tree of
  /// saves and opens its canvas on the squashed frame.
  Future<({String projectId, String sceneId})> openBallWork(
    WidgetTester tester,
  ) async {
    await bootToHome(tester);
    final ps = screen(tester).read<ProjectService>();
    final project = (await tester.runAsync(
      () => ps.createProject(
        name: work.project,
        fps: 12,
        durationSeconds: 10,
        backgroundColor: 0xFFFFFFFF,
      ),
    ))!;
    final sceneId = ps.scenesOf(project.id).first.id;
    final tm = ps.tileManagerOf(project.id);
    final width = tm.canvasWidth;
    final height = tm.canvasHeight;
    while (ps
            .scenesOf(project.id)
            .firstWhere((scene) => scene.id == sceneId)
            .frames
            .length <
        _ballFrames.length) {
      ps.addFrame(project.id, sceneId);
    }
    for (var i = 0; i < _ballFrames.length; i++) {
      final pixels = (await tester.runAsync(
        () => _ballFramePixels(width, height, i),
      ))!;
      final layer = ps
          .layersOf(project.id, sceneId, i)
          .firstWhere((layer) => layer.type == LayerType.normal);
      ps.replaceLayerPixels(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: i,
        layerId: layer.id,
        pixels: pixels,
      );
    }
    // A small save tree: the first take, two tries branching from it and
    // one more on top of the first try.
    final saves = screen(tester).read<SaveTreeService>()..setTreeMode(true);
    Future<String> save(String comment, int frame, {String? parentId}) async {
      final thumbnail = (await tester.runAsync(
        () => _ballThumbnail(width, height, frame),
      ))!;
      final node = await tester.runAsync(
        () => saves.saveAsChild(
          projectId: project.id,
          project: ps.projects.firstWhere((p) => p.id == project.id),
          scenes: ps.scenesOf(project.id),
          tileManager: tm,
          parentId: parentId,
          comment: comment,
          thumbnailPngBytes: thumbnail,
        ),
      );
      // Saves a second apart keep their order in the tree.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1100)),
      );
      return node!.id;
    }

    final first = await save(work.saves[0], 0);
    final squash = await save(work.saves[1], 2, parentId: first);
    await save(work.saves[2], 2, parentId: squash);
    await save(work.saves[3], 3, parentId: first);

    GoRouter.of(screen(tester)).go('/canvas/${project.id}');
    await tester.pump(const Duration(milliseconds: 900));
    expectNoException(tester, 'canvas');
    // The squashed frame in the middle, so the onion skin has frames on
    // both sides.
    final middle = find.byKey(const ValueKey('frameStripCell2'));
    if (middle.evaluate().isNotEmpty) {
      await tester.tap(middle, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
    }
    await settleReal(tester, rounds: 10);
    expectNoException(tester, 'ball frames');
    return (projectId: project.id, sceneId: sceneId);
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
    // Going back from the PC window to the phone closes the docked panels.
    if (close.evaluate().isEmpty) return;
    await tester.tap(close.last, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 350));
    expectNoException(tester, 'close');
  }

  Future<void> openTimeline(WidgetTester tester, String projectId) async {
    GoRouter.of(screen(tester)).go('/timeline/$projectId');
    await tester.pump(const Duration(milliseconds: 700));
    // The frame thumbnails are drawn one by one with real time.
    await settleReal(tester, rounds: 20);
    expectNoException(tester, 'timeline');
  }

  testWidgets('canvas, layers, onion skin ($lang)', (tester) async {
    await openBallWork(tester);
    await capture(tester, '01_canvas_default');

    await tapByTooltip(tester, words.toolbarLayerTooltip);
    expectNoException(tester, 'layers');
    await capture(tester, '02_canvas_layer_panel');
    await closeOverlay(tester);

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
    // Close the panel so the faint previous and next frames show around the
    // current one.
    await closeOverlay(tester);
    await settleReal(tester, rounds: 8);
    await capture(tester, '03_canvas_onion_skin');
  }, timeout: const Timeout(Duration(minutes: 10)));

  testWidgets('timeline and sound clip ($lang)', (tester) async {
    final ids = await openBallWork(tester);
    await openTimeline(tester, ids.projectId);
    await capture(tester, '04_timeline_default');

    final ps = screen(tester).read<ProjectService>();
    ps.addAudioClip(
      ids.projectId,
      ids.sceneId,
      AudioClip(
        id: 'webref_audio',
        label: work.audio,
        startFrame: 0,
        lengthFrames: 24,
        volume: 0.72,
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    GoRouter.of(screen(tester)).go('/canvas/${ids.projectId}');
    await tester.pump(const Duration(milliseconds: 700));
    await openTimeline(tester, ids.projectId);
    final clip = find.text(work.audio, skipOffstage: false);
    expect(clip, findsWidgets, reason: 'the sound clip on the timeline');
    await tester.ensureVisible(clip.last);
    await tester.tap(clip.last, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 350));
    await settleReal(tester, rounds: 4);
    expectNoException(tester, 'clip sheet');
    await capture(tester, '05_timeline_audio_editor');
  }, timeout: const Timeout(Duration(minutes: 10)));

  testWidgets('save tree and export ($lang)', (tester) async {
    final ids = await openBallWork(tester);
    await tapByTooltip(tester, words.toolbarSaveTooltip);
    await tester.pump(const Duration(milliseconds: 550));
    await settleReal(tester, rounds: 8);
    expectNoException(tester, 'save tree');
    await capture(tester, '06_save_tree');

    GoRouter.of(screen(tester)).go('/canvas/${ids.projectId}');
    await tester.pump(const Duration(milliseconds: 700));
    await openTimeline(tester, ids.projectId);
    GoRouter.of(screen(tester)).push('/export/${ids.projectId}');
    await tester.pump(const Duration(milliseconds: 700));
    await settleReal(tester, rounds: 6);
    expectNoException(tester, 'export');
    await capture(tester, '07_export');
  }, timeout: const Timeout(Duration(minutes: 10)));

  testWidgets('workspace and widget settings ($lang)', (tester) async {
    await bootToHome(tester);
    GoRouter.of(screen(tester)).push('/settings');
    await tester.pump(const Duration(milliseconds: 650));
    GoRouter.of(screen(tester)).push('/settings/workspace');
    await tester.pump(const Duration(milliseconds: 650));
    await settleReal(tester, rounds: 4);
    expectNoException(tester, 'workspace');
    await capture(tester, '08_workspace');

    GoRouter.of(screen(tester)).push('/settings/widget');
    await tester.pump(const Duration(milliseconds: 650));
    await settleReal(tester, rounds: 4);
    expectNoException(tester, 'widget');
    await capture(tester, '09_widget');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
