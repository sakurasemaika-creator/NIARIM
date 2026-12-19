// 紹介PV v8用のダイジェスト9機能を7言語で撮るキャプチャ取得テスト。
//
// 依頼：v7のダイジェストは10枚のカードの帯で、カードの画像はすべて
// NIARIM-webのサイト用見本画像（`public/assets/images/engine/`のwebp）で、
// 実際のアプリのキャプチャではない。Pvは全部実際のキャプチャに差し替える
// （2026-12-08）。
//
// 対応：各機能を実際のFlutterアプリ画面で使った状態で撮る。型は
// `test/visual/plaza_tabs_capture_test.dart`（言語はSharedPreferencesで
// 切り替え、720×1520 @2xでRepaintBoundaryからPNG）と
// `test/visual/feature_operation_capture_test.dart`のハーネス（作品を作り、
// 機能をUIから適用し、合成画素の変化で効果を確認する）。フォントは共通
// ヘルパー `test/helpers/load_app_fonts.dart` を使う。
//
// 出力は `build/digest-features-capture/<lang>-<feature>.png`（720×1520、
// 63枚）と `manifest.txt`。langはja/en/ko/zh-Hans/zh-Hant/fr/es。
// featureはbrush/lineart/ink/mix/autofill/filters/tone/effect/dots。
// 画面は360×760 logical at 2x。カードの画像枠は560×430なので、動画の
// 組み立て（フェーズ2）では撮った画面から絵の部分を切り抜いて使う。
// そのため各機能の結果がキャンバスの絵の部分にはっきり写る撮り方にする。
//
// 機能ごとの撮り方：
// - brush: 複製したブラシの長押しで開くブラシ設定シート（カスタム画面）。
// - lineart: 自動線画フィルター（Filter0023）をUIから適用し、新しい線画
//   レイヤーが見えるキャンバス。
// - ink: 墨溜まりフィルター（Filter0021）を五輪の線画に適用したキャンバス。
// - mix: 白いキャンバスに黄色と青の円を重ね、油彩風混色で重なった部分が
//   緑に混ざる様子。下地の絵は置かない。
// - autofill: 出荷時プリセット「主人公」の髪・肌・トップスの3パーツを、
//   部位ごとの線画レイヤーへ割り当て、レイヤーパネルの「自動塗り実行」で
//   色を塗り分けたキャンバス（単色の下塗りではなく、塗り分けが見える）。
// - filters: ガウスぼかし（Filter0001）を適用したキャンバス。
// - tone: トーン（網点50%）を選び、白いキャンバスに大小の円形の面として
//   貼った状態。下地の絵は置かない。
// - effect: タイムラインで雪の演出フィルターを追加し、花びらへ変えた
//   プレビュー（6コマ目）。
// - dots: ドット絵フィルター（Filter0018）を色数指定モードで適用し、
//   8pxブロック（32×32ドット）になったキャンバス。
// 2026-12-08 追加（所有者の指示）：PVの左側にPC版UIも載せるため、同じ
// 9機能をPCレイアウト（1280×800 logical at 2x、2560×1600、
// force_pc_mode=1）でも撮り、<lang>-<feature>-pc.png として足す（計126枚）。
// PCではペンサブツール・レイヤー等が最初からドックに開いているため、
// 開く長押しは「開いていなければ」にし、ドックに×が無い閉じる操作は
// 省く（パネルが見えたままのキャンバスがPC版の絵になる）。
//
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/filter_engine.dart' show EffectFilterType;
import 'package:niarim/engine/layer_compositor.dart';
import 'package:niarim/engine/motion_effects_engine.dart' show FallingKind;
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/models/layer.dart' as model;
import 'package:niarim/models/pixel_color_mode.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/brush_panel.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/screens/canvas/widgets/tone_panel.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/canvas_paper.dart';
import '../helpers/filter_focus_window.dart';
import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';
import '../helpers/pick_filter_card.dart';

/// ファイル名に使う言語スラグと、SharedPreferences の `language` に
/// 入れる値。簡体字中国語の保存値は 'zh'、繁体字中国語は 'zh_Hant'。
/// plaza_tabs_capture_test.dart と同じ。
const _languages = <({String slug, String prefs})>[
  (slug: 'ja', prefs: 'ja'),
  (slug: 'en', prefs: 'en'),
  (slug: 'ko', prefs: 'ko'),
  (slug: 'zh-Hans', prefs: 'zh'),
  (slug: 'zh-Hant', prefs: 'zh_Hant'),
  (slug: 'fr', prefs: 'fr'),
  (slug: 'es', prefs: 'es'),
];

/// 出力先。ワークフローはここを成果物として上げる。
const _captureOut = 'build/digest-features-capture';

class _CapturePremiumService extends PremiumService {
  @override
  bool get isPremium => true;
}

