import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/widgets/layer_state_icons.dart' show ClearDrawingIcon;
import 'package:niarim/widgets/rotation_reset_icon.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/canvas_icon_button.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/tall_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

/// The canvas's top bar on a phone (undo, redo, the left-right view flip,
/// settings, home, timeline): one row of separate 40px wide targets with
/// 22px icons, packed side by side in two groups (owner's requests,
/// 2026-12-04: tighten the top bar so the view flips fit; 2026-12-06:
/// smaller icons, packed tighter), and as tall as the bar (44px; the bar is only as tall as the buttons, to leave
/// the canvas as much room as possible). The upside-down view flip moved to
/// the 設定/編集 menu's 表示 group (owner, 2026-12-06). The flips turn only
/// how the canvas is shown. The arrow after the timeline symbol opens the
/// timeline too.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_canvas_top_bar_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  // (width, language, text scale): the bar must hold its six buttons on
  // a 320px phone too, and the buttons are icons, so a large text size must
  // not push them out.
  for (final (width, language, scale) in const [
    (390.0, 'ja', 1.0),
    (360.0, 'ja', 1.0),
    (320.0, 'ja', 1.0),
    (360.0, 'fr', 1.0),
    (320.0, 'fr', 2.0),
    (320.0, 'ja', 2.0),
  ]) {
    testWidgets('top bar holds its buttons as separate targets at '
        '${width.toInt()}px ($language, text x$scale)', (tester) async {
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
        'first_launch': false,
        'language': language,
      });
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await loadAppFonts(tester);
      final boundary = GlobalKey();
      final providers = (await tester.runAsync(buildAppProviders))!;
      await tester.pumpWidget(
        MultiProvider(
          providers: providers,
          child: RepaintBoundary(key: boundary, child: const NiarimApp()),
        ),
      );
      await settleIo(tester, 4);
      final service = tester
          .element(find.byType(HomeScreen))
          .read<ProjectService>();
      late String id;
      await tester.runAsync(() async {
        id = (await service.createProject(
          name: 'キャンバス',
          fps: 2,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 320,
          exportHeight: 180,
        )).id;
      });
      // A drawing that looks different mirrored: an "F" in the upper left.
      final scene = service.scenesOf(id).first;
      final layer = service.layersOf(id, scene.id, 0).first;
      final key = service.tileKeyFor(id, scene.id, 0, layer.id);
      final drawing = Uint8List(320 * 180 * 4);
      void box(int x0, int y0, int x1, int y1, int r, int g, int b) {
        for (var y = y0; y < y1; y++) {
          for (var x = x0; x < x1; x++) {
            final i = (y * 320 + x) * 4;
            drawing
              ..[i] = r
              ..[i + 1] = g
              ..[i + 2] = b
              ..[i + 3] = 255;
          }
        }
      }

      box(30, 20, 50, 160, 30, 30, 30);
      box(30, 20, 130, 40, 30, 30, 30);
      box(30, 80, 100, 100, 30, 30, 30);
      box(220, 120, 290, 160, 230, 60, 60);
      service.tileManagerOf(id).replaceLayerPixels(key, drawing);
      appRouter.go('/canvas/$id');
      await settleIo(tester);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(CanvasScreen)),
      )!;
      final tag = '${width.toInt()}_${language}_x${scale.toInt()}';
      Future<void> capture(String name) async {
        await tester.runAsync(() async {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: 1);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          final out = Directory('build/canvas-top-bar')
            ..createSync(recursive: true);
          File(
            '${out.path}/canvas_${tag}_$name.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
        });
      }

      Rect rectOf(Finder finder) => tester.getRect(
        find.descendant(of: finder, matching: find.byType(InkResponse)).first,
      );
      const flipH = Key('canvasViewFlipHorizontal');
      // The vertical flip is in the 設定/編集 menu's 表示 group (owner,
      // 2026-12-06), not in the top bar.
      expect(find.byKey(const Key('canvasViewFlipVertical')), findsNothing);
      // フレーム全消しはスマホの上部バーには置かず（密度を変えない）、
      // 設定/編集メニューから使う。
      expect(find.byKey(const Key('pcToolbarClearFrame')), findsNothing);
      final rects = [
        rectOf(find.byTooltip(l10n.commonUndo)),
        rectOf(find.byTooltip(l10n.commonRedo)),
        rectOf(find.byKey(flipH)),
        rectOf(find.byTooltip(l10n.canvasSettingsMenuTooltip)),
        rectOf(find.byTooltip(l10n.timelineBackToProjectListTooltip)),
        rectOf(find.byKey(const Key('canvasTimelineModeButton'))),
      ];
      // 40px wide targets with 22px icons, packed side by side (owner,
      // 2026-12-06: smaller icons, packed tighter).
      for (final rect in rects) {
        expect(rect.width, greaterThanOrEqualTo(40), reason: '$rect');
        expect(rect.width, lessThanOrEqualTo(54), reason: '$rect');
        expect(rect.height, greaterThanOrEqualTo(44), reason: '$rect');
        expect(rect.top, greaterThanOrEqualTo(0), reason: '$rect');
        expect(rect.left, greaterThanOrEqualTo(0), reason: '$rect');
        expect(rect.right, lessThanOrEqualTo(width), reason: '$rect');
      }
      // One row, left to right, and no two targets overlap. Undo and redo
      // touch at the left; the flip, settings, home and timeline touch at
      // the right.
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].center.dy, closeTo(rects[0].center.dy, 0.5));
        expect(
          rects[i].left,
          greaterThanOrEqualTo(rects[i - 1].right - 0.01),
          reason: 'buttons ${i - 1} and $i overlap',
        );
        if (i != 2) {
          expect(
            rects[i].left,
            closeTo(rects[i - 1].right, 0.01),
            reason: 'buttons ${i - 1} and $i are not packed',
          );
        }
      }
      for (final icon in [Icons.undo, Icons.redo, Icons.settings]) {
        final drawn = tester.widget<Icon>(
          find
              .descendant(
                of: find.byType(CanvasIconButton),
                matching: find.byIcon(icon),
              )
              .first,
        );
        expect(drawn.size, 22, reason: '$icon');
      }
      expect(
        find.descendant(
          of: find.byType(CanvasIconButton),
          matching: find.byIcon(Icons.undo),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await capture('plain');

      // The flips change only how the canvas is shown.
      CanvasArea area() => tester.widget<CanvasArea>(find.byType(CanvasArea));
      Matrix4 shown() => tester
          .widget<Transform>(
            find
                .ancestor(
                  of: find
                      .descendant(
                        of: find.byType(CanvasArea),
                        matching: find.byType(RepaintBoundary),
                      )
                      .first,
                  matching: find.byType(Transform),
                )
                .first,
          )
          .transform;
      final tiles = service.tileManagerOf(id);
      final before = Uint8List.fromList(tiles.getTile(key, 0, 0)!);
      final handle = tester.ensureSemantics();
      expect(area().viewFlipHorizontal, isFalse);
      expect(
        tester.getSemantics(find.byKey(flipH)),
        isSemantics(hasToggledState: true, isToggled: false),
      );
      await tester.tap(find.byKey(flipH));
      await settleIo(tester, 2);
      expect(area().viewFlipHorizontal, isTrue);
      expect(area().viewFlipVertical, isFalse);
      expect(shown().entry(0, 0), lessThan(0));
      expect(
        tester.getSemantics(find.byKey(flipH)),
        isSemantics(hasToggledState: true, isToggled: true),
      );
      await capture('flip_horizontal');
      await toggleVerticalFromMenu(
        tester,
        whileOpen: () => capture('menu_flip_vertical'),
      );
      expect(area().viewFlipVertical, isTrue);
      expect(shown().entry(1, 1), lessThan(0));
      await capture('flip_both');
      expect(
        tiles.getTile(key, 0, 0),
        before,
        reason: 'the drawing itself is not changed',
      );
      expect(
        tester
            .element(find.byType(CanvasScreen))
            .read<app_undo.UndoManager>()
            .canUndoFor(id),
        isFalse,
        reason: 'turning the view is not an edit',
      );
      await tester.tap(find.byKey(flipH));
      await settleIo(tester, 2);
      await toggleVerticalFromMenu(tester);
      expect(area().viewFlipHorizontal, isFalse);
      expect(area().viewFlipVertical, isFalse);
      expect(shown().entry(0, 0), greaterThan(0));
      expect(shown().entry(1, 1), greaterThan(0));
      handle.dispose();

      // The arrow is part of the timeline button: tapping it opens the
      // timeline.
      final arrow = find.descendant(
        of: find.byKey(const Key('canvasTimelineModeButton')),
        matching: find.byIcon(Icons.arrow_forward),
      );
      await tester.tap(arrow);
      await settleIo(tester);
      expect(find.byType(TimelineScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // The PC workspace's top bar has the same left-right switch; the
  // vertical one is in the 設定/編集 menu there too.
  for (final (width, language, scale) in const [
    (1280.0, 'ja', 1.0),
    (600.0, 'fr', 1.0),
    (600.0, 'ja', 2.0),
  ]) {
    testWidgets('PC top bar flips the view at ${width.toInt()}px '
        '($language, text x$scale)', (tester) async {
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
        'first_launch': false,
        'language': language,
        'force_pc_mode': 1,
      });
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await loadAppFonts(tester);
      final boundary = GlobalKey();
      final providers = (await tester.runAsync(buildAppProviders))!;
      await tester.pumpWidget(
        MultiProvider(
          providers: providers,
          child: RepaintBoundary(key: boundary, child: const NiarimApp()),
        ),
      );
      await settleIo(tester, 4);
      final service = tester
          .element(find.byType(HomeScreen))
          .read<ProjectService>();
      late String id;
      await tester.runAsync(() async {
        id = (await service.createProject(
          name: 'PC',
          fps: 2,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 320,
          exportHeight: 180,
        )).id;
      });
      appRouter.go('/canvas/$id');
      await settleIo(tester, 12);
      expect(tester.takeException(), isNull);
      const flipH = Key('pcCanvasViewFlipHorizontal');
      const zoomOut = Key('pcCanvasZoomOut');
      const zoomReadout = Key('pcCanvasZoomReadout');
      const zoomIn = Key('pcCanvasZoomIn');
      const fitView = Key('pcCanvasFitView');
      const rotateLeft = Key('pcCanvasRotateLeft');
      const rotateRight = Key('pcCanvasRotateRight');
      const resetRotation = Key('pcCanvasResetRotation');
      expect(find.byKey(flipH), findsOneWidget);
      expect(find.byKey(const Key('pcCanvasViewFlipVertical')), findsNothing);
      // フレーム全消しは描画・編集の道具として左ツールバーにある
      // （上部ヘッダーは設定・表示・ファイルだけ）。
      const clearFrame = Key('pcToolbarClearFrame');
      expect(find.byKey(clearFrame), findsOneWidget);
      // フレーム内初期化はレイヤーの描画内容クリアと同じ
      // 「パッと消える」印（縁取りの複製があるので複数見つかる）。
      expect(
        find.descendant(
          of: find.byKey(clearFrame),
          matching: find.byType(ClearDrawingIcon),
        ),
        findsWidgets,
      );
      expect(
        tester.getCenter(find.byKey(clearFrame)).dx,
        lessThan(tester.getCenter(find.byKey(flipH)).dx),
      );
      // 等倍表示のボタン（旧「…」メニュー）は置かない。
      expect(find.byKey(const Key('pcCanvasViewMoreActions')), findsNothing);
      for (final key in [
        rotateLeft,
        resetRotation,
        rotateRight,
        zoomOut,
        zoomReadout,
        zoomIn,
        fitView,
      ]) {
        expect(find.byKey(key), findsOneWidget);
        final rect = tester.getRect(find.byKey(key));
        expect(
          rect.left,
          greaterThanOrEqualTo(0),
          reason: 'control is off the left edge',
        );
        expect(
          rect.right,
          lessThanOrEqualTo(width),
          reason: 'control is off the right edge',
        );
        expect(
          rect.top,
          greaterThanOrEqualTo(0),
          reason: 'control is above the screen',
        );
        expect(
          rect.bottom,
          lessThanOrEqualTo(800),
          reason: 'control is below the screen',
        );
      }
      // 回転・拡大縮小・全体表示・リセットは文字ではなくアイコンで示し、
      // 意味はツールチップで伝える（拡大率の%表示だけは数値のまま）。
      final l10n = AppLocalizations.of(
        tester.element(find.byType(CanvasScreen)),
      )!;
      for (final (key, icon, tooltip) in [
        (rotateLeft, Icons.rotate_left, l10n.canvasViewRotateLeft),
        (rotateRight, Icons.rotate_right, l10n.canvasViewRotateRight),
        (zoomOut, Icons.remove, l10n.canvasViewZoomOut),
        (zoomIn, Icons.add, l10n.canvasViewZoomIn),
        // PCのツールチップにはショートカットも付く（全体表示はCtrl+0）。
        (fitView, Icons.fit_screen_outlined, '${l10n.pcViewFit} (Ctrl+0)'),
      ]) {
        expect(
          find.descendant(of: find.byKey(key), matching: find.byIcon(icon)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(key),
            matching: find.bySubtype<Text>(),
          ),
          findsNothing,
        );
        expect(
          tester
              .widget<IconButton>(
                find.descendant(
                  of: find.byKey(key),
                  matching: find.byType(IconButton),
                ),
              )
              .tooltip,
          tooltip,
        );
      }
      // 回転リセットは矢印ではなく、まっすぐ立ったフレーム＋水平線の印
      // （restart_altは左回転と同じ向きで誤認した。2026-12-17）。
      // 意味はツールチップで伝える。
      expect(
        find.descendant(
          of: find.byKey(resetRotation),
          matching: find.byType(RotationResetIcon),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(resetRotation),
          matching: find.byIcon(Icons.restart_alt),
        ),
        findsNothing,
      );
      expect(
        tester
            .widget<IconButton>(
              find.descendant(
                of: find.byKey(resetRotation),
                matching: find.byType(IconButton),
              ),
            )
            .tooltip,
        l10n.canvasViewResetRotation,
      );
      String zoomLabel() => tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(zoomReadout),
              matching: find.bySubtype<Text>(),
            ),
          )
          .data!;
      int zoomPercent() => int.parse(zoomLabel().split('%').first);
      expect(zoomLabel().endsWith('%'), isTrue);
      final initialZoom = zoomPercent();

      // The percentage comes from CanvasArea's live state and follows direct
      // zoom controls without opening the advanced view menu.
      await tester.tap(find.byKey(zoomIn));
      await settleIo(tester, 3);
      expect(zoomPercent(), greaterThan(initialZoom));
      await tester.tap(find.byKey(zoomOut));
      await settleIo(tester, 3);
      expect(zoomPercent(), closeTo(initialZoom, 1));

      // Fit is one click. There is no actual-size button any more, and
      // reset rotation sits between rotate left and rotate right.
      await tester.tap(find.byKey(fitView));
      await settleIo(tester, 3);
      expect(zoomPercent(), closeTo(initialZoom, 1));
      expect(find.text(l10n.canvasViewActualPixels), findsNothing);
      final leftX = tester.getCenter(find.byKey(rotateLeft)).dx;
      final resetX = tester.getCenter(find.byKey(resetRotation)).dx;
      final rightX = tester.getCenter(find.byKey(rotateRight)).dx;
      expect(leftX, lessThan(resetX));
      expect(resetX, lessThan(rightX));
      CanvasArea area() => tester.widget<CanvasArea>(find.byType(CanvasArea));
      await tester.tap(find.byKey(flipH));
      await settleIo(tester, 2);
      expect(area().viewFlipHorizontal, isTrue);
      await toggleVerticalFromMenu(tester);
      expect(area().viewFlipVertical, isTrue);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 1);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final out = Directory('build/canvas-top-bar')
          ..createSync(recursive: true);
        File(
          '${out.path}/pc_${width.toInt()}_${language}_x${scale.toInt()}_flipped.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
      });
      await tester.tap(find.byKey(flipH));
      await settleIo(tester, 2);
      await toggleVerticalFromMenu(tester);
      expect(area().viewFlipHorizontal, isFalse);
      expect(area().viewFlipVertical, isFalse);
    });
  }
}

