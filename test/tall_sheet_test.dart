import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/widgets/tall_sheet.dart';

/// 縦に長い一覧のシート（[showTallSheet]）：通知の帯の下に出る・つまみで高さが
/// 変わる・×で閉じる・一覧の一番上からさらに下へ引くと閉じる・一覧の中の普通の
/// スクロールはそのまま。
void main() {
  const statusBar = 32.0;
  const screen = Size(390, 844);

  Future<void> open(WidgetTester tester, {int rows = 40}) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: statusBar);
    tester.view.viewPadding = const FakeViewPadding(top: statusBar);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showTallSheet<void>(
                  context: context,
                  title: '設定/編集',
                  builder: (ctx) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < rows; i++)
                        ListTile(key: ValueKey('row$i'), title: Text('row $i')),
                    ],
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
  }

  Rect sheetRect(WidgetTester tester) =>
      tester.getRect(find.byType(BottomSheet));

  ScrollPosition listPosition(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(TallSheet),
          matching: find.byType(Scrollable),
        ),
      )
      .position;

  Future<void> dragList(WidgetTester tester, double dy) async {
    // 2回に分けて動かす（1回目でスロップを越える。合わせてdy動く）。
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(TallSheet)) + const Offset(0, 40),
    );
    await gesture.moveBy(Offset(0, dy.sign * 30));
    await tester.pump();
    await gesture.moveBy(Offset(0, dy - dy.sign * 30));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('opens below the status bar, at three quarters of the room', (
    tester,
  ) async {
    await open(tester);
    final rect = sheetRect(tester);
    expect(rect.top, greaterThanOrEqualTo(statusBar));
    expect(rect.bottom, screen.height);
    final room = screen.height - statusBar;
    expect(rect.height, closeTo(room * TallSheet.initialShare, 1));
    // The header row: handle in the middle, close button 48×48 at the end.
    expect(find.byKey(TallSheet.handleKey), findsOneWidget);
    final close = tester.getRect(find.byKey(TallSheet.closeKey));
    expect(close.width, 48);
    expect(close.height, 48);
    expect(close.right, closeTo(screen.width, 0.5));
    expect(find.text('設定/編集'), findsOneWidget);
  });

  testWidgets('the handle resizes the sheet up to just below the status bar', (
    tester,
  ) async {
    await open(tester);
    final before = sheetRect(tester).height;
    await tester.drag(find.byKey(TallSheet.handleKey), const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(sheetRect(tester).top, statusBar + TallSheet.topGap);

    await tester.drag(find.byKey(TallSheet.handleKey), const Offset(0, 300));
    await tester.pumpAndSettle();
    final lowered = sheetRect(tester).height;
    expect(lowered, closeTo(screen.height - statusBar - 8 - 300, 1));
    expect(lowered, lessThan(before));
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('dragging the handle below the least height closes the sheet', (
    tester,
  ) async {
    await open(tester);
    await tester.drag(find.byKey(TallSheet.handleKey), const Offset(0, 520));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('the close button closes the sheet', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(TallSheet.closeKey));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('pulling down at the top of the list closes the sheet', (
    tester,
  ) async {
    await open(tester);
    expect(listPosition(tester).pixels, 0);
    await dragList(tester, 120);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('a short pull at the top springs back', (tester) async {
    await open(tester);
    final before = sheetRect(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(TallSheet)),
    );
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    // The top edge follows the finger down while pulling.
    expect(sheetRect(tester).top, closeTo(before.top + 70, 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(sheetRect(tester), before);
  });

  testWidgets('a fling down from the top closes the sheet', (tester) async {
    await open(tester);
    await tester.fling(
      find.byType(TallSheet),
      const Offset(0, 60),
      1500,
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('the list still scrolls inside the sheet', (tester) async {
    await open(tester);
    final before = sheetRect(tester);
    await dragList(tester, -300);
    expect(listPosition(tester).pixels, closeTo(300, 1));
    expect(sheetRect(tester), before);

    // Scrolling back down (not past the top) only scrolls the list.
    await dragList(tester, 200);
    expect(listPosition(tester).pixels, closeTo(100, 1));
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(sheetRect(tester), before);

    // Reaching the top in the same drag and pulling a little further does
    // not close it; a fast fling that only just reaches the top does not
    // close it either.
    await dragList(tester, 130);
    expect(listPosition(tester).pixels, 0);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(sheetRect(tester), before);
    await dragList(tester, -100);
    expect(listPosition(tester).pixels, closeTo(100, 1));
    await tester.fling(
      find.byType(TallSheet),
      const Offset(0, 140),
      1500,
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('a short list keeps its own height and still pulls to close', (
    tester,
  ) async {
    await open(tester, rows: 3);
    final rect = sheetRect(tester);
    expect(rect.height, lessThan((screen.height - statusBar) * 0.5));
    await dragList(tester, 120);
    expect(find.byType(BottomSheet), findsNothing);
  });
}
