import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/spaced_segmented_button.dart';

void main() {
  testWidgets('segments have a visible gap and still switch', (tester) async {
    var selected = <bool>{false};
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF5C7A)),
          segmentedButtonTheme: const SegmentedButtonThemeData(
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.fromMap({
                WidgetState.selected: Color(0xFFFF5C7A),
                WidgetState.any: Color(0xFFFFFFFF),
              }),
              foregroundColor: WidgetStateProperty.fromMap({
                WidgetState.selected: Color(0xFFFFFFFF),
                WidgetState.any: Color(0xFF333333),
              }),
            ),
          ),
        ),
        home: Scaffold(
          body: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFF7F2EF),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: StatefulBuilder(
                  builder: (context, setState) => Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 16,
                    children: [
                      SpacedSegmentedButton<bool>(
                        key: const Key('spacedSwitch'),
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: false, label: Text('横画面')),
                          ButtonSegment(value: true, label: Text('縦画面')),
                        ],
                        selected: selected,
                        onSelectionChanged: (value) =>
                            setState(() => selected = value),
                      ),
                      SpacedSegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 0, label: Text('デイリー')),
                          ButtonSegment(value: 1, label: Text('週間')),
                          ButtonSegment(value: 2, label: Text('月間')),
                          ButtonSegment(value: 3, label: Text('年間')),
                          ButtonSegment(value: 4, label: Text('累計')),
                        ],
                        selected: const {0},
                        onSelectionChanged: (_) {},
                      ),
                      SpacedSegmentedButton<int>(
                        direction: Axis.vertical,
                        segments: const [
                          ButtonSegment(value: 0, label: Text('弱')),
                          ButtonSegment(value: 1, label: Text('普通')),
                        ],
                        selected: const {1},
                        onSelectionChanged: (_) {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final buttons = find.descendant(
      of: find.byKey(const Key('spacedSwitch')),
      matching: find.byType(FilledButton),
    );
    expect(buttons, findsNWidgets(2));
    final first = tester.getRect(buttons.at(0));
    final second = tester.getRect(buttons.at(1));
    expect(second.left - first.right, greaterThanOrEqualTo(6));
    expect(first.width, closeTo(second.width, 0.5));

    await tester.tap(find.text('縦画面'));
    await tester.pump();
    expect(selected, {true});

    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    final out = Directory('build/spacing-visual')..createSync(recursive: true);
    await tester.runAsync(
      () => File('${out.path}/spaced-segmented.png').writeAsBytes(bytes!),
    );
  });
}
