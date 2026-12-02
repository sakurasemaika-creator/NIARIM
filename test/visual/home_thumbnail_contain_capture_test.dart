// ホームの一覧の表紙は、表紙の枠の中に絵の全体を出す（所有者の判断、
// 2026-12-02「縦に切り抜かれる件は、そのサムネイルを表示する範囲内に
// サムネイルとなる画像の全体が表示されるようにしてください。」）。
//
// 作品一覧（書き出した作品・作品のフォルダ）・プロジェクト（作品・
// フォルダ）・共有（受け取った作品）・ゴミ箱（作品）の詳細の行とタイルで、
// 横長（1920×1080、左から1〜8の色の帯）と縦長（1080×1920、上から1〜8の
// 帯）の絵が切れずに出ることを確かめ、412×915（倍率2）で撮る。
//
// THUMB_TAG=before で直す前の画面を撮る（確かめはしない）。after（既定）の
// ときは、同じ名前のbeforeの画像があれば左右に並べた比べの画像も書く。
// 出力は build/thumb-contain-20261202/。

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
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/home/widgets/exported_work_card.dart';
import 'package:niarim/screens/home/widgets/project_list_widget.dart';
import 'package:niarim/services/export_storage.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/work_folder_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';
import '../helpers/project_storage.dart';

final _out = Directory('build/thumb-contain-20261202');
final _tag = Platform.environment['THUMB_TAG'] ?? 'after';
final _checks = _tag != 'before';
const _phone = Size(412, 915);
const double _ratio = 2;

const _bandColours = [
  [229, 57, 53],
  [251, 140, 0],
  [253, 216, 53],
  [67, 160, 71],
  [0, 172, 193],
  [30, 136, 229],
  [94, 53, 177],
  [216, 27, 96],
];

/// [width]×[height]: eight coloured bands numbered 1–8 (from the left, or
/// from the top when [across] is false). With [clearEven] the even bands
/// are transparent (the paper shows through them).
img.Image _bands(
  int width,
  int height, {
  bool across = true,
  bool clearEven = false,
}) {
  const darkInk = {2, 3};
  final image = img.Image(width: width, height: height, numChannels: 4);
  final band = (across ? width : height) / 8;
  for (var b = 0; b < 8; b++) {
    final c = _bandColours[b];
    final from = (b * band).round();
    final to = ((b + 1) * band).round() - 1;
    final colour = clearEven && b.isOdd
        ? img.ColorRgba8(0, 0, 0, 0)
        : img.ColorRgba8(c[0], c[1], c[2], 255);
    img.fillRect(
      image,
      x1: across ? from : 0,
      y1: across ? 0 : from,
      x2: across ? to : width - 1,
      y2: across ? height - 1 : to,
      color: colour,
    );
    if (clearEven && b.isOdd) continue;
    // Small pictures (a work's thumbnail) get the small font.
    final cell = math.min(band, (across ? height : width).toDouble());
    final small = cell < 48;
    final glyph = img.Image(
      width: small ? 10 : 34,
      height: small ? 16 : 50,
      numChannels: 4,
    );
    img.drawString(
      glyph,
      '${b + 1}',
      font: small ? img.arial14 : img.arial48,
      x: small ? 1 : 4,
      y: 0,
      color: darkInk.contains(b)
          ? img.ColorRgba8(20, 20, 20, 255)
          : img.ColorRgba8(255, 255, 255, 255),
    );
    final factor = small ? 1 : math.max(1, (cell * 0.8 / 50).floor());
    final big = img.copyResize(
      glyph,
      width: glyph.width * factor,
      height: glyph.height * factor,
      interpolation: img.Interpolation.nearest,
    );
    final centre = (from + to) / 2;
    img.compositeImage(
      image,
      big,
      dstX: across
          ? (centre - big.width / 2).round()
          : (width - big.width) ~/ 2,
      dstY: across
          ? (height - big.height) ~/ 2
          : (centre - big.height / 2).round(),
    );
  }
  return image;
}

