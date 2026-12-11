import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The filter panel always opens on its list of filters; this scrolls the
/// panel's vertically scrolling tile grid to the card for [filterId] and taps it, as a user
/// would.
Future<void> pickFilterCard(WidgetTester tester, String filterId) async {
  // The panel returns to the unselected gallery in a post-frame callback after opening.
  await tester.pump();
  final card = find.byKey(ValueKey('filter-card-$filterId'));
  final grid = find.byKey(const ValueKey('filter-tile-grid'));
  await tester.scrollUntilVisible(
    card,
    120,
    scrollable: find.descendant(of: grid, matching: find.byType(Scrollable)),
  );
  // A card only partly inside the strip would take the tap off-screen.
  await tester.ensureVisible(card);
  await tester.pump();
  // In a PC dock column shared with other windows the grid can be shorter
  // than one card (the fitted window body leaves only a slice of the
  // 134px card in view), so the card's centre sits below the grid and a
  // centre tap lands on the window behind it. A user taps the visible
  // slice of the card; do the same.
  final visible = tester.getRect(card).intersect(tester.getRect(grid));
  if (visible.isEmpty) {
    await tester.tap(card);
    return;
  }
  await tester.tapAt(
    Offset(visible.center.dx, visible.top + math.min(visible.height / 2, 24)),
  );
}
