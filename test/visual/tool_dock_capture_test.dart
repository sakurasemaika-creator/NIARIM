import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/bucket_panel.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/screens/canvas/widgets/color_picker_panel.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';

/// PC版の左ドックがツールごとに丸ごと入れ替わることの実画面確認。
/// ペン→バケツ→フィルターで左ドックの中身が替わり、右ドックは共通のまま。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('left dock swaps per tool on PC', (tester) async {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
    });
    final temp = Directory.systemTemp.createTempSync('niarim_tool_dock_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => temp.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(1500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);
    appRouter.go('/');
    final providers = (await tester.runAsync(buildAppProviders))!;
    final capture = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: capture,
        child: MultiProvider(providers: providers, child: const NiarimApp()),
      ),
    );
    final out = Directory('build/tool-dock-screens')
      ..createSync(recursive: true);

    Future<void> settle() async {
      for (var i = 0; i < 9; i++) {
        await tester.pump(const Duration(milliseconds: 140));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 65)),
        );
      }
    }

    Future<void> shot(String name) async {
      await settle();
      expect(tester.takeException(), isNull, reason: name);
      final boundary =
          capture.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final encoded = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return encoded!.buffer.asUint8List();
      });
      await tester.runAsync(
        () => File('${out.path}/$name.png').writeAsBytes(bytes!),
      );
    }

    final context = tester.element(find.byType(MaterialApp).first);
    final projects = context.read<ProjectService>();
    final settings = context.read<SettingsService>();
    await settings.markFirstLaunchDone();
    final demo = (await tester.runAsync(
      () => projects.createProject(
        name: 'ツール連動ドック検証作品',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 640,
        exportHeight: 360,
      ),
    ))!;
    await settings.setForcePcMode(true);
    appRouter.go('/home');
    await settle();
    appRouter.go('/canvas/${demo.id}');
    await settle();

    // ペン: ペンウィンドウが左ドックにある。
    expect(find.byType(PenSubToolPanel), findsOneWidget);
    expect(find.byType(BucketPanel), findsNothing);
    await shot('01_pen_left_dock');

    // バケツ: 左ドックがバケツウィンドウへ入れ替わる。
    await tester.tap(find.byTooltip('バケツ（長押しでベタ/トーン切替）').first);
    await settle();
    expect(find.byType(BucketPanel), findsOneWidget);
    expect(find.byType(PenSubToolPanel), findsNothing);
    await shot('02_bucket_left_dock');

    // フィルター: 集中モードではなく左ドックに一覧が出る。
    await tester.tap(find.byIcon(Icons.settings).last);
    await settle();
    final filterItem = find.byKey(const ValueKey('canvasEditMenuFilter'));
    await tester.scrollUntilVisible(
      filterItem,
      200,
      scrollable: find
          .ancestor(of: filterItem, matching: find.byType(Scrollable))
          .first,
    );
    await settle();
    await tester.tap(filterItem);
    await settle();
    expect(find.byType(FilterPanel), findsOneWidget);
    expect(find.byKey(const ValueKey('filter-focus-menu')), findsNothing);
    await shot('03_filter_left_dock');

    // 消しゴム: 専用窓だけ。カラーピッカーは出ない。
    await tester.tap(find.byTooltip('消しゴム').first);
    await settle();
    expect(find.text('消しゴム'), findsWidgets);
    expect(find.byType(ColorPickerPanel), findsNothing);
    expect(find.byType(PenSubToolPanel), findsNothing);
    await shot('04_eraser_left_dock');

    // 選択: 専用窓（手法選択つき）。浮遊の集中窓は出ない。
    await tester.tap(find.byTooltip('選択（長押しで種別変更）').first);
    await settle();
    expect(find.text('矩形選択'), findsWidgets);
    expect(find.byKey(const ValueKey('selection-focus-menu')), findsNothing);
    expect(find.byType(ColorPickerPanel), findsNothing);
    await shot('05_selection_left_dock');

    // 左利き: ツール連動ドックが右へ移り、共通ドックが左へ来る。
    await settings.setLeftHanded(true);
    await settle();
    final eraserTitle = find.text('矩形選択').first;
    expect(tester.getCenter(eraserTitle).dx, greaterThan(750));
    await shot('06_left_handed_selection_right_dock');
  });
}
