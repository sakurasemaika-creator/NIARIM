import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/help/help_screen.dart';

/// ランキングの集計期間（日本時間0時区切り・期間中リアルタイム・
/// 終了時点で確定）の説明が、ヘルプに全言語で載っていること。
void main() {
  test('ranking period help exists in every language', () async {
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = await AppLocalizations.delegate.load(locale);
      expect(l10n.helpRankingPeriodTitle, isNotEmpty, reason: '$locale');
      expect(l10n.helpRankingPeriodDesc, contains('24'), reason: '$locale');
    }
  });

  testWidgets('ranking period entry is searchable in help', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HelpScreen(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'ランキングの集計期間');
    await tester.pumpAndSettle();
    expect(find.text('ランキングの集計期間'), findsWidgets);
    await tester.tap(find.text('ランキングの集計期間').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('日本時間の0時から24時'), findsOneWidget);
  });
}
