// 所有者の依頼（2026-12-02）：「フローティングプレビューのボタン位置は閉じると
// 大きさを入れ替えて、詳細への上にドラッグハンドルを付ける…似たようなやつは
// 集中モードウィンドウでしたっけ？それを参考に…可能な限りこういうUI、デザイン、
// 操作は揃えておきたい」。浮かぶ窓（集中モードの窓・キャンバスの参照画像の窓）の
// 見出しは同じ形：大きさの印は左端（左・上へ引くと大きくなり、右下の角は動かない）、
// 真ん中に題とつまみ（共通のつまみ`DragHandleBar`）、閉じるは右端、1行48px。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/focus_mode_menu.dart';
import 'package:niarim/screens/canvas/widgets/reference_window.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/drag_handle_bar.dart';
import 'package:niarim/widgets/resize_corner_glyph.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the reference window header is laid out like the focus window', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    addTearDown(theme.dispose);
    final controller = ReferenceImageController();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(412, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var closed = false;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: theme,
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Stack(
              children: [
                ReferenceWindow(
                  controller: controller,
                  onClose: () => closed = true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final window = find.byKey(const ValueKey('referenceFloatingWindow'));
    final resize = find.byKey(const ValueKey('referenceWindowResize'));
    final move = find.byKey(const ValueKey('referenceWindowMove'));
    final close = find.byKey(const ValueKey('referenceWindowClose'));
    final before = tester.getRect(window);
    // Resize at the left end, close at the right end, one 48px row.
    expect(tester.getRect(resize).left, before.left);
    expect(tester.getRect(resize).top, before.top);
    expect(tester.getRect(resize).height, 48);
    expect(tester.getRect(close).right, before.right);
    expect(tester.getRect(close).height, 48);
    expect(
      find.descendant(of: resize, matching: find.byType(ResizeCornerGlyph)),
      findsOneWidget,
    );
    // The title over the shared drag handle, both centred in the middle.
    final grip = find.descendant(
      of: move,
      matching: find.byType(DragHandleBar),
    );
    expect(grip, findsOneWidget);
    final title = tester.getRect(
      find.descendant(
        of: move,
        matching: find.text(
          lookupAppLocalizations(const Locale('ja')).referenceWindowTitle,
        ),
      ),
    );
    expect(tester.getRect(grip).top, greaterThanOrEqualTo(title.bottom));
    expect(
      tester.getRect(grip).center.dx,
      closeTo(tester.getRect(move).center.dx, .5),
    );
    // Dragging the middle moves the window.
    await tester.drag(move, const Offset(30, 40));
    await tester.pumpAndSettle();
    final moved = tester.getRect(window);
    expect(moved.size, before.size);
    expect(moved.topLeft, isNot(before.topLeft));
    // Dragging the resize mark left and up grows it; the bottom-right corner
    // stays.
    await tester.drag(resize, const Offset(-30, -20));
    await tester.pumpAndSettle();
    final larger = tester.getRect(window);
    expect(larger.width, closeTo(moved.width + 30, .01));
    expect(larger.height, closeTo(moved.height + 20, .01));
    expect(larger.bottomRight, moved.bottomRight);
    // 所有者の依頼（2026-12-04）：「小さな画面でも誤操作が極力なくなるつくりを
    // 心がけてください」。At its smallest the window still gives every header
    // button 48 × 48, none touching, with 8px between the image button and
    // close.
    await tester.drag(resize, const Offset(1000, 0));
    await tester.pumpAndSettle();
    final smallest = tester.getRect(window);
    expect(smallest.width, closeTo(192, .01));
    final addImage = find.descendant(
      of: find.byKey(const ValueKey('referenceFloatingWindow')),
      matching: find.byIcon(Icons.add_photo_alternate_outlined),
    );
    final addButton = tester.getRect(
      find.ancestor(of: addImage, matching: find.byType(IconButton)),
    );
    for (final rect in [
      tester.getRect(resize),
      addButton,
      tester.getRect(close),
    ]) {
      expect(rect.width, greaterThanOrEqualTo(48));
      expect(rect.height, greaterThanOrEqualTo(48));
    }
    expect(tester.getRect(close).left - addButton.right, closeTo(8, .01));
    expect(addButton.left, greaterThanOrEqualTo(tester.getRect(resize).right));
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(closed, isTrue);
  });

  testWidgets('the focus window grip is the shared drag handle', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FocusModeMenu(
            title: '色調補正',
            collapseTooltip: 'Minimize',
            expandTooltip: 'Expand',
            closeTooltip: 'Close',
            onClose: () {},
            child: const SizedBox(width: 180, height: 80),
          ),
        ),
      ),
    );
    final bar = tester.getRect(
      find.byKey(const ValueKey('focus-mode-menu-move-grip')),
    );
    expect(
      bar.size,
      const Size(DragHandleBar.barWidth, DragHandleBar.barHeight),
    );
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('focus-mode-menu-move-grip')),
        matching: find.byType(DragHandleBar),
      ),
      findsOneWidget,
    );
    expect(find.byType(ResizeCornerGlyph), findsOneWidget);
  });
}
