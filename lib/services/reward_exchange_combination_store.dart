import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/coin_unlock_quote.dart';
import '../utils/tolerant_preferences.dart';

/// The benefits and the period last chosen together on the exchange tab.
///
/// [targets] are the names as saved: a benefit a later version no longer
/// has stays here by name, so restoring can tell that it was left out.
class RewardExchangeCombination {
  const RewardExchangeCombination(this.targets, this.duration);

  final List<String> targets;
  final CoinUnlockDuration duration;
}

/// Keeps the last combination chosen on the exchange tab, on this device
/// for each signed-in account (`<prefix><account id>`, a JSON string). It is
/// this device's record and is not moved by the settings transfer.
class RewardExchangeCombinationStore {
  const RewardExchangeCombinationStore();

  static const keyPrefix = 'rewards.lastExchangeCombination.v1.';

  static String _key(String accountId) =>
      'rewards.lastExchangeCombination.v1.$accountId';

  /// The saved combination of [accountId], or null when there is none or it
  /// cannot be read.
  RewardExchangeCombination? read(SharedPreferences prefs, String accountId) {
    if (accountId.isEmpty) return null;
    final raw = prefs.readString(_key(accountId));
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return null;
      final names = data['targets'];
      final unit = CoinDurationUnit.values
          .where((value) => value.name == data['duration'])
          .firstOrNull;
      final amount = data['quantity'];
      if (names is! List ||
          names.isEmpty ||
          names.length > CoinUnlockTarget.values.length * 2 ||
          !names.every((name) => name is String) ||
          unit == null ||
          amount is! int ||
          !_validAmount(unit, amount)) {
        return null;
      }
      return RewardExchangeCombination(
        List<String>.from(names.toSet()),
        CoinUnlockDuration(amount, unit),
      );
    } on FormatException {
      return null;
    }
  }

  /// Saves [targets] with [duration] as the last combination of
  /// [accountId]. An empty choice is not a combination and is not saved.
  Future<void> write(
    SharedPreferences prefs,
    String accountId,
    Iterable<CoinUnlockTarget> targets,
    CoinUnlockDuration duration,
  ) async {
    if (accountId.isEmpty || targets.isEmpty) return;
    await prefs.setString(
      _key(accountId),
      jsonEncode({
        // In the order of the list on the tab, so the same choice is saved
        // the same way.
        'targets': [
          for (final target in CoinUnlockTarget.values)
            if (targets.contains(target)) target.name,
        ],
        'duration': duration.unit.name,
        'quantity': duration.amount,
      }),
    );
  }

  /// The same ranges as [CoinUnlockDuration] (its constructor asserts them).
  static bool _validAmount(CoinDurationUnit unit, int amount) => switch (unit) {
    CoinDurationUnit.hour => amount >= 1 && amount <= 24,
    CoinDurationUnit.day => amount >= 1 && amount <= 6,
    CoinDurationUnit.week => amount >= 1 && amount <= 3,
    CoinDurationUnit.month => amount >= 1 && amount <= 120,
  };
}
