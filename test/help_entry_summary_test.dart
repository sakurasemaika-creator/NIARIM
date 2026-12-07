import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/help/help_screen.dart';

/// ヘルプの一覧では、閉じた状態でも題名の下に説明の最初の一文だけ見せ、
/// 詳しい説明は開いて読む（初回は短い一文だけ）。
void main() {
  testWidgets('collapsed entries show only the first sentence', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HelpScreen(),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(tester.element(find.byType(Scaffold)))!;
    final firstSentence = '${l10n.helpBasicGestureDesc.split('。').first}。';
    // 閉じた状態：最初の一文は見え、全文は見えない。
    expect(find.text(firstSentence), findsWidgets);
    expect(find.text(l10n.helpBasicGestureDesc), findsNothing);
    // 開くと全文が読める。
    await tester.tap(find.text(l10n.helpBasicGestureTitle));
    await tester.pumpAndSettle();
    expect(find.text(l10n.helpBasicGestureDesc), findsOneWidget);
  });
}
