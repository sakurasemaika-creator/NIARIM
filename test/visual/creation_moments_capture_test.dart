// 作成パートの6モーメントを7言語で撮る、紹介PV v8用のキャプチャ取得テスト。
//
// 依頼：紹介PV v8は「全部実際のキャプチャに差し替えてください」（所有者、
// 2026-12-08）。v7の作成パートはv4の古い映像からの切り抜き＋合成モックで、
// 実際のキャプチャではなかった。
//
// 対応：広場5タブと同じ方式（test/visual/plaza_tabs_capture_test.dart）で、
// 実際のFlutterのキャンバス／タイムライン／書き出し画面を撮る。風車の絵は
// 既存のテスト用フィクスチャ（feature_operation_capture_test.dartの
// _fixture）と同じく、テスト内でCanvas描画して本物のプロジェクトの
// レイヤーへ流し込む（見本画像や古い映像の切り抜きではない）。線画と色付き
// で2作品作り、コマごとに羽根の角度を変えて4コマにする。
//
// 出力は build/creation-moments-capture/<lang>-<moment>.png（720×1520、
// 42枚）と manifest.txt。lang は ja/en/ko/zh-Hans/zh-Hant/fr/es、
// moment は line/color/frames/play/timeline/export。
// 画面は 360×760 logical at 2x。
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/color_picker_panel.dart';
import 'package:niarim/screens/canvas/widgets/frame_strip_widget.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/screens/export/export_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/playback_controls.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';

/// ファイル名に使う言語スラグと、SharedPreferences の `language` に
/// 入れる値。簡体字中国語の保存値は 'zh'、繁体字中国語は 'zh_Hant'。
/// 広場タブのキャプチャ（plaza_tabs_capture_test.dart）と同じ。
const _languages = <({String slug, String prefs})>[
  (slug: 'ja', prefs: 'ja'),
  (slug: 'en', prefs: 'en'),
  (slug: 'ko', prefs: 'ko'),
  (slug: 'zh-Hans', prefs: 'zh'),
  (slug: 'zh-Hant', prefs: 'zh_Hant'),
  (slug: 'fr', prefs: 'fr'),
  (slug: 'es', prefs: 'es'),
];

