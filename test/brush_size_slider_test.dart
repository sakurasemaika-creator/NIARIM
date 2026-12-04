import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/brush_size_slider.dart';

/// ブラシの太さ・不透明度スライダーの展開トグルの回帰テスト。
/// 行の高さが約21pxしかなく指で押せなかったため、44px以上に広げ、
/// 矢印自体もボタン化した。行のタップ・矢印ボタンのどちらでも開閉
/// できることを見張る。
void main() {
  Future<void> pumpSlider(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BrushSizeSlider(
            brushSize: 10,
            opacity: 100,
            onSizeChanged: (_) {},
            onOpacityChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('トグル行は44px以上あり、タップで開閉する', (tester) async {
    await pumpSlider(tester);
    final toggle = find.byKey(const Key('brushSizeSliderToggle'));
    expect(toggle, findsOneWidget);
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(44));
    // 折りたたみ時はスライダーが無い。
    expect(find.byType(Slider), findsNothing);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNWidgets(2));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('矢印ボタンだけでも開閉する', (tester) async {
    await pumpSlider(tester);
    final button = find.byKey(const Key('brushSizeSliderExpandButton'));
    expect(button, findsOneWidget);
    expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNWidgets(2));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
