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
//
// スマホのキャンバスの上下の段は低く詰め、紙は画面いっぱいに収めた大きさの
// まま上部バーと下の段の間に置く（所有者の依頼、2026-12-04「キャンバスモードの
// 各要素は全て距離を縮めて可能な限りキャンバスの表示サイズ、作業領域を広く
// 取るように」）。どの段のボタンも押せる高さは40px以上。キャンバスは画面
// いっぱいのまま紙だけを上げるので、段の何も無い所（フレーム一覧の左右の空き・
// 「詳細」の項目名と値の間・畳んだ段の矢印の左）を押した指はキャンバスへ届く。
// ツールバー・フレーム一覧の開閉の矢印は、それぞれの段の右端の「詳細」と同じ
// 列に置き、別の段を作らない（所有者の依頼、2026-12-06）。
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/brush_panel.dart';
import 'package:niarim/screens/canvas/widgets/brush_size_slider.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/canvas_icon_button.dart';
import 'package:niarim/screens/canvas/widgets/color_picker_panel.dart';
import 'package:niarim/screens/canvas/widgets/focus_mode_menu.dart';
import 'package:niarim/screens/canvas/widgets/frame_strip_widget.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/services/first_use_tooltip_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';
import 'package:niarim/widgets/tall_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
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

  for (final width in const [320.0, 430.0]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('the phone canvas bars are low and the paper sits between '
          'them (${width}px, text x$scale)', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final id = await openNewWork(
          tester,
          size: Size(width, 760),
          firstCanvas: false,
        );
        expect(tester.takeException(), isNull);

        // Every button in the top bar and the toolbar is at least 40px tall,
        // and the top bar's buttons do not overlap.
        final topBarButtons = <Rect>[];
        for (final button in find.byType(CanvasIconButton).evaluate()) {
          final ink = find
              .descendant(
                of: find.byWidget(button.widget),
                matching: find.byType(InkResponse),
              )
              .first;
          final rect = tester.getRect(ink);
          if (rect.bottom <= 0 || rect.top >= 760) continue;
          expect(rect.height, greaterThanOrEqualTo(40), reason: '$rect');
          if (rect.top < 60) topBarButtons.add(rect);
        }
        expect(topBarButtons.length, greaterThanOrEqualTo(4));
        for (var i = 0; i < topBarButtons.length; i++) {
          for (var j = i + 1; j < topBarButtons.length; j++) {
            final both = topBarButtons[i].intersect(topBarButtons[j]);
            expect(
              both.width <= 0 || both.height <= 0,
              isTrue,
              reason: '${topBarButtons[i]} ${topBarButtons[j]}',
            );
          }
        }
        final topBar = topBarButtons.map((r) => r.bottom).reduce(math.max);
        expect(topBar, lessThanOrEqualTo(44.5));

        // The rows below: the size row, the toolbar and the frame strip,
        // 140px in all. The toolbar's and the frame strip's open/close
        // chevrons sit at the right end of their own rows, in the column of
        // the size row's「詳細」chevron (no rows of their own above the bars).
        final sizeRow = tester.getRect(find.byType(BrushSizeSlider));
        expect(sizeRow.height, closeTo(BrushSizeSlider.summaryHeight, 0.5));
        final details = tester.getRect(
          find.byKey(const Key('brushSizeSliderExpandButton')),
        );
        expect(
          details,
          predicate<Rect>((r) => r.height >= 40 && r.width >= 40),
        );
        final toolbar = tester.getRect(find.byType(ToolbarWidget));
        expect(
          toolbar.height,
          closeTo(ToolbarWidget.horizontalItemExtent, 0.5),
        );
        expect(toolbar.top, closeTo(sizeRow.bottom, 0.5));
        final strip = tester.getRect(find.byType(FrameStripWidget));
        expect(strip.height, closeTo(FrameStripWidget.height, 0.5));
        expect(strip.top, closeTo(toolbar.bottom, 0.5));
        expect(strip.bottom - sizeRow.top, closeTo(140, 0.5));
        for (final (key, bar) in [
          (const ValueKey('canvasToolbarToggle'), toolbar),
          (const ValueKey('canvasFrameStripToggle'), strip),
        ]) {
          final toggle = tester.getRect(find.byKey(key));
          expect(toggle.top, closeTo(bar.top, 0.5), reason: '$key');
          expect(toggle.bottom, closeTo(bar.bottom, 0.5), reason: '$key');
          expect(toggle.width, greaterThanOrEqualTo(40), reason: '$key');
          expect(toggle.left, greaterThanOrEqualTo(bar.right), reason: '$key');
          expect(toggle.center.dx, closeTo(details.center.dx, 0.5));
        }

        // The paper keeps its whole-screen size and sits between the bars.
        final area = tester.getRect(find.byType(CanvasArea));
        final project = tester
            .element(find.byType(MaterialApp).first)
            .read<ProjectService>()
            .projects
            .firstWhere((p) => p.id == id);
        final paper = canvasDrawingRectFor(
          area.size,
          project,
          lift: canvasPaperLift(tester),
        ).shift(area.topLeft);
        expect(paper.width, closeTo(width, 0.5));
        expect(paper.center.dy, closeTo((topBar + sizeRow.top) / 2, 1));
        expect(paper.top, greaterThanOrEqualTo(topBar));
        expect(paper.bottom, lessThanOrEqualTo(sizeRow.top));
      });
    }
  }

  testWidgets('the canvas fills the screen: empty spots of the bottom bars '
      'reach it and two fingers there zoom the view', (tester) async {
    final id = await openNewWork(
      tester,
      size: const Size(390, 844),
      firstCanvas: false,
    );
    final screen = tester.getRect(find.byType(Scaffold).first);
    final area = tester.getRect(find.byType(CanvasArea));
    expect(area.top, closeTo(screen.top, 0.5));
    expect(area.bottom, closeTo(screen.bottom, 0.5));
    final project = tester
        .element(find.byType(MaterialApp).first)
        .read<ProjectService>()
        .projects
        .firstWhere((p) => p.id == id);
    Rect paperNow() => canvasDrawingRectFor(
      tester.getSize(find.byType(CanvasArea)),
      project,
      lift: canvasPaperLift(tester),
    ).shift(tester.getTopLeft(find.byType(CanvasArea)));
    // The paper sits in the middle between the top bar (44px) and the rows
    // below (140px) (390x844, 1080x1080: from 179 to 569).
    final paper = paperNow();
    expect(paper.top, closeTo(179, 0.5));
    expect(paper.height, closeTo(390, 0.5));

    // Flipping the view upside down mirrors it about the paper's middle, so
    // the paper stays between the bars (about the canvas's middle it would
    // drop behind the rows below).
    Matrix4 shown() => tester
        .widget<Transform>(
          find
              .descendant(
                of: find.byType(CanvasArea),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform;
    final paperInCanvas = paper.shift(-area.topLeft);
    // The upside-down flip is the 設定/編集 menu's switch (owner, 2026-12-06).
    Future<void> flipUpsideDown() async {
      await tester.tap(find.byTooltip(l10n.canvasSettingsMenuTooltip).first);
      await settle(tester, 2);
      final row = find.byKey(const ValueKey('canvasEditMenuViewFlipVertical'));
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await tester.pump();
      await tester.tap(find.byKey(TallSheet.closeKey));
      await settle(tester, 2);
    }

    expect(find.byKey(const ValueKey('canvasViewFlipVertical')), findsNothing);
    await flipUpsideDown();
    expect(shown().entry(1, 1), -1);
    expect(
      MatrixUtils.transformRect(shown(), paperInCanvas),
      rectMoreOrLessEquals(paperInCanvas, epsilon: 0.5),
    );
    await flipUpsideDown();
    expect(shown().entry(1, 1), 1);

    final canvasRender = tester.renderObject(find.byType(CanvasArea));
    bool reachesCanvas(Offset at) {
      final result = HitTestResult();
      WidgetsBinding.instance.hitTestInView(result, at, tester.view.viewId);
      return result.path.any((entry) => entry.target == canvasRender);
    }

    double zoom() => shown().getMaxScaleOnAxis();

    // Two fingers, one at [a] and one at [b], that move apart zoom the view
    // in (they reach the canvas, not the bar).
    Future<void> spreadFrom(Offset a, Offset b) async {
      final before = zoom();
      final away = (b - a) / (b - a).distance;
      final first = await tester.startGesture(a, pointer: 7);
      await tester.pump(const Duration(milliseconds: 16));
      final second = await tester.startGesture(b, pointer: 8);
      for (var i = 1; i <= 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await first.moveTo(a - away * (6.0 * i));
        await second.moveTo(b + away * (6.0 * i));
      }
      await first.up();
      await second.up();
      await settle(tester, 2);
      expect(
        zoom(),
        greaterThan(before * 1.05),
        reason: 'two fingers at $a and $b zoom the view',
      );
    }

    // Left of the first frame in the frame strip (outside the 32px edge
    // where a touch turns the frame instead).
    final firstCell = tester.getRect(
      find.byKey(const ValueKey('frameStripCell0')),
    );
    final besideFrames = Offset(60, firstCell.center.dy);
    expect(besideFrames.dx, lessThan(firstCell.left - 40));
    expect(reachesCanvas(besideFrames), isTrue);
    // The frames themselves (and the 3px above and below them) stay the
    // strip's.
    expect(reachesCanvas(firstCell.center), isFalse);
    expect(
      reachesCanvas(Offset(firstCell.center.dx, firstCell.top + 1)),
      isFalse,
    );
    await spreadFrom(besideFrames, Offset(220, 600));

    // Between the name and the value of the size slider in the details.
    await tester.tap(find.byKey(const Key('brushSizeSliderExpandButton')));
    await settle(tester, 2);
    final sizeName = tester.getRect(
      find.descendant(
        of: find.byType(BrushSizeSlider),
        matching: find.text('サイズ'),
      ),
    );
    final gap = Offset(195, sizeName.center.dy);
    expect(reachesCanvas(gap), isTrue);
    expect(reachesCanvas(sizeName.center), isFalse);
    await tester.tap(find.byKey(const Key('brushSizeSliderExpandButton')));
    await settle(tester, 2);

    // With the toolbar and the frame strip folded, the band between the
    // paper and the rows left below is canvas too.
    await tester.tap(find.byKey(const ValueKey('canvasToolbarToggle')));
    await settle(tester, 2);
    await tester.tap(find.byKey(const ValueKey('canvasFrameStripToggle')));
    await settle(tester, 2);
    // Folded, each row keeps only its chevron at the right end, as tall as
    // the size row; the rest of the row is canvas.
    for (final key in const [
      ValueKey('canvasToolbarToggle'),
      ValueKey('canvasFrameStripToggle'),
    ]) {
      final toggle = tester.getRect(find.byKey(key));
      expect(toggle.height, closeTo(BrushSizeSlider.summaryHeight, 0.5));
      expect(reachesCanvas(toggle.center), isFalse, reason: '$key');
      expect(
        reachesCanvas(Offset(toggle.left - 40, toggle.center.dy)),
        isTrue,
        reason: '$key',
      );
    }
    expect(find.byType(ToolbarWidget), findsNothing);
    expect(find.byType(FrameStripWidget), findsNothing);
    final rows = tester.getRect(find.byType(BrushSizeSlider)).top;
    final paperAfter = paperNow();
    final band = Offset(area.center.dx, rows - 20);
    expect(band.dy, greaterThan(paperAfter.bottom));
    expect(reachesCanvas(band), isTrue);
    await spreadFrom(
      Offset(area.center.dx - 60, rows - 20),
      Offset(area.center.dx + 60, rows - 30),
    );
    // Folding the rows did not move the paper.
    expect(paperAfter.top, closeTo(179, 0.5));
    expect(tester.takeException(), isNull);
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

  testWidgets('short landscape phone folds the frame strip on entry, and '
      'the arrow reopens it', (tester) async {
    await openNewWork(tester, size: const Size(844, 390), firstCanvas: false);
    const toggle = ValueKey('canvasFrameStripToggle');
    // 高さ500px未満の横向きではフレーム一覧を自動で畳む（上向き矢印）。
    expect(iconOf(tester, toggle), Icons.keyboard_arrow_up);
    expect(find.byType(FrameStripWidget), findsNothing);
    // 横向きスマホではツールバーは下段ではなく左の縦レールで開いたまま
    // （下段の開閉矢印は出ない）。
    expect(find.byKey(const ValueKey('canvasToolbarToggle')), findsNothing);
    expect(
      tester.widget<ToolbarWidget>(find.byType(ToolbarWidget)).vertical,
      isTrue,
    );
    await tester.tap(find.byKey(toggle));
    await settle(tester, 3);
    expect(iconOf(tester, toggle), Icons.keyboard_arrow_down);
    expect(find.byType(FrameStripWidget), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
