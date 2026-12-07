// ホームのコピー・切り取りの帯は、長い言語・大きな文字・狭い画面でも
// はみ出さない（入らないときは「クリア」「貼り付け」を文字なしのアイコンに
// し、名前は吹き出しと読み上げで出す）。
//
// 操作の組のtestをフランス語・文字2倍・幅360pxで流したとき、帯の行が
// 36pxはみ出していた（2026-12-02）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/home/widgets/home_selection_toolbar.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required String language,
    required double width,
    required double textScale,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: HomeClipboardToolbar(
                itemCount: 3,
                isCut: false,
                onPaste: () {},
                onClear: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final language in ['ja', 'en', 'es', 'fr', 'ko', 'zh']) {
    testWidgets('$language, 2x text, 320px: nothing overflows and both actions '
        'stay', (tester) async {
      await pump(tester, language: language, width: 320, textScale: 2);
      expect(tester.takeException(), isNull);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(HomeClipboardToolbar)),
      )!;
      for (final (key, label) in [
        ('homeClearClipboardButton', l10n.homeClipboardClear),
        ('homeCrossTabPasteButton', l10n.commonPaste),
      ]) {
        final button = find.byKey(Key(key));
        expect(button, findsOneWidget);
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        // Without the word on screen, its name is the tooltip.
        if (find
            .descendant(of: button, matching: find.text(label))
            .evaluate()
            .isEmpty) {
          expect(
            find.descendant(of: button, matching: find.byTooltip(label)),
            findsOneWidget,
          );
        }
      }
    });
  }

  testWidgets('on a wide screen the actions keep their words', (tester) async {
    await pump(tester, language: 'fr', width: 800, textScale: 1);
    expect(tester.takeException(), isNull);
    final l10n = AppLocalizations.of(
      tester.element(find.byType(HomeClipboardToolbar)),
    )!;
    expect(find.text(l10n.homeClipboardClear), findsOneWidget);
    expect(find.text(l10n.commonPaste), findsOneWidget);
  });
}
