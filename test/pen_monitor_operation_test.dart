import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:niarim/widgets/app_scroll_behavior.dart';
import 'package:niarim/widgets/brush_hover_cursor.dart';
import 'package:niarim/widgets/horizontal_wheel_scroll.dart';
import 'package:niarim/widgets/pointer_back_and_escape.dart';
import 'package:niarim/widgets/secondary_click_menu.dart';
import 'package:niarim/widgets/stepped_slider.dart';

/// ペンタブ・液タブ・モニター操作の横展開（2026-12-15）：
/// 横帯の通常ホイール、スライダーのホイール、右クリックメニュー、
/// マウス戻るボタン・Esc、ブラシ径ホバー円。
void main() {
  Future<void> wheel(WidgetTester tester, Offset at, double dy) async {
    await tester.sendEventToBinding(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: at,
        scrollDelta: Offset(0, dy),
      ),
    );
    await tester.pump();
  }

  Future<void> rightClick(WidgetTester tester, Offset at) async {
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await gesture.addPointer(location: at);
    await gesture.down(at);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('plain wheel scrolls a horizontal strip sideways', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: SizedBox(
            height: 60,
            child: ListView.builder(
              controller: controller,
              scrollDirection: Axis.horizontal,
              itemCount: 50,
              itemBuilder: (_, i) => SizedBox(width: 80, child: Text('$i')),
            ),
          ),
        ),
      ),
    );
    expect(controller.offset, 0);
    await wheel(tester, const Offset(200, 30), 120);
    expect(controller.offset, greaterThan(0));
    final after = controller.offset;
    await wheel(tester, const Offset(200, 30), -120);
    expect(controller.offset, lessThan(after));
  });

  testWidgets('HorizontalWheelScrollScope can stop the conversion', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: HorizontalWheelScrollScope(
            enabled: false,
            child: SizedBox(
              height: 60,
              child: ListView.builder(
                controller: controller,
                scrollDirection: Axis.horizontal,
                itemCount: 50,
                itemBuilder: (_, i) => SizedBox(width: 80, child: Text('$i')),
              ),
            ),
          ),
        ),
      ),
    );
    await wheel(tester, const Offset(200, 30), 120);
    expect(controller.offset, 0);
  });

  testWidgets('wheel over a stepped slider steps its value', (tester) async {
    var value = 50.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SteppedSlider(
              value: value,
              min: 0,
              max: 100,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      ),
    );
    final center = tester.getCenter(find.byType(Slider));
    await wheel(tester, center, -100);
    expect(value, 51);
    await wheel(tester, center, 100);
    expect(value, 50);
  });

  testWidgets('wheel at the slider end does not change the value', (
    tester,
  ) async {
    var value = 100.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SteppedSlider(
              value: value,
              min: 0,
              max: 100,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      ),
    );
    await wheel(tester, tester.getCenter(find.byType(Slider)), -100);
    expect(value, 100);
  });

  testWidgets('right click on a row opens its popup menu', (tester) async {
    String? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SecondaryClickMenu(
            child: ListTile(
              title: const Text('row'),
              trailing: PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (v) => chosen = v,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await rightClick(tester, const Offset(100, 28));
    expect(find.text('Edit'), findsOneWidget);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(chosen, 'edit');
  });

  testWidgets('right click opens a GestureDetector more-vert menu', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SecondaryClickMenu(
            child: ListTile(
              title: const Text('layer'),
              trailing: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => opened++,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(Icons.more_vert),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await rightClick(tester, const Offset(100, 28));
    expect(opened, 1);
  });

  testWidgets('right click without a menu falls back to long-press action', (
    tester,
  ) async {
    var fellBack = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SecondaryClickMenu(
            onNoMenu: () => fellBack++,
            child: const ListTile(title: Text('plain')),
          ),
        ),
      ),
    );
    await rightClick(tester, const Offset(100, 28));
    expect(fellBack, 1);
  });

  testWidgets('mouse back button and Escape go back', (tester) async {
    var backs = 0;
    var canEscape = true;
    await tester.pumpWidget(
      MaterialApp(
        home: PointerBackAndEscape(
          canEscapeBack: () => canEscape,
          onBack: () => backs++,
          child: const Scaffold(body: Text('screen')),
        ),
      ),
    );
    await tester.sendEventToBinding(
      const PointerDownEvent(
        kind: PointerDeviceKind.mouse,
        position: Offset(100, 100),
        buttons: kBackMouseButton,
      ),
    );
    await tester.pump();
    expect(backs, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(backs, 2);

    canEscape = false;
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(backs, 2);
  });

  testWidgets('brush hover cursor paints at the brush diameter', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: BrushHoverCursor(diameter: 48))),
      ),
    );
    expect(tester.getSize(find.byType(BrushHoverCursor)), const Size(48, 48));
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(BrushHoverCursor),
        matching: find.byType(CustomPaint),
      ),
    );
    expect((paint.painter! as BrushHoverCursorPainter).diameter, 48);
  });
}
