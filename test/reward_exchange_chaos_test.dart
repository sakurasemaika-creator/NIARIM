import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/coin_benefit_price_proposal.dart';
import 'package:niarim/screens/rewards/reward_unlock_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';

// Combination audit (2026-12-14): unnatural operation of the exchange
// screen — double taps, backing out of dialogs, resizing and enlarging
// text with a dialog open. One exchange must be confirmed once, and the
// completion text must name the benefits the bought time moved.
class _Account implements GoogleSignInAccount {
  @override
  String get id => 'chaos-account';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends GoogleAuthService {
  @override
  final GoogleSignInAccount account = _Account();
}

class _Api extends CommunityApi {
  _Api(super.client);

  int balance = 600000;
  final redemptions = <String>[];
  final now = DateTime.now();

  @override
  Future<Map<String, dynamic>> myRewardState() async => {
    'balanceCoins': balance,
    'redemptionEnabled': true,
    'individualRedemptionEnabled': true,
    'entitlements': [
      {
        'feature': 'toneCurve',
        'status': 'active',
        'expiresAtEpochMs': now
            .add(const Duration(days: 2))
            .millisecondsSinceEpoch,
        'activeSinceEpochMs': now
            .subtract(const Duration(days: 1))
            .millisecondsSinceEpoch,
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> fullPremiumCoinQuote({int months = 1}) async => {
    'enabled': true,
    'priceCoins': months == 12 ? 550000 : 55000,
    'catalogPriceCoins': months == 12 ? 550000 : 55000,
    'priceVersion': CoinBenefitPriceCatalog.version,
  };

  @override
  Future<Map<String, dynamic>> redeemFullPremiumCoins({
    required String requestId,
    required String priceVersion,
    int months = 1,
  }) async {
    redemptions.add('fullPremium');
    balance -= 55000;
    return {
      'redeemed': true,
      'costCoins': 55000,
      'expiresAtEpochMs': now
          .add(const Duration(days: 30))
          .millisecondsSinceEpoch,
      'activeSinceEpochMs': now.millisecondsSinceEpoch,
      'movedByTarget': {
        'toneCurve': now.add(const Duration(days: 32)).millisecondsSinceEpoch,
      },
    };
  }

  @override
  Future<Map<String, dynamic>> myCoinHistory({
    String? cursor,
    int limit = 20,
  }) async => {'entries': <dynamic>[]};
}

void main() {
  testWidgets(
    'double taps, backing out, resize and large text confirm one exchange',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(
        () => tester.platformDispatcher.clearTextScaleFactorTestValue(),
      );
      final client = NiarimApiClient(baseUrl: 'https://example.invalid');
      final api = _Api(client);
      final auth = _Auth();
      final premium = PremiumService()..bindGoogleAuth(auth);
      final community = CommunityService(api: api);
      final settings = SettingsService();
      // Services are disposed at the end of the test body, not in
      // addTearDown: PremiumService holds a coin-benefit expiry timer
      // (toneCurve ends in two days) that flutter_test checks for
      // before tear-downs run.
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PremiumService>.value(value: premium),
            ChangeNotifierProvider<SettingsService>.value(value: settings),
            ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
            ChangeNotifierProvider<CommunityService>.value(value: community),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RewardUnlockScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final labels = lookupAppLocalizations(const Locale('en'));
      final list = find.byType(Scrollable).first;
      Future<void> reveal(Finder finder) async {
        await tester.scrollUntilVisible(finder, 250, scrollable: list);
        await tester.pumpAndSettle();
      }

      // Rapid checkbox toggles end in the tapped state, once.
      final tone = find.byKey(const ValueKey('rewardFeature_toneCurve'));
      await reveal(tone);
      await tester.tap(tone);
      await tester.tap(tone);
      await tester.tap(tone);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Checkbox>(
              find.descendant(of: tone, matching: find.byType(Checkbox)),
            )
            .value,
        isTrue,
      );
      await tester.tap(tone);
      await tester.pumpAndSettle();

      // The review button tapped twice opens one dialog; backing out of
      // it exchanges nothing.
      final full = find.byKey(const ValueKey('rewardFeature_fullPremium'));
      await tester.drag(list, const Offset(0, 1600));
      await tester.pumpAndSettle();
      await reveal(full);
      await tester.tap(full);
      await tester.pumpAndSettle();
      // One month, so the monthly confirmation path is used.
      await tester.drag(list, const Offset(0, 1600));
      await tester.pumpAndSettle();
      final duration = find.byKey(const Key('rewardDurationButton'));
      await reveal(duration);
      await tester.tap(duration);
      await tester.tap(duration, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(ExpansionTile), findsNWidgets(4));
      final monthly = find.byType(ExpansionTile).last;
      await tester.tap(
        find.descendant(of: monthly, matching: find.byType(ListTile)).first,
      );
      await tester.pumpAndSettle();
      final oneMonth = find.byKey(const ValueKey('rewardDuration_month_1'));
      await tester.ensureVisible(oneMonth);
      await tester.pumpAndSettle();
      await tester.tap(oneMonth);
      await tester.pumpAndSettle();

      final review = find.byKey(const Key('rewardOverlapPreviewButton'));
      await reveal(review);
      await tester.tap(review);
      await tester.tap(review, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      // Rotate/resize and enlarge text with the dialog open.
      tester.view.physicalSize = const Size(844, 390);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsOneWidget);
      tester.view.physicalSize = const Size(390, 844);
      tester.platformDispatcher.textScaleFactorTestValue = 1;
      await tester.pumpAndSettle();
      // Back out of the dialog.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(api.redemptions, isEmpty);

      // History tapped twice opens one sheet.
      await tester.drag(list, const Offset(0, 1600));
      await tester.pumpAndSettle();
      final history = find.byKey(const Key('coinHistoryButton'));
      await reveal(history);
      await tester.tap(history);
      await tester.tap(history, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tapAt(const Offset(195, 60));
      await tester.pumpAndSettle();

      // Redeem tapped twice opens one confirmation; confirming twice
      // debits once, and the completion names the moved benefit too.
      final redeem = find.byKey(const Key('rewardRedeemButton'));
      await reveal(redeem);
      await tester.tap(redeem);
      await tester.tap(redeem, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      final confirm = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      );
      await tester.tap(confirm);
      await tester.tap(confirm, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(api.redemptions, ['fullPremium']);
      expect(api.balance, 545000);
      expect(
        find.textContaining(labels.rewardUnlockRedemptionSuccess),
        findsOneWidget,
      );
      // Full Premium's own end and tone curve's moved end are both named.
      expect(find.textContaining('available until'), findsOneWidget);
      final snack = find.byType(SnackBar);
      expect(
        find.descendant(
          of: snack,
          matching: find.textContaining(labels.rewardUnlockToneCurve),
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      premium.dispose();
      settings.dispose();
      community.dispose();
      auth.dispose();
      client.close();
    },
  );
}
