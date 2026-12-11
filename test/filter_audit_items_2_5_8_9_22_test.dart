// キャンバス監査（2026-12-07）のフィルターまわり5項目の直しを確認する。
// 項目2：編集の Undo／Redo ボタンの当たり判定が 48×48。
// 項目5：フィルター一覧の検索欄の×で入力を空にできる。
// 項目8：保存したフィルター設定プリセットを読み込み一覧から消せる。
// 項目9：フィルター適用後に「フィルターを適用しました」が出る。
// 項目22：トーンカーブのチャンネルごとのリセットと、ドラッグ中の点の座標表示。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/filter_focus_window.dart';
import 'helpers/first_use_tooltips.dart';

void _doNothing() {}

/// The gallery's scrolling grid (its cards are built as they scroll in).
final _galleryScrollable = find.descendant(
  of: find.byKey(const ValueKey('filter-tile-grid')),
  matching: find.byType(Scrollable),
);

Future<void> _tapFilterCard(WidgetTester tester, Finder card) async {
  if (card.evaluate().isEmpty) {
    await tester.scrollUntilVisible(card, 120, scrollable: _galleryScrollable);
  }
  await Scrollable.ensureVisible(tester.element(card), alignment: 0.5);
  await tester.pump();
  expect(card.hitTestable(), findsOneWidget);
  await tester.tap(card);
  await tester.pump();
}