void _setView(WidgetTester tester) {
  tester.view.devicePixelRatio = _ratio;
  tester.view.physicalSize = _phone * _ratio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

bool _imagesDrawn() => find
    .byType(RawImage)
    .evaluate()
    .every((e) => (e.widget as RawImage).image != null);

/// Pumps frames and lets the real event loop run until every picture on
/// screen is decoded.
Future<void> _settle(WidgetTester tester, [int rounds = 6]) async {
  for (var i = 0; i < rounds || (!_imagesDrawn() && i < 60); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<GlobalKey> _boot(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({
    'first_launch': false,
    'language': 'ja',
    'force_pc_mode': 0,
    firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
  });
  _setView(tester);
  await loadAppFonts(tester);
  ExportStorage.invalidate();
  appRouter.go('/home');
  final providers = (await tester.runAsync(buildAppProviders))!;
  final root = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: root,
      child: MultiProvider(providers: providers, child: const NiarimApp()),
    ),
  );
  await _settle(tester);
  return root;
}

T _read<T>(WidgetTester tester) =>
    tester.element(find.byType(HomeScreen)).read<T>();

Future<img.Image> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.pump();
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }))!;
  final file = File('${_out.path}/${name}_$_tag.png');
  file.writeAsBytesSync(bytes);
  debugPrint('THUMB shot ${file.absolute.path}');
  final shot = img.decodePng(bytes)!;
  if (_tag != 'before') {
    final before = File('${_out.path}/${name}_before.png');
    if (before.existsSync()) {
      _writeComparison(img.decodePng(before.readAsBytesSync())!, shot, name);
    }
  }
  return shot;
}

/// Before | after, side by side with a label over each.
void _writeComparison(img.Image before, img.Image after, String name) {
  const gap = 24;
  const label = 64;
  final out = img.Image(
    width: before.width + gap + after.width,
    height: math.max(before.height, after.height) + label,
  );
  img.fill(out, color: img.ColorRgb8(40, 40, 40));
  img.compositeImage(out, before, dstX: 0, dstY: label);
  img.compositeImage(out, after, dstX: before.width + gap, dstY: label);
  for (final (text, x) in [
    ('BEFORE', 16),
    ('AFTER', before.width + gap + 16),
  ]) {
    img.drawString(
      out,
      text,
      font: img.arial48,
      x: x,
      y: 6,
      color: img.ColorRgb8(255, 255, 255),
    );
  }
  final file = File('${_out.path}/${name}_compare.png');
  file.writeAsBytesSync(img.encodePng(out));
  debugPrint('THUMB compare ${file.absolute.path}');
}

Future<void> _chooseViewMode(WidgetTester tester, ProjectViewMode mode) async {
  Finder item(ProjectViewMode value) => find.byWidgetPredicate(
    (w) => w is PopupMenuItem<ProjectViewMode> && w.value == value,
  );
  for (var round = 0; round < 2; round++) {
    await tester.tap(find.byType(ProjectViewModeMenu));
    await _settle(tester, 4);
    if (item(mode).evaluate().isNotEmpty) {
      await tester.tap(item(mode).first);
      await _settle(tester, 6);
      return;
    }
    await tester.tap(
      find
          .byWidgetPredicate(
            (w) =>
                w is PopupMenuItem<ProjectViewMode> &&
                w.value?.isDetail == mode.isDetail,
          )
          .first,
    );
    await _settle(tester, 6);
  }
  throw StateError('could not choose $mode');
}

Future<void> _showTab(WidgetTester tester, int tab) async {
  await tester.tap(find.byKey(ValueKey('home_tab_$tab')));
  await _settle(tester, 10);
}

/// Every picture under [scope] is drawn whole: the part of the image the
/// box shows is the entire image, and it lies inside its box.
void _expectWholePictures(
  WidgetTester tester,
  Finder scope,
  String where, {
  int atLeast = 1,
}) {
  final pictures = find.descendant(of: scope, matching: find.byType(RawImage));
  var checked = 0;
  for (final element in pictures.evaluate()) {
    final render = element.renderObject! as RenderImage;
    final image = render.image;
    if (image == null || !render.hasSize) continue;
    final natural = Size(
      image.width / render.scale,
      image.height / render.scale,
    );
    final fitted = applyBoxFit(
      render.fit ?? BoxFit.scaleDown,
      natural,
      render.size,
    );
    expect(
      fitted.source.width,
      closeTo(natural.width, 0.5),
      reason: '$where: only part of the width is shown',
    );
    expect(
      fitted.source.height,
      closeTo(natural.height, 0.5),
      reason: '$where: only part of the height is shown',
    );
    expect(
      fitted.destination.width,
      lessThanOrEqualTo(render.size.width + 0.01),
      reason: '$where: wider than its box',
    );
    expect(
      fitted.destination.height,
      lessThanOrEqualTo(render.size.height + 0.01),
      reason: '$where: taller than its box',
    );
    checked++;
  }
  expect(checked, greaterThanOrEqualTo(atLeast), reason: '$where: pictures');
}

