import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/canvas/widgets/brush_size_slider.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/widgets/stepped_slider.dart';

// The −/+ beside every slider can be pressed over 48×48 (they were 40×40,
// and 40×28 on the canvas). The slider keeps the width it had: the larger
// buttons reach over the slider's empty end, and where the thumb sits there
// the touch goes to the thumb instead.

/// The steppers in the order they are laid out (− first in left-to-right).
List<Rect> _stepperRects(WidgetTester tester) => [
  for (final element in find.byType(IconButton).evaluate())
    tester.getRect(find.byWidget(element.widget)),
];

Future<double?> _tapValue(
  WidgetTester tester,
  Offset at,
  ValueNotifier<double?> last,
) async {
  last.value = null;
  await tester.tapAt(at);
  await tester.pump(const Duration(milliseconds: 400));
  return last.value;
}

/// Where the slider's track runs, read back from what tapping it sets.
Future<(double, double)> _trackSpan(
  WidgetTester tester,
  ValueNotifier<double?> last,
) async {
  final slider = tester.getRect(find.byType(Slider));
  final y = slider.center.dy;
  final a = slider.left + slider.width * 0.3;
  final b = slider.left + slider.width * 0.7;
  final va = (await _tapValue(tester, Offset(a, y), last))!;
  final vb = (await _tapValue(tester, Offset(b, y), last))!;
  final width = (b - a) / ((vb - va) / 100);
  final left = a - va / 100 * width;
  return (left, left + width);
}

