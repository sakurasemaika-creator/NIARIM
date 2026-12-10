// 作成パートの6モーメントを7言語で撮る、紹介PV v8用のキャプチャ取得テスト。
//
// 依頼：紹介PV v8は「全部実際のキャプチャに差し替えてください」（所有者、
// 2026-12-08）。v7の作成パートはv4の古い映像からの切り抜き＋合成モックで、
// 実際のキャプチャではなかった。
//
// 対応：広場5タブと同じ方式（test/visual/plaza_tabs_capture_test.dart）で、
// 実際のFlutterのキャンバス／タイムライン／書き出し画面を撮る。絵は既存のテスト用フィクスチャ（feature_operation_capture_test.dartの
// _fixture）と同じく、テスト内でCanvas描画して本物のプロジェクトの
// レイヤーへ流し込む（見本画像や古い映像の切り抜きではない）。PV冒頭の
// 風車と丘の昼の風景とは題材を分け、夜の列車が石橋を渡る風景にする。
// 線画と色付きで2作品作り、コマごとに列車の位置を変えて4コマにする。
//
// 出力は build/creation-moments-capture/<lang>-<moment>.png（720×1520）と
// manifest.txt。lang は ja/en/ko/zh-Hans/zh-Hant/fr/es、
// 2026-12-08 追加（所有者の指示）：PVの左側にPC版UIも載せるため、同じ
// 場面をPCレイアウト（1280×800 logical at 2x、2560×1600、
// force_pc_mode=1）でも撮り、<lang>-<moment>-pc.png として足す。
// 「動かす」の再生連番 play-0〜play-3 もPC版で撮る（再生操作はスマホと
// 同じ実装のため手順は共通）。
// moment は line/color/frames/play-0〜play-3/timeline/project-detail/export。
// project-detail は2026-12-10追加のプロジェクト詳細画面の書き出しボタン
// （「編集開始」の下、Key projectDetailExportButton）を映す場面で、
// PV差し替え用にスマホ・PC両方で撮る。
// onion はスマホ・PC両方、save はスマホのみで計161枚（スマホ84枚＋PC77枚）。
// onion は2026-12-10にPC版も追加（PVの「重ねて」場面でPC・スマホとも
// オニオンスキンONの状態を見せるため。3コマ目を現在地にし、前2コマと
// 次1コマが透ける）。
// play は静止画1枚ではなく、再生ボタンを押した後の再生中の画面を
// 1コマ進むごとに撮った4枚の連番（所有者の指摘、2026-12-08）。
// 作品は4fps・4コマ・1秒ループなので、再生中の画面はこの4状態の
// 繰り返しになる。PV側はこの連番を作品の再生速度どおりに送る。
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
import 'package:niarim/screens/canvas/widgets/onion_skin_panel.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/screens/export/export_screen.dart';
import 'package:niarim/screens/project/project_detail_screen.dart';
import 'package:niarim/screens/save_tree/save_tree_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/performance_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';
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

