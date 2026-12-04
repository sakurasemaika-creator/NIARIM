// スマホのキャンバスを新しい作品で初めて開いた画面と、下の3つの開閉の印
// （太さ・不透明度の「詳細」・ツールバー・フレーム一覧）を、閉じた・開いた
// 状態で撮る（目で確かめるための画像。画素は比べない）。
//
// あわせて、紙の位置・大きさと、上下のバーの縁（dp）を metrics_*.json に書く。
//
// 出力先は環境変数 CANVAS_DEFAULTS_OUT（無ければ build/canvas-phone-defaults）。
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/brush_size_slider.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/canvas_paper.dart';
import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outPath =
      Platform.environment['CANVAS_DEFAULTS_OUT'] ??
      'build/canvas-phone-defaults';

  for (final width in [390.0, 320.0]) {
    for (final scale in [1.0, 2.0]) {
      final name = 'w${width.round()}_x${scale.round()}';
      testWidgets('phone canvas of a new work ($name)', (tester) async {
        SharedPreferences.setMockInitialValues({
          // The canvas's own first-time record is left out on purpose: the
          // picture is the very first time a canvas opens.
          firstUseTooltipsSeenKey: [
            for (final key in kAllFirstUseTooltipKeys)
              if (key != 'canvas_first_panels') key,
          ],
          'first_launch': false,
          'language': 'ja',
        });
        final temp = Directory.systemTemp.createTempSync('niarim_defaults_');
        const channel = MethodChannel('plugins.flutter.io/path_provider');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (_) async => temp.path);
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
          if (temp.existsSync()) temp.deleteSync(recursive: true);
        });
        final height = width == 390 ? 844.0 : 640.0;
        tester.view.physicalSize = Size(width, height);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await loadAppFonts(tester);
        debugDisableShadows = false;
        appRouter.go('/');
        final providers = (await tester.runAsync(buildAppProviders))!;
        final capture = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: capture,
            child: MultiProvider(
              providers: providers,
              child: const NiarimApp(),
            ),
          ),
        );
        final out = Directory(outPath)..createSync(recursive: true);

        Future<void> settle([int rounds = 9]) async {
          for (var i = 0; i < rounds; i++) {
            await tester.pump(const Duration(milliseconds: 140));
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 65)),
            );
          }
        }

        Future<void> shot(String label) async {
          await settle();
          final boundary =
              capture.currentContext!.findRenderObject()
                  as RenderRepaintBoundary;
          final bytes = await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1);
            final encoded = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            image.dispose();
            return encoded!.buffer.asUint8List();
          });
          await tester.runAsync(
            () => File('${out.path}/${label}_$name.png').writeAsBytes(bytes!),
          );
        }

        final l10n = lookupAppLocalizations(const Locale('ja'));
        final metrics = <String, Object>{};

        /// 紙（描く範囲）の画面の上の矩形と、上部バー・下の段の縁。
        void measure(String label, Project work) {
          final area = tester.getRect(find.byType(CanvasArea));
          final paper = canvasDrawingRectFor(
            area.size,
            work,
            lift: canvasPaperLift(tester),
          ).shift(area.topLeft);
          final topBar = tester
              .getRect(find.byTooltip(l10n.commonUndo).first)
              .bottom;
          final bars = tester.getRect(find.byType(BrushSizeSlider)).top;
          double round(double v) => (v * 10).roundToDouble() / 10;
          metrics[label] = {
            'paper': [
              round(paper.left),
              round(paper.top),
              round(paper.width),
              round(paper.height),
            ],
            'topBarBottom': round(topBar),
            'bottomBarsTop': round(bars),
            'paperUncovered': round(
              (paper.bottom < bars ? paper.bottom : bars) -
                  (paper.top > topBar ? paper.top : topBar),
            ),
          };
        }

        final context = tester.element(find.byType(MaterialApp).first);
        final projects = context.read<ProjectService>();
        await context.read<SettingsService>().markFirstLaunchDone();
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
        await settle(14);
        await shot('01_first_open');

        // A later visit to the canvas (after the first visit's hint has gone).
        appRouter.go('/home');
        await settle(40);
        appRouter.go('/canvas/${work.id}');
        await settle(14);
        await shot('02_second_open');
        measure('collapsed', work);

        // Everything open: the size/opacity details, the toolbar and the
        // frame strip.
        await tester.tap(find.byKey(const Key('brushSizeSliderExpandButton')));
        await shot('03_bars_open');
        measure('expanded', work);

        // Everything closed.
        await tester.tap(find.byKey(const Key('brushSizeSliderExpandButton')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('canvasToolbarToggle')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('canvasFrameStripToggle')));
        await shot('04_bars_closed');
        // 開き直しておく（開閉は覚えられ、次の作品でもそのまま）。
        await tester.tap(find.byKey(const ValueKey('canvasToolbarToggle')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('canvasFrameStripToggle')));
        await settle(2);

        // 縦長（9:16）の作品。
        final tall = (await tester.runAsync(
          () => projects.createProject(
            name: '縦長の作品',
            fps: 12,
            durationSeconds: 1,
            backgroundColor: 0xFFFFFFFF,
            exportWidth: 1080,
            exportHeight: 1920,
          ),
        ))!;
        appRouter.go('/canvas/${tall.id}');
        await settle(14);
        await shot('05_tall_collapsed');
        measure('tallCollapsed', tall);
        await tester.tap(find.byKey(const Key('brushSizeSliderExpandButton')));
        await shot('06_tall_expanded');
        measure('tallExpanded', tall);
        await tester.runAsync(
          () => File(
            '${out.path}/metrics_$name.json',
          ).writeAsString(const JsonEncoder.withIndent('  ').convert(metrics)),
        );
        debugDisableShadows = true;
      });
    }
  }
}
