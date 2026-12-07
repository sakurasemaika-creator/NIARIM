import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/focus_mode_menu.dart';
import 'package:niarim/services/first_use_tooltip_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('minimizing hides the body and expanding restores its state', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FocusModeMenu(
            collapseTooltip: 'Minimize',
            expandTooltip: 'Expand',
            child: _CounterContent(),
          ),
        ),
      ),
    );

    expect(find.text('Count: 0'), findsOneWidget);
    final menuSurface = find.byKey(const ValueKey('focus-mode-menu-surface'));
    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-toggle')));
    await tester.pumpAndSettle();

    expect(find.text('Count: 0'), findsNothing);
    expect(
      tester.getRect(menuSurface).height,
      closeTo(48, 1),
      reason: 'minimized mode should collapse the panel to its header only',
    );

    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Count: 0'), findsOneWidget);

    await tester.tap(find.text('Increase'));
    await tester.pump();
    expect(find.text('Count: 1'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-toggle')));
    await tester.pumpAndSettle();

    expect(find.text('Count: 1'), findsOneWidget);
  });

  testWidgets('drag handle moves the menu and keeps it inside the viewport', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FocusModeMenu(
            collapseTooltip: 'Minimize',
            expandTooltip: 'Expand',
            child: SizedBox(
              width: 180,
              height: 80,
              child: Center(child: Text('Preview controls')),
            ),
          ),
        ),
      ),
    );

    final surface = find.byKey(const ValueKey('focus-mode-menu-surface'));
    final handle = find.byKey(const ValueKey('focus-mode-menu-drag-handle'));

    final before = tester.getRect(surface);
    await tester.drag(handle, const Offset(-100, -100));
    await tester.pumpAndSettle();
    final moved = tester.getRect(surface);

    expect(moved.left, lessThan(before.left));
    expect(moved.top, lessThan(before.top));

    await tester.drag(handle, const Offset(2000, -2000));
    await tester.pumpAndSettle();
    final atFarEdge = tester.getRect(surface);
    expect(atFarEdge.right, lessThanOrEqualTo(400));
    expect(atFarEdge.top, greaterThanOrEqualTo(0));

    await tester.drag(handle, const Offset(-4000, 4000));
    await tester.pumpAndSettle();
    final returned = tester.getRect(surface);
    expect(returned.left, greaterThanOrEqualTo(0));
    expect(returned.bottom, lessThanOrEqualTo(800));

    // A minimized handle must still use the expanded panel's bounds.
    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-toggle')));
    await tester.pumpAndSettle();
    await tester.drag(handle, const Offset(2000, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-toggle')));
    await tester.pumpAndSettle();
    final restored = tester.getRect(surface);
    expect(restored.right, lessThanOrEqualTo(400));
    expect(restored.top, greaterThanOrEqualTo(0));
  });
  testWidgets(
    'header title and move grip are centered in one row; title stays draggable',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FocusModeMenu(
              title: '色調調整',
              collapseTooltip: 'Minimize',
              expandTooltip: 'Expand',
              closeTooltip: 'Close',
              onClose: () {},
              child: const SizedBox(width: 180, height: 80),
            ),
          ),
        ),
      );

      expect(find.text('色調調整'), findsOneWidget);
      final surface = find.byKey(const ValueKey('focus-mode-menu-surface'));
      final header = tester.getRect(
        find.byKey(const ValueKey('focus-mode-menu-header')),
      );
      final move = tester.getRect(
        find.byKey(const ValueKey('focus-mode-menu-drag-handle')),
      );
      final title = tester.getRect(
        find.byKey(const ValueKey('focus-mode-menu-title')),
      );
      final moveGrip = tester.getRect(
        find.byKey(const ValueKey('focus-mode-menu-move-grip')),
      );
      final moveGripHandle = tester.getRect(
        find.byKey(const ValueKey('focus-mode-menu-move-grip-handle')),
      );
      final resize = tester.getRect(
        find.byKey(const ValueKey('focus-mode-menu-resize-handle')),
      );
      final close = tester.getRect(
        find.byKey(const ValueKey('focus-mode-menu-close')),
      );

      expect(
        header.height,
        closeTo(48, 0.1),
        reason: 'title and grip stay inside one unchanged header row',
      );
      expect(resize.left, closeTo(tester.getRect(surface).left, 0.1));
      expect(move.right, closeTo(close.left, 0.1));
      expect(
        move.width,
        greaterThan(80),
        reason: 'the title and grip share the full central area',
      );
      expect(title.center.dx, closeTo(move.center.dx, 0.1));
      expect(moveGrip.center.dx, closeTo(title.center.dx, 0.1));
      expect(moveGripHandle.center.dx, closeTo(title.center.dx, 0.1));
      expect(
        moveGrip.top,
        greaterThan(title.bottom),
        reason: 'the move grip is stacked directly beneath the centered title',
      );
      expect(close.right, closeTo(tester.getRect(surface).right, 0.1));

      // The visible title is itself an easy-to-hit move target; users do not
      // need to aim precisely at the tiny central grip.
      final beforeTitleDrag = tester.getRect(surface);
      await tester.drag(find.text('色調調整'), const Offset(-10, -36));
      await tester.pumpAndSettle();
      final afterTitleDrag = tester.getRect(surface);
      expect(afterTitleDrag.left, closeTo(beforeTitleDrag.left - 10, 0.1));
      expect(afterTitleDrag.top, closeTo(beforeTitleDrag.top - 36, 0.1));
    },
  );

  testWidgets('starts at bottom-right with a single-row control header', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FocusModeMenu(
            collapseTooltip: 'Minimize',
            expandTooltip: 'Expand',
            closeTooltip: 'Close',
            onClose: () {},
            child: const SizedBox(width: 180, height: 120),
          ),
        ),
      ),
    );

    final surface = find.byKey(const ValueKey('focus-mode-menu-surface'));
    final rect = tester.getRect(surface);
    final minimize = tester.getRect(
      find.byKey(const ValueKey('focus-mode-menu-toggle')),
    );
    final move = tester.getRect(
      find.byKey(const ValueKey('focus-mode-menu-drag-handle')),
    );
    final title = tester.getRect(
      find.byKey(const ValueKey('focus-mode-menu-title')),
    );
    final moveGrip = tester.getRect(
      find.byKey(const ValueKey('focus-mode-menu-move-grip')),
    );
    final moveGripHandle = tester.getRect(
      find.byKey(const ValueKey('focus-mode-menu-move-grip-handle')),
    );
    final close = tester.getRect(
      find.byKey(const ValueKey('focus-mode-menu-close')),
    );
    final resize = tester.getRect(
      find.byKey(const ValueKey('focus-mode-menu-resize-handle')),
    );

    expect(rect.right, closeTo(388, 0.1));
    expect(rect.bottom, closeTo(788, 0.1));
    expect(resize.left, closeTo(rect.left, 0.1));
    expect(minimize.left, closeTo(rect.left + 48, 0.1));
    expect(move.left, closeTo(minimize.right, 0.1));
    expect(move.right, closeTo(close.left, 0.1));
    expect(moveGrip.center.dx, closeTo(title.center.dx, 0.1));
    expect(moveGripHandle.center.dx, closeTo(title.center.dx, 0.1));
    expect(moveGrip.top, greaterThan(title.bottom));
  });

  testWidgets(
    'top-left resize handle changes width and height and anchors bottom-right',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FocusModeMenu(
              collapseTooltip: 'Minimize',
              expandTooltip: 'Expand',
              child: SizedBox(width: 220, height: 140),
            ),
          ),
        ),
      );

      final surface = find.byKey(const ValueKey('focus-mode-menu-surface'));
      final resizeHandle = find.byKey(
        const ValueKey('focus-mode-menu-resize-handle'),
      );
      final moveArea = find.byKey(
        const ValueKey('focus-mode-menu-drag-handle'),
      );
      final title = find.byKey(const ValueKey('focus-mode-menu-title'));
      final moveGrip = find.byKey(const ValueKey('focus-mode-menu-move-grip'));
      final before = tester.getRect(surface);
      expect(
        tester.getRect(moveGrip).center.dx,
        closeTo(tester.getRect(title).center.dx, 0.1),
        reason: 'the visual grip is vertically stacked beneath the title',
      );
      expect(
        tester.getRect(moveArea).right,
        closeTo(before.right, 0.1),
        reason:
            'without trailing actions the centered title/grip region fills the header',
      );
      await tester.drag(resizeHandle, const Offset(-60, -50));
      await tester.pumpAndSettle();
      final larger = tester.getRect(surface);

      expect(larger.width, closeTo(before.width + 60, 0.1));
      expect(larger.height, closeTo(before.height + 50, 0.1));
      expect(larger.right, closeTo(before.right, 0.1));
      expect(larger.bottom, closeTo(before.bottom, 0.1));

      await tester.drag(resizeHandle, const Offset(40, 30));
      await tester.pumpAndSettle();
      final smaller = tester.getRect(surface);
      expect(smaller.width, closeTo(larger.width - 40, 0.1));
      expect(smaller.height, closeTo(larger.height - 30, 0.1));
      expect(smaller.right, closeTo(before.right, 0.1));
      expect(smaller.bottom, closeTo(before.bottom, 0.1));

      await tester.tap(find.byKey(const ValueKey('focus-mode-menu-toggle')));
      await tester.pumpAndSettle();
      await tester.drag(resizeHandle, const Offset(0, -45));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('focus-mode-menu-toggle')));
      await tester.pumpAndSettle();
      final restored = tester.getRect(surface);
      expect(restored.height, closeTo(smaller.height + 45, 0.1));
      expect(restored.bottom, closeTo(smaller.bottom, 0.1));
    },
  );

  testWidgets('narrowing keeps all header controls inside the window', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FocusModeMenu(
            collapseTooltip: 'Minimize',
            expandTooltip: 'Expand',
            closeTooltip: 'Close',
            onClose: () {},
            child: const SizedBox(width: 180, height: 80),
          ),
        ),
      ),
    );

    final surface = find.byKey(const ValueKey('focus-mode-menu-surface'));
    final resize = find.byKey(const ValueKey('focus-mode-menu-resize-handle'));
    final before = tester.getRect(surface);
    await tester.drag(resize, const Offset(1000, 0));
    await tester.pumpAndSettle();

    final narrowed = tester.getRect(surface);
    // 所有者の依頼（2026-12-04）：「小さな画面でも誤操作が極力なくなるつくりを
    // 心がけてください」。The narrowest window still gives resize, minimize,
    // the panel menu and close 48px each (plus the gap before close and room
    // for the handle).
    expect(narrowed.width, closeTo(248, 0.1));
    for (final key in [
      'focus-mode-menu-resize-handle',
      'focus-mode-menu-toggle',
      'focus-mode-menu-close',
    ]) {
      final control = tester.getRect(find.byKey(ValueKey(key)));
      expect(control.width, greaterThanOrEqualTo(48), reason: key);
      expect(control.height, greaterThanOrEqualTo(48), reason: key);
    }
    expect(narrowed.right, closeTo(before.right, 0.1));
    expect(
      tester.getRect(find.byKey(const ValueKey('focus-mode-menu-close'))).right,
      closeTo(narrowed.right, 0.1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('menu keeps its raised surface without a heavy outline', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FocusModeMenu(
            collapseTooltip: 'Minimize',
            expandTooltip: 'Expand',
            child: SizedBox(width: 180, height: 60),
          ),
        ),
      ),
    );

    final surface = find.byKey(const ValueKey('focus-mode-menu-surface'));
    final material = tester.widget<Material>(
      find.descendant(of: surface, matching: find.byType(Material)).first,
    );
    expect(material.elevation, 0);
    expect(material.shape, isA<RoundedRectangleBorder>());
    expect((material.shape! as RoundedRectangleBorder).side, BorderSide.none);
  });

  testWidgets('a title that does not fit is cut with an ellipsis', (
    tester,
  ) async {
    // Owner decision 2026-12-07: this window shows a long title with an
    // ellipsis, changing the 2026-11-11 hide-when-it-does-not-fit rule
    // for this window (the rule still applies to screen names elsewhere).
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> show(String title) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FocusModeMenu(
            title: title,
            maxWidth: 200,
            onClose: () {},
            collapseTooltip: 'Minimize',
            expandTooltip: 'Expand',
            child: const SizedBox(width: 120, height: 40),
          ),
        ),
      ),
    );
    await show('Tool');
    expect(find.text('Tool'), findsOneWidget);
    expect(find.byKey(const Key('dataTitleFullName')), findsNothing);
    const long = 'A much longer panel title than the header holds';
    await show(long);
    expect(find.text(long), findsOneWidget);
    final text = tester.widget<Text>(find.text(long));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(find.byKey(const Key('dataTitleFullName')), findsOneWidget);
    expect(find.bySemanticsLabel(long), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first tap on the title shows the pull-down hint once', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = FirstUseTooltipService();
    await service.init();
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider<FirstUseTooltipService>.value(
        value: service,
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: FocusModeMenu(
              title: '色調調整',
              collapseTooltip: 'Minimize',
              expandTooltip: 'Expand',
              closeTooltip: 'Close',
              onClose: () {},
              child: const SizedBox(width: 180, height: 80),
            ),
          ),
        ),
      ),
    );

    const hint =
        'When the window is at the bottom of the screen, pulling the title further down shrinks the window, and lifting your finger collapses it.';
    expect(find.text(hint), findsNothing);
    await tester.tap(find.text('色調調整'));
    await tester.pumpAndSettle();
    expect(find.text(hint), findsOneWidget);

    // Closing the card marks it seen: tapping the title again shows nothing.
    await tester.tap(find.text(hint));
    await tester.pumpAndSettle();
    expect(find.text(hint), findsNothing);
    await tester.tap(find.text('色調調整'));
    await tester.pumpAndSettle();
    expect(find.text(hint), findsNothing);
    expect(service.hasSeen('focus_mode_menu_pull_down'), isTrue);
    expect(tester.takeException(), isNull);
  });
}

class _CounterContent extends StatefulWidget {
  const _CounterContent();

  @override
  State<_CounterContent> createState() => _CounterContentState();
}

class _CounterContentState extends State<_CounterContent> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('Count: $_count'),
      TextButton(
        onPressed: () => setState(() => _count++),
        child: const Text('Increase'),
      ),
    ],
  );
}