/// 遅延生成（`ReorderableListView.builder`）の一覧で、まだ作られていない
/// 要素まで一覧を送る。`scrollUntilVisible` は要素が無いと `.single` で
/// 投げるため、一覧を直接ドラッグして要素が現れるまで進める。要素が
/// 現れたら `true` を返す。
Future<bool> _dragListUntilBuilt(
  WidgetTester tester,
  Finder target,
  Finder scrollable, {
  int maxDrags = 20,
}) async {
  if (target.evaluate().isNotEmpty) return true;
  // PCのドックでは窓の高さが圧縮され、一覧の見える高さが数行分しか
  // 無いことがある。400pxのドラッグでは上部近くにある行（網点50%等）を
  // 通り過ぎ、確かめる前に行が破棄されて二度と現れなかった（英語PCで
  // Tone0003が見つからなかった）。一覧の位置を小刻みに送り、行が
  // 作られた時点で止める。
  final position = tester.state<ScrollableState>(scrollable).position;
  var offset = position.minScrollExtent;
  for (var i = 0; i < maxDrags * 20 && target.evaluate().isEmpty; i++) {
    position.jumpTo(
      offset.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    await tester.pump();
    if (offset >= position.maxScrollExtent) break;
    offset += 120;
  }
  return target.evaluate().isNotEmpty;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    final out = Directory(_captureOut)..createSync(recursive: true);
    // 前の実行の残りが枚数の確認を狂わせないよう、古いPNGを消す。
    for (final file in out.listSync().whereType<File>()) {
      if (file.path.endsWith('.png')) file.deleteSync();
    }
    File('${out.path}/manifest.txt').writeAsStringSync(
      'Digest feature captures for the v8 introduction video\n'
      'Screen: 720x1520 PNG (360x760 logical at 2x), phone layout\n'
      'Plus PC layout: 2560x1600 PNG (1280x800 logical at 2x, '
      'force_pc_mode=1), files suffixed -pc; 140 PNGs total\n'
      'Features: brush/lineart/ink/mix/autofill/filters/tone/effect/dots\n'
      'Languages: ja/en/ko/zh-Hans/zh-Hant/fr/es\n'
      'Language prefs values: ja/en/ko/zh/zh_Hant/fr/es\n',
    );
  });

  // 1つのtestWidgetsが1機能×7言語を撮る。機能ごとに分けるのは、1機能の
  // 失敗がほかの9機能のキャプチャを道連れにしないため。
  testWidgets('capture brush settings in all seven languages', (tester) async {
    final temp = _setupPathMock(tester);
    addTearDown(() => _teardownPathMock(tester, temp));
    await loadAppFonts(tester);
    final out = Directory(_captureOut)..createSync(recursive: true);
    for (final pc in const [false, true]) {
      _setCaptureSize(tester, pc: pc);
      for (final language in _languages) {
        final h = await _pumpApp(tester, language, out, pc: pc);
        await h.createProject(
          'digest-brush-${language.slug}',
          fixture: 'color',
        );
        await h.goCanvas();
        final brushes = h.context.read<BrushService>();
        final beforeIds = brushes.brushes.map((b) => b.id).toSet();
        brushes.duplicateBrush('Brush0001');
        await h.settle();
        final copy = brushes.brushes.firstWhere(
          (b) => !beforeIds.contains(b.id),
        );
        // ペンの長押し：サブツールの窓（ブラシ／トーン／スタンプ）。
        // PCではペンサブツールが最初からドックに開いている。長押しは
        // 開閉トグルなので、開いていないときだけ長押しする。
        if (find.byType(PenSubToolPanel).evaluate().isEmpty) {
          await tester.longPress(find.byIcon(Icons.brush).first);
        }
        await h.settle(6);
        expect(
          find.byType(PenSubToolPanel),
          findsOneWidget,
          reason: '${language.slug} pen sub-tool panel opens',
        );
        // 複製した自作ブラシを長押しすると設定シートが開く（組み込みブラシは
        // 長押しで開かない）。
        // `.first` を付けた finder は、評価時に要素が無いと空のリストでは
        // なく「Bad state: No element」を投げるため、存在確認とスクロール
        // には素の finder を使う。現れた後の操作では `.first` を付ける。
        final tile = find.text(copy.name);
        if (tile.evaluate().isEmpty) {
          // 複製は一覧の末尾に追加される。ReorderableListView.builder は
          // 遅延生成なので、末尾のタイルはスクロールするまで作られない。
          // scrollUntilVisible は要素が無いと .single で投げるため、一覧を
          // 直接ドラッグして末尾まで送る。
          final list = find
              .descendant(
                of: find.byType(BrushPanel),
                matching: find.descendant(
                  of: find.byType(ReorderableListView),
                  matching: find.byType(Scrollable),
                ),
              )
              .first;
          expect(
            await _dragListUntilBuilt(tester, tile, list),
            isTrue,
            reason: '${language.slug} duplicated brush appears after scrolling',
          );
        }
        await tester.ensureVisible(tile.first);
        await h.settle(2);
        await tester.longPress(tile.first);
        await h.settle(6);
        expect(
          find.byType(BottomSheet),
          findsWidgets,
          reason: '${language.slug} brush settings sheet opens',
        );
        expect(
          find.byKey(const Key('brush-settings-save')),
          findsOneWidget,
          reason: '${language.slug} settings sheet shows the save button',
        );
        expect(
          find.byKey(const Key('brush-settings-sample')),
          findsOneWidget,
          reason: '${language.slug} settings sheet shows the stroke sample',
        );
        await h.capture('${language.slug}-brush.png');
        expect(tester.takeException(), isNull);
        debugPrint('DIGEST_CAPTURE ${language.slug}-brush done');
        await h.finish();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));

  testWidgets('capture auto line art in all seven languages', (tester) async {
    final temp = _setupPathMock(tester);
    addTearDown(() => _teardownPathMock(tester, temp));
    await loadAppFonts(tester);
    final out = Directory(_captureOut)..createSync(recursive: true);
    for (final pc in const [false, true]) {
      _setCaptureSize(tester, pc: pc);
      for (final language in _languages) {
        final h = await _pumpApp(tester, language, out, pc: pc);
        await h.createProject(
          'digest-lineart-${language.slug}',
          fixture: 'lineart',
        );
        await h.goCanvas();
        await h.applyFilter(language, 'Filter0023', expectGeneratedLayer: true);
        await h.capture('${language.slug}-lineart.png');
        expect(tester.takeException(), isNull);
        debugPrint('DIGEST_CAPTURE ${language.slug}-lineart done');
        await h.finish();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));

  testWidgets('capture ink pooling in all seven languages', (tester) async {
    final temp = _setupPathMock(tester);
    addTearDown(() => _teardownPathMock(tester, temp));
    await loadAppFonts(tester);
    final out = Directory(_captureOut)..createSync(recursive: true);
    for (final pc in const [false, true]) {
      _setCaptureSize(tester, pc: pc);
      for (final language in _languages) {
        final h = await _pumpApp(tester, language, out, pc: pc);
        await h.createProject(
          'digest-ink-${language.slug}',
          fixture: 'olympicRings',
        );
        await h.goCanvas();
        await h.applyFilter(language, 'Filter0021');
        await h.capture('${language.slug}-ink.png');
        expect(tester.takeException(), isNull);
        debugPrint('DIGEST_CAPTURE ${language.slug}-ink done');
        await h.finish();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));

  testWidgets('capture color mixing in all seven languages', (tester) async {
    final temp = _setupPathMock(tester);
    addTearDown(() => _teardownPathMock(tester, temp));
    await loadAppFonts(tester);
    final out = Directory(_captureOut)..createSync(recursive: true);
    for (final pc in const [false, true]) {
      _setCaptureSize(tester, pc: pc);
      for (final language in _languages) {
        final h = await _pumpApp(tester, language, out, pc: pc);
        await h.createProject('digest-mix-${language.slug}', fixture: 'empty');
        await h.goCanvas();
        final brushes = h.context.read<BrushService>();
        final beforeIds = brushes.brushes.map((b) => b.id).toSet();
        brushes.duplicateBrush('Brush0001');
        await h.settle();
        final copy = brushes.brushes.firstWhere(
          (b) => !beforeIds.contains(b.id),
        );
        // 油彩風混色を筆圧ON/OFFの両方に入れる（タッチの線は筆圧なし側で
        // 描かれるため、片方だけでは混ざらないことがある）。
        // 複製元のペンは混色度合いが0なので、有効化だけでは色が混ざらない。
        // 黄色と青の重なりが緑になるよう、度合いと色延びも入れる。円を
        // なぞる線が手ぶれ補正で遅れないよう、補正も切る。
        final mixed = copy.copyWith(
          stabilization: false,
          pressureOn: copy.pressureOn.copyWith(
            mixing: copy.pressureOn.mixing.copyWith(
              enabled: true,
              mode: BrushMixingMode.oil,
              weakRate: 75,
              strongRate: 75,
              stretch: 50,
            ),
          ),
          pressureOff: copy.pressureOff.copyWith(
            mixing: copy.pressureOff.mixing.copyWith(
              enabled: true,
              mode: BrushMixingMode.oil,
              rate: 75,
              stretch: 50,
            ),
          ),
        );
        brushes.updateBrush(mixed);
        brushes.selectBrush(copy.id);
        brushes.setCurrentColor(const Color(0xFFF2C230));
        brushes.updateCurrentBrushSize(44, remember: false);
        await h.settle();
        expect(
          brushes.currentBrush?.id,
          copy.id,
          reason: '${language.slug} mixing brush is current',
        );
        expect(
          brushes.currentBrush?.pressureOff.mixing.mode,
          BrushMixingMode.oil,
          reason: '${language.slug} oil mixing is on',
        );
        final before = await h.art(null);
        final p = h.paperRect();
        // 下地の絵は置かず、白いキャンバスに黄色と青の円を重ねる。青い円を
        // 描くときに油彩風混色が下の黄色を拾うので、重なった部分が緑になる。
        await h.drag(
          h.spiral(
            Offset(p.left + p.width * 0.37, p.center.dy),
            p.width * 0.16,
          ),
        );
        brushes.setCurrentColor(const Color(0xFF2456D6));
        await h.settle(2);
        await h.drag(
          h.spiral(
            Offset(p.left + p.width * 0.63, p.center.dy),
            p.width * 0.16,
          ),
        );
        final after = await h.art(null);
        expect(
          _changedPixels(before, after),
          greaterThan(0),
          reason: '${language.slug} mixed strokes change the canvas',
        );
        await h.capture('${language.slug}-mix.png');
        expect(tester.takeException(), isNull);
        debugPrint('DIGEST_CAPTURE ${language.slug}-mix done');
        await h.finish();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));

  testWidgets('capture auto-fill in all seven languages', (tester) async {
    final temp = _setupPathMock(tester);
    addTearDown(() => _teardownPathMock(tester, temp));
    await loadAppFonts(tester);
    final out = Directory(_captureOut)..createSync(recursive: true);
    // 部位ごとに色を塗り分ける（所有者の指示：単色塗りではなく、ちゃんと
    // 色塗り分けされている状態で紹介する）。出荷時プリセット「主人公」の
    // 髪・肌・トップスのベース色を使い、部位ごとの線画レイヤーへ割り当てる。
    const regions = <({String partId, String fixture, int x, int y})>[
      // 髪（茶）・肌（肌色）・トップス（青）。x/y は塗り分けの確認に使う
      // 256×256 キャンバス上の各部位の中心付近。
      (partId: 'p1_hair_base', fixture: 'lineartHair', x: 115, y: 45),
      (partId: 'p1_skin_base', fixture: 'lineartSkin', x: 115, y: 140),
      (partId: 'p1_top_base', fixture: 'lineartBody', x: 115, y: 195),
    ];
    for (final pc in const [false, true]) {
      _setCaptureSize(tester, pc: pc);
      for (final language in _languages) {
        final h = await _pumpApp(tester, language, out, pc: pc);
        await h.createProject(
          'digest-autofill-${language.slug}',
          fixture: 'empty',
        );
        await h.goCanvas();
        final preset = h.context
            .read<AutofillPresetService>()
            .presets
            .firstWhere((p) => p.id == 'p1');
        await h.ps.setEnabledAutofillPresetIds(h.projectId, [preset.id]);
        // 上から髪・肌・服の順に重なるよう、髪から順に足す（レイヤーは
        // 一覧の先頭が一番上。塗りレイヤーは線画のすぐ下に入る）。
        final lineartIds = <String>[];
        for (final region in regions) {
          final part = preset.parts.firstWhere((p) => p.id == region.partId);
          final lineart = h.ps.addLayer(
            projectId: h.projectId,
            sceneId: h.sceneId,
            frameIndex: 0,
            type: model.LayerType.autoFillLineart,
            name: '${part.name}（線画）',
            insertIndex: h.layers.length,
          );
          await h.seed(lineart.id, region.fixture);
          h.ps.assignAutofillPart(
            projectId: h.projectId,
            sceneId: h.sceneId,
            frameIndex: 0,
            lineartLayerId: lineart.id,
            partId: part.id,
            lineartName: '${part.name}（線画）',
            fillName: '${part.name}（自動塗り）',
          );
          lineartIds.add(lineart.id);
        }
        await h.settle();
        final before = await h.art(null);
        // レイヤーパネルの「自動塗り実行」で部位ごとに塗る（利用者と同じ操作）。
        for (final (index, lineartId) in lineartIds.indexed) {
          await h.layerMenu(lineartId);
          await h.tap(find.text(h.l10n.layerPanelMenuRunAutofill));
          final repaint = find.text(h.l10n.layerPanelAutofillRepaintTitle);
          final colorUpdate = find.text(
            h.l10n.layerPanelAutofillColorUpdateTitle,
          );
          if (repaint.evaluate().isNotEmpty) {
            await h.tap(repaint);
          } else {
            await h.tap(colorUpdate);
          }
          await h.tap(find.text(h.l10n.layerPanelExecuteButton));
          await h.until(
            () =>
                h.layers
                    .where((l) => l.type == model.LayerType.autoFill)
                    .length >
                index,
            '${language.slug} auto-fill creates output layer ${index + 1}',
          );
          await h.settle(8);
        }
        await h.closeLayers();
        final after = await h.art(null);
        expect(
          _changedPixels(before, after),
          greaterThan(100),
          reason: '${language.slug} auto-fill paints the line art',
        );
        // 部位ごとにプリセットの色で塗り分けられていること。
        for (final region in regions) {
          final part = preset.parts.firstWhere((p) => p.id == region.partId);
          final offset = (region.y * 256 + region.x) * 4;
          final pixel = Color.fromARGB(
            after[offset + 3],
            after[offset],
            after[offset + 1],
            after[offset + 2],
          );
          final expected = Color(part.color);
          expect(
            (pixel.r - expected.r).abs() +
                (pixel.g - expected.g).abs() +
                (pixel.b - expected.b).abs(),
            lessThan(0.12),
            reason:
                '${language.slug} ${region.partId} is filled with its part '
                'colour (got $pixel, want $expected)',
          );
        }
        await h.capture('${language.slug}-autofill.png');
        expect(tester.takeException(), isNull);
        debugPrint('DIGEST_CAPTURE ${language.slug}-autofill done');
        await h.finish();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));

  testWidgets('capture draw filters in all seven languages', (tester) async {
    final temp = _setupPathMock(tester);
    addTearDown(() => _teardownPathMock(tester, temp));
    await loadAppFonts(tester);
    final out = Directory(_captureOut)..createSync(recursive: true);
    for (final pc in const [false, true]) {
      _setCaptureSize(tester, pc: pc);
      for (final language in _languages) {
        final h = await _pumpApp(tester, language, out, pc: pc);
        await h.createProject(
          'digest-filters-${language.slug}',
          fixture: 'color',
        );
        await h.goCanvas();
        await h.applyFilter(language, 'Filter0001');
        await h.capture('${language.slug}-filters.png');
        expect(tester.takeException(), isNull);
        debugPrint('DIGEST_CAPTURE ${language.slug}-filters done');
        await h.finish();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));

  testWidgets('capture screentone in all seven languages', (tester) async {
    final temp = _setupPathMock(tester);
    addTearDown(() => _teardownPathMock(tester, temp));
    await loadAppFonts(tester);
    final out = Directory(_captureOut)..createSync(recursive: true);
    for (final pc in const [false, true]) {
      _setCaptureSize(tester, pc: pc);
      for (final language in _languages) {
        final h = await _pumpApp(tester, language, out, pc: pc);
        await h.createProject('digest-tone-${language.slug}', fixture: 'empty');
        await h.goCanvas();
        final brushes = h.context.read<BrushService>();
        final tones = h.context.read<ToneService>();
        brushes.updateCurrentBrushSize(60, remember: false);
        brushes.setCurrentColor(const Color(0xFF222222));
        final before = await h.art(null);
        // ペンの長押しでサブツールの窓を開き、トーンのタブへ。
        // PCではペンサブツールが最初からドックに開いている。長押しは
        // 開閉トグルなので、開いていないときだけ長押しする。
        if (find.byType(PenSubToolPanel).evaluate().isEmpty) {
          await tester.longPress(find.byIcon(Icons.brush).first);
        }
        await h.settle(6);
        expect(
          find.byType(PenSubToolPanel),
          findsOneWidget,
          reason: '${language.slug} pen sub-tool panel opens',
        );
        // FitOrIconTabBar は、名前が全部入る幅では名前テキストを、1つでも
        // 入らない幅では全タブをアイコンだけにする。英語は「Screentone」が
        // パネル幅280pxのタブ欄に入らずアイコン表示になるため、名前テキスト
        // では探せない。どちらの表示でも付く吹き出し（Tooltip の文言＝
        // タブ名）で探す。
        final toneTab = find.descendant(
          of: find.descendant(
            of: find.byType(PenSubToolPanel),
            matching: find.byType(TabBar),
          ),
          matching: find.byTooltip(h.l10n.penSubToolTabTone),
        );
        await h.tap(toneTab);
        await h.settle(4);
        expect(
          find.byType(TonePanel),
          findsOneWidget,
          reason: '${language.slug} tone tab shows the tone list',
        );
        // 網点50%を選ぶ。行のキーはトーンIDなので言語に寄らない。
        // 一覧は ReorderableListView.builder（遅延生成）で、画面外の行は
        // 作られない。ensureVisible だけでは現れないため、先に一覧を
        // スクロールして行を作る（ブラシの複製タイルと同じ）。
        final row = find.byKey(const ValueKey('Tone0003'));
        if (row.evaluate().isEmpty) {
          final list = find
              .descendant(
                of: find.byType(TonePanel),
                matching: find.descendant(
                  of: find.byType(ReorderableListView),
                  matching: find.byType(Scrollable),
                ),
              )
              .first;
          expect(
            await _dragListUntilBuilt(tester, row, list),
            isTrue,
            reason: '${language.slug} Tone0003 appears after scrolling',
          );
        }
        await tester.ensureVisible(row);
        await h.settle(2);
        // 行の中央は末尾の操作ボタン（お気に入りの星）に重なり、タップが
        // 星に取られてトーンが選ばれない（前回は Tone0001 のままだった）。
        // 名前のある行の左端を押す（PCドックの1行表示では名前は素の
        // Textで、スマホの2段表示では KeepTogetherText）。
        final rowRect = tester.getRect(row);
        await tester.tapAt(Offset(rowRect.left + 24, rowRect.top + 12));
        await h.settle(2);
        await h.settle(4);
        expect(
          tones.currentTone?.id,
          'Tone0003',
          reason: '${language.slug} halftone 50% is selected',
        );
        // 窓を閉じてキャンバスへ戻る。PCのドック表示には×が無く、
        // トーンパネルが見えたまま描く（紙の矩形は再計算される）。
        if (!h.pc) {
          final close = find.byIcon(Icons.close);
          if (close.evaluate().isNotEmpty) {
            await tester.tap(close.last);
            await h.settle(4);
          }
          expect(
            find.byType(TonePanel),
            findsNothing,
            reason: '${language.slug} tone panel closes before drawing',
          );
        }
        final p = h.paperRect();
        // 下地の絵は置かず、白いキャンバスに大小の円形の面としてトーンを
        // 貼る。網点の並びそのものが主役になる見せ方にする。
        await h.drag(
          h.spiral(
            Offset(p.left + p.width * 0.38, p.center.dy),
            p.width * 0.17,
          ),
        );
        brushes.updateCurrentBrushSize(48, remember: false);
        await h.settle(2);
        await h.drag(
          h.spiral(
            Offset(p.left + p.width * 0.72, p.center.dy),
            p.width * 0.095,
          ),
        );
        final after = await h.art(null);
        expect(
          _changedPixels(before, after),
          greaterThan(0),
          reason: '${language.slug} tone strokes change the canvas',
        );
        await h.capture('${language.slug}-tone.png');
        expect(tester.takeException(), isNull);
        debugPrint('DIGEST_CAPTURE ${language.slug}-tone done');
        await h.finish();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));

  testWidgets('capture effect filters in all seven languages', (tester) async {
    final temp = _setupPathMock(tester);
    addTearDown(() => _teardownPathMock(tester, temp));
    await loadAppFonts(tester);
    final out = Directory(_captureOut)..createSync(recursive: true);
    for (final pc in const [false, true]) {
      _setCaptureSize(tester, pc: pc);
      for (final language in _languages) {
        final h = await _pumpApp(tester, language, out, pc: pc);
        await h.createProject(
          'digest-effect-${language.slug}',
          fixture: 'color',
          fps: 24,
          durationSeconds: 2,
        );
        // 6コマ目から見る。演出の範囲は今のコマから11コマなので6が入る。
        appRouter.go('/timeline/${h.projectId}?frame=6');
        await h.settle(8);
        expect(
          find.byType(TimelineScreen),
          findsOneWidget,
          reason: '${language.slug} timeline opens',
        );
        // 演出フィルターのシートを開く。
        await h.tap(find.byTooltip(h.l10n.timelineEffectFilterLabel).first);
        await h.settle(6);
        expect(
          find.byKey(const ValueKey('timelineEffectFilterAdd')),
          findsOneWidget,
          reason: '${language.slug} effect filter sheet opens',
        );
        await h.tap(find.byKey(const ValueKey('timelineEffectFilterAdd')));
        await h.settle(4);
        // 追加の一覧から雪を選ぶ。花びらへ変えるのはシートの設定ではなく
        // サービスで行う（追加ダイアログに花びらの選択肢は無い）。
        // 雪は一覧の14番目で、遅延生成のためスクロールするまで作られない。
        final snowTile = find.text(h.l10n.timelineEffectTypeSnow);
        if (snowTile.evaluate().isEmpty) {
          final dialogList = find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(Scrollable),
              )
              .last;
          await tester.scrollUntilVisible(snowTile, 56, scrollable: dialogList);
        }
        await h.tap(snowTile);
        await h.settle(6);
        final effects = h.ps.effectFiltersOf(h.projectId, h.sceneId);
        expect(
          effects.any((e) => e.type == EffectFilterType.snow),
          isTrue,
          reason: '${language.slug} snow effect is added',
        );
        final snow = effects.firstWhere((e) => e.type == EffectFilterType.snow);
        h.ps.updateEffectFilter(
          h.projectId,
          h.sceneId,
          snow.copyWith(
            param5: FallingKind.petals.index.toDouble(),
            fadeColor: const Color(0xFFF7B6C8),
          ),
        );
        await h.settle(6);
        // シートを閉じる。戻る操作がタイムラインを離れてしまったら戻る。
        await tester.binding.handlePopRoute();
        await h.settle(4);
        if (find.byType(TimelineScreen).evaluate().isEmpty) {
          appRouter.go('/timeline/${h.projectId}?frame=6');
          await h.settle(8);
        }
        expect(
          find.byType(TimelineScreen),
          findsOneWidget,
          reason: '${language.slug} timeline is shown for the capture',
        );
        await h.capture('${language.slug}-effect.png');
        expect(tester.takeException(), isNull);
        debugPrint('DIGEST_CAPTURE ${language.slug}-effect done');
        await h.finish();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));

  testWidgets('capture pixel art in all seven languages', (tester) async {
    final temp = _setupPathMock(tester);
    addTearDown(() => _teardownPathMock(tester, temp));
    await loadAppFonts(tester);
    final out = Directory(_captureOut)..createSync(recursive: true);
    for (final pc in const [false, true]) {
      _setCaptureSize(tester, pc: pc);
      for (final language in _languages) {
        final h = await _pumpApp(tester, language, out, pc: pc);
        await h.createProject('digest-dots-${language.slug}', fixture: 'color');
        await h.goCanvas();
        await h.applyFilter(language, 'Filter0018', pixelColorModeCount: true);
        await h.capture('${language.slug}-dots.png');
        expect(tester.takeException(), isNull);
        debugPrint('DIGEST_CAPTURE ${language.slug}-dots done');
        await h.finish();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));

  testWidgets('all digest captures exist', (tester) async {
    final out = Directory(_captureOut);
    expect(out.existsSync(), isTrue, reason: 'capture output exists');
    final pngs = out
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.png'))
        .toList();
    expect(pngs.length, 126, reason: '7 languages x 9 features x phone/PC');
    final manifest = File('${out.path}/manifest.txt');
    expect(manifest.existsSync(), isTrue, reason: 'manifest exists');
    final lines = manifest.readAsLinesSync();
    expect(
      lines.where((l) => l.endsWith('720x1520')).length,
      63,
      reason: 'manifest lists 63 phone captures',
    );
    expect(
      lines.where((l) => l.endsWith('2560x1600')).length,
      63,
      reason: 'manifest lists 63 PC captures',
    );
    expect(tester.takeException(), isNull);
    debugPrint('DIGEST_CAPTURE_PASS 126 captures');
  }, timeout: const Timeout(Duration(minutes: 1)));
}

int _changedPixels(Uint8List a, Uint8List b) {
  expect(a.length, b.length);
  var count = 0;
  for (var i = 0; i < a.length; i += 4) {
    if (a[i] != b[i] ||
        a[i + 1] != b[i + 1] ||
        a[i + 2] != b[i + 2] ||
        a[i + 3] != b[i + 3]) {
      count++;
    }
  }
  return count;
}

Directory _setupPathMock(WidgetTester tester) {
  final temp = Directory.systemTemp.createTempSync('niarim_digest_');
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathChannel, (_) async => temp.path);
  return temp;
}

void _teardownPathMock(WidgetTester tester, Directory temp) {
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathChannel, null);
  if (temp.existsSync()) temp.deleteSync(recursive: true);
}

void _setCaptureSize(WidgetTester tester, {required bool pc}) {
  tester.view.physicalSize = pc
      ? const Size(2560, 1600)
      : const Size(720, 1520);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 言語ごとにアプリを pump し直す。plaza_tabs_capture_test.dart と同じ
/// 手順（SharedPreferences の `language` で言語を切り替える）。
Future<_H> _pumpApp(
  WidgetTester tester,
  ({String slug, String prefs}) language,
  Directory out, {
  required bool pc,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  SharedPreferences.setMockInitialValues({
    'first_launch': false,
    'language': language.prefs,
    'force_pc_mode': pc ? 1 : 0,
    firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
  });
  appRouter.go('/');
  final boundary = GlobalKey();
  final providers = await tester.runAsync(buildAppProviders);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MultiProvider(
        providers: [
          ...providers!,
          ChangeNotifierProvider<PremiumService>(
            create: (_) => _CapturePremiumService(),
          ),
        ],
        child: const NiarimApp(),
      ),
    ),
  );
  final h = _H(tester, boundary, out, pc: pc);
  await h.settle(6);
  return h;
}

class _H {
  _H(this.tester, this.boundaryKey, this.out, {required this.pc});

  final WidgetTester tester;
  final GlobalKey boundaryKey;
  final Directory out;

  /// PCレイアウト（1280×800 logical、force_pc_mode=1）で撮るかどうか。
  final bool pc;
  late String projectId;
  late String sceneId;
  late String sourceLayerId;

  BuildContext get context => tester.element(find.byType(MaterialApp).first);
  ProjectService get ps => context.read<ProjectService>();
  List<model.Layer> get layers => ps.layersOf(projectId, sceneId, 0);

  AppLocalizations get l10n {
    final canvas = find.byType(CanvasArea);
    if (canvas.evaluate().isNotEmpty) {
      return AppLocalizations.of(tester.element(canvas.first))!;
    }
    return AppLocalizations.of(
      tester.element(find.byType(TimelineScreen).first),
    )!;
  }

  Future<void> settle([int rounds = 3]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
  }

  Future<void> until(bool Function() done, String reason) async {
    for (var i = 0; i < 500; i++) {
      if (done()) {
        await settle();
        return;
      }
      await settle(1);
    }
    fail(reason);
  }

  Future<void> tap(Finder finder) async {
    expect(finder, findsWidgets);
    final target = finder.first;
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await settle();
  }

  Future<void> createProject(
    String name, {
    required String fixture,
    int fps = 1,
    int durationSeconds = 1,
  }) async {
    appRouter.go('/');
    await settle();
    final p = (await tester.runAsync(
      () => ps.createProject(
        name: name,
        fps: fps,
        durationSeconds: durationSeconds,
        backgroundColor: 0xffffffff,
        exportWidth: 256,
        exportHeight: 256,
      ),
    ))!;
    projectId = p.id;
    sceneId = ps.scenesOf(projectId).first.id;
    final source = layers.firstWhere((l) => l.type == model.LayerType.normal);
    sourceLayerId = source.id;
    await seed(source.id, fixture);
  }

  Future<void> goCanvas() async {
    appRouter.go('/canvas/$projectId');
    await settle(8);
    expect(
      tester.widget<CanvasArea>(find.byType(CanvasArea)).currentLayerId,
      sourceLayerId,
    );
  }

  Future<void> seed(String layerId, String fixture) async {
    final bytes = (await tester.runAsync(
      () => _fixture(
        fixture,
        width: ps.projects.firstWhere((p) => p.id == projectId).exportWidth,
        height: ps.projects.firstWhere((p) => p.id == projectId).exportHeight,
      ),
    ))!;
    final tm = ps.tileManagerOf(projectId);
    final key = ps.tileKeyFor(projectId, sceneId, 0, layerId);
    final project = ps.projects.firstWhere((p) => p.id == projectId);
    final width = project.exportWidth;
    final height = project.exportHeight;
    for (var ty = 0; ty < tm.tilesY; ty++) {
      for (var tx = 0; tx < tm.tilesX; tx++) {
        final tile = tm.getOrCreateTile(key, tx, ty);
        for (var py = 0; py < TileManager.tileSize; py++) {
          final y = ty * TileManager.tileSize + py;
          if (y >= height) break;
          final copyWidth = math.min(
            TileManager.tileSize,
            width - tx * TileManager.tileSize,
          );
          if (copyWidth <= 0) break;
          final srcOffset = (y * width + tx * TileManager.tileSize) * 4;
          final dstOffset = py * TileManager.tileSize * 4;
          tile.setRange(dstOffset, dstOffset + copyWidth * 4, bytes, srcOffset);
        }
        tm.invalidateTile(key, tx, ty);
      }
    }
    await tester.runAsync(() async {
      final image = await tm.compositeLayerToImage(key);
      image.dispose();
    });
    final layer = layers.firstWhere((l) => l.id == layerId);
    ps.updateLayer(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: 0,
      layer: layer,
    );
    await settle();
  }

  /// 合成した絵。画素の変化を確認するためのもので、保存しないときは
  /// [name] に null を渡す。
  Future<Uint8List> art(String? name) async => (await tester.runAsync(() async {
    final project = ps.projects.firstWhere((p) => p.id == projectId);
    final image = await LayerCompositor.composite(
      ps.tileManagerOf(projectId),
      layers,
      (l) => ps.tileKeyFor(projectId, sceneId, 0, l.id),
      project.exportWidth,
      project.exportHeight,
      paperColor: LayerCompositor.paperForBlendModes(
        layers,
        project.backgroundColor,
      ),
    );
    final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (name != null) {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('${out.path}/$name').writeAsBytes(png!.buffer.asUint8List());
    }
    image.dispose();
    return rgba!.buffer.asUint8List();
  }))!;

  Future<void> capture(String name) async {
    await settle();
    // PC版は <lang>-<feature>-pc.png としてスマホ版と分ける。
    if (pc) name = name.replaceFirst('.png', '-pc.png');
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await File('${out.path}/$name').writeAsBytes(png!.buffer.asUint8List());
    });
    File('${out.path}/manifest.txt').writeAsStringSync(
      '$name ${pc ? '2560x1600' : '720x1520'}\n',
      mode: FileMode.append,
    );
  }

  Future<void> openMenu(String label) async {
    await tap(find.byIcon(Icons.settings).first);
    await tap(find.byKey(const ValueKey('canvasEditMenuFilter')));
    // シートが閉じ終わる前にカードを押すと、閉じる途中のシートに
    // 押下を取られてフィルターが選ばれない。
    await until(
      () => find.byType(BottomSheet).evaluate().isEmpty,
      'edit menu sheet closes',
    );
  }

  /// フィルターパネルを開き、[filterId] を選んで適用し、パネルを閉じる。
  /// 画素が変わることを確認する。ドット絵では色数指定モードにする。
  Future<void> applyFilter(
    ({String slug, String prefs}) language,
    String filterId, {
    bool expectGeneratedLayer = false,
    bool pixelColorModeCount = false,
  }) async {
    final inputCount = layers.length;
    final before = await art(null);
    await openMenu(l10n.filterPanelTitle);
    await pickFilterCard(tester, filterId);
    await settle();
    expect(
      context.read<FilterService>().currentFilter?.id,
      filterId,
      reason: '${language.slug} $filterId is selected',
    );
    if (pixelColorModeCount) {
      final panel = find.byType(FilterPanel);
      Finder modeDropdown() {
        final form = find.descendant(
          of: panel,
          matching: find.byType(DropdownButtonFormField<PixelColorMode>),
        );
        if (form.evaluate().isNotEmpty) return form;
        return find.descendant(
          of: panel,
          matching: find.byType(DropdownButton<PixelColorMode>),
        );
      }

      final dropdown = modeDropdown();
      await tester.ensureVisible(dropdown);
      await tap(dropdown);
      await tap(find.text(l10n.pixelColorModeCount).last);
      expect(
        context.read<FilterService>().currentFilter!.pixelColorMode,
        PixelColorMode.count,
        reason: '${language.slug} pixel art uses the color-count mode',
      );
      // 既定の8pxブロックで32×32ドットになること（ドット数を指定）。
      expect(
        find.descendant(
          of: panel,
          matching: find.text(l10n.filterPixelateDotsSummary(32, 32)),
        ),
        findsOneWidget,
        reason: '${language.slug} pixel art is 32x32 dots',
      );
    }
    await tap(find.text(l10n.filterApplyButton));
    await until(
      () =>
          context.read<FilterService>().currentFilter == null &&
          find.byKey(const ValueKey('filter-tile-grid')).evaluate().isNotEmpty,
      '${language.slug} $filterId apply must finish and return to the catalog',
    );
    final after = await art(null);
    expect(
      _changedPixels(before, after),
      greaterThan(0),
      reason: '${language.slug} $filterId changes the picture',
    );
    if (expectGeneratedLayer) {
      expect(
        layers.length,
        greaterThan(inputCount),
        reason: '${language.slug} $filterId adds a generated layer',
      );
    }
    // PCではフィルターパネルがドックに開いたままで×が無い。閉じずに
    // パネルが見えたままのキャンバスを撮る。
    if (!pc) {
      await closeFilterPanel(tester);
    }
    await settle();
  }

  Future<void> closeLayers() async {
    if (find.byType(LayerPanel).evaluate().isEmpty) return;
    // PCのドック表示ではレイヤーパネルに×が無い。閉じずにそのまま撮る。
    final close = find.descendant(
      of: find.byType(LayerPanel),
      matching: find.byIcon(Icons.close),
    );
    if (close.evaluate().isEmpty) return;
    await tap(close.first);
  }

  Future<void> layerMenu(String layerId) async {
    if (find.byType(LayerPanel).evaluate().isEmpty) {
      await tap(find.byIcon(Icons.layers).first);
    }
    final tile = find.byWidgetPredicate(
      (w) => w is ListTile && w.key == ValueKey(layerId),
    );
    if (tile.evaluate().isEmpty) {
      final list = find
          .descendant(
            of: find.byType(LayerPanel),
            matching: find.descendant(
              of: find.byType(ReorderableListView),
              matching: find.byType(Scrollable),
            ),
          )
          .first;
      tester.state<ScrollableState>(list).position.jumpTo(0);
      await tester.pump();
      await tester.scrollUntilVisible(
        tile,
        120,
        scrollable: list,
        maxScrolls: 300,
      );
    }
    // On the PC dock the row itself carries no menu button: selecting the
    // row puts its menu in the inspector at the top of the layer window.
    // The phone row carries the same key, so tap the row first either way.
    await tap(tile.first);
    await tap(find.byKey(ValueKey('canvasLayerMenu_$layerId')).first);
  }

  /// 画面に写っている紙（キャンバス）の矩形。線を引く位置の目安にする。
  /// canvas_phone_ux_capture_test.dart の paper() と同じ求め方。
  Rect paperRect() {
    final finder = find.byType(CanvasArea).first;
    final area = tester.getRect(finder);
    final widget = tester.widget<CanvasArea>(finder);
    return canvasDrawingRectFor(
      area.size,
      widget.project,
      lift: canvasPaperLift(tester),
    ).shift(area.topLeft);
  }

  List<Offset> line(Offset a, Offset b, [int n = 12]) => [
    for (var i = 0; i <= n; i++) Offset.lerp(a, b, i / n)!,
  ];

  /// 中心から外へ広がる渦巻き。太いブラシでなぞると、縁の整った円形の
  /// 面になる（混色とトーンの見せ方に使う）。
  List<Offset> spiral(Offset center, double radius, {double turns = 3}) {
    final steps = (turns * 60).round();
    return [
      for (var i = 0; i <= steps; i++)
        center +
            Offset(
              math.cos(i / steps * turns * math.pi * 2) * radius * i / steps,
              math.sin(i / steps * turns * math.pi * 2) * radius * i / steps,
            ),
    ];
  }

  Future<TestGesture> drag(
    List<Offset> points, {
    bool release = true,
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) async {
    final gesture = await tester.startGesture(points.first, kind: kind);
    for (final p in points.skip(1)) {
      await gesture.moveTo(p);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 8)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    if (release) {
      await gesture.up();
      await settle(10);
    }
    return gesture;
  }

  Future<void> finish() async {
    appRouter.go('/');
    await settle();
    await tester.pumpWidget(const SizedBox());
    await settle();
  }
}

// Synthetic source assets use precise closed regions, color/gray ramps and
// transparent margins. They are generated before the operation under test.
// feature_operation_capture_test.dart の _fixture と同じもの（描く絵が
// 機能ごとに違うと見比べられないため、同じ見本絵を使い回す）。
Future<Uint8List> _fixture(
  String kind, {
  int width = 256,
  int height = 256,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  // The pictures are drawn for 256 x 256; on another canvas size they are
  // scaled to fit, centred.
  final fit = math.min(width / 256, height / 256);
  canvas
    ..translate((width - 256 * fit) / 2, (height - 256 * fit) / 2)
    ..scale(fit);
  if (kind == 'fill') {
    // The character's fills alone, without lines: what line colour trace
    // takes its colours from.
    canvas.drawPath(
      Path()
        ..moveTo(64, 145)
        ..lineTo(165, 145)
        ..lineTo(194, 217)
        ..quadraticBezierTo(115, 240, 35, 217)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(30, 140),
          const Offset(195, 235),
          [const Color(0xffdc7295), const Color(0xff653a9e)],
        ),
    );
    canvas.drawOval(
      const Rect.fromLTWH(55, 33, 120, 120),
      Paint()..color = const Color(0xffffd8b4),
    );
    canvas.drawPath(
      Path()
        ..moveTo(55, 95)
        ..quadraticBezierTo(48, 20, 115, 27)
        ..quadraticBezierTo(186, 20, 178, 98)
        ..lineTo(145, 66)
        ..lineTo(114, 86)
        ..lineTo(94, 63)
        ..close(),
      Paint()..color = const Color(0xff36455e),
    );
  } else if (kind == 'colorTranslucent') {
    canvas.saveLayer(
      const Rect.fromLTWH(0, 0, 256, 256),
      Paint()..color = const Color.fromRGBO(255, 255, 255, 0.62),
    );
  }
  if (kind == 'blendSwatches') {
    const colours = [
      Color(0xffe63a3a),
      Color(0xfff2d23c),
      Color(0xff3a5ee6),
      Color(0xffffffff),
      Color(0xff000000),
    ];
    for (var i = 0; i < colours.length; i++) {
      final left = 16.0 + i * 46;
      canvas.drawRect(
        Rect.fromLTWH(left, 20, 38, 140),
        Paint()..color = colours[i],
      );
      canvas.drawRect(
        Rect.fromLTWH(left, 160, 38, 76),
        Paint()..color = colours[i].withValues(alpha: 0.5),
      );
    }
  } else if (kind == 'pixelArtSix') {
    // Black, white, red, yellow, blue and green strokes, anti-aliased, on a
    // transparent layer: thick and thin, slanted and round.
    void stroke(Offset a, Offset b, double width, Color color) =>
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = color
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round,
        );
    canvas.drawCircle(
      const Offset(78, 82),
      52,
      Paint()..color = const Color(0xff141414),
    );
    canvas.drawCircle(
      const Offset(78, 82),
      38,
      Paint()..color = const Color(0xfff4f4f0),
    );
    stroke(
      const Offset(150, 20),
      const Offset(236, 120),
      14,
      const Color(0xffe0262c),
    );
    stroke(
      const Offset(140, 132),
      const Offset(240, 150),
      3,
      const Color(0xff1e2ad0),
    );
    stroke(
      const Offset(24, 236),
      const Offset(120, 160),
      2,
      const Color(0xff101010),
    );
    stroke(
      const Offset(130, 240),
      const Offset(230, 180),
      22,
      const Color(0xffe8d424),
    );
    canvas.drawOval(
      const Rect.fromLTWH(40, 170, 70, 40),
      Paint()..color = const Color(0xff2cbc44),
    );
  } else if (kind == 'olympicRings') {
    final line = Paint()
      ..color = const Color(0xff242739)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final centre in const [
      Offset(54.8, 100),
      Offset(128, 100),
      Offset(201.2, 100),
      Offset(91.4, 130.9),
      Offset(164.6, 130.9),
    ]) {
      canvas.drawCircle(centre, 30, line);
    }
  } else if (kind == 'prismLeaves') {
    // Slender leaves of dark red (HSV value 30%), the way a prism is drawn:
    // a large one over the paper, small ones over the face and clothes.
    void leaf(Offset centre, double length, double width, double degrees) {
      canvas
        ..save()
        ..translate(centre.dx, centre.dy)
        ..rotate(degrees * math.pi / 180);
      final half = length / 2;
      canvas
        ..drawPath(
          Path()
            ..moveTo(0, -half)
            ..quadraticBezierTo(width, 0, 0, half)
            ..quadraticBezierTo(-width, 0, 0, -half)
            ..close(),
          Paint()..color = const Color(0xff4d0000),
        )
        ..restore();
    }

    leaf(const Offset(28, 92), 110, 26, 14);
    leaf(const Offset(92, 112), 44, 12, -26);
    leaf(const Offset(142, 118), 36, 10, 32);
    leaf(const Offset(116, 194), 56, 13, 22);
    leaf(const Offset(80, 64), 40, 11, 10);
  } else if (kind == 'grey') {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 256, 256),
      Paint()..color = const Color(0xffa9a5a6),
    );
  } else if (kind == 'mask') {
    canvas.drawOval(
      const Rect.fromLTWH(44, 28, 165, 190),
      Paint()..color = Colors.white,
    );
  } else if (kind == 'background') {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 256, 256),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, const Offset(256, 256), [
          const Color(0xffdd8443),
          const Color(0xff54359e),
        ]),
    );
  } else if (kind == 'lineartHair' ||
      kind == 'lineartSkin' ||
      kind == 'lineartBody') {
    // 自動塗りの色塗り分け用：キャラクターの部位ごとの輪郭だけの線画。
    // 座標は全体の線画（'lineart'）と同じ。
    final line = Paint()
      ..color = const Color(0xff242739)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (kind == 'lineartHair') {
      canvas.drawPath(
        Path()
          ..moveTo(55, 95)
          ..quadraticBezierTo(48, 20, 115, 27)
          ..quadraticBezierTo(186, 20, 178, 98)
          ..lineTo(145, 66)
          ..lineTo(114, 86)
          ..lineTo(94, 63)
          ..close(),
        line,
      );
    } else if (kind == 'lineartSkin') {
      canvas.drawOval(const Rect.fromLTWH(55, 33, 120, 120), line);
      canvas.drawCircle(const Offset(91, 104), 4, Paint()..color = line.color);
      canvas.drawCircle(const Offset(141, 104), 4, Paint()..color = line.color);
      canvas.drawArc(
        const Rect.fromLTWH(102, 111, 27, 22),
        0.2,
        2.7,
        false,
        line,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(64, 145)
          ..lineTo(165, 145)
          ..lineTo(194, 217)
          ..quadraticBezierTo(115, 240, 35, 217)
          ..close(),
        line,
      );
    }
  } else if (kind != 'empty') {
    if (kind == 'analog') {
      canvas.drawColor(Colors.white, BlendMode.src);
    }
    final line = Paint()
      ..color = const Color(0xff242739)
      ..style = PaintingStyle.stroke
      ..strokeWidth = kind == 'lineart' || kind == 'analog' ? 8 : 3
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final head = const Rect.fromLTWH(55, 33, 120, 120);
    final body = Path()
      ..moveTo(64, 145)
      ..lineTo(165, 145)
      ..lineTo(194, 217)
      ..quadraticBezierTo(115, 240, 35, 217)
      ..close();
    if (kind == 'color' || kind == 'colorTranslucent') {
      canvas.drawPath(
        body,
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(30, 140),
            const Offset(195, 235),
            [const Color(0xffdc7295), const Color(0xff653a9e)],
          ),
      );
      canvas.drawOval(head, Paint()..color = const Color(0xffffd8b4));
    }
    canvas.drawPath(body, line);
    canvas.drawOval(head, line);
    final hair = Path()
      ..moveTo(55, 95)
      ..quadraticBezierTo(48, 20, 115, 27)
      ..quadraticBezierTo(186, 20, 178, 98)
      ..lineTo(145, 66)
      ..lineTo(114, 86)
      ..lineTo(94, 63)
      ..close();
    if (kind == 'color' || kind == 'colorTranslucent') {
      canvas.drawPath(hair, Paint()..color = const Color(0xff36455e));
    }
    canvas.drawPath(hair, line);
    canvas.drawCircle(const Offset(91, 104), 4, Paint()..color = line.color);
    canvas.drawCircle(const Offset(141, 104), 4, Paint()..color = line.color);
    canvas.drawArc(
      const Rect.fromLTWH(102, 111, 27, 22),
      0.2,
      2.7,
      false,
      line,
    );
    if (kind == 'color' || kind == 'colorTranslucent') {
      canvas.drawRect(
        const Rect.fromLTWH(212, 24, 24, 152),
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 24),
            const Offset(0, 176),
            [const Color(0xff101010), const Color(0xffeeeeee)],
          ),
      );
      for (var i = 0; i < 6; i++) {
        canvas.drawRect(
          Rect.fromLTWH(207 + (i % 2) * 17, 188 + (i ~/ 2) * 15, 16, 14),
          Paint()
            ..color = [
              Colors.red,
              Colors.cyan,
              Colors.green,
              Colors.purple,
              Colors.blue,
              Colors.yellow,
            ][i],
        );
      }
    }
  }
  if (kind == 'colorTranslucent') canvas.restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}
