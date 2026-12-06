// The website's auto fill screens, taken in the real app (not part of the
// test suite):
//
//   project-detail.png    the line-art work's screen, with its Share button
//                         (share-button.txt: the button's bottom in pixels)
//   autofill-settings.png the auto fill preset with its parts' colours
//   autofill-before.png   the phone canvas before auto fill
//   autofill-result.png   the same canvas after the app's auto fill
//
// The character is the one of the website's auto fill pictures: one auto
// fill line art layer per part (skin, clothes and hair in ink; the shadows
// and the highlight in blue, red and magenta lines), each assigned to a part
// of the preset, and the finished line art on a normal layer on top. The
// fill runs through the app's own runAutofillForLayer, as the layer panel
// does.
//
// Run with: CAP_LANG=fr flutter test tool/site_captures/autofill_capture_test.dart
// The PNGs go to CAP_OUT (default build/site-captures/autofill/<lang>).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/autofill_batch_runner.dart';
import 'package:niarim/engine/autofill_engine.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers/first_use_tooltips.dart';
import '../../test/helpers/load_app_fonts.dart';
import 'capture_support.dart';

/// The words of the work in each language: the preset's name, the work's
/// name and the eight parts (skin, skin shadow, hair, hair shadow, hair
/// highlight, top, top shadow, top second shadow).
const _words = <String, ({String preset, String work, List<String> parts})>{
  'ja': (
    preset: 'ハル',
    work: 'ハル（線画）',
    parts: ['肌', '肌の影', '髪', '髪の影', '髪のハイライト', '服', '服の影', '服の二号影'],
  ),
  'en': (
    preset: 'Haru',
    work: 'Haru (line art)',
    parts: [
      'Skin',
      'Skin shadow 1',
      'Hair',
      'Hair shadow 1',
      'Hair highlight',
      'Top',
      'Top shadow 1',
      'Top shadow 2',
    ],
  ),
  'es': (
    preset: 'Haru',
    work: 'Haru (dibujo)',
    parts: [
      'Piel',
      'Piel – sombra 1',
      'Pelo',
      'Pelo – sombra 1',
      'Pelo – brillo',
      'Parte superior',
      'Parte superior – sombra 1',
      'Parte superior – sombra 2',
    ],
  ),
  'fr': (
    preset: 'Haru',
    work: 'Haru (trait)',
    parts: [
      'Peau',
      'Peau – ombre 1',
      'Cheveux',
      'Cheveux – ombre 1',
      'Cheveux – reflet',
      'Haut',
      'Haut – ombre 1',
      'Haut – ombre 2',
    ],
  ),
  'ko': (
    preset: '하루',
    work: '하루(선화)',
    parts: [
      '피부',
      '피부 그림자 1',
      '머리카락',
      '머리카락 그림자 1',
      '머리카락 하이라이트',
      '상의',
      '상의 그림자 1',
      '상의 그림자 2',
    ],
  ),
  'zh': (
    preset: '小春',
    work: '小春（线稿）',
    parts: ['皮肤', '皮肤阴影1', '头发', '头发阴影1', '头发高光', '上衣', '上衣阴影1', '上衣阴影2'],
  ),
  'zh_Hant': (
    preset: '小春',
    work: '小春（線稿）',
    parts: ['皮膚', '皮膚陰影1', '頭髮', '頭髮陰影1', '頭髮高光', '上衣', '上衣陰影1', '上衣陰影2'],
  ),
};

class _ScreenshotPremiumService extends PremiumService {
  @override
  bool get isPremium => true;
}

// ---- The character: 512×512, drawn at twice the coordinates below. ----
typedef _Pt = (double, double);
const _ink = 0xFF242739;
const _k = 2.0;
const _size = 512;
const _hx = 115.0, _hy = 93.0, _hr = 60.0, _collarY = 145.0;

List<_Pt> _quad(_Pt a, _Pt c, _Pt b, {int n = 32}) => [
  for (var i = 0; i <= n; i++)
    (
      (1 - i / n) * (1 - i / n) * a.$1 +
          2 * (1 - i / n) * (i / n) * c.$1 +
          (i / n) * (i / n) * b.$1,
      (1 - i / n) * (1 - i / n) * a.$2 +
          2 * (1 - i / n) * (i / n) * c.$2 +
          (i / n) * (i / n) * b.$2,
    ),
];