Future<void> settleIo(WidgetTester tester, [int rounds = 8]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Opens the 設定/編集 menu, flips the view upside down (or back) with its
/// switch in the 表示 group, checks the switch shows the new state, and
/// closes the menu.
Future<void> toggleVerticalFromMenu(
  WidgetTester tester, {
  Future<void> Function()? whileOpen,
}) async {
  final l10n = AppLocalizations.of(tester.element(find.byType(CanvasScreen)))!;
  final area = find.byType(CanvasArea);
  final before = tester.widget<CanvasArea>(area).viewFlipVertical;
  await tester.tap(find.byTooltip(l10n.canvasSettingsMenuTooltip).first);
  await settleIo(tester, 2);
  final row = find.byKey(const ValueKey('canvasEditMenuViewFlipVertical'));
  // A [SwitchListTile], or a row with the switch below its name where the
  // name's words do not fit beside it.
  bool switchOn() => tester
      .widget<Switch>(find.descendant(of: row, matching: find.byType(Switch)))
      .value;
  await tester.ensureVisible(row);
  await tester.pump();
  // フレーム全消しはこのメニューの「編集」にもある（スマホはこちらから）。
  expect(
    find.byKey(const ValueKey('canvasEditMenuClearFrame')),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('canvasEditMenuClearFrame')),
      matching: find.byType(ClearDrawingIcon),
    ),
    findsOneWidget,
  );
  expect(switchOn(), before);
  await tester.tap(row);
  await tester.pump();
  // The menu stays open and its switch follows at once.
  expect(switchOn(), !before);
  await tester.pump(const Duration(milliseconds: 400));
  await whileOpen?.call();
  await tester.tap(find.byKey(TallSheet.closeKey));
  await settleIo(tester, 4);
  expect(row, findsNothing);
  expect(tester.widget<CanvasArea>(area).viewFlipVertical, !before);
}
