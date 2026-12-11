import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderParagraph, RenderRepaintBoundary;
import 'package:flutter/services.dart' hide UndoManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/help/guide_hub_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/drag_handle_bar.dart';
import 'package:niarim/widgets/help_button.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

/// The phone timeline header is one row on every phone width and text size
/// (owner decision 2026-12-04: one row, and the work name only when there is
/// room for it). The row the old two-row header used goes to the preview.
///
/// Set TIMELINE_HEADER_CAPTURE_DIR to write a PNG of every cell.
void main() {
  final captureDir = Platform.environment['TIMELINE_HEADER_CAPTURE_DIR'];
  const names = {'ja': '春の散歩', 'fr': 'Promenade'};
  const portrait = [Size(320, 640), Size(360, 800), Size(412, 915)];
  const landscape = Size(844, 390);

  Future<({String id, GlobalKey boundary})> openTimeline(
    WidgetTester tester, {
    required String language,
    required Size screen,
    required double scale,
  }) async {
    await loadAppFonts(tester);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': language,
      'force_pc_mode': 0,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final directory = Directory.systemTemp.createTempSync('tl-header-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');
    final providers = await tester.runAsync(buildAppProviders);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MultiProvider(providers: providers!, child: const NiarimApp()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final projects = tester
        .element(find.byType(MaterialApp).first)
        .read<ProjectService>();
    final created = await tester.runAsync(
      () => projects.createProject(
        name: names[language]!,
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 1080,
        exportHeight: 1920,
      ),
    );
    appRouter.go('/timeline/${created!.id}');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    return (id: created.id, boundary: boundary);
  }

  Finder slot(String name) => find.byWidgetPredicate(
    (w) => w is LayoutId && w.id.toString() == '_PhoneTimelineSlot.$name',
  );

  for (final language in names.keys) {
    for (final screen in [...portrait, landscape]) {
      for (final scale in const [1.0, 1.3, 2.0]) {
        final cell =
            '$language ${screen.width.toInt()}x${screen.height.toInt()} '
            'x$scale';
        testWidgets('one-row header: $cell', (tester) async {
          final semantics = tester.ensureSemantics();
          final opened = await openTimeline(
            tester,
            language: language,
            screen: screen,
            scale: scale,
          );
          expect(tester.takeException(), isNull, reason: cell);

          final l10n = lookupAppLocalizations(Locale(language));
          final bar = find.byKey(const Key('timelineTopBar'));
          expect(bar, findsOneWidget, reason: cell);
          Finder inBar(Finder f) => find.descendant(of: bar, matching: f);
          Finder buttonWith(String tooltip) => find.ancestor(
            of: inBar(find.byTooltip(tooltip)),
            matching: find.byType(IconButton),
          );
          final controls = <String, Finder>{
            'back': buttonWith(l10n.timelineBackToCanvasTooltip),
            'undo': buttonWith(l10n.commonUndo),
            'redo': buttonWith(l10n.commonRedo),
            'home': buttonWith(l10n.timelineBackToProjectListTooltip),
            'more': inBar(find.byKey(const ValueKey('timelineMoreMenu'))),
            'help': inBar(find.byType(HelpButton)),
          };
          final rects = <String, Rect>{};
          for (final MapEntry(key: name, value: finder) in controls.entries) {
            expect(finder, findsOneWidget, reason: '$cell $name');
            expect(
              finder.hitTestable(),
              findsOneWidget,
              reason: '$cell $name must be reachable',
            );
            final rect = tester.getRect(finder);
            rects[name] = rect;
            expect(rect.width, greaterThanOrEqualTo(48), reason: '$cell $name');
            expect(
              rect.height,
              greaterThanOrEqualTo(48),
              reason: '$cell $name',
            );
            expect(rect.left, greaterThanOrEqualTo(0), reason: '$cell $name');
            expect(
              rect.right,
              lessThanOrEqualTo(screen.width),
              reason: '$cell $name',
            );
          }
          // One row: every control on the same line inside a 56px bar, in
          // the order back, undo, redo, (work name), home, more, help.
          final rowY = rects['back']!.center.dy;
          for (final MapEntry(key: name, value: rect) in rects.entries) {
            expect(
              (rect.center.dy - rowY).abs(),
              lessThan(0.5),
              reason: '$cell $name is not on the header row',
            );
            expect(rect.bottom, lessThanOrEqualTo(56.5), reason: '$cell $name');
          }
          const order = ['back', 'undo', 'redo', 'home', 'more', 'help'];
          for (var i = 1; i < order.length; i++) {
            expect(
              rects[order[i]]!.left,
              greaterThanOrEqualTo(rects[order[i - 1]]!.right - 0.5),
              reason: '$cell ${order[i - 1]} before ${order[i]}',
            );
          }

          // The work name is either whole or not shown at all; either way
          // screen readers and the tooltip still carry it.
          final name = names[language]!;
          final shown = inBar(find.text(name));
          final visible = shown.evaluate().isNotEmpty;
          if (visible) {
            final paragraph = tester.renderObject<RenderParagraph>(shown);
            expect(paragraph.didExceedMaxLines, isFalse, reason: cell);
            expect(
              paragraph.getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(paragraph.size.width + 0.5),
              reason: '$cell work name is cut',
            );
            final rect = tester.getRect(shown);
            expect(
              rect.left,
              greaterThanOrEqualTo(rects['redo']!.right),
              reason: cell,
            );
            expect(
              rect.right,
              lessThanOrEqualTo(rects['home']!.left),
              reason: cell,
            );
          } else {
            expect(inBar(find.byTooltip(name)), findsOneWidget, reason: cell);
          }
          expect(find.semantics.byLabel(name), findsOne, reason: cell);
          if (screen.width == 320) {
            expect(visible, isFalse, reason: '$cell has no room for a name');
          }
          // 412px leaves about 90px: enough for 春の散歩, not for Promenade.
          final roomy =
              screen == landscape || (language == 'ja' && screen.width == 412);
          if (scale == 1.0 && roomy) {
            expect(visible, isTrue, reason: '$cell has room for the name');
          }

          // The preview starts right under the one-row bar (the two-row bar
          // ended at 104px). In portrait the freed row goes to the preview,
          // so the rows below stay where the two-row bar left them; in
          // landscape the bar was already one row and nothing changes.
          final area = tester.getRect(
            find.byKey(const Key('timelinePreviewArea')),
          );
          expect(area.top, closeTo(56, 0.5), reason: cell);
          if (screen.width > screen.height) {
            // Landscape splits left/right instead of stacking slots; the
            // preview still starts under the one-row bar and keeps a
            // usable height.
            expect(area.height, greaterThan(100), reason: cell);
          } else {
            final previewSlot = tester.getRect(slot('preview'));
            final tracks = tester.getRect(slot('tracks'));
            expect(previewSlot.top, closeTo(56, 0.5), reason: cell);
            final outer = tracks.bottom - (rects['back']!.top - 4);
            final free = previewSlot.height + tracks.height;
            final fraction = tester
                .element(bar)
                .read<SettingsService>()
                .timelinePreviewHeightFraction;
            final grip = DragHandleBar.heightFor(DragHandleBar.resizeGap);
            const freedRow = 48.0;
            final oldPreview = math.min(
              math.min(outer * fraction, outer) + grip,
              math.max(0.0, free - freedRow) * 0.75,
            );
            if (screen.height > screen.width) {
              expect(
                previewSlot.height,
                closeTo(oldPreview + freedRow, 0.5),
                reason: '$cell preview did not get the freed row',
              );
              expect(
                previewSlot.height - oldPreview,
                greaterThan(47.5),
                reason: cell,
              );
            } else {
              final room = free * 0.75;
              expect(
                previewSlot.height,
                closeTo(
                  math.min(math.min(outer * fraction, outer) + grip, room),
                  0.5,
                ),
                reason: '$cell landscape preview must keep its old height',
              );
            }
          }

          if (captureDir != null) {
            final boundary = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(opened.boundary),
            );
            final bytes = await tester.runAsync(() async {
              final image = await boundary.toImage(pixelRatio: 1);
              try {
                final data = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                return data!.buffer.asUint8List();
              } finally {
                image.dispose();
              }
            });
            Directory(captureDir).createSync(recursive: true);
            File(
              '$captureDir/${language}_${screen.width.toInt()}x'
              '${screen.height.toInt()}_x$scale.png',
            ).writeAsBytesSync(bytes!);
          }
          semantics.dispose();
        });
      }
    }
  }

  testWidgets('a dragged preview height is saved without the freed row', (
    tester,
  ) async {
    final opened = await openTimeline(
      tester,
      language: 'ja',
      screen: const Size(360, 800),
      scale: 1,
    );
    final area = find.byKey(const Key('timelinePreviewArea'));
    final before = tester.getRect(area).height;
    await tester.drag(
      find.byKey(const Key('timelinePreviewResizeHandle')),
      const Offset(0, -80),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final dragged = tester.getRect(area).height;
    expect(dragged, lessThan(before - 40));

    // Reopening the timeline shows the same height: the saved fraction
    // leaves out the row the portrait preview gets on top of it.
    appRouter.go('/');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    appRouter.go('/timeline/${opened.id}');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.getRect(area).height, closeTo(dragged, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('below 320px help moves into the ⋮ menu and still opens', (
    tester,
  ) async {
    await openTimeline(
      tester,
      language: 'fr',
      screen: const Size(280, 600),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
    final bar = find.byKey(const Key('timelineTopBar'));
    expect(
      find.descendant(of: bar, matching: find.byType(HelpButton)),
      findsNothing,
    );
    final more = find.byKey(const ValueKey('timelineMoreMenu'));
    expect(more.hitTestable(), findsOneWidget);
    final moreRect = tester.getRect(more);
    expect(moreRect.right, lessThanOrEqualTo(280));
    expect(moreRect.bottom, lessThanOrEqualTo(56.5));
    await tester.tap(more);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final help = find.byIcon(Icons.help_outline).hitTestable();
    expect(help, findsOneWidget);
    await tester.tap(help);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(GuideHubScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