List<_Pt> _arc(double cx, double cy, double r, double from, double to) {
  final n = math.max(8, ((to - from).abs() * r / 2).ceil());
  return [
    for (var i = 0; i <= n; i++)
      (
        cx + r * math.cos(from + (to - from) * i / n),
        cy + r * math.sin(from + (to - from) * i / n),
      ),
  ];
}

double _angleAt(double x, double y) => math.atan2(y - _hy, x - _hx);
List<_Pt> _s(List<_Pt> l) => [for (final (x, y) in l) (x * _k, y * _k)];
_Pt _onHead(double angle, [double inset = 0]) => (
  _hx + (_hr - inset) * math.cos(angle),
  _hy + (_hr - inset) * math.sin(angle),
);

final _hairOutline = <_Pt>[
  ..._quad((55, 95), (48, 20), (115, 27)),
  ..._quad((115, 27), (186, 20), (178, 98)).skip(1),
];
const _bangs = <_Pt>[(178, 98), (145, 66), (114, 86), (94, 63), (55, 95)];
final _hairClosed = <_Pt>[..._hairOutline, ..._bangs.skip(1)];
final _collarA = math.asin((_collarY - _hy) / _hr);
final _faceRight = _arc(_hx, _hy, _hr, _angleAt(175.2, 98), _collarA);
final _faceLeft = _arc(_hx, _hy, _hr, math.pi - _collarA, math.pi + 0.035);
final _collar = <_Pt>[
  (_hx - _hr * math.cos(_collarA), _collarY),
  (_hx + _hr * math.cos(_collarA), _collarY),
];
final _shirt = <_Pt>[
  (64, 145),
  (165, 145),
  (194, 217),
  ..._quad((194, 217), (115, 240), (35, 217)).skip(1),
  (64, 145),
];
final _smile = _arc(115.5, 122, 13.5, .2, 2.9);
const _eyes = <(double, double, double)>[(91, 104, 4.2), (141, 104, 4.2)];

// Shadow and highlight shapes (closed); the light comes from the upper left.
List<_Pt> _skinShadow() {
  final low = [
    _onHead(math.pi - 0.30, 0.5),
    (94.0, 75.0),
    (114.0, 98.0),
    (145.0, 78.0),
    _onHead(0.27, 0.5),
  ];
  return [
    ..._bangs.reversed,
    ..._arc(_hx, _hy, _hr - 0.5, _angleAt(178, 98), 0.27),
    ...low.reversed,
    ..._arc(_hx, _hy, _hr - 0.5, math.pi - 0.30, _angleAt(55, 95)),
  ];
}

final _hairRight = _quad((115, 27), (186, 20), (178, 98));
final _hairShadow = <_Pt>[
  ..._hairRight.skip(14),
  (160.0, 81.6),
  ..._quad((160, 81.6), (158, 50), (150, 30)).skip(1),
  _hairRight[14],
];
final _hairHighlight = <_Pt>[
  ..._quad((66, 58), (92, 36), (126, 38)),
  ..._quad((126, 38), (96, 47), (66, 58)).skip(1),
];
final _hemRight = _quad((194, 217), (115, 240), (
  35,
  217,
), n: 64).takeWhile((p) => p.$1 >= 150).toList();
final _shirtShadow = <_Pt>[
  (140, 145),
  ..._quad((140, 145), (152, 190), _hemRight.last).skip(1),
  ..._hemRight.reversed.skip(1),
  (165, 145),
  (140, 145),
];
final _shirtDeep = <_Pt>[
  (92, 145),
  ..._quad((92, 145), (115, 172), (138, 145)).skip(1),
  (92, 145),
];