/// How many pixels of [shot] inside [box] (logical) are each band's colour.
List<int> _bandPixels(img.Image shot, Rect box) {
  final counts = List<int>.filled(8, 0);
  final left = (box.left * _ratio).round();
  final top = (box.top * _ratio).round();
  final right = (box.right * _ratio).round();
  final bottom = (box.bottom * _ratio).round();
  for (var y = math.max(0, top); y < math.min(shot.height, bottom); y++) {
    for (var x = math.max(0, left); x < math.min(shot.width, right); x++) {
      final p = shot.getPixel(x, y);
      for (var b = 0; b < 8; b++) {
        final c = _bandColours[b];
        if ((p.r - c[0]).abs() <= 14 &&
            (p.g - c[1]).abs() <= 14 &&
            (p.b - c[2]).abs() <= 14) {
          counts[b]++;
          break;
        }
      }
    }
  }
  return counts;
}

void _expectAllBands(img.Image shot, Rect box, String where) {
  final counts = _bandPixels(shot, box);
  debugPrint('THUMB $where bands $counts in $box');
  for (var b = 0; b < 8; b++) {
    expect(
      counts[b],
      greaterThan(20),
      reason: '$where: band ${b + 1} is not visible ($counts)',
    );
  }
}

Finder _workCard(String name) => find.ancestor(
  of: find.byWidgetPredicate(
    (w) => w is Text && w.semanticsLabel == name,
    skipOffstage: false,
  ),
  matching: find.byType(ExportedWorkCard),
);

Finder _workThumb(String name) => find.descendant(
  of: _workCard(name),
  matching: find.byKey(const Key('exportedWorkThumbnailArea')),
);

/// A text that reads [name] (also when drawn with joiners or break marks).
Finder _named(String name) {
  String plain(String text) => text.replaceAll(RegExp('[\u200B\u2060]'), '');
  return find.byWidgetPredicate((w) {
    if (w is Text) {
      return plain(w.data ?? w.textSpan?.toPlainText() ?? '') == name ||
          w.semanticsLabel == name;
    }
    if (w is RichText) return plain(w.text.toPlainText()) == name;
    return false;
  });
}

