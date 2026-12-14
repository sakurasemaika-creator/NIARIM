import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'api/community_api.dart';
import 'api/niarim_api_exception.dart';
import '../utils/tolerant_preferences.dart';

/// Refusals the server makes before the debit transaction (a bad request, a
/// switched-off exchange, a membership or entitlement state that does not
/// allow it, a price change): nothing was charged, so the saved request is
/// dropped and the next exchange gets a new one. Before, a refusal such as a
/// subscription conflict kept the request, and every other selection then
/// failed on this device until that exact request went through.
/// `REDEMPTION_STATE_CHANGED` is not here: it comes after the transaction,
/// and a first attempt that timed out may still be committing.
const coinRedemptionRefusedBeforeDebit = {
  'REDEMPTION_PRICE_CHANGED',
  'REDEMPTION_REQUEST_ID_INVALID',
  'REDEMPTION_REQUEST_REUSED',
  'REDEMPTION_INVALID_TARGET',
  'REDEMPTION_INVALID_SELECTION',
  'REDEMPTION_INVALID_DURATION',
  'REDEMPTION_INVALID_QUANTITY',
  'REDEMPTION_INVALID_OFFSET',
  'REDEMPTION_OVERLAPPING_BUNDLE',
  'REDEMPTION_OVERLAPPING_ADS',
  'REDEMPTION_SUBSCRIPTION_CONFLICT',
  'REDEMPTION_PAUSED_ENTITLEMENT',
  'REDEMPTION_DISABLED',
  'REDEMPTION_NOT_AVAILABLE',
  'ENTITLEMENT_TYPE_CONFLICT',
  'ENTITLEMENT_INVALID',
};

/// The debit request now running for an account, shared by both
/// redemption routes. Two exchange screens can be open at once (one
/// pushed over the other), and each keeps its own busy flag: without
/// this, confirming on both minted two request UUIDs and debited twice
/// for one exchange. The routes share it because a Full Premium debit
/// and a single-benefit debit overlap: running both at once charges
/// for time the Full Premium already covers.
class CoinRedemptionInFlight {
  CoinRedemptionInFlight._();

  static final Map<
    String,
    ({String signature, Future<Map<String, dynamic>> future})
  >
  _running = {};

  /// Runs [body] as the account's one running debit. The same exchange
  /// confirmed again joins the running request; a different one must
  /// wait for its answer, because it may already have debited.
  static Future<Map<String, dynamic>> run(
    String accountId,
    String signature,
    Future<Map<String, dynamic>> Function() body,
  ) async {
    // Registered before the first await, so a second call in the same
    // moment joins or is refused instead of minting its own UUID.
    final running = _running[accountId];
    if (running != null) {
      if (running.signature == signature) return running.future;
      throw StateError('Unresolved coin redemption request');
    }
    final completer = Completer<Map<String, dynamic>>();
    // A failure with no second screen joined must not surface as an
    // unhandled asynchronous error; joined callers still see it.
    completer.future.ignore();
    _running[accountId] = (signature: signature, future: completer.future);
    try {
      final result = await body();
      completer.complete(result);
      return result;
    } catch (error, stack) {
      completer.completeError(error, stack);
      rethrow;
    } finally {
      if (identical(_running[accountId]?.future, completer.future)) {
        _running.remove(accountId);
      }
    }
  }
}

/// A requestId is persisted before any coin-consuming network request.
/// On timeout it MUST be replayed with identical selections and price version.
class IndividualCoinRedemptionAttemptStore {
  const IndividualCoinRedemptionAttemptStore();

  static String _key(String accountId) =>
      'pending_coin_individual_redemption_v1_$accountId';

  static String _newUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String h(int n) => bytes[n].toRadixString(16).padLeft(2, '0');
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
    required List<String> targets,
    required String duration,
    required int quantity,
    required String serverPriceVersion,
    bool Function()? stillSignedIn,
  }) async {
    if (accountId.isEmpty ||
        targets.isEmpty ||
        targets.length > 11 ||
        targets.toSet().length != targets.length ||
        serverPriceVersion.isEmpty ||
        quantity < 1 ||
        quantity > 120) {
      throw ArgumentError('Invalid coin redemption request');
    }
    final canonical = targets.join(',');
    return CoinRedemptionInFlight.run(
      accountId,
      'individual/$canonical/$duration/$quantity',
      () => _redeem(
        api: api,
        accountId: accountId,
        targets: targets,
        canonical: canonical,
        duration: duration,
        quantity: quantity,
        serverPriceVersion: serverPriceVersion,
        stillSignedIn: stillSignedIn,
      ),
    );
  }

  Future<Map<String, dynamic>> _redeem({
    required CommunityApi api,
    required String accountId,
    required List<String> targets,
    required String canonical,
    required String duration,
    required int quantity,
    required String serverPriceVersion,
    bool Function()? stillSignedIn,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _key(accountId);
    var version = serverPriceVersion;
    String? requestId;
    final raw = prefs.readString(key);
    if (raw != null) {
      try {
        final existing = jsonDecode(raw) as Map<String, dynamic>;
        if (existing['targets'] != canonical ||
            existing['duration'] != duration ||
            existing['quantity'] != quantity) {
          // A timed-out debit must be resolved before changing selections.
          throw StateError('Unresolved coin redemption request');
        }
        final savedId = existing['requestId'];
        final savedVersion = existing['priceVersion'];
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
    final saved = await prefs.setString(
      key,
      jsonEncode({
        'requestId': requestId,
        'priceVersion': version,
        'targets': canonical,
        'duration': duration,
        'quantity': quantity,
      }),
    );
    if (!saved) throw StateError('Cannot persist redemption request');
    // The request carries the signed-in account's token, taken when it is
    // sent: switching accounts while the saved request was written must
    // not debit the account switched to. The saved request stays for the
    // account that confirmed the exchange.
    if (stillSignedIn != null && !stillSignedIn()) {
      throw StateError('Account changed before the redemption was sent');
    }
    try {
      final result = await api.redeemSelectedBenefitCoins(
        targets: targets,
        duration: duration,
        quantity: quantity,
        requestId: requestId,
        priceVersion: version,
      );
      if (result['redeemed'] != true) {
        throw StateError('No server receipt for coin redemption');
      }
      await prefs.remove(key);
      return result;
    } on NiarimApiException catch (error) {
      // Only definitive errors are safe to clear. A network timeout or a
      // transient server failure may mean coins were already debited.
      if (coinRedemptionRefusedBeforeDebit.contains(error.code)) {
        await prefs.remove(key);
      }
      rethrow;
    }
  }
}
