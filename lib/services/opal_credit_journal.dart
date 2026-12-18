import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_error_reporter.dart';
import '../utils/tolerant_preferences.dart';

/// The coin history's sources that add Opals (backend `COIN_HISTORY` rows).
abstract final class OpalCreditSource {
  static const loginBonus = 'login-bonus';
  static const recurringMission = 'recurring-mission';
  static const plazaMission = 'plaza-mission';
  static const crossPlatformMission = 'cross-platform-mission';
  static const creatorMission = 'creator-mission';
  static const creatorGrid = 'creator-grid';
  static const rewardedAd = 'rewarded-ad';
  static const rewardedAdDouble = 'rewarded-ad-double';
  static const present = 'present';
  static const coupon = 'coupon';

  /// A creator mission claim pays a grid mission under its own source.
  static const creatorClaims = {creatorMission, creatorGrid};

  /// An ad from the login bonus chain settles as an ordinary ad when its
  /// ticket was replaced.
  static const ads = {rewardedAd, rewardedAdDouble};
}

/// The Opals a claim's answer says this request paid now: not a replay of a
/// payment made earlier (`duplicate`, `alreadyClaimed`, `alreadyRedeemed`),
/// not a hold, nothing for zero. Null when nothing was paid now.
int? newlyPaidCoins(Map<String, dynamic> answer) {
  final coins = answer['awardedCoins'];
  final accepted = answer['claimed'] == true || answer['redeemed'] == true;
  if (!accepted ||
      answer['duplicate'] == true ||
      answer['alreadyClaimed'] == true ||
      answer['alreadyRedeemed'] == true ||
      answer['pending'] == true) {
    return null;
  }
  return coins is int && coins > 0 ? coins : null;
}

/// A credit the app has just announced: what to look for in the coin history
/// so that the same entry is not announced again.
@immutable
class OpalCreditTrace {
  const OpalCreditTrace({
    required this.sources,
    required this.coins,
    this.missionId,
    this.workId,
  });

  /// The history sources the entry may have (one claim can be written under
  /// either of two sources).
  final Set<String> sources;
  final int coins;

  /// Null when the receipt did not name it (then any entry of the sources and
  /// the amount matches).
  final String? missionId;
  final String? workId;
}

/// One positive entry of the coin history that the app did not announce
/// when it was paid (a rewarded ad confirmed after leaving the screen, an
/// answer lost on the way, a claim made on another device).
@immutable
class OpalHistoryCredit {
  const OpalHistoryCredit({
    required this.source,
    required this.coins,
    required this.occurredAt,
    this.missionId,
    this.workId,
  });

  final String source;
  final int coins;
  final DateTime occurredAt;
  final String? missionId;
  final String? workId;
}

/// Reads one page of the signed-in account's coin history (newest first).
typedef OpalHistoryPage =
    Future<Map<String, dynamic>> Function({String? cursor, int limit});

/// Which entries of the coin history this device has announced with the
/// "Opals earned" popup, per account (a record of this device; settings
/// transfer does not move it).
///
/// The app announces each credit it receives an answer for and notes it here
/// ([told]). When the wallet is shown, [catchUp] reads the newest history and
/// returns the positive entries that were neither announced nor noted, so
/// that every credit is announced once on this device. An entry of a claim
/// that is still waiting for its answer ([expect]) is left for the next
/// look, by which time the claim has noted it or has failed.
class OpalCreditJournal {
  OpalCreditJournal();

  /// The journal of this app.
  static final OpalCreditJournal instance = OpalCreditJournal();

  static const keyPrefix = 'opal.creditsSeen.v1.';
  static String _key(String accountId) => 'opal.creditsSeen.v1.$accountId';

  /// How far back an entry that arrives late may lie (a rewarded ad is
  /// written with the time it was watched, which can come before entries
  /// written meanwhile).
  static const lookBack = Duration(days: 3);

  /// A noted credit matches an entry written this close to the note (the
  /// server's clock and this device's may differ).
  static const matchWindow = Duration(hours: 6);

  /// Notes older than this are dropped (their entry was looked at already).
  static const noteLifetime = Duration(days: 1);

  /// The first page is small: usually only a few entries are new.
  static const firstPageSize = 10;
  static const pageSize = 50;
  static const maxPages = 4;
  static const _maxSeen = 400;

  final Map<String, Map<String, int>> _running = {};

  /// Accounts with an entry left for later because its claim was running.
  final Set<String> _deferred = {};

  /// Changes when the history should be looked at again although no credit
  /// was announced: a claim ended after an entry of its kind was left for
  /// later, or a claim failed (its answer may have been lost after the
  /// server paid).
  final ValueNotifier<int> lookAgain = ValueNotifier<int>(0);

