// プレミアムを買ってから使えるようになるまで、「購入を復元」の結果、特典で
// ウォーターマークを使える人の設定の行（利用者の動きで見直した、2026-12-01）。
//
// 以前は部品ごとのtestしかなく、Google Playから購入が届いてサーバーで確かめ、
// 会員になり、購入を承認する（承認しないとGoogle Playが3日で払い戻す）ところを
// 通したtestが無かった。「購入を復元」は結果を待たずに「復元しました」と出していた。
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/settings/settings_screen.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Account extends Fake implements GoogleSignInAccount {
  @override
  String get id => 'buyer';
}

class _Auth extends GoogleAuthService {
  _Auth({this.signedIn = true, this.signInAction});
  bool signedIn;
  final Future<GoogleSignInAccount> Function()? signInAction;

  @override
  GoogleSignInAccount? get account => signedIn ? _Account() : null;

  @override
  Future<GoogleSignInAccount> signInInteractively() async {
    if (signInAction != null) return signInAction!();
    signedIn = true;
    return _Account();
  }
}

class _Store extends Fake implements InAppPurchase {
  final updates = StreamController<List<PurchaseDetails>>.broadcast(sync: true);
  final completed = <String>[];
  final launchedApplicationUserNames = <String?>[];
  List<PurchaseDetails> owned = const [];

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => updates.stream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(
        productDetails: [
          for (final id in ids)
            ProductDetails(
              id: id,
              title: id,
              description: '',
              // 実際の価格（月額550円・年額5,500円、税込）。
              price: id == PremiumService.yearlyProductId ? '¥5,500' : '¥550',
              rawPrice: id == PremiumService.yearlyProductId ? 5500 : 550,
              currencyCode: 'JPY',
            ),
        ],
        notFoundIDs: [],
      );

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    launchedApplicationUserNames.add(purchaseParam.applicationUserName);
    return true;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    updates.add(owned);
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase.productID);
  }
}

PurchaseDetails _purchase(PurchaseStatus status) => PurchaseDetails(
  productID: PremiumService.monthlyProductId,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: 'token-0123456789abcdef',
    source: 'google_play',
  ),
  transactionDate: '${DateTime(2026, 12, 1, 14, 3).millisecondsSinceEpoch}',
  status: status,
)..pendingCompletePurchase = true;

Map<String, dynamic> Function() _answer = _verified;

