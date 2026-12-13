import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/coin_redemption_attempt_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRedemptionApi extends CommunityApi {
  _FakeRedemptionApi()
    : super(NiarimApiClient(baseUrl: 'https://example.invalid'));

  final List<String> attemptedIds = [];
  final List<String> attemptedVersions = [];
  final List<int> attemptedMonths = [];
  bool failNext = false;
  Completer<void>? gate;

  @override
  Future<Map<String, dynamic>> redeemFullPremiumCoins({
    required String requestId,
    required String priceVersion,
    int months = 1,
  }) async {
    attemptedMonths.add(months);
    attemptedIds.add(requestId);
    attemptedVersions.add(priceVersion);
    if (failNext) {
      failNext = false;
      throw const NiarimApiException.network('connection lost');
    }
    await gate?.future;
    return {
      'redeemed': true,
      'expiresAtEpochMs': 1800000000000,
      'costCoins': 55000,
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'network timeout preserves UUID until the original debit is confirmed',
    () async {
      final api = _FakeRedemptionApi()..failNext = true;
      const store = CoinRedemptionAttemptStore();
      await expectLater(
        store.redeem(
          api: api,
          accountId: 'GoogleAccountA',
          serverPriceVersion: 'v1-premium-month',
        ),
        throwsA(isA<NiarimApiException>()),
      );
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getString(
        'pending_coin_redemption_full_premium_v1_GoogleAccountA',
      );
      expect(pending, isNotNull);
      final first = api.attemptedIds.single;
      final success = await store.redeem(
        api: api,
        accountId: 'GoogleAccountA',
        serverPriceVersion: 'v1-premium-month',
      );
      expect(success['redeemed'], true);
      expect(api.attemptedIds[1], first);
      expect(
        prefs.getString(
          'pending_coin_redemption_full_premium_v1_GoogleAccountA',
        ),
        isNull,
      );
      await store.redeem(
        api: api,
        accountId: 'GoogleAccountA',
        serverPriceVersion: 'v1-premium-month',
      );
      expect(api.attemptedIds[2], isNot(first));
    },
  );

  test(
    'a pending debit is never resumed against a different account',
    () async {
      final api = _FakeRedemptionApi()..failNext = true;
      const store = CoinRedemptionAttemptStore();
      await expectLater(
        store.redeem(
          api: api,
          accountId: 'GoogleAccountA',
          serverPriceVersion: 'v1-premium-month',
        ),
        throwsA(isA<NiarimApiException>()),
      );
      final first = api.attemptedIds.single;
      await store.redeem(
        api: api,
        accountId: 'GoogleAccountB',
        serverPriceVersion: 'v1-premium-month',
      );
      expect(api.attemptedIds[1], isNot(first));
      await store.redeem(
        api: api,
        accountId: 'GoogleAccountA',
        serverPriceVersion: 'v1-premium-month',
      );
      expect(api.attemptedIds[2], first);
    },
  );

  test(
    'monthly and annual retries keep separate durable request IDs',
    () async {
      final api = _FakeRedemptionApi()..failNext = true;
      const store = CoinRedemptionAttemptStore();
      await expectLater(
        store.redeem(
          api: api,
          accountId: 'account',
          serverPriceVersion: 'v4-min10-repriced-20261113',
          months: 12,
        ),
        throwsA(isA<NiarimApiException>()),
      );
      final pendingAnnual = api.attemptedIds.single;
      final monthly = await store.redeem(
        api: api,
        accountId: 'account',
        serverPriceVersion: 'v4-min10-repriced-20261113',
        months: 1,
      );
      expect(monthly['redeemed'], true);
      expect(api.attemptedIds[1], isNot(pendingAnnual));
      final annual = await store.redeem(
        api: api,
        accountId: 'account',
        serverPriceVersion: 'v4-min10-repriced-20261113',
        months: 12,
      );
      expect(annual['redeemed'], true);
      expect(api.attemptedIds[2], pendingAnnual);
      expect(api.attemptedMonths, [12, 1, 12]);
    },
  );

  test(
    'corrupt pending metadata stops instead of issuing a new UUID',
    () async {
      // Same rule as the single-benefit store: an unreadable saved request
      // may already have debited coins, so no new request may be sent and
      // the corrupt value is not silently overwritten.
      for (final corrupt in [
        'not json',
        '["a","list"]',
        '{"requestId":"not-a-uuid","version":"v1"}',
        '{"requestId":"123e4567-e89b-42d3-a456-426614174000","version":""}',
        '{"version":"v1"}',
        '{"requestId":42,"version":"v1"}',
      ]) {
        SharedPreferences.setMockInitialValues({
          'pending_coin_redemption_full_premium_v1_account': corrupt,
        });
        final api = _FakeRedemptionApi();
        const store = CoinRedemptionAttemptStore();
        await expectLater(
          store.redeem(
            api: api,
            accountId: 'account',
            serverPriceVersion: 'v1-premium-month',
          ),
          throwsStateError,
          reason: corrupt,
        );
        expect(api.attemptedIds, isEmpty, reason: corrupt);
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getString('pending_coin_redemption_full_premium_v1_account'),
          corrupt,
          reason: corrupt,
        );
      }
    },
  );

  test('unsupported Premium periods never send redemption requests', () async {
    final api = _FakeRedemptionApi();
    const store = CoinRedemptionAttemptStore();
    await expectLater(
      store.redeem(
        api: api,
        accountId: 'account',
        serverPriceVersion: 'v4-min10-repriced-20261113',
        duration: 'year',
        quantity: 1,
      ),
      throwsArgumentError,
    );
    expect(api.attemptedIds, isEmpty);
  });

  test('confirming on two screens at once debits only once', () async {
    // Each exchange screen keeps its own busy flag, so the store
    // itself must join a second call to the running request.
    final api = _FakeRedemptionApi()..gate = Completer<void>();
    const store = CoinRedemptionAttemptStore();
    final first = store.redeem(
      api: api,
      accountId: 'account',
      serverPriceVersion: 'v1-premium-month',
    );
    final second = store.redeem(
      api: api,
      accountId: 'account',
      serverPriceVersion: 'v1-premium-month',
    );
    // A different period must wait for the running answer.
    await expectLater(
      store.redeem(
        api: api,
        accountId: 'account',
        serverPriceVersion: 'v1-premium-month',
        duration: 'week',
        quantity: 1,
      ),
      throwsStateError,
    );
    api.gate!.complete();
    expect((await first)['redeemed'], true);
    expect((await second)['redeemed'], true);
    expect(api.attemptedIds, hasLength(1));
  });

  test('switching accounts before the send debits neither account', () async {
    // The request carries the signed-in account's token, taken when sent:
    // a switch while the saved request was written must stop the send,
    // keep the request for the confirming account, and reuse its UUID
    // when that account confirms again.
    final api = _FakeRedemptionApi();
    const store = CoinRedemptionAttemptStore();
    await expectLater(
      store.redeem(
        api: api,
        accountId: 'accountA',
        serverPriceVersion: 'v1-premium-month',
        stillSignedIn: () => false,
      ),
      throwsStateError,
    );
    expect(api.attemptedIds, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('pending_coin_redemption_full_premium_v1_accountA'),
      isNotNull,
    );
    final result = await store.redeem(
      api: api,
      accountId: 'accountA',
      serverPriceVersion: 'v1-premium-month',
      stillSignedIn: () => true,
    );
    expect(result['redeemed'], true);
    expect(api.attemptedIds, hasLength(1));
    expect(
      prefs.getString('pending_coin_redemption_full_premium_v1_accountA'),
      isNull,
    );
  });
}
