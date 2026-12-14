import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'api/community_api.dart';
import 'individual_coin_redemption_attempt_store.dart';
import 'api/niarim_api_exception.dart';
import '../utils/tolerant_preferences.dart';

/// Persist a debit UUID BEFORE making the request. On app kill or response
/// loss, the next tap retries the SAME UUID, never a second wallet debit.
/// This is a tiny account-scoped idempotency aid, not proof of coin balance.
class CoinRedemptionAttemptStore {
  const CoinRedemptionAttemptStore();

  /// The debit request now running for an account, by account id. Two
  /// exchange screens can be open at once (one pushed over the other),
  /// and each keeps its own busy flag: without this, confirming on both
  /// minted two request UUIDs and debited twice for one exchange.
  static final Map<
    String,
    ({String signature, Future<Map<String, dynamic>> future})
  >
  _inFlight = {};

  static String _key(String accountId, String duration, int quantity) =>
      duration == 'month' && quantity == 1
      ? 'pending_coin_redemption_full_premium_v1_$accountId'
      : duration == 'month' && quantity == 12
      ? 'pending_coin_redemption_full_premium_v1_12m_$accountId'
      : 'pending_coin_redemption_full_premium_v2_${duration}_${quantity}_$accountId';

  static String _newUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String h(int x) => bytes[x].toRadixString(16).padLeft(2, '0');
    return [
      [for (var i = 0; i < 4; i++) h(i)].join(),
      [for (var i = 4; i < 6; i++) h(i)].join(),
      [for (var i = 6; i < 8; i++) h(i)].join(),
      [for (var i = 8; i < 10; i++) h(i)].join(),
      [for (var i = 10; i < 16; i++) h(i)].join(),
    ].join('-');
  }

  Future<Map<String, dynamic>> redeem({
    required CommunityApi api,
    required String accountId,
    required String serverPriceVersion,
    int months = 1,
    String? duration,
    int? quantity,
    bool Function()? stillSignedIn,
  }) async {
    final unit = duration ?? 'month';
    final amount = quantity ?? months;
    if (!const {'hour', 'day', 'week', 'month'}.contains(unit) ||
        amount < 1 ||
        amount > 120) {
      throw ArgumentError('Invalid Premium duration or quantity');
    }
    if (accountId.isEmpty || serverPriceVersion.isEmpty) {
      throw ArgumentError('Missing identity or server price version');
    }
    // Registered before the first await, so a second call in the same
    // moment joins this request instead of minting its own UUID. A
    // different period while one is running must wait for its answer:
    // it may already have debited.
    final signature = '$unit/$amount';
    final running = _inFlight[accountId];
    if (running != null) {
      if (running.signature == signature) return running.future;
      throw StateError('Unresolved coin redemption request');
    }
    final completer = Completer<Map<String, dynamic>>();
    // A failure with no second screen joined must not surface as an
    // unhandled asynchronous error; joined callers still see it.
    completer.future.ignore();
    _inFlight[accountId] = (signature: signature, future: completer.future);
    try {
      final result = await _redeem(
        api: api,
        accountId: accountId,
        serverPriceVersion: serverPriceVersion,
        unit: unit,
        amount: amount,
        stillSignedIn: stillSignedIn,
      );
      completer.complete(result);
      return result;
    } catch (error, stack) {
      completer.completeError(error, stack);
      rethrow;
    } finally {
      if (identical(_inFlight[accountId]?.future, completer.future)) {
        _inFlight.remove(accountId);
      }
    }
  }

  Future<Map<String, dynamic>> _redeem({
    required CommunityApi api,
    required String accountId,
    required String serverPriceVersion,
    required String unit,
    required int amount,
    bool Function()? stillSignedIn,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _key(accountId, unit, amount);
    String? requestId;
    String version = serverPriceVersion;
    final raw = prefs.readString(key);
    if (raw != null) {
      // A saved request that cannot be read back may already have debited
      // coins. Like the single-benefit store, stop here instead of issuing
      // a new UUID, which could charge the wallet a second time. The
      // corrupt value is left in place so nothing is silently abandoned.
      try {
        final saved = jsonDecode(raw) as Map<String, dynamic>;
        final savedId = saved['requestId'];
        final savedVersion = saved['version'];
        if (savedId is! String ||
            !RegExp(
              r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
            ).hasMatch(savedId) ||
            savedVersion is! String ||
            savedVersion.isEmpty) {
          throw StateError('Corrupt unresolved redemption metadata');
        }
        requestId = savedId;
        version = savedVersion;
      } on FormatException {
        throw StateError('Unreadable unresolved coin redemption request');
      } on TypeError {
        throw StateError('Unreadable unresolved coin redemption request');
      }
    }
    requestId ??= _newUuid();
    // Require a durable local write before the server can charge coins.
    final stored = await prefs.setString(
      key,
      jsonEncode({'requestId': requestId, 'version': version}),
    );
    if (!stored) throw StateError('Cannot persist the redemption request');
    // The request carries the signed-in account's token, taken when it is
    // sent: switching accounts while the saved request was written must
    // not debit the account switched to. The saved request stays for the
    // account that confirmed the exchange.
    if (stillSignedIn != null && !stillSignedIn()) {
      throw StateError('Account changed before the redemption was sent');
    }

    try {
      final response = unit == 'month' && (amount == 1 || amount == 12)
          ? await api.redeemFullPremiumCoins(
              requestId: requestId,
              priceVersion: version,
              months: amount,
            )
          : await api.redeemFlexiblePremiumCoins(
              duration: unit,
              quantity: amount,
              requestId: requestId,
              priceVersion: version,
            );
      if (response['redeemed'] != true) {
        throw StateError('Server did not confirm the redemption');
      }
      await prefs.remove(key);
      return response;
    } on NiarimApiException catch (error) {
      // On a definitive price change, the old uncommitted request can safely
      // be abandoned. On HTTP/network uncertainty KEEP its UUID for retry.
      if (coinRedemptionRefusedBeforeDebit.contains(error.code)) {
        await prefs.remove(key);
      }
      rethrow;
    }
  }
}