Map<String, dynamic> _verified({
  Duration serverAhead = Duration.zero,
  Duration lease = const Duration(minutes: 15),
}) {
  final server = DateTime.now().add(serverAhead).millisecondsSinceEpoch;
  return {
    'verified': true,
    'productId': PremiumService.monthlyProductId,
    'expiresAtEpochMs': server + const Duration(days: 30).inMilliseconds,
    'verifiedUntilEpochMs': server + lease.inMilliseconds,
    'serverTimeEpochMs': server,
    'autoRenewing': true,
  };
}

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Store store;
  late PremiumService premium;
  late _Auth auth;

  Future<void> start({
    bool signedIn = true,
    bool keepSaved = false,
    Future<GoogleSignInAccount> Function()? signInAction,
  }) async {
    if (!keepSaved) SharedPreferences.setMockInitialValues({});
    _answer = _verified;
    store = _Store();
    auth = _Auth(signedIn: signedIn, signInAction: signInAction);
    premium = PremiumService(store)..bindGoogleAuth(auth);
    premium.bindPlayVerifier(
      (_, _) async => _answer(),
      canPurchase: () async => 'test-obfuscated-account',
    );
    await premium.refreshStoreProducts();
  }

  tearDown(() async {
    premium.dispose();
    auth.dispose();
    await store.updates.close();
  });

  test('a verified Google Play purchase makes the buyer Premium, opens every '
      'paid feature and is acknowledged', () async {
    await start();
    expect(premium.isPremium, isFalse);
    expect(await premium.buy(PremiumService.monthlyProductId), isTrue);
    // Checkout binds the purchase to the signed-in NIARIM account: the
    // backend-issued obfuscated account id goes to Billing as
    // applicationUserName, so another account cannot verify it later.
    expect(store.launchedApplicationUserNames, ['test-obfuscated-account']);
    store.updates.add([_purchase(PurchaseStatus.purchased)]);
    await _settle();

    expect(premium.isPremium, isTrue);
    expect(premium.hasPurchasedPremium, isTrue);
    expect(premium.purchaseError, isNull);
    for (final feature in PremiumFeature.values) {
      expect(premium.isFeatureAvailable(feature), isTrue, reason: '$feature');
    }
    expect(premium.maxProjectDurationSeconds, 7200);
    expect(store.completed, [
      PremiumService.monthlyProductId,
    ], reason: 'an unacknowledged purchase is refunded by Google Play');
  });

  test(
    'buying while signed out signs in first instead of only an error',
    () async {
      await start(signedIn: false);
      // 未ログインで買おうとすると、エラーを出す代わりに対話ログインへ進み、
      // ログインできればそのまま購入へ進む（2026-12-07の実機報告）。
      expect(await premium.buy(PremiumService.monthlyProductId), isTrue);
      expect(premium.purchaseError, isNull);
    },
  );

  test('buying while signed out keeps the error when sign-in fails', () async {
    await start(
      signedIn: false,
      signInAction: () async => throw StateError('declined'),
    );
    expect(await premium.buy(PremiumService.monthlyProductId), isFalse);
    expect(premium.purchaseError, PremiumService.signInRequired);
  });

  test('restoring says what happened', () async {
    await start(signedIn: false);
    expect(
      await premium.restorePlayPurchase(),
      PlayRestoreResult.signInRequired,
    );
    premium.dispose();
    auth.dispose();
    await store.updates.close();

    await start();
    store.owned = const [];
    expect(await premium.restorePlayPurchase(), PlayRestoreResult.nothingFound);
    expect(premium.isPremium, isFalse);

    store.owned = [_purchase(PurchaseStatus.restored)];
    expect(await premium.restorePlayPurchase(), PlayRestoreResult.restored);
    expect(premium.isPremium, isTrue);
  });

  // The owner's decision (2026-12-01): a verified subscription lasts to the
  // end of its paid period on this device, offline too.
  test('Premium does not end when the short server lease runs out', () async {
    await start();
    _answer = () => _verified(lease: const Duration(milliseconds: 300));
    store.updates.add([_purchase(PurchaseStatus.purchased)]);
    await _settle();
    expect(premium.isPremium, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(premium.isPremium, isTrue);
    expect(premium.verifiedAutoRenewing, isTrue);
  });

  test(
    'a phone clock five minutes slow does not refuse a paid purchase',
    () async {
      await start();
      // The server's clock is 5 minutes ahead of this device's.
      _answer = () => _verified(serverAhead: const Duration(minutes: 5));
      store.updates.add([_purchase(PurchaseStatus.purchased)]);
      await _settle();
      expect(premium.isPremium, isTrue);
      expect(premium.purchaseError, isNull);
      expect(store.completed, [PremiumService.monthlyProductId]);
    },
  );

  test(
    'Google Play reporting no subscription ends the remembered one',
    () async {
      await start();
      store.updates.add([_purchase(PurchaseStatus.purchased)]);
      await _settle();
      expect(premium.isPremium, isTrue);
      store.owned = const [];
      await premium.restorePlayPurchase();
      expect(premium.isPremium, isFalse);
    },
  );

  test('a verified subscription comes back after a restart offline', () async {
    await start();
    store.updates.add([_purchase(PurchaseStatus.purchased)]);
    await _settle();
    await premium.savedRightsWritten;
    premium.dispose();
    auth.dispose();
    await store.updates.close();

    // Restarted, the Google account not yet restored (offline).
    store = _Store();
    auth = _Auth(signedIn: false);
    premium = PremiumService(store);
    await premium.init();
    premium.bindGoogleAuth(auth);
    expect(premium.isPremium, isTrue);
    expect(premium.verifiedExpiryDate, isNotNull);
  });

  testWidgets('a watermark benefit opens the watermark row without a lock', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    store = _Store();
    auth = _Auth();
    premium = _WatermarkBenefit(store);
    final settings = SettingsService();
    final themes = ThemeService();
    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      ],
    );
    addTearDown(router.dispose);
    addTearDown(settings.dispose);
    addTearDown(themes.dispose);
    tester.view.physicalSize = const Size(480, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<PremiumService>.value(value: premium),
          ChangeNotifierProvider(create: (_) => CommunityService()),
          ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: themes.themeDataFor(const Locale('ja')),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(const Locale('ja'));
    final row = find.text(l10n.settingsWatermarkTitle);
    await tester.scrollUntilVisible(row, 180);
    // この画面でウォーターマークの行だけが水滴か鍵の印を使う。
    expect(find.byIcon(Icons.water), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
  });
}

class _WatermarkBenefit extends PremiumService {
  _WatermarkBenefit(super.store);

  @override
  bool get isPremium => false;

  @override
  bool isFeatureAvailable(PremiumFeature feature) =>
      feature == PremiumFeature.watermark;
}
