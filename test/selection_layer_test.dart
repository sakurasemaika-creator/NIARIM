// 選択レイヤーと「描画内容をクリア」（所有者の依頼、2026-12-06「範囲選択したあと
// 変形適用しても選択範囲は消えずに保持しておいて下さい。また、レイヤーパレット
// ではデフォルトで1番上に固定で選択レイヤーを表示しておいてください。各レイヤーの
// 3点メニューの中に描画内容をクリア、リセットのような項目を作ることで選択レイヤーで
// リセットをすることにより範囲選択を終了します」）。
//
// - レイヤーパレットの一番上に「選択レイヤー」の行がいつもある（一覧を
//   スクロールしても動かない）。選ぶと、ペンは選択範囲を足し、消しゴムは削り、
//   バケツは塗りつぶす範囲を足す（1回ずつ取り消せる）。ほかのツール・
//   フィルターは絵を書き換えずに知らせる。
// - 選択レイヤーの行の右の「選択範囲をリセット」ボタンで範囲選択が終わる
//   （︙メニューは無く、「選択範囲を反転」と並んで直接押せる。2026-12-18）。
// - 各レイヤーの︙の「描画内容をクリア」は、確認ダイアログのあと、
//   選択範囲があればその中だけ、無ければ今のコマのそのレイヤーの絵を
//   全部消す（1手、ロックを守る）。
// - 「変形適用」で選択範囲は消えない。
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/widgets/layer_state_icons.dart' show FilterSparkleIcon;
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/project_storage.dart';
import 'helpers/pump_real_async.dart';

