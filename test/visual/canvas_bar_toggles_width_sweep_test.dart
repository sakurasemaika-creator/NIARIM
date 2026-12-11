// スマホのキャンバスの下の段（太さ・不透明度の行・ツールバー・フレーム一覧）を、
// いろいろな画面の幅・高さ・文字の大きさで開き、開閉の矢印が段の右端の
// 「詳細」と同じ列にそろい、段の中身と重ならず、画面からはみ出さないことを
// 確かめる（所有者の依頼、2026-12-06「ペンの太さと同じくツールバーと
// フレーム一覧も開閉ボタンをうえのれつではなく同じ列に」）。
//
// あわせて開いた状態・畳んだ状態を撮る（出力先は環境変数
// CANVAS_SWEEP_OUT、無ければ build/canvas-bar-toggles-sweep）。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/brush_size_slider.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/frame_strip_widget.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/cut_controls.dart';
import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outPath =
      Platform.environment['CANVAS_SWEEP_OUT'] ??
      'build/canvas-bar-toggles-sweep';

  const sizes = [
    Size(320, 640),
    Size(320, 568),
    Size(360, 640),
    Size(360, 780),
    Size(390, 844),
    Size(412, 915),
    Size(430, 932),
    Size(640, 360),
    Size(844, 390),
    Size(932, 430),
    Size(600, 960),
    Size(768, 1024),
    Size(800, 1280),
    Size(1024, 768),
    Size(1280, 800),
  ];
  for (final size in sizes) {
    for (final scale in [1.0, 1.3, 2.0]) {
      final name = 'w${size.width.round()}h${size.height.round()}_x$scale';
      testWidgets('bottom bars and their arrows at $name', (tester) async {
        SharedPreferences.setMockInitialValues({
          firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
          'first_launch': false,
          'language': 'ja',
        });
        final temp = Directory.systemTemp.createTempSync('niarim_sweep_');
        const channel = MethodChannel('plugins.flutter.io/path_provider');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (_) async => temp.path);
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
          if (temp.existsSync()) temp.deleteSync(recursive: true);
        });
        tester.view.physicalSize = size;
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
          await settle(4);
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
            () => File('${out.path}/${name}_$label.png').writeAsBytes(bytes!),
          );
        }

        final context = tester.element(find.byType(MaterialApp).first);
        final projects = context.read<ProjectService>();
        await context.read<SettingsService>().markFirstLaunchDone();
        final work = (await tester.runAsync(
          () => projects.createProject(
            name: '幅の確かめ',
            fps: 12,
            durationSeconds: 1,
            backgroundColor: 0xFFFFFFFF,
            exportWidth: 1080,
            exportHeight: 1080,
          ),
        ))!;
        appRouter.go('/canvas/${work.id}');
        await settle(14);
        expect(tester.takeException(), isNull);

        final details = find.byKey(const Key('brushSizeSliderExpandButton'));
        final toolbarToggle = find.byKey(const ValueKey('canvasToolbarToggle'));
        final stripToggle = find.byKey(
          const ValueKey('canvasFrameStripToggle'),
        );
        final screen = Offset.zero & size;

        // 横向き（幅600以上）はツールバーが左の縦レールになり、下の段は
        // 太さの行とフレーム一覧だけ。タブレット縦は片側ドックの作業画面で、
        // 太さはドックの窓の中（畳んだ列では帯の印から開く）。
        if (toolbarToggle.evaluate().isEmpty) {
          expect(find.byType(ToolbarWidget), findsOneWidget);
          final toolbar = tester.getRect(find.byType(ToolbarWidget));
          expect(
            screen.inflate(.5).contains(toolbar.topLeft) &&
                screen.inflate(.5).contains(toolbar.bottomRight),
            isTrue,
            reason: 'vertical toolbar $toolbar is on the screen $size',
          );
          expect(cutControls(tester), isEmpty);
          expect(
            tester.getRect(find.byType(CanvasArea)).height,
            greaterThan(0),
          );
          await shot('open');
          if (details.evaluate().isNotEmpty) {
            // 太さの行の「詳細」とフレーム一覧の矢印は右端の1列。
            final d = tester.getRect(details);
            final s = tester.getRect(stripToggle);
            expect(s.center.dx, closeTo(d.center.dx, .5));
            expect(s.top, greaterThanOrEqualTo(d.bottom - .5));
            await tester.tap(details);
            await settle(4);
            expect(tester.takeException(), isNull);
            await shot('details');
            await tester.tap(details);
            await settle(4);
          } else {
            // 畳んだドックの帯から窓を開ける。
            expect(
              find.byWidgetPredicate(
                (w) =>
                    w.key is ValueKey<String> &&
                    (w.key! as ValueKey<String>).value.startsWith(
                      'dockExpand-',
                    ),
              ),
              findsWidgets,
            );
          }
          // 高さ500px未満の横向きスマホでは、保存した開閉状態が無ければ
          // フレーム一覧は最初から自動で畳まれている（描画領域を広げる
          // 仕様）。その場合は矢印で一度開けることまで確かめてから畳む。
          final stripInitiallyOpen = find
              .byType(FrameStripWidget)
              .evaluate()
              .isNotEmpty;
          expect(
            stripInitiallyOpen,
            !(size.width > size.height && size.height < 500),
            reason: 'frame strip starts folded only on short landscape $size',
          );
          await tester.tap(stripToggle);
          await settle(3);
          if (!stripInitiallyOpen) {
            expect(find.byType(FrameStripWidget), findsOneWidget);
            await tester.tap(stripToggle);
            await settle(3);
          }
          expect(find.byType(FrameStripWidget), findsNothing);
          expect(
            tester.getRect(stripToggle).height,
            closeTo(BrushSizeSlider.summaryHeight, .5),
          );
          expect(cutControls(tester), isEmpty);
          await shot('folded');
          expect(tester.takeException(), isNull);
          debugDisableShadows = true;
          return;
        }

        void checkColumn(String state) {
          final d = tester.getRect(details);
          final t = tester.getRect(toolbarToggle);
          final s = tester.getRect(stripToggle);
          final slider = tester.getRect(find.byType(BrushSizeSlider));
          for (final (label, r) in [
            ('details', d),
            ('toolbar arrow', t),
            ('strip arrow', s),
          ]) {
            expect(
              screen.inflate(.5).contains(r.topLeft) &&
                  screen.inflate(.5).contains(r.bottomRight),
              isTrue,
              reason: '$state: $label $r is on the screen $size',
            );
            expect(r.width, greaterThanOrEqualTo(40 - .5), reason: label);
            expect(r.height, greaterThanOrEqualTo(40 - .5), reason: label);
          }
          // 3つの矢印は右端の1列。
          expect(t.center.dx, closeTo(d.center.dx, .5), reason: state);
          expect(s.center.dx, closeTo(d.center.dx, .5), reason: state);
          // 段は上から太さの行・ツールバー・フレーム一覧の順で、重ならない。
          expect(
            t.top,
            greaterThanOrEqualTo(slider.bottom - .5),
            reason: state,
          );
          expect(s.top, greaterThanOrEqualTo(t.bottom - .5), reason: state);
          // 段の中身は矢印の左で終わる。
          for (final (type, arrow) in [
            (ToolbarWidget, t),
            (FrameStripWidget, s),
          ]) {
            final bar = find.byType(type);
            if (bar.evaluate().isEmpty) continue;
            final r = tester.getRect(bar);
            expect(r.right, lessThanOrEqualTo(arrow.left + .5), reason: state);
            expect(r.top, closeTo(arrow.top, .5), reason: state);
            expect(r.bottom, closeTo(arrow.bottom, .5), reason: state);
          }
          expect(cutControls(tester), isEmpty, reason: state);
          // 紙は上部バーと下の段の間に見えている。
          final area = tester.getRect(find.byType(CanvasArea));
          expect(area.height, greaterThan(0));
        }

        checkColumn('open');
        await shot('open');

        await tester.tap(details);
        await settle(4);
        expect(tester.takeException(), isNull);
        await shot('details');
        await tester.tap(details);
        await settle(4);

        await tester.tap(toolbarToggle);
        await settle(3);
        await tester.tap(stripToggle);
        await settle(3);
        expect(find.byType(ToolbarWidget), findsNothing);
        expect(find.byType(FrameStripWidget), findsNothing);
        checkColumn('folded');
        expect(
          tester.getRect(toolbarToggle).height,
          closeTo(BrushSizeSlider.summaryHeight, .5),
        );
        expect(
          tester.getRect(stripToggle).height,
          closeTo(BrushSizeSlider.summaryHeight, .5),
        );
        await shot('folded');
        expect(tester.takeException(), isNull);
        debugDisableShadows = true;
      });
    }
  }
}
