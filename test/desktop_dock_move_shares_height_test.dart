// PCの作業画面で窓を別の列へ移すと、ほかの窓はたたまずに高さを分け合い、
// 入りきらないときだけたたむ（所有者の判断、2026-11-27、全部入りの作品づくりの
// 判断カードJ5）。作品づくりの工程2a（U30）で、列へ窓を移すとほかの窓が
// たたまれたように見えた。今の作り（DesktopDockColumnFit）がこの決まりどおりで
// あることを、本物のキャンバスの画面で見張る。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/canvas_dock_panel.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/utils/desktop_dock_column_fit.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');

  testWidgets('a window moved to a column shares its height, folds none', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('dock-share-');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(pathChannel, null);
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 1,
      'default_docked_panels': [
        'penSubTool',
        'colorPicker',
        'layer',
        'brushParams',
      ],
    });
    tester.view.physicalSize = const Size(1280, 720);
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
    final home = tester.element(find.byType(HomeScreen));
    final ps = home.read<ProjectService>();
    final settings = home.read<SettingsService>();
    final project = (await tester.runAsync(
      () => ps.createProject(
        name: 'docks',
        fps: 4,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      ),
    ))!;
    appRouter.push('/canvas/${project.id}');
    await settle(12);

    bool folded(CanvasDockPanel panel) => find
        .byKey(ValueKey('dockCollapsedDrag-${panel.name}'))
        .evaluate()
        .isNotEmpty;
    Rect window(CanvasDockPanel panel) =>
        tester.getRect(find.byKey(ValueKey('dockTarget-${panel.name}')));

    // Into the common (right) column, one by one, the way dragging a
    // visible window on the canvas moves it: four windows at 720px high.
    // The pen tool's dock starts with the colour, pen and thickness
    // windows open; the layer window is already in the common column.
    for (final panel in [
      CanvasDockPanel.penSubTool,
      CanvasDockPanel.colorPicker,
      CanvasDockPanel.brushParams,
    ]) {
      await tester.runAsync(
        () => settings.moveDesktopDockPanelForTool('pen', panel, toRight: true),
      );
      await settle();
    }
    final right = [
      CanvasDockPanel.colorPicker,
      CanvasDockPanel.layer,
      CanvasDockPanel.penSubTool,
      CanvasDockPanel.brushParams,
    ].where(settings.rightDockOrder.contains).toList();
    expect(right, hasLength(4));
    // None folds: at 720px the four windows shrink to share the column
    // instead (owner, 2026-11-27). Each keeps at least its hard floor;
    // the colour window keeps the height its hue ring and history need
    // (208px body, 2026-12-21 audit), so the old "growing windows share
    // alike / setting windows no taller" equality no longer holds at
    // this height — the colour window alone is taller than a list
    // window can be here. Setting windows still never exceed their
    // content height.
    const chrome =
        DesktopDockColumnFit.titleHeight +
        DesktopDockColumnFit.resizeGripHeight;
    for (final panel in right) {
      expect(folded(panel), isFalse, reason: '${panel.name} is not folded');
      expect(
        window(panel).height,
        greaterThanOrEqualTo(
          chrome + DesktopDockColumnFit.hardFloorBodyHeightFor(panel) - 1,
        ),
        reason: '${panel.name} keeps its hard floor',
      );
    }
    final heights = {for (final p in right) p: window(p).height};
    expect(
      heights[CanvasDockPanel.colorPicker],
      greaterThanOrEqualTo(chrome + 208 - 1),
      reason: 'colour wheel and history stay visible: $heights',
    );
    expect(
      heights[CanvasDockPanel.colorPicker],
      lessThanOrEqualTo(chrome + 244 + 1),
      reason: 'colour window does not hog the column: $heights',
    );
    expect(
      heights[CanvasDockPanel.brushParams],
      lessThanOrEqualTo(chrome + 64 + 1),
      reason: 'thickness window keeps its content height: $heights',
    );
    // One after another from the top, in whatever order they landed.
    final byTop = [...right]
      ..sort((a, b) => window(a).top.compareTo(window(b).top));
    for (var i = 1; i < byTop.length; i++) {
      expect(
        window(byTop[i]).top,
        closeTo(window(byTop[i - 1]).bottom, 2),
        reason: byTop[i].name,
      );
    }
    expect(settings.isDesktopDockCollapsed(CanvasDockPanel.layer), isFalse);
    expect(tester.takeException(), isNull);
  });
}
