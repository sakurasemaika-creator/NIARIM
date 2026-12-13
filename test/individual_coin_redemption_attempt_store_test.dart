import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/individual_coin_redemption_attempt_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSelectedApi extends CommunityApi {
  _FakeSelectedApi()
    : super(NiarimApiClient(baseUrl: 'https://example.invalid'));

  final List<String> attemptedIds = [];
  final List<String> attemptedVersions = [];
  Object? nextError;
  Completer<void>? gate;

  @override
  Future<Map<String, dynamic>> redeemSelectedBenefitCoins({
    required List<String> targets,
    required String duration,
    required int quantity,
    required String requestId,
    required String priceVersion,
  }) async {
    attemptedIds.add(requestId);
    attemptedVersions.add(priceVersion);
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
    await gate?.future;
    return {'redeemed': true, 'costCoins': 2160};
  }
}

const _key = 'pending_coin_individual_redemption_v1_account';
const _savedId = '123e4567-e89b-42d3-a456-426614174000';

String _pending({
  String targets = 'toneCurve',
  String duration = 'hour',
  int quantity = 1,
  String requestId = _savedId,
  String priceVersion = 'v-saved',
}) => jsonEncode({
  'requestId': requestId,
  'priceVersion': priceVersion,
  'targets': targets,
  'duration': duration,
  'quantity': quantity,
});

Future<Map<String, dynamic>> _redeem(
  _FakeSelectedApi api, {
  List<String> targets = const ['toneCurve'],
  String duration = 'hour',
  int quantity = 1,
  bool Function()? stillSignedIn,
}) => const IndividualCoinRedemptionAttemptStore().redeem(
  api: api,
  accountId: 'account',
  targets: targets,
  duration: duration,
  quantity: quantity,
  serverPriceVersion: 'v-current',
  stillSignedIn: stillSignedIn,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'a retry replays the saved UUID and price version, then clears',
    () async {
      SharedPreferences.setMockInitialValues({_key: _pending()});
      final api = _FakeSelectedApi();
      final result = await _redeem(api);
      expect(result['redeemed'], true);
      expect(api.attemptedIds, [_savedId]);
      expect(api.attemptedVersions, ['v-saved']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_key), isNull);
    },
  );

  test(
    'an unresolved request blocks a different selection, period or count',
    () async {
      // A timed-out debit must be resolved before changing selections:
      // nothing is sent and the saved request stays untouched.
      for (final attempt in <Future<void> Function(_FakeSelectedApi)>[
        (api) => _redeem(api, targets: ['watermark']),
        (api) => _redeem(api, targets: ['toneCurve', 'watermark']),
        (api) => _redeem(api, duration: 'day'),
        (api) => _redeem(api, quantity: 2),
      ]) {
        SharedPreferences.setMockInitialValues({_key: _pending()});
        final api = _FakeSelectedApi();
        await expectLater(attempt(api), throwsStateError);
        expect(api.attemptedIds, isEmpty);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(_key), _pending());
      }
    },
  );

  test(
    'corrupt pending metadata stops instead of issuing a new UUID',
    () async {
      for (final corrupt in [
        'not json',
        '["a","list"]',
        _pending(requestId: 'not-a-uuid'),
        _pending(priceVersion: ''),
        jsonEncode({
          'targets': 'toneCurve',
          'duration': 'hour',
          'quantity': 1,
          'priceVersion': 'v-saved',
        }),
      ]) {
        SharedPreferences.setMockInitialValues({_key: corrupt});
        final api = _FakeSelectedApi();
        await expectLater(_redeem(api), throwsStateError, reason: corrupt);
        expect(api.attemptedIds, isEmpty, reason: corrupt);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(_key), corrupt, reason: corrupt);
      }
    },
  );

  test('a refusal before the debit clears the saved request', () async {
    // Every code the server returns before its debit transaction: the next
    // exchange must get a fresh UUID instead of replaying a dead request.
    for (final code in coinRedemptionRefusedBeforeDebit) {
      SharedPreferences.setMockInitialValues({_key: _pending()});
      final api = _FakeSelectedApi()
        ..nextError = NiarimApiException(409, 'refused', code: code);
      await expectLater(
        _redeem(api),
        throwsA(isA<NiarimApiException>().having((e) => e.code, 'code', code)),
        reason: code,
      );
      expect(api.attemptedIds, [_savedId], reason: code);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_key), isNull, reason: code);
      await _redeem(api);
      expect(api.attemptedIds[1], isNot(_savedId), reason: code);
    }
  });

  test('uncertain failures keep the saved request for the retry', () async {
    for (final error in <Object>[
      const NiarimApiException.network('connection lost'),
      const NiarimApiException(
        409,
        'state changed',
        code: 'REDEMPTION_STATE_CHANGED',
      ),
      const NiarimApiException(500, 'server error', code: 'INTERNAL'),
    ]) {
      SharedPreferences.setMockInitialValues({_key: _pending()});
      final api = _FakeSelectedApi()..nextError = error;
      await expectLater(_redeem(api), throwsA(isA<NiarimApiException>()));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_key), _pending());
      await _redeem(api);
      expect(api.attemptedIds, [_savedId, _savedId]);
    }
  });

  test('confirming on two screens at once debits only once', () async {
    // Each exchange screen keeps its own busy flag, so the store
    // itself must join a second call to the running request.
    final api = _FakeSelectedApi()..gate = Completer<void>();
    final first = _redeem(api);
    final second = _redeem(api);
    // A different selection must wait for the running answer.
    await expectLater(
      _redeem(api, targets: const ['watermark']),
      throwsStateError,
    );
    api.gate!.complete();
    expect((await first)['redeemed'], true);
    expect((await second)['redeemed'], true);
    expect(api.attemptedIds, hasLength(1));
  });

  test('switching accounts before the send debits neither account', () async {
    final api = _FakeSelectedApi();
    await expectLater(
      _redeem(api, stillSignedIn: () => false),
      throwsStateError,
    );
    expect(api.attemptedIds, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(_key), isNotNull);
    final result = await _redeem(api, stillSignedIn: () => true);
    expect(result['redeemed'], true);
    expect(api.attemptedIds, hasLength(1));
    expect(prefs.getString(_key), isNull);
  });
}