/// Strokes drawn like the canvas pen: anti-aliased, round ends and joins.
/// Returns premultiplied RGBA, as the layers hold it.
Future<Uint8List> _pen(
  List<List<_Pt>> lines,
  double width, {
  int color = _ink,
  List<(double, double, double)> dots = const [],
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()
    ..color = ui.Color(color)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = ui.StrokeJoin.round
    ..strokeCap = ui.StrokeCap.round
    ..isAntiAlias = true;
  for (final line in lines) {
    final path = ui.Path()..moveTo(line.first.$1, line.first.$2);
    for (final (x, y) in line.skip(1)) {
      path.lineTo(x, y);
    }
    canvas.drawPath(path, paint);
  }
  for (final (x, y, r) in dots) {
    canvas.drawCircle(
      ui.Offset(x * _k, y * _k),
      r * _k,
      ui.Paint()..color = ui.Color(color),
    );
  }
  final image = await recorder.endRecording().toImage(_size, _size);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return Uint8List.fromList(data!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lang = captureLanguage();
  final words = _words[lang]!;
  final out = captureOutput('autofill', lang);

  testWidgets('auto fill screens ($lang)', (tester) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': lang,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    FilePicker.platform = NoFilePicker();
    usePrivateFolders();
    useWindow(tester, 360, 720);
    final shadows = debugDisableShadows;
    debugDisableShadows = false;
    await loadAppFonts(tester);
    appRouter.go('/');
    final providers = (await tester.runAsync(buildAppProviders))!;
    final premium = _ScreenshotPremiumService();
    addTearDown(premium.dispose);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MultiProvider(
          providers: [
            for (final provider in providers)
              if (provider is ChangeNotifierProvider<PremiumService>)
                ChangeNotifierProvider<PremiumService>.value(value: premium)
              else
                provider,
          ],
          child: const NiarimApp(),
        ),
      ),
    );
    await settleReal(tester);
    final ctx = tester.element(find.byType(MaterialApp).first);
    const ratio = 2.0;

    Future<void> capture(
      String name, {
      int rounds = 14,
      double imageRatio = ratio,
    }) async {
      await settleReal(tester, rounds: rounds);
      expectNoException(tester, name);
      final png = await boundaryPng(tester, boundary, ratio: imageRatio);
      await writeCapture(tester, File('${out.path}/$name.png'), png);
      debugPrint('captured $lang $name');
    }

    // The preset: base parts keep ink lines; the shadows' and highlight's
    // lines take their fill's colour (線画色「塗り色と同じ」).
    AutofillPart part(String id, int index, int colour, {bool same = false}) =>
        AutofillPart(
          id: 'web_$id',
          name: words.parts[index],
          nameCustomized: true,
          color: colour,
          lineColorMode: same
              ? AutofillLineColorMode.sameAsFill
              : AutofillLineColorMode.specified,
          lineColor: _ink,
        );
    final parts = <String, AutofillPart>{
      'skin': part('skin', 0, 0xFFF9DFCB),
      'skin_s': part('skin_s', 1, 0xFFE9B49C, same: true),
      'hair': part('hair', 2, 0xFF7A513D),
      'hair_s': part('hair_s', 3, 0xFF573828, same: true),
      'hair_h': part('hair_h', 4, 0xFFB0805F, same: true),
      'shirt': part('shirt', 5, 0xFF83AACB),
      'shirt_s': part('shirt_s', 6, 0xFF6188AE, same: true),
      'shirt_d': part('shirt_d', 7, 0xFF48698F, same: true),
    };
    final presets = ctx.read<AutofillPresetService>();
    await tester.runAsync(
      () => presets.addPreset(
        AutofillPreset(
          id: 'web_preset',
          name: words.preset,
          nameCustomized: true,
          parts: parts.values.toList(),
        ),
      ),
    );

    // The work: the finished line art on top, then one auto fill line art
    // layer per part (marked shadows above the base parts).
    final ps = ctx.read<ProjectService>();
    final project = (await tester.runAsync(
      () => ps.createProject(
        name: words.work,
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _size,
        exportHeight: _size,
      ),
    ))!;
    final sceneId = ps.scenesOf(project.id).first.id;
    const lw = 5.0, dw = 3.6;
    const shadowLine = 0xFF2F6BDB, hiLine = 0xFFE5394B, deepLine = 0xFFD23BAE;
    final drawings = (await tester.runAsync(
      () async => <String, Uint8List>{
        'main': await _pen(
          [
            _s(_hairClosed),
            _s(_faceRight),
            _s(_faceLeft),
            _s(_collar),
            _s(_shirt),
            _s(_smile),
          ],
          lw,
          dots: _eyes,
        ),
        'hair_h': await _pen([_s(_hairHighlight)], dw, color: hiLine),
        'hair_s': await _pen([_s(_hairShadow)], dw, color: shadowLine),
        'shirt_d': await _pen([_s(_shirtDeep)], dw, color: deepLine),
        'shirt_s': await _pen([_s(_shirtShadow)], dw, color: shadowLine),
        'skin_s': await _pen([_s(_skinShadow())], dw, color: shadowLine),
        'hair': await _pen([_s(_hairClosed)], lw),
        'shirt': await _pen([_s(_shirt)], lw),
        'skin': await _pen([
          _s(_bangs),
          _s(_faceRight),
          _s(_faceLeft),
          _s(_collar),
        ], lw),
      },
    ))!;
    void paint(String layerId, Uint8List pixels) => ps.replaceLayerPixels(
      projectId: project.id,
      sceneId: sceneId,
      frameIndex: 0,
      layerId: layerId,
      pixels: pixels,
    );
    paint(ps.layersOf(project.id, sceneId, 0).first.id, drawings['main']!);
    final app = wordsOf(lang);
    for (final id in [
      'hair_h',
      'hair_s',
      'shirt_d',
      'shirt_s',
      'skin_s',
      'hair',
      'shirt',
      'skin',
    ]) {
      final name = parts[id]!.name;
      final layer = ps.addLayer(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: 0,
        type: LayerType.autoFillLineart,
        name: app.layerPanelAutofillLineartLayerName(name),
        insertIndex: ps.layersOf(project.id, sceneId, 0).length,
      );
      paint(layer.id, drawings[id]!);
      ps.assignAutofillPart(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: 0,
        lineartLayerId: layer.id,
        partId: parts[id]!.id,
        lineartName: app.layerPanelAutofillLineartLayerName(name),
        fillName: app.layerPanelAutofillFillLayerName(name),
      );
    }
    await settleReal(tester);

    // The work's screen, with the Share button under the preview.
    appRouter.go('/project/${project.id}');
    await settleReal(tester, rounds: 16);
    // The website shows the preview through the row of quick actions
    // (Share among them): the crop in image pixels goes to crop.txt.
    final preview = tester.getRect(
      find.byKey(const Key('projectDetailPreviewArea')),
    );
    final actions = tester.getRect(
      find.byKey(const Key('projectDetailQuickActions')),
    );
    expect(
      find.byKey(const Key('projectDetailShareAction')),
      findsOneWidget,
      reason: 'the Share button',
    );
    await capture('project-detail');
    await tester.runAsync(
      () => File('${out.path}/crop.txt').writeAsString(
        '${(preview.top * ratio).round()} '
        '${(actions.bottom * ratio).round()}\n',
      ),
    );

    // The preset's parts.
    // A phone's width, drawn 600 image pixels wide as on the website.
    const partsRatio = 600 / 360;
    useWindow(tester, 360, 820, ratio: partsRatio);
    appRouter.go('/autofill-presets');
    await settleReal(tester, rounds: 12);
    await tester.tap(find.text(words.preset).first);
    await capture('autofill-settings', imageRatio: partsRatio);

    // The phone canvas before and after auto fill.
    useWindow(tester, 320, 569);
    Future<void> settleQuick(bool Function() done, {int limit = 400}) async {
      for (var i = 0; i < limit && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }

    // Under the test's clock every awaited step of compositing the layers
    // waits for a frame, so the canvas needs many short frames.
    appRouter.go('/canvas/${project.id}');
    var frames = 0;
    await settleQuick(() => ++frames > 300);
    await capture('autofill-before', rounds: 6);

    // Each line art layer through the app's own auto fill, run in the app's
    // zone as the layer panel runs it.
    for (final layer in [
      ...ps.layersOf(project.id, sceneId, 0),
    ].where((l) => l.type == LayerType.autoFillLineart)) {
      AutofillBatchResult? result;
      runAutofillForLayer(
        projectService: ps,
        presetService: presets,
        toneService: ctx.read<ToneService>(),
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: 0,
        lineartLayer: ps
            .layersOf(project.id, sceneId, 0)
            .firstWhere((l) => l.id == layer.id),
        mode: AutofillMode.repaint,
        fillLayerName: (part) => app.layerPanelAutofillFillLayerName(part.name),
      ).then((value) => result = value);
      await settleQuick(() => result != null);
      expect(result, AutofillBatchResult.applied, reason: layer.name);
    }
    // Reopen the canvas so the frame list's thumbnail shows the fill.
    appRouter.go('/home');
    await settleReal(tester, rounds: 6);
    appRouter.go('/canvas/${project.id}');
    frames = 0;
    await settleQuick(() => ++frames > 300);
    await capture('autofill-result', rounds: 6);
    debugDisableShadows = shadows;
  }, timeout: const Timeout(Duration(minutes: 10)));
}
