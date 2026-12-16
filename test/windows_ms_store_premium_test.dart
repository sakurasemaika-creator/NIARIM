// Windows版Microsoft Store課金と、Googleアカウント単位の権利統一の
// テスト（2026-12-16）。実購入なしで確かめられる範囲：価格はストア
// から取る、未設定時は購入できない、購入後はサーバー検証で権利に
// なる、他ストアで買った権利が統一読み取りで有効になる。
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/ms_store_client.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Account extends Fake implements GoogleSignInAccount {
  @override
  String get id => 'buyer';
}

class _Auth extends GoogleAuthService {
  @override
  GoogleSignInAccount? get account => _Account();
}

class _FakeMsStore implements MsStoreClient {
  bool available = true;
  MsStorePurchaseStatus purchaseStatus = MsStorePurchaseStatus.succeeded;
  String? purchasedStoreId;
  String? collectionsPublisherUserId;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<MsStoreProduct>> getProducts(List<String> storeIds) async => [
    for (final storeId in storeIds)
      MsStoreProduct(
        storeId: storeId,
        title: 'NIARIM Premium',
        description: '',
        formattedPrice: storeId.endsWith('monthly') ? '¥550' : '¥5,500',
        rawPrice: storeId.endsWith('monthly') ? 550 : 5500,
        currencyCode: 'JPY',
        isSubscription: true,
      ),
  ];

  @override
  Future<MsStorePurchaseStatus> requestPurchase(String storeId) async {
    purchasedStoreId = storeId;
    return purchaseStatus;
  }

  @override
  Future<String?> getCustomerCollectionsId({
    required String serviceTicket,
    required String publisherUserId,
  }) async {
    collectionsPublisherUserId = publisherUserId;
    return 'collections-key';
  }
}

Map<String, dynamic> _verified({String source = 'microsoftStore'}) {
  final server = DateTime.now().millisecondsSinceEpoch;
  return {
    'verified': true,
    'source': source,
    'productId': PremiumService.monthlyProductId,
    'expiresAtEpochMs': server + const Duration(days: 30).inMilliseconds,
    'verifiedUntilEpochMs': server + const Duration(minutes: 15).inMilliseconds,
    'serverTimeEpochMs': server,
    'autoRenewing': null,
  };
}

