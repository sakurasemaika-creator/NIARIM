import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/brush_size_slider.dart';

/// ブラシの太さ・不透明度スライダーの展開トグルの回帰テスト。
/// 行の高さが約21pxしかなく指で押せなかったため、40px以上に広げ、
/// 矢印自体もボタン化した（44pxから40pxへ詰めたのは、キャンバスを広く
/// 取るため。所有者の依頼、2026-12-04）。行のタップ・矢印ボタンのどちらでも
/// 開閉できることを見張る。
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

  testWidgets('トグル行は40px以上あり、タップで開閉する', (tester) async {
    await pumpSlider(tester);
    final toggle = find.byKey(const Key('brushSizeSliderToggle'));
    expect(toggle, findsOneWidget);
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(40));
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
    expect(tester.getSize(button).height, greaterThanOrEqualTo(40));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNWidgets(2));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
    expect(tester.takeException(), isNull);
  });

  Future<void> pumpAutoExpandSlider(
    WidgetTester tester, {
    required bool autoExpand,
    required VoidCallback onAutoExpanded,
    Object? autoExpandKey,
  }) async {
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
            strength: 50,
            onStrengthChanged: (_) {},
            autoExpand: autoExpand,
            autoExpandKey: autoExpandKey,
            onAutoExpanded: onAutoExpanded,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('autoExpand が true なら初めから開き、開いたことを一度だけ知らせる', (tester) async {
    var autoExpandedCalls = 0;
    await pumpAutoExpandSlider(
      tester,
      autoExpand: true,
      onAutoExpanded: () => autoExpandedCalls++,
    );
    expect(find.byType(Slider), findsNWidgets(2));
    expect(autoExpandedCalls, 1);
    // 手で閉じたあとは、開いたことを知らせる回数は増えない。
    await tester.tap(find.byKey(const Key('brushSizeSliderToggle')));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
    expect(autoExpandedCalls, 1);
    // autoExpand が false に戻っても、手で閉じたままになる。
    await pumpAutoExpandSlider(
      tester,
      autoExpand: false,
      onAutoExpanded: () => autoExpandedCalls++,
    );
    expect(find.byType(Slider), findsNothing);
    expect(autoExpandedCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('autoExpand が false から true になると開く', (tester) async {
    var autoExpandedCalls = 0;
    await pumpAutoExpandSlider(
      tester,
      autoExpand: false,
      onAutoExpanded: () => autoExpandedCalls++,
    );
    expect(find.byType(Slider), findsNothing);
    await pumpAutoExpandSlider(
      tester,
      autoExpand: true,
      onAutoExpanded: () => autoExpandedCalls++,
    );
    expect(find.byType(Slider), findsNWidgets(2));
    expect(autoExpandedCalls, 1);
    // autoExpand が true のまま再描画しても、もう一度知らせない。
    await pumpAutoExpandSlider(
      tester,
      autoExpand: true,
      onAutoExpanded: () => autoExpandedCalls++,
    );
    expect(find.byType(Slider), findsNWidgets(2));
    expect(autoExpandedCalls, 1);
    // autoExpand が false に戻っても、開いたままになる（勝手に閉じない）。
    await pumpAutoExpandSlider(
      tester,
      autoExpand: false,
      onAutoExpanded: () => autoExpandedCalls++,
    );
    expect(find.byType(Slider), findsNWidgets(2));
    expect(autoExpandedCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('対象が変わって autoExpand が true のままなら初めての対象として開く', (tester) async {
    var autoExpandedCalls = 0;
    await pumpAutoExpandSlider(
      tester,
      autoExpand: true,
      autoExpandKey: 'finger',
      onAutoExpanded: () => autoExpandedCalls++,
    );
    expect(find.byType(Slider), findsNWidgets(2));
    expect(autoExpandedCalls, 1);
    // 手で閉じたあと、別の対象を初めて選ぶ（autoExpand は true のまま）。
    await tester.tap(find.byKey(const Key('brushSizeSliderToggle')));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
    await pumpAutoExpandSlider(
      tester,
      autoExpand: true,
      autoExpandKey: 'blur',
      onAutoExpanded: () => autoExpandedCalls++,
    );
    expect(find.byType(Slider), findsNWidgets(2));
    expect(autoExpandedCalls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('対象が変わっても autoExpand が false なら開かない', (tester) async {
    var autoExpandedCalls = 0;
    await pumpAutoExpandSlider(
      tester,
      autoExpand: false,
      autoExpandKey: 'finger',
      onAutoExpanded: () => autoExpandedCalls++,
    );
    expect(find.byType(Slider), findsNothing);
    await pumpAutoExpandSlider(
      tester,
      autoExpand: false,
      autoExpandKey: 'blur',
      onAutoExpanded: () => autoExpandedCalls++,
    );
    expect(find.byType(Slider), findsNothing);
    expect(autoExpandedCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('windowed は要約行なし・アイコン表示で高さが詰まる', (tester) async {
    Future<double> pump({required bool windowed}) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 240,
                child: BrushSizeSlider(
                  brushSize: 10,
                  opacity: 100,
                  onSizeChanged: (_) {},
                  onOpacityChanged: (_) {},
                  initiallyExpanded: true,
                  windowed: windowed,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getSize(find.byType(BrushSizeSlider)).height;
    }

    final plainHeight = await pump(windowed: false);
    expect(find.byKey(const Key('brushSizeSliderWindow')), findsNothing);
    final windowedHeight = await pump(windowed: true);
    expect(find.byKey(const Key('brushSizeSliderWindow')), findsOneWidget);
    expect(windowedHeight, lessThan(plainHeight));
    // ドック窓の中身はスライダー2本だけ（要約行なし）。項目名は文字
    // ではなくアイコンで、長押しで「サイズ」「不透明度」が出る。
    expect(find.byKey(const Key('brushSizeSliderToggle')), findsNothing);
    expect(find.text('サイズ'), findsNothing);
    expect(find.text('不透明度'), findsNothing);
    expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
    expect(find.byIcon(Icons.opacity), findsOneWidget);
    await tester.longPress(find.byIcon(Icons.circle_outlined));
    await tester.pumpAndSettle();
    expect(find.text('サイズ'), findsOneWidget);
    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();
    await tester.longPress(find.byIcon(Icons.opacity));
    await tester.pumpAndSettle();
    expect(find.text('不透明度'), findsOneWidget);
    expect(windowedHeight, lessThanOrEqualTo(56));
    expect(tester.takeException(), isNull);
  });
}
