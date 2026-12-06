// 保持セルの範囲は、キャンバスとタイムラインのフレーム一覧で「ここからここまで」と
// 読めること（所有者の質問、2026-12-02「保持セルってちゃんとキャンバスモードや
// タイムラインモードのフレーム一覧でここからここまでって分かりやすくなって
// ますか？」）。
//
// 以前はキャンバスの一覧で保持セルごとに途切れた線と絵の真ん中の数だけ、
// タイムラインの一覧には何の印も無く、保持セルは同じ絵を3回複製したコマと
// 見分けられなかった。今は両方の一覧で、絵のあるコマの点から保持セルの最後まで
// 1本の線が続いて縦の止めで終わり（HoldRangePainter）、絵のあるコマの角に
// 「×3」、保持セルは絵を薄く見せ、今のコマがその範囲にあれば範囲全体を淡く囲む。
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/widgets/frame_strip_widget.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/frame_hold_marks.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/project_storage.dart';

Future<void> _settle(WidgetTester tester, [int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  test('held runs follow the frames: the drawn frame and its held cells', () {
    Frame f(int i, {bool held = false}) => Frame(index: i, held: held);
    final runs = HoldRuns.of([
      f(0),
      f(1),
      f(2, held: true),
      f(3, held: true),
      f(4),
      f(5),
      f(6, held: true),
    ]);
    expect(runs.length, 2);
    expect((runs.startOf(0), runs.lengthOf(0)), (1, 3));
    expect((runs.startOf(1), runs.lengthOf(1)), (5, 2));
    expect(
      [for (var i = 0; i < 8; i++) runs.runAt(i)],
      [-1, 0, 0, 0, -1, 1, 1, -1],
    );
    expect([for (var i = 0; i < 7; i++) runs.holdOf(i)], [1, 3, 1, 1, 1, 2, 1]);
    expect(HoldRuns.of([f(0), f(1)]).isEmpty, isTrue);
    // The same counting as the work's own hold length.
    final frames = [f(0), f(1, held: true), f(2), f(3, held: true)];
    final pairs = HoldRuns.of(frames);
    for (var i = 0; i < frames.length; i++) {
      if (frames[i].held) continue;
      expect(pairs.holdOf(i), holdLengthIn(frames, i));
    }
  });

  testWidgets('the canvas strip and the timeline frame list mark a held '
      'range from its drawn cell to its last held cell', (tester) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': 'ja',
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();
    await loadAppFonts(tester);
    appRouter.go('/home');
    final providers = (await tester.runAsync(buildAppProviders))!;
    final root = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: root,
        child: MultiProvider(providers: providers, child: const NiarimApp()),
      ),
    );
    await _settle(tester);
    final context = tester.element(find.byType(NiarimApp));
    final ps = context.read<ProjectService>();
    final theme = context.read<ThemeService>().current;
    final l10n = lookupAppLocalizations(const Locale('ja'));
    late String id;
    await tester.runAsync(() async {
      final project = await ps.createProject(
        name: '保持セルの範囲',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 240,
      );
      id = project.id;
    });
    final sceneId = ps.scenesOf(id).first.id;
    ps.setSceneFrameCount(id, sceneId, 4);
    // A B B B C D: B (cell 2) is held for 3 cells (cells 2–4).
    ps.setFrameHold(id, sceneId, 1, 3);
    expect(ps.frameCount(id, sceneId), 6);

    Future<ui.Image> grab() async {
      await tester.pump();
      final boundary =
          root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() => boundary.toImage()))!;
    }

    Future<Color> pixel(ui.Image image, Offset at) async {
      final data = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      final i = (at.dy.floor() * image.width + at.dx.floor()) * 4;
      return Color.fromARGB(
        data.getUint8(i + 3),
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
    }

    bool isInk(Color c) {
      final ink = theme.menuTextColor;
      return (c.r - ink.r).abs() < 0.12 &&
          (c.g - ink.g).abs() < 0.12 &&
          (c.b - ink.b).abs() < 0.12;
    }

    /// Checks the marks of one list: [cell] gives a cell's key, [lineY] the
    /// hold line's height in a cell's rect.
    Future<HoldRangePainter> checkMarks(
      String overlayKey,
      ValueKey<String> Function(int) cell,
      double Function(Rect) lineY,
    ) async {
      final painterFinder = find.descendant(
        of: find.byKey(Key(overlayKey)),
        matching: find.byType(CustomPaint),
      );
      final painter =
          tester.widget<CustomPaint>(painterFinder).painter!
              as HoldRangePainter;
      expect(painter.runs.length, 1);
      expect((painter.runs.startOf(0), painter.runs.lengthOf(0)), (1, 3));

      // "×3" in the corner of the drawn cell (cell 2) only.
      for (var i = 0; i < 6; i++) {
        expect(
          find.descendant(of: find.byKey(cell(i)), matching: find.text('×3')),
          i == 1 ? findsOneWidget : findsNothing,
          reason: 'the count on cell ${i + 1}',
        );
        expect(
          find.descendant(
            of: find.byKey(cell(i)),
            matching: find.byType(HeldCellVeil),
          ),
          i == 2 || i == 3 ? findsOneWidget : findsNothing,
          reason: 'the veil on cell ${i + 1}',
        );
      }
      // The held cells keep their label (the timeline's cell adds its
      // number after it).
      expect(
        find.bySemanticsLabel(
          RegExp('^${RegExp.escape(l10n.frameStripHeldCellLabel(2))}'),
        ),
        findsNWidgets(2),
      );
      final drawn = tester.getRect(find.byKey(cell(1)));
      final badge = tester.getRect(
        find.descendant(
          of: find.byKey(cell(1)),
          matching: find.byKey(const ValueKey('holdCountBadge')),
        ),
      );
      expect(badge.top - drawn.top, lessThan(drawn.height * 0.2));
      expect(drawn.right - badge.right, lessThan(drawn.width * 0.2));

      // One line from the drawn cell across the gaps to the last held cell,
      // and nothing after it.
      final image = await grab();
      final c2 = tester.getRect(find.byKey(cell(2)));
      final c3 = tester.getRect(find.byKey(cell(3)));
      final c4 = tester.getRect(find.byKey(cell(4)));
      final y = lineY(drawn);
      for (final x in [
        drawn.right - drawn.width * 0.1,
        c2.left,
        c2.left + 0.5,
        c2.center.dx,
        c3.left,
        c3.left + 0.5,
        c3.center.dx,
      ]) {
        expect(
          isInk(await pixel(image, Offset(x, y))),
          isTrue,
          reason: 'the hold line at x $x',
        );
      }
      expect(isInk(await pixel(image, Offset(c4.left + 8, y))), isFalse);
      expect(isInk(await pixel(image, Offset(c4.center.dx, y))), isFalse);
      expect(
        isInk(await pixel(image, Offset(drawn.left + 2, y))),
        isFalse,
        reason: 'the line starts in the drawn cell, not before it',
      );
      image.dispose();
      return painter;
    }

    HoldRangePainter painterOf(String key) =>
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byKey(Key(key)),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as HoldRangePainter;
    Finder canvasOf(String key) => find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(CustomPaint),
    );

    // The canvas (phone). The marks are checked with C (cell 5) chosen, so
    // the current frame's outline is not over the range.
    appRouter.push('/canvas/$id');
    await _settle(tester, 12);
    expect(find.byType(FrameStripWidget), findsOneWidget);
    // The strip ends before its open/close arrow at the right end of the
    // row, so a cell may need scrolling into view first.
    await tester.ensureVisible(find.byKey(const ValueKey('frameStripCell4')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('frameStripCell4')));
    await _settle(tester);
    await checkMarks(
      'frameStripHoldRanges',
      (i) => ValueKey('frameStripCell$i'),
      (r) => r.center.dy,
    );
    // A frame outside the range: no outline.
    expect(painterOf('frameStripHoldRanges').currentRange, isNull);
    expect(canvasOf('frameStripHoldRanges'), isNot(paints..rrect()));
    await tester.ensureVisible(find.byKey(const ValueKey('frameStripCell1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('frameStripCell1')));
    await _settle(tester);
    expect(painterOf('frameStripHoldRanges').currentRange, (1, 3));
    expect(canvasOf('frameStripHoldRanges'), paints..rrect());
    // Choosing a held cell chooses its drawing, and the range stays outlined.
    await tester.ensureVisible(find.byKey(const ValueKey('frameStripCell3')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('frameStripCell3')));
    await _settle(tester);
    expect(painterOf('frameStripHoldRanges').currentRange, (1, 3));
    expect(canvasOf('frameStripHoldRanges'), paints..rrect());

    // The timeline (phone).
    appRouter.go('/home');
    await _settle(tester, 4);
    appRouter.push('/timeline/$id');
    await _settle(tester, 12);
    expect(find.byType(TimelineScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('timelineFrameCell4')));
    await _settle(tester);
    await checkMarks(
      'timelineFrameHoldRanges',
      (i) => ValueKey('timelineFrameCell$i'),
      (r) => r.center.dy,
    );
    expect(painterOf('timelineFrameHoldRanges').currentRange, isNull);
    expect(canvasOf('timelineFrameHoldRanges'), isNot(paints..rrect()));
    // A held cell is the current frame: its whole range is outlined.
    await tester.tap(find.byKey(const ValueKey('timelineFrameCell2')));
    await _settle(tester);
    expect(painterOf('timelineFrameHoldRanges').currentRange, (1, 3));
    expect(canvasOf('timelineFrameHoldRanges'), paints..rrect());
    await tester.tap(find.byKey(const ValueKey('timelineFrameCell1')));
    await _settle(tester);
    expect(painterOf('timelineFrameHoldRanges').currentRange, (1, 3));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  }, timeout: const Timeout(Duration(minutes: 5)));
}
