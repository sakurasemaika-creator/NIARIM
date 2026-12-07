import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

/// One place a work reached when a calendar period of the bookmark ranking
/// closed, as the server records it for the ranking missions.
///
/// The periods are cut in Japan time: [windowId] is `20261227` (a day),
/// `2026W53` (an ISO week), `202612` (a month) or `2026` (a year).
class RankingPlacement {
  const RankingPlacement._(
    this.period,
    this.windowId,
    this.place,
    this.periodBookmarks,
  );

  final String period;
  final String windowId;
  final int place;
  final int periodBookmarks;

  static final _ids = <String, RegExp>{
    'daily': RegExp(r'^(\d{4})(\d{2})(\d{2})$'),
    'weekly': RegExp(r'^(\d{4})W(\d{2})$'),
    'monthly': RegExp(r'^(\d{4})(\d{2})$'),
    'yearly': RegExp(r'^(\d{4})$'),
  };

  /// Reads a placement from the server. Anything that is not a closed
  /// window with a place and its bookmarks reads as null, so nothing is
  /// shown instead of a made-up place.
  static RankingPlacement? parse(Object? raw) {
    if (raw is! Map) return null;
    final period = raw['period'];
    final windowId = raw['windowId'];
    final place = raw['place'];
    final bookmarks = raw['periodBookmarks'];
    if (period is! String || windowId is! String) return null;
    final pattern = _ids[period];
    if (pattern == null || !pattern.hasMatch(windowId)) return null;
    if (place is! num || place != place.roundToDouble() || place < 1) {
      return null;
    }
    if (bookmarks is! num ||
        bookmarks != bookmarks.roundToDouble() ||
        bookmarks < 1) {
      return null;
    }
    final placement = RankingPlacement._(
      period,
      windowId,
      place.toInt(),
      bookmarks.toInt(),
    );
    return placement._dates() == null ? null : placement;
  }

  /// The first and last day of the window (dates only, no time of day).
  (DateTime, DateTime)? _dates() {
    final m = _ids[period]!.firstMatch(windowId)!;
    final year = int.parse(m.group(1)!);
    switch (period) {
      case 'daily':
        final month = int.parse(m.group(2)!);
        final day = int.parse(m.group(3)!);
        final date = DateTime(year, month, day);
        if (date.month != month || date.day != day) return null;
        return (date, date);
      case 'weekly':
        final week = int.parse(m.group(2)!);
        if (week < 1 || week > _isoWeeksIn(year)) return null;
        final start = _isoWeekOneMonday(
          year,
        ).add(Duration(days: 7 * (week - 1)));
        return (
          _dateOnly(start),
          _dateOnly(start.add(const Duration(days: 6))),
        );
      case 'monthly':
        final month = int.parse(m.group(2)!);
        if (month < 1 || month > 12) return null;
        return (DateTime(year, month), DateTime(year, month + 1, 0));
      default:
        return (DateTime(year), DateTime(year, 12, 31));
    }
  }

  /// The window in words: "the weekly ranking for Dec 28, 2026 – Jan 3, 2027".
  String windowLabel(AppLocalizations l10n) {
    final (start, end) = _dates()!;
    return switch (period) {
      'daily' => l10n.creatorMissionRankWindowDaily(start),
      'weekly' => l10n.creatorMissionRankWindowWeekly(start, end),
      'monthly' => l10n.creatorMissionRankWindowMonthly(start),
      _ => l10n.creatorMissionRankWindowYearly(start),
    };
  }

  /// The dates in [windowLabel], written the way it writes them, so that a
  /// line can keep each date on one line.
  List<String> dateTexts(AppLocalizations l10n) {
    final (start, end) = _dates()!;
    final locale = l10n.localeName;
    return switch (period) {
      'daily' => [DateFormat.yMMMd(locale).format(start)],
      'weekly' => [
        DateFormat.yMMMd(locale).format(start),
        DateFormat.yMMMd(locale).format(end),
      ],
      'monthly' => [DateFormat.yMMMM(locale).format(start)],
      _ => [DateFormat.y(locale).format(start)],
    };
  }

  /// The kind of ranking in one word, as the ranking page names it.
  String periodLabel(AppLocalizations l10n) => switch (period) {
    'daily' => l10n.communityRankingPeriodDaily,
    'weekly' => l10n.communityRankingPeriodWeekly,
    'monthly' => l10n.communityRankingPeriodMonthly,
    _ => l10n.communityRankingPeriodYearly,
  };

  bool sameAs(RankingPlacement other) =>
      period == other.period &&
      windowId == other.windowId &&
      place == other.place &&
      periodBookmarks == other.periodBookmarks;

  /// Monday of ISO week 1: the week that holds January 4.
  static DateTime _isoWeekOneMonday(int year) {
    final jan4 = DateTime.utc(year, 1, 4);
    return jan4.subtract(Duration(days: jan4.weekday - DateTime.monday));
  }

  static int _isoWeeksIn(int year) {
    final thisYear = _isoWeekOneMonday(year);
    final nextYear = _isoWeekOneMonday(year + 1);
    return nextYear.difference(thisYear).inDays ~/ 7;
  }

  static DateTime _dateOnly(DateTime utc) =>
      DateTime(utc.year, utc.month, utc.day);
}