/// 風車の絵を [size]×[size] のRGBAバイト列で描く。線画（[colored]が偽）か
/// 色付きかを選べ、[bladeDegrees]だけ羽根を回す（コマごとに角度を変えて
/// 4コマのアニメにする）。feature_operation_capture_test.dartの_fixtureと
/// 同じ作りで、描いた絵は本物のプロジェクトのレイヤーへ流し込む。
Future<Uint8List> _windmillPixels({
  required int size,
  required double bladeDegrees,
  required bool colored,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final scale = size / 256.0;
  canvas.scale(scale);
  const ink = Color(0xff242739);
  final outline = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  final thin = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  Paint fill(Color color) => Paint()..color = color;

  // 太陽（右上）と雲（左上）。
  if (colored) {
    canvas.drawCircle(const Offset(204, 46), 13, fill(const Color(0xffffd94d)));
  }
  canvas.drawCircle(const Offset(204, 46), 13, outline);
  for (var k = 0; k < 8; k++) {
    final angle = k * math.pi / 4;
    final from = Offset(204 + 19 * math.cos(angle), 46 + 19 * math.sin(angle));
    final to = Offset(204 + 25 * math.cos(angle), 46 + 25 * math.sin(angle));
    canvas.drawLine(from, to, thin);
  }
  canvas.drawCircle(const Offset(46, 54), 10, outline);
  canvas.drawCircle(const Offset(62, 46), 13, outline);
  canvas.drawCircle(const Offset(78, 54), 10, outline);
  canvas.drawLine(const Offset(36, 56), const Offset(88, 56), thin);

  // 塔と屋根。
  final tower = Path()
    ..moveTo(104, 214)
    ..lineTo(116, 120)
    ..lineTo(140, 120)
    ..lineTo(152, 214)
    ..close();
  if (colored) canvas.drawPath(tower, fill(const Color(0xfff6e7c8)));
  canvas.drawPath(tower, outline);
  final roof = Path()
    ..moveTo(110, 122)
    ..lineTo(128, 92)
    ..lineTo(146, 122)
    ..close();
  if (colored) canvas.drawPath(roof, fill(const Color(0xffd95745)));
  canvas.drawPath(roof, outline);

  // 羽根4枚（中心のまわりで回す）。下向きの1枚は塔の前に来る。
  void blade(double degrees) {
    canvas.save();
    canvas.translate(128, 104);
    canvas.rotate(degrees * math.pi / 180);
    final sail = Path()
      ..moveTo(-6, -10)
      ..lineTo(-9, -60)
      ..lineTo(9, -60)
      ..lineTo(6, -10)
      ..close();
    if (colored) canvas.drawPath(sail, fill(const Color(0xfffdf3d8)));
    canvas.drawPath(sail, outline);
    for (final y in [-22.0, -34.0, -46.0]) {
      canvas.drawLine(Offset(-8, y), Offset(8, y), thin);
    }
    canvas.restore();
  }

  for (var k = 0; k < 4; k++) {
    blade(bladeDegrees + k * 90);
  }
  // 中心の軸。
  if (colored) {
    canvas.drawCircle(const Offset(128, 104), 7, fill(const Color(0xffd95745)));
  }
  canvas.drawCircle(const Offset(128, 104), 7, outline);

  // 丸窓と扉、地面。
  if (colored) {
    canvas.drawCircle(const Offset(128, 152), 6, fill(const Color(0xffbfe3f0)));
  }
  canvas.drawCircle(const Offset(128, 152), 6, outline);
  final door = Path()
    ..moveTo(121, 214)
    ..lineTo(121, 192)
    ..quadraticBezierTo(128, 184, 135, 192)
    ..lineTo(135, 214)
    ..close();
  if (colored) canvas.drawPath(door, fill(const Color(0xff8a5a3b)));
  canvas.drawPath(door, outline);
  canvas.drawLine(const Offset(16, 214), const Offset(240, 214), outline);
  canvas.drawLine(const Offset(56, 214), const Offset(52, 204), thin);
  canvas.drawLine(const Offset(56, 214), const Offset(60, 204), thin);
  canvas.drawLine(const Offset(200, 214), const Offset(196, 204), thin);
  canvas.drawLine(const Offset(200, 214), const Offset(204, 204), thin);

  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture every creation moment in all seven languages', (
    tester,
  ) async {
    final temp = Directory.systemTemp.createTempSync('niarim_creation_');
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => temp.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(720, 1520);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final output = Directory('build/creation-moments-capture')
      ..createSync(recursive: true);
    final manifest = StringBuffer(
      'Creation moment captures for the v8 introduction video\n'
      'Screen: 720x1520 PNG (360x760 logical at 2x), phone layout\n'
      'Moments: line/color/frames/play/timeline/export\n'
      'Languages: ja/en/ko/zh-Hans/zh-Hant/fr/es\n'
      'Language prefs values: ja/en/ko/zh/zh_Hant/fr/es\n',
    );

    // キャンバス・タイムライン画面は本物の非同期処理やタイマーを持つため、
    // pumpAndSettleではなく決まった回数だけ回す（unified_pen_and_colorと
    // 同じ方式）。
    Future<void> settle([int rounds = 9]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.pump(const Duration(milliseconds: 140));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 65)),
        );
      }
    }

    // AppLocalizations.of は Localizations の子孫の BuildContext でないと
    // null を返す。MaterialApp 自身の context は Localizations の外側に
    // あるため、画面のウィジェットかルート Navigator の context を使う。
    // （digest 側の harness は CanvasArea / TimelineScreen の context を
    // 使う方式。作成モーメントはホーム画面でも l10n が要るため、画面
    // ウィジェットが無ければ Navigator にフォールバックする。）
    AppLocalizations l10nOf() {
      for (final type in <Type>[CanvasArea, TimelineScreen, ExportScreen]) {
        final finder = find.byType(type);
        if (finder.evaluate().isNotEmpty) {
          return AppLocalizations.of(tester.element(finder.first))!;
        }
      }
      return AppLocalizations.of(tester.element(find.byType(Navigator).first))!;
    }

    // 風車の作品を1つ作る。fps 4×1秒でちょうど4コマ。コマごとに羽根の
    // 角度を22.5度ずつ変える（4枚羽根なので90度回すと元と同じ絵になる）。
    Future<String> createWindmillProject(
      ProjectService projects, {
      required String name,
      required bool colored,
    }) async {
      final project = (await tester.runAsync(
        () => projects.createProject(
          name: name,
          fps: 4,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 720,
          exportHeight: 720,
        ),
      ))!;
      final scene = projects.scenesOf(project.id).first;
      expect(scene.frames.length, 4, reason: '$name has 4 frames');
      for (var frameIndex = 0; frameIndex < 4; frameIndex++) {
        final pixels = await tester.runAsync(
          () => _windmillPixels(
            size: 720,
            bladeDegrees: frameIndex * 22.5,
            colored: colored,
          ),
        );
        final layerId = scene.frames[frameIndex].layers.first.id;
        expect(
          projects.replaceLayerPixels(
            projectId: project.id,
            sceneId: scene.id,
            frameIndex: frameIndex,
            layerId: layerId,
            pixels: pixels!,
          ),
          isTrue,
          reason: '$name frame $frameIndex seeded',
        );
      }
      return project.id;
    }

    Future<void> capture(
      GlobalKey boundary,
      String languageSlug,
      String moment,
    ) async {
      expect(tester.takeException(), isNull, reason: '$languageSlug $moment');
      final render =
          boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await render.toImage(pixelRatio: 2.0);
        final encoded = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return encoded!.buffer.asUint8List();
      });
      final name = '$languageSlug-$moment.png';
      await tester.runAsync(
        () => File('${output.path}/$name').writeAsBytes(bytes!),
      );
      manifest.writeln('$name 720x1520');
    }

    Finder penTool() => find.descendant(
      of: find.byType(ToolbarWidget),
      matching: find.byTooltip(l10nOf().toolbarPenTooltip),
    );

    Finder transportButton(String tooltip) => find.descendant(
      of: find.byType(PlaybackTransportBar),
      matching: find.byTooltip(tooltip),
    );

    for (final language in _languages) {
      await tester.pumpWidget(const SizedBox.shrink());
      SharedPreferences.setMockInitialValues({
        'first_launch': false,
        'language': language.prefs,
        'force_pc_mode': 0,
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      });
      final boundary = GlobalKey();
      appRouter.go('/');
      final providers = await tester.runAsync(buildAppProviders);
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MultiProvider(providers: providers!, child: const NiarimApp()),
        ),
      );
      await settle();
      final context = tester.element(find.byType(MaterialApp).first);
      final projects = context.read<ProjectService>();
      final lineId = await createWindmillProject(
        projects,
        name: 'windmill-line',
        colored: false,
      );
      final colorId = await createWindmillProject(
        projects,
        name: 'windmill-color',
        colored: true,
      );
      final l10n = l10nOf();

      // line（線を描いて）：線画の風車のキャンバス。ペンを選んだ状態で、
      // ツールバーとコマ一覧が見える。
      appRouter.go('/canvas/$lineId');
      await settle();
      await tester.tap(penTool());
      await settle();
      expect(
        find.byType(CanvasArea),
        findsOneWidget,
        reason: '${language.slug} line shows the canvas',
      );
      expect(
        find.byType(ToolbarWidget),
        findsOneWidget,
        reason: '${language.slug} line shows the toolbar',
      );
      expect(
        find.byType(FrameStripWidget),
        findsOneWidget,
        reason: '${language.slug} line shows the frame strip',
      );
      await capture(boundary, language.slug, 'line');

      // color（色を塗って）：色付きの風車のキャンバス。色見本を押して色の
      // パネルを開く（スマホは浮かぶパネルが1枚ずつのため、ブラシの窓と
      // 同時には開かない。ペンはツールバーで選んだ状態）。
      appRouter.go('/canvas/$colorId');
      await settle();
      await tester.tap(penTool());
      await settle();
      final swatch = find.byKey(const ValueKey('canvasColorSwatch'));
      await tester.ensureVisible(swatch);
      await settle();
      await tester.tap(swatch);
      await settle();
      expect(
        find.byType(ColorPickerPanel),
        findsOneWidget,
        reason: '${language.slug} color shows the color picker',
      );
      await capture(boundary, language.slug, 'color');
      // 色パネルは閉じてから次へ。/canvas/:id へ go() しても CanvasScreen
      // の State は使い回される（router の CanvasScreen にキーが無い）ため、
      // 開いた色パネルが次の画面へ持ち越される。パネル（left:16・top:0・
      // bottom:16）とその下の透明バリアがコマ一覧を覆い、ドラッグが一覧の
      // ListView へ届かない。パネルの×で閉じる。
      await tester.tap(
        find.descendant(
          of: find.byType(ColorPickerPanel),
          matching: find.byIcon(Icons.close),
        ),
      );
      await settle();
      expect(
        find.byType(ColorPickerPanel),
        findsNothing,
        reason: '${language.slug} color panel closes before frames',
      );

      // frames（コマを重ねて）：線画のキャンバス＋コマ一覧。4コマと
      // 「＋」セルが見える状態。
      appRouter.go('/canvas/$lineId');
      await settle();
      // 「＋」セルは、一覧の幅に収まる位置に来ないと木に作られない。
      // 4コマでは開閉の矢印（40px＋右の空き13px）の分だけ幅が足りず、
      // 初期位置では隠れている（一覧幅307pxに対し、セルの左端は
      // 128.5＋200＝328.5px）。一覧を左へ100px送ると「＋」セルが画面内へ
      // 出る（最大で150pxまで送れる）。コマのセルはタップと長押しだけで、
      // 横の送りは一覧のスクロールになる。
      await tester.drag(find.byType(FrameStripWidget), const Offset(-100, 0));
      await settle();
      for (var i = 0; i < 4; i++) {
        expect(
          find.byKey(ValueKey('frameStripCell$i')),
          findsOneWidget,
          reason: '${language.slug} frames shows frame $i',
        );
      }
      expect(
        find.byKey(const ValueKey('frameStripAddCell')),
        findsOneWidget,
        reason: '${language.slug} frames shows the add-frame cell',
      );
      await capture(boundary, language.slug, 'frames');

      // play（動かす。）：タイムライン画面で本物の再生を押す。再生中
      // （一時停止の印が出ていること）を確かめてから撮る。
      appRouter.go('/timeline/$lineId');
      await settle();
      expect(
        find.byType(TimelineScreen),
        findsOneWidget,
        reason: '${language.slug} play shows the timeline',
      );
      expect(
        find.byKey(const Key('timelinePreviewArea')),
        findsOneWidget,
        reason: '${language.slug} play shows the preview',
      );
      expect(
        transportButton(l10n.commonPlay),
        findsOneWidget,
        reason: '${language.slug} play button exists',
      );
      await tester.tap(transportButton(l10n.commonPlay));
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        transportButton(l10n.commonPause),
        findsOneWidget,
        reason: '${language.slug} play is playing',
      );
      await capture(boundary, language.slug, 'play');
      // 再生タイマーが回ったままだと後の settle が終わらないため、止める。
      await tester.tap(transportButton(l10n.commonPause));
      await settle();

      // timeline（タイムラインで仕上げて）：再生を止め、先頭コマに戻した
      // タイムライン画面。プレビュー・再生操作・トラックが見える。
      await tester.tap(find.byTooltip(l10n.timelineSkipToStart));
      await settle();
      expect(
        find.byType(PlaybackTransportBar),
        findsOneWidget,
        reason: '${language.slug} timeline shows playback controls',
      );
      expect(
        find.byKey(const Key('timelineLoopButton')),
        findsOneWidget,
        reason: '${language.slug} timeline shows the loop button',
      );
      await capture(boundary, language.slug, 'timeline');

      // export（MP4・GIFで書き出し）：書き出し画面。プリセット・形式
      // 4種・書き出しボタンが見える状態。
      appRouter.go('/export/$lineId');
      await settle();
      expect(
        find.byType(ExportScreen),
        findsOneWidget,
        reason: '${language.slug} export shows the export screen',
      );
      // プリセット選択は、名前が全部入る言語では横並びのセグメント
      // （exportPresetSegments）、入らない言語ではメニュー
      // （exportPresetMenu）になる。韓国語は「표준／고화질／커스텀」が
      // 入るためセグメント側で、メニューのキーは存在しない。
      // どちらか一方だけが出ていることを確かめる。
      expect(
        find.byKey(const Key('exportPresetMenu')).evaluate().length +
            find.byKey(const Key('exportPresetSegments')).evaluate().length,
        1,
        reason: '${language.slug} export shows the preset selector',
      );
      expect(
        find.byType(RadioListTile<ExportFormat>),
        findsNWidgets(4),
        reason: '${language.slug} export shows 4 formats',
      );
      expect(
        find.byType(FilledButton),
        findsWidgets,
        reason: '${language.slug} export shows the export button',
      );
      await capture(boundary, language.slug, 'export');

      debugPrint('CREATION_MOMENTS_CAPTURE ${language.slug} done');
    }

    File('${output.path}/manifest.txt').writeAsStringSync(manifest.toString());
    expect(tester.takeException(), isNull);
    debugPrint('CREATION_MOMENTS_CAPTURE_PASS');
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 15)));
}
