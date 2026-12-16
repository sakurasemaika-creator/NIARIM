// Google Play can report more than one subscription at once (for example a
// plan change leaves the old plan beside the new one). An ended plan in the
// same batch must not cancel the plan the server just verified, and signing
// out must not leave the previous account's purchase date/product behind.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Account extends Fake implements GoogleSignInAccount {
  _Account(this.id);
  @override
  final String id;
}

class _Auth extends GoogleAuthService {
  String? currentId = 'buyer-a';
  bool signedOut = false;

  @override
  GoogleSignInAccount? get account =>
      currentId == null ? null : _Account(currentId!);

  @override
  bool get signedOutByUser => signedOut;

  void changeTo(String? id, {bool byUser = false}) {
    currentId = id;
    signedOut = byUser;
    notifyListeners();
  }
}

class _Store extends Fake implements InAppPurchase {
  final updates = StreamController<List<PurchaseDetails>>.broadcast(sync: true);
  final completed = <String>[];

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
              price: id == PremiumService.yearlyProductId ? '¥5,500' : '¥550',
              rawPrice: id == PremiumService.yearlyProductId ? 5500 : 550,
              currencyCode: 'JPY',
            ),
        ],
        notFoundIDs: const [],
      );

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase.productID);
  }
}

PurchaseDetails _purchase(
  String productId, {
  PurchaseStatus status = PurchaseStatus.restored,
}) => PurchaseDetails(
  productID: productId,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: 'token-$productId-0123456789',
    source: 'google_play',
  ),
  transactionDate: '${DateTime(2026, 12, 1).millisecondsSinceEpoch}',
  status: status,
)..pendingCompletePurchase = true;

Map<String, dynamic> _answerFor(String productId) {
  final now = DateTime.now().millisecondsSinceEpoch;
  if (productId == PremiumService.yearlyProductId) {
    return {'verified': false, 'productId': productId};
  }
  return {
    'verified': true,
    'productId': productId,
    'expiresAtEpochMs': now + const Duration(days: 30).inMilliseconds,
    'verifiedUntilEpochMs': now + const Duration(minutes: 15).inMilliseconds,
    'serverTimeEpochMs': now,
    'autoRenewing': true,
  };
}

Future<void> _settle() async {
  for (var i = 0; i < 12; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Store store;
  late _Auth auth;
  late PremiumService premium;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = _Store();
    auth = _Auth();
    premium = PremiumService(store)..bindGoogleAuth(auth);
    premium.bindPlayVerifier(
      (productId, _) async => _answerFor(productId),
      canPurchase: () async => 'test-obfuscated-account',
    );
    await premium.refreshStoreProducts();
  });

  tearDown(() async {
    premium.dispose();
    auth.dispose();
    await store.updates.close();
  });

  test('an ended plan beside a verified plan does not end Premium, '
      'in either order', () async {
    store.updates.add([
      _purchase(PremiumService.monthlyProductId),
      _purchase(PremiumService.yearlyProductId),
    ]);
    await _settle();
    expect(premium.isPremium, isTrue);
    expect(
      premium.verifiedSubscriptionProductId,
      PremiumService.monthlyProductId,
    );
    expect(premium.purchaseError, isNull);
    expect(store.completed, [PremiumService.monthlyProductId]);
  });

  test('the ended other plan alone does not end the verified plan', () async {
    store.updates.add([_purchase(PremiumService.monthlyProductId)]);
    await _settle();
    expect(premium.isPremium, isTrue);

    // A plan change can report the old plan ending as its own purchase
    // event after the new plan verified; that must not end the new plan.
    store.updates.add([
      _purchase(
        PremiumService.yearlyProductId,
        status: PurchaseStatus.purchased,
      ),
    ]);
    await _settle();
    expect(premium.isPremium, isTrue);
    expect(
      premium.verifiedSubscriptionProductId,
      PremiumService.monthlyProductId,
    );
    expect(premium.purchaseError, isNull);
  });

  test(
    'a restore listing only an ended plan ends the remembered one',
    () async {
      store.updates.add([_purchase(PremiumService.monthlyProductId)]);
      await _settle();
      expect(premium.isPremium, isTrue);

      store.updates.add([_purchase(PremiumService.yearlyProductId)]);
      await _settle();
      expect(premium.isPremium, isFalse);
    },
  );

  test('signing out clears the purchase date and product too', () async {
    store.updates.add([_purchase(PremiumService.monthlyProductId)]);
    await _settle();
    expect(premium.isPremium, isTrue);
    expect(premium.purchaseDate, isNotNull);
    await premium.savedRightsWritten;

    auth.changeTo(null, byUser: true);
    await _settle();
    await premium.savedRightsWritten;

    expect(premium.isPremium, isFalse);
    expect(premium.purchaseDate, isNull);
    expect(premium.verifiedSubscriptionProductId, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('premium_purchase_date'), isNull);
    expect(prefs.getString('premium_purchase_product_id'), isNull);
    expect(prefs.getString(PremiumService.verifiedRightsKey), isNull);
  });

  test('switching accounts clears the previous purchase record', () async {
    store.updates.add([_purchase(PremiumService.monthlyProductId)]);
    await _settle();
    expect(premium.purchaseDate, isNotNull);

    auth.changeTo('buyer-b');
    await _settle();

    expect(premium.isPremium, isFalse);
    expect(premium.purchaseDate, isNull);
    expect(premium.verifiedSubscriptionProductId, isNull);
  });
}
