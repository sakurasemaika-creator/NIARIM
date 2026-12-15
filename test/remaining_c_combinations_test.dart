// 残作業C（2026-12-15）: 前回未実施の組み合わせ。
// キャンバス/タイムライン/保存ツリー本体 × 7言語 × 21幅（境界±1）、
// 開いたまま言語切替・リサイズ、代表幅での連続操作（描画中リサイズ、
// 再生中フレーム削除＋FPS変更、スロット連打、フィルター適用中言語切替）。
// 実エンコード中書き出し・破損データは後半。キャプチャは
// REMAINING_C_CAPTURE_DIR 指定時のみ書き出す。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' hide Layer;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/screens/save_tree/save_management_screen.dart';
import 'package:niarim/screens/save_tree/save_tree_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';
import 'helpers/pump_real_async.dart';

const _locales = <Locale>[
  Locale('ja'),
  Locale('en'),
  Locale('es'),
  Locale('fr'),
  Locale('ko'),
  Locale('zh'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
];

String _localeName(Locale l) =>
    l.scriptCode == null ? l.languageCode : '${l.languageCode}_${l.scriptCode}';

const _widths = <double>[
  319, 320, 321, 359, 360, 361, 389, 390, 391, 833, 834, 835, //
  843, 844, 845, 1023, 1024, 1025, 1439, 1440, 1441,
];

Size _sizeFor(double width) {
  if (width >= 843 && width <= 845) return Size(width, 390);
  if (width >= 1023) return Size(width, 900);
  if (width >= 833) return Size(width, 1112);
  return Size(width, 844);
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  final dir = Platform.environment['REMAINING_C_CAPTURE_DIR'];
  if (dir == null || dir.isEmpty) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// 画面を開いたまま言語・幅だけ替える土台。プロジェクトは1つ作る。
class _Harness {
  _Harness(this.tester);
  final WidgetTester tester;
  final boundaryKey = GlobalKey();
  final locale = ValueNotifier<Locale>(const Locale('ja'));
  final open = ValueNotifier<String?>(null);
  late final List<SingleChildWidget> providers;
  late ProjectService projects;
  late SaveTreeService saves;
  late String projectId;
  late String sceneId;

  Future<void> start(Widget Function(String projectId) screen) async {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'language': 'ja',
    });
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(locale.dispose);
    addTearDown(open.dispose);
    providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) {
            projects = context.read<ProjectService>();
            saves = context.read<SaveTreeService>();
            return ValueListenableBuilder<Locale>(
              valueListenable: locale,
              builder: (_, loc, _) => MaterialApp(
                locale: loc,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: RepaintBoundary(
                  key: boundaryKey,
                  child: ValueListenableBuilder<String?>(
                    valueListenable: open,
                    builder: (_, id, _) =>
                        id == null ? const SizedBox.expand() : screen(id),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    final project = (await tester.runAsync(
      () => projects.createProject(
        name: '残作業C🎉\nとても長い名前のプロジェクトです',
        exportWidth: 128,
        exportHeight: 96,
        fps: 12,
        durationSeconds: 2,
        backgroundColor: 0xFFFFFFFF,
      ),
    ))!;
    projectId = project.id;
    sceneId = projects.scenesOf(projectId).first.id;
    tester.view.physicalSize = _sizeFor(390);
    open.value = projectId;
    await pumpRealAsync(tester, const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull, reason: 'initial open');
  }

  Future<void> show(Locale loc, double width, String label) async {
    locale.value = loc;
    tester.view.physicalSize = _sizeFor(width);
    await tester.pump();
    await tester.pump();
    expect(
      tester.takeException(),
      isNull,
      reason: '$label ${_localeName(loc)} width=$width',
    );
  }

  Future<void> close() async {
    open.value = null;
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  testWidgets(
    'canvas body: 7 locales x 21 widths while open, draw+resize+undo rapid',
    (tester) async {
      final h = _Harness(tester);
      await h.start((id) => CanvasScreen(projectId: id));
      for (final loc in _locales) {
        for (final width in _widths) {
          await h.show(loc, width, 'canvas');
          if ((loc.languageCode == 'ja' &&
                  (width == 320 || width == 390 || width == 844)) ||
              (loc.languageCode == 'fr' && width == 1440)) {
            await _capture(
              tester,
              h.boundaryKey,
              'canvas_${_localeName(loc)}_${width.toInt()}',
            );
          }
        }
        // 代表幅: 描画ジェスチャ中リサイズ＋ツール飛び出し連打＋Undo/Redo連打。
        for (final width
            in (loc.languageCode == 'ja' || loc.languageCode == 'fr')
                ? const [320.0, 390.0, 844.0, 1440.0]
                : const [390.0, 844.0]) {
          await h.show(loc, width, 'canvas ops');
          final area = find.byType(CanvasArea);
          if (area.evaluate().isNotEmpty) {
            final rect = tester.getRect(area.first);
            final gesture = await tester.startGesture(
              rect.center,
              kind: PointerDeviceKind.mouse,
            );
            for (var i = 1; i <= 4; i++) {
              await gesture.moveTo(rect.center + Offset(i * 6.0, i * 3.0));
              // 描画の途中で回転相当のリサイズ。
              tester.view.physicalSize = _sizeFor(i.isEven ? 844 : width);
              await tester.pump();
            }
            await gesture.up();
            await pumpRealAsync(tester, const Duration(milliseconds: 60));
            tester.view.physicalSize = _sizeFor(width);
            await tester.pump();
          }
          for (final key in const [
            'toolbarPenFlyout',
            'toolbarBucketFlyout',
            'toolbarShapeFlyout',
            'pcCanvasUndo',
            'pcCanvasRedo',
          ]) {
            final finder = find.byKey(ValueKey(key));
            if (finder.evaluate().isEmpty) continue;
            for (var i = 0; i < 5; i++) {
              await tester.tap(finder.first, warnIfMissed: false);
              await tester.pump();
            }
            // 飛び出しが開いたままなら外側を押して閉じる。
            await tester.tapAt(const Offset(4, 4));
            await tester.pump();
          }
          // Ctrl+Z / Ctrl+Y 高速交互。
          for (var i = 0; i < 6; i++) {
            await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
            await tester.sendKeyEvent(
              i.isEven ? LogicalKeyboardKey.keyZ : LogicalKeyboardKey.keyY,
            );
            await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
            await tester.pump();
          }
          expect(
            tester.takeException(),
            isNull,
            reason: 'canvas ops ${_localeName(loc)} width=$width',
          );
        }
      }
      await h.close();
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  testWidgets(
    'timeline body: 7 locales x 21 widths, play+delete/add frame+resize',
    (tester) async {
      final h = _Harness(tester);
      await h.start((id) => TimelineScreen(projectId: id));
      for (final loc in _locales) {
        for (final width in _widths) {
          await h.show(loc, width, 'timeline');
          if ((loc.languageCode == 'ja' &&
                  (width == 320 || width == 844 || width == 1440)) ||
              (loc.languageCode == 'ko' && width == 390)) {
            await _capture(
              tester,
              h.boundaryKey,
              'timeline_${_localeName(loc)}_${width.toInt()}',
            );
          }
        }
        for (final width
            in (loc.languageCode == 'ja' || loc.languageCode == 'fr')
                ? const [320.0, 390.0, 844.0, 1440.0]
                : const [390.0, 844.0]) {
          await h.show(loc, width, 'timeline ops');
          final play = find.byKey(const Key('timelinePlayPauseButton'));
          // 再生開始（あれば）。
          if (play.evaluate().isNotEmpty) {
            await tester.tap(play.first, warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 120));
          }
          // 再生中にフレーム削除＋FPS変更＋リサイズ（3手以上）。
          final before = h.projects.frameCount(h.projectId, h.sceneId);
          if (before > 2) {
            h.projects.removeFrame(h.projectId, h.sceneId, before - 1);
          }
          await tester.pump(const Duration(milliseconds: 120));
          // 作品FPSは作成後不変（変更経路なし）。代わりに再生中フレーム
          // 追加も行い、再生タイマーが範囲外を指さないことを見る。
          h.projects.addFrame(h.projectId, h.sceneId);
          h.projects.addFrame(h.projectId, h.sceneId);
          await tester.pump(const Duration(milliseconds: 120));
          tester.view.physicalSize = _sizeFor(width == 844 ? 390 : 844);
          await tester.pump(const Duration(milliseconds: 120));
          tester.view.physicalSize = _sizeFor(width);
          await tester.pump();
          // 再生/停止連打×5。
          if (play.evaluate().isNotEmpty) {
            for (var i = 0; i < 5; i++) {
              await tester.tap(play.first, warnIfMissed: false);
              await tester.pump(const Duration(milliseconds: 50));
            }
            // 止まった状態に戻す（偶数回で開始状態、最後に1回で停止側へ）。
            await tester.tap(play.first, warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 80));
          }
          for (final key in const [
            'timelineLoopButton',
            'pcCommandTimelineZoomIn',
            'pcCommandTimelineZoomOut',
            'pcCommandUndo',
            'pcCommandRedo',
          ]) {
            final finder = find.byKey(ValueKey(key));
            final byKey = finder.evaluate().isNotEmpty
                ? finder
                : find.byKey(Key(key));
            if (byKey.evaluate().isEmpty) continue;
            for (var i = 0; i < 3; i++) {
              await tester.tap(byKey.first, warnIfMissed: false);
              await tester.pump();
            }
          }
          expect(
            h.projects.frameCount(h.projectId, h.sceneId),
            greaterThanOrEqualTo(1),
            reason: 'last frame survives ${_localeName(loc)} $width',
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'timeline ops ${_localeName(loc)} width=$width',
          );
        }
      }
      await h.close();
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  testWidgets(
    'save tree + slots: 7 locales x 21 widths, slot spam + back spam',
    (tester) async {
      final h = _Harness(tester);
      var treeMode = true;
      await h.start(
        (id) => treeMode
            ? SaveTreeScreen(projectId: id)
            : SaveManagementScreen(projectId: id),
      );
      for (final mode in const [true, false]) {
        treeMode = mode;
        h.saves.setTreeMode(mode);
        // 画面を作り直してモードを反映。
        h.open.value = null;
        await tester.pump();
        h.open.value = h.projectId;
        await pumpRealAsync(tester, const Duration(milliseconds: 400));
        for (final loc in _locales) {
          // ツリーは21幅、スロットは境界7幅（上部バーは既存テストで網羅）。
          for (final width
              in mode
                  ? _widths
                  : const [319.0, 320.0, 321.0, 843.0, 844.0, 845.0, 1440.0]) {
            await h.show(loc, width, mode ? 'save tree' : 'save slots');
            if (loc.languageCode == 'ja' && width == 320) {
              await _capture(
                tester,
                h.boundaryKey,
                '${mode ? 'savetree' : 'saveslots'}_ja_320',
              );
            }
          }
          for (final width in const [320.0, 844.0, 1440.0]) {
            await h.show(loc, width, 'save ops');
            // スロット連打（スロット表示のとき）。
            for (var slot = 0; slot < 3; slot++) {
              final finder = find.byKey(ValueKey('manual-save-slot-$slot'));
              if (finder.evaluate().isEmpty) continue;
              for (var i = 0; i < 3; i++) {
                await tester.tap(finder.first, warnIfMissed: false);
                await tester.pump(const Duration(milliseconds: 60));
              }
              // ダイアログが開いたら戻る連打＋リサイズで閉じる。
              tester.view.physicalSize = _sizeFor(390);
              await tester.pump();
              for (var i = 0; i < 3; i++) {
                await tester.binding.handlePopRoute();
                await tester.pump(const Duration(milliseconds: 60));
              }
              tester.view.physicalSize = _sizeFor(width);
              await tester.pump();
              if (find.byType(AlertDialog).evaluate().isNotEmpty) {
                await tester.tapAt(const Offset(4, 4));
                await tester.pump(const Duration(milliseconds: 100));
              }
            }
            expect(
              tester.takeException(),
              isNull,
              reason: 'save ops mode=$mode ${_localeName(loc)} width=$width',
            );
          }
        }
      }
      await h.close();
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  testWidgets(
    'filter panel: apply/undo/redo spam + locale switch + resize while open',
    (tester) async {
      final h = _Harness(tester);
      String? layerId;
      await h.start((id) {
        layerId ??= h.projects.scenesOf(id).first.frames.first.layers.first.id;
        return Scaffold(
          body: FilterPanel(
            projectId: id,
            sceneId: h.sceneId,
            layerId: layerId,
            frameIndex: 0,
            onClose: () {},
          ),
        );
      });
      for (final loc in _locales) {
        for (final width in const [
          319.0, 320.0, 321.0, 389.0, 390.0, 391.0, //
          843.0, 844.0, 845.0, 1439.0, 1440.0, 1441.0,
        ]) {
          await h.show(loc, width, 'filter panel');
        }
        // フィルター項目を選ぶ→編集中に言語切替＋リサイズ→適用連打→
        // Undo/Redo連打（3手以上）。適用ボタンが無い一覧状態で終わらない。
        await h.show(loc, 390, 'filter ops');
        final panelContext = tester.element(find.byType(FilterPanel));
        final firstFilter = panelContext.read<FilterService>().filters.first;
        final card = find.byKey(ValueKey('filter-card-${firstFilter.id}'));
        final gallery = find.byKey(const ValueKey('filter-tile-grid'));
        if (gallery.evaluate().isNotEmpty) {
          await tester.scrollUntilVisible(
            card,
            120,
            scrollable: find.descendant(
              of: gallery,
              matching: find.byType(Scrollable),
            ),
          );
          await Scrollable.ensureVisible(tester.element(card), alignment: .5);
          await tester.pump();
          await tester.tap(card);
          await pumpRealAsync(tester, const Duration(milliseconds: 150));
        }
        final apply = find.byKey(const ValueKey('filter-apply-button'));
        expect(
          apply.evaluate(),
          isNotEmpty,
          reason: 'filter selected ${_localeName(loc)}',
        );
        // スライダーがあれば編集中に動かす。
        final slider = find.byType(Slider);
        if (slider.evaluate().isNotEmpty) {
          await tester.ensureVisible(slider.first);
          await tester.pump();
          await tester.drag(slider.first, const Offset(40, 0));
          await tester.pump();
        }
        // 編集中の言語切替＋リサイズ。
        h.locale.value = loc.languageCode == 'ja'
            ? const Locale('fr')
            : const Locale('ja');
        tester.view.physicalSize = _sizeFor(844);
        await tester.pump();
        h.locale.value = loc;
        tester.view.physicalSize = _sizeFor(390);
        await tester.pump();
        expect(
          apply.evaluate(),
          isNotEmpty,
          reason: 'filter edit survives locale+resize ${_localeName(loc)}',
        );
        // 適用で編集が閉じる場合があるため、ある間だけ連打する。
        for (var i = 0; i < 3; i++) {
          if (apply.evaluate().isEmpty) break;
          await tester.tap(apply.first, warnIfMissed: false);
          await pumpRealAsync(tester, const Duration(milliseconds: 80));
        }
        for (final key in const ['filter-undo-button', 'filter-redo-button']) {
          final finder = find.byKey(ValueKey(key));
          if (finder.evaluate().isEmpty) continue;
          for (var i = 0; i < 5; i++) {
            await tester.tap(finder.first, warnIfMissed: false);
            await tester.pump();
          }
        }
        final back = find.byKey(const ValueKey('filter-back-to-list'));
        if (back.evaluate().isNotEmpty) {
          await tester.tap(back.first, warnIfMissed: false);
          await tester.pump();
        }
        if (loc.languageCode == 'ja') {
          await _capture(tester, h.boundaryKey, 'filter_ja_390');
        }
        expect(
          tester.takeException(),
          isNull,
          reason: 'filter ops ${_localeName(loc)}',
        );
      }
      await h.close();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