Widget _host(
  Widget child, {
  ThemeData? theme,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: theme,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ja'),
  home: Directionality(
    textDirection: direction,
    child: Scaffold(
      body: Column(children: [SizedBox(width: 300, child: child)]),
    ),
  ),
);

void main() {
  final themes = <String, SliderThemeData?>{
    'plain': null,
    // The canvas brush slider: a thin track with a small thumb and no halo.
    'canvas': const SliderThemeData(
      trackHeight: 2,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 0),
    ),
    // The pixel-art colour levels: a small thumb with the usual halo.
    'small thumb': const SliderThemeData(
      trackHeight: 2,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
    ),
  };

  for (final MapEntry(key: name, value: sliderTheme) in themes.entries) {
    for (final compact in [false, true]) {
      testWidgets('48×48 steppers keep the track where it was '
          '($name, compact: $compact)', (tester) async {
        final last = ValueNotifier<double?>(null);
        addTearDown(last.dispose);
        Widget stepped() => SteppedSlider(
          value: 50,
          min: 0,
          max: 100,
          compact: compact,
          onChanged: (v) => last.value = v,
        );
        await tester.pumpWidget(
          _host(
            sliderTheme == null
                ? stepped()
                : SliderTheme(data: sliderTheme, child: stepped()),
          ),
        );
        final root = tester.getRect(find.byType(SteppedSlider));
        expect(root.height, greaterThanOrEqualTo(48));
        final steppers = _stepperRects(tester);
        expect(steppers, hasLength(2));
        for (final rect in steppers) {
          expect(rect.size, const Size(48, 48));
          expect(rect.center.dy, root.center.dy);
        }
        expect(steppers.first.left, root.left);
        expect(steppers.last.right, root.right);
        // The slider keeps the 40px it had beside it on each side.
        final slider = tester.getRect(find.byType(Slider));
        expect(slider.left, root.left + SteppedSlider.sliderInset);
        expect(slider.right, root.right - SteppedSlider.sliderInset);
        final (left, right) = await _trackSpan(tester, last);
        // The track is where it was, and the buttons end before it (they
        // may only touch its very end when the slider leaves no room).
        expect(steppers.first.right, lessThanOrEqualTo(left + 2.01));
        expect(steppers.last.left, greaterThanOrEqualTo(right - 2.01));
        // Every corner of the 48×48 area presses the button.
        for (final (index, rect) in steppers.indexed) {
          for (final corner in [
            rect.topLeft + const Offset(1, 1),
            rect.topRight + const Offset(-1, 1),
            rect.bottomLeft + const Offset(1, -1),
            rect.bottomRight + const Offset(-1, -1),
          ]) {
            final value = await _tapValue(tester, corner, last);
            expect(
              value,
              index == 0 ? 49 : 51,
              reason: '${index == 0 ? '−' : '+'} pressed at $corner',
            );
          }
        }
      });
    }
  }

  testWidgets('a thumb at the end of the track can still be dragged where '
      'the larger button reaches over it', (tester) async {
    final last = ValueNotifier<double?>(null);
    addTearDown(last.dispose);
    var value = 1.0;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => _host(
          SteppedSlider(
            value: value,
            min: 0,
            max: 100,
            compact: true,
            onChanged: (v) {
              last.value = v;
              setState(() => value = v);
            },
          ),
        ),
      ),
    );
    final minus = _stepperRects(tester).first;
    final slider = tester.getRect(find.byType(Slider));
    // The compact thumb (radius 10) at 1% reaches over the − button's last
    // 8px. Start a drag on that part of the thumb.
    final onThumb = Offset(minus.right - 2, slider.center.dy);
    final drag = await tester.startGesture(onThumb);
    await drag.moveBy(const Offset(30, 0));
    await drag.moveBy(const Offset(30, 0));
    await drag.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(value, greaterThan(20), reason: 'the thumb moved with the drag');
    // Away from the thumb, the same column of the button still presses −.
    value = 1;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => _host(
          SteppedSlider(
            value: value,
            min: 0,
            max: 100,
            compact: true,
            onChanged: (v) {
              last.value = v;
              setState(() => value = v);
            },
          ),
        ),
      ),
    );
    final pressed = await _tapValue(
      tester,
      Offset(minus.right - 2, minus.top + 2),
      last,
    );
    expect(pressed, 0);
  });

  testWidgets('right-to-left puts − on the right and still yields to the '
      'thumb there', (tester) async {
    final last = ValueNotifier<double?>(null);
    addTearDown(last.dispose);
    var value = 1.0;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => _host(
          SteppedSlider(
            value: value,
            min: 0,
            max: 100,
            compact: true,
            onChanged: (v) {
              last.value = v;
              setState(() => value = v);
            },
          ),
          direction: TextDirection.rtl,
        ),
      ),
    );
    final root = tester.getRect(find.byType(SteppedSlider));
    final minus = tester.getRect(
      find.ancestor(
        of: find.byIcon(Icons.remove_circle_outline),
        matching: find.byType(IconButton),
      ),
    );
    expect(minus.right, root.right);
    final slider = tester.getRect(find.byType(Slider));
    final drag = await tester.startGesture(
      Offset(minus.left + 2, slider.center.dy),
    );
    await drag.moveBy(const Offset(-30, 0));
    await drag.moveBy(const Offset(-30, 0));
    await drag.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(value, greaterThan(20));
  });

  testWidgets('the canvas brush slider rows are 48 tall, so the −/+ of the '
      'size and opacity rows do not share any area', (tester) async {
    await tester.pumpWidget(
      _host(
        BrushSizeSlider(
          brushSize: 12,
          opacity: 80,
          onSizeChanged: (_) {},
          onOpacityChanged: (_) {},
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('brushSizeSliderExpandButton')));
    await tester.pumpAndSettle();
    // The summary row's open/close arrow is an IconButton too; only the
    // −/+ inside the two sliders are steppers.
    final steppers = [
      for (final element
          in find
              .descendant(
                of: find.byType(SteppedSlider),
                matching: find.byType(IconButton),
              )
              .evaluate())
        tester.getRect(find.byWidget(element.widget)),
    ];
    expect(steppers, hasLength(4));
    for (final rect in steppers) {
      expect(rect.size, const Size(48, 48));
    }
    for (var i = 0; i < steppers.length; i++) {
      for (var j = i + 1; j < steppers.length; j++) {
        expect(
          steppers[i].intersect(steppers[j]).isEmpty ||
              steppers[i].intersect(steppers[j]).width <= 0 ||
              steppers[i].intersect(steppers[j]).height <= 0,
          isTrue,
          reason: '${steppers[i]} and ${steppers[j]} overlap',
        );
      }
    }
    // Every part of each button is inside the slider's own box, so the
    // whole 48×48 reaches the button.
    for (final element in find.byType(SteppedSlider).evaluate()) {
      final box = element.renderObject! as RenderBox;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      expect(rect.height, 48);
    }
  });
}
