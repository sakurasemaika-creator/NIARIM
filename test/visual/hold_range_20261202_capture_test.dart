// 保持セルの範囲の見え方を撮る（所有者の質問、2026-12-02「保持セルってちゃんと
// キャンバスモードやタイムラインモードのフレーム一覧でここからここまでって
// 分かりやすくなってますか？」）。
//
// 本物のアプリ（起動処理とNiarimApp）で、A B B B C D（Bを3セル保持）の作品を
// キャンバスのフレーム一覧（スマホ）・タイムラインのフレーム一覧（スマホ・PC）で
// 開いて撮る。画像は build/hold-range-20261202/<HOLD_CAPTURE_VARIANT>/ へ
// （既定は after）。before と after の両方があれば、同じ画面を上下に並べた画像を
// build/hold-range-20261202/combined/ へ書く。
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/frame_strip_widget.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';
import '../helpers/project_storage.dart';

final _root = Directory('build/hold-range-20261202');
final _variant = Platform.environment['HOLD_CAPTURE_VARIANT'] ?? 'after';
final _out = Directory('${_root.path}/$_variant');
const _phone = Size(412, 915);
const double _ratio = 2;

void _setView(WidgetTester tester, Size logical, double dpr) {
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = logical * dpr;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Pumps frames and lets the real event loop run (image decodes, files).
Future<void> _settle(WidgetTester tester, [int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

T _read<T>(WidgetTester tester) =>
    tester.element(find.byType(NiarimApp)).read<T>();

/// Writes the part [logical] of the screen as [name] (the screen as
/// [name]_full).
Future<void> _shot(
  WidgetTester tester,
  GlobalKey key,
  String name,
  Rect logical,
) async {
  await tester.pump();
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  await tester.runAsync(() async {
    File('${_out.path}/${name}_full.png').writeAsBytesSync(bytes!);
    final image = img.decodePng(bytes)!;
    final r = Rect.fromLTRB(
      math.max(0, logical.left * _ratio),
      math.max(0, logical.top * _ratio),
      math.min(image.width.toDouble(), logical.right * _ratio),
      math.min(image.height.toDouble(), logical.bottom * _ratio),
    );
    final part = img.copyCrop(
      image,
      x: r.left.round(),
      y: r.top.round(),
      width: r.width.round(),
      height: r.height.round(),
    );
    File('${_out.path}/$name.png').writeAsBytesSync(img.encodePng(part));
  });
  debugPrint('HOLD shot ${File('${_out.path}/$name.png').absolute.path}');
}

/// A picture of the work's drawing [letter] (premultiplied RGBA): a ball
/// with the letter, moving to the right from drawing to drawing.
Future<Uint8List> _letterPixels(
  int w,
  int h,
  String letter,
  Color colour,
  int index,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final r = h * 0.32;
  final cx = w * (0.25 + 0.17 * index);
  canvas.drawCircle(Offset(cx, h * 0.5), r, Paint()..color = colour);
  final builder =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(
            textAlign: TextAlign.center,
            fontFamily: 'Kuramubon',
            fontSize: r * 1.3,
          ),
        )
        ..pushStyle(ui.TextStyle(color: const Color(0xFFFFFFFF)))
        ..addText(letter);
  final paragraph = builder.build()
    ..layout(ui.ParagraphConstraints(width: r * 2));
  canvas.drawParagraph(
    paragraph,
    Offset(cx - r, h * 0.5 - paragraph.height / 2),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Stacks `before/NAME.png` over `after/NAME.png` as `combined/NAME.png`.
void _combine(String name) {
  final before = File('${_root.path}/before/$name.png');
  final after = File('${_root.path}/after/$name.png');
  if (!before.existsSync() || !after.existsSync()) return;
  final a = img.decodePng(before.readAsBytesSync())!;
  final b = img.decodePng(after.readAsBytesSync())!;
  const label = 40;
  final width = math.max(a.width, b.width);
  final out = img.Image(
    width: width,
    height: a.height + b.height + label * 2,
    numChannels: 4,
  );
  img.fill(out, color: img.ColorRgb8(255, 255, 255));
  void caption(String text, int y, img.Color colour) {
    img.fillRect(
      out,
      x1: 0,
      y1: y,
      x2: width - 1,
      y2: y + label - 1,
      color: colour,
    );
    img.drawString(
      out,
      text,
      font: img.arial24,
      x: 12,
      y: y + 8,
      color: img.ColorRgb8(255, 255, 255),
    );
  }

  caption('before', 0, img.ColorRgb8(120, 120, 120));
  img.compositeImage(out, a, dstX: 0, dstY: label);
  caption('after', label + a.height, img.ColorRgb8(30, 110, 60));
  img.compositeImage(out, b, dstX: 0, dstY: label * 2 + a.height);
  final dir = Directory('${_root.path}/combined')..createSync(recursive: true);
  File('${dir.path}/$name.png').writeAsBytesSync(img.encodePng(out));
  debugPrint('HOLD combined ${File('${dir.path}/$name.png').absolute.path}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();
  setUpAll(() => _out.createSync(recursive: true));

  testWidgets('held ranges in the canvas and timeline frame lists', (
    tester,
  ) async {
    debugDisableShadows = false;
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': 'ja',
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    _setView(tester, _phone, _ratio);
    await loadAppFonts(tester);
    appRouter.go('/home');
    final providers = (await tester.runAsync(buildAppProviders))!;
    final root = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: root,
        child: MultiProvider(providers: providers, child: const NiarimApp()),
      ),
    );
    await _settle(tester, 6);

    final ps = _read<ProjectService>(tester);
    final settings = _read<SettingsService>(tester);
    final theme = _read<ThemeService>(tester);
    late String id;
    await tester.runAsync(() async {
      final project = await ps.createProject(
        name: '保持セルの範囲',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 240,
      );
      id = project.id;
    });
    final sceneId = ps.scenesOf(id).first.id;
    ps.setSceneFrameCount(id, sceneId, 4);
    final tiles = ps.tileManagerOf(id);
    const letters = ['A', 'B', 'C', 'D'];
    const colours = [
      Color(0xFFE53935),
      Color(0xFF1E88E5),
      Color(0xFF43A047),
      Color(0xFFFB8C00),
    ];
    for (var i = 0; i < 4; i++) {
      final pixels = await tester.runAsync(
        () => _letterPixels(
          tiles.canvasWidth,
          tiles.canvasHeight,
          letters[i],
          colours[i],
          i,
        ),
      );
      final layer = ps
          .layersOf(id, sceneId, i)
          .firstWhere((l) => l.type == LayerType.normal);
      tiles.replaceLayerPixels(
        ps.tileKeyFor(id, sceneId, i, layer.id),
        pixels!,
      );
    }
    // B (the second drawing) is held for 3 cells: A B B B C D.
    ps.setFrameHold(id, sceneId, 1, 3);
    expect(ps.frameCount(id, sceneId), 6);
    await _settle(tester, 4);

    final names = <String>[];

    // The canvas (phone).
    appRouter.push('/canvas/$id');
    await _settle(tester, 14);
    expect(find.byType(FrameStripWidget), findsOneWidget);
    Future<void> stripShot(String name) async {
      await _settle(tester, 6);
      final strip = tester.getRect(find.byType(FrameStripWidget));
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      await _shot(
        tester,
        root,
        name,
        Rect.fromLTRB(0, strip.top - 6, width, strip.bottom + 6),
      );
      names.add(name);
    }

    await tester.tap(find.byKey(const ValueKey('frameStripCell1')));
    await stripShot('1_canvas_phone_drawing_B');
    await tester.tap(find.byKey(const ValueKey('frameStripCell4')));
    await stripShot('2_canvas_phone_drawing_C');
    await tester.tap(find.byKey(const ValueKey('frameStripCell2')));
    await stripShot('3_canvas_phone_tapped_held_cell_3');
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    await stripShot('4a_canvas_phone_text_x1_3');
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await stripShot('4_canvas_phone_text_x2');
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    final light = theme.current;
    theme.previewCurrent(AppThemePreset.defaultDark);
    await stripShot('5_canvas_phone_dark');
    theme.previewCurrent(light);
    await _settle(tester, 4);

    // The timeline (phone).
    appRouter.go('/home');
    await _settle(tester, 4);
    appRouter.push('/timeline/$id');
    await _settle(tester, 14);
    expect(find.byType(TimelineScreen), findsOneWidget);
    Future<void> trackShot(String name) async {
      await _settle(tester, 6);
      // PCでは再生位置が左寄りなので、進んだ後は最初のセルが左外へ
      // 流れる。リストの矩形を取るだけなので画面外でも探す。
      final list = find.ancestor(
        of: find.byKey(
          const ValueKey('timelineFrameCell0'),
          skipOffstage: false,
        ),
        matching: find.byType(ListView),
      );
      final r = tester.getRect(list.first);
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      await _shot(
        tester,
        root,
        name,
        Rect.fromLTRB(0, r.top - 12, width, r.bottom + 12),
      );
      names.add(name);
    }

    await tester.tap(find.byKey(const ValueKey('timelineFrameCell1')));
    await trackShot('6_timeline_phone_drawing_B');
    await tester.tap(find.byKey(const ValueKey('timelineFrameCell2')));
    await trackShot('7_timeline_phone_held_cell_3');
    await tester.tap(find.byKey(const ValueKey('timelineFrameCell4')));
    await trackShot('8_timeline_phone_drawing_C');
    await tester.tap(find.byKey(const ValueKey('timelineFrameCell2')));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    await trackShot('9a_timeline_phone_text_x1_3');
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await trackShot('9_timeline_phone_text_x2');
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    theme.previewCurrent(AppThemePreset.defaultDark);
    await trackShot('10_timeline_phone_dark');
    theme.previewCurrent(light);
    await _settle(tester, 4);

    // The timeline (PC / DeX, 1280 wide).
    await tester.runAsync(() => settings.setForcePcMode(true));
    _setView(tester, const Size(1280, 800), _ratio);
    await _settle(tester, 12);
    await tester.tap(find.byKey(const ValueKey('timelineFrameCell1')));
    await trackShot('11_timeline_pc_drawing_B');
    await tester.tap(find.byKey(const ValueKey('timelineFrameCell3')));
    await trackShot('12_timeline_pc_held_cell_4');
    // Choosing frames: the count moves beside the check marks.
    await tester.longPress(find.byKey(const ValueKey('timelineFrameCell4')));
    await trackShot('13_timeline_pc_choosing_frames');
    await tester.runAsync(() => settings.setForcePcMode(null));
    debugDisableShadows = true;

    await tester.runAsync(() async {
      for (final name in names) {
        _combine(name);
      }
    });
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 10)));
}
