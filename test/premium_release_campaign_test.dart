// リリース記念キャンペーン（所有者の決定、2026-12-07）。
//
// 2026年内だけ、サーバー側の切り替えで全員にプレミアムを出す。
// 2027-01-01 00:00 JSTに自動で終わる。判定はサーバーの時刻で行い、
// 端末の時計のズレでは開かない。サーバーの答えがないときは始まらない。
// キャンペーンの権利は検証済みの購入として端末に残さない。
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Store extends Fake implements InAppPurchase {
  final updates = StreamController<List<PurchaseDetails>>.broadcast(sync: true);

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => updates.stream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(productDetails: [], notFoundIDs: []);

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {}
}

/// 2027-01-01 00:00 JST（サーバー時刻）。
final _endsAt = DateTime.utc(2026, 12, 31, 15).millisecondsSinceEpoch;

Map<String, dynamic> _answer({required int serverTimeMs, bool active = true}) =>
    {
      'campaignActive': active,
      'serverTimeEpochMs': serverTimeMs,
      'endsAtEpochMs': _endsAt,
    };

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Store store;
  late PremiumService premium;

  Future<void> start({bool keepSaved = false}) async {
    if (!keepSaved) SharedPreferences.setMockInitialValues({});
    store = _Store();
    premium = PremiumService(store);
    await premium.init();
  }

  tearDown(() async {
    premium.dispose();
    await store.updates.close();
  });

  test('campaign active from the server makes everyone Premium', () async {
    await start();
    expect(premium.isPremium, isFalse);

    premium.applyCampaignAnswerForTest(
      _answer(serverTimeMs: _endsAt - const Duration(days: 1).inMilliseconds),
    );
    expect(premium.isCampaignActive, isTrue);
    expect(premium.hasCampaignPremium, isTrue);
    expect(premium.isPremium, isTrue);
    for (final feature in PremiumFeature.values) {
      expect(premium.isFeatureAvailable(feature), isTrue, reason: '$feature');
    }
    expect(premium.maxProjectDurationSeconds, 7200);
    // 購入済みの会員ではない：解約ボタンなどは出ない。
    expect(premium.hasPurchasedPremium, isFalse);
  });

  test('buying is blocked while the campaign is active', () async {
    await start();
    premium.applyCampaignAnswerForTest(
      _answer(serverTimeMs: _endsAt - const Duration(days: 1).inMilliseconds),
    );
    expect(await premium.buy(PremiumService.monthlyProductId), isFalse);
    expect(premium.purchaseError, isNull);
  });

  test('no server answer means no campaign', () async {
    await start();
    expect(premium.isCampaignActive, isFalse);
    expect(premium.isPremium, isFalse);
  });

  test('campaign off on the server means no campaign', () async {
    await start();
    premium.applyCampaignAnswerForTest(
      _answer(
        serverTimeMs: _endsAt - const Duration(days: 1).inMilliseconds,
        active: false,
      ),
    );
    expect(premium.isCampaignActive, isFalse);
    expect(premium.isPremium, isFalse);
  });

  test('campaign ends exactly at 2027-01-01 00:00 JST', () async {
    await start();
    premium.applyCampaignAnswerForTest(
      _answer(serverTimeMs: _endsAt - const Duration(days: 1).inMilliseconds),
    );
    expect(premium.isCampaignActive, isTrue);
    // 終了の瞬間のサーバー時刻では、もう終わっている。
    premium.applyCampaignAnswerForTest(
      _answer(serverTimeMs: _endsAt, active: true),
    );
    expect(premium.isCampaignActive, isFalse);
    expect(premium.isPremium, isFalse);
  });

  test('a wrong device clock does not open or close the campaign', () async {
    await start();
    // 端末の時計が2027-01-02でも、サーバーが2026-12-31と言えば
    // キャンペーンは続く（サーバー時刻で判定する）。
    final deviceNow = DateTime.now().millisecondsSinceEpoch;
    final serverTime = deviceNow - const Duration(days: 2).inMilliseconds;
    premium.applyCampaignAnswerForTest(
      _answer(serverTimeMs: serverTime, active: true),
    );
    // endsAt は serverTime の1日後。端末の時計では過ぎているが、
    // サーバー時刻ではまだ前。
    premium.applyCampaignAnswerForTest({
      'campaignActive': true,
      'serverTimeEpochMs': serverTime,
      'endsAtEpochMs': serverTime + const Duration(days: 1).inMilliseconds,
    });
    expect(premium.isCampaignActive, isTrue);
  });

  test('a failed fetch keeps the previous state', () async {
    await start();
    var calls = 0;
    premium.bindCampaignFetcher(() async {
      calls++;
      if (calls == 1) {
        return _answer(
          serverTimeMs: _endsAt - const Duration(days: 1).inMilliseconds,
        );
      }
      throw StateError('offline');
    });
    await premium.refreshCampaign(force: true);
    expect(premium.isCampaignActive, isTrue);
    await premium.refreshCampaign(force: true);
    expect(premium.isCampaignActive, isTrue);
    expect(premium.isPremium, isTrue);
  });

  test('campaign rights are never saved as verified purchases', () async {
    await start();
    premium.applyCampaignAnswerForTest(
      _answer(serverTimeMs: _endsAt - const Duration(days: 1).inMilliseconds),
    );
    await _settle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('premium.verifiedRights.v1'), isNull);
    expect(prefs.getBool('is_premium'), isNull);
  });

  test('the last server answer is restored at startup', () async {
    await start();
    premium.bindCampaignFetcher(
      () async => _answer(
        serverTimeMs: _endsAt - const Duration(days: 1).inMilliseconds,
      ),
    );
    await premium.refreshCampaign(force: true);
    expect(premium.isCampaignActive, isTrue);
    await _settle();
    premium.dispose();
    await store.updates.close();

    // 保存した設定を引き継いで起動し直す。サーバーへは問い合わせない。
    await start(keepSaved: true);
    expect(premium.isCampaignActive, isTrue);
    expect(premium.isPremium, isTrue);
  });

  test('a restored answer past its end is inactive at startup', () async {
    // 期限を過ぎたサーバー時刻の答えを保存しておく。起動時に読み直して
    // も、キャンペーンは始まらない。
    final fetchedAt = DateTime.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'premium.releaseCampaign.v1':
          '{"enabled":true,"endsAt":$_endsAt,'
          '"serverTime":${DateTime.utc(2026, 12, 31, 16).millisecondsSinceEpoch},'
          '"fetchedAt":$fetchedAt}',
    });
    store = _Store();
    premium = PremiumService(store);
    await premium.init();
    expect(premium.isCampaignActive, isFalse);
    expect(premium.isPremium, isFalse);
  });
}
