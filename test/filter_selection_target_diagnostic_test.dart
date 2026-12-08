// filter_selection_target の診断テスト（#1160 失敗の切り分け用）。
//
// 背景：フルテスト #1160 で
// test/filter_selection_target_test.dart の
// 「only the reshaping filters are listed, with the note」が失敗した。
// showCard(Filter0001) 内の scrollUntilVisible が 50 回送ってもカードを
// 見つけられず、最後の Scrollable.ensureVisible(element(finder)) で
// 「Bad state: No element」になった。静的にはカードが作られるはずなのに
// CI では現れない。なお同じ #1160 では同ファイルの他の 3 テストは通り、
// 直後のテストでは同じ scrollUntilVisible で Filter0001 が見つかって
// いるため、スクロールの仕組み自体ではなく最初のテストの初回時点の
// 状態が疑わしい。
//
// このテストは合否を問わない。同じ単独パネル（targetIsSelection: true）
// を出し、以下を debugPrint で 1 回の実行で出す：
//   (a) fs.galleryFilters の id
//   (b) 6件の期待 id ごとのカード有無（スクロール前）＋2秒待って再確認
//   (c) グリッドの ScrollableState（pixels、maxScrollExtent、viewportDimension）
//   (d) jumpTo(0)＋pump で Filter0001 が出るか（＋ jumpTo(max)）
//   (e) 1回 drag 前後の pixels
//   (f) 元の scrollUntilVisible 呼び出しの再現（失敗しても続ける）
// 各 probe は try/catch で囲み、途中で落ちないようにする。
// 製品コードは一切触らない。出力は `[DIAG filter_selection_target]` で
// grep できる。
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

import 'helpers/pump_real_async.dart';

