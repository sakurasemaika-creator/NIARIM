// PCキャンバス：編集メニューの頻用アイコン常時表示、現在のレイヤーの
// 不透明度・合成はレイヤーパレット上部（ヘッダーは1行）、表示・
// ロック・不透明度ロック・クリッピングは各レイヤーの行のアイコン、
// オニオンスキンはヘッダーで設定（パレットにオニオン行は無い）、
// フレーム帯の複製・削除・保持常時表示＋右クリック、サブツールの
// 右クリックフライアウト、スマホ横画面の左右レール化。
import 'dart:io';

import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory docs;

  setUp(() {
    docs = Directory.systemTemp.createTempSync('niarim_pc_canvas_');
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

  Future<String> openCanvas(
    WidgetTester tester, {
    required Size size,
    bool pc = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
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

  testWidgets('PC: frequent icons, layer palette inspector, frame actions', (
    tester,
  ) async {
    final id = await openCanvas(tester, size: const Size(1440, 900), pc: true);
    for (final key in [
      'pcCanvasEditExport',
      'pcCanvasEditOnion',
      'pcCanvasEditReference',
      'pcCanvasEditNavigator',
      'pcToolbarFilter',
      'pcToolbarColorAdjust',
      'pcToolbarTransform',
      'pcToolbarFrameMultiSelect',
      'pcToolbarClearFrame',
      'pcCanvasSave',
      'pcCanvasHelp',
      'layerPanelCurrentLayerInspector',
      'pcInspectorLayerOpacity',
      'pcInspectorBlendMode',
      'frameStripDuplicateButton',
      'frameStripDeleteButton',
      'frameStripHoldButton',
      'toolbarPenFlyout',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }

    // ヘッダーは1行（2行目の帯は無い）。窓の名前はナビゲーター。
    expect(find.byKey(const ValueKey('pcCanvasInspectorBand')), findsNothing);
    expect(find.text('ナビゲーター'), findsWidgets);

    // 操作ボタンは上部にまとまり（CLIP STUDIO PAINT方式）、オニオン行は
    // パレットに無い。各行には情報だけ書く。
    for (final key in [
      'pcInspectorLayerVisible',
      'pcInspectorLayerLock',
      'pcInspectorOpacityLock',
      'pcInspectorClipping',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    for (final key in [
      'pcOnionToggle',
      'pcOnionPrevPlus',
      'pcOnionNextMinus',
      'pcOnionSettings',
    ]) {
      expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
    }
    final projects0 = tester
        .element(find.byType(MaterialApp).first)
        .read<ProjectService>();
    final scene0 = projects0.scenesOf(id).first.id;
    final layer0 = projects0.layersOf(id, scene0, 0).first;
    expect(
      find.byKey(ValueKey('layerRowVisible_${layer0.id}')),
      findsOneWidget,
    );
    for (final prefix in [
      'layerRowLock',
      'layerRowOpacityLock',
      'layerRowClipping',
    ]) {
      expect(
        find.byKey(ValueKey('${prefix}_${layer0.id}')),
        findsNothing,
        reason: prefix,
      );
    }

    // フレーム複製・削除の常時ボタン。
    final projects = tester
        .element(find.byType(MaterialApp).first)
        .read<ProjectService>();
    final sceneId = projects.scenesOf(id).first.id;
    final before = projects.frameCount(id, sceneId);
    await tester.tap(find.byKey(const ValueKey('frameStripDuplicateButton')));
    await settle(tester, 3);
    expect(projects.frameCount(id, sceneId), before + 1);
    await tester.tap(find.byKey(const ValueKey('frameStripDeleteButton')));
    await settle(tester, 3);
    expect(projects.frameCount(id, sceneId), before);

    // コマの右クリックで複製・削除・保持メニュー。
    await tester.tap(
      find.byKey(const ValueKey('frameStripCell0')),
      buttons: kSecondaryButton,
    );
    await settle(tester, 3);
    expect(find.byKey(const Key('frameStripMenuDuplicate')), findsOneWidget);
    expect(find.byKey(const Key('frameStripMenuHold')), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester, 3);
  });

  testWidgets('phone landscape: left tool rail + right utility rail', (
    tester,
  ) async {
    await openCanvas(tester, size: const Size(800, 360));
    expect(
      find.byKey(const ValueKey('phoneLandscapeUtilityRail')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('phoneLandscapeOnionToggle')),
      findsOneWidget,
    );
    // 下段の横ツールバー開閉は出ない（縦レール化）。
    expect(find.byKey(const ValueKey('canvasToolbarToggle')), findsNothing);
    final toolbar = tester.widget<ToolbarWidget>(find.byType(ToolbarWidget));
    expect(toolbar.vertical, isTrue);
    // ツールレールは左、ユーティリティレールは右。
    expect(
      tester.getTopLeft(find.byType(ToolbarWidget)).dx,
      lessThan(
        tester
            .getTopLeft(find.byKey(const ValueKey('phoneLandscapeUtilityRail')))
            .dx,
      ),
    );
  });
}
