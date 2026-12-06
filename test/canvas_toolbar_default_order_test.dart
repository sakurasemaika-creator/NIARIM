import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/toolbar_item.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'canvas_top_bar_tap_targets_test.dart' show settleIo;
import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

/// The canvas toolbar's default order puts what is used most on the left
/// (owner's request, 2026-12-06: 「レイヤー順やカラーピッカーなど頻繁に使う
/// ものが現在スワイプしないと出てこなくて不便です…ペン、消しゴム、色、
/// レイヤーはトップクラスで使う」): the pen, the eraser, the colour and the
/// layers are on screen without scrolling on a 320px phone. The brush
/// settings button is gone (a long press on the pen opens the same window).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_toolbar_order_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  for (final (width, saved) in const [
    (320.0, null),
    (390.0, null),
    // Someone who reordered the tools before the colour and the layers could
    // be moved: the two come after the tools, where they were.
    (390.0, ['shape', 'pen', 'eraser']),
  ]) {
    testWidgets('the toolbar starts with the most used at ${width.toInt()}px'
        '${saved == null ? '' : ' (order saved by an older version)'}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
        'first_launch': false,
        'language': 'ja',
        'toolbar_order': ?saved,
      });
      tester.view.physicalSize = Size(width, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadAppFonts(tester);
      final providers = (await tester.runAsync(buildAppProviders))!;
      await tester.pumpWidget(
        MultiProvider(providers: providers, child: const NiarimApp()),
      );
      await settleIo(tester, 4);
      final home = tester.element(find.byType(HomeScreen));
      final service = home.read<ProjectService>();
      final settings = home.read<SettingsService>();
      late String id;
      await tester.runAsync(() async {
        id = (await service.createProject(
          name: 'ツールバー',
          fps: 2,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 320,
          exportHeight: 180,
        )).id;
      });
      appRouter.go('/canvas/$id');
      await settleIo(tester, 8);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(ToolbarWidget)),
      )!;

      if (saved == null) {
        expect(settings.toolbarOrder, kDefaultToolbarOrder);
      } else {
        expect(settings.toolbarOrder.take(3), [
          ToolbarItemId.shape,
          ToolbarItemId.pen,
          ToolbarItemId.eraser,
        ]);
        expect(
          settings.toolbarOrder.toSet(),
          ToolbarItemId.values.toSet(),
          reason: 'every item is in the order',
        );
      }

      Finder inBar(Finder f) =>
          find.descendant(of: find.byType(ToolbarWidget), matching: f);
      final pen = inBar(find.byIcon(Icons.brush)).first;
      final colour = find.byKey(const ValueKey('canvasColorSwatch'));
      final layers = inBar(find.byIcon(Icons.layers)).first;
      expect(colour, findsOneWidget);
      expect(layers, findsOneWidget);
      expect(
        inBar(find.byIcon(Icons.tune)),
        findsNothing,
        reason: 'no brush settings button',
      );

      final bar = tester.getRect(
        find
            .descendant(
              of: find.byType(ToolbarWidget),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      );
      Rect rect(Finder f) => tester.getRect(f);
      if (saved == null) {
        // Pen, eraser, colour, layers, left to right, all in view.
        final order = [
          rect(pen),
          rect(inBar(find.byTooltip(l10n.toolbarItemEraser)).first),
          rect(colour),
          rect(layers),
        ];
        for (var i = 1; i < order.length; i++) {
          expect(order[i].left, greaterThan(order[i - 1].left));
        }
        for (final r in order) {
          expect(r.right, lessThanOrEqualTo(bar.right + 0.5), reason: '$r');
          expect(r.left, greaterThanOrEqualTo(bar.left - 0.5), reason: '$r');
        }
      } else {
        // The colour and layers follow the tools (where they were before).
        expect(rect(colour).left, greaterThan(rect(pen).left));
        expect(rect(layers).left, greaterThan(rect(colour).left));
      }

      // A long press on the pen opens the brush window.
      await tester.ensureVisible(pen);
      await settleIo(tester, 2);
      await tester.longPress(pen);
      await settleIo(tester, 4);
      expect(find.byType(PenSubToolPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Leave the toast's timers behind.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
    });
  }
}