  /// Marks claims of [sources] for [accountId] as waiting for their answer.
  /// Call the returned function once the answer was noted (or failed).
  VoidCallback expect(String accountId, Iterable<String> sources) {
    final running = _running.putIfAbsent(accountId, () => {});
    final names = sources.toSet();
    for (final source in names) {
      running[source] = (running[source] ?? 0) + 1;
    }
    var ended = false;
    return () {
      if (ended) return;
      ended = true;
      for (final source in names) {
        final left = (running[source] ?? 1) - 1;
        if (left > 0) {
          running[source] = left;
        } else {
          running.remove(source);
        }
      }
      if (running.isEmpty) {
        _running.remove(accountId);
        if (_deferred.remove(accountId)) lookAgain.value++;
      }
    };
  }

  /// Runs [request] while its sources are expected, and notes what it paid
  /// ([traces]) before the expectation ends. A failed request asks for
  /// another look ([lookAgain]): the server may have paid before the answer
  /// was lost.
  Future<T> claim<T>(
    String accountId,
    Set<String> sources,
    Future<T> Function() request,
    Iterable<OpalCreditTrace> Function(T answer) traces,
  ) async {
    final done = expect(accountId, sources);
    var failed = true;
    try {
      final answer = await request();
      final paid = traces(answer).toList();
      if (paid.isNotEmpty) await told(accountId, paid);
      failed = false;
      return answer;
    } finally {
      done();
      if (failed) lookAgain.value++;
    }
  }

  /// Notes credits the app has announced (or is announcing now).
  Future<void> told(String accountId, Iterable<OpalCreditTrace> traces) async {
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
      return;
    }
    // Read and write without a gap, so that a look at the history that
    // finishes meanwhile cannot write over the note.
    final record = _Record.read(prefs.readString(_key(accountId)));
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final trace in traces) {
      if (trace.coins < 1 || trace.sources.isEmpty) continue;
      record.told.add(
        _Told(
          sources: trace.sources,
          coins: trace.coins,
          missionId: trace.missionId,
          workId: trace.workId,
          atMs: now,
        ),
      );
    }
    await _write(prefs, accountId, record);
  }

  /// The positive entries of the newest coin history of [accountId] that
  /// this device has neither announced nor noted, oldest first, now counted
  /// as announced.
  ///
  /// The first look on this device only remembers what is there (nothing
  /// earlier is announced). When something is to be announced but
  /// [canAnnounce] answers false, nothing is remembered (the next look
  /// finds it again). Any failure returns nothing.
  Future<List<OpalHistoryCredit>> catchUp({
    required String accountId,
    required OpalHistoryPage fetch,
    required bool Function() canAnnounce,
  }) async {
    try {
      var prefs = await SharedPreferences.getInstance();
      final before = _Record.read(prefs.readString(_key(accountId)));
      final entries = <_Entry>[];
      String? cursor;
      var reachedHorizon = false;
      for (var page = 0; page < maxPages; page++) {
        final answer = await fetch(
          cursor: cursor,
          limit: page == 0 ? firstPageSize : pageSize,
        );
        final rows = answer['entries'];
        final next = answer['nextCursor'];
        if (rows is! List || !(next == null || next is String)) {
          throw const FormatException('Invalid coin history');
        }
        for (final row in rows) {
          final entry = _Entry.tryParse(row);
          if (entry == null) continue;
          entries.add(entry);
          final horizon = before.horizon;
          if (horizon != null && entry.occurredAtMs <= horizon) {
            reachedHorizon = true;
          }
        }
        cursor = next as String?;
        if (cursor == null || cursor.isEmpty) {
          reachedHorizon = true;
          break;
        }
        // The first look only needs the newest entries.
        if (reachedHorizon || before.horizon == null) break;
      }

      // Read the record again: a note may have been written while the history
      // was read. From here on nothing waits until the record is written.
      prefs = await SharedPreferences.getInstance();
      final record = _Record.read(prefs.readString(_key(accountId)));
      final now = DateTime.now().millisecondsSinceEpoch;
      record.told.removeWhere(
        (note) => now - note.atMs > noteLifetime.inMilliseconds,
      );
      final firstLook = record.horizon == null;
      final oldHorizon = record.horizon ?? 0;
      final running = _running[accountId] ?? const <String, int>{};
      final announce = <_Entry>[];
      final deferred = <_Entry>{};
      final candidates =
          entries
              .where(
                (e) =>
                    e.coins > 0 &&
                    e.occurredAtMs > oldHorizon &&
                    !record.seen.contains(e.fingerprint),
              )
              .toList()
            ..sort((a, b) => a.occurredAtMs.compareTo(b.occurredAtMs));
      for (final entry in candidates) {
        final note = record.told.indexWhere((n) => n.matches(entry));
        if (note >= 0) {
          record.told.removeAt(note);
        } else if (running.containsKey(entry.source)) {
          deferred.add(entry);
        } else if (!firstLook) {
          announce.add(entry);
        }
      }
      if (announce.isNotEmpty && !canAnnounce()) return const [];
      if (deferred.isNotEmpty) _deferred.add(accountId);

      final newest = entries.isEmpty
          ? null
          : entries.map((e) => e.occurredAtMs).reduce(math.max);
      final oldest = entries.isEmpty
          ? null
          : entries.map((e) => e.occurredAtMs).reduce(math.min);
      var horizon = newest == null
          ? oldHorizon
          : newest - lookBack.inMilliseconds;
      // Entries older than the pages read were not looked at: never count
      // them as new later.
      if (!reachedHorizon && oldest != null) {
        horizon = math.max(horizon, oldest - 1);
      }
      // An entry left for later stays above the horizon.
      for (final entry in deferred) {
        horizon = math.min(horizon, entry.occurredAtMs - 1);
      }
      horizon = math.max(horizon, oldHorizon);
      record
        ..horizon = horizon
        ..seen = {
          for (final entry in entries)
            if (entry.occurredAtMs > horizon && !deferred.contains(entry))
              entry.fingerprint,
        };
      await _write(prefs, accountId, record);
      return [
        for (final entry in announce)
          OpalHistoryCredit(
            source: entry.source,
            coins: entry.coins,
            occurredAt: DateTime.fromMillisecondsSinceEpoch(entry.occurredAtMs),
            missionId: entry.missionId,
            workId: entry.workId,
          ),
      ];
    } catch (error, stack) {
      // A lost connection or an unreadable answer is looked at again next
      // time; only a mistake in this code is worth recording.
      if (error is Error) AppErrorReporter.record(error, stack);
      return const [];
    }
  }

  Future<void> _write(
    SharedPreferences prefs,
    String accountId,
    _Record record,
  ) async {
    try {
      await prefs.setString(_key(accountId), record.encode());
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
    }
  }

  /// Forgets the claims waiting for an answer (tests).
  @visibleForTesting
  void debugReset() {
    _running.clear();
    _deferred.clear();
  }
}

