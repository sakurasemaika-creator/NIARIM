import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/reward_unlock_screen.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ログイン前（どの特典もまだ交換できず、サーバーの価格も無い）の特典の一覧は、
/// 確定価格の注記を一覧の上に1回だけ出し、行には数だけを書く（13行すべてに
/// 同じ注記が並び、数が読みにくかった。2026-12-02）。
void main() {
  for (final locale in const [Locale('ja'), Locale('fr')]) {
    testWidgets('fixed price note once (${locale.languageCode})', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final premium = PremiumService();
      final settings = SettingsService();
      final auth = GoogleAuthService();
      final community = CommunityService();
      await community.contentFiltersReady;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(premium.dispose);
      addTearDown(settings.dispose);
      addTearDown(auth.dispose);
      addTearDown(community.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PremiumService>.value(value: premium),
            ChangeNotifierProvider<SettingsService>.value(value: settings),
            ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
            ChangeNotifierProvider<CommunityService>.value(value: community),
          ],
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const RewardUnlockScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(locale);

      final note = find.byKey(const Key('rewardFixedPriceNote'));
      expect(note, findsOneWidget);
      expect(tester.widget<Text>(note).data, l10n.rewardUnlockFixedPrice);

      final row = find.byKey(const ValueKey('rewardFeature_toneCurve'));
      await tester.scrollUntilVisible(row, 200);
      final texts = [
        for (final text in tester.widgetList<Text>(
          find.descendant(
            of: row,
            matching: find.byWidgetPredicate((widget) => widget is Text),
          ),
        ))
          text.data ?? '',
      ];
      expect(
        texts.where((text) => text.contains(l10n.rewardUnlockFixedPrice)),
        isEmpty,
        reason: '$texts',
      );
      expect(
        texts.where((text) => text.contains(RegExp(r'\d'))),
        isNotEmpty,
        reason: '$texts',
      );
    });
  }
}
