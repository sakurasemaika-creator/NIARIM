// キャンペーン中はプレミアム画面の代わりに案内画面が出て、購入ボタンが
// ないこと。文言は日本語・英語で確かめる。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/premium/release_campaign_screen.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester, Locale locale) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ReleaseCampaignScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('campaign screen shows the campaign copy and no buy button', (
    tester,
  ) async {
    await pumpScreen(tester, const Locale('ja'));
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l10n.releaseCampaignTitle), findsWidgets);
    expect(find.text(l10n.releaseCampaignBody), findsOneWidget);
    expect(find.text(l10n.releaseCampaignEndsNote), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('campaign screen copy is localized in English', (tester) async {
    await pumpScreen(tester, const Locale('en'));
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.releaseCampaignTitle), findsWidgets);
    expect(find.text(l10n.releaseCampaignBody), findsOneWidget);
    expect(find.text(l10n.releaseCampaignEndsNote), findsOneWidget);
  });
}
