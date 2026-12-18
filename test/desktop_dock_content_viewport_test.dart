import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/canvas/widgets/desktop_dock_content_viewport.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';
import 'package:niarim/models/stamp.dart';
import 'package:niarim/widgets/preset_stroke_row.dart';
import 'package:niarim/widgets/pc_density.dart';
import 'package:niarim/widgets/stroke_sample_preview.dart';

void main() {
  testWidgets('docked palettes use compact desktop control density', (
    tester,
  ) async {
    VisualDensity? density;
    ListTileThemeData? listTileTheme;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DockedPanelScope(
            child: PanelSurface(
              width: 280,
              child: Builder(
                builder: (context) {
                  density = Theme.of(context).visualDensity;
                  listTileTheme = ListTileTheme.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      ),
    );
    expect(density, VisualDensity.compact);
    expect(listTileTheme?.dense, isTrue);
    expect(listTileTheme?.visualDensity, VisualDensity.compact);
    expect(listTileTheme?.minVerticalPadding, PcDensity.listRowVerticalPadding);
  });

  testWidgets('preset stroke rows compact in a desktop dock', (tester) async {
    double? extent;
    BoxConstraints? actionConstraints;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DockedPanelScope(
            child: PanelSurface(
              width: 280,
              child: Builder(
                builder: (context) {
                  extent = dockedControlExtent(context);
                  actionConstraints = dockedControlConstraints(context);
                  return PresetStrokeRow(
                    name: 'Brush',
                    color: Colors.black,
                    selected: false,
                    onTap: () {},
                    stamp: Stamp(id: 'desktop-preset', name: 'Brush'),
                    favoriteAction: const SizedBox(width: 25, height: 36),
                    deleteAction: const SizedBox(width: 25, height: 36),
                    menuAction: const SizedBox(width: 25, height: 36),
                    dragAction: const SizedBox(width: 25, height: 36),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    expect(extent, PcDensity.controlExtent);
    expect(actionConstraints?.minWidth, PcDensity.controlExtent);
    expect(actionConstraints?.maxHeight, PcDensity.controlExtent);
    // PCドックの2行表示に合わせ、見本は18px（2026-12-18密度詰め）。
    expect(tester.getSize(find.byType(StrokeSamplePreview)).height, 18);
    expect(tester.takeException(), isNull);
  });

  testWidgets('floating panels keep 48px touch controls', (tester) async {
    double? extent;
    BoxConstraints? constraints;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              extent = dockedControlExtent(context);
              constraints = dockedControlConstraints(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(extent, 48);
    expect(constraints?.minWidth, 48);
    expect(constraints?.maxHeight, 48);
  });

  testWidgets(
    'complete visual fits narrow and short dock preserving proportions',
    (tester) async {
      for (final size in [
        const Size(182, 140),
        const Size(290, 200),
        const Size(462, 700),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                key: const ValueKey('dockBounds'),
                width: size.width,
                height: size.height,
                child: const DesktopDockContentViewport(
                  mode: DesktopDockContentMode.fit,
                  designWidth: 288,
                  minimumContentHeight: 310,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      key: ValueKey('wholeColourWheelArea'),
                      width: 288,
                      height: 310,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final rect = tester.getRect(find.byKey(const ValueKey('dockBounds')));
        final visual = tester.getRect(
          find.byKey(const ValueKey('wholeColourWheelArea')),
        );
        expect(visual.left, greaterThanOrEqualTo(rect.left - 0.1));
        expect(visual.right, lessThanOrEqualTo(rect.right + 0.1));
        expect(visual.top, greaterThanOrEqualTo(rect.top - 0.1));
        expect(visual.bottom, lessThanOrEqualTo(rect.bottom + 0.1));
        expect(
          (visual.width - visual.height * 288 / 310).abs(),
          lessThan(0.3),
          reason: 'colour-wheel contents must scale uniformly',
        );
      }
    },
  );

  testWidgets('list row height follows width but not viewport height', (
    tester,
  ) async {
    final windowHeight = ValueNotifier<double>(340);
    final windowWidth = ValueNotifier<double>(210);
    addTearDown(windowHeight.dispose);
    addTearDown(windowWidth.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: ValueListenableBuilder<double>(
            valueListenable: windowHeight,
            builder: (context, height, _) => ValueListenableBuilder<double>(
              valueListenable: windowWidth,
              builder: (context, width, _) => SizedBox(
                width: width,
                height: height,
                child: DesktopDockContentViewport(
                  mode: DesktopDockContentMode.scroll,
                  designWidth: 280,
                  minimumContentHeight: 460,
                  child: ListView.builder(
                    itemExtent: 50,
                    itemCount: 30,
                    itemBuilder: (context, index) => SizedBox(
                      key: ValueKey('brush-$index'),
                      height: 50,
                      child: Text('Brush $index'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final first = tester.getRect(find.byKey(const ValueKey('brush-0')));
    windowHeight.value = 170;
    await tester.pump();
    final short = tester.getRect(find.byKey(const ValueKey('brush-0')));
    expect(
      (first.height - short.height).abs(),
      lessThan(0.2),
      reason: 'vertical resize should reveal scrollbar, not shrink rows',
    );
    expect(
      find.byKey(const ValueKey('desktopDockVerticalScroll')),
      findsOneWidget,
    );

    windowWidth.value = 330;
    await tester.pump();
    final wide = tester.getRect(find.byKey(const ValueKey('brush-0')));
    expect(
      wide.height,
      greaterThan(first.height),
      reason: 'horizontal resize should scale list contents uniformly',
    );
    expect(tester.takeException(), isNull);
  });
}
