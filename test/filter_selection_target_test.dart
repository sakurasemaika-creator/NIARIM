// 選択範囲そのもの（選択レイヤー）を対象にした描画フィルターの制限
// （所有者の決定、2026-12-07）。
//
// - 選択範囲そのものには、形を変えるフィルターだけが使える
//   （[filterAppliesToSelection]）：ぼかしで縁をやわらげる、ゆがませる、
//   ドット絵にする、など。
// - 色だけを変えるもの、新しいレイヤーへ描くもの、範囲の外へ影響するものは
//   選択範囲には効かないので、対象が選択レイヤーの間は一覧に出さない。
// - 使えるものを選んで適用すると、選択レイヤーの画素（＝選択範囲の形）が
//   変わる。使えないものは選べず、開いたまま対象が変わっても適用できない。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/pick_filter_card.dart';
import 'helpers/pump_real_async.dart';

const _w = 220;
const _h = 220;

/// The selection layer's pixels, read back from its tiles.
Uint8List _layerBytes(TileManager tm, String key) {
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

/// A hard-edged opaque black rectangle: the selection, as a layer.
Uint8List _maskPixels() {
  final rgba = Uint8List(_w * _h * 4);
  for (var y = 60; y < 160; y++) {
    for (var x = 60; x < 160; x++) {
      final i = (y * _w + x) * 4;
      rgba[i] = 0;
      rgba[i + 1] = 0;
      rgba[i + 2] = 0;
      rgba[i + 3] = 255;
    }
  }
  return rgba;
}

int _alpha(Uint8List data, int x, int y) => data[(y * _w + x) * 4 + 3];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('filterAppliesToSelection', () {
    test('only the kinds that reshape the coverage apply to a selection', () {
      const applies = {
        FilterKind.gaussianBlur,
        FilterKind.lensBlur,
        FilterKind.fisheye,
        FilterKind.lensDistortion,
        FilterKind.pixelate,
        FilterKind.mosaic,
      };
      for (final kind in FilterKind.values) {
        expect(
          filterAppliesToSelection(kind),
          applies.contains(kind),
          reason: kind.name,
        );
      }
    });
  });

  group('FilterPanel with the selection itself as the target', () {
    late AppLocalizations l10n;
    late ProjectService ps;
    late FilterService fs;
    String? projectId;
    String? sceneId;
    String? selectionLayerId;
    late TileManager tm;

    Future<void> pumpPanel(
      WidgetTester tester, {
      required bool targetIsSelection,
    }) async {
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tempDir = Directory.systemTemp.createTempSync(
        'niarim_selection_filter_',
      );
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, null),
      );
      SharedPreferences.setMockInitialValues({});
      l10n = lookupAppLocalizations(const Locale('ja'));
      final providers = (await tester.runAsync(buildAppProviders))!;
      BuildContext? providerContext;
      final show = ValueNotifier(true);
      addTearDown(show.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: providers,
          child: Builder(
            builder: (context) {
              providerContext = context;
              return MaterialApp(
                theme: context.watch<ThemeService>().themeData,
                locale: const Locale('ja'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: Center(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: show,
                      builder: (_, visible, _) {
                        if (!visible || projectId == null) {
                          return const SizedBox();
                        }
                        return FilterPanel(
                          projectId: projectId!,
                          sceneId: sceneId!,
                          layerId: selectionLayerId,
                          targetIsSelection: targetIsSelection,
                          frameIndex: 0,
                          onClose: () => show.value = false,
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      final context = providerContext!;
      ps = context.read<ProjectService>();
      fs = context.read<FilterService>();
      final project = (await tester.runAsync(
        () => ps.createProject(
          name: 'selection-filter',
          fps: 12,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: _w,
          exportHeight: _h,
        ),
      ))!;
      projectId = project.id;
      sceneId = ps.scenesOf(project.id).first.id;
      final selection = ps.addLayer(
        projectId: project.id,
        sceneId: sceneId!,
        frameIndex: 0,
        type: LayerType.selection,
        name: 'selection',
      );
      selectionLayerId = selection.id;
      tm = ps.tileManagerOf(project.id);
      tm.replaceLayerPixels(
        ps.tileKeyFor(project.id, sceneId!, 0, selectionLayerId!),
        _maskPixels(),
      );
      // The panel only mounts once this builder re-runs: the ids were set
      // after the first build, so notify it here (as in
      // auto_lineart_panel_state_test.dart).
      show.notifyListeners();
      await tester.pump();
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
    }

    /// Scrolls the tile grid to the card for [filterId] without tapping it.
    Future<void> showCard(WidgetTester tester, String filterId) async {
      await tester.pump();
      final card = find.byKey(ValueKey('filter-card-$filterId'));
      // Dragging the grid (scrollUntilVisible) does not reliably reach a
      // card: a drag that starts on a card may not move the grid the full
      // delta, and ten drags of 120px need not cover the whole gallery
      // (the card checked after scrolling down can also sit above the
      // current position). Walk the grid's own scroll position from the
      // top to the bottom in half-viewport steps instead, so every card
      // that is listed is built at some step.
      final scrollable = find.descendant(
        of: find.byKey(const ValueKey('filter-tile-grid')),
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(scrollable).position;
      var offset = position.minScrollExtent;
      while (card.evaluate().isEmpty) {
        position.jumpTo(offset);
        await tester.pump();
        if (card.evaluate().isNotEmpty || offset >= position.maxScrollExtent) {
          break;
        }
        offset = (offset + position.viewportDimension / 2).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
      }
      expect(
        card,
        findsOneWidget,
        reason: '$filterId is not listed in the filter gallery',
      );
      await tester.ensureVisible(card);
      await tester.pump();
    }

    testWidgets('only the reshaping filters are listed, with the note', (
      tester,
    ) async {
      await pumpPanel(tester, targetIsSelection: true);

      expect(find.text(l10n.filterSelectionTargetNote), findsOneWidget);
      // The catalog itself is loaded before the list is checked: an empty
      // gallery would hide every card without any other sign.
      expect(
        fs.galleryFilters.map((f) => f.id),
        containsAll(['Filter0001', 'Filter0002', 'Filter0015', 'Filter0017']),
      );
      expect(find.byKey(const ValueKey('filter-tile-grid')), findsOneWidget);

      // The six that apply to a selection.
      for (final id in [
        'Filter0001', // ガウスぼかし
        'Filter0002', // レンズぼかし
        'Filter0015', // 魚眼レンズ
        'Filter0017', // 眼鏡断層
        'Filter0018', // ドット絵
        'Filter0026', // モザイク
      ]) {
        await showCard(tester, id);
        expect(
          find.byKey(ValueKey('filter-card-$id')),
          findsOneWidget,
          reason: id,
        );
      }
      // Colour-only, layer-generating and out-of-range filters are hidden.
      for (final id in [
        'Filter0003', // アニメ風加工
        'Filter0004', // トーンカーブ
        'Filter0005', // レベル補正
        'Filter0006', // 縁取り
        'Filter0007', // シャープ
        'Filter0008', // アンシャープマスク
        'Filter0009', // 周辺減光
        'Filter0010', // フィルムグレイン
        'Filter0011', // レトロアニメ
        'Filter0012', // ブラウン管
        'Filter0014', // 二値化
        'Filter0016', // 色収差
        'Filter0019', // 質感変更
        'Filter0020', // 背景馴染ませ
        'Filter0021', // 墨溜まり
        'Filter0022', // プリズム
        'Filter0023', // 自動線画
        'Filter0024', // VHSノイズ
        'Filter0025', // 色反転
        'Filter0027', // ノイズ
        'Filter0028', // 球体陰影
        'Filter0029', // 水彩境界
        'Filter0030', // モニター風
        'Filter0031', // バリューフィルター
      ]) {
        expect(
          find.byKey(ValueKey('filter-card-$id')),
          findsNothing,
          reason: id,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('an applicable filter applies: blur feathers the selection', (
      tester,
    ) async {
      await pumpPanel(tester, targetIsSelection: true);

      final before = _layerBytes(
        tm,
        ps.tileKeyFor(projectId!, sceneId!, 0, selectionLayerId!),
      );
      // The selection is painted before the filter runs.
      expect(_alpha(before, 110, 110), 255);
      expect(_alpha(before, 59, 110), 0);

      await pickFilterCard(tester, 'Filter0001');
      await tester.pump(const Duration(milliseconds: 300));
      expect(fs.currentFilter?.kind, FilterKind.gaussianBlur);

      await tester.tap(find.byKey(const ValueKey('filter-apply-button')));
      await pumpRealAsync(tester, const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      // Applying returns to the catalog: the filter ran to completion.
      expect(fs.currentFilter, isNull);

      final after = _layerBytes(
        tm,
        ps.tileKeyFor(projectId!, sceneId!, 0, selectionLayerId!),
      );
      // The hard edge is feathered: just outside the rectangle the
      // coverage is now partial, the middle stays solid, far away stays 0.
      expect(_alpha(after, 59, 110), greaterThan(0));
      expect(_alpha(after, 59, 110), lessThan(255));
      expect(_alpha(after, 110, 110), 255);
      expect(_alpha(after, 30, 110), 0);
    });

    testWidgets('an inapplicable open filter cannot be applied', (
      tester,
    ) async {
      await pumpPanel(tester, targetIsSelection: true);
      final before = _layerBytes(
        tm,
        ps.tileKeyFor(projectId!, sceneId!, 0, selectionLayerId!),
      );

      // A tone curve opened another way (a docked panel, a saved edit)
      // while the selection is the target: Apply is off, and nothing
      // changes even if it is pressed.
      fs.selectFilter('Filter0004');
      await tester.pump();
      await pumpRealAsync(tester, const Duration(milliseconds: 300));
      expect(fs.currentFilter?.kind, FilterKind.toneCurve);
      final apply = tester.widget<FilledButton>(
        find.byKey(const ValueKey('filter-apply-button')),
      );
      expect(apply.onPressed, isNull);

      final after = _layerBytes(
        tm,
        ps.tileKeyFor(projectId!, sceneId!, 0, selectionLayerId!),
      );
      expect(after, orderedEquals(before));
      expect(tester.takeException(), isNull);
    });

    testWidgets('without the selection as the target, all filters are listed', (
      tester,
    ) async {
      await pumpPanel(tester, targetIsSelection: false);

      expect(find.text(l10n.filterSelectionTargetNote), findsNothing);
      await showCard(tester, 'Filter0004');
      expect(
        find.byKey(const ValueKey('filter-card-Filter0004')),
        findsOneWidget,
      );
      await showCard(tester, 'Filter0006');
      expect(
        find.byKey(const ValueKey('filter-card-Filter0006')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
