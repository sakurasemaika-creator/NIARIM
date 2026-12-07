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
    await twoFingerSwipe(tester, center, 60);
    await settleIo(tester, 3);
    expect(find.text(l10n.layerPastedNotice), findsOneWidget);
    expect(service.layersOf(id, sceneId, 0).length, before + 1);
    expect(tester.takeException(), isNull);
  });
}