/// 夜の列車が石橋を渡る風景を [size]×[size] のRGBAバイト列で描く。
/// 線画（[colored]が偽）か色付きかを選べ、[frameIndex]ごとに列車の位置、
/// 車輪の角度、煙と川面の波を少しずつ変えて4コマのアニメにする。
/// [transparentFill]が真の線画では図形を白で塗らず透明にし、線だけを残す。
/// オニオンスキンは現在のコマの下に前後のコマを描くため、現在のコマに
/// 白塗りがあると、その部分のゴーストが隠れてしまう（2026-12-10所有者指摘:
/// 列車の位置はコマごとに変わるのに、列車の前後の影が見えなかった）。
///
/// PV冒頭の風車と丘の昼の風景とは、題材・構図・色合いをはっきり分ける。
/// feature_operation_capture_test.dartの_fixtureと同じ作りで、描いた絵は
/// 本物のプロジェクトのレイヤーへ流し込む。
Future<Uint8List> _nightTrainPixels({
  required int size,
  required int frameIndex,
  required bool colored,
  bool transparentFill = false,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final scale = size / 256.0;
  canvas.scale(scale);
  const ink = Color(0xff242739);
  const paper = Color(0xffffffff);
  final outline = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.4
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  final thin = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  Paint fill(Color color) => Paint()
    ..color = colored
        ? color
        : transparentFill
        ? const Color(0x00000000)
        : paper;
  Paint stroke(Color color, double width) => Paint()
    ..color = colored ? color : ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  Path polygon(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    return path..close();
  }

  void drawShape(Path path, Color color, {Paint? line}) {
    canvas.drawPath(path, fill(color));
    canvas.drawPath(path, line ?? outline);
  }

  void drawRect(Rect rect, Color color, {double radius = 0, Paint? line}) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    drawShape(path, color, line: line);
  }

  void drawOval(Rect rect, Color color, {Paint? line}) {
    final path = Path()..addOval(rect);
    drawShape(path, color, line: line);
  }

  // 夕空と川。線画では塗らず、形の輪郭だけで見せる。
  if (colored) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 256, 172),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          const Offset(0, 172),
          const [
            Color(0xff16224d),
            Color(0xff4b3f72),
            Color(0xffb45f78),
            Color(0xfff2a65a),
          ],
          const [0, 0.55, 0.82, 1],
        ),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 170, 256, 86),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 170),
          const Offset(0, 256),
          const [Color(0xff1d6f86), Color(0xff0d3557)],
        ),
    );
  }

  // 三日月。円から円を引いた形そのものを塗り、輪郭も同じ形に沿わせる。
  final moon = Path.combine(
    PathOperation.difference,
    Path()..addOval(const Rect.fromLTWH(32, 24, 42, 42)),
    Path()..addOval(const Rect.fromLTWH(45, 18, 38, 38)),
  );
  drawShape(moon, const Color(0xffffecaa));

  // 星。コマごとに大きさを少し変えて、瞬いているように見せる。
  void sparkle(Offset center, double radius) {
    final inner = radius * 0.24;
    drawShape(
      polygon([
        Offset(center.dx, center.dy - radius),
        Offset(center.dx + inner, center.dy - inner),
        Offset(center.dx + radius, center.dy),
        Offset(center.dx + inner, center.dy + inner),
        Offset(center.dx, center.dy + radius),
        Offset(center.dx - inner, center.dy + inner),
        Offset(center.dx - radius, center.dy),
        Offset(center.dx - inner, center.dy - inner),
      ]),
      const Color(0xfffff4be),
      line: thin,
    );
  }

  final twinkle = frameIndex.isEven ? 1.0 : 0.78;
  sparkle(const Offset(104, 38), 5.5 * twinkle);
  sparkle(const Offset(142, 27), 4.2 / twinkle);
  sparkle(const Offset(188, 47), 5.2 / twinkle);
  sparkle(const Offset(228, 29), 4.4 * twinkle);
  sparkle(const Offset(82, 72), 4.2 / twinkle);
  sparkle(const Offset(218, 82), 4.0 * twinkle);

  // 細い雲。空の明るさに合わせて、色付きでは半透明にする。
  void cloud(Rect rect) {
    final path = Path()
      ..moveTo(rect.left + 8, rect.bottom)
      ..quadraticBezierTo(
        rect.left,
        rect.top + 4,
        rect.left + rect.width * 0.28,
        rect.top + 5,
      )
      ..quadraticBezierTo(
        rect.left + rect.width * 0.45,
        rect.top - 3,
        rect.left + rect.width * 0.64,
        rect.top + 5,
      )
      ..quadraticBezierTo(rect.right, rect.top + 3, rect.right - 6, rect.bottom)
      ..close();
    if (colored) {
      canvas.drawPath(
        path,
        Paint()..color = const Color.fromRGBO(255, 226, 214, 0.42),
      );
    } else {
      canvas.drawPath(path, fill(paper));
      canvas.drawPath(path, thin);
    }
  }

  cloud(const Rect.fromLTWH(92, 76, 62, 15));
  cloud(const Rect.fromLTWH(188, 58, 58, 14));

  // 雪をかぶった山並みと、手前の針葉樹の丘。
  drawShape(
    polygon(const [
      Offset(0, 154),
      Offset(0, 108),
      Offset(42, 72),
      Offset(80, 114),
      Offset(106, 88),
      Offset(144, 134),
      Offset(172, 104),
      Offset(216, 142),
      Offset(256, 112),
      Offset(256, 154),
    ]),
    const Color(0xff54648a),
  );
  drawShape(
    polygon(const [
      Offset(31, 83),
      Offset(42, 72),
      Offset(55, 85),
      Offset(46, 85),
      Offset(40, 91),
      Offset(35, 86),
    ]),
    const Color(0xfff2f6ff),
    line: thin,
  );
  drawShape(
    polygon(const [
      Offset(95, 99),
      Offset(106, 88),
      Offset(118, 101),
      Offset(108, 101),
      Offset(102, 107),
      Offset(98, 102),
    ]),
    const Color(0xfff2f6ff),
    line: thin,
  );
  drawShape(
    polygon(const [
      Offset(0, 170),
      Offset(0, 140),
      Offset(54, 124),
      Offset(110, 148),
      Offset(168, 130),
      Offset(256, 150),
      Offset(256, 170),
    ]),
    const Color(0xff256b5e),
  );

  void pine(double x, double y, double scale) {
    drawShape(
      polygon([
        Offset(x, y - 30 * scale),
        Offset(x - 9 * scale, y - 12 * scale),
        Offset(x + 9 * scale, y - 12 * scale),
      ]),
      const Color(0xff185647),
      line: thin,
    );
    drawShape(
      polygon([
        Offset(x, y - 21 * scale),
        Offset(x - 12 * scale, y - 2 * scale),
        Offset(x + 12 * scale, y - 2 * scale),
      ]),
      const Color(0xff185647),
      line: thin,
    );
    canvas.drawLine(
      Offset(x, y - 2 * scale),
      Offset(x, y + 8 * scale),
      stroke(ink, 3),
    );
  }

  pine(17, 145, 0.8);
  pine(36, 153, 0.6);
  pine(226, 148, 0.8);
  pine(244, 156, 0.62);
  pine(206, 156, 0.52);

  // 川面の波と、月の光の反射。位相をコマごとにずらす。
  void wave(double y, double amplitude, double phase) {
    final path = Path()..moveTo(-4, y);
    for (var x = -4.0; x < 260; x += 16) {
      path.quadraticBezierTo(
        x + 8,
        y + math.sin((x + phase) / 17) * amplitude,
        x + 16,
        y + math.sin((x + 16 + phase) / 17) * amplitude,
      );
    }
    canvas.drawPath(path, stroke(const Color(0xff97dee8), 2));
  }

  wave(207, 2, frameIndex * 7);
  wave(224, 2.5, frameIndex * 7 + 9);
  wave(241, 2, frameIndex * 7 + 18);
  for (var i = 0; i < 4; i++) {
    final y = 184.0 + i * 15;
    final half = 15.0 - i * 2;
    canvas.drawLine(
      Offset(53 - half, y),
      Offset(53 + half, y),
      stroke(const Color(0xffffdf8e), 2.4),
    );
  }

  // 石橋。橋桁、アーチの上の石積み、橋脚を分けて描き、アーチの向こうに
  // 川が見える形にする。
  const stone = Color(0xff8a6a5c);
  const stoneDark = Color(0xff6f5348);
  drawRect(const Rect.fromLTWH(0, 164, 256, 12), stone);
  for (var x = 14.0; x < 256; x += 28) {
    canvas.drawLine(Offset(x, 164), Offset(x, 176), stroke(stoneDark, 1.4));
  }
  const pierLefts = [8.0, 64.0, 120.0, 176.0, 232.0];
  for (final left in pierLefts) {
    drawShape(
      polygon([
        Offset(left, 176),
        Offset(left + 16, 176),
        Offset(left + 18, 220),
        Offset(left - 2, 220),
      ]),
      stone,
    );
    canvas.drawLine(
      Offset(left - 1, 198),
      Offset(left + 17, 198),
      stroke(stoneDark, 1.4),
    );
  }
  for (var i = 0; i < 4; i++) {
    final left = pierLefts[i] + 16;
    final right = pierLefts[i + 1];
    final spandrel = Path()
      ..moveTo(left, 176)
      ..lineTo(right, 176)
      ..lineTo(right, 198)
      ..arcToPoint(
        Offset(left, 198),
        radius: const Radius.circular(20),
        clockwise: false,
      )
      ..close();
    drawShape(spandrel, stone);
    final arch = Path()
      ..moveTo(left, 198)
      ..arcToPoint(
        Offset(right, 198),
        radius: const Radius.circular(20),
        clockwise: true,
      );
    canvas.drawPath(arch, stroke(stoneDark, 4.5));
  }

  // 列車。4コマで橋の上を少しずつ進む。
  final trainOffset = const [-12.0, -4.0, 4.0, 12.0][frameIndex];
  Offset at(double x, double y) => Offset(x + trainOffset, y);
  Rect trainRect(double left, double top, double width, double height) =>
      Rect.fromLTWH(left + trainOffset, top, width, height);

  // 煙は機関車の後ろ（左）へ流れる。列車より先に描いて、車体の後ろに置く。
  final smoke = <(double, double, double)>[
    (188, 108, 7),
    (175, 94, 10),
    (158, 80, 13),
    (137, 65, 16),
  ];
  for (var i = 0; i < smoke.length; i++) {
    final (x, y, radius) = smoke[i];
    final drift = frameIndex * (i + 1) * 1.2;
    drawOval(
      Rect.fromCircle(
        center: Offset(x + trainOffset - drift, y - frameIndex * i),
        radius: radius,
      ),
      const Color.fromRGBO(245, 242, 238, 0.94),
      line: thin,
    );
  }

  // 前照灯の光。色付きでは半透明、線画では輪郭だけにする。
  final beam = polygon([
    at(214, 146),
    const Offset(256, 131),
    const Offset(256, 163),
  ]);
  if (colored) {
    canvas.drawPath(
      beam,
      Paint()..color = const Color.fromRGBO(255, 224, 130, 0.30),
    );
  } else {
    canvas.drawPath(beam, fill(paper));
    canvas.drawPath(beam, thin);
  }

  // 客車2両。窓明かりと側面の帯で、夜の列車らしく見せる。
  const carColors = [Color(0xff37748c), Color(0xff7e5296)];
  for (var i = 0; i < 2; i++) {
    final left = 30.0 + i * 60;
    drawRect(trainRect(left, 130, 52, 29), carColors[i], radius: 5);
    drawRect(
      trainRect(left + 3, 125, 46, 8),
      const Color(0xff2b2d42),
      radius: 4,
    );
    canvas.drawLine(
      at(left, 151),
      at(left + 52, 151),
      stroke(const Color(0xffffd678), 2),
    );
    for (var window = 0; window < 4; window++) {
      drawRect(
        trainRect(left + 7 + window * 11, 138, 8, 11),
        const Color(0xffffd678),
        radius: 2,
        line: thin,
      );
    }
  }

  // 機関車。運転室、ボイラー、煙突、蒸気ドーム、前照灯、排障器。
  drawRect(trainRect(146, 118, 28, 41), const Color(0xffb4403e), radius: 4);
  drawRect(
    trainRect(151, 125, 18, 16),
    const Color(0xffffe096),
    radius: 3,
    line: thin,
  );
  drawRect(trainRect(172, 134, 36, 25), const Color(0xffd95745), radius: 8);
  drawOval(trainRect(198, 134, 16, 25), const Color(0xffee7052));
  drawRect(trainRect(190, 121, 11, 16), const Color(0xff2b2d42));
  drawRect(trainRect(187, 117, 17, 7), const Color(0xff2b2d42), radius: 3);
  drawOval(trainRect(178, 126, 12, 12), const Color(0xffffb75c), line: thin);
  drawShape(
    polygon([at(208, 159), at(224, 159), at(208, 145)]),
    const Color(0xffffb75c),
  );
  drawOval(trainRect(205, 141, 11, 11), const Color(0xffffecaa), line: thin);
  canvas.drawLine(at(82, 151), at(90, 151), stroke(ink, 3));
  canvas.drawLine(at(142, 151), at(146, 151), stroke(ink, 3));

  // 車輪。スポークの角度をコマごとに変えて、回っていることを示す。
  for (final x in const [43.0, 69.0, 103.0, 129.0, 157.0, 183.0, 207.0]) {
    final center = at(x, 158);
    drawOval(
      Rect.fromCircle(center: center, radius: 8),
      const Color(0xff2b2d42),
    );
    final angle = frameIndex * 0.45;
    for (var spoke = 0; spoke < 2; spoke++) {
      final a = angle + spoke * math.pi / 2;
      canvas.drawLine(
        center + Offset(math.cos(a) * 6, math.sin(a) * 6),
        center - Offset(math.cos(a) * 6, math.sin(a) * 6),
        stroke(paper, 1.4),
      );
    }
    drawOval(Rect.fromCircle(center: center, radius: 2), paper, line: thin);
  }

  // 手前の岸と岩。橋の脚元を締めて、風景の奥行きを作る。
  drawShape(
    polygon(const [
      Offset(0, 256),
      Offset(0, 239),
      Offset(24, 232),
      Offset(48, 240),
      Offset(70, 248),
      Offset(88, 256),
    ]),
    const Color(0xff19484e),
  );
  drawShape(
    polygon(const [
      Offset(256, 256),
      Offset(256, 237),
      Offset(232, 231),
      Offset(208, 240),
      Offset(188, 248),
      Offset(172, 256),
    ]),
    const Color(0xff19484e),
  );
  pine(18, 238, 0.55);
  pine(238, 236, 0.55);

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
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final output = Directory('build/creation-moments-capture')
      ..createSync(recursive: true);
    final manifest = StringBuffer(
      'Creation moment captures for the v8 introduction video\n'
      'Screen: 720x1520 PNG (360x760 logical at 2x), phone layout\n'
      'Plus PC layout: 2560x1600 PNG (1280x800 logical at 2x, '
      'force_pc_mode=1), files suffixed -pc\n'
      'Moments: line/color/frames/play-0..play-3/timeline/'
      'project-detail/export\n'
      'project-detail: project detail screen with the export button '
      '(Key projectDetailExportButton, below the start-edit button) '
      'visible on screen; phone and PC\n'
      'Plus onion (canvas with onion skin on at frame 3, previous 2 and '
      'next 1 frames ghosted; phone and PC) and save (save tree with '
      'branching history; phone only); 161 PNGs total '
      '(84 phone + 77 PC)\n'
      'Play sequence: playing states at 4fps, one image per work frame '
      '(frame count 1/4..4/4), loop of 1 second\n'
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

    // 夜の列車の作品を1つ作る。fps 4×1秒でちょうど4コマ。コマごとに
    // 列車の位置、車輪、煙、川面の波を少しずつ変える。
    Future<String> createNightTrainProject(
      ProjectService projects, {
      required String name,
      required bool colored,
      bool transparentFill = false,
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
          () => _nightTrainPixels(
            size: 720,
            frameIndex: frameIndex,
            colored: colored,
            transparentFill: transparentFill,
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
      String moment, {
      required bool pc,
    }) async {
      expect(tester.takeException(), isNull, reason: '$languageSlug $moment');
      final render =
          boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await render.toImage(pixelRatio: 2.0);
        final encoded = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return encoded!.buffer.asUint8List();
      });
      final name = '$languageSlug-$moment${pc ? '-pc' : ''}.png';
      await tester.runAsync(
        () => File('${output.path}/$name').writeAsBytes(bytes!),
      );
      manifest.writeln('$name ${pc ? '2560x1600' : '720x1520'}');
    }

    Finder penTool() => find.descendant(
      of: find.byType(ToolbarWidget),
      matching: find.byTooltip(l10nOf().toolbarPenTooltip),
    );

    Finder transportButton(String tooltip) => find.descendant(
      of: find.byType(PlaybackTransportBar),
      matching: find.byTooltip(tooltip),
    );

    for (final pc in const [false, true]) {
      tester.view.physicalSize = pc
          ? const Size(2560, 1600)
          : const Size(720, 1520);
      tester.view.devicePixelRatio = 2.0;
      for (final language in _languages) {
        await tester.pumpWidget(const SizedBox.shrink());
        SharedPreferences.setMockInitialValues({
          'first_launch': false,
          'language': language.prefs,
          'force_pc_mode': pc ? 1 : 0,
          firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
          // オニオンスキンの枚数は品質レベルで決まる（lowは前後1枚）。
          // 保存値が無いと実行環境のCPUコア数で判定され、CIではlowに
          // なって前1枚しか透けなかった（所有者の指摘、2026-12-10）。
          // カスタムで前2枚・次1枚に固定し、他の値はlow相当のままにする。
          'quality_level': 'custom',
          'custom_saved': true,
          'custom_tilt': false,
          'custom_show_prev': true,
          'custom_show_next': true,
          'custom_onion_prev': 2,
          'custom_onion_next': 1,
          'custom_save_mode': 'slot',
          'custom_slot_count': 5,
        });
        final boundary = GlobalKey();
        appRouter.go('/');
        final providers = await tester.runAsync(buildAppProviders);
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MultiProvider(
              providers: providers!,
              child: const NiarimApp(),
            ),
          ),
        );
        await settle();
        final context = tester.element(find.byType(MaterialApp).first);
        final projects = context.read<ProjectService>();
        final lineId = await createNightTrainProject(
          projects,
          name: 'night-train-line',
          colored: false,
        );
        final colorId = await createNightTrainProject(
          projects,
          name: 'night-train-color',
          colored: true,
        );
        // オニオンスキン専用。線画の白塗りが前後コマのゴーストを隠すため、
        // 塗りを透明にした線だけの作品を別に用意する。line/frames場面は
        // 白塗りのまま（隠れた線が見えると絵がうるさくなるため）。
        final onionId = await createNightTrainProject(
          projects,
          name: 'night-train-onion',
          colored: false,
          transparentFill: true,
        );
        final l10n = l10nOf();

        // line（線を描いて）：線画の夜の列車のキャンバス。ペンを選んだ状態で、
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
        if (pc) {
          // PCでは色パネルが最初から右ドックに開いている。線画の場面では
          // 色見本を押して閉じ、色の場面との差を保つ（見本は開閉トグル）。
          expect(
            find.byKey(const Key('pcCanvasTopBar')),
            findsOneWidget,
            reason: '${language.slug} line-pc shows the PC command bar',
          );
          final swatch = find.byKey(const ValueKey('canvasColorSwatch'));
          await tester.ensureVisible(swatch);
          await settle();
          await tester.tap(swatch);
          await settle();
          expect(
            find.byType(ColorPickerPanel),
            findsNothing,
            reason: '${language.slug} line-pc closes the color dock',
          );
        }
        await capture(boundary, language.slug, 'line', pc: pc);

        // color（色を塗って）：色付きの夜の列車のキャンバス。色見本を押して色の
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
        await capture(boundary, language.slug, 'color', pc: pc);
        // 色パネルは閉じてから次へ。/canvas/:id へ go() しても CanvasScreen
        // の State は使い回される（router の CanvasScreen にキーが無い）ため、
        // 開いた色パネルが次の画面へ持ち越される。パネル（left:16・top:0・
        // bottom:16）とその下の透明バリアがコマ一覧を覆い、ドラッグが一覧の
        // ListView へ届かない。パネルの×で閉じる。
        if (pc) {
          // PCのドック表示には×が無い。色見本をもう一度押して閉じる。
          final swatch = find.byKey(const ValueKey('canvasColorSwatch'));
          await tester.ensureVisible(swatch);
          await settle();
          await tester.tap(swatch);
        } else {
          await tester.tap(
            find.descendant(
              of: find.byType(ColorPickerPanel),
              matching: find.byIcon(Icons.close),
            ),
          );
        }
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
        if (!pc) {
          await tester.drag(
            find.byType(FrameStripWidget),
            const Offset(-100, 0),
          );
          await settle();
        }
        // PC幅では4コマと「＋」セルが最初から全部見える。ドラッグすると
        // 現在コマが移ってしまうため、PCでは送らない。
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
        await capture(boundary, language.slug, 'frames', pc: pc);

        // onion：オニオンスキンを入れて、前後のコマが透けて見える
        // キャンバスを撮る（スマホ・PC両方。PVの「重ねて」場面用に
        // 2026-12-10にPC版も追加）。塗りが透明な専用作品で撮ることで、
        // 列車・木・橋など画面全体に前後の影が見える。3コマ目
        // （frameStripCell2）を現在地にすると、前2コマと次1コマが透ける。
        // 設定メニューからオニオンスキンのパネルを開いて入切を入れ、
        // パネルを閉じてから撮る。
        appRouter.go('/canvas/$onionId');
        await settle();
        expect(
          find.byType(CanvasArea),
          findsOneWidget,
          reason: '${language.slug} onion shows the canvas',
        );
        {
          // 作品ごとのオニオンスキン設定は既定値（前後3枚）から始まり、
          // 品質設定の同期は品質が変わったときだけ走る。保存値でカスタム
          // 前2枚・次1枚にしていても、この作品を開いただけでは反映され
          // ないため、設定値を入れ直して同期を起こす（実アプリの設定変更
          // と同じ経路）。
          tester.element(find.byType(CanvasArea)).read<PerformanceService>()
            ..setCustomOnionSkinPrev(2)
            ..setCustomOnionSkinNext(1);
          await settle();
          await tester.tap(find.byKey(const ValueKey('frameStripCell2')));
          await settle();
          await tester.tap(find.byIcon(Icons.settings).first);
          await settle();
          final onionItem = find.text(l10n.onionSkinTitle).last;
          await tester.scrollUntilVisible(
            onionItem,
            200,
            scrollable: find
                .ancestor(of: onionItem, matching: find.byType(Scrollable))
                .first,
          );
          await tester.tap(onionItem);
          await settle();
          expect(
            find.byType(OnionSkinPanel),
            findsOneWidget,
            reason: '${language.slug} onion opens the onion skin panel',
          );
          await tester.tap(
            find
                .descendant(
                  of: find.byType(OnionSkinPanel),
                  matching: find.byType(Switch),
                )
                .first,
          );
          await settle();
          expect(
            tester
                .widget<CanvasArea>(find.byType(CanvasArea))
                .onionSkinSettings
                .enabled,
            isTrue,
            reason: '${language.slug} onion skin is on',
          );
          if (pc) {
            // PCのドック表示には×が無い。設定メニューからもう一度
            // オニオンスキンを選んでパネルを閉じる（入切は保たれる）。
            await tester.tap(find.byIcon(Icons.settings).first);
            await settle();
            // パネルの題にも同じ文字があるため、メニュー項目
            // （ListTile）の中の文字に限る。
            final onionItemAgain = find.descendant(
              of: find.byType(ListTile),
              matching: find.text(l10n.onionSkinTitle),
            );
            await tester.scrollUntilVisible(
              onionItemAgain,
              200,
              scrollable: find
                  .ancestor(
                    of: onionItemAgain,
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
            await tester.tap(onionItemAgain);
            await settle();
          } else {
            await tester.tap(
              find.descendant(
                of: find.byType(OnionSkinPanel),
                matching: find.byIcon(Icons.close),
              ),
            );
            await settle();
          }
          expect(
            tester
                .widget<CanvasArea>(find.byType(CanvasArea))
                .onionSkinSettings
                .enabled,
            isTrue,
            reason: '${language.slug} onion skin stays on after panel close',
          );
          expect(
            find.byType(OnionSkinPanel),
            findsNothing,
            reason: '${language.slug} onion panel closes before capture',
          );
          // 前2コマ・次1コマが透ける設定になっていることを、撮る前に
          // 確かめる（品質判定で前1枚に戻ると所有者の指摘通りになる）。
          final onionSettings = tester
              .widget<CanvasArea>(find.byType(CanvasArea))
              .onionSkinSettings;
          expect(
            onionSettings.prevFrames,
            2,
            reason: '${language.slug} onion shows previous 2 frames',
          );
          expect(
            onionSettings.nextFrames,
            1,
            reason: '${language.slug} onion shows next 1 frame',
          );
          expect(
            onionSettings.showPrev,
            isTrue,
            reason: '${language.slug} onion shows previous frames',
          );
          expect(
            onionSettings.showNext,
            isTrue,
            reason: '${language.slug} onion shows next frames',
          );
          await capture(boundary, language.slug, 'onion', pc: pc);
        }

        // play（動かす。）：タイムライン画面で本物の再生を押し、再生中の
        // 画面を1コマ進むごとに4枚撮る（所有者の指摘、2026-12-08。
        // 静止画ではなく、再生ボタン押した後の動いている映像にしたい）。
        // 作品は4fps・4コマ・1秒ループで、再生タイマーは250msごとに
        // 1コマ進める。プレビュー・フレーム数・秒数・シークバーはすべて
        // コマ単位で切り替わるため、再生中の画面は4状態の繰り返しに
        // なる。PV側はこの連番を4fpsで送り、場面の尺だけループさせる。
        // 色を塗った後の絵が出るよう、色付きのプロジェクトで開く
        // （線画のままだと色塗りの場面とつながらない）。
        appRouter.go('/timeline/$colorId');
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
        // 押した直後（1コマ目）。最初のタイマー（250ms）が来る前に撮る。
        // 240ms置くのは、ボタンの波紋が収まってから撮るため。
        await tester.pump(const Duration(milliseconds: 240));
        for (var step = 0; step < 4; step++) {
          expect(
            transportButton(l10n.commonPause),
            findsOneWidget,
            reason: '${language.slug} play-$step is playing',
          );
          final counter = find.byKey(const Key('timelinePreviewFrameCount'));
          expect(
            tester.widget<Text>(counter).data,
            '${step + 1}/4',
            reason: '${language.slug} play-$step shows frame ${step + 1}',
          );
          await capture(boundary, language.slug, 'play-$step', pc: pc);
          if (step < 3) {
            // 1コマ分（250ms）進める。プレビューの絵の用意が間に合うよう
            // 実時間でも少し待ち、偽の時計は進めずに描き直す。
            await tester.pump(const Duration(milliseconds: 250));
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 65)),
            );
            await tester.pump();
          }
        }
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
        await capture(boundary, language.slug, 'timeline', pc: pc);

        // project-detail（書き出し入口）：色付きプロジェクトの詳細画面。
        // 「編集開始」の下に2026-12-10追加された書き出しボタン
        // （projectDetailExportButton）が画面内に見える状態で撮る。
        // PV差し替え用にスマホ・PC両方で撮る。
        appRouter.go('/project/$colorId');
        await settle();
        expect(
          find.byType(ProjectDetailScreen),
          findsOneWidget,
          reason: '${language.slug} project-detail shows the detail screen',
        );
        final detailExportButton = find.byKey(
          const Key('projectDetailExportButton'),
        );
        expect(
          detailExportButton,
          findsOneWidget,
          reason: '${language.slug} project-detail shows the export button',
        );
        expect(
          find.descendant(
            of: detailExportButton,
            matching: find.text(l10n.timelineExportMenuItem),
          ),
          findsOneWidget,
          reason: '${language.slug} project-detail export button is labelled',
        );
        // ボタンが画面外なら見える所まで送る。最初から見えているときは
        // 送らない（プレビューと「編集開始」が画面内に残る構図を保つ）。
        final logicalHeight =
            tester.view.physicalSize.height / tester.view.devicePixelRatio;
        var detailExportRect = tester.getRect(detailExportButton);
        if (detailExportRect.top < 0 ||
            detailExportRect.bottom > logicalHeight) {
          await tester.ensureVisible(detailExportButton);
          await settle();
          detailExportRect = tester.getRect(detailExportButton);
        }
        expect(
          detailExportRect.top,
          greaterThanOrEqualTo(0),
          reason: '${language.slug} project-detail export button top visible',
        );
        expect(
          detailExportRect.bottom,
          lessThanOrEqualTo(logicalHeight),
          reason:
              '${language.slug} project-detail export button bottom visible',
        );
        await capture(boundary, language.slug, 'project-detail', pc: pc);

        // export（MP4・GIFで書き出し）：書き出し画面。プリセット・形式
        // 4種・書き出しボタンが見える状態。タイムラインと同じ色付きの
        // プロジェクトで開く。
        appRouter.go('/export/$colorId');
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
        await capture(boundary, language.slug, 'export', pc: pc);

        // save（ストア紹介画像用）：枝分かれした履歴が見えるセーブツリー
        // 画面を撮る（スマホのみ）。色付きプロジェクトに、ルートから
        // 2方向へ枝分かれする保存を実サービスで作ってから開く。
        if (!pc) {
          final saves = context.read<SaveTreeService>();
          saves.setTreeMode(true);
          final project = projects.projects.firstWhere((p) => p.id == colorId);
          final scenes = projects.scenesOf(colorId);
          final tileManager = projects.tileManagerOf(colorId);
          Future<String> saveNode(String? parentId, String comment) async {
            final node = await tester.runAsync(
              () => saves.saveAsChild(
                projectId: colorId,
                project: project,
                scenes: scenes,
                tileManager: tileManager,
                parentId: parentId,
                comment: comment,
              ),
            );
            return node!.id;
          }

          final rootId = await saveNode(null, 'Ver. 1');
          final branchAId = await saveNode(rootId, 'Ver. 2');
          await saveNode(rootId, 'Ver. 2 (alt)');
          await saveNode(branchAId, 'Ver. 3');
          appRouter.go('/save-tree/$colorId');
          await settle();
          expect(
            find.byType(SaveTreeScreen),
            findsOneWidget,
            reason: '${language.slug} save shows the save tree screen',
          );
          expect(
            find.textContaining('Ver.'),
            findsWidgets,
            reason: '${language.slug} save shows the branching history',
          );
          await capture(boundary, language.slug, 'save', pc: pc);
        }

        debugPrint(
          'CREATION_MOMENTS_CAPTURE ${language.slug}${pc ? '-pc' : ''} done',
        );
      }
    }

    File('${output.path}/manifest.txt').writeAsStringSync(manifest.toString());
    expect(tester.takeException(), isNull);
    debugPrint('CREATION_MOMENTS_CAPTURE_PASS');
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 30)));
}