const _wideFile = '横長の絵_1920x1080.png';
const _tallFile = '縦長の絵_1080x1920.png';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();
  setUpAll(() => _out.createSync(recursive: true));

  testWidgets('works tab: exported pictures and a work folder', (tester) async {
    debugDisableShadows = false;
    try {
      final root = await _boot(tester);
      final folders = _read<WorkFolderService>(tester);
      await tester.runAsync(() async {
        final dir = await ExportStorage.createManagedDirectory();
        File(
          '${dir.path}/$_wideFile',
        ).writeAsBytesSync(img.encodePng(_bands(1920, 1080)));
        File(
          '${dir.path}/$_tallFile',
        ).writeAsBytesSync(img.encodePng(_bands(1080, 1920, across: false)));
        File(
          '${dir.path}/フォルダの絵.png',
        ).writeAsBytesSync(img.encodePng(_bands(1920, 1080)));
        final folder = await folders.createFolder('横長の絵のフォルダ');
        await folders.moveFileToFolder('フォルダの絵.png', folder.id);
        ExportStorage.invalidate();
        await ExportEngine.listExportedFiles(forceRefresh: true);
      });
      await _showTab(tester, 1);
      expect(find.byType(ExportedWorkCard), findsWidgets);

      for (final mode in const [
        ProjectViewMode.small,
        ProjectViewMode.medium,
        ProjectViewMode.large,
        ProjectViewMode.detail,
        ProjectViewMode.detailSmall,
        ProjectViewMode.detailLarge,
      ]) {
        await _chooseViewMode(tester, mode);
        await _settle(tester, 10);
        final shot = await _shot(tester, root, 'works_${mode.name}');
        if (!_checks) continue;
        for (final name in const [_wideFile, _tallFile]) {
          final thumb = _workThumb(name);
          if (thumb.evaluate().isEmpty) continue;
          _expectWholePictures(tester, thumb, 'works ${mode.name} $name');
        }
        final wide = _workThumb(_wideFile);
        expect(wide, findsOneWidget, reason: 'works ${mode.name}');
        _expectAllBands(shot, tester.getRect(wide), 'works ${mode.name}');
        // The folder's cover in the folder symbol.
        final folder = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('folderCover_'),
        );
        if (folder.evaluate().isNotEmpty) {
          _expectWholePictures(tester, folder, 'works ${mode.name} folder');
        }
      }
      expect(tester.takeException(), isNull);
    } finally {
      debugDisableShadows = true;
    }
  }, timeout: const Timeout(Duration(minutes: 8)));

  testWidgets('projects, shared and trash tabs', (tester) async {
    debugDisableShadows = false;
    try {
      final root = await _boot(tester);
      final projects = _read<ProjectService>(tester);
      final wideThumb = img.encodePng(_bands(200, 113));
      final tallThumb = img.encodePng(_bands(113, 200, across: false));
      final clearThumb = img.encodePng(_bands(200, 113, clearEven: true));
      await tester.runAsync(() async {
        Future<String> make(
          String name, {
          int paper = 0xFFFFFFFF,
          bool tall = false,
          Uint8List? thumbnail,
        }) async {
          final project = await projects.createProject(
            name: name,
            fps: 12,
            durationSeconds: 1,
            backgroundColor: paper,
            exportWidth: tall ? 1080 : 1920,
            exportHeight: tall ? 1920 : 1080,
          );
          if (thumbnail != null) {
            await projects.setProjectThumbnail(
              project.id,
              mode: 'custom',
              customBytes: thumbnail,
            );
          }
          return project.id;
        }

        final folder = await projects.createFolder('横長の作品のフォルダ');
        final inFolder = await make('フォルダの中の作品', thumbnail: wideThumb);
        await projects.moveToFolder(inFolder, folder.id);
        await make('絵のない作品');
        await make('ベージュの用紙の作品', paper: 0xFFF3EAD6, thumbnail: clearThumb);
        await make('透明な用紙の作品', paper: 0x00000000, thumbnail: clearThumb);
        await make('縦長の作品', tall: true, thumbnail: tallThumb);
        final wide = await make('横長の作品', thumbnail: wideThumb);

        // 共有：受け取った作品。
        final source = projects.projects.firstWhere((p) => p.id == wide);
        final saved = await projects.createOutgoingShare(project: source);
        final data = await NiaproSerializer.loadShare(saved.path);
        final received = await projects.importSharedProject(data);
        await projects.setProjectThumbnail(
          received.id,
          mode: 'custom',
          customBytes: wideThumb,
        );
        final receivedTall = await projects.importSharedProject(
          await NiaproSerializer.loadShare(saved.path),
        );
        await projects.setProjectThumbnail(
          receivedTall.id,
          mode: 'custom',
          customBytes: tallThumb,
        );

        // ゴミ箱：絵のある作品。
        final gone = await make('ゴミ箱の横長の作品', thumbnail: wideThumb);
        await projects.deleteProject(gone);
        final goneTall = await make(
          'ゴミ箱の縦長の作品',
          tall: true,
          thumbnail: tallThumb,
        );
        await projects.deleteProject(goneTall);
      });
      await _settle(tester, 10);

      Finder rowOf(String name) => find
          .ancestor(
            of: _named(name),
            matching: find.byWidgetPredicate((w) => w is ListTile || w is Card),
          )
          .first;

      for (final mode in const [
        ProjectViewMode.small,
        ProjectViewMode.medium,
        ProjectViewMode.large,
        ProjectViewMode.detail,
        ProjectViewMode.detailSmall,
        ProjectViewMode.detailLarge,
      ]) {
        await _chooseViewMode(tester, mode);
        await _settle(tester, 10);
        final shot = await _shot(tester, root, 'projects_${mode.name}');
        if (!_checks) continue;
        final list = find.byType(ProjectListWidget);
        _expectWholePictures(tester, list, 'projects ${mode.name}', atLeast: 2);
        final wide = rowOf('横長の作品');
        final pictures = find.descendant(
          of: wide,
          matching: find.byType(RawImage),
        );
        _expectAllBands(
          shot,
          tester.getRect(pictures.first),
          'projects ${mode.name}',
        );
      }

      await _showTab(tester, 2);
      for (final mode in const [
        ProjectViewMode.small,
        ProjectViewMode.detail,
      ]) {
        await _chooseViewMode(tester, mode);
        await _settle(tester, 10);
        final shot = await _shot(tester, root, 'shared_${mode.name}');
        if (!_checks) continue;
        final scope = find.byType(HomeScreen);
        _expectWholePictures(tester, scope, 'shared ${mode.name}', atLeast: 2);
        final pictures = find.descendant(
          of: rowOf('横長の作品'),
          matching: find.byType(RawImage),
        );
        _expectAllBands(
          shot,
          tester.getRect(pictures.first),
          'shared ${mode.name}',
        );
      }

      await _showTab(tester, 3);
      await _settle(tester, 10);
      final shot = await _shot(tester, root, 'trash');
      if (_checks) {
        _expectWholePictures(
          tester,
          find.byType(HomeScreen),
          'trash',
          atLeast: 2,
        );
        final pictures = find.descendant(
          of: rowOf('ゴミ箱の横長の作品'),
          matching: find.byType(RawImage),
        );
        _expectAllBands(shot, tester.getRect(pictures.first), 'trash');
      }
      expect(tester.takeException(), isNull);
    } finally {
      debugDisableShadows = true;
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
