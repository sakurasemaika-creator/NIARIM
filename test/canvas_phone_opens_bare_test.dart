// スマホのキャンバスは、初めて開いたときも2回目からも、パネルを何も開かずに
// 始まる（所有者の依頼、2026-12-04「スマホではデフォルトで何も開かないように
// してください。いきなり新規プロジェクト作ったらキャンバス見えなくて
// びっくりしました」）。初めてのときはブラシと色の選び方の案内だけを出す。
// スマホの浮かぶパネルは1枚ずつで、PC/DeXは今までどおりドックを開く。
//
// あわせて、下の段の開閉の矢印（太さ・不透明度の「詳細」・ツールバー・
// フレーム一覧）と集中モードの窓の最小化の矢印は、開く・閉じる向きを指す
// （所有者の依頼、2026-12-04「下部メニューの3種類の折りたたみアイコンが
// 閉じるの矢印の向きと開くの矢印の向きが揃ってない」）。閉じている間は
// 開く向き（上）、開いている間は閉じる向き（下）。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/brush_panel.dart';
import 'package:niarim/screens/canvas/widgets/color_picker_panel.dart';
import 'package:niarim/screens/canvas/widgets/focus_mode_menu.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/services/first_use_tooltip_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

const _firstPanelsKey = 'canvas_first_panels';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final l10n = lookupAppLocalizations(const Locale('ja'));
  late Directory docs;

  setUp(() {
    docs = Directory.systemTemp.createTempSync('niarim_canvas_bare_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => docs.path);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (docs.existsSync()) docs.deleteSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  /// アプリを[size]で起動し、新しい作品のキャンバスを開いて作品のIDを返す。
  /// キャンバスの初めての案内（[_firstPanelsKey]）は、[firstCanvas]なら
  /// まだ見ていない、そうでなければ見たことにしておく。
  Future<String> openNewWork(
    WidgetTester tester, {
    required Size size,
    bool firstCanvas = true,
    bool pc = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: [
        for (final key in kAllFirstUseTooltipKeys)
          if (firstCanvas ? key != _firstPanelsKey : true) key,
      ],
      'first_launch': false,
      'language': 'ja',
      if (pc) 'force_pc_mode': 1,
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);
    appRouter.go('/');
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settle(tester, 4);
    final projects = tester
        .element(find.byType(MaterialApp).first)
        .read<ProjectService>();
    final work = (await tester.runAsync(
      () => projects.createProject(
        name: '新しい作品',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 1080,
        exportHeight: 1080,
      ),
    ))!;
    appRouter.go('/canvas/${work.id}');
    await settle(tester, 14);
    return work.id;
  }

  void expectNoPanel() {
    expect(find.byType(PenSubToolPanel), findsNothing);
    expect(find.byType(BrushPanel), findsNothing);
    expect(find.byType(ColorPickerPanel), findsNothing);
    expect(find.byType(LayerPanel), findsNothing);
    expect(find.byType(PanelSurface), findsNothing);
  }

  IconData iconOf(WidgetTester tester, Key key) {
    final icons = tester.widgetList<Icon>(
      find.descendant(of: find.byKey(key), matching: find.byType(Icon)),
    );
    return icons.first.icon!;
  }

  testWidgets('the phone canvas opens with no panel, the first time and '
      'later', (tester) async {
    final id = await openNewWork(tester, size: const Size(390, 844));
    expectNoPanel();
    // 初めての案内は出し、パネルが開いているとは言わない。
    expect(find.text(l10n.canvasFirstPanelsHint), findsOneWidget);
    final firstUse = tester
        .element(find.byType(MaterialApp).first)
        .read<FirstUseTooltipService>();
    expect(firstUse.hasSeen(_firstPanelsKey), isTrue);

    // 案内が消えてから、もう一度開く。
    appRouter.go('/home');
    await settle(tester, 50);
    appRouter.go('/canvas/$id');
    await settle(tester, 14);
    expectNoPanel();
    expect(find.text(l10n.canvasFirstPanelsHint), findsNothing);
  });

  testWidgets('phone panels open one at a time', (tester) async {
    await openNewWork(tester, size: const Size(390, 844), firstCanvas: false);
    expectNoPanel();
    // 狭い画面では色の丸がツールバーの外にあるので、送ってから押す。
    final swatch = find.byKey(const ValueKey('canvasColorSwatch'));
    await tester.ensureVisible(swatch);
    await settle(tester, 2);
    await tester.tap(swatch);
    await settle(tester, 4);
    expect(find.byType(ColorPickerPanel), findsOneWidget);
    // ショートカット（全選択）はレイヤーのパネルを直に開く道。色のパネルは
    // 閉じて、レイヤーのパネルだけになる。
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester, 4);
    expect(find.byType(LayerPanel), findsOneWidget);
    expect(find.byType(ColorPickerPanel), findsNothing);
    expect(find.byType(PenSubToolPanel), findsNothing);
    expect(find.byType(BrushPanel), findsNothing);
  });

  testWidgets('the PC canvas still opens its docks the first time', (
    tester,
  ) async {
    await openNewWork(tester, size: const Size(1280, 800), pc: true);
    expect(find.byType(ColorPickerPanel), findsOneWidget);
    expect(find.byType(LayerPanel), findsOneWidget);
    expect(find.text(l10n.canvasFirstPanelsHintPc), findsOneWidget);
  });

  testWidgets('the bottom bar chevrons point where the bar opens or closes', (
    tester,
  ) async {
    await openNewWork(tester, size: const Size(390, 844), firstCanvas: false);
    const details = Key('brushSizeSliderExpandButton');
    const toolbar = ValueKey('canvasToolbarToggle');
    const frames = ValueKey('canvasFrameStripToggle');

    // 閉じている「詳細」は上（開く）、開いているツールバーとフレーム一覧は
    // 下（閉じる）。
    expect(iconOf(tester, details), Icons.keyboard_arrow_up);
    expect(iconOf(tester, toolbar), Icons.keyboard_arrow_down);
    expect(iconOf(tester, frames), Icons.keyboard_arrow_down);

    await tester.tap(find.byKey(details));
    await settle(tester, 2);
    expect(iconOf(tester, details), Icons.keyboard_arrow_down);
    await tester.tap(find.byKey(details));
    await settle(tester, 2);
    expect(iconOf(tester, details), Icons.keyboard_arrow_up);

    await tester.tap(find.byKey(toolbar));
    await settle(tester, 2);
    expect(iconOf(tester, toolbar), Icons.keyboard_arrow_up);
    await tester.tap(find.byKey(frames));
    await settle(tester, 2);
    expect(iconOf(tester, frames), Icons.keyboard_arrow_up);

    await tester.tap(find.byKey(toolbar));
    await settle(tester, 2);
    expect(iconOf(tester, toolbar), Icons.keyboard_arrow_down);
    await tester.tap(find.byKey(frames));
    await settle(tester, 2);
    expect(iconOf(tester, frames), Icons.keyboard_arrow_down);
  });

  testWidgets('the focus window minimize arrow points where it goes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FocusModeMenu(
            collapseTooltip: 'Minimize',
            expandTooltip: 'Expand',
            child: SizedBox(width: 180, height: 120),
          ),
        ),
      ),
    );
    const toggle = ValueKey('focus-mode-menu-toggle');
    // 窓は下の端に付いているので、最小化は下へ、戻すのは上へ。
    expect(iconOf(tester, toggle), Icons.expand_more);
    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    expect(iconOf(tester, toggle), Icons.expand_less);
    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    expect(iconOf(tester, toggle), Icons.expand_more);
  });
}