Future<PremiumService> _windowsService(
  _FakeMsStore store, {
  bool configured = true,
  Map<String, dynamic> Function()? verifyAnswer,
}) async {
  final service = PremiumService(null, store, true);
  service.bindGoogleAuth(_Auth());
  service.bindMsStore(
    availability: () async => configured
        ? {
            'enabled': true,
            'products': [
              {
                'productId': PremiumService.monthlyProductId,
                'storeId': '9XXXXXXXXmonthly',
              },
              {
                'productId': PremiumService.yearlyProductId,
                'storeId': '9XXXXXXXXyearly',
              },
            ],
          }
        : {'enabled': false, 'products': []},
    ticket: () async => {
      'serviceTicket': 'ticket',
      'publisherUserId': 'Nbuyer',
    },
    verify: (key) async {
      expect(key, 'collections-key');
      return verifyAnswer?.call() ?? _verified();
    },
  );
  await service.refreshStoreProducts();
  return service;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('prices come from the Microsoft Store, keyed by plan', () async {
    final service = await _windowsService(_FakeMsStore());
    expect(service.storeAvailable, isTrue);
    final monthly = service.products.firstWhere(
      (p) => p.id == PremiumService.monthlyProductId,
    );
    final yearly = service.products.firstWhere(
      (p) => p.id == PremiumService.yearlyProductId,
    );
    expect(monthly.price, '¥550');
    expect(yearly.price, '¥5,500');
    expect(yearly.rawPrice, 5500);
    service.dispose();
  });

  test('unconfigured backend disables purchase safely', () async {
    final store = _FakeMsStore();
    final service = await _windowsService(store, configured: false);
    expect(service.storeAvailable, isFalse);
    expect(service.products, isEmpty);
    expect(await service.buy(PremiumService.monthlyProductId), isFalse);
    expect(store.purchasedStoreId, isNull);
    expect(service.isPremium, isFalse);
    service.dispose();
  });

  test('unpackaged build (Store unavailable) disables purchase', () async {
    final store = _FakeMsStore()..available = false;
    final service = await _windowsService(store);
    expect(service.storeAvailable, isFalse);
    expect(await service.buy(PremiumService.monthlyProductId), isFalse);
    service.dispose();
  });

  test('purchase becomes premium only after server verification', () async {
    final store = _FakeMsStore();
    final service = await _windowsService(store);
    expect(await service.buy(PremiumService.monthlyProductId), isTrue);
    expect(store.purchasedStoreId, '9XXXXXXXXmonthly');
    expect(store.collectionsPublisherUserId, 'Nbuyer');
    expect(service.isPremium, isTrue);
    expect(service.premiumSource, 'microsoftStore');
    expect(service.verifiedAutoRenewing, isNull);
    service.dispose();
  });

  test('closing the purchase dialog is not an error', () async {
    final store = _FakeMsStore()
      ..purchaseStatus = MsStorePurchaseStatus.notPurchased;
    // No subscription owned yet: the silent restore at bind time
    // verifies nothing, and closing the dialog grants nothing.
    final service = await _windowsService(
      store,
      verifyAnswer: () => {
        'verified': false,
        'source': 'microsoftStore',
        'recordCleared': false,
      },
    );
    expect(await service.buy(PremiumService.monthlyProductId), isFalse);
    expect(service.purchaseError, isNull);
    expect(service.isPremium, isFalse);
    service.dispose();
  });

  test('restore verifies the current Microsoft subscription', () async {
    final service = await _windowsService(_FakeMsStore());
    expect(await service.restorePlayPurchase(), PlayRestoreResult.restored);
    expect(service.premiumSource, 'microsoftStore');
    service.dispose();
  });

  test(
    'an Android purchase premiums Windows through the unified read',
    () async {
      final service = await _windowsService(
        _FakeMsStore(),
        verifyAnswer: () => {
          'verified': false,
          'source': 'microsoftStore',
          'recordCleared': false,
        },
      );
      final server = DateTime.now().millisecondsSinceEpoch;
      service.bindServerPremiumRefresher(
        () async => {
          'premium': {
            'source': 'googlePlay',
            'productId': PremiumService.yearlyProductId,
            'expiresAtEpochMs':
                server + const Duration(days: 300).inMilliseconds,
            'verifiedUntilEpochMs': server,
            'autoRenewing': null,
          },
          'serverTimeEpochMs': server,
        },
      );
      await service.refreshBenefits();
      expect(service.isPremium, isTrue);
      expect(service.premiumSource, 'googlePlay');
      expect(
        service.verifiedSubscriptionProductId,
        PremiumService.yearlyProductId,
      );
      service.dispose();
    },
  );

  test(
    'a Windows purchase premiums Android through the unified read',
    () async {
      // Android mode: no Microsoft Store client in play.
      final service = PremiumService(null, _FakeMsStore(), false);
      service.bindGoogleAuth(_Auth());
      final server = DateTime.now().millisecondsSinceEpoch;
      service.bindServerPremiumRefresher(
        () async => {
          'premium': {
            'source': 'microsoftStore',
            'productId': PremiumService.monthlyProductId,
            'expiresAtEpochMs':
                server + const Duration(days: 30).inMilliseconds,
            'verifiedUntilEpochMs': server,
            'autoRenewing': null,
          },
          'serverTimeEpochMs': server,
        },
      );
      await service.refreshBenefits();
      expect(service.isPremium, isTrue);
      expect(service.premiumSource, 'microsoftStore');
      service.dispose();
    },
  );
}
