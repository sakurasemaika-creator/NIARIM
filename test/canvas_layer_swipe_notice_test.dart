// レイヤーの2本指スワイプのコピー／ペーストは知らせを出す（監査 F4）。
//
// スワイプは隠し操作で、コピーしても見た目がほとんど変わらないため、
// 知らせがないとコピーできたか分からなかった。コピーの知らせでは
// 貼り付け方（下スワイプ）も伝える。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/two_finger_vertical_swipe_detector.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/first_use_tooltip_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_layer_swipe_');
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

  Future<void> settleIo(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// [dy]方向への2本指スワイプをレイヤー行の上で行う。
  Future<void> twoFingerSwipe(
    WidgetTester tester,
    Offset center,
    double dy,
  ) async {
    final first = await tester.createGesture(pointer: 1);
    final second = await tester.createGesture(pointer: 2);
    await first.down(center + const Offset(-30, 0));
    await second.down(center + const Offset(30, 0));
    await first.moveBy(Offset(0, dy));
    await second.moveBy(Offset(0, dy));
    await tester.pump();
    await first.up();
    await second.up();
  }

  /// キャンバスを開いてレイヤーパネルを開く。プロジェクトの id・sceneId と
  /// ProjectService・FirstUseTooltipService を返す。
  Future<
    ({
      String id,
      String sceneId,
      ProjectService service,
      FirstUseTooltipService firstUse,
    })
  >
  openLayerPanel(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settleIo(tester, 4);
    final home = tester.element(find.byType(HomeScreen));
    final service = home.read<ProjectService>();
    final firstUse = home.read<FirstUseTooltipService>();
    late String id;
    late String sceneId;
    await tester.runAsync(() async {
      final project = await service.createProject(
        name: '層',
        fps: 2,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      );
      id = project.id;
      sceneId = service.scenesOf(id).first.id;
    });
    appRouter.push('/canvas/$id');
    await settleIo(tester, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.layers));
    await settleIo(tester, 3);
    expect(find.byType(LayerPanel), findsOneWidget);
    return (id: id, sceneId: sceneId, service: service, firstUse: firstUse);
  }

  /// レイヤーパネル内の最初のレイヤー行の中心。
  Offset firstRowCenter(WidgetTester tester) {
    final row = find
        .descendant(
          of: find.byType(LayerPanel),
          matching: find.byType(TwoFingerVerticalSwipeDetector),
        )
        .first;
    return tester.getCenter(row);
  }

  testWidgets('two-finger swipe copies and pastes a layer with notices', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settleIo(tester, 4);
    final home = tester.element(find.byType(HomeScreen));
    final service = home.read<ProjectService>();
    late String id;
    late String sceneId;
    await tester.runAsync(() async {
      final project = await service.createProject(
        name: '層',
        fps: 2,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      );
      id = project.id;
      sceneId = service.scenesOf(id).first.id;
    });
    appRouter.push('/canvas/$id');
    await settleIo(tester, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.layers));
    await settleIo(tester, 3);
    expect(find.byType(LayerPanel), findsOneWidget);
    final before = service.layersOf(id, sceneId, 0).length;

    final row = find
        .descendant(
          of: find.byType(LayerPanel),
          matching: find.byType(TwoFingerVerticalSwipeDetector),
        )
        .first;
    final center = tester.getCenter(row);

    // 上スワイプでコピー：知らせが出る。層の数は変わらない。
    await twoFingerSwipe(tester, center, -60);
    await settleIo(tester, 3);
    expect(find.text(l10n.layerCopiedNotice), findsOneWidget);
    expect(service.layersOf(id, sceneId, 0).length, before);

    // 下スワイプで貼り付け：知らせが出て、層が1つ増える。
    // 前の知らせ（コピー）は新しい知らせへ 300ms かけて入れ替わるため、
    // 300ms しか進めないと貼り付けの知らせはまだ木に入っていない。
    await twoFingerSwipe(tester, center, 60);
    await settleIo(tester, 6);
    expect(find.text(l10n.layerPastedNotice), findsOneWidget);
    expect(service.layersOf(id, sceneId, 0).length, before + 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'swiping up to copy a layer deleted just before shows the failure notice',
    (tester) async {
      final l10n = lookupAppLocalizations(const Locale('ja'));
      final opened = await openLayerPanel(tester);
      final service = opened.service;
      final before = service.layersOf(opened.id, opened.sceneId, 0).length;
      final layer = service.layersOf(opened.id, opened.sceneId, 0).first;
      final center = firstRowCenter(tester);

      // 行が消えた直後の競合を再現する：レイヤーを消してから pump せずに
      // スワイプする。消えた行はまだ木に残っているため、スワイプの処理が
      // 消えたレイヤーでコピーを呼ぶ（失敗パスを直接通す）。
      service.removeLayer(
        projectId: opened.id,
        sceneId: opened.sceneId,
        frameIndex: 0,
        layerId: layer.id,
      );
      expect(service.layersOf(opened.id, opened.sceneId, 0).length, before - 1);

      await twoFingerSwipe(tester, center, -60);
      await settleIo(tester, 3);
      expect(find.text(l10n.layerCopyFailedNotice), findsOneWidget);
      expect(find.text(l10n.layerCopiedNotice), findsNothing);
      expect(service.layersOf(opened.id, opened.sceneId, 0).length, before - 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('swiping down with nothing copied shows a notice', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('ja'));
    final opened = await openLayerPanel(tester);
    final service = opened.service;
    final before = service.layersOf(opened.id, opened.sceneId, 0).length;
    final center = firstRowCenter(tester);

    // まだ何もコピーしていない下スワイプ：貼り付け元なしの知らせが出て、
    // 層の数は変わらない。
    await twoFingerSwipe(tester, center, 60);
    await settleIo(tester, 3);
    expect(find.text(l10n.layerPasteEmptyNotice), findsOneWidget);
    expect(service.layersOf(opened.id, opened.sceneId, 0).length, before);

    // その後の上スワイプ（コピー）・下スワイプ（貼り付け）はこれまでどおり。
    // どちらも前の知らせからの入れ替え（300ms）なので、長めに進める。
    await twoFingerSwipe(tester, center, -60);
    await settleIo(tester, 6);
    expect(find.text(l10n.layerCopiedNotice), findsOneWidget);
    await twoFingerSwipe(tester, center, 60);
    await settleIo(tester, 6);
    expect(find.text(l10n.layerPastedNotice), findsOneWidget);
    expect(service.layersOf(opened.id, opened.sceneId, 0).length, before + 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('layer panel shows the two-finger swipe hint on first open', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('ja'));
    // このヒントだけ未表示にする（setUp の全表示済みから外す）。
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys
          .where((key) => key != 'layer_two_finger_swipe')
          .toList(),
      'first_launch': false,
      'language': 'ja',
    });
    final opened = await openLayerPanel(tester);

    expect(find.text(l10n.layerPanelTwoFingerSwipeHint), findsOneWidget);
    expect(opened.firstUse.hasSeen('layer_two_finger_swipe'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('layer panel does not repeat the swipe hint once seen', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('ja'));
    // setUp が全てのキーを表示済みにしている（'layer_two_finger_swipe' を含む）。
    await openLayerPanel(tester);

    expect(find.text(l10n.layerPanelTwoFingerSwipeHint), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
