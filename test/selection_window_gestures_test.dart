// 選択ツールの窓（FocusModeMenu）を指で小さくする・しまう・広げる。
//
// 所有者の指摘（2026-12-06）：窓が大きすぎて選んだ範囲が見えない、しまおうと
// スワイプすると選択範囲が消える、取っ手を上下に引いても動かない。窓の上端の
// すぐ上から始めたスワイプはキャンバスに届いて新しい選択を始め、前の選択範囲を
// 消していた。窓は下の端にあるので、取っ手を下へ引いても動かなかった。
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/first_use_tooltips.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final appDocs = Directory(
    '${Directory.systemTemp.path}/niarim_selection_window_docs',
  );
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() {
    appDocs.createSync(recursive: true);
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          pathProviderChannel,
          (call) async => appDocs.path,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
  });

  Future<void> settle(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> openSelection(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    ProjectService? ps;
    StateSetter? rebuildHost;
    String? projectId;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: StatefulBuilder(
              builder: (context, setState) {
                ps ??= context.read<ProjectService>();
                rebuildHost = setState;
                if (projectId == null) return const SizedBox.expand();
                return CanvasScreen(projectId: projectId);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final project = (await tester.runAsync(
      () => ps!.createProject(
        name: 'selection-window',
        fps: 24,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 320,
      ),
    ))!;
    projectId = project.id;
    rebuildHost!(() {});
    await tester.pump(const Duration(milliseconds: 1400));
    final selectTool = find.byIcon(Icons.highlight_alt);
    await tester.ensureVisible(selectTool.first);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(selectTool.first);
    await tester.pump(const Duration(milliseconds: 300));
    final box = canvasPaperBox(tester);
    final paper = Rect.fromCenter(
      center: box.center,
      width: box.width * 0.6,
      height: box.width * 0.6,
    );
    final drag = await tester.startGesture(
      paper.topLeft + Offset(paper.width * 0.2, paper.height * 0.2),
      kind: PointerDeviceKind.touch,
    );
    final corners = [
      Offset(paper.width * 0.8, paper.height * 0.2),
      Offset(paper.width * 0.8, paper.height * 0.8),
      Offset(paper.width * 0.2, paper.height * 0.8),
      Offset(paper.width * 0.2, paper.height * 0.2),
    ];
    var from = Offset(paper.width * 0.2, paper.height * 0.2);
    for (final to in corners) {
      for (var i = 1; i <= 6; i++) {
        await drag.moveTo(paper.topLeft + Offset.lerp(from, to, i / 6)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      from = to;
    }
    await drag.up();
    await settle(tester);
  }

  bool hasSelection(WidgetTester tester) =>
      tester
          .widget<InkWell>(
            find.descendant(
              of: find.byKey(selectionInvertKey, skipOffstage: false),
              matching: find.byType(InkWell, skipOffstage: false),
              skipOffstage: false,
            ),
          )
          .onTap !=
      null;

  Rect windowRect(WidgetTester tester) =>
      tester.getRect(find.byKey(const ValueKey('focus-mode-menu-surface')));

  Rect canvasRect(WidgetTester tester) =>
      tester.getRect(find.byType(CanvasArea).first);

  Future<void> swipe(WidgetTester tester, Offset start, Offset by) async {
    final g = await tester.startGesture(start, kind: PointerDeviceKind.touch);
    const steps = 10;
    for (var i = 0; i < steps; i++) {
      await g.moveBy(by / steps.toDouble());
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await settle(tester);
  }

  Offset handle(WidgetTester tester) => tester.getCenter(
    find.byKey(const ValueKey('focus-mode-menu-drag-handle')),
  );

  testWidgets('the window starts small enough to show the canvas, buttons '
      'first', (tester) async {
    await openSelection(tester);
    expect(hasSelection(tester), isTrue);
    final window = windowRect(tester);
    final canvas = canvasRect(tester);
    // 以前はキャンバスの高さの約3分の2（780pxの画面で514px）だった。
    expect(window.height, lessThanOrEqualTo(canvas.height * 0.42 + 1));
    // 操作のボタン（反転・変形適用）はスクロールしなくても窓の中に見える。
    for (final key in [selectionInvertKey]) {
      final button = tester.getRect(find.byKey(key));
      expect(window.contains(button.center), isTrue, reason: '$key');
    }
    expect(
      window.contains(tester.getCenter(find.byIcon(Icons.check).first)),
      isTrue,
      reason: 'the apply button is in view',
    );
  });

  testWidgets('a swipe starting just above the window moves the window, '
      'not the selection', (tester) async {
    await openSelection(tester);
    final before = windowRect(tester);
    await swipe(
      tester,
      Offset(before.center.dx, before.top - 3),
      const Offset(0, 120),
    );
    expect(hasSelection(tester), isTrue);
    expect(windowRect(tester).top, greaterThan(before.top + 60));
  });

  testWidgets('dragging the handle down shrinks, then minimizes the window; '
      'the selection stays', (tester) async {
    await openSelection(tester);
    final full = windowRect(tester);

    await swipe(tester, handle(tester), const Offset(0, 60));
    final shrunk = windowRect(tester);
    expect(shrunk.bottom, closeTo(full.bottom, 0.5));
    expect(shrunk.height, closeTo(full.height - 60, 2));
    expect(hasSelection(tester), isTrue);

    // 上へ引くと元の高さまで戻り、それから上へ動く。
    await swipe(tester, handle(tester), const Offset(0, -100));
    final raised = windowRect(tester);
    expect(raised.height, closeTo(full.height, 0.5));
    expect(raised.bottom, closeTo(full.bottom - 40, 2));

    // 下まで引いて離すと最小化し、開くと元の高さに戻る。
    await swipe(tester, handle(tester), const Offset(0, 600));
    final minimized = windowRect(tester);
    expect(minimized.height, lessThan(80));
    expect(hasSelection(tester), isTrue);
    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-toggle')));
    await settle(tester);
    expect(windowRect(tester).height, closeTo(full.height, 0.5));
    expect(hasSelection(tester), isTrue);
  });
}
