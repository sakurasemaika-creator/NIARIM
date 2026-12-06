// 見出しの書体（くらむぼん）の文が2行に折れたとき、行と行の間がアクセントの
// 付いた字・下に伸びる字に足りること（仏語の「Changer / l’arrière-plan」で
// è が上の行の g に重なっていた、2026-12-06）。主な画面とキャンバスの
// 設定/編集メニューを、仏語・西語の320px・文字2倍と360px・文字1倍で巡る。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/tall_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/heading_line_room.dart';
import 'helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<List<String>> visit(
    WidgetTester tester, {
    required String language,
    required double width,
    required double scale,
  }) async {
    SharedPreferences.setMockInitialValues({
      'language': language,
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final dir = Directory.systemTemp.createTempSync('niarim_heading_room');
    addTearDown(() => dir.deleteSync(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await loadAppFonts(tester);
    tester.view.physicalSize = Size(width * 3, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));
    final ctx = tester.element(find.byType(Navigator).first);
    final projectService = ctx.read<ProjectService>();
    await tester.runAsync(
      () => projectService.createProject(
        name: 'Projet géant',
        fps: 24,
        durationSeconds: 5,
        backgroundColor: 0xFFFFFFFF,
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final id = projectService.projects.first.id;

    final problems = <String>[];
    void check(String where) {
      for (final line in headingInkCollisions(tester, withSource: true)) {
        problems.add('$where $line');
      }
    }

    for (final path in <String>[
      '/home',
      '/shared',
      '/trash',
      '/new-project',
      '/project/$id',
      '/timeline/$id',
      '/export/$id',
      '/save-tree/$id',
      '/settings',
      '/settings/gestures',
      '/settings/performance',
      '/settings/pen',
      '/settings/bucket',
      '/settings/workspace',
      '/settings/transfer',
      '/settings/theme',
      '/settings/watermark',
      '/settings/widget',
      '/help',
      '/tips',
      '/premium',
      '/autofill-presets',
      '/storage',
      '/canvas/$id',
    ]) {
      appRouter.go(path);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      check(path);
      final scroll = find.byType(Scrollable);
      if (scroll.evaluate().isNotEmpty) {
        for (var i = 0; i < 4; i++) {
          await tester.drag(scroll.first, const Offset(0, -500));
          await tester.pump(const Duration(milliseconds: 200));
          check('$path (scrolled)');
        }
      }
    }
    // キャンバスの設定/編集メニュー（項目名は一覧の行の題）。
    await tester.tap(find.byIcon(Icons.settings).hitTestable().first);
    await tester.pump(const Duration(milliseconds: 500));
    check('canvas menu');
    final sheetScroll = find.descendant(
      of: find.byType(TallSheet),
      matching: find.byType(Scrollable),
    );
    for (var i = 0; i < 8 && sheetScroll.evaluate().isNotEmpty; i++) {
      await tester.drag(sheetScroll.first, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 200));
      check('canvas menu (scrolled)');
    }
    appRouter.go('/home');
    await tester.pump(const Duration(milliseconds: 300));
    return problems.toSet().toList();
  }

  for (final (language, width, scale) in [
    ('fr', 320.0, 2.0),
    ('es', 320.0, 2.0),
    ('en', 320.0, 2.0),
    ('fr', 360.0, 1.0),
    ('es', 390.0, 1.3),
    ('ja', 320.0, 2.0),
  ]) {
    testWidgets('$language ${width.toInt()}px ×$scale の見出しの行間', (tester) async {
      final problems = await visit(
        tester,
        language: language,
        width: width,
        scale: scale,
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    }, timeout: const Timeout(Duration(minutes: 4)));
  }
}
