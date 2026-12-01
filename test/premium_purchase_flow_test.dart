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
  _Auth({this.signedIn = true});
  final bool signedIn;

  @override
  GoogleSignInAccount? get account => signedIn ? _Account() : null;
}

class _Store extends Fake implements InAppPurchase {
  final updates = StreamController<List<PurchaseDetails>>.broadcast(sync: true);
  final completed = <String>[];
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
              price: '¥500',
              rawPrice: 500,
              currencyCode: 'JPY',
            ),
        ],
        notFoundIDs: [],
      );

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async =>
      true;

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

Map<String, dynamic> _verified() {
  final now = DateTime.now().millisecondsSinceEpoch;
  return {
    'verified': true,
    'productId': PremiumService.monthlyProductId,
    'expiresAtEpochMs': now + const Duration(days: 30).inMilliseconds,
    'verifiedUntilEpochMs': now + const Duration(minutes: 15).inMilliseconds,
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

  Future<void> start({bool signedIn = true}) async {
    SharedPreferences.setMockInitialValues({});
    store = _Store();
    auth = _Auth(signedIn: signedIn);
    premium = PremiumService(store)..bindGoogleAuth(auth);
    premium.bindPlayVerifier(
      (_, _) async => _verified(),
      canPurchase: () async => true,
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
