import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/canvas/widgets/hsv_color_wheel.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HSV and RGB expose separate selectable buttons', (tester) async {
    final theme = ThemeService();
    addTearDown(theme.dispose);
    var hsv = true;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: theme,
        child: MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => HsvColorWheel(
                size: 236,
                controlsWidth: 288,
                hue: 0,
                saturation: 0.6,
                value: 0.8,
                onHueChanged: (_) {},
                onSvChanged: (_, _) {},
                showHsvSliders: hsv,
                onSliderModeChanged: (value) => setState(() => hsv = value),
              ),
            ),
          ),
        ),
      ),
    );
    final hsvControl = find.byKey(const ValueKey('color-slider-mode-hsv'));
    final rgbControl = find.byKey(const ValueKey('color-slider-mode-rgb'));
    expect(
      tester.getSemantics(hsvControl),
      isSemantics(
        label: 'HSV',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
        hasSelectedState: true,
      ),
    );
    expect(
      tester.getSemantics(rgbControl),
      isSemantics(
        label: 'RGB',
        isButton: true,
        hasTapAction: true,
        hasSelectedState: true,
      ),
    );
    await tester.tap(rgbControl);
    await tester.pump();
    expect(
      tester.getSemantics(rgbControl),
      isSemantics(
        label: 'RGB',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
        hasSelectedState: true,
      ),
    );
  }, semanticsEnabled: true);

  // 彩度・明度が端のときマーカーの中心は正方形の辺・角に来る。
  // 正方形のStackが切り取ると丸が半分になる（所有者の指摘、
  // 2026-12-11）ので、はみ出しを許して丸全体を見せる。
  for (final (saturation, value) in <(double, double)>[
    (0.64, 1), // 上辺（明度最大）
    (1, 1), // 右上角
    (0, 0), // 左下角
    (1, 0.5), // 右辺
  ]) {
    testWidgets(
      'SV marker is not clipped at saturation $saturation, value $value',
      (tester) async {
        final theme = ThemeService();
        addTearDown(theme.dispose);
        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeService>.value(
            value: theme,
            child: MaterialApp(
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: HsvColorWheel(
                    size: 200,
                    hue: 0,
                    saturation: saturation,
                    value: value,
                    onHueChanged: (_) {},
                    onSvChanged: (_, _) {},
                  ),
                ),
              ),
            ),
          ),
        );

        final marker = find.byKey(const ValueKey('color-picker-sv-marker'));
        expect(marker, findsOneWidget);
        final markerRect = tester.getRect(marker);
        expect(markerRect.width, 16);
        expect(markerRect.height, 16);
        // 中心が正方形の辺・角に一致し、丸の半分が正方形の外に出る。
        final ring = tester.getRect(
          find.byKey(const ValueKey('color-picker-hue-ring')),
        );
        final squareSize = (200 - 200 * 0.14 * 2) * 0.67;
        final square = Rect.fromCenter(
          center: ring.center,
          width: squareSize,
          height: squareSize,
        );
        expect(
          markerRect.center.dx,
          closeTo(square.left + saturation * squareSize, 0.01),
        );
        expect(
          markerRect.center.dy,
          closeTo(square.top + (1 - value) * squareSize, 0.01),
        );
        // 正方形のStack（マーカーの祖先）が切り取らないこと。
        final stack = tester.widget<Stack>(
          find.ancestor(of: marker, matching: find.byType(Stack)).first,
        );
        expect(stack.clipBehavior, Clip.none);
        // はみ出してもホイールの外には出ない（リングとの隙間に収まる）。
        expect(markerRect.left, greaterThanOrEqualTo(ring.left));
        expect(markerRect.top, greaterThanOrEqualTo(ring.top));
        expect(markerRect.right, lessThanOrEqualTo(ring.right));
        expect(markerRect.bottom, lessThanOrEqualTo(ring.bottom));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final panelWidth in <double>[174, 236, 264, 288]) {
    testWidgets(
      'Wheel corners do not overlap hue ring or clip RGB at $panelWidth dp',
      (tester) async {
        final theme = ThemeService();
        addTearDown(theme.dispose);
        var transparencyTaps = 0;
        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeService>.value(
            value: theme,
            child: MaterialApp(
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: HsvColorWheel(
                    size: math.min(236, panelWidth),
                    controlsWidth: panelWidth,
                    hue: 0,
                    saturation: 0.6,
                    value: 0.8,
                    onHueChanged: (_) {},
                    onSvChanged: (_, _) {},
                    onEyedropperTap: () {},
                    onToggleTransparent: () => transparencyTaps++,
                    onSliderModeChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );

        final wheel = tester.getRect(find.byType(HsvColorWheel));
        final ring = tester.getRect(
          find.byKey(const ValueKey('color-picker-hue-ring')),
        );
        final radius = ring.width / 2;
        final center = ring.center;
        for (final name in [
          'color-picker-transparent-toggle',
          'color-picker-eyedropper',
          'color-slider-mode-hsv',
          'color-slider-mode-rgb',
        ]) {
          final key = find.byKey(ValueKey(name));
          expect(key, findsOneWidget, reason: name);
          expect(key.hitTestable(), findsOneWidget, reason: name);
          final rect = tester.getRect(key);
          final nearest = Offset(
            math.max(rect.left, math.min(center.dx, rect.right)),
            math.max(rect.top, math.min(center.dy, rect.bottom)),
          );
          expect(
            (nearest - center).distance,
            greaterThanOrEqualTo(radius - 0.5),
            reason: '$name overlapped the ring at $panelWidth dp',
          );
        }
        final rgb = tester.getRect(
          find.byKey(const ValueKey('color-slider-mode-rgb')),
        );
        expect(
          rgb.right,
          lessThanOrEqualTo(wheel.right - 4),
          reason: 'RGB must leave space for a scroll bar',
        );
        expect(
          rgb.bottom,
          lessThanOrEqualTo(wheel.bottom),
          reason: 'The picker must allocate enough height for the pill',
        );
        final transparent = find.byKey(
          const ValueKey('color-picker-transparent-toggle'),
        );
        await tester.longPress(transparent);
        await tester.pumpAndSettle();
        expect(find.text('Transparent'), findsOneWidget);
        expect(transparencyTaps, 0);
        await tester.tap(transparent);
        await tester.pumpAndSettle();
        expect(transparencyTaps, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
