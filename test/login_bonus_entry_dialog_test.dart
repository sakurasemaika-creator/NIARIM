// Entering the Works Plaza on a new Japan day offers today's login bonus
// there, before any mission-completion popup from the same visit:
// claim -> "Opals earned" dialog with the double-reward ad button.
// A duplicate visit, an already-claimed day, or payouts switched off show
// nothing (the bonus stays claimable on the rewards page).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/login_bonus_entry_dialog.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/theme_service.dart';

import 'helpers/login_ad_double_fakes.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester tester, Map<String, dynamic> visit) async {
    final server = LoginAdDoubleServer();
    final api = LoginAdDoubleApi(server);
    final community = CommunityService(api: api);
    final premium = PremiumService();
    final themes = ThemeService();
    final ads = LoginAdDoubleAds(premiumService: premium, server: server);
    final auth = LoginAdDoubleSignedIn();
    addTearDown(() {
      ads.dispose();
      community.dispose();
      premium.dispose();
      themes.dispose();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
          ChangeNotifierProvider<CommunityService>.value(value: community),
          ChangeNotifierProvider<PremiumService>.value(value: premium),
          ChangeNotifierProvider<AdvertisingService>.value(value: ads),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          theme: themes.themeDataFor(const Locale('ja')),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const Key('open'),
                onPressed: () => showLoginBonusEntryDialog(
                  context,
                  owner: auth.account.id,
                  api: api,
                  visit: visit,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
  }

  const visit = {
    'newlyVisited': true,
    'rewardEnabled': true,
    'dailyClaimed': false,
    'dailyCoins': 10,
  };

  testWidgets('new day: claim shows earned amount and the ad button', (
    tester,
  ) async {
    await pump(tester, visit);
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('loginBonusEntryClaim')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
    expect(find.byKey(const Key('opalEarnedDialog')), findsOneWidget);
    expect(find.byKey(const Key('loginAdDoubleWatch')), findsOneWidget);
  });

  testWidgets('duplicate visit shows nothing', (tester) async {
    await pump(tester, {...visit, 'newlyVisited': false});
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
  });

  testWidgets('already claimed shows nothing', (tester) async {
    await pump(tester, {...visit, 'dailyClaimed': true});
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
  });

  testWidgets('payouts off shows nothing', (tester) async {
    await pump(tester, {...visit, 'rewardEnabled': false});
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
  });

  test('login bonus is shown before mission completions on plaza entry', () {
    final source = File(
      'lib/screens/community/community_screen.dart',
    ).readAsStringSync();
    final bonus = source.indexOf('await showLoginBonusEntryDialog(');
    final mission = source.indexOf('await showServerMissionCompletions(');
    expect(bonus, greaterThanOrEqualTo(0));
    expect(mission, greaterThan(bonus));
  });
}
