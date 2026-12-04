import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_error_text.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';

/// The backend limits how many actions one account can send in a short time
/// (counted in its memory) and refuses the rest with 429 and the code
/// `RATE_LIMITED` (backend/src/lib/rateLimit.ts). The app shows its own
/// message in the viewer's language, never the server's Japanese text, and
/// says that waiting is enough.
void main() {
  const locales = {
    'ja': Locale('ja'),
    'en': Locale('en'),
    'es': Locale('es'),
    'fr': Locale('fr'),
    'ko': Locale('ko'),
    'zh': Locale('zh'),
    'zh_Hant': Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  };
  const limited = NiarimApiException(
    429,
    '操作が多すぎます。少し待ってからもう一度お試しください。',
    code: 'RATE_LIMITED',
    body: {'retryAfterSeconds': 7},
  );

  for (final entry in locales.entries) {
    test('RATE_LIMITED has its own message (${entry.key})', () {
      final l10n = lookupAppLocalizations(entry.value);
      expect(limited.isTooManyActions, isTrue);
      expect(communityErrorText(l10n, limited), l10n.apiErrorTooManyActions);
      expect(tooManyActionsText(l10n, limited), l10n.apiErrorTooManyActions);
      expect(
        l10n.apiErrorTooManyActions,
        isNot(l10n.communityErrorRateLimited),
      );
      if (entry.key != 'ja') {
        expect(l10n.apiErrorTooManyActions, isNot(limited.message));
      }
    });
  }

  test('other refusals keep their own messages', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    // A 429 with another code (the daily channel refresh, coupon attempts).
    const otherLimit = NiarimApiException(
      429,
      'x',
      code: 'CHANNEL_REFRESH_DAILY_LIMIT',
    );
    expect(otherLimit.isTooManyActions, isFalse);
    expect(
      communityErrorText(l10n, otherLimit),
      l10n.communityErrorRateLimited,
    );
    expect(tooManyActionsText(l10n, otherLimit), isNull);
    expect(
      tooManyActionsText(l10n, const NiarimApiException(500, 'x')),
      isNull,
    );
    expect(tooManyActionsText(l10n, StateError('x')), isNull);
    expect(tooManyActionsText(l10n, null), isNull);
  });
}