Future<FilterService> _pumpPanel(
  WidgetTester tester, {
  String? layerId,
  // トーンカーブはプレミアムの機能で、無料のままだと札が錠前付きに
  // なって押せない。編集そのものを確かめる試験では権利を与える。
  // setPremium(true) だけでは検証済みの権利にならない（PremiumService は
  // 検証済みの Play／コイン／キャンペーンの権利だけを本物のプレミアムと
  // 見る）ので、isPremium を真にする二重身をあとから差し込む。
  bool premium = false,
}) async {
  final providers = (await tester.runAsync(buildAppProviders))!;
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ...providers,
        if (premium)
          ChangeNotifierProvider<PremiumService>.value(value: _PremiumMember()),
      ],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: FilterPanel(
              projectId: '',
              sceneId: '',
              layerId: layerId,
              frameIndex: 0,
              onClose: _doNothing,
              onCanvasPreviewChanged: (image) => image?.dispose(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.element(find.byType(FilterPanel)).read<FilterService>();
}

/// 検証済みのプレミアム権利を持つふりをした PremiumService。
class _PremiumMember extends PremiumService {
  @override
  bool get isPremium => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          pathProviderChannel,
          (_) async => '${Directory.systemTemp.path}/niarim_filter_audit_items',
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
  });

  test('a saved settings preset can be deleted from the service', () async {
    SharedPreferences.setMockInitialValues({});
    final service = FilterService();
    await service.init();
    addTearDown(service.dispose);
    final source = service.filters.firstWhere((f) => f.id == 'Filter0001');
    await service.saveSettingsPreset(source, 'テスト設定');
    final presets = service.savedSettingsFor(source.kind);
    expect(presets, hasLength(1));
    final preset = presets.single;

    expect(service.deleteSettingsPreset('Filter0001'), isFalse);
    expect(service.deleteSettingsPreset('no-such-id'), isFalse);
    service.toggleFavorite(preset.id);
    expect(service.deleteSettingsPreset(preset.id), isFalse);
    service.toggleFavorite(preset.id);
    expect(service.deleteSettingsPreset(preset.id), isTrue);
    expect(service.savedSettingsFor(source.kind), isEmpty);
    expect(service.deleteSettingsPreset(preset.id), isFalse);
  });

  testWidgets('undo and redo in the filter editor are 48 by 48', (
    tester,
  ) async {
    await _pumpPanel(tester);
    await _tapFilterCard(
      tester,
      find.byKey(const ValueKey('filter-card-Filter0001')),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('filter-undo-button'))),
      const Size(48, 48),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('filter-redo-button'))),
      const Size(48, 48),
    );
  });

  testWidgets('the filter search field clears its text with the cross', (
    tester,
  ) async {
    final service = await _pumpPanel(tester);
    final context = tester.element(find.byType(FilterPanel));
    final l10n = AppLocalizations.of(context)!;
    await showFilterSearch(tester, l10n);
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('filter-search-input'));
    await tester.enterText(input, 'ぼかし');
    await tester.pump();
    expect(service.searchQuery, 'ぼかし');
    await tester.tap(find.byKey(const ValueKey('filter-search-clear')));
    await tester.pump();
    expect(tester.widget<TextField>(input).controller?.text, isEmpty);
    expect(service.searchQuery, isEmpty);
  });

  testWidgets('a saved settings preset can be deleted from its list', (
    tester,
  ) async {
    final service = await _pumpPanel(tester);
    final context = tester.element(find.byType(FilterPanel));
    final l10n = AppLocalizations.of(context)!;
    final source = service.filters.firstWhere((f) => f.id == 'Filter0001');
    service.updateFilterParams('Filter0001', strength: 3);
    await tester.runAsync(() => service.saveSettingsPreset(source, '弱いぼかし'));
    final preset = service.savedSettingsFor(source.kind).single;
    await _tapFilterCard(
      tester,
      find.byKey(const ValueKey('filter-card-Filter0001')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-load-settings')));
    await tester.pumpAndSettle();
    final row = find.byKey(ValueKey('filter-saved-settings-${preset.id}'));
    expect(row, findsOneWidget);
    await tester.tap(
      find.byKey(ValueKey('filter-saved-settings-delete-${preset.id}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, l10n.commonDelete));
    await tester.pumpAndSettle();
    expect(row, findsNothing);
    expect(service.savedSettingsFor(source.kind), isEmpty);
    expect(find.text(l10n.filterSettingsEmpty), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the tone-curve channel reset clears only that channel', (
    tester,
  ) async {
    final service = await _pumpPanel(tester, premium: true);
    service.updateFilterParams(
      'Filter0004',
      toneCurvePoints: const [0, 0, 0.25, 0.4, 1, 1],
      toneCurveRedPoints: const [0, 0.1, 0.5, 0.6, 1, 0.9],
    );
    await tester.pump();
    await _tapFilterCard(
      tester,
      find.byKey(const ValueKey('filter-card-Filter0004')),
    );
    await tester.pumpAndSettle();
    final toneCurve = service.filters.firstWhere((f) => f.id == 'Filter0004');
    expect(toneCurve.toneCurveRedPoints, isNotEmpty);
    final channel = find.byKey(const ValueKey('tone-curve-channel-selector'));
    await tester.tap(find.descendant(of: channel, matching: find.text('R')));
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('tone-curve-reset-channel-button')),
    );
    await tester.pump();
    final reset = service.filters.firstWhere((f) => f.id == 'Filter0004');
    expect(reset.toneCurveRedPoints, isEmpty);
    expect(reset.toneCurvePoints, isNotEmpty, reason: 'RGB is untouched');
    await tester.tap(find.descendant(of: channel, matching: find.text('RGB')));
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('tone-curve-reset-channel-button')),
    );
    await tester.pump();
    expect(
      service.filters.firstWhere((f) => f.id == 'Filter0004').toneCurvePoints,
      isEmpty,
    );
  });

  testWidgets('dragging a tone-curve point shows its coordinates', (
    tester,
  ) async {
    await _pumpPanel(tester, premium: true);
    await _tapFilterCard(
      tester,
      find.byKey(const ValueKey('filter-card-Filter0004')),
    );
    await tester.pumpAndSettle();
    final channel = find.byKey(const ValueKey('tone-curve-channel-selector'));
    await tester.tap(find.descendant(of: channel, matching: find.text('R')));
    await tester.pumpAndSettle();
    final editor = find.byKey(const ValueKey('tone-curve-editor-1'));
    await tester.ensureVisible(editor);
    await tester.pump();
    final point = find.byKey(const ValueKey('tone-curve-selected-point'));
    expect(point, findsNothing);
    final rect = tester.getRect(editor);
    final gesture = await tester.startGesture(
      rect.bottomLeft + const Offset(4, -4),
    );
    await gesture.moveBy(const Offset(0, -30));
    await tester.pump();
    expect(point, findsOneWidget);
    expect(
      tester.widget<Text>(point).data,
      contains('x 0.00'),
      reason: 'the dragged end point stays at x 0',
    );
    await gesture.up();
    await tester.pump();
    expect(point, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('applying a filter says it was applied', (tester) async {
    final tempDir = Directory.systemTemp.createTempSync(
      'niarim_filter_applied_',
    );
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempDir.path;
        });
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 1,
    });
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    Future<void> settle([int rounds = 6]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle(4);
    final ps = tester.element(find.byType(HomeScreen)).read<ProjectService>();
    final project = (await tester.runAsync(
      () => ps.createProject(
        name: 'applied',
        fps: 4,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 64,
        exportHeight: 48,
      ),
    ))!;
    appRouter.push('/canvas/${project.id}');
    await settle(12);
    final l10n = AppLocalizations.of(tester.element(find.byType(CanvasArea)))!;
    await tester.tap(find.byIcon(Icons.settings).first);
    await settle(3);
    // 編集メニューは項目が多く、フィルターは画面の下の外にある。
    // スクロールして見える所へ出してから押す。
    final filterItem = find.byKey(const ValueKey('canvasEditMenuFilter'));
    await tester.ensureVisible(filterItem);
    await settle(2);
    await tester.tap(filterItem);
    // シートが閉じ終わる前にカードを押すと、閉じる途中のシートに
    // 押下を取られて選ばれない。
    for (
      var i = 0;
      i < 40 && find.byType(BottomSheet).evaluate().isNotEmpty;
      i++
    ) {
      await settle(1);
    }
    await settle(4);
    // 文字で押すと warnIfMissed: false のため外れても黙って進み、選ばれて
    // いないまま適用を押す。適用ボタンは選んでいなくても押せて、_applyFilter
    // は currentFilter == null で黙って戻るので、知らせは出ない。待つだけ
    // では直らない（#1160: 7.2 秒待っても出なかった）。同じファイルの他の
    // 試験と同じくカードのキーで押し、選ばれたことを状態で確かめてから進む。
    await _tapFilterCard(
      tester,
      find.byKey(const ValueKey('filter-card-Filter0001')),
    );
    final filterService = tester
        .element(find.byType(FilterPanel))
        .read<FilterService>();
    for (var i = 0; i < 60; i++) {
      if (filterService.currentFilter?.id == 'Filter0001') break;
      await settle(1);
    }
    expect(
      filterService.currentFilter?.id,
      'Filter0001',
      reason: 'the Gaussian blur card tap did not select the filter',
    );
    await settle(6);
    final apply = find.byKey(const ValueKey('filter-apply-button'));
    await tester.ensureVisible(apply);
    await tester.pump();
    // 押せない状態（対象レイヤーなし・適用中）で押しても何も起きず、
    // 知らせ待ちだけが空回りする。押せることを先に確かめる。
    expect(
      tester.widget<FilledButton>(apply).onPressed,
      isNotNull,
      reason: 'the apply button must be enabled before tapping it',
    );
    expect(apply.hitTestable(), findsOneWidget);
    // 先に出ている知らせがあると、適用の知らせはその後ろで待つ。
    ScaffoldMessenger.of(
      tester.element(find.byType(FilterPanel)),
    ).removeCurrentSnackBar();
    await tester.pump();
    await tester.tap(apply);
    // 適用は isolate での計算と画像の処理を終えてから知らせを出すので、
    // CI では固定の settle(12) では間に合わないことがある。知らせが出る
    // まで待つ（最大で約 18 秒）。適用が終わったこと（選択が外れて一覧に
    // 戻る）も併せて見て、どこで止まったか分かるようにする。
    var applied = false;
    for (var i = 0; i < 300; i++) {
      if (find.text(l10n.filterApplied).evaluate().isNotEmpty) break;
      if (filterService.currentFilter == null) applied = true;
      await settle(1);
    }
    expect(
      find.text(l10n.filterApplied),
      findsOneWidget,
      reason:
          'applied=$applied '
          'currentFilter=${filterService.currentFilter?.id}',
    );
    expect(tester.takeException(), isNull);
  });
}
