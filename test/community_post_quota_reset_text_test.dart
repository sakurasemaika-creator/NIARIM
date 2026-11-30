import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_error_text.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/api/niarim_api_models.dart';
import 'package:niarim/utils/youtube_quota_day.dart';

/// The day's post limit changes day when YouTube's quota does, at midnight US
/// Pacific Time (owner, 2026-11-30: 「YouTubeのapiの投稿1日100本制限って0時
/// 区切りでしたっけ？これに合わせて欲しいです。」). It used to change at
/// midnight UTC (09:00 in Japan) while the message said "after the date
/// changes". The message now says when, in this device's date and time; a
/// server that does not send `resetsAt` gets the next Pacific midnight
/// worked out on the device.
void main() {
  setUpAll(initializeDateFormatting);

  group('the used-up message', () {
    final local = DateTime(2026, 11, 30, 17);

    test('Japanese', () {
      final l10n = lookupAppLocalizations(const Locale('ja'));
      final shown = postQuotaResetLabels('ja', local);
      expect(shown, (date: '11月30日', time: '17:00'));
      expect(
        l10n.communityErrorPostQuotaUntil(shown.date, shown.time),
        '1日あたりの投稿の上限に達しました。11月30日 17:00から、また投稿できます。',
      );
    });

    test('English', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final shown = postQuotaResetLabels('en', local);
      expect(shown.date, 'Nov 30');
      expect(shown.time, matches(RegExp(r'^5:00\sPM$')));
      expect(
        l10n.communityErrorPostQuotaUntil(shown.date, shown.time),
        'You’ve reached the daily posting limit. '
        'You can post again from ${shown.time} on Nov 30.',
      );
    });

    test('the server time is shown in this device\'s time', () {
      final resetsAt = DateTime.utc(2026, 12, 1, 8);
      for (final locale in AppLocalizations.supportedLocales) {
        final l10n = lookupAppLocalizations(locale);
        final shown = postQuotaResetLabels(l10n.localeName, resetsAt.toLocal());
        expect(
          communityPostQuotaUsedUpText(l10n, resetsAt),
          l10n.communityErrorPostQuotaUntil(shown.date, shown.time),
        );
      }
    });

    for (final locale in AppLocalizations.supportedLocales) {
      test('names the date and the time (${locale.toLanguageTag()})', () {
        final l10n = lookupAppLocalizations(locale);
        final text = communityPostQuotaUsedUpText(
          l10n,
          DateTime.utc(2026, 12, 1, 8),
        );
        final shown = postQuotaResetLabels(
          l10n.localeName,
          DateTime.utc(2026, 12, 1, 8).toLocal(),
        );
        expect(text, contains(shown.date));
        expect(text, contains(shown.time));
        expect(text, isNot(contains('{')));
      });
    }
  });

  group('the POST_QUOTA_EXCEEDED refusal', () {
    final l10n = lookupAppLocalizations(const Locale('ja'));

    test('uses the server\'s resetsAt', () {
      final resetsAt = DateTime.utc(2026, 7, 15, 7);
      final error = NiarimApiException(
        409,
        '1日の投稿の上限に達しています。',
        code: 'POST_QUOTA_EXCEEDED',
        body: {
          'error': '1日の投稿の上限に達しています。',
          'code': 'POST_QUOTA_EXCEEDED',
          'resetsAt': resetsAt.toIso8601String(),
        },
      );
      expect(
        communityErrorText(l10n, error),
        communityPostQuotaUsedUpText(l10n, resetsAt),
      );
      expect(ApiPostQuota.resetsAtIn(error.body), resetsAt.toLocal());
    });

    test('without resetsAt (an older server), the next Pacific midnight', () {
      const error = NiarimApiException(
        409,
        '本日の投稿上限に達しています。',
        code: 'POST_QUOTA_EXCEEDED',
      );
      expect(
        communityErrorText(l10n, error),
        communityPostQuotaUsedUpText(
          l10n,
          nextYoutubeQuotaReset(DateTime.now()),
        ),
      );
      expect(
        ApiPostQuota.resetsAtIn({'resetsAt': 'not a time'}),
        isNull,
        reason: 'an unreadable time falls back as well',
      );
    });
  });

  group('nextYoutubeQuotaReset (US Pacific midnight)', () {
    DateTime reset(String iso) => nextYoutubeQuotaReset(DateTime.parse(iso));

    test('winter: 08:00 UTC (17:00 in Japan)', () {
      expect(reset('2026-12-01T07:59:59.999Z'), DateTime.utc(2026, 12, 1, 8));
      expect(reset('2026-12-01T08:00:00.000Z'), DateTime.utc(2026, 12, 2, 8));
      // 09:30 on New Year's Day in Japan is still Dec 31 in Los Angeles.
      expect(reset('2027-01-01T00:30:00.000Z'), DateTime.utc(2027, 1, 1, 8));
    });

    test('summer: 07:00 UTC (16:00 in Japan)', () {
      expect(reset('2026-07-15T06:59:59.999Z'), DateTime.utc(2026, 7, 15, 7));
      expect(reset('2026-07-15T07:00:00.000Z'), DateTime.utc(2026, 7, 16, 7));
    });

    test('daylight saving starts on the 2nd Sunday of March (23 hours)', () {
      expect(reset('2026-03-08T07:59:59.000Z'), DateTime.utc(2026, 3, 8, 8));
      expect(reset('2026-03-08T08:00:00.000Z'), DateTime.utc(2026, 3, 9, 7));
      expect(reset('2026-03-08T10:30:00.000Z'), DateTime.utc(2026, 3, 9, 7));
      expect(reset('2027-03-14T12:00:00.000Z'), DateTime.utc(2027, 3, 15, 7));
    });

    test('daylight saving ends on the 1st Sunday of November (25 hours)', () {
      expect(reset('2026-11-01T06:59:59.000Z'), DateTime.utc(2026, 11, 1, 7));
      expect(reset('2026-11-01T07:00:00.000Z'), DateTime.utc(2026, 11, 2, 8));
      expect(reset('2026-11-01T08:30:00.000Z'), DateTime.utc(2026, 11, 2, 8));
      expect(reset('2026-11-01T09:30:00.000Z'), DateTime.utc(2026, 11, 2, 8));
      expect(reset('2027-11-07T12:00:00.000Z'), DateTime.utc(2027, 11, 8, 8));
    });

    test('takes a local time as the same instant', () {
      final instant = DateTime.utc(2026, 11, 30, 1);
      expect(
        nextYoutubeQuotaReset(instant.toLocal()),
        nextYoutubeQuotaReset(instant),
      );
      expect(nextYoutubeQuotaReset(instant).isUtc, isTrue);
    });

    test('every hour of 2026 to 2028 follows the US rule', () {
      // (first Pacific midnight on daylight time, last one) per year.
      final daylight = {
        2026: (DateTime.utc(2026, 3, 9), DateTime.utc(2026, 11, 1)),
        2027: (DateTime.utc(2027, 3, 15), DateTime.utc(2027, 11, 7)),
        2028: (DateTime.utc(2028, 3, 13), DateTime.utc(2028, 11, 5)),
      };
      var at = DateTime.utc(2026, 1, 1);
      final end = DateTime.utc(2028, 12, 31);
      while (at.isBefore(end)) {
        final next = nextYoutubeQuotaReset(at);
        expect(next.isAfter(at), isTrue, reason: '$at');
        expect(
          next.difference(at),
          lessThanOrEqualTo(const Duration(hours: 25)),
          reason: '$at',
        );
        final midnightDate = DateTime.utc(next.year, next.month, next.day);
        final (first, last) = daylight[midnightDate.year]!;
        final onDaylight =
            !midnightDate.isBefore(first) && !midnightDate.isAfter(last);
        expect(next.hour, onDaylight ? 7 : 8, reason: '$at');
        expect(next.minute + next.second + next.millisecond, 0);
        at = at.add(const Duration(minutes: 59, seconds: 59));
      }
    });
  });
}
