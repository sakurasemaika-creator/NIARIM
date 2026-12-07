import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';

/// キャンバスの「設定/編集」のシートを、スマホの幅（390・320px）・通知の帯
/// （上の32・24px）・日本語と仏語・文字1倍と2倍で撮る
/// （`build/canvas-edit-sheet/`）。開いたとき（initial）と、つまみで一番上まで
/// 広げたとき（expanded）。シートの上が通知の帯に重ならないことも見張る。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final out = Directory('build/canvas-edit-sheet');
  late Directory tempDir;
  var fontsLoaded = false;

  setUpAll(() => out.createSync(recursive: true));

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  final rootKey = GlobalKey();

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> capture(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final boundary =
          rootKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '${out.path}/$name.png',
      ).writeAsBytes(data!.buffer.asUint8List(), flush: true);
      image.dispose();
    });
  }

  for (final language in ['ja', 'fr']) {
    for (final (width, height, statusBar) in const [
      (390.0, 844.0, 32.0),
      (320.0, 640.0, 24.0),
    ]) {
      for (final scale in [1.0, 2.0]) {
        final tag = '${language}_${width.toInt()}_x${scale.toInt()}';
        testWidgets('settings/edit sheet $tag', (tester) async {
          tempDir = Directory.systemTemp.createTempSync('niarim_edit_sheet_');
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(
                pathChannel,
                (call) async => tempDir.path,
              );
          appRouter.go('/home');
          SharedPreferences.setMockInitialValues({
            firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
            'first_launch': false,
            'language': language,
          });
          tester.view.physicalSize = Size(width, height);
          tester.view.devicePixelRatio = 1;
          tester.view.padding = FakeViewPadding(top: statusBar);
          tester.view.viewPadding = FakeViewPadding(top: statusBar);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          if (!fontsLoaded) {
            await loadAppFonts(tester);
            fontsLoaded = true;
          }
          final providers = (await tester.runAsync(buildAppProviders))!;
          await tester.pumpWidget(
            RepaintBoundary(
              key: rootKey,
              child: MultiProvider(
                providers: providers,
                child: const NiarimApp(),
              ),
            ),
          );
          await settle(tester, 4);
          final service = tester
              .element(find.byType(HomeScreen))
              .read<ProjectService>();
          final project = (await tester.runAsync(
            () => service.createProject(
              name: 'sheet',
              fps: 2,
              durationSeconds: 1,
              backgroundColor: 0xFFFFFFFF,
              exportWidth: 160,
              exportHeight: 90,
            ),
          ))!;
          appRouter.push('/canvas/${project.id}');
          await settle(tester, 10);
          expect(find.byType(CanvasScreen), findsOneWidget);
          await tester.tap(find.byIcon(Icons.settings).hitTestable().first);
          await tester.pumpAndSettle();
          final sheet = find.byType(BottomSheet);
          expect(sheet, findsOneWidget);
          await capture(tester, '${tag}_initial');
          expect(tester.takeException(), isNull);
          // The sheet (and its first heading) stays below the status bar.
          expect(
            tester.getRect(sheet).top,
            greaterThanOrEqualTo(statusBar),
            reason: tag,
          );

          final handle = find.byKey(const ValueKey('tallSheetHandle'));
          if (handle.evaluate().isNotEmpty) {
            await tester.drag(handle, Offset(0, -height));
            await tester.pumpAndSettle();
            await capture(tester, '${tag}_expanded');
            expect(tester.takeException(), isNull);
            expect(
              tester.getRect(sheet).top,
              greaterThanOrEqualTo(statusBar),
              reason: tag,
            );
            // Expanded, the sheet reaches up to just under the status bar.
            expect(
              tester.getRect(sheet).top,
              lessThanOrEqualTo(statusBar + 16),
              reason: tag,
            );
          }
          Navigator.of(tester.element(sheet)).pop();
          await tester.pumpAndSettle();
          appRouter.go('/home');
          await settle(tester, 2);
        });
      }
    }
  }
}