class _Entry {
  _Entry({
    required this.source,
    required this.coins,
    required this.occurredAtMs,
    this.missionId,
    this.workId,
    this.target,
  });

  final String source;
  final int coins;
  final int occurredAtMs;
  final String? missionId;
  final String? workId;
  final String? target;

  String get fingerprint =>
      '$source|$occurredAtMs|$coins|${missionId ?? ''}|${workId ?? ''}|'
      '${target ?? ''}';

  @override
  bool operator ==(Object other) =>
      other is _Entry && other.fingerprint == fingerprint;

  @override
  int get hashCode => fingerprint.hashCode;

  static _Entry? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final source = raw['source'];
    final coins = raw['deltaCoins'];
    final at = raw['occurredAtEpochMs'];
    if (source is! String ||
        coins is! int ||
        at is! int ||
        at < 0 ||
        at > 8640000000000000) {
      return null;
    }
    String? text(Object? value) => value is String ? value : null;
    return _Entry(
      source: source,
      coins: coins,
      occurredAtMs: at,
      missionId: text(raw['missionId']),
      workId: text(raw['workId']),
      target: text(raw['target']),
    );
  }
}

class _Told {
  _Told({
    required this.sources,
    required this.coins,
    required this.atMs,
    this.missionId,
    this.workId,
  });

  final Set<String> sources;
  final int coins;
  final int atMs;
  final String? missionId;
  final String? workId;

  /// The ids are compared only where both the note and the entry have one.
  bool matches(_Entry entry) =>
      sources.contains(entry.source) &&
      entry.coins == coins &&
      (missionId == null ||
          entry.missionId == null ||
          missionId == entry.missionId) &&
      (workId == null || entry.workId == null || workId == entry.workId) &&
      (entry.occurredAtMs - atMs).abs() <=
          OpalCreditJournal.matchWindow.inMilliseconds;

  Map<String, Object?> toJson() => {
    's': sources.toList(),
    'c': coins,
    't': atMs,
    if (missionId != null) 'm': missionId,
    if (workId != null) 'w': workId,
  };

  static _Told? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final sources = raw['s'];
    final coins = raw['c'];
    final at = raw['t'];
    final mission = raw['m'];
    final work = raw['w'];
    if (sources is! List ||
        !sources.every((s) => s is String) ||
        coins is! int ||
        at is! int ||
        !(mission == null || mission is String) ||
        !(work == null || work is String)) {
      return null;
    }
    return _Told(
      sources: Set<String>.from(sources),
      coins: coins,
      atMs: at,
      missionId: mission as String?,
      workId: work as String?,
    );
  }
}

class _Record {
  int? horizon;
  Set<String> seen = {};
  final List<_Told> told = [];

  /// An unreadable record reads as none (the next look starts again from
  /// what the history holds then).
  static _Record read(String? raw) {
    final record = _Record();
    if (raw == null) return record;
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return record;
      final horizon = data['h'];
      final seen = data['seen'];
      final told = data['told'];
      if (horizon is int) record.horizon = horizon;
      if (seen is List) record.seen = {...seen.whereType<String>()};
      if (told is List) {
        record.told.addAll(told.map(_Told.tryParse).whereType<_Told>());
      }
    } on FormatException {
      return _Record();
    }
    return record;
  }

  String encode() => jsonEncode({
    if (horizon != null) 'h': horizon,
    'seen': seen.take(OpalCreditJournal._maxSeen).toList(),
    'told': [for (final note in told) note.toJson()],
  });
}
