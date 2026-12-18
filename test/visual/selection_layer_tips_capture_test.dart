// レイヤーパネルの一番上に固定されている「選択レイヤー」の行を、Tips用の
// スクリーンショットとして撮る（目で確かめるための画像。画素は比べない）。
//
// 出力は build/selection-layer-tips-capture/selection-layer-panel.png
// （800×1600）。Tipsへの追加はこの画像を目で確かめてから、
// assets/tips/captures/selection-layer-panel.webp として束ねる。
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';
import '../helpers/project_storage.dart';
import '../helpers/pump_real_async.dart';

const _w = 540;
const _h = 960;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  testWidgets('capture the layer panel with the pinned selection layer row', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
    });
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    await loadAppFonts(tester);

    final providers = (await tester.runAsync(buildAppProviders))!;
    final boundary = GlobalKey();
    final open = ValueNotifier<String?>(null);
    addTearDown(open.dispose);
    late ProjectService projects;
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MultiProvider(
          providers: providers,
          child: MaterialApp(
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: ThemeService().themeDataFor(const Locale('ja')),
            home: Builder(
              builder: (context) {
                projects = context.read<ProjectService>();
                return ValueListenableBuilder(
                  valueListenable: open,
                  builder: (_, id, _) => id == null
                      ? const SizedBox.expand()
                      : CanvasScreen(projectId: id),
                );
              },
            ),
          ),
        ),
      ),
    );
    final project = (await tester.runAsync(
      () => projects.createProject(
        name: 'selection layer tips',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _w,
        exportHeight: _h,
      ),
    ))!;
    final scene = projects.scenesOf(project.id).first;
    final layer = projects.layersOf(project.id, scene.id, 0).first;
    final key = projects.tileKeyFor(project.id, scene.id, 0, layer.id);
    // 赤い四角の枠と緑の円だけ描いておく（紙が真っ白のままにならないよう）。
    final pixels = Uint8List(_w * _h * 4);
    for (var y = 0; y < _h; y++) {
      for (var x = 0; x < _w; x++) {
        final onFrame =
            (x >= 120 &&
                x < 420 &&
                (y >= 240 && y < 248 || y >= 532 && y < 540)) ||
            (y >= 240 &&
                y < 540 &&
                (x >= 120 && x < 128 || x >= 412 && x < 420));
        final inDisc = (x - 270) * (x - 270) + (y - 700) * (y - 700) <= 90 * 90;
        if (onFrame) {
          pixels.setAll((y * _w + x) * 4, [200, 20, 30, 255]);
        } else if (inDisc) {
          pixels.setAll((y * _w + x) * 4, [0, 200, 0, 255]);
        }
      }
    }
    projects.tileManagerOf(project.id).replaceLayerPixels(key, pixels);
    open.value = project.id;
    await tester.pump(const Duration(milliseconds: 400));
    // pumpAndSettleはキャンバスの常時アニメーションで終わらないことが
    // あるので、決まった回数だけ進める。
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await pumpRealAsync(tester, const Duration(milliseconds: 300));

    // スマホではレイヤーパネルはツールバーのレイヤーの印から開く。
    if (find.byType(LayerPanel).evaluate().isEmpty) {
      final layersButton = find.descendant(
        of: find.byType(ToolbarWidget),
        matching: find.byIcon(Icons.layers),
      );
      await tester.ensureVisible(layersButton.first);
      await tester.tap(layersButton.first);
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
    }
    expect(find.byType(LayerPanel), findsOneWidget);

    final l10n = lookupAppLocalizations(const Locale('ja'));
    final row = find.byKey(const ValueKey('layerPanelSelectionLayer'));
    expect(row, findsOneWidget, reason: 'always on top of the palette');
    expect(
      find.descendant(
        of: row,
        matching: find.text(l10n.layerPanelSelectionLayerName),
      ),
      findsOneWidget,
      reason: 'the row is named ${l10n.layerPanelSelectionLayerName}',
    );
    // 描くレイヤーの行より上にある。（今のレイヤーの︙はドック上部の
    // インスペクターにあり、この行より上なので、行そのものと比べる。）
    final layerRows = find.descendant(
      of: find.byType(LayerPanel),
      matching: find.byWidgetPredicate(
        (w) =>
            w is ListTile &&
            w.key != const ValueKey('layerPanelSelectionLayer'),
      ),
    );
    // 行の右には︙ではなく「選択範囲をリセット」「選択範囲を反転」の
    // 直接ボタンが並ぶ（2026-12-18）。
    expect(
      find.byKey(const ValueKey('layerPanelSelectionLayerMenu')),
      findsNothing,
    );
    for (final key in ['selectionLayerReset', 'selectionLayerInvert']) {
      expect(
        find.descendant(of: row, matching: find.byKey(ValueKey(key))),
        findsOneWidget,
        reason: key,
      );
    }
    for (final e in layerRows.evaluate()) {
      expect(
        tester.getRect(find.byWidget(e.widget)).top,
        greaterThan(tester.getRect(row).bottom - 1),
      );
    }
    expect(tester.takeException(), isNull);

    final output = Directory('build/selection-layer-tips-capture')
      ..createSync(recursive: true);
    final render =
        boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await render.toImage(pixelRatio: 1);
      final encoded = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return encoded!.buffer.asUint8List();
    });
    await tester.runAsync(
      () =>
          File('${output.path}/selection-layer-panel.png').writeAsBytes(bytes!),
    );
    File('${output.path}/manifest.txt').writeAsStringSync(
      'Real Flutter canvas capture for the Tips screenshot\n'
      'Screen: 800x1600, locale ja, phone layout\n'
      'Panel: layer panel opened from the toolbar\n'
      'Row: ${l10n.layerPanelSelectionLayerName} '
      '(key layerPanelSelectionLayer), pinned above every drawing layer\n',
    );
    debugPrint('SELECTION_LAYER_TIPS_CAPTURE_PASS');
    // 影を戻すのはここで行う。addTearDown での復旧では遅い：テストの
    // 不変条件チェック（debugAssertAllPaintingVarsUnset）はテスト本体の
    // 終わり、tearDown より先に走るため、false のまま残ると失敗する。
    debugDisableShadows = true;
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 3)));
}