const _w = 220;
const _h = 220;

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FilterPanel selection-target diagnostic', () {
    late AppLocalizations l10n;
    late ProjectService ps;
    late FilterService fs;
    String? projectId;
    String? sceneId;
    String? selectionLayerId;
    late TileManager tm;

    // test/filter_selection_target_test.dart の pumpPanel と同一の手順
    // （同じ単独パネルを同じ条件で出すため、変更しないこと）。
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

    testWidgets('diagnostic: why Filter0001 never appears', (tester) async {
      await pumpPanel(tester, targetIsSelection: true);

      const expectedIds = <String>[
        'Filter0001', // ガウスぼかし
        'Filter0002', // レンズぼかし
        'Filter0015', // 魚眼レンズ
        'Filter0017', // 眼鏡断層
        'Filter0018', // ドット絵
        'Filter0026', // モザイク
      ];
      final gridFinder = find.byKey(const ValueKey('filter-tile-grid'));
      final scrollableFinder = find.descendant(
        of: gridFinder,
        matching: find.byType(Scrollable),
      );

      void diag(String message) =>
          debugPrint('[DIAG filter_selection_target] $message');

      Future<void> probe(String name, Future<void> Function() body) async {
        try {
          await body();
        } catch (e) {
          diag('$name: ERROR: $e');
        }
      }

      bool cardPresent(String id) =>
          find.byKey(ValueKey('filter-card-$id')).evaluate().isNotEmpty;

      // いま木に作られているカードの id 一覧（パネルの絞り込み後リストの
      // 観測値。GridView.builder は可視＋cacheExtent 分だけ作る）。
      List<String> builtCardIds() {
        final ids = <String>[];
        for (final element
            in find
                .byWidgetPredicate(
                  (widget) =>
                      widget.key is ValueKey<String> &&
                      (widget.key as ValueKey<String>).value.startsWith(
                        'filter-card-',
                      ),
                )
                .evaluate()) {
          ids.add((element.widget.key as ValueKey<String>).value);
        }
        return ids;
      }

      ScrollableState? scrollableState() {
        final matches = scrollableFinder.evaluate().length;
        diag('scrollable finder matches: $matches');
        if (matches != 1) return null;
        return tester.state<ScrollableState>(scrollableFinder);
      }

      void printScrollState(String label) {
        final state = scrollableState();
        if (state == null) {
          diag('$label: no unique ScrollableState');
          return;
        }
        final position = state.position;
        diag(
          '$label: pixels=${position.pixels} '
          'maxScrollExtent=${position.maxScrollExtent} '
          'viewportDimension=${position.viewportDimension} '
          'extentBefore=${position.extentBefore} '
          'extentAfter=${position.extentAfter}',
        );
      }

      // (a) カタログ側：galleryFilters に 6 件が揃っているか。
      await probe('(a) galleryFilters', () async {
        diag(
          '(a) galleryFilters count=${fs.galleryFilters.length} '
          'ids=${fs.galleryFilters.map((f) => f.id).join(',')}',
        );
        for (final id in expectedIds) {
          FilterDef? def;
          for (final f in fs.galleryFilters) {
            if (f.id == id) def = f;
          }
          diag(
            '(a) $id: inGallery=${def != null} kind=${def?.kind} '
            'appliesToSelection=${def == null ? 'n/a' : filterAppliesToSelection(def.kind)}',
          );
        }
        diag(
          '(a) searchQuery="${fs.searchQuery}" folders=${fs.folders.length} '
          'favoritesOnly=${fs.favoritesOnly} currentFilter=${fs.currentFilter?.id}',
        );
        diag(
          '(a) note found=${find.text(l10n.filterSelectionTargetNote).evaluate().isNotEmpty} '
          'takeException=${tester.takeException()}',
        );
      });

      // (b) スクロール前：カードは木に作られているか。
      await probe('(b) pre-scroll card presence', () async {
        diag(
          '(b) view=${tester.view.physicalSize} '
          'ratio=${tester.view.devicePixelRatio}',
        );
        String gridInfo;
        try {
          gridInfo =
              'present=${gridFinder.evaluate().isNotEmpty} '
              'size=${tester.getSize(gridFinder)} '
              'rect=${tester.getRect(gridFinder)}';
        } catch (e) {
          gridInfo = 'ERROR: $e';
        }
        diag('(b) grid $gridInfo');
        for (final id in expectedIds) {
          diag('(b) $id present=${cardPresent(id)}');
        }
        diag('(b) built card ids=${builtCardIds()}');
        // 遅れて出るか：カタログ読み込み／再描画の遅れの切り分け。
        await pumpRealAsync(tester, const Duration(seconds: 2));
        await tester.pump();
        diag('(b2) after +2s real async: built card ids=${builtCardIds()}');
        for (final id in expectedIds) {
          diag('(b2) $id present=${cardPresent(id)}');
        }
      });

      // (c) グリッドの ScrollableState。
      await probe('(c) ScrollableState', () async {
        printScrollState('(c)');
      });

      // (d) ジェスチャを使わず jumpTo で送る：リスト自体は揃っているか。
      await probe('(d) jumpTo', () async {
        final state = scrollableState();
        if (state == null) {
          diag('(d) no ScrollableState, skip');
          return;
        }
        state.position.jumpTo(0);
        await tester.pump();
        diag(
          '(d) after jumpTo(0)+pump: Filter0001 present=${cardPresent('Filter0001')} '
          'built=${builtCardIds()}',
        );
        printScrollState('(d) after jumpTo(0)');
        state.position.jumpTo(state.position.maxScrollExtent);
        await tester.pump();
        diag('(d) after jumpTo(max)+pump: built=${builtCardIds()}');
        for (final id in expectedIds) {
          diag('(d) at max: $id present=${cardPresent(id)}');
        }
        printScrollState('(d) after jumpTo(max)');
      });

      // (e) drag が pixels を動かすか。
      await probe('(e) drag', () async {
        final state = scrollableState();
        if (state == null) {
          diag('(e) no ScrollableState, skip');
          return;
        }
        state.position.jumpTo(0);
        await tester.pump();
        final before = state.position.pixels;
        await tester.drag(scrollableFinder, const Offset(0, -120));
        await tester.pump();
        final afterScrollableDrag = state.position.pixels;
        diag(
          '(e) drag scrollable (0,-120): pixels $before -> $afterScrollableDrag',
        );
        await tester.drag(gridFinder, const Offset(0, -120));
        await tester.pump();
        diag(
          '(e) drag grid (0,-120): pixels $afterScrollableDrag -> ${state.position.pixels}',
        );
        diag(
          '(e) after drags: Filter0001 present=${cardPresent('Filter0001')} '
          'built=${builtCardIds()}',
        );
        printScrollState('(e) after drags');
      });

      // (f) 元の失敗呼び出しの再現（投げても診断は続ける）。
      await probe('(f) scrollUntilVisible reproduction', () async {
        final state = scrollableState();
        state?.position.jumpTo(0);
        await tester.pump();
        try {
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('filter-card-Filter0001')),
            120,
            scrollable: scrollableFinder,
          );
          diag('(f) scrollUntilVisible(Filter0001) SUCCEEDED');
        } catch (e) {
          diag('(f) scrollUntilVisible(Filter0001) THREW: $e');
        }
        diag(
          '(f) after: Filter0001 present=${cardPresent('Filter0001')} '
          'built=${builtCardIds()}',
        );
      });

      diag('diagnostic complete');
    });
  });
}
