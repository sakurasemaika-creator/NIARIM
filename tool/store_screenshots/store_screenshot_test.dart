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
import 'package:niarim/models/layer.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/onion_skin_panel.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/ad_banner_mock_widget.dart';
import 'package:niarim/widgets/ad_banner_widget.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers/first_use_tooltips.dart';
import '../../test/helpers/load_app_fonts.dart';
import '../site_captures/capture_support.dart';

/// Phone screenshots for the Google Play store listing: the app's own screens
/// in its default colours, 360×640 logical pixels saved at 3× (1080×1920,
/// 9:16), in the language `CAP_LANG`.
///
/// Run from the repository root, once per language:
/// CAP_LANG=fr flutter test tool/store_screenshots/store_screenshot_test.dart
///
/// The PNGs are `<nn>_<screen>.png` in `CAP_OUT` (default
/// `build/store-screenshots/<lang>`). The work shown is the website's
/// five-frame bouncing ball (the same drawing as
/// tool/site_captures/gallery_capture_test.dart), with a branching save tree.
/// No banner ad is shown (as for a premium member); the premium plans screen
/// is not captured here because its prices come from Google Play on a device.

// A premium member's screens: no banner ad over the work.
class _StorePremiumService extends PremiumService {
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lang = captureLanguage();
  final words = wordsOf(lang);
  final work = _workWords[lang]!;
  final out = Directory(
    Platform.environment['CAP_OUT'] ?? 'build/store-screenshots/$lang',
  )..createSync(recursive: true);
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
    expect(find.byType(AdBannerWidget, skipOffstage: false), findsNothing);
    expect(find.byType(AdBannerMockWidget, skipOffstage: false), findsNothing);
    await settleReal(tester, rounds: 4);
    final png = await boundaryPng(tester, boundary, ratio: 3);
    await writeCapture(tester, File('${out.path}/$name.png'), png);
    expectNoException(tester, name);
    debugPrint('captured $lang $name');
  }

  Future<void> bootToHome(WidgetTester tester) async {
    useWindow(tester, 360, 640, ratio: 3);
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
    // A phone: touch only.
    screen(
      tester,
    ).read<SettingsService>().notifyPointerDeviceSeen(PointerDeviceKind.touch);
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
    if (close.evaluate().isEmpty) return;
    await tester.tap(close.last, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 350));
    expectNoException(tester, 'close');
  }

  testWidgets('store screenshots ($lang)', (tester) async {
    final ids = await openBallWork(tester);

    // 1. Onion skin: the frames before and after show faintly around the
    //    squashed ball.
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
    await closeOverlay(tester);
    await settleReal(tester, rounds: 8);
    await capture(tester, '01_canvas_onion_skin');

    // 2. Layers.
    await tapByTooltip(tester, words.toolbarLayerTooltip);
    expectNoException(tester, 'layers');
    await capture(tester, '02_canvas_layers');
    await closeOverlay(tester);

    // 3. Timeline.
    GoRouter.of(screen(tester)).go('/timeline/${ids.projectId}');
    await tester.pump(const Duration(milliseconds: 700));
    // The frame thumbnails are drawn one by one with real time.
    await settleReal(tester, rounds: 20);
    expectNoException(tester, 'timeline');
    await capture(tester, '03_timeline');

    // 4. Save tree.
    GoRouter.of(screen(tester)).go('/canvas/${ids.projectId}');
    await tester.pump(const Duration(milliseconds: 700));
    await settleReal(tester, rounds: 6);
    await tapByTooltip(tester, words.toolbarSaveTooltip);
    await tester.pump(const Duration(milliseconds: 550));
    await settleReal(tester, rounds: 8);
    expectNoException(tester, 'save tree');
    await capture(tester, '04_save_tree');

    // 5. Export.
    GoRouter.of(screen(tester)).go('/canvas/${ids.projectId}');
    await tester.pump(const Duration(milliseconds: 700));
    GoRouter.of(screen(tester)).go('/timeline/${ids.projectId}');
    await tester.pump(const Duration(milliseconds: 700));
    await settleReal(tester, rounds: 8);
    GoRouter.of(screen(tester)).push('/export/${ids.projectId}');
    await tester.pump(const Duration(milliseconds: 700));
    await settleReal(tester, rounds: 6);
    expectNoException(tester, 'export');
    await capture(tester, '05_export');

    // 6. The project list.
    GoRouter.of(screen(tester)).go('/home');
    await tester.pump(const Duration(milliseconds: 700));
    await settleReal(tester, rounds: 10);
    expectNoException(tester, 'home');
    await capture(tester, '06_home');
  }, timeout: const Timeout(Duration(minutes: 15)));
}