const _w = 240;
const _h = 160;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  Uint8List layerBytes(TileManager tm, String key) {
    final out = Uint8List(_w * _h * 4);
    const size = TileManager.tileSize;
    for (var ty = 0; ty * size < _h; ty++) {
      for (var tx = 0; tx * size < _w; tx++) {
        final tile = tm.getTile(key, tx, ty);
        if (tile == null) continue;
        for (var y = ty * size; y < _h && y < (ty + 1) * size; y++) {
          final x1 = (tx + 1) * size < _w ? (tx + 1) * size : _w;
          final row = (y - ty * size) * size * 4;
          out.setRange((y * _w + tx * size) * 4, (y * _w + x1) * 4, tile, row);
        }
      }
    }
    return out;
  }

  /// Opaque red everywhere except a few empty pixels.
  Uint8List painted() {
    final rgba = Uint8List(_w * _h * 4);
    for (var i = 0; i < _w * _h; i++) {
      if (i % 11 == 0) continue;
      rgba.setAll(i * 4, [200, 20, 30, 255]);
    }
    return rgba;
  }

  group('ProjectService.clearLayerPixels', () {
    testWidgets('clears the whole layer, or only inside the selection, as '
        'one undo step; keeps locks; not for text layers', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final projects = ProjectService();
      final undo = app_undo.UndoManager();
      projects.setUndoManager(undo);
      final p = (await tester.runAsync(
        () => projects.createProject(
          name: 'clear',
          fps: 12,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: _w,
          exportHeight: _h,
        ),
      ))!;
      final scene = projects.scenesOf(p.id).first;
      final layer = projects.layersOf(p.id, scene.id, 0).first;
      final key = projects.tileKeyFor(p.id, scene.id, 0, layer.id);
      final tm = projects.tileManagerOf(p.id);
      final original = painted();
      tm.replaceLayerPixels(key, original);
      final changes = <String>[];
      void onContent(String k) => changes.add(k);
      tm.addLayerContentListener(onContent);
      addTearDown(() => tm.removeLayerContentListener(onContent));

      bool clear({Uint8List? selection, String? layerId}) =>
          projects.clearLayerPixels(
            projectId: p.id,
            sceneId: scene.id,
            frameIndex: 0,
            layerId: layerId ?? layer.id,
            selection: selection,
          );

      // Inside the selection only: the left half.
      final selection = Uint8List(_w * _h);
      for (var y = 0; y < _h; y++) {
        for (var x = 0; x < _w ~/ 2; x++) {
          selection[y * _w + x] = 255;
        }
      }
      expect(clear(selection: selection), isTrue);
      var now = layerBytes(tm, key);
      for (var i = 0; i < _w * _h; i++) {
        final inside = selection[i] != 0;
        final px = now.sublist(i * 4, i * 4 + 4);
        if (inside) {
          expect(px, [0, 0, 0, 0], reason: 'cleared inside at $i');
        } else {
          expect(px, original.sublist(i * 4, i * 4 + 4), reason: 'kept $i');
        }
      }
      expect(changes, contains(key), reason: 'the canvas redraws');
      expect(undo.canUndo, isTrue);
      undo.undo();
      expect(layerBytes(tm, key), original, reason: 'one step brings it back');
      expect(undo.canUndo, isFalse);

      // No selection: the whole layer.
      expect(clear(), isTrue);
      now = layerBytes(tm, key);
      expect(now.every((b) => b == 0), isTrue);
      undo.undo();
      expect(layerBytes(tm, key), original);

      // A locked layer and an opacity-locked layer are refused.
      for (final (locked, opacity) in [(true, false), (false, true)]) {
        projects.updateLayer(
          projectId: p.id,
          sceneId: scene.id,
          frameIndex: 0,
          layer: layer.copyWith(isLocked: locked, opacityLocked: opacity),
          recordUndo: false,
        );
        expect(
          () => clear(),
          throwsA(
            isA<LayerLockedException>().having(
              (e) => e.opacity,
              'opacity',
              opacity,
            ),
          ),
        );
        expect(layerBytes(tm, key), original);
        expect(undo.canUndo, isFalse);
      }
      projects.updateLayer(
        projectId: p.id,
        sceneId: scene.id,
        frameIndex: 0,
        layer: layer.copyWith(isLocked: false, opacityLocked: false),
        recordUndo: false,
      );

      // A text layer draws itself from its text: nothing to clear.
      final text = projects.addTextLayer(
        projectId: p.id,
        sceneId: scene.id,
        frameIndex: 0,
        text: 'A',
        position: const Offset(10, 10),
        nameFor: (n) => 'text $n',
      );
      expect(clear(layerId: text.id), isFalse);
      expect(clear(layerId: 'no-such-layer'), isFalse);
    });
  });

  group('the canvas', () {
    late ProjectService projects;
    late app_undo.UndoManager history;

    Future<
      ({String projectId, String key, TileManager tiles, Uint8List pixels})
    >
    openCanvas(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
        // The PC workspace: the layer palette stays open in its dock while
        // tools are chosen.
        'force_pc_mode': 1,
      });
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final providers = (await tester.runAsync(buildAppProviders))!;
      final open = ValueNotifier<String?>(null);
      addTearDown(open.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: providers,
          child: MaterialApp(
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                projects = context.read<ProjectService>();
                history = context.read<app_undo.UndoManager>();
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
      );
      final project = (await tester.runAsync(
        () => projects.createProject(
          name: 'selection layer',
          exportWidth: _w,
          exportHeight: _h,
          fps: 1,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
        ),
      ))!;
      final scene = projects.scenesOf(project.id).first;
      final layer = scene.frames.first.layers.first;
      final key = projects.tileKeyFor(project.id, scene.id, 0, layer.id);
      final tiles = projects.tileManagerOf(project.id);
      // A closed red square (150..200 × 90..140) for the bucket.
      final pixels = Uint8List(_w * _h * 4);
      void mark(int x, int y) =>
          pixels.setAll((y * _w + x) * 4, [255, 0, 0, 255]);
      for (var i = 150; i <= 200; i++) {
        mark(i, 90);
        mark(i, 140);
      }
      for (var i = 90; i <= 140; i++) {
        mark(150, i);
        mark(200, i);
      }
      tiles.replaceLayerPixels(key, pixels);
      open.value = project.id;
      await tester.pump(const Duration(milliseconds: 400));
      // The docked canvas preview builds its picture with real async work;
      // until it lands its spinner keeps pumpAndSettle from settling.
      for (var i = 0; i < 10; i++) {
        await pumpRealAsync(tester, const Duration(milliseconds: 60));
      }
      await tester.pumpAndSettle();
      if (find.byType(LayerPanel).evaluate().isEmpty) {
        await tester.tap(
          find.descendant(
            of: find.byType(ToolbarWidget),
            matching: find.byIcon(Icons.layers),
          ),
        );
        await tester.pumpAndSettle();
      }
      expect(find.byType(LayerPanel), findsOneWidget);
      return (
        projectId: project.id,
        key: key,
        tiles: tiles,
        pixels: Uint8List.fromList(layerBytes(tiles, key)),
      );
    }

    Offset at(WidgetTester tester, String projectId, double x, double y) {
      final area = tester.getRect(find.byType(CanvasArea));
      final drawing = canvasDrawingRectFor(
        area.size,
        projects.projects.firstWhere((p) => p.id == projectId),
        lift: canvasPaperLift(tester),
      );
      return area.topLeft +
          drawing.topLeft +
          Offset(x / _w * drawing.width, y / _h * drawing.height);
    }

    Future<void> drag(
      WidgetTester tester,
      String projectId,
      List<Offset> points,
    ) async {
      final gesture = await tester.startGesture(
        at(tester, projectId, points.first.dx, points.first.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      for (final p in points.skip(1)) {
        await gesture.moveTo(at(tester, projectId, p.dx, p.dy));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await pumpRealAsync(tester, const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
    }

    Future<void> tapAt(WidgetTester tester, String projectId, Offset p) async {
      final gesture = await tester.startGesture(
        at(tester, projectId, p.dx, p.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 30));
      await gesture.up();
      for (var i = 0; i < 6; i++) {
        await pumpRealAsync(tester, const Duration(milliseconds: 60));
      }
      await tester.pumpAndSettle();
    }

    Future<void> tool(WidgetTester tester, Finder f) async {
      final target = find.descendant(
        of: find.byType(ToolbarWidget),
        matching: f,
      );
      await tester.ensureVisible(target.first);
      await tester.pump();
      await tester.tap(target.first);
      // Some tool buttons also take a double tap, so the single tap is
      // decided only after the double-tap timeout.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    }

    Uint8List? mask(WidgetTester tester) =>
        tester.widget<LayerPanel>(find.byType(LayerPanel)).selectionMask;
    bool selected(WidgetTester tester, int x, int y) =>
        (mask(tester)?[y * _w + x] ?? 0) != 0;
    bool editsSelection(WidgetTester tester) =>
        tester.widget<CanvasArea>(find.byType(CanvasArea)).editsSelection;

    Future<void> historyKey(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await pumpRealAsync(tester, const Duration(milliseconds: 180));
      await tester.pumpAndSettle();
    }

    Future<void> dismissNotices(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    }

    testWidgets('the selection layer: the pen adds, the eraser removes, the '
        'bucket adds, each one undo step; other tools refuse; reset ends it', (
      tester,
    ) async {
      final s = await openCanvas(tester);
      final l10n = lookupAppLocalizations(const Locale('ja'));
      final row = find.byKey(const ValueKey('layerPanelSelectionLayer'));
      expect(row, findsOneWidget, reason: 'always on top of the palette');
      // Above every drawing layer's row. (The current layer's ︙ now sits
      // in the dock's header inspector, above this row, so the rows
      // themselves are what is compared.)
      final layerRows = find.descendant(
        of: find.byType(LayerPanel),
        matching: find.byWidgetPredicate(
          (w) =>
              w is ListTile &&
              w.key != const ValueKey('layerPanelSelectionLayer'),
        ),
      );
      for (final e in layerRows.evaluate()) {
        expect(
          tester.getRect(find.byWidget(e.widget)).top,
          greaterThan(tester.getRect(row).bottom - 1),
        );
      }
      expect(editsSelection(tester), isFalse);

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(editsSelection(tester), isTrue);
      expect(tester.widget<ListTile>(row).selected, isTrue);

      // The pen adds to the selection; the picture does not change.
      await tool(tester, find.byIcon(Icons.brush));
      expect(
        editsSelection(tester),
        isTrue,
        reason: 'choosing a tool keeps it',
      );
      final undoBefore = history.undoCount;
      await drag(tester, s.projectId, const [
        Offset(20, 40),
        Offset(60, 40),
        Offset(110, 40),
      ]);
      expect(selected(tester, 60, 40), isTrue, reason: 'the pen selected');
      expect(selected(tester, 60, 120), isFalse);
      expect(layerBytes(s.tiles, s.key), s.pixels, reason: 'not painted');
      expect(history.undoCount, undoBefore + 1, reason: 'one step');

      // Undo and redo bring the selection back and forth.
      await historyKey(tester, LogicalKeyboardKey.keyZ);
      expect(mask(tester), isNull);
      await historyKey(tester, LogicalKeyboardKey.keyY);
      expect(selected(tester, 60, 40), isTrue);

      // The eraser removes from it.
      await tool(tester, find.byTooltip('消しゴム'));
      await drag(tester, s.projectId, const [
        Offset(95, 10),
        Offset(95, 40),
        Offset(95, 70),
      ]);
      expect(selected(tester, 95, 40), isFalse, reason: 'erased');
      expect(selected(tester, 30, 40), isTrue, reason: 'the rest stays');
      expect(layerBytes(s.tiles, s.key), s.pixels);

      // The bucket adds the region it would fill.
      await tool(tester, find.byTooltip('バケツ（長押しでベタ/トーン切替）'));
      await tapAt(tester, s.projectId, const Offset(175, 115));
      expect(selected(tester, 175, 115), isTrue, reason: 'inside the square');
      expect(selected(tester, 220, 20), isFalse, reason: 'not outside it');
      expect(selected(tester, 30, 40), isTrue);
      expect(layerBytes(s.tiles, s.key), s.pixels);

      // The text tool cannot draw a selection, so it is hidden from the
      // toolbar while the selection layer is chosen (2026-12-18) and no
      // text layer can be added from here.
      final layerCount = projects
          .layersOf(s.projectId, projects.scenesOf(s.projectId).first.id, 0)
          .length;
      expect(
        find.descendant(
          of: find.byType(ToolbarWidget),
          matching: find.byIcon(Icons.text_fields),
        ),
        findsNothing,
      );
      expect(
        projects
            .layersOf(s.projectId, projects.scenesOf(s.projectId).first.id, 0)
            .length,
        layerCount,
      );

      // Filters do not open on the selection layer.
      await tester.tap(find.byIcon(Icons.settings).first);
      await tester.pumpAndSettle();
      final filterEntry = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(FilterSparkleIcon),
      );
      await tester.ensureVisible(filterEntry.first);
      await tester.pumpAndSettle();
      await tester.tap(filterEntry.first);
      await tester.pumpAndSettle();
      expect(find.byType(FilterPanel), findsNothing);
      expect(find.text(l10n.canvasSelectionLayerNotice), findsOneWidget);
      await dismissNotices(tester);

      // Choosing a drawing layer goes back to drawing the picture, with the
      // selection kept.
      final layerId = projects
          .layersOf(s.projectId, projects.scenesOf(s.projectId).first.id, 0)
          .first
          .id;
      // The drawing layer's row itself (in the dock its ︙ is in the
      // header inspector, not in the row).
      final layerRow = find.byWidgetPredicate(
        (w) => w is ListTile && w.key == ValueKey(layerId),
      );
      await tester.tap(layerRow.first, warnIfMissed: false);
      await tester.pumpAndSettle();
      if (editsSelection(tester)) {
        // The row's name, if a control in the row took the tap.
        await tester.tap(
          find
              .descendant(of: layerRow.first, matching: find.bySubtype<Text>())
              .first,
        );
        await tester.pumpAndSettle();
      }
      expect(editsSelection(tester), isFalse);
      expect(selected(tester, 30, 40), isTrue);

      // 「選択範囲をリセット」 ends the selection. It and
      // 「選択範囲を反転」 are direct buttons at the right of the row;
      // there is no ︙ menu to open first.
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(editsSelection(tester), isTrue);
      expect(
        find.byKey(const ValueKey('layerPanelSelectionLayerMenu')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.byTooltip(l10n.layerPanelSelectionReset),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.byTooltip(l10n.canvasInvertSelectionTooltip),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('selectionLayerReset')));
      await pumpRealAsync(tester, const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(mask(tester), isNull, reason: 'the selection ended');
      expect(editsSelection(tester), isFalse);
      expect(tester.takeException(), isNull);
      await dismissNotices(tester);
    });

    testWidgets('変形適用 keeps the selection; the pen then draws inside it, '
        'and 描画内容をクリア clears inside it', (tester) async {
      final s = await openCanvas(tester);
      final l10n = lookupAppLocalizations(const Locale('ja'));
      await tool(tester, find.byIcon(Icons.highlight_alt));
      // A lasso round 20..100 × 20..100.
      await drag(tester, s.projectId, const [
        Offset(20, 20),
        Offset(100, 20),
        Offset(100, 100),
        Offset(20, 100),
        Offset(20, 20),
      ]);
      expect(selected(tester, 60, 60), isTrue);
      expect(selected(tester, 140, 60), isFalse);

      await tester.tap(
        find.text(l10n.canvasSelectionApplyButton).hitTestable(),
      );
      await pumpRealAsync(tester, const Duration(milliseconds: 160));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CanvasArea>(find.byType(CanvasArea)).currentTool,
        DrawingTool.pen,
      );
      expect(find.byType(ToolbarWidget), findsOneWidget);
      expect(selected(tester, 60, 60), isTrue, reason: '適用 keeps it');

      // The pen draws only inside the kept selection.
      await drag(tester, s.projectId, const [
        Offset(40, 60),
        Offset(90, 60),
        Offset(140, 60),
      ]);
      final drawn = layerBytes(s.tiles, s.key);
      expect(drawn[(60 * _w + 60) * 4 + 3], greaterThan(0));
      expect(
        drawn[(60 * _w + 130) * 4 + 3],
        0,
        reason: 'outside the selection',
      );

      // 描画内容をクリア clears inside the selection only, as one step.
      final undoBefore = history.undoCount;
      final layerId = projects
          .layersOf(s.projectId, projects.scenesOf(s.projectId).first.id, 0)
          .first
          .id;
      await tester.tap(find.byKey(ValueKey('canvasLayerMenu_$layerId')));
      await tester.pumpAndSettle();
      final clear = find.byKey(const ValueKey('layerOptionsClear'));
      await tester.ensureVisible(clear);
      await tester.pumpAndSettle();
      expect(
        tester.widget<ListTile>(clear).subtitle,
        isNotNull,
        reason: 'it says only the selection is cleared',
      );
      await tester.tap(clear);
      await tester.pumpAndSettle();
      // 破壊的操作なので確認ダイアログが出る。取り消すと絵はそのまま。
      expect(
        find.text(l10n.layerPanelClearConfirmBodyInSelection),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.commonCancel));
      await tester.pumpAndSettle();
      expect(layerBytes(s.tiles, s.key), drawn);
      expect(history.undoCount, undoBefore);
      await tester.tap(find.byKey(ValueKey('canvasLayerMenu_$layerId')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(clear);
      await tester.pumpAndSettle();
      await tester.tap(clear);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('layerClearConfirm')));
      await pumpRealAsync(tester, const Duration(milliseconds: 160));
      await tester.pumpAndSettle();
      final cleared = layerBytes(s.tiles, s.key);
      expect(cleared[(60 * _w + 60) * 4 + 3], 0, reason: 'cleared inside');
      expect(
        cleared[(90 * _w + 175) * 4 + 3],
        255,
        reason: 'the square outside the selection is kept',
      );
      expect(history.undoCount, undoBefore + 1);
      await historyKey(tester, LogicalKeyboardKey.keyZ);
      expect(layerBytes(s.tiles, s.key), drawn);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the layer ⋮ 「選択範囲にする」 makes a selection from the '
        'layer’s opaque pixels (owner’s decision, 2026-12-07)', (tester) async {
      final s = await openCanvas(tester);
      final l10n = lookupAppLocalizations(const Locale('ja'));
      expect(mask(tester), isNull);
      final layerId = projects
          .layersOf(s.projectId, projects.scenesOf(s.projectId).first.id, 0)
          .first
          .id;
      await tester.tap(find.byKey(ValueKey('canvasLayerMenu_$layerId')));
      await tester.pumpAndSettle();
      final item = find.byKey(const ValueKey('layerOptionsSelectionFromLayer'));
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      expect(find.text(l10n.layerPanelMenuSelectionFromLayer), findsOneWidget);
      await tester.tap(item);
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      // The red square outline (150..200 × 90..140) is selected;
      // the transparent inside and outside are not.
      expect(mask(tester), isNotNull);
      expect(selected(tester, 150, 90), isTrue, reason: 'on the outline');
      expect(selected(tester, 200, 140), isTrue, reason: 'on the outline');
      expect(selected(tester, 175, 115), isFalse, reason: 'inside is empty');
      expect(selected(tester, 10, 10), isFalse, reason: 'outside is empty');
      expect(tester.takeException(), isNull);
    });
  });

  // The palette alone, phone-sized, in long and wide languages and large
  // text: the pinned row stays on top while the list scrolls; its
  // reset/invert buttons and the layer's 描画内容をクリア.
  for (final (locale, scale) in [
    ('ja', 1.0),
    ('ja', 2.0),
    ('fr', 1.0),
    ('fr', 2.0),
    ('ko', 2.0),
    ('zh', 1.0),
  ]) {
    testWidgets('the pinned selection layer row ($locale, text x$scale)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'language': locale});
      tester.view.physicalSize = const Size(1080, 2280);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadAppFonts(tester);
      final l10n = lookupAppLocalizations(Locale(locale));
      final providers = (await tester.runAsync(buildAppProviders))!;
      final shot = GlobalKey();
      final selection = ValueNotifier<Uint8List?>(null);
      addTearDown(selection.dispose);
      var active = false;
      var chosen = 0, reset = 0, inverted = 0;
      Widget app(Widget body) => MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            theme: context.watch<ThemeService>().themeData,
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => RepaintBoundary(
              key: shot,
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
            ),
            home: Scaffold(body: body),
          ),
        ),
      );
      await tester.pumpWidget(app(const SizedBox()));
      await tester.pumpAndSettle();
      final service = tester
          .element(find.byType(Scaffold))
          .read<ProjectService>();
      final project = (await tester.runAsync(
        () => service.createProject(
          name: 'pinned',
          fps: 12,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: _w,
          exportHeight: _h,
        ),
      ))!;
      final sceneId = service.scenesOf(project.id).first.id;
      for (var i = 0; i < 14; i++) {
        service.addLayer(
          projectId: project.id,
          sceneId: sceneId,
          frameIndex: 0,
          type: LayerType.normal,
          name: 'layer $i',
        );
      }
      final text = service.addTextLayer(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: 0,
        text: 'A',
        position: const Offset(10, 10),
        nameFor: (n) => 'text $n',
      );
      final drawing = service
          .layersOf(project.id, sceneId, 0)
          .firstWhere((l) => l.type == LayerType.normal);

      await tester.pumpWidget(
        app(
          SizedBox(
            width: 360,
            height: 560,
            child: ValueListenableBuilder(
              valueListenable: selection,
              builder: (_, mask, _) => StatefulBuilder(
                builder: (context, setState) => LayerPanel(
                  onClose: () {},
                  projectId: project.id,
                  sceneId: sceneId,
                  frameIndex: 0,
                  selectionMask: mask,
                  selectionLayerActive: active,
                  onSelectSelectionLayer: () => setState(() {
                    active = true;
                    chosen++;
                  }),
                  onResetSelection: () => reset++,
                  onInvertSelection: () => inverted++,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final tag = '${locale}_x${scale.toStringAsFixed(0)}';
      Future<void> capture(String name) async {
        final dir = Directory('build/selection-layer')
          ..createSync(recursive: true);
        await tester.runAsync(() async {
          final render =
              shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: 1);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File(
            '${dir.path}/$name.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
        });
      }

      final row = find.byKey(const ValueKey('layerPanelSelectionLayer'));
      expect(row, findsOneWidget);
      expect(find.text(l10n.layerPanelSelectionLayerName), findsOneWidget);
      final rowRect = tester.getRect(row);
      expect(rowRect.height, greaterThanOrEqualTo(40));
      await capture('palette_$tag');

      // The list scrolls under it; the row does not move.
      final list = find.descendant(
        of: find.byType(LayerPanel),
        matching: find.byType(Scrollable),
      );
      await tester.drag(list.last, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getRect(row), rowRect, reason: 'pinned on top');
      await tester.drag(list.last, const Offset(0, 800));
      await tester.pumpAndSettle();

      // Nothing selected yet: the reset and invert buttons are at the
      // right of the row (no ︙ menu), named by their tooltips, and
      // pressing them does nothing — not even choose the row.
      expect(
        find.byKey(const ValueKey('layerPanelSelectionLayerMenu')),
        findsNothing,
      );
      final resetButton = find.byKey(const ValueKey('selectionLayerReset'));
      final invertButton = find.byKey(const ValueKey('selectionLayerInvert'));
      expect(resetButton, findsOneWidget);
      expect(invertButton, findsOneWidget);
      expect(
        find.descendant(
          of: row,
          matching: find.byTooltip(l10n.layerPanelSelectionReset),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.byTooltip(l10n.canvasInvertSelectionTooltip),
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(resetButton).right,
        lessThanOrEqualTo(tester.getRect(invertButton).left + 1),
        reason: 'reset, then invert, at the right of the row',
      );
      expect(tester.getRect(invertButton).right, closeTo(rowRect.right - 6, 1));
      await tester.tap(resetButton);
      await tester.tap(invertButton);
      await tester.pumpAndSettle();
      expect(reset, 0);
      expect(inverted, 0);
      expect(chosen, 0, reason: 'a disabled button does not choose the row');

      // Choose it, with a selection: the row is chosen and the menu works.
      final mask = Uint8List(_w * _h);
      for (var i = 0; i < mask.length ~/ 2; i++) {
        mask[i] = 255;
      }
      selection.value = mask;
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(chosen, 1);
      expect(tester.widget<ListTile>(row).selected, isTrue);
      final thumb = tester.widget<CustomPaint>(
        find.descendant(of: row, matching: find.byType(CustomPaint)).first,
      );
      expect((thumb.painter as dynamic).mask, same(mask));
      await capture('palette_chosen_$tag');
      await capture('palette_buttons_$tag');
      await tester.tap(find.byKey(const ValueKey('selectionLayerInvert')));
      await tester.pumpAndSettle();
      expect(inverted, 1);
      await tester.tap(find.byKey(const ValueKey('selectionLayerReset')));
      await tester.pumpAndSettle();
      expect(reset, 1);

      // A text layer has no 描画内容をクリア; a drawing layer has it, with
      // the note that only the selection is cleared.
      Future<void> openMenu(String layerId) async {
        final menu = find.byKey(ValueKey('canvasLayerMenu_$layerId'));
        await tester.ensureVisible(menu);
        await tester.pumpAndSettle();
        await tester.tap(menu);
        await tester.pumpAndSettle();
      }

      const clear = ValueKey('layerOptionsClear');
      await openMenu(text.id);
      expect(find.byKey(clear), findsNothing);
      Navigator.of(tester.element(find.byType(BottomSheet).last)).pop();
      await tester.pumpAndSettle();
      await openMenu(drawing.id);
      await tester.ensureVisible(find.byKey(clear));
      await tester.pumpAndSettle();
      expect(find.byKey(clear), findsOneWidget);
      final size = tester.getSize(find.byKey(clear));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(
        tester.widget<ListTile>(find.byKey(clear)).subtitle,
        isNotNull,
        reason: 'with a selection, it says only the selection is cleared',
      );
      await capture('layer_menu_clear_$tag');
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.byType(BottomSheet).last)).pop();
      await tester.pumpAndSettle();
    });
  }
}
