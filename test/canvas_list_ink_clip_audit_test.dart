import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/panel_close_bar.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/list_ink_leaks.dart';

/// キャンバスのパネル・シート・バーのスクロールする一覧で、行の選んだ色・
/// 押した色・マウスを重ねた色が一覧の外へはみ出さない（DISC117）。
///
/// 行は色をいちばん近い`Material`へ描き、`Material`は自分の大きさでしか
/// 切り抜かない。その`Material`が一覧の外（パネル・シート・画面）にあって
/// 一覧より長いと、半分隠れた行の色が一覧の上下のタブ・ボタン・余白に
/// 描かれる。`listInkLeaks`がそういう一覧を構造から探す（ブラシ・トーン・
/// スタンプ・レイヤー・定規・オニオンスキンの画素の見張りは
/// `canvas_panel_selected_row_clip_test`）。
///
/// 一覧がスクロールする大きさ（スマホ360×640・仏語・文字1.3倍、PCの
/// 1280×500）で、ツールバー・パネル・「設定/編集」のシートと、その項目から
/// 開くパネルを1つずつ開いて調べる。以前は、ツールバー（スマホの横・PCの縦）
/// と早替えツールの一覧が、画面・パネルの面へ色を描いていた。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> openCanvas(
    WidgetTester tester, {
    required Size size,
    required bool pc,
  }) async {
    tempDir = Directory.systemTemp.createTempSync('niarim_ink_clip_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'fr',
      'force_pc_mode': pc ? 1 : 0,
      if (pc) ...{
        'desktop_dock_layout_customized': true,
        'default_docked_panels': [
          'penSubTool',
          'colorPicker',
          'layer',
          'onionSkin',
          'ruler',
          'filter',
          'quickTool',
          'reference',
          'canvasPreview',
        ],
      },
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = pc ? 1 : 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await _settle(tester, 4);
    final ps = tester.element(find.byType(HomeScreen)).read<ProjectService>();
    final project = (await tester.runAsync(
      () => ps.createProject(
        name: 'ink',
        fps: 4,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 64,
        exportHeight: 48,
      ),
    ))!;
    appRouter.push('/canvas/${project.id}');
    await _settle(tester, 12);
    expect(find.byType(CanvasArea), findsOneWidget);
  }

  testWidgets('PC: the toolbar and every docked window keep row colours in '
      'their lists', (tester) async {
    await openCanvas(tester, size: const Size(1280, 500), pc: true);
    expect(listInkLeaks(tester), isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final (layout, size, pc) in [
    ('phone', const Size(360, 640), false),
    ('PC', const Size(1280, 500), true),
  ]) {
    testWidgets('$layout: the timeline keeps row colours in its lists', (
      tester,
    ) async {
      await openCanvas(tester, size: size, pc: pc);
      final id =
          appRouter.routerDelegate.currentConfiguration.uri.pathSegments.last;
      appRouter.go('/timeline/$id');
      await _settle(tester, 12);
      expect(listInkLeaks(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('phone: the toolbar, panels and the edit menu keep row colours '
      'in their lists', (tester) async {
    await openCanvas(tester, size: const Size(360, 640), pc: false);
    final problems = <String, List<String>>{};
    void check(String where) {
      final leaks = listInkLeaks(tester);
      if (leaks.isNotEmpty) problems[where] = leaks;
    }

    check('canvas');

    Future<void> reveal(Finder finder) async {
      try {
        await tester.ensureVisible(finder);
        await tester.pump(const Duration(milliseconds: 120));
      } on StateError {
        // Not in a scrollable.
      }
    }

    bool canvasOnTop() => ModalRoute.of(
      tester.element(find.byType(CanvasArea, skipOffstage: false)),
    )!.isCurrent;

    Future<void> closeAll() async {
      for (var i = 0; i < 4; i++) {
        if (!canvasOnTop()) {
          // A sheet or a dialog over the canvas.
          await tester.binding.handlePopRoute();
          await _settle(tester, 4);
          continue;
        }
        // The layer panel's header close is a plain gesture target, not
        // an IconButton in a close bar.
        final layerClose = find
            .descendant(
              of: find.byType(LayerPanel),
              matching: find.byIcon(Icons.close),
            )
            .hitTestable();
        final close = layerClose.evaluate().isNotEmpty
            ? layerClose
            : find
                  .descendant(
                    of: find.byWidgetPredicate(
                      (w) =>
                          w is PanelCenterCloseBar ||
                          w is PanelHeaderRow ||
                          w is PenSubToolPanel,
                    ),
                    matching: find.widgetWithIcon(IconButton, Icons.close),
                  )
                  .hitTestable();
        if (close.evaluate().isNotEmpty) {
          await tester.tap(close.first);
          await _settle(tester, 3);
          continue;
        }
        final window = find
            .byKey(const ValueKey('focus-mode-menu-close'))
            .hitTestable();
        if (window.evaluate().isNotEmpty) {
          await tester.tap(window.first);
          await _settle(tester, 3);
          continue;
        }
        break;
      }
    }

    Future<void> open(String name, Finder control, {bool long = false}) async {
      await closeAll();
      expect(control, findsWidgets, reason: name);
      await reveal(control.first);
      if (long) {
        await tester.longPress(control.first);
      } else {
        await tester.tap(control.first);
      }
      await _settle(tester, 5);
      check(name);
      // A long press also shows the button's name in a toast over the
      // toolbar; let it go before the next button is pressed.
      if (long) {
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
      }
    }

    final colour = find.descendant(
      of: find.byType(ToolbarWidget),
      matching: find.byWidgetPredicate(
        (w) => w is GestureDetector && w.child is Stack,
      ),
    );
    await open('colour picker', colour);
    await open('brushes', find.byIcon(Icons.brush), long: true);
    await open('layers', find.byIcon(Icons.layers));
    await open('rulers', find.byIcon(Icons.straighten));
    await open('quick tools', find.byIcon(Icons.loop), long: true);
    await open('edit menu', find.byIcon(Icons.settings));
    final l10n = AppLocalizations.of(tester.element(find.byType(CanvasArea)))!;
    for (final (name, label) in [
      ('onion skin', l10n.onionSkinTitle),
      ('filters', l10n.filterPanelTitle),
      ('colour adjustment', l10n.canvasColorAdjustMenuTitle),
    ]) {
      await closeAll();
      await reveal(find.byIcon(Icons.settings).first);
      await tester.tap(find.byIcon(Icons.settings).first);
      await _settle(tester, 3);
      final entry = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(label),
      );
      expect(entry, findsWidgets, reason: name);
      await reveal(entry.last);
      await tester.tap(entry.last);
      await _settle(tester, 6);
      check(name);
    }
    await closeAll();
    expect(problems, isEmpty, reason: problems.toString());
    expect(tester.takeException(), isNull);
  });
}

Future<void> _settle(WidgetTester tester, [int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}
