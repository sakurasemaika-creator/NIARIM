import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/frame_strip_widget.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

/// 一時的な再現テスト：1280×720 でキャンバス画面のフレーム一覧と
/// タイムライン画面のトラック領域が下端で切れるかを確認する。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<String> openProject(WidgetTester tester, String dirPrefix) async {
    tempDir = Directory.systemTemp.createTempSync(dirPrefix);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 1,
    });
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settle(tester, 4);
    final service = tester
        .element(find.byType(HomeScreen))
        .read<ProjectService>();
    late String id;
    await tester.runAsync(() async {
      final project = await service.createProject(
        name: '再現',
        fps: 2,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      );
      id = project.id;
    });
    return id;
  }

  testWidgets('canvas frame strip fits at 1280x720', (tester) async {
    final id = await openProject(tester, 'niarim_720_repro_');
    appRouter.push('/canvas/$id');
    await settle(tester, 12);
    expect(tester.takeException(), isNull);
    final strip = find.byType(FrameStripWidget);
    expect(strip, findsOneWidget);
    final rect = tester.getRect(strip);
    debugPrint('frame strip rect: $rect (screen 1280x720)');
    debugPrint('strip hitTestable: ${strip.hitTestable().evaluate().length}');
    expect(rect.bottom, lessThanOrEqualTo(720.0));
    expect(rect.top, greaterThanOrEqualTo(0.0));
  });

  testWidgets('timeline tracks fit at 1280x720', (tester) async {
    final id = await openProject(tester, 'niarim_720_repro_tl_');
    appRouter.push('/timeline/$id');
    await settle(tester, 12);
    expect(tester.takeException(), isNull);
    for (final key in [
      'pcTopBar',
      'pcTimelineUpperPanes',
      'pcTimelineTracks',
      'pcStatusBar',
    ]) {
      final found = find.byKey(ValueKey(key));
      if (found.evaluate().isEmpty) {
        debugPrint('$key: not found');
      } else {
        debugPrint('$key: ${tester.getRect(found)}');
      }
    }
    final cell = find.byKey(const ValueKey('timelineFrameCell0'));
    if (cell.evaluate().isNotEmpty) {
      debugPrint('timelineFrameCell0: ${tester.getRect(cell)}');
    } else {
      debugPrint('timelineFrameCell0: not found');
    }
    final tracks = tester.getRect(
      find.byKey(const ValueKey('pcTimelineTracks')),
    );
    debugPrint('tracks height: ${tracks.height} (screen 1280x720)');
    expect(tracks.bottom, lessThanOrEqualTo(720.0));
    expect(tracks.height, greaterThanOrEqualTo(66.0));
  });
}
