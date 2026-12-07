// キャンバスのフレーム一覧を指で送ると、送るたびに今のコマが替わり、
// キャンバスの画面を組み立て直す。以前はそのたびにツールバーのボタンを
// 全部（約300の部品）組み立て直していた（ツールバーはコマに関係しない）。
// 今はツールの設定（今のツール・色・サブツール・向き）が同じ間は、前に
// 作ったツールバーをそのまま使う（`ToolbarWidget.sameSettingsAs`）。
//
// 送ってもツールバーの中を1つも組み立て直さないこと、ツール・色を替えると
// ツールバーがそれを映すこと、ツールバーの設定が全部比べられていること
// （設定を足して比べ忘れると古い表示が残る）を見張る。
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart' show DrawingTool;
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/widgets/tool_glyph.dart';

import 'helpers/home_app_harness.dart';

void main() {
  testWidgets('scrubbing the frame strip changes the frame without rebuilding '
      'the toolbar, and the toolbar follows the tool', (tester) async {
    final h = HomeAppHarness.prepare(tester);
    late String id;
    await h.open(
      size: const Size(390, 844),
      seed: (s) async {
        final p = await s.createProject(
          name: 'long',
          fps: 24,
          durationSeconds: 4,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 64,
          exportHeight: 36,
        );
        id = p.id;
      },
    );
    appRouter.push('/canvas/$id');
    Future<void> frames([int n = 8]) async {
      for (var i = 0; i < n; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump(const Duration(milliseconds: 30));
      }
    }

    await frames(12);
    int currentFrame() =>
        tester.widget<CanvasArea>(find.byType(CanvasArea)).currentFrame;
    final toolbar = find.byType(ToolbarWidget);
    expect(toolbar, findsOneWidget);

    // Every element rebuilt, and those inside the toolbar.
    var rebuilt = 0;
    var insideToolbar = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      rebuilt++;
      var inside = false;
      element.visitAncestorElements((ancestor) {
        if (ancestor.widget is ToolbarWidget) {
          inside = true;
          return false;
        }
        return true;
      });
      if (inside || element.widget is ToolbarWidget) insideToolbar++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    final strip = find
        .ancestor(
          of: find.byKey(const ValueKey('frameStripCell0')),
          matching: find.byType(Scrollable),
        )
        .evaluate()
        .first;
    final stripFinder = find.byElementPredicate((e) => identical(e, strip));
    final frameBefore = currentFrame();
    for (var r = 0; r < 3; r++) {
      await tester.drag(stripFinder, const Offset(-120, 0));
      await frames();
    }
    expect(currentFrame(), isNot(frameBefore), reason: 'the scrub moved');
    expect(rebuilt, greaterThan(0));
    expect(insideToolbar, 0, reason: 'the toolbar is kept while scrubbing');

    // The toolbar still follows the tool.
    final eraser = find.descendant(
      of: toolbar,
      matching: find.byWidgetPredicate(
        (w) => w is ToolGlyph && w.icon == ToolGlyphs.eraser.data,
      ),
    );
    expect(eraser, findsWidgets);
    await tester.ensureVisible(eraser.first);
    await tester.tap(eraser.first);
    // The button also takes a double tap (its description): the tap counts
    // once the double tap could no longer come.
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await frames(4);
    expect(
      tester.widget<ToolbarWidget>(toolbar).currentTool,
      DrawingTool.eraser,
    );
    expect(insideToolbar, greaterThan(0), reason: 'a new tool shows');
    debugOnRebuildDirtyWidget = null;
    await h.close();
  });

  test('every setting of the toolbar is compared before it is kept', () {
    final source = File(
      'lib/screens/canvas/widgets/toolbar_widget.dart',
    ).readAsStringSync();
    final start = source.indexOf('class ToolbarWidget ');
    final body = source.substring(start, source.indexOf('\n}\n', start));
    final compare = body.substring(
      body.indexOf('bool sameSettingsAs('),
      body.indexOf(';', body.indexOf('bool sameSettingsAs(')),
    );
    final fields = RegExp(
      r'^  final ([A-Za-z<>?, ]+) (\w+);',
      multiLine: true,
    ).allMatches(body);
    expect(fields, isNotEmpty);
    for (final field in fields) {
      final type = field.group(1)!;
      final name = field.group(2)!;
      // Callbacks read the screen's state when they are called.
      if (type.contains('Callback') ||
          type.contains('ValueChanged') ||
          type.contains('Function')) {
        continue;
      }
      expect(compare, contains('$name == other.$name'), reason: name);
    }
  });
}
